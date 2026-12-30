#!/usr/bin/env bash
# The whole check suite, as CI runs it (rule-terms v2 §5; inventory L3).
#
#   tests/ci.sh            use the running tally-pg container (local)
#   tests/ci.sh --build    build the image from postgres/Dockerfile, start a
#                          fresh tally-pg from it, wait for its init (CI)
#
# It never writes the `tally` database: every check runs on a clone of it.
# Patches drafted but not yet mirrored into tu.sql (PENDING) are strict-
# applied to the clone (search_path='' and function-body checking on, twice:
# a patch must re-apply cleanly); once a patch is mirrored, its marker table
# exists in `tally` and it is skipped.
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
export LAWC_PYTHON="${LAWC_PYTHON:-$ROOT/tools/law/.venv/bin/python}"
if [ ! -x "$LAWC_PYTHON" ] && [ -x "$ROOT/../tally-utility/tools/law/.venv/bin/python" ]; then
  # A stream's clone has no venv of its own: use the main checkout's.
  LAWC_PYTHON="$ROOT/../tally-utility/tools/law/.venv/bin/python"
fi

# One run at a time across every clone (HANDOFF.md, the board): the runs share
# tally-pg and the ci_* database names, and --build replaces the container.
# A lock whose holder has died is taken over.
LOCK="${TALLY_CI_LOCK:-/tmp/tally-ci.lock}"
until mkdir "$LOCK" 2>/dev/null; do
  holder=$(cat "$LOCK/pid" 2>/dev/null)
  if [ -n "$holder" ] && ! kill -0 "$holder" 2>/dev/null; then rm -rf "$LOCK"; continue; fi
  [ -n "${said:-}" ] || { echo "waiting: ci.sh is running from $(cat "$LOCK/owner" 2>/dev/null)"; said=1; }
  sleep 5
done
echo $$ > "$LOCK/pid"; echo "$ROOT" > "$LOCK/owner"
trap 'rm -rf "$LOCK"' EXIT
trap 'exit 130' INT TERM HUP

# patch file : a table it creates (its marker); a '!' before the marker means a table the
# patch DROPS (the patch is pending while that table still exists); a marker
# table.column is a column the patch adds; a '?' before the marker means an SQL
# condition (no colon in it) that holds while the patch is pending (a data patch)
# -29 is a data patch: pending while Texas has fewer than 254 counties in force
# on 1900-01-01, the date it loads them (not open today: a later migration may
# close a county; review r3, Opus S1).
P29_PENDING="(SELECT count(*) FROM public.places WHERE kind_code = 'county' AND state_code = 'TX' AND daterange(effective_from, effective_to, '[)') @> DATE '1900-01-01') < 254"
# -32 is pending until the kind of place it adds exists.
P32_PENDING="NOT EXISTS (SELECT 1 FROM public.place_kinds WHERE kind_code = 'combined_tax_area')"
PENDING=(
  "sql/v5.4.2-32-texas-places.sql:?$P32_PENDING"
  sql/v5.4.2-37-cutoffs.sql:disconnect_rules
)
BASE=ci_base
# A pending patch with a migration test gets the base as it stood just before it applied.
PRE25=ci_pre25
PRE26=ci_pre26

if [ "${1:-}" = "--build" ]; then
  docker build -q -t tally-postgres -f postgres/Dockerfile . >/dev/null || { echo "SETUP FAIL: image build"; exit 2; }
  docker rm -f tally-pg >/dev/null 2>&1 || true
  docker run -d --name tally-pg -e POSTGRES_PASSWORD=tally tally-postgres >/dev/null || { echo "SETUP FAIL: container"; exit 2; }
  # A probe before this line hits the temporary init server (tu.sql is still
  # loading); the line means the real server is starting.
  for _ in $(seq 1 300); do
    docker logs tally-pg 2>&1 | grep -q "PostgreSQL init process complete" && break
    sleep 1
  done
  for _ in $(seq 1 60); do docker exec tally-pg pg_isready -U tally -d tally >/dev/null 2>&1 && break; sleep 1; done
  if docker logs tally-pg 2>&1 | grep -q "ERROR:"; then
    echo "SETUP FAIL: tu.sql raised errors during init:"; docker logs tally-pg 2>&1 | grep -m5 "ERROR:"; exit 2
  fi
fi

q()  { docker exec -i tally-pg psql -U tally -d "$1" -v ON_ERROR_STOP=1 -q -At "${@:2}"; }
clone() {  # $1 new db, $2 template
  docker exec tally-pg psql -U tally -d postgres -qc "DROP DATABASE IF EXISTS $1" -qc "CREATE DATABASE $1 TEMPLATE $2" >/dev/null 2>&1 || return 1
  # CREATE DATABASE … TEMPLATE does not copy the database ACL: the app role
  # would hold TEMP again and the trigger-depth fences would be open.
  q "$1" -c "REVOKE TEMP ON DATABASE $1 FROM PUBLIC" -c "REVOKE TEMP ON DATABASE $1 FROM tally_app" >/dev/null || return 1
  if q "$1" -c "SELECT 1 FROM pg_roles WHERE rolname = 'tally_core'" | grep -q 1; then
    q "$1" -c "REVOKE TEMP ON DATABASE $1 FROM tally_core" >/dev/null || return 1
  fi
}

results=()
fail=0
# A step on a fresh clone of $BASE: a clone that fails is a FAIL, never a
# silently skipped step (v5.4.2-19 r2, Codex S1).
cstep() {  # $1 clone db, $2 label, rest: the command
  local db=$1 label=$2
  if clone "$db" "$BASE"; then shift; step "$@"
  else results+=("FAIL  $label (clone $db)"); fail=1
  fi
}

step() {  # $1 label, rest: the command
  local label=$1; shift
  if out=$("$@" 2>&1); then
    results+=("PASS  $label")
  else
    results+=("FAIL  $label"); fail=1
    # The failing lines first: a race script prints them well above its last 25.
    echo "---- $label"; echo "$out" | grep -E "FAIL|BROKEN|ERROR|FATAL" | head -20; echo "  ..."; echo "$out" | tail -25
  fi
}

clone "$BASE" tally || { echo "SETUP FAIL: clone"; exit 2; }
docker exec tally-pg psql -U tally -d postgres -qc "DROP DATABASE IF EXISTS $PRE25" >/dev/null 2>&1
docker exec tally-pg psql -U tally -d postgres -qc "DROP DATABASE IF EXISTS $PRE26" >/dev/null 2>&1
for entry in ${PENDING[@]+"${PENDING[@]}"}; do
  patch=${entry%%:*}; marker=${entry##*:}
  if [ "${marker#\?}" != "$marker" ]; then test_pending="${marker#\?}"
  elif [ "${marker#!}" != "$marker" ]; then test_pending="to_regclass('public.${marker#!}') IS NOT NULL"
  elif [ "${marker#*.}" != "$marker" ]; then
    test_pending="NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = '${marker%%.*}' AND column_name = '${marker#*.}')"
  else test_pending="to_regclass('public.$marker') IS NULL"; fi
  # A marker that does not answer t or f (an SQL condition with a typo, a
  # renamed table) stops the run: it must never skip a patch silently.
  is_pending=$(q tally -c "SELECT $test_pending" 2>&1)
  case $is_pending in t|f) ;; *) echo "SETUP FAIL: the pending marker of $(basename "$patch") did not answer: $is_pending"; exit 2 ;; esac
  if [ "$is_pending" = "t" ]; then
    if [ "$(basename "$patch")" = "v5.4.2-25-disputes.sql" ]; then
      clone "$PRE25" "$BASE" || { echo "SETUP FAIL: clone $PRE25"; exit 2; }
    fi
    if [ "$(basename "$patch")" = "v5.4.2-26-collections-decisions.sql" ]; then
      clone "$PRE26" "$BASE" || { echo "SETUP FAIL: clone $PRE26"; exit 2; }
    fi
    docker cp "$patch" tally-pg:/tmp/pending.sql
    for pass in 1 2; do
      step "strict apply $(basename "$patch") (pass $pass)" \
        docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg \
        psql -U tally -d "$BASE" -v ON_ERROR_STOP=1 -q -o /dev/null -f /tmp/pending.sql
    done
  fi
done

battery() {  # $1 file
  # -23 r9 (Opus S2): the cash walks' plans depend on the statistics of the
  # emptied cash tables; autovacuum can leave them "pages present, 0 rows",
  # under which -23's 999-deep check takes over 20 minutes. VACUUM right
  # before each battery gives the state the timings were measured in.
  q "$BASE" -qc "VACUUM public.account_ledger, public.payments, public.customer_credits" &&
  docker cp "$1" tally-pg:/tmp/battery.sql && q "$BASE" -o /dev/null -f /tmp/battery.sql
}
for n in 09 10 11 12 13 14 16 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37; do
  step "battery v5.4.2-$n" battery "tests/v5.4.2-$n/battery-$n.sql"
done
# The batteries that act as tally_void, tally_seal, tally_close or tally_dispute,
# again with every plan generic: a trigger that names a table its caller may not
# read is refused under a generic plan and passes under a custom one, so without
# this it fails only when the planner happens to choose it (v5.4.2-36).
battery_generic() {  # $1 file
  q "$BASE" -qc "VACUUM public.account_ledger, public.payments, public.customer_credits" &&
  docker cp "$1" tally-pg:/tmp/battery.sql &&
  docker exec -i -e PGOPTIONS="-c plan_cache_mode=force_generic_plan" tally-pg psql -U tally -d "$BASE" -v ON_ERROR_STOP=1 -q -At -o /dev/null -f /tmp/battery.sql
}
for n in 10 11 19 20 21 22 23 25 26 34 35 37; do
  step "battery v5.4.2-$n, generic plans" battery_generic "tests/v5.4.2-$n/battery-$n.sql"
done
# -36: random families of bills against -35's own body; replaces a function, so it runs in one transaction, rolled back.
step "random families v5.4.2-36" battery tests/v5.4.2-36/chains-36.sql
step "battery v5.4.2-17" tests/v5.4.2-17/run-battery-17.sh "$BASE"
step "battery v5.4.2-18" tests/v5.4.2-18/run-battery-18.sh "$BASE"
# The migration runs on a PRE-18 base. -18 is mirrored, so `tally` is post-18 and this is skipped; to run it,
# restore a pre-18 base first (a database built from the -17 tu.sql), then: python3 tests/v5.4.2-18/migration-18.py <base>.
if [ "$(q tally -c "SELECT to_regclass('public.backbilling_rule_window_terms') IS NOT NULL")" = "t" ]; then
  step "migration v5.4.2-18" python3 tests/v5.4.2-18/migration-18.py tally
fi
step "battery v5.4.2-15" tests/v5.4.2-15/run-battery-15r.sh "$BASE"
# The migration runs on a PRE-15 base (the -18 build). -15 is mirrored, so `tally` already has deposit_rules and this is
# skipped; to run it, restore a pre-15 base first (a database built from the -18 tu.sql), then:
# python3 tests/v5.4.2-15/migration-15r.py <base>.
if [ "$(q tally -c "SELECT to_regclass('public.deposit_rules') IS NULL")" = "t" ]; then
  step "migration v5.4.2-15" python3 tests/v5.4.2-15/migration-15r.py tally
fi
step "isolation v5.4.2-17" tests/v5.4.2-17/isolation-17.sh "$BASE" ci_iso17
step "races v5.4.2-17" tests/v5.4.2-17/races/rule-close-17.sh "$BASE" ci_race17
step "law files v5.4.2-17" tests/v5.4.2-17/lawfiles-17.sh "$BASE" ci_law17
cstep ci_r15 "races v5.4.2-15" bash tests/v5.4.2-15/races/due-mutex-15.sh ci_r15
cstep ci_e15 "evidence txn v5.4.2-15" bash tests/v5.4.2-15/evidence-txn-15.sh ci_e15
cstep ci_r16 "races v5.4.2-16" tests/v5.4.2-16/races/place-close-16.sh ci_r16
cstep ci_r19 "races v5.4.2-19" tests/v5.4.2-19/races/cycle-19.sh ci_r19
cstep ci_r20 "races and transactions v5.4.2-20" tests/v5.4.2-20/races/seal-20.sh ci_r20
cstep ci_r21 "races v5.4.2-21" tests/v5.4.2-21/races/labels-21.sh ci_r21
cstep ci_r28 "races v5.4.2-28" tests/v5.4.2-28/races/past-cycle-28.sh ci_r28
cstep ci_r30 "races v5.4.2-30" tests/v5.4.2-30/races/levy-30.sh ci_r30
cstep ci_r31 "races v5.4.2-31" tests/v5.4.2-31/races/franchise-31.sh ci_r31
step "preconditions v5.4.2-31" tests/v5.4.2-31/preconditions-31.sh
step "source check v5.4.2-29" tests/v5.4.2-29/source-check-29.sh
step "published figures v5.4.2-32" tests/v5.4.2-32/digests-32.sh
# The load's rules act when it applies: only while -32 is pending.
p32=$(q tally -c "SELECT $P32_PENDING" 2>&1)
case $p32 in t|f) ;; *) echo "SETUP FAIL: the -32 pending marker did not answer: $p32"; exit 2 ;; esac
if [ "$p32" = "t" ]; then
  step "load rules v5.4.2-32" tests/v5.4.2-32/load-rules-32.sh
fi
# The load's rules act when it applies, on a base without the counties: run
# only while -29 is pending (after the mirror, restore a pre-29 base to run it).
# The marker is checked as at the pending list: an answer other than t or f
# stops the run, it never skips the step (r3; review r2, Codex S2).
p29=$(q tally -c "SELECT $P29_PENDING" 2>&1)
case $p29 in t|f) ;; *) echo "SETUP FAIL: the -29 pending marker did not answer: $p29"; exit 2 ;; esac
if [ "$p29" = "t" ]; then
  step "load rules v5.4.2-29" tests/v5.4.2-29/reapply-29.sh
fi
cstep ci_r22 "races and recorded time v5.4.2-22" tests/v5.4.2-22/races/close-22.sh ci_r22
cstep ci_r23 "races v5.4.2-23" tests/v5.4.2-23/races/cash-23.sh ci_r23
cstep ci_r25 "races v5.4.2-25" bash tests/v5.4.2-25/races/disputes-25.sh ci_r25
cstep ci_r26 "races v5.4.2-26" bash tests/v5.4.2-26/races/collections-26.sh ci_r26
cstep ci_r27 "races v5.4.2-27" tests/v5.4.2-27/races/shortfall-27.sh ci_r27
cstep ci_r24 "races v5.4.2-24" tests/v5.4.2-24/races/suspense-24.sh ci_r24
cstep ci_r33 "races v5.4.2-33" bash tests/v5.4.2-33/races/enrollments-33.sh ci_r33
cstep ci_r34 "races v5.4.2-34" bash tests/v5.4.2-34/races/communications-34.sh ci_r34
cstep ci_r35 "races v5.4.2-35" bash tests/v5.4.2-35/races/lateness-35.sh ci_r35
cstep ci_r37 "races v5.4.2-37" bash tests/v5.4.2-37/races/disconnect-37.sh ci_r37
step "law format v5.4.2-25" env LAWC_DB="$BASE" "$LAWC_PYTHON" tests/v5.4.2-25/terms-25.py
step "law format v5.4.2-35" env LAWC_DB="$BASE" "$LAWC_PYTHON" tests/v5.4.2-35/terms-35.py
step "law format v5.4.2-37" env LAWC_DB="$BASE" "$LAWC_PYTHON" tests/v5.4.2-37/terms-37.py
# The migration runs on the base as it stood before -25 (PRE25, cloned in the pending loop); once -25 is
# mirrored the clone is never made and this is skipped.
if [ "$(q postgres -c "SELECT 1 FROM pg_database WHERE datname = '$PRE25'")" = "1" ]; then
  step "migration v5.4.2-25" python3 tests/v5.4.2-25/migration-25.py "$PRE25"
fi
# Likewise -26, on the base as it stood before -26 (PRE26).
if [ "$(q postgres -c "SELECT 1 FROM pg_database WHERE datname = '$PRE26'")" = "1" ]; then
  step "migration v5.4.2-26" python3 tests/v5.4.2-26/migration-26.py "$PRE26"
fi
cstep ci_e13 "evidence txn v5.4.2-13" tests/v5.4.2-13/evidence-txn-13.sh ci_e13
step "races v5.4.2-12" tests/v5.4.2-12/races/pointer-mutex-12.sh
step "tenant isolation invariants" q "$BASE" -c "SELECT public.assert_tenant_isolation_invariants()"
step "core role invariants" q "$BASE" -c "SELECT public.assert_core_role_invariants()"
step "seal role invariants" q "$BASE" -c "SELECT public.assert_seal_role_invariants()"
step "rule table invariants" q "$BASE" -c "SELECT public.assert_rule_table_invariants()"
step "retention invariants" q "$BASE" -c "SELECT public.assert_no_hard_delete_invariants()"
step "wave-1 guard invariants" q "$BASE" -c "SELECT public.assert_wave1_guard_invariants()"
step "periods guard invariants" q "$BASE" -c "SELECT public.assert_periods_guard_invariants()"
if [ "$(q "$BASE" -c "SELECT to_regprocedure('public.assert_cash_guard_invariants()') IS NOT NULL")" = "t" ]; then
  step "cash guard invariants" q "$BASE" -c "SELECT public.assert_cash_guard_invariants()"
fi
if [ "$(q "$BASE" -c "SELECT to_regprocedure('public.assert_dispute_guard_invariants()') IS NOT NULL")" = "t" ]; then
  step "dispute guard invariants" q "$BASE" -c "SELECT public.assert_dispute_guard_invariants()"
fi
if [ "$(q "$BASE" -c "SELECT to_regprocedure('public.assert_suspense_pledge_guard_invariants()') IS NOT NULL")" = "t" ]; then
  step "suspense and pledge guard invariants" q "$BASE" -c "SELECT public.assert_suspense_pledge_guard_invariants()"
fi

if [ "$(q "$BASE" -c "SELECT to_regprocedure('public.assert_enrollment_guard_invariants()') IS NOT NULL")" = "t" ]; then
  step "enrollment guard invariants" q "$BASE" -c "SELECT public.assert_enrollment_guard_invariants()"
fi
if [ "$(q "$BASE" -c "SELECT to_regprocedure('public.assert_lateness_guard_invariants()') IS NOT NULL")" = "t" ]; then
  step "lateness guard invariants" q "$BASE" -c "SELECT public.assert_lateness_guard_invariants()"
fi

printf '%s\n' "${results[@]}"
echo "ci: $([ $fail -eq 0 ] && echo 'all pass' || echo 'FAILURES')"
exit $fail

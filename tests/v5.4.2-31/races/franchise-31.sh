#!/usr/bin/env bash
# v5.4.2-31 races: a city's rows against a fee row naming it (the shapes of
# -30's R1, R2 and R5; the harness is races/levy-30.sh's).
#   R1  A records a fee row on a city and holds; B's close of the city (no
#       successor) waits on the place lock, then is refused at its commit.
#   R2  A closes a city and holds; B's fee row over the closed dates waits,
#       then re-reads the city's rows and is refused.
#   R3  A closes a city's row and adds its successor, and holds; B's fee row
#       waits, then is refused (40001): a row committed while it waited is never
#       trusted unlocked.
# Each leg checks that session B itself was seen waiting on a lock.
#   PASS | FAIL <leg> [waited|nowait:damage|<SQLSTATE>] | BROKEN <leg> | SEQUENTIAL <leg>
# All but PASS fail the run; setup failures exit 2.
# Runs against a THROWAWAY clone (it commits rows).
#   usage: franchise-31.sh <db>      (default: r31race);  franchise-31.sh selftest
set -uo pipefail
DB="${1:-r31race}"
PSQL=(docker exec -i tally-pg psql -U tally -d "$DB" -v ON_ERROR_STOP=1 -v VERBOSITY=verbose -q -At)

# verdict(): $1 leg, $2 0 when the result is the right one, $3 what it proves,
# $4 SQL that is true when the damage is in the database (asked only when B
# committed on a wrong result).
verdict() {
local how=nowait state dmg
[ "$WAITED" -eq 1 ] && how=waited
if [ "${AST:-0}" -ne 0 ]; then echo "BROKEN $1: session A itself failed: $(cat "$A_OUT")"; fail=1; return; fi
if [ "$2" -eq 0 ]; then
  if [ "$WAITED" -eq 1 ]; then echo "PASS $1: $3"; else echo "SEQUENTIAL $1: right, but the second session was never seen waiting"; fail=1; fi
  return
fi
fail=1
if [ "$BST" -eq 0 ]; then
  dmg=$(ask "$4")
  if [ "$dmg" = t ]; then echo "FAIL $1 [$how:damage]: session B committed"; else echo "BROKEN $1: session B committed, no damage read back ($dmg): $OUT"; fi
elif [ "$BST" -eq 3 ]; then
  state=$(grep -m1 -oE 'ERROR:  [0-9A-Z]{5}' <<<"$OUT" | cut -c9-)
  if [ -n "$state" ]; then echo "FAIL $1 [$how:$state]: $OUT"; else echo "BROKEN $1: session B failed with no SQLSTATE: $OUT"; fi
else echo "BROKEN $1: session B itself failed (exit $BST): $OUT"; fi
}
ask() { "${PSQL[@]}" -c "SELECT $1" 2>&1; }
# refused(): session B failed with SQLSTATE $1 and a message holding $2.
refused() { [ "$BST" -eq 3 ] && grep -q "ERROR:  $1" <<<"$OUT" && grep -q "$2" <<<"$OUT"; }


if [ "$DB" = selftest ]; then
  bad=0; fail=0; A_OUT=/dev/null; DMG=t
  ask() { echo "$DMG"; }
  want() { local got; got=$(eval "$2" | cut -d: -f1-2 | sed -E 's/\].*/]/'); case $got in "$1"*) ;; *) echo "SELFTEST: wanted $1, got: $got"; bad=1 ;; esac; }
  for w in 0 1; do
    WAITED=$w; how=nowait; [ $w -eq 1 ] && how=waited
    AST=0 BST=3 OUT='ERROR:  57014: canceling statement due to statement timeout'; want "FAIL R1 [$how:57014]" "verdict R1 1 x true"
    BST=0 OUT=; DMG=t; want "FAIL R1 [$how:damage]" "verdict R1 1 x true"
    DMG=f; want "BROKEN R1" "verdict R1 1 x true"
    BST=2 OUT='connection to server was lost'; want "BROKEN R1" "verdict R1 1 x true"
    AST=2 BST=0; want "BROKEN R1" "verdict R1 0 x true"
  done
  AST=0 BST=3 WAITED=0 OUT='ERROR:  40001: x'; want "SEQUENTIAL R3" "verdict R3 0 x true"
  WAITED=1; want "PASS R3" "verdict R3 0 x true"
  [ $bad -eq 0 ] && echo "franchise-31 selftest: all pass"
  exit $bad
fi

T=00000000-0000-4000-8000-0000003100f9
U=00000000-0000-4000-8000-0000003100f8
PA=00000000-0000-4000-8000-0000003100fa
PB=00000000-0000-4000-8000-0000003100fb
PC=00000000-0000-4000-8000-0000003100fc
PC2=00000000-0000-4000-8000-0000003100fd
APP="SET LOCAL app.user_id = '$U'; SET ROLE tally_app;"
TERMS='{"charged": "percent", "rate_percent": 2, "base": "gas_sales", "excluded_rate_items": [], "exempt_programs": [], "reference_date": "period_end", "source_kind": "ordinance", "citation": "Race Ord. 1"}'
fee() {  # $1 city code: a residential fee row from 2026-01-01, open
echo "INSERT INTO public.franchise_fee_tariffs (tenant_id, state_code, service_type, system_kind, place_kind, place_code, customer_type, effective_from,
        tariff_reference, terms_kind, terms_version, terms_source)
      VALUES ('$T', 'TX', 'gas', 'distribution', 'municipality', '$1', 'residential', DATE '2026-01-01', 'Race tariff', 'franchise_fee', 1, '$TERMS');"
}
[ "$(ask "to_regclass('public.franchise_fee_tariffs') IS NOT NULL")" = t ] || { echo "SETUP FAIL: $DB has no franchise_fee_tariffs (apply v5.4.2-31 first)"; exit 2; }
"${PSQL[@]}" >/dev/null <<SQL || { echo "SETUP FAIL: fixtures"; exit 2; }
INSERT INTO public.tenants (id, name, slug) VALUES ('$T', 'Race31', 'race31-$RANDOM$RANDOM');
INSERT INTO public.users (id, tenant_id, display_name, email, role) VALUES ('$U', '$T', 'Op', 'op$RANDOM@race31.test', 'operator');
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT v.id, 'municipality', 'TX', v.code, v.code, s.id, DATE '1950-01-01', 'race fixture'
  FROM (VALUES ('$PA'::uuid, 'R31-A'), ('$PB'::uuid, 'R31-B'), ('$PC'::uuid, 'R31-C')) v(id, code),
       (SELECT id FROM public.places WHERE kind_code = 'state' AND place_code = 'TX' AND effective_to IS NULL) s;
SQL

fail=0
A_OUT=$(mktemp); B_OUT=$(mktemp); trap 'rm -f "$A_OUT" "$B_OUT"' EXIT
waiting() {
docker exec -i tally-pg psql -U tally -d "$DB" -At -c "SELECT count(*) FROM pg_stat_activity WHERE datname = current_database() AND application_name = 'race31_b' AND wait_event_type = 'Lock'"
}
# two(): A's SQL holds 3s; B's SQL starts 1s later; B is sampled while A holds.
two() {  # $1 A's SQL, $2 B's SQL
"${PSQL[@]}" >"$A_OUT" 2>&1 <<SQL &
BEGIN;
$1
SELECT pg_sleep(3);
COMMIT;
SQL
APID=$!
sleep 1
"${PSQL[@]}" >"$B_OUT" 2>&1 <<SQL &
SET application_name = 'race31_b';
$2
SQL
BPID=$!
sample
wait $APID; AST=$?
wait $BPID; BST=$?
OUT=$(cat "$B_OUT")
}
# sample(): WAITED=1 once session B is seen waiting on a lock, within 1.5s.
sample() {
WAITED=0
for _ in 1 2 3 4 5 6 7 8 9 10; do
  if [ "$(waiting)" -ge 1 ]; then WAITED=1; return; fi
  sleep 0.1
done
}
# R1
two "$APP $(fee R31-A)" "UPDATE public.places SET effective_to = DATE '2026-06-01' WHERE id = '$PA';"
refused 23001 "a franchise fee row"; verdict R1 $? "a city closed while a fee row on it is in flight waits, then is refused at commit" "EXISTS (SELECT 1 FROM public.franchise_fee_tariffs WHERE place_code = 'R31-A' AND effective_to IS NULL) AND EXISTS (SELECT 1 FROM public.places WHERE id = '$PA' AND effective_to IS NOT NULL)"
# R2
two "UPDATE public.places SET effective_to = DATE '2026-06-01' WHERE id = '$PB';" "BEGIN; $APP $(fee R31-B) COMMIT;"
refused 23514 "in force over the whole"; verdict R2 $? "a fee row recorded while its city is being closed waits, then is refused" "EXISTS (SELECT 1 FROM public.franchise_fee_tariffs WHERE place_code = 'R31-B' AND effective_to IS NULL)"
# R3
two "UPDATE public.places SET effective_to = DATE '2026-07-01' WHERE id = '$PC';
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT '$PC2', 'municipality', 'TX', 'R31-C', 'R31-C (successor)', id, DATE '2026-07-01', 'race fixture'
  FROM public.places WHERE kind_code = 'state' AND place_code = 'TX' AND effective_to IS NULL;" "BEGIN; $APP $(fee R31-C) COMMIT;"
refused 40001 "changed while this waited"; verdict R3 $? "a fee row that waited on a city's row is refused when a successor was committed meanwhile (retry)" "EXISTS (SELECT 1 FROM public.franchise_fee_tariffs WHERE place_code = 'R31-C' AND effective_to IS NULL)"
exit $fail

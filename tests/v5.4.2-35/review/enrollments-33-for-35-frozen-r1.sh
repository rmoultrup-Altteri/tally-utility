#!/usr/bin/env bash
# v5.4.2-33: what one transaction cannot show — two writers on one
# enrollment, a renewal against an end of its predecessor, a plan's schedule
# against its activation, and the READ COMMITTED pin.
#   ER1  A activates a renewal (G2) of G1 and holds; B activates another
#        renewal (G3) of G1: waits on G1, then is refused (one active per type).
#   ER2  A activates a renewal (H2) of H1 and holds; B, a supervisor, ends H1:
#        waits on H1, then is refused (H1 is superseded, a final status) [S3].
#   ER2b A, a supervisor, ends J1 and holds; B activates a renewal (J2) of J1:
#        waits on J1 (r2: the predecessor is locked before the successor's
#        update takes the customer), then is admitted, and J1 stays canceled (S6).
#   ER2d r2 (Opus S1, Fable S3): A, a supervisor, locks L1 and holds, then
#        ends it; B activates a renewal (L2) of L1 meanwhile: B waits on L1
#        holding nothing A needs, so no deadlock; L1 canceled, L2 active.
#   ER2e r2: A withdraws a pending renewal (N2) and holds; B activates N2:
#        waits on N2, then is refused (canceled is final) [S3].
#   ER3  A adds an installment to a pending plan (P1) and holds; B activates
#        P1: waits on the plan, then is refused (the sum no longer matches) [P3b].
#   ER3b A activates a plan (P2) and holds; B changes an installment of P2:
#        waits on the plan, then is refused (frozen) [P3c].
#   ER4  A, a supervisor, ends K1 and holds; B records K1's completion: waits
#        on K1, then is refused (canceled is final) [S3].
#   ER5  an event under REPEATABLE READ is refused (25000: a guard that reads
#        other rows after a lock runs only under READ COMMITTED).
#   ER6  an installment written under REPEATABLE READ is refused (25000).
#   ER7  r2 (item 7): A retypes a pending plan (Q1) and holds; B links a hold
#        (QH) to Q1: waits on Q1 (FOR SHARE), then is refused [P6a].
#   ER7b r2: A links a hold (QH2) to a pending plan (Q2) and holds; B retypes
#        Q2: waits on Q2, then is refused [F2].
#   ER8  r2: a pending enrollment retyped under REPEATABLE READ is refused (25000).
#   ER7c r3 (Opus N3): A retypes a pending plan (Q3) and holds; B adds its
#        terms: waits on Q3, then is refused [P3d].
#   ER7d r3: A adds a pending plan's (Q4) terms and holds; B retypes Q4:
#        waits on Q4, then is refused [F2].
#   ER8b r3 (Fable S2): a hold linked to a plan under REPEATABLE READ is refused (25000).
# r2: the trigger fills an event's id; events are counted by enrollment and move.
# Harness (verdict, one, expect, waiting, two, readback, --selftest) carried
# from races/collections-26.sh (r5): every leg proves its outcome by a
# readback, a lock wait not seen is BROKEN, a FAIL names its damage.
# Setup failures exit 2. Runs against a THROWAWAY clone (it commits rows).
#   usage: enrollments-33.sh <db>      (default: r33)
#          enrollments-33.sh --selftest
set -uo pipefail
DB="${1:-r33}"
SELFTEST=0; [ "$DB" = --selftest ] && SELFTEST=1
PSQL=(docker exec -i tally-pg psql -U tally -d "$DB" -v ON_ERROR_STOP=1 -v VERBOSITY=verbose -q -At)
MON=(docker exec -i tally-pg psql -U tally -d "$DB" -At)

T=00000000-0000-4000-8000-0000000033f0
OP=00000000-0000-4000-8000-0000000033f1
SUP=00000000-0000-4000-8000-0000000033f2
C1=00000000-0000-4000-8000-0000000033c1
C2=00000000-0000-4000-8000-0000000033c2
C3=00000000-0000-4000-8000-0000000033c3
C4=00000000-0000-4000-8000-0000000033c4
C5=00000000-0000-4000-8000-0000000033c5
C6=00000000-0000-4000-8000-0000000033c6
G1=00000000-0000-4000-8000-0000000033a1; G2=00000000-0000-4000-8000-0000000033a2; G3=00000000-0000-4000-8000-0000000033a3
H1=00000000-0000-4000-8000-0000000033b1; H2=00000000-0000-4000-8000-0000000033b2
J1=00000000-0000-4000-8000-0000000033d1; J2=00000000-0000-4000-8000-0000000033d2
P1=00000000-0000-4000-8000-0000000033e1; P2=00000000-0000-4000-8000-0000000033e2
P2I1=00000000-0000-4000-8000-0000000033e3
K1=00000000-0000-4000-8000-0000000033e4
C7=00000000-0000-4000-8000-0000000033c7
C8=00000000-0000-4000-8000-0000000033c8
C9=00000000-0000-4000-8000-0000000033c9
CA=00000000-0000-4000-8000-0000000033ca
L1=00000000-0000-4000-8000-0000000033b3; L2=00000000-0000-4000-8000-0000000033b4
N1=00000000-0000-4000-8000-0000000033b5; N2=00000000-0000-4000-8000-0000000033b6
Q1=00000000-0000-4000-8000-0000000033b7; QH=00000000-0000-4000-8000-0000000033b8
Q2=00000000-0000-4000-8000-0000000033b9; QH2=00000000-0000-4000-8000-0000000033ba
Q3=00000000-0000-4000-8000-0000000033bb; Q4=00000000-0000-4000-8000-0000000033bc
Q5=00000000-0000-4000-8000-0000000033bd; QH5=00000000-0000-4000-8000-0000000033be
CB=00000000-0000-4000-8000-0000000033cb
CC=00000000-0000-4000-8000-0000000033cc
CD=00000000-0000-4000-8000-0000000033cd
A_OUT=$(mktemp); B_OUT=$(mktemp)
trap 'rm -f "$A_OUT" "$B_OUT" "$FAKE_NF"' EXIT
fail=0
TODAY="(now() AT TIME ZONE 'UTC')::date"
AS_SUP="SELECT set_config('app.user_id', '$SUP', true);"

enr() {  # $1 id, $2 customer, $3 type, $4 start (SQL), $5 end (SQL or NULL), $6 expiry, $7 supersedes (or NULL)
local sup="NULL"; [ "${7:-NULL}" != NULL ] && sup="'$7'"
echo "INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, effective_end_date, expiry_type, supersedes_enrollment_id) VALUES ('$1', '$T', '$2', '$3', $4, $5, '${6:-calendar}', $sup);"
}
ev() {  # $1 event id, $2 enrollment, $3 to, $4 effective (SQL), $5 evidence (or empty)
local evd="NULL"; [ -n "${5:-}" ] && evd="'$5'"
echo "INSERT INTO public.customer_program_enrollment_events (id, tenant_id, enrollment_id, to_status, effective_date, reason, evidence_ref) VALUES ('$1', '$T', '$2', '$3', $4, 'race33', $evd);"
}
act() {  # $1 event id, $2 enrollment: activate on its start date
ev "$1" "$2" active "(SELECT effective_start_date FROM public.customer_program_enrollments WHERE id = '$2')"
}
inst() {  # $1 id, $2 plan, $3 number, $4 due (SQL), $5 amount
echo "INSERT INTO public.payment_plan_installments (id, tenant_id, enrollment_id, installment_number, due_date, amount) VALUES ('$1', '$T', '$2', $3, $4, $5);"
}
terms() {  # $1 plan, $2 amount
echo "INSERT INTO public.payment_plan_terms (enrollment_id, tenant_id, covered_amount, current_bills_required, state_code, service_type, system_kind, customer_class, plan_rule_id, plan_tariff_id) VALUES ('$1', '$T', $2, true, 'TX', 'gas', 'distribution', 'residential', (SELECT r.id FROM public.payment_plan_rules r WHERE r.state_code = 'TX' AND r.service_type = 'gas' AND r.customer_class = 'residential' AND 'municipal' = ANY (r.owner_types) AND r.effective_to IS NULL), md5('tariff/R33')::uuid);"
}
evcount() {  # $1 enrollment, $2 the move (r2: the trigger chooses the event's id)
echo "SELECT count(*) FROM public.customer_program_enrollment_events WHERE enrollment_id = '$1' AND to_status = '$2'"
}


# psqlq: every producer's database call; --selftest answers from a script of
# literal outputs and exit statuses instead (FAKE_OUT, FAKE_ST: one per call).
# The call counter lives in a file: producers call psqlq inside $(...).
FAKE_OUT=(); FAKE_ST=(); FAKE_NF=$(mktemp)
fake_reset() { echo 0 >"$FAKE_NF"; }
psqlq() {
if [ "$SELFTEST" = 1 ]; then
  cat >/dev/null 2>&1 || true
  local n; n=$(cat "$FAKE_NF")
  local o="${FAKE_OUT[$n]-}" st="${FAKE_ST[$n]-1}"
  echo $((n + 1)) >"$FAKE_NF"
  printf '%s' "$o"; [ -n "$o" ] && echo
  return "$st"
fi
"${PSQL[@]}" "$@"
}
monq() {
if [ "$SELFTEST" = 1 ]; then psqlq "$@" </dev/null; return; fi
"${MON[@]}" "$@"
}

[ "$SELFTEST" = 1 ] || "${PSQL[@]}" >/dev/null <<SQL || { echo "SETUP FAIL: fixtures"; exit 2; }
BEGIN;
INSERT INTO public.tenants (id, name, slug) VALUES ('$T', 'Race33', 'race33');
-- v5.4.2-35 (R5): a plan is activated with its plan law and tariff rows.
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT md5('place/R33')::uuid, 'municipality', 'TX', 'TX-R33', 'Fixture city R33', s.id, DATE '2000-01-01', 'test fixture'
  FROM public.places s WHERE s.kind_code = 'state' AND s.state_code = 'TX';
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, owning_place_id, effective_from, evidence_reference, evidence_date)
VALUES ('$T', 'gas', 'distribution', 'TX', 'municipal', false, md5('place/R33')::uuid, DATE '2000-01-01', 'Fixture charter', DATE '2000-01-01');
INSERT INTO public.payment_plan_tariffs (id, tenant_id, state_code, service_type, system_kind, customer_class, effective_from, tariff_reference, terms_kind, terms_version, terms_source)
VALUES (md5('tariff/R33')::uuid, '$T', 'TX', 'gas', 'distribution', 'residential', DATE '2020-01-01', 'Fixture tariff', 'payment_plan_tariff', 1, '{"citation": "Battery tariff, payment plans", "breach": {"missed_installments": 1, "new_arrears": {"kind": "any"}, "late_current_bills": {"kind": "not_a_trigger"}}, "grace_days": 0, "on_breach": {"full_balance_due": true}, "one_time_penalty": {"kind": "none"}}');
INSERT INTO public.users (id, tenant_id, display_name, email, role) VALUES
  ('$OP', '$T', 'Op', 'op@race33.test', 'operator'), ('$SUP', '$T', 'Sup', 'sup@race33.test', 'tenant_admin');
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES
  ('$C1', '$T', 'R33-C1', 'residential'), ('$C2', '$T', 'R33-C2', 'residential'), ('$C3', '$T', 'R33-C3', 'residential'),
  ('$C4', '$T', 'R33-C4', 'residential'), ('$C5', '$T', 'R33-C5', 'residential'), ('$C6', '$T', 'R33-C6', 'residential'),
  ('$C7', '$T', 'R33-C7', 'residential'), ('$C8', '$T', 'R33-C8', 'residential'), ('$C9', '$T', 'R33-C9', 'residential'),
  ('$CA', '$T', 'R33-CA', 'residential'), ('$CB', '$T', 'R33-CB', 'residential'), ('$CC', '$T', 'R33-CC', 'residential'),
  ('$CD', '$T', 'R33-CD', 'residential');
SET LOCAL app.user_id = '$OP';
SET LOCAL ROLE tally_app;
$(enr $G1 $C1 elderly_disabled "$TODAY - 100" "$TODAY + 5")
$(act 00000000-0000-4000-8000-0000000033f3 $G1)
$(enr $G2 $C1 elderly_disabled "$TODAY" "$TODAY + 365" calendar $G1)
$(enr $G3 $C1 elderly_disabled "$TODAY" "$TODAY + 365" calendar $G1)
$(enr $H1 $C2 elderly_disabled "$TODAY - 100" "$TODAY + 5")
$(act 00000000-0000-4000-8000-0000000033f4 $H1)
$(enr $H2 $C2 elderly_disabled "$TODAY" "$TODAY + 365" calendar $H1)
$(enr $J1 $C3 elderly_disabled "$TODAY - 100" "$TODAY + 5")
$(act 00000000-0000-4000-8000-0000000033f5 $J1)
$(enr $J2 $C3 elderly_disabled "$TODAY" "$TODAY + 365" calendar $J1)
$(enr $P1 $C4 payment_arrangement "$TODAY" "$TODAY + 90")
$(terms $P1 200.00)
$(inst 00000000-0000-4000-8000-0000000033f6 $P1 1 "$TODAY + 30" 100.00)
$(inst 00000000-0000-4000-8000-0000000033f7 $P1 2 "$TODAY + 60" 100.00)
$(enr $P2 $C5 payment_arrangement "$TODAY" "$TODAY + 90")
$(terms $P2 100.00)
$(inst $P2I1 $P2 1 "$TODAY + 30" 100.00)
$(enr $K1 $C6 elderly_disabled "$TODAY - 10" "$TODAY + 50")
$(act 00000000-0000-4000-8000-0000000033f8 $K1)
$(enr $L1 $C7 elderly_disabled "$TODAY - 100" "$TODAY + 5")
$(act 00000000-0000-4000-8000-0000000033f9 $L1)
$(enr $L2 $C7 elderly_disabled "$TODAY" "$TODAY + 365" calendar $L1)
$(enr $N1 $C8 elderly_disabled "$TODAY - 100" "$TODAY + 5")
$(act 00000000-0000-4000-8000-0000000033fa $N1)
$(enr $N2 $C8 elderly_disabled "$TODAY" "$TODAY + 365" calendar $N1)
$(enr $Q1 $C9 payment_arrangement "$TODAY" NULL)
$(enr $QH $C9 medical_certificate "$TODAY" "$TODAY + 30")
$(enr $Q2 $CA payment_arrangement "$TODAY" NULL)
$(enr $QH2 $CA medical_certificate "$TODAY" "$TODAY + 30")
$(enr $Q3 $CB payment_arrangement "$TODAY" NULL)
$(enr $Q4 $CC payment_arrangement "$TODAY" NULL)
$(enr $Q5 $CD payment_arrangement "$TODAY" NULL)
$(enr $QH5 $CD medical_certificate "$TODAY" "$TODAY + 30")
COMMIT;
SQL

waiting() {  # 1: B seen blocked by A; 0: never seen; E: the monitor query itself failed every time (r5, Codex S1)
local n i ok=0 o
for i in 1 2 3 4 5 6 7 8 9 10; do
  if o=$(monq -c "SELECT pg_stat_clear_snapshot(); SELECT count(*) FROM pg_stat_activity b JOIN pg_stat_activity a ON a.datname = b.datname AND a.application_name = 'race33_a' WHERE b.datname = current_database() AND b.application_name = 'race33_b' AND a.pid = ANY (pg_blocking_pids(b.pid))" 2>/dev/null); then
    n=$(printf '%s\n' "$o" | tail -1)
    if [[ "$n" =~ ^[0-9]+$ ]]; then
      ok=1
      if [ "$n" -ge 1 ]; then echo 1; return; fi
    fi
  fi
  [ "$SELFTEST" = 1 ] || sleep 0.15
done
if [ "$ok" = 1 ]; then echo 0; else echo E; fi
}
AS_OP="SET LOCAL app.user_id = '$OP'; SET ROLE tally_app;"

two() {  # $1 A's statement, $2 B's statement, $3 B's isolation (optional, e.g. "ISOLATION LEVEL REPEATABLE READ")
"${PSQL[@]}" >"$A_OUT" 2>&1 <<SQL &
SET application_name = 'race33_a';
BEGIN;
$AS_OP
$1
SELECT pg_sleep(3);
COMMIT;
SQL
APID=$!
sleep 1
"${PSQL[@]}" >"$B_OUT" 2>&1 <<SQL &
SET application_name = 'race33_b';
BEGIN ${3:-};
$AS_OP
$2
COMMIT;
SQL
BPID=$!
sleep 1
WAITED=$(waiting)
wait $APID; AST=$?
wait $BPID; BST=$?
OUT=$(cat "$B_OUT")
}
readback() {  # $1 a query returning a count: prints it, or nothing when the call fails
local o
o=$(psqlq -c "$1" 2>/dev/null </dev/null) || return 1
[[ "$o" =~ ^[0-9]+$ ]] || return 1
echo "$o"
}
verdict() {  # $1 label, $2 want B to fail (1) or pass (0), $3 expected fragment when it fails, $4 a count query of B's row (required)
# r3 (Codex r2 S2, race-catch-names-its-damage): a FAIL carries its damage —
# B admitted where it must be refused, or refused by a guard (SQLSTATE class
# 23) where it must pass. Anything else (A failed, a timeout, a lost
# connection, a permission error, the lock monitor failing, or the right
# outcome with no wait seen) is BROKEN: not a catch. r5 (Codex r4 S1): every
# outcome is proved by reading B's row back — present (>= 1) where B passed,
# absent (0) where B was refused; a readback that fails is BROKEN.
local damage="" broken="" n
if [ -z "${4:-}" ]; then echo "BROKEN $1: no readback query given"; fail=1; return; fi
if [ "${AST:-0}" -ne 0 ]; then echo "BROKEN $1: session A itself failed: $(cat "$A_OUT" 2>/dev/null)"; fail=1; return; fi
if [ "${WAITED:-0}" = E ]; then echo "BROKEN $1: the lock monitor's query failed"; fail=1; return; fi
n=$(readback "$4") || { echo "BROKEN $1: B's row could not be read back"; fail=1; return; }
if [ "$2" = 1 ]; then
  if [ "$BST" -ne 0 ] && echo "$OUT" | grep -qF "$3"; then
    [ "$n" -eq 0 ] || damage="B was refused, yet $n row of it reads back"
  elif [ "$BST" -eq 0 ]; then
    if [ "$n" -ge 1 ]; then damage="B was admitted ($n row read back), not refused with '$3'"
    else broken="B succeeded and wrote nothing (a zero-row write is not an admission)"; fi
  else broken="B failed for another reason: $OUT"; fi
else
  if [ "$BST" -eq 0 ]; then
    [ "$n" -ge 1 ] || broken="B succeeded and wrote nothing"
  elif echo "$OUT" | grep -qE 'ERROR:  23[0-9A-Z]{3}'; then damage="B was refused by a guard: $OUT"
  else broken="B failed for another reason: $OUT"; fi
fi
if [ -n "$broken" ]; then echo "BROKEN $1: $broken"; fail=1; return; fi
if [ "${WAITED:-0}" != 1 ]; then
  if [ -n "$damage" ]; then echo "FAIL $1: no lock wait, and the damage: $damage"
  else echo "BROKEN $1: B was never seen waiting on a lock (outcome as expected: sequential, inconclusive)"; fi
  fail=1; return
fi
if [ -n "$damage" ]; then echo "FAIL $1: damage: $damage"; fail=1; else echo "PASS $1"; fi
}
expect() {  # $1 label, $2 a query, $3 expected (r4, Codex S1: a failed readback is BROKEN, not a value)
local got
if ! got=$(psqlq -c "$2" 2>&1 </dev/null); then echo "BROKEN $1: the readback failed: $got"; fail=1; return; fi
if [ "$got" = "$3" ]; then echo "PASS $1"; else echo "FAIL $1: got [$got], expected [$3]"; fail=1; fi
}
one() {  # $1 label, $2 SQL (one session), $3 expected fragment of its refusal, $4 a count query of the row it must not write
local st n
OUT=$(psqlq 2>&1 <<SQL
$2
SQL
); st=$?
if [ "$st" -ne 0 ] && echo "$OUT" | grep -qF "$3"; then
  # r5 (Codex S1): the refusal is proved by the row's absence too.
  n=$(readback "$4") || { echo "BROKEN $1: refused, and the row could not be read back"; fail=1; return; }
  if [ "$n" -eq 0 ]; then echo "PASS $1"; else echo "FAIL $1: damage: refused, yet $n row reads back"; fail=1; fi
  return
fi
if [ "$st" -eq 0 ]; then
  n=$(readback "$4") || { echo "BROKEN $1: admitted, and the row could not be read back"; fail=1; return; }
  if [ "$n" -ge 1 ]; then echo "FAIL $1: damage: admitted ($n row read back)"; else echo "BROKEN $1: admitted and wrote nothing"; fi
else echo "BROKEN $1: $OUT"; fi
fail=1
}

# --selftest (r5, Codex r4 S1): the producers themselves, fed literal psql
# outputs and exit statuses; each case names the verdict class it must print.
selftest() {
local bad=0 got want lab
st_case() {  # $1 label, $2 want (PASS|FAIL|BROKEN), then: the call to make
  lab=$1 want=$2; shift 2
  fail=0; fake_reset
  got=$("$@" | head -1 | cut -d' ' -f1)
  if [ "$got" = "$want" ]; then echo "ok   $lab: $got"; else echo "BAD  $lab: got [$got], want [$want]"; bad=1; fi
}
# verdict, a refusal leg
AST=0 WAITED=1
BST=2 OUT='psql: error: connection to server on socket "/var/run/postgresql/.s.PGSQL.5432" failed: FATAL:  database "r33" does not exist'
FAKE_OUT=(0) FAKE_ST=(0); st_case "verdict: B's connection fails (FATAL)" BROKEN verdict t 1 "[A12]" "q"
BST=1 OUT='psql: error: connection to server on socket failed: Connection refused'
FAKE_OUT=(0) FAKE_ST=(0); st_case "verdict: B's connection is refused" BROKEN verdict t 1 "[A12]" "q"
BST=0 OUT=''
FAKE_OUT=('') FAKE_ST=(2); st_case "verdict: B exit 0, its readback fails" BROKEN verdict t 1 "[A12]" "q"
FAKE_OUT=(0) FAKE_ST=(0); st_case "verdict: B exit 0, zero rows (a zero-row insert)" BROKEN verdict t 1 "[A12]" "q"
FAKE_OUT=(1) FAKE_ST=(0); st_case "verdict: B exit 0, its row reads back (real damage)" FAIL verdict t 1 "[A12]" "q"
BST=3 OUT='ERROR:  23514: bill line on bill x: ... [A12] (v5.4.2-26)'
FAKE_OUT=(0) FAKE_ST=(0); st_case "verdict: B refused as expected, nothing reads back" PASS verdict t 1 "[A12]" "q"
FAKE_OUT=('') FAKE_ST=(2); st_case "verdict: B refused as expected, the readback fails" BROKEN verdict t 1 "[A12]" "q"
FAKE_OUT=(0) FAKE_ST=(0); st_case "verdict: no readback query given" BROKEN verdict t 1 "[A12]"
BST=3 OUT='ERROR:  42501: permission denied for table invoice_line_items'
FAKE_OUT=(0) FAKE_ST=(0); st_case "verdict: B refused for another reason (permission)" BROKEN verdict t 1 "[A12]" "q"
BST=3 OUT='ERROR:  57014: canceling statement due to statement timeout'
FAKE_OUT=(0) FAKE_ST=(0); st_case "verdict: B timed out" BROKEN verdict t 1 "[A12]" "q"
BST=0 OUT='' WAITED=0
FAKE_OUT=(1) FAKE_ST=(0); st_case "verdict: damage with no wait seen is still a FAIL" FAIL verdict t 1 "[A12]" "q"
BST=3 OUT='ERROR:  23514: ... [A12]' WAITED=0
FAKE_OUT=(0) FAKE_ST=(0); st_case "verdict: the right refusal, never seen waiting" BROKEN verdict t 1 "[A12]" "q"
WAITED=E
FAKE_OUT=(0) FAKE_ST=(0); st_case "verdict: the lock monitor failed" BROKEN verdict t 1 "[A12]" "q"
WAITED=1 AST=1
FAKE_OUT=(0) FAKE_ST=(0); st_case "verdict: session A failed" BROKEN verdict t 1 "[A12]" "q"
AST=0
# verdict, a leg that must pass
BST=0 OUT=''
FAKE_OUT=(1) FAKE_ST=(0); st_case "verdict pass leg: B admitted, its row reads back" PASS verdict t 0 "" "q"
FAKE_OUT=(0) FAKE_ST=(0); st_case "verdict pass leg: B exit 0 and wrote nothing" BROKEN verdict t 0 "" "q"
BST=3 OUT='ERROR:  23514: ... [A14]'
FAKE_OUT=(0) FAKE_ST=(0); st_case "verdict pass leg: B refused by a guard (real damage)" FAIL verdict t 0 "" "q"
# one()
FAKE_OUT=('psql: error: connection to server failed: FATAL:  the database system is starting up' 0) FAKE_ST=(2 0)
st_case "one: the session's connection fails" BROKEN one t "BEGIN;" "25000" "q"
FAKE_OUT=('ERROR:  25000: a late-fee bill line runs only under READ COMMITTED' 0) FAKE_ST=(3 0)
st_case "one: refused as expected, nothing reads back" PASS one t "BEGIN;" "25000" "q"
FAKE_OUT=('ERROR:  25000: ...' '') FAKE_ST=(3 2)
st_case "one: refused as expected, the readback fails" BROKEN one t "BEGIN;" "25000" "q"
FAKE_OUT=('' 1) FAKE_ST=(0 0)
st_case "one: admitted, its row reads back (real damage)" FAIL one t "BEGIN;" "25000" "q"
FAKE_OUT=('' 0) FAKE_ST=(0 0)
st_case "one: admitted and wrote nothing" BROKEN one t "BEGIN;" "25000" "q"
# expect()
FAKE_OUT=('psql: error: FATAL:  terminating connection due to administrator command') FAKE_ST=(2)
st_case "expect: the readback fails" BROKEN expect t "q" "open/1"
FAKE_OUT=('open/1') FAKE_ST=(0); st_case "expect: the value matches" PASS expect t "q" "open/1"
FAKE_OUT=('cancelled/1') FAKE_ST=(0); st_case "expect: another value (real damage)" FAIL expect t "q" "open/1"
# waiting()
fake_reset; FAKE_OUT=('' '' '' '' '' '' '' '' '' '') FAKE_ST=(2 2 2 2 2 2 2 2 2 2)
got=$(waiting); [ "$got" = E ] && echo "ok   waiting: every monitor query fails: E" || { echo "BAD  waiting: monitor failing gave [$got]"; bad=1; }
fake_reset; FAKE_OUT=(0 0 0 0 0 0 0 0 0 0) FAKE_ST=(0 0 0 0 0 0 0 0 0 0)
got=$(waiting); [ "$got" = 0 ] && echo "ok   waiting: never blocked: 0" || { echo "BAD  waiting: never blocked gave [$got]"; bad=1; }
fake_reset; FAKE_OUT=('' 0 1) FAKE_ST=(2 0 0)
got=$(waiting); [ "$got" = 1 ] && echo "ok   waiting: blocked after a failed poll: 1" || { echo "BAD  waiting: blocked gave [$got]"; bad=1; }
[ "$bad" = 0 ] && echo "selftest: all cases pass" || echo "selftest: FAILED"
return $bad
}
if [ "$SELFTEST" = 1 ]; then selftest; exit $?; fi

# ER2d (r2, Opus S1, Fable S3), run first: without the lock order ER1 also
# changes (a different refusal), and its BROKEN would come first. A follows the lock order (the predecessor,
# then the customer, by its cancel); B's renewal must wait on the predecessor
# before it takes the customer, or the two deadlock.
two "$AS_SUP SELECT 1 FROM public.customer_program_enrollments WHERE id = '$L1' FOR UPDATE; SELECT pg_sleep(2); $(ev 00000000-0000-4000-8000-00000000330e $L1 canceled "$TODAY" 'letter 4')" \
    "$(act 00000000-0000-4000-8000-00000000330f $L2)"
if grep -q '40P01' "$A_OUT" || echo "$OUT" | grep -q '40P01'; then
  echo "FAIL ER2d a renewal while its predecessor is held and then ended: damage: deadlock ($(grep -h 'deadlock' "$A_OUT" <(echo "$OUT") | head -1))"; fail=1
else
  verdict "ER2d a renewal while its predecessor is held and then ended: waits on it, no deadlock, then is admitted" 0 "" "$(evcount $L2 active)"
  expect "ER2d2 … L1 canceled, L2 active" \
    "SELECT string_agg(status, '/' ORDER BY id) FROM public.customer_program_enrollments WHERE id IN ('$L1', '$L2')" \
    "canceled/active"
fi

# ER1
two "$(act 00000000-0000-4000-8000-000000003301 $G2)" "$(act 00000000-0000-4000-8000-000000003302 $G3)"
verdict "ER1 two renewals of one enrollment: the second waits on it, then is refused (one active per type)" 1 "idx_cpe_one_active_per_type" \
  "$(evcount $G3 active)"
expect "ER1b … G1 superseded once, G2 active, G3 pending" \
  "SELECT string_agg(status, '/' ORDER BY id) FROM public.customer_program_enrollments WHERE id IN ('$G1', '$G2', '$G3')" \
  "superseded/active/pending_application"

# ER2
two "$(act 00000000-0000-4000-8000-000000003303 $H2)" "$AS_SUP $(ev 00000000-0000-4000-8000-000000003304 $H1 canceled "$TODAY" 'letter 1')"
verdict "ER2 a supervisor ends an enrollment being renewed: waits, then is refused (superseded is final)" 1 "[S3]" \
  "$(evcount $H1 canceled)"

# ER2b
two "$AS_SUP $(ev 00000000-0000-4000-8000-000000003305 $J1 canceled "$TODAY" 'letter 2')" "$(act 00000000-0000-4000-8000-000000003306 $J2)"
verdict "ER2b a renewal of an enrollment being ended: waits on it, then is admitted" 0 "" \
  "$(evcount $J2 active)"
expect "ER2c … J1 stays canceled, J2 active" \
  "SELECT string_agg(status, '/' ORDER BY id) FROM public.customer_program_enrollments WHERE id IN ('$J1', '$J2')" \
  "canceled/active"

# ER2e (r2)
two "$(ev 00000000-0000-4000-8000-000000003310 $N2 canceled "$TODAY")" "$(act 00000000-0000-4000-8000-000000003311 $N2)"
verdict "ER2e a renewal activated while it is withdrawn: waits, then is refused (canceled is final)" 1 "[S3]" \
  "$(evcount $N2 active)"
expect "ER2e2 … N1 still active, N2 canceled" \
  "SELECT string_agg(status, '/' ORDER BY id) FROM public.customer_program_enrollments WHERE id IN ('$N1', '$N2')" \
  "active/canceled"

# ER3
two "$(inst 00000000-0000-4000-8000-000000003307 $P1 3 "$TODAY + 85" 50.00)" "$(act 00000000-0000-4000-8000-000000003308 $P1)"
verdict "ER3 a plan activated while an installment is added: waits, then is refused (the sum no longer matches)" 1 "[P3b]" \
  "$(evcount $P1 active)"

# ER3b
two "$(act 00000000-0000-4000-8000-000000003309 $P2)" "UPDATE public.payment_plan_installments SET amount = 90.00 WHERE id = '$P2I1';"
verdict "ER3b an installment changed while its plan is activated: waits, then is refused (frozen)" 1 "[P3c]" \
  "SELECT count(*) FROM public.payment_plan_installments WHERE id = '$P2I1' AND amount = 90.00"

# ER4
two "$AS_SUP $(ev 00000000-0000-4000-8000-00000000330a $K1 canceled "$TODAY" 'letter 3')" "$(ev 00000000-0000-4000-8000-00000000330b $K1 completed "$TODAY")"
verdict "ER4 a completion recorded while the enrollment is being ended: waits, then is refused (canceled is final)" 1 "[S3]" \
  "$(evcount $K1 completed)"

# ER5
one "ER5 an event under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
$(ev 00000000-0000-4000-8000-00000000330c $G3 canceled "$TODAY")
COMMIT;" "25000" "$(evcount $G3 canceled)"

# ER6
one "ER6 an installment written under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
$(inst 00000000-0000-4000-8000-00000000330d $P1 4 "$TODAY + 89" 1.00)
COMMIT;" "25000" "SELECT count(*) FROM public.payment_plan_installments WHERE id = '00000000-0000-4000-8000-00000000330d'"

# ER7 (r2 item 7)
two "UPDATE public.customer_program_enrollments SET program_type = 'budget_billing' WHERE id = '$Q1';" \
    "UPDATE public.customer_program_enrollments SET installment_agreement_id = '$Q1' WHERE id = '$QH';"
verdict "ER7 a hold linked to a plan being retyped: waits on the plan, then is refused" 1 "[P6a]" \
  "SELECT count(*) FROM public.customer_program_enrollments WHERE id = '$QH' AND installment_agreement_id = '$Q1'"

# ER7b (r2 item 7)
two "UPDATE public.customer_program_enrollments SET installment_agreement_id = '$Q2' WHERE id = '$QH2';" \
    "UPDATE public.customer_program_enrollments SET program_type = 'budget_billing' WHERE id = '$Q2';"
verdict "ER7b a plan retyped while a hold is linked to it: waits on it, then is refused" 1 "[F2]" \
  "SELECT count(*) FROM public.customer_program_enrollments WHERE id = '$Q2' AND program_type = 'budget_billing'"

# ER7c (r3, Opus N3)
two "UPDATE public.customer_program_enrollments SET program_type = 'budget_billing' WHERE id = '$Q3';" "$(terms $Q3 10.00)"
verdict "ER7c a plan's terms added while it is retyped: waits on the plan, then is refused" 1 "[P3d]" \
  "SELECT count(*) FROM public.payment_plan_terms WHERE enrollment_id = '$Q3'"

# ER7d (r3)
two "$(terms $Q4 10.00)" "UPDATE public.customer_program_enrollments SET program_type = 'budget_billing' WHERE id = '$Q4';"
verdict "ER7d a plan retyped while its terms are added: waits on it, then is refused" 1 "[F2]" \
  "SELECT count(*) FROM public.customer_program_enrollments WHERE id = '$Q4' AND program_type = 'budget_billing'"

# ER8b (r3, Fable S2)
one "ER8b a hold linked to a plan under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
UPDATE public.customer_program_enrollments SET installment_agreement_id = '$Q5' WHERE id = '$QH5';
COMMIT;" "25000" "SELECT count(*) FROM public.customer_program_enrollments WHERE id = '$QH5' AND installment_agreement_id = '$Q5'"

# ER8 (r2 item 7)
one "ER8 a pending enrollment retyped under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
UPDATE public.customer_program_enrollments SET program_type = 'other' WHERE id = '$QH';
COMMIT;" "25000" "SELECT count(*) FROM public.customer_program_enrollments WHERE id = '$QH' AND program_type = 'other'"

exit $fail

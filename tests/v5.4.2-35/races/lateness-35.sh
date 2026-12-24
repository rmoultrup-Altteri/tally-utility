#!/usr/bin/env bash
# v5.4.2-35: what one transaction cannot show — two writers on one rule, one
# calendar day, one delay request.
#   LR1  A closes the city's late-fee tariff on July 7 and holds; B decides a
#        late fee on a bill issued July 8, citing it: waits on the rule row,
#        then is refused (not in force on July 8).
#   LR1b A decides a late fee on a bill issued July 5, citing the shop tariff,
#        and holds; B closes that tariff on July 5: waits, then is refused
#        (a citing record needs it in force).
#   LR1c A decides a late fee on a bill issued July 3, citing the city's shop
#        law row, and holds; B closes that law row on July 3: waits, then is
#        refused.
#   LR2  A corrects a calendar day and holds; B corrects the same entry: waits,
#        then is refused (it names an entry already corrected) [R1c].
#   LR2b A enters a new closed day and holds; B enters the same day: waits,
#        then is refused (it names nothing) [R1c].
#   LR3  A ends a senior's delay and holds; B accepts proof on it: waits on the
#        request, then is refused (nothing after the end) [R2d].
#   LR3b A accepts proof and holds; B ends the delay: waits, then is admitted.
#   LR4  A activates a plan citing the plan tariff and holds; B closes that
#        tariff on the plan's first day: waits, then is refused.
#   LR5  a rule cited in a later transaction than its decision is refused [R4h].
#   LR6  a decision citing its rules, LR6b a calendar entry, and LR6c the end of
#        a delay, under REPEATABLE READ, are refused (25000).
#   LR7  A asks for a delay on July 20 and holds; B closes the due-date law on
#        July 20: waits, then is refused.
#   LR8  A accepts proof on a standing request and holds; B closes the due-date
#        law on August 3, the issue day of a bill it now covers: waits, then is
#        refused.
#   LR9  as LR8, where the later bill falls under a newer law row than the one in
#        force when the customer asked: that row's close waits too.
# The design's list had "a delay ended while a late fee is decided" and "a day
# corrected while a due date is read". Neither is a race the database referees:
# it checks which rule a fee cites, never its date (design L4), and a read is
# as known at an instant. What two writers can break is LR2, LR2b, LR3, LR3b.
# Harness (verdict, one, expect, waiting, two, readback, --selftest) carried
# from races/communications-34.sh: every leg proves its outcome by a readback,
# a lock wait not seen is BROKEN, a FAIL names its damage.
# Setup failures exit 2 (before the patch exists, this is where it fails).
# Runs against a THROWAWAY clone (it commits rows).
#   usage: lateness-35.sh <db>      (default: r35)
#          lateness-35.sh --selftest
set -uo pipefail
DB="${1:-r35}"
SELFTEST=0; [ "$DB" = --selftest ] && SELFTEST=1
PSQL=(docker exec -i tally-pg psql -U tally -d "$DB" -v ON_ERROR_STOP=1 -v VERBOSITY=verbose -q -At)
MON=(docker exec -i tally-pg psql -U tally -d "$DB" -At)

P=00000000-0000-4000-8000-0000000035
T=${P}f0; OP=${P}f1; PL=${P}f3
C1=${P}c1; C2=${P}c2; L1=${P}d1; L2=${P}d2
I1=${P}b1; I2=${P}b2; I3=${P}b3; I4=${P}b4
TR=${P}a1; TS=${P}a2; TP=${P}a3
W=${P}e1; H=${P}e2; H2=${P}e3; H3=${P}e4; H4=${P}e5; H5=${P}e6
Q1=${P}21; Q2=${P}22; E1=${P}23; E2=${P}24; E3=${P}25; E4=${P}26
D1=${P}31; D2=${P}32; D3=${P}33; D4=${P}34
X1=${P}41; X2=${P}42; X3=${P}43; X4=${P}44; X5=${P}45; X6=${P}46; X7=${P}47; X8=${P}48
EN=${P}51
I5=${P}b5; I6=${P}b6; Q3=${P}27; E5=${P}28; D5=${P}35; X9=${P}49; XA=${P}4a; D6=${P}36; XB=${P}4b; Q4=${P}2b; I7=${P}17; E7=${P}2a; LB=${P}5b; H6=${P}e7; E6=${P}29
A_OUT=$(mktemp); B_OUT=$(mktemp)
trap 'rm -f "$A_OUT" "$B_OUT" "$FAKE_NF"' EXIT
BILLFN="CREATE FUNCTION pg_temp.bill(p_id uuid, p_num text, p_customer uuid, p_loc uuid, p_date date) RETURNS void LANGUAGE plpgsql AS \$f\$
DECLARE i public.invoices%ROWTYPE;
BEGIN
  INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
  VALUES (p_id, '$T', p_num, p_customer, p_loc, p_date, '2026-07', DATE '2026-07-01', p_date - 1, p_date + 15, 60.00);
  INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class)
  VALUES ('$T', p_id, 0, 'gas', 'base_charge', 'Gas service', 60.00, 60.00, 'regulated');
  SELECT * INTO i FROM public.invoices WHERE id = p_id;
  INSERT INTO public.invoice_calculation_snapshots
    (tenant_id, invoice_id, billing_run_id, valid_at, recorded_at, snapshot_schema_version, formula_version,
     rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items)
  VALUES (i.tenant_id, i.id, i.billing_run_id, p_date - 1, now(), 'v1', 'race35',
     '{\"rate_schedule_id\":null,\"rate_schedule_version_id\":null,\"rate_schedule_code\":null,\"customer_type\":null,\"partial_period_policy\":null,\"items\":[]}',
     '{\"pga_factor\":null,\"btu_factor\":null,\"pressure_factor\":null,\"temperature_factor\":null,\"meter_multiplier\":null,\"factor_stack_intermediates\":{}}',
     '{\"applied\":false}', '{\"jurisdictions\":[],\"exemptions\":[],\"franchise_fees\":[]}', '{\"reads\":[]}',
     jsonb_build_object('customer_id', i.customer_id, 'customer_class', null, 'location_id', i.location_id, 'premise_zones', '{}'::jsonb),
     jsonb_build_object('period_start', i.period_start, 'period_end', i.period_end, 'days_in_period', i.period_end - i.period_start + 1, 'proration_policy', null),
     (SELECT coalesce(jsonb_agg(jsonb_build_object('invoice_line_item_id', l.id, 'charge_type', l.charge_type, 'amount', l.amount)), '[]'::jsonb)
        FROM public.invoice_line_items l WHERE l.invoice_id = i.id));
  UPDATE public.invoices SET status = 'pending' WHERE id = p_id;
END \$f\$;"
fail=0
TODAY="(now() AT TIME ZONE 'UTC')::date"

law() {  # $1 family table, $2 class: the city's Texas gas law row (SQL)
echo "(SELECT id FROM public.$1 WHERE state_code = 'TX' AND service_type = 'gas' AND customer_class = '$2' AND 'municipal' = ANY (owner_types) AND effective_to IS NULL)"
}
dec() {  # $1 id, $2 customer, $3 bill
echo "INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, evaluation_date, outcome, active_conditions, unevaluable_conditions, governing_condition, valid_until, inputs, inputs_fingerprint, calculated_by) VALUES ('$1', '$T', '$2', 'late_fee', '$3', DATE '2026-08-20', 'eligible', '{}'::text[], '{}'::text[], NULL, DATE '2026-09-20', '{\"race35\": true}', 'fp-$1', 'core race35');"
}
citel() {  # $1 id, $2 decision, $3 class: its law row
echo "INSERT INTO public.collections_decision_rules (id, tenant_id, decision_id, state_code, service_type, system_kind, customer_class, late_fee_rule_id) VALUES ('$1', '$T', '$2', 'TX', 'gas', 'distribution', '$3', $(law late_fee_rules "$3"));"
}
citet() {  # $1 id, $2 decision, $3 class, $4 tariff
echo "INSERT INTO public.collections_decision_rules (id, tenant_id, decision_id, state_code, service_type, system_kind, customer_class, late_fee_tariff_id) VALUES ('$1', '$T', '$2', 'TX', 'gas', 'distribution', '$3', '$4');"
}
day() {  # $1 id, $2 date, $3 the entry it corrects (or NULL)
local sup="NULL"; [ "${3:-NULL}" != NULL ] && sup="'$3'"
echo "INSERT INTO public.utility_calendar_days (id, tenant_id, calendar_date, is_business_day, is_staffed_day, reason, supersedes_id) VALUES ('$1', '$T', DATE '$2', false, false, 'race35 closure', $sup);"
}
event() {  # $1 id, $2 request, $3 proof_accepted|ended
echo "INSERT INTO public.due_date_delay_events (id, tenant_id, request_id, event_type, occurred_on, evidence_ref, reason) VALUES ('$1', '$T', '$2', '$3', DATE '2026-07-10', $([ "$3" = proof_accepted ] && echo "'licence seen'" || echo NULL), 'race35 reason');"
}
request() {  # $1 id, $2 bill
echo "INSERT INTO public.due_date_delay_requests (id, tenant_id, customer_id, location_id, invoice_id, scope, requested_on, state_code, service_type, system_kind, attests_residential, attests_entire_premises) VALUES ('$1', '$T', '$C1', '$L1', '$2', 'one_bill', DATE '2026-07-08', 'TX', 'gas', 'distribution', true, true);"
}
feetariff() {  # $1 id, $2 class
echo "INSERT INTO public.late_fee_tariffs (id, tenant_id, state_code, service_type, system_kind, customer_class, effective_from, tariff_reference, terms_kind, terms_version, terms_source) VALUES ('$1', '$T', 'TX', 'gas', 'distribution', '$2', DATE '2020-01-01', 'race35 tariff', 'late_fee_tariff', 1, '{\"citation\": \"race35\", \"charged\": \"yes\", \"type\": \"penalty\", \"amount\": {\"kind\": \"percent\", \"percent\": 5}, \"base\": {\"kind\": \"current_bill\"}, \"attaches\": {\"kind\": \"days_after_due\", \"days\": 1}, \"exempt_programs\": {\"codes\": []}}');"
}
close() {  # $1 table, $2 id, $3 date (SQL)
echo "UPDATE public.$1 SET effective_to = $3 WHERE id = '$2';"
}
cnt() {  # $1 table, $2 id
echo "SELECT count(*) FROM public.$1 WHERE id = '$2'"
}
closed() {  # $1 table, $2 id
echo "SELECT count(*) FROM public.$1 WHERE id = '$2' AND effective_to IS NOT NULL"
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
INSERT INTO public.tenants (id, name, slug, cutover_date) VALUES ('$T', 'Race35', 'race35', $TODAY);  -- still being set up: its fees may cover the bills above [R4j]
INSERT INTO public.users (id, tenant_id, display_name, email, role) VALUES ('$OP', '$T', 'Op', 'op@race35.test', 'operator');
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT '$PL', 'municipality', 'TX', 'TX-RACE35', 'Race City 35', s.id, DATE '2000-01-01', 'race-35 fixture' FROM public.places s WHERE s.kind_code = 'state' AND s.state_code = 'TX';
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, owning_place_id, effective_from, evidence_reference, evidence_date)
VALUES ('$T', 'gas', 'distribution', 'TX', 'municipal', false, '$PL', DATE '2000-01-01', 'Race charter', DATE '2000-01-01');
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES ('$C1', '$T', 'R35-C1', 'residential'), ('$C2', '$T', 'R35-C2', 'small_commercial');
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES
  ('$L1', '$T', '$C1', 'L1', '1 Main', 'Brenham', 'TX', '77833'), ('$L2', '$T', '$C2', 'L2', '2 Main', 'Brenham', 'TX', '77833');
$BILLFN
SELECT pg_temp.bill('$I1', 'R35-I1', '$C1', '$L1', DATE '2026-07-05'), pg_temp.bill('$I2', 'R35-I2', '$C2', '$L2', DATE '2026-07-05'), pg_temp.bill('$I3', 'R35-I3', '$C1', '$L1', DATE '2026-07-06'),
  pg_temp.bill('$I5', 'R35-I5', '$C1', '$L1', DATE '2026-08-03'), pg_temp.bill('$I6', 'R35-I6', '$C2', '$L2', DATE '2026-07-03');
COMMIT;
SQL
# --probe (used before the patch exists): the fixtures above need nothing of -35.
[ "${2:-}" = --probe ] && { echo "PASS probe: the fixtures load"; exit 0; }
[ "$SELFTEST" = 1 ] || "${PSQL[@]}" >/dev/null <<SQL || { echo "SETUP FAIL: the rules (is v5.4.2-35 applied?)"; exit 2; }
BEGIN;
SET LOCAL app.user_id = '$OP';
SET LOCAL ROLE tally_app;
$(feetariff $TR residential)
$(feetariff $TS small_commercial)
INSERT INTO public.payment_plan_tariffs (id, tenant_id, state_code, service_type, system_kind, customer_class, effective_from, tariff_reference, terms_kind, terms_version, terms_source)
VALUES ('$TP', '$T', 'TX', 'gas', 'distribution', 'residential', DATE '2020-01-01', 'race35 tariff', 'payment_plan_tariff', 1,
  '{"citation": "race35", "breach": {"missed_installments": 1, "new_arrears": {"kind": "any"}, "late_current_bills": {"kind": "not_a_trigger"}}, "grace_days": 0, "on_breach": {"full_balance_due": true}, "one_time_penalty": {"kind": "none"}}');
INSERT INTO public.utility_calendar_weeks (id, tenant_id, effective_from, business_days, staffed_days, reason) VALUES ('$W', '$T', DATE '2026-01-01', '{1,2,3,4,5}', '{1,2,3,4,5}', 'race35 hours');
$(day $H 2026-11-26)
$(request $Q1 $I1)
$(request $Q2 $I3)
INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, expiry_type) VALUES ('$EN', '$T', '$C1', 'payment_arrangement', $TODAY, 'calendar');
INSERT INTO public.payment_plan_terms (enrollment_id, tenant_id, covered_amount, current_bills_required, state_code, service_type, system_kind, customer_class, plan_rule_id, plan_tariff_id) VALUES ('$EN', '$T', 100.00, true, 'TX', 'gas', 'distribution', 'residential', $(law payment_plan_rules residential), '$TP');
INSERT INTO public.payment_plan_installments (tenant_id, enrollment_id, installment_number, due_date, amount) VALUES ('$T', '$EN', 1, $TODAY + 30, 100.00);
$(dec $D3 $C1 $I3)
$(citel $X5 $D3 residential) $(citet $X6 $D3 residential $TR)
$(dec $D6 $C1 $I1 | sed "s/'eligible', '{}'::text\[\], '{}'::text\[\], NULL, DATE '2026-09-20'/'unevaluable', '{}'::text[], '{no_rule_in_force}'::text[], NULL, NULL/")
$(citel $XB $D6 residential)
COMMIT;
SQL

waiting() {  # 1: B seen blocked by A; 0: never seen; E: the monitor query itself failed every time (r5, Codex S1)
local n i ok=0 o
for i in 1 2 3 4 5 6 7 8 9 10; do
  if o=$(monq -c "SELECT pg_stat_clear_snapshot(); SELECT count(*) FROM pg_stat_activity b JOIN pg_stat_activity a ON a.datname = b.datname AND a.application_name = 'race35_a' WHERE b.datname = current_database() AND b.application_name = 'race35_b' AND a.pid = ANY (pg_blocking_pids(b.pid))" 2>/dev/null); then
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
SET application_name = 'race35_a';
BEGIN;
$AS_OP
$1
SELECT pg_sleep(3);
COMMIT;
SQL
APID=$!
# r5 (Opus r4 N1): B starts only once A holds its locks and sleeps; on a busy
# machine a fixed second let B go first, and a right outcome read as damage.
local i
HELD=0
for i in $(seq 1 60); do
  [ "$(monq -c "SELECT count(*) FROM pg_stat_activity WHERE datname = current_database() AND application_name = 'race35_a' AND wait_event = 'PgSleep'" 2>/dev/null)" = 1 ] && { HELD=1; break; }
  kill -0 "$APID" 2>/dev/null || break
  sleep 0.1
done
"${PSQL[@]}" >"$B_OUT" 2>&1 <<SQL &
SET application_name = 'race35_b';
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
if [ "${HELD:-1}" = 0 ]; then echo "BROKEN $1: session A was never seen holding its locks, so the order is unknown"; fail=1; return; fi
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

seqleg() {  # $1 label, $2 SQL (one session, its own transactions), $3 the fragment of the regression's refusal, $4 readback query, $5 expected
# r3 (Codex S2): only the named regression's refusal is a FAIL; any other
# failure (connection, timeout, permission, an unrelated guard) is BROKEN.
local st got
OUT=$(psqlq 2>&1 <<SQL
$2
SQL
); st=$?
if [ "$st" -ne 0 ]; then
  if echo "$OUT" | grep -qF "$3"; then echo "FAIL $1: damage: refused: $OUT"; else echo "BROKEN $1: $OUT"; fi
  fail=1; return
fi
if ! got=$(psqlq -c "$4" 2>&1 </dev/null); then echo "BROKEN $1: the readback failed: $got"; fail=1; return; fi
if [ "$got" = "$5" ]; then echo "PASS $1"; else echo "FAIL $1: got [$got], expected [$5]"; fail=1; fi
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
HELD=0; FAKE_OUT=(1) FAKE_ST=(0); st_case "verdict: A never seen holding its locks" BROKEN verdict t 1 "[A12]" "q"; HELD=1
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
# seqleg() (r3)
FAKE_OUT=('ERROR:  23514: dunning event: decision x is superseded [A4]') FAKE_ST=(3); st_case "seqleg: the regression's refusal" FAIL seqleg t "q" "is superseded" "r" "1"
FAKE_OUT=('psql: error: connection to server failed: Connection refused') FAKE_ST=(2); st_case "seqleg: the connection fails" BROKEN seqleg t "q" "is superseded" "r" "1"
FAKE_OUT=('ERROR:  57014: canceling statement due to statement timeout') FAKE_ST=(3); st_case "seqleg: a timeout" BROKEN seqleg t "q" "is superseded" "r" "1"
FAKE_OUT=('ERROR:  23514: communication: ... [L2b]') FAKE_ST=(3); st_case "seqleg: an unrelated guard" BROKEN seqleg t "q" "is superseded" "r" "1"
FAKE_OUT=('' 1) FAKE_ST=(0 0); st_case "seqleg: admitted, its row reads back" PASS seqleg t "q" "is superseded" "r" "1"
FAKE_OUT=('' 0) FAKE_ST=(0 0); st_case "seqleg: admitted, nothing reads back" FAIL seqleg t "q" "is superseded" "r" "1"
FAKE_OUT=('' '') FAKE_ST=(0 2); st_case "seqleg: the readback fails" BROKEN seqleg t "q" "is superseded" "r" "1"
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

# LR1b first: LR1 closes the residential tariff, this one the shop's.
two "$(dec $D5 $C2 $I6) $(citel $X9 $D5 small_commercial) $(citet $XA $D5 small_commercial $TS)" "RESET ROLE; UPDATE public.late_fee_rules SET effective_to = DATE '2026-07-03' WHERE id = $(law late_fee_rules small_commercial);"
verdict "LR1c a law row closed while a decision cites it: the close waits, then is refused" 1 "cannot close on" "SELECT 1 - count(*) FROM public.late_fee_rules WHERE id = $(law late_fee_rules small_commercial)"
two "$(dec $D2 $C2 $I2) $(citel $X3 $D2 small_commercial) $(citet $X4 $D2 small_commercial $TS)" "$(close late_fee_tariffs $TS "DATE '2026-07-05'")"
verdict "LR1b a tariff closed while a decision cites it: the close waits, then is refused" 1 "cannot close on" "$(closed late_fee_tariffs $TS)"

# LR1: bill I3, issued July 6, already cites the residential tariff, so A may close it on July 7 at the
# earliest; B's bill is therefore a new one, issued July 8.
"${PSQL[@]}" >/dev/null <<SQL || { echo "SETUP FAIL: bill I4"; exit 2; }
BEGIN;
$BILLFN
SELECT pg_temp.bill('$I4', 'R35-I4', '$C1', '$L1', DATE '2026-07-08');
COMMIT;
SQL
two "$(close late_fee_tariffs $TR "DATE '2026-07-07'")" "$(dec $D1 $C1 $I4) $(citel $X1 $D1 residential) $(citet $X2 $D1 residential $TR)"
verdict "LR1 a late fee citing a tariff being closed: waits on the rule, then is refused (not in force on the issue day)" 1 "is not in force on 2026-07-08" "$(cnt collections_decisions $D1)"

# LR2, LR2b
two "$(day $H2 2026-11-26 $H)" "$(day $H3 2026-11-26 $H)"
verdict "LR2 one calendar entry corrected twice at once: the second waits, then is refused" 1 "[R1c]" "$(cnt utility_calendar_days $H3)"
two "$(day $H4 2026-12-24)" "$(day $H5 2026-12-24)"
verdict "LR2b one new day entered twice at once: the second waits, then is refused" 1 "[R1c]" "$(cnt utility_calendar_days $H5)"

# LR3, LR3b
two "$(event $E1 $Q1 ended)" "$(event $E2 $Q1 proof_accepted)"
verdict "LR3 proof accepted while the delay is being ended: waits, then is refused" 1 "[R2d]" "$(cnt due_date_delay_events $E2)"
two "$(event $E3 $Q2 proof_accepted)" "$(event $E4 $Q2 ended)"
verdict "LR3b a delay ended while its proof is being accepted: waits, then is admitted" 0 "" "$(cnt due_date_delay_events $E4)"

# LR4
two "INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason) VALUES ('$T', '$EN', 'active', $TODAY, 'race35 signed');" \
    "$(close payment_plan_tariffs $TP "$TODAY")"
verdict "LR4 a plan tariff closed on the first day of a plan being activated under it: waits, then is refused" 1 "cannot close on" "$(closed payment_plan_tariffs $TP)"

# LR7, LR8
two "INSERT INTO public.due_date_delay_requests (id, tenant_id, customer_id, location_id, invoice_id, scope, requested_on, state_code, service_type, system_kind, attests_residential, attests_entire_premises) VALUES ('$Q3', '$T', '$C1', '$L1', '$I1', 'this_and_later', DATE '2026-07-20', 'TX', 'gas', 'distribution', true, true);" \
    "RESET ROLE; UPDATE public.payment_due_rules SET effective_to = DATE '2026-07-20' WHERE id = $(law payment_due_rules residential);"
verdict "LR7 the due-date law closed while a delay is asked for under it: the close waits, then is refused" 1 "cannot close on" "SELECT 1 - count(*) FROM public.payment_due_rules WHERE id = $(law payment_due_rules residential)"
two "$(event $E5 $Q3 proof_accepted | sed "s/2026-07-10/2026-07-20/")" \
    "RESET ROLE; UPDATE public.payment_due_rules SET effective_to = DATE '2026-08-03' WHERE id = $(law payment_due_rules residential);"
verdict "LR8 the due-date law closed on the day of a bill a proof now covers: the close waits, then is refused" 1 "cannot close on" "SELECT 1 - count(*) FROM public.payment_due_rules WHERE id = $(law payment_due_rules residential)"

# LR9: the law changed on August 10, between the request (July 20) and a later bill (August 20): accepted proof holds
# the later bill's row too, not only the one in force when the customer asked. C2 has no other request.
"${PSQL[@]}" >/dev/null <<SQL || { echo "SETUP FAIL: the second law row"; exit 2; }
BEGIN;
UPDATE public.payment_due_rules SET effective_to = DATE '2026-08-10' WHERE id = $(law payment_due_rules residential);
INSERT INTO public.payment_due_rules (id, state_code, service_type, owner_types, system_kinds, commission_jurisdiction, customer_class, effective_from, source_note, terms_kind, terms_version, terms_source)
SELECT '$LB', state_code, service_type, owner_types, system_kinds, commission_jurisdiction, customer_class, DATE '2026-08-10', source_note, terms_kind, terms_version, terms_source
  FROM public.payment_due_rules WHERE state_code = 'TX' AND service_type = 'gas' AND customer_class = 'residential' AND 'municipal' = ANY (owner_types);
$BILLFN
SELECT pg_temp.bill('$I7', 'R35-I7', '$C2', '$L2', DATE '2026-08-20');
$AS_OP
INSERT INTO public.due_date_delay_requests (id, tenant_id, customer_id, location_id, invoice_id, scope, requested_on, state_code, service_type, system_kind, attests_residential, attests_entire_premises)
VALUES ('$Q4', '$T', '$C2', '$L2', '$I2', 'this_and_later', DATE '2026-07-20', 'TX', 'gas', 'distribution', true, true);
COMMIT;
SQL
two "$(event $E7 $Q4 proof_accepted | sed "s/2026-07-10/2026-07-20/")" "RESET ROLE; UPDATE public.payment_due_rules SET effective_to = DATE '2026-08-15' WHERE id = '$LB';"
verdict "LR9 the law row a later bill reads, closed while proof is accepted: the close waits, then is refused" 1 "cannot close on" "SELECT count(*) FROM public.payment_due_rules WHERE id = '$LB' AND effective_to IS NOT NULL"

# LR5: D6 committed at setup, unevaluable, citing its law only; the tariff added later comes too late (no key or commit check stands behind [R4h] here).
one "LR5 a rule cited after its decision was committed" "BEGIN; $AS_OP INSERT INTO public.collections_decision_rules (id, tenant_id, decision_id, state_code, service_type, system_kind, customer_class, late_fee_tariff_id) VALUES ('$X7', '$T', '$D6', 'TX', 'gas', 'distribution', 'residential', '$TR'); COMMIT;" "[R4h]" "$(cnt collections_decision_rules $X7)"
# LR6
one "LR6 rules cited under REPEATABLE READ" "BEGIN ISOLATION LEVEL REPEATABLE READ; $AS_OP $(dec $D4 $C1 $I5) $(citel $X8 $D4 residential) COMMIT;" "25000" "$(cnt collections_decision_rules $X8)"
one "LR6b a calendar entry under REPEATABLE READ" "BEGIN ISOLATION LEVEL REPEATABLE READ; $AS_OP $(day $H6 2026-12-25) COMMIT;" "25000" "$(cnt utility_calendar_days $H6)"
one "LR6c a delay ended under REPEATABLE READ" "BEGIN ISOLATION LEVEL REPEATABLE READ; $AS_OP $(event $E6 $Q3 ended | sed "s/2026-07-10/2026-07-21/") COMMIT;" "25000" "$(cnt due_date_delay_events $E6)"

[ "$fail" = 0 ] && echo "races 35: all legs pass"
exit $fail

#!/usr/bin/env bash
# v5.4.2-37: what one transaction cannot show — two writers on one rule, one
# weather reading, one exemption.
#   DR1  A orders a shop's cut-off citing the shops' rule and holds; B closes that
#        rule on the same day: waits, then is refused (a citing record needs it).
#   DR2  A closes the large customers' rule as of today and holds; B orders a
#        cut-off citing it: waits, then is refused (not in force) [R1d].
#   DR3  A corrects yesterday's high and holds; B records a cut-off resting on the
#        old reading: waits, then is refused [R5b].
#   DR4  A corrects that reading and holds; B corrects the same one: waits, then is
#        refused (it names an entry already corrected) [R5d].
#   DR5  A ends the utility's Spanish-notice exemption as of 30 days ago and holds;
#        B records a cut-off resting on an English notice sent 12 days ago: waits,
#        then is refused [R2e].
#   DR5b A records that cut-off under an open exemption and holds; B ends the
#        exemption as of 30 days ago: waits, then is refused [R8a].
#   DR6  A activates a medical hold granted under the homes' rule and holds; B
#        closes that rule today: waits, then is refused.
#   DR7  rules, and DR7b notices, cited in a later transaction than their decision
#        are refused [R1g].
#   DR8  a decision citing its rules under REPEATABLE READ is refused (25000).
#   DR9  two cut-offs of one meter, decided on one notice before either visit: A
#        records its crew's visit and holds; B records the other's: waits, then is
#        refused [R2m].
#   DR10 a pledge withdrawn while the utility accepts it as enough: the acceptance
#        waits, then is refused [R7c].
# The design's list also had "a pledge received while an execution is recorded".
# The database does not referee that: whether a pledge protects is the core's to
# judge, and a new decision that finds one supersedes the old (-26's races).
# Harness carried from races/lateness-35.sh: every leg proves its outcome by a
# readback, a lock wait not seen is BROKEN, a FAIL names its damage.
# Setup failures exit 2 (before the patch exists, this is where it fails).
# Runs against a THROWAWAY clone (it commits rows).
#   usage: disconnect-37.sh <db> [--probe]      (default: r37)
#          disconnect-37.sh --selftest
set -uo pipefail
DB="${1:-r37}"
SELFTEST=0; [ "$DB" = --selftest ] && SELFTEST=1
PSQL=(docker exec -i tally-pg psql -U tally -d "$DB" -v ON_ERROR_STOP=1 -v VERBOSITY=verbose -q -At)
MON=(docker exec -i tally-pg psql -U tally -d "$DB" -At)

P=00000000-0000-4000-8000-0000000037
T=${P}f0; OP=${P}f1; SUP=${P}f2; PL=${P}f3
C1=${P}c1; C2=${P}c2; C3=${P}c3; L1=${P}d1; L2=${P}d2; L3=${P}d3; M1=${P}e1; M2=${P}e2; M3=${P}e3
I1=${P}b1; I2=${P}b2; I3=${P}b3; TR=${P}a1; TS=${P}a2; TO=${P}a3
TP=${P}11; TV=${P}12; TA=${P}13; N1=${P}21; N2=${P}22; N3=${P}23; DN1=${P}31; DN2=${P}32; DN3=${P}33
R1=${P}41; R2=${P}42; R3=${P}43; R4=${P}44; F1=${P}45; X1=${P}51; X2=${P}52; EN=${P}61
D1=${P}71; D2=${P}72; D3=${P}73; D4=${P}74; D5=${P}75; D6=${P}76; D7=${P}77
C4=${P}c4; L4=${P}d4; M4=${P}e4; I4=${P}b4; N4=${P}24; DN4=${P}34; RF4=${P}46; O1=${P}81; O2=${P}82; E1=${P}83; E2=${P}84; S1=${P}91; S2=${P}92; AG=${P}a6; PLG=${P}a5
A_OUT=$(mktemp); B_OUT=$(mktemp)
trap 'rm -f "$A_OUT" "$B_OUT" "$FAKE_NF"' EXIT
BILLFN="CREATE FUNCTION pg_temp.bill(p_id uuid, p_num text, p_customer uuid, p_loc uuid, p_date date) RETURNS void LANGUAGE plpgsql AS \$f\$
DECLARE i public.invoices%ROWTYPE;
BEGIN
  INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
  VALUES (p_id, '$T', p_num, p_customer, p_loc, p_date, to_char(p_date - 1, 'YYYY-MM'), date_trunc('month', p_date - 1)::date, p_date - 1, p_date + 15, 60.00);
  INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class)
  VALUES ('$T', p_id, 0, 'gas', 'base_charge', 'Gas service', 60.00, 60.00, 'regulated');
  SELECT * INTO i FROM public.invoices WHERE id = p_id;
  INSERT INTO public.invoice_calculation_snapshots
    (tenant_id, invoice_id, billing_run_id, valid_at, recorded_at, snapshot_schema_version, formula_version,
     rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items)
  VALUES (i.tenant_id, i.id, i.billing_run_id, p_date - 1, now(), 'v1', 'race37',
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

law() {  # $1 class: the city's Texas gas law row for nonpayment (SQL)
echo "(SELECT id FROM public.disconnect_rules WHERE state_code = 'TX' AND service_type = 'gas' AND customer_class = '$1' AND ground = 'nonpayment' AND 'municipal' = ANY (owner_types) AND effective_to IS NULL)"
}
dec() {  # $1 id, $2 act, $3 customer, $4 premises, $5 bill or NULL, $6 day (SQL), $7 meter (optional)
local meter=NULL; [ -n "${7:-}" ] && meter="'$7'"
local bill=NULL; [ "$5" != NULL ] && bill="'$5'"
local until="$6 + 30"; [ "$2" = disconnect_execute ] && until="$6"
echo "INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, location_id, meter_id, evaluation_date, outcome, active_conditions, unevaluable_conditions, governing_condition, valid_until, inputs, inputs_fingerprint, calculated_by) VALUES ('$1', '$T', '$3', '$2', $bill, '$4', $meter, $6, 'eligible', '{}', '{}', NULL, $until, '{\"race37\": true}', 'fp-$1', 'core race37');"
}
cite() {  # $1 decision, $2 class, $3 tariff
local c="INSERT INTO public.collections_decision_rules (tenant_id, decision_id, state_code, service_type, system_kind, customer_class, ground, disconnect_rule_id, disconnect_tariff_id) VALUES ('$T', '$1', 'TX', 'gas', 'distribution', '$2', 'nonpayment',"
echo "$c $(law "$2"), NULL); $c NULL, '$3');"
}
cn() {  # $1 decision, $2 notice
echo "INSERT INTO public.collections_decision_notices (tenant_id, decision_id, service_type, step_id, communication_id) VALUES ('$T', '$1', 'gas', 'n1', '$2');"
}
cw() {  # $1 decision, $2 reading: that and the forecast
echo "INSERT INTO public.collections_decision_weather (tenant_id, decision_id, reading_id) VALUES ('$T', '$1', '$2'); INSERT INTO public.collections_decision_weather (tenant_id, decision_id, forecast_id) VALUES ('$T', '$1', '$F1');"
}
cutoff() {  # $1 decision, $2 reading: c1's cut-off today
echo "$(dec "$1" disconnect_execute $C1 $L1 NULL "$TODAY") $(cite "$1" residential $TR) $(cn "$1" $N1) $(cw "$1" "$2")"
}
reading() {  # $1 id, $2 high, $3 the reading it corrects (or NULL): the platform's (owner)
local sup=NULL; [ "$3" != NULL ] && sup="'$3'"
echo "RESET ROLE; INSERT INTO public.weather_station_readings (id, station_code, reading_date, high_f, low_f, source_ref, supersedes_id) VALUES ('$1', 'KCLL', $TODAY - 1, $2, 20, 'race37', $sup);"
}
exemption() {  # $1 id, $2 first day (SQL)
echo "INSERT INTO public.notice_language_exemptions (id, tenant_id, language, effective_from, regulator_reference) VALUES ('$1', '$T', 'es', $2, 'race37 letter');"
}
close() {  # $1 table, $2 id, $3 day (SQL)
echo "UPDATE public.$1 SET effective_to = $3 WHERE id = '$2';"
}
tariff() {  # $1 id, $2 class, $3 languages, $4 weather
echo "INSERT INTO public.disconnect_tariffs (id, tenant_id, state_code, service_type, system_kind, customer_class, ground, effective_from, tariff_reference, terms_kind, terms_version, terms_source) VALUES ('$1', '$T', 'TX', 'gas', 'distribution', '$2', 'nonpayment', DATE '2020-01-01', 'race37 tariff', 'disconnect_tariff', 1, '{\"citation\": \"race37\", \"notices\": {\"kind\": \"steps\", \"steps\": [{\"id\": \"n1\", \"notice\": \"disconnection_notice\", \"channels\": [\"mail\"], \"languages\": $3, \"contents\": [\"dispute_route\", \"cutoff_date\"], \"wait\": {\"count\": 10, \"unit\": \"calendar_days\"}, \"wait_until\": \"cutoff\", \"good_for\": {\"kind\": \"no_limit\"}}]}, \"earliest\": {\"kind\": \"none\"}, \"closed_days\": {\"kind\": \"none\"}, \"weather\": $4, \"medical\": {\"kind\": \"rule\", \"file_within\": {\"count\": 5, \"unit\": \"calendar_days\", \"from\": \"due_date\"}, \"hold\": {\"days\": 20, \"from\": \"receipt\", \"shorter_by_agreement\": false}, \"renewals\": 0, \"plan_required\": true, \"on_plan_breach\": \"hold_stands\"}, \"pledge\": {\"kind\": \"none\"}, \"debts\": {\"codes\": [\"previous_occupant\"]}, \"stops\": {\"notice\": [\"bankruptcy_stay\"], \"disconnect_order\": [\"bankruptcy_stay\", \"elderly_due_date_delay\", \"medical_hold\", \"non_disconnectable_debt\", \"notice_sequence_incomplete\"], \"disconnect_execute\": [\"bankruptcy_stay\", \"elderly_due_date_delay\", \"medical_hold\", \"non_disconnectable_debt\", \"notice_sequence_incomplete\", \"weather_moratorium\"]}, \"floor\": {\"kind\": \"none\"}, \"charge\": {\"kind\": \"none\"}}');"
}
notice() {  # $1 id, $2 customer, $3 bill, $4 premises, $5 its decision: sent 12 days ago, naming today
echo "INSERT INTO public.communications (id, tenant_id, customer_id, kind, channel, invoice_id, location_id, collections_decision_id, template_variant_id, language, format, address_used, content_ref, content_sha256, sent_at) VALUES ('$1', '$T', '$2', 'disconnection_notice', 'mail', '$3', '$4', '$5', '$TA', 'en', 'standard', '1 Main', 's3://race37/$1', md5('$1') || md5('x$1'), now() - interval '12 days');
INSERT INTO public.disconnect_notice_facts (communication_id, tenant_id, cutoff_date) VALUES ('$1', '$T', $TODAY);"
}
order() {  # $1 id, $2 its decision: a disconnect order for c4's meter
echo "INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, status, description, customer_id, location_id, meter_id, collections_decision_id) VALUES ('$1', '$T', 'R37-$1', 'disconnect', 'open', 'race37', '$C4', '$L4', '$M4', '$2');"
}
visit() {  # $1 order, $2 decision: the crew cuts c4 off
echo "INSERT INTO public.service_order_field_visits (tenant_id, service_order_id, arrived_at, captured_meter_serial, captured_location_number, outcome, collections_decision_id, evidence_refs, final_reading_id) VALUES ('$T', '$1', now(), 'SN-4', 'L4', 'executed', '$2', '{photo-1}', '$RF4');"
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
INSERT INTO public.tenants (id, name, slug, cutover_date, settings) VALUES ('$T', 'Race37', 'race37', DATE '2025-01-01', '{"disconnect_notice_left_required": false}');
INSERT INTO public.users (id, tenant_id, display_name, email, role) VALUES ('$OP', '$T', 'Op', 'op@race37.test', 'operator'), ('$SUP', '$T', 'Sup', 'sup@race37.test', 'tenant_admin');
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT '$PL', 'municipality', 'TX', 'TX-RACE37', 'Race City 37', s.id, DATE '2000-01-01', 'race-37 fixture' FROM public.places s WHERE s.kind_code = 'state' AND s.state_code = 'TX';
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, owning_place_id, effective_from, evidence_reference, evidence_date)
VALUES ('$T', 'gas', 'distribution', 'TX', 'municipal', false, '$PL', DATE '2000-01-01', 'Race charter', DATE '2000-01-01');
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES ('$C1', '$T', 'R37-C1', 'residential'), ('$C2', '$T', 'R37-C2', 'small_commercial'), ('$C3', '$T', 'R37-C3', 'residential'), ('$C4', '$T', 'R37-C4', 'small_commercial');
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES
  ('$L1', '$T', '$C1', 'L1', '1 Main', 'Brenham', 'TX', '77833'), ('$L2', '$T', '$C2', 'L2', '2 Main', 'Brenham', 'TX', '77833'), ('$L3', '$T', '$C3', 'L3', '3 Main', 'Brenham', 'TX', '77833'), ('$L4', '$T', '$C4', 'L4', '4 Main', 'Brenham', 'TX', '77833');
INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES
  ('$M1', '$T', 'R37-M1', 'SN-1', '$L1', 'gas', DATE '2020-01-01'), ('$M2', '$T', 'R37-M2', 'SN-2', '$L2', 'gas', DATE '2020-01-01'), ('$M3', '$T', 'R37-M3', 'SN-3', '$L3', 'gas', DATE '2020-01-01'), ('$M4', '$T', 'R37-M4', 'SN-4', '$L4', 'gas', DATE '2020-01-01');
INSERT INTO public.meter_readings (id, tenant_id, meter_id, reading_date, reading_value, reading_purpose) VALUES ('$RF4', '$T', '$M4', $TODAY, 50, 'final_read');
$BILLFN
SELECT pg_temp.bill('$I1', 'R37-I1', '$C1', '$L1', DATE '2026-07-05'), pg_temp.bill('$I2', 'R37-I2', '$C2', '$L2', DATE '2026-07-05'), pg_temp.bill('$I3', 'R37-I3', '$C3', '$L3', DATE '2026-07-05'), pg_temp.bill('$I4', 'R37-I4', '$C4', '$L4', DATE '2026-07-05');
UPDATE public.invoices SET first_issued_at = now() - interval '100 days' WHERE tenant_id = '$T';
SET LOCAL app.user_id = '$OP';
INSERT INTO public.notice_templates (id, tenant_id, template_key, kind, title, answers_rule_ref) VALUES ('$TP', '$T', 'cutoff', 'disconnection_notice', 'race37', 'race37');
COMMIT;
SQL
# --probe (used before the patch exists): the fixtures above need nothing of -37.
[ "${2:-}" = --probe ] && { echo "PASS probe: the fixtures load"; exit 0; }
[ "$SELFTEST" = 1 ] || "${PSQL[@]}" >/dev/null <<SQL || { echo "SETUP FAIL: the rules (is v5.4.2-37 applied?)"; exit 2; }
BEGIN;
SET LOCAL app.user_id = '$OP';
$(tariff $TR residential '["en", "es"]' '{"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "low", "forecast_f": 32, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}}')
$(tariff $TS small_commercial '["en"]' '{"kind": "none"}')
$(tariff $TO other '["en"]' '{"kind": "none"}')
$(exemption $X1 "$TODAY - 60")
INSERT INTO public.notice_template_versions (id, tenant_id, template_id, version_number, effective_start, contents) VALUES ('$TV', '$T', '$TP', 1, DATE '2026-01-01', '{dispute_route,cutoff_date}');
INSERT INTO public.notice_template_variants (id, tenant_id, version_id, language, format, content_ref, content_sha256) VALUES ('$TA', '$T', '$TV', 'en', 'standard', 's3://race37', md5('a') || md5('b'));
SET LOCAL app.user_id = '$SUP';
UPDATE public.notice_template_versions SET status = 'approved' WHERE id = '$TV';
SET LOCAL app.user_id = '$OP';
$(dec $DN1 notice $C1 $L1 $I1 "$TODAY - 20") $(cite $DN1 residential $TR)
$(dec $DN2 notice $C2 $L2 $I2 "$TODAY - 20") $(cite $DN2 small_commercial $TS)
$(dec $DN3 notice $C3 $L3 $I3 "$TODAY - 20") $(cite $DN3 other $TO)
$(dec $DN4 notice $C4 $L4 $I4 "$TODAY - 20") $(cite $DN4 small_commercial $TS)
COMMIT;
-- the owner dates the approval and the decisions back, so a notice may be 12 days old
BEGIN;
ALTER TABLE public.notice_template_versions DISABLE TRIGGER a_enforce_notice_template_version;
UPDATE public.notice_template_versions SET approved_at = approved_at - interval '90 days' WHERE id = '$TV';
ALTER TABLE public.notice_template_versions ENABLE ALWAYS TRIGGER a_enforce_notice_template_version;
ALTER TABLE public.collections_decisions DISABLE TRIGGER append_only;
UPDATE public.collections_decisions SET created_at = created_at - interval '20 days' WHERE tenant_id = '$T';
ALTER TABLE public.collections_decisions ENABLE ALWAYS TRIGGER append_only;
COMMIT;
BEGIN;
SET LOCAL app.user_id = '$OP';
$(notice $N1 $C1 $I1 $L1 $DN1)
$(notice $N2 $C2 $I2 $L2 $DN2)
$(notice $N3 $C3 $I3 $L3 $DN3)
$(notice $N4 $C4 $I4 $L4 $DN4)
$(reading $R1 58 NULL)
INSERT INTO public.weather_forecasts (id, station_code, issued_at, hours, high_f, low_f, source_ref) VALUES ('$F1', 'KCLL', date_trunc('day', now()), 24, 61, 44, 'race37');
INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, effective_end_date, expiry_type, attestation_artifact_url, attestation_received_at)
VALUES ('$EN', '$T', '$C1', 'medical_certificate', $TODAY, $TODAY + 20, 'calendar', 's3://race37/cert', now());
INSERT INTO public.medical_hold_terms (enrollment_id, tenant_id, request_received_on, statement_received_on, hold_days, state_code, service_type, system_kind, customer_class, disconnect_rule_id, disconnect_tariff_id)
VALUES ('$EN', '$T', $TODAY, $TODAY, 20, 'TX', 'gas', 'distribution', 'residential', $(law residential), '$TR');
COMMIT;
SQL

waiting() {  # 1: B seen blocked by A; 0: never seen; E: the monitor query itself failed every time (r5, Codex S1)
local n i ok=0 o
for i in 1 2 3 4 5 6 7 8 9 10; do
  if o=$(monq -c "SELECT pg_stat_clear_snapshot(); SELECT count(*) FROM pg_stat_activity b JOIN pg_stat_activity a ON a.datname = b.datname AND a.application_name = 'race37_a' WHERE b.datname = current_database() AND b.application_name = 'race37_b' AND a.pid = ANY (pg_blocking_pids(b.pid))" 2>/dev/null); then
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
SET application_name = 'race37_a';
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
  [ "$(monq -c "SELECT count(*) FROM pg_stat_activity WHERE datname = current_database() AND application_name = 'race37_a' AND wait_event = 'PgSleep'" 2>/dev/null)" = 1 ] && { HELD=1; break; }
  kill -0 "$APID" 2>/dev/null || break
  sleep 0.1
done
"${PSQL[@]}" >"$B_OUT" 2>&1 <<SQL &
SET application_name = 'race37_b';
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

two "$(dec $D1 disconnect_order $C2 $L2 NULL "$TODAY") $(cite $D1 small_commercial $TS) $(cn $D1 $N2)" "$(close disconnect_tariffs $TS "$TODAY")"
verdict "DR1 a rule closed while a cut-off order cites it: the close waits, then is refused" 1 "cannot close on" "$(closed disconnect_tariffs $TS)"
two "$(close disconnect_tariffs $TO "$TODAY")" "$(dec $D2 disconnect_order $C3 $L3 NULL "$TODAY") $(cite $D2 other $TO) $(cn $D2 $N3)"
verdict "DR2 an order citing a rule being closed: waits, then is refused (not in force today)" 1 "[R1d]" "$(cnt collections_decisions $D2)"

# DR3 and DR4 write no cut-off that lasts; each leaves the live reading for the next.
two "$(reading $R2 30 $R1)" "$(cutoff $D3 $R1)"
verdict "DR3 a cut-off resting on a reading being corrected: waits, then is refused" 1 "[R5b]" "$(cnt collections_decisions $D3)"
two "$(reading $R3 31 $R2)" "$(reading $R4 33 $R2)"
verdict "DR4 one reading corrected twice at once: the second waits, then is refused" 1 "[R5d]" "$(cnt weather_station_readings $R4)"

# DR6 before DR5b: until that one, only the hold rests on the homes' rule today.
two "INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason) VALUES ('$T', '$EN', 'active', $TODAY, 'race37 certified');" "$(close disconnect_tariffs $TR "$TODAY")"
verdict "DR6 a rule closed while a medical hold is granted under it: the close waits, then is refused" 1 "cannot close on" "$(closed disconnect_tariffs $TR)"

two "$(close notice_language_exemptions $X1 "$TODAY - 30")" "$(cutoff $D4 $R3)"
verdict "DR5 a cut-off resting on an exemption being ended: waits, then is refused (no Spanish notice)" 1 "[R2e]" "$(cnt collections_decisions $D4)"
"${PSQL[@]}" >/dev/null <<SQL || { echo "SETUP FAIL: the second exemption"; exit 2; }
BEGIN;
SET LOCAL app.user_id = '$OP';
$(exemption $X2 "$TODAY - 30")
COMMIT;
SQL
two "$(cutoff $D5 $R3)" "$(close notice_language_exemptions $X2 "$TODAY - 20")"
verdict "DR5b an exemption ended while a cut-off rests on it: the end waits, then is refused" 1 "[R8a]" "$(closed notice_language_exemptions $X2)"

# A decision that stopped a cut-off, and so cites nothing: what is cited for it later would be new.
"${PSQL[@]}" >/dev/null <<SQL || { echo "SETUP FAIL: the blocked decision"; exit 2; }
BEGIN;
$AS_OP
INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, location_id, evaluation_date, outcome, active_conditions, governing_condition, inputs, inputs_fingerprint, calculated_by) VALUES ('$D7', '$T', '$C2', 'disconnect_execute', '$L2', $TODAY, 'blocked', '{dispute}', 'dispute', '{}', 'fp-$D7', 'core race37');
COMMIT;
SQL
one "DR7 rules cited in a later transaction than their decision" "BEGIN; $AS_OP $(cite $D7 small_commercial $TS) COMMIT;" "[R1g]" "SELECT count(*) FROM public.collections_decision_rules WHERE decision_id = '$D7'"
one "DR7b notices cited in a later transaction than their decision" "BEGIN; $AS_OP $(cn $D7 $N2) COMMIT;" "[R1g]" "SELECT count(*) FROM public.collections_decision_notices WHERE decision_id = '$D7'"
one "DR8 a cut-off order under REPEATABLE READ" "BEGIN ISOLATION LEVEL REPEATABLE READ; $AS_OP $(dec $D6 disconnect_order $C1 $L1 NULL "$TODAY") $(cite $D6 residential $TR) $(cn $D6 $N1) COMMIT;" "25000" "$(cnt collections_decisions $D6)"

# Two cut-offs of one meter, for the premises and for the meter, both decided on one notice before either crew arrives.
"${PSQL[@]}" >/dev/null <<SQL || { echo "SETUP FAIL: the two orders"; exit 2; }
BEGIN;
$AS_OP
$(dec $O1 disconnect_order $C4 $L4 NULL "$TODAY") $(cite $O1 small_commercial $TS) $(cn $O1 $N4)
$(dec $O2 disconnect_order $C4 $L4 NULL "$TODAY" $M4) $(cite $O2 small_commercial $TS) $(cn $O2 $N4)
$(dec $E1 disconnect_execute $C4 $L4 NULL "$TODAY") $(cite $E1 small_commercial $TS) $(cn $E1 $N4)
$(dec $E2 disconnect_execute $C4 $L4 NULL "$TODAY" $M4) $(cite $E2 small_commercial $TS) $(cn $E2 $N4)
$(order $S1 $O1) $(order $S2 $O2)
COMMIT;
SQL
two "$(visit $S1 $E1)" "$(visit $S2 $E2)"
verdict "DR9 two crews at once on one notice: the second waits, then is refused" 1 "[R2m]" "SELECT count(*) FROM public.service_order_field_visits WHERE service_order_id = '$S2'"

"${PSQL[@]}" >/dev/null <<SQL || { echo "SETUP FAIL: the pledge"; exit 2; }
BEGIN;
SELECT set_config('app.user_id', '$OP', true);
INSERT INTO public.assistance_agencies (id, tenant_id, name, program_kind, recorded_by) VALUES ('$AG', '$T', 'Race agency 37', 'liheap_ceap', '$OP');
INSERT INTO public.agency_pledges (id, tenant_id, customer_id, agency_id, amount, pledged_on, received_on, form, recorded_by) VALUES ('$PLG', '$T', '$C4', '$AG', 30, $TODAY - 2, $TODAY - 2, 'written', '$OP');
COMMIT;
SQL
two "INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, event_on, reason, recorded_by) VALUES ('$T', '$PLG', 'withdrawn', $TODAY, 'race37', '$OP');" \
    "INSERT INTO public.agency_pledge_acceptances (agency_pledge_id, tenant_id, accepted_on, reason) VALUES ('$PLG', '$T', $TODAY, 'race37');"
verdict "DR10 a pledge withdrawn while it is accepted: the acceptance waits, then is refused" 1 "[R7c]" "SELECT count(*) FROM public.agency_pledge_acceptances WHERE agency_pledge_id = '$PLG'"

[ "$fail" = 0 ] && echo "disconnect-37: all legs pass" || echo "disconnect-37: FAILED"
exit $fail

#!/usr/bin/env bash
# v5.4.2-34: what one transaction cannot show — two writers on one bill, one
# decision, one communication, one customer's consent and one wording version.
#   CM1  A sends bill I1 and holds; B sends it again: waits on the bill, then
#        is admitted; the bill is sent once, at A's time, with two sendings (B2).
#   CM2  A, a supervisor, voids bill I2 and holds; B sends it: waits on the
#        bill, then is refused (a void bill is not sent) [B1].
#   CM3  A supersedes notice decision D1 and holds; B records a disconnection
#        notice citing D1: waits on the decision's subject, then is refused
#        (the notice cites the live decision; -26 A4) [N1a].
#   CM4  A records a bounce of sending S4 and holds; B records its delivery:
#        waits on the customer, then is refused (no delivery after a bounce) [L6].
#   CM5  A withdraws C2's email grant and holds; B elects email bills for C2:
#        waits on the customer, then is refused (no live grant) [P3].
#   CM5b A elects email bills for C3 and holds; B withdraws C3's grant: waits
#        on the customer, then is admitted, and C3 is back on mail (P3).
#   CM5c A withdraws C4's grant and holds; B withdraws it again: waits, then is
#        refused (one withdrawal per grant) [P2].
#   CM6  A, a supervisor, approves version VA and holds; B adds a variant to
#        VA: waits on the version, then is refused (frozen) [T2b].
#   CM6b A adds the first variant to version VB and holds; B, a supervisor,
#        approves VB: waits on it, then is admitted (it sees the variant) [T2c].
#   CM7  A approves version VC and holds; B approves VE of the same template,
#        overlapping: waits, then is refused (one approved version in force).
#   CM8  A sends a reminder in VF's wording today and holds; B ends VF
#        yesterday: waits on the version, then is refused [T2e].
#   CM8b A ends VG yesterday and holds; B sends a reminder in VG's wording
#        today: waits on the version, then is refused (not in effect) [L2b].
#   CM9  a communication, an outcome, a consent and a format need under
#        REPEATABLE READ are each refused (25000).
# Harness (verdict, one, expect, waiting, two, readback, --selftest) carried
# from races/enrollments-33.sh: every leg proves its outcome by a readback, a
# lock wait not seen is BROKEN, a FAIL names its damage.
# Setup failures exit 2. Runs against a THROWAWAY clone (it commits rows).
#   usage: communications-34.sh <db>      (default: r34)
#          communications-34.sh --selftest
set -uo pipefail
DB="${1:-r34}"
SELFTEST=0; [ "$DB" = --selftest ] && SELFTEST=1
PSQL=(docker exec -i tally-pg psql -U tally -d "$DB" -v ON_ERROR_STOP=1 -v VERBOSITY=verbose -q -At)
MON=(docker exec -i tally-pg psql -U tally -d "$DB" -At)

P=00000000-0000-4000-8000-0000000034
T=${P}f0; OP=${P}f1; SUP=${P}f2
C1=${P}c1; C2=${P}c2; C3=${P}c3; C4=${P}c4; C5=${P}c5
L=${P}d1
I1=${P}b1; I2=${P}b2; I4=${P}b4; I5=${P}b5
D1=${P}d5; D2=${P}d6
TD=${P}a1; TA=${P}a2; TB=${P}a3; TX=${P}a4; TR=${P}a5; TY=${P}a6
VD1=${P}e1; VD1EN=${P}e2; VA=${P}e3; VAEN=${P}e4; VB=${P}e5; VBEN=${P}e6
VC=${P}e7; VCEN=${P}e8; VE=${P}e9; VEEN=${P}ea; VF=${P}eb; VFEN=${P}ec; VG=${P}ed; VGEN=${P}ee; VAES=${P}ef
S4=${P}11; X1=${P}12; X2=${P}13; X3=${P}14; X4=${P}15; X5=${P}16; X6=${P}17; X7=${P}18
E1=${P}21; E2=${P}22; E3=${P}23
G1=${P}31; G2=${P}32; G3=${P}33; W1=${P}34; W2=${P}35; W3=${P}36; W4=${P}37; W5=${P}38; G5=${P}39
N1=${P}41
# r2 legs
C6=${P}c6; C7=${P}c7; C8=${P}c8; I6=${P}b6; I7=${P}b7; S7=${P}1c; E5=${P}25
D3=${P}d7; D4=${P}d8; D5=${P}d9
X8=${P}19; X9=${P}1a; X10=${P}1b; E4=${P}24
G6=${P}3a; G7=${P}3b; G8=${P}3c; W6=${P}3d; W7=${P}3e; W8=${P}3f; G9=${P}42; G10=${P}43
DE1=${P}51
# r3 legs
M17=${P}61; R17=${P}62; DO17=${P}63; DO17B=${P}64; SO17=${P}65; SO17B=${P}66; DX17=${P}67; DX17B=${P}68; V17=${P}69; V17B=${P}6a
D4=${P}da; X11=${P}1d; DE2=${P}52; N2=${P}44; N3=${P}45
# r4 legs
DM20=${P}6b; D20=${P}6c; X20=${P}1e
A_OUT=$(mktemp); B_OUT=$(mktemp)
trap 'rm -f "$A_OUT" "$B_OUT" "$FAKE_NF"' EXIT
fail=0
TODAY="(now() AT TIME ZONE 'UTC')::date"
AS_SUP="SELECT set_config('app.user_id', '$SUP', true);"
ADDR="'1 Main, Brenham TX 77833'"

sendbill() {  # $1 id, $2 bill, $3 sent_at (SQL)
echo "INSERT INTO public.communications (id, tenant_id, customer_id, kind, channel, invoice_id, language, format, address_used, content_ref, content_sha256, sent_at) VALUES ('$1', '$T', '$C1', 'bill', 'mail', '$2', 'en', 'standard', $ADDR, 's3://race34/$1', (SELECT pdf_sha256 FROM public.invoices WHERE id = '$2'), $3);"
}
notice() {  # $1 id, $2 kind, $3 variant, $4 sent_at (SQL), $5 bill (or NULL), $6 location (or NULL), $7 decision (or NULL)
echo "INSERT INTO public.communications (id, tenant_id, customer_id, kind, channel, invoice_id, location_id, collections_decision_id, template_variant_id, language, format, address_used, content_ref, content_sha256, sent_at) VALUES ('$1', '$T', '$C1', '$2', 'mail', ${5:-NULL}, ${6:-NULL}, ${7:-NULL}, '$3', 'en', 'standard', $ADDR, 's3://race34/$1', md5('$1') || md5('x$1'), $4);"
# v5.4.2-37 (R3): a disconnection notice names its day.
[ "$2" = disconnection_notice ] && echo "INSERT INTO public.disconnect_notice_facts (communication_id, tenant_id, cutoff_date) VALUES ('$1', '$T', (($4) AT TIME ZONE 'UTC')::date + 10);"
return 0
}
outcome() {  # $1 id, $2 communication, $3 outcome, $4 occurred (SQL)
echo "INSERT INTO public.communication_events (id, tenant_id, communication_id, outcome, occurred_at, source) VALUES ('$1', '$T', '$2', '$3', $4, 'race34 vendor');"
}
consent() {  # $1 id, $2 customer, $3 grant|withdraw, $4 the grant withdrawn
if [ "$3" = grant ]; then
  echo "INSERT INTO public.customer_delivery_consents (id, tenant_id, customer_id, action, channel, scope, granted_via) VALUES ('$1', '$T', '$2', 'grant', 'email', 'bills', 'portal');"
else
  echo "INSERT INTO public.customer_delivery_consents (id, tenant_id, customer_id, action, channel, scope, withdraws_id) VALUES ('$1', '$T', '$2', 'withdraw', 'email', 'bills', '$4');"
fi
}
tpl() {  # $1 id, $2 key, $3 kind
echo "INSERT INTO public.notice_templates (id, tenant_id, template_key, kind, title, answers_rule_ref) VALUES ('$1', '$T', '$2', '$3', 'race34 template', 'Tariff §9');"
}
ver() {  # $1 id, $2 template, $3 version number (default 1)
echo "INSERT INTO public.notice_template_versions (id, tenant_id, template_id, version_number, effective_start) VALUES ('$1', '$T', '$2', ${3:-1}, DATE '2020-01-01');"
}
var() {  # $1 id, $2 version, $3 language
echo "INSERT INTO public.notice_template_variants (id, tenant_id, version_id, language, format, content_ref, content_sha256) VALUES ('$1', '$T', '$2', '${3:-en}', 'standard', 's3://race34/$1', md5('$1') || md5('x$1'));"
}
approve() {  # $1 version (the session's user must be the supervisor)
echo "UPDATE public.notice_template_versions SET status = 'approved' WHERE id = '$1';"
}
cite37() {  # $1 decision: v5.4.2-37 (R1), the two rows an eligible notice, order or cut-off cites
echo "INSERT INTO public.collections_decision_rules (tenant_id, decision_id, state_code, service_type, system_kind, customer_class, ground, disconnect_rule_id, disconnect_tariff_id) SELECT '$T', '$1', 'TX', 'gas', 'distribution', 'residential', 'dangerous_condition', v.r, v.t FROM (VALUES (md5('danger law/R34')::uuid, NULL::uuid), (NULL, md5('danger tariff/R34')::uuid)) v(r, t);"
}
dec() {  # $1 id, $2 supersedes (or NULL)
local sup="NULL"; [ "${2:-NULL}" != NULL ] && sup="'$2'"
echo "INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, location_id, meter_id, evaluation_date, outcome, active_conditions, unevaluable_conditions, governing_condition, valid_until, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('$1', '$T', '$C1', 'notice', '$I5', '$L', NULL, $TODAY, 'eligible', '{}'::text[], '{}'::text[], NULL, $TODAY + 30, $sup, '{\"race34\": true}', 'fp-$1', 'core race34');"
echo "$(cite37 "$1")"
}
ddec() {  # $1 id, $2 act (disconnect_order|disconnect_execute), $3 supersedes (or NULL): about C1's service at L, no meter
local sup="NULL"; [ "${3:-NULL}" != NULL ] && sup="'$3'"
echo "INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, location_id, meter_id, evaluation_date, outcome, active_conditions, unevaluable_conditions, governing_condition, valid_until, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('$1', '$T', '$C1', '$2', NULL, '$L', NULL, $TODAY, 'eligible', '{}'::text[], '{}'::text[], NULL, $TODAY, $sup, '{\"race34\": true}', 'fp-$1', 'core race34');"
echo "$(cite37 "$1")"
}
visit() {  # $1 id, $2 order, $3 execute decision, $4 arrival (SQL): executed, no notice left, the turn-off read cited
echo "INSERT INTO public.service_order_field_visits (id, tenant_id, service_order_id, arrived_at, captured_meter_serial, captured_location_number, outcome, collections_decision_id, evidence_refs, final_reading_id) VALUES ('$1', '$T', '$2', $4, 'SN-34', 'L', 'executed', '$3', '{photo-1}', '$R17');"
}
cnt() {  # $1 table, $2 id
echo "SELECT count(*) FROM public.$1 WHERE id = '$2'"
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
INSERT INTO public.tenants (id, name, slug, cutover_date) VALUES ('$T', 'Race34', 'race34', $TODAY - 400);
INSERT INTO public.users (id, tenant_id, display_name, email, role) VALUES
  ('$OP', '$T', 'Op', 'op@race34.test', 'operator'), ('$SUP', '$T', 'Sup', 'sup@race34.test', 'tenant_admin');
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES
  ('$C1', '$T', 'R34-C1', 'residential'), ('$C2', '$T', 'R34-C2', 'residential'), ('$C3', '$T', 'R34-C3', 'residential'),
  ('$C4', '$T', 'R34-C4', 'residential'), ('$C5', '$T', 'R34-C5', 'residential'),
  ('$C6', '$T', 'R34-C6', 'residential'), ('$C7', '$T', 'R34-C7', 'residential'), ('$C8', '$T', 'R34-C8', 'residential');
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES ('$L', '$T', '$C1', 'L', '1 Main', 'Brenham', 'TX', '77833');
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT md5('place/R34')::uuid, 'municipality', 'TX', 'TX-R34', 'Fixture city R34', s.id, DATE '2000-01-01', 'test fixture'
  FROM public.places s WHERE s.kind_code = 'state' AND s.state_code = 'TX';
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, owning_place_id, effective_from, evidence_reference, evidence_date)
VALUES ('$T', 'gas', 'distribution', 'TX', 'municipal', false, md5('place/R34')::uuid, DATE '2000-01-01', 'Fixture charter', DATE '2000-01-01');
-- v5.4.2-37 (R1): the cut-offs here are for a known danger, which this city's rule
-- cuts off with no notice (its own notices are battery-37's); each cites the two rows.
INSERT INTO public.disconnect_rules (id, state_code, service_type, owner_types, system_kinds, commission_jurisdiction, customer_class, ground, effective_from, source_note, terms_kind, terms_version, terms_source)
VALUES (md5('danger law/R34')::uuid, 'TX', 'gas', '{municipal}', '{distribution}', NULL, 'residential', 'dangerous_condition', DATE '2020-01-01', 'test fixture', 'disconnect', 1, '{"governs": "law", "citation": "Fixture law", "notices": {"kind": "delegated", "note": "fixture"}, "earliest": {"kind": "delegated", "note": "fixture"}, "closed_days": {"kind": "delegated", "note": "fixture"}, "weather": {"kind": "delegated", "note": "fixture"}, "medical": {"kind": "delegated", "note": "fixture"}, "pledge": {"kind": "delegated", "note": "fixture"}, "debts": {"kind": "delegated", "note": "fixture"}, "stops": {"kind": "delegated", "note": "fixture"}, "floor": {"kind": "delegated", "note": "fixture"}, "charge": {"kind": "delegated", "note": "fixture"}}');
INSERT INTO public.disconnect_tariffs (id, tenant_id, state_code, service_type, system_kind, customer_class, ground, effective_from, tariff_reference, terms_kind, terms_version, terms_source)
VALUES (md5('danger tariff/R34')::uuid, '$T', 'TX', 'gas', 'distribution', 'residential', 'dangerous_condition', DATE '2020-01-01', 'Fixture tariff', 'disconnect_tariff', 1, '{"citation": "Fixture tariff", "notices": {"kind": "none"}, "earliest": {"kind": "none"}, "closed_days": {"kind": "none"}, "weather": {"kind": "none"}, "medical": {"kind": "none"}, "pledge": {"kind": "none"}, "debts": {"codes": []}, "stops": {"notice": [], "disconnect_order": [], "disconnect_execute": []}, "floor": {"kind": "none"}, "charge": {"kind": "none"}}');
CREATE FUNCTION pg_temp.bill(p_id uuid, p_num text) RETURNS void LANGUAGE plpgsql AS \$f\$
DECLARE i public.invoices%ROWTYPE;
BEGIN
  INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, is_consolidated, invoice_date, billing_period, period_start, period_end, due_date, amount_due, pdf_url, pdf_sha256)
  VALUES (p_id, '$T', p_num, '$C1', '$L', false, DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00, 's3://race34/bill/' || p_num, md5(p_num) || md5('x' || p_num));
  INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class)
  VALUES ('$T', p_id, 0, 'gas', 'base_charge', 'Gas service', 60.00, 60.00, 'regulated');
  SELECT * INTO i FROM public.invoices WHERE id = p_id;
  INSERT INTO public.invoice_calculation_snapshots
    (tenant_id, invoice_id, billing_run_id, valid_at, recorded_at, snapshot_schema_version, formula_version,
     rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items)
  VALUES (i.tenant_id, i.id, i.billing_run_id, DATE '2026-02-28', now(), 'v1', 'race34',
     '{"rate_schedule_id":null,"rate_schedule_version_id":null,"rate_schedule_code":null,"customer_type":null,"partial_period_policy":null,"items":[]}',
     '{"pga_factor":null,"btu_factor":null,"pressure_factor":null,"temperature_factor":null,"meter_multiplier":null,"factor_stack_intermediates":{}}',
     '{"applied":false}', '{"jurisdictions":[],"exemptions":[],"franchise_fees":[]}', '{"reads":[]}',
     jsonb_build_object('customer_id', i.customer_id, 'customer_class', null, 'location_id', i.location_id, 'premise_zones', '{}'::jsonb),
     jsonb_build_object('period_start', i.period_start, 'period_end', i.period_end, 'days_in_period', i.period_end - i.period_start + 1, 'proration_policy', null),
     (SELECT coalesce(jsonb_agg(jsonb_build_object('invoice_line_item_id', l.id, 'charge_type', l.charge_type, 'amount', l.amount)), '[]'::jsonb)
        FROM public.invoice_line_items l WHERE l.invoice_id = i.id));
  UPDATE public.invoices SET status = 'pending' WHERE id = p_id;
END \$f\$;
SELECT pg_temp.bill('$I1', 'R34-I1'), pg_temp.bill('$I2', 'R34-I2'), pg_temp.bill('$I4', 'R34-I4'), pg_temp.bill('$I5', 'R34-I5'), pg_temp.bill('$I6', 'R34-I6'), pg_temp.bill('$I7', 'R34-I7');
-- r2 (B1: not sent before its issue): the bills were issued a month ago.
UPDATE public.invoices SET first_issued_at = now() - interval '30 days' WHERE tenant_id = '$T';
INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
VALUES ('$T', '$C1', DATE '2026-03-01', 'charge', 'R34-I2', 60.00, 'invoice', '$I2'),
       ('$T', '$C1', DATE '2026-03-01', 'charge', 'R34-I6', 60.00, 'invoice', '$I6'),
       ('$T', '$C1', DATE '2026-03-01', 'charge', 'R34-I7', 60.00, 'invoice', '$I7');
SET LOCAL app.user_id = '$OP';
SET LOCAL ROLE tally_app;
$(tpl $TD disconnection_notice disconnection_notice)
$(tpl $TA reminder_a reminder)
$(tpl $TB reminder_b reminder)
$(tpl $TX reminder_x reminder)
$(tpl $TR reminder_r reminder)
$(tpl $TY reminder_y reminder)
$(ver $VD1 $TD) $(var $VD1EN $VD1)
$(ver $VA $TA) $(var $VAEN $VA)
$(ver $VB $TB)
$(ver $VC $TX) $(var $VCEN $VC)
$(ver $VE $TX 2) $(var $VEEN $VE)
$(ver $VF $TR) $(var $VFEN $VF)
$(ver $VG $TY) $(var $VGEN $VG)
SELECT set_config('app.user_id', '$SUP', true);
$(approve $VD1) $(approve $VF) $(approve $VG)
SELECT set_config('app.user_id', '$OP', true);
$(sendbill $S4 $I4 "now() - interval '1 day'")
$(sendbill $S7 $I7 "now() - interval '1 day'")
$(dec $D1)
$(consent $G1 $C2 grant)
$(consent $G2 $C3 grant)
$(consent $G3 $C4 grant)
$(consent $G5 $C5 grant)
$(consent $G6 $C6 grant)
$(consent $G7 $C7 grant)
INSERT INTO public.customer_delivery_consents (id, tenant_id, customer_id, action, channel, scope, granted_via) VALUES ('$G8', '$T', '$C7', 'grant', 'email', 'all', 'portal');
INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, location_id, meter_id, evaluation_date, outcome, active_conditions, unevaluable_conditions, governing_condition, valid_until, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('$D5', '$T', '$C1', 'notice', '$I6', '$L', NULL, $TODAY, 'eligible', '{}'::text[], '{}'::text[], NULL, $TODAY + 30, NULL, '{"race34": true}', 'fp-$D5', 'core race34');
$(cite37 $D5)
COMMIT;
SQL
# The election in its own transaction, after its grants committed.
[ "$SELFTEST" = 1 ] || "${PSQL[@]}" >/dev/null <<SQL || { echo "SETUP FAIL: the election"; exit 2; }
BEGIN;
SET LOCAL app.user_id = '$OP'; SET LOCAL ROLE tally_app;
UPDATE public.customers SET billing_delivery_method = 'email' WHERE id = '$C7';
COMMIT;
SQL


waiting() {  # 1: B seen blocked by A; 0: never seen; E: the monitor query itself failed every time (r5, Codex S1)
local n i ok=0 o
for i in 1 2 3 4 5 6 7 8 9 10; do
  if o=$(monq -c "SELECT pg_stat_clear_snapshot(); SELECT count(*) FROM pg_stat_activity b JOIN pg_stat_activity a ON a.datname = b.datname AND a.application_name = 'race34_a' WHERE b.datname = current_database() AND b.application_name = 'race34_b' AND a.pid = ANY (pg_blocking_pids(b.pid))" 2>/dev/null); then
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
SET application_name = 'race34_a';
BEGIN;
$AS_OP
$1
SELECT pg_sleep(3);
COMMIT;
SQL
APID=$!
sleep 1
"${PSQL[@]}" >"$B_OUT" 2>&1 <<SQL &
SET application_name = 'race34_b';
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

# CM1
two "$(sendbill $X1 $I1 "now() - interval '2 hours'")" "$(sendbill $X2 $I1 "now() - interval '1 hour'")"
verdict "CM1 a bill sent twice at once: the second waits on the bill, then is admitted" 0 "" "$(cnt communications $X2)"
expect "CM1b … the bill is sent once, at the first sending's time, with two sendings" \
  "SELECT (i.status = 'sent' AND i.sent_at = (SELECT sent_at FROM public.communications WHERE id = '$X1') AND i.delivery_attempts = 2)::text FROM public.invoices i WHERE i.id = '$I1'" "true"

# CM2
two "$AS_SUP SELECT public.void_invoice('$I2', '$SUP', 'wrong_rate', 'race34 void', true);" \
    "$(sendbill $X3 $I2 "now()")"
verdict "CM2 a bill sent while it is being voided: waits on the bill, then is refused" 1 "[B1]" "$(cnt communications $X3)"

# CM3
two "$(dec $D2 $D1)" "$(notice $X4 disconnection_notice $VD1EN "now()" "'$I5'" "'$L'" "'$D1'")"
verdict "CM3 a disconnection notice citing a decision being superseded: waits, then is refused" 1 "is superseded" "$(cnt communications $X4)"

# CM4
two "$(outcome $E1 $S4 bounced "now() - interval '1 hour'")" "$(outcome $E2 $S4 delivered "now() - interval '30 minutes'")"
verdict "CM4 a delivery recorded while a bounce is: waits on the customer, then is refused" 1 "[L6]" "$(cnt communication_events $E2)"

# CM5
two "$(consent $W1 $C2 withdraw $G1)" "UPDATE public.customers SET billing_delivery_method = 'email' WHERE id = '$C2';"
verdict "CM5 email bills elected while the grant is being withdrawn: waits on the customer, then is refused" 1 "[P3]" \
  "SELECT count(*) FROM public.customers WHERE id = '$C2' AND billing_delivery_method = 'email'"

# CM5b
two "UPDATE public.customers SET billing_delivery_method = 'email' WHERE id = '$C3';" "$(consent $W2 $C3 withdraw $G2)"
verdict "CM5b a grant withdrawn while email bills are elected: waits on the customer, then is admitted" 0 "" "$(cnt customer_delivery_consents $W2)"
expect "CM5c2 … and the customer is back on mail" "SELECT billing_delivery_method FROM public.customers WHERE id = '$C3'" "mail"

# CM5c
two "$(consent $W3 $C4 withdraw $G3)" "$(consent $W4 $C4 withdraw $G3)"
verdict "CM5c one grant withdrawn twice at once: the second waits, then is refused" 1 "[P2]" "$(cnt customer_delivery_consents $W4)"

# CM6
two "$AS_SUP $(approve $VA)" "$(var $VAES $VA es)"
verdict "CM6 a variant added while its version is being approved: waits on the version, then is refused" 1 "[T2b]" "$(cnt notice_template_variants $VAES)"

# CM6b
two "$(var $VBEN $VB)" "$AS_SUP $(approve $VB)"
verdict "CM6b a version approved while its first variant is being added: waits, then is admitted" 0 "" \
  "SELECT count(*) FROM public.notice_template_versions WHERE id = '$VB' AND status = 'approved'"

# CM7
two "$AS_SUP $(approve $VC)" "$AS_SUP $(approve $VE)"
verdict "CM7 two overlapping versions of one template approved at once: the second waits, then is refused" 1 "notice_template_versions_no_overlap" \
  "SELECT count(*) FROM public.notice_template_versions WHERE id = '$VE' AND status = 'approved'"

# CM8
two "$(notice $X5 reminder $VFEN "now()")" "UPDATE public.notice_template_versions SET effective_end = $TODAY - 1 WHERE id = '$VF';"
verdict "CM8 wording ended before today while a sending in it is recorded: waits on the version, then is refused" 1 "[T2e]" \
  "SELECT count(*) FROM public.notice_template_versions WHERE id = '$VF' AND effective_end IS NOT NULL"

# CM8b
two "UPDATE public.notice_template_versions SET effective_end = $TODAY - 1 WHERE id = '$VG';" "$(notice $X6 reminder $VGEN "now()")"
verdict "CM8b a sending in wording being ended before today: waits on the version, then is refused" 1 "[L2b]" "$(cnt communications $X6)"

# CM9
one "CM9a a communication under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
$(notice $X7 reminder $VFEN "now()")
COMMIT;" "25000" "$(cnt communications $X7)"
one "CM9b an outcome under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
$(outcome $E3 $S4 vendor_accepted "now() - interval '20 hours'")
COMMIT;" "25000" "$(cnt communication_events $E3)"
one "CM9c a consent under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
$(consent $W5 $C5 withdraw $G5)
COMMIT;" "25000" "$(cnt customer_delivery_consents $W5)"
one "CM9d a format need under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
INSERT INTO public.customer_format_needs (id, tenant_id, customer_id, need, action, effective_date, reason) VALUES ('$N1', '$T', '$C5', 'large_print', 'start', $TODAY, 'race34 asked by phone');
COMMIT;" "25000" "$(cnt customer_format_needs $N1)"

# ---------------------------------------------------------------- r2 legs
# staggered(): A begins first and sleeps before its statement; B, begun a
# second later, runs and commits while A sleeps; then A runs its statement.
# Nothing waits: the point is a transaction begun before a committed change
# (r2, Opus B1, Fable B1, Codex B4). Sets AST/BST, A_TXT/B_TXT.
staggered() {  # $1 A's statement (after its sleep), $2 B's statement, $3 a query true once B has committed (the barrier)
# r3 (Codex S2): before its statement A proves B committed (its row is
# visible under READ COMMITTED); otherwise A stops with "race34 barrier",
# which the caller reports BROKEN, never a pass in the opposite order.
"${PSQL[@]}" >"$A_OUT" 2>&1 <<SQL &
SET application_name = 'race34_a';
BEGIN;
$AS_OP
SELECT now();
SELECT pg_sleep(2.5);
DO \$b\$ BEGIN IF NOT ($3) THEN RAISE EXCEPTION 'race34 barrier: B had not committed'; END IF; END \$b\$;
$1
COMMIT;
SQL
APID=$!
sleep 1
"${PSQL[@]}" >"$B_OUT" 2>&1 <<SQL
SET application_name = 'race34_b';
BEGIN;
$AS_OP
$2
COMMIT;
SQL
BST=$?
wait $APID; AST=$?
A_TXT=$(cat "$A_OUT"); B_TXT=$(cat "$B_OUT")
}

# CM10 (sequential, separate transactions): a notice logged after its
# decision was superseded (Codex B2; r3: the step is a log line).
seqleg "CM10 a notice sent under a live decision is logged after the decision was superseded" "BEGIN; $AS_OP $(notice $X8 disconnection_notice $VD1EN "now()" "'$I5'" "'$L'" "'$D2'") COMMIT;
BEGIN; $AS_OP $(dec $D3 $D2) COMMIT;
BEGIN; $AS_OP INSERT INTO public.dunning_events (id, tenant_id, invoice_id, customer_id, event_type, event_date, collections_decision_id, communication_id) VALUES ('$DE1', '$T', '$I5', '$C1', 'shutoff_notice_sent', now(), '$D2', '$X8'); COMMIT;" \
  "is superseded" "$(cnt dunning_events $DE1)" "1"

# CM11 route 1: an election begun before a withdrawal committed.
staggered "UPDATE public.customers SET billing_delivery_method = 'email' WHERE id = '$C6';" "$(consent $W6 $C6 withdraw $G6)" \
  "EXISTS (SELECT 1 FROM public.customer_delivery_consents WHERE id = '$W6')"
if echo "$A_TXT" | grep -qF "race34 barrier"; then echo "BROKEN CM11: B had not committed when A ran"; fail=1
elif [ "$BST" -ne 0 ]; then echo "BROKEN CM11: the withdrawal failed: $B_TXT"; fail=1
elif [ "$AST" -ne 0 ] && echo "$A_TXT" | grep -qF "[P3]"; then expect "CM11 an election begun before a committed withdrawal is refused, and the customer stays on mail" "SELECT billing_delivery_method FROM public.customers WHERE id = '$C6'" "mail"
elif [ "$AST" -eq 0 ]; then echo "FAIL CM11: damage: the election begun before the withdrawal was admitted ($(psqlq -c "SELECT billing_delivery_method FROM public.customers WHERE id = '$C6'" </dev/null))"; fail=1
else echo "BROKEN CM11: the election failed for another reason: $A_TXT"; fail=1; fi

# CM11b route 2: two grants withdrawn by overlapping transactions, the
# earlier-begun landing last.
staggered "$(consent $W7 $C7 withdraw $G7)" "INSERT INTO public.customer_delivery_consents (id, tenant_id, customer_id, action, channel, scope, withdraws_id) VALUES ('$W8', '$T', '$C7', 'withdraw', 'email', 'all', '$G8');" \
  "EXISTS (SELECT 1 FROM public.customer_delivery_consents WHERE id = '$W8')"
if echo "$A_TXT" | grep -qF "race34 barrier"; then echo "BROKEN CM11b: B had not committed when A ran"; fail=1
elif [ "$AST" -ne 0 ] || [ "$BST" -ne 0 ]; then echo "BROKEN CM11b: a withdrawal failed: A $A_TXT / B $B_TXT"; fail=1
else expect "CM11b both grants withdrawn by overlapping transactions: the customer is moved to mail" "SELECT billing_delivery_method FROM public.customers WHERE id = '$C7'" "mail"; fi

# CM11c route 3 and CM12: the isolation pins.
one "CM11c an electronic election under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
UPDATE public.customers SET billing_delivery_method = 'email' WHERE id = '$C5';
COMMIT;" "25000" "SELECT count(*) FROM public.customers WHERE id = '$C5' AND billing_delivery_method = 'email'"
one "CM12 a version's end date under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
$AS_SUP
UPDATE public.notice_template_versions SET effective_end = $TODAY + 400 WHERE id = '$VD1';
COMMIT;" "25000" "SELECT count(*) FROM public.notice_template_versions WHERE id = '$VD1' AND effective_end IS NOT NULL"

# CM13 a sending against an outcome on one bill (Fable S1, Codex S4).
two "$(sendbill $X9 $I1 "now()")" "$(outcome $E4 $X1 vendor_accepted "now() - interval '1 hour'")"
verdict "CM13 an outcome while the bill is being sent again: waits on the bill, then is admitted" 0 "" "$(cnt communication_events $E4)"
expect "CM13b … and the bill counts every sending" "SELECT delivery_attempts::text FROM public.invoices WHERE id = '$I1'" "3"

# CM14 a disconnection notice while its bill is being voided (Opus S1).
two "$AS_SUP SELECT public.void_invoice('$I6', '$SUP', 'wrong_rate', 'race34 void', true);" \
    "$(notice $X10 disconnection_notice $VD1EN "now()" "'$I6'" "'$L'" "'$D5'")"
verdict "CM14 a disconnection notice for a bill being voided: waits, then is refused" 1 "is void; no disconnection notice" "$(cnt communications $X10)"

# CM15 the same grant twice at once (Ryan 2026-12-22).
two "$(consent $G9 $C8 grant)" "INSERT INTO public.customer_delivery_consents (id, tenant_id, customer_id, action, channel, scope, granted_via) VALUES ('$G10', '$T', '$C8', 'grant', 'email', 'bills', 'portal');"
verdict "CM15 a second email grant for bills while the first is recorded: waits on the customer, then is refused" 1 "[P2]" "$(cnt customer_delivery_consents $G10)"

# CM16 an outcome while its bill is being voided (r2 item 7: the projection
# locks the bill before it reads; read first, it would write onto a void bill).
two "$AS_SUP SELECT public.void_invoice('$I7', '$SUP', 'wrong_rate', 'race34 void', true);" "$(outcome $E5 $S7 delivered "now() - interval '1 hour'")"
verdict "CM16 a delivery recorded while its bill is voided: waits on the bill, then is admitted" 0 "" "$(cnt communication_events $E5)"
expect "CM16b … and nothing is projected onto the void bill" "SELECT (status = 'void' AND delivery_confirmed_at IS NULL)::text FROM public.invoices WHERE id = '$I7'" "true"

# CM17 a setting change against a visit (r3: the visit share-locks its utility's row)
"${PSQL[@]}" >/dev/null <<SQL || { echo "BROKEN CM17: setup"; fail=1; }
BEGIN;
INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES ('$M17', '$T', 'R34-M', 'SN-34', '$L', 'gas', DATE '2020-01-01');
INSERT INTO public.meter_readings (id, tenant_id, meter_id, reading_date, reading_value, reading_purpose) VALUES ('$R17', '$T', '$M17', $TODAY, 34, 'turn_off');
$AS_OP
$(ddec $DO17 disconnect_order)
INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, description, customer_id, location_id, collections_decision_id) VALUES ('$SO17', '$T', 'R34-SO17', 'disconnect', 'race34', '$C1', '$L', '$DO17');
$(ddec $DO17B disconnect_order $DO17)
INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, description, customer_id, location_id, collections_decision_id) VALUES ('$SO17B', '$T', 'R34-SO17B', 'disconnect', 'race34', '$C1', '$L', '$DO17B');
$(ddec $DX17 disconnect_execute)
COMMIT;
SQL
OFF="RESET ROLE; UPDATE public.tenants SET settings = settings || '{\"disconnect_notice_left_required\": false}'::jsonb WHERE id = '$T';"
ON="UPDATE public.tenants SET settings = settings || '{\"disconnect_notice_left_required\": true}'::jsonb WHERE id = '$T';"
two "$OFF" "$(visit $V17 $SO17 $DX17 "now()")"
verdict "CM17 a visit while the requirement is being switched off, arriving after the switch: waits on the utility, then is admitted" 0 "" "$(cnt service_order_field_visits $V17)"
expect "CM17b … and the history agrees: not required at its arrival" \
  "SELECT (NOT public.disconnect_notice_left_required_as_of('$T', (SELECT arrived_at FROM public.service_order_field_visits WHERE id = '$V17')))::text" "true"
psqlq -c "$ON" >/dev/null </dev/null || { echo "BROKEN CM17c: switching back on"; fail=1; }
psqlq >/dev/null 2>&1 <<SQL || { echo "BROKEN CM17c: the second execute decision"; fail=1; }
BEGIN; $AS_OP $(ddec $DX17B disconnect_execute $DX17) COMMIT;
SQL
at=$(psqlq -c "SELECT clock_timestamp()" </dev/null)
two "$OFF" "$(visit $V17B $SO17B $DX17B "TIMESTAMPTZ '$at'")"
verdict "CM17c a visit that arrived before the switch, recorded while it is made: waits, then is refused (required at its arrival)" 1 "[N2a]" "$(cnt service_order_field_visits $V17B)"

# CM18 a successor decision begun before a notice it does not see (Fable B1, Opus S2)
staggered "$(dec $D4 $D3)" "$(notice $X11 disconnection_notice $VD1EN "now()" "'$I5'" "'$L'" "'$D3'")" \
  "EXISTS (SELECT 1 FROM public.communications WHERE id = '$X11')"
if echo "$A_TXT" | grep -qF "race34 barrier"; then echo "BROKEN CM18: B had not committed when A ran"; fail=1
elif [ "$BST" -ne 0 ]; then echo "BROKEN CM18: the notice failed: $B_TXT"; fail=1
elif [ "$AST" -ne 0 ] && echo "$A_TXT" | grep -q "40001\|retry"; then echo "PASS CM18 a successor begun before a notice under its predecessor was mailed is retried (40001)"
elif [ "$AST" -eq 0 ]; then echo "FAIL CM18: damage: the successor was stamped before the notice it did not see"; fail=1
else echo "BROKEN CM18: the successor failed for another reason: $A_TXT"; fail=1; fi
seqleg "CM18b … its retry is admitted, and the notice's step is logged under the decision it went out under" \
  "BEGIN; $AS_OP $(dec $D4 $D3) COMMIT;
BEGIN; $AS_OP INSERT INTO public.dunning_events (id, tenant_id, invoice_id, customer_id, event_type, event_date, collections_decision_id, communication_id) VALUES ('$DE2', '$T', '$I5', '$C1', 'shutoff_notice_sent', now(), '$D3', '$X11'); COMMIT;" \
  "is superseded" "$(cnt dunning_events $DE2)" "1"

# CM20 a location-wide decision begun before a notice under a meter's decision there (Codex r3 B2)
"${PSQL[@]}" >/dev/null <<SQL || { echo "BROKEN CM20: setup"; fail=1; }
BEGIN; $AS_OP $(dec $DM20 NULL | sed "s/'$L', NULL,/'$L', '$M17',/") COMMIT;
SQL
staggered "$(dec $D20 $D4)" "$(notice $X20 disconnection_notice $VD1EN "now()" "'$I5'" "'$L'" "'$DM20'")" \
  "EXISTS (SELECT 1 FROM public.communications WHERE id = '$X20')"
if echo "$A_TXT" | grep -qF "race34 barrier"; then echo "BROKEN CM20: B had not committed when A ran"; fail=1
elif [ "$BST" -ne 0 ]; then echo "BROKEN CM20: the notice failed: $B_TXT"; fail=1
elif [ "$AST" -ne 0 ] && echo "$A_TXT" | grep -q "40001\|retry"; then echo "PASS CM20 a location-wide decision begun before a notice under a meter's decision there is retried (40001)"
elif [ "$AST" -eq 0 ]; then echo "FAIL CM20: damage: the covering decision was stamped before the notice it did not see"; fail=1
else echo "BROKEN CM20: the decision failed for another reason: $A_TXT"; fail=1; fi

# CM19 one format need started twice at once (the customer lock orders them)
two "INSERT INTO public.customer_format_needs (id, tenant_id, customer_id, need, action, effective_date, reason) VALUES ('$N2', '$T', '$C8', 'large_print', 'start', $TODAY, 'race34 asked by phone');" \
    "INSERT INTO public.customer_format_needs (id, tenant_id, customer_id, need, action, effective_date, reason) VALUES ('$N3', '$T', '$C8', 'large_print', 'start', $TODAY, 'race34 asked by letter');"
verdict "CM19 a format need started while the same start is recorded: waits on the customer, then is refused" 1 "[P1]" "$(cnt customer_format_needs $N3)"

exit $fail

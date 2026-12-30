#!/usr/bin/env bash
# v5.4.2-26: what one transaction cannot show — two writers on one decision
# subject; an act against a concurrent supersession; two acts on one
# decision; two executions under one decision; two stage moves on one bill;
# the READ COMMITTED pin.
#   CR1  A writes the first decision for a subject and holds; B writes another
#        first one: waits on the subject's lock, then is refused (one live; C4a).
#   CR2  A supersedes the live late-fee decision and holds; B charges a late
#        fee citing the decision A supersedes: waits, then is refused (the act
#        sees the newer decision; A4).
#   CR3  A charges a late fee citing the live decision and holds; B supersedes
#        it: waits, then is admitted (an act before a newer decision is fine).
#   CR4  A records a shutoff notice under a decision and holds; B records a
#        second one under it: waits, then is refused (one act per decision).
#   CR5  A executes one disconnect order under an execute decision and holds;
#        B executes another order at the same location under the same
#        decision: waits, then is refused (one act per decision).
#   CR6  A logs a reminder on a bill and holds; B logs a payment plan on the
#        same bill: waits on the bill, then is admitted with the stage A moved
#        to as its previous stage (E2).
#   CR7  A decision and an act under REPEATABLE READ are refused (25000: the
#        subject's lock serializes only at READ COMMITTED).
#   CR8  A cancels a disconnect order and holds; B executes it: waits on the
#        order's row, then is refused (the order is closed; F1b).
#   CR8b A executes a disconnect order and holds; B cancels it: waits, then is
#        refused (an executed order can only be completed; F4d).
#   CR8c (r2, Fable B1, Opus B3) as CR8b with B at REPEATABLE READ: waits,
#        then is refused (25000, F4f) — not admitted on a snapshot that
#        predates the execution.
#   CR8e as CR8c at SERIALIZABLE.
#   CR9  (r3) A records a blocked location-wide order decision and holds; B
#        records an order under an eligible decision for the location's meter:
#        waits on the location's lock, then is refused (A10).
#   CR10, CR10b (r3, Opus r2 B1) the crew arrives under the live execute
#        decision; the core then supersedes it (eligible, CR10; blocked,
#        CR10b), committed; the late sync citing the decision the crew acted
#        under is recorded (judged as of its arrival).
#   CR11 (r3, Opus r2 B2) A executes an order and holds; B transfers the
#        location to another customer: waits on the location's row, then is
#        admitted (the transfer follows the act).
#   CR11b A transfers the location and holds; B executes the order: waits,
#        then is refused (F2g).
#   CR7c, CR7d (r4, Opus B1, Fable B1, Codex B2) a late-fee line and a
#        late-fee posting under REPEATABLE READ are refused (25000).
#   CR12 (r4) A bills a late-fee charge on one draft bill and holds; B bills
#        it on another: waits on the charge's lock, then is refused (A12).
#   CR13 A posts a late-fee charge and holds; B posts it too: waits, then is
#        refused (A13: never more of it than its amount).
#   CR14 A posts a late-fee charge and holds; B bills it as a line: waits,
#        then is refused (A14: one route).
#   CR15 (r4, Opus S1) A core transaction begins, then a crew's execution is
#        recorded at the location, then A writes a disconnect decision there:
#        refused 40001 (it would read as recorded before the arrival); a retry
#        is admitted.
#   CR14b (r5, Fable S3) A bills a late-fee charge and holds; B posts it:
#        waits, then is refused (A14, the other direction).
#   CR15c (r5, Fable N2) as CR15 with the execution's arrival at A's very
#        instant (its transaction's start): refused 40001; CR15d its retry.
#   CR16, CR16b (r5, Opus S2, Fable S3) A waives (voids) a late-fee charge
#        and holds; B bills (posts) it: waits on the charge's row (FOR SHARE),
#        then is refused (A12, A13).
#   CR17 (r5, Opus S2) a row restoring a late-fee posting under REPEATABLE
#        READ is refused (25000).
#   CR18, CR18b (r5, Codex B1, Fable B1, Opus B2) A restores a taken-back
#        late-fee posting and holds; B bills the charge (and the other way):
#        waits on the charge, then is refused (A14).
#   CR19 (r6, Fable r5 N5) A waives a late-fee charge and holds; B restores
#        its taken-back posting: waits on the charge's row (FOR SHARE), then
#        is refused (A13).
# r5 (Codex r4 S1): every leg proves its outcome by a readback — B's row
# present where B must pass, absent where B must be refused; the lock monitor's
# own failure is BROKEN; collections-26.sh --selftest drives verdict, one,
# expect, readback and waiting with literal psql outputs (FATAL, a refused
# connection, a failed readback, a zero-row write) and checks each verdict.
# r4 (Codex S1): every psql call's exit status is read; an admission or a
# value is judged only from a call that succeeded, and a wrongful admission
# is proved by reading the row back. Anything else is BROKEN.
# r2: executions arrive at now() under a decision for today, since an
# execution is never dated before its order and decision were recorded (F2f).
# Every two() leg checks that session B ITSELF was SEEN BLOCKED BY SESSION A
# (pg_blocking_pids, polled while A holds).
# Setup failures exit 2. Runs against a THROWAWAY clone (it commits rows).
#   usage: collections-26.sh <db>      (default: r26)
#          collections-26.sh --selftest
set -uo pipefail
DB="${1:-r26}"
SELFTEST=0; [ "$DB" = --selftest ] && SELFTEST=1
PSQL=(docker exec -i tally-pg psql -U tally -d "$DB" -v ON_ERROR_STOP=1 -v VERBOSITY=verbose -q -At)
MON=(docker exec -i tally-pg psql -U tally -d "$DB" -At)

T=00000000-0000-4000-8000-0000000026f0
OP=00000000-0000-4000-8000-0000000026f1
C=00000000-0000-4000-8000-0000000026f2
LOC=00000000-0000-4000-8000-0000000026f3
MTR=00000000-0000-4000-8000-0000000026f4
I=(x 00000000-0000-4000-8000-000000002691 00000000-0000-4000-8000-000000002692 00000000-0000-4000-8000-000000002693
     00000000-0000-4000-8000-000000002694 00000000-0000-4000-8000-000000002695 00000000-0000-4000-8000-000000002696)
DL2=00000000-0000-4000-8000-0000000026e2
DL3=00000000-0000-4000-8000-0000000026e3
DN4=00000000-0000-4000-8000-0000000026e4
DO1=00000000-0000-4000-8000-0000000026e5
DO2=00000000-0000-4000-8000-0000000026e6
DX=00000000-0000-4000-8000-0000000026e7
SO1=00000000-0000-4000-8000-0000000026e8
SO2=00000000-0000-4000-8000-0000000026e9
LOC3=00000000-0000-4000-8000-0000000026f5
LOC4=00000000-0000-4000-8000-0000000026f6
DO3=00000000-0000-4000-8000-0000000026ea
DO4=00000000-0000-4000-8000-0000000026eb
DX3=00000000-0000-4000-8000-0000000026ec
DX4=00000000-0000-4000-8000-0000000026ed
SO3=00000000-0000-4000-8000-0000000026ee
SO4=00000000-0000-4000-8000-0000000026ef
LOC5=00000000-0000-4000-8000-0000000026d1
DO5=00000000-0000-4000-8000-0000000026d2
DX5=00000000-0000-4000-8000-0000000026d3
SO5=00000000-0000-4000-8000-0000000026d4
LOC6=00000000-0000-4000-8000-0000000026d5
MTR6=00000000-0000-4000-8000-0000000026d6
DO6=00000000-0000-4000-8000-0000000026d7
SO6=00000000-0000-4000-8000-0000000026d8
LOC7=00000000-0000-4000-8000-0000000026d9
DO7=00000000-0000-4000-8000-0000000026da
DX7=00000000-0000-4000-8000-0000000026db
SO7=00000000-0000-4000-8000-0000000026dc
LOC8=00000000-0000-4000-8000-0000000026dd
DO8=00000000-0000-4000-8000-0000000026de
DX8=00000000-0000-4000-8000-0000000026df
SO8=00000000-0000-4000-8000-0000000026c1
LOCA=00000000-0000-4000-8000-0000000026c8
DOA=00000000-0000-4000-8000-0000000026c9
DXA=00000000-0000-4000-8000-0000000026ca
SOA=00000000-0000-4000-8000-0000000026cb
LOCB=00000000-0000-4000-8000-0000000026cc
DOB=00000000-0000-4000-8000-0000000026cd
DXB=00000000-0000-4000-8000-0000000026ce
SOB=00000000-0000-4000-8000-0000000026cf
C2=00000000-0000-4000-8000-0000000026c3
LOC9=00000000-0000-4000-8000-0000000026c4
DO9=00000000-0000-4000-8000-0000000026c5
DX9=00000000-0000-4000-8000-0000000026c6
SO9=00000000-0000-4000-8000-0000000026c7
I+=(00000000-0000-4000-8000-000000002697 00000000-0000-4000-8000-000000002698 00000000-0000-4000-8000-000000002699)
DRA=00000000-0000-4000-8000-00000000269a
DRB=00000000-0000-4000-8000-00000000269b
DL7=00000000-0000-4000-8000-0000000026a1
DL8=00000000-0000-4000-8000-0000000026a2
DL9=00000000-0000-4000-8000-0000000026a3
CH7=00000000-0000-4000-8000-0000000026a4
CH8=00000000-0000-4000-8000-0000000026a5
CH9=00000000-0000-4000-8000-0000000026a6
LOCC=00000000-0000-4000-8000-0000000026a7
DOC=00000000-0000-4000-8000-0000000026a8
SOC=00000000-0000-4000-8000-0000000026a9
DXC=00000000-0000-4000-8000-0000000026aa
I+=(00000000-0000-4000-8000-00000000269c 00000000-0000-4000-8000-00000000269d 00000000-0000-4000-8000-00000000269e
    00000000-0000-4000-8000-00000000269f 00000000-0000-4000-8000-000000002680 00000000-0000-4000-8000-000000002681)
DLA=00000000-0000-4000-8000-000000002682; DLB=00000000-0000-4000-8000-000000002683; DLC=00000000-0000-4000-8000-000000002684
DLD=00000000-0000-4000-8000-000000002685; DLE=00000000-0000-4000-8000-000000002686; DLF=00000000-0000-4000-8000-000000002687
CHA=00000000-0000-4000-8000-000000002688; CHB=00000000-0000-4000-8000-000000002689; CHC=00000000-0000-4000-8000-00000000268a
CHD=00000000-0000-4000-8000-00000000268b; CHE=00000000-0000-4000-8000-00000000268c; CHF=00000000-0000-4000-8000-00000000268d
LOCD=00000000-0000-4000-8000-00000000268e; DOD=00000000-0000-4000-8000-00000000268f; SOD=00000000-0000-4000-8000-000000002670
DXD=00000000-0000-4000-8000-000000002671
PC=00000000-0000-4000-8000-000000002672; UC=00000000-0000-4000-8000-000000002673
PE=00000000-0000-4000-8000-000000002674; UE=00000000-0000-4000-8000-000000002675
PF=00000000-0000-4000-8000-000000002676; UF=00000000-0000-4000-8000-000000002677
I+=(00000000-0000-4000-8000-0000000026b1)
DLG=00000000-0000-4000-8000-0000000026b2; CHG=00000000-0000-4000-8000-0000000026b3
PG=00000000-0000-4000-8000-0000000026b4; UG=00000000-0000-4000-8000-0000000026b5
A_OUT=$(mktemp); B_OUT=$(mktemp)
trap 'rm -f "$A_OUT" "$B_OUT" "$FAKE_NF"' EXIT
fail=0
TODAY="(now() AT TIME ZONE 'UTC')::date"

SNAP_INPUTS="'{\"rate_schedule_id\":null,\"rate_schedule_version_id\":null,\"rate_schedule_code\":null,\"customer_type\":null,\"partial_period_policy\":null,\"items\":[]}', '{\"pga_factor\":null,\"btu_factor\":null,\"pressure_factor\":null,\"temperature_factor\":null,\"meter_multiplier\":null,\"factor_stack_intermediates\":{}}', '{\"applied\":false}', '{\"jurisdictions\":[],\"exemptions\":[],\"franchise_fees\":[]}', '{\"reads\":[]}'"

bill() {  # $1 n: an issued bill of C at LOC
echo "INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due) VALUES ('${I[$1]}', '$T', 'R26-I$1', '$C', '$LOC', DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00);"
echo "INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class) VALUES ('$T', '${I[$1]}', 0, 'gas', 'base_charge', 'Gas service', 60.00, 60.00, 'regulated');"
echo "INSERT INTO public.invoice_calculation_snapshots (tenant_id, invoice_id, valid_at, recorded_at, snapshot_schema_version, formula_version, rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items) VALUES ('$T', '${I[$1]}', DATE '2026-02-28', now(), 'v1', 'race26', $SNAP_INPUTS, jsonb_build_object('customer_id', '$C'::uuid, 'customer_class', null, 'location_id', '$LOC'::uuid, 'premise_zones', '{}'::jsonb), jsonb_build_object('period_start', DATE '2026-02-01', 'period_end', DATE '2026-02-28', 'days_in_period', 28, 'proration_policy', null), (SELECT jsonb_agg(jsonb_build_object('invoice_line_item_id', l.id, 'charge_type', l.charge_type, 'amount', l.amount)) FROM public.invoice_line_items l WHERE l.invoice_id = '${I[$1]}'));"
echo "UPDATE public.invoices SET status = 'pending' WHERE id = '${I[$1]}';"
}
cite37() {  # $1 customer, $2 fingerprint: the decision this transaction has just recorded
echo "INSERT INTO public.collections_decision_rules (tenant_id, decision_id, state_code, service_type, system_kind, customer_class, ground, disconnect_rule_id, disconnect_tariff_id) SELECT '$T', d.id, 'TX', 'gas', 'distribution', 'residential', 'dangerous_condition', v.r, v.t FROM public.collections_decisions d, (VALUES (md5('danger law/R26')::uuid, NULL::uuid), (NULL, md5('danger tariff/R26')::uuid)) v(r, t) WHERE d.customer_id = '$1' AND d.inputs_fingerprint = '$2' AND d.recorded_txid = txid_current();"
}
dec() {  # $1 id (or DEFAULT), $2 act, $3 invoice (or NULL), $4 location (or NULL), $5 eval, $6 until, $7 supersedes (or NULL), $8 fingerprint
local id="DEFAULT" inv="NULL" loc="NULL" sup="NULL"
[ "$1" != DEFAULT ] && id="'$1'"
[ "$3" != NULL ] && inv="'$3'"
[ "$4" != NULL ] && loc="'$4'"
[ "$7" != NULL ] && sup="'$7'"
echo "INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, location_id, evaluation_date, outcome, valid_until, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ($id, '$T', '$C', '$2', $inv, $loc, $5, 'eligible', $6, $sup, '{}', '$8', 'race-26');"
# v5.4.2-35 (R4): an eligible late fee cites its law and tariff rows in its own transaction.
[ "$2" = late_fee ] && echo "INSERT INTO public.collections_decision_rules (tenant_id, decision_id, state_code, service_type, system_kind, customer_class, late_fee_rule_id, late_fee_tariff_id) SELECT d.tenant_id, d.id, 'TX', 'gas', 'distribution', 'residential', v.rule_id, v.tariff_id FROM public.collections_decisions d, (VALUES ((SELECT r.id FROM public.late_fee_rules r WHERE r.state_code = 'TX' AND r.service_type = 'gas' AND r.customer_class = 'residential' AND 'municipal' = ANY (r.owner_types) AND r.effective_to IS NULL), NULL::uuid), (NULL, md5('tariff/R26')::uuid)) v(rule_id, tariff_id) WHERE d.tenant_id = '$T' AND d.inputs_fingerprint = '$8';"
# v5.4.2-37 (R1): an eligible notice, order or cut-off cites its two rows, for a known danger.
case "$2" in notice|disconnect_order|disconnect_execute) echo "$(cite37 "$C" "$8")" ;; esac
return 0
}
latefee() {  # $1 invoice, $2 decision, $3 number
echo "INSERT INTO public.adhoc_charges (tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date, triggered_by_invoice_id, collections_decision_id) VALUES ('$T', 'R26-$3', '$C', 'late_fee', 'late fee', 5.00, 'regulated', DATE '2026-04-06', '$1', '$2');"
}
dunning() {  # $1 invoice, $2 type, $3 decision (or NULL), $4 date
local d="NULL"
[ "$3" != NULL ] && d="'$3'"
echo "INSERT INTO public.dunning_events (tenant_id, invoice_id, customer_id, event_type, event_date, collections_decision_id) VALUES ('$T', '$1', '$C', '$2', TIMESTAMPTZ '$4', $d);"
}
latefee_id() {  # $1 charge id, $2 invoice, $3 decision, $4 number
echo "INSERT INTO public.adhoc_charges (id, tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date, triggered_by_invoice_id, collections_decision_id) VALUES ('$1', '$T', 'R26-$4', '$C', 'late_fee', 'late fee', 5.00, 'regulated', DATE '2026-04-06', '$2', '$3');"
}
draft() {  # $1 id, $2 number: a draft bill of C at LOC
echo "INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due) VALUES ('$1', '$T', '$2', '$C', '$LOC', DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00);"
}
feeline() {  # $1 bill, $2 charge, $3 line order
echo "INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, regulatory_class, adhoc_charge_id) VALUES ('$T', '$1', $3, 'gas', 'late_fee', 'Late fee', 5.00, 'regulated', '$2');"
}
feepost() {  # $1 charge, $2 (optional) the posting's id
local id="DEFAULT"; [ -n "${2:-}" ] && id="'$2'"
echo "INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id) VALUES ($id, '$T', '$C', DATE '2026-06-05', 'late_fee', 'late fee', 5.00, 'adhoc_charge', '$1');"
}
feeundo() {  # $1 id, $2 the entry it reverses, $3 amount (negative takes back, positive restores)
echo "INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason) VALUES ('$1', '$T', '$C', DATE '2026-06-05', 'adjustment', 'correction', $3, '$2', 'correction');"
}
execute() {  # $1 order, $2 decision (default DX), $3 serial, $4 location number
echo "INSERT INTO public.service_order_field_visits (tenant_id, service_order_id, arrived_at, captured_meter_serial, captured_location_number, outcome, collections_decision_id, evidence_refs, final_reading_id) VALUES ('$T', '$1', now(), '${3:-SN-R}', '${4:-L}', 'executed', '${2:-$DX}', '{photo-1}', (SELECT r.id FROM public.meter_readings r JOIN public.service_orders o ON o.id = '$1' WHERE r.reading_value = 26 AND (r.meter_id = o.meter_id OR (o.meter_id IS NULL AND r.meter_id IN (SELECT m.id FROM public.meters m WHERE m.location_id = o.location_id))) ORDER BY r.meter_id LIMIT 1));"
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
INSERT INTO public.tenants (id, name, slug) VALUES ('$T', 'Race26', 'race26');
INSERT INTO public.users (id, tenant_id, display_name, email, role) VALUES ('$OP', '$T', 'Op', 'op@race26.test', 'operator');
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES ('$C', '$T', 'R26-C', 'residential');
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES ('$LOC', '$T', '$C', 'L', '1 Main', 'Brenham', 'TX', '77833');
INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES ('$MTR', '$T', 'R26-M', 'SN-R', '$LOC', 'gas', DATE '2020-01-01');
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT md5('place/R26')::uuid, 'municipality', 'TX', 'TX-R26', 'Fixture city R26', s.id, DATE '2000-01-01', 'test fixture'
  FROM public.places s WHERE s.kind_code = 'state' AND s.state_code = 'TX';
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, owning_place_id, effective_from, evidence_reference, evidence_date)
VALUES ('$T', 'gas', 'distribution', 'TX', 'municipal', false, md5('place/R26')::uuid, DATE '2000-01-01', 'Fixture charter', DATE '2000-01-01');
INSERT INTO public.late_fee_tariffs (id, tenant_id, state_code, service_type, system_kind, customer_class, effective_from, tariff_reference, terms_kind, terms_version, terms_source)
VALUES (md5('tariff/R26')::uuid, '$T', 'TX', 'gas', 'distribution', 'residential', DATE '2020-01-01', 'Fixture tariff', 'late_fee_tariff', 1, '{"citation": "Fixture tariff, late charge", "charged": "yes", "type": "penalty", "amount": {"kind": "percent", "percent": 5}, "base": {"kind": "current_bill"}, "attaches": {"kind": "days_after_due", "days": 1}, "exempt_programs": {"codes": []}}');
-- v5.4.2-37 (R1): the cut-offs here are for a known danger, which this city's rule
-- cuts off with no notice (its own notices are battery-37's); each cites the two rows.
INSERT INTO public.disconnect_rules (id, state_code, service_type, owner_types, system_kinds, commission_jurisdiction, customer_class, ground, effective_from, source_note, terms_kind, terms_version, terms_source)
VALUES (md5('danger law/R26')::uuid, 'TX', 'gas', '{municipal}', '{distribution}', NULL, 'residential', 'dangerous_condition', DATE '2020-01-01', 'test fixture', 'disconnect', 1, '{"governs": "law", "citation": "Fixture law", "notices": {"kind": "delegated", "note": "fixture"}, "earliest": {"kind": "delegated", "note": "fixture"}, "closed_days": {"kind": "delegated", "note": "fixture"}, "weather": {"kind": "delegated", "note": "fixture"}, "medical": {"kind": "delegated", "note": "fixture"}, "pledge": {"kind": "delegated", "note": "fixture"}, "debts": {"kind": "delegated", "note": "fixture"}, "stops": {"kind": "delegated", "note": "fixture"}, "floor": {"kind": "delegated", "note": "fixture"}, "charge": {"kind": "delegated", "note": "fixture"}}');
INSERT INTO public.disconnect_tariffs (id, tenant_id, state_code, service_type, system_kind, customer_class, ground, effective_from, tariff_reference, terms_kind, terms_version, terms_source)
VALUES (md5('danger tariff/R26')::uuid, '$T', 'TX', 'gas', 'distribution', 'residential', 'dangerous_condition', DATE '2020-01-01', 'Fixture tariff', 'disconnect_tariff', 1, '{"citation": "Fixture tariff", "notices": {"kind": "none"}, "earliest": {"kind": "none"}, "closed_days": {"kind": "none"}, "weather": {"kind": "none"}, "medical": {"kind": "none"}, "pledge": {"kind": "none"}, "debts": {"codes": []}, "stops": {"notice": [], "disconnect_order": [], "disconnect_execute": []}, "floor": {"kind": "none"}, "charge": {"kind": "none"}}');
$(for n in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16; do bill $n; done)
$(draft $DRA R26-DA)
$(draft $DRB R26-DB)
SET LOCAL app.user_id = '$OP';
SET LOCAL ROLE tally_app;
$(dec $DL2 late_fee "${I[2]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL l2)
$(dec $DL3 late_fee "${I[3]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL l3)
$(dec $DN4 notice "${I[4]}" "$LOC" "DATE '2026-04-05'" "DATE '2026-04-20'" NULL n4)
$(dec $DO1 disconnect_order NULL "$LOC" "$TODAY" "$TODAY + 7" NULL o1)
INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, description, customer_id, location_id, collections_decision_id) VALUES ('$SO1', '$T', 'R26-SO1', 'disconnect', 'race', '$C', '$LOC', '$DO1');
$(dec $DO2 disconnect_order NULL "$LOC" "$TODAY" "$TODAY + 7" $DO1 o2)
INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, description, customer_id, location_id, collections_decision_id) VALUES ('$SO2', '$T', 'R26-SO2', 'disconnect', 'race', '$C', '$LOC', '$DO2');
$(dec $DX disconnect_execute NULL "$LOC" "$TODAY" "$TODAY" NULL x)
$(dec $DL7 late_fee "${I[7]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL l7)
$(dec $DL8 late_fee "${I[8]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL l8)
$(dec $DL9 late_fee "${I[9]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL l9)
$(latefee_id $CH7 "${I[7]}" $DL7 ch7)
$(latefee_id $CH8 "${I[8]}" $DL8 ch8)
$(latefee_id $CH9 "${I[9]}" $DL9 ch9)
$(dec $DLA late_fee "${I[10]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL la)
$(dec $DLB late_fee "${I[11]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL lb)
$(dec $DLC late_fee "${I[12]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL lc)
$(dec $DLD late_fee "${I[13]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL ld)
$(dec $DLE late_fee "${I[14]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL le)
$(dec $DLF late_fee "${I[15]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL lf)
$(dec $DLG late_fee "${I[16]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL lg)
$(latefee_id $CHA "${I[10]}" $DLA cha)
$(latefee_id $CHB "${I[11]}" $DLB chb)
$(latefee_id $CHC "${I[12]}" $DLC chc)
$(latefee_id $CHD "${I[13]}" $DLD chd)
$(latefee_id $CHE "${I[14]}" $DLE che)
$(latefee_id $CHF "${I[15]}" $DLF chf)
$(latefee_id $CHG "${I[16]}" $DLG chg)
$(feepost $CHC $PC)
$(feeundo $UC $PC -5.00)
$(feepost $CHE $PE)
$(feeundo $UE $PE -5.00)
$(feepost $CHF $PF)
$(feeundo $UF $PF -5.00)
$(feepost $CHG $PG)
$(feeundo $UG $PG -5.00)
RESET ROLE;
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES
  ('$LOC3', '$T', '$C', 'L3', '3 Main', 'Brenham', 'TX', '77833'), ('$LOC4', '$T', '$C', 'L4', '4 Main', 'Brenham', 'TX', '77833'),
  ('$LOC5', '$T', '$C', 'L5', '5 Main', 'Brenham', 'TX', '77833'), ('$LOC6', '$T', '$C', 'L6', '6 Main', 'Brenham', 'TX', '77833'),
  ('$LOC7', '$T', '$C', 'L7', '7 Main', 'Brenham', 'TX', '77833'), ('$LOC8', '$T', '$C', 'L8', '8 Main', 'Brenham', 'TX', '77833'),
  ('$LOC9', '$T', '$C', 'L9', '9 Main', 'Brenham', 'TX', '77833'), ('$LOCA', '$T', '$C', 'LA', '10 Main', 'Brenham', 'TX', '77833'),
  ('$LOCB', '$T', '$C', 'LB', '11 Main', 'Brenham', 'TX', '77833'), ('$LOCC', '$T', '$C', 'LC', '12 Main', 'Brenham', 'TX', '77833'),
  ('$LOCD', '$T', '$C', 'LD', '13 Main', 'Brenham', 'TX', '77833');
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES ('$C2', '$T', 'R26-C2', 'residential');
INSERT INTO public.meters (tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES
  ('$T', 'R26-M3', 'SN-3', '$LOC3', 'gas', DATE '2020-01-01'), ('$T', 'R26-M4', 'SN-4', '$LOC4', 'gas', DATE '2020-01-01'),
  ('$T', 'R26-M5', 'SN-5', '$LOC5', 'gas', DATE '2020-01-01'), ('$T', 'R26-M7', 'SN-7', '$LOC7', 'gas', DATE '2020-01-01'),
  ('$T', 'R26-M8', 'SN-8', '$LOC8', 'gas', DATE '2020-01-01'), ('$T', 'R26-M9', 'SN-9', '$LOC9', 'gas', DATE '2020-01-01'),
  ('$T', 'R26-MA', 'SN-A', '$LOCA', 'gas', DATE '2020-01-01'), ('$T', 'R26-MB', 'SN-B', '$LOCB', 'gas', DATE '2020-01-01'),
  ('$T', 'R26-MC', 'SN-C', '$LOCC', 'gas', DATE '2020-01-01'), ('$T', 'R26-MD', 'SN-D', '$LOCD', 'gas', DATE '2020-01-01');
INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES
  ('$MTR6', '$T', 'R26-M6', 'SN-6', '$LOC6', 'gas', DATE '2020-01-01');
-- v5.4.2-34 (N2): a final read on every meter, for an execution to cite (r2:
-- a turn-off read on the day, as every execution here arrives now); the
-- utility does not require a notice left at a disconnect (from 2020, loaded
-- before its go-live: it has none).
INSERT INTO public.meter_readings (tenant_id, meter_id, reading_date, reading_value, reading_purpose)
SELECT m.tenant_id, m.id, (now() AT TIME ZONE 'UTC')::date, 26, 'turn_off' FROM public.meters m WHERE m.tenant_id = '$T';
UPDATE public.tenants SET settings = settings || '{"disconnect_notice_left_required": false}'::jsonb WHERE id = '$T';
INSERT INTO public.tenant_configuration_history (tenant_id, config_key, old_value, new_value, effective_from, change_source, change_reason)
VALUES ('$T', 'settings.disconnect_notice_left_required', NULL, 'false', TIMESTAMPTZ '2020-01-01 00:00Z', 'backfill', 'race26: setting as of onboarding');
SET LOCAL ROLE tally_app;
$(dec $DO3 disconnect_order NULL "$LOC3" "$TODAY" "$TODAY + 7" NULL o3)
$(dec $DO4 disconnect_order NULL "$LOC4" "$TODAY" "$TODAY + 7" NULL o4)
$(dec $DO5 disconnect_order NULL "$LOC5" "$TODAY" "$TODAY + 7" NULL o5)
$(dec $DO6 disconnect_order NULL "$LOC6" "$TODAY" "$TODAY + 7" NULL o6)
$(dec $DO7 disconnect_order NULL "$LOC7" "$TODAY" "$TODAY + 7" NULL o7)
$(dec $DO8 disconnect_order NULL "$LOC8" "$TODAY" "$TODAY + 7" NULL o8)
$(dec $DO9 disconnect_order NULL "$LOC9" "$TODAY" "$TODAY + 7" NULL o9)
$(dec $DOA disconnect_order NULL "$LOCA" "$TODAY" "$TODAY + 7" NULL oa)
$(dec $DOB disconnect_order NULL "$LOCB" "$TODAY" "$TODAY + 7" NULL ob)
$(dec $DOC disconnect_order NULL "$LOCC" "$TODAY" "$TODAY + 7" NULL oc)
$(dec $DOD disconnect_order NULL "$LOCD" "$TODAY" "$TODAY + 7" NULL od)
INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, description, customer_id, location_id, collections_decision_id) VALUES
  ('$SO3', '$T', 'R26-SO3', 'disconnect', 'race', '$C', '$LOC3', '$DO3'), ('$SO4', '$T', 'R26-SO4', 'disconnect', 'race', '$C', '$LOC4', '$DO4'),
  ('$SO5', '$T', 'R26-SO5', 'disconnect', 'race', '$C', '$LOC5', '$DO5'),
  ('$SO7', '$T', 'R26-SO7', 'disconnect', 'race', '$C', '$LOC7', '$DO7'), ('$SO8', '$T', 'R26-SO8', 'disconnect', 'race', '$C', '$LOC8', '$DO8'),
  ('$SO9', '$T', 'R26-SO9', 'disconnect', 'race', '$C', '$LOC9', '$DO9'),
  ('$SOA', '$T', 'R26-SOA', 'disconnect', 'race', '$C', '$LOCA', '$DOA'), ('$SOB', '$T', 'R26-SOB', 'disconnect', 'race', '$C', '$LOCB', '$DOB'),
  ('$SOC', '$T', 'R26-SOC', 'disconnect', 'race', '$C', '$LOCC', '$DOC'),
  ('$SOD', '$T', 'R26-SOD', 'disconnect', 'race', '$C', '$LOCD', '$DOD');
$(dec $DX3 disconnect_execute NULL "$LOC3" "$TODAY" "$TODAY" NULL x3)
$(dec $DX4 disconnect_execute NULL "$LOC4" "$TODAY" "$TODAY" NULL x4)
$(dec $DX5 disconnect_execute NULL "$LOC5" "$TODAY" "$TODAY" NULL x5)
$(dec $DX7 disconnect_execute NULL "$LOC7" "$TODAY" "$TODAY" NULL x7)
$(dec $DX8 disconnect_execute NULL "$LOC8" "$TODAY" "$TODAY" NULL x8)
$(dec $DX9 disconnect_execute NULL "$LOC9" "$TODAY" "$TODAY" NULL x9)
$(dec $DXA disconnect_execute NULL "$LOCA" "$TODAY" "$TODAY" NULL xa)
$(dec $DXB disconnect_execute NULL "$LOCB" "$TODAY" "$TODAY" NULL xb)
$(dec $DXC disconnect_execute NULL "$LOCC" "$TODAY" "$TODAY" NULL xc)
$(dec $DXD disconnect_execute NULL "$LOCD" "$TODAY" "$TODAY" NULL xd)
COMMIT;
SQL

waiting() {  # 1: B seen blocked by A; 0: never seen; E: the monitor query itself failed every time (r5, Codex S1)
local n i ok=0 o
for i in 1 2 3 4 5 6 7 8 9 10; do
  if o=$(monq -c "SELECT pg_stat_clear_snapshot(); SELECT count(*) FROM pg_stat_activity b JOIN pg_stat_activity a ON a.datname = b.datname AND a.application_name = 'race26_a' WHERE b.datname = current_database() AND b.application_name = 'race26_b' AND a.pid = ANY (pg_blocking_pids(b.pid))" 2>/dev/null); then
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
SET application_name = 'race26_a';
BEGIN;
$AS_OP
$1
SELECT pg_sleep(3);
COMMIT;
SQL
APID=$!
sleep 1
"${PSQL[@]}" >"$B_OUT" 2>&1 <<SQL &
SET application_name = 'race26_b';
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
BST=2 OUT='psql: error: connection to server on socket "/var/run/postgresql/.s.PGSQL.5432" failed: FATAL:  database "r26" does not exist'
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

# CR1
two "$(dec DEFAULT late_fee "${I[1]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL a)" \
    "$(dec DEFAULT late_fee "${I[1]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL b)"
verdict "CR1 two first decisions for one subject: the second waits on the subject, then is refused (one live)" 1 "[C4a]" \
  "SELECT count(*) FROM public.collections_decisions WHERE inputs_fingerprint = 'b'"

# CR2
two "$(dec DEFAULT late_fee "${I[2]}" NULL "DATE '2026-04-06'" "DATE '2026-04-10'" $DL2 l2b)" "$(latefee "${I[2]}" $DL2 cr2)"
verdict "CR2 a late fee citing a decision being superseded: it waits, then is refused (the newer decision is live)" 1 "[A4]" \
  "SELECT count(*) FROM public.adhoc_charges WHERE charge_number = 'R26-cr2'"

# CR3
two "$(latefee "${I[3]}" $DL3 cr3)" "$(dec DEFAULT late_fee "${I[3]}" NULL "DATE '2026-04-06'" "DATE '2026-04-10'" $DL3 l3b)"
verdict "CR3 a supersession while an act cites the live decision: it waits, then is admitted" 0 "" \
  "SELECT count(*) FROM public.collections_decisions WHERE inputs_fingerprint = 'l3b'"

# CR4
two "$(dunning "${I[4]}" shutoff_notice_sent $DN4 '2026-04-10 12:00Z')" "$(dunning "${I[4]}" shutoff_notice_sent $DN4 '2026-04-11 12:00Z')"
verdict "CR4 two shutoff notices under one decision: the second waits, then is refused" 1 "dunning_events_one_per_decision" \
  "SELECT count(*) FROM public.dunning_events WHERE invoice_id = '${I[4]}' AND event_date = TIMESTAMPTZ '2026-04-11 12:00Z'"

# CR5
two "$(execute $SO1)" "$(execute $SO2)"
verdict "CR5 two executions under one execute decision: the second waits, then is refused" 1 "service_order_field_visits_one_per_decision" \
  "SELECT count(*) FROM public.service_order_field_visits WHERE service_order_id = '$SO2'"

# CR6
two "$(dunning "${I[5]}" reminder_sent NULL '2026-04-10 12:00Z')" "$(dunning "${I[5]}" payment_plan_created NULL '2026-04-11 12:00Z')"
verdict "CR6 two events on one bill: the second waits on the bill, then is admitted" 0 "" \
  "SELECT count(*) FROM public.dunning_events WHERE invoice_id = '${I[5]}' AND event_type = 'payment_plan_created'"
expect "CR6b … its previous stage is the one the first moved the bill to, and the bill follows the second" \
  "SELECT (SELECT previous_stage FROM public.dunning_events WHERE invoice_id = '${I[5]}' AND event_type = 'payment_plan_created') || '/' || (SELECT dunning_stage FROM public.invoices WHERE id = '${I[5]}')" \
  "reminder_sent/payment_plan"

# CR7, CR7b, CR7c, CR7d: one session each, under REPEATABLE READ.
one "CR7 a decision under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
$(dec DEFAULT late_fee "${I[6]}" NULL "DATE '2026-04-05'" "DATE '2026-04-10'" NULL rr)
COMMIT;" "25000" "SELECT count(*) FROM public.collections_decisions WHERE inputs_fingerprint = 'rr'"
one "CR7b an act under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
$(dunning "${I[4]}" shutoff_notice_sent $DN4 '2026-04-12 12:00Z')
COMMIT;" "25000" "SELECT count(*) FROM public.dunning_events WHERE invoice_id = '${I[4]}' AND event_date = TIMESTAMPTZ '2026-04-12 12:00Z'"
one "CR7c a late-fee line under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
$(feeline $DRA $CH9 9)
COMMIT;" "25000" "SELECT count(*) FROM public.invoice_line_items WHERE adhoc_charge_id = '$CH9'"
one "CR7d a late-fee posting under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
$(feepost $CH9)
COMMIT;" "25000" "SELECT count(*) FROM public.account_ledger WHERE reference_id = '$CH9'"

# CR8
two "UPDATE public.service_orders SET status = 'cancelled', cancellation_reason = 'race' WHERE id = '$SO3';" "$(execute $SO3 $DX3 SN-3 L3)"
verdict "CR8 an execution while the order is being cancelled: it waits on the order, then is refused" 1 "[F1b]" \
  "SELECT count(*) FROM public.service_order_field_visits WHERE service_order_id = '$SO3'"

# CR8b
two "$(execute $SO4 $DX4 SN-4 L4)" "UPDATE public.service_orders SET status = 'cancelled', cancellation_reason = 'race' WHERE id = '$SO4';"
verdict "CR8b a cancellation while the order is being executed: it waits, then is refused" 1 "[F4d]" \
  "SELECT count(*) FROM public.service_orders WHERE id = '$SO4' AND status = 'cancelled'"

# CR8c
two "$(execute $SO5 $DX5 SN-5 L5)" "UPDATE public.service_orders SET status = 'cancelled', cancellation_reason = 'race' WHERE id = '$SO5';" "ISOLATION LEVEL REPEATABLE READ"
verdict "CR8c a cancellation at REPEATABLE READ while the order is being executed: it waits, then is refused (25000)" 1 "[F4f]" \
  "SELECT count(*) FROM public.service_orders WHERE id = '$SO5' AND status = 'cancelled'"
# CR8e
two "$(execute $SOA $DXA SN-A LA)" "UPDATE public.service_orders SET status = 'cancelled', cancellation_reason = 'race' WHERE id = '$SOA';" "ISOLATION LEVEL SERIALIZABLE"
verdict "CR8e a cancellation at SERIALIZABLE while the order is being executed: it waits, then is refused (25000)" 1 "[F4f]" \
  "SELECT count(*) FROM public.service_orders WHERE id = '$SOA' AND status = 'cancelled'"

expect "CR8d … the order stays open with its execution" \
  "SELECT o.status || '/' || count(v.*) FROM public.service_orders o LEFT JOIN public.service_order_field_visits v ON v.service_order_id = o.id AND v.outcome = 'executed' WHERE o.id = '$SO5' GROUP BY o.status" \
  "open/1"

# CR9
two "INSERT INTO public.collections_decisions (tenant_id, customer_id, act, location_id, evaluation_date, outcome, active_conditions, governing_condition, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('$T', '$C', 'disconnect_order', '$LOC6', $TODAY, 'blocked', '{medical_hold}', 'medical_hold', '$DO6', '{}', 'o6b', 'race-26');" \
    "INSERT INTO public.collections_decisions (tenant_id, customer_id, act, location_id, meter_id, evaluation_date, outcome, valid_until, inputs, inputs_fingerprint, calculated_by) VALUES ('$T', '$C', 'disconnect_order', '$LOC6', '$MTR6', $TODAY, 'eligible', $TODAY + 7, '{}', 'o6m', 'race-26');
     $(cite37 $C o6m)
     INSERT INTO public.service_orders (tenant_id, order_number, order_type, description, customer_id, location_id, meter_id, collections_decision_id)
     SELECT '$T', 'R26-SO6M', 'disconnect', 'race', '$C', '$LOC6', '$MTR6', id FROM public.collections_decisions WHERE inputs_fingerprint = 'o6m';"
verdict "CR9 an order under a meter's eligible decision while the location's decision turns blocked: it waits, then is refused" 1 "[A10]" \
  "SELECT count(*) FROM public.service_orders WHERE order_number = 'R26-SO6M'"

# CR10, CR10b: three committed transactions, real time between them.
late_sync() {  # $1 label, $2 location, $3 order, $4 execute decision, $5 serial, $6 location number, $7 successor outcome
local at succ st n
if ! at=$("${PSQL[@]}" -c "SELECT now()" 2>&1) || [ -z "$at" ]; then echo "BROKEN $1: setup (the arrival): $at"; fail=1; return; fi
sleep 1
if [ "$7" = blocked ]; then
  succ="INSERT INTO public.collections_decisions (tenant_id, customer_id, act, location_id, evaluation_date, outcome, active_conditions, governing_condition, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('$T', '$C', 'disconnect_execute', '$2', $TODAY, 'blocked', '{payment_pending}', 'payment_pending', '$4', '{}', 's$4', 'race-26');"
else
  succ="INSERT INTO public.collections_decisions (tenant_id, customer_id, act, location_id, evaluation_date, outcome, valid_until, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('$T', '$C', 'disconnect_execute', '$2', $TODAY, 'eligible', $TODAY, '$4', '{}', 's$4', 'race-26'); $(cite37 $C "s$4")"
fi
OUT=$("${PSQL[@]}" 2>&1 <<SQL
BEGIN;
$AS_OP
$succ
COMMIT;
SQL
); st=$?
if [ "$st" -ne 0 ]; then echo "BROKEN $1: setup (the successor): $OUT"; fail=1; return; fi
OUT=$("${PSQL[@]}" 2>&1 <<SQL
BEGIN;
$AS_OP
INSERT INTO public.service_order_field_visits (tenant_id, service_order_id, arrived_at, captured_meter_serial, captured_location_number, outcome, collections_decision_id, evidence_refs, final_reading_id) VALUES ('$T', '$3', TIMESTAMPTZ '$at', '$5', '$6', 'executed', '$4', '{photo-1}', (SELECT r.id FROM public.meter_readings r JOIN public.service_orders o ON o.id = '$3' WHERE r.reading_value = 26 AND (r.meter_id = o.meter_id OR (o.meter_id IS NULL AND r.meter_id IN (SELECT m.id FROM public.meters m WHERE m.location_id = o.location_id))) ORDER BY r.meter_id LIMIT 1));
COMMIT;
SQL
); st=$?
if [ "$st" -eq 0 ]; then
  n=$(readback "SELECT count(*) FROM public.service_order_field_visits WHERE service_order_id = '$3' AND outcome = 'executed'") \
    || { echo "BROKEN $1: the sync succeeded, and could not be read back"; fail=1; return; }
  if [ "$n" -eq 1 ]; then echo "PASS $1"; else echo "BROKEN $1: the sync succeeded and recorded $n executions"; fail=1; fi
elif echo "$OUT" | grep -qE 'ERROR:  23[0-9A-Z]{3}'; then echo "FAIL $1: damage: the late sync was refused: $OUT"; fail=1;
else echo "BROKEN $1: $OUT"; fail=1; fi
}
late_sync "CR10 the crew acted under X; the core re-evaluated (eligible) before the sync: the sync citing X is recorded" "$LOC7" "$SO7" "$DX7" SN-7 L7 eligible
late_sync "CR10b … the core blocked it before the sync: the sync citing X is still recorded (the act came first)" "$LOC9" "$SO9" "$DX9" SN-9 L9 blocked

# CR11, CR11b
two "UPDATE public.service_locations SET customer_id = '$C2' WHERE id = '$LOCB';" "$(execute $SOB $DXB SN-B LB)"
verdict "CR11b an execution while the premises are being transferred: it waits, then is refused" 1 "[F2g]" \
  "SELECT count(*) FROM public.service_order_field_visits WHERE service_order_id = '$SOB'"
two "$(execute $SO8 $DX8 SN-8 L8)" "UPDATE public.service_locations SET customer_id = '$C2' WHERE id = '$LOC8';"
verdict "CR11 a transfer while the premises are being disconnected: it waits on the location's row, then is admitted" 0 "" \
  "SELECT count(*) FROM public.service_locations WHERE id = '$LOC8' AND customer_id = '$C2'"

# CR12, CR13, CR14: one late-fee charge, two writers (r4).
two "$(feeline $DRA $CH7 7)" "$(feeline $DRB $CH7 7)"
verdict "CR12 a late-fee charge billed on two bills at once: the second waits on the charge, then is refused" 1 "[A12]" \
  "SELECT count(*) - 1 FROM public.invoice_line_items WHERE adhoc_charge_id = '$CH7'"
two "$(feepost $CH8)" "$(feepost $CH8)"
verdict "CR13 a late-fee charge posted twice at once: the second waits on the charge, then is refused" 1 "[A13]" \
  "SELECT count(*) - 1 FROM public.account_ledger WHERE reference_id = '$CH8'"
two "$(feepost $CH9)" "$(feeline $DRB $CH9 9)"
verdict "CR14 a late-fee charge billed while it is being posted: it waits on the charge, then is refused (one route)" 1 "[A14]" \
  "SELECT count(*) FROM public.invoice_line_items WHERE adhoc_charge_id = '$CH9'"
two "$(feeline $DRA $CHD 13)" "$(feepost $CHD)"
verdict "CR14b a late-fee charge posted while it is being billed: it waits on the charge, then is refused (one route)" 1 "[A14]" \
  "SELECT count(*) FROM public.account_ledger WHERE reference_id = '$CHD'"

# CR16, CR16b: the charge read FOR SHARE (r5, Opus S2, Fable S3).
two "UPDATE public.adhoc_charges SET status = 'waived', waive_reason = 'race' WHERE id = '$CHA';" "$(feeline $DRB $CHA 10)"
verdict "CR16 a late-fee charge billed while it is being waived: it waits on the charge's row, then is refused" 1 "[A12]" \
  "SELECT count(*) FROM public.invoice_line_items WHERE adhoc_charge_id = '$CHA'"
two "UPDATE public.adhoc_charges SET status = 'waived', waive_reason = 'race' WHERE id = '$CHB';" "$(feepost $CHB)"
verdict "CR16b a late-fee charge posted while it is being waived: it waits on the charge's row, then is refused" 1 "[A13]" \
  "SELECT count(*) FROM public.account_ledger WHERE reference_id = '$CHB'"

# CR17: a restoration under REPEATABLE READ (r5, Opus S2).
one "CR17 a row restoring a late-fee posting under REPEATABLE READ is refused" "BEGIN ISOLATION LEVEL REPEATABLE READ;
$AS_OP
$(feeundo 00000000-0000-4000-8000-000000002678 $UC 5.00)
COMMIT;" "25000" "SELECT count(*) FROM public.account_ledger WHERE reverses_ledger_entry_id = '$UC'"

# CR18, CR18b: a restoration and a bill line of one charge (r5, Codex B1, Fable B1, Opus B2).
two "$(feeundo 00000000-0000-4000-8000-000000002679 $UE 5.00)" "$(feeline $DRB $CHE 14)"
verdict "CR18 a late-fee charge billed while its taken-back posting is being restored: it waits, then is refused (one route)" 1 "[A14]" \
  "SELECT count(*) FROM public.invoice_line_items WHERE adhoc_charge_id = '$CHE'"
two "$(feeline $DRA $CHF 15)" "$(feeundo 00000000-0000-4000-8000-00000000267a $UF 5.00)"
verdict "CR18b a taken-back late-fee posting restored while the charge is being billed: it waits, then is refused (one route)" 1 "[A14]" \
  "SELECT count(*) FROM public.account_ledger WHERE reverses_ledger_entry_id = '$UF'"

# CR19: the restoring branch reads the charge FOR SHARE (r6, Fable r5 N5).
two "UPDATE public.adhoc_charges SET status = 'waived', waive_reason = 'race' WHERE id = '$CHG';" "$(feeundo 00000000-0000-4000-8000-0000000026b6 $UG 5.00)"
verdict "CR19 a taken-back late-fee posting restored while its charge is being waived: it waits on the charge's row, then is refused" 1 "[A13]" \
  "SELECT count(*) FROM public.account_ledger WHERE reverses_ledger_entry_id = '$UG'"

# CR15: a decision whose transaction began before an execution it did not see (r4, Opus S1).
"${PSQL[@]}" >"$A_OUT" 2>&1 <<SQL &
BEGIN;
$AS_OP
SELECT pg_sleep(2);
INSERT INTO public.collections_decisions (tenant_id, customer_id, act, location_id, evaluation_date, outcome, active_conditions, governing_condition, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('$T', '$C', 'disconnect_execute', '$LOCC', $TODAY, 'blocked', '{payment_pending}', 'payment_pending', '$DXC', '{}', 'sxc', 'race-26');
COMMIT;
SQL
APID=$!
sleep 0.7
OUT=$("${PSQL[@]}" 2>&1 <<SQL
BEGIN;
$AS_OP
$(execute $SOC $DXC SN-C LC)
COMMIT;
SQL
); BST=$?
wait $APID; AST=$?
if [ "$BST" -ne 0 ]; then echo "BROKEN CR15: the execution was refused: $OUT"; fail=1
elif [ "$AST" -ne 0 ] && grep -q "40001" "$A_OUT"; then
  n=$(readback "SELECT count(*) FROM public.collections_decisions WHERE inputs_fingerprint = 'sxc'") || n=x
  if [ "$n" = 0 ]; then echo "PASS CR15 a decision begun before an execution it did not see is refused 40001"
  else echo "BROKEN CR15: refused, and the readback gave [$n]"; fail=1; fi
elif [ "$AST" -eq 0 ]; then
  n=$(readback "SELECT count(*) FROM public.collections_decisions WHERE inputs_fingerprint = 'sxc' AND created_at < (SELECT arrived_at FROM public.service_order_field_visits WHERE service_order_id = '$SOC')") || n=x
  if [ "$n" = 1 ]; then echo "FAIL CR15: damage: the block is recorded before the arrival of an execution that never saw it"
  else echo "BROKEN CR15: A was admitted and the readback gave [$n]"; fi
  fail=1
else echo "BROKEN CR15: A failed for another reason: $(cat "$A_OUT")"; fail=1; fi
OUT=$("${PSQL[@]}" 2>&1 <<SQL
BEGIN;
$AS_OP
INSERT INTO public.collections_decisions (tenant_id, customer_id, act, location_id, evaluation_date, outcome, active_conditions, governing_condition, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('$T', '$C', 'disconnect_execute', '$LOCC', $TODAY, 'blocked', '{payment_pending}', 'payment_pending', '$DXC', '{}', 'sxc', 'race-26');
COMMIT;
SQL
); st=$?
if [ "$st" -ne 0 ]; then echo "BROKEN CR15b: the retry failed: $OUT"; fail=1
elif ! n=$(readback "SELECT count(*) FROM public.collections_decisions WHERE inputs_fingerprint = 'sxc'"); then echo "BROKEN CR15b: the retry's row could not be read back"; fail=1
elif [ "$n" = 1 ]; then echo "PASS CR15b … its retry is admitted"
else echo "BROKEN CR15b: the retry succeeded and [$n] rows read back"; fail=1; fi

# CR15c: the execution arrives at A's very instant (r5, Fable N2). A prints its
# now(), waits; B records the execution with that arrival; A writes the block.
"${PSQL[@]}" >"$A_OUT" 2>&1 <<SQL &
BEGIN;
$AS_OP
SELECT 'A-NOW ' || now();
SELECT pg_sleep(3);
INSERT INTO public.collections_decisions (tenant_id, customer_id, act, location_id, evaluation_date, outcome, active_conditions, governing_condition, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('$T', '$C', 'disconnect_execute', '$LOCD', $TODAY, 'blocked', '{payment_pending}', 'payment_pending', '$DXD', '{}', 'sxd', 'race-26');
COMMIT;
SQL
APID=$!
at=""
for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
  at=$(grep -o 'A-NOW .*' "$A_OUT" 2>/dev/null | head -1 | cut -c7-); [ -n "$at" ] && break; sleep 0.1
done
if [ -z "$at" ]; then
  wait $APID; echo "BROKEN CR15c: A never printed its instant: $(cat "$A_OUT")"; fail=1
else
  OUT=$("${PSQL[@]}" 2>&1 <<SQL
BEGIN;
$AS_OP
INSERT INTO public.service_order_field_visits (tenant_id, service_order_id, arrived_at, captured_meter_serial, captured_location_number, outcome, collections_decision_id, evidence_refs, final_reading_id) VALUES ('$T', '$SOD', TIMESTAMPTZ '$at', 'SN-D', 'LD', 'executed', '$DXD', '{photo-1}', (SELECT r.id FROM public.meter_readings r JOIN public.service_orders o ON o.id = '$SOD' WHERE r.reading_value = 26 AND (r.meter_id = o.meter_id OR (o.meter_id IS NULL AND r.meter_id IN (SELECT m.id FROM public.meters m WHERE m.location_id = o.location_id))) ORDER BY r.meter_id LIMIT 1));
COMMIT;
SQL
); BST=$?
  wait $APID; AST=$?
  if [ "$BST" -ne 0 ]; then echo "BROKEN CR15c: the execution was refused: $OUT"; fail=1
  elif [ "$AST" -ne 0 ] && grep -q "40001" "$A_OUT"; then
    n=$(readback "SELECT count(*) FROM public.collections_decisions WHERE inputs_fingerprint = 'sxd'") || n=x
    if [ "$n" = 0 ]; then echo "PASS CR15c a decision whose transaction began at the very instant of an execution's arrival is refused 40001"
    else echo "BROKEN CR15c: refused, and the readback gave [$n]"; fail=1; fi
  elif [ "$AST" -eq 0 ]; then
    n=$(readback "SELECT count(*) FROM public.collections_decisions WHERE inputs_fingerprint = 'sxd' AND created_at <= (SELECT arrived_at FROM public.service_order_field_visits WHERE service_order_id = '$SOD')") || n=x
    if [ "$n" = 1 ]; then echo "FAIL CR15c: damage: the block is recorded at the arrival of an execution that never saw it"
    else echo "BROKEN CR15c: A was admitted and the readback gave [$n]"; fi
    fail=1
  else echo "BROKEN CR15c: A failed for another reason: $(cat "$A_OUT")"; fail=1; fi
fi
OUT=$("${PSQL[@]}" 2>&1 <<SQL
BEGIN;
$AS_OP
INSERT INTO public.collections_decisions (tenant_id, customer_id, act, location_id, evaluation_date, outcome, active_conditions, governing_condition, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('$T', '$C', 'disconnect_execute', '$LOCD', $TODAY, 'blocked', '{payment_pending}', 'payment_pending', '$DXD', '{}', 'sxd', 'race-26');
COMMIT;
SQL
); st=$?
if [ "$st" -ne 0 ]; then echo "BROKEN CR15d: the retry failed: $OUT"; fail=1
elif ! n=$(readback "SELECT count(*) FROM public.collections_decisions WHERE inputs_fingerprint = 'sxd'"); then echo "BROKEN CR15d: the retry's row could not be read back"; fail=1
elif [ "$n" = 1 ]; then echo "PASS CR15d … its retry is admitted"
else echo "BROKEN CR15d: the retry succeeded and [$n] rows read back"; fail=1; fi

exit $fail

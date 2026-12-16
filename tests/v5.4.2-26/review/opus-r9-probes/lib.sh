# Opus r6 probe helpers: emit SQL. Fixtures on the race script's committed tenant/customer.
T=00000000-0000-4000-8000-0000000026f0
OP=00000000-0000-4000-8000-0000000026f1
C=00000000-0000-4000-8000-0000000026f2
LOC=00000000-0000-4000-8000-0000000026f3
SNAP_INPUTS="'{\"rate_schedule_id\":null,\"rate_schedule_version_id\":null,\"rate_schedule_code\":null,\"customer_type\":null,\"partial_period_policy\":null,\"items\":[]}', '{\"pga_factor\":null,\"btu_factor\":null,\"pressure_factor\":null,\"temperature_factor\":null,\"meter_multiplier\":null,\"factor_stack_intermediates\":{}}', '{\"applied\":false}', '{\"jurisdictions\":[],\"exemptions\":[],\"franchise_fees\":[]}', '{\"reads\":[]}'"
u() { printf '00000000-0000-4000-8000-%012x' $((0x7700000000 + $1)); }  # u N
inv() { u $((1000 + $1)); }; dec() { u $((2000 + $1)); }; chg() { u $((3000 + $1)); }
DRAFT=$(u 999)
fixtures() {  # $@: fee numbers; as owner then tally_app
echo "BEGIN;"
for n in "$@"; do I=$(inv $n)
echo "INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due) VALUES ('$I', '$T', 'OP7-I$n', '$C', '$LOC', DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00);"
echo "INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class) VALUES ('$T', '$I', 0, 'gas', 'base_charge', 'Gas service', 60.00, 60.00, 'regulated');"
echo "INSERT INTO public.invoice_calculation_snapshots (tenant_id, invoice_id, valid_at, recorded_at, snapshot_schema_version, formula_version, rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items) VALUES ('$T', '$I', DATE '2026-02-28', now(), 'v1', 'op7', $SNAP_INPUTS, jsonb_build_object('customer_id', '$C'::uuid, 'customer_class', null, 'location_id', '$LOC'::uuid, 'premise_zones', '{}'::jsonb), jsonb_build_object('period_start', DATE '2026-02-01', 'period_end', DATE '2026-02-28', 'days_in_period', 28, 'proration_policy', null), (SELECT jsonb_agg(jsonb_build_object('invoice_line_item_id', l.id, 'charge_type', l.charge_type, 'amount', l.amount)) FROM public.invoice_line_items l WHERE l.invoice_id = '$I'));"
echo "UPDATE public.invoices SET status = 'pending' WHERE id = '$I';"
done
echo "INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due) VALUES ('$DRAFT', '$T', 'OP7-DRAFT', '$C', '$LOC', DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00);"
echo "SET LOCAL app.user_id = '$OP';"
echo "SET LOCAL ROLE tally_app;"
for n in "$@"; do
echo "INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, location_id, evaluation_date, outcome, valid_until, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('$(dec $n)', '$T', '$C', 'late_fee', '$(inv $n)', NULL, DATE '2026-04-05', 'eligible', DATE '2026-04-10', NULL, '{}', 'op7-$n', 'opus-r7');"
echo "INSERT INTO public.adhoc_charges (id, tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date, triggered_by_invoice_id, collections_decision_id) VALUES ('$(chg $n)', '$T', 'OP7-K$n', '$C', 'late_fee', 'late fee', 5.00, 'regulated', DATE '2026-04-06', '$(inv $n)', '$(dec $n)');"
done
}
row() {  # $1 id, $2 parent (or NULL), $3 amount, $4 type, $5 charge ref (optional)
local par="NULL" rt="NULL" ri="NULL" rr="NULL"
[ "$2" != NULL ] && { par="'$2'"; rr="'correction'"; }
[ -n "${5:-}" ] && { rt="'adhoc_charge'"; ri="'$5'"; }
echo "INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('$1', '$T', '$C', DATE '2026-06-05', '$4', 'op7', $3, $rt, $ri, $par, $rr)"
}
try() {  # $1 label, $2 sql
echo "DO \$\$ BEGIN EXECUTE \$q\$$2\$q\$; RAISE NOTICE 'ADMITTED  %', '$1'; EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'REFUSED   % -> % %', '$1', SQLSTATE, left(SQLERRM, 230); END \$\$;"
}
line() {  # $1 charge, $2 order
echo "INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, regulatory_class, adhoc_charge_id) VALUES ('$T', '$DRAFT', $2, 'gas', 'late_fee', 'Late fee', 5.00, 'regulated', '$1')"
}
held() {  # $1 label, $2 charge
echo "SELECT 'HELD $1: net=' || public.collections_late_fee_net('$2') || ' written_off=' || public.collections_late_fee_written_off('$2');"
}

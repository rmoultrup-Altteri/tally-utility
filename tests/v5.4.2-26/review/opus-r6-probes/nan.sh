. ./lib.sh
fixtures 10 11
K=$(chg 10); P=$(u 401); U=$(u 402); W=$(u 403)
try "PN1 charge of Infinity" "INSERT INTO public.adhoc_charges (tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date, triggered_by_invoice_id, collections_decision_id) VALUES ('$T', 'OP6-INF', '$C', 'late_fee', 'x', 'Infinity', 'regulated', DATE '2026-04-06', '$(inv 11)', '$(dec 11)')"
try "PN2 charge of NaN" "INSERT INTO public.adhoc_charges (tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date, triggered_by_invoice_id, collections_decision_id) VALUES ('$T', 'OP6-NAN', '$C', 'late_fee', 'x', 'NaN', 'regulated', DATE '2026-04-06', '$(inv 11)', '$(dec 11)')"
try "PN3 a NaN charge made by update" "UPDATE public.adhoc_charges SET amount = 'NaN' WHERE id = '$(chg 11)'"
try "PN4 K10 posted, taken back" "$(row $P NULL 5.00 late_fee $K); $(row $U $P -5.00 adjustment)"
try "PN5 a NaN restoration" "$(row $(u 404) $U "'NaN'" adjustment)"
try "PN6 written off, then a NaN recovery" "$(row $(u 405) $U 5.00 adjustment) ; $(row $W $(u 405) -5.00 write_off); $(row $(u 406) $W "'NaN'" write_off_recovery)"
echo "ROLLBACK;"

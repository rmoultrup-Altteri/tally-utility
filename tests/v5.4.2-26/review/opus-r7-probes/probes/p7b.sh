. ./lib.sh
fixtures 11
K=$(chg 11); P=$(u 401); TB=$(u 402)
try "N0 K posted, taken back" "$(row $P NULL 5.00 late_fee $K); $(row $TB $P -5.00 adjustment)"
try "N1 +1 restoring the take-back, reference_type adhoc_charge, reference_id NULL" "INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-0000000026f0','00000000-0000-4000-8000-0000000026f2',DATE '2026-06-05','adjustment','op7',1.00,'adhoc_charge',NULL,'$TB','correction')"
try "N2 -1 under the posting, reference_type adhoc_charge, reference_id NULL" "INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-0000000026f0','00000000-0000-4000-8000-0000000026f2',DATE '2026-06-05','adjustment','op7',-1.00,'adhoc_charge',NULL,'$P','correction')"
echo "ROLLBACK;"

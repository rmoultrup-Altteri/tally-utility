. ./lib.sh
fixtures 4 6
K4=$(chg 4); K6=$(chg 6)
P=$(u 141)
try "PD0 K4 posted" "$(row $P NULL 5.00 late_fee $K4)"
G1=$(u 143); G2=$(u 144); W1=$(u 145); W2=$(u 146); TOP=$(u 147)
try "PD1 ONE STATEMENT: g1 +5, g2 +5 (naming top, later in the statement), WO -5 under each, top -5 under the posting" "INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason) VALUES ('$G1','$T','$C',DATE '2026-06-05','adjustment','op6',5.00,'$TOP','correction'), ('$G2','$T','$C',DATE '2026-06-05','adjustment','op6',5.00,'$TOP','correction'), ('$W1','$T','$C',DATE '2026-06-05','write_off','op6',-5.00,'$G1','correction'), ('$W2','$T','$C',DATE '2026-06-05','write_off','op6',-5.00,'$G2','correction'), ('$TOP','$T','$C',DATE '2026-06-05','adjustment','op6',-5.00,'$P','correction')"
held "PD1 (net, written_off)" $K4
try "PD2 recover W1 by 5" "$(row $(u 148) $W1 5.00 write_off_recovery)"
try "PD3 line of K4" "$(line $K4 52)"
try "PD4 repost K4" "$(row $(u 149) NULL 5.00 late_fee $K4)"
# PD5: waived charge, one statement, a positive row skips A13's status check (net 0 from the pair)
P=$(u 161); G=$(u 162); TOP=$(u 163)
try "PD5a K6 posted, then waived" "$(row $P NULL 5.00 late_fee $K6); UPDATE public.adhoc_charges SET status='waived', waive_reason='op6' WHERE id='$K6'"
try "PD5b ONE STATEMENT on waived K6: +5 naming top (later), top -5 under the posting" "INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason) VALUES ('$G','$T','$C',DATE '2026-06-05','adjustment','op6',5.00,'$TOP','correction'), ('$TOP','$T','$C',DATE '2026-06-05','adjustment','op6',-5.00,'$P','correction')"
held "PD5 (net, written_off)" $K6
echo "ROLLBACK;"

. ./lib.sh
fixtures 1 2 3 4 5
K1=$(chg 1); K2=$(chg 2); K3=$(chg 3); K4=$(chg 4); K5=$(chg 5)
# PA: positive write-off, its (negative) recovery, and a row restoring that recovery
P=$(u 101); U=$(u 102); WP=$(u 103); RN=$(u 104); X=$(u 105)
try "PA1 K1 post 5, take back -5, write off the credit +2 (positive WO), recover -2 under it" "$(row $P NULL 5.00 late_fee $K1); $(row $U $P -5.00 adjustment); $(row $WP $U 2.00 write_off); $(row $RN $WP -2.00 write_off_recovery)"
held "PA1 (expect 0/0)" $K1
try "PA2 restore RN by +2 adjustment (beneath a positive WO only: adds 2)" "$(row $X $RN 2.00 adjustment)"
held "PA2 (expect 2/0)" $K1
try "PA3 repost K1 (2+5>5: expect A13)" "$(row $(u 106) NULL 5.00 late_fee $K1)"
try "PA4 line of K1 (expect A14)" "$(line $K1 50)"
# PB: a write-off several levels down (beneath a restoration)
P=$(u 111); U=$(u 112); R=$(u 113); W=$(u 114)
try "PB1 K2 post, take back, restore, write off the restoration (WO at depth 4)" "$(row $P NULL 5.00 late_fee $K2); $(row $U $P -5.00 adjustment); $(row $R $U 5.00 adjustment); $(row $W $R -5.00 write_off)"
held "PB1 (expect 0/5)" $K2
try "PB2 line of K2 (expect A14)" "$(line $K2 51)"
try "PB3 repost K2 (expect A13)" "$(row $(u 115) NULL 5.00 late_fee $K2)"
try "PB4 recover the deep write-off" "$(row $(u 116) $W 5.00 write_off_recovery)"
held "PB4 (expect 5/0)" $K2
# PC: the departure: second recovery after a take-back of the first, then every way past it
P=$(u 121); W=$(u 122); R1=$(u 123); A=$(u 124); R2=$(u 125)
try "PC1 K3 post, WO, recover, take the recovery back, second recovery" "$(row $P NULL 5.00 late_fee $K3); $(row $W $P -5.00 write_off); $(row $R1 $W 5.00 write_off_recovery); $(row $A $R1 -5.00 adjustment); $(row $R2 $W 5.00 write_off_recovery)"
held "PC1 (expect 5/0)" $K3
try "PC2 restore the take-back of the first recovery (would be 10)" "$(row $(u 126) $A 5.00 adjustment)"
try "PC3 third recovery" "$(row $(u 127) $W 5.00 write_off_recovery)"
try "PC4 repost" "$(row $(u 128) NULL 5.00 late_fee $K3)"
try "PC5 take back R2, then restore A (net back to 5), then repost" "$(row $(u 129) $R2 -5.00 adjustment); $(row $(u 130) $A 5.00 adjustment); $(row $(u 131) NULL 5.00 late_fee $K3)"
held "PC5 (expect 5/0)" $K3
# PD: same-statement order: positive rows whose parent comes later in the statement skip -26's tail
P=$(u 141); C1=$(u 142)
try "PD0 K4 post and take back (seq)" "$(row $P NULL 5.00 late_fee $K4); $(row $C1 $P -5.00 adjustment)"
G1=$(u 143); G2=$(u 144); W1=$(u 145); W2=$(u 146); TOP=$(u 147)
try "PD1 ONE STATEMENT: g1 +5, g2 +5 (both naming top, later), WO -5 under each, top -5 under the posting" "INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason) VALUES ('$G1','$T','$C',DATE '2026-06-05','adjustment','op6',5.00,'$TOP','correction'), ('$G2','$T','$C',DATE '2026-06-05','adjustment','op6',5.00,'$TOP','correction'), ('$W1','$T','$C',DATE '2026-06-05','write_off','op6',-5.00,'$G1','correction'), ('$W2','$T','$C',DATE '2026-06-05','write_off','op6',-5.00,'$G2','correction'), ('$TOP','$T','$C',DATE '2026-06-05','adjustment','op6',-5.00,'$P','correction')"
held "PD1 (net, written_off)" $K4
try "PD2 recover W1" "$(row $(u 148) $W1 5.00 write_off_recovery)"
try "PD3 line of K4" "$(line $K4 52)"
# PE: the same rows one at a time on K5 (for comparison)
P=$(u 151); TOP=$(u 152); G1=$(u 153); W1=$(u 154)
try "PE1 K5 post, take back (top), restore (g1), write off g1" "$(row $P NULL 5.00 late_fee $K5); $(row $TOP $P -5.00 adjustment); $(row $G1 $TOP 5.00 adjustment); $(row $W1 $G1 -5.00 write_off)"
try "PE2 a second restoration of top (g2), one statement of its own" "$(row $(u 155) $TOP 5.00 adjustment)"
held "PE (expect 0/5)" $K5
echo "ROLLBACK;"

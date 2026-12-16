. ./lib.sh
fixtures 1 2 3 4 5 6 7 8
K1=$(chg 1); K2=$(chg 2); K3=$(chg 3); K4=$(chg 4); K5=$(chg 5); K6=$(chg 6); K7=$(chg 7); K8=$(chg 8)
CO=$(chg 99)
echo "INSERT INTO public.adhoc_charges (id, tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date) VALUES ('$CO', '$T', 'OP7-CO', '$C', 'miscellaneous', 'ordinary', 10.00, 'regulated', DATE '2026-04-06');"
multi() { # rows: id parent amount type [ref] ; separated by |
  local out="" IFS='|'; for spec in "$@"; do IFS=' ' read -r id par amt typ ref <<<"$spec"; local rt=NULL ri=NULL; [ -n "$ref" ] && { rt="'adhoc_charge'"; ri="'$ref'"; }
  out="$out${out:+, }('$id','$T','$C',DATE '2026-06-05','$typ','op7',$amt,$rt,$ri,'$par','correction')"; done
  echo "INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES $out"
}
# ---- A: the negative branch (item 2)
P1=$(u 201); P2=$(u 202)
try "A0 K1 and K2 posted" "$(row $P1 NULL 5.00 late_fee $K1); $(row $P2 NULL 5.00 late_fee $K2)"
try "A1 -1 under K1s posting naming K2 (another late fee)" "$(row $(u 203) $P1 -1.00 adjustment $K2)"
try "A2 -1 under K1s posting naming CO (ordinary)" "$(row $(u 204) $P1 -1.00 adjustment $CO)"
try "A3 write-off -5 under K1s posting naming K1" "$(row $(u 205) $P1 -5.00 write_off $K1)"
try "A3b its recovery +5 naming K1" "$(row $(u 206) $(u 205) 5.00 write_off_recovery $K1)"
try "A3c recovery taken back -5 naming CO (in K1s tree)" "$(row $(u 207) $(u 206) -5.00 adjustment $CO)"
OP=$(u 208)
try "A4 ordinary posting +10 naming CO (no link), and -4 under it naming CO" "$(row $OP NULL 10.00 adjustment $CO); $(row $(u 209) $OP -4.00 adjustment $CO)"
try "A5 -1 under the ordinary posting naming K2 (late fee, outside its tree)" "$(row $(u 210) $OP -1.00 adjustment $K2)"
try "A6a -1 under K2s posting, reference_type adhoc_charge, reference_id NULL" "INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('$T','$C',DATE '2026-06-05','adjustment','op7',-1.00,'adhoc_charge',NULL,'$P2','correction')"
try "A6b -1 under K2s posting, reference_type invoice, reference_id the CO id" "INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('$T','$C',DATE '2026-06-05','adjustment','op7',-1.00,'invoice','$CO','$P2','correction')"
held "A (K1)" $K1
held "A (K2)" $K2
# ---- B: R10, rows naming entries later in their statement
P3=$(u 221); T3=$(u 222)
try "B0 K3 posted and taken back" "$(row $P3 NULL 5.00 late_fee $K3); $(row $T3 $P3 -5.00 adjustment)"
try "B1 ONE INSERT: +5 naming n (later) naming CO, n -5 naming P3: positive row in K3s tree names an ordinary charge" "$(multi "$(u 223) $(u 224) 5.00 adjustment $CO" "$(u 224) $P3 -5.00 adjustment")"
try "B2 ONE INSERT: -5 naming y (later) naming CO, y +5 restoring T3" "$(multi "$(u 225) $(u 226) -5.00 adjustment $CO" "$(u 226) $T3 5.00 adjustment")"
try "B3 ONE INSERT: -5 naming y (later) naming K3 itself, y +5 restoring T3" "$(multi "$(u 227) $(u 228) -5.00 adjustment $K3" "$(u 228) $T3 5.00 adjustment")"
held "B (K3)" $K3
# B4: inflation, three write-offs from one $5 fee
P4=$(u 231)
try "B4a K4 posted" "$(row $P4 NULL 5.00 late_fee $K4)"
try "B4b ONE INSERT: g1,g2,g3 +5 naming n (later); w1,w2,w3 -5 write-offs under them; n -5 under the posting" "$(multi "$(u 232) $(u 238) 5.00 adjustment" "$(u 233) $(u 238) 5.00 adjustment" "$(u 234) $(u 238) 5.00 adjustment" "$(u 235) $(u 232) -5.00 write_off" "$(u 236) $(u 233) -5.00 write_off" "$(u 237) $(u 234) -5.00 write_off" "$(u 238) $P4 -5.00 adjustment")"
held "B4 (K4)" $K4
try "B4c recover w1 by 5" "$(row $(u 239) $(u 235) 5.00 write_off_recovery)"
try "B4d recover w1 by 0.01" "$(row $(u 240) $(u 235) 0.01 write_off_recovery)"
try "B4e line of K4" "$(line $K4 60)"
try "B4f repost K4" "$(row $(u 241) NULL 5.00 late_fee $K4)"
try "B4g ONE INSERT: recovery of w1 paired with a write-off later: r +5 naming w1 is judged" "$(multi "$(u 242) $(u 235) 5.00 write_off_recovery")"
# B5: a line live, out-of-order rows try to raise what stands
P5=$(u 251); T5=$(u 252)
try "B5a K5 posted and taken back, then billed on a line" "$(row $P5 NULL 5.00 late_fee $K5); $(row $T5 $P5 -5.00 adjustment); $(line $K5 61)"
try "B5b ONE INSERT: g +5 naming n (later), n -5 naming P5" "$(multi "$(u 253) $(u 254) 5.00 adjustment" "$(u 254) $P5 -5.00 adjustment")"
try "B5c ONE INSERT: g1 +5, g2 +5 naming n (later), n -5 naming P5" "$(multi "$(u 255) $(u 257) 5.00 adjustment" "$(u 256) $(u 257) 5.00 adjustment" "$(u 257) $P5 -5.00 adjustment")"
try "B5d ONE INSERT: g +5 naming n (later), n -5 naming T5 (same sign)" "$(multi "$(u 258) $(u 259) 5.00 adjustment" "$(u 259) $T5 -5.00 adjustment")"
try "B5e ONE INSERT: n -5 naming g (later), g +5 restoring T5 (judged)" "$(multi "$(u 260) $(u 261) -5.00 adjustment" "$(u 261) $T5 5.00 adjustment")"
held "B5 (K5)" $K5
# B6: two postings; raise the first tree out of order
P6=$(u 271); T6=$(u 272); P6b=$(u 273)
try "B6a K6 posted, taken back, posted again" "$(row $P6 NULL 5.00 late_fee $K6); $(row $T6 $P6 -5.00 adjustment); $(row $P6b NULL 5.00 late_fee $K6)"
try "B6b ONE INSERT under P6: g +5 naming n (later), n -5 naming P6" "$(multi "$(u 274) $(u 275) 5.00 adjustment" "$(u 275) $P6 -5.00 adjustment")"
try "B6c ONE INSERT: n -5 naming g (later), g +5 restoring T6" "$(multi "$(u 276) $(u 277) -5.00 adjustment" "$(u 277) $T6 5.00 adjustment")"
held "B6 (K6)" $K6
# B7: write-off counted out of order then recovered out of order
P7=$(u 281)
try "B7a K7 posted" "$(row $P7 NULL 5.00 late_fee $K7)"
try "B7b ONE INSERT: r +5 recovery naming w (later), w -5 write-off of P7" "$(multi "$(u 282) $(u 283) 5.00 write_off_recovery" "$(u 283) $P7 -5.00 write_off")"
held "B7 (K7)" $K7
try "B7c line of K7" "$(line $K7 62)"
echo "SELECT 'SUMS K-trees: ' || string_agg(x.ref || '=' || x.s, ' ') FROM (SELECT l.reference_id::text ref, sum(public.ledger_entry_remaining(l.id)) s FROM public.account_ledger l WHERE l.transaction_type='late_fee' AND l.tenant_id='$T' GROUP BY 1) x;"
echo "ROLLBACK;"

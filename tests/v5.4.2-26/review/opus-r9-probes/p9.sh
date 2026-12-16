. ./lib.sh
sed_multi() { :; }
fixtures 21 22 23 24 25
K1=$(chg 21); K2=$(chg 22); K3=$(chg 23); K4=$(chg 24)
CO=$(chg 98)
echo "INSERT INTO public.adhoc_charges (id, tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date) VALUES ('$CO', '$T', 'OP8-CO', '$C', 'miscellaneous', 'ordinary', 10.00, 'regulated', DATE '2026-04-06');"
multi() { local out="" IFS='|'; for spec in "$@"; do IFS=' ' read -r id par amt typ ref <<<"$spec"; local rt=NULL ri=NULL; [ -n "$ref" ] && { rt="'adhoc_charge'"; ri="'$ref'"; }
  out="$out${out:+, }('$id','$T','$C',DATE '2026-06-05','$typ','op8',$amt,$rt,$ri,'$par','correction')"; done
  echo "INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES $out"; }
# C: an entry whose own ancestor is later (R10's second case)
P1=$(u 501); T1=$(u 502)
try "C0 K1 posted, taken back" "$(row $P1 NULL 5.00 late_fee $K1); $(row $T1 $P1 -5.00 adjustment)"
try "C1 ONE INSERT: e -5 naming c (later); x +5 naming e, naming ordinary CO; c +5 restoring T1" "$(multi "$(u 503) $(u 505) -5.00 adjustment" "$(u 504) $(u 503) 5.00 adjustment $CO" "$(u 505) $T1 5.00 adjustment")"
held "C1 (K1)" $K1
try "C2 same shape, x names K1 itself" "$(multi "$(u 506) $(u 508) -5.00 adjustment" "$(u 507) $(u 506) 5.00 adjustment $K1" "$(u 508) $T1 5.00 adjustment")"
# D: 5 standing with 5 written off
P2=$(u 511)
try "D0 K2 posted" "$(row $P2 NULL 5.00 late_fee $K2)"
try "D1 ONE INSERT: g1 +5 naming n (later), w -5 write_off under g1, g2 +5 naming n, n -5 under P2" "$(multi "$(u 512) $(u 515) 5.00 adjustment" "$(u 513) $(u 512) -5.00 write_off" "$(u 514) $(u 515) 5.00 adjustment" "$(u 515) $P2 -5.00 adjustment")"
held "D1 (K2)" $K2
try "D2 recovery of w" "$(row $(u 516) $(u 513) 5.00 write_off_recovery)"
try "D3 line of K2" "$(line $K2 70)"
# E: write-off on a fee billed on a line
P3=$(u 521); T3=$(u 522)
try "E0 K3 posted, taken back, billed on a line" "$(row $P3 NULL 5.00 late_fee $K3); $(row $T3 $P3 -5.00 adjustment); $(line $K3 71)"
try "E1 ONE INSERT: same D1 shape under P3" "$(multi "$(u 523) $(u 526) 5.00 adjustment" "$(u 524) $(u 523) -5.00 write_off" "$(u 525) $(u 526) 5.00 adjustment" "$(u 526) $P3 -5.00 adjustment")"
held "E1 (K3)" $K3
# F: write-off on a waived charge (in order and out of order)
P4=$(u 531)
try "F0 K4 posted" "$(row $P4 NULL 5.00 late_fee $K4)"
echo "RESET ROLE; UPDATE public.adhoc_charges SET status = 'waived', waive_reason = 'probe', waived_at = now(), waived_by = '$OP' WHERE id = '$K4'; SET LOCAL ROLE tally_app;"
echo "SELECT 'K4 status ' || status FROM public.adhoc_charges WHERE id = '$K4';"
try "F1 in order: write-off -5 under P4 (waived charge)" "$(row $(u 532) $P4 -5.00 write_off)"
held "F1 (K4)" $K4
# r9 new: Z a stuck fee (K2 after D1): a later statement adds a zero-net pair out of order beneath g1
G1=$(u 512)
try "Z1 ONE INSERT: a +1 restoring b (later), b -1 under g1" "$(multi "$(u 541) $(u 542) 1.00 adjustment" "$(u 542) $G1 -1.00 adjustment")"
held "Z1 (K2)" $K2
try "Z2 in order: +1 restoring b" "$(row $(u 543) $(u 542) 1.00 adjustment)"
try "Z3 in order: +5 restoring n (the take-back)" "$(row $(u 544) $(u 515) 5.00 adjustment)"
try "Z4 a fresh posting of K2" "$(row $(u 545) NULL 5.00 late_fee $K2)"
# V a write-off on a void charge
K5=$(chg 25); P5=$(u 551); T5=$(u 552)
try "V0 K5 posted, taken back" "$(row $P5 NULL 5.00 late_fee $K5); $(row $T5 $P5 -5.00 adjustment)"
echo "RESET ROLE; UPDATE public.adhoc_charges SET status = 'void', void_reason = 'probe' WHERE id = '$K5'; SET LOCAL ROLE tally_app;"
echo "SELECT 'K5 status ' || status FROM public.adhoc_charges WHERE id = '$K5';"
try "V1 ONE INSERT: D1 shape under P5 (void charge)" "$(multi "$(u 553) $(u 556) 5.00 adjustment" "$(u 554) $(u 553) -5.00 write_off" "$(u 555) $(u 556) 5.00 adjustment" "$(u 556) $P5 -5.00 adjustment")"
held "V1 (K5)" $K5
echo "ROLLBACK;"

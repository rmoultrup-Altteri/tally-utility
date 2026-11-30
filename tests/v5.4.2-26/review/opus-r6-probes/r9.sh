. ./lib.sh
echo "BEGIN;"; echo "SET LOCAL search_path = '';"; cat r9.sql
fixtures 8 9 | sed 1d
K8=$(chg 8); K9=$(chg 9)
P=$(u 301); W=$(u 302)
try "R9a K8 post, write off" "$(row $P NULL 5.00 late_fee $K8); $(row $W $P -5.00 write_off)"
try "R9b repost (alternative: admitted)" "$(row $(u 303) NULL 5.00 late_fee $K8)"
try "R9c recover the old write-off (alternative: refused by the bound)" "$(row $(u 304) $W 5.00 write_off_recovery)"
try "R9d take back the repost, then recover" "$(row $(u 305) $(u 303) -5.00 adjustment); $(row $(u 306) $W 5.00 write_off_recovery)"
held "R9d (expect 5/0 net)" $K8
try "R9e recovery taken back, a second recovery, restore the take-back" "$(row $(u 307) $(u 306) -5.00 adjustment); $(row $(u 308) $W 5.00 write_off_recovery); $(row $(u 309) $(u 307) 5.00 adjustment)"
held "R9e" $K8
P=$(u 311); W=$(u 312)
try "R9f K9 post, write off, then billed on a line (alternative: admitted)" "$(row $P NULL 5.00 late_fee $K9); $(row $W $P -5.00 write_off); $(line $K9 60)"
try "R9g recover the K9 write-off while its line is live" "$(row $(u 313) $W 5.00 write_off_recovery)"
held "R9g" $K9
echo "ROLLBACK;"

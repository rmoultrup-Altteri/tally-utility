#!/bin/bash
cd /Users/ryanscomputer/code/tally-utility/tests/v5.4.2-26/review/
S=/private/tmp/claude-501/s/430791554954/scratchpad/fable-r8
P="docker exec -i tally-pg psql -U tally"
$P -d postgres -Atc "select 'EXISTS '||datname from pg_database where datname='rv26fable'"
$P -d postgres -c "CREATE DATABASE rv26fable TEMPLATE ci_pre26" || exit 1
$P -d rv26fable -c "REVOKE TEMP ON DATABASE rv26fable FROM PUBLIC, tally_app, tally_core"
$P -d rv26fable -Atc "select has_database_privilege('tally_app','rv26fable','TEMP'), has_database_privilege('tally_core','rv26fable','TEMP')"
for i in 1 2; do docker exec -i -e "PGOPTIONS=-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d rv26fable -v ON_ERROR_STOP=1 -f - < patch-26-frozen-r8.sql > $S/apply$i.log 2>&1; echo "apply$i rc=$?"; tail -2 $S/apply$i.log; done
$P -d rv26fable -Atc "select md5(prosrc) from pg_proc where proname='enforce_late_fee_ledger'"
$P -d rv26fable -v ON_ERROR_STOP=1 -f - < battery-26-frozen-r8.sql > $S/battery-26.log 2>&1; echo rc=$?
grep -c "PASS" $S/battery-26.log; grep -c "FAIL" $S/battery-26.log; grep -n "Y1" $S/battery-26.log; tail -3 $S/battery-26.log

#!/bin/bash
cd /Users/ryanscomputer/code/tally-utility/tests/v5.4.2-26/review/
S=/private/tmp/claude-501/s/430791554954/scratchpad/fable-r8
P="docker exec -i tally-pg psql -U tally"
$P -d postgres -qc "DROP DATABASE IF EXISTS rv26fable" && $P -d postgres -qc "CREATE DATABASE rv26fable TEMPLATE ci_pre26" || exit 1
$P -d rv26fable -qc "REVOKE TEMP ON DATABASE rv26fable FROM PUBLIC, tally_app, tally_core"
docker exec -i -e "PGOPTIONS=-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d rv26fable -v ON_ERROR_STOP=1 -f - < patch-26-frozen-r8.sql > $S/apply3.log 2>&1; echo "apply rc=$?"
for b in battery-21-for-26 battery-22-for-26 battery-26; do $P -d rv26fable -v ON_ERROR_STOP=1 -f - < $b-frozen-r8.sql > $S/$b.log 2>&1; echo "$b rc=$? PASS $(grep -c 'PASS' $S/$b.log) FAIL $(grep -c 'FAIL' $S/$b.log)"; done
bash collections-26-frozen-r8.sh --selftest > $S/selftest.out 2>&1; echo "selftest rc=$?"; tail -2 $S/selftest.out
$P -d rv26fable -Atc "select count(*) from account_ledger"
$P -d postgres -qc "DROP DATABASE rv26fable"; $P -d postgres -Atc "select count(*) from pg_database where datname='rv26fable'"

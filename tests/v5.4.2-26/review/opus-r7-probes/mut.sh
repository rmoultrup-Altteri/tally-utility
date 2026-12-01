#!/usr/bin/env bash
# Hand mutations of the walks' depth in my own clone only; each restored after.
S=/private/tmp/claude-501/-Users-ryanscomputer-code-tally-utility/f287cc8d-f0ae-401d-91ad-eaf27e325746/scratchpad/opus-r7
B=/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-26/review/battery-26-frozen-r7.sql
cd $S
D() { docker exec -i tally-pg psql -U tally -d rv26opus "$@"; }
for m in "M225 wo-orig.sql t 3" "M225b wo-orig.sql t 4" "M226 bw-orig.sql u 3" "M226b bw-orig.sql u 4" "M226c bw-orig.sql u 5"; do
  set -- $m
  { sed "s/$3.depth < 1000/$3.depth < $4/" $2; echo ";"; } > mut-$1.sql
  grep -q "$3.depth < $4" mut-$1.sql || { echo "$1: pattern not found"; continue; }
  D -q -v ON_ERROR_STOP=1 < mut-$1.sql
  D -v ON_ERROR_STOP=1 < $B > mut-$1.log 2>&1; st=$?
  echo "$1 ($3 depth < $4): exit $st PASS=$(grep -c PASS mut-$1.log) first-fail: $(grep -m1 'FAIL' mut-$1.log | cut -c1-160)"
  { cat $2; echo ";"; } | D -q -v ON_ERROR_STOP=1
done
D -At -c "SELECT md5(prosrc) FROM pg_proc WHERE proname IN ('collections_late_fee_written_off','collections_ledger_beneath_write_off') ORDER BY proname"

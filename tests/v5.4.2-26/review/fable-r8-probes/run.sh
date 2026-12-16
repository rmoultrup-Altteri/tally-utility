#!/bin/bash
cd /private/tmp/claude-501/s/430791554954/scratchpad/fable-r8
for n in "$@"; do docker exec -i tally-pg psql -U tally -d rv26fable -f - < $n.sql > $n.log 2>&1; echo "$n rc=$?"; grep -c "NOTICE:  PASS" $n.log; grep -c FAIL $n.log; done

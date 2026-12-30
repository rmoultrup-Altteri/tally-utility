#!/usr/bin/env bash
# v5.4.2-32: the load figures in battery-32 are the ones the published files give (no database).
ROOT=$(cd "$(dirname "$0")/../.." && pwd); fail=0
out=$(python3 -I "$ROOT/tests/v5.4.2-32/expected.py" digests) || { echo "FAIL the published files: $out"; exit 1; }
[ "$(wc -l <<<"$out")" -eq 11 ] || { echo "FAIL expected eleven groups"; exit 1; }
while read -r g n m; do
  if grep -qF "count(*) = $n AND md5(string_agg(t, E'\\n' ORDER BY t COLLATE \"C\")) = '$m'" "$ROOT/tests/v5.4.2-32/battery-32.sql"; then echo "PASS $g: $n rows"
  else echo "FAIL $g: the battery does not hold $n / $m"; fail=1; fi
done <<<"$out"
exit $fail

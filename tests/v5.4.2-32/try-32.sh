#!/usr/bin/env bash
# Build a throwaway clone of `tally` with v5.4.2-32 applied (strict, twice) and run the battery on it, or keep it for a race.
#   try-32.sh [patch]            clone b32, battery, drop
#   KEEP=1 DB=r32 try-32.sh      clone r32, no battery, keep it
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd); P=${1:-$ROOT/sql/v5.4.2-32-texas-places.sql}; DB=${DB:-b32}
Q=(docker exec tally-pg psql -U tally)
"${Q[@]}" -d postgres -qc "DROP DATABASE IF EXISTS $DB" -qc "CREATE DATABASE $DB TEMPLATE tally" 2>/dev/null || { echo "SETUP FAIL: clone"; exit 2; }
"${Q[@]}" -d "$DB" -qc "REVOKE TEMP ON DATABASE $DB FROM PUBLIC, tally_app, tally_core"
docker cp "$P" "tally-pg:/tmp/$DB.sql" >/dev/null
for pass in 1 2; do
  docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d "$DB" -v ON_ERROR_STOP=1 -q -o /dev/null -f "/tmp/$DB.sql" || { echo "FAIL: strict apply, pass $pass"; exit 1; }
done
echo "strict apply twice: ok"
[ -n "${KEEP:-}" ] && exit 0
docker cp "$ROOT/tests/v5.4.2-32/battery-32.sql" tally-pg:/tmp/b32.sql >/dev/null
OUT=$("${Q[@]}" -d "$DB" -v ON_ERROR_STOP=1 -q -o /dev/null -f /tmp/b32.sql 2>&1); ST=$?
echo "$OUT" | grep -E "FAIL|ERROR" | cut -c1-700
echo "battery-32: $(grep -c 'NOTICE:  PASS' <<<"$OUT") passed, exit $ST"
"${Q[@]}" -d postgres -qc "DROP DATABASE IF EXISTS $DB"
exit $ST

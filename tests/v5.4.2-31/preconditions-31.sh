#!/usr/bin/env bash
# v5.4.2-31 on a database `tally` is not: one still holding an old franchise fee rule.
#   P1  the patch refuses, counting it, and changes nothing
#   P2  a transaction that is not READ COMMITTED is refused
#   preconditions-31.sh [patch]     (needs a base without -31: skipped, exit 0, once it is mirrored)
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd); P=${1:-$ROOT/sql/v5.4.2-31-franchise-fees.sql}; DB=p31
Q=(docker exec -i tally-pg psql -U tally -v ON_ERROR_STOP=1 -q -At)
trap '"${Q[@]}" -d postgres -c "DROP DATABASE IF EXISTS $DB" >/dev/null 2>&1' EXIT
old=$("${Q[@]}" -d tally -c "SELECT to_regclass('public.franchise_fee_rules') IS NOT NULL") || { echo "SETUP FAIL"; exit 2; }
[ "$old" = t ] || { echo "preconditions-31: skipped (tally has no franchise_fee_rules)"; exit 0; }
"${Q[@]}" -d postgres -c "DROP DATABASE IF EXISTS $DB" -c "CREATE DATABASE $DB TEMPLATE tally" 2>/dev/null || { echo "SETUP FAIL: clone"; exit 2; }
"${Q[@]}" -d $DB >/dev/null <<'SQL' || { echo "SETUP FAIL: fixture"; exit 2; }
INSERT INTO public.tenants (id, name, slug) VALUES ('00000000-0000-4000-8000-0000003100a9', 'Old', 'pre31');
INSERT INTO public.franchise_fee_rules (tenant_id, city_name, fee_percentage) VALUES ('00000000-0000-4000-8000-0000003100a9', 'Old City', 0.02);
SQL
docker cp "$P" tally-pg:/tmp/p31.sql >/dev/null; fail=0
apply() { docker exec -e PGOPTIONS="$1" tally-pg psql -U tally -d $DB -v ON_ERROR_STOP=1 -q -o /dev/null -f /tmp/p31.sql 2>&1; }
OUT=$(apply "-c search_path="); ST=$?
KEPT=$("${Q[@]}" -d $DB -c "SELECT (SELECT count(*) FROM public.franchise_fee_rules) = 1 AND to_regclass('public.franchise_fee_tariffs') IS NULL")
if [ $ST -eq 3 ] && grep -q "precondition: 1 franchise fee rule" <<<"$OUT" && [ "$KEPT" = t ]; then echo "PASS P1"; else echo "FAIL P1 (exit $ST, kept $KEPT): $OUT"; fail=1; fi
OUT=$(apply "-c search_path= -c default_transaction_isolation=serializable"); ST=$?
if [ $ST -eq 3 ] && grep -q "run under READ COMMITTED" <<<"$OUT"; then echo "PASS P2"; else echo "FAIL P2 (exit $ST): $OUT"; fail=1; fi
exit $fail

#!/usr/bin/env bash
# v5.4.2-32: the load's own rules, which the battery cannot reach (they act when the patch applies). Each case
# plants a state on a fresh clone of `tally` (TEMP revoked), applies the patch, and checks the outcome.
#   P1  a city already present under another name                          refused, named
#   P2  a published rate already present on the load's date, another value   refused, named
#   P3  a Texas city in force on the load's date that is on no list          refused, named
#   P4  under REPEATABLE READ                                                refused
#   P5  as tally_app                                                         refused
#   P6  applied twice: every places and place_facts row is unchanged
#   P7  after later migrations (a rate closed and superseded, a city closed and succeeded, a city, a district and a
#       combined area added from a later date), it re-applies and changes nothing
#   P8  a state rate already present from an earlier date, the same value    kept, not doubled
#   P9  a refused load leaves no row behind
#   usage: load-rules-32.sh [patch]       (uses database lr32; one run at a time)
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd); P=${1:-$ROOT/sql/v5.4.2-32-texas-places.sql}; DB=lr32; fail=0
[ -f "$P" ] || { echo "SETUP FAIL: no patch at $P"; exit 2; }
trap 'docker exec tally-pg psql -U tally -d postgres -qc "DROP DATABASE IF EXISTS $DB" >/dev/null 2>&1' EXIT
docker cp "$P" tally-pg:/tmp/lr32.sql >/dev/null || { echo "SETUP FAIL: copy"; exit 2; }
fresh() {
  docker exec tally-pg psql -U tally -d postgres -qc "DROP DATABASE IF EXISTS $DB" -qc "CREATE DATABASE $DB TEMPLATE tally" >/dev/null 2>&1 &&
  docker exec tally-pg psql -U tally -d $DB -qc "REVOKE TEMP ON DATABASE $DB FROM PUBLIC, tally_app, tally_core" >/dev/null || { echo "SETUP FAIL: clone"; exit 2; }
}
plant() { docker exec -i tally-pg psql -U tally -d $DB -v ON_ERROR_STOP=1 -q >/dev/null <<<"$2" || { echo "SETUP FAIL: plant $1"; exit 2; }; }
apply() { docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on${1:+ $1}" tally-pg psql -U tally -d $DB -v ON_ERROR_STOP=1 -q -o /dev/null ${2:+-c "$2"} -f /tmp/lr32.sql 2>&1; }
refused() {  # $1 label, $2 fragment, $3 output, $4 exit
  if [ "$4" -ne 0 ] && grep -q -- "$2" <<<"$3"; then echo "PASS $1"
  elif [ "$4" -eq 0 ]; then echo "FAIL ${1%% *} [admitted] ${1#* }"; fail=1
  else echo "FAIL ${1%% *} [refused otherwise] ${1#* }: expected '$2', got: $(grep -m1 ERROR <<<"$3")"; fail=1; fi
}
fp() {
  local d; d=$(docker exec tally-pg psql -U tally -d $DB -Atc "SELECT count(*) || ' ' || md5(string_agg(t, E'\n' ORDER BY t)) FROM (
    SELECT 'p:' || to_jsonb(p)::text AS t FROM public.places p UNION ALL SELECT 'f:' || to_jsonb(f)::text FROM public.place_facts f) s") || return 1
  [ -n "$d" ] && echo "$d"
}
same() { if [ "$2" -ne 0 ]; then echo "FAIL ${1%% *} [refused] ${1#* }: $(grep -m1 ERROR <<<"$5")"; fail=1
         elif [ -z "$3" ] || [ "$3" != "$4" ]; then echo "FAIL ${1%% *} [changed] ${1#* }: $3 / $4"; fail=1; else echo "PASS $1"; fi; }
CITY="INSERT INTO public.places (kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
      SELECT 'municipality', 'TX', '%s', '%s', id, DATE '1900-01-01', 'planted' FROM public.places WHERE kind_code = 'state' AND place_code = 'TX' AND effective_to IS NULL;"
TXRATE="INSERT INTO public.place_facts (place_id, fact_code, value, effective_from, source_note)
        SELECT id, 'sales_tax_rate', '%s', DATE '%s', 'planted' FROM public.places WHERE kind_code = 'state' AND place_code = 'TX' AND effective_to IS NULL;"

fresh; plant P1 "$(printf "$CITY" 02409694 'City of Amarillo')"; before=$(fp)
out=$(apply); refused "P1 a city present under another name is refused, not overwritten" "02409694 is already present" "$out" $?
after=$(fp); same "P9 the refused load leaves nothing behind" 0 "$before" "$after" ""
fresh; plant P2 "$(printf "$TXRATE" 7 2026-10-01)"
out=$(apply); refused "P2 a published rate present with another value is refused" "sales_tax_rate" "$out" $?
fresh; plant P3 "$(printf "$CITY" 09999999 'Nowhere')"
out=$(apply); refused "P3 a Texas city on no list is refused" "09999999" "$out" $?
fresh; out=$(apply "-c default_transaction_isolation=repeatable\\ read"); refused "P4 REPEATABLE READ is refused" "READ COMMITTED" "$out" $?
out=$(apply "" "SET ROLE tally_app"); refused "P5 the application cannot run it" "\(permission denied\|must be owner\)" "$out" $?

fresh; out=$(apply); st=$?; a=$(fp); [ $st -eq 0 ] || { echo "FAIL P6 [refused] first apply: $(grep -m1 ERROR <<<"$out")"; exit 1; }
out=$(apply); st=$?; same "P6 applied twice, nothing changes" $st "$a" "$(fp)" "$out"
plant P7 "BEGIN;
  UPDATE public.place_facts f SET effective_to = DATE '2027-01-01' FROM public.places p WHERE p.id = f.place_id AND p.kind_code = 'municipality' AND p.name = 'Ponder' AND f.fact_code = 'sales_tax_rate';
  INSERT INTO public.place_facts (place_id, fact_code, value, effective_from, source_note) SELECT id, 'sales_tax_rate', '2', DATE '2027-01-01', 'later' FROM public.places WHERE kind_code = 'municipality' AND name = 'Ponder';
  UPDATE public.place_facts f SET effective_to = DATE '2027-01-01' FROM public.places p WHERE p.id = f.place_id AND p.kind_code = 'municipality' AND p.name = 'Shoreacres' AND f.effective_to IS NULL;
  UPDATE public.places SET effective_to = DATE '2027-01-01' WHERE kind_code = 'municipality' AND name = 'Shoreacres';
  INSERT INTO public.places (kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
    SELECT v.k, 'TX', v.c, v.n, CASE v.k WHEN 'combined_tax_area' THEN (SELECT id FROM public.places WHERE kind_code = 'municipality' AND name = 'Crandall') ELSE t.id END, DATE '2027-01-01', 'later'
      FROM (SELECT id FROM public.places WHERE kind_code = 'state' AND place_code = 'TX' AND effective_to IS NULL) t,
           (VALUES ('municipality', '02411892', 'Shoreacres (renamed)'), ('municipality', '09999998', 'Newtown'),
                   ('special_purpose_district', '5079809', 'Rosenberg Crime Control and Prevention District'), ('combined_tax_area', '6129612', 'Crandall/Kaufman 7')) v(k, c, n);
  COMMIT;"
b=$(fp); out=$(apply); st=$?; same "P7 after later corrections and additions it re-applies and changes nothing" $st "$b" "$(fp)" "$out"

fresh; plant P8 "$(printf "$TXRATE" 6.25 2026-01-01)"; out=$(apply); st=$?
n=$(docker exec tally-pg psql -U tally -d $DB -Atc "SELECT count(*) FROM public.place_facts f JOIN public.places p ON p.id = f.place_id WHERE p.kind_code = 'state' AND p.state_code = 'TX' AND f.fact_code = 'sales_tax_rate'")
if [ $st -eq 0 ] && [ "$n" = 1 ]; then echo "PASS P8 the state's rate already there from an earlier date is kept, not doubled"; else echo "FAIL P8 exit $st, $n rate facts: $(grep -m1 ERROR <<<"$out")"; fail=1; fi
exit $fail

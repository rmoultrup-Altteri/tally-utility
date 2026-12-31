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
#       combined area added from a later date, an area ended, one more place charging in an area, and Itasca's list and the next quarter's for another area known, from then, and a list withdrawn inside the quarter), it re-applies and changes nothing
#   P8  a state rate already present from an earlier date, the same value    kept, not doubled
#   P9  a refused load leaves no row behind
#   P10 a listed city whose only row ended before the load's date            refused, named
#   P11 a published rate that ended by the load's date                       the new one is loaded after it
#   P12 a district present under another parent                              refused, named
#   P13 after the load, one more place that charges in a combined area, from the load's date   refused, named
#   P14 after the load, a rate on a city the lists give none (Shoreacres)     refused, named
#   P15 a district present with another start date                           refused, named
#   P16 after the load, a word that Itasca's list is known                    refused, named
#   P17 after the load, a word that a list is known past its quarter          refused, named
#   P18 a premise already recorded for a transit authority, under its old group   refused
#   usage: [DB=name] load-rules-32.sh [patch]       (database lr32 unless named; one run per name)
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd); P=${1:-$ROOT/sql/v5.4.2-32-texas-places.sql}; DB=${DB:-lr32}; fail=0
[ -f "$P" ] || { echo "SETUP FAIL: no patch at $P"; exit 2; }
trap 'docker exec tally-pg psql -U tally -d postgres -qc "DROP DATABASE IF EXISTS $DB" >/dev/null 2>&1' EXIT
docker cp "$P" tally-pg:/tmp/$DB.sql >/dev/null || { echo "SETUP FAIL: copy"; exit 2; }
fresh() {
  # another stream may be connected to `tally` for a moment: a clone is refused then, so try again for 30 s
  local i made=; for i in $(seq 30); do
    docker exec tally-pg psql -U tally -d postgres -v ON_ERROR_STOP=1 -qc "DROP DATABASE IF EXISTS $DB" -qc "CREATE DATABASE $DB TEMPLATE tally" >/dev/null 2>&1 && { made=1; break; }; sleep 1; done
  [ -n "$made" ] &&
  docker exec tally-pg psql -U tally -d $DB -qc "REVOKE TEMP ON DATABASE $DB FROM PUBLIC, tally_app, tally_core" >/dev/null || { echo "SETUP FAIL: clone"; exit 2; }
}
plant() { docker exec -i tally-pg psql -U tally -d $DB -v ON_ERROR_STOP=1 -q >/dev/null <<<"$2" || { echo "SETUP FAIL: plant $1"; exit 2; }; }
apply() { docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on${1:+ $1}" tally-pg psql -U tally -d $DB -v ON_ERROR_STOP=1 -q -o /dev/null ${2:+-c "$2"} -f /tmp/$DB.sql 2>&1; }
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
out=$(apply); refused "P2 a published rate present with another value is refused" "sales_tax_rate .*is already present" "$out" $?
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
  UPDATE public.place_facts f SET effective_to = DATE '2027-01-01' FROM public.places p WHERE p.id = f.place_id AND p.place_code = '6109625' AND f.fact_code = 'sales_tax_also_charged_known_before';
  UPDATE public.place_facts f SET effective_to = DATE '2026-11-15' FROM public.places p WHERE p.id = f.place_id AND p.place_code = '6191606' AND f.fact_code = 'sales_tax_also_charged_known_before';
  INSERT INTO public.place_facts (place_id, fact_code, fact_key, value, effective_from, source_note)
    SELECT p.id, v.f, v.k, v.v::jsonb, DATE '2027-01-01', 'later' FROM public.places p JOIN (VALUES ('6191606', 'sales_tax_also_charged', 'special_purpose_district:5191508', 'true'), ('6109616', 'sales_tax_also_charged_known_before', NULL, '\"2027-04-01\"'), ('6109625', 'sales_tax_also_charged_known_before', NULL, '\"2027-04-01\"')) v(c, f, k, v)
      ON p.kind_code = 'combined_tax_area' AND p.place_code = v.c;
  UPDATE public.place_facts f SET effective_to = DATE '2027-01-01' FROM public.places p WHERE p.id = f.place_id AND p.kind_code = 'combined_tax_area' AND p.place_code = '6188601' AND f.effective_to IS NULL;
  UPDATE public.places SET effective_to = DATE '2027-01-01' WHERE kind_code = 'combined_tax_area' AND place_code = '6188601';
  COMMIT;"
b=$(fp); out=$(apply); st=$?; same "P7 after later corrections and additions it re-applies and changes nothing" $st "$b" "$(fp)" "$out"

fresh; plant P8 "$(printf "$TXRATE" 6.25 2026-01-01)"; out=$(apply); st=$?
n=$(docker exec tally-pg psql -U tally -d $DB -Atc "SELECT count(*) FROM public.place_facts f JOIN public.places p ON p.id = f.place_id WHERE p.kind_code = 'state' AND p.state_code = 'TX' AND f.fact_code = 'sales_tax_rate'")
if [ $st -eq 0 ] && [ "$n" = 1 ]; then echo "PASS P8 the state's rate already there from an earlier date is kept, not doubled"; else echo "FAIL P8 exit $st, $n rate facts: $(grep -m1 ERROR <<<"$out")"; fail=1; fi

fresh; plant P10 "$(printf "$CITY" 02409694 Amarillo) UPDATE public.places SET effective_to = DATE '2026-01-01' WHERE kind_code = 'municipality' AND place_code = '02409694';"
out=$(apply); refused "P10 a listed city with no row in force on the load's date is refused" "02409694 has rows, none in force" "$out" $?
fresh; plant P11 "$(printf "$TXRATE" 6 2026-01-01) UPDATE public.place_facts SET effective_to = DATE '2026-10-01' WHERE fact_code = 'sales_tax_rate';"; out=$(apply); st=$?
n=$(docker exec tally-pg psql -U tally -d $DB -Atc "SELECT string_agg((f.value #>> '{}') || ' ' || f.effective_from, ', ' ORDER BY f.effective_from) FROM public.place_facts f JOIN public.places p ON p.id = f.place_id WHERE p.kind_code = 'state' AND p.state_code = 'TX' AND f.fact_code = 'sales_tax_rate'")
if [ $st -eq 0 ] && [ "$n" = "6 2026-01-01, 6.25 2026-10-01" ]; then echo "PASS P11 a rate that ended by the load's date is kept and the new one follows it"; else echo "FAIL P11 [otherwise] exit $st, $n: $(grep -m1 ERROR <<<"$out")"; fail=1; fi
fresh; plant P12 "INSERT INTO public.places (kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
  SELECT 'special_purpose_district', 'TX', '5191508', 'Randall County Assistance District No. 1', id, DATE '2012-04-01', 'planted' FROM public.places WHERE kind_code = 'county' AND place_code = '48381' AND effective_to IS NULL;"
out=$(apply); refused "P12 a district present under another parent is refused" "5191508 is already present.*parent 48381" "$out" $?
# After a good load: a fact of a loaded kind the lists do not have, in force on the load's date.
extra() { fresh; out=$(apply) || { echo "FAIL $1 [refused] first apply: $(grep -m1 ERROR <<<"$out")"; fail=1; return; }; plant "$1" "$2"; out=$(apply); refused "$1 $3" "$4" "$out" $?; }
FACT="INSERT INTO public.place_facts (place_id, fact_code, fact_key, value, effective_from, source_note)
      SELECT id, '%s', %s, '%s', DATE '2026-10-01', 'planted' FROM public.places WHERE kind_code = '%s' AND state_code = 'TX' AND place_code = '%s' AND effective_to IS NULL;"
extra P13 "$(printf "$FACT" sales_tax_also_charged "'special_purpose_district:5191508'" true combined_tax_area 6191606)" "one more place charging in a combined area is refused" "sales_tax_also_charged special_purpose_district:5191508 of true is not on the published lists"
extra P14 "$(printf "$FACT" sales_tax_rate NULL 2 municipality 02411892)" "a rate on a city the lists give none is refused" "(Shoreacres): sales_tax_rate .*is not on the published lists"
extra P16 "$(printf "$FACT" sales_tax_also_charged_known_before NULL '"2027-01-01"' combined_tax_area 6109616)" "a word that Itasca's list is known is refused" "sales_tax_also_charged_known_before .*is not on the published lists"
fresh; plant P15 "INSERT INTO public.places (kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
  SELECT 'special_purpose_district', 'TX', '5191508', 'Randall County Assistance District No. 1', id, DATE '2012-07-01', 'planted' FROM public.places WHERE kind_code = 'state' AND place_code = 'TX' AND effective_to IS NULL;"
out=$(apply); refused "P15 a district present with another start date is refused" "5191508 is already present.*from 2012-07-01.*from 2012-04-01" "$out" $?
fresh; out=$(apply) || { echo "SETUP FAIL: P17"; exit 2; }
plant P17 "BEGIN; ALTER TABLE public.place_facts DISABLE TRIGGER a_enforce_place_fact;
  UPDATE public.place_facts f SET value = '\"2027-04-01\"' FROM public.places p WHERE p.id = f.place_id AND p.place_code = '6191606' AND f.fact_code = 'sales_tax_also_charged_known_before';
  ALTER TABLE public.place_facts ENABLE ALWAYS TRIGGER a_enforce_place_fact; COMMIT;"
out=$(apply); refused "P17 a word that a list is known past its quarter is refused" "6191606: sales_tax_also_charged_known_before .*2027-04-01.* the list has .*2027-01-01" "$out" $?
fresh; plant P18 "BEGIN;
  INSERT INTO public.places (kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
    SELECT 'transit_authority', 'TX', '3015995', 'San Antonio MTA', id, DATE '1978-01-01', 'planted' FROM public.places WHERE kind_code = 'state' AND place_code = 'TX' AND effective_to IS NULL;
  INSERT INTO public.tenants (id, name, slug) VALUES ('00000000-0000-4000-8000-0000003200a1', 'T', 'lr32');
  INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES ('00000000-0000-4000-8000-0000003200c1', '00000000-0000-4000-8000-0000003200a1', 'C', 'commercial');
  INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip)
    VALUES ('00000000-0000-4000-8000-0000003200d1', '00000000-0000-4000-8000-0000003200a1', '00000000-0000-4000-8000-0000003200c1', 'L', '1 Main', 'San Antonio', 'TX', '78205');
  INSERT INTO public.premise_place_memberships (tenant_id, service_location_id, place_id, axis, relation, place_kind, valid_from, evidence_kind, evidence_reference, evidence_date)
    SELECT '00000000-0000-4000-8000-0000003200a1', '00000000-0000-4000-8000-0000003200d1', id, 'tax', 'within', 'transit_authority', DATE '2026-01-01', 'address_lookup', 'x', DATE '2026-01-01' FROM public.places WHERE place_code = '3015995';
  COMMIT;"
out=$(apply); refused "P18 a premise recorded for a transit authority before the group is lifted is refused" "already recorded for a transit authority" "$out" $?
exit $fail

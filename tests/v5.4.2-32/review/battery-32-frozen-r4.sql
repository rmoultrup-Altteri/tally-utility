-- ============================================================================
-- BATTERY v5.4.2-32 — Texas cities, transit authorities, districts and
--   combined tax areas as places (tests first, 2026-12-29; interface:
--   application/texas-places-build-2026-12-29/v5.4.2-32-design.md)
-- Run: psql -U tally -d <db-with-patch> -v ON_ERROR_STOP=1 -f battery-32.sql
-- One transaction, rolled back. Fixtures as the owner; what the application
-- meets is exercised as tally_app. refuses_at() requires the SQLSTATE AND a
-- fragment of the guard's message (or the constraint's name). ok_q() treats
-- NULL as a fail. The first FAIL stops the run.
--
--   V  the new kind of place and kinds of fact.
--   L  the load is exactly what the published files say: count and digest per
--      group. The figures come from expected.py, which reads only the files
--      (never the patch); digests-32.sh fails if they and this file differ.
--   M  on the tax axis a premise is in the city or in its combined area, never
--      both; on the regulatory axis it stays in the city.
--   P  the places whose sales tax is charged at a premise.
--   X  the report of premises whose sales tax cannot be charged as recorded:
--      over the state's limit (Ryan 2026-12-29: such a bill stops), the limit
--      or an area's list not known, a place the area names not recorded.
--   K  a combined area whose list of what still charges is not known: every
--      date before the lists start, and Itasca on any (Ryan 2026-12-30).
--   E  the lists end with the quarter they were read for (Ryan 2026-12-30).
--   W  a list withdrawn inside its quarter, and known again.
--   Q  San Antonio: two transit authorities over one city.
--   R  the published-rate report does not ask for a tax a combined area silences.
--
-- Real places are used, as loaded: Amarillo (2%) and Randall County Assistance
-- District No. 1 (0.5%), whose overlap is an area of its own at 2%; Abbott
-- (1.5%), whose second area is 1% beside Hill County 0.5% and a district 0.5%.
-- ============================================================================
BEGIN;

CREATE FUNCTION pg_temp.refuses_at(p_label text, p_sql text, p_state text, p_guard text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_con text;
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_con = CONSTRAINT_NAME;
    IF SQLSTATE = p_state AND (v_con = p_guard OR strpos(SQLERRM, p_guard) > 0) THEN
      RAISE NOTICE 'PASS %: refused by % (%)', p_label, p_guard, left(SQLERRM, 140);
      RETURN;
    END IF;
    RAISE EXCEPTION 'FAIL %: refused with % [%] (%), expected % by %', p_label, SQLSTATE, v_con, SQLERRM, p_state, p_guard;
  END;
  RAISE EXCEPTION 'FAIL %: accepted', p_label;
END $$;
CREATE FUNCTION pg_temp.ok_q(p_label text, p_sql text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v boolean;
BEGIN
  BEGIN
    EXECUTE p_sql INTO v;
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'FAIL %: the read raised % (%)', p_label, SQLSTATE, SQLERRM;
  END;
  IF v IS DISTINCT FROM true THEN RAISE EXCEPTION 'FAIL %', p_label; END IF;
  RAISE NOTICE 'PASS %', p_label;
END $$;
CREATE FUNCTION pg_temp.admits(p_label text, p_sql text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RAISE NOTICE 'PASS %', p_label;
EXCEPTION WHEN OTHERS THEN
  RAISE EXCEPTION 'FAIL %: refused with % (%)', p_label, SQLSTATE, SQLERRM;
END $$;


-- id(): this battery's uuids by a short hex tail.
CREATE FUNCTION pg_temp.id(p text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('00000000-0000-4000-8000-00000032' || lpad(p, 4, '0'))::uuid $$;
-- pl(): a loaded Texas place by kind and code.
CREATE FUNCTION pg_temp.pl(p_kind text, p_code text) RETURNS uuid LANGUAGE sql STABLE AS $$
  SELECT id FROM public.places WHERE kind_code = p_kind AND state_code = 'TX' AND place_code = p_code AND effective_to IS NULL $$;
-- charged(): the codes charged at a premise, in order, as known now unless told otherwise.
CREATE FUNCTION pg_temp.charged(p_loc text, p_on text DEFAULT '2026-11-15') RETURNS text LANGUAGE sql AS $$
  SELECT format($f$(SELECT array_agg(s.place_code ORDER BY s.place_code COLLATE "C") FROM public.sales_tax_places_as_of(%L, %L, now()) s)$f$, pg_temp.id(p_loc), p_on) $$;
CREATE FUNCTION pg_temp.member_sql(p_loc text, p_kind text, p_code text, p_axis text DEFAULT 'tax', p_from date DEFAULT '2026-10-01', p_to date DEFAULT NULL,
                                   p_relation text DEFAULT 'within', p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql AS $$
  SELECT format($f$INSERT INTO public.premise_place_memberships (tenant_id, service_location_id, place_id, axis, relation, place_kind, valid_from, valid_to, evidence_kind, evidence_reference, evidence_date)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L, 'address_lookup', 'Comptroller locator 32', DATE '2026-01-01')$f$,
                pg_temp.id(p_tenant), pg_temp.id(p_loc), pg_temp.pl(p_kind, p_code), p_axis, p_relation, p_kind, p_from, p_to) $$;
CREATE FUNCTION pg_temp.levy_sql(p_id text, p_kind text, p_code text, p_rate numeric, p_homes boolean, p_service text DEFAULT 'gas', p_tenant text DEFAULT 'a1', p_to date DEFAULT NULL) RETURNS text LANGUAGE sql AS $$
  SELECT format($f$INSERT INTO public.tax_levies (id, tenant_id, state_code, service_type, system_kind, place_kind, place_code, tax_kind, effective_from, effective_to,
                     tariff_reference, terms_kind, terms_version, terms_source)
                   VALUES (%L, %L, 'TX', %L, 'distribution', %L, %L, 'sales_tax', DATE '2026-10-01', %L, 'Tariff 32', 'tax_levy', 1, %L)$f$,
                pg_temp.id(p_id), pg_temp.id(p_tenant), p_service, p_kind, p_code, p_to,
                jsonb_build_object('rate_percent', p_rate, 'stacking_position', 1, 'computed_on', '[]'::jsonb, 'source_kind', 'statute', 'citation', 'Tax Code ch. 321', 'reaches_residential', p_homes)::text) $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app, tally_core;

-- ---------------------------------------------------------------------------
-- V  the vocabulary
-- ---------------------------------------------------------------------------
SELECT pg_temp.ok_q('V1 a combined tax area is a kind of place: tax axis only, under a city, in the city''s exclusive group',
  $q$SELECT membership_axes = ARRAY['tax'] AND parent_kinds = ARRAY['municipality']
            AND exclusivity_group = (SELECT exclusivity_group FROM public.place_kinds WHERE kind_code = 'municipality')
       FROM public.place_kinds WHERE kind_code = 'combined_tax_area'$q$);
SELECT pg_temp.ok_q('V2 it levies sales tax, beside the five kinds that did',
  $q$SELECT place_kinds @> ARRAY['state', 'county', 'municipality', 'transit_authority', 'special_purpose_district', 'combined_tax_area'] AND cardinality(place_kinds) = 6
       FROM public.tax_kinds WHERE tax_kind = 'sales_tax'$q$);
SELECT pg_temp.ok_q('V3 it carries a published rate in percent, beside the five kinds that did',
  $q$SELECT 'combined_tax_area' = ANY (place_kinds) AND cardinality(place_kinds) = 6 AND value_min = 0 AND value_max = 100
       FROM public.place_fact_kinds WHERE fact_code = 'sales_tax_rate'$q$);
SELECT pg_temp.ok_q('V4 the new facts: the Comptroller''s code of a city or county, a city''s Census code, a state''s limit, what still charges in a combined area (keyed), and whether that list is known',
  $q$SELECT count(*) = 5 AND bool_and(CASE fact_code
              WHEN 'tax_authority_code'      THEN value_type = 'text' AND NOT keyed AND place_kinds = ARRAY['municipality', 'county']
              WHEN 'census_place_code'       THEN value_type = 'text' AND NOT keyed AND place_kinds = ARRAY['municipality']
              WHEN 'local_sales_tax_limit'   THEN value_type = 'number' AND NOT keyed AND place_kinds = ARRAY['state'] AND value_min = 0 AND value_max = 101
              WHEN 'sales_tax_also_charged'  THEN value_type = 'boolean' AND keyed AND place_kinds = ARRAY['combined_tax_area']
              WHEN 'sales_tax_also_charged_known_before' THEN value_type = 'text' AND NOT keyed AND place_kinds = ARRAY['combined_tax_area'] END)
       FROM public.place_fact_kinds WHERE fact_code IN ('tax_authority_code', 'census_place_code', 'local_sales_tax_limit', 'sales_tax_also_charged', 'sales_tax_also_charged_known_before')$q$);
SELECT pg_temp.ok_q('V5 the guards lifted to change the vocabulary are back, always on',
  $q$SELECT count(*) = 2 AND bool_and(tgenabled = 'A') FROM pg_trigger
      WHERE tgname = 'a_enforce_place_vocabulary_immutable' AND tgrelid IN ('public.place_kinds'::regclass, 'public.place_fact_kinds'::regclass)$q$);
SELECT pg_temp.ok_q('V7 transit authorities stack, as districts do; a premise is still in one county and one city',
  $q$SELECT count(*) FILTER (WHERE exclusivity_group IS NULL) = 2 AND count(*) FILTER (WHERE kind_code IN ('county', 'municipality') AND exclusivity_group IS NOT NULL) = 2
       FROM public.place_kinds WHERE kind_code IN ('transit_authority', 'special_purpose_district', 'county', 'municipality')$q$);
SELECT pg_temp.ok_q('V6 the places comment says a city''s code is its USGS number',
  $q$SELECT obj_description('public.places'::regclass) ~ 'USGS'$q$);

SAVEPOINT v8;
SELECT pg_temp.admits('V8 a state that sets no limit is recorded with 100', $q$INSERT INTO public.place_facts (place_id, fact_code, value, effective_from, effective_to, source_note)
  VALUES (pg_temp.pl('state', 'TX'), 'local_sales_tax_limit', '100', DATE '2020-01-01', DATE '2026-07-01', 'battery-32')$q$);
SELECT pg_temp.refuses_at('V8b and 101 is no limit', $q$INSERT INTO public.place_facts (place_id, fact_code, value, effective_from, effective_to, source_note)
  VALUES (pg_temp.pl('state', 'TX'), 'local_sales_tax_limit', '101', DATE '2019-01-01', DATE '2020-01-01', 'battery-32')$q$, '23514', 'local_sales_tax_limit takes a number');
ROLLBACK TO SAVEPOINT v8;

-- ---------------------------------------------------------------------------
-- L  the load
-- ---------------------------------------------------------------------------
SELECT pg_temp.ok_q('L1 the cities: every active one on the Census list, and every one that levies a city sales tax',
  $q$SELECT count(*) = 1227 AND md5(string_agg(t, E'\n' ORDER BY t COLLATE "C")) = '81cedb46998b4e50379b5fd6ba983c68'
       FROM (SELECT p.place_code || '|' || p.name || '|' || p.effective_from AS t FROM public.places p WHERE p.kind_code = 'municipality' AND p.state_code = 'TX' AND p.effective_to IS NULL) x$q$);
SELECT pg_temp.ok_q('L2 the transit authorities',
  $q$SELECT count(*) = 10 AND md5(string_agg(t, E'\n' ORDER BY t COLLATE "C")) = '683f40b57e1871d6b684709740b712cd'
       FROM (SELECT p.place_code || '|' || p.name || '|' || p.effective_from AS t FROM public.places p WHERE p.kind_code = 'transit_authority' AND p.state_code = 'TX' AND p.effective_to IS NULL) x$q$);
SELECT pg_temp.ok_q('L3 the special districts',
  $q$SELECT count(*) = 512 AND md5(string_agg(t, E'\n' ORDER BY t COLLATE "C")) = 'bce15ed849b914b7b7dcec06b8763972'
       FROM (SELECT p.place_code || '|' || p.name || '|' || p.effective_from AS t FROM public.places p WHERE p.kind_code = 'special_purpose_district' AND p.state_code = 'TX' AND p.effective_to IS NULL) x$q$);
SELECT pg_temp.ok_q('L4 the combined areas, each under its city',
  $q$SELECT count(*) = 112 AND md5(string_agg(t, E'\n' ORDER BY t COLLATE "C")) = 'dd14b17d3d218ab0ff3e599e8590604a'
       FROM (SELECT p.place_code || '|' || p.name || '|' || (SELECT c.place_code FROM public.places c WHERE c.id = p.parent_place_id AND c.kind_code = 'municipality') || '|' || p.effective_from AS t FROM public.places p WHERE p.kind_code = 'combined_tax_area' AND p.state_code = 'TX' AND p.effective_to IS NULL) x$q$);
SELECT pg_temp.ok_q('L5 the published rates, in percent: state, counties, cities, authorities, districts, areas',
  $q$SELECT count(*) = 1935 AND md5(string_agg(t, E'\n' ORDER BY t COLLATE "C")) = '9f0bbd865d09b65e202c0d1ea1810544'
       FROM (SELECT p.kind_code || '|' || p.place_code || '|' || trim_scale((f.value #>> '{}')::numeric) AS t FROM public.place_facts f JOIN public.places p ON p.id = f.place_id WHERE f.fact_code = 'sales_tax_rate' AND p.state_code = 'TX' AND f.effective_to IS NULL) x$q$);
SELECT pg_temp.ok_q('L6 whether each city and district taxes residential gas',
  $q$SELECT count(*) = 1687 AND md5(string_agg(t, E'\n' ORDER BY t COLLATE "C")) = 'cf8a2bc6d730c01829e378f9c729acf0'
       FROM (SELECT p.kind_code || '|' || p.place_code || '|' || (f.value #>> '{}') AS t FROM public.place_facts f JOIN public.places p ON p.id = f.place_id WHERE f.fact_code = 'residential_gas_taxable' AND p.state_code = 'TX' AND f.effective_to IS NULL) x$q$);
SELECT pg_temp.ok_q('L7 each districts type',
  $q$SELECT count(*) = 512 AND md5(string_agg(t, E'\n' ORDER BY t COLLATE "C")) = '6022c1f3fddb294ccf16f8dd7e17b052'
       FROM (SELECT p.place_code || '|' || (f.value #>> '{}') AS t FROM public.place_facts f JOIN public.places p ON p.id = f.place_id WHERE f.fact_code = 'special_district_type' AND p.state_code = 'TX' AND f.effective_to IS NULL) x$q$);
SELECT pg_temp.ok_q('L8 the Comptrollers code of each city and county that has one',
  $q$SELECT count(*) = 1300 AND md5(string_agg(t, E'\n' ORDER BY t COLLATE "C")) = '2677871aab9be124a7c6a7043902c904'
       FROM (SELECT p.kind_code || '|' || p.place_code || '|' || (f.value #>> '{}') AS t FROM public.place_facts f JOIN public.places p ON p.id = f.place_id WHERE f.fact_code = 'tax_authority_code' AND p.state_code = 'TX' AND f.effective_to IS NULL) x$q$);
SELECT pg_temp.ok_q('L9 each citys Census code',
  $q$SELECT count(*) = 1227 AND md5(string_agg(t, E'\n' ORDER BY t COLLATE "C")) = '4f583e436425ec4b4339039632623b0a'
       FROM (SELECT p.place_code || '|' || (f.value #>> '{}') AS t FROM public.place_facts f JOIN public.places p ON p.id = f.place_id WHERE f.fact_code = 'census_place_code' AND p.state_code = 'TX' AND f.effective_to IS NULL) x$q$);
SELECT pg_temp.ok_q('L10 what still charges in each combined area',
  $q$SELECT count(*) = 71 AND md5(string_agg(t, E'\n' ORDER BY t COLLATE "C")) = '9efb32d824fa5fbeb818a94e35373a31'
       FROM (SELECT p.place_code || '|' || f.fact_key AS t FROM public.place_facts f JOIN public.places p ON p.id = f.place_id WHERE f.fact_code = 'sales_tax_also_charged' AND p.state_code = 'TX' AND f.effective_to IS NULL AND f.value = 'true') x$q$);
SELECT pg_temp.ok_q('L10b the areas whose list is known, to the end of the quarter: all but Itascas (Ryan 2026-12-30)',
  $q$SELECT count(*) = 111 AND md5(string_agg(t, E'\n' ORDER BY t COLLATE "C")) = 'e62ebb7b0fba1aff46439f7d1d0e26fb'
       FROM (SELECT p.place_code || '|' || (f.value #>> '{}') AS t FROM public.place_facts f JOIN public.places p ON p.id = f.place_id WHERE f.fact_code = 'sales_tax_also_charged_known_before' AND p.state_code = 'TX' AND f.effective_to IS NULL) x$q$);
SELECT pg_temp.ok_q('L10c Itascas area is there with its own rate, and nothing says what else charges in it',
  $q$SELECT array_agg(f.fact_code || ' ' || (f.value #>> '{}')) = ARRAY['sales_tax_rate 1.5'] FROM public.place_facts f WHERE f.place_id = pg_temp.pl('combined_tax_area', '6109616')$q$);
SELECT pg_temp.ok_q('L11 the state''s limit on local sales tax is 2 percent',
  $q$SELECT count(*) = 1 AND bool_and(f.value = '2') FROM public.place_facts f JOIN public.places p ON p.id = f.place_id
      WHERE p.kind_code = 'state' AND p.state_code = 'TX' AND f.fact_code = 'local_sales_tax_limit' AND f.effective_to IS NULL$q$);
SELECT pg_temp.ok_q('L12 cities, authorities and districts sit under Texas',
  $q$SELECT count(*) = 1749 AND bool_and(p.parent_place_id = pg_temp.pl('state', 'TX')) FROM public.places p
      WHERE p.state_code = 'TX' AND p.kind_code IN ('municipality', 'transit_authority', 'special_purpose_district')$q$);
SELECT pg_temp.ok_q('L13 in every combined area whose list is known its own rate and the rates still charged there add to exactly the limit',
  $q$SELECT count(*) = 111 AND bool_and(a.rate + coalesce(a.also, 0) = 2) FROM (
       SELECT p.id, (SELECT (f.value #>> '{}')::numeric FROM public.place_facts f WHERE f.place_id = p.id AND f.fact_code = 'sales_tax_rate') AS rate,
              (SELECT sum((r.value #>> '{}')::numeric) FROM public.place_facts k
                 JOIN public.places o ON o.state_code = 'TX' AND o.kind_code = split_part(k.fact_key, ':', 1) AND o.place_code = split_part(k.fact_key, ':', 2)
                 JOIN public.place_facts r ON r.place_id = o.id AND r.fact_code = 'sales_tax_rate'
                WHERE k.place_id = p.id AND k.fact_code = 'sales_tax_also_charged' AND k.value = 'true') AS also
         FROM public.places p WHERE p.kind_code = 'combined_tax_area' AND EXISTS (SELECT 1 FROM public.place_facts n WHERE n.place_id = p.id AND n.fact_code = 'sales_tax_also_charged_known_before')) a$q$);
SELECT pg_temp.ok_q('L14 the rates, and what still charges, are dated from the quarter of the file: nothing earlier is claimed',
  $q$SELECT count(*) > 0 AND bool_and(f.effective_from = DATE '2026-10-01') FROM public.place_facts f JOIN public.places p ON p.id = f.place_id
      WHERE p.state_code = 'TX' AND f.fact_code IN ('sales_tax_rate', 'residential_gas_taxable', 'sales_tax_also_charged', 'sales_tax_also_charged_known_before', 'local_sales_tax_limit', 'tax_authority_code', 'census_place_code')$q$);
SELECT pg_temp.ok_q('L15 every row loaded cites its source and the patch',
  $q$SELECT bool_and(note ~ '(Comptroller|Census|USGS|Tax Code)' AND note ~ 'v5\.4\.2-32') FROM (
       SELECT p.source_note AS note FROM public.places p WHERE p.state_code = 'TX' AND p.kind_code IN ('municipality', 'transit_authority', 'special_purpose_district', 'combined_tax_area')
       UNION ALL SELECT f.source_note FROM public.place_facts f JOIN public.places p ON p.id = f.place_id
                  WHERE p.state_code = 'TX' AND f.fact_code NOT IN ('time_zone', 'time_zone_uniform')) x$q$);
SELECT pg_temp.ok_q('L16 the file''s "Error" and "Unspecified" rows are not places',
  $q$SELECT NOT EXISTS (SELECT 1 FROM public.places WHERE name ~* '(^error|unspecified)' OR place_code IN ('5888506', '5999502', '3999986', '3999995', '1555553', '1777779'))$q$);
SELECT pg_temp.ok_q('L17 a city the rate file gives no sales tax is there, with no Comptroller code, rate or residential fact (Shoreacres; the city page still has 2 percent, known limit L8)',
  $q$SELECT count(*) = 1 AND bool_and(NOT EXISTS (SELECT 1 FROM public.place_facts f WHERE f.place_id = p.id AND f.fact_code IN ('tax_authority_code', 'sales_tax_rate', 'residential_gas_taxable')))
       FROM public.places p WHERE p.kind_code = 'municipality' AND p.state_code = 'TX' AND p.name = 'Shoreacres'$q$);
SELECT pg_temp.ok_q('L18 the two cities named Reno are two places with their own codes and rates',
  $q$SELECT array_agg(p.place_code || ' ' || (SELECT f.value #>> '{}' FROM public.place_facts f WHERE f.place_id = p.id AND f.fact_code = 'tax_authority_code') || ' '
                      || (SELECT f.value #>> '{}' FROM public.place_facts f WHERE f.place_id = p.id AND f.fact_code = 'sales_tax_rate') ORDER BY p.place_code)
            = ARRAY['02410924 2139059 1', '02410925 2184062 1.5'] FROM public.places p WHERE p.kind_code = 'municipality' AND p.name = 'Reno'$q$);

-- ---------------------------------------------------------------------------
-- Fixtures. T1's premises (all in Texas):
--   d1 business: Amarillo and the district, the combined area missed (2.5%)
--   d2 business: the Amarillo area and the district
--   d3 business: Abbott's second area, Hill County, ESD 1, and ESD 2-A (silenced)
--   d4 home:     Amarillo and the district, as d1
--   d5 business: Abbott's second area only (county and ESD 1 not recorded)
--   d6 business: Amarillo until 2026-11-01, then the area; the district throughout
--   d7 business: Amarillo and the district; known to be outside the area
--   d8 business: the Amarillo area; known to be outside the district
--   d10 business: Itasca's area and Hill County (the area's list not known)
--   d11 business: Abbott's first area and Hill County from 2026-01-01, before the
--      lists start; the utility's levies there from that day too
--   d12 business: San Antonio's combined area; d13 business: San Antonio itself;
--      both transit authorities there (recorded in section Q)
-- T2's: d9 business in the Amarillo area and the district.
-- ---------------------------------------------------------------------------
INSERT INTO public.tenants (id, name, slug) VALUES (pg_temp.id('a1'), 'T1 Gasco', 'bat32-t1'), (pg_temp.id('a2'), 'T2 Gasco', 'bat32-t2');
INSERT INTO public.users (id, tenant_id, display_name, email, role, is_active) VALUES
  (pg_temp.id('b1'), pg_temp.id('a1'), 'Op1', 'op1@bat32.test', 'operator', true), (pg_temp.id('b2'), pg_temp.id('a2'), 'Op2', 'op2@bat32.test', 'operator', true);
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, effective_from, evidence_reference, evidence_date)
SELECT pg_temp.id(t), s, 'distribution', 'TX', 'investor_owned', true, DATE '2000-01-01', 'Battery certificate', DATE '2000-01-01'
  FROM (VALUES ('a1', 'gas'), ('a1', 'water'), ('a2', 'gas')) v(t, s);
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type)
SELECT pg_temp.id('c' || n), pg_temp.id(CASE n WHEN 9 THEN 'a2' ELSE 'a1' END), 'B32-C' || n, CASE n WHEN 4 THEN 'residential' ELSE 'commercial' END FROM generate_series(1, 13) n;
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip)
SELECT pg_temp.id('d' || n), pg_temp.id(CASE n WHEN 9 THEN 'a2' ELSE 'a1' END), pg_temp.id('c' || n), 'L' || n, n || ' Main', 'Amarillo', 'TX', '79101' FROM generate_series(1, 13) n;
DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT * FROM (VALUES
      ('d1', 'municipality', '02409694', NULL::date, NULL::date, 'within', 'a1'), ('d1', 'special_purpose_district', '5191508', NULL, NULL, 'within', 'a1'),
      ('d2', 'combined_tax_area', '6191606', NULL, NULL, 'within', 'a1'),         ('d2', 'special_purpose_district', '5191508', NULL, NULL, 'within', 'a1'),
      ('d3', 'combined_tax_area', '6109625', NULL, NULL, 'within', 'a1'),         ('d3', 'county', '48217', NULL, NULL, 'within', 'a1'),
      ('d3', 'special_purpose_district', '5109536', NULL, NULL, 'within', 'a1'),  ('d3', 'special_purpose_district', '5109527', NULL, NULL, 'within', 'a1'),
      ('d4', 'municipality', '02409694', NULL, NULL, 'within', 'a1'),             ('d4', 'special_purpose_district', '5191508', NULL, NULL, 'within', 'a1'),
      ('d5', 'combined_tax_area', '6109625', NULL, NULL, 'within', 'a1'),
      ('d6', 'municipality', '02409694', NULL, DATE '2026-11-01', 'within', 'a1'), ('d6', 'combined_tax_area', '6191606', DATE '2026-11-01', NULL, 'within', 'a1'),
      ('d6', 'special_purpose_district', '5191508', NULL, NULL, 'within', 'a1'),
      ('d7', 'municipality', '02409694', NULL, NULL, 'within', 'a1'),             ('d7', 'special_purpose_district', '5191508', NULL, NULL, 'within', 'a1'),
      ('d7', 'combined_tax_area', '6191606', NULL, NULL, 'outside', 'a1'),
      ('d8', 'combined_tax_area', '6191606', NULL, NULL, 'within', 'a1'),         ('d8', 'special_purpose_district', '5191508', NULL, NULL, 'outside', 'a1'),
      ('d9', 'combined_tax_area', '6191606', NULL, NULL, 'within', 'a2'),         ('d9', 'special_purpose_district', '5191508', NULL, NULL, 'within', 'a2')
    ) v(loc, kind, code, f, t, rel, ten) LOOP
    IF pg_temp.pl(r.kind, r.code) IS NULL THEN RAISE EXCEPTION 'SETUP: % % is not loaded', r.kind, r.code; END IF;
    EXECUTE pg_temp.member_sql(r.loc, r.kind, r.code, 'tax', coalesce(r.f, DATE '2026-10-01'), r.t, r.rel, r.ten);
  END LOOP;
  RAISE NOTICE 'SETUP: fixtures planted';
END $$;

-- ---------------------------------------------------------------------------
-- M  recording a premise in a combined area
-- ---------------------------------------------------------------------------
SET ROLE tally_app;
SELECT set_config('app.user_id', pg_temp.id('b1')::text, true);
SELECT pg_temp.refuses_at('M1 a premise in the area is not also in the city on the tax axis', pg_temp.member_sql('d2', 'municipality', '02409694'), '23P01', 'premise_place_memberships_exclusive');
SELECT pg_temp.refuses_at('M2 nor the other way round', pg_temp.member_sql('d1', 'combined_tax_area', '6191606'), '23P01', 'premise_place_memberships_exclusive');
SELECT pg_temp.refuses_at('M3 nor in two areas at once', pg_temp.member_sql('d2', 'combined_tax_area', '6188601'), '23P01', 'premise_place_memberships_exclusive');
SELECT pg_temp.refuses_at('M4 an area is no place for rates and customer rules', pg_temp.member_sql('d2', 'combined_tax_area', '6191606', 'regulatory'), '23514', 'not the regulatory axis');
SELECT pg_temp.admits('M5 the premise stays in the city on the regulatory axis', pg_temp.member_sql('d2', 'municipality', '02409694', 'regulatory'));
SELECT pg_temp.refuses_at('M6 the application writes no combined area',
  $q$INSERT INTO public.places (kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
     SELECT 'combined_tax_area', 'TX', '6999999', 'X', pg_temp.pl('municipality', '02409694'), DATE '2026-10-01', 'x'$q$, '42501', 'permission denied');
RESET ROLE;
SELECT pg_temp.refuses_at('M7 an area sits under a city, not under the state',
  $q$INSERT INTO public.places (kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
     SELECT 'combined_tax_area', 'TX', '6999999', 'X', pg_temp.pl('state', 'TX'), DATE '2026-10-01', 'battery-32'$q$, '23514', 'is not a municipality');

-- ---------------------------------------------------------------------------
-- P  the places whose sales tax is charged at a premise
-- ---------------------------------------------------------------------------
SET ROLE tally_app;
SELECT pg_temp.ok_q('P1 no combined area: every tax place the premise is in, and the state', 'SELECT ' || pg_temp.charged('d1') || $q$ = ARRAY['02409694', '5191508', 'TX']$q$);
SELECT pg_temp.ok_q('P2 in the area: the state and the area; the district is recorded and not charged', 'SELECT ' || pg_temp.charged('d2') || $q$ = ARRAY['6191606', 'TX']$q$);
SELECT pg_temp.ok_q('P3 an area that names a county and a district: they are charged, the district it does not name is not',
  'SELECT ' || pg_temp.charged('d3') || $q$ = ARRAY['48217', '5109536', '6109625', 'TX']$q$);
SELECT pg_temp.refuses_at('P4 a place the area names and the premise is not recorded in: no answer, for one would be short', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d5'), DATE '2026-11-15', now())$q$, 'P0002', 'not recorded within county:48217, special_purpose_district:5109536');
SAVEPOINT p4;
SELECT pg_temp.admits('P4b the county is recorded, and the district as a place the premise is outside',
  pg_temp.member_sql('d5', 'county', '48217') || '; ' || pg_temp.member_sql('d5', 'special_purpose_district', '5109536', 'tax', '2026-10-01', NULL, 'outside'));
SELECT pg_temp.refuses_at('P4c outside is not within: only the district is missing now', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d5'), DATE '2026-11-15', now())$q$, 'P0002', 'not recorded within special_purpose_district:5109536');
ROLLBACK TO SAVEPOINT p4;
SELECT pg_temp.ok_q('P5 the day before the area starts for the premise: the city and the district', 'SELECT ' || pg_temp.charged('d6', '2026-10-31') || $q$ = ARRAY['02409694', '5191508', 'TX']$q$);
SELECT pg_temp.ok_q('P5b from its first day: the area', 'SELECT ' || pg_temp.charged('d6', '2026-11-01') || $q$ = ARRAY['6191606', 'TX']$q$);
SELECT pg_temp.ok_q('P6 known to be outside the area: nothing is silenced', 'SELECT ' || pg_temp.charged('d7') || $q$ = ARRAY['02409694', '5191508', 'TX']$q$);
SELECT pg_temp.ok_q('P7 a place the premise is known to be outside is never charged', 'SELECT ' || pg_temp.charged('d8') || $q$ = ARRAY['6191606', 'TX']$q$);
SELECT pg_temp.ok_q('P8 it names each place by id, kind, state, code and name',
  $q$SELECT count(*) = 1 FROM public.sales_tax_places_as_of(pg_temp.id('d2'), DATE '2026-11-15', now()) s
      WHERE s.place_id = pg_temp.pl('combined_tax_area', '6191606') AND s.kind_code = 'combined_tax_area' AND s.state_code = 'TX' AND s.name = 'Amarillo/Randall County Assistance District No. 1'$q$);
SELECT pg_temp.refuses_at('P9 no premise', $q$SELECT * FROM public.sales_tax_places_as_of(NULL, DATE '2026-11-15', now())$q$, '22004', 'sales_tax_places_as_of: the premise, the date and the recorded-at instant are required');
SELECT pg_temp.refuses_at('P9b no date', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d1'), NULL, now())$q$, '22004', 'sales_tax_places_as_of: the premise, the date and the recorded-at instant are required');
SELECT pg_temp.refuses_at('P9c no instant', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d1'), DATE '2026-11-15', NULL)$q$, '22004', 'sales_tax_places_as_of: the premise, the date and the recorded-at instant are required');
SELECT pg_temp.refuses_at('P10 another utility''s premise is not found', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d9'), DATE '2026-11-15', now())$q$, 'P0002', 'not found');
SAVEPOINT p15;
SELECT pg_temp.admits('P15a the premise is outside every city after all', $q$UPDATE public.premise_place_memberships SET void_reason = 'outside every city' WHERE service_location_id = pg_temp.id('d8') AND place_kind = 'combined_tax_area'$q$);
SELECT pg_temp.admits('P15b', pg_temp.member_sql('d8', 'unincorporated_area', (SELECT place_code FROM public.places WHERE kind_code = 'unincorporated_area' AND state_code = 'TX' AND effective_to IS NULL)));
SELECT pg_temp.ok_q('P15c ground outside every city levies nothing: the state only', 'SELECT ' || pg_temp.charged('d8') || $q$ = ARRAY['TX']$q$);
ROLLBACK TO SAVEPOINT p15;
RESET ROLE;
-- What still charges in an area is read as of the date, and as known at the instant.
SAVEPOINT facts;
INSERT INTO public.place_facts (id, place_id, fact_code, fact_key, value, effective_from, source_note)
VALUES (pg_temp.id('f1'), pg_temp.pl('combined_tax_area', '6191606'), 'sales_tax_also_charged', 'special_purpose_district:5191508', 'true', DATE '2026-12-01', 'battery-32');
SELECT pg_temp.ok_q('P11 a place that charges there from December is not charged in November', 'SELECT ' || pg_temp.charged('d2') || $q$ = ARRAY['6191606', 'TX']$q$);
SELECT pg_temp.ok_q('P11c a premise not in that place has its answer until then', 'SELECT ' || pg_temp.charged('d8') || $q$ = ARRAY['6191606', 'TX']$q$);
SELECT pg_temp.refuses_at('P11d and none from December', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d8'), DATE '2026-12-01', now())$q$, 'P0002', 'not recorded within special_purpose_district:5191508');
SELECT pg_temp.ok_q('P11b and is in December', 'SELECT ' || pg_temp.charged('d2', '2026-12-01') || $q$ = ARRAY['5191508', '6191606', 'TX']$q$);
SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
ALTER TABLE public.place_facts DISABLE TRIGGER a_enforce_place_fact;
UPDATE public.place_facts SET created_at = now() + interval '1 hour' WHERE id = pg_temp.id('f1');
SELECT pg_temp.ok_q('P12 recorded after the instant: not yet known, not charged', 'SELECT ' || pg_temp.charged('d2', '2026-12-01') || $q$ = ARRAY['6191606', 'TX']$q$);
SELECT pg_temp.ok_q('P12b nor does it stop the premise that is not in it', 'SELECT ' || pg_temp.charged('d8', '2026-12-01') || $q$ = ARRAY['6191606', 'TX']$q$);
UPDATE public.place_facts SET created_at = now(), effective_to = DATE '2026-12-15', closed_at = now() + interval '1 hour' WHERE id = pg_temp.id('f1');
SELECT pg_temp.refuses_at('P13c and the premise not in it has no answer, as then known', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d8'), DATE '2026-12-20', now())$q$, 'P0002', 'not recorded within special_purpose_district:5191508');
SELECT pg_temp.ok_q('P13 its end recorded after the instant: still charged as then known', 'SELECT ' || pg_temp.charged('d2', '2026-12-20') || $q$ = ARRAY['5191508', '6191606', 'TX']$q$);
UPDATE public.place_facts SET closed_at = now() WHERE id = pg_temp.id('f1');
SELECT pg_temp.ok_q('P13b its end known: charged to the day before it, not on it',
  'SELECT ' || pg_temp.charged('d2', '2026-12-14') || $q$ = ARRAY['5191508', '6191606', 'TX'] AND $q$ || pg_temp.charged('d2', '2026-12-15') || $q$ = ARRAY['6191606', 'TX']$q$);
SELECT pg_temp.ok_q('P13d and from that day the premise not in it has its answer again', 'SELECT ' || pg_temp.charged('d8', '2026-12-15') || $q$ = ARRAY['6191606', 'TX']$q$);
UPDATE public.place_facts SET effective_to = NULL, closed_at = NULL, value = 'false' WHERE id = pg_temp.id('f1');
SELECT pg_temp.ok_q('P14b nor need a premise be recorded there', 'SELECT ' || pg_temp.charged('d8', '2026-12-01') || $q$ = ARRAY['6191606', 'TX']$q$);
SELECT pg_temp.ok_q('P14 a fact that says it does not charge there is no charge', 'SELECT ' || pg_temp.charged('d2', '2026-12-01') || $q$ = ARRAY['6191606', 'TX']$q$);
UPDATE public.place_facts SET value = 'true', fact_key = 'county:5191508' WHERE id = pg_temp.id('f1');
SELECT pg_temp.ok_q('P16 a fact naming another kind of place with the same code is no charge',
  $q$SELECT NOT public.combined_area_admits(pg_temp.pl('combined_tax_area', '6191606'), 'special_purpose_district', '5191508', DATE '2026-12-01', now())$q$);
SELECT pg_temp.refuses_at('P16b and being in the district is not being in the county it names', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'), DATE '2026-12-01', now())$q$, 'P0002', 'not recorded within county:5191508');
ROLLBACK TO SAVEPOINT facts;
SAVEPOINT p17;
SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
ALTER TABLE public.premise_place_memberships DISABLE TRIGGER USER;
UPDATE public.premise_place_memberships SET created_at = now() + interval '1 hour' WHERE service_location_id = pg_temp.id('d1') AND place_kind = 'special_purpose_district';
SELECT pg_temp.ok_q('P17 a place recorded for the premise after the instant: not yet known, not charged', 'SELECT ' || pg_temp.charged('d1') || $q$ = ARRAY['02409694', 'TX']$q$);
ROLLBACK TO SAVEPOINT p17;
-- A bill reads one instant. A place recorded for the premise after it must not
-- leave a short bill that today's report calls clean (round 2, Codex).
SAVEPOINT p18;
SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
ALTER TABLE public.premise_place_memberships DISABLE TRIGGER USER;
UPDATE public.premise_place_memberships SET created_at = now() + interval '1 hour' WHERE service_location_id = pg_temp.id('d3') AND place_kind = 'county';
SELECT pg_temp.refuses_at('P18 the county recorded after the bill''s instant: no answer at that instant', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d3'), DATE '2026-11-15', now())$q$, 'P0002', 'not recorded within county:48217');
SELECT pg_temp.ok_q('P18b at an instant after it was recorded: the whole answer',
  $q$SELECT array_agg(s.place_code ORDER BY s.place_code COLLATE "C") = ARRAY['48217', '5109536', '6109625', 'TX'] FROM public.sales_tax_places_as_of(pg_temp.id('d3'), DATE '2026-11-15', now() + interval '2 hours') s$q$);
SELECT pg_temp.ok_q('P18c and today''s report, which reads what is committed, does not list it: the bill''s own stop is the only guard',
  $q$SELECT NOT EXISTS (SELECT 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d3'))$q$);
ROLLBACK TO SAVEPOINT p18;

-- ---------------------------------------------------------------------------
-- X  premises whose local sales taxes pass the state's limit
-- ---------------------------------------------------------------------------
SET ROLE tally_app;
SELECT set_config('app.user_id', pg_temp.id('b1')::text, true);
SELECT pg_temp.admits('X0 the utility records its levies: the state, the city, the district, the areas, the county (a combined area levies like any place)',
  concat_ws('; ', pg_temp.levy_sql('91', 'state', 'TX', 6.25, false), pg_temp.levy_sql('92', 'municipality', '02409694', 2, true),
    pg_temp.levy_sql('93', 'special_purpose_district', '5191508', 0.5, false), pg_temp.levy_sql('94', 'combined_tax_area', '6191606', 2, true),
    pg_temp.levy_sql('95', 'combined_tax_area', '6109625', 1, true), pg_temp.levy_sql('96', 'county', '48217', 0.5, false),
    pg_temp.levy_sql('97', 'special_purpose_district', '5109536', 0.5, false), pg_temp.levy_sql('98', 'special_purpose_district', '5109527', 1, false),
    pg_temp.levy_sql('99', 'municipality', '02409694', 2, true, 'water')));
SELECT pg_temp.ok_q('X1 only the two businesses whose area is missed are over (2.5 of 2); exactly 2 is not over, nor is a silenced district counted, nor the state''s own tax',
  $q$SELECT array_agg(service_location_id ORDER BY service_location_id) = ARRAY[pg_temp.id('d1'), pg_temp.id('d7')]
            AND bool_and(local_rate_percent = 2.5 AND limit_percent = 2) FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE problem = 'over_limit'$q$);
SELECT pg_temp.ok_q('X2 the row says the service, the system, the customer type and the places that charge',
  $q$SELECT count(*) = 1 AND bool_and(problem = 'over_limit' AND service_type = 'gas' AND system_kind = 'distribution' AND customer_type = 'commercial'
            AND places = ARRAY['Amarillo', 'Randall County Assistance District No. 1'])
       FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d1')$q$);
SELECT pg_temp.ok_q('X3 a home counts only the taxes that reach homes: the same places, not over',
  $q$SELECT NOT EXISTS (SELECT 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d4'))$q$);
SELECT pg_temp.ok_q('X4 it reads the date: the premise recorded in the area from November was over in October',
  $q$SELECT count(*) = 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-10-31') WHERE service_location_id = pg_temp.id('d6') AND problem = 'over_limit'$q$);
SELECT pg_temp.refuses_at('X5 no utility', $q$SELECT * FROM public.sales_tax_premise_gaps(NULL, DATE '2026-11-15')$q$, '22004', 'required');
SELECT pg_temp.refuses_at('X5b no date', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), NULL)$q$, '22004', 'required');
SELECT pg_temp.ok_q('X6 another utility''s id answers nothing', $q$SELECT NOT EXISTS (SELECT 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a2'), DATE '2026-11-15'))$q$);
SAVEPOINT x7;
SELECT pg_temp.admits('X7a a home''s district starts to reach homes', $q$UPDATE public.tax_levies SET effective_to = DATE '2026-11-01' WHERE id = pg_temp.id('93')$q$);
SELECT pg_temp.ok_q('X7b a levy that has ended is not counted: nobody is over', $q$SELECT NOT EXISTS (SELECT 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE problem = 'over_limit')$q$);
SELECT pg_temp.admits('X7c', replace(pg_temp.levy_sql('9a', 'special_purpose_district', '5191508', 0.5, true), 'DATE ''2026-10-01''', 'DATE ''2026-11-01'''));
SELECT pg_temp.ok_q('X7d its successor reaches homes: the home is over too',
  $q$SELECT count(*) = 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d4') AND customer_type = 'residential' AND problem = 'over_limit'$q$);
ROLLBACK TO SAVEPOINT x7;
SAVEPOINT x8;
SELECT pg_temp.admits('X8a the clerk corrects the premise: its city record was wrong from the first day, it is in the area',
  $q$UPDATE public.premise_place_memberships SET void_reason = 'in the combined area' WHERE service_location_id = pg_temp.id('d1') AND place_kind = 'municipality'$q$);
SELECT pg_temp.admits('X8b', pg_temp.member_sql('d1', 'combined_tax_area', '6191606'));
SELECT pg_temp.ok_q('X8c it leaves the report', $q$SELECT NOT EXISTS (SELECT 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d1'))$q$);
ROLLBACK TO SAVEPOINT x8;
RESET ROLE;
-- As the owner, whom row-level security does not hold: the report's own filters.
SAVEPOINT x9;
SELECT pg_temp.admits('X9a T2 levies more than the limit in the area', pg_temp.levy_sql('9e', 'combined_tax_area', '6191606', 3, true, 'gas', 'a2'));
SELECT pg_temp.ok_q('X9b each utility''s report holds its own premises and its own rates',
  $q$SELECT (SELECT array_agg(service_location_id ORDER BY service_location_id) FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15')) = ARRAY[pg_temp.id('d1'), pg_temp.id('d5'), pg_temp.id('d7')]
        AND (SELECT array_agg(service_location_id || ' ' || local_rate_percent) FROM public.sales_tax_premise_gaps(pg_temp.id('a2'), DATE '2026-11-15')) = ARRAY[pg_temp.id('d9') || ' 3']$q$);
ROLLBACK TO SAVEPOINT x9;
SAVEPOINT x10;
UPDATE public.service_locations SET state = ' tx ' WHERE id = pg_temp.id('d1');
SELECT pg_temp.ok_q('X10 the premise''s state typed otherwise: still judged',
  $q$SELECT count(*) = 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d1')$q$);
ROLLBACK TO SAVEPOINT x10;
SAVEPOINT x11;
INSERT INTO public.place_facts (place_id, fact_code, value, effective_from, effective_to, source_note)
VALUES (pg_temp.pl('state', 'TX'), 'local_sales_tax_limit', '1', DATE '2020-01-01', DATE '2026-10-01', 'battery-32');
SELECT pg_temp.ok_q('X11 the limit is the one in force on the date: an older, lower one is not read',
  $q$SELECT array_agg(DISTINCT limit_percent) = ARRAY[2::numeric] AND count(*) = 2 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE problem = 'over_limit'$q$);
ROLLBACK TO SAVEPOINT x11;
SAVEPOINT x12;
INSERT INTO public.places (kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
VALUES ('special_purpose_district', 'TX', '6191606', 'A district with the area''s code', pg_temp.pl('state', 'TX'), DATE '2026-10-01', 'battery-32');
SELECT pg_temp.admits('X12a the utility levies for a district that has the area''s code', pg_temp.levy_sql('9f', 'special_purpose_district', '6191606', 1, true));
SELECT pg_temp.ok_q('X12b a levy answers only for its own kind of place',
  $q$SELECT array_agg(service_location_id ORDER BY service_location_id) = ARRAY[pg_temp.id('d1'), pg_temp.id('d7')] FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE problem = 'over_limit'$q$);
ROLLBACK TO SAVEPOINT x12;
SAVEPOINT x13;
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, effective_from, evidence_reference, evidence_date)
VALUES (pg_temp.id('a1'), 'gas', 'piped_propane_distribution', 'TX', 'investor_owned', true, DATE '2000-01-01', 'Battery certificate', DATE '2000-01-01');
SELECT pg_temp.admits('X13a the utility levies the city''s tax on a second gas system', replace(pg_temp.levy_sql('a0', 'municipality', '02409694', 2, true), '''distribution''', '''piped_propane_distribution'''));
SELECT pg_temp.ok_q('X13b each system is judged by itself',
  $q$SELECT count(*) = 2 AND bool_and(local_rate_percent = 2.5 AND system_kind = 'distribution') FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE problem = 'over_limit'$q$);
ROLLBACK TO SAVEPOINT x13;
SAVEPOINT x14;
INSERT INTO public.places (kind_code, state_code, place_code, name, effective_from, source_note) VALUES ('state', 'OK', 'OK', 'Oklahoma', DATE '1907-11-16', 'battery-32');
INSERT INTO public.place_facts (place_id, fact_code, value, effective_from, source_note)
SELECT id, 'local_sales_tax_limit', '1', DATE '2026-10-01', 'battery-32' FROM public.places WHERE kind_code = 'state' AND place_code = 'OK' AND effective_to IS NULL;
SELECT pg_temp.ok_q('X14 another state''s limit is not Texas''s',
  $q$SELECT count(*) = 2 AND bool_and(limit_percent = 2) FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE problem = 'over_limit'$q$);
ROLLBACK TO SAVEPOINT x14;
-- A premise in an area and not in a place its list names: 1 percent charged for 2, and the lookup does not make it up.
SELECT pg_temp.ok_q('X15 the premise in Abbott''s area alone is reported, with the two places its list names and nothing records; nobody else is',
  $q$SELECT array_agg(service_location_id) = ARRAY[pg_temp.id('d5')] AND bool_and(places = ARRAY['Hill County', 'Hill County Emergency Services District No. 1'] AND customer_type = 'commercial' AND service_type IS NULL)
       FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE problem = 'area_place_not_recorded'$q$);
SAVEPOINT x15;
SELECT pg_temp.admits('X15b the county is recorded, and the district as a place the premise is outside',
  pg_temp.member_sql('d5', 'county', '48217') || '; ' || pg_temp.member_sql('d5', 'special_purpose_district', '5109536', 'tax', '2026-10-01', NULL, 'outside'));
SELECT pg_temp.ok_q('X15c outside is not within: the district is still reported, the county no more',
  $q$SELECT count(*) = 1 AND bool_and(places = ARRAY['Hill County Emergency Services District No. 1']) FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d5')$q$);
ROLLBACK TO SAVEPOINT x15;
SELECT pg_temp.admits('X15d recorded in both, but only from December', pg_temp.member_sql('d5', 'county', '48217', 'tax', '2026-12-01') || '; ' || pg_temp.member_sql('d5', 'special_purpose_district', '5109536', 'tax', '2026-12-01'));
SELECT pg_temp.ok_q('X15e reported in November, not in December',
  $q$SELECT (SELECT cardinality(places) = 2 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-30') WHERE service_location_id = pg_temp.id('d5'))
        AND NOT EXISTS (SELECT 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-12-01') WHERE service_location_id = pg_temp.id('d5'))$q$);
UPDATE public.premise_place_memberships SET void_reason = 'battery-32' WHERE service_location_id = pg_temp.id('d5') AND place_kind = 'county';
SELECT pg_temp.ok_q('X15f a voided record is no record', $q$SELECT places = ARRAY['Hill County'] FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-12-01') WHERE service_location_id = pg_temp.id('d5')$q$);
ROLLBACK TO SAVEPOINT x15;
SAVEPOINT x16;
SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
ALTER TABLE public.place_facts DISABLE TRIGGER a_enforce_place_fact;
UPDATE public.place_facts SET fact_key = 'county:99999' WHERE place_id = pg_temp.pl('combined_tax_area', '6109625') AND fact_key = 'county:48217';
SELECT pg_temp.ok_q('X16 a list that names no known place is not passed over: its key is shown',
  $q$SELECT 'county:99999' = ANY (places) FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d5')$q$);
UPDATE public.place_facts SET value = 'false' WHERE place_id = pg_temp.pl('combined_tax_area', '6109625') AND fact_code = 'sales_tax_also_charged' AND fact_key LIKE 'special%';
SELECT pg_temp.ok_q('X16b a place the list says does not charge need not be recorded',
  $q$SELECT places = ARRAY['county:99999'] FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d5')$q$);
UPDATE public.place_facts SET effective_to = DATE '2026-11-01', closed_at = now() WHERE place_id = pg_temp.pl('combined_tax_area', '6109625') AND fact_key = 'county:99999';
SELECT pg_temp.ok_q('X16c nor one that has stopped charging there', $q$SELECT NOT EXISTS (SELECT 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d5'))$q$);
ROLLBACK TO SAVEPOINT x16;
-- No limit in force on the date.
SAVEPOINT x17;
SELECT pg_temp.admits('X17a a premise recorded in Amarillo and the district since 2025, and the city''s levy from January',
  concat_ws('; ', pg_temp.member_sql('d10', 'municipality', '02409694', 'tax', '2025-06-01'), pg_temp.member_sql('d10', 'special_purpose_district', '5191508', 'tax', '2025-06-01'),
    replace(replace(pg_temp.levy_sql('a1', 'municipality', '02409694', 2, true), 'DATE ''2026-10-01''', 'DATE ''2026-01-01'''), 'NULL', 'DATE ''2026-10-01''')));
SELECT pg_temp.ok_q('X17b before the limit starts it is not passed over: the limit is not known',
  $q$SELECT count(*) = 1 AND bool_and(service_location_id = pg_temp.id('d10') AND problem = 'limit_not_known' AND local_rate_percent = 2 AND limit_percent IS NULL AND places = ARRAY['Amarillo'])
       FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-09-30')$q$);
SELECT pg_temp.ok_q('X17c a premise whose utility levies no local tax that day owes the limit no answer',
  $q$SELECT NOT EXISTS (SELECT 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2025-12-31'))$q$);
ROLLBACK TO SAVEPOINT x17;
-- The report reads what is committed, not what this transaction's start knows.
SAVEPOINT x18;
SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
ALTER TABLE public.premise_place_memberships DISABLE TRIGGER USER;
UPDATE public.premise_place_memberships SET created_at = now() + interval '1 hour' WHERE service_location_id = pg_temp.id('d1') AND place_kind = 'special_purpose_district';
SELECT pg_temp.ok_q('X18 a place recorded after this transaction began counts: the business is still over',
  $q$SELECT count(*) = 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d1') AND problem = 'over_limit'$q$);
ROLLBACK TO SAVEPOINT x18;

SAVEPOINT x19;
SELECT pg_temp.admits('X19a the premise in Abbott''s area is recorded in the county on the regulatory axis only', pg_temp.member_sql('d5', 'county', '48217', 'regulatory'));
SELECT pg_temp.ok_q('X19 that is no tax record: the county is still reported', $q$SELECT 'Hill County' = ANY (places) FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d5')$q$);
ROLLBACK TO SAVEPOINT x19;

-- The report and the lookup must refuse the same premises (round 3, Opus).
SAVEPOINT x20;
INSERT INTO public.place_facts (place_id, fact_code, fact_key, value, effective_from, source_note)
VALUES (pg_temp.pl('combined_tax_area', '6191606'), 'sales_tax_also_charged', 'county:5191508', 'true', DATE '2026-12-01', 'battery-32');
SELECT pg_temp.ok_q('X20 a place named only from December is not asked for in November', $q$SELECT NOT EXISTS (SELECT 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d2'))$q$);
SELECT pg_temp.ok_q('X20b in December it is, and being in a district with its code is not being in it',
  $q$SELECT places = ARRAY['county:5191508'] FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-12-01') WHERE service_location_id = pg_temp.id('d2') AND problem = 'area_place_not_recorded'$q$);
ROLLBACK TO SAVEPOINT x20;

-- Before K: K14b would catch a stale read of the list by a refusal, this by the answer.
SAVEPOINT r9;
UPDATE public.tax_levies SET effective_to = DATE '2026-11-01' WHERE id = pg_temp.id('93');
UPDATE public.premise_place_memberships SET void_reason = 'battery-32' WHERE place_kind = 'special_purpose_district' AND place_id = pg_temp.pl('special_purpose_district', '5191508') AND relation = 'within'
   AND service_location_id IN (pg_temp.id('d1'), pg_temp.id('d4'), pg_temp.id('d7'));
INSERT INTO public.place_facts (id, place_id, fact_code, fact_key, value, effective_from, source_note)
VALUES (pg_temp.id('f3'), pg_temp.pl('combined_tax_area', '6191606'), 'sales_tax_also_charged', 'special_purpose_district:5191508', 'true', DATE '2026-11-01', 'battery-32');
SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
ALTER TABLE public.place_facts DISABLE TRIGGER a_enforce_place_fact;
UPDATE public.place_facts SET created_at = now() + interval '1 hour' WHERE id = pg_temp.id('f3');
SELECT pg_temp.ok_q('R9 it reads what is committed: a place shown to charge in the area after this transaction began is asked for',
  $q$SELECT count(*) = 1 AND bool_and(place_code = '5191508' AND levy_id IS NULL) FROM public.tax_levy_reference_gaps(pg_temp.id('a1'), DATE '2026-11-15')$q$);
ROLLBACK TO SAVEPOINT r9;

-- ---------------------------------------------------------------------------
-- K  an area whose list of what still charges is not known
-- d10 and d11 are recorded here, so that the checks above stand on known areas.
-- ---------------------------------------------------------------------------
SET ROLE tally_app;
SELECT set_config('app.user_id', pg_temp.id('b1')::text, true);
SAVEPOINT k;
SELECT pg_temp.admits('K0 a premise in Itasca''s area and Hill County; one in Abbott''s first area and Hill County since January',
  concat_ws('; ', pg_temp.member_sql('d10', 'combined_tax_area', '6109616'), pg_temp.member_sql('d10', 'county', '48217'),
    pg_temp.member_sql('d11', 'combined_tax_area', '6109607', 'tax', '2026-01-01'), pg_temp.member_sql('d11', 'county', '48217', 'tax', '2026-01-01')));
SELECT pg_temp.refuses_at('K1 Itasca: what else charges there is not known, so there is no answer', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d10'), DATE '2026-11-15', now())$q$, 'P0002', 'combined tax area 6109616');
SELECT pg_temp.refuses_at('K2 the day before the lists start: no answer, not "the county does not charge"', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d11'), DATE '2026-09-30', now())$q$, 'P0002', 'is not known on 2026-09-30');
SELECT pg_temp.ok_q('K2b from the day they start: the county charges beside the area', 'SELECT ' || pg_temp.charged('d11', '2026-10-01') || $q$ = ARRAY['48217', '6109607', 'TX']$q$);
SELECT pg_temp.refuses_at('K3 asked beside a premise that has an answer, it is refused all the same', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'), DATE '2026-11-15', now()) UNION ALL SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d10'), DATE '2026-11-15', now())$q$, 'P0002', '6109616');
SAVEPOINT k3;
SELECT pg_temp.admits('K3b', $q$UPDATE public.premise_place_memberships SET void_reason = 'battery-32' WHERE service_location_id = pg_temp.id('d10') AND place_kind = 'county'$q$);
SELECT pg_temp.refuses_at('K3c with only the area and the state left', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d10'), DATE '2026-11-15', now())$q$, 'P0002', '6109616');
ROLLBACK TO SAVEPOINT k3;
SELECT pg_temp.ok_q('K4 an area whose list is known and empty is an answer: the area alone (Amarillo''s)',
  $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area', '6191606'), DATE '2026-11-15', now()) AND NOT public.combined_area_admits(pg_temp.pl('combined_tax_area', '6191606'), 'special_purpose_district', '5191508', DATE '2026-11-15', now())$q$);
SELECT pg_temp.ok_q('K4b and one with no word on its list is not known (Itasca''s)', $q$SELECT NOT public.combined_area_list_known(pg_temp.pl('combined_tax_area', '6109616'), DATE '2026-11-15', now())$q$);
SELECT pg_temp.refuses_at('K5 the test of one place refuses there too', $q$SELECT public.combined_area_admits(pg_temp.pl('combined_tax_area', '6109616'), 'county', '48217', DATE '2026-11-15', now())$q$, 'P0002', 'combined tax area 6109616');
SELECT pg_temp.refuses_at('K6 a place that is no combined area', $q$SELECT public.combined_area_admits(pg_temp.pl('municipality', '02409694'), 'county', '48217', DATE '2026-11-15', now())$q$, '22023', 'is no combined tax area');
SELECT pg_temp.refuses_at('K6b nor a list of its own', $q$SELECT public.combined_area_list_known(pg_temp.pl('municipality', '02409694'), DATE '2026-11-15', now())$q$, '22023', 'is no combined tax area');
SELECT pg_temp.refuses_at('K7a no area', $q$SELECT public.combined_area_admits(NULL, 'county', '48217', DATE '2026-11-15', now())$q$, '22004', 'combined_area_admits: every argument is required');
SELECT pg_temp.refuses_at('K7b no kind of place', $q$SELECT public.combined_area_admits(pg_temp.pl('combined_tax_area', '6191606'), NULL, '48217', DATE '2026-11-15', now())$q$, '22004', 'combined_area_admits: every argument is required');
SELECT pg_temp.refuses_at('K7c no code', $q$SELECT public.combined_area_admits(pg_temp.pl('combined_tax_area', '6191606'), 'county', NULL, DATE '2026-11-15', now())$q$, '22004', 'combined_area_admits: every argument is required');
SELECT pg_temp.refuses_at('K7d no date', $q$SELECT public.combined_area_admits(pg_temp.pl('combined_tax_area', '6191606'), 'county', '48217', NULL, now())$q$, '22004', 'combined_area_admits: every argument is required');
SELECT pg_temp.refuses_at('K7e no instant', $q$SELECT public.combined_area_admits(pg_temp.pl('combined_tax_area', '6191606'), 'county', '48217', DATE '2026-11-15', NULL)$q$, '22004', 'combined_area_admits: every argument is required');
SELECT pg_temp.refuses_at('K7f a list of no area', $q$SELECT public.combined_area_list_known(NULL, DATE '2026-11-15', now())$q$, '22004', 'combined_area_list_known: every argument is required');
SELECT pg_temp.refuses_at('K7g on no date', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area', '6191606'), NULL, now())$q$, '22004', 'combined_area_list_known: every argument is required');
SELECT pg_temp.refuses_at('K7h at no instant', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area', '6191606'), DATE '2026-11-15', NULL)$q$, '22004', 'combined_area_list_known: every argument is required');
SELECT pg_temp.ok_q('K8 another area does not charge in this one', $q$SELECT NOT public.combined_area_admits(pg_temp.pl('combined_tax_area', '6191606'), 'combined_tax_area', '6109625', DATE '2026-11-15', now())$q$);
-- The report: such a premise is listed, and the rest of the utility is still judged.
SELECT pg_temp.ok_q('K9 the report lists the premise in Itasca''s area as not known, once, with the area, and still finds the others',
  $q$SELECT count(*) FILTER (WHERE service_location_id = pg_temp.id('d10')) = 1
        AND bool_and(problem = 'area_list_not_known' AND places = ARRAY['Itasca/Hill County Emergency Services District No. 2-A'] AND customer_type = 'commercial'
                     AND local_rate_percent IS NULL AND limit_percent IS NULL) FILTER (WHERE service_location_id = pg_temp.id('d10'))
        AND count(*) FILTER (WHERE problem = 'over_limit') = 2 AND count(*) FILTER (WHERE service_location_id = pg_temp.id('d11')) = 0
       FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15')$q$);
SELECT pg_temp.ok_q('K10 on a date before the lists start the premise in Abbott''s area is listed',
  $q$SELECT array_agg(service_location_id || ' ' || problem) = ARRAY[pg_temp.id('d11') || ' area_list_not_known'] FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-09-30')$q$);
SELECT pg_temp.admits('K11a T1''s county levy ends; Abbott''s premises leave the county', $q$UPDATE public.tax_levies SET effective_to = DATE '2026-11-01' WHERE id = pg_temp.id('96'); UPDATE public.premise_place_memberships SET void_reason = 'battery-32' WHERE place_kind = 'county' AND service_location_id IN (pg_temp.id('d3'), pg_temp.id('d11'))$q$);
SELECT pg_temp.ok_q('K11 the published-rate report answers, and asks for the county, which nobody has shown to be silenced',
  $q$SELECT count(*) = 1 FROM public.tax_levy_reference_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE place_code = '48217' AND levy_id IS NULL$q$);
RESET ROLE;
-- The word that a list is known is itself read as of the date and as known at the instant.
INSERT INTO public.place_facts (id, place_id, fact_code, value, effective_from, source_note)
VALUES (pg_temp.id('f2'), pg_temp.pl('combined_tax_area', '6109616'), 'sales_tax_also_charged_known_before', '"2027-01-01"', DATE '2026-11-01', 'battery-32');
SELECT pg_temp.ok_q('K12 the list becomes known from November, naming nobody: the area alone', 'SELECT ' || pg_temp.charged('d10', '2026-11-01') || $q$ = ARRAY['6109616', 'TX']$q$);
SELECT pg_temp.refuses_at('K12b and not in October', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d10'), DATE '2026-10-31', now())$q$, 'P0002', '6109616');
SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
ALTER TABLE public.place_facts DISABLE TRIGGER a_enforce_place_fact;
UPDATE public.place_facts SET value = '"2026-11-15"' WHERE id = pg_temp.id('f2');
SELECT pg_temp.refuses_at('K13 the word names the first day the list is not good for', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d10'), DATE '2026-11-15', now())$q$, 'P0002', '6109616');
UPDATE public.place_facts SET value = '"soon"' WHERE id = pg_temp.id('f2');
SELECT pg_temp.refuses_at('K13b a word that names no date is no word', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d10'), DATE '2026-11-15', now())$q$, 'P0002', '6109616');
UPDATE public.place_facts SET value = '"2027-01-01"', created_at = now() + interval '1 hour' WHERE id = pg_temp.id('f2');
SELECT pg_temp.refuses_at('K14 an instant before it was recorded: not known then', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d10'), DATE '2026-11-15', now())$q$, 'P0002', '6109616');
SELECT pg_temp.ok_q('K14b the reports read what is committed: a list recorded after this transaction began is known',
  $q$SELECT NOT EXISTS (SELECT 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d10') AND problem = 'area_list_not_known')
        AND NOT EXISTS (SELECT 1 FROM public.tax_levy_reference_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE place_code = '48217')$q$);
UPDATE public.place_facts SET created_at = now(), effective_to = DATE '2026-11-10', closed_at = now() WHERE id = pg_temp.id('f2');
SELECT pg_temp.refuses_at('K15 the word ends: not known from that day', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d10'), DATE '2026-11-10', now())$q$, 'P0002', '6109616');
UPDATE public.place_facts SET closed_at = now() + interval '1 hour' WHERE id = pg_temp.id('f2');
SELECT pg_temp.ok_q('K15b its end recorded after the instant: known as then recorded', 'SELECT ' || pg_temp.charged('d10', '2026-11-15') || $q$ = ARRAY['6109616', 'TX']$q$);
ROLLBACK TO SAVEPOINT k;

-- ---------------------------------------------------------------------------
-- E  the lists are the quarter's: they end with it (Ryan 2026-12-30)
-- ---------------------------------------------------------------------------
SET ROLE tally_app;
SELECT set_config('app.user_id', pg_temp.id('b1')::text, true);
SELECT pg_temp.ok_q('E1 the last day of the quarter: the area''s list still answers', 'SELECT ' || pg_temp.charged('d3', '2026-12-31') || $q$ = ARRAY['48217', '5109536', '6109625', 'TX']$q$);
SELECT pg_temp.refuses_at('E2 the day after, with no new list loaded: no answer', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d3'), DATE '2027-01-01', now())$q$, 'P0002', 'combined tax area 6109625 is not known on 2027-01-01');
SELECT pg_temp.ok_q('E3 a premise in the city itself is not held up', 'SELECT ' || pg_temp.charged('d1', '2027-01-01') || $q$ = ARRAY['02409694', '5191508', 'TX']$q$);
SELECT pg_temp.ok_q('E4 the report lists every premise in an area as not known, and still judges the others',
  $q$SELECT (SELECT array_agg(service_location_id ORDER BY service_location_id) FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2027-01-01') WHERE problem = 'area_list_not_known')
              = ARRAY[pg_temp.id('d2'), pg_temp.id('d3'), pg_temp.id('d5'), pg_temp.id('d6'), pg_temp.id('d8')]
        AND (SELECT array_agg(service_location_id ORDER BY service_location_id) FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2027-01-01') WHERE problem <> 'area_list_not_known')
              = ARRAY[pg_temp.id('d1'), pg_temp.id('d7')]$q$);
RESET ROLE;
SAVEPOINT e5;
SELECT pg_temp.admits('E5 the next quarter''s load closes the word and adds its successor', $q$UPDATE public.place_facts SET effective_to = DATE '2027-01-01' WHERE fact_code = 'sales_tax_also_charged_known_before' AND place_id = pg_temp.pl('combined_tax_area', '6109625') AND effective_to IS NULL; INSERT INTO public.place_facts (place_id, fact_code, value, effective_from, source_note) VALUES (pg_temp.pl('combined_tax_area', '6109625'), 'sales_tax_also_charged_known_before', '"2027-04-01"', DATE '2027-01-01', 'battery-32')$q$);
SELECT pg_temp.ok_q('E5b and the area answers again', 'SELECT ' || pg_temp.charged('d3', '2027-01-01') || $q$ = ARRAY['48217', '5109536', '6109625', 'TX']$q$);
SELECT pg_temp.refuses_at('E5c to the end of that quarter', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d3'), DATE '2027-04-01', now())$q$, 'P0002', 'is not known on 2027-04-01');
ROLLBACK TO SAVEPOINT e5;
-- A list found wrong inside its quarter, the right one not known yet (round 3,
-- Codex). Every write here goes through the guards.
SAVEPOINT w;
SELECT pg_temp.admits('W1 the word is withdrawn from 15 November', $q$UPDATE public.place_facts SET effective_to = DATE '2026-11-15' WHERE fact_code = 'sales_tax_also_charged_known_before' AND place_id = pg_temp.pl('combined_tax_area', '6109625') AND effective_to IS NULL$q$);
SELECT pg_temp.ok_q('W2 the day before: the area still answers', 'SELECT ' || pg_temp.charged('d3', '2026-11-14') || $q$ = ARRAY['48217', '5109536', '6109625', 'TX']$q$);
SELECT pg_temp.refuses_at('W3 from that day: no answer', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d3'), DATE '2026-11-15', now())$q$, 'P0002', 'combined tax area 6109625 is not known on 2026-11-15');
SELECT pg_temp.ok_q('W4 and the report lists the premise', $q$SELECT count(*) = 1 AND bool_and(problem = 'area_list_not_known') FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d3')$q$);
SELECT pg_temp.ok_q('W5 as known before it was withdrawn: known to the quarter''s end, and not a day longer',
  $q$SELECT public.combined_area_list_known(a, DATE '2026-12-31', t) AND NOT public.combined_area_list_known(a, DATE '2027-01-01', t)
       FROM (SELECT pg_temp.pl('combined_tax_area', '6109625') AS a, now() - interval '1 millisecond' AS t) x$q$);
SELECT pg_temp.admits('W6 the right list is found, and known from December', $q$INSERT INTO public.place_facts (place_id, fact_code, value, effective_from, source_note) VALUES (pg_temp.pl('combined_tax_area', '6109625'), 'sales_tax_also_charged_known_before', '"2027-01-01"', DATE '2026-12-01', 'battery-32')$q$);
SELECT pg_temp.ok_q('W7 the area answers again from then, and the days between stay unknown', 'SELECT ' || pg_temp.charged('d3', '2026-12-01') || $q$ = ARRAY['48217', '5109536', '6109625', 'TX']
   AND NOT public.combined_area_list_known(pg_temp.pl('combined_tax_area', '6109625'), DATE '2026-11-30', now())$q$);
SELECT pg_temp.admits('W8 an area can be closed inside the quarter, its facts first',
  $q$UPDATE public.place_facts SET effective_to = DATE '2026-11-15' WHERE place_id = pg_temp.pl('combined_tax_area', '6188601') AND effective_to IS NULL;
     UPDATE public.places SET effective_to = DATE '2026-11-15' WHERE id = pg_temp.pl('combined_tax_area', '6188601')$q$);
ROLLBACK TO SAVEPOINT w;

-- ---------------------------------------------------------------------------
-- Q  two transit authorities over one city: San Antonio (0.5 and 0.375 percent)
-- ---------------------------------------------------------------------------
SET ROLE tally_app;
SAVEPOINT q;
SELECT pg_temp.admits('Q1 a premise in San Antonio''s combined area and one in the city, each in both authorities',
  concat_ws('; ', pg_temp.member_sql('d12', 'combined_tax_area', '6163637'), pg_temp.member_sql('d12', 'transit_authority', '3015995'), pg_temp.member_sql('d12', 'transit_authority', '3015664'),
    pg_temp.member_sql('d13', 'municipality', '02411774'), pg_temp.member_sql('d13', 'transit_authority', '3015995'), pg_temp.member_sql('d13', 'transit_authority', '3015664')));
SELECT pg_temp.admits('Q1b the utility levies each', concat_ws('; ', pg_temp.levy_sql('a5', 'combined_tax_area', '6163637', 1.125, true), pg_temp.levy_sql('a6', 'municipality', '02411774', 1.125, true),
    pg_temp.levy_sql('a7', 'transit_authority', '3015995', 0.5, true), pg_temp.levy_sql('a8', 'transit_authority', '3015664', 0.375, true)));
SELECT pg_temp.ok_q('Q2 in the area: the state, the area and both authorities', 'SELECT ' || pg_temp.charged('d12') || $q$ = ARRAY['3015664', '3015995', '6163637', 'TX']$q$);
SELECT pg_temp.ok_q('Q3 in the city: the state, the city and both authorities', 'SELECT ' || pg_temp.charged('d13') || $q$ = ARRAY['02411774', '3015664', '3015995', 'TX']$q$);
SELECT pg_temp.ok_q('Q4 exactly the limit each, so neither is reported', $q$SELECT NOT EXISTS (SELECT 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id IN (pg_temp.id('d12'), pg_temp.id('d13')))$q$);
SELECT pg_temp.admits('Q5a one authority''s record is withdrawn at both', $q$UPDATE public.premise_place_memberships SET void_reason = 'battery-32' WHERE place_id = pg_temp.pl('transit_authority', '3015664')$q$);
SELECT pg_temp.refuses_at('Q5 in the area that is refused', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d12'), DATE '2026-11-15', now())$q$, 'P0002', 'not recorded within transit_authority:3015664');
SELECT pg_temp.ok_q('Q6 in the city nothing says so: the tax is left off and no report lists it (known limit L11)', 'SELECT ' || pg_temp.charged('d13') || $q$ = ARRAY['02411774', '3015995', 'TX']
   AND NOT EXISTS (SELECT 1 FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15') WHERE service_location_id = pg_temp.id('d13'))$q$);
ROLLBACK TO SAVEPOINT q;
RESET ROLE;

-- ---------------------------------------------------------------------------
-- R  the published-rate report
-- ---------------------------------------------------------------------------
SELECT set_config('app.user_id', pg_temp.id('b2')::text, true);
SELECT pg_temp.admits('R0 T2 records the state and the area, and no levy for the silenced district',
  concat_ws('; ', pg_temp.levy_sql('9b', 'state', 'TX', 6.25, false, 'gas', 'a2'), pg_temp.levy_sql('9c', 'combined_tax_area', '6191606', 2, true, 'gas', 'a2')));
SELECT pg_temp.ok_q('R1 the silenced district is not reported as a tax nobody approved', $q$SELECT NOT EXISTS (SELECT 1 FROM public.tax_levy_reference_gaps(pg_temp.id('a2'), DATE '2026-11-15'))$q$);
SAVEPOINT r1b;
SELECT pg_temp.admits('R1b T2''s premise is known to be outside the Dallas transit authority', pg_temp.member_sql('d9', 'transit_authority', '3057994', 'tax', '2026-10-01', NULL, 'outside', 'a2'));
SELECT pg_temp.admits('R1c and is recorded in Hill County, which the area silences', pg_temp.member_sql('d9', 'county', '48217', 'tax', '2026-10-01', NULL, 'within', 'a2'));
SELECT pg_temp.ok_q('R1d neither is reported', $q$SELECT NOT EXISTS (SELECT 1 FROM public.tax_levy_reference_gaps(pg_temp.id('a2'), DATE '2026-11-15'))$q$);
ROLLBACK TO SAVEPOINT r1b;
SELECT set_config('app.user_id', pg_temp.id('b1')::text, true);
SAVEPOINT r2;
SELECT pg_temp.admits('R2a T1''s district levy ends', $q$UPDATE public.tax_levies SET effective_to = DATE '2026-11-01' WHERE id = pg_temp.id('93')$q$);
SELECT pg_temp.ok_q('R2b it is charged at other premises, so it is reported',
  $q$SELECT count(*) = 1 AND bool_and(levy_id IS NULL AND place_code = '5191508' AND reference_rate_percent = 0.5) FROM public.tax_levy_reference_gaps(pg_temp.id('a1'), DATE '2026-11-15')$q$);
ROLLBACK TO SAVEPOINT r2;
SAVEPOINT r3;
SELECT pg_temp.admits('R3a T1''s row for the area ends and its successor says 1.5', $q$UPDATE public.tax_levies SET effective_to = DATE '2026-11-01' WHERE id = pg_temp.id('94')$q$);
SELECT pg_temp.admits('R3b', replace(pg_temp.levy_sql('9d', 'combined_tax_area', '6191606', 1.5, true), 'DATE ''2026-10-01''', 'DATE ''2026-11-01'''));
SELECT pg_temp.ok_q('R3c an area''s rate is compared with the published one',
  $q$SELECT count(*) = 1 AND bool_and(place_code = '6191606' AND levy_rate_percent = 1.5 AND reference_rate_percent = 2) FROM public.tax_levy_reference_gaps(pg_temp.id('a1'), DATE '2026-11-15')$q$);
ROLLBACK TO SAVEPOINT r3;
RESET ROLE;
-- What silences a place, and what does not. T1 has no levy of the district from here on.
SAVEPOINT r4;
UPDATE public.tax_levies SET effective_to = DATE '2026-11-01' WHERE id = pg_temp.id('93');
UPDATE public.premise_place_memberships SET void_reason = 'battery-32' WHERE place_kind = 'special_purpose_district' AND place_id = pg_temp.pl('special_purpose_district', '5191508') AND relation = 'within'
   AND service_location_id IN (pg_temp.id('d1'), pg_temp.id('d4'), pg_temp.id('d7'));
SELECT pg_temp.ok_q('R4a every premise left in the district is in the area: not reported',
  $q$SELECT NOT EXISTS (SELECT 1 FROM public.tax_levy_reference_gaps(pg_temp.id('a1'), DATE '2026-11-15'))$q$);
SAVEPOINT r4b;
SELECT pg_temp.admits('R4b', pg_temp.member_sql('d7', 'special_purpose_district', '5191508'));
SELECT pg_temp.ok_q('R4c an area the premise is known to be outside silences nothing',
  $q$SELECT count(*) = 1 AND bool_and(place_code = '5191508') FROM public.tax_levy_reference_gaps(pg_temp.id('a1'), DATE '2026-11-15')$q$);
ROLLBACK TO SAVEPOINT r4b;
UPDATE public.premise_place_memberships SET void_reason = 'battery-32' WHERE service_location_id = pg_temp.id('d2') AND place_kind = 'combined_tax_area';
SELECT pg_temp.ok_q('R5 a voided area silences nothing',
  $q$SELECT count(*) = 1 AND bool_and(place_code = '5191508') FROM public.tax_levy_reference_gaps(pg_temp.id('a1'), DATE '2026-11-15')$q$);
ROLLBACK TO SAVEPOINT r4;
SAVEPOINT r6;
UPDATE public.tax_levies SET effective_to = DATE '2026-11-10' WHERE id = pg_temp.id('93');
UPDATE public.premise_place_memberships SET valid_to = DATE '2026-11-10' WHERE service_location_id = pg_temp.id('d2') AND place_kind = 'combined_tax_area';
UPDATE public.premise_place_memberships SET void_reason = 'battery-32' WHERE place_id = pg_temp.pl('special_purpose_district', '5191508') AND relation = 'within'
   AND service_location_id IN (pg_temp.id('d1'), pg_temp.id('d4'), pg_temp.id('d6'), pg_temp.id('d7'));
SELECT pg_temp.ok_q('R6 an area the premise has left silences nothing',
  $q$SELECT count(*) = 1 AND bool_and(place_code = '5191508') FROM public.tax_levy_reference_gaps(pg_temp.id('a1'), DATE '2026-11-15')$q$);
ROLLBACK TO SAVEPOINT r6;
SAVEPOINT r7;
UPDATE public.tax_levies SET effective_to = DATE '2026-11-01' WHERE id = pg_temp.id('96');
SELECT pg_temp.ok_q('R7 a place that still charges in the area is asked for: Hill County, with no levy',
  $q$SELECT count(*) = 1 AND bool_and(levy_id IS NULL AND place_code = '48217') FROM public.tax_levy_reference_gaps(pg_temp.id('a1'), DATE '2026-11-15')$q$);
ROLLBACK TO SAVEPOINT r7;
SAVEPOINT r8;
SELECT pg_temp.admits('R8a a premise in no area is known to be outside the Dallas transit authority', pg_temp.member_sql('d1', 'transit_authority', '3057994', 'tax', '2026-10-01', NULL, 'outside'));
SELECT pg_temp.ok_q('R8b its tax is not asked for', $q$SELECT NOT EXISTS (SELECT 1 FROM public.tax_levy_reference_gaps(pg_temp.id('a1'), DATE '2026-11-15'))$q$);
ROLLBACK TO SAVEPOINT r8;
SELECT pg_temp.ok_q('S1 the application and the core run the lookup and the report; no function here is everyone''s',
  $q$SELECT count(*) = 4 AND bool_and(p.proacl IS NOT NULL AND NOT EXISTS (SELECT 1 FROM aclexplode(p.proacl) a WHERE a.grantee = 0)
            AND has_function_privilege('tally_app', p.oid, 'EXECUTE') AND has_function_privilege('tally_core', p.oid, 'EXECUTE') AND NOT p.prosecdef)
       FROM pg_proc p WHERE p.pronamespace = 'public'::regnamespace AND p.proname IN ('sales_tax_places_as_of', 'sales_tax_premise_gaps', 'combined_area_admits', 'combined_area_list_known')$q$);
-- The core itself, not only its grants (round 2, Codex).
SET ROLE tally_core;
SELECT set_config('app.user_id', pg_temp.id('b1')::text, true);
SELECT pg_temp.ok_q('S2 the core asks what charges at a premise', 'SELECT ' || pg_temp.charged('d3') || $q$ = ARRAY['48217', '5109536', '6109625', 'TX']$q$);
SELECT pg_temp.ok_q('S2b and about an area itself', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area', '6109625'), DATE '2026-11-15', now()) AND public.combined_area_admits(pg_temp.pl('combined_tax_area', '6109625'), 'county', '48217', DATE '2026-11-15', now())$q$);
SELECT pg_temp.ok_q('S2c and runs both reports',
  $q$SELECT (SELECT count(*) FROM public.sales_tax_premise_gaps(pg_temp.id('a1'), DATE '2026-11-15')) = 3 AND NOT EXISTS (SELECT 1 FROM public.tax_levy_reference_gaps(pg_temp.id('a1'), DATE '2026-11-15'))$q$);
SELECT pg_temp.refuses_at('S2d another utility''s premise is not found', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d9'), DATE '2026-11-15', now())$q$, 'P0002', 'not found');
RESET ROLE;
ROLLBACK;

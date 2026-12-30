-- Codex r3 SOURCE-ONLY handoff; NOT EXECUTED by reviewer.
-- Run as owner on a FRESH CLONE of tally with frozen r3 applied.
-- Clone preparation/revoking TEMP is the author's responsibility per brief.
-- This file creates/changes no role, includes no scripts, and ends in ROLLBACK.
-- O/F/C/Q/G/S/K below are a copy of frozen r3 battery, not independent tests.
-- Only error instrumentation is added there: every catch logs SQLSTATE/message.
-- X probes are independent additions. Date-sensitive baseline assumes post-2025.
\set ON_ERROR_STOP on
-- ============================================================================
-- BATTERY v5.4.2-31 — franchise fees, keyed to the city as a place
--   (tests first, 2026-12-29; interface: application/franchise-build-2026-12-29/
--    v5.4.2-31-design.md)
-- Run: psql -U tally -d <db-with-patch> -v ON_ERROR_STOP=1 -f battery-31.sql
-- One transaction, rolled back. Fixtures as the owner; what the application
-- meets is exercised as tally_app. refuses_at() requires the named SQLSTATE
-- AND a fragment of the named guard's message (or the constraint's name).
-- ok() treats NULL as a fail. The first FAIL stops the run.
--
--   O  the old table and its lookup by a typed city name are gone.
--   F  the fee rows: one per city and customer type (Kyle 2026-11-06, answer
--      2); charged or stated as none; percent, four decimals; one of two bases
--      (answer 1); excluded riders, exempt programs, the reference date, the
--      source and citation all stated; never edited; the utility's own.
--   C  a city is never closed from under a fee row.
--   Q  the row read as of a date and a recorded instant; NULL raises.
--   G  the report of what would stop a bill (Ryan 2026-12-29: no row stops it).
--   S  a bill's snapshot cites a fee row or a tax levy, in force in its period
--      and recorded by its instant.
--
-- Inside one transaction every stamp is now(); a row "recorded earlier" is
-- planted by moving its stamp with the guard disabled (owner, rolled back).
-- ============================================================================
BEGIN;

CREATE FUNCTION pg_temp.refuses_at(p_label text, p_sql text, p_state text, p_guard text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_con text;
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'caught SQLSTATE=% message=%', SQLSTATE, SQLERRM;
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
    RAISE NOTICE 'caught SQLSTATE=% message=%', SQLSTATE, SQLERRM;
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
    RAISE NOTICE 'caught SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  RAISE EXCEPTION 'FAIL %: refused with % (%)', p_label, SQLSTATE, SQLERRM;
END $$;

-- id(): this battery's uuids by a short hex tail.
CREATE FUNCTION pg_temp.id(p text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('00000000-0000-4000-8000-00000031' || lpad(p, 4, '0'))::uuid $$;
-- fee(): a full charged document, with keys replaced and keys dropped.
CREATE FUNCTION pg_temp.fee(p_over jsonb DEFAULT '{}', p_drop text[] DEFAULT '{}') RETURNS text LANGUAGE sql AS $$
  SELECT ((jsonb_build_object('charged', 'percent', 'rate_percent', 2, 'base', 'gas_sales', 'excluded_rate_items', '[]'::jsonb,
           'exempt_programs', '[]'::jsonb, 'reference_date', 'period_end', 'source_kind', 'ordinance', 'citation', 'Battery City Ord. 31-1') || p_over) - p_drop)::text
$$;
CREATE FUNCTION pg_temp.none(p_citation text DEFAULT 'Tex. Tax Code 182.026(a)') RETURNS text LANGUAGE sql AS $$
  SELECT jsonb_build_object('charged', 'none', 'source_kind', 'statute', 'citation', p_citation)::text
$$;
-- row_sql(): a fee row for T1 in Battery City A unless told otherwise.
CREATE FUNCTION pg_temp.row_sql(p_id text, p_type text, p_from date, p_to date, p_terms text, p_code text DEFAULT 'TX-B31-A', p_pkind text DEFAULT 'municipality',
                                p_tenant uuid DEFAULT pg_temp.id('a1'), p_service text DEFAULT 'gas', p_state text DEFAULT 'TX') RETURNS text LANGUAGE sql AS $$
  SELECT format($f$INSERT INTO public.franchise_fee_tariffs (id, tenant_id, state_code, service_type, system_kind, place_kind, place_code, customer_type,
                     effective_from, effective_to, tariff_reference, terms_kind, terms_version, terms_source)
                   VALUES (%L, %L, %L, %L, 'distribution', %L, %L, %L, %L, %L, 'Tariff 31', 'franchise_fee', 1, %L)$f$,
                CASE WHEN p_id IS NULL THEN public.uuid_generate_v4() ELSE pg_temp.id(p_id) END, p_tenant, p_state, p_service, p_pkind, p_code, p_type, p_from, p_to, p_terms)
$$;
-- asof(): the id read for a customer type in Battery City A.
CREATE FUNCTION pg_temp.asof(p_type text, p_on date, p_at timestamptz) RETURNS text LANGUAGE sql AS $$
  SELECT format($f$(SELECT r.id FROM public.franchise_fee_as_of(%L, 'TX', 'municipality', 'TX-B31-A', %L, 'gas', 'distribution', %L, %L) r)$f$,
                pg_temp.id('a1'), p_type, p_on, p_at)
$$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app;

-- ---------------------------------------------------------------------------
-- Fixtures
-- ---------------------------------------------------------------------------
INSERT INTO public.tenants (id, name, slug) VALUES (pg_temp.id('a1'), 'T1 Gasco', 'bat31-t1'), (pg_temp.id('a2'), 'T2 Gasco', 'bat31-t2');
INSERT INTO public.users (id, tenant_id, display_name, email, role, is_active) VALUES
  (pg_temp.id('b1'), pg_temp.id('a1'), 'Op1', 'op1@bat31.test', 'operator', true),
  (pg_temp.id('b2'), pg_temp.id('a2'), 'Op2', 'op2@bat31.test', 'operator', true),
  (pg_temp.id('b3'), pg_temp.id('a2'), 'Platform admin', 'admin@bat31.test', 'platform_admin', true);
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, effective_to, source_note)
SELECT v.id, 'municipality', 'TX', v.code, v.name, s.id, v.f, v.t, 'battery-31 fixture'
  FROM (SELECT id FROM public.places WHERE kind_code = 'state' AND place_code = 'TX' AND effective_to IS NULL) s,
       (VALUES (pg_temp.id('e1'), 'TX-B31-A', 'Battery City A', DATE '2000-01-01', NULL::date),
               (pg_temp.id('e2'), 'TX-B31-B', 'Battery City B', DATE '2000-01-01', NULL),
               (pg_temp.id('e3'), 'TX-B31-S', 'Succession City (first row)', DATE '2000-01-01', DATE '2026-07-01'),
               (pg_temp.id('e4'), 'TX-B31-S', 'Succession City', DATE '2026-07-01', NULL),
               (pg_temp.id('e5'), 'TX-B31-G', 'Gap City (first row)', DATE '2000-01-01', DATE '2026-06-01'),
               (pg_temp.id('e6'), 'TX-B31-G', 'Gap City', DATE '2026-07-01', NULL)) v(id, code, name, f, t);
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
VALUES (pg_temp.id('e7'), 'limited_purpose_area', 'TX', 'TX-B31-L', 'Battery City A limited-purpose area', pg_temp.id('e1'), DATE '2000-01-01', 'battery-31 fixture');
INSERT INTO public.places (id, kind_code, state_code, place_code, name, effective_from, source_note)
SELECT pg_temp.id('e9'), 'state', 'NM', 'NM', 'New Mexico (battery 31)', DATE '1900-01-01', 'battery-31 fixture'
 WHERE NOT EXISTS (SELECT 1 FROM public.places WHERE kind_code = 'state' AND place_code = 'NM');
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT pg_temp.id('ea'), 'municipality', 'NM', 'TX-B31-B', 'A New Mexico city with Battery City B''s code', id, DATE '2000-01-01', 'battery-31 fixture'
  FROM public.places WHERE kind_code = 'state' AND place_code = 'NM' AND effective_to IS NULL;
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT pg_temp.id('eb'), 'county', 'TX', '48992', 'Battery County 31', id, DATE '1900-01-01', 'battery-31 fixture'
  FROM public.places WHERE kind_code = 'state' AND place_code = 'TX' AND effective_to IS NULL;
DO $$ BEGIN IF (SELECT count(*) FROM public.places WHERE place_code LIKE 'TX-B31-%') <> 8 THEN RAISE EXCEPTION 'SETUP: the cities are not planted (is Texas seeded?)'; END IF; END $$;
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, effective_from, evidence_reference, evidence_date)
VALUES (pg_temp.id('a1'), 'gas', 'distribution', 'TX', 'investor_owned', true, DATE '2000-01-01', 'Battery certificate', DATE '2000-01-01'),
       (pg_temp.id('a1'), 'gas', 'master_meter', 'TX', 'investor_owned', true, DATE '2000-01-01', 'Recorded by mistake', DATE '2000-01-01'),
       (pg_temp.id('a1'), 'gas', 'piped_propane_distribution', 'TX', 'investor_owned', true, DATE '2000-01-01', 'Propane system sold in 2020', DATE '2000-01-01'),
       -- it also runs gas in New Mexico and water in Texas, so a row there is a real one
       (pg_temp.id('a1'), 'gas', 'distribution', 'NM', 'investor_owned', true, DATE '2000-01-01', 'Battery certificate', DATE '2000-01-01'),
       (pg_temp.id('a1'), 'water', 'distribution', 'TX', 'investor_owned', true, DATE '2000-01-01', 'Battery certificate', DATE '2000-01-01'),
       -- and master meters, in New Mexico only
       (pg_temp.id('a1'), 'gas', 'master_meter', 'NM', 'investor_owned', true, DATE '2000-01-01', 'Battery certificate', DATE '2000-01-01');
UPDATE public.utility_service_profiles SET void_reason = 'T1 runs no master meter' WHERE tenant_id = pg_temp.id('a1') AND system_kind = 'master_meter' AND state_code = 'TX';
UPDATE public.utility_service_profiles SET effective_to = DATE '2020-01-01' WHERE tenant_id = pg_temp.id('a1') AND system_kind = 'piped_propane_distribution';
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, effective_from, evidence_reference, evidence_date)
VALUES (pg_temp.id('a1'), 'gas', 'piped_propane_distribution', 'TX', 'investor_owned', true, DATE '2026-05-01', 'Propane system bought back', DATE '2026-01-01');
INSERT INTO public.rate_items (id, tenant_id, item_code) VALUES
  (pg_temp.id('f1'), pg_temp.id('a1'), 'WNA'), (pg_temp.id('f2'), pg_temp.id('a2'), 'T2-ONLY');

-- G's premises: c1 residential (A), c2 commercial (A), c3 small commercial
-- (A, twice), c4 residential outside any city, c5 residential recorded in A for
-- sales tax only, c6 industrial in A with a removed meter and (d9) an inactive
-- one, c7 residential in B. d7's meter is out for a test, d8's has failed, and
-- d8's state is typed ' tx'.
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type)
SELECT pg_temp.id('c' || n), pg_temp.id('a1'), 'B31-C' || n, t
  FROM (VALUES (1, 'residential'), (2, 'commercial'), (3, 'small_commercial'), (4, 'residential'), (5, 'residential'), (6, 'industrial'), (7, 'residential')) v(n, t);
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip)
SELECT pg_temp.id('d' || n), pg_temp.id('a1'), pg_temp.id('c' || least(n, 7) ), 'L' || n, n || ' Main', 'Battery City', 'TX', '78701' FROM generate_series(1, 7) n;
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip)
VALUES (pg_temp.id('d8'), pg_temp.id('a1'), pg_temp.id('c3'), 'L8', '8 Main', 'Battery City', ' tx', '78701'),
       (pg_temp.id('d9'), pg_temp.id('a1'), pg_temp.id('c6'), 'L9', '9 Main', 'Battery City', 'TX', '78701');
INSERT INTO public.meters (id, tenant_id, meter_number, location_id, service_type, start_date, status)
SELECT pg_temp.id('9' || n), pg_temp.id('a1'), 'B31-M' || n, pg_temp.id('d' || n), 'gas', DATE '2020-01-01', CASE n WHEN 6 THEN 'removed' WHEN 7 THEN 'testing' WHEN 8 THEN 'failed' WHEN 9 THEN 'inactive' ELSE 'active' END
  FROM generate_series(1, 9) n;
INSERT INTO public.premise_place_memberships (tenant_id, service_location_id, place_id, axis, place_kind, valid_from, evidence_kind, evidence_reference, evidence_date)
SELECT pg_temp.id('a1'), pg_temp.id('d' || v.n), CASE v.place WHEN 'A' THEN pg_temp.id('e1') WHEN 'B' THEN pg_temp.id('e2')
         ELSE (SELECT p.id FROM public.places p WHERE p.kind_code = 'unincorporated_area' AND p.state_code = 'TX' AND p.effective_to IS NULL) END,
       v.axis, CASE v.place WHEN 'U' THEN 'unincorporated_area' ELSE 'municipality' END, DATE '2020-01-01', 'address_lookup', 'City boundary map 31', DATE '2020-01-01'
  FROM (VALUES (1, 'A', 'regulatory'), (2, 'A', 'regulatory'), (3, 'A', 'regulatory'), (8, 'A', 'regulatory'), (4, 'U', 'regulatory'), (5, 'A', 'tax'),
               (6, 'A', 'regulatory'), (9, 'A', 'regulatory'), (7, 'B', 'regulatory')) v(n, place, axis);
-- Records that place nobody in a city in March 2026: d5's county; d5 in A until
-- 2021; d5 in A, voided; d5 known to be outside B.
INSERT INTO public.premise_place_memberships (id, tenant_id, service_location_id, place_id, axis, relation, place_kind, valid_from, valid_to, evidence_kind, evidence_reference, evidence_date) VALUES
  (pg_temp.id('51'), pg_temp.id('a1'), pg_temp.id('d5'), pg_temp.id('eb'), 'regulatory', 'within', 'county', DATE '2020-01-01', NULL, 'address_lookup', 'Map 31', DATE '2020-01-01'),
  (pg_temp.id('52'), pg_temp.id('a1'), pg_temp.id('d5'), pg_temp.id('e1'), 'regulatory', 'within', 'municipality', DATE '2020-01-01', DATE '2021-01-01', 'address_lookup', 'Map 31', DATE '2020-01-01'),
  (pg_temp.id('53'), pg_temp.id('a1'), pg_temp.id('d5'), pg_temp.id('e1'), 'regulatory', 'within', 'municipality', DATE '2022-01-01', NULL, 'address_lookup', 'Map 31', DATE '2020-01-01'),
  (pg_temp.id('54'), pg_temp.id('a1'), pg_temp.id('d5'), pg_temp.id('e2'), 'regulatory', 'outside', 'municipality', DATE '2020-01-01', NULL, 'address_lookup', 'Map 31', DATE '2020-01-01');
UPDATE public.premise_place_memberships SET void_reason = 'keyed to the wrong premise' WHERE id = pg_temp.id('53');

-- S's bill: March 2026, issued on April 2 (a draft here).
INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_type, invoice_date, billing_period, period_start, period_end, due_date)
VALUES (pg_temp.id('70'), pg_temp.id('a1'), 'B31-INV-1', pg_temp.id('c1'), pg_temp.id('d1'), 'regular', DATE '2026-04-02', '2026-03', DATE '2026-03-01', DATE '2026-03-31', DATE '2026-04-23');
INSERT INTO public.invoice_line_items (tenant_id, invoice_id, service_type, charge_type, description, amount, rate, regulatory_class)
VALUES (pg_temp.id('a1'), pg_temp.id('70'), 'gas', 'base_charge', 'Customer charge', 12.50, 12.50, 'regulated');
INSERT INTO public.invoice_calculation_snapshots
  (id, tenant_id, invoice_id, valid_at, recorded_at, snapshot_schema_version, formula_version, rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items)
SELECT pg_temp.id('71'), i.tenant_id, i.id, i.period_end, now(), 'v1', 'bat31',
   '{"rate_schedule_id":null,"rate_schedule_version_id":null,"rate_schedule_code":null,"customer_type":null,"partial_period_policy":null,"items":[]}',
   '{"pga_factor":null,"btu_factor":null,"pressure_factor":null,"temperature_factor":null,"meter_multiplier":null,"factor_stack_intermediates":{}}',
   '{"applied":false}', '{"jurisdictions":[],"exemptions":[],"franchise_fees":[]}', '{"reads":[]}',
   jsonb_build_object('customer_id', i.customer_id, 'customer_class', null, 'location_id', i.location_id, 'premise_zones', '{}'::jsonb),
   jsonb_build_object('period_start', i.period_start, 'period_end', i.period_end, 'days_in_period', 31, 'proration_policy', null),
   (SELECT jsonb_agg(jsonb_build_object('invoice_line_item_id', l.id, 'charge_type', l.charge_type, 'amount', l.amount)) FROM public.invoice_line_items l WHERE l.invoice_id = i.id)
  FROM public.invoices i WHERE i.id = pg_temp.id('70');
CREATE FUNCTION pg_temp.cite_sql(p_table text, p_row uuid, p_tenant uuid DEFAULT pg_temp.id('a1')) RETURNS text LANGUAGE sql AS $$
  SELECT format('INSERT INTO public.invoice_snapshot_references (tenant_id, snapshot_id, source_table, source_row_id, role) VALUES (%L, %L, %L, %L, %L)',
                p_tenant, pg_temp.id('71'), p_table, p_row, 'battery') $$;
GRANT EXECUTE ON FUNCTION pg_temp.cite_sql(text, uuid, uuid) TO tally_app;
DO $$ BEGIN RAISE NOTICE 'SETUP: fixtures planted'; END $$;

-- ---------------------------------------------------------------------------
-- O  the old table is gone, the new one stands on the template
-- ---------------------------------------------------------------------------
SELECT pg_temp.ok_q('O1 franchise_fee_rules and its lookup by a typed city name are gone',
  $q$SELECT to_regclass('public.franchise_fee_rules') IS NULL AND to_regprocedure('public.franchise_fee_as_of(uuid, text, date, timestamp with time zone)') IS NULL$q$);
SELECT pg_temp.ok_q('O2 franchise_fee_tariffs is a tariff table on the rule template, keyed by the city''s kind and code and the customer type',
  $q$SELECT rule_role = 'tariff' AND terms_kind = 'franchise_fee' AND area_key = ARRAY['place_kind', 'place_code', 'customer_type']
            AND facet_columns = ARRAY['exempt_program_codes'] FROM public.rule_tables WHERE table_name = to_regclass('public.franchise_fee_tariffs')$q$);
SELECT pg_temp.ok_q('O3 the application reads, adds and closes rows, and deletes none; the core reads',
  $q$SELECT has_table_privilege('tally_app', 'public.franchise_fee_tariffs', 'SELECT') AND has_table_privilege('tally_app', 'public.franchise_fee_tariffs', 'INSERT')
        AND has_table_privilege('tally_app', 'public.franchise_fee_tariffs', 'UPDATE') AND NOT has_table_privilege('tally_app', 'public.franchise_fee_tariffs', 'DELETE')
        AND NOT has_table_privilege('tally_app', 'public.franchise_fee_tariffs', 'TRUNCATE')
        AND has_table_privilege('tally_core', 'public.franchise_fee_tariffs', 'SELECT') AND NOT has_table_privilege('tally_core', 'public.franchise_fee_tariffs', 'INSERT')$q$);
SELECT pg_temp.ok_q('O3b the core runs the lookup and the report only; no function here is everyone''s',
  $q$SELECT count(*) = 4 AND bool_and(NOT EXISTS (SELECT 1 FROM aclexplode(p.proacl) a WHERE a.grantee = 0) AND p.proacl IS NOT NULL)
            AND bool_and(has_function_privilege('tally_app', p.oid, 'EXECUTE'))
            AND bool_and(has_function_privilege('tally_core', p.oid, 'EXECUTE') = (p.proname IN ('franchise_fee_as_of', 'franchise_fee_setup_gaps')))
       FROM pg_proc p WHERE p.pronamespace = 'public'::regnamespace
        AND p.proname IN ('franchise_fee_as_of', 'franchise_fee_setup_gaps', 'franchise_fee_insert_check', 'check_place_franchise_coverage')$q$);
SELECT pg_temp.ok_q('O3c no function comment sends a caller to the old table',
  $q$SELECT NOT EXISTS (SELECT 1 FROM pg_proc p WHERE p.pronamespace = 'public'::regnamespace AND obj_description(p.oid, 'pg_proc') ~ 'franchise_fee_rules quer')$q$);
SELECT pg_temp.ok_q('O4 row-level security is on and forced',
  $q$SELECT relrowsecurity AND relforcerowsecurity FROM pg_class WHERE oid = 'public.franchise_fee_tariffs'::regclass$q$);

-- ---------------------------------------------------------------------------
-- F  the fee rows
-- ---------------------------------------------------------------------------
SET ROLE tally_app;
SELECT set_config('app.user_id', pg_temp.id('b1')::text, true);

SELECT pg_temp.admits('F1 residential in A: 2 percent of gas sales, weather normalization left out',
  pg_temp.row_sql('01', 'residential', DATE '2026-01-01', NULL, pg_temp.fee('{"excluded_rate_items": ["WNA"], "exempt_programs": ["medical_certificate", "agency_pledge"]}')));
SELECT pg_temp.ok_q('F1b the row names its operator, and its exempt programs are read from its document',
  $q$SELECT created_by = pg_temp.id('b1') AND created_at = now() AND exempt_program_codes = '{agency_pledge,medical_certificate}'
            AND (terms ->> 'rate_percent')::numeric = 2 FROM public.franchise_fee_tariffs WHERE id = pg_temp.id('01')$q$);
SELECT pg_temp.admits('F2 commercial in the same city, its own base and no exclusion (class-split rules)',
  pg_temp.row_sql('02', 'commercial', DATE '2026-01-01', NULL, pg_temp.fee('{"base": "all_billed_lines", "reference_date": "period_start"}')));
SELECT pg_temp.admits('F3 wholesale stated as not charged, with its source',
  pg_temp.row_sql('03', 'wholesale', DATE '2026-01-01', NULL, pg_temp.none('Battery City Ord. 31-1 sec. 4')));
SELECT pg_temp.ok_q('F3b a row that charges none names no exempt program',
  $q$SELECT exempt_program_codes = '{}' FROM public.franchise_fee_tariffs WHERE id = pg_temp.id('03')$q$);
SELECT pg_temp.admits('F4 ' || t || ' is a customer type a row may name',
  pg_temp.row_sql(NULL, t, DATE '2026-01-01', NULL, pg_temp.fee(), 'TX-B31-S'))
  FROM unnest(ARRAY['residential', 'commercial', 'small_commercial', 'large_commercial', 'industrial', 'government', 'wholesale']) t;
SELECT pg_temp.refuses_at('F5 a customer type that does not exist',
  pg_temp.row_sql(NULL, 'retail', DATE '2026-01-01', NULL, pg_temp.fee()), '23514', 'franchise_fee_tariffs_customer_type_check');
SELECT pg_temp.refuses_at('F6 a second row for one city and type over the same dates',
  pg_temp.row_sql(NULL, 'residential', DATE '2026-06-01', NULL, pg_temp.fee('{"rate_percent": 3}')), '23P01', 'franchise_fee_tariffs_rule_no_overlap');

SELECT pg_temp.refuses_at('F7 a limited-purpose area charges no franchise fee',
  pg_temp.row_sql(NULL, 'residential', DATE '2026-01-01', NULL, pg_temp.fee(), 'TX-B31-L', 'limited_purpose_area'), '23514', 'municipality');
SELECT pg_temp.refuses_at('F8 a misspelt city',
  pg_temp.row_sql(NULL, 'residential', DATE '2026-01-01', NULL, pg_temp.fee(), 'TX-B31-AA'), '23514', 'in force over the whole');
SELECT pg_temp.refuses_at('F9 a row dated before its city exists',
  pg_temp.row_sql(NULL, 'residential', DATE '1999-12-31', DATE '2001-01-01', pg_temp.fee(), 'TX-B31-B'), '23514', 'in force over the whole');
SELECT pg_temp.admits('F9b the first day the city exists',
  pg_temp.row_sql(NULL, 'residential', DATE '2000-01-01', DATE '2001-01-01', pg_temp.fee(), 'TX-B31-B'));
SELECT pg_temp.refuses_at('F10 a row across a gap between a city''s two rows',
  pg_temp.row_sql(NULL, 'residential', DATE '2026-01-01', NULL, pg_temp.fee(), 'TX-B31-G'), '23514', 'in force over the whole');
SELECT pg_temp.refuses_at('F11 the city''s code under another state (New Mexico, planted)',
  pg_temp.row_sql(NULL, 'residential', DATE '2026-01-01', NULL, pg_temp.fee(), p_state => 'NM'), '23514', 'in NM is in force over the whole');

SELECT pg_temp.refuses_at('F12 a rate of zero (charging nothing is stated as none)',
  pg_temp.row_sql(NULL, 'industrial', DATE '2026-01-01', NULL, pg_temp.fee('{"rate_percent": 0}')), '23514', '/rate_percent: must be greater than 0');
SELECT pg_temp.refuses_at('F13 a rate over 100 percent',
  pg_temp.row_sql(NULL, 'industrial', DATE '2026-01-01', NULL, pg_temp.fee('{"rate_percent": 100.0001}')), '23514', '/rate_percent: must be at most 100');
SELECT pg_temp.refuses_at('F14 a rate of five decimals',
  pg_temp.row_sql(NULL, 'industrial', DATE '2026-01-01', NULL, pg_temp.fee('{"rate_percent": 1.99999}')), '23514', 'at most four decimals');
SELECT pg_temp.admits('F14b a rate of four decimals, above 2 percent (a contract may pay more; nothing caps it)',
  pg_temp.row_sql('04', 'industrial', DATE '2026-01-01', DATE '2026-02-01', pg_temp.fee('{"rate_percent": 5.1234}')));
SELECT pg_temp.refuses_at('F15 the old base "total_bill"',
  pg_temp.row_sql(NULL, 'government', DATE '2026-01-01', NULL, pg_temp.fee('{"base": "total_bill"}')), '23514', '/base:');
SELECT pg_temp.refuses_at('F16 a charged row that does not state its ' || k,
  pg_temp.row_sql(NULL, 'government', DATE '2026-01-01', NULL, pg_temp.fee('{}', ARRAY[k])), '23514', '/' || k || ': required')
  FROM unnest(ARRAY['rate_percent', 'base', 'excluded_rate_items', 'exempt_programs', 'reference_date', 'source_kind', 'citation']) k;
SELECT pg_temp.refuses_at('F17 a row that does not say whether a fee is charged',
  pg_temp.row_sql(NULL, 'government', DATE '2026-01-01', NULL, pg_temp.fee('{}', ARRAY['charged'])), '23514', '/charged: required');
SELECT pg_temp.refuses_at('F18 a row that charges none and states a rate',
  pg_temp.row_sql(NULL, 'government', DATE '2026-01-01', NULL, (pg_temp.none()::jsonb || '{"rate_percent": 2}')::text), '23514', '/rate_percent: unknown key');
SELECT pg_temp.refuses_at('F19 a row that charges none with no source',
  pg_temp.row_sql(NULL, 'government', DATE '2026-01-01', NULL, (pg_temp.none()::jsonb - 'citation')::text), '23514', '/citation: required');
SELECT pg_temp.refuses_at('F20 a citation that is only a tab',
  pg_temp.row_sql(NULL, 'government', DATE '2026-01-01', NULL, pg_temp.fee('{"citation": "\t"}')), '23514', '/citation:');
SELECT pg_temp.refuses_at('F21 a reference date outside the two',
  pg_temp.row_sql(NULL, 'government', DATE '2026-01-01', NULL, pg_temp.fee('{"reference_date": "bill_date"}')), '23514', '/reference_date:');
SELECT pg_temp.refuses_at('F22 a source kind outside the four',
  pg_temp.row_sql(NULL, 'government', DATE '2026-01-01', NULL, pg_temp.fee('{"source_kind": "custom"}')), '23514', '/source_kind:');
SELECT pg_temp.admits('F22b an agreement is a source (Kyle''s note, 2026-11-06), with its remittance frequency',
  pg_temp.row_sql('05', 'government', DATE '2026-01-01', DATE '2026-02-01', pg_temp.fee('{"source_kind": "agreement", "remittance_frequency": "quarterly"}')));
SELECT pg_temp.refuses_at('F23 an excluded rate item the utility does not have',
  pg_temp.row_sql(NULL, 'large_commercial', DATE '2026-01-01', NULL, pg_temp.fee('{"excluded_rate_items": ["WNA", "WNAA"]}')), '23503', 'WNAA');
SELECT pg_temp.refuses_at('F25 an excluded rate item named twice',
  pg_temp.row_sql(NULL, 'large_commercial', DATE '2026-01-01', NULL, pg_temp.fee('{"excluded_rate_items": ["WNA", "WNA"]}')), '23514', '/excluded_rate_items:');
SELECT pg_temp.refuses_at('F26 an exempt program that does not exist',
  pg_temp.row_sql(NULL, 'large_commercial', DATE '2026-01-01', NULL, pg_temp.fee('{"exempt_programs": ["liheap_old"]}')), '23503', 'liheap_old');
SELECT pg_temp.refuses_at('F26b an exempt program named twice',
  pg_temp.row_sql(NULL, 'large_commercial', DATE '2026-01-01', NULL, pg_temp.fee('{"exempt_programs": ["agency_pledge", "agency_pledge"]}')), '23514', '/exempt_programs:');
SELECT pg_temp.refuses_at('F27 "gas sales" on a water row',
  pg_temp.row_sql(NULL, 'residential', DATE '2026-01-01', NULL, pg_temp.fee(), p_service => 'water'), '23514', 'gas_sales');
SELECT pg_temp.admits('F27b "all billed lines" on a water row',
  pg_temp.row_sql(NULL, 'small_commercial', DATE '2026-01-01', NULL, pg_temp.fee('{"base": "all_billed_lines"}'), p_service => 'water'));
SELECT pg_temp.admits('F27c a row for the New Mexico city that shares Battery City B''s code',
  pg_temp.row_sql(NULL, 'residential', DATE '2026-01-01', NULL, pg_temp.fee(), 'TX-B31-B', p_state => 'NM'));

SELECT pg_temp.refuses_at('F28 a row is never edited',
  $q$UPDATE public.franchise_fee_tariffs SET tariff_reference = 'x' WHERE id = pg_temp.id('01')$q$, '23001', 'rows are never edited');
SELECT pg_temp.refuses_at('F29 a row is never deleted by the application',
  $q$DELETE FROM public.franchise_fee_tariffs WHERE id = pg_temp.id('01')$q$, '42501', 'franchise_fee_tariffs');
SELECT set_config('app.user_id', pg_temp.id('b2')::text, true);
SELECT pg_temp.refuses_at('F30 another utility writes no row for T1',
  pg_temp.row_sql(NULL, 'large_commercial', DATE '2026-01-01', NULL, pg_temp.fee()), '42501', 'its own');
SELECT pg_temp.ok_q('F30b and sees none of T1''s', $q$SELECT count(*) = 0 FROM public.franchise_fee_tariffs$q$);
SELECT pg_temp.admits('F31 two utilities each hold a row for one city and type',
  pg_temp.row_sql('06', 'residential', DATE '2026-01-01', NULL, pg_temp.fee('{"excluded_rate_items": ["T2-ONLY"]}'), p_tenant => pg_temp.id('a2')));
RESET ROLE;
-- As the owner, who sees every tenant's rate items: the check itself reads the row's own utility.
SELECT pg_temp.refuses_at('F24 an excluded rate item that is another utility''s',
  pg_temp.row_sql(NULL, 'large_commercial', DATE '2026-01-01', NULL, pg_temp.fee('{"excluded_rate_items": ["T2-ONLY"]}')), '23503', 'T2-ONLY');
SELECT pg_temp.refuses_at('F29b nor by the owner', $q$DELETE FROM public.franchise_fee_tariffs WHERE id = pg_temp.id('01')$q$, '23001', 'never deleted');

-- A rate change on 2026-07-01.
SET ROLE tally_app;
SELECT set_config('app.user_id', pg_temp.id('b1')::text, true);
SELECT pg_temp.admits('F32 residential closed at 2026-07-01', $q$UPDATE public.franchise_fee_tariffs SET effective_to = DATE '2026-07-01' WHERE id = pg_temp.id('01')$q$);
SELECT pg_temp.admits('F33 and its successor at 3 percent',
  pg_temp.row_sql('07', 'residential', DATE '2026-07-01', NULL, pg_temp.fee('{"rate_percent": 3, "citation": "Battery City Ord. 31-2"}')));
SELECT pg_temp.ok_q('F32b the close is stamped with its time and operator',
  $q$SELECT closed_at = now() AND closed_by = pg_temp.id('b1') FROM public.franchise_fee_tariffs WHERE id = pg_temp.id('01')$q$);
RESET ROLE;

-- ---------------------------------------------------------------------------
-- C  a city is never closed from under a fee row
-- ---------------------------------------------------------------------------
SELECT pg_temp.ok_q('C0 the check fires always, at commit, beside the tax levies'' own',
  $q$SELECT count(*) = 2 AND bool_and(tgenabled = 'A' AND tgdeferrable AND tginitdeferred) FROM pg_trigger
      WHERE tgrelid = 'public.places'::regclass AND tgname IN ('z_check_place_levy_coverage', 'z_check_place_franchise_coverage')$q$);
SELECT pg_temp.refuses_at('C1 a city closed with no successor while fee rows run on',
  $q$DO $x$ BEGIN
       UPDATE public.places SET effective_to = DATE '2026-12-01' WHERE id = pg_temp.id('e4');
       SET CONSTRAINTS public.z_check_place_franchise_coverage IMMEDIATE;
     END $x$$q$, '23001', 'a franchise fee row');
SELECT pg_temp.admits('C2 closed and succeeded in one transaction',
  $q$DO $x$ BEGIN
       UPDATE public.places SET effective_to = DATE '2027-01-01' WHERE id = pg_temp.id('e4');
       INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
       SELECT pg_temp.id('e8'), 'municipality', 'TX', 'TX-B31-S', 'Succession City (renamed)', id, DATE '2027-01-01', 'battery-31 fixture'
         FROM public.places WHERE kind_code = 'state' AND place_code = 'TX' AND effective_to IS NULL;
       SET CONSTRAINTS public.z_check_place_franchise_coverage IMMEDIATE;
       SET CONSTRAINTS public.z_check_place_franchise_coverage DEFERRED;
     END $x$$q$);
SELECT pg_temp.admits('C3 a city no open fee row names closes freely (Gap City)',
  $q$DO $x$ BEGIN
       UPDATE public.places SET effective_to = DATE '2027-01-01' WHERE id = pg_temp.id('e6');
       SET CONSTRAINTS public.z_check_place_franchise_coverage IMMEDIATE;
       SET CONSTRAINTS public.z_check_place_franchise_coverage DEFERRED;
     END $x$$q$);
SELECT pg_temp.refuses_at('C4 the check run by a role that cannot see every utility''s rows',
  $q$DO $x$ BEGIN
       UPDATE public.places SET effective_to = DATE '2028-01-01' WHERE id = pg_temp.id('e8');
       PERFORM set_config('role', 'tally_app', true);
       SET CONSTRAINTS public.z_check_place_franchise_coverage IMMEDIATE;
     END $x$$q$, '42501', 'sees them all');

-- ---------------------------------------------------------------------------
-- Q  the row as of a date and a recorded instant
-- ---------------------------------------------------------------------------
-- Plant: 01 recorded two days ago (its close and its successor 07 are now).
ALTER TABLE public.franchise_fee_tariffs DISABLE TRIGGER rule_row_history;
UPDATE public.franchise_fee_tariffs SET created_at = now() - interval '2 days' WHERE id = pg_temp.id('01');
ALTER TABLE public.franchise_fee_tariffs ENABLE ALWAYS TRIGGER rule_row_history;
SET ROLE tally_app;
SELECT pg_temp.ok_q('Q1 on June 30: the first rate', 'SELECT ' || pg_temp.asof('residential', DATE '2026-06-30', now()) || $q$ = pg_temp.id('01')$q$);
SELECT pg_temp.ok_q('Q2 on July 1: its successor', 'SELECT ' || pg_temp.asof('residential', DATE '2026-07-01', now()) || $q$ = pg_temp.id('07')$q$);
SELECT pg_temp.ok_q('Q3 on July 1 as known a day ago: the first rate, then still open',
  'SELECT ' || pg_temp.asof('residential', DATE '2026-07-01', now() - interval '1 day') || $q$ = pg_temp.id('01')$q$);
SELECT pg_temp.ok_q('Q4 as known three days ago: nothing', 'SELECT ' || pg_temp.asof('residential', DATE '2026-06-30', now() - interval '3 days') || ' IS NULL');
SELECT pg_temp.ok_q('Q5 a type with no row: nothing, never another type''s row', 'SELECT ' || pg_temp.asof('small_commercial', DATE '2026-06-30', now()) || ' IS NULL');
SELECT pg_temp.ok_q('Q6 a type stated as not charged: its row, so "none" and "missing" differ',
  'SELECT ' || pg_temp.asof('wholesale', DATE '2026-06-30', now()) || $q$ = pg_temp.id('03')$q$);
SELECT pg_temp.ok_q('Q7 the day before the first row: nothing', 'SELECT ' || pg_temp.asof('residential', DATE '2025-12-31', now()) || ' IS NULL');
RESET ROLE;
SELECT pg_temp.ok_q('Q1b the owner, who sees every utility''s rows, reads T1''s alone', 'SELECT ' || pg_temp.asof('residential', DATE '2026-03-01', now()) || $q$ = pg_temp.id('01')$q$);
SELECT pg_temp.ok_q('Q7b another ' || label || ': nothing',
  'SELECT NOT EXISTS (SELECT 1 FROM public.franchise_fee_as_of(' || (SELECT string_agg(quote_literal(CASE WHEN i = n THEN other ELSE a END), ', ' ORDER BY i)
     FROM unnest(ARRAY[pg_temp.id('a1')::text, 'TX', 'municipality', 'TX-B31-A', 'residential', 'gas', 'distribution', '2026-06-30', now()::text]) WITH ORDINALITY u(a, i)) || '))')
  FROM (VALUES (2, 'state', 'NM'), (3, 'kind of place', 'limited_purpose_area'), (4, 'city', 'TX-B31-G'), (6, 'service', 'sewer'), (7, 'system kind', 'master_meter')) k(n, label, other);
-- Each argument in turn NULL.
SELECT pg_temp.refuses_at('Q8 argument ' || n || ' missing',
  'SELECT * FROM public.franchise_fee_as_of(' || (SELECT string_agg(CASE WHEN i = n THEN 'NULL' ELSE quote_literal(a) END, ', ' ORDER BY i)
     FROM unnest(ARRAY[pg_temp.id('a1')::text, 'TX', 'municipality', 'TX-B31-A', 'residential', 'gas', 'distribution', '2026-06-30', now()::text]) WITH ORDINALITY u(a, i)) || ')',
  '22004', 'every argument is required') FROM generate_series(1, 9) n;
SELECT pg_temp.ok_q('Q9 no argument has a default',
  $q$SELECT pronargdefaults = 0 FROM pg_proc WHERE oid = 'public.franchise_fee_as_of(uuid, text, text, text, text, text, text, date, timestamp with time zone)'::regprocedure$q$);
-- Two overlapping writers can leave two rows known at one instant: 01's close
-- (now) is after 07's stamp, moved here to a day ago.
ALTER TABLE public.franchise_fee_tariffs DISABLE TRIGGER rule_row_history;
UPDATE public.franchise_fee_tariffs SET created_at = now() - interval '1 day' WHERE id = pg_temp.id('07');
ALTER TABLE public.franchise_fee_tariffs ENABLE ALWAYS TRIGGER rule_row_history;
SELECT pg_temp.refuses_at('Q10 two rows known at one instant refuse, never one picked',
  'SELECT ' || pg_temp.asof('residential', DATE '2026-08-01', now() - interval '1 hour'), '21000', 'franchise_fee_as_of: 2 rows');

-- ---------------------------------------------------------------------------
-- G  what would stop a bill
-- ---------------------------------------------------------------------------
SET ROLE tally_app;
SELECT pg_temp.ok_q('G1 in March 2026: small commercial in A (two premises), residential in B, and the premise with no city status on the regulatory axis — nothing else',
  $q$SELECT array_agg(concat_ws('/', g.gap, g.service_type, g.state_code, coalesce(g.place_code, '-'), coalesce(g.customer_type, '-'), g.premises) ORDER BY g.gap, g.place_code)
          = ARRAY['no_city_status/gas/TX/-/-/1', 'no_fee_row/gas/TX/TX-B31-A/small_commercial/2', 'no_fee_row/gas/TX/TX-B31-B/residential/1']
       FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'), DATE '2026-03-01') g$q$);
RESET ROLE;
SELECT pg_temp.admits('G1e rows for small commercial in A under two systems T1 does not run in Texas in March (one voided there and live in New Mexico, one ended in 2020 and back from May)',
  replace(pg_temp.row_sql(NULL, 'small_commercial', DATE '2026-01-01', NULL, pg_temp.fee()), '''distribution''', '''master_meter''') || ';'
  || replace(pg_temp.row_sql(NULL, 'small_commercial', DATE '2026-01-01', NULL, pg_temp.fee()), '''distribution''', '''piped_propane_distribution'''));
SELECT pg_temp.ok_q('G1f do not answer for the system it runs',
  $q$SELECT EXISTS (SELECT 1 FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'), DATE '2026-03-01') g WHERE g.place_code = 'TX-B31-A' AND g.customer_type = 'small_commercial' AND g.premises = 2)$q$);
SELECT pg_temp.ok_q('G1g from the day the second system is back its row answers for the service (limit L3)',
  $q$SELECT EXISTS (SELECT 1 FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'), DATE '2026-04-30') g WHERE g.place_code = 'TX-B31-A' AND g.customer_type = 'small_commercial')
        AND NOT EXISTS (SELECT 1 FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'), DATE '2026-05-01') g WHERE g.place_code = 'TX-B31-A' AND g.customer_type = 'small_commercial')$q$);
INSERT INTO public.meters (id, tenant_id, meter_number, location_id, service_type, start_date, status)
VALUES (pg_temp.id('9a'), pg_temp.id('a1'), 'B31-ME', pg_temp.id('d7'), 'electric', DATE '2020-01-01', 'active');
SELECT pg_temp.admits('G1h a row for electric service in B, which T1 has no profile for (it has gas and water)',
  pg_temp.row_sql(NULL, 'residential', DATE '2026-01-01', NULL, pg_temp.fee('{"base": "all_billed_lines"}'), 'TX-B31-B', p_service => 'electric'));
SELECT pg_temp.ok_q('G1i does not answer: a profile of another service is not one',
  $q$SELECT EXISTS (SELECT 1 FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'), DATE '2026-03-01') g WHERE g.gap = 'no_fee_row' AND g.service_type = 'electric' AND g.place_code = 'TX-B31-B' AND g.premises = 1)$q$);
SELECT pg_temp.admits('G1b another utility''s row for small commercial in A',
  pg_temp.row_sql(NULL, 'small_commercial', DATE '2026-01-01', NULL, pg_temp.fee(), p_tenant => pg_temp.id('a2')));
SELECT pg_temp.ok_q('G1c read by the owner, that row does not answer for T1',
  $q$SELECT EXISTS (SELECT 1 FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'), DATE '2026-03-01') g WHERE g.place_code = 'TX-B31-A' AND g.customer_type = 'small_commercial' AND g.premises = 2)$q$);
SELECT pg_temp.ok_q('G1d read by the owner, T2 (no premise) has no gap', $q$SELECT count(*) = 0 FROM public.franchise_fee_setup_gaps(pg_temp.id('a2'), DATE '2026-03-01')$q$);
SET ROLE tally_app;
SELECT pg_temp.ok_q('G2 before any row was in force (2025), the charged and spared types in A are missing too',
  $q$SELECT count(*) = 3 FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'), DATE '2025-06-01') g WHERE g.gap = 'no_fee_row' AND g.place_code = 'TX-B31-A'$q$);
SELECT pg_temp.refuses_at('G3 no date', $q$SELECT * FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'), NULL)$q$, '22004', 'required');
SELECT pg_temp.admits('G4 small commercial in A recorded as not charged',
  pg_temp.row_sql('08', 'small_commercial', DATE '2026-01-01', NULL, pg_temp.none('Battery City Ord. 31-1 sec. 5')));
SELECT pg_temp.ok_q('G4b and no longer reported: a stated "none" is an answer',
  $q$SELECT NOT EXISTS (SELECT 1 FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'), DATE '2026-03-01') g WHERE g.place_code = 'TX-B31-A')$q$);
SELECT set_config('app.user_id', pg_temp.id('b2')::text, true);
SELECT pg_temp.ok_q('G5 another utility reads none of T1''s gaps', $q$SELECT count(*) = 0 FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'), DATE '2026-03-01')$q$);
SELECT set_config('app.user_id', pg_temp.id('b3')::text, true);
SELECT pg_temp.admits('F34 a platform administrator writes a row for T1, naming T1''s rate item',
  pg_temp.row_sql(NULL, 'government', DATE '2026-02-01', DATE '2026-03-01', pg_temp.fee('{"excluded_rate_items": ["WNA"]}')));
SELECT pg_temp.refuses_at('F34b but not another utility''s rate item',
  pg_temp.row_sql(NULL, 'government', DATE '2026-03-01', DATE '2026-04-01', pg_temp.fee('{"excluded_rate_items": ["T2-ONLY"]}')), '23503', 'T2-ONLY');
RESET ROLE;

-- ---------------------------------------------------------------------------
-- S  a bill's snapshot cites the row it used
-- ---------------------------------------------------------------------------
INSERT INTO public.tax_levies (id, tenant_id, state_code, service_type, system_kind, place_kind, place_code, tax_kind, effective_from, tariff_reference, terms_kind, terms_version, terms_source)
VALUES (pg_temp.id('61'), pg_temp.id('a1'), 'TX', 'gas', 'distribution', 'municipality', 'TX-B31-A', 'sales_tax', DATE '2026-01-01', 'Tariff 31', 'tax_levy', 1,
        '{"rate_percent": 1, "stacking_position": 2, "computed_on": [], "source_kind": "ordinance", "citation": "Battery City Ord. 9", "reaches_residential": true}');
SET ROLE tally_app;
SELECT set_config('app.user_id', pg_temp.id('b1')::text, true);
SELECT pg_temp.admits('S1 March''s bill cites the fee row in force then, though it has since been closed for July', pg_temp.cite_sql('franchise_fee_tariffs', pg_temp.id('01')));
SELECT pg_temp.admits('S2 and the city''s tax levy', pg_temp.cite_sql('tax_levies', pg_temp.id('61')));
SELECT pg_temp.refuses_at('S3 July''s row, not in force on any day of the bill', pg_temp.cite_sql('franchise_fee_tariffs', pg_temp.id('07')), '23514', 'not in force');
SELECT pg_temp.refuses_at('S4 a row that ended before the period began (February 1)', pg_temp.cite_sql('franchise_fee_tariffs', pg_temp.id('04')), '23514', 'not in force');
SELECT pg_temp.refuses_at('S5 a row that does not exist', pg_temp.cite_sql('franchise_fee_tariffs', pg_temp.id('ff')), '23514', 'snapshot reference rejected');
SELECT pg_temp.refuses_at('S6 the old table''s name', pg_temp.cite_sql('franchise_fee_rules', pg_temp.id('01')), '23514', 'franchise_fee_rules');
SELECT pg_temp.refuses_at('S7 a rule table no bill cites yet', pg_temp.cite_sql('late_fee_tariffs', pg_temp.id('01')), '23514', 'late_fee_tariffs');
RESET ROLE;
SELECT pg_temp.refuses_at('S8 another utility''s fee row, even by the owner', pg_temp.cite_sql('franchise_fee_tariffs', pg_temp.id('06')), '23514', 'snapshot reference rejected');
-- Plant: 02 recorded an hour after the snapshot's instant.
ALTER TABLE public.franchise_fee_tariffs DISABLE TRIGGER rule_row_history;
UPDATE public.franchise_fee_tariffs SET created_at = now() + interval '1 hour' WHERE id = pg_temp.id('02');
ALTER TABLE public.franchise_fee_tariffs ENABLE ALWAYS TRIGGER rule_row_history;
SELECT pg_temp.refuses_at('S9 a row recorded after the bill''s instant', pg_temp.cite_sql('franchise_fee_tariffs', pg_temp.id('02')), '23514', 'recorded');

-- Plant: a row for Battery City B closed at February 1 by a close stamped an hour after the snapshot's instant.
INSERT INTO public.franchise_fee_tariffs (id, tenant_id, state_code, service_type, system_kind, place_kind, place_code, customer_type, effective_from, tariff_reference, terms_kind, terms_version, terms_source)
VALUES (pg_temp.id('0a'), pg_temp.id('a1'), 'TX', 'gas', 'distribution', 'municipality', 'TX-B31-B', 'commercial', DATE '2026-01-01', 'Tariff 31', 'franchise_fee', 1, pg_temp.fee());
UPDATE public.franchise_fee_tariffs SET effective_to = DATE '2026-02-01' WHERE id = pg_temp.id('0a');
ALTER TABLE public.franchise_fee_tariffs DISABLE TRIGGER rule_row_history;
UPDATE public.franchise_fee_tariffs SET closed_at = now() + interval '1 hour' WHERE id = pg_temp.id('0a');
ALTER TABLE public.franchise_fee_tariffs ENABLE ALWAYS TRIGGER rule_row_history;
SELECT pg_temp.admits('S10 a row the bill knew as open, closed back to February after its instant', pg_temp.cite_sql('franchise_fee_tariffs', pg_temp.id('0a')));
INSERT INTO public.tax_levies (id, tenant_id, state_code, service_type, system_kind, place_kind, place_code, tax_kind, effective_from, effective_to, tariff_reference, terms_kind, terms_version, terms_source)
SELECT pg_temp.id(v.n), pg_temp.id('a1'), 'TX', 'gas', 'distribution', 'municipality', 'TX-B31-B', 'sales_tax', v.f, v.t, 'Tariff 31', 'tax_levy', 1,
       '{"rate_percent": 1, "stacking_position": 2, "computed_on": [], "source_kind": "ordinance", "citation": "Battery City Ord. 9", "reaches_residential": true}'
  FROM (VALUES ('62', DATE '2026-02-01', DATE '2026-03-01'), ('63', DATE '2026-04-02', DATE '2026-04-03'), ('64', DATE '2026-04-03', DATE '2026-05-01')) v(n, f, t);
SELECT pg_temp.refuses_at('S11 a levy whose last day is the day before the period', pg_temp.cite_sql('tax_levies', pg_temp.id('62')), '23514', 'not in force');
SELECT pg_temp.admits('S12 a levy starting on the invoice date, after the period', pg_temp.cite_sql('tax_levies', pg_temp.id('63')));
SELECT pg_temp.refuses_at('S13 a levy starting the day after the invoice date', pg_temp.cite_sql('tax_levies', pg_temp.id('64')), '23514', 'not in force');
-- A close the bill's instant knew: 0b is closed back to February 1 now, the snapshot's own instant.
INSERT INTO public.franchise_fee_tariffs (id, tenant_id, state_code, service_type, system_kind, place_kind, place_code, customer_type, effective_from, tariff_reference, terms_kind, terms_version, terms_source)
VALUES (pg_temp.id('0b'), pg_temp.id('a1'), 'TX', 'gas', 'distribution', 'municipality', 'TX-B31-B', 'industrial', DATE '2026-01-01', 'Tariff 31', 'franchise_fee', 1, pg_temp.fee());
UPDATE public.franchise_fee_tariffs SET effective_to = DATE '2026-02-01' WHERE id = pg_temp.id('0b');
SELECT pg_temp.refuses_at('S14 a row whose close to February the bill''s instant knew', pg_temp.cite_sql('franchise_fee_tariffs', pg_temp.id('0b')), '23514', 'not in force');
-- The seven older tables, as before.
SELECT public.assert_reference_version('rate_items', pg_temp.id('f1'), (SELECT version FROM public.rate_items WHERE id = pg_temp.id('f1')));
INSERT INTO public.rate_item_versions (id, tenant_id, rate_item_id, item_name, service_type, calculation_type, regulatory_class, effective_date, change_type, is_taxable_default, is_a_tax, in_late_penalty_base, applies_to_customer_types)
VALUES (pg_temp.id('31'), pg_temp.id('a1'), pg_temp.id('f1'), 'Weather', 'gas', 'fixed_monthly', 'regulated', DATE '2026-01-01', 'initial', false, false, false, '{residential}');
SELECT pg_temp.admits('S15 a rate item version open at the instant, as before', pg_temp.cite_sql('rate_item_versions', pg_temp.id('31')));
SELECT pg_temp.refuses_at('S16 one that does not exist, as before', pg_temp.cite_sql('rate_item_versions', pg_temp.id('ff')), '23514', 'was not an open assertion');
-- A bill the caller cannot see is not a bill without dates.
CREATE POLICY b31_hide ON public.invoices AS RESTRICTIVE FOR SELECT TO tally_app USING (false);
SET ROLE tally_app;
SELECT set_config('app.user_id', pg_temp.id('b1')::text, true);
SELECT pg_temp.refuses_at('S17 the bill is hidden and its snapshot is not', pg_temp.cite_sql('franchise_fee_tariffs', pg_temp.id('07')), '23503', 'invoice 00000000-0000-4000-8000-000000310070 of snapshot');
SELECT pg_temp.refuses_at('S17b nor for a levy, nor for any older table: ' || t, pg_temp.cite_sql(t, pg_temp.id('31')), '23503', 'invoice 00000000-0000-4000-8000-000000310070 of snapshot')
  FROM unnest(ARRAY['tax_levies', 'rate_schedule_versions', 'wna_zone_versions', 'rate_item_versions', 'rate_schedule_items', 'customer_tax_exemptions', 'wna_monthly_adjustments', 'regulatory_surcharge_rules']) t;
RESET ROLE;
DROP POLICY b31_hide ON public.invoices;
-- A period that ends before it starts (nothing refuses one on invoices).
INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_type, invoice_date, billing_period, period_start, period_end, due_date)
VALUES (pg_temp.id('72'), pg_temp.id('a1'), 'B31-INV-2', pg_temp.id('c1'), pg_temp.id('d1'), 'regular', DATE '2026-02-15', '2026-03', DATE '2026-03-01', DATE '2026-02-20', DATE '2026-03-10');
CREATE FUNCTION pg_temp.snap(p_id text, p_inv text, p_valid date, p_rec timestamptz) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.invoice_calculation_snapshots
    (id, tenant_id, invoice_id, billing_run_id, valid_at, recorded_at, snapshot_schema_version, formula_version, rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items)
  SELECT pg_temp.id(p_id), i.tenant_id, i.id, i.billing_run_id, p_valid, p_rec, 'v1', 'bat31',
     s.rate_inputs, s.gas_factors, s.wna_inputs, s.tax_inputs, s.read_inputs, s.customer_inputs || jsonb_build_object('customer_id', i.customer_id, 'location_id', i.location_id),
     jsonb_build_object('period_start', i.period_start, 'period_end', i.period_end, 'days_in_period', i.period_end - i.period_start + 1, 'proration_policy', null),
     (SELECT coalesce(jsonb_agg(jsonb_build_object('invoice_line_item_id', l.id, 'charge_type', l.charge_type, 'amount', l.amount)), '[]'::jsonb) FROM public.invoice_line_items l WHERE l.invoice_id = i.id)
    FROM public.invoices i, public.invoice_calculation_snapshots s WHERE i.id = pg_temp.id(p_inv) AND s.id = pg_temp.id('71') $$;
SELECT pg_temp.snap('73', '72', DATE '2026-02-20', now());
SELECT pg_temp.refuses_at('S18 a bill whose period ends before it starts: refused by name',
  replace(pg_temp.cite_sql('franchise_fee_tariffs', pg_temp.id('01')), pg_temp.id('71')::text, pg_temp.id('73')::text), '23514', 'ends (2026-02-20) before it starts');
SELECT pg_temp.refuses_at('S18b and for a levy',
  replace(pg_temp.cite_sql('tax_levies', pg_temp.id('61')), pg_temp.id('71')::text, pg_temp.id('73')::text), '23514', 'ends (2026-02-20) before it starts');

-- ---------------------------------------------------------------------------
-- K  a correction priced at a date its operator elected (AC-31)
-- ---------------------------------------------------------------------------
-- Two June 2025 bills, issued and voided. One is corrected at the rates of
-- 2025-05-15, the other at those of 2025-09-15. A correction is dated the day
-- it is written (today), not the original's date. Battery City B's rows: May,
-- June, July, August and September's, each its month only.
INSERT INTO public.billing_runs (id, tenant_id, run_number, billing_period, period_start, period_end, run_type, status, started_at) VALUES
  (pg_temp.id('80'), pg_temp.id('a1'), 'B31-RUN-2025-06', '2025-06', DATE '2025-06-01', DATE '2025-06-30', 'regular', 'in_progress', '2025-07-01 09:00-05'),
  (pg_temp.id('81'), pg_temp.id('a1'), 'B31-RUN-COR', '2025-06', DATE '2025-06-01', DATE '2025-06-30', 'correction', 'in_progress', now());
CREATE FUNCTION pg_temp.june(p_id text, p_num text, p_run text, p_type text, p_replaces text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO public.invoices (id, tenant_id, invoice_number, billing_run_id, customer_id, location_id, invoice_type, replaces_invoice_id, invoice_date, billing_period, period_start, period_end, due_date)
  VALUES (pg_temp.id(p_id), pg_temp.id('a1'), p_num, pg_temp.id(p_run), pg_temp.id('c7'), pg_temp.id('d7'), p_type, CASE WHEN p_replaces IS NOT NULL THEN pg_temp.id(p_replaces) END,
          CASE p_type WHEN 'correction' THEN CURRENT_DATE ELSE DATE '2025-07-01' END, '2025-06', DATE '2025-06-01', DATE '2025-06-30',
          CASE p_type WHEN 'correction' THEN CURRENT_DATE ELSE DATE '2025-07-01' END + 21);
  INSERT INTO public.invoice_line_items (tenant_id, invoice_id, service_type, charge_type, description, amount, rate, regulatory_class)
  VALUES (pg_temp.id('a1'), pg_temp.id(p_id), 'gas', 'base_charge', 'Customer charge', 12.50, 12.50, 'regulated');
END $$;
SELECT set_config('app.user_id', pg_temp.id('b1')::text, true);
DO $$ DECLARE o text; BEGIN
  FOREACH o IN ARRAY ARRAY['82', '83'] LOOP
    PERFORM pg_temp.june(o, 'B31-ORIG-' || o, '80', 'regular', NULL);
    UPDATE public.invoices SET created_at = '2025-07-01 09:05-05' WHERE id = pg_temp.id(o);
    PERFORM pg_temp.snap('a' || o, o, DATE '2025-06-30', '2025-07-01 09:10-05');
    UPDATE public.invoices SET status = 'pending' WHERE id = pg_temp.id(o);
    INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
    SELECT tenant_id, customer_id, invoice_date, 'charge', invoice_number, 12.50, 'invoice', id FROM public.invoices WHERE id = pg_temp.id(o);
    PERFORM public.void_invoice(pg_temp.id(o), pg_temp.id('b1'), 'wrong_rate', 'battery 31: to be corrected', true);
  END LOOP;
END $$;
INSERT INTO public.correction_run_targets (tenant_id, billing_run_id, voided_invoice_id, meter_id, customer_id, rate_date_mode, rate_date_override) VALUES
  (pg_temp.id('a1'), pg_temp.id('81'), pg_temp.id('82'), pg_temp.id('97'), pg_temp.id('c7'), 'custom', DATE '2025-05-15'),
  (pg_temp.id('a1'), pg_temp.id('81'), pg_temp.id('83'), pg_temp.id('97'), pg_temp.id('c7'), 'custom', DATE '2025-09-15');
SELECT pg_temp.june('84', 'B31-COR-MAY', '81', 'correction', '82'), pg_temp.june('85', 'B31-COR-SEP', '81', 'correction', '83');
SELECT pg_temp.snap('86', '84', DATE '2025-05-15', now()), pg_temp.snap('87', '85', DATE '2025-09-15', now());
INSERT INTO public.franchise_fee_tariffs (id, tenant_id, state_code, service_type, system_kind, place_kind, place_code, customer_type, effective_from, effective_to, tariff_reference, terms_kind, terms_version, terms_source)
SELECT pg_temp.id(v.n), pg_temp.id('a1'), 'TX', 'gas', 'distribution', 'municipality', 'TX-B31-B', 'residential', v.f, v.t, 'Tariff 31', 'franchise_fee', 1, pg_temp.fee()
  FROM (VALUES ('41', DATE '2025-05-01', DATE '2025-06-01'), ('44', DATE '2025-06-01', DATE '2025-07-01'), ('45', DATE '2025-07-01', DATE '2025-08-01'), ('42', DATE '2025-08-01', DATE '2025-09-01'), ('43', DATE '2025-09-01', DATE '2025-10-01')) v(n, f, t);
INSERT INTO public.tax_levies (id, tenant_id, state_code, service_type, system_kind, place_kind, place_code, tax_kind, effective_from, effective_to, tariff_reference, terms_kind, terms_version, terms_source)
SELECT pg_temp.id(v.n), pg_temp.id('a1'), 'TX', 'gas', 'distribution', 'municipality', 'TX-B31-B', 'sales_tax', v.f, v.t, 'Tariff 31', 'tax_levy', 1,
       '{"rate_percent": 1, "stacking_position": 2, "computed_on": [], "source_kind": "ordinance", "citation": "Battery City Ord. 9", "reaches_residential": true}'
  FROM (VALUES ('65', DATE '2025-05-01', DATE '2025-06-01'), ('66', DATE '2025-06-01', DATE '2025-07-01'), ('67', DATE '2025-07-01', DATE '2025-09-01'), ('68', DATE '2025-09-01', DATE '2025-10-01')) v(n, f, t);
CREATE FUNCTION pg_temp.cite2(p_snap text, p_table text, p_row text) RETURNS text LANGUAGE sql AS $$
  SELECT replace(pg_temp.cite_sql(p_table, pg_temp.id(p_row)), pg_temp.id('71')::text, pg_temp.id(p_snap)::text) $$;
GRANT EXECUTE ON FUNCTION pg_temp.cite2(text, text, text) TO tally_app;
SET ROLE tally_app;
SELECT pg_temp.ok_q('K0 the elected dates are the snapshots'' own, and the corrections are dated today',
  $q$SELECT (SELECT bool_and(invoice_date = CURRENT_DATE) FROM public.invoices WHERE id IN (pg_temp.id('84'), pg_temp.id('85'))) AND public.get_correction_rate_date(pg_temp.id('81'), pg_temp.id('82')) = DATE '2025-05-15' AND public.get_correction_rate_date(pg_temp.id('81'), pg_temp.id('83')) = DATE '2025-09-15'$q$);
SELECT pg_temp.admits('K1 elected before the bill''s period: May''s fee row, the one it read', pg_temp.cite2('86', 'franchise_fee_tariffs', '41'));
SELECT pg_temp.admits('K2 and May''s levy', pg_temp.cite2('86', 'tax_levies', '65'));
SELECT pg_temp.refuses_at('K3 but not September''s row', pg_temp.cite2('86', 'franchise_fee_tariffs', '43'), '23514', 'nor on its rate date 2025-05-15');
SELECT pg_temp.admits('K4 elected after it: September''s row', pg_temp.cite2('87', 'franchise_fee_tariffs', '43'));
SELECT pg_temp.refuses_at('K5 but not August''s, between the bill and the elected date', pg_temp.cite2('87', 'franchise_fee_tariffs', '42'), '23514', 'nor on its rate date 2025-09-15');
SELECT pg_temp.refuses_at('K6 nor May''s', pg_temp.cite2('87', 'franchise_fee_tariffs', '41'), '23514', 'not in force');
SELECT pg_temp.refuses_at('K7 nor July''s, in force on the original''s invoice date and from the day after the period', pg_temp.cite2('87', 'franchise_fee_tariffs', '45'), '23514', 'nor on its rate date 2025-09-15');
SELECT pg_temp.refuses_at('K8 nor another city''s row of July 2026, begun since', pg_temp.cite2('86', 'franchise_fee_tariffs', '07'), '23514', 'not in force');
SELECT pg_temp.admits('K9 a row of the bill''s own days stays citable, whatever the election (limit L5)', pg_temp.cite2('86', 'franchise_fee_tariffs', '44') || ';' || pg_temp.cite2('87', 'franchise_fee_tariffs', '44'));
SELECT pg_temp.admits('K10 the same for levies: June''s, and September''s on the September election', pg_temp.cite2('86', 'tax_levies', '66') || ';' || pg_temp.cite2('87', 'tax_levies', '68'));
SELECT pg_temp.refuses_at('K11 and a levy between the bill and the elected date refused', pg_temp.cite2('87', 'tax_levies', '67'), '23514', 'nor on its rate date 2025-09-15');
RESET ROLE;

DO $$ BEGIN RAISE NOTICE 'battery-31: all checks passed'; END $$;

-- X: independent r3 boundary probes. All fixtures below are written as owner.
RESET ROLE;
SELECT set_config('app.user_id', pg_temp.id('b1')::text, true);

-- Each non-correction keeps the invoice-date leg, even a memo/duplicate naming
-- a voided original. Check both source tables and the ordinary snapshot date.
DO $$
DECLARE r record; n integer := 0; inv text; snap text;
BEGIN
  FOR r IN SELECT unnest(ARRAY['regular','final','prebill','consolidated','credit_memo','duplicate']) AS kind LOOP
    n := n + 1; inv := 'd1' || lpad(n::text,2,'0'); snap := 'd2' || lpad(n::text,2,'0');
    PERFORM pg_temp.june(inv, 'C31R3-' || r.kind, '80', r.kind,
                        CASE WHEN r.kind IN ('credit_memo','duplicate') THEN '82' END);
    UPDATE public.invoices SET invoice_date = DATE '2025-09-30', due_date = DATE '2025-10-21'
      WHERE id = pg_temp.id(inv);
    PERFORM pg_temp.refuses_at('X1 wrong snapshot date: ' || r.kind,
      format('SELECT pg_temp.snap(%L,%L,DATE %L,now())',snap,inv,'2025-09-15'),
      '23514','must equal');
    PERFORM pg_temp.snap(snap, inv, DATE '2025-06-30', now());
    PERFORM pg_temp.admits('X2 wide window fee: ' || r.kind, pg_temp.cite2(snap,'franchise_fee_tariffs','43'));
    PERFORM pg_temp.admits('X3 wide window levy: ' || r.kind, pg_temp.cite2(snap,'tax_levies','68'));
  END LOOP;
END $$;

-- The refusal names the correction's end, not its invoice date.
SELECT pg_temp.refuses_at('X4 correction message uses period end',
  pg_temp.cite2('86','franchise_fee_tariffs','45'), '23514',
  '2025-06-01 to 2025-06-30, nor on its rate date 2025-05-15');
SELECT pg_temp.refuses_at('X5 correction levy message uses period end',
  pg_temp.cite2('86','tax_levies','67'), '23514',
  '2025-06-01 to 2025-06-30, nor on its rate date 2025-05-15');

-- June's two first-day rows (commercial, so no collision with K's residential).
SELECT pg_temp.admits('X6 2-percent first-day row',
  pg_temp.row_sql('d501','commercial',DATE '2025-06-01',DATE '2025-06-15',
    pg_temp.fee('{"reference_date":"period_start","rate_percent":2}'),'TX-B31-B'));
SELECT pg_temp.admits('X7 5-percent later row',
  pg_temp.row_sql('d502','commercial',DATE '2025-06-15',DATE '2025-07-01',
    pg_temp.fee('{"reference_date":"period_start","rate_percent":5}'),'TX-B31-B'));
SELECT pg_temp.ok_q('X8 elected June 30 selects later row; June 1 selects 2-percent row',
  $q$SELECT
    (SELECT id = pg_temp.id('d502') FROM public.franchise_fee_as_of(pg_temp.id('a1'),'TX','municipality','TX-B31-B','commercial','gas','distribution',DATE '2025-06-30',now()))
    AND
    (SELECT id = pg_temp.id('d501') FROM public.franchise_fee_as_of(pg_temp.id('a1'),'TX','municipality','TX-B31-B','commercial','gas','distribution',DATE '2025-06-01',now()))$q$);

-- Three independent originals avoid the one-live-correction lineage limit.
-- The current-mode original ends today; equality is by resolved date, not mode.
DO $$
DECLARE r record; orig text; cor text; sn text; last_day date; first_day date; elected date;
BEGIN
  FOR r IN SELECT * FROM (VALUES (1,'historical'),(2,'custom'),(3,'current')) v(n,mode) LOOP
    orig := 'd30' || r.n; cor := 'd40' || r.n; sn := 'd60' || r.n;
    last_day := CASE WHEN r.mode = 'current' THEN CURRENT_DATE ELSE DATE '2025-06-30' END;
    first_day := last_day - 29;
    PERFORM pg_temp.june(orig,'C31R3-ORIG-' || r.mode,'80','regular',NULL);
    UPDATE public.invoices SET period_start = first_day, period_end = last_day,
      invoice_date = last_day, due_date = last_day + 21 WHERE id = pg_temp.id(orig);
    PERFORM pg_temp.snap('d70' || r.n,orig,last_day,now());
    UPDATE public.invoices SET status = 'pending' WHERE id = pg_temp.id(orig);
    INSERT INTO public.account_ledger (tenant_id,customer_id,transaction_date,transaction_type,description,amount,reference_type,reference_id)
    SELECT tenant_id,customer_id,invoice_date,'charge',invoice_number,12.50,'invoice',id FROM public.invoices WHERE id = pg_temp.id(orig);
    PERFORM public.void_invoice(pg_temp.id(orig),pg_temp.id('b1'),'wrong_rate','Codex r3 shortened period',true);
    INSERT INTO public.correction_run_targets (tenant_id,billing_run_id,voided_invoice_id,meter_id,customer_id,rate_date_mode,rate_date_override)
    VALUES (pg_temp.id('a1'),pg_temp.id('81'),pg_temp.id(orig),pg_temp.id('97'),pg_temp.id('c7'),r.mode,
            CASE WHEN r.mode = 'custom' THEN last_day END);
    PERFORM pg_temp.june(cor,'C31R3-COR-' || r.mode,'81','correction',orig);
    UPDATE public.invoices SET period_start = first_day, period_end = last_day - 2 WHERE id = pg_temp.id(cor);
    elected := public.get_correction_rate_date(pg_temp.id('81'),pg_temp.id(orig));
    IF elected IS DISTINCT FROM last_day THEN RAISE EXCEPTION 'FAIL X9 resolved date: % = % expected %',r.mode,elected,last_day; END IF;
    RAISE NOTICE 'PASS X9 % election equals voided end %, correction end %',r.mode,elected,last_day - 2;
    PERFORM pg_temp.refuses_at('X10 correction end is not elected date: ' || r.mode,
      format('SELECT pg_temp.snap(%L,%L,%L::date,now())',sn,cor,last_day - 2),
      '23514','valid_at');
    PERFORM pg_temp.snap(sn,cor,elected,now());
    IF r.mode <> 'current' THEN
      PERFORM pg_temp.admits('X11 first-day row citable after period shortened: ' || r.mode,
        pg_temp.cite2(sn,'franchise_fee_tariffs','d501'));
      PERFORM pg_temp.admits('X12 elected-date row also citable: ' || r.mode,
        pg_temp.cite2(sn,'franchise_fee_tariffs','d502'));
    END IF;
  END LOOP;
END $$;

-- L4's wording must include the election: closed before the period, still
-- visible on valid_at. This is sequential, NOT an in-flight-close experiment.
SELECT pg_temp.admits('X13 May commercial row for known close',
  pg_temp.row_sql('d503','commercial',DATE '2025-05-01',DATE '2025-06-01',pg_temp.fee(),'TX-B31-B'));
SELECT pg_temp.admits('X14 known close before period still accepted on election',
  pg_temp.cite2('86','franchise_fee_tariffs','d503'));
SELECT pg_temp.refuses_at('X15 same close outside both windows refused',
  pg_temp.cite2('87','franchise_fee_tariffs','d503'),'23514','not in force');
SELECT pg_temp.ok_q('X16 snapshot type cannot silently become another type',
  $q$SELECT invoice_type = 'correction' FROM public.invoices WHERE id = pg_temp.id('84')$q$);
SELECT pg_temp.refuses_at('X17 correction type frozen under snapshot',
  $q$UPDATE public.invoices SET invoice_type = 'credit_memo' WHERE id = pg_temp.id('84')$q$,
  '23001','invoice_type');

DO $$ BEGIN RAISE NOTICE 'Codex r3: baseline and independent X probes complete; rolling back'; END $$;
ROLLBACK;

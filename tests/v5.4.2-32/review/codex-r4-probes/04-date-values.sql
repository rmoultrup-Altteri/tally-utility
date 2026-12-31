-- Codex r4 SOURCE-ONLY: NOT EXECUTED.
-- Author: run as database owner on a fresh clone of tally with frozen r4 applied.
-- Never run on tally. No role creation/alteration. Everything rolls back.
BEGIN;
SET LOCAL search_path = public, pg_temp;

CREATE FUNCTION pg_temp.observe(label text, query text) RETURNS void LANGUAGE plpgsql AS $obs$
DECLARE answer jsonb;
BEGIN
  EXECUTE 'SELECT coalesce(jsonb_agg(to_jsonb(q)), ''[]''::jsonb) FROM (' || query || ') q' INTO answer;
  RAISE NOTICE '%: %', label, answer;
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE '%: SQLSTATE=% message=%', label, SQLSTATE, SQLERRM;
END $obs$;
CREATE FUNCTION pg_temp.pl(k text, c text) RETURNS uuid LANGUAGE sql STABLE AS $$
 SELECT id FROM public.places WHERE state_code='TX' AND kind_code=k AND place_code=c
 AND daterange(effective_from,effective_to,'[)') @> DATE '2026-10-01'
$$;

CREATE FUNCTION pg_temp.id(t text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
 SELECT ('c0de0032-0000-4000-8000-' || lpad(t,12,'0'))::uuid
$$;
INSERT INTO public.tenants(id,name,slug) VALUES(pg_temp.id('a1'),'Codex R4','codex-32-r4');
INSERT INTO public.users(id,tenant_id,display_name,email,role,is_active)
VALUES(pg_temp.id('b1'),pg_temp.id('a1'),'Codex probe','codex32@example.invalid','operator',true);
SELECT set_config('app.user_id',pg_temp.id('b1')::text,true);
INSERT INTO public.utility_service_profiles(tenant_id,service_type,system_kind,state_code,owner_type,commission_jurisdiction,effective_from,evidence_reference,evidence_date)
VALUES(pg_temp.id('a1'),'gas','distribution','TX','investor_owned',true,'2000-01-01','Codex fixture','2000-01-01');
INSERT INTO public.customers(id,tenant_id,customer_number,customer_type)
VALUES(pg_temp.id('c1'),pg_temp.id('a1'),'CODEX32','commercial');
INSERT INTO public.service_locations(id,tenant_id,customer_id,location_number,address_line1,city,state,zip)
SELECT pg_temp.id('d'||n),pg_temp.id('a1'),pg_temp.id('c1'),'CODEX'||n,'1 Main','Abbott','TX','76621'
FROM generate_series(1,3) n;
CREATE FUNCTION pg_temp.member(loc text,k text,c text,axis_name text DEFAULT 'tax',rel text DEFAULT 'within',since date DEFAULT '2026-07-01')
RETURNS void LANGUAGE plpgsql AS $$ BEGIN
 INSERT INTO public.premise_place_memberships(tenant_id,service_location_id,place_id,axis,relation,place_kind,valid_from,evidence_kind,evidence_reference,evidence_date)
 VALUES(pg_temp.id('a1'),pg_temp.id(loc),pg_temp.pl(k,c),axis_name,rel,k,since,'address_lookup','Codex fixture','2026-07-01');
END $$;
CREATE FUNCTION pg_temp.levy(k text,c text,rate numeric,since date DEFAULT '2026-07-01')
RETURNS void LANGUAGE plpgsql AS $$ BEGIN
 INSERT INTO public.tax_levies(tenant_id,state_code,service_type,system_kind,place_kind,place_code,tax_kind,effective_from,tariff_reference,terms_kind,terms_version,terms_source)
 VALUES(pg_temp.id('a1'),'TX','gas','distribution',k,c,'sales_tax',since,'Codex fixture','tax_levy',1,
 jsonb_build_object('rate_percent',rate,'stacking_position',1,'computed_on','[]'::jsonb,'source_kind','statute','citation','Codex fixture','reaches_residential',true)::text);
END $$;


CREATE FUNCTION pg_temp.attempt(label text, command text) RETURNS void LANGUAGE plpgsql AS $attempt$
BEGIN
  EXECUTE command;
  RAISE NOTICE '%: accepted', label;
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE '%: SQLSTATE=% message=%', label, SQLSTATE, SQLERRM;
END $attempt$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app, tally_core;


-- These are controlled malformed platform facts, not published input.
SELECT pg_temp.member('d1','combined_tax_area','6109616');
SELECT pg_temp.member('d2','combined_tax_area','6109625');
SELECT pg_temp.member('d2','county','48217');
SELECT pg_temp.member('d2','special_purpose_district','5109536');
SAVEPOINT no_date;
INSERT INTO public.place_facts(place_id,fact_code,value,effective_from,source_note)
 VALUES(pg_temp.pl('combined_tax_area','6109616'),'sales_tax_also_charged_known_before','"soon"','2026-10-01','Codex non-date');
SELECT pg_temp.observe('non-date string: known false', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area','6109616'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('non-date lookup: P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d1'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('non-date report: area_list_not_known', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
ROLLBACK TO no_date;
SAVEPOINT bad_date;
INSERT INTO public.place_facts(place_id,fact_code,value,effective_from,source_note)
 VALUES(pg_temp.pl('combined_tax_area','6109616'),'sales_tax_also_charged_known_before','"2027-02-30"','2026-10-01','Codex invalid calendar date');
SELECT pg_temp.observe('invalid calendar date: 22008, never a partial lookup', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d1'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('invalid calendar date: whole report may raise 22008', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
SELECT pg_temp.observe('different valid area control: four places', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15','infinity')$q$);
-- Guarded correction to a valid successor, preserving the erroneous history.
UPDATE public.place_facts SET effective_to='2026-11-01'
 WHERE place_id=pg_temp.pl('combined_tax_area','6109616') AND fact_code='sales_tax_also_charged_known_before' AND effective_to IS NULL;
INSERT INTO public.place_facts(place_id,fact_code,value,effective_from,source_note)
 VALUES(pg_temp.pl('combined_tax_area','6109616'),'sales_tax_also_charged_known_before','"2027-01-01"','2026-11-01','Codex valid successor');
-- Diagnostic: there is no CASE ordering guarantee between range and date cast.
-- Expected semantic result true; an eager evaluation of the old bad row can raise 22008.
-- Record actual outcomes; do not count either as a demonstrated billing bypass.
SET LOCAL plan_cache_mode=force_generic_plan;
SELECT pg_temp.observe('corrected word generic plan: true or out-of-scope 22008 diagnostic', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area','6109616'),'2026-11-15','infinity')$q$);
SET LOCAL plan_cache_mode=force_custom_plan;
SELECT pg_temp.observe('corrected word custom plan: true or out-of-scope 22008 diagnostic', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area','6109616'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('before any word starts: false or out-of-scope 22008 diagnostic', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area','6109616'),'2026-09-30','infinity')$q$);
ROLLBACK TO bad_date;

-- Different text kind with a date-shaped invalid value, guarded insert into a gap.
SAVEPOINT unrelated_kind;
INSERT INTO public.place_facts(place_id,fact_code,value,effective_from,effective_to,source_note)
 VALUES(pg_temp.pl('municipality','02409694'),'census_place_code','"2027-02-30"','2026-09-01','2026-10-01','Codex unrelated text');
SET LOCAL enable_indexscan=off;
SET LOCAL enable_bitmapscan=off;
SET LOCAL enable_indexonlyscan=off;
SET LOCAL plan_cache_mode=force_generic_plan;
SELECT pg_temp.observe('sequential-scan unrelated-kind control: valid area remains known', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area','6109625'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('sequential-scan unrelated-kind control: Itasca remains unknown', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area','6109616'),'2026-11-15','infinity')$q$);
ROLLBACK TO unrelated_kind;
ROLLBACK;


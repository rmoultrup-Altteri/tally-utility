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


GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app, tally_core;

SELECT pg_temp.member('d1','combined_tax_area','6109616');
SELECT pg_temp.member('d1','county','48217');
SELECT pg_temp.member('d2','combined_tax_area','6109625');
SELECT pg_temp.member('d2','county','48217');
SELECT pg_temp.member('d2','special_purpose_district','5109536');
SELECT pg_temp.member('d3','municipality','02409694');
SELECT pg_temp.member('d3','special_purpose_district','5191508');
SELECT pg_temp.levy('combined_tax_area','6109616',1.5);
SELECT pg_temp.levy('combined_tax_area','6109625',1);
SELECT pg_temp.levy('county','48217',0.5);
SELECT pg_temp.levy('special_purpose_district','5109536',0.5);
SELECT pg_temp.levy('municipality','02409694',2);
SELECT pg_temp.levy('special_purpose_district','5191508',0.5);
SELECT pg_temp.levy('state','TX',6.25);
SELECT pg_temp.observe('Itasca lookup: P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d1'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('before lists: P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-09-30','infinity')$q$);
SELECT pg_temp.observe('known list: area county district state', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-10-01','infinity')$q$);
SELECT pg_temp.observe('report: Itasca unknown and Amarillo over, Abbott clean', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
SELECT pg_temp.observe('historical report: two unknown areas and Amarillo missing limit', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-09-30')$q$);
SAVEPOINT missing;
UPDATE public.premise_place_memberships SET void_reason='Codex missing companion' WHERE service_location_id=pg_temp.id('d2') AND place_kind='county';
SELECT pg_temp.member('d2','county','48217','tax','outside');
SELECT pg_temp.observe('outside companion still reported', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15') WHERE service_location_id=pg_temp.id('d2')$q$);
UPDATE public.premise_place_memberships SET void_reason='Codex correct outside' WHERE service_location_id=pg_temp.id('d2') AND place_kind='county' AND voided_at IS NULL;
SELECT pg_temp.member('d2','county','48217');
SELECT pg_temp.observe('corrected outside/within clears alarm', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15') WHERE service_location_id=pg_temp.id('d2')$q$);
ROLLBACK TO missing;
SAVEPOINT no_county_levy;
UPDATE public.tax_levies SET effective_to='2026-11-01' WHERE tenant_id=pg_temp.id('a1') AND place_kind='county';
-- Remove Abbott's within membership, leaving Itasca as the county demand.
UPDATE public.premise_place_memberships SET void_reason='Codex isolate unknown area' WHERE service_location_id=pg_temp.id('d2') AND place_kind='county';
SELECT pg_temp.observe('unknown Itasca silences nothing: county missing levy', $q$SELECT * FROM public.tax_levy_reference_gaps(pg_temp.id('a1'),'2026-11-15') WHERE place_code='48217'$q$);
ROLLBACK TO no_county_levy;
SAVEPOINT only_area;
UPDATE public.premise_place_memberships SET void_reason='Codex area only' WHERE service_location_id=pg_temp.id('d1') AND place_kind='county';
SET LOCAL plan_cache_mode=force_generic_plan;
SELECT pg_temp.observe('generic plan area-only lookup: P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d1'),'2026-11-15','infinity')$q$);
SET LOCAL plan_cache_mode=force_custom_plan;
SELECT pg_temp.observe('custom plan area-only lookup: P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d1'),'2026-11-15','infinity')$q$);
ROLLBACK TO only_area;
SELECT pg_temp.observe('unknown area asked about state: P0002', $q$SELECT public.combined_area_admits(pg_temp.pl('combined_tax_area','6109616'),'state','TX','2026-11-15','infinity')$q$);
SELECT pg_temp.observe('null argument: 22004', $q$SELECT public.combined_area_admits(pg_temp.pl('combined_tax_area','6109625'),'county','48217',NULL,'infinity')$q$);
SELECT pg_temp.observe('non-area: 22023', $q$SELECT public.combined_area_list_known(pg_temp.pl('state','TX'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('quarter ended: P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2027-01-01',now())$q$);
SELECT pg_temp.observe('quarter ended: both area premises reported; Amarillo still over', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2027-01-01')$q$);
SELECT set_config('app.user_id','',true);
INSERT INTO public.tenants(id,name,slug) VALUES(pg_temp.id('a2'),'Codex R4 other','codex-32-r4-other');
INSERT INTO public.customers(id,tenant_id,customer_number,customer_type) VALUES(pg_temp.id('c2'),pg_temp.id('a2'),'CODEX32-other','commercial');
INSERT INTO public.service_locations(id,tenant_id,customer_id,location_number,address_line1,city,state,zip)
 VALUES(pg_temp.id('d6'),pg_temp.id('a2'),pg_temp.id('c2'),'CODEX-other','1 Main','Abbott','TX','76621');
SELECT set_config('app.user_id',pg_temp.id('b1')::text,true);
SELECT pg_temp.observe('installed functions: invoker rights, explicit grants', $q$
 SELECT proname,prosecdef,proacl FROM pg_proc WHERE pronamespace='public'::regnamespace
 AND proname IN ('combined_area_admits','combined_area_list_known','sales_tax_places_as_of','sales_tax_premise_gaps')
$q$);
SET LOCAL ROLE tally_app;
SELECT pg_temp.observe('app other tenant lookup: P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d6'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('app can run lookup with identity', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('app can run mixed report', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
RESET ROLE;
SET LOCAL ROLE tally_core;
SELECT pg_temp.observe('core other tenant lookup: P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d6'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('core can run report with identity', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
SELECT pg_temp.observe('core lookup with identity', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('core direct helpers', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area','6109625'),'2026-11-15','infinity'), public.combined_area_admits(pg_temp.pl('combined_tax_area','6109625'),'county','48217','2026-11-15','infinity')$q$);
SELECT pg_temp.observe('core reference report', $q$SELECT * FROM public.tax_levy_reference_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
SELECT pg_temp.observe('core other tenant report: empty', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a2'),'2026-11-15')$q$);
SELECT set_config('app.user_id','',true);
SELECT pg_temp.observe('core blank identity: 22P02', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('core blank identity report: 22P02', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
SELECT pg_temp.observe('core blank identity reference report: 22P02', $q$SELECT * FROM public.tax_levy_reference_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
RESET ROLE;
SELECT set_config('app.user_id',pg_temp.id('b1')::text,true);
-- Further r3 regressions follow.


-- Regression: a complete current record must not authorize an incomplete past read.
SAVEPOINT recorded_instant;
SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
ALTER TABLE public.premise_place_memberships DISABLE TRIGGER USER;
-- Timestamp simulation only: the county insertion committed after the bill's instant.
UPDATE public.premise_place_memberships SET created_at=now()+interval '1 hour'
 WHERE service_location_id=pg_temp.id('d2') AND place_kind='county';
SELECT pg_temp.observe('fixed instant: P0002 missing county', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15',now())$q$);
SELECT pg_temp.observe('later instant: four places', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15',now()+interval '2 hours')$q$);
SELECT pg_temp.observe('current report still answers and Abbott is clean', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
ROLLBACK TO recorded_instant;

SAVEPOINT axis_only;
UPDATE public.premise_place_memberships SET void_reason='Codex move to regulatory only' WHERE service_location_id=pg_temp.id('d2') AND place_kind='county';
SELECT pg_temp.member('d2','county','48217','regulatory');
SELECT pg_temp.observe('regulatory only: lookup P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('regulatory only: missing county plus existing other gaps', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
ROLLBACK TO axis_only;

SAVEPOINT closed_district;
UPDATE public.premise_place_memberships SET valid_to='2026-11-01'
 WHERE service_location_id=pg_temp.id('d2') AND place_kind='special_purpose_district';
UPDATE public.place_facts SET effective_to='2026-11-01'
 WHERE place_id=pg_temp.pl('special_purpose_district','5109536') AND effective_to IS NULL;
UPDATE public.places SET effective_to='2026-11-01' WHERE id=pg_temp.pl('special_purpose_district','5109536');
SELECT pg_temp.observe('closed district: lookup P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('closed district: report uses raw key and continues', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
SELECT pg_temp.observe('before district close: four places', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-10-31','infinity')$q$);
ROLLBACK TO closed_district;

SAVEPOINT san_antonio;
INSERT INTO public.service_locations(id,tenant_id,customer_id,location_number,address_line1,city,state,zip)
 SELECT pg_temp.id('d'||n),pg_temp.id('a1'),pg_temp.id('c1'),'CODEX'||n,'1 Main','San Antonio','TX','78201' FROM generate_series(4,5) n;
SELECT pg_temp.member('d4','combined_tax_area','6163637');
SELECT pg_temp.member('d5','municipality','02411774');
SELECT pg_temp.member('d4','transit_authority','3015995');
SELECT pg_temp.member('d4','transit_authority','3015664');
SELECT pg_temp.member('d5','transit_authority','3015995');
SELECT pg_temp.member('d5','transit_authority','3015664');
SELECT pg_temp.levy('combined_tax_area','6163637',1.125);
SELECT pg_temp.levy('municipality','02411774',1.125);
SELECT pg_temp.levy('transit_authority','3015995',0.5);
SELECT pg_temp.levy('transit_authority','3015664',0.375);
SET ROLE tally_app;
SELECT pg_temp.observe('San Antonio area: four places', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d4'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('San Antonio city: four places', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d5'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('both San Antonio premises clean', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15') WHERE service_location_id IN (pg_temp.id('d4'),pg_temp.id('d5'))$q$);
UPDATE public.premise_place_memberships SET void_reason='Codex omit ATD'
 WHERE service_location_id IN (pg_temp.id('d4'),pg_temp.id('d5')) AND place_id=pg_temp.pl('transit_authority','3015664');
SELECT pg_temp.observe('area without ATD: P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d4'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('L11 city without ATD: only three places', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d5'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('L11 only area is reported', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15') WHERE service_location_id IN (pg_temp.id('d4'),pg_temp.id('d5'))$q$);
RESET ROLE;
ROLLBACK TO san_antonio;

SAVEPOINT no_limit;
INSERT INTO public.place_facts(place_id,fact_code,value,effective_from,effective_to,source_note)
 VALUES(pg_temp.pl('state','TX'),'local_sales_tax_limit','100','2026-01-01','2026-10-01','Codex no-limit convention');
SELECT pg_temp.observe('100 limit: Amarillo not over in September', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-09-30') WHERE service_location_id=pg_temp.id('d3')$q$);
ROLLBACK TO no_limit;

SAVEPOINT planner;
ALTER FUNCTION public.combined_area_list_known(uuid,date,timestamptz) COST 1;
ALTER FUNCTION public.combined_area_admits(uuid,text,text,date,timestamptz) COST 1;
SET LOCAL plan_cache_mode=force_generic_plan;
SET ROLE tally_app;
SELECT pg_temp.observe('cheap helper generic plan: reference report does not call area helper for non-area', $q$SELECT * FROM public.tax_levy_reference_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
RESET ROLE;
ROLLBACK TO planner;

-- L3 false alarm: district is silenced in Amarillo area before the quarter ends.
SAVEPOINT false_alarm;
UPDATE public.premise_place_memberships SET void_reason='Codex isolate area suppression' WHERE service_location_id=pg_temp.id('d3') AND place_kind='municipality';
SELECT pg_temp.member('d3','combined_tax_area','6191606');
UPDATE public.tax_levies SET effective_to='2026-11-01' WHERE tenant_id=pg_temp.id('a1') AND place_code='5191508';
SELECT pg_temp.observe('December: no missing levy for silenced district', $q$SELECT * FROM public.tax_levy_reference_gaps(pg_temp.id('a1'),'2026-12-31') WHERE place_code='5191508'$q$);
SELECT pg_temp.observe('January: district levy requested although no renewed list establishes charge', $q$SELECT * FROM public.tax_levy_reference_gaps(pg_temp.id('a1'),'2027-01-01') WHERE place_code='5191508'$q$);
ROLLBACK TO false_alarm;

-- Round-four X20 controls: date and full kind/code in report.
SAVEPOINT report_keys;
INSERT INTO public.place_facts(place_id,fact_code,fact_key,value,effective_from,source_note)
 VALUES(pg_temp.pl('combined_tax_area','6191606'),'sales_tax_also_charged','county:5191508','true','2026-12-01','Codex kind/date isolation');
UPDATE public.premise_place_memberships SET void_reason='Codex replace city by area'
 WHERE service_location_id=pg_temp.id('d3') AND place_kind='municipality' AND axis='tax';
SELECT pg_temp.member('d3','combined_tax_area','6191606');
SELECT pg_temp.observe('November: no missing county at d3', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15') WHERE service_location_id=pg_temp.id('d3') AND problem='area_place_not_recorded'$q$);
SELECT pg_temp.observe('December: missing county:5191508 despite district with that code', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-12-01') WHERE service_location_id=pg_temp.id('d3')$q$);
SELECT pg_temp.observe('December lookup: P0002 missing county:5191508', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d3'),'2026-12-01','infinity')$q$);
ROLLBACK TO report_keys;
ROLLBACK;


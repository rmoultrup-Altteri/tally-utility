-- Codex r2 SOURCE-ONLY: NOT EXECUTED.
-- Author: run as database owner on a fresh clone of tally with frozen r2 applied.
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
INSERT INTO public.tenants(id,name,slug) VALUES(pg_temp.id('a1'),'Codex R2','codex-32-r2');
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
SAVEPOINT closed_word;
UPDATE public.place_facts SET effective_to='2026-11-01' WHERE place_id=pg_temp.pl('combined_tax_area','6109625') AND fact_code='sales_tax_also_charged_known';
SELECT pg_temp.observe('ended completeness word: P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('ended word report: two unknown areas, other premise still over', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
ALTER TABLE public.place_facts DISABLE TRIGGER a_enforce_place_fact;
UPDATE public.place_facts SET closed_at=now()+interval '1 hour' WHERE place_id=pg_temp.pl('combined_tax_area','6109625') AND fact_code='sales_tax_also_charged_known';
SELECT pg_temp.observe('close recorded after instant: list still known', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area','6109625'),'2026-11-15',now())$q$);
UPDATE public.place_facts SET created_at=now()+interval '30 minutes' WHERE place_id=pg_temp.pl('combined_tax_area','6109625') AND fact_code='sales_tax_also_charged_known';
SELECT pg_temp.observe('word recorded after instant: P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-10-15',now())$q$);
ROLLBACK TO closed_word;
SELECT pg_temp.observe('installed functions: invoker rights, explicit grants', $q$
 SELECT proname,prosecdef,proacl FROM pg_proc WHERE pronamespace='public'::regnamespace
 AND proname IN ('combined_area_admits','combined_area_list_known','sales_tax_places_as_of','sales_tax_premise_gaps')
$q$);
SET LOCAL ROLE tally_app;
SELECT pg_temp.observe('app can run lookup with identity', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('app can run mixed report', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
RESET ROLE;
SET LOCAL ROLE tally_core;
SELECT pg_temp.observe('core can run report with identity', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
SELECT set_config('app.user_id','',true);
SELECT pg_temp.observe('core without identity: invisible premise refusal', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15','infinity')$q$);
SELECT pg_temp.observe('core without identity: no report rows', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
RESET ROLE;
ROLLBACK;

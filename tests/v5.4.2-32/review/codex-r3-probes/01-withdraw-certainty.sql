-- Codex r3 SOURCE-ONLY: NOT EXECUTED.
-- Author: run as database owner on a fresh clone of tally with frozen r3 applied.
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
INSERT INTO public.tenants(id,name,slug) VALUES(pg_temp.id('a1'),'Codex R3','codex-32-r3');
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

-- B1: withdraw certainty on November 15 while the replacement list is unknown.
-- No triggers are disabled anywhere in this probe.
SELECT pg_temp.member('d2','combined_tax_area','6109625');
SELECT pg_temp.member('d2','county','48217');
SELECT pg_temp.member('d2','special_purpose_district','5109536');
SELECT pg_temp.levy('combined_tax_area','6109625',1);
SELECT pg_temp.levy('county','48217',0.5);
SELECT pg_temp.levy('special_purpose_district','5109536',0.5);
SELECT pg_temp.levy('state','TX',6.25);
SELECT pg_temp.observe('baseline: complete Abbott answer', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15','infinity')$q$);
SELECT pg_temp.attempt('B1 shorten known word: predicted 23001', $q$
 UPDATE public.place_facts SET effective_to='2026-11-15'
 WHERE place_id=pg_temp.pl('combined_tax_area','6109625') AND fact_code='sales_tax_also_charged_known'
$q$);
SELECT pg_temp.attempt('B1 set false in place: predicted 23001', $q$
 UPDATE public.place_facts SET value='false'
 WHERE place_id=pg_temp.pl('combined_tax_area','6109625') AND fact_code='sales_tax_also_charged_known'
$q$);
SELECT pg_temp.attempt('B1 false successor overlapping fixed word: predicted 23P01', $q$
 INSERT INTO public.place_facts(place_id,fact_code,value,effective_from,effective_to,source_note)
 VALUES(pg_temp.pl('combined_tax_area','6109625'),'sales_tax_also_charged_known','false','2026-11-15','2027-01-01','Codex withdrawal of certainty')
$q$);
SET ROLE tally_app;
SELECT pg_temp.observe('B1 after failed withdrawal: list still known and lookup still answers', $q$
 SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area','6109625'),'2026-11-15','infinity') AS known,
        array_agg(place_code ORDER BY place_code) AS selected
 FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15','infinity')
$q$);
SELECT pg_temp.observe('B1 premise report still clean', $q$SELECT * FROM public.sales_tax_premise_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
SELECT pg_temp.observe('B1 reference report still clean', $q$SELECT * FROM public.tax_levy_reference_gaps(pg_temp.id('a1'),'2026-11-15')$q$);
RESET ROLE;

-- A known correction is different: closing a companion remains supported.
SAVEPOINT correction;
UPDATE public.place_facts SET effective_to='2026-11-15'
 WHERE place_id=pg_temp.pl('combined_tax_area','6109625') AND fact_code='sales_tax_also_charged' AND fact_key='county:48217';
SELECT pg_temp.observe('control known correction: county selected before change', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-14','infinity')$q$);
SELECT pg_temp.observe('control known correction: county omitted after change', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2026-11-15','infinity')$q$);
ROLLBACK TO correction;

-- Early retirement is also pinned by the born-bounded word, independently of memberships.
-- Amarillo area has no fixture memberships here. Close every open fact first.
SAVEPOINT retirement;
UPDATE public.place_facts SET effective_to='2026-11-15'
 WHERE place_id=pg_temp.pl('combined_tax_area','6191606') AND effective_to IS NULL;
SELECT pg_temp.observe('B1 remaining fact crossing proposed retirement', $q$
 SELECT fact_code,effective_from,effective_to FROM public.place_facts
 WHERE place_id=pg_temp.pl('combined_tax_area','6191606') AND effective_to>'2026-11-15'
$q$);
SELECT pg_temp.attempt('B1 early area retirement: predicted 23001 citing known fact', $q$
 UPDATE public.places SET effective_to='2026-11-15' WHERE id=pg_temp.pl('combined_tax_area','6191606')
$q$);
ROLLBACK TO retirement;

-- The quarter boundary itself works and must remain fixed in any repair.
SELECT pg_temp.observe('December 31: known', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area','6109625'),'2026-12-31',now())$q$);
SELECT pg_temp.observe('January 1: P0002 even at the present recorded instant', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2027-01-01',now())$q$);
INSERT INTO public.place_facts(place_id,fact_code,value,effective_from,effective_to,source_note)
 VALUES(pg_temp.pl('combined_tax_area','6109625'),'sales_tax_also_charged_known','true','2027-01-01','2027-04-01','Codex next quarter');
SELECT pg_temp.observe('quarter renewal: complete answer', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2027-01-01','infinity')$q$);
SELECT pg_temp.observe('renewal also ends: April 1 P0002', $q$SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d2'),'2027-04-01','infinity')$q$);
ROLLBACK;

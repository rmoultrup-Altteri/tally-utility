-- Codex r1 SOURCE-ONLY: NOT EXECUTED.
-- Author: run as database owner on a fresh clone of tally with frozen r1 applied.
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
INSERT INTO public.tenants(id,name,slug) VALUES(pg_temp.id('a1'),'Codex R1','codex-32-r1');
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

SELECT pg_temp.member('d1','combined_tax_area','6109625');
SELECT pg_temp.member('d1','county','48217');
SELECT pg_temp.member('d1','special_purpose_district','5109536');
SELECT pg_temp.levy('combined_tax_area','6109625',1);
SELECT pg_temp.levy('county','48217',0.5);
SELECT pg_temp.levy('special_purpose_district','5109536',0.5);
SELECT pg_temp.observe('B3 September: r1 returns area and state only, no unknown-coverage error', $q$
 SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d1'),'2026-09-15','infinity')
$q$);
SELECT pg_temp.observe('B3 October control: adds recorded Hill County and ESD1', $q$
 SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d1'),'2026-10-15','infinity')
$q$);
SELECT pg_temp.observe('B3 bill path: utility has 2 percent in September but lookup selects 1', $q$
 SELECT d.on_date,sum((t.terms->>'rate_percent')::numeric) AS selected_local_percent
 FROM (VALUES(DATE '2026-09-15'),(DATE '2026-10-15')) d(on_date)
 CROSS JOIN LATERAL public.sales_tax_places_as_of(pg_temp.id('d1'),d.on_date,'infinity') w
 CROSS JOIN LATERAL public.tax_levy_as_of(pg_temp.id('a1'),w.state_code,w.kind_code,w.place_code,'sales_tax','gas','distribution',d.on_date,'infinity') t
 WHERE w.kind_code<>'state' GROUP BY d.on_date
$q$);
SELECT pg_temp.observe('B3 September reference gaps: expected empty, no earlier reference facts', $q$
 SELECT * FROM public.tax_levy_reference_gaps(pg_temp.id('a1'),'2026-09-15')
$q$);
-- New memberships are recorded after patch facts on a clean clone. For the
-- separate historical-instant edge, model an area whose facts were recorded
-- by a later transaction, just as the frozen battery models recorded-at dates.
SAVEPOINT later_facts;
SET CONSTRAINTS ALL IMMEDIATE;
ALTER TABLE public.place_facts DISABLE TRIGGER a_enforce_place_fact;
UPDATE public.place_facts SET created_at=now()+interval '1 hour'
 WHERE place_id=pg_temp.pl('combined_tax_area','6109625') AND fact_code='sales_tax_also_charged';
ALTER TABLE public.place_facts ENABLE ALWAYS TRIGGER a_enforce_place_fact;
SELECT pg_temp.observe('B3 as-of before facts: again area and state only', $q$
 SELECT * FROM public.sales_tax_places_as_of(pg_temp.id('d1'),'2026-10-15',now())
$q$);
ROLLBACK TO later_facts;
ROLLBACK;

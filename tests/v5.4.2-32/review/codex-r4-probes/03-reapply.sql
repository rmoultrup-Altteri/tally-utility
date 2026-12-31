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

-- Replay the EXACT frozen r4 body, excluding only its outer BEGIN/COMMIT.
-- Source md5: 503d03fca27875c0e364b67c3bd1213e. No include or external script.
CREATE FUNCTION pg_temp.reapply(label text) RETURNS void LANGUAGE plpgsql AS $replay$
BEGIN
  EXECUTE $frozen32$
-- ----------------------------------------------------------------------------
-- 1. The vocabulary
-- ----------------------------------------------------------------------------
INSERT INTO public.place_kinds (kind_code, membership_axes, exclusivity_group, parent_kinds, specificity, code_pattern, description, source_note)
SELECT 'combined_tax_area', ARRAY['tax'], 'municipal_status', ARRAY['municipality'], 22, '^[A-Z0-9][A-Z0-9_-]*$',
       'The part of a city where its boundary overlaps another taxing place and the state''s limit on local sales tax would be passed: the tax authority gives it a code and rate of its own, used instead of the city''s. Tax axis only; the premise stays in the city on the regulatory axis. The other places that still charge there are its sales_tax_also_charged facts, while sales_tax_also_charged_known_before says they are complete.',
       'Comptroller rule 34 TAC 3.334(g)(2) (v5.4.2-32; Ryan 2026-12-29).'
 WHERE NOT EXISTS (SELECT 1 FROM public.place_kinds WHERE kind_code = 'combined_tax_area');

INSERT INTO public.place_fact_kinds (fact_code, value_type, keyed, value_min, value_max, place_kinds, description, source_note)
SELECT v.c, v.t, v.k, v.lo, v.hi, v.pk, v.d, v.src
  FROM (VALUES
    ('tax_authority_code', 'text', false, NULL::numeric, NULL::numeric, ARRAY['municipality', 'county'],
     'The city''s or county''s code at the state tax authority, used when its sales tax is reported. One that levies none has none. (An authority''s, district''s or combined area''s place code is that code already.)', 'Comptroller rate file (v5.4.2-32).'),
    ('census_place_code', 'text', false, NULL, NULL, ARRAY['municipality'],
     'The city''s five-digit Census place code. It can change when a city is renamed; the place''s own code does not.', 'Census Gazetteer (v5.4.2-32).'),
    ('local_sales_tax_limit', 'number', false, 0, 101, ARRAY['state'],
     'The most all local sales taxes together may charge at one location, in percent. A state that sets no limit is recorded with 100: none recorded means not known.', 'Comptroller rule 34 TAC 3.334(a)(27) (v5.4.2-32).'),
    ('sales_tax_also_charged', 'boolean', true, NULL, NULL, ARRAY['combined_tax_area'],
     'Whether another taxing place still charges its sales tax in this combined area, keyed by that place''s kind and code (county:48217). A place not named does not charge there, though a premise may be recorded in it; but only while sales_tax_also_charged_known_before says the list is complete.', 'Comptroller combined-area list (v5.4.2-32).'),
    ('sales_tax_also_charged_known_before', 'text', false, NULL, NULL, ARRAY['combined_tax_area'],
     'That the area''s sales_tax_also_charged facts are the whole list of what else charges there, an empty list included, and the first day they are no longer good for: the day after the quarter they were read for, as YYYY-MM-DD. With no such fact in force, from that day on, or with a value that is no date, what charges there is not known and the lookup refuses. A list found wrong inside its quarter is withdrawn by closing this fact; the next quarter''s load closes it and adds its successor.', 'Comptroller combined-area list (v5.4.2-32; Ryan 2026-12-30).')
  ) AS v(c, t, k, lo, hi, pk, d, src)
 WHERE NOT EXISTS (SELECT 1 FROM public.place_fact_kinds x WHERE x.fact_code = v.c);

-- Two vocabulary rows gain the new kind: a reviewed platform repair (the
-- guard's own hint), its guard lifted for the one statement and set back to
-- ALWAYS. Nothing that was allowed changes. tax_kinds has no such guard.
ALTER TABLE public.place_fact_kinds DISABLE TRIGGER a_enforce_place_vocabulary_immutable;
UPDATE public.place_fact_kinds SET place_kinds = place_kinds || 'combined_tax_area'::text
 WHERE fact_code = 'sales_tax_rate' AND NOT ('combined_tax_area' = ANY (place_kinds));
ALTER TABLE public.place_fact_kinds ENABLE ALWAYS TRIGGER a_enforce_place_vocabulary_immutable;
-- And one row was wrong from its first day: transit authorities overlap (San
-- Antonio's two both charge in the city), so they stack, as districts do. A
-- membership copies its group when recorded, so none may exist already.
ALTER TABLE public.place_kinds DISABLE TRIGGER a_enforce_place_vocabulary_immutable;
UPDATE public.place_kinds SET exclusivity_group = NULL, description = description || ' Authorities can overlap: they stack.'
 WHERE kind_code = 'transit_authority' AND exclusivity_group IS NOT NULL;
ALTER TABLE public.place_kinds ENABLE ALWAYS TRIGGER a_enforce_place_vocabulary_immutable;
DO $stack32$
BEGIN
    IF EXISTS (SELECT 1 FROM public.premise_place_memberships m WHERE m.place_kind = 'transit_authority' AND m.exclusivity_group IS NOT NULL) THEN
        RAISE EXCEPTION 'v5.4.2-32: a premise is already recorded for a transit authority, under the group that allowed only one; repair those rows first';
    END IF;
END
$stack32$;
UPDATE public.tax_kinds SET place_kinds = place_kinds || 'combined_tax_area'::text
 WHERE tax_kind = 'sales_tax' AND NOT ('combined_tax_area' = ANY (place_kinds));

COMMENT ON TABLE public.places IS
    'v5.4.2-16 (places inventory; Ryan 2026-09-22; review r3). One row per real place, shared by every utility (no tenant): its kind, state, jurisdiction code (a state''s USPS code, a county''s FIPS code, a city''s permanent USGS number (v5.4.2-32), a transit authority''s, district''s or combined tax area''s code as its tax authority publishes it), name, parent (of a kind its kind takes, same state, in force over the child), dated validity and citation. A city that annexes keeps its row; the premises it gains get memberships. A place that dissolves or is replaced is closed (stamped, once) — never on a date that would cut off a membership, profile (owned, or governed by a state), fact or child place in force after it, nor while a utility''s jurisdiction points at it. One unincorporated area per state at a time. Written only by reviewed platform migrations, one at a time (residual R9).';

-- ----------------------------------------------------------------------------
-- 2. The load
-- ----------------------------------------------------------------------------
-- One statement, so the lists live and die with it. Fields are split by '|'.
DO $load32$
DECLARE
    c_on   CONSTANT date := DATE '2026-10-01';
    c_end  CONSTANT text := '2027-01-01';  -- the first day the quarter's lists are not good for (Ryan 2026-12-30)
    c_rate CONSTANT text := 'Comptroller sales tax rate file, 4th quarter 2026 (taxrates.txt, md5 f150543e27b91227e6126a882aaa3c41; v5.4.2-32).';
    c_area CONSTANT text := 'Comptroller combined-area list, read 2026-12-29 (v5.4.2-32).';
    v_tx   uuid;
    v_bad  text;
    v_np   integer;
    v_nf   integer;
    -- USGS number | Census code | name | from | Comptroller code | rate | taxes residential gas
    c_cities CONSTANT text := $cities$
01378050|10468|Brock|2025-01-01|2184142|1.5|false
01385216|10828|Bruceville-Eddy|1900-01-01|2161176|1.5|true
01385349|43066|Little River-Academy|1900-01-01|2014102|1|true
01388537|72989|Tiki Island|1900-01-01|2084189|1|false
01388560|45804|McLendon-Chisholm|1900-01-01|2199065|2|false
02409400|13108|Carthage|1900-01-01|2183018|2|true
02409404|13198|Cashion Community|1900-01-01|||
02409408|13276|Castle Hills|1900-01-01|2015049|1.25|false
02409411|13312|Castroville|1900-01-01|2163030|1.5|true
02409416|13492|Cedar Hill|1900-01-01|2057137|1.875|true
02409418|13552|Cedar Park|1900-01-01|2246095|2|true
02409420|13672|Celeste|1900-01-01|2116047|1.25|true
02409421|13684|Celina|1900-01-01|2043090|2|true
02409423|13732|Center|1900-01-01|2210024|2|true
02409424|13900|Centerville|1900-01-01|2145033|1.5|false
02409435|14224|Chandler|1900-01-01|2107100|2|true
02409436|14260|Channing|1900-01-01|2103015|1|true
02409437|14404|Charlotte|1900-01-01|2007058|1.5|true
02409448|14620|Chico|1900-01-01|2249065|1.5|true
02409449|14668|Childress|1900-01-01|2038015|1|true
02409450|14680|Chillicothe|1900-01-01|2099020|1.25|true
02409452|14704|China|1900-01-01|2123119|1.5|false
02409456|14776|Chireno|1900-01-01|2174046|1|true
02409462|14920|Cibolo|1900-01-01|2094034|1.5|false
02409463|15004|Cisco|1900-01-01|2067019|2|true
02409467|15112|Clarendon|1900-01-01|2065011|2|true
02409470|15160|Clarksville|1900-01-01|2194015|1.5|true
02409471|15172|Clarksville City|1900-01-01|2092045|1|true
02409473|15196|Claude|1900-01-01|2006013|1.5|true
02409477|15328|Clear Lake Shores|1900-01-01|2084081|2|true
02409480|15364|Cleburne|1900-01-01|2126027|2|true
02409482|15436|Cleveland|1900-01-01|2146014|1.5|true
02409484|15472|Clifton|1900-01-01|2018019|1.5|true
02409490|15652|Clute|1900-01-01|2020104|1.5|true
02409491|15676|Clyde|1900-01-01|2030013|2|true
02409498|15796|Cockrell Hill|1900-01-01|2057057|1|false
02409653|00100|Abbott|1900-01-01|2109064|1.5|true
02409656|00160|Abernathy|1900-01-01|2095024|1.5|true
02409657|01000|Abilene|1900-01-01|2221012|2|true
02409659|01108|Ackerly|1900-01-01|2156020|1|false
02409665|01324|Adrian|1900-01-01|2180020|1|true
02409667|01396|Agua Dulce|1900-01-01|2178051|1|true
02409670|01576|Alamo|1900-01-01|2108092|2|true
02409671|01600|Alamo Heights|1900-01-01|2015021|1.5|false
02409676|01648|Albany|1900-01-01|2209027|2|true
02409679|01744|Aledo|1900-01-01|2184053|1.5|true
02409682|01852|Alice|1900-01-01|2125028|1.5|true
02409684|01924|Allen|1900-01-01|2043072|2|true
02409685|02104|Alpine|1900-01-01|2022013|1.5|true
02409687|02212|Alton|1900-01-01|2108172|2|false
02409691|02260|Alvarado|1900-01-01|2126054|2|true
02409692|02272|Alvin|1900-01-01|2020015|1.5|true
02409694|03000|Amarillo|1900-01-01|2188013|2|true
02409698|03072|Ames|1900-01-01|2146096|1|false
02409699|03084|Amherst|1900-01-01|2140010|1.25|true
02409705|03144|Anahuac|1900-01-01|2036017|1|false
02409707|03192|Anderson|1900-01-01|2093035|1.25|false
02409708|03216|Andrews|1900-01-01|2002017|2|true
02409710|03264|Angleton|1900-01-01|2020042|1.5|true
02409711|03288|Angus|1900-01-01|2175107|1.5|true
02409712|03300|Anna|1900-01-01|2043134|2|true
02409713|03372|Anson|1900-01-01|2127026|2|true
02409717|03540|Anton|1900-01-01|2110025|2|true
02409719|03564|Appleby|1900-01-01|2174055|1|false
02409720|03588|Aquilla|1900-01-01|2109108|1|false
02409721|03600|Aransas Pass|1900-01-01|2205012|1|true
02409724|03696|Archer City|1900-01-01|2005023|1.5|true
02409726|03708|Arcola|1900-01-01|2079131|2|false
02409728|03768|Argyle|1900-01-01|2061104|1.5|true
02409731|04000|Arlington|1900-01-01|2220095|2|true
02409733|04156|Arp|1900-01-01|2212068|1.5|true
02409739|04300|Asherton|1900-01-01|2064030|1|false
02409747|04504|Athens|1900-01-01|2107011|2|true
02409749|04516|Atlanta|1900-01-01|2034028|2|true
02409753|04600|Aubrey|1900-01-01|2061051|1.5|true
02409759|04672|Aurora|1900-01-01|2249136|1|false
02409761|05000|Austin|1900-01-01|2227016|1|true
02409762|05036|Austwell|1900-01-01|2196040|1|false
02409766|05168|Azle|1900-01-01|2184035|1.25|true
02409769|05264|Bailey|1900-01-01|2074109|1|false
02409771|05336|Baird|1900-01-01|2030022|2|true
02409775|05372|Balch Springs|1900-01-01|2057119|2|true
02409776|05384|Balcones Heights|1900-01-01|2015030|1|true
02409778|05456|Ballinger|1900-01-01|2200017|1.5|true
02409779|05468|Balmorhea|1900-01-01|2195032|1.5|true
02409781|05528|Bandera|1900-01-01|2010017|1.5|true
02409783|05552|Bangs|1900-01-01|2025029|1.75|true
02409786|05612|Bardwell|1900-01-01|2070149|1|false
02409789|05708|Barry|1900-01-01|||
02409791|05720|Barstow|1900-01-01|||
02409793|05732|Bartlett|1900-01-01|2246077|1.5|false
02409795|05864|Bastrop|1900-01-01|2011025|1.5|true
02409798|05984|Bay City|1900-01-01|2158028|2|true
02409800|06060|Bayou Vista|1900-01-01|2084205|2|false
02409801|06128|Baytown|1900-01-01|2101151|1.25|false
02409802|06200|Beach City|1900-01-01|2036026|1.5|false
02409804|06272|Beasley|1900-01-01|2079060|2|true
02409806|07000|Beaumont|1900-01-01|2123011|1.5|true
02409809|07108|Beckville|1900-01-01|2183027|2|true
02409810|07132|Bedford|1900-01-01|2220102|2|true
02409811|07144|Bedias|1900-01-01|2093044|1.25|false
02409812|07192|Beeville|1900-01-01|2013014|1.5|true
02409818|07300|Bellaire|1900-01-01|2101026|1|false
02409820|07396|Bellevue|1900-01-01|2039050|2|true
02409824|07408|Bellmead|1900-01-01|2161050|1.25|true
02409825|07432|Bellville|1900-01-01|2008020|1.5|true
02409828|07492|Belton|1900-01-01|2014040|1.5|true
02409830|07528|Benavides|1900-01-01|2066038|2|false
02409831|07552|Benbrook|1900-01-01|2220059|1.5|true
02409834|07636|Benjamin|1900-01-01|2138032|2|true
02409838|07864|Bertram|1900-01-01|2027045|1.5|true
02409841|08104|Beverly Hills|1900-01-01|2161032|1.5|true
02409842|08128|Bevil Oaks|1900-01-01|2123084|1.5|false
02409844|08212|Big Lake|1900-01-01|2192017|1.5|true
02409845|08236|Big Spring|1900-01-01|2114012|2|true
02409847|08260|Big Wells|1900-01-01|2064021|1|false
02409853|08392|Bishop|1900-01-01|2178042|1.5|true
02409859|08488|Blackwell|1900-01-01|2177034|1|false
02409862|08536|Blanco|1900-01-01|2016020|1.5|true
02409867|08812|Blossom|1900-01-01|2139068|1.25|true
02409869|08860|Blue Mound|1900-01-01|2220291|1.5|true
02409870|08872|Blue Ridge|1900-01-01|2043063|2|true
02409874|09160|Boerne|1900-01-01|2130012|1.5|true
02409875|09172|Bogata|1900-01-01|2194033|1|true
02409878|09328|Bonham|1900-01-01|2074038|1.5|true
02409881|09556|Borger|1900-01-01|2117019|2|true
02409887|09628|Bovina|1900-01-01|2185025|2|true
02409888|09640|Bowie|1900-01-01|2169034|2|true
02409890|09868|Brackettville|1900-01-01|2136016|1|true
02409892|09916|Brady|1900-01-01|2160015|1.25|true
02409894|10072|Brazoria|1900-01-01|2020131|1.5|true
02409896|10090|Brazos Country|1900-01-01|2008075|1|false
02409898|10132|Breckenridge|1900-01-01|2215010|2|true
02409900|10144|Bremond|1900-01-01|2198048|2|true
02409901|10156|Brenham|1900-01-01|2239012|1.5|true
02409904|10216|Briaroaks|1900-01-01|2126107|1|false
02409905|10252|Bridge City|1900-01-01|2181047|1.5|true
02409907|10264|Bridgeport|1900-01-01|2249056|1.5|true
02409917|10636|Brookshire|1900-01-01|2237014|2|true
02409918|10648|Brookside Village|1900-01-01|2020088|1.5|false
02409920|10708|Browndell|1900-01-01|2121031|1|false
02409921|10720|Brownfield|1900-01-01|2223010|1.5|true
02409922|10756|Brownsboro|1900-01-01|2107093|2|false
02409924|10768|Brownsville|1900-01-01|2031076|2|true
02409925|10780|Brownwood|1900-01-01|2025010|1.5|true
02409927|10912|Bryan|1900-01-01|2021023|1.5|true
02409928|10960|Bryson|1900-01-01|2119026|1.5|true
02409930|11080|Buda|1900-01-01|2105031|1.5|false
02409933|11116|Buffalo|1900-01-01|2145015|1.5|false
02409937|11224|Bulverde|1900-01-01|2046042|1|false
02409938|11300|Bunker Hill Village|1900-01-01|2101286|1|false
02409941|11368|Burkburnett|1900-01-01|2243025|2|true
02409942|11380|Burke|1900-01-01|2003070|1|false
02409943|11428|Burleson|1900-01-01|2126045|2|true
02409948|11464|Burnet|1900-01-01|2027027|2|true
02409951|11644|Byers|1900-01-01|2039023|1|true
02409953|11692|Cactus|1900-01-01|2171030|1|true
02409954|11716|Caddo Mills|1900-01-01|2116056|1.5|true
02409957|11836|Caldwell|1900-01-01|2026019|1.5|false
02409964|11968|Callisburg|1900-01-01|2049076|1.5|false
02409965|11992|Calvert|1900-01-01|2198020|2|true
02409969|12040|Cameron|1900-01-01|2166028|1.5|true
02409970|12388|Camp Wood|1900-01-01|2193016|1|true
02409972|12112|Campbell|1900-01-01|2116092|1.5|false
02409973|12412|Canadian|1900-01-01|2106012|2|true
02409977|12496|Canton|1900-01-01|2234044|2|false
02409978|12532|Canyon|1900-01-01|2191018|2|true
02409988|12916|Carmine|1900-01-01|2075055|1.5|false
02409991|12988|Carrizo Springs|1900-01-01|2064012|1.5|true
02409992|13024|Carrollton|1900-01-01|2057128|1|true
02410080|35528|Huntsville|1900-01-01|2236015|1.5|true
02410083|35576|Hurst|1900-01-01|2220086|1.5|true
02410084|35612|Hutchins|1900-01-01|2057093|2|false
02410085|35624|Hutto|1900-01-01|2246059|2|true
02410086|35636|Huxley|1900-01-01|2210060|1|false
02410093|35732|Idalou|1900-01-01|2152033|1.5|true
02410103|35984|Industry|1900-01-01|2008066|1.5|false
02410104|36008|Ingleside|1900-01-01|2205021|2|true
02410105|36020|Ingleside on the Bay|1900-01-01|2205110|1|false
02410107|36032|Ingram|1900-01-01|2133028|1.5|false
02410112|36104|Iowa Park|1900-01-01|2243034|2|true
02410113|36128|Iraan|1900-01-01|2186024|2|true
02410114|36140|Iredell|1900-01-01|2018055|1|true
02410117|37000|Irving|1900-01-01|2057066|1|true
02410124|37084|Itasca|1900-01-01|2109046|1.5|true
02410126|37156|Jacinto City|1900-01-01|2101160|2|false
02410127|37168|Jacksboro|1900-01-01|2119017|2|true
02410130|37216|Jacksonville|1900-01-01|2037025|1.5|true
02410132|37252|Jamaica Beach|1900-01-01|2084107|2|true
02410133|37396|Jarrell|1900-01-01|2246139|2|false
02410134|37420|Jasper|1900-01-01|2121022|2|true
02410136|37468|Jayton|1900-01-01|2132010|1|false
02410138|37528|Jefferson|1900-01-01|2155012|1.5|true
02410141|37612|Jersey Village|1900-01-01|2101133|1|false
02410142|37648|Jewett|1900-01-01|2145042|1.5|false
02410143|37684|Joaquin|1900-01-01|2210033|2|true
02410146|37780|Johnson City|1900-01-01|2016011|1.5|true
02410147|37924|Jolly|1900-01-01|2039041|1|true
02410148|38020|Jonestown|1900-01-01|2227105|1|false
02410151|38068|Josephine|1900-01-01|2043107|1.5|true
02410152|38080|Joshua|1900-01-01|2126072|2|true
02410153|38116|Jourdanton|1900-01-01|2007030|1.5|true
02410156|38248|Junction|1900-01-01|2134018|1.5|false
02410158|38332|Justin|1900-01-01|2061060|2|true
02410165|38452|Karnes City|1900-01-01|2128016|1.5|true
02410166|38476|Katy|1900-01-01|2101053|1|true
02410167|38488|Kaufman|1900-01-01|2129024|2|true
02410170|38548|Keene|1900-01-01|2126081|2|true
02410172|38632|Keller|1900-01-01|2220111|1.75|true
02410175|38776|Kemah|1900-01-01|2084027|2|true
02410177|38800|Kempner|1900-01-01|2141037|1.5|false
02410178|38848|Kendleton|1900-01-01|2079088|1.5|true
02410180|38860|Kenedy|1900-01-01|2128025|1.5|true
02410182|38884|Kennard|1900-01-01|2113031|1|false
02410183|38896|Kennedale|1900-01-01|2220219|2|true
02410186|38992|Kerens|1900-01-01|2175027|1.5|true
02410188|15892|Coldspring|1900-01-01|2204022|1.5|true
02410189|15916|Coleman|1900-01-01|2042028|2|false
02410193|15976|College Station|1900-01-01|2021014|1.5|true
02410194|15988|Colleyville|1900-01-01|2220237|1.5|true
02410196|16048|Colmesneil|1900-01-01|2229023|1|true
02410197|16120|Colorado City|1900-01-01|2168017|1.5|true
02410203|16168|Columbus|1900-01-01|2045016|1.5|false
02410207|16192|Comanche|1900-01-01|2047023|1.5|true
02410208|16216|Combine|1900-01-01|2129079|1.5|false
02410211|16240|Commerce|1900-01-01|2116010|1.5|true
02410218|16432|Conroe|1900-01-01|2170022|2|true
02410219|16468|Converse|1900-01-01|2015147|1.5|true
02410220|16540|Cool|1900-01-01|2184106|1|false
02410222|16564|Cooper|1900-01-01|2060016|1|true
02410224|16612|Coppell|1900-01-01|2057262|1.75|false
02410225|16624|Copperas Cove|1900-01-01|2050018|1.5|true
02410229|16696|Corinth|1900-01-01|2061122|1.5|true
02410234|17000|Corpus Christi|1900-01-01|2178015|1.375|true
02410235|17060|Corsicana|1900-01-01|2175018|1.5|true
02410244|17200|Cottonwood|1900-01-01|||
02410246|17208|Cottonwood Shores|1900-01-01|2027054|1.5|false
02410247|17216|Cotulla|1900-01-01|2142018|2|false
02410250|17336|Cove|1900-01-01|2036062|1|false
02410252|17372|Covington|1900-01-01|2109126|1|false
02410257|17504|Crandall|1900-01-01|2129060|2|true
02410258|17516|Crane|1900-01-01|2052016|1.5|true
02410259|17540|Cranfills Gap|1900-01-01|2018073|1.5|true
02410260|17612|Creedmoor|1900-01-01|2227089|1|false
02410263|17648|Cresson|1900-01-01|2111042|1.5|false
02410266|17744|Crockett|1900-01-01|2113013|1.5|true
02410267|17768|Crosbyton|1900-01-01|2054014|1.5|false
02410269|17948|Crowell|1900-01-01|2078016|1.75|true
02410270|17960|Crowley|1900-01-01|2220228|1.5|true
02410271|18020|Crystal City|1900-01-01|2254012|2|true
02410273|18092|Cuero|1900-01-01|2062032|2|true
02410277|18128|Cumby|1900-01-01|2112023|1.25|true
02410280|18224|Cushing|1900-01-01|2174037|1|true
02410284|18464|Daingerfield|1900-01-01|2172011|1.5|false
02410285|18476|Daisetta|1900-01-01|2146069|1|true
02410286|18524|Dalhart|1900-01-01|2056012|2|true
02410288|19000|Dallas|1900-01-01|2057011|1|true
02410290|19084|Dalworthington Gardens|1900-01-01|2220264|1.5|true
02410294|19120|Danbury|1900-01-01|2020079|1.5|true
02410300|19432|Dayton|1900-01-01|2146023|1.5|true
02410302|19435|Dayton Lakes|1900-01-01|||
02410303|19648|De Kalb|1900-01-01|2019027|1.5|true
02410304|19672|De Leon|1900-01-01|2047014|1.5|false
02410305|19456|Dean|1900-01-01|2039069|1|false
02410307|19528|Decatur|1900-01-01|2249010|1.5|true
02410309|19570|DeCordova|1900-01-01|||
02410311|19624|Deer Park|1900-01-01|2101268|1.5|false
02410316|19792|Del Rio|1900-01-01|2233018|1.5|true
02410318|19708|Dell City|1900-01-01|2115011|1|true
02410322|19900|Denison|1900-01-01|2091019|2|true
02410323|19972|Denton|1900-01-01|2061024|1.5|true
02410326|20020|Deport|1900-01-01|2139022|1.5|true
02410329|20092|DeSoto|1900-01-01|2057182|2|true
02410331|20140|Devers|1900-01-01|2146112|1.5|false
02410332|20152|Devine|1900-01-01|2163012|1.5|true
02410335|20308|Diboll|1900-01-01|2003025|1.5|false
02410336|20332|Dickens|1900-01-01|2063022|1.5|true
02410337|20344|Dickinson|1900-01-01|2084125|1.5|false
02410339|20428|Dilley|1900-01-01|2082010|1.5|false
02410341|20464|Dimmitt|1900-01-01|2035018|1.5|false
02410345|20884|Donna|1900-01-01|2108047|2|true
02410357|21424|Dripping Springs|1900-01-01|2105040|1.25|false
02410358|21436|Driscoll|1900-01-01|2178060|1.5|true
02410363|21484|Dublin|1900-01-01|2072012|1.5|true
02410367|21556|Dumas|1900-01-01|2171012|2|true
02410369|21628|Duncanville|1900-01-01|2057084|2|true
02410379|21844|Eagle Lake|1900-01-01|2045034|1|false
02410381|21892|Eagle Pass|1900-01-01|2159018|1|true
02410383|21904|Early|1900-01-01|2025038|1.5|true
02410384|21928|Earth|1900-01-01|2140038|1.5|true
02410385|21988|East Bernard|1900-01-01|2241081|1.5|false
02410388|22168|East Mountain|1900-01-01|2230048|1|false
02410390|22276|East Tawakoni|1900-01-01|2190019|1.5|true
02410392|22132|Eastland|1900-01-01|2067046|1.5|true
02410393|22192|Easton|1900-01-01|2092090|1|false
02410395|22516|Ector|1900-01-01|2074074|1|true
02410396|22528|Edcouch|1900-01-01|2108136|2|true
02410398|22552|Eden|1900-01-01|2048013|1.5|true
02410401|22660|Edinburg|1900-01-01|2108010|2|true
02410404|22720|Edna|1900-01-01|2120014|1.5|true
02410405|22744|Edom|1900-01-01|2234062|1|false
02410407|22864|El Campo|1900-01-01|2241027|1.5|true
02410408|22905|El Cenizo|1900-01-01|2240037|1.5|false
02410411|23164|El Lago|1900-01-01|2101213|1|true
02410414|24000|El Paso|1900-01-01|2071013|1|false
02410418|22960|Eldorado|1900-01-01|2207010|1|true
02410419|22984|Electra|1900-01-01|2243043|2|true
02410423|23044|Elgin|1900-01-01|2011016|1.5|true
02410432|23272|Elmendorf|1900-01-01|2015192|1.5|true
02410434|24036|Elsa|1900-01-01|2108074|1.5|true
02410438|24216|Emory|1900-01-01|2190037|1.5|true
02410439|24240|Encinal|1900-01-01|2142027|2|false
02410443|24348|Ennis|1900-01-01|2070032|1.75|true
02410454|24552|Escobares|1900-01-01|2214075|2|false
02410461|24768|Euless|1900-01-01|2220166|1.75|true
02410464|24816|Eureka|1900-01-01|2175134|1|false
02410466|24828|Eustace|1900-01-01|2107075|1|true
02410470|24912|Everman|1900-01-01|2220246|1.75|true
02410473|25168|Fair Oaks Ranch|1900-01-01|2015254|1.5|false
02410476|25104|Fairfield|1900-01-01|2081011|2|true
02410480|25368|Falfurrias|1900-01-01|2024011|1.5|false
02410483|25392|Falls City|1900-01-01|2128043|1|true
02410484|25452|Farmers Branch|1900-01-01|2057100|1|true
02410486|25488|Farmersville|1900-01-01|2043054|2|true
02410490|25548|Farwell|1900-01-01|2185034|2|true
02410491|25572|Fate|1900-01-01|2199047|1.5|true
02410492|25644|Fayetteville|1900-01-01|2075037|1.5|true
02410500|25752|Ferris|1900-01-01|2070023|2|true
02410512|26136|Florence|1900-01-01|2246086|1.75|true
02410513|26160|Floresville|1900-01-01|2247030|2|true
02410514|26268|Floydada|1900-01-01|2077026|1.75|true
02410515|26328|Follett|1900-01-01|2148049|2|true
02410519|26544|Forest Hill|1900-01-01|2220200|1.75|true
02410521|26604|Forney|1900-01-01|2129051|1.75|true
02410522|26640|Forsan|1900-01-01|2114030|1|false
02410530|26808|Fort Stockton|1900-01-01|2186015|2|true
02410531|27000|Fort Worth|1900-01-01|2220031|1|true
02410540|27288|Franklin|1900-01-01|2198039|2|true
02410542|27348|Fredericksburg|1900-01-01|2086016|1.5|true
02410543|27420|Freeport|1900-01-01|2020051|1.5|true
02410544|27432|Freer|1900-01-01|2066010|1.75|true
02410547|27648|Friendswood|1900-01-01|2084054|2|true
02410548|27660|Friona|1900-01-01|2185016|2|true
02410549|27684|Frisco|1900-01-01|2043036|2|true
02410550|27696|Fritch|1900-01-01|2117028|1.75|true
02410551|27768|Frost|1900-01-01|2175045|1.5|true
02410555|27804|Fruitvale|1900-01-01|2234071|2|false
02410557|27876|Fulshear|1900-01-01|2079104|2|true
02410559|27984|Gainesville|1900-01-01|2049012|1.5|true
02410560|27996|Galena Park|1900-01-01|2101115|1|false
02410561|28008|Gallatin|1900-01-01|||
02410564|28068|Galveston|1900-01-01|2084018|2|true
02410565|28080|Ganado|1900-01-01|2120023|1.5|true
02410569|28248|Garden Ridge|1900-01-01|2046024|1|false
02410572|29000|Garland|1900-01-01|2057173|1|true
02410574|29060|Garrison|1900-01-01|2174028|1|true
02410577|29168|Gatesville|1900-01-01|2050027|1.5|true
02410582|29348|George West|1900-01-01|2149011|1.5|false
02410584|29336|Georgetown|1900-01-01|2246031|2|true
02410586|29408|Gholson|1900-01-01|2161210|1.5|true
02410587|29432|Giddings|1900-01-01|2144016|1.5|true
02410590|29564|Gilmer|1900-01-01|2230011|1.5|true
02410592|29660|Gladewater|1900-01-01|2092036|1.5|true
02410595|29876|Glen Rose|1900-01-01|2213012|2|true
02410602|29840|Glenn Heights|1900-01-01|2057253|1|true
02410607|29972|Godley|1900-01-01|2126090|2|true
02410613|30044|Goldsmith|1900-01-01|2068027|1|false
02410614|30056|Goldthwaite|1900-01-01|2167018|2|true
02410615|30080|Goliad|1900-01-01|2088014|2|true
02410616|30092|Golinda|1900-01-01|2073048|1.5|false
02410618|30116|Gonzales|1900-01-01|2089022|1.5|false
02410620|30188|Goodlow|1900-01-01|2175116|1|false
02410621|30224|Goodrich|1900-01-01|2187050|1|true
02410623|30272|Gordon|1900-01-01|2182037|1.5|true
02410624|30296|Goree|1900-01-01|2138041|2|true
02410625|30308|Gorman|1900-01-01|2067037|2|true
02410627|30380|Graford|1900-01-01|2182055|1.5|true
02410628|30392|Graham|1900-01-01|2252014|1.5|true
02410629|30416|Granbury|1900-01-01|2111015|1.5|true
02410632|30464|Grand Prairie|1900-01-01|2220013|1.75|true
02410633|30476|Grand Saline|1900-01-01|2234026|2|true
02410637|30512|Grandview|1900-01-01|2126018|2|true
02410639|30548|Granger|1900-01-01|2246040|1.25|true
02410644|30584|Granite Shoals|1900-01-01|2027036|2|false
02410645|30608|Granjeno|1900-01-01|2108207|1|false
02410649|30632|Grapeland|1900-01-01|2113022|1|true
02410650|30644|Grapevine|1900-01-01|2220022|1.5|true
02410660|30920|Greenville|1900-01-01|2116029|1.5|false
02410662|31064|Gregory|1900-01-01|2205085|1.5|true
02410664|31100|Grey Forest|1900-01-01|2015110|1.25|true
02410666|31280|Groesbeck|1900-01-01|2147022|2|true
02410669|31328|Groves|1900-01-01|2123039|1.5|true
02410670|31340|Groveton|1900-01-01|2228015|2|true
02410671|31412|Gruver|1900-01-01|2098021|2|true
02410673|31592|Gun Barrel City|1900-01-01|2107057|2|true
02410676|31616|Gunter|1900-01-01|2091073|1.5|false
02410684|31820|Hale Center|1900-01-01|2095033|1.5|true
02410687|31868|Hallettsville|1900-01-01|2143017|2|true
02410688|31880|Hallsburg|1900-01-01|2161185|1|true
02410689|31904|Hallsville|1900-01-01|2102034|2|true
02410691|31928|Haltom City|1900-01-01|2220255|1.75|true
02410693|31952|Hamilton|1900-01-01|2097013|1.5|true
02410695|31964|Hamlin|1900-01-01|2127017|1.5|true
02410699|32240|Hardin|1900-01-01|2146121|1|false
02410701|32312|Harker Heights|1900-01-01|2014068|1.5|true
02410703|32372|Harlingen|1900-01-01|2031012|2|true
02410710|32576|Hart|1900-01-01|2035027|1.5|false
02410712|32696|Haskell|1900-01-01|2104014|2|true
02410713|32720|Haslet|1900-01-01|2220344|2|false
02410717|32810|Hawk Cove|1900-01-01|2116118|1|false
02410718|32816|Hawkins|1900-01-01|2250052|1.5|false
02410719|32840|Hawley|1900-01-01|2127044|2|true
02410723|32906|Hays|1900-01-01|2105086|1|false
02410728|32972|Hearne|1900-01-01|2198011|2|false
02410729|32984|Heath|1900-01-01|2199038|2|true
02410732|33044|Hedley|1900-01-01|2065020|1|true
02410733|33068|Hedwig Village|1900-01-01|2101142|1|false
02410736|33146|Helotes|1900-01-01|2015227|2|false
02410739|33188|Hemphill|1900-01-01|2202015|1.5|true
02410740|33200|Hempstead|1900-01-01|2237023|2|false
02410742|33212|Henderson|1900-01-01|2201016|2|true
02410743|33284|Henrietta|1900-01-01|2039014|2|true
02410747|33320|Hereford|1900-01-01|2059019|1.5|true
02410752|33428|Hewitt|1900-01-01|2161041|1.5|true
02410754|33548|Hico|1900-01-01|2097022|1.5|true
02410755|33560|Hidalgo|1900-01-01|2108083|2|true
02410757|33578|Hideaway|1900-01-01|||
02410758|33608|Higgins|1900-01-01|2148012|1.75|true
02410761|33794|Highland Haven|1900-01-01|2027081|2|false
02410762|33848|Highland Village|1900-01-01|2061220|1.5|false
02410764|33968|Hill Country Village|1900-01-01|2015085|2|true
02410766|34088|Hillsboro|1900-01-01|2109019|1.5|true
02410767|34148|Hilshire Village|1900-01-01|2101080|1|true
02410769|34220|Hitchcock|1900-01-01|2084036|2|true
02410776|34532|Holliday|1900-01-01|2005014|1|true
02410784|34676|Hondo|1900-01-01|2163021|1.5|true
02410785|34700|Honey Grove|1900-01-01|2074029|1.5|true
02410789|34736|Hooks|1900-01-01|2019054|1.5|true
02410793|34832|Horizon City|1900-01-01|2071068|1.5|false
02410794|34862|Horseshoe Bay|1900-01-01|2027072|2|false
02410796|35000|Houston|1900-01-01|2101017|1|true
02410797|35072|Howardwick|1900-01-01|2065039|1|true
02410799|35180|Hubbard|1900-01-01|2109055|1.5|true
02410800|35228|Hudson|1900-01-01|2003052|1.5|true
02410801|35254|Hudson Oaks|1900-01-01|2184071|1.5|false
02410803|35300|Hughes Springs|1900-01-01|2034019|1.5|true
02410806|35348|Humble|1900-01-01|2101222|1|false
02410807|35480|Hunters Creek Village|1900-01-01|2101179|1|true
02410809|35492|Huntington|1900-01-01|2003034|1.5|true
02410812|42016|Leander|1900-01-01|2246102|1|true
02410813|42028|Leary|1900-01-01|2019090|1.5|false
02410820|42388|Leon Valley|1900-01-01|2015058|1.375|true
02410821|42340|Leona|1900-01-01|2145079|1|false
02410822|42352|Leonard|1900-01-01|2074047|1.5|true
02410823|42400|Leroy|1900-01-01|2161201|1|true
02410824|42448|Levelland|1900-01-01|2110016|2|true
02410829|42508|Lewisville|1900-01-01|2061033|1.25|true
02410832|42568|Liberty|1900-01-01|2146032|1.5|false
02410833|42664|Liberty Hill|1900-01-01|2246111|1.75|false
02410837|42844|Linden|1900-01-01|2034037|2|true
02410841|42940|Lipan|1900-01-01|2111024|1|true
02410843|43012|Little Elm|1900-01-01|2061088|2|true
02410844|43024|Littlefield|1900-01-01|2140029|2|true
02410847|43096|Live Oak|1900-01-01|2015156|2|false
02410849|43120|Liverpool|1900-01-01|2020033|1|true
02410852|43144|Llano|1900-01-01|2150017|2|true
02410853|43240|Lockhart|1900-01-01|2028017|1.5|true
02410855|43354|Log Cabin|1900-01-01|2107164|2|false
02410858|43516|Lometa|1900-01-01|2141028|1.5|true
02410862|43636|Lone Oak|1900-01-01|2116083|1.5|true
02410863|43684|Lone Star|1900-01-01|2172039|1.5|false
02410870|43888|Longview|1900-01-01|2092018|1.5|true
02410873|44020|Lorena|1900-01-01|2161103|1.5|true
02410874|44032|Lorenzo|1900-01-01|2054023|1|true
02410879|44116|Los Fresnos|1900-01-01|2031085|2|true
02410880|44170|Los Ybanez|1900-01-01|2058029|1|false
02410883|44176|Lott|1900-01-01|2073020|1.5|true
02410885|44260|Lovelady|1900-01-01|2113040|1|false
02410890|44308|Lowry Crossing|1900-01-01|2043214|1.5|true
02410892|45000|Lubbock|1900-01-01|2152015|1.5|true
02410893|45012|Lucas|1900-01-01|2043143|1.5|true
02410894|45048|Lueders|1900-01-01|2127053|1|true
02410895|45072|Lufkin|1900-01-01|2003016|1.5|false
02410896|45096|Luling|1900-01-01|2028026|1.5|true
02410897|45120|Lumberton|1900-01-01|2100045|2|false
02410898|45228|Lyford|1900-01-01|2245023|2|true
02410903|45288|Lytle|1900-01-01|2007012|1.5|false
02410908|45996|Madisonville|1900-01-01|2154013|1.5|true
02410910|46056|Magnolia|1900-01-01|2170068|2|true
02410912|46224|Malakoff|1900-01-01|2107020|1.625|false
02410918|61340|Redwater|1900-01-01|2019081|1.5|false
02410922|61508|Reklaw|1900-01-01|2201052|1|false
02410924|61592|Reno|1900-01-01|2139059|1|true
02410925|61604|Reno|1900-01-01|2184062|1.5|true
02410930|61700|Rhome|1900-01-01|2249038|1.5|true
02410932|61736|Rice|1900-01-01|2175063|1.5|true
02410933|61796|Richardson|1900-01-01|2057048|1|true
02410938|61844|Richland Hills|1900-01-01|2220157|1.625|true
02410940|61892|Richmond|1900-01-01|2079042|2|false
02410942|61904|Richwood|1900-01-01|2020140|1.25|true
02410946|62108|Riesel|1900-01-01|2161158|1.25|true
02410950|62138|Rio Bravo|1900-01-01|2240028|1|false
02410952|62168|Rio Grande City|1900-01-01|2214020|2|false
02410953|62180|Rio Hondo|1900-01-01|2031067|1.5|true
02410956|62240|Rio Vista|1900-01-01|2126036|2|true
02410961|62384|River Oaks|1900-01-01|2220077|1.5|true
02410966|62408|Riverside|1900-01-01|2236033|1.5|true
02410969|62504|Roanoke|1900-01-01|2061131|1.5|true
02410970|62564|Robert Lee|1900-01-01|2041010|2|true
02410972|62588|Robinson|1900-01-01|2161149|1.5|true
02410973|62600|Robstown|1900-01-01|2178033|1.5|true
02410974|62612|Roby|1900-01-01|2076027|1|true
02410978|62672|Rockdale|1900-01-01|2166037|1|true
02410981|62804|Rockport|1900-01-01|2004015|1|true
02410982|62828|Rockwall|1900-01-01|2199029|2|false
02410988|63008|Rollingwood|1900-01-01|2227052|1.5|true
02410989|63020|Roma|1900-01-01|2214011|2|true
02410992|63140|Ropesville|1900-01-01|2110034|2|true
02410993|63176|Roscoe|1900-01-01|2177025|1.75|true
02410994|63200|Rose City|1900-01-01|2181056|1.5|true
02410995|63272|Rose Hill Acres|1900-01-01|||
02410996|63188|Rosebud|1900-01-01|2073039|1.5|true
02410999|63284|Rosenberg|1900-01-01|2079015|2|true
02411002|63380|Ross|1900-01-01|2161194|1|true
02411004|63464|Rotan|1900-01-01|2076018|2|true
02411005|63500|Round Rock|1900-01-01|2246022|2|true
02411007|63572|Rowlett|1900-01-01|2057235|1|true
02411008|63584|Roxton|1900-01-01|2139040|1|true
02411012|63668|Royse City|1900-01-01|2199010|2|true
02411015|63782|Runaway Bay|1900-01-01|2249109|1.5|false
02411017|63848|Rusk|1900-01-01|2037034|1.5|true
02411018|64004|Sabinal|1900-01-01|2232028|1|true
02411019|64064|Sachse|1900-01-01|2057191|1.75|false
02411022|46440|Manor|1900-01-01|2227034|1|true
02411023|46452|Mansfield|1900-01-01|2220120|2|true
02411026|46500|Manvel|1900-01-01|2020186|1.5|true
02411030|46584|Marble Falls|1900-01-01|2027018|2|true
02411031|46620|Marfa|1900-01-01|2189012|1.75|true
02411036|46692|Marion|1900-01-01|2094043|1.5|true
02411037|46740|Marlin|1900-01-01|2073011|1.5|true
02411039|46752|Marquez|1900-01-01|2145060|1.5|true
02411041|46776|Marshall|1900-01-01|2102016|2|true
02411043|46824|Mart|1900-01-01|2161078|1|true
02411044|46848|Martindale|1900-01-01|2028035|1.25|false
02411048|46968|Mason|1900-01-01|2157010|1|true
02411049|47040|Mathis|1900-01-01|2205067|2|true
02411051|47088|Maud|1900-01-01|2019036|1.5|true
02411053|47268|Maypearl|1900-01-01|2070087|2|true
02411057|45384|McAllen|1900-01-01|2108056|2|true
02411059|45432|McCamey|1900-01-01|2231029|2|true
02411063|45672|McGregor|1900-01-01|2161112|1.5|true
02411064|45744|McKinney|1900-01-01|2043045|2|true
02411066|47330|Meadowlakes|1900-01-01|||
02411067|47337|Meadows Place|1900-01-01|2079168|2|false
02411073|47496|Melissa|1900-01-01|2043170|1.5|true
02411074|47616|Memphis|1900-01-01|2096014|2|true
02411076|47628|Menard|1900-01-01|2164011|1.5|true
02411081|47700|Mercedes|1900-01-01|2108038|2|true
02411084|47760|Meridian|1900-01-01|2018028|1.5|true
02411086|47832|Mertzon|1900-01-01|2118018|1|true
02411090|47892|Mesquite|1900-01-01|2057039|2|true
02411092|47916|Mexia|1900-01-01|2147013|2|true
02411094|47988|Miami|1900-01-01|2197012|2|true
02411096|48072|Midland|1900-01-01|2165010|1.25|true
02411097|48096|Midlothian|1900-01-01|2070050|2|true
02411100|48180|Midway|1900-01-01|2154022|1.5|false
02411103|48336|Milano|1900-01-01|2166055|1.5|false
02411104|48396|Miles|1900-01-01|2200026|1.5|true
02411118|48648|Mineola|1900-01-01|2250016|1.5|true
02411119|48684|Mineral Wells|1900-01-01|2182019|1.5|true
02411120|48720|Mingus|1900-01-01|2182046|1|true
02411122|48768|Mission|1900-01-01|2108065|2|true
02411125|48804|Missouri City|1900-01-01|2079079|1|true
02411128|48852|Mobeetie|1900-01-01|2242035|1|true
02411129|48858|Mobile City|1900-01-01|2199056|1.5|false
02411133|48936|Monahans|1900-01-01|2238013|2|false
02411139|49068|Mont Belvieu|1900-01-01|2036053|1.5|false
02411148|49128|Montgomery|1900-01-01|2170040|2|true
02411153|49200|Moody|1900-01-01|2161087|1.5|false
02411156|49272|Moore Station|1900-01-01|||
02411158|49320|Moran|1900-01-01|2209018|1|true
02411160|49356|Morgan|1900-01-01|2018064|1|true
02411163|49380|Morgan's Point|1900-01-01|2101231|1.5|true
02411164|49392|Morgan's Point Resort|1900-01-01|2014086|1.5|true
02411170|49464|Morton|1900-01-01|2040020|2|false
02411177|49692|Mount Calm|1900-01-01|2109144|1|false
02411178|49728|Mount Enterprise|1900-01-01|2201043|2|true
02411179|49800|Mount Pleasant|1900-01-01|2225018|1.5|true
02411184|49600|Mountain City|1900-01-01|2105102|1|false
02411191|49932|Muenster|1900-01-01|2049021|1.5|true
02411193|49968|Muleshoe|1900-01-01|2009010|1.5|true
02411195|50040|Munday|1900-01-01|2138023|2|true
02411196|50076|Murchison|1900-01-01|2107119|2|true
02411197|50100|Murphy|1900-01-01|2043161|1.75|false
02411203|50200|Mustang Ridge|1900-01-01|2227178|1|false
02411207|50256|Nacogdoches|1900-01-01|2174019|1|true
02411211|50316|Naples|1900-01-01|2172020|1.25|true
02411213|50352|Nash|1900-01-01|2019063|1.5|true
02411214|50376|Nassau Bay|1900-01-01|2101204|1.75|true
02411215|50400|Natalia|1900-01-01|2163049|1|true
02411217|50472|Navasota|1900-01-01|2093017|1.5|true
02411218|50496|Nazareth|1900-01-01|2035036|1.5|true
02411219|50580|Nederland|1900-01-01|2123048|1.5|true
02411221|50628|Needville|1900-01-01|2079024|2|false
02411224|50760|Nevada|1900-01-01|2043250|2|false
02411226|50796|New Berlin|1900-01-01|2094052|1.5|true
02411227|50808|New Boston|1900-01-01|2019045|1.5|true
02411228|50820|New Braunfels|1900-01-01|2046015|1.5|true
02411229|50876|New Chapel Hill|1900-01-01|2212086|1|true
02411231|50920|New Fairview|1900-01-01|2249127|1.5|false
02411232|51012|New Home|1900-01-01|||
02411233|51168|New London|1900-01-01|||
02411236|51336|New Summerfield|1900-01-01|2037052|1.5|false
02411237|51396|New Waverly|1900-01-01|2236024|1.5|true
02411239|50772|Newark|1900-01-01|2249047|1|false
02411242|50868|Newcastle|1900-01-01|2252032|1.5|true
02411251|51372|Newton|1900-01-01|2176017|2|true
02411256|51492|Niederwald|1900-01-01|2105077|1|false
02411257|51588|Nixon|1900-01-01|2089013|1.5|true
02411259|51648|Nocona|1900-01-01|2169016|2|true
02411261|51708|Nolanville|1900-01-01|2014095|1.5|true
02411262|51720|Nome|1900-01-01|2123100|1.5|false
02411264|51756|Noonday|1900-01-01|2212095|1|false
02411266|51792|Nordheim|1900-01-01|2062023|1|true
02411272|51984|North Cleveland|1900-01-01|2146050|1|true
02411278|52356|North Richland Hills|1900-01-01|2220184|1.5|true
02411284|52668|Novice|1900-01-01|2042046|2|false
02411288|53115|Oak Leaf|1900-01-01|2070158|1.75|false
02411289|53130|Oak Point|1900-01-01|2061328|1.75|false
02411290|53190|Oak Ridge North|1900-01-01|2170102|2|false
02411299|53304|O'Brien|1900-01-01|2104050|1|true
02411302|53376|Odem|1900-01-01|2205058|2|true
02411303|53388|Odessa|1900-01-01|2068018|1.25|true
02411304|53436|O'Donnell|1900-01-01|2153023|1|true
02411306|53520|Oglesby|1900-01-01|2050036|1|true
02411313|53824|Old River-Winfree|1900-01-01|2036044|1.5|false
02411315|53988|Olmos Park|1900-01-01|2015067|1.5|false
02411316|54000|Olney|1900-01-01|2252023|1.5|true
02411317|54012|Olton|1900-01-01|2140047|2|true
02411319|54024|Omaha|1900-01-01|2172048|1.5|true
02411321|54048|Onalaska|1900-01-01|2187032|1.5|true
02411326|54132|Orange|1900-01-01|2181029|1.5|true
02411328|54168|Orange Grove|1900-01-01|2125019|1.5|true
02411330|54192|Orchard|1900-01-01|2079097|1.75|true
02411331|54216|Ore City|1900-01-01|2230020|1.5|true
02411343|54432|Overton|1900-01-01|2201025|1.5|true
02411344|54444|Ovilla|1900-01-01|2070103|1.75|true
02411348|54528|Oyster Creek|1900-01-01|2020159|1.5|true
02411354|54684|Palacios|1900-01-01|2158019|2|true
02411355|54708|Palestine|1900-01-01|2001018|1.5|true
02411358|54798|Palm Valley|1900-01-01|2031147|2|false
02411360|54780|Palmhurst|1900-01-01|2108225|1.5|false
02411361|54804|Palmview|1900-01-01|2108163|1.5|false
02411365|54912|Pampa|1900-01-01|2090010|2|true
02411367|55008|Panorama Village|1900-01-01|2170139|2|false
02411368|55056|Paradise|1900-01-01|2249118|1.5|false
02411371|55080|Paris|1900-01-01|2139013|1.5|true
02411374|55152|Parker|1900-01-01|2043223|2|false
02411380|56000|Pasadena|1900-01-01|2101035|1.5|false
02411384|56108|Pattison|1900-01-01|2237050|2|true
02411385|56156|Patton Village|1900-01-01|2170077|1|true
02411392|56348|Pearland|1900-01-01|2020024|1.5|true
02411393|56384|Pearsall|1900-01-01|2082029|1.5|true
02411394|56468|Pecan Gap|1900-01-01|2060025|1|true
02411395|56485|Pecan Hill|1900-01-01|2070167|1|false
02411397|73493|Town of Pecos|1900-01-01|2195014|1.5|true
02411398|56640|Pelican Bay|1900-01-01|2220353|1|false
02411400|56696|Penitas|1900-01-01|2108190|1.5|false
02411406|56912|Perryton|1900-01-01|2179014|2|true
02411408|56996|Petersburg|1900-01-01|2095042|1.5|true
02411409|57044|Petrolia|1900-01-01|2039032|1|true
02411410|57056|Petronila|1900-01-01|2178079|1|false
02411411|57176|Pflugerville|1900-01-01|2227043|1.5|true
02411412|57200|Pharr|1900-01-01|2108127|2|true
02411421|57476|Pilot Point|1900-01-01|2061042|1.5|true
02411423|57524|Pine Forest|1900-01-01|2181074|1.5|false
02411425|57608|Pinehurst|1900-01-01|2181065|1.5|true
02411426|57644|Pineland|1900-01-01|2202024|1|true
02411427|57800|Piney Point Village|1900-01-01|2101295|1|false
02411431|57908|Pittsburg|1900-01-01|2032011|1.5|true
02411436|57980|Plainview|1900-01-01|2095015|1.5|true
02411437|58016|Plano|1900-01-01|2043018|1|true
02411442|58280|Pleasanton|1900-01-01|2007049|1.5|true
02411444|58448|Plum Grove|1900-01-01|2146041|1|true
02411448|58532|Point|1900-01-01|2190028|1.5|true
02411450|58556|Point Blank|1900-01-01|2204031|1|false
02411451|58568|Point Comfort|1900-01-01|2029034|1|false
02411460|58808|Port Aransas|1900-01-01|2178024|1.5|true
02411461|58820|Port Arthur|1900-01-01|2123020|1.5|true
02411463|58892|Port Isabel|1900-01-01|2031058|2|true
02411464|58916|Port Lavaca|1900-01-01|2029025|1.5|true
02411465|58940|Port Neches|1900-01-01|2123075|1.5|true
02411472|58904|Portland|1900-01-01|2205076|2|true
02411474|59012|Post|1900-01-01|2085017|2|false
02411477|59084|Poteet|1900-01-01|2007021|1.5|true
02411485|59336|Prairie View|1900-01-01|2237041|1.5|false
02411486|59384|Premont|1900-01-01|2125037|1.5|true
02411489|59396|Presidio|1900-01-01|2189021|1.5|false
02411493|59576|Princeton|1900-01-01|2043081|2|true
02411495|59636|Progreso|1900-01-01|2108181|2|false
02411496|59642|Progreso Lakes|1900-01-01|2108154|1.5|false
02411505|60044|Quanah|1900-01-01|2099011|1.5|true
02411506|60080|Queen City|1900-01-01|2034064|1.75|true
02411508|60140|Quinlan|1900-01-01|2116065|1.5|true
02411509|60176|Quitaque|1900-01-01|2023012|2|true
02411510|60188|Quitman|1900-01-01|2250034|1.5|true
02411512|60356|Ralls|1900-01-01|2054032|1.5|true
02411519|60632|Ranger|1900-01-01|2067028|2|true
02411520|60668|Rankin|1900-01-01|2231010|2|true
02411523|60752|Ravenna|1900-01-01|2074118|1|false
02411526|60836|Raymondville|1900-01-01|2245014|2|true
02411528|61172|Red Lick|1900-01-01|||
02411530|61196|Red Oak|1900-01-01|2070078|2|true
02411537|39004|Kermit|1900-01-01|2248011|1|true
02411538|39040|Kerrville|1900-01-01|2133019|1.5|true
02411541|39124|Kilgore|1900-01-01|2092027|1.5|true
02411542|39148|Killeen|1900-01-01|2014022|1.5|true
02411549|39352|Kingsville|1900-01-01|2137015|1.5|true
02411550|39448|Kirby|1900-01-01|2015101|1.25|true
02411551|39460|Kirbyville|1900-01-01|2121013|2|true
02411558|39868|Kountze|1900-01-01|2100027|2|true
02411560|39904|Kress|1900-01-01|2219034|1|false
02411561|39916|Krugerville|1900-01-01|2061159|2|true
02411562|39928|Krum|1900-01-01|2061140|1.75|true
02411564|39952|Kyle|1900-01-01|2105013|1.5|true
02411567|40204|La Feria|1900-01-01|2031049|2|true
02411569|40276|La Grange|1900-01-01|2075019|1.5|true
02411570|40288|La Grulla|1900-01-01|2214066|2|false
02411573|40384|La Joya|1900-01-01|2108145|2|true
02411575|41116|La Marque|1900-01-01|2084045|2|true
02411580|41440|La Porte|1900-01-01|2101099|1.75|false
02411585|41764|La Vernia|1900-01-01|2247012|1.5|true
02411586|41788|La Villa|1900-01-01|2108118|2|true
02411587|41848|La Ward|1900-01-01|2120032|1|false
02411589|40108|LaCoste|1900-01-01|2163058|1.5|true
02411590|40168|Lacy-Lakeview|1900-01-01|2161096|1.5|true
02411594|40264|Lago Vista|1900-01-01|2227123|1|false
02411599|40450|Lake Bridgeport|1900-01-01|2249092|1.5|true
02411600|40516|Lake Dallas|1900-01-01|2061015|2|true
02411605|40588|Lake Jackson|1900-01-01|2020097|1.5|true
02411608|41056|Lake Worth|1900-01-01|2220040|1.75|true
02411610|40696|Lakeport|1900-01-01|2092072|1.5|false
02411612|40984|Lakeway|1900-01-01|2227061|1.75|true
02411616|41050|Lakewood Village|1900-01-01|2061346|1.5|false
02411618|41164|Lamesa|1900-01-01|2058010|1.5|true
02411619|41188|Lampasas|1900-01-01|2141019|1.5|true
02411621|41212|Lancaster|1900-01-01|2057020|2|true
02411626|41464|Laredo|1900-01-01|2240019|1.25|true
02411632|41644|Latexo|1900-01-01|2113059|1|false
02411636|41800|Lavon|1900-01-01|2043269|2|false
02411642|41980|League City|1900-01-01|2084063|2|false
02411643|42004|Leakey|1900-01-01|2193025|1.5|false
02411650|04408|Aspermont|1900-01-01|2217018|2|true
02411656|05072|Avery|1900-01-01|2194024|1|true
02411657|05084|Avinger|1900-01-01|2034046|2|true
02411664|05768|Bartonville|1900-01-01|2061211|1.75|false
02411668|06104|Bayside|1900-01-01|2196031|2|false
02411669|06140|Bayview|1900-01-01|2031183|1|false
02411675|07420|Bells|1900-01-01|2091064|2|true
02411680|07852|Berryville|1900-01-01|2107128|1|false
02411688|08224|Big Sandy|1900-01-01|2230039|1.25|true
02411693|08398|Bishop Hills|1900-01-01|||
02411697|08596|Blanket|1900-01-01|2025047|2|true
02411698|08752|Bloomburg|1900-01-01|2034073|1|true
02411699|08788|Blooming Grove|1900-01-01|2175036|1|false
02411702|09004|Blum|1900-01-01|2109082|1|true
02411708|09448|Booker|1900-01-01|2148021|1.5|true
02411715|09748|Boyd|1900-01-01|2249029|1|true
02411727|10384|Broaddus|1900-01-01|2203023|1|true
02411732|10528|Bronte|1900-01-01|2041029|2|true
02411737|11020|Buckholts|1900-01-01|2166046|1|true
02411741|11128|Buffalo Gap|1900-01-01|2221067|2|false
02411742|11212|Bullard|1900-01-01|2212059|1.5|true
02411748|11536|Burton|1900-01-01|2239021|1.5|false
02411752|64088|Sadler|1900-01-01|2091153|1|false
02411754|64112|Saginaw|1900-01-01|2220139|1.625|true
02411760|64184|Saint Jo|1900-01-01|2169025|2|true
02411773|64472|San Angelo|1900-01-01|2226017|1.5|true
02411774|65000|San Antonio|1900-01-01|2015012|1.125|false
02411775|65024|San Augustine|1900-01-01|2203014|1.5|true
02411776|65036|San Benito|1900-01-01|2031021|2|true
02411783|65180|San Diego|1900-01-01|2066029|1.5|true
02411791|65516|San Juan|1900-01-01|2108109|2|true
02411798|65600|San Marcos|1900-01-01|2105022|1.5|true
02411802|65612|San Patricio|1900-01-01|||
02411803|65636|San Perlita|1900-01-01|||
02411812|65408|Sanger|1900-01-01|2061079|2|true
02411813|65660|Sansom Park|1900-01-01|2220068|1.5|true
02411817|65690|Santa Clara|1900-01-01|2094098|1|false
02411822|65726|Santa Fe|1900-01-01|2084116|2|true
02411835|66008|Savoy|1900-01-01|2074083|1.5|true
02411838|66128|Schertz|1900-01-01|2094025|1.5|true
02411839|66188|Schulenburg|1900-01-01|2075028|1.5|false
02411842|66284|Scotland|1900-01-01|2005032|1.5|false
02411846|66332|Scottsville|1900-01-01|2102043|1|false
02411847|66392|Seabrook|1900-01-01|2101197|1.5|true
02411848|66416|Seadrift|1900-01-01|2029016|1.5|true
02411849|66428|Seagoville|1900-01-01|2057208|2|true
02411850|66440|Seagraves|1900-01-01|2083028|2|true
02411852|66464|Sealy|1900-01-01|2008011|1.5|true
02411860|66644|Seguin|1900-01-01|2094016|1.5|true
02411864|66704|Selma|1900-01-01|2015174|1.5|true
02411866|66764|Seminole|1900-01-01|2083019|2|true
02411869|66884|Seven Oaks|1900-01-01|2187041|1|true
02411870|66908|Seven Points|1900-01-01|2107048|2|true
02411871|66968|Seymour|1900-01-01|2012015|1|true
02411874|67136|Shallowater|1900-01-01|2152079|1.5|false
02411875|67160|Shamrock|1900-01-01|2242026|1.75|true
02411878|67268|Shavano Park|1900-01-01|2015209|1.25|false
02411883|67400|Shenandoah|1900-01-01|2170095|1.5|true
02411884|67424|Shepherd|1900-01-01|2204013|1.5|true
02411888|67496|Sherman|1900-01-01|2091028|2|true
02411891|67640|Shiner|1900-01-01|2143044|2|false
02411892|67688|Shoreacres|1900-01-01|||
02411901|67832|Silsbee|1900-01-01|2100018|2|true
02411903|67904|Silverton|1900-01-01|2023021|1.75|true
02411905|67964|Simonton|1900-01-01|2079122|2|false
02411906|68036|Sinton|1900-01-01|2205049|2|true
02411908|68180|Slaton|1900-01-01|2152024|1.5|true
02411910|68300|Smiley|1900-01-01|2089031|1|true
02411912|68456|Smithville|1900-01-01|2011034|1.5|true
02411914|68576|Snook|1900-01-01|2026037|1.5|true
02411917|68624|Snyder|1900-01-01|2208019|1.5|false
02411920|68636|Socorro|1900-01-01|2071059|1|false
02411926|68708|Somerset|1900-01-01|2015165|2|true
02411928|68720|Somerville|1900-01-01|2026028|1.5|true
02411931|68756|Sonora|1900-01-01|2218017|2|false
02411932|68828|Sour Lake|1900-01-01|2100036|2|true
02411936|69020|South Houston|1900-01-01|2101188|1.75|true
02411945|69032|Southlake|1900-01-01|2220273|1.875|true
02411946|69104|Southmayd|1900-01-01|2091144|2|false
02411947|69272|Southside Place|1900-01-01|2101062|1|true
02411950|69476|Spearman|1900-01-01|2098012|2|true
02411954|69548|Splendora|1900-01-01|2170059|1|false
02411955|69560|Spofford|1900-01-01|||
02411960|69830|Spring Valley Village|1900-01-01|2101071|1|true
02411962|69800|Springtown|1900-01-01|2184017|1.5|true
02411964|69848|Spur|1900-01-01|2063013|1.5|false
02411965|69908|Stafford|1900-01-01|2079033|2|true
02411966|69980|Stamford|1900-01-01|2127035|2|true
02411970|70040|Stanton|1900-01-01|2156011|1.75|true
02411973|70076|Star Harbor|1900-01-01|||
02411977|70208|Stephenville|1900-01-01|2072021|1.5|true
02411979|70232|Sterling City|1900-01-01|2216019|2|true
02411984|70340|Stinnett|1900-01-01|2117046|2|true
02411986|70376|Stockdale|1900-01-01|2247021|1.5|true
02411988|70544|Stratford|1900-01-01|2211014|1.5|true
02411989|70580|Strawn|1900-01-01|2182028|1.5|true
02411992|70772|Sudan|1900-01-01|2140056|2|true
02411994|70808|Sugar Land|1900-01-01|2079051|2|true
02411996|70868|Sullivan City|1900-01-01|2108216|1|false
02411998|70904|Sulphur Springs|1900-01-01|2112014|1.5|true
02412004|71356|Sun Valley|1900-01-01|2139077|1|false
02412005|71060|Sundown|1900-01-01|2110043|2|true
02412010|71180|Sunray|1900-01-01|2171021|2|true
02412011|71228|Sunrise Beach Village|1900-01-01|2150026|2|false
02412014|71324|Sunset Valley|1900-01-01|2227070|1.875|false
02412015|71384|Surfside Beach|1900-01-01|2020168|1.5|true
02412021|71492|Sweeny|1900-01-01|2020122|1.375|true
02412023|71540|Sweetwater|1900-01-01|2177016|1.5|true
02412027|71684|Taft|1900-01-01|2205030|1.75|true
02412029|71708|Tahoka|1900-01-01|2153014|1.5|true
02412030|71732|Talco|1900-01-01|2225027|1|true
02412032|71756|Talty|1900-01-01|2129113|2|false
02412034|71924|Tatum|1900-01-01|2201034|1.5|true
02412035|71948|Taylor|1900-01-01|2246013|2|true
02412036|71960|Taylor Lake Village|1900-01-01|2101277|1|false
02412037|71966|Taylor Landing|1900-01-01|||
02412039|72020|Teague|1900-01-01|2081020|2|true
02412046|72176|Temple|1900-01-01|2014013|1.5|true
02412050|72284|Terrell|1900-01-01|2129042|2|true
02412051|72296|Terrell Hills|1900-01-01|2015076|1.25|true
02412054|72368|Texarkana|1900-01-01|2019018|1.5|true
02412055|72392|Texas City|1900-01-01|2084090|2|false
02412056|72464|Texhoma|1900-01-01|||
02412058|72530|The Colony|1900-01-01|2061195|2|true
02412063|72776|Thorndale|1900-01-01|2166019|1.5|true
02412066|72824|Thrall|1900-01-01|2246068|1.25|true
02412068|72872|Three Rivers|1900-01-01|2149020|1.5|false
02412071|73076|Timpson|1900-01-01|2210015|1.5|true
02412073|73196|Toco|1900-01-01|2139031|1|false
02412074|73224|Todd Mission|1900-01-01|2093026|1.5|false
02412075|73268|Tolar|1900-01-01|2111033|1.5|false
02412079|73328|Tom Bean|1900-01-01|2091108|2|true
02412080|73316|Tomball|1900-01-01|2101106|2|false
02412085|73352|Tool|1900-01-01|2107084|2|true
02412092|73592|Trenton|1900-01-01|2074010|1.5|true
02412095|73652|Trinidad|1900-01-01|2107039|1.75|true
02412096|73664|Trinity|1900-01-01|2228024|2|true
02412097|73724|Troup|1900-01-01|2212031|1.5|false
02412100|73748|Troy|1900-01-01|2014077|1.5|true
02412109|73868|Tulia|1900-01-01|2219016|1.5|false
02412113|73964|Turkey|1900-01-01|2096041|2|true
02412116|74048|Tuscola|1900-01-01|2221076|1.25|false
02412121|74132|Tye|1900-01-01|2221049|2|true
02412122|74144|Tyler|1900-01-01|2212013|1.5|true
02412124|74216|Uhland|1900-01-01|2105068|1.5|false
02412128|74240|Uncertain|1900-01-01|2102052|2|false
02412132|74312|Union Grove|1900-01-01|2230066|1|false
02412134|74408|Universal City|1900-01-01|2015129|2|false
02412135|74492|University Park|1900-01-01|2057075|1|true
02412138|74588|Uvalde|1900-01-01|2232019|1|true
02412143|74732|Valley Mills|1900-01-01|2018037|1|true
02412144|74912|Van|1900-01-01|2234053|2|false
02412145|74924|Van Alstyne|1900-01-01|2091037|2|true
02412147|75188|Vega|1900-01-01|2180011|1.5|true
02412151|75308|Vernon|1900-01-01|2244015|1.5|true
02412155|75428|Victoria|1900-01-01|2235016|1.5|true
02412157|75476|Vidor|1900-01-01|2181010|1.5|true
02412162|76000|Waco|1900-01-01|2161023|1.5|true
02412163|76024|Waelder|1900-01-01|2089040|1.5|true
02412166|76096|Wake Village|1900-01-01|2019072|1.5|true
02412170|76228|Waller|1900-01-01|2237032|2|true
02412171|76240|Wallis|1900-01-01|2008048|1.5|true
02412175|76348|Walnut Springs|1900-01-01|2018046|1|true
02412183|76576|Warren City|1900-01-01|2092081|1|false
02412190|76636|Waskom|1900-01-01|2102025|2|true
02412191|76672|Watauga|1900-01-01|2220282|1.5|true
02412196|76816|Waxahachie|1900-01-01|2070014|2|true
02412199|76864|Weatherford|1900-01-01|2184026|1.5|true
02412200|76948|Webster|1900-01-01|2101124|2|false
02412202|77020|Weimar|1900-01-01|2045025|1.5|false
02412203|77044|Weinert|1900-01-01|2104023|1|true
02412205|77056|Weir|1900-01-01|2246148|1|false
02412207|77152|Wellington|1900-01-01|2044017|2|true
02412209|77164|Wellman|1900-01-01|2223038|1|false
02412215|77272|Weslaco|1900-01-01|2108029|2|true
02412216|77332|West|1900-01-01|2161014|1.5|true
02412218|77416|West Columbia|1900-01-01|2020060|1.5|true
02412223|77632|West Lake Hills|1900-01-01|2227025|1.5|false
02412225|77752|West Orange|1900-01-01|2181038|1.5|true
02412229|77896|West Tawakoni|1900-01-01|2116074|1.5|true
02412230|77956|West University Place|1900-01-01|2101044|1|true
02412233|77380|Westbrook|1900-01-01|2168035|1|false
02412242|77740|Weston|1900-01-01|2043189|1.5|false
02412244|78076|Westworth Village|1900-01-01|2220326|1.5|false
02412247|78136|Wharton|1900-01-01|2241018|1.5|true
02412251|78208|Wheeler|1900-01-01|2242017|1.75|true
02412253|78436|White Oak|1900-01-01|2092054|1.5|false
02412255|78544|White Settlement|1900-01-01|2220193|1.5|true
02412258|78388|Whitehouse|1900-01-01|2212040|1.5|false
02412259|78532|Whitesboro|1900-01-01|2091082|2|true
02412261|79000|Wichita Falls|1900-01-01|2243016|2|true
02412269|79408|Willis|1900-01-01|2170031|2|true
02412271|79492|Willow Park|1900-01-01|2184044|1.5|true
02412273|79564|Wills Point|1900-01-01|2234017|2|true
02412274|79576|Wilmer|1900-01-01|2057164|2|false
02412276|79612|Wilson|1900-01-01|2153032|1|true
02412278|79624|Wimberley|1900-01-01|2105095|1|false
02412280|79672|Windcrest|1900-01-01|2015094|1.75|false
02412281|79720|Winfield|1900-01-01|2225036|1.25|true
02412282|79768|Wink|1900-01-01|2248020|1|false
02412285|79816|Winnsboro|1900-01-01|2250025|1.5|true
02412289|79876|Winters|1900-01-01|2200035|1.5|true
02412290|79919|Wixon Valley|1900-01-01|2021032|1.5|false
02412292|79948|Wolfe City|1900-01-01|2116038|1.5|true
02412293|79972|Wolfforth|1900-01-01|2152051|1.5|true
02412295|80044|Woodbranch|1900-01-01|||
02412297|80058|Woodcreek|1900-01-01|2105059|1|false
02412306|80224|Woodway|1900-01-01|2161069|1.5|true
02412311|80356|Wylie|1900-01-01|2043116|2|true
02412319|80560|Yoakum|1900-01-01|2143035|2|true
02412322|80584|Yorktown|1900-01-01|2062014|2|true
02412330|80728|Zavalla|1900-01-01|2003043|1.5|true
02412335|01240|Addison|1900-01-01|2057217|1|true
02412341|01636|Alba|1900-01-01|2250043|1.5|true
02412351|02044|Alma|1900-01-01|2070112|2|true
02412356|02188|Alto|1900-01-01|2037016|1.5|true
02412358|02284|Alvord|1900-01-01|2249083|1.5|true
02412364|03336|Annetta|1900-01-01|2184099|1.25|false
02412365|03340|Annetta North|1900-01-01|2184124|1.5|false
02412366|03342|Annetta South|1900-01-01|2184115|1|false
02412367|03360|Annona|1900-01-01|2194042|1|true
02412368|03432|Anthony|1900-01-01|2071022|1|false
02412383|17564|Crawford|1900-01-01|2161121|1.5|true
02412390|17816|Cross Plains|1900-01-01|2030031|2|true
02412391|17852|Cross Roads|1900-01-01|2061284|1.75|false
02412392|17917|Cross Timber|1900-01-01|2126116|2|false
02412396|18152|Cuney|1900-01-01|2037061|1.5|false
02412399|18260|Cut and Shoot|1900-01-01|2170086|1.5|true
02412406|19288|Darrouzett|1900-01-01|2148030|2|true
02412409|19420|Dawson|1900-01-01|2175054|1.25|true
02412419|19984|Denver City|1900-01-01|2251024|2|false
02412421|20128|Detroit|1900-01-01|2194051|1.5|true
02412433|20540|DISH|1900-01-01|2061364|2|false
02412436|20680|Dodd City|1900-01-01|2074092|1|false
02412437|20716|Dodson|1900-01-01|||
02412440|20848|Domino|1900-01-01|2034055|2|false
02412441|20932|Dorchester|1900-01-01|2091171|2|false
02412442|21028|Double Oak|1900-01-01|2061248|2|false
02412445|21112|Douglassville|1900-01-01|2034082|0.25|false
02412465|22588|Edgecliff Village|1900-01-01|2220308|1|true
02412468|22612|Edgewood|1900-01-01|2234035|2|true
02412469|22708|Edmonson|1900-01-01|2095051|1|false
02412476|23140|Elkhart|1900-01-01|2001036|1.25|true
02412484|24168|Emhouse|1900-01-01|2175161|1|false
02412487|24228|Enchanted Oaks|1900-01-01|||
02412490|58400|Pleasant Valley|1900-01-01|2243052|1|false
02412496|58664|Ponder|1900-01-01|2061239|1.75|false
02412501|59065|Post Oak Bend|1900-01-01|2129104|2|false
02412502|59096|Poth|1900-01-01|2247049|2|true
02412503|59132|Pottsboro|1900-01-01|2091117|2|true
02412504|59168|Powell|1900-01-01|||
02412505|59192|Poynor|1900-01-01|2107137|1|true
02412508|59540|Primera|1900-01-01|2031129|2|true
02412510|59696|Prosper|1900-01-01|2043125|1.5|true
02412513|59984|Putnam|1900-01-01|2030040|1|true
02412514|59996|Pyote|1900-01-01|2238059|1|false
02412519|60164|Quintana|1900-01-01|2020195|1|false
02412526|60544|Rancho Viejo|1900-01-01|2031138|1|false
02412529|60672|Ransom Canyon|1900-01-01|2152088|0.5|false
02412541|61436|Refugio|1900-01-01|2196013|2|true
02412544|61616|Retreat|1900-01-01|||
02412548|61820|Richland|1900-01-01|2175072|1.25|true
02412549|61880|Richland Springs|1900-01-01|2206020|1.25|false
02412555|62252|Rising Star|1900-01-01|2067055|1.75|false
02412558|62528|Roaring Springs|1900-01-01|2173029|2|true
02412559|62636|Rochester|1900-01-01|2104032|1|true
02412563|62816|Rocksprings|1900-01-01|2069017|1.75|false
02412567|62870|Rocky Mound|1900-01-01|2032020|1|false
02412570|62924|Rogers|1900-01-01|2014059|1.25|false
02412573|63044|Roman Forest|1900-01-01|||
02412580|63476|Round Mountain|1900-01-01|2016039|1|false
02412581|63524|Round Top|1900-01-01|2075064|1.5|true
02412582|63752|Rule|1900-01-01|2104041|2|true
02412583|63788|Runge|1900-01-01|2128034|1.5|true
02412593|64172|St. Hedwig|1900-01-01|2015218|1.5|false
02412597|64220|St. Paul|1900-01-01|2043232|2|false
02412602|24636|Estelline|1900-01-01|2096023|2|false
02412607|24864|Evant|1900-01-01|2097031|1.25|true
02412617|25224|Fairview|1900-01-01|2043027|2|true
02412629|26028|Flatonia|1900-01-01|2075046|1.5|false
02412634|26232|Flower Mound|1900-01-01|2061177|1.5|true
02412653|27300|Frankston|1900-01-01|2001027|1.5|true
02412664|27888|Fulton|1900-01-01|2004024|1|false
02412670|29036|Garrett|1900-01-01|2070130|2|false
02412672|29108|Gary City|1900-01-01|2183045|2|false
02412703|30440|Grandfalls|1900-01-01|2238022|2|true
02412711|31292|Groom|1900-01-01|2033038|2|true
02412715|31628|Gustine|1900-01-01|2047032|1|true
02412717|31715|Hackberry|1900-01-01|2061257|1|false
02412726|32156|Happy|1900-01-01|2219025|1|true
02412742|33020|Hebron|1900-01-01|2061337|0.5|false
02412749|33476|Hickory Creek|1900-01-01|2061186|2|true
02412750|33824|Highland Park|1900-01-01|2057146|1|true
02412761|34502|Holiday Lakes|1900-01-01|2020202|1|false
02412762|34508|Holland|1900-01-01|2014031|1|true
02412765|34628|Hollywood Park|1900-01-01|2015138|2|false
02412773|35084|Howe|1900-01-01|2091055|2|true
02412789|35816|Impact|1900-01-01|2221058|1|false
02412792|35918|Indian Lake|1900-01-01|||
02412797|37072|Italy|1900-01-01|2070096|2|true
02412823|38788|Kemp|1900-01-01|2129033|1.75|true
02412826|38872|Kenefick|1900-01-01|2146103|1.5|false
02412841|39520|Kirvin|1900-01-01|||
02412844|39700|Knox City|1900-01-01|2138014|2|true
02412846|39844|Kosse|1900-01-01|2147059|2|true
02412850|39940|Kurten|1900-01-01|2021041|1|false
02412858|40180|Ladonia|1900-01-01|2074056|1|true
02412859|40336|Laguna Vista|1900-01-01|2031110|1.5|true
02412864|40472|Lake City|1900-01-01|||
02412866|40738|Lakeside|1900-01-01|||
02412867|40744|Lakeside|1900-01-01|2220175|1.75|true
02412868|40756|Lakeside City|1900-01-01|2005069|1|true
02412871|40888|Lakeview|1900-01-01|2096032|1|true
02412882|41872|Lawn|1900-01-01|2221085|1|false
02412888|42148|Lefors|1900-01-01|2090038|1|true
02412893|42532|Lexington|1900-01-01|2144025|1.5|true
02412900|42820|Lindale|1900-01-01|2212022|1.5|true
02412901|42868|Lindsay|1900-01-01|2049030|1.5|true
02412903|43132|Livingston|1900-01-01|2187014|1.5|true
02412906|43252|Lockney|1900-01-01|2077017|1.5|true
02412915|43996|Loraine|1900-01-01|2168026|1.5|true
02412918|44128|Los Indios|1900-01-01|2031174|1.75|false
02412931|45324|Mabank|1900-01-01|2129015|2|true
02412934|46260|Malone|1900-01-01|2109037|1|true
02412956|46668|Marietta|1900-01-01|||
02412962|47004|Matador|1900-01-01|2173010|2|true
02412968|45780|McLean|1900-01-01|2090029|2|false
02412972|47316|Meadow|1900-01-01|2223029|1|false
02412980|47460|Megargel|1900-01-01|2005041|1|true
02412982|47568|Melvin|1900-01-01|2160024|1|true
02412986|47796|Merkel|1900-01-01|2221021|2|true
02412987|47820|Mertens|1900-01-01|2109117|1|false
02412994|48372|Mildred|1900-01-01|2175143|1|false
02412995|48408|Milford|1900-01-01|2070121|2|true
02412997|48478|Miller's Cove|1900-01-01|2225054|1|true
02413002|48564|Millsap|1900-01-01|2184080|1|false
02413016|49560|Moulton|1900-01-01|2143026|2|true
02413019|49860|Mount Vernon|1900-01-01|2080012|1.5|true
02413029|49992|Mullin|1900-01-01|2167027|1|false
02413030|50184|Mustang|1900-01-01|2175090|1.5|false
02413036|50448|Navarro|1900-01-01|2175170|1|false
02413043|50916|New Deal|1900-01-01|2152042|1.5|true
02413045|51036|New Hope|1900-01-01|2043241|1|false
02413049|51444|Neylandville|1900-01-01|2116109|1|false
02413052|51840|Normangee|1900-01-01|2145024|1.25|true
02413055|52212|Northlake|1900-01-01|2061319|1.5|false
02413062|52902|Oak Grove|1900-01-01|||
02413064|53154|Oak Ridge|1900-01-01|2049067|1.5|false
02413065|53160|Oak Ridge|1900-01-01|2129131|2|false
02413066|53217|Oak Valley|1900-01-01|2175125|1|false
02413071|53232|Oakwood|1900-01-01|2145051|1.25|true
02413083|54075|Opdyke West|1900-01-01|2110052|1|false
02413098|54600|Paducah|1900-01-01|2051017|1.75|true
02413100|54636|Paint Rock|1900-01-01|2048022|1.5|false
02413102|54744|Palmer|1900-01-01|2070069|1.5|true
02413105|54960|Panhandle|1900-01-01|2033010|2|true
02413106|55020|Pantego|1900-01-01|2220148|2|true
02413120|56276|Payne Springs|1900-01-01|2107155|1.75|false
02413124|56672|Penelope|1900-01-01|2109091|1|true
02413133|57615|Pine Island|1900-01-01|2237069|1|false
02413140|57968|Plains|1900-01-01|2251015|1.5|false
02413144|11656|Bynum|1900-01-01|2109073|1|true
02413158|12472|Caney City|1900-01-01|2107066|2|true
02413164|12736|Carbon|1900-01-01|2067064|1|false
02413169|12895|Carl's Corner|1900-01-01|2109135|1.5|false
02413194|14584|Chester|1900-01-01|2229032|1|false
02413198|14716|China Grove|1900-01-01|2015183|1.25|false
02413201|14860|Christine|1900-01-01|||
02413216|15544|Clint|1900-01-01|2071031|1|false
02413218|15700|Coahoma|1900-01-01|2114021|1.5|true
02413220|15820|Coffee City|1900-01-01|2107146|1.5|false
02413227|16036|Collinsville|1900-01-01|2091091|2|false
02413234|16204|Combes|1900-01-01|2031094|1.75|true
02413235|16252|Como|1900-01-01|2112032|1|false
02413238|16552|Coolidge|1900-01-01|2147040|1|true
02413241|16636|Copper Canyon|1900-01-01|2061275|1|false
02413245|17021|Corral City|1900-01-01|2061293|1.5|false
02413246|17036|Corrigan|1900-01-01|2187023|1.5|true
02413252|65372|San Felipe|1900-01-01|2008039|1.5|true
02413254|65648|San Saba|1900-01-01|2206011|1.5|false
02413255|65066|Sanctuary|1900-01-01|2184133|1|false
02413257|65384|Sanford|1900-01-01|2117037|1|true
02413258|65672|Santa Anna|1900-01-01|2042019|2|true
02413259|65768|Santa Rosa|1900-01-01|2031030|1.75|true
02413268|66368|Scurry|1900-01-01|2129122|1.75|false
02413275|67100|Shady Shores|1900-01-01|2061168|2|true
02413293|68120|Skellytown|1900-01-01|2033047|2|true
02413300|68504|Smyer|1900-01-01|2110061|2|false
02413308|69120|South Mountain|1900-01-01|||
02413309|69140|South Padre Island|1900-01-01|2031101|2|true
02413325|69764|Springlake|1900-01-01|||
02413326|69932|Stagecoach|1900-01-01|2170148|1|false
02413342|70604|Streetman|1900-01-01|2081048|1.5|false
02413352|71156|Sunnyvale|1900-01-01|2057244|2|true
02413370|72080|Tehuacana|1900-01-01|||
02413374|72188|Tenaha|1900-01-01|2210042|2|true
02413379|72476|Texline|1900-01-01|2056021|1|false
02413385|72740|Thompsons|1900-01-01|2079113|1|false
02413386|72788|Thornton|1900-01-01|2147031|1|false
02413387|72800|Thorntonville|1900-01-01|2238068|1|false
02413388|72896|Throckmorton|1900-01-01|2224019|2|true
02413392|73112|Tioga|1900-01-01|2091126|2|true
02413394|73124|Tira|1900-01-01|||
02413397|73496|Toyah|1900-01-01|2195023|1.5|true
02413398|73580|Trent|1900-01-01|2221030|2|false
02413401|73710|Trophy Club|1900-01-01|2061266|1.75|false
02413416|74648|Valentine|1900-01-01|2122012|1|false
02413420|74756|Valley View|1900-01-01|2049049|1.5|false
02413422|75032|Van Horn|1900-01-01|2055013|1.75|true
02413426|75236|Venus|1900-01-01|2126063|2|true
02413465|77176|Wells|1900-01-01|2037043|1|true
02413472|77620|Westlake|1900-01-01|2220371|2|false
02413473|77788|Westover Hills|1900-01-01|||
02413477|78316|White Deer|1900-01-01|2033029|2|true
02413478|78328|Whiteface|1900-01-01|2040011|1.5|true
02413481|78628|Whitewright|1900-01-01|2091046|2|true
02413482|78664|Whitney|1900-01-01|2109028|1.5|true
02413485|79036|Wickett|1900-01-01|2238031|1|false
02413494|79684|Windom|1900-01-01|2074065|1|true
02413497|79696|Windthorst|1900-01-01|2005050|1.5|true
02413501|79828|Winona|1900-01-01|2212077|1.25|true
02413506|80144|Woodloch|1900-01-01|||
02413508|80176|Woodsboro|1900-01-01|2196022|2|false
02413510|80188|Woodson|1900-01-01|2224028|1|false
02413511|80212|Woodville|1900-01-01|2229014|1.5|true
02413512|80296|Wortham|1900-01-01|2081039|2|true
02413519|80440|Yantis|1900-01-01|2250061|1.5|false
02413530|05288|Bailey's Prairie|1900-01-01|2020220|1|false
02413531|06242|Bear Creek|1900-01-01|||
02413532|07156|Bee Cave|1900-01-01|2227150|2|false
02413533|09388|Bonney|1900-01-01|2020266|1.5|false
02413535|10197|Briarcliff|1900-01-01|2227169|1|false
02413536|11155|Buffalo Springs Lake|1900-01-01|2152097|1|false
02413550|25068|Fairchilds|1900-01-01|2079195|1|false
02413555|30752|Grays Prairie|1900-01-01|2129097|1|false
02413558|34018|Hillcrest Village|1900-01-01|||
02413561|36092|Iowa Colony|1900-01-01|2020211|1|false
02413563|37984|Jones Creek|1900-01-01|2020177|1|true
02413564|39680|Knollwood|1900-01-01|2091162|2|false
02413565|40804|Lake Tanglewood|1900-01-01|||
02413575|54726|Palisades|1900-01-01|||
02413578|58088|Pleak|1900-01-01|2079140|2|false
02413579|58586|Point Venture|1900-01-01|2227196|1|false
02413583|63404|Rosser|1900-01-01|2129088|1|false
02413586|64268|Salado|1900-01-01|2014120|1|false
02413588|65552|San Leanna|1900-01-01|||
02413592|72578|The Hills|1900-01-01|2227187|0.75|false
02413594|73030|Timbercreek Canyon|1900-01-01|||
02413596|75668|Vinton|1900-01-01|2071077|1|false
02413598|75752|Volente|1900-01-01|2227212|2|false
02413600|76924|Webberville|1900-01-01|2227203|2|false
02435849|74372|Union Valley|1900-01-01|2116127|1|false
02439046|36068|Iola|1900-01-01|2093053|1.25|false
02500157|75764|Von Ormy|1900-01-01|2015245|2|false
02518808|77746|Weston Lakes|1900-01-01|2079186|2|false
02575704|37112|Ivanhoe|1900-01-01|2229041|1.5|false
02633299|70052|Staples|1900-01-01|2094105|1|false
02663677|17429|Coyote Flats|1900-01-01|||
02703983|59748|Providence Village|1900-01-01|2061355|2|false
02711396|65345|Sandy Point|1900-01-01|2020257|1.5|false
02761637|17312|Coupland|1900-01-01|2246120|2|false
02770964|65360|San Elizario|1900-01-01|2071086|1|false
02771704|65344|Sandy Oaks|1900-01-01|2015263|1.5|false
02786433|39292|Kingsbury|1900-01-01|2094114|1.5|false
02786576|69608|Spring Branch|1900-01-01|||
02791463|58040|Plantersville|1900-01-01|2093062|1.5|false
02797202|56432|Peaster|2025-01-01|2184179|1|false
02805587|68978|South Frydek|1900-01-01|2008084|1|false
02806130|70406|Stockton Bend|1900-01-01|||
02807613|62486|Road Runner|1900-01-01|||
02829833|23176|Ellinger|2025-01-01|2075073|1.5|false
02830229|21031|Double Horn|2025-01-01|||
02830614|58502|Poetry|2025-01-01|2116136|1.5|false
02830950|19924|Dennis|2025-01-01|2184151|1.5|false
02832593|08800|Bloomington|2025-01-01|2235034|1.5|false
$cities$;
    -- FIPS code | rate | Comptroller code
    c_counties CONSTANT text := $counties$
48001|0.5|4001009
48005|0.5|4003007
48007|0.5|4004006
48009|0.5|4005005
48011|0.5|4006004
48013|0.5|4007003
48015|0.5|4008002
48017|0.5|4009001
48019|0.5|4010008
48021|0.5|4011007
48025|0.5|4013005
48027|0.5|4014004
48031|0.5|4016002
48033|1|4017001
48035|0.5|4018000
48037|0.5|4019009
48039|0.5|4020006
48041|0.5|4021005
48043|0.5|4022004
48051|0.5|4026000
48055|0.5|4028008
48057|0.5|4029007
48063|0.5|4032002
48069|0.5|4035009
48073|0.5|4037007
48075|0.5|4038006
48089|0.5|4045007
48091|0.5|4046006
48093|0.5|4047005
48095|0.5|4048004
48097|0.5|4049003
48099|0.5|4050009
48107|0.5|4054005
48115|0.5|4058001
48117|0.5|4059000
48119|0.5|4060007
48125|0.5|4063004
48127|0.5|4064003
48141|0.5|4071004
48143|0.5|4072003
48145|0.5|4073002
48147|0.5|4074001
48149|0.5|4075000
48159|0.5|4080003
48163|0.5|4082001
48171|0.5|4086007
48177|0.5|4089004
48183|0.5|4092009
48185|0.5|4093008
48187|0.5|4094007
48189|0.5|4095006
48193|0.5|4097004
48197|0.5|4099002
48209|0.5|4105004
48217|0.5|4109000
48221|0.5|4111006
48223|0.5|4112005
48225|0.5|4113004
48231|0.5|4116001
48239|0.5|4120005
48243|0.5|4122003
48245|0.5|4123002
48247|1|4124001
48249|0.5|4125000
48255|0.5|4128007
48259|0.5|4130003
48265|0.5|4133000
48271|0.5|4136007
48273|0.5|4137006
48277|0.5|4139004
48281|0.5|4141000
48287|0.5|4144007
48289|0.5|4145006
48291|0.5|4146005
48297|0.5|4149002
48303|0.5|4152006
48305|0.5|4153005
48307|0.5|4160006
48309|0.5|4161005
48313|0.5|4154004
48315|0.5|4155003
48323|0.5|4159009
48325|0.5|4163003
48327|0.5|4164002
48329|0.5|4165001
48331|0.5|4166000
48335|0.5|4168008
48343|0.5|4172002
48349|0.5|4175009
48359|0.5|4180002
48361|0.5|4181001
48363|0.5|4182000
48367|0.5|4184008
48373|0.5|4187005
48379|0.5|4190000
48383|0.5|4192008
48385|0.5|4193007
48387|0.5|4194006
48399|0.5|4200008
48403|0.5|4202006
48405|0.5|4203005
48407|0.5|4204004
48411|0.5|4206002
48413|0.5|4207001
48415|0.5|4208000
48423|0.5|4212004
48437|0.5|4219007
48443|1.5|4222002
48445|0.5|4223001
48449|0.5|4225009
48451|0.5|4226008
48457|0.5|4229005
48459|0.5|4230002
48463|0.5|4232000
48465|0.5|4233009
48469|0.5|4235007
48471|0.5|4236006
48477|0.5|4239003
48479|0.5|4240000
48481|0.5|4241009
48487|0.5|4244006
48495|0.5|4248002
48497|0.5|4249001
48499|0.5|4250007
48503|0.5|4252005
$counties$;
    -- code | name | from | rate
    c_transit CONSTANT text := $transit$
3015664|San Antonio ATD|2005-04-01|0.375
3015995|San Antonio MTA|1978-01-01|0.5
3057994|Dallas MTA|1984-01-01|1
3061774|Denton County CTA|2004-01-01|0.5
3071889|El Paso CTD|1988-04-01|0.5
3101990|Houston MTA|1978-10-01|1
3178998|Corpus Christi MTA|1986-01-01|0.5
3220996|Fort Worth MTA|1984-04-01|0.5
3227999|Austin MTA|1985-07-01|1
3240885|Laredo CTD|1991-07-01|0.25
$transit$;
    -- code | name | from | type | rate | taxes residential gas
    c_districts CONSTANT text := $districts$
5004505|Aransas County Health Services|1992-01-01|health services|0.5|false
5007502|Atascosa County Emergency Services District No. 1|2024-10-01|emergency services|1.5|false
5008501|Las Damas Management District|2008-10-01|management|1.5|false
5008510|Austin County Emergency Services District No. 2|2021-04-01|emergency services|1.5|false
5011506|Bastrop County Emergency Services District No. 2|2022-10-01|emergency services|1.5|false
5011515|Bastrop-Travis Emergency Services District No. 1-A|2025-10-01|emergency services|1.5|false
5012505|Baylor County Hospital District|1991-01-01|hospital|1|false
5014503|Salado Public Library District|1998-10-01|library|0.5|false
5014512|Rogers Municipal Development District|2014-10-01|municipal development|0.25|false
5014521|Holland Municipal Development District|2021-04-01|municipal development|0.25|false
5015502|Balcones Heights Crime Control District|1999-01-01|crime control|0.5|false
5015511|Shavano Park Crime Control District|1999-10-01|crime control|0.25|false
5015520|Selma Municipal Development District|2002-04-01|municipal development|0.5|false
5015539|Castle Hills Crime Control and Prevention District|2004-10-01|crime control|0.25|false
5015548|Windcrest Crime Control and Prevention District|2005-01-01|crime control|0.25|false
5015557|Cibolo Canyons Special Improvement District|2008-01-01|improvement|1.5|false
5015566|Fair Oaks Ranch Municipal Development District|2012-04-01|municipal development|0.5|false
5015575|Leon Valley Crime Control and Prevention District|2014-04-01|crime control|0.125|true
5015584|Kirby Crime Control and Prevention District|2015-04-01|crime control|0.25|false
5015593|Bexar County Emergency Services District No. 3|2015-10-01|emergency services|1.5|false
5015600|Bexar County Emergency Services District No. 7|2016-10-01|emergency services|1.5|false
5015619|Bexar County Emergency Services District No. 6|2017-10-01|emergency services|1.5|false
5015628|Bexar County Emergency Services District No. 5|2017-10-01|emergency services|1.5|false
5015637|Bexar County Emergency Services District No. 2|2017-10-01|emergency services|1.5|false
5015646|Crosswinds at South Lake Special Improvement District|2018-07-01|improvement|1.5|false
5015655|Bexar County Emergency Services District No. 10|2018-10-01|emergency services|1.5|false
5015664|Bexar County Emergency Services District No. 12|2019-04-01|emergency services|1.5|false
5015673|Bexar County Emergency Services District No. 8|2019-10-01|emergency services|1.5|false
5015682|Bexar County Emergency Services District No. 4|2020-04-01|emergency services|1.5|false
5015691|Bexar County Emergency Services District No. 11|2020-07-01|emergency services|1.5|false
5015708|Westside 211 Special Improvement District|2020-10-01|improvement|1.5|false
5015717|Bexar County Emergency Services District No. 1|2025-10-01|emergency services|1.5|false
5015726|Bexar County Emergency Services District No. 9|2026-04-01|emergency services|1.5|false
5015735|Bexar County Emergency Services District No. 9-A|2026-04-01|emergency services|0.25|false
5016501|Blanco County South Library District|2002-07-01|library|0.5|false
5016510|Blanco County North Library District|2003-04-01|library|0.5|false
5016529|Blanco County Emergency Services District No. 1|2016-04-01|emergency services|1|false
5016538|Blanco County Emergency Services District No. 2|2016-04-01|emergency services|1|false
5020505|Richwood Crime Control and Prevention District|2009-10-01|crime control|0.25|true
5020523|Iowa Colony Crime Control and Prevention District|2018-10-01|crime control|0.5|false
5020532|Brazoria County Management District No. 1|2023-10-01|management|1.5|false
5020541|Sweeny Crime Control and Prevention District|2023-10-01|crime control|0.125|false
5021504|Brazos County Emergency Services District No. 2|2021-04-01|emergency services|1.5|false
5021513|Brazos County Emergency Services District No. 1|2021-10-01|emergency services|1.5|false
5021522|Brazos County Emergency Services District No. 3|2022-10-01|emergency services|1.5|false
5021531|Brazos County Emergency Services District No. 4|2022-10-01|emergency services|1.5|false
5022503|Brewster County Emergency Services District No. 1|2004-04-01|emergency services|1.5|false
5024501|Brooks County Health Services|2000-01-01|health services|0.5|false
5025500|Bangs Municipal Development District|2008-01-01|municipal development|0.25|false
5025519|Early Municipal Development District|2016-10-01|municipal development|0.5|false
5025528|Brownwood Municipal Development District|2016-10-01|municipal development|0.5|false
5027508|Cottonwood Shores Crime Control and Prevention District|2007-10-01|crime control|0.5|false
5027517|Bertram Municipal Development District|2013-10-01|municipal development|0.25|false
5027526|Burnet County Emergency Services District No. 8|2014-04-01|emergency services|2|false
5027535|Burnet County Emergency Services District No. 6|2015-10-01|emergency services|2|false
5027544|Burnet County Emergency Services District No.4|2015-10-01|emergency services|2|false
5027553|Burnet County Emergency Services District No. 9|2016-04-01|emergency services|2|false
5027562|Burnet County Emergency Services District No.5|2021-04-01|emergency services|2|false
5027571|Burnet County Emergency Services District No.2|2021-04-01|emergency services|2|false
5027580|Burnet County Emergency Services District No.3|2024-04-01|emergency services|2|false
5027599|Burnet County Emergency Services District No. 7|2025-10-01|emergency services|2|false
5028507|Caldwell Hays County Emergency Services District No. 1|2013-10-01|emergency services|0.5|false
5028516|Caldwell Hays County Emergency Services District No. 1-A|2015-10-01|emergency services|1.5|false
5028525|Caldwell County Emergency Services District No. 2|2017-10-01|emergency services|1.5|false
5028534|Caldwell County Emergency Services District No. 4|2017-10-01|emergency services|1.5|false
5028543|Caldwell County Emergency Services District No. 3|2020-04-01|emergency services|1.5|false
5028552|Caldwell County Emergency Services District No. 3-A|2020-04-01|emergency services|0.25|false
5029506|Point Comfort Municipal Development District|2012-10-01|municipal development|0.5|false
5029515|Port O’Connor Improvement District|2014-10-01|improvement|1.5|false
5031502|Rio Hondo Municipal Development District|2011-10-01|municipal development|0.25|false
5031511|Combes Municipal Development District|2015-10-01|municipal development|0.25|false
5034518|Hughes Springs Municipal Development District|2017-04-01|municipal development|0.5|false
5034527|Cass County Emergency Services District No. 2|2017-10-01|emergency services|0.25|false
5034536|Cass County Emergency Services District No. 3|2022-04-01|emergency services|2|false
5034545|Cass County Emergency Services District No. 3-A|2022-04-01|emergency services|1|false
5036507|Chambers County Health Services|2001-04-01|health services|0.5|false
5036516|Baytown Municipal Development District|2001-10-01|municipal development|0.5|false
5036525|Winnie-Stowell Hospital District|2005-01-01|hospital|0.75|false
5036534|Anahuac Municipal Development District|2008-10-01|municipal development|0.5|false
5036543|Chambers County Emergency Services District No. 1|2011-04-01|emergency services|0.625|false
5038505|Childress Municipal Development District|2019-01-01|municipal development|0.5|false
5043508|Murphy Municipal Development District|2012-04-01|municipal development|0.25|false
5043517|Lucas Fire Control, Prevention and Emergency Medical Services District|2014-10-01|fire control|0.5|true
5043526|Lowry Crossing Municipal Development District|2018-07-01|municipal development|0.5|false
5043535|Prosper Crime Control and Prevention District|2018-10-01|crime control|0.25|true
5043544|Prosper Fire Control and Prevention District|2018-10-01|fire control|0.25|true
5043553|Melissa Crime Control and Prevention District|2025-04-01|crime control|0.25|true
5043562|Melissa Fire Control, Prevention and EMS District|2025-04-01|fire control|0.25|true
5043571|Josephine Municipal Development District|2025-04-01|municipal development|0.5|false
5045506|Rice Hospital District|1997-10-01|hospital|0.5|false
5046505|Canyon Lake Community Library District|2000-07-01|library|0.5|false
5046514|Bulverde Area Rural Library District|2000-07-01|library|0.5|false
5046523|Comal County Emergency Services District No. 3|2004-04-01|emergency services|1|false
5046532|Comal County Emergency Services District No. 6|2005-07-01|emergency services|0.5|false
5046550|Comal County Emergency Services District No. 4|2009-10-01|emergency services|1|false
5046569|Comal County Emergency Services District No. 5|2009-10-01|emergency services|1|false
5046587|Comal County Emergency Services District No. 7|2022-04-01|emergency services|1.5|false
5046596|Comal County Emergency Services District No. 7-A|2022-04-01|emergency services|1|false
5051507|Paducah Municipal Development District|2013-01-01|municipal development|0.25|false
5051516|Cottle County Assistance District No. 1|2023-10-01|assistance|2|false
5052506|Crane County Assistance District|2015-10-01|assistance|0.5|false
5057501|Coppell Crime Control and Prevention District|2008-04-01|crime control|0.25|false
5057510|Cedar Hill Crime Control and Prevention District|2013-07-01|crime control|0.125|true
5057529|Sachse Municipal Development District|2018-04-01|municipal development|0.25|false
5060506|Delta County Emergency Services District|1994-10-01|emergency services|0.5|false
5061523|Denton County Development District No. 4|1999-10-01|development|0.5|false
5061550|Argyle Crime Control and Prevention District|2004-01-01|crime control|0.25|true
5061569|Corinth Crime Control and Prevention District|2005-01-01|crime control|0.25|true
5061578|Flower Mound Crime Control and Prevention District|2008-04-01|crime control|0.25|true
5061587|Flower Mound Fire Control, Prevention, and Emergency Medical Services District|2008-04-01|fire control|0.25|true
5061596|Lakewood Village Municipal Development District|2009-10-01|municipal development|0.5|false
5061603|Bartonville Crime Control District|2010-10-01|crime control|0.25|false
5061612|Corral City Municipal Development District|2011-04-01|municipal development|0.5|false
5061621|Oak Point Municipal Development District|2011-10-01|municipal development|0.25|false
5061630|Lewisville Crime Control District|2012-04-01|crime control|0.125|true
5061649|Lewisville Fire Control District|2012-04-01|fire control|0.125|true
5061658|Cross Roads Municipal Development District|2013-10-01|municipal development|0.25|false
5061667|Trophy Club Crime Control and Prevention District|2013-10-01|crime control|0.25|false
5061676|Aubrey Municipal Development District|2014-10-01|municipal development|0.5|false
5061685|Copper Canyon Crime Control and Prevention District|2016-04-01|crime control|1|false
5061694|Krum Crime Control and Prevention District|2016-10-01|crime control|0.25|false
5061701|Corinth Fire Control and Prevention & Emergency Medical Services District|2021-04-01|fire control|0.25|true
5061710|Argyle Municipal Development District|2021-04-01|municipal development|0.25|false
5061729|Pilot Point Municipal Development District|2021-10-01|municipal development|0.5|false
5061738|Roanoke Crime Control and Prevention District|2022-10-01|crime control|0.5|false
5061747|Northlake Municipal Development District|2026-10-01|municipal development|0.5|false
5065501|Donley County Assistance District No. 1|2024-10-01|assistance|1|false
5065510|Donley County Assistance District No. 2|2025-10-01|assistance|2|false
5066500|San Diego Municipal Development District|2002-07-01|municipal development|0.5|false
5066519|Duval County Emergency Services District No. 1|2009-04-01|emergency services|0.25|false
5067509|Eastland Memorial Hospital District|1994-01-01|hospital|0.5|false
5067518|Rising Star Municipal Development District|2013-10-01|municipal development|0.25|false
5068508|Ector County Hospital District|1991-01-01|hospital|0.75|false
5068535|Ector County Assistance District|2019-04-01|assistance|1.25|false
5070504|Ovilla Municipal Development District|2010-04-01|municipal development|0.25|false
5070513|Ennis Crime Control and Prevention District|2015-04-01|crime control|0.25|false
5070522|Ellis County Emergency Services District No. 2|2025-01-01|emergency services|2|false
5070531|Ellis County Emergency Services District No. 2-A|2025-01-01|emergency services|1.75|false
5070540|Palmer Municipal Development District|2026-04-01|municipal development|0.5|false
5070559|Ellis County Emergency Services District No. 1|2026-10-01|emergency services|2|false
5070568|Ellis County Emergency Services District No. 9|2026-10-01|emergency services|2|false
5070577|Ellis County Emergency Services District No. 9-A|2026-10-01|emergency services|1.5|false
5071503|El Paso County Emergency Services District No. 2|2001-10-01|emergency services|0.5|false
5071512|El Paso County Emergency Services District No. 1|2021-10-01|emergency services|1.5|false
5072502|Erath County Development District No. 1|2005-10-01|development|0.5|false
5073501|Falls County Emergency Services District No. 1|2026-07-01|emergency services|1.5|false
5079505|Aliana Management District|2010-04-01|management|2|false
5079514|Fort Bend County Assistance District No. 1|2012-04-01|assistance|1|false
5079523|Fort Bend County Assistance District No. 2|2012-04-01|assistance|1|false
5079532|Fort Bend County Assistance District No. 4|2012-04-01|assistance|1|false
5079541|Fort Bend County Assistance District No. 5|2012-04-01|assistance|1|false
5079550|Fort Bend County Assistance District No. 6|2014-04-01|assistance|1|false
5079569|Fort Bend County Improvement District No. 24|2014-04-01|improvement|1|false
5079578|Fort Bend County Emergency Services District No. 7|2017-10-01|emergency services|1|false
5079587|Fort Bend County Assistance District No. 9|2017-10-01|assistance|1|false
5079596|Fort Bend County Assistance District No. 8|2017-10-01|assistance|2|false
5079603|Fort Bend County Assistance District No. 7|2017-10-01|assistance|2|false
5079612|Fort Bend County Municipal Management District No. 1|2018-04-01|management|1|false
5079621|Fort Bend County Assistance District No. 10|2018-10-01|assistance|2|false
5079630|Fort Bend County Assistance District No. 11|2019-01-01|assistance|2|false
5079649|Fort Bend County Assistance District No. 16|2020-04-01|assistance|2|false
5079658|Fort Bend County Assistance District No. 20|2020-04-01|assistance|2|false
5079667|Fort Bend County Assistance District No. 19|2020-10-01|assistance|2|false
5079676|Fort Bend County Assistance District No. 22|2020-10-01|assistance|2|false
5079685|Fort Bend County Assistance District No. 17|2021-04-01|assistance|2|false
5079694|Fort Bend County Assistance District No. 18|2021-04-01|assistance|2|false
5079701|Fort Bend County Assistance District No. 21|2021-04-01|assistance|2|false
5079710|Fort Bend County Emergency Services District No. 5|2021-10-01|emergency services|1|false
5079729|Fort Bend County Assistance District No. 12|2022-01-01|assistance|2|false
5079738|Fort Bend County Assistance District No. 23|2022-04-01|assistance|2|false
5079747|Fort Bend County Emergency Services District No. 8|2023-10-01|emergency services|0.5|false
5079756|Fort Bend County Emergency Services District No. 8-A|2023-10-01|emergency services|2|false
5079765|Fort Bend County Emergency Services District No. 2|2025-01-01|emergency services|2|false
5079774|Fort Bend County Emergency Services District No. 2-A|2025-01-01|emergency services|1|false
5079783|Fort Bend County Emergency Services District No. 3|2025-10-01|emergency services|2|false
5079792|Fort Bend County Emergency Services District No. 9|2025-10-01|emergency services|2|false
5082500|Frio County Emergency Services District No. 1|2024-10-01|emergency services|1.5|false
5084508|Dickinson Management District No. 1|2009-01-01|management|0.5|false
5084517|Galveston County Emergency Services District No. 2|2014-04-01|emergency services|2|false
5089503|Gonzales County Emergency Services District No. 1|2022-10-01|emergency services|0.375|false
5089512|Gonzales County Emergency Services District No. 1-A|2022-10-01|emergency services|0.125|false
5089521|Gonzales County Emergency Services District No. 2|2022-10-01|emergency services|1.125|false
5089530|Gonzales County Emergency Services District No. 2-A|2022-10-01|emergency services|0.375|false
5091509|Gunter Municipal Development District|2025-04-01|municipal development|0.5|false
5092508|Gregg County Emergency Services District No. 2|2020-04-01|emergency services|1.5|false
5092517|Gregg County Emergency Services District No. 1-A|2024-04-01|emergency services|1.5|false
5092526|Gregg County Emergency Services District No. 3|2025-10-01|emergency services|1.5|false
5094506|Staples Municipal Development District|2013-01-01|municipal development|0.5|false
5097503|Evant Municipal Development District|2010-10-01|municipal development|0.25|false
5100508|Hardin County Emergency Services District No. 2|2010-10-01|emergency services|2|false
5100517|Hardin County Emergency Services District No. 6|2016-04-01|emergency services|2|false
5100526|Hardin County Emergency Services District No. 4|2020-04-01|emergency services|2|false
5100535|Hardin County Emergency Services District No. 5|2022-10-01|emergency services|2|false
5100544|Hardin County Emergency Services District No. 1|2023-04-01|emergency services|2|false
5100553|Hardin County Emergency Services District No. 3|2024-04-01|emergency services|2|false
5100562|Village Mills Emergency Services District No. 8|2026-04-01|emergency services|2|false
5101516|Pasadena Crime Control District|1999-04-01|crime control|0.5|false
5101525|Jersey Village Crime Control District|1999-04-01|crime control|0.5|false
5101534|East Aldine Management District|2002-01-01|management|1|false
5101543|Old Town Spring Improvement District|2002-04-01|improvement|1|false
5101552|South Houston Crime Control and Prevention District|2002-04-01|crime control|0.25|false
5101561|Morgan's Point Municipal Development District|2005-01-01|municipal development|0.5|false
5101570|Seabrook Crime Control District|2005-10-01|crime control|0.5|false
5101589|Airline Improvement District|2006-01-01|improvement|1|false
5101598|Harris County Emergency Services District No. 5|2006-01-01|emergency services|1|false
5101605|Harris County Emergency Services District No. 80|2006-01-01|emergency services|1|false
5101614|Harris County Emergency Services District No. 21|2006-10-01|emergency services|1|false
5101623|Baytown Fire Control, Prevention and Emergency Medical Services District|2006-10-01|fire control|0.125|false
5101632|Baytown Crime Control and Prevention District|2006-10-01|crime control|0.125|false
5101641|NASA Area Management District|2008-01-01|management|0.25|false
5101650|Pearland Municipal Management District No. 1|2008-04-01|management|0.5|false
5101669|Harris-Fort Bend Emergency Services District No. 100|2008-04-01|emergency services|1|false
5101678|Harris County Emergency Services District No. 2|2008-07-01|emergency services|1|false
5101687|Harris County Emergency Services District No. 60|2008-07-01|emergency services|1|false
5101696|Lower Kirby Pearland Management District|2013-01-01|management|0.5|false
5101703|Harris County Emergency Services District No. 4|2008-10-01|emergency services|1|false
5101712|Harris County Emergency Services District No. 6|2008-10-01|emergency services|0.5|false
5101721|Harris County Emergency Services District No. 12|2008-10-01|emergency services|0.5|false
5101730|Harris County Emergency Services District No. 10|2008-10-01|emergency services|1|false
5101749|Harris County Emergency Services District No. 50|2009-10-01|emergency services|1|false
5101758|Harris County Improvement District No. 18|2010-04-01|improvement|1|false
5101767|Harris County Emergency Services District No. 14|2010-04-01|emergency services|2|false
5101776|Harris County Emergency Services District No. 46|2011-10-01|emergency services|1|false
5101785|Harris County Emergency Services District No. 28|2011-10-01|emergency services|1|false
5101794|Harris County Emergency Services District No. 7|2011-10-01|emergency services|1|false
5101801|La Porte Fire Control, Prevention and Emergency Medical Services District|2011-10-01|fire control|0.25|false
5101810|Deer Park Crime Control District|2011-10-01|crime control|0.25|false
5101829|Deer Park Fire Control, Prevention and Emergency Medical Services District|2011-10-01|fire control|0.25|false
5101838|East Aldine Management District Special Zone|2012-04-01|management|1|false
5101847|Harris County Emergency Services District No. 17|2012-10-01|emergency services|1|false
5101856|Harris County Emergency Services District No. 15|2013-01-01|emergency services|1|false
5101865|Bridgeland Management District|2013-04-01|management|1|false
5101874|Harris County Emergency Services District No. 20|2013-10-01|emergency services|1|false
5101883|Harris County Emergency Services District No. 9|2013-10-01|emergency services|1|false
5101892|Harris County Emergency Services District No. 29|2013-10-01|emergency services|1|false
5101909|Harris County Emergency Services District No. 4-A|2013-10-01|emergency services|2|false
5101918|Harris County Emergency Services District No. 48|2014-10-01|emergency services|1|false
5101927|Harris County Emergency Services District No. 16|2015-10-01|emergency services|1|false
5101936|Generation Park Management District|2016-04-01|management|2|false
5101945|Harris County Emergency Services District No. 47|2016-04-01|emergency services|1|false
5101954|Harris County Emergency Services District No. 24|2016-10-01|emergency services|1|false
5101963|Harris County Emergency Services District No. 13|2019-10-01|emergency services|1|false
5101972|Jersey Village Fire Control, Prevention & Emergency Medical Services District|2021-10-01|fire control|0.5|false
5105503|Wimberley Village Library District|2000-04-01|library|0.5|false
5105512|Dripping Springs Community Library District|2000-04-01|library|0.25|false
5105530|Hays County Emergency Services District No. 3|2008-10-01|emergency services|1.5|false
5105549|Hays County Emergency Services District No. 8|2008-10-01|emergency services|0.5|false
5105558|Driftwood Economic Development Municipal Management District|2010-04-01|management|1.25|false
5105567|Hays County Emergency Services District No. 8-A|2013-10-01|emergency services|1.5|false
5105576|Hays County Emergency Services District No. 3-A|2013-10-01|emergency services|0.5|false
5105585|Hays County Emergency Services District No. 5|2014-04-01|emergency services|0.5|false
5105594|Hays County Emergency Services District No. 5-A|2016-10-01|emergency services|1.5|false
5105601|Hays County Emergency Services District No. 6|2017-10-01|emergency services|0.25|false
5105610|North Hays County Emergency Services District No. 1|2018-10-01|emergency services|0.5|false
5105629|Hays County Emergency Services District No 6-A|2018-10-01|emergency services|0.75|false
5105638|Hays County Emergency Services District No. 4|2019-04-01|emergency services|1|false
5107501|Malakoff Crime Control District|2009-04-01|crime control|0.375|false
5107510|Henderson County Emergency Services District No. 6|2019-04-01|emergency services|1.75|false
5107529|Henderson County Emergency Services District No. 3|2026-07-01|emergency services|2|false
5107538|Henderson County Emergency Services District No. 3-A|2026-07-01|emergency services|1|false
5108500|Palmhurst Crime Control District|2005-04-01|crime control|0.5|false
5108519|Sullivan City Crime Control and Prevention District|2006-01-01|crime control|0.5|false
5108537|Penitas Crime Control and Prevention District|2007-04-01|crime control|0.5|false
5108546|Palmview Municipal Development District|2014-04-01|municipal development|0.5|false
5108555|Elsa Municipal Development District|2019-10-01|municipal development|0.5|false
5108564|Sullivan City Municipal Development District|2020-01-01|municipal development|0.5|false
5109509|Malone Municipal Development District|2014-04-01|municipal development|0.5|false
5109518|Hill County Emergency Services District No. 2|2017-07-01|emergency services|0.5|false
5109527|Hill County Emergency Services District No. 2-A|2017-07-01|emergency services|1|false
5109536|Hill County Emergency Services District No. 1|2026-04-01|emergency services|0.5|false
5111505|Hood County Development District No. 1|1999-10-01|development|0.5|false
5113503|Grapeland Municipal Development District|2019-10-01|municipal development|0.5|false
5116500|Hawk Cove Municipal Development District|2014-01-01|municipal development|0.25|false
5117509|Fritch Crime Control District|2002-10-01|crime control|0.25|false
5121503|Jasper County Development District No. 1|2006-10-01|development|0.5|false
5121512|Jasper County Emergency Services District No. 1|2018-10-01|emergency services|2|false
5121521|Jasper County Emergency Services District No. 4|2021-04-01|emergency services|2|false
5121530|Jasper County Emergency Services District No. 4-A|2021-04-01|emergency services|1.5|false
5121549|Jasper County Emergency Services District No. 4-B|2021-04-01|emergency services|0.5|false
5121558|Jasper County Emergency Services District No. 3|2024-10-01|emergency services|2|false
5121567|Jasper County Emergency Services District No. 2|2025-10-01|emergency services|2|false
5122502|Jeff Davis County Health Services|1991-10-01|health services|0.5|false
5122511|Jeff Davis County Emergency Services District No. 1|2006-01-01|emergency services|1|false
5123501|Jefferson County Assistance District No. 4|2019-04-01|assistance|1|false
5123510|Jefferson County Emergency Services District No. 3|2024-04-01|emergency services|1.5|false
5123538|Jefferson County Emergency Services District No. 4|2024-04-01|emergency services|1.5|false
5123547|Jefferson County Emergency Services District No. 4-A|2024-04-01|emergency services|0.5|false
5123556|Jefferson County Emergency Services District No. 5|2026-04-01|emergency services|1.5|false
5123565|Jefferson County Emergency Services District No. 1|2026-04-01|emergency services|1.5|false
5124500|Jim Hogg County Health Services|1997-04-01|health services|0.5|false
5124519|Jim Hogg County Assistance District|2007-04-01|assistance|0.5|false
5126508|Johnson County Emergency Services District No. 1|2021-10-01|emergency services|0.5|false
5126517|Johnson County Emergency Services District No. 1-A|2021-10-01|emergency services|1|false
5126526|Johnson County Emergency Services District No. 1-B|2021-10-01|emergency services|2|false
5127507|Hamlin Municipal Development District|2017-07-01|municipal development|0.5|false
5129514|Kemp Municipal Development District|2010-10-01|municipal development|0.25|false
5129523|Kaufman County Assistance District No. 1|2019-04-01|assistance|2|false
5129532|Kaufman County Assistance District No. 2|2020-04-01|assistance|2|false
5129541|Kaufman County Assistance District No. 3|2021-04-01|assistance|2|false
5129550|Kaufman County Emergency Services District No. 6|2023-10-01|emergency services|2|false
5129569|Kaufman County Emergency Services District No. 4|2023-10-01|emergency services|1.75|false
5129578|Kaufman County Emergency Services District No. 7|2023-10-01|emergency services|2|false
5129596|Kaufman County Emergency Services District No. 3|2024-10-01|emergency services|2|false
5129603|Kaufman County Emergency Services District No. 3-A|2024-10-01|emergency services|0.5|false
5129612|Forney Crime Control and Prevention District|2025-07-01|crime control|0.25|false
5129621|Kaufman County Emergency Services District No. 2|2025-10-01|emergency services|2|false
5129630|Kaufman County Emergency Services District No. 1|2026-10-01|emergency services|2|false
5129649|Kaufman County Emergency Services District No. 1-A|2026-10-01|emergency services|1.75|false
5134508|Kimble County Emergency Services District|1995-01-01|emergency services|0.5|false
5136506|Kinney County Health Services|1993-04-01|health services|0.5|false
5139503|Reno Crime Control and Prevention District|2003-01-01|crime control|0.5|true
5145015|SW Leon County Emergency Services District No. 2|2023-04-01|emergency services|1.5|false
5145024|NW Leon County Emergency Services District No. 3|2025-10-01|emergency services|1.5|false
5145033|NW Leon County Emergency Services District No. 3-A|2025-10-01|emergency services|0.25|false
5146504|Liberty County Emergency Services District No. 7|2016-10-01|emergency services|0.5|false
5146513|Liberty County Municipal Management District No. 1|2019-04-01|management|1.5|false
5146522|Liberty County Emergency Services District No. 3|2019-10-01|emergency services|1|false
5146531|Liberty County Emergency Services District No. 7-A|2020-04-01|emergency services|1.5|false
5146540|Liberty County Emergency Services District No. 1|2021-10-01|emergency services|1.5|false
5146559|Liberty County Emergency Services District No. 2|2024-04-01|emergency services|1.5|false
5146568|Liberty County Emergency Services District No. 2-A|2024-04-01|emergency services|0.5|false
5147503|Limestone County Emergency Services District No. 2|2021-10-01|emergency services|2|false
5147512|Limestone County Emergency Services District No. 1|2023-10-01|emergency services|2|false
5155502|Marion County Assistance District|2022-07-01|assistance|1.5|false
5157500|Mason County Health Services|1999-04-01|health services|1|false
5159508|Maverick County LFW and CDC District|1996-01-01|other|0.5|false
5160505|McCulloch County Hospital District|1993-07-01|hospital|0.25|false
5161504|Crawford Municipal Development District|2026-07-01|municipal development|0.5|false
5163502|Natalia Municipal Development District|2013-07-01|municipal development|0.5|false
5163511|Medina County Emergency Services District No. 1|2016-04-01|emergency services|1.5|false
5163520|Medina County Emergency Services District No. 6|2016-04-01|emergency services|1.5|false
5163539|Medina County Emergency Services District No. 2|2023-10-01|emergency services|1.25|false
5163548|Medina County Emergency Services District No. 4|2023-10-01|emergency services|0.25|false
5163557|Medina County Emergency Services District No. 5|2023-10-01|emergency services|1.25|false
5163566|Medina County Emergency Services District No. 4-A|2023-10-01|emergency services|0.125|false
5163575|Medina County Emergency Services District No. 5-A|2023-10-01|emergency services|0.875|false
5165500|Midland County Hospital District|2021-01-01|hospital|0.25|false
5166527|Rockdale Municipal Development District|2010-10-01|municipal development|0.5|false
5170503|The Woodlands Township|1994-10-01|other|1|false
5170512|East Montgomery County Improvement District|1998-01-01|improvement|1|false
5170567|Montgomery County Emergency Services District No. 6|2005-01-01|emergency services|0.5|false
5170576|Montgomery County Emergency Services District No. 7|2005-01-01|emergency services|0.5|false
5170585|Montgomery County Emergency Services District No. 9|2005-07-01|emergency services|2|false
5170594|Montgomery County Emergency Services District No. 3|2006-10-01|emergency services|2|false
5170610|Montgomery County Emergency Services District No. 1|2008-04-01|emergency services|2|false
5170629|The Woodlands Township Economic Development Zone|2008-04-01|development|1|false
5170647|East Montgomery County Improvement District Economic Development Zone No. 1|2008-10-01|improvement|0.5|false
5170665|Shenandoah Municipal Development District|2009-10-01|municipal development|0.5|false
5170674|Montgomery County Emergency Services District No. 4|2009-10-01|emergency services|1.5|false
5170683|East Montgomery County Improvement District Economic Development Zone No. 2|2010-01-01|improvement|0.5|false
5170692|East Montgomery County Improvement District A|2010-04-01|improvement|1.5|false
5170709|Westwood Magnolia Parkway Improvement District|2011-04-01|improvement|2|false
5170718|Montgomery County Emergency Services District No. 8|2011-10-01|emergency services|1|false
5170727|Montgomery County Emergency Services District No. 7-A|2012-10-01|emergency services|2|false
5170745|Montgomery County Emergency Services District No. 10|2014-10-01|emergency services|1|false
5170754|East Montgomery County Improvement District Economic Development Zone No. 3|2014-10-01|improvement|0.5|false
5170763|East Montgomery County Improvement District Economic Development Zone No. 4|2014-10-01|improvement|0.5|false
5170772|Montgomery County Emergency Services District No. 14|2016-10-01|emergency services|1|false
5170781|Montgomery County Emergency Services District No. 2|2016-10-01|emergency services|2|false
5170790|Montgomery County Emergency Services District No. 1-A|2018-04-01|emergency services|0.5|false
5170807|Montgomery County Emergency Services District No. 1-B|2018-04-01|emergency services|1|false
5170816|Westwood Magnolia Parkway Improvement District A|2018-04-01|improvement|1|false
5170825|Montgomery County Emergency Services District No. 14-A|2019-10-01|emergency services|2|false
5170834|Wood Trace Management District|2020-10-01|management|1|false
5170843|Audubon Management District|2020-10-01|management|1|false
5170852|Montgomery County Emergency Services District No. 10-A|2026-10-01|emergency services|2|false
5174509|Nacogdoches County Hospital District|1992-07-01|hospital|1|false
5176507|Newton County Emergency Services District No. 6|2025-10-01|emergency services|2|false
5177506|Sweetwater Municipal Development District|2019-01-01|municipal development|0.5|false
5178505|Corpus Christi Crime Control and Prevention District|1998-04-01|crime control|0.125|true
5178514|Nueces County Emergency Services District No. 4|2022-04-01|emergency services|1.5|false
5178523|Nueces-Jim Wells Emergency Services District No. 5|2025-07-01|emergency services|1.5|false
5181500|Orange County Emergency Services District No. 3|2009-10-01|emergency services|1.5|false
5182509|Palo Pinto County Emergency Services District No. 2|2016-04-01|emergency services|1.5|false
5182518|Palo Pinto County Emergency Services District No. 1|2018-04-01|emergency services|0.5|false
5182527|Palo Pinto County Emergency Services District No. 1-A|2018-04-01|emergency services|1.5|false
5184516|Azle Crime Control and Prevention District|2001-10-01|crime control|0.25|false
5184525|Annetta Crime Control and Prevention District|2014-10-01|crime control|0.25|false
5184534|Parker County Emergency Services District No. 1|2017-10-01|emergency services|0.5|false
5184543|Parker County Emergency Services District No. 8|2022-10-01|emergency services|1.5|false
5184552|Parker County Emergency Services District No. 1-A|2021-10-01|emergency services|1.5|false
5184561|Parker County Emergency Services District No. 7|2023-01-01|emergency services|0.5|false
5188503|Potter County Assistance District No. 1|2018-04-01|assistance|2|false
5189502|Presidio Municipal Development District|2013-10-01|municipal development|0.5|false
5191508|Randall County Assistance District No. 1|2012-04-01|assistance|0.5|false
5194505|Bogata Crime Control District|2000-10-01|crime control|0.5|false
5195504|Reeves County Hospital District|1991-01-01|hospital|0.5|false
5195513|Reeves County Assistance District No. 1|2020-01-01|assistance|1.5|false
5198501|Robertson County Emergency Services District|2023-10-01|emergency services|2|false
5199500|Rockwall County Public Safety and Fire Assistance District|2005-10-01|assistance|0.5|false
5199519|Fate Municipal Development District|2015-04-01|municipal development|0.5|false
5201506|Overton Municipal Development District|2005-04-01|municipal development|0.5|false
5201515|Gregg County Emergency Services District No. 1|2024-04-01|emergency services|2|false
5201524|Rusk County Emergency Services District No. 1|2024-04-01|emergency services|2|false
5201533|Rusk County Emergency Services District No. 1-A|2024-04-01|emergency services|1|false
5201542|Rusk County Emergency Services District No. 1-B|2024-04-01|emergency services|0.5|false
5204503|San Jacinto County Emergency Services District|2010-10-01|emergency services|0.5|false
5205502|Aransas Pass Municipal Development District|1998-10-01|municipal development|0.5|false
5205511|Aransas Pass Crime Control and Prevention District|2009-10-01|crime control|0.5|false
5207500|Schleicher County Health Services|1997-04-01|health services|0.5|false
5210505|Timpson Public Library District|2003-07-01|library|0.5|false
5212503|Smith County Emergency Services District No. 2|2020-04-01|emergency services|1.5|false
5212512|Smith County Emergency Services District No. 2-A|2020-04-01|emergency services|0.5|false
5212521|Smith County Emergency Services District No. 2-B|2020-04-01|emergency services|0.25|false
5212530|Smith County Emergency Services District No. 1|2023-10-01|emergency services|1.5|false
5213511|Somervell County Assistance District|2022-04-01|assistance|2|false
5220503|Fort Worth Crime Control District|1995-10-01|crime control|0.5|false
5220512|Hurst Crime Control District|1996-01-01|crime control|0.5|true
5220521|Euless Crime Control District|1996-04-01|crime control|0.25|true
5220530|Haltom City Crime Control District|1996-04-01|crime control|0.25|false
5220549|North Richland Hills Crime Control District|1996-07-01|crime control|0.5|true
5220558|White Settlement Crime Control District|1996-07-01|crime control|0.5|false
5220567|Watauga Crime Control District|1996-07-01|crime control|0.5|true
5220576|River Oaks Crime Control District|1997-01-01|crime control|0.5|true
5220585|Saginaw Crime Control District|1998-04-01|crime control|0.375|false
5220594|Southlake Crime Control District|1998-04-01|crime control|0.125|false
5220601|Dalworthington Gardens Crime Control District|1999-04-01|crime control|0.5|true
5220610|Benbrook Library District|1999-10-01|library|0.5|false
5220629|Colleyville Crime Control District|1999-07-01|crime control|0.5|true
5220638|Forest Hill Library District|2000-07-01|library|0.25|false
5220647|Westworth Village Crime Control District|2000-10-01|crime control|0.5|false
5220665|Blue Mound Crime Control District|2001-10-01|crime control|0.5|false
5220674|Sansom Park Crime Control and Prevention District|2002-04-01|crime control|0.5|false
5220683|Keller Crime Control and Prevention District|2002-04-01|crime control|0.25|false
5220692|Everman Crime Control District|2002-10-01|crime control|0.25|false
5220709|Lake Worth Crime Control District|2004-07-01|crime control|0.25|false
5220718|Crowley Crime Control and Prevention District|2005-10-01|crime control|0.5|false
5220727|Richland Hills Crime Control and Prevention District|2006-04-01|crime control|0.375|true
5220736|Grapevine Crime Control and Prevention District|2007-04-01|crime control|0.5|false
5220745|Grand Prairie Crime Control and Prevention District|2007-10-01|crime control|0.25|true
5220754|Azle Municipal Development District|2013-10-01|municipal development|0.5|false
5220763|Tarrant County Emergency Services District No. 1|2024-04-01|emergency services|2|false
5221502|Tuscola Municipal Development District|2014-10-01|municipal development|0.25|false
5221511|Tuscola Crime Control and Prevention District|2014-10-01|crime control|0.5|false
5227506|Westbank Community Library District|1998-10-01|library|0.5|false
5227515|Wells Branch Community Library District|1999-07-01|library|0.5|false
5227524|Travis County Emergency Services District No. 2|2001-01-01|emergency services|0.5|false
5227533|Travis County Emergency Services District No. 4|2001-10-01|emergency services|1|false
5227542|Travis County Emergency Services District No. 11|2004-04-01|emergency services|1|false
5227551|Travis County Emergency Services District No. 3|2004-07-01|emergency services|2|false
5227560|Lake Travis Community Library District|2004-10-01|library|0.25|false
5227579|East Travis Gateway Library District|2007-04-01|library|0.5|false
5227588|Travis County Emergency Services District No. 8|2007-04-01|emergency services|0.75|false
5227597|Travis County Emergency Services District No. 5|2008-07-01|emergency services|1|false
5227604|Travis County Emergency Services District No. 6|2009-04-01|emergency services|1|false
5227613|Travis County Emergency Services District No. 11-A|2010-04-01|emergency services|1.5|false
5227622|Travis County Emergency Services District No. 6-A|2010-10-01|emergency services|1.75|false
5227631|Travis County Emergency Services District No. 5-A|2011-04-01|emergency services|2|false
5227640|Travis County Emergency Services District No. 12|2012-10-01|emergency services|0.5|false
5227659|Travis County Emergency Services District No. 12-A|2013-10-01|emergency services|2|false
5227668|Travis County Emergency Services District No. 14|2013-10-01|emergency services|2|false
5227677|Travis County Emergency Services District No. 8-A|2013-10-01|emergency services|1.75|false
5227686|Travis County Emergency Services District No. 4-A|2014-04-01|emergency services|2|false
5227695|Travis County Emergency Services District No. 2-A|2014-10-01|emergency services|1|false
5227702|Travis County Emergency Services District No. 10|2015-10-01|emergency services|1.5|false
5227711|Sunset Valley Crime Control and Prevention District|2017-04-01|crime control|0.125|false
5227720|Travis County Emergency Services District No. 9|2017-10-01|emergency services|1.5|false
5227739|Travis County Emergency Services District No. 1|2021-07-01|emergency services|1|false
5227748|Travis County Emergency Services District No. 13|2022-10-01|emergency services|2|false
5227757|Bastrop-Travis Emergency Services District No. 1|2025-10-01|emergency services|2|false
5227766|Bastrop-Travis Emergency Services District No. 1-B|2025-10-01|emergency services|0.5|false
5229504|Tyler County Emergency Services District No. 2|2017-04-01|emergency services|1.5|false
5229513|Tyler County Emergency Services District No. 5|2022-10-01|emergency services|1.5|false
5229522|Tyler County Emergency Services District No. 4|2023-10-01|emergency services|1.5|false
5229531|Tyler County Emergency Services District No. 6|2026-04-01|emergency services|1.5|false
5229540|Village Mills Emergency Services District No. 8-A|2026-04-01|emergency services|1.5|false
5229559|Tyler County Emergency Services District No. 1|2026-07-01|emergency services|1.5|false
5230011|Big Sandy Municipal Development District|2018-01-01|municipal development|0.25|false
5232509|Uvalde County Health Services|1991-01-01|health services|0.5|false
5232518|Uvalde County Emergency Services District No. 2|2024-04-01|emergency services|1|false
5236505|Walker County Emergency Services District No. 2|2015-10-01|emergency services|1.5|false
5236514|Walker County Emergency Services District No. 1|2018-04-01|emergency services|1.5|false
5237504|Prairie View Crime Control and Prevention District|2007-04-01|crime control|0.25|false
5237513|Waller-Harris Emergency Services District No. 200|2021-04-01|emergency services|1|false
5237522|East Waller County Management District|2023-10-01|management|1|false
5237531|Pattison Municipal Development District|2024-04-01|municipal development|0.5|false
5246512|Liberty Hill Public Library District|2003-07-01|library|0.25|false
5246521|Williamson County Emergency Services District No. 7|2009-10-01|emergency services|0.25|false
5246530|Williamson County Emergency Services District No. 1|2012-04-01|emergency services|1|false
5246549|Bartlett Municipal Development District|2014-07-01|municipal development|0.5|false
5246558|Granger Municipal Development District|2015-10-01|municipal development|0.5|false
5246567|Williamson County Emergency Services District No. 4|2016-04-01|emergency services|1.75|false
5246576|Williamson County Emergency Services District No. 3|2016-10-01|emergency services|2|false
5246585|Williamson County Emergency Services District No. 5|2017-04-01|emergency services|2|false
5246594|Williamson County Emergency Services District No. 7-A|2021-04-01|emergency services|2|false
5246601|Williamson County Emergency Services District No. 4-A|2021-10-01|emergency services|2|false
5246610|Williamson County Emergency Services District No. 10|2023-10-01|emergency services|0.75|false
5246629|Williamson County Emergency Services District No. 10-A|2023-10-01|emergency services|2|false
5246638|Williamson County Emergency Services District No. 6|2024-04-01|emergency services|2|false
5246647|Williamson County Emergency Services District No. 6-A|2024-04-01|emergency services|1|false
5246656|Williamson County Emergency Services District No. 8|2025-04-01|emergency services|2|false
5246665|Williamson County Emergency Services District No. 8-A|2025-04-01|emergency services|1.75|false
5246674|Williamson County Emergency Services District No. 2|2025-10-01|emergency services|2|false
5246683|Williamson County Emergency Services District No. 2-A|2025-10-01|emergency services|1|false
5246692|Williamson County Emergency Services District No. 9|2025-10-01|emergency services|2|false
5246709|Williamson County Emergency Services District No. 9-A|2025-10-01|emergency services|1.75|false
5246718|Williamson County Emergency Services District No. 9-B|2025-10-01|emergency services|0.5|false
5247502|La Vernia Municipal Development District|2008-04-01|municipal development|0.5|false
5247511|Wilson County Emergency Services District No. 2|2015-04-01|emergency services|2|false
5247520|Wilson County Emergency Services District No. 1|2020-04-01|emergency services|1|false
5247539|Wilson County Emergency Services District No. 3|2021-04-01|emergency services|1|false
5247548|Wilson County Emergency Services District No. 4|2024-04-01|emergency services|0.75|false
5248501|Winkler County Health Services|1996-04-01|health services|0.5|false
5248510|Kermit Municipal Development District|2026-04-01|municipal development|0.5|false
5249500|Newark Municipal Development District|2017-10-01|municipal development|0.5|false
5249519|Boyd Municipal Development District|2018-10-01|municipal development|0.5|false
5249528|Wise County Emergency Services District No. 2|2023-10-01|emergency services|1.5|false
5249537|Aurora Municipal Development District|2024-07-01|municipal development|0.5|false
5249546|Wise County Emergency Services District No. 1|2024-10-01|emergency services|1.5|false
5249555|Wise County Emergency Services District No. 1-A|2024-10-01|emergency services|1|false
5253503|Zapata County Assistance District|2015-04-01|assistance|2|false
5254502|Zavala County Assistance District|2014-01-01|assistance|0.5|false
$districts$;
    -- code | name | the city's USGS number | from | rate | what still charges there (kind:code, comma between) | known when that is the whole list
    c_areas CONSTANT text := $areas$
6008609|Sealy/Austin County Emergency Services District No. 2|02411852|2022-04-01|1.5|county:48015|known
6011604|Elgin/Bastrop-Travis Emergency Services District No. 1-A|02410423|2026-04-01|1.5|county:48021|known
6014601|Belton/Salado Public Library District|02409828|2001-04-01|1.5|county:48027|known
6014610|Killeen/Salado Public Library District|02411542|2016-01-01|1.5|county:48027|known
6015619|Somerset/Bexar County Emergency Services District No. 5|02411926|2019-07-01|2||known
6016609|Johnson City/Blanco County North Library District|02410146|2005-07-01|1.5|county:48031|known
6016618|Blanco/Blanco County South Library District|02409862|2006-07-01|1.5|county:48031|known
6016627|Johnson City/Blanco County Emergency Services District No. 1|02410146|2021-10-01|1|county:48031,special_purpose_district:5016510|known
6046603|Fair Oaks Ranch/Bulverde Area Rural Library District|02410473|2008-10-01|1.5|county:48091|known
6046612|Bulverde/Comal County Emergency Services District No. 5-A|02409937|2010-10-01|1|county:48091,special_purpose_district:5046514|known
6046621|Bulverde/Comal County Emergency Services District No. 4|02409937|2015-07-01|1|county:48091,special_purpose_district:5046514|known
6046630|Bulverde/Comal County Emergency Services District No. 5|02409937|2011-04-01|1|county:48091,special_purpose_district:5046514|known
6061612|Bartonville/Denton County Development District No. 4|02411664|2007-04-01|2||known
6068606|Odessa/Ector County Assistance District|02411303|2019-04-01|1.25|special_purpose_district:5068508|known
6070602|Venus/Ellis County Emergency Services District No. 2|02413426|2026-04-01|2||known
6079612|Orchard/Fort Bend County Assistance District 19|02411330|2022-01-01|2||known
6079621|Needville/Fort Bend County Assistance District No. 20|02411221|2024-10-01|2||known
6079630|Rosenberg/Fort Bend County Assistance District No. 12|02410999|2025-01-01|2||known
6079649|Houston/Fort Bend County Assistance District No. 4|02410796|2025-07-01|1|transit_authority:3101990|known
6089601|Nixon/Gonzales County Emergency Services District No. 1|02411257|2025-01-01|0.375|county:48177,special_purpose_district:5089521|known
6094604|Universal City/Guadalupe County|02412134|2024-07-01|2||known
6100607|Lumberton/Hardin County Emergency Services District No. 2|02410897|2011-01-01|2||known
6100615|Kountze/Hardin County Emergency Services District No. 1|02411558|2024-04-01|2||known
6100624|Silsbee/Hardin County Emergency Services District No. 6|02411901|2024-10-01|2||known
6101605|Waller/Waller-Harris Emergency Services District 200|02412170|2022-01-01|2||known
6105004|Uhland/Caldwell Hays County Emergency Services District No. 1|02412124|2016-10-01|1.5|county:48209|known
6105013|Uhland/Caldwell Hays County Emergency Services District No. 1-A|02412124|2016-10-01|1.5|county:48209|known
6105022|Dripping Springs/Hays County Emergency Services District No. 6|02410357|2018-01-01|1.25|county:48209,special_purpose_district:5105512|known
6105031|Kyle/Hays County Emergency Services District No. 5-A|02411564|2019-01-01|1.5|county:48209|known
6105040|Dripping Springs/Hays County Emergency Services District No. 6-A|02410357|2019-07-01|0.75|county:48209,special_purpose_district:5105512,special_purpose_district:5105610|known
6105059|Kyle/Caldwell Hays County Emergency Services District No. 1-A|02411564|2022-01-01|1.5|county:48209|known
6105610|Buda/Hays County Emergency Services District No. 8|02409930|2010-01-01|1.5|county:48209|known
6105620|Kyle/Hays County Emergency Services District No. 8|02411564|2010-01-01|1.5|county:48209|known
6105638|Austin/Hays County|02409761|2013-04-01|1|transit_authority:3227999|known
6105647|Buda/Hays County Emergency Services District No. 8-A|02409930|2014-01-01|1.5|county:48209|known
6105656|Kyle/Caldwell Hays County Emergency Services District No. 1|02411564|2014-04-01|1.5|county:48209|known
6105665|Kyle/Hays County Emergency Services District No. 5|02411564|2014-04-01|1.5|county:48209|known
6105674|Kyle/Hays County Emergency Services District No. 8-A|02411564|2014-04-01|1.5|county:48209|known
6105683|Niederwald/Caldwell Hays County Emergency Services District No. 1-A|02411256|2016-01-01|1.5|county:48209|known
6105692|Kyle/Hays County Emergency Services District No. 3|02411564|2016-10-01|1.5|county:48209|known
6109607|Abbott/Hill County Emergency Services District 2-A|02409653|2022-10-01|1.5|county:48217|known
6109616|Itasca/Hill County Emergency Services District No. 2-A|02410124|2023-01-01|1.5||
6109625|Abbott/Hill County Emergency Services District 2-A (1)|02409653|2026-07-01|1|county:48217,special_purpose_district:5109536|known
6116608|Royse City/Hunt County|02411012|2004-01-01|2||known
6116617|Farmersville/Hunt County|02410486|2026-07-01|2||known
6126606|Alvarado/Johnson County Emergency Services District 1-B|02409691|2022-04-01|2||known
6126615|Keene/Johnson County Emergency Services District No. 1-B|02410170|2024-01-01|2||known
6126624|Godley/Johnson County Emergency Services District No. 1-B|02410607|2024-07-01|2||known
6126633|Venus/Johnson County Emergency Services District No. 1-B|02413426|2026-04-01|2||known
6137603|Corpus Christi/Kleberg County|02410234|2002-07-01|1.375|special_purpose_district:5178505,transit_authority:3178998|known
6163619|Castroville/Medina County Emergency Services District No. 1|02409411|2017-07-01|1.5|county:48325|known
6163628|Hondo/Medina County Emergency Services District No. 6|02410784|2018-04-01|1.5|county:48325|known
6163637|San Antonio/Medina County|02411774|2026-01-01|1.125|transit_authority:3015664,transit_authority:3015995|known
6170601|Willis/Montgomery County Emergency Services District No. 1|02412269|2009-04-01|2||known
6170610|Oak Ridge North/Montgomery County Emergency Services District No. 8|02411290|2014-01-01|2||known
6170629|Magnolia/Montgomery County Emergency Services District No. 10|02410910|2015-01-01|2||known
6170638|Cleveland/East Montgomery County Improvement District|02409482|2016-07-01|2||known
6170647|Cleveland/East Montgomery County Improvement District A|02409482|2016-07-01|2||known
6170656|Montgomery/Montgomery County Emergency Services District No. 2|02411148|2018-07-01|2||known
6170665|Willis/Montgomery County Emergency Services District No. 1(1)|02412269|2021-10-01|2||known
6170674|Todd Mission/Montgomery County Emergency Services District No. 10|02412074|2026-01-01|2||known
6184605|Fort Worth/Parker County|02410531|2010-10-01|1|special_purpose_district:5220503,transit_authority:3220996|known
6184614|Springtown/Parker County Emergency Services District No. 1|02411962|2021-01-01|1.5|county:48367|known
6184623|Springtown/Parker County Emergency Services District No. 1-A|02411962|2021-10-01|1.5|county:48367|known
6184632|Willow Park/Parker County Emergency Services District No. 1-A|02412271|2024-07-01|1.5|county:48367|known
6188601|Amarillo/Potter County Assistance District No. 1|02409694|2024-07-01|2||known
6191606|Amarillo/Randall County Assistance District No. 1|02409694|2012-10-01|2||known
6191615|Canyon/Randall County Assistance District No. 1|02409978|2012-10-01|2||known
6195602|Pecos/Reeves County Assistance District No. 1|02411397|2021-01-01|1.5|special_purpose_district:5195504|known
6199519|Rockwall/Rockwall County Public Safety & Fire Assistance District|02410982|2008-07-01|2||known
6199608|Heath/Rockwall County Public Safety & Fire Assistance District|02410729|2007-10-01|2||known
6199626|Royse City/Rockwall County Public Safety & Fire Assistance District|02411012|2012-07-01|2||known
6199635|Fate/Rockwall County Assistance District|02410491|2016-04-01|1.5|special_purpose_district:5199519|known
6199644|McLendon-Chisholm/Rockwall County Public Safety & Fire Assistance District|01388560|2024-01-01|2||known
6212601|Bullard/Smith County Emergency Services District No. 2|02411742|2024-01-01|1.5|county:48423|known
6212610|Lindale/Smith County Emergency Services District No. 1|02412900|2024-01-01|1.5|county:48423|known
6213600|Glen Rose/Somervell County Assistance District|02410595|2024-10-01|2||known
6227007|Manor/Travis County Emergency Services District No. 12-A|02411022|2017-01-01|2||known
6227025|Bee Cave/Travis County Emergency Services District No. 10|02413532|2020-01-01|1.5|special_purpose_district:5227506|known
6227034|Bee Cave/Travis County Emergency Services District No. 3|02413532|2020-01-01|2||known
6227043|Jonestown/Travis County Emergency Services District 1|02410148|2022-10-01|1|transit_authority:3227999|known
6227052|Webberville/Travis County Emergency Services District No. 12-A|02413600|2023-01-01|2||known
6227061|Buda/Travis County Emergency Services District No. 5-A|02409930|2025-07-01|2||known
6227070|Briarcliff/Travis County Emergency Services District No. 8-A|02413535|2026-01-01|1.75|special_purpose_district:5227560|known
6227089|Elgin/Travis County Emergency Services District No. 13|02410423|2026-04-01|2||known
6227098|Elgin/Bastrop-Travis Emergency Services District No. 1|02410423|2026-04-01|2||known
6227105|Buda/Travis County Emergency Services District No. 11|02409930|2026-07-01|2||known
6227604|Austin/Westbank Community Library District|02409761|2001-07-01|1|transit_authority:3227999|known
6227613|Bee Cave/Lake Travis Library District|02413532|2008-01-01|2||known
6227622|Hutto/Travis County Emergency Services District No. 2|02410085|2016-10-01|1|transit_authority:3227999|known
6227631|Lakeway/Travis County Emergency Services District No. 6|02411612|2010-07-01|1.75|special_purpose_district:5227560|known
6227640|Bee Cave/Travis County Emergency Services District No. 6-A|02413532|2011-07-01|2||known
6227659|Lakeway/Travis County Emergency Services District No. 6-A|02411612|2011-07-01|1.75|special_purpose_district:5227560|known
6227668|Austin/East Travis Gateway Library District|02409761|2012-04-01|1|transit_authority:3227999|known
6227677|Lakeway/Travis County Emergency Services District No. 8|02411612|2010-07-01|1.75|special_purpose_district:5227560|known
6227686|Lakeway/Travis County Emergency Services District No. 8-A|02411612|2014-07-01|1.75|special_purpose_district:5227560|known
6227695|Pflugerville/Travis County Emergency Services District No. 2-A|02411411|2015-01-01|2||known
6237602|Hempstead/Waller-Harris Emergency Services District No. 200|02410740|2022-04-01|2||known
6237611|Prairie View/Waller-Harris Emergency Services District No. 200|02411485|2022-07-01|1.75|special_purpose_district:5237504|known
6237620|Simonton/Waller-Harris Emergency Services District No. 200|02411905|2024-07-01|2||known
6246004|Liberty Hill/Williamson County Emergency Services District No. 4-A|02410833|2026-01-01|2||known
6246601|Leander/Liberty Hill Public Library District|02410812|2015-10-01|1|transit_authority:3227999|known
6246610|Hutto/ Williamson County Emergency Services District 3|02410085|2017-04-01|2||known
6246629|Jarrell/Williamson County Emergency Services District No. 5|02410133|2017-10-01|2||known
6246638|Hutto/ Williamson County Emergency Services District 3 (1)|02410085|2018-10-01|2||known
6246647|Georgetown/Williamson County Emergency Services District No. 7|02410584|2022-04-01|2||known
6246656|Liberty Hill/Williamson County Emergency Services District No. 4|02410833|2023-10-01|1.75|special_purpose_district:5246512|known
6246665|Liberty Hill/Williamson County Emergency Services District No. 4 (1)|02410833|2023-10-01|2||known
6246674|Liberty Hill/Williamson County Emergency Services District No. 4 (2)|02410833|2023-10-01|1.75|special_purpose_district:5246512|known
6246683|Jarrell/Williamson County Emergency Services District No. 5 (1)|02410133|2024-01-01|2||known
6246692|Coupland/Williamson County Emergency Services District No. 10-A|02761637|2025-07-01|2||known
6249608|Fort Worth/Wise County|02410531|2002-07-01|1|special_purpose_district:5220503,transit_authority:3220996|known
$areas$;
BEGIN
    IF current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION 'v5.4.2-32: run under READ COMMITTED (got %)', current_setting('transaction_isolation');
    END IF;
    SELECT p.id INTO v_tx FROM public.places p
     WHERE p.kind_code = 'state' AND p.state_code = 'TX' AND p.place_code = 'TX' AND daterange(p.effective_from, p.effective_to, '[)') @> c_on;
    IF v_tx IS NULL THEN
        RAISE EXCEPTION 'v5.4.2-32 precondition: no Texas state place in force on %', c_on;
    END IF;

    CREATE TEMP TABLE p32_places ON COMMIT DROP AS
    SELECT 'municipality'::text AS kind, a[1] AS code, a[3] AS name, NULL::text AS city, a[4]::date AS since,
           CASE a[1] WHEN '01378050' THEN 'USGS federal codes file: community of Brock; levies a city sales tax (Comptroller rate file, 4th quarter 2026) (v5.4.2-32).'
                     WHEN '02832593' THEN 'USGS federal codes file: City of Bloomington, recorded 2025-07-02 (v5.4.2-32).'
                     WHEN '02413030' THEN 'USGS federal codes file: Town of Mustang; inactive, levies a city sales tax (Comptroller rate file, 4th quarter 2026) (v5.4.2-32).'
                     ELSE 'US Census Bureau 2025 Gazetteer, places of Texas (2025_gaz_place_48.txt, md5 ff029167c96b49c5b5224fa194f326e9): USGS number ' || a[1] || ' (v5.4.2-32).' END AS note
      FROM regexp_split_to_table(btrim(c_cities, E'\n'), E'\n') l, string_to_array(l, '|') a
    UNION ALL
    SELECT 'transit_authority', a[1], a[2], NULL, a[3]::date, 'Comptroller transit list, read 2026-12-29 (v5.4.2-32).'
      FROM regexp_split_to_table(btrim(c_transit, E'\n'), E'\n') l, string_to_array(l, '|') a
    UNION ALL
    SELECT 'special_purpose_district', a[1], a[2], NULL, a[3]::date,
           CASE WHEN a[1] = '5129612' THEN 'Comptroller city rate page, read 2026-12-29; not on the district list; dated from the first quarterly rate file that has it, the 3rd quarter of 2025 (v5.4.2-32).'
                WHEN a[1] IN ('5043553', '5043562') THEN 'Comptroller list of districts taxing residential gas, read 2026-12-29; not on the district list (v5.4.2-32).'
                ELSE 'Comptroller special purpose district list, read 2026-12-29 (v5.4.2-32).' END
      FROM regexp_split_to_table(btrim(c_districts, E'\n'), E'\n') l, string_to_array(l, '|') a
    UNION ALL
    SELECT 'combined_tax_area', a[1], a[2], a[3], a[4]::date, c_area
      FROM regexp_split_to_table(btrim(c_areas, E'\n'), E'\n') l, string_to_array(l, '|') a;

    CREATE TEMP TABLE p32_facts ON COMMIT DROP AS
    SELECT 'state'::text AS kind, 'TX'::text AS code, 'sales_tax_rate'::text AS fact, NULL::text AS key, '6.25'::jsonb AS value, c_on AS since, c_rate AS note
    UNION ALL SELECT 'state', 'TX', 'local_sales_tax_limit', NULL, '2', c_on, 'Comptroller rule 34 TAC 3.334(a)(27), two percent cap (v5.4.2-32).'
    UNION ALL SELECT 'county', a[1], f.fact, NULL, f.value, c_on, c_rate
      FROM regexp_split_to_table(btrim(c_counties, E'\n'), E'\n') l, string_to_array(l, '|') a,
           LATERAL (VALUES ('sales_tax_rate', a[2]::jsonb), ('tax_authority_code', to_jsonb(a[3]))) f(fact, value)
    UNION ALL SELECT 'municipality', a[1], f.fact, NULL, f.value, c_on, f.note
      FROM regexp_split_to_table(btrim(c_cities, E'\n'), E'\n') l, string_to_array(l, '|') a,
           LATERAL (VALUES ('census_place_code', to_jsonb(a[2]), CASE WHEN a[1] IN ('01378050', '02832593', '02413030') THEN 'USGS federal codes file (v5.4.2-32).' ELSE 'US Census Bureau 2025 Gazetteer, places of Texas (v5.4.2-32).' END),
                           ('tax_authority_code', to_jsonb(NULLIF(a[5], '')), c_rate),
                           ('sales_tax_rate', NULLIF(a[6], '')::jsonb, c_rate),
                           ('residential_gas_taxable', NULLIF(a[7], '')::jsonb, 'Comptroller list of cities taxing residential gas, read 2026-12-29; a city not on it does not (v5.4.2-32).')) f(fact, value, note)
     WHERE f.value IS NOT NULL
    UNION ALL SELECT 'transit_authority', a[1], 'sales_tax_rate', NULL, a[4]::jsonb, c_on, c_rate
      FROM regexp_split_to_table(btrim(c_transit, E'\n'), E'\n') l, string_to_array(l, '|') a
    UNION ALL SELECT 'special_purpose_district', a[1], f.fact, NULL, f.value, f.since, f.note
      FROM regexp_split_to_table(btrim(c_districts, E'\n'), E'\n') l, string_to_array(l, '|') a,
           LATERAL (VALUES ('special_district_type', to_jsonb(a[4]), a[3]::date, 'Comptroller special purpose district list: read from the district''s name (v5.4.2-32).'),
                           ('sales_tax_rate', a[5]::jsonb, c_on, c_rate),
                           ('residential_gas_taxable', a[6]::jsonb, c_on, 'Comptroller list of districts taxing residential gas, read 2026-12-29; a district not on it does not (v5.4.2-32).')) f(fact, value, since, note)
    UNION ALL SELECT 'combined_tax_area', a[1], 'sales_tax_rate', NULL, a[5]::jsonb, c_on,
                     CASE a[1] WHEN '6016627' THEN 'Comptroller combined-area list, read 2026-12-29; not in the rate file (v5.4.2-32).' ELSE c_rate END
      FROM regexp_split_to_table(btrim(c_areas, E'\n'), E'\n') l, string_to_array(l, '|') a
    UNION ALL SELECT 'combined_tax_area', a[1], 'sales_tax_also_charged', k, 'true', c_on, c_area
      FROM regexp_split_to_table(btrim(c_areas, E'\n'), E'\n') l, string_to_array(l, '|') a, unnest(string_to_array(a[6], ',')) k WHERE a[6] <> ''
    UNION ALL SELECT 'combined_tax_area', a[1], 'sales_tax_also_charged_known_before', NULL, to_jsonb(c_end), c_on, c_area
      FROM regexp_split_to_table(btrim(c_areas, E'\n'), E'\n') l, string_to_array(l, '|') a WHERE a[7] = 'known';

    -- What is there already must match; it is never overwritten.
    SELECT string_agg(x.what, '; ') INTO v_bad FROM (
        SELECT format('%s %s is already present on %s as %s, from %s, parent %s; the list has %s, from %s', n.kind, n.code, c_on, p.name, p.effective_from, coalesce(q.place_code, 'none'), n.name, n.since) AS what
          FROM p32_places n
          JOIN public.places p ON p.kind_code = n.kind AND p.state_code = 'TX' AND p.place_code = n.code AND daterange(p.effective_from, p.effective_to, '[)') @> c_on
          LEFT JOIN public.places q ON q.id = p.parent_place_id
         WHERE p.name <> n.name OR p.effective_from <> n.since OR q.place_code IS DISTINCT FROM coalesce(n.city, 'TX')
        UNION ALL
        SELECT format('%s %s has rows, none in force on %s', n.kind, n.code, c_on) FROM p32_places n
         WHERE EXISTS (SELECT 1 FROM public.places p WHERE p.kind_code = n.kind AND p.state_code = 'TX' AND p.place_code = n.code)
           AND NOT EXISTS (SELECT 1 FROM public.places p WHERE p.kind_code = n.kind AND p.state_code = 'TX' AND p.place_code = n.code AND daterange(p.effective_from, p.effective_to, '[)') @> c_on)
        UNION ALL
        SELECT format('%s %s: %s %s is already present on %s as %s; the list has %s', n.kind, n.code, n.fact, n.key, c_on, f.value, n.value)
          FROM p32_facts n
          JOIN public.places p ON p.kind_code = n.kind AND p.state_code = 'TX' AND p.place_code = n.code AND daterange(p.effective_from, p.effective_to, '[)') @> c_on
          JOIN public.place_facts f ON f.place_id = p.id AND f.fact_code = n.fact AND f.fact_key IS NOT DISTINCT FROM n.key AND daterange(f.effective_from, f.effective_to, '[)') @> c_on
         WHERE f.value <> n.value
        LIMIT 20) x;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION 'v5.4.2-32: the load does not overwrite: %', v_bad;
    END IF;

    -- Cities, authorities and districts under Texas, then the areas under their cities.
    INSERT INTO public.places (kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
    SELECT n.kind, 'TX', n.code, n.name, v_tx, n.since, n.note FROM p32_places n
     WHERE n.city IS NULL AND NOT EXISTS (SELECT 1 FROM public.places p WHERE p.kind_code = n.kind AND p.state_code = 'TX' AND p.place_code = n.code)
     ORDER BY n.kind, n.code;
    GET DIAGNOSTICS v_np = ROW_COUNT;
    INSERT INTO public.places (kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
    SELECT n.kind, 'TX', n.code, n.name, c.id, n.since, n.note FROM p32_places n
      LEFT JOIN public.places c ON c.kind_code = 'municipality' AND c.state_code = 'TX' AND c.place_code = n.city AND daterange(c.effective_from, c.effective_to, '[)') @> c_on
     WHERE n.city IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.places p WHERE p.kind_code = n.kind AND p.state_code = 'TX' AND p.place_code = n.code)
     ORDER BY n.code;
    GET DIAGNOSTICS v_nf = ROW_COUNT;
    v_np := v_np + v_nf;
    INSERT INTO public.place_facts (place_id, fact_code, fact_key, value, effective_from, source_note)
    SELECT p.id, n.fact, n.key, n.value, n.since, n.note FROM p32_facts n
      JOIN public.places p ON p.kind_code = n.kind AND p.state_code = 'TX' AND p.place_code = n.code AND daterange(p.effective_from, p.effective_to, '[)') @> c_on
     WHERE NOT EXISTS (SELECT 1 FROM public.place_facts f WHERE f.place_id = p.id AND f.fact_code = n.fact AND f.fact_key IS NOT DISTINCT FROM n.key
                                                            AND daterange(f.effective_from, f.effective_to, '[)') @> c_on)
     ORDER BY n.kind, n.code, n.fact, n.key;
    GET DIAGNOSTICS v_nf = ROW_COUNT;

    -- Postcondition (the guard), as of the load's date, read back from the tables.
    SELECT string_agg(x.what, '; ') INTO v_bad FROM (
        SELECT format('%s %s (%s) is not on the published lists', p.kind_code, p.place_code, p.name) AS what FROM public.places p
         WHERE p.state_code = 'TX' AND p.kind_code IN ('municipality', 'transit_authority', 'special_purpose_district', 'combined_tax_area')
           AND daterange(p.effective_from, p.effective_to, '[)') @> c_on
           AND NOT EXISTS (SELECT 1 FROM p32_places n WHERE n.kind = p.kind_code AND n.code = p.place_code)
        UNION ALL
        SELECT format('%s %s (%s) is missing, misnamed, misdated or misparented', n.kind, n.code, n.name) FROM p32_places n
         WHERE NOT EXISTS (SELECT 1 FROM public.places p JOIN public.places q ON q.id = p.parent_place_id
                            WHERE p.kind_code = n.kind AND p.state_code = 'TX' AND p.place_code = n.code AND p.name = n.name AND p.effective_from = n.since
                              AND q.place_code = coalesce(n.city, 'TX') AND daterange(p.effective_from, p.effective_to, '[)') @> c_on)
        UNION ALL
        SELECT format('%s %s has no %s %s of %s', n.kind, n.code, n.fact, n.key, n.value) FROM p32_facts n
         WHERE NOT EXISTS (SELECT 1 FROM public.places p JOIN public.place_facts f ON f.place_id = p.id
                            WHERE p.kind_code = n.kind AND p.state_code = 'TX' AND p.place_code = n.code AND daterange(p.effective_from, p.effective_to, '[)') @> c_on
                              AND f.fact_code = n.fact AND f.fact_key IS NOT DISTINCT FROM n.key AND f.value = n.value
                              AND daterange(f.effective_from, f.effective_to, '[)') @> c_on)
        UNION ALL
        SELECT format('%s %s (%s): %s %s of %s is not on the published lists', p.kind_code, p.place_code, p.name, f.fact_code, f.fact_key, f.value)
          FROM public.place_facts f JOIN public.places p ON p.id = f.place_id
         WHERE p.state_code = 'TX' AND f.fact_code IN (SELECT n.fact FROM p32_facts n)
           AND daterange(p.effective_from, p.effective_to, '[)') @> c_on AND daterange(f.effective_from, f.effective_to, '[)') @> c_on
           AND NOT EXISTS (SELECT 1 FROM p32_facts n WHERE n.kind = p.kind_code AND n.code = p.place_code AND n.fact = f.fact_code AND n.key IS NOT DISTINCT FROM f.fact_key)
        UNION ALL
        SELECT format('combined area %s adds to %s, not the limit', t.code, t.total) FROM (
            SELECT p.place_code AS code, (r.value #>> '{}')::numeric + coalesce((
                       SELECT sum((o.value #>> '{}')::numeric) FROM public.place_facts k
                         JOIN public.places q ON q.state_code = 'TX' AND k.fact_key = q.kind_code || ':' || q.place_code AND daterange(q.effective_from, q.effective_to, '[)') @> c_on
                         JOIN public.place_facts o ON o.place_id = q.id AND o.fact_code = 'sales_tax_rate' AND daterange(o.effective_from, o.effective_to, '[)') @> c_on
                        WHERE k.place_id = p.id AND k.fact_code = 'sales_tax_also_charged' AND k.value = 'true'::jsonb AND daterange(k.effective_from, k.effective_to, '[)') @> c_on), 0) AS total
              FROM public.places p
              JOIN public.place_facts w ON w.place_id = p.id AND w.fact_code = 'sales_tax_also_charged_known_before' AND daterange(w.effective_from, w.effective_to, '[)') @> c_on
              JOIN public.place_facts r ON r.place_id = p.id AND r.fact_code = 'sales_tax_rate' AND daterange(r.effective_from, r.effective_to, '[)') @> c_on
             WHERE p.kind_code = 'combined_tax_area' AND p.state_code = 'TX' AND daterange(p.effective_from, p.effective_to, '[)') @> c_on) t
         WHERE t.total IS DISTINCT FROM (SELECT (f.value #>> '{}')::numeric FROM public.place_facts f
                                          WHERE f.place_id = v_tx AND f.fact_code = 'local_sales_tax_limit' AND daterange(f.effective_from, f.effective_to, '[)') @> c_on)
        UNION ALL
        SELECT format('combined area %s names %s, which one premise cannot all be recorded in', t.code, string_agg(t.key, ' and ' ORDER BY t.key)) FROM (
            SELECT p.place_code AS code, k.fact_key AS key, g.exclusivity_group AS grp FROM public.places p
              JOIN public.place_facts k ON k.place_id = p.id AND k.fact_code = 'sales_tax_also_charged' AND k.value = 'true'::jsonb AND daterange(k.effective_from, k.effective_to, '[)') @> c_on
              JOIN public.place_kinds g ON g.kind_code = split_part(k.fact_key, ':', 1)
             WHERE p.kind_code = 'combined_tax_area' AND p.state_code = 'TX' AND daterange(p.effective_from, p.effective_to, '[)') @> c_on) t
         WHERE t.grp IS NOT NULL
         GROUP BY t.code, t.grp
        HAVING count(*) > 1 OR t.grp = (SELECT g.exclusivity_group FROM public.place_kinds g WHERE g.kind_code = 'combined_tax_area')
        LIMIT 20) x;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION 'v5.4.2-32 postcondition: %', v_bad;
    END IF;
    RAISE NOTICE 'v5.4.2-32: % places and % facts loaded', v_np, v_nf;
    DROP TABLE p32_places, p32_facts;
END
$load32$;

-- ----------------------------------------------------------------------------
-- 3. The places whose sales tax is charged at a premise
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.combined_area_list_known(p_area_id uuid, p_on date, p_recorded_at timestamp with time zone) RETURNS boolean
    LANGUAGE plpgsql STABLE
    SET search_path = public, pg_temp
    AS $$
BEGIN
    IF p_area_id IS NULL OR p_on IS NULL OR p_recorded_at IS NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = 'combined_area_list_known: every argument is required (v5.4.2-32)',
            ERRCODE = 'null_value_not_allowed';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.places p WHERE p.id = p_area_id AND p.kind_code = 'combined_tax_area') THEN
        RAISE EXCEPTION USING
            MESSAGE = format('combined_area_list_known: place %s is no combined tax area (v5.4.2-32)', p_area_id),
            ERRCODE = 'invalid_parameter_value';
    END IF;
    RETURN EXISTS (SELECT 1 FROM public.place_facts f
                    WHERE f.place_id = p_area_id AND f.fact_code = 'sales_tax_also_charged_known_before'
                      AND f.created_at <= p_recorded_at
                      AND daterange(f.effective_from, public.end_as_known(f.effective_to, f.closed_at, p_recorded_at), '[)') @> p_on
                      -- its quarter's end holds even where a close is not yet known
                      AND CASE WHEN f.value #>> '{}' ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN p_on < (f.value #>> '{}')::date ELSE false END);
END;
$$;
COMMENT ON FUNCTION public.combined_area_list_known(uuid, date, timestamp with time zone) IS
    'v5.4.2-32 (Ryan 2026-12-30). Whether it is known which other places still charge their sales tax in a combined tax area on a date, as known at an instant (its sales_tax_also_charged_known_before fact: in force on the date, and the date before the day it names, the end of the quarter the list was read for). An empty list that is known is an answer; no word on the list is not. Every argument required; refuses a place that is no combined tax area.';

CREATE OR REPLACE FUNCTION public.combined_area_admits(p_area_id uuid, p_place_kind text, p_place_code text, p_on date, p_recorded_at timestamp with time zone) RETURNS boolean
    LANGUAGE plpgsql STABLE
    SET search_path = public, pg_temp
    AS $$
DECLARE
    v_code text;
BEGIN
    IF p_area_id IS NULL OR p_place_kind IS NULL OR p_place_code IS NULL OR p_on IS NULL OR p_recorded_at IS NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = 'combined_area_admits: every argument is required (v5.4.2-32)',
            ERRCODE = 'null_value_not_allowed';
    END IF;
    -- Refused for the state and the area too: the lookup asks about the area
    -- itself at every premise in one, so no premise there gets a part answer.
    IF NOT public.combined_area_list_known(p_area_id, p_on, p_recorded_at) THEN
        SELECT p.place_code INTO v_code FROM public.places p WHERE p.id = p_area_id;
        RAISE EXCEPTION USING
            MESSAGE = format('combined_area_admits: which other places charge sales tax in combined tax area %s is not known on %s (as recorded by %s) (v5.4.2-32)', v_code, p_on, p_recorded_at),
            ERRCODE = 'no_data_found',
            HINT = 'The sales tax there cannot be worked out: the bill stops until the area''s list for that date is recorded (sales_tax_also_charged_known_before).';
    END IF;
    -- The state charges everywhere; the area charges itself; another place
    -- only where the area's facts say so, on the date, as known at the instant.
    RETURN p_place_kind = 'state'
        OR (p_place_kind = 'combined_tax_area' AND EXISTS (SELECT 1 FROM public.places p WHERE p.id = p_area_id AND p.place_code = p_place_code))
        OR EXISTS (SELECT 1 FROM public.place_facts f
                    WHERE f.place_id = p_area_id AND f.fact_code = 'sales_tax_also_charged'
                      AND f.fact_key = p_place_kind || ':' || p_place_code AND f.value = 'true'::jsonb
                      AND f.created_at <= p_recorded_at
                      AND daterange(f.effective_from, public.end_as_known(f.effective_to, f.closed_at, p_recorded_at), '[)') @> p_on);
END;
$$;
COMMENT ON FUNCTION public.combined_area_admits(uuid, text, text, date, timestamp with time zone) IS
    'v5.4.2-32. Whether a place charges its sales tax inside a combined tax area on a date, as known at an instant: the state and the area itself always, another place only when the area''s sales_tax_also_charged facts say so. Refuses (P0002) when that list is not known on the date (combined_area_list_known), a NULL argument, and a place that is no combined tax area.';

CREATE OR REPLACE FUNCTION public.sales_tax_places_as_of(p_service_location_id uuid, p_on date, p_recorded_at timestamp with time zone)
    RETURNS TABLE (place_id uuid, kind_code text, state_code text, place_code text, name text)
    LANGUAGE plpgsql STABLE
    SET search_path = public, pg_temp
    AS $$
DECLARE
    v_ids     uuid[];
    v_area    uuid;
    v_missing text;
BEGIN
    IF p_service_location_id IS NULL OR p_on IS NULL OR p_recorded_at IS NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = 'sales_tax_places_as_of: the premise, the date and the recorded-at instant are required (v5.4.2-32)',
            ERRCODE = 'null_value_not_allowed';
    END IF;
    SELECT array_agg(w.place_id) INTO v_ids
      FROM public.premise_places_as_of(p_service_location_id, p_on, 'tax', p_recorded_at) w
      JOIN public.tax_kinds t ON t.tax_kind = 'sales_tax' AND w.kind_code = ANY (t.place_kinds)
     WHERE w.relation = 'within';
    v_area := (SELECT p.id FROM public.places p WHERE p.id = ANY (v_ids) AND p.kind_code = 'combined_tax_area');  -- one at most: its exclusive group
    -- A list that is known, and a place on it the premise is not recorded
    -- within as known at the instant: a bill read then would leave that tax
    -- off, and once the record is put right no report would say so. An area
    -- whose list is not known is refused below.
    IF v_area IS NOT NULL THEN
        IF public.combined_area_list_known(v_area, p_on, p_recorded_at) THEN
            SELECT string_agg(f.fact_key, ', ' ORDER BY f.fact_key) INTO v_missing FROM public.place_facts f
             WHERE f.place_id = v_area AND f.fact_code = 'sales_tax_also_charged' AND f.value = 'true'::jsonb
               AND f.created_at <= p_recorded_at
               AND daterange(f.effective_from, public.end_as_known(f.effective_to, f.closed_at, p_recorded_at), '[)') @> p_on
               AND NOT EXISTS (SELECT 1 FROM public.places p WHERE p.id = ANY (v_ids) AND p.kind_code || ':' || p.place_code = f.fact_key);
            IF v_missing IS NOT NULL THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('sales_tax_places_as_of: premise %s is in a combined tax area where other places charge too, and is not recorded within %s on %s (as recorded by %s) (v5.4.2-32)', p_service_location_id, v_missing, p_on, p_recorded_at),
                    ERRCODE = 'no_data_found',
                    HINT = 'The sales tax there would be short: the bill stops until the premise is recorded in each, or its area or the area''s list is corrected.';
            END IF;
        END IF;
    END IF;
    RETURN QUERY
    SELECT p.id, p.kind_code, p.state_code, p.place_code, p.name FROM public.places p
     WHERE p.id = ANY (v_ids)
       AND CASE WHEN v_area IS NULL THEN true
                ELSE public.combined_area_admits(v_area, p.kind_code, p.place_code, p_on, p_recorded_at) END;
END;
$$;
COMMENT ON FUNCTION public.sales_tax_places_as_of(uuid, date, timestamp with time zone) IS
    'v5.4.2-32 (Ryan 2026-12-29; 34 TAC 3.334(g)(2)). The places whose sales tax is charged at a premise on a date, as known at an instant: the state and each place of a kind that levies sales tax that the premise is recorded within on the tax axis; but in a combined tax area only the state, the area, and the places its facts say still charge there. A place the area silences stays recorded and is left out here, so the core reads this and never the memberships. It names places, not rates: the utility''s own levy bills (tax_levy_as_of). Refuses what premise_places_as_of refuses, and (P0002) a premise in a combined tax area whose list is not known on the date, never read as "nothing else charges", or whose list names a place the premise is not recorded within on the date, as known at the instant: the answer would be short (sales_tax_premise_gaps lists both, as recorded now); every argument required; invoker rights, RLS applies.';

-- ----------------------------------------------------------------------------
-- 4. Premises whose sales tax passes the limit, cannot be told, or is short
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.sales_tax_premise_gaps(p_tenant_id uuid, p_on date)
    RETURNS TABLE (service_location_id uuid, problem text, service_type text, system_kind text, customer_type text, local_rate_percent numeric, limit_percent numeric, places text[])
    LANGUAGE plpgsql STABLE
    SET search_path = public, pg_temp
    AS $$
BEGIN
    IF p_tenant_id IS NULL OR p_on IS NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = 'sales_tax_premise_gaps: the utility and the date are required (v5.4.2-32)',
            ERRCODE = 'null_value_not_allowed';
    END IF;
    RETURN QUERY
    WITH recorded AS MATERIALIZED (   -- the tax places the premises are in
        SELECT m.service_location_id AS id, p.id AS pid, p.kind_code AS kind, p.place_code AS code, p.state_code AS state, p.name
          FROM public.premise_place_memberships m
          JOIN public.places p ON p.id = m.place_id
         WHERE m.tenant_id = p_tenant_id AND m.axis = 'tax' AND m.relation = 'within' AND m.voided_at IS NULL
           AND daterange(m.valid_from, m.valid_to, '[)') @> p_on
    ), area AS MATERIALIZED (
        SELECT r.id, r.pid, r.state, r.name, public.combined_area_list_known(r.pid, p_on, 'infinity'::timestamptz) AS known
          FROM recorded r WHERE r.kind = 'combined_tax_area'
    ), premise AS MATERIALIZED (      -- a premise with no tax place recorded pays no local tax and cannot be over
        SELECT l.id, c.customer_type AS ctype, upper(btrim(l.state)) AS state
          FROM public.service_locations l
          JOIN public.customers c ON c.id = l.customer_id
         WHERE l.tenant_id = p_tenant_id AND EXISTS (SELECT 1 FROM recorded r WHERE r.id = l.id)
    ), missing AS MATERIALIZED (
        -- In an area, and not in a place its list says still charges there.
        -- Known to be outside it is no excuse: the area or that record is wrong.
        SELECT a.id, coalesce(q.name, f.fact_key) AS name
          FROM area a
          JOIN public.place_facts f ON f.place_id = a.pid AND f.fact_code = 'sales_tax_also_charged' AND f.value = 'true'::jsonb
                                   AND daterange(f.effective_from, f.effective_to, '[)') @> p_on
          LEFT JOIN public.places q ON q.state_code = a.state AND q.kind_code || ':' || q.place_code = f.fact_key AND daterange(q.effective_from, q.effective_to, '[)') @> p_on
         WHERE a.known AND NOT EXISTS (SELECT 1 FROM recorded o WHERE o.id = a.id AND o.kind || ':' || o.code = f.fact_key)
    ), answerable AS MATERIALIZED (   -- picked first: the lookup refuses the others, and one refusal would end the report
        SELECT r.* FROM premise r WHERE NOT EXISTS (SELECT 1 FROM area a WHERE a.id = r.id AND NOT a.known)
                                    AND NOT EXISTS (SELECT 1 FROM missing n WHERE n.id = r.id)
    ), charged AS (
        SELECT r.id, r.ctype, r.state, t.service_type AS service, t.system_kind AS system, w.name, (t.terms ->> 'rate_percent')::numeric AS rate
          FROM answerable r
         CROSS JOIN LATERAL public.sales_tax_places_as_of(r.id, p_on, 'infinity'::timestamptz) w
          JOIN public.tax_levies t ON t.tenant_id = p_tenant_id AND t.tax_kind = 'sales_tax' AND t.state_code = w.state_code
                                  AND t.place_kind = w.kind_code AND t.place_code = w.place_code
                                  AND daterange(t.effective_from, t.effective_to, '[)') @> p_on
         WHERE w.kind_code <> 'state'
           AND (r.ctype <> 'residential' OR (t.terms ->> 'reaches_residential')::boolean)
    ), lim AS MATERIALIZED (          -- read once, not once a row
        SELECT s.state_code AS state, (f.value #>> '{}')::numeric AS pct FROM public.places s
          JOIN public.place_facts f ON f.place_id = s.id AND f.fact_code = 'local_sales_tax_limit' AND daterange(f.effective_from, f.effective_to, '[)') @> p_on
         WHERE s.kind_code = 'state' AND daterange(s.effective_from, s.effective_to, '[)') @> p_on
    )
    SELECT x.id, CASE WHEN lim.pct IS NULL THEN 'limit_not_known' ELSE 'over_limit' END, x.service, x.system, x.ctype, sum(x.rate), lim.pct, array_agg(x.name ORDER BY x.name)
      FROM charged x
      LEFT JOIN lim ON lim.state = x.state
     GROUP BY x.id, x.service, x.system, x.ctype, lim.pct
    HAVING lim.pct IS NULL OR sum(x.rate) > lim.pct
    UNION ALL
    SELECT r.id, 'area_list_not_known', NULL, NULL, r.ctype, NULL, NULL, array_agg(a.name ORDER BY a.name)
      FROM premise r JOIN area a ON a.id = r.id AND NOT a.known
     GROUP BY r.id, r.ctype
    UNION ALL
    SELECT r.id, 'area_place_not_recorded', NULL, NULL, r.ctype, NULL, NULL, array_agg(n.name ORDER BY n.name)
      FROM premise r JOIN missing n ON n.id = r.id
     GROUP BY r.id, r.ctype
     ORDER BY 1, 2, 3, 4;
END;
$$;
COMMENT ON FUNCTION public.sales_tax_premise_gaps(uuid, date) IS
    'v5.4.2-32. Premises whose sales tax is wrong or cannot be told as recorded, on p_on. problem = over_limit (Ryan 2026-12-29: such a bill stops): for a service and system, the utility''s own local sales tax rows that would be charged (sales_tax_places_as_of; the state''s own tax left out) add to more than the state''s limit (local_sales_tax_limit), with the total, the limit and the places; a record is wrong, usually a combined tax area nobody recorded, sometimes a levy or a published fact. limit_not_known: local rows would be charged and no limit is recorded for the date. area_list_not_known (Ryan 2026-12-30): the premise is in a combined tax area and what else charges there is not known on the date; places names the area. area_place_not_recorded: the premise is in a combined tax area and not recorded within a place its facts say still charges there, so the lookup refuses; places names them, and the limit is not judged until they are recorded. A residential customer counts only rows that reach homes; the customer type is as it stands now. A place with no row of the utility''s counts nothing here (tax_levy_reference_gaps finds it). It reads what is committed now, so a clean report never replaces the bill''s own stop. Run it before billing, for the date the bills read; both arguments required; invoker rights, RLS applies: with no user set it returns no rows, which is not a clean report.';

-- ----------------------------------------------------------------------------
-- 5. The published-rate report reads the combined areas
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.tax_levy_reference_gaps(p_tenant_id uuid, p_on date)
    RETURNS TABLE (levy_id uuid, place_kind text, place_code text, levy_rate_percent numeric, reference_rate_percent numeric, reference_source text)
    LANGUAGE plpgsql STABLE
    SET search_path = public, pg_temp
    AS $$
BEGIN
    IF p_tenant_id IS NULL OR p_on IS NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = 'tax_levy_reference_gaps: the utility and the date are required (v5.4.2-30)',
            ERRCODE = 'null_value_not_allowed';
    END IF;
    RETURN QUERY
    -- A levy whose rate differs from the published one.
    SELECT t.id, t.place_kind, t.place_code, (t.terms ->> 'rate_percent')::numeric, (f.value #>> '{}')::numeric, f.source_note
      FROM public.tax_levies t
      JOIN public.places p ON p.kind_code = t.place_kind AND p.state_code = t.state_code AND p.place_code = t.place_code
                          AND daterange(p.effective_from, p.effective_to, '[)') @> p_on
      JOIN public.place_facts f ON f.place_id = p.id AND f.fact_code = 'sales_tax_rate'
                               AND daterange(f.effective_from, f.effective_to, '[)') @> p_on
     WHERE t.tenant_id = p_tenant_id AND t.tax_kind = 'sales_tax'
       AND daterange(t.effective_from, t.effective_to, '[)') @> p_on
       AND (t.terms ->> 'rate_percent')::numeric IS DISTINCT FROM (f.value #>> '{}')::numeric
    UNION ALL
    -- r2 (review r1, Fable S6): a place the utility's premises are in (an open
    -- tax-axis membership on p_on, or the premise's state), publishing a rate
    -- on p_on, with no sales-tax levy of the utility in force: a published tax
    -- nobody approved (known limit L1).
    SELECT NULL::uuid, p.kind_code, p.place_code, NULL::numeric, (f.value #>> '{}')::numeric, f.source_note
      FROM public.places p
      JOIN public.place_facts f ON f.place_id = p.id AND f.fact_code = 'sales_tax_rate'
                               AND daterange(f.effective_from, f.effective_to, '[)') @> p_on
     WHERE daterange(p.effective_from, p.effective_to, '[)') @> p_on
       AND (EXISTS (SELECT 1 FROM public.premise_place_memberships m
                     WHERE m.place_id = p.id AND m.tenant_id = p_tenant_id AND m.axis = 'tax' AND m.voided_at IS NULL
                       AND m.relation = 'within'  -- v5.4.2-32: known to be outside is not in
                       AND daterange(m.valid_from, m.valid_to, '[)') @> p_on
                       -- v5.4.2-32: a combined tax area the premise is in silences the places its facts do not name;
                       -- one whose list is not known silences nothing (a false alarm, never a missed one)
                       AND NOT EXISTS (SELECT 1 FROM public.premise_place_memberships a
                                        WHERE a.service_location_id = m.service_location_id AND a.axis = 'tax' AND a.relation = 'within' AND a.voided_at IS NULL
                                          AND daterange(a.valid_from, a.valid_to, '[)') @> p_on
                                          AND CASE WHEN a.place_kind <> 'combined_tax_area' THEN false  -- first: the two below refuse any other place
                                                   WHEN public.combined_area_list_known(a.place_id, p_on, 'infinity'::timestamptz)
                                                   THEN NOT public.combined_area_admits(a.place_id, p.kind_code, p.place_code, p_on, 'infinity'::timestamptz) ELSE false END))
            OR (p.kind_code = 'state'
                AND EXISTS (SELECT 1 FROM public.service_locations l
                             WHERE l.tenant_id = p_tenant_id AND upper(btrim(l.state)) = p.state_code)))
       AND NOT EXISTS (SELECT 1 FROM public.tax_levies t
                        WHERE t.tenant_id = p_tenant_id AND t.tax_kind = 'sales_tax' AND t.state_code = p.state_code
                          AND t.place_kind = p.kind_code AND t.place_code = p.place_code
                          AND daterange(t.effective_from, t.effective_to, '[)') @> p_on)
     ORDER BY 2, 3;
END;
$$;
COMMENT ON FUNCTION public.tax_levy_reference_gaps(uuid, date) IS
    'v5.4.2-30 (Ryan 2026-09-30: the platform keeps the published value as a reference and reports a disagreement). On p_on: each sales-tax levy of the utility whose place carries a published sales_tax_rate that differs (both rates and the published value''s source); and (r2) each place the utility''s premises are in (an open tax-axis membership, or the premise''s state) that publishes a rate while the utility has no levy of it (levy_id and levy_rate_percent NULL); since v5.4.2-32 not a place a combined tax area silences at every such premise, nor one the premises are known to be outside; an area whose list is not known silences nothing. A report, never a refusal: the utility''s row bills. The second part reads memberships and premises as they stand now, counts every premise of the utility whatever its status, and does not look at service type: a place listed for an inactive premise is a false alarm, never a missed one. Both arguments required.';

REVOKE ALL ON FUNCTION public.combined_area_list_known(uuid, date, timestamp with time zone), public.combined_area_admits(uuid, text, text, date, timestamp with time zone), public.sales_tax_places_as_of(uuid, date, timestamp with time zone),
                       public.sales_tax_premise_gaps(uuid, date) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.combined_area_list_known(uuid, date, timestamp with time zone), public.combined_area_admits(uuid, text, text, date, timestamp with time zone), public.sales_tax_places_as_of(uuid, date, timestamp with time zone),
                          public.sales_tax_premise_gaps(uuid, date) TO tally_app, tally_core;
$frozen32$;
  RAISE NOTICE '%: accepted', label;
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE '%: SQLSTATE=% message=%', label, SQLSTATE, SQLERRM;
END $replay$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app, tally_core;
CREATE TEMP TABLE before_replay AS
 SELECT 'places' AS tab,to_jsonb(p)::text AS row_text FROM public.places p
 UNION ALL SELECT 'facts',to_jsonb(f)::text FROM public.place_facts f
 UNION ALL SELECT 'kinds',to_jsonb(k)::text FROM public.place_kinds k
 UNION ALL SELECT 'fact_kinds',to_jsonb(k)::text FROM public.place_fact_kinds k
 UNION ALL SELECT 'tax_kinds',to_jsonb(k)::text FROM public.tax_kinds k;
SELECT pg_temp.reapply('full baseline reapply');
SELECT pg_temp.observe('baseline rows unchanged in both directions', $q$
 WITH after_replay AS (
 SELECT 'places' AS tab,to_jsonb(p)::text AS row_text FROM public.places p
 UNION ALL SELECT 'facts',to_jsonb(f)::text FROM public.place_facts f
 UNION ALL SELECT 'kinds',to_jsonb(k)::text FROM public.place_kinds k
 UNION ALL SELECT 'fact_kinds',to_jsonb(k)::text FROM public.place_fact_kinds k
 UNION ALL SELECT 'tax_kinds',to_jsonb(k)::text FROM public.tax_kinds k)
 SELECT NOT EXISTS ((TABLE before_replay EXCEPT TABLE after_replay) UNION ALL (TABLE after_replay EXCEPT TABLE before_replay)) AS unchanged
$q$);
SAVEPOINT future;
UPDATE public.place_facts SET effective_to='2027-01-01'
 WHERE place_id=pg_temp.pl('combined_tax_area','6109625') AND fact_code='sales_tax_also_charged_known_before' AND effective_to IS NULL;
INSERT INTO public.place_facts(place_id,fact_code,value,effective_from,source_note)
 VALUES(pg_temp.pl('combined_tax_area','6109625'),'sales_tax_also_charged_known_before','"2027-04-01"','2027-01-01','Codex next quarter');
UPDATE public.place_facts SET effective_to='2026-11-15'
 WHERE place_id=pg_temp.pl('combined_tax_area','6191606') AND fact_code='sales_tax_also_charged_known_before' AND effective_to IS NULL;
CREATE TEMP TABLE lifecycle_before AS SELECT to_jsonb(f)::text AS row_text FROM public.place_facts f;
SELECT pg_temp.reapply('next quarter and midquarter withdrawal: accepted');
SELECT pg_temp.observe('replay preserves all lifecycle facts', $q$SELECT NOT EXISTS (
 (SELECT row_text FROM lifecycle_before EXCEPT SELECT to_jsonb(f)::text FROM public.place_facts f)
 UNION ALL (SELECT to_jsonb(f)::text FROM public.place_facts f EXCEPT SELECT row_text FROM lifecycle_before)) AS unchanged$q$);
SELECT pg_temp.observe('replay did not resurrect withdrawn list: false', $q$SELECT public.combined_area_list_known(pg_temp.pl('combined_tax_area','6191606'),'2026-11-15','infinity')$q$);
ROLLBACK TO future;
SAVEPOINT extra;
INSERT INTO public.place_facts(place_id,fact_code,fact_key,value,effective_from,source_note)
 VALUES(pg_temp.pl('combined_tax_area','6191606'),'sales_tax_also_charged','county:48217','false','2026-10-01','Codex extra actual fact');
SELECT pg_temp.reapply('extra false companion at anchor: P0001');
ROLLBACK TO extra;
SAVEPOINT bound;
SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
-- Corrupt only the fixture to exercise the reapply postcondition.
ALTER TABLE public.place_facts DISABLE TRIGGER a_enforce_place_fact;
UPDATE public.place_facts SET value='"2027-04-01"'
 WHERE place_id=pg_temp.pl('combined_tax_area','6191606') AND fact_code='sales_tax_also_charged_known_before';
ALTER TABLE public.place_facts ENABLE ALWAYS TRIGGER a_enforce_place_fact;
SELECT pg_temp.reapply('word extends past published quarter: P0001');
ROLLBACK TO bound;
SAVEPOINT old_group;
-- Simulate the pre-patch vocabulary and record a membership through its real guard.
ALTER TABLE public.place_kinds DISABLE TRIGGER a_enforce_place_vocabulary_immutable;
UPDATE public.place_kinds SET exclusivity_group='transit_authority' WHERE kind_code='transit_authority';
ALTER TABLE public.place_kinds ENABLE ALWAYS TRIGGER a_enforce_place_vocabulary_immutable;
SELECT pg_temp.member('d1','transit_authority','3015995');
SELECT pg_temp.reapply('old copied transit group: P0001 repair rows first');
ROLLBACK TO old_group;
ROLLBACK;


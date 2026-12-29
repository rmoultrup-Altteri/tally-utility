-- Codex r1 SOURCE-ONLY predictions. NOT executed by reviewer.
-- Author: run as owner on a fresh clone of tally with frozen r1 applied.
-- No role DDL, no commits. Every caught error prints SQLSTATE and message.
-- PASS/FAIL notices describe predictions, not results already obtained.
BEGIN;
CREATE FUNCTION pg_temp.id(p text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
 SELECT ('00000000-0000-4000-8000-000000cc' || lpad(p,4,'0'))::uuid
$$;
CREATE FUNCTION pg_temp.checkq(label text, query text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE answer boolean;
BEGIN
 EXECUTE query INTO answer;
 RAISE NOTICE '% %', CASE WHEN answer IS TRUE THEN 'PASS' ELSE 'FAIL' END, label;
EXCEPTION WHEN OTHERS THEN
 RAISE NOTICE 'FAIL % SQLSTATE=% message=%', label, SQLSTATE, SQLERRM;
END $$;
CREATE FUNCTION pg_temp.attempt(label text, query text, expected text DEFAULT '00000', fragment text DEFAULT '') RETURNS void LANGUAGE plpgsql AS $$
BEGIN
 BEGIN
  EXECUTE query;
 EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE '% % SQLSTATE=% message=%',
   CASE WHEN SQLSTATE = expected AND strpos(SQLERRM,fragment)>0 THEN 'PASS' ELSE 'FAIL' END,
   label, SQLSTATE, SQLERRM;
  RETURN;
 END;
 RAISE NOTICE '% % SQLSTATE=00000 message=accepted', CASE WHEN expected='00000' THEN 'PASS' ELSE 'FAIL' END, label;
END $$;
CREATE FUNCTION pg_temp.doc(overrides jsonb DEFAULT '{}') RETURNS text LANGUAGE sql AS $$
 SELECT (jsonb_build_object('charged','percent','rate_percent',2,'base','gas_sales',
  'excluded_rate_items','[]'::jsonb,'exempt_programs','[]'::jsonb,
  'reference_date','period_end','source_kind','ordinance','citation','Codex ordinance') || overrides)::text
$$;
CREATE FUNCTION pg_temp.fee(p_id text, p_type text, p_from date, p_to date,
 p_doc text DEFAULT pg_temp.doc(), p_code text DEFAULT 'CODEX31', p_tenant uuid DEFAULT pg_temp.id('a1'))
 RETURNS void LANGUAGE sql AS $$
 INSERT INTO public.franchise_fee_tariffs
 (id,tenant_id,state_code,service_type,system_kind,place_kind,place_code,customer_type,
 effective_from,effective_to,tariff_reference,terms_kind,terms_version,terms_source)
 VALUES (pg_temp.id(p_id),p_tenant,'TX','gas','distribution','municipality',p_code,p_type,
 p_from,p_to,'Codex tariff','franchise_fee',1,p_doc)
$$;
CREATE FUNCTION pg_temp.snap(p_id text,p_inv text,p_valid date) RETURNS void LANGUAGE sql AS $$
 INSERT INTO public.invoice_calculation_snapshots
 (id,tenant_id,invoice_id,billing_run_id,valid_at,recorded_at,snapshot_schema_version,formula_version,
 rate_inputs,gas_factors,wna_inputs,tax_inputs,read_inputs,customer_inputs,period_inputs,line_items)
 SELECT pg_temp.id(p_id),i.tenant_id,i.id,i.billing_run_id,p_valid,now(),'v1','codex31',
 '{"rate_schedule_id":null,"rate_schedule_version_id":null,"rate_schedule_code":null,"customer_type":null,"partial_period_policy":null,"items":[]}',
 '{"pga_factor":null,"btu_factor":null,"pressure_factor":null,"temperature_factor":null,"meter_multiplier":null,"factor_stack_intermediates":{}}',
 '{"applied":false}','{"jurisdictions":[],"exemptions":[],"franchise_fees":[]}','{"reads":[]}',
 jsonb_build_object('customer_id',i.customer_id,'customer_class',null,'location_id',i.location_id,'premise_zones','{}'::jsonb),
 jsonb_build_object('period_start',i.period_start,'period_end',i.period_end,'days_in_period',i.period_end-i.period_start+1,'proration_policy',null),
 (SELECT coalesce(jsonb_agg(jsonb_build_object('invoice_line_item_id',l.id,'charge_type',l.charge_type,'amount',l.amount)),'[]'::jsonb)
 FROM public.invoice_line_items l WHERE l.invoice_id=i.id)
 FROM public.invoices i WHERE i.id=pg_temp.id(p_inv)
$$;
CREATE FUNCTION pg_temp.cite(p_table text,p_row text,p_snap text DEFAULT '71') RETURNS void LANGUAGE sql AS $$
 INSERT INTO public.invoice_snapshot_references(tenant_id,snapshot_id,source_table,source_row_id,role)
 VALUES(pg_temp.id('a1'),pg_temp.id(p_snap),p_table,pg_temp.id(p_row),'codex31')
$$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app, tally_core;

INSERT INTO public.tenants(id,name,slug) VALUES
 (pg_temp.id('a1'),'Codex 31 A','codex31-a'),(pg_temp.id('a2'),'Codex 31 B','codex31-b');
INSERT INTO public.users(id,tenant_id,display_name,email,role,is_active) VALUES
 (pg_temp.id('b1'),pg_temp.id('a1'),'Codex A','a@codex31.test','operator',true),
 (pg_temp.id('b2'),pg_temp.id('a2'),'Codex B','b@codex31.test','operator',true),
 (pg_temp.id('b3'),pg_temp.id('a2'),'Codex admin','admin@codex31.test','platform_admin',true);
INSERT INTO public.places(id,kind_code,state_code,place_code,name,parent_place_id,effective_from,source_note)
 SELECT pg_temp.id('e1'),'municipality','TX','CODEX31','Codex City',id,DATE '2000-01-01','Codex fixture'
 FROM public.places WHERE kind_code='state' AND place_code='TX' AND effective_to IS NULL;
INSERT INTO public.rate_items(id,tenant_id,item_code) VALUES
 (pg_temp.id('f1'),pg_temp.id('a1'),'OWN'),(pg_temp.id('f2'),pg_temp.id('a2'),'FOREIGN');
INSERT INTO public.customers(id,tenant_id,customer_number,customer_type) VALUES
 (pg_temp.id('c1'),pg_temp.id('a1'),'CODEX31-C','residential');
INSERT INTO public.service_locations(id,tenant_id,customer_id,location_number,address_line1,city,state,zip) VALUES
 (pg_temp.id('d1'),pg_temp.id('a1'),pg_temp.id('c1'),'CODEX31-L','1 Main','Codex City','TX','78701');
INSERT INTO public.meters(id,tenant_id,meter_number,location_id,service_type,start_date,status) VALUES
 (pg_temp.id('91'),pg_temp.id('a1'),'CODEX31-M',pg_temp.id('d1'),'gas','2020-01-01','active');
SELECT pg_temp.checkq('N1 dropped old API', $q$SELECT to_regclass('public.franchise_fee_rules') IS NULL
 AND to_regprocedure('public.franchise_fee_as_of(uuid,text,date,timestamptz)') IS NULL$q$);
SELECT pg_temp.checkq('N1 forced RLS and core read only', $q$SELECT relrowsecurity AND relforcerowsecurity
 AND has_table_privilege('tally_core',oid,'SELECT') AND NOT has_table_privilege('tally_core',oid,'INSERT')
 FROM pg_class WHERE oid='public.franchise_fee_tariffs'::regclass$q$);
SELECT pg_temp.checkq('N1 both deferred ALWAYS place checks', $q$SELECT count(*)=2 AND bool_and(tgenabled='A' AND tgdeferrable AND tginitdeferred)
 FROM pg_trigger WHERE tgrelid='public.places'::regclass AND tgname IN ('z_check_place_franchise_coverage','z_check_place_levy_coverage')$q$);
SELECT pg_temp.checkq('N1 missing municipal status', $q$SELECT count(*)=1 FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'),'2026-03-01') WHERE gap='no_city_status' AND premises=1$q$);
UPDATE public.meters SET status='removed' WHERE id=pg_temp.id('91');
SELECT pg_temp.checkq('N3 report excludes a premise with no currently active meter even for a past date', $q$SELECT count(*)=0 FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'),'2026-03-01')$q$);
UPDATE public.meters SET status='active' WHERE id=pg_temp.id('91');
INSERT INTO public.premise_place_memberships(tenant_id,service_location_id,place_id,axis,place_kind,valid_from,evidence_kind,evidence_reference,evidence_date)
 VALUES(pg_temp.id('a1'),pg_temp.id('d1'),pg_temp.id('e1'),'regulatory','municipality','2020-01-01','address_lookup','Codex map','2020-01-01');
SELECT pg_temp.checkq('N1 missing row', $q$SELECT count(*)=1 FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'),'2026-03-01') WHERE gap='no_fee_row'$q$);
SET LOCAL ROLE tally_app;
SELECT set_config('app.user_id',pg_temp.id('b1')::text,true);
SELECT pg_temp.attempt('N1 valid percent', $q$SELECT pg_temp.fee('01','residential','2026-01-01',NULL,pg_temp.doc('{"excluded_rate_items":["OWN"]}'))$q$);
SELECT pg_temp.attempt('N1 overlap', $q$SELECT pg_temp.fee('02','residential','2026-02-01',NULL)$q$,'23P01','franchise_fee_tariffs_rule_no_overlap');
SELECT pg_temp.attempt('N1 precision', $q$SELECT pg_temp.fee('02','commercial','2026-01-01',NULL,pg_temp.doc('{"rate_percent":1.99999}'))$q$,'23514','four decimals');
SELECT pg_temp.attempt('N1 missing city', $q$SELECT pg_temp.fee('02','commercial','2026-01-01',NULL,pg_temp.doc(),'MISSING31')$q$,'23514','in force over the whole');
SELECT pg_temp.attempt('N1 vocabulary', $q$SELECT pg_temp.fee('02','commercial','2026-01-01',NULL,pg_temp.doc('{"exempt_programs":["codex_missing"]}'))$q$,'23503','codex_missing');
SELECT pg_temp.attempt('N1 none and size tier', $q$SELECT pg_temp.fee('02','small_commercial','2026-01-01',NULL,'{"charged":"none","source_kind":"statute","citation":"Codex none"}')$q$);
SELECT pg_temp.attempt('N1 immutable', $q$UPDATE public.franchise_fee_tariffs SET tariff_reference='edited' WHERE id=pg_temp.id('01')$q$,'23001','never edited');
SELECT pg_temp.attempt('N1 same-day close L2', $q$UPDATE public.franchise_fee_tariffs SET effective_to=effective_from WHERE id=pg_temp.id('01')$q$,'23514','franchise_fee_tariffs_rule_range_check');
SELECT pg_temp.checkq('N1 setup clear', $q$SELECT count(*)=0 FROM public.franchise_fee_setup_gaps(pg_temp.id('a1'),'2026-03-01')$q$);
SELECT set_config('app.user_id',pg_temp.id('b2')::text,true);
SELECT pg_temp.attempt('N1 wrong tenant', $q$SELECT pg_temp.fee('03','commercial','2026-01-01',NULL)$q$,'42501','its own');
SELECT pg_temp.checkq('N1 RLS read', $q$SELECT count(*)=0 FROM public.franchise_fee_tariffs$q$);
SELECT set_config('app.user_id',pg_temp.id('b3')::text,true);
SELECT pg_temp.attempt('N1 admin sees all but item must belong to target', $q$SELECT pg_temp.fee('03','commercial','2026-01-01',NULL,pg_temp.doc('{"excluded_rate_items":["FOREIGN"]}'))$q$,'23503','FOREIGN');
SELECT pg_temp.attempt('N1 admin exemption in canonical policy', $q$SELECT pg_temp.fee('03','commercial','2026-01-01',NULL)$q$);
RESET ROLE;
SELECT set_config('app.user_id',pg_temp.id('b1')::text,true);
SELECT pg_temp.attempt('N1 owner explicit item scope', $q$SELECT pg_temp.fee('04','industrial','2026-01-01',NULL,pg_temp.doc('{"excluded_rate_items":["FOREIGN"]}'))$q$,'23503','FOREIGN');
SELECT pg_temp.attempt('N1 owner delete', $q$DELETE FROM public.franchise_fee_tariffs WHERE id=pg_temp.id('01')$q$,'23001','never deleted');
UPDATE public.franchise_fee_tariffs SET effective_to='2026-07-01' WHERE id=pg_temp.id('01');
SELECT pg_temp.fee('04','residential','2026-07-01',NULL);
-- Owner-only clock fixture; simulates historical recording, not concurrency.
ALTER TABLE public.franchise_fee_tariffs DISABLE TRIGGER rule_row_history;
UPDATE public.franchise_fee_tariffs SET created_at=now()-interval '2 days' WHERE id=pg_temp.id('01');
ALTER TABLE public.franchise_fee_tariffs ENABLE ALWAYS TRIGGER rule_row_history;
SELECT pg_temp.checkq('N1 end as formerly known', $q$SELECT id=pg_temp.id('01') FROM public.franchise_fee_as_of(pg_temp.id('a1'),'TX','municipality','CODEX31','residential','gas','distribution','2026-08-01',now()-interval '1 day')$q$);
SELECT pg_temp.checkq('N1 successor at boundary', $q$SELECT id=pg_temp.id('04') FROM public.franchise_fee_as_of(pg_temp.id('a1'),'TX','municipality','CODEX31','residential','gas','distribution','2026-07-01',now())$q$);
ALTER TABLE public.franchise_fee_tariffs DISABLE TRIGGER rule_row_history;
UPDATE public.franchise_fee_tariffs SET created_at=now()-interval '1 day' WHERE id=pg_temp.id('04');
ALTER TABLE public.franchise_fee_tariffs ENABLE ALWAYS TRIGGER rule_row_history;
SELECT pg_temp.attempt('N2 ambiguous historical instant refuses', $q$SELECT * FROM public.franchise_fee_as_of(pg_temp.id('a1'),'TX','municipality','CODEX31','residential','gas','distribution','2026-08-01',now()-interval '1 hour')$q$,'21000','2 rows');
SELECT pg_temp.attempt('N1 NULL date', $q$SELECT * FROM public.franchise_fee_as_of(pg_temp.id('a1'),'TX','municipality','CODEX31','residential','gas','distribution',NULL,now())$q$,'22004','every argument');
-- No membership on this second city: exercise both deferred coverage checks.
INSERT INTO public.places(id,kind_code,state_code,place_code,name,parent_place_id,effective_from,source_note)
 SELECT pg_temp.id('e2'),'municipality','TX','CODEX31-S','Codex succession',id,'2000-01-01','Codex fixture'
 FROM public.places WHERE kind_code='state' AND place_code='TX' AND effective_to IS NULL;
SELECT pg_temp.fee('05','residential','2026-01-01',NULL,pg_temp.doc(),'CODEX31-S');
INSERT INTO public.tax_levies(id,tenant_id,state_code,service_type,system_kind,place_kind,place_code,tax_kind,effective_from,tariff_reference,terms_kind,terms_version,terms_source)
 VALUES(pg_temp.id('61'),pg_temp.id('a1'),'TX','gas','distribution','municipality','CODEX31-S','sales_tax','2026-01-01','Codex levy','tax_levy',1,
 '{"rate_percent":1,"stacking_position":2,"computed_on":[],"source_kind":"ordinance","citation":"Codex levy","reaches_residential":true}');
SELECT pg_temp.attempt('N1 uncovered close', $q$DO $b$ BEGIN
 UPDATE public.places SET effective_to='2027-01-01' WHERE id=pg_temp.id('e2');
 SET CONSTRAINTS ALL IMMEDIATE; END $b$$q$,'23001','a franchise fee row');
UPDATE public.places SET effective_to='2027-01-01' WHERE id=pg_temp.id('e2');
INSERT INTO public.places(id,kind_code,state_code,place_code,name,parent_place_id,effective_from,source_note)
 SELECT pg_temp.id('e3'),'municipality','TX','CODEX31-S','Codex successor',id,'2027-01-01','Codex fixture'
 FROM public.places WHERE kind_code='state' AND place_code='TX' AND effective_to IS NULL;
SELECT pg_temp.attempt('N1 fee and levy survive succession; drain queue before ALTER', 'SET CONSTRAINTS ALL IMMEDIATE');
SET CONSTRAINTS ALL DEFERRED;

INSERT INTO public.invoices(id,tenant_id,invoice_number,customer_id,location_id,invoice_date,billing_period,period_start,period_end,due_date)
 VALUES(pg_temp.id('70'),pg_temp.id('a1'),'CODEX31-INV',pg_temp.id('c1'),pg_temp.id('d1'),'2026-04-02','2026-03','2026-03-01','2026-03-31','2026-04-23');
INSERT INTO public.invoice_line_items(tenant_id,invoice_id,service_type,charge_type,description,amount,rate,regulatory_class)
 VALUES(pg_temp.id('a1'),pg_temp.id('70'),'gas','base_charge','Customer charge',12.50,12.50,'regulated');
SELECT pg_temp.snap('71','70','2026-03-31');
SELECT pg_temp.attempt('N1 closed fee still citable in its period', $q$SELECT pg_temp.cite('franchise_fee_tariffs','01')$q$);
SELECT pg_temp.attempt('N1 levy citable', $q$SELECT pg_temp.cite('tax_levies','61')$q$);
SELECT pg_temp.attempt('N1 future-effective row not citable', $q$SELECT pg_temp.cite('franchise_fee_tariffs','04')$q$,'23514','not in force');
SELECT pg_temp.checkq('N1 invoices require both period dates', $q$SELECT count(*)=2 AND bool_and(attnotnull) FROM pg_attribute
 WHERE attrelid='public.invoices'::regclass AND attname IN ('period_start','period_end')$q$);
SELECT pg_temp.checkq('N1 seven older tables retain transaction-time predicate', $q$SELECT
 strpos(prosrc,'r.recorded_at IS NOT NULL AND r.recorded_at <= $3 AND (r.recorded_until IS NULL OR r.recorded_until > $3)')>0
 FROM pg_proc WHERE oid='public.validate_snapshot_reference()'::regprocedure$q$);
SELECT pg_temp.attempt('N1 standing invariants', $q$DO $b$ BEGIN
 PERFORM public.assert_tenant_isolation_invariants();
 PERFORM public.assert_rule_table_invariants();
 PERFORM public.assert_no_hard_delete_invariants(); END $b$$q$);

-- S1: supported restrictive policies can hide an invoice while its snapshot
-- remains visible. This is deliberately a configuration experiment, not the
-- current canonical policy. No triggers are disabled for this experiment.
CREATE POLICY codex31_hide_invoice ON public.invoices AS RESTRICTIVE FOR SELECT TO tally_app USING (false);
SET LOCAL ROLE tally_app;
SELECT pg_temp.checkq('S1 invoice hidden while snapshot visible', $q$SELECT
 NOT EXISTS(SELECT 1 FROM public.invoices WHERE id=pg_temp.id('70'))
 AND EXISTS(SELECT 1 FROM public.invoice_calculation_snapshots WHERE id=pg_temp.id('71'))$q$);
SELECT pg_temp.attempt('S1 predicted hole: same future row now accepted', $q$SELECT pg_temp.cite('franchise_fee_tariffs','04')$q$);
RESET ROLE;
ROLLBACK;

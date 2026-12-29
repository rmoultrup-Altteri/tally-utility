-- Codex r1 B1: SOURCE-ONLY, NOT executed by reviewer.
-- Owner, fresh tally clone with frozen r1 applied. Ends in ROLLBACK.
-- Existing issued/voided-original fixture copied from battery-10 lines 1-94;
-- copied as source, no test script is invoked or included at execution time.
-- ============================================================================
-- BATTERY v5.4.2-10 — A-3 follow-up: snapshot coordinate binding
-- Run: psql -U tally -d <db-with-patch> -v ON_ERROR_STOP=1 -f battery-10.sql
-- One transaction, rolled back. Negative cases inside DO exception handlers.
-- End-to-end writes as tally_app (SET ROLE) with app.user_id context.
-- now() is constant inside the transaction: every "now"-shaped timestamp is
-- the same instant, so the original-world branch (F13) seeds its original
-- through the superuser exemption on billing_runs.started_at.
-- ============================================================================
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

-- ---------------------------------------------------------------- fixtures
INSERT INTO public.tenants (id, name, slug) VALUES
  ('00000000-0000-4000-8000-00000000aa01', 'T1 Gasco', 'bat10-t1');
INSERT INTO public.users (id, tenant_id, display_name, email, role) VALUES
  ('00000000-0000-4000-8000-00000000ab01', '00000000-0000-4000-8000-00000000aa01', 'U1', 'u1@bat10.test', 'operator');
INSERT INTO public.customers (id, tenant_id, customer_number) VALUES
  ('00000000-0000-4000-8000-00000000ac01', '00000000-0000-4000-8000-00000000aa01', 'BAT10-C1');
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES
  ('00000000-0000-4000-8000-00000000ad01', '00000000-0000-4000-8000-00000000aa01', '00000000-0000-4000-8000-00000000ac01', 'LOC-1', '1 Main', 'Austin', 'TX', '78701');
INSERT INTO public.meters (id, tenant_id, meter_number, location_id, service_type) VALUES
  ('00000000-0000-4000-8000-00000000ae01', '00000000-0000-4000-8000-00000000aa01', 'M-1', '00000000-0000-4000-8000-00000000ad01', 'gas');

-- A helper: a minimal v1 snapshot body for an invoice (as superuser-defined
-- SQL; parameters prefixed p_ — the shadowing lesson).
CREATE FUNCTION pg_temp.snap(p_inv uuid, p_valid date, p_rec timestamptz) RETURNS void LANGUAGE plpgsql AS $$
DECLARE i public.invoices%ROWTYPE;
BEGIN
  SELECT * INTO i FROM public.invoices WHERE id = p_inv;
  INSERT INTO public.invoice_calculation_snapshots
    (tenant_id, invoice_id, billing_run_id, valid_at, recorded_at, snapshot_schema_version, formula_version,
     rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items)
  VALUES (i.tenant_id, i.id, i.billing_run_id, p_valid, p_rec, 'v1', 'bat10',
     '{"rate_schedule_id":null,"rate_schedule_version_id":null,"rate_schedule_code":null,"customer_type":null,"partial_period_policy":null,"items":[]}',
     '{"pga_factor":null,"btu_factor":null,"pressure_factor":null,"temperature_factor":null,"meter_multiplier":null,"factor_stack_intermediates":{}}',
     '{"applied":false}',
     '{"jurisdictions":[],"exemptions":[],"franchise_fees":[]}',
     '{"reads":[]}',
     jsonb_build_object('customer_id', i.customer_id, 'customer_class', null, 'location_id', i.location_id, 'premise_zones', '{}'::jsonb),
     jsonb_build_object('period_start', i.period_start, 'period_end', i.period_end, 'days_in_period', i.period_end - i.period_start + 1, 'proration_policy', null),
     (SELECT coalesce(jsonb_agg(jsonb_build_object('invoice_line_item_id', l.id, 'charge_type', l.charge_type, 'amount', l.amount)), '[]'::jsonb)
        FROM public.invoice_line_items l WHERE l.invoice_id = i.id));
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.snap(uuid, date, timestamptz) TO tally_app;

CREATE FUNCTION pg_temp.inv(p_id uuid, p_num text, p_run uuid, p_type text, p_replaces uuid, p_ps date, p_pe date) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO public.invoices (id, tenant_id, invoice_number, billing_run_id, customer_id, location_id, invoice_type, replaces_invoice_id,
                               invoice_date, billing_period, period_start, period_end, due_date)
  VALUES (p_id, '00000000-0000-4000-8000-00000000aa01', p_num, p_run, '00000000-0000-4000-8000-00000000ac01', '00000000-0000-4000-8000-00000000ad01',
          p_type, p_replaces, p_pe + 1, to_char(p_pe, 'YYYY-MM'), p_ps, p_pe, p_pe + 21);
  -- v5.4.2-21 (CI-016): a base line carries its rate at issue.
  INSERT INTO public.invoice_line_items (tenant_id, invoice_id, service_type, charge_type, description, amount, rate, regulatory_class)
  VALUES ('00000000-0000-4000-8000-00000000aa01', p_id, 'gas', 'base_charge', 'Customer charge', 12.50, 12.50, 'regulated');
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.inv(uuid, text, uuid, text, uuid, date, date) TO tally_app;

-- The ORIGINAL bill for the correction cases, seeded as superuser with a
-- backdated run clock (the exemption exists for migrations; here it stands
-- in for "a run that happened last year").
INSERT INTO public.billing_runs (id, tenant_id, run_number, billing_period, period_start, period_end, run_type, status, started_at) VALUES
  ('00000000-0000-4000-8000-00000000b001', '00000000-0000-4000-8000-00000000aa01', 'RUN-2025-06', '2025-06', '2025-06-01', '2025-06-30', 'regular', 'in_progress', '2025-07-01 09:00-05');
DO $$ DECLARE s timestamptz; BEGIN
  SELECT started_at INTO s FROM public.billing_runs WHERE id = '00000000-0000-4000-8000-00000000b001';
  IF s <> '2025-07-01 09:00-05' THEN RAISE EXCEPTION 'F0 FAILED: superuser started_at was overwritten (%)', s; END IF;
  RAISE NOTICE 'PASS F0: superuser (migration) may write billing_runs.started_at directly';
END $$;
SELECT pg_temp.inv('00000000-0000-4000-8000-00000000c001', 'INV-ORIG', '00000000-0000-4000-8000-00000000b001', 'regular', NULL, '2025-06-01', '2025-06-30');
UPDATE public.invoices SET created_at = '2025-07-01 09:05-05' WHERE id = '00000000-0000-4000-8000-00000000c001';  -- superuser: allowed (no snapshot yet; stamping is INSERT-only)
SELECT pg_temp.snap('00000000-0000-4000-8000-00000000c001', '2025-06-30', '2025-07-01 09:10-05');
UPDATE public.invoices SET status = 'pending' WHERE id = '00000000-0000-4000-8000-00000000c001';
-- v5.4.2-21 (CI-017): a posted bill's charge is on the ledger; its void reverses and names it.
INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
SELECT tenant_id, customer_id, invoice_date, 'charge', 'INV-ORIG charge', 12.50, 'invoice', id FROM public.invoices WHERE id = '00000000-0000-4000-8000-00000000c001';
DO $$ BEGIN RAISE NOTICE 'PASS F0b: original 2025 bill issued with a 2025 coordinate inside its (backdated) run window'; END $$;
-- a NON-void issued bill, kept as the decoy for F22
SELECT pg_temp.inv('00000000-0000-4000-8000-00000000c002', 'INV-LIVE', '00000000-0000-4000-8000-00000000b001', 'regular', NULL, '2025-06-01', '2025-06-30');
SELECT pg_temp.snap('00000000-0000-4000-8000-00000000c002', '2025-06-30', '2025-07-01 09:10-05');
UPDATE public.invoices SET status = 'pending' WHERE id = '00000000-0000-4000-8000-00000000c002';
-- void the original (the only route to void — A-4)
-- v5.4.2-20: the void names its caller (a caller with no user is refused, Opus B1).
SET LOCAL app.user_id = '00000000-0000-4000-8000-00000000ab01';
SELECT public.void_invoice('00000000-0000-4000-8000-00000000c001', '00000000-0000-4000-8000-00000000ab01', 'wrong_rate', 'battery: original to be corrected', true);
DO $$ DECLARE st text; BEGIN
  SELECT status INTO st FROM public.invoices WHERE id = '00000000-0000-4000-8000-00000000c001';
  IF st <> 'void' THEN RAISE EXCEPTION 'F0c FAILED: original not void (%)', st; END IF;
  RAISE NOTICE 'PASS F0c: original voided through void_invoice(); its 2025 snapshot is sealed with it';
END $$;
DO $$ DECLARE f timestamptz; BEGIN
  SELECT first_issued_at INTO f FROM public.invoices WHERE id = '00000000-0000-4000-8000-00000000c001';
  IF f IS DISTINCT FROM now() THEN RAISE EXCEPTION 'F29a FAILED: first_issued_at not stamped on issuance (%)', f; END IF;
  RAISE NOTICE 'PASS F29a: first_issued_at stamped by the database on the first issuance, kept through void';
END $$;

-- B1: an admitted custom rate-date election before the service period.
INSERT INTO public.places(id,kind_code,state_code,place_code,name,parent_place_id,effective_from,source_note)
 SELECT '00000000-0000-4000-8000-000000cc00e1','municipality','TX','CODEX31-CORRECTION',
 'Codex correction city',id,'2000-01-01','Codex r1 probe'
 FROM public.places WHERE kind_code='state' AND place_code='TX' AND effective_to IS NULL;
INSERT INTO public.franchise_fee_tariffs
 (id,tenant_id,state_code,service_type,system_kind,place_kind,place_code,customer_type,
  effective_from,effective_to,tariff_reference,terms_kind,terms_version,terms_source)
 VALUES ('00000000-0000-4000-8000-000000cc0001','00000000-0000-4000-8000-00000000aa01',
 'TX','gas','distribution','municipality','CODEX31-CORRECTION','residential',
 '2025-05-01','2025-06-01','Codex prior tariff','franchise_fee',1,
 '{"charged":"percent","rate_percent":2,"base":"gas_sales","excluded_rate_items":[],"exempt_programs":[],"reference_date":"period_end","source_kind":"ordinance","citation":"Codex prior ordinance"}');
INSERT INTO public.tax_levies
 (id,tenant_id,state_code,service_type,system_kind,place_kind,place_code,tax_kind,
 effective_from,effective_to,tariff_reference,terms_kind,terms_version,terms_source)
 VALUES ('00000000-0000-4000-8000-000000cc0061','00000000-0000-4000-8000-00000000aa01',
 'TX','gas','distribution','municipality','CODEX31-CORRECTION','sales_tax',
 '2025-05-01','2025-06-01','Codex prior levy','tax_levy',1,
 '{"rate_percent":1,"stacking_position":2,"computed_on":[],"source_kind":"ordinance","citation":"Codex levy","reaches_residential":true}');
SET LOCAL ROLE tally_app;
INSERT INTO public.billing_runs
 (id,tenant_id,run_number,billing_period,period_start,period_end,run_type,status,started_at)
 VALUES ('00000000-0000-4000-8000-000000cc0080','00000000-0000-4000-8000-00000000aa01',
 'CODEX31-CORRECTION','2025-06','2025-06-01','2025-06-30','correction','in_progress',now());
INSERT INTO public.correction_run_targets
 (tenant_id,billing_run_id,voided_invoice_id,meter_id,customer_id,rate_date_mode,rate_date_override)
 VALUES ('00000000-0000-4000-8000-00000000aa01','00000000-0000-4000-8000-000000cc0080',
 '00000000-0000-4000-8000-00000000c001','00000000-0000-4000-8000-00000000ae01',
 '00000000-0000-4000-8000-00000000ac01','custom','2025-05-15');
SELECT pg_temp.inv('00000000-0000-4000-8000-000000cc0081','CODEX31-CORRECTED',
 '00000000-0000-4000-8000-000000cc0080','correction','00000000-0000-4000-8000-00000000c001',
 '2025-06-01','2025-06-30');
SELECT pg_temp.snap('00000000-0000-4000-8000-000000cc0081','2025-05-15',now());
DO $probe$
DECLARE v_snap uuid; v_elected date; v_row uuid; v_table text; v_expected uuid; v_seen boolean;
BEGIN
 SELECT public.get_correction_rate_date('00000000-0000-4000-8000-000000cc0080',
 '00000000-0000-4000-8000-00000000c001') INTO v_elected;
 SELECT id INTO STRICT v_snap FROM public.invoice_calculation_snapshots
 WHERE invoice_id='00000000-0000-4000-8000-000000cc0081' AND valid_at=v_elected;
 RAISE NOTICE 'B1 setup: correction snapshot % accepted, elected valid_at=%',v_snap,v_elected;
 FOR v_table,v_expected IN SELECT * FROM (VALUES
  ('franchise_fee_tariffs','00000000-0000-4000-8000-000000cc0001'::uuid),
  ('tax_levies','00000000-0000-4000-8000-000000cc0061'::uuid)) q(t,id)
 LOOP
  IF v_table='franchise_fee_tariffs' THEN
   SELECT id INTO v_row FROM public.franchise_fee_as_of('00000000-0000-4000-8000-00000000aa01',
    'TX','municipality','CODEX31-CORRECTION','residential','gas','distribution',v_elected,now());
  ELSE
   SELECT id INTO v_row FROM public.tax_levy_as_of('00000000-0000-4000-8000-00000000aa01',
    'TX','municipality','CODEX31-CORRECTION','sales_tax','gas','distribution',v_elected,now());
  END IF;
  IF v_row IS DISTINCT FROM v_expected THEN
   RAISE EXCEPTION 'SETUP: % lookup returned %, expected %',v_table,v_row,v_expected;
  END IF;
  RAISE NOTICE 'B1 lookup: % returned % at accepted valid_at=%',v_table,v_row,v_elected;
  v_seen := false;
  BEGIN
   INSERT INTO public.invoice_snapshot_references(tenant_id,snapshot_id,source_table,source_row_id,role)
   VALUES('00000000-0000-4000-8000-00000000aa01',v_snap,v_table,v_row,'custom-rate-date');
  EXCEPTION WHEN OTHERS THEN
   v_seen := true;
   RAISE NOTICE 'B1 citation % SQLSTATE=% message=%',v_table,SQLSTATE,SQLERRM;
   IF SQLSTATE='23514' AND strpos(SQLERRM,'not in force on any day of the bill')>0 THEN
    RAISE NOTICE 'CONFIRMED B1: readable row at admitted correction coordinate cannot be cited';
   ELSE
    RAISE NOTICE 'INCONCLUSIVE B1: unexpected refusal, inspect setup';
   END IF;
  END;
  IF NOT v_seen THEN RAISE NOTICE 'NOT REPRODUCED B1: % citation accepted',v_table; END IF;
 END LOOP;
END $probe$;
RESET ROLE;
ROLLBACK;


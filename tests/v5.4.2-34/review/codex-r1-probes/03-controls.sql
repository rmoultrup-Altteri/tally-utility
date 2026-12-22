-- Codex r1 SOURCE-ONLY probe. NOT EXECUTED by reviewer.
-- Run as owner on a fresh disposable clone with frozen r1 applied.
-- Revoke clone TEMP from PUBLIC/tally_app/tally_core before running, as brief requires.
-- Fixture helpers/rows copied from frozen battery-34; no battery or race is invoked.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path = public, pg_temp;
CREATE FUNCTION pg_temp.observe(label text, command text) RETURNS boolean
LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE command;
  RAISE NOTICE '%: SQLSTATE=00000 message=accepted', label;
  RETURN true;
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE '%: SQLSTATE=% message=%', label, SQLSTATE, SQLERRM;
  RETURN false;
END $$;
-- u('c1') is the fixture uuid ending 34c1; id('name') a named record's uuid.
CREATE FUNCTION pg_temp.u(p_code text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('00000000-0000-4000-8000-00000000' || '34' || p_code)::uuid $$;
CREATE FUNCTION pg_temp.id(p_name text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT CASE WHEN p_name IS NULL THEN NULL ELSE md5('b34/' || p_name)::uuid END $$;
CREATE FUNCTION pg_temp.today() RETURNS date LANGUAGE sql STABLE AS $$ SELECT (now() AT TIME ZONE 'UTC')::date $$;
CREATE FUNCTION pg_temp.as_user(p_code text) RETURNS void LANGUAGE sql AS $$ SELECT set_config('app.user_id', pg_temp.u(p_code)::text, true) $$;
-- h(): a 64-hex fingerprint for a name.
CREATE FUNCTION pg_temp.h(p_name text) RETURNS text LANGUAGE sql IMMUTABLE AS $$ SELECT md5(p_name) || md5('x' || p_name) $$;

-- tpl(), ver(), var(): wording, as SQL.
CREATE FUNCTION pg_temp.tpl(p_name text, p_key text, p_kind text, p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.notice_templates (id, tenant_id, template_key, kind, title, answers_rule_ref)
                   VALUES (%L, %L, %L, %L, 'bat34 template', 'Tariff §9')$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), p_key, p_kind)
$$;
CREATE FUNCTION pg_temp.ver(p_name text, p_tpl text, p_no int, p_start date, p_end date DEFAULT NULL, p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.notice_template_versions (id, tenant_id, template_id, version_number, effective_start, effective_end)
                   VALUES (%L, %L, %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.id(p_tpl), p_no, p_start, p_end)
$$;
CREATE FUNCTION pg_temp.var(p_name text, p_ver text, p_lang text, p_format text DEFAULT 'standard', p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.notice_template_variants (id, tenant_id, version_id, language, format, content_ref, content_sha256)
                   VALUES (%L, %L, %L, %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.id(p_ver), p_lang, p_format, 's3://bat34/' || p_name, pg_temp.h(p_name))
$$;
CREATE FUNCTION pg_temp.approve(p_ver text, p_by text DEFAULT 'b2') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$SELECT set_config('app.user_id', %L, true); UPDATE public.notice_template_versions SET status = 'approved' WHERE id = %L; SELECT set_config('app.user_id', %L, true)$q$,
                pg_temp.u(p_by), pg_temp.id(p_ver), pg_temp.u('b1'))
$$;
-- com(): a communication, as SQL (every column named; NULL where not given).
CREATE FUNCTION pg_temp.com(p_name text, p_customer text, p_kind text, p_channel text,
                            p_invoice text DEFAULT NULL, p_loc text DEFAULT NULL, p_dec text DEFAULT NULL,
                            p_var text DEFAULT NULL, p_lang text DEFAULT 'en', p_format text DEFAULT 'standard',
                            p_sha text DEFAULT NULL, p_sent timestamptz DEFAULT NULL,
                            p_contact text DEFAULT NULL, p_copies text DEFAULT NULL,
                            p_load boolean DEFAULT false, p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.communications (id, tenant_id, customer_id, recipient_contact_id, copies_communication_id, kind, channel,
                     invoice_id, location_id, collections_decision_id, template_variant_id, language, format, address_used,
                     content_ref, content_sha256, sent_at, is_load)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L, %L, %L, %L, %L, %L, '1 Main, Brenham TX 77833', %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.u(p_customer),
                CASE WHEN p_contact IS NULL THEN NULL ELSE pg_temp.u(p_contact) END, pg_temp.id(p_copies), p_kind, p_channel,
                CASE WHEN p_invoice IS NULL THEN NULL ELSE pg_temp.u(p_invoice) END,
                CASE WHEN p_loc IS NULL THEN NULL ELSE pg_temp.u(p_loc) END,
                pg_temp.id(p_dec), pg_temp.id(p_var), p_lang, p_format,
                's3://bat34/c/' || p_name, coalesce(p_sha, pg_temp.h(p_name)), coalesce(p_sent, now()), p_load)
$$;
CREATE FUNCTION pg_temp.out(p_name text, p_com text, p_outcome text, p_reason text DEFAULT NULL, p_at timestamptz DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.communication_events (id, tenant_id, communication_id, outcome, reason, occurred_at, source)
                   VALUES (%L, %L, %L, %L, %L, %L, 'bat34 vendor')$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.id(p_com), p_outcome, p_reason, coalesce(p_at, now()))
$$;
-- dec(), dun(), so(), visit(), appr(): -26's records, as SQL (as battery-26).
CREATE FUNCTION pg_temp.dec(p_name text, p_act text, p_customer text, p_invoice text, p_loc text, p_meter text,
                            p_eval date, p_sup text DEFAULT NULL, p_fp text DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, location_id, meter_id,
                     evaluation_date, outcome, active_conditions, unevaluable_conditions, governing_condition, valid_until,
                     supersedes_id, inputs, inputs_fingerprint, calculated_by)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L, 'eligible', '{}'::text[], '{}'::text[], NULL, %L, %L, '{"bat34": true}', %L, 'core bat34')$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.u(p_customer), p_act,
                CASE WHEN p_invoice IS NULL THEN NULL ELSE pg_temp.u(p_invoice) END,
                CASE WHEN p_loc IS NULL THEN NULL ELSE pg_temp.u(p_loc) END,
                CASE WHEN p_meter IS NULL THEN NULL ELSE pg_temp.u(p_meter) END,
                p_eval, CASE WHEN p_act = 'disconnect_execute' THEN p_eval ELSE p_eval + 30 END, pg_temp.id(p_sup), coalesce(p_fp, 'fp-' || p_name))
$$;
CREATE FUNCTION pg_temp.dun(p_name text, p_invoice text, p_customer text, p_type text, p_dec text, p_com text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.dunning_events (id, tenant_id, invoice_id, customer_id, event_type, event_date, collections_decision_id, communication_id)
                   VALUES (%L, %L, %L, %L, %L, now(), %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.u(p_invoice), pg_temp.u(p_customer), p_type, pg_temp.id(p_dec), pg_temp.id(p_com))
$$;
CREATE FUNCTION pg_temp.so(p_name text, p_customer text, p_loc text, p_meter text, p_dec text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, status, description, customer_id, location_id, meter_id, collections_decision_id)
                   VALUES (%L, %L, %L, 'disconnect', 'open', 'bat34 order', %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), 'B34-' || p_name, pg_temp.u(p_customer), pg_temp.u(p_loc), pg_temp.u(p_meter), pg_temp.id(p_dec))
$$;
CREATE FUNCTION pg_temp.visit(p_name text, p_order text, p_dec text, p_notice text, p_read text,
                              p_ne text DEFAULT NULL, p_serial text DEFAULT 'SN-E1', p_locnum text DEFAULT 'L1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.service_order_field_visits (id, tenant_id, service_order_id, arrived_at, captured_meter_serial, captured_location_number,
                     outcome, collections_decision_id, no_evidence_approval_id, evidence_refs, notice_left_communication_id, final_reading_id)
                   VALUES (%L, %L, %L, now(), %L, %L, 'executed', %L, %L, '{photo-1}'::text[], %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.id(p_order), p_serial, p_locnum, pg_temp.id(p_dec), pg_temp.id(p_ne),
                pg_temp.id(p_notice), CASE WHEN p_read IS NULL THEN NULL ELSE pg_temp.u(p_read) END)
$$;
CREATE FUNCTION pg_temp.appr(p_name text, p_order text, p_kind text, p_reason text, p_evidence text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.service_order_field_approvals (id, tenant_id, service_order_id, kind, reason_code, evidence_ref, approved_by)
                   VALUES (%L, %L, %L, %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.id(p_order), p_kind, p_reason, p_evidence, pg_temp.u('b2'))
$$;
CREATE FUNCTION pg_temp.need(p_name text, p_customer text, p_need text, p_action text, p_on date) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_format_needs (id, tenant_id, customer_id, need, action, effective_date, reason)
                   VALUES (%L, %L, %L, %L, %L, %L, 'bat34 asked by phone')$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.u(p_customer), p_need, p_action, p_on)
$$;
CREATE FUNCTION pg_temp.consent(p_name text, p_customer text, p_action text, p_channel text, p_scope text,
                                p_via text DEFAULT 'portal', p_withdraws text DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_delivery_consents (id, tenant_id, customer_id, action, channel, scope, granted_via, withdraws_id)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.u(p_customer), p_action, p_channel, p_scope,
                CASE WHEN p_action = 'grant' THEN p_via END, pg_temp.id(p_withdraws))
$$;
-- snap(), bill(): an issued bill with its image (as battery-26).
CREATE FUNCTION pg_temp.snap(p_inv uuid, p_valid date, p_rec timestamptz) RETURNS void LANGUAGE plpgsql AS $$
DECLARE i public.invoices%ROWTYPE;
BEGIN
  SELECT * INTO i FROM public.invoices WHERE id = p_inv;
  INSERT INTO public.invoice_calculation_snapshots
    (tenant_id, invoice_id, billing_run_id, valid_at, recorded_at, snapshot_schema_version, formula_version,
     rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items)
  VALUES (i.tenant_id, i.id, i.billing_run_id, p_valid, p_rec, 'v1', 'bat34',
     '{"rate_schedule_id":null,"rate_schedule_version_id":null,"rate_schedule_code":null,"customer_type":null,"partial_period_policy":null,"items":[]}',
     '{"pga_factor":null,"btu_factor":null,"pressure_factor":null,"temperature_factor":null,"meter_multiplier":null,"factor_stack_intermediates":{}}',
     '{"applied":false}', '{"jurisdictions":[],"exemptions":[],"franchise_fees":[]}', '{"reads":[]}',
     jsonb_build_object('customer_id', i.customer_id, 'customer_class', null, 'location_id', i.location_id, 'premise_zones', '{}'::jsonb),
     jsonb_build_object('period_start', i.period_start, 'period_end', i.period_end, 'days_in_period', i.period_end - i.period_start + 1, 'proration_policy', null),
     (SELECT coalesce(jsonb_agg(jsonb_build_object('invoice_line_item_id', l.id, 'charge_type', l.charge_type, 'amount', l.amount)), '[]'::jsonb)
        FROM public.invoice_line_items l WHERE l.invoice_id = i.id));
END $$;
CREATE FUNCTION pg_temp.bill(p_tenant uuid, p_id uuid, p_num text, p_customer uuid, p_loc uuid, p_issue boolean) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, is_consolidated, invoice_date, billing_period, period_start, period_end, due_date, amount_due,
                               pdf_url, pdf_sha256)
  VALUES (p_id, p_tenant, p_num, p_customer, p_loc, p_loc IS NULL, DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00,
          's3://bat34/bill/' || p_num, pg_temp.h('bill/' || p_num));
  INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class)
  VALUES (p_tenant, p_id, 0, 'gas', 'base_charge', 'Gas service', 60.00, 60.00, 'regulated');
  IF p_issue THEN
    PERFORM pg_temp.snap(p_id, DATE '2026-02-28', now());
    UPDATE public.invoices SET status = 'pending' WHERE id = p_id;
  END IF;
END $$;
CREATE FUNCTION pg_temp.inv(p_code text) RETURNS public.invoices LANGUAGE sql STABLE AS $$
  SELECT * FROM public.invoices WHERE id = pg_temp.u(p_code)
$$;
DO $$
DECLARE f regprocedure;
BEGIN
  FOR f IN SELECT p.oid::regprocedure FROM pg_proc p WHERE p.pronamespace = pg_my_temp_schema() LOOP
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app', f);
  END LOOP;
END $$;

-- ============================================================== fixtures (owner)
-- a1 a city gas system, live 400 days; a2 another utility, not yet live;
-- a3 a utility that turned the notice-left requirement off.
-- b1 operator, b2 tenant_admin (supervisor), b5 an inactive tenant_admin,
-- b3 a2's operator, b6 a2's tenant_admin, b7 a3's operator.
-- c1, c2 a1's customers; c3 a2's; c7 a3's. Contacts f1 (c1's landlord), f2 (c2's); readings 71 (e1), 72 (e2), 77 (e7).
-- Locations d1 (c1, meter e1), d2 (c2, meter e2), d3 (a2), d7 (a3, meter e7).
-- Bills 01 (c1 at d1, pending), 02 (c1, a draft), 03 (c2 at d2, pending),
-- 04 (c1 at d1, pending, a blocking exception), 05 (a2's), 06 (c1 at d1, held),
-- 07 (c1 at d1, pending, then paid), 08 (c1 at d1, pending), 09 (a3's).
INSERT INTO public.tenants (id, name, slug, cutover_date) VALUES
  (pg_temp.u('a1'), 'T1 City Gas 34', 'bat34-t1', pg_temp.today() - 400),
  (pg_temp.u('a2'), 'T2 Gas 34', 'bat34-t2', NULL),
  (pg_temp.u('a3'), 'T3 Gas 34', 'bat34-t3', pg_temp.today() - 400);
INSERT INTO public.users (id, tenant_id, display_name, email, role, is_active) VALUES
  (pg_temp.u('b1'), pg_temp.u('a1'), 'Op1', 'op1@bat34.test', 'operator', true),
  (pg_temp.u('b2'), pg_temp.u('a1'), 'Sup1', 'sup1@bat34.test', 'tenant_admin', true),
  (pg_temp.u('b3'), pg_temp.u('a2'), 'Op3', 'op3@bat34.test', 'operator', true),
  (pg_temp.u('b5'), pg_temp.u('a1'), 'SupGone', 'supgone@bat34.test', 'tenant_admin', false),
  (pg_temp.u('b6'), pg_temp.u('a2'), 'Sup2', 'sup2@bat34.test', 'tenant_admin', true),
  (pg_temp.u('b7'), pg_temp.u('a3'), 'Op7', 'op7@bat34.test', 'operator', true);
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES
  (pg_temp.u('c1'), pg_temp.u('a1'), 'B34-C1', 'residential'),
  (pg_temp.u('c2'), pg_temp.u('a1'), 'B34-C2', 'residential'),
  (pg_temp.u('c3'), pg_temp.u('a2'), 'B34-C3', 'residential'),
  (pg_temp.u('c7'), pg_temp.u('a3'), 'B34-C7', 'residential');
INSERT INTO public.customer_contacts (id, tenant_id, customer_id, contact_type, first_name, last_name) VALUES
  (pg_temp.u('f1'), pg_temp.u('a1'), pg_temp.u('c1'), 'property_manager', 'Lan', 'Lord'),
  (pg_temp.u('f2'), pg_temp.u('a1'), pg_temp.u('c2'), 'authorized_agent', 'Ag', 'Ent');
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES
  (pg_temp.u('d1'), pg_temp.u('a1'), pg_temp.u('c1'), 'L1', '1 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d2'), pg_temp.u('a1'), pg_temp.u('c2'), 'L2', '2 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d3'), pg_temp.u('a2'), pg_temp.u('c3'), 'L3', '3 Main', 'Austin', 'TX', '78701'),
  (pg_temp.u('d7'), pg_temp.u('a3'), pg_temp.u('c7'), 'L7', '7 Main', 'Sealy', 'TX', '77474');
INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES
  (pg_temp.u('e1'), pg_temp.u('a1'), 'B34-M1', 'SN-E1', pg_temp.u('d1'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('e2'), pg_temp.u('a1'), 'B34-M2', 'SN-E2', pg_temp.u('d2'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('e7'), pg_temp.u('a3'), 'B34-M7', 'SN-E7', pg_temp.u('d7'), 'gas', DATE '2020-01-01');
INSERT INTO public.meter_readings (id, tenant_id, meter_id, reading_date, reading_value) VALUES
  (pg_temp.u('71'), pg_temp.u('a1'), pg_temp.u('e1'), pg_temp.today(), 50),
  (pg_temp.u('72'), pg_temp.u('a1'), pg_temp.u('e2'), pg_temp.today(), 60),
  (pg_temp.u('77'), pg_temp.u('a3'), pg_temp.u('e7'), pg_temp.today(), 70);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('01'), 'B34-I1', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('02'), 'B34-I2', pg_temp.u('c1'), pg_temp.u('d1'), false);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('03'), 'B34-I3', pg_temp.u('c2'), pg_temp.u('d2'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('04'), 'B34-I4', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a2'), pg_temp.u('05'), 'B34-I5', pg_temp.u('c3'), pg_temp.u('d3'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('06'), 'B34-I6', pg_temp.u('c1'), pg_temp.u('d1'), false);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('07'), 'B34-I7', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('08'), 'B34-I8', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a3'), pg_temp.u('09'), 'B34-I9', pg_temp.u('c7'), pg_temp.u('d7'), true);
UPDATE public.invoices SET status = 'held', held_at = now(), held_by = pg_temp.u('b2'), hold_reason = 'bat34 hold' WHERE id = pg_temp.u('06');
UPDATE public.invoices SET status = 'paid' WHERE id = pg_temp.u('07');
-- Bill 08's charge on the ledger, so it can be voided (B1f).
INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
VALUES (pg_temp.u('a1'), pg_temp.u('c1'), DATE '2026-03-01', 'charge', 'B34-I8', 60.00, 'invoice', pg_temp.u('08'));
INSERT INTO public.invoice_exceptions (tenant_id, invoice_id, criterion, queue, blocks_delivery, routing_reason)
VALUES (pg_temp.u('a1'), pg_temp.u('04'), 'high_bill', 'billing_analyst', true, 'bat34 high bill');
UPDATE public.tenants SET settings = settings || '{"disconnect_notice_left_required": false}'::jsonb WHERE id = pg_temp.u('a3');


SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');


-- Controls for source conclusions; no claim these ran successfully.
SELECT pg_temp.observe('C1 app direct status sent',format('UPDATE public.invoices SET status=''sent'' WHERE id=%L',pg_temp.u('01')));
SELECT pg_temp.observe('C2 app direct sent_at',format('UPDATE public.invoices SET sent_at=now() WHERE id=%L',pg_temp.u('01')));
SELECT pg_temp.observe('C3 app direct delivery columns',format('UPDATE public.invoices SET delivery_attempts=1,delivery_failed_reason=''x'',delivery_confirmed_at=now() WHERE id=%L',pg_temp.u('01')));
SELECT pg_temp.observe('C4 held bill send',pg_temp.com('HELD','c1','bill','mail',p_invoice=>'06',p_sha=>pg_temp.h('bill/B34-I6')));
SELECT pg_temp.observe('C5 pre-delivery exception',pg_temp.com('BLOCKED','c1','bill','mail',p_invoice=>'04',p_sha=>pg_temp.h('bill/B34-I4')));
SELECT pg_temp.observe('C6 ordinary send',pg_temp.com('ONE','c1','bill','mail',p_invoice=>'01',p_sha=>pg_temp.h('bill/B34-I1')));
SELECT pg_temp.observe('C7 direct update after send',format('UPDATE public.communications SET channel=''email'' WHERE id=%L',pg_temp.id('ONE')));
SELECT pg_temp.observe('C8 ordinary void path under sealed role',format('SELECT public.void_invoice(%L,%L,''wrong_rate'',''codex void'',true)',pg_temp.u('08'),pg_temp.u('b2')));
SELECT pg_temp.observe('C9 void bill send',pg_temp.com('VOID','c1','bill','mail',p_invoice=>'08',p_sha=>pg_temp.h('bill/B34-I8')));

-- Multi-row values and a writable CTE: delivery attempts must match row count.
SELECT pg_temp.observe('C10 multi-row bill send',format($q$
 INSERT INTO public.communications (tenant_id,customer_id,kind,channel,invoice_id,language,address_used,content_ref,content_sha256,sent_at)
 SELECT %L,%L,'bill','mail',%L,'en','1 Main','s3://codex/image',%L,now()-n*interval '1 hour' FROM generate_series(1,2) n$q$,
 pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.u('01'),pg_temp.h('bill/B34-I1')));
SELECT delivery_attempts,(SELECT count(*) FROM public.communications c WHERE c.invoice_id=i.id AND c.kind='bill' AND c.copies_communication_id IS NULL) AS actual_attempts
 FROM public.invoices i WHERE id=pg_temp.u('01');
SELECT pg_temp.observe('C11 CTE send plus vendor acceptance',format($q$
 WITH c AS (INSERT INTO public.communications (tenant_id,customer_id,kind,channel,invoice_id,language,address_used,content_ref,content_sha256,sent_at)
 VALUES (%L,%L,'bill','mail',%L,'en','1 Main','s3://codex/image',%L,now()) RETURNING id,tenant_id)
 INSERT INTO public.communication_events (tenant_id,communication_id,outcome,occurred_at,source)
 SELECT tenant_id,id,'vendor_accepted',now(),'codex' FROM c$q$,
 pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.u('01'),pg_temp.h('bill/B34-I1')));
SELECT delivery_attempts,(SELECT count(*) FROM public.communications c WHERE c.invoice_id=i.id AND c.kind='bill' AND c.copies_communication_id IS NULL) AS actual_attempts
 FROM public.invoices i WHERE id=pg_temp.u('01');

RESET ROLE;
SET LOCAL session_replication_role=replica;
SELECT pg_temp.observe('C12 owner replica direct sent',format('UPDATE public.invoices SET status=''sent'' WHERE id=%L',pg_temp.u('03')));
SELECT pg_temp.observe('C13 owner replica append-only',format('UPDATE public.communications SET channel=''email'' WHERE id=%L',pg_temp.id('ONE')));
SET LOCAL session_replication_role=origin;
SET LOCAL ROLE tally_core;
SELECT pg_temp.observe('C14 core write attempt',pg_temp.com('CORE','c1','general','mail'));
RESET ROLE;
SELECT r.rolname,
 has_table_privilege(r.rolname,'public.communications','INSERT') AS can_insert_communication,
 has_table_privilege(r.rolname,'public.communications','UPDATE') AS can_update_communication,
 has_table_privilege(r.rolname,'public.communications','DELETE') AS can_delete_communication,
 has_table_privilege(r.rolname,'public.communications','TRUNCATE') AS can_truncate_communication
 FROM pg_roles r WHERE r.rolname LIKE 'tally%' ORDER BY 1;

-- S3: demonstrate why the battery's invariant OR true is not an assertion.
SAVEPOINT invariant_drift;
ALTER TABLE public.communications DISABLE TRIGGER a_enforce_communication;
SELECT pg_temp.observe('S3 battery expression with deliberate drift', 'SELECT public.assert_communication_guard_invariants() IS NULL OR true');
SELECT pg_temp.observe('S3 direct invariant call with same drift', 'SELECT public.assert_communication_guard_invariants()');
ROLLBACK TO invariant_drift;
SELECT pg_temp.observe('C15 restored invariant', 'SELECT public.assert_communication_guard_invariants()');

-- N6: fill is normalization; N3 failure must undo -33's BEFORE-trigger move.
INSERT INTO public.customer_program_enrollments (id,tenant_id,customer_id,program_type,effective_start_date,effective_end_date,expiry_type)
 VALUES (pg_temp.id('EN'),pg_temp.u('a1'),pg_temp.u('c2'),'elderly_disabled',DATE '2026-01-01',pg_temp.today()-10,'calendar');
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.observe('N6 activate',format($q$INSERT INTO public.customer_program_enrollment_events
 (tenant_id,enrollment_id,to_status,effective_date,reason) VALUES (%L,%L,'active','2026-01-01','codex enrolled')$q$,pg_temp.u('a1'),pg_temp.id('EN')));
SELECT pg_temp.observe('N6 wrong-kind old communication',pg_temp.com('WRONG','c2','general','mail',p_sent=>now()-interval '5 days'));
SELECT pg_temp.observe('N6 N3 rejects after S4e passes',format($q$INSERT INTO public.customer_program_enrollment_events
 (tenant_id,enrollment_id,to_status,effective_date,reason,notice_communication_id)
 VALUES (%L,%L,'expired',%L,'codex lapse',%L)$q$,pg_temp.u('a1'),pg_temp.id('EN'),pg_temp.today(),pg_temp.id('WRONG')));
SELECT status FROM public.customer_program_enrollments WHERE id=pg_temp.id('EN');
SELECT pg_temp.observe('N6 lapse wording',pg_temp.tpl('TL','lapse','lapse_notice') || ';' ||
 pg_temp.ver('VL','TL',1,DATE '2020-01-01') || ';' ||pg_temp.var('VLen','VL','en') || ';' ||pg_temp.approve('VL'));
SELECT pg_temp.observe('N6 actual lapse notice',pg_temp.com('LN','c2','lapse_notice','mail',p_var=>'VLen',p_sent=>now()-interval '5 days'));
SELECT pg_temp.observe('N6 lapse with filled reference and date',format($q$INSERT INTO public.customer_program_enrollment_events
 (tenant_id,enrollment_id,to_status,effective_date,reason,notice_communication_id)
 VALUES (%L,%L,'expired',%L,'codex lapse',%L)$q$,pg_temp.u('a1'),pg_temp.id('EN'),pg_temp.today(),pg_temp.id('LN')));
SELECT e.status,x.notice_sent_on,x.notice_ref FROM public.customer_program_enrollments e
 JOIN public.customer_program_enrollment_events x ON x.enrollment_id=e.id AND x.to_status='expired' WHERE e.id=pg_temp.id('EN');
RESET ROLE;

-- N5: post-apply audit of historical bills (this cannot prove migration on a
-- pre-populated source that is different from the author's chosen clone).
SELECT i.id,i.status,i.sent_at,i.delivery_attempts,count(c.id) AS communications
 FROM public.invoices i LEFT JOIN public.communications c ON c.invoice_id=i.id AND c.kind='bill' AND c.copies_communication_id IS NULL
 WHERE i.sent_at IS NOT NULL GROUP BY i.id ORDER BY i.id;
ROLLBACK;

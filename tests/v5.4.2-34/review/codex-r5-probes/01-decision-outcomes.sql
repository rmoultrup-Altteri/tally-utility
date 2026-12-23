-- Codex r5 SOURCE ONLY: NOT EXECUTED. Run as owner on a fresh clone
-- with frozen r5 applied strictly; revoke clone TEMP from PUBLIC/tally_app/tally_core.
-- No role DDL. App-role observations are explicitly marked.
\set ON_ERROR_STOP on
-- ============================================================================
-- BATTERY v5.4.2-34 — one record of everything sent (2026-12-21)
-- Run: psql -U tally -d <db-with-34> -v ON_ERROR_STOP=1 -f battery-34.sql
-- One transaction, rolled back. Fixtures as the owner; every guard the
-- application meets is exercised as tally_app under app.user_id.
-- Each check names its requirement in
-- application/notices-build-2026-12-21/v5.4.2-34-design.md.
--
--   V  objects, grants                 T  notice wording, versioned (T1-T4)
--   L  the record of what was sent     E  outcomes after sending (L6)
--   B  a bill's sending (B1-B3)        N  acts that cite what was sent (N1-N3)
--   P  format needs, consent (P1-P4)   M  loads before go-live
--   H  tenancy, invariants
--
-- Written before the patch: it fails first, at the first object -34 creates.
--
-- Contract the patch must meet (names fixed here):
--   tables  notice_templates (id, tenant_id, template_key, kind, title, answers_rule_ref, created_by, created_at)
--           notice_template_versions (id, tenant_id, template_id, version_number, effective_start, effective_end,
--             status draft|approved|retired, approved_by, approved_at, created_at)
--           notice_template_variants (id, tenant_id, version_id, language, format, content_ref, content_sha256, body_text)
--           communications (id, tenant_id, customer_id, recipient_contact_id, copies_communication_id, kind, channel,
--             invoice_id, location_id, collections_decision_id, dispute_id, template_variant_id, language, format,
--             address_used, content_ref, content_sha256, sent_at, campaign_id, is_load, recorded_by, recorded_at)
--           communication_events (id, tenant_id, communication_id, outcome, reason, occurred_at, source, recorded_by, recorded_at)
--           customer_format_needs (id, tenant_id, customer_id, need, action start|end, effective_date, reason, recorded_by, recorded_at)
--           customer_delivery_consents (id, tenant_id, customer_id, action grant|withdraw, channel, scope bills|notices|all,
--             granted_via portal|email_confirmed, withdraws_id, recorded_by, recorded_at)
--   columns dunning_events.communication_id; service_order_field_visits.notice_left_communication_id,
--           service_order_field_visits.final_reading_id; customer_program_enrollment_events.notice_communication_id
--   setting tenants.settings.disconnect_notice_left_required (boolean; unset = required)
--   functions customer_format_needs_on(p_customer uuid, p_on date) RETURNS text[]
--             customer_consent_live(p_customer uuid, p_channel text, p_scope text, p_at timestamptz) RETURNS boolean
--             disconnect_notice_left_required_as_of(p_tenant uuid, p_at timestamptz) RETURNS boolean
--             assert_communication_guard_invariants()
--   Every refusal the patch raises itself names its requirement in brackets,
--   e.g. "[L6]"; the checks below match on that tag. Constraint refusals
--   match on the constraint's name.
--
-- Settled in writing these tests (design wording follows them):
--   * a held bill is not sent: it is released first [B1];
--   * a bill's communication carries the bill's own image hash [B1];
--   * the first bill communication moves only a pending bill to sent; a bill
--     already past pending (paid, overdue) gets its sent_at only [B2];
--   * a copy carries its original's kind and content hash and names a
--     contact; a copy is never copied [L5];
--   * a disconnection notice names the bill, the location and the decision,
--     and is checked against the decision as live on its sent day [N1].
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
      RAISE NOTICE 'PASS %: refused by % (%)', p_label, p_guard, left(SQLERRM, 120);
      RETURN;
    END IF;
    RAISE EXCEPTION 'FAIL %: refused with % [%] (%), expected % by %', p_label, SQLSTATE, v_con, SQLERRM, p_state, p_guard;
  END;
  RAISE EXCEPTION 'FAIL %: accepted', p_label;
END $$;
CREATE FUNCTION pg_temp.refuses_state(p_label text, p_sql text, p_state text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'caught SQLSTATE=% message=%', SQLSTATE, SQLERRM;
    IF SQLSTATE = p_state THEN
      RAISE NOTICE 'PASS %: refused (%)', p_label, left(SQLERRM, 120);
      RETURN;
    END IF;
    RAISE EXCEPTION 'FAIL %: refused with % (%), expected %', p_label, SQLSTATE, SQLERRM, p_state;
  END;
  RAISE EXCEPTION 'FAIL %: accepted', p_label;
END $$;
CREATE FUNCTION pg_temp.ok(p_label text, p_cond boolean) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_cond IS DISTINCT FROM true THEN RAISE EXCEPTION 'FAIL %', p_label; END IF;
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
-- backdate(): as the owner, a fixture moves a version's approval stamp back
-- (the guard is set aside for that statement only), so a sending dated
-- earlier than today may cite it (L2d).
CREATE FUNCTION pg_temp.backdate(p_ver text, p_days int) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  ALTER TABLE public.notice_template_versions DISABLE TRIGGER a_enforce_notice_template_version;
  UPDATE public.notice_template_versions SET approved_at = approved_at - make_interval(days => p_days) WHERE id = pg_temp.id(p_ver);
  ALTER TABLE public.notice_template_versions ENABLE ALWAYS TRIGGER a_enforce_notice_template_version;
END $$;
-- r3: a decision recorded earlier in this one transaction (now() is the same
-- for every row here, so the order decision < notice < successor needs the
-- decision moved back; -34 r3's notice check reads decisions as of sent_at).
CREATE FUNCTION pg_temp.backdate_dec(p_dec text, p_by interval) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  ALTER TABLE public.collections_decisions DISABLE TRIGGER append_only;
  UPDATE public.collections_decisions SET created_at = created_at - p_by WHERE id = pg_temp.id(p_dec);
  ALTER TABLE public.collections_decisions ENABLE ALWAYS TRIGGER append_only;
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
INSERT INTO public.meter_readings (id, tenant_id, meter_id, reading_date, reading_value, reading_purpose) VALUES
  (pg_temp.u('71'), pg_temp.u('a1'), pg_temp.u('e1'), pg_temp.today(), 50, 'final_read'),
  (pg_temp.u('72'), pg_temp.u('a1'), pg_temp.u('e2'), pg_temp.today(), 60, 'final_read'),
  (pg_temp.u('77'), pg_temp.u('a3'), pg_temp.u('e7'), pg_temp.today(), 70, 'final_read'),
  (pg_temp.u('73'), pg_temp.u('a1'), pg_temp.u('e1'), DATE '2023-05-01', 40, 'regular_cycle'),
  (pg_temp.u('74'), pg_temp.u('a1'), pg_temp.u('e1'), pg_temp.today() - 1, 49, 'turn_off'),
  (pg_temp.u('75'), pg_temp.u('a1'), pg_temp.u('e1'), pg_temp.today(), 51, 'regular_cycle');
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('01'), 'B34-I1', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('02'), 'B34-I2', pg_temp.u('c1'), pg_temp.u('d1'), false);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('03'), 'B34-I3', pg_temp.u('c2'), pg_temp.u('d2'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('04'), 'B34-I4', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a2'), pg_temp.u('05'), 'B34-I5', pg_temp.u('c3'), pg_temp.u('d3'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('06'), 'B34-I6', pg_temp.u('c1'), pg_temp.u('d1'), false);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('07'), 'B34-I7', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('08'), 'B34-I8', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a3'), pg_temp.u('09'), 'B34-I9', pg_temp.u('c7'), pg_temp.u('d7'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('0a'), 'B34-IA', pg_temp.u('c1'), pg_temp.u('d1'), true);
-- r2: the bills were issued a month ago (the owner writes the issuance
-- stamp), so a sending may be dated days back (B1: not before its issue).
UPDATE public.invoices SET first_issued_at = now() - interval '30 days' WHERE first_issued_at IS NOT NULL AND tenant_id IN (pg_temp.u('a1'), pg_temp.u('a2'), pg_temp.u('a3'));
UPDATE public.invoices SET status = 'held', held_at = now(), held_by = pg_temp.u('b2'), hold_reason = 'bat34 hold' WHERE id = pg_temp.u('06');
UPDATE public.invoices SET status = 'paid' WHERE id = pg_temp.u('07');
-- Bill 08's charge on the ledger, so it can be voided (B1f).
INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
VALUES (pg_temp.u('a1'), pg_temp.u('c1'), DATE '2026-03-01', 'charge', 'B34-I8', 60.00, 'invoice', pg_temp.u('08')),
       (pg_temp.u('a1'), pg_temp.u('c2'), DATE '2026-03-01', 'charge', 'B34-I3', 60.00, 'invoice', pg_temp.u('03'));
INSERT INTO public.invoice_exceptions (tenant_id, invoice_id, criterion, queue, blocks_delivery, routing_reason)
VALUES (pg_temp.u('a1'), pg_temp.u('04'), 'high_bill', 'billing_analyst', true, 'bat34 high bill');
UPDATE public.tenants SET settings = settings || '{"disconnect_notice_left_required": false}'::jsonb WHERE id = pg_temp.u('a3');

SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('C0 notice wording',
 pg_temp.tpl('CT','codex_r4_notice','disconnection_notice') || ';' ||
 pg_temp.ver('CV','CT',1,pg_temp.today()-30) || ';' ||
 pg_temp.var('CX','CV','en') || ';' || pg_temp.approve('CV'));
SELECT pg_temp.backdate('CV',30);
SET LOCAL ROLE tally_app;
-- Decision first, notice second at now(): a permitted sequence, not the
-- notice-first successor sequence prohibited by the retry.
SAVEPOINT decision_first;
SELECT pg_temp.admits('C1 decision first and its notice in the same transaction',
 pg_temp.dec('CD','notice','c1','01','d1','e1',pg_temp.today()) || ';' ||
 pg_temp.com('CN','c1','disconnection_notice','mail',p_invoice=>'01',p_loc=>'d1',p_dec=>'CD',p_var=>'CX'));
SELECT pg_temp.refuses_at('C2 notice first then same-meter successor retries',
 pg_temp.dec('CD2','notice','c1','01','d1','e1',pg_temp.today(),'CD'), '40001','[N1a]');
SELECT pg_temp.refuses_at('C3 notice first then first broad decision retries',
 pg_temp.dec('CB','notice','c1','01','d1',NULL,pg_temp.today()), '40001','[N1a]');
ROLLBACK TO decision_first;
SAVEPOINT broad_first;
SELECT pg_temp.admits('C4 location-wide decision then its notice',
 pg_temp.dec('CB','notice','c1','01','d1',NULL,pg_temp.today()) || ';' ||
 pg_temp.com('CN','c1','disconnection_notice','mail',p_invoice=>'01',p_loc=>'d1',p_dec=>'CB',p_var=>'CX'));
SELECT pg_temp.refuses_at('C5 broad notice then first meter decision retries',
 pg_temp.dec('CD','notice','c1','01','d1','e1',pg_temp.today()), '40001','[N1a]');
ROLLBACK TO broad_first;

-- Model the visible timestamps AFTER an eligible successor commits. This is
-- a temporal unit fixture, NOT reproduction of a two-session commit schedule.
-- The owner dates the two decisions; real guards handle every observation.
RESET ROLE;
SELECT pg_temp.admits('C6 eligible predecessor and eligible successor fixture',
 pg_temp.dec('OLD','notice','c1','01','d1',NULL,pg_temp.today()-1) || ';' ||
 pg_temp.dec('NEW','notice','c1','01','d1',NULL,pg_temp.today()-1,'OLD'));
SELECT pg_temp.backdate_dec('OLD',interval '2 minutes');
SELECT pg_temp.backdate_dec('NEW',interval '1 minute');
SET LOCAL ROLE tally_app;
SELECT pg_temp.refuses_at('C7 original decision refused for mailing after successor stamp',
 pg_temp.com('CO','c1','disconnection_notice','mail',p_invoice=>'01',p_loc=>'d1',p_dec=>'OLD',p_var=>'CX',p_sent=>now()-interval '30 seconds'),
 '23514','[A4]');
SELECT pg_temp.admits('C8 eligible successor accepts same mailing instant (R16 qualification)',
 pg_temp.com('CE','c1','disconnection_notice','mail',p_invoice=>'01',p_loc=>'d1',p_dec=>'NEW',p_var=>'CX',p_sent=>now()-interval '30 seconds'));
SELECT pg_temp.admits('C9 a genuinely earlier mailing and later successor can coexist in one transaction',
 pg_temp.dec('NEXT','notice','c1','01','d1',NULL,pg_temp.today()-1,'NEW'));


-- Additional r5 temporal model: a covering decision is NOT a successor of
-- the cited meter decision. Owner moves fixture timestamps, restores guards,
-- then tally_app records the true (modelled) mailing instant. This does not
-- reproduce transaction commit visibility or a two-session race.
RESET ROLE;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('C14 separate eligible meter and location subjects',
 pg_temp.dec('METER','notice','c2','03','d2','e2',pg_temp.today()-1) || ';' ||
 pg_temp.dec('COVER','notice','c2','03','d2',NULL,pg_temp.today()-1));
SELECT pg_temp.backdate_dec('METER',interval '2 minutes');
SELECT pg_temp.backdate_dec('COVER',interval '1 minute');
SET LOCAL ROLE tally_app;
SELECT pg_temp.admits('C15 eligible covering decision leaves original meter citation admissible',
 pg_temp.com('COVERED','c2','disconnection_notice','mail',p_invoice=>'03',p_loc=>'d2',p_dec=>'METER',p_var=>'CX',p_sent=>now()-interval '30 seconds'));
RESET ROLE;
-- Under C4a the direct predecessor is already included by the wider clause.
SELECT pg_temp.ok('C16 every fixture predecessor satisfies coverage', NOT EXISTS (
 SELECT 1 FROM public.collections_decisions n JOIN public.collections_decisions x ON x.id=n.supersedes_id
 WHERE n.tenant_id=pg_temp.u('a1') AND n.act='notice'
 AND (x.tenant_id=n.tenant_id AND x.act=n.act AND x.customer_id=n.customer_id
 AND x.invoice_id IS NOT DISTINCT FROM n.invoice_id AND x.location_id=n.location_id
 AND (x.meter_id IS NULL OR n.meter_id IS NULL OR x.meter_id=n.meter_id)) IS DISTINCT FROM true));

-- Both noneligible covering outcomes, with rollback between fixtures.
DO $$
DECLARE result text;
BEGIN
 FOREACH result IN ARRAY ARRAY['blocked','unevaluable'] LOOP
  BEGIN
   INSERT INTO public.collections_decisions
    (id,tenant_id,customer_id,act,invoice_id,location_id,meter_id,evaluation_date,
     outcome,active_conditions,unevaluable_conditions,governing_condition,valid_until,
     supersedes_id,inputs,inputs_fingerprint,calculated_by,created_at)
   VALUES (pg_temp.id('BAD-'||result),pg_temp.u('a1'),pg_temp.u('c2'),'notice',pg_temp.u('03'),pg_temp.u('d2'),NULL,pg_temp.today()-1,
    result,CASE WHEN result='blocked' THEN ARRAY['medical_hold'] ELSE '{}'::text[] END,
    CASE WHEN result='unevaluable' THEN ARRAY['medical_hold'] ELSE '{}'::text[] END,
    CASE WHEN result='blocked' THEN 'medical_hold' END,NULL,pg_temp.id('COVER'),'{}', 'fp-'||result,'codex r5',now()-interval '45 seconds');
   -- This owner-supplied stamp also demonstrates R18: the retry compares now(),
   -- not supplied created_at. The already-recorded mailing is earlier than now().
   PERFORM pg_temp.ok('C17 owner stamp retained '||result,
    (SELECT created_at=now()-interval '45 seconds' FROM public.collections_decisions WHERE id=pg_temp.id('BAD-'||result)));
   SET LOCAL ROLE tally_app;
   PERFORM pg_temp.refuses_at('C18 noneligible cover refuses original via A10 '||result,
    pg_temp.com('BADNOTICE','c2','disconnection_notice','mail',p_invoice=>'03',p_loc=>'d2',p_dec=>'METER',p_var=>'CX',p_sent=>now()-interval '30 seconds'), '23514','[A10]');
   PERFORM pg_temp.refuses_at('C19 noneligible cover cannot itself authorize via A3 '||result,
    pg_temp.com('BADNOTICE','c2','disconnection_notice','mail',p_invoice=>'03',p_loc=>'d2',p_dec=>'BAD-'||result,p_var=>'CX',p_sent=>now()-interval '30 seconds'), '23514','[A3]');
   RESET ROLE;
   RAISE EXCEPTION USING ERRCODE='ZX001', MESSAGE='rollback this outcome fixture';
  EXCEPTION WHEN SQLSTATE 'ZX001' THEN
   RAISE NOTICE 'caught SQLSTATE=% message=%',SQLSTATE,SQLERRM;
  END;
 END LOOP;
END $$;
RESET ROLE;
-- L9 checks utility as well as customer directly, even for an owner.
SELECT pg_temp.as_user('b3');
SELECT pg_temp.refuses_at('C20 another utility cannot load a door hanger at d1',
 pg_temp.com('FOREIGN-HANGER','c3','door_hanger','door_hanger',p_loc=>'d1',p_load=>true,p_tenant=>'a2'), '23514','[L9]');
ROLLBACK;

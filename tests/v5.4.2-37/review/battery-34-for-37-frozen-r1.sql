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
         -- v5.4.2-37 (R3): a disconnection notice names its day.
      || CASE WHEN p_kind = 'disconnection_notice' AND p_copies IS NULL AND NOT p_load THEN
           format('; INSERT INTO public.disconnect_notice_facts (communication_id, tenant_id, cutoff_date) VALUES (%L, %L, %L)', pg_temp.id(p_name), pg_temp.u(p_tenant), (coalesce(p_sent, now()) AT TIME ZONE 'UTC')::date + 10)
         ELSE '' END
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
         -- v5.4.2-37 (R1): and the two rows it cites.
      || format($q$; INSERT INTO public.collections_decision_rules (tenant_id, decision_id, state_code, service_type, system_kind, customer_class, ground, disconnect_rule_id, disconnect_tariff_id) SELECT %L, %L, 'TX', 'gas', 'distribution', 'residential', 'dangerous_condition', v.r, v.t FROM (VALUES (md5('danger law/B34')::uuid, NULL::uuid), (NULL, (SELECT t.id FROM public.disconnect_tariffs t WHERE t.tenant_id = %L AND t.ground = 'dangerous_condition'))) v(r, t)$q$, pg_temp.u('a1'), pg_temp.id(p_name), pg_temp.u('a1'))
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
  SET CONSTRAINTS ALL IMMEDIATE;    -- v5.4.2-37: the decisions' commit checks run first, or the ALTER is refused
  SET CONSTRAINTS ALL DEFERRED;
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
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT md5('place/B34')::uuid, 'municipality', 'TX', 'TX-B34', 'Fixture city B34', s.id, DATE '2000-01-01', 'test fixture'
  FROM public.places s WHERE s.kind_code = 'state' AND s.state_code = 'TX';
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, owning_place_id, effective_from, evidence_reference, evidence_date)
VALUES (pg_temp.u('a1'), 'gas', 'distribution', 'TX', 'municipal', false, md5('place/B34')::uuid, DATE '2000-01-01', 'Fixture charter', DATE '2000-01-01');
-- v5.4.2-37 (R1): the cut-offs here are for a known danger, which this city's rule
-- cuts off with no notice (its own notices are battery-37's); each cites the two rows.
INSERT INTO public.disconnect_rules (id, state_code, service_type, owner_types, system_kinds, commission_jurisdiction, customer_class, ground, effective_from, source_note, terms_kind, terms_version, terms_source)
VALUES (md5('danger law/B34')::uuid, 'TX', 'gas', '{municipal}', '{distribution}', NULL, 'residential', 'dangerous_condition', DATE '2020-01-01', 'test fixture', 'disconnect', 1, '{"governs": "law", "citation": "Fixture law", "notices": {"kind": "delegated", "note": "fixture"}, "earliest": {"kind": "delegated", "note": "fixture"}, "closed_days": {"kind": "delegated", "note": "fixture"}, "weather": {"kind": "delegated", "note": "fixture"}, "medical": {"kind": "delegated", "note": "fixture"}, "pledge": {"kind": "delegated", "note": "fixture"}, "debts": {"kind": "delegated", "note": "fixture"}, "stops": {"kind": "delegated", "note": "fixture"}, "floor": {"kind": "delegated", "note": "fixture"}, "charge": {"kind": "delegated", "note": "fixture"}}');
INSERT INTO public.disconnect_tariffs (id, tenant_id, state_code, service_type, system_kind, customer_class, ground, effective_from, tariff_reference, terms_kind, terms_version, terms_source)
VALUES (md5('danger tariff/B34')::uuid, pg_temp.u('a1'), 'TX', 'gas', 'distribution', 'residential', 'dangerous_condition', DATE '2020-01-01', 'Fixture tariff', 'disconnect_tariff', 1, '{"citation": "Fixture tariff", "notices": {"kind": "none"}, "earliest": {"kind": "none"}, "closed_days": {"kind": "none"}, "weather": {"kind": "none"}, "medical": {"kind": "none"}, "pledge": {"kind": "none"}, "debts": {"codes": []}, "stops": {"notice": [], "disconnect_order": [], "disconnect_execute": []}, "floor": {"kind": "none"}, "charge": {"kind": "none"}}');
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT md5('place/B34b')::uuid, 'municipality', 'TX', 'TX-B34B', 'Fixture city B34b', s.id, DATE '2000-01-01', 'test fixture'
  FROM public.places s WHERE s.kind_code = 'state' AND s.state_code = 'TX';
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, owning_place_id, effective_from, evidence_reference, evidence_date)
VALUES (pg_temp.u('a2'), 'gas', 'distribution', 'TX', 'municipal', false, md5('place/B34b')::uuid, DATE '2000-01-01', 'Fixture charter', DATE '2000-01-01');
INSERT INTO public.disconnect_tariffs (id, tenant_id, state_code, service_type, system_kind, customer_class, ground, effective_from, tariff_reference, terms_kind, terms_version, terms_source)
VALUES (md5('danger tariff/B34b')::uuid, pg_temp.u('a2'), 'TX', 'gas', 'distribution', 'residential', 'dangerous_condition', DATE '2020-01-01', 'Fixture tariff', 'disconnect_tariff', 1, '{"citation": "Fixture tariff", "notices": {"kind": "none"}, "earliest": {"kind": "none"}, "closed_days": {"kind": "none"}, "weather": {"kind": "none"}, "medical": {"kind": "none"}, "pledge": {"kind": "none"}, "debts": {"codes": []}, "stops": {"notice": [], "disconnect_order": [], "disconnect_execute": []}, "floor": {"kind": "none"}, "charge": {"kind": "none"}}');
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

-- ============================================================== V objects, grants
SELECT pg_temp.ok('V1 the seven tables exist',
  (SELECT count(*) FROM pg_class WHERE relnamespace = 'public'::regnamespace AND relkind = 'r'
     AND relname IN ('notice_templates', 'notice_template_versions', 'notice_template_variants', 'communications',
                     'communication_events', 'customer_format_needs', 'customer_delivery_consents')) = 7);
SELECT pg_temp.ok('V2 the four new columns exist',
  (SELECT count(*) FROM information_schema.columns WHERE table_schema = 'public'
     AND (table_name, column_name) IN (('dunning_events', 'communication_id'), ('service_order_field_visits', 'notice_left_communication_id'),
                                       ('service_order_field_visits', 'final_reading_id'), ('customer_program_enrollment_events', 'notice_communication_id'))) = 4);
SELECT pg_temp.ok('V3 tally_app may not update or delete the record of what was sent',
  NOT has_table_privilege('tally_app', 'public.communications', 'UPDATE')
  AND NOT has_table_privilege('tally_app', 'public.communications', 'DELETE')
  AND NOT has_table_privilege('tally_app', 'public.communication_events', 'UPDATE')
  AND NOT has_table_privilege('tally_app', 'public.communication_events', 'DELETE')
  AND has_table_privilege('tally_app', 'public.communications', 'INSERT'));
SELECT pg_temp.ok('V4 forced row security on every new table',
  (SELECT bool_and(relrowsecurity AND relforcerowsecurity) FROM pg_class WHERE relnamespace = 'public'::regnamespace
     AND relname IN ('notice_templates', 'notice_template_versions', 'notice_template_variants', 'communications',
                     'communication_events', 'customer_format_needs', 'customer_delivery_consents')));
-- V5 (the invariant holds as built) runs last, beside H4 and H5, so a
-- mutation reaches its named check first (mutations-34.py).

SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');

-- ============================================================== T wording, versioned (T1-T3)
SELECT pg_temp.admits('T1a a template', pg_temp.tpl('TD', 'disconnection_notice', 'disconnection_notice'));
SELECT pg_temp.refuses_at('T1b a template key is unique per utility', pg_temp.tpl('TD2', 'disconnection_notice', 'disconnection_notice'), '23505', 'notice_templates');
SELECT pg_temp.refuses_at('T1c a template kind is from the vocabulary', pg_temp.tpl('TX', 'x', 'flyer'), '23514', 'notice_templates_kind_check');
SELECT pg_temp.refuses_at('T1d a bill is not a template kind (its wording is its image)', pg_temp.tpl('TB', 'bill', 'bill'), '23514', 'notice_templates_kind_check');
SELECT pg_temp.admits('T1e templates for the door hanger, the lapse and the reminder',
  pg_temp.tpl('TH', 'door_hanger', 'door_hanger') || ';' || pg_temp.tpl('TL', 'lapse_notice', 'lapse_notice') || ';' || pg_temp.tpl('TR', 'reminder', 'reminder'));
SELECT pg_temp.admits('T2a a draft version and its variants',
  pg_temp.ver('VD1', 'TD', 1, DATE '2026-01-01') || ';' || pg_temp.var('VD1en', 'VD1', 'en') || ';' || pg_temp.var('VD1es', 'VD1', 'es')
  || ';' || pg_temp.var('VD1lp', 'VD1', 'en', 'large_print'));
SELECT pg_temp.refuses_at('T3a one variant per language and format', pg_temp.var('VD1en2', 'VD1', 'en'), '23505', 'notice_template_variants');
SELECT pg_temp.refuses_at('T3b a variant''s format is from the vocabulary', pg_temp.var('VD1x', 'VD1', 'en', 'comic_sans'), '23514', 'notice_template_variants_format_check');
SELECT pg_temp.refuses_at('T3c a variant''s fingerprint is 64 hex',
  format($q$INSERT INTO public.notice_template_variants (tenant_id, version_id, language, format, content_ref, content_sha256) VALUES (%L, %L, 'vi', 'standard', 's3://x', 'abc')$q$,
         pg_temp.u('a1'), pg_temp.id('VD1')), '23514', 'notice_template_variants_content_check');
SELECT pg_temp.refuses_at('T2b an operator does not approve', pg_temp.approve('VD1', 'b1'), '23514', '[T2a]');
SELECT pg_temp.admits('T2c an inactive supervisor sees nothing to approve (row security)', pg_temp.approve('VD1', 'b5'));
SELECT pg_temp.ok('T2c2 and the version stays a draft', (SELECT status = 'draft' FROM public.notice_template_versions WHERE id = pg_temp.id('VD1')));
SELECT pg_temp.admits('T2d another utility''s supervisor sees nothing to approve', pg_temp.approve('VD1', 'b6'));
SELECT pg_temp.ok('T2d2 and the version stays a draft', (SELECT status = 'draft' FROM public.notice_template_versions WHERE id = pg_temp.id('VD1')));
RESET ROLE;
SELECT pg_temp.refuses_at('T2c3 the trigger itself refuses an inactive supervisor (as the owner, past row security)', pg_temp.approve('VD1', 'b5'), '23514', '[T2a]');
SELECT pg_temp.refuses_at('T2d3 … and another utility''s supervisor', pg_temp.approve('VD1', 'b6'), '23514', '[T2a]');
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('T2a2 a supervisor approves', pg_temp.approve('VD1'));
SELECT pg_temp.ok('T2a3 the database stamps the approval and its supervisor', (SELECT approved_at IS NOT NULL AND approved_by = pg_temp.u('b2') AND status = 'approved' FROM public.notice_template_versions WHERE id = pg_temp.id('VD1')));
SELECT pg_temp.refuses_at('T2g an approved version''s start is frozen',
  format('UPDATE public.notice_template_versions SET effective_start = DATE ''2026-02-01'' WHERE id = %L', pg_temp.id('VD1')), '23514', '[T2b]');
SELECT pg_temp.refuses_at('T2h an approved version''s variant is frozen',
  format('UPDATE public.notice_template_variants SET content_sha256 = %L WHERE id = %L', pg_temp.h('other'), pg_temp.id('VD1en')), '23514', '[T2b]');
SELECT pg_temp.refuses_at('T2i no variant is added to an approved version', pg_temp.var('VD1vi', 'VD1', 'vi'), '23514', '[T2b]');
SELECT pg_temp.refuses_at('T2j an approved version is not moved back to draft',
  format('UPDATE public.notice_template_versions SET status = ''draft'' WHERE id = %L', pg_temp.id('VD1')), '23514', '[T2b]');
SELECT pg_temp.refuses_at('T2k a variant is never deleted',
  format('DELETE FROM public.notice_template_variants WHERE id = %L', pg_temp.id('VD1en')), '42501', 'notice_template_variants');
SELECT pg_temp.admits('T2l a draft version of the same template, starting later',
  pg_temp.ver('VD2', 'TD', 2, DATE '2026-06-01') || ';' || pg_temp.var('VD2en', 'VD2', 'en'));
SELECT pg_temp.refuses_at('T2m two approved versions of one template do not overlap', pg_temp.approve('VD2'), '23P01', 'notice_template_versions_no_overlap');
SELECT pg_temp.admits('T2n an approved version may be given an end',
  format('UPDATE public.notice_template_versions SET effective_end = DATE ''2026-05-31'' WHERE id = %L', pg_temp.id('VD1')));
SELECT pg_temp.refuses_at('T2o an end, once given, is not moved',
  format('UPDATE public.notice_template_versions SET effective_end = DATE ''2026-12-31'' WHERE id = %L', pg_temp.id('VD1')), '23514', '[T2b]');
SELECT pg_temp.admits('T2p the next version then approves', pg_temp.approve('VD2'));
SELECT pg_temp.admits('T2q a draft variant may still change before approval',
  pg_temp.ver('VR1', 'TR', 1, DATE '2026-01-01') || ';' || pg_temp.var('VR1en', 'VR1', 'en')
  || format(';UPDATE public.notice_template_variants SET content_sha256 = %L WHERE id = %L', pg_temp.h('fixed'), pg_temp.id('VR1en')));
SELECT pg_temp.refuses_at('T2r a version with no variant is not approved',
  pg_temp.ver('VH0', 'TH', 1, DATE '2026-01-01') || ';' || pg_temp.approve('VH0'), '23514', '[T2c]');
SELECT pg_temp.admits('T2s the door hanger, lapse and reminder wording approved',
  pg_temp.ver('VH0', 'TH', 1, DATE '2026-01-01') || ';' || pg_temp.var('VH0en', 'VH0', 'en') || ';' || pg_temp.approve('VH0')
  || ';' || pg_temp.ver('VL1', 'TL', 1, DATE '2026-01-01') || ';' || pg_temp.var('VL1en', 'VL1', 'en') || ';' || pg_temp.approve('VL1')
  || ';' || pg_temp.approve('VR1'));
SELECT pg_temp.admits('T2t a version approved for later is retired before its start, claiming no day (r3: its end the day before its start)',
  format('UPDATE public.notice_template_versions SET effective_end = %L WHERE id = %L', pg_temp.today() + 9, pg_temp.id('VR1')) || ';' ||
  pg_temp.ver('VR2', 'TR', 2, pg_temp.today() + 10) || ';' || pg_temp.var('VR2en', 'VR2', 'en') || ';' || pg_temp.approve('VR2')
  || format(';UPDATE public.notice_template_versions SET status = ''retired'', effective_end = %L WHERE id = %L', pg_temp.today() + 9, pg_temp.id('VR2')));
-- r2: the door hanger, lapse and reminder wording approved long ago (fixture).
RESET ROLE;
SELECT pg_temp.backdate('VH0', 400); SELECT pg_temp.backdate('VL1', 400); SELECT pg_temp.backdate('VR1', 400);
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');

-- T4 bill messages
RESET ROLE;
INSERT INTO public.bill_messages (id, tenant_id, message_body, effective_start, status)
VALUES (pg_temp.id('BM1'), pg_temp.u('a1'), 'Office closed on holidays', DATE '2026-01-01', 'draft'),
       (pg_temp.id('BM2'), pg_temp.u('a1'), 'Draft message', DATE '2026-01-01', 'draft');
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('T4e an operator does not put a message on bills', format('UPDATE public.bill_messages SET status = ''active'' WHERE id = %L', pg_temp.id('BM1')), '23514', '[T4]');
SELECT pg_temp.refuses_at('T4f nobody writes the approval by hand',
  format('UPDATE public.bill_messages SET approved_by = %L, approved_at = TIMESTAMPTZ ''2020-01-01 00:00Z'' WHERE id = %L', pg_temp.u('b2'), pg_temp.id('BM1')), '23514', '[T4]');
SELECT pg_temp.refuses_at('T4g a message is not inserted active',
  format($q$INSERT INTO public.bill_messages (tenant_id, message_body, effective_start, status) VALUES (%L, 'x', DATE '2026-01-01', 'active')$q$, pg_temp.u('a1')), '23514', '[T4]');
SELECT pg_temp.admits('T4h a supervisor puts it on bills',
  'SELECT pg_temp.as_user(''b2''); ' || format('UPDATE public.bill_messages SET status = ''active'' WHERE id = %L', pg_temp.id('BM1')) || '; SELECT pg_temp.as_user(''b1'')');
SELECT pg_temp.ok('T4i the database stamped the approval', (SELECT approved_by = pg_temp.u('b2') AND approved_at = now() FROM public.bill_messages WHERE id = pg_temp.id('BM1')));
SELECT pg_temp.refuses_at('T4a an approved bill message''s body is frozen',
  format('UPDATE public.bill_messages SET message_body = ''changed'' WHERE id = %L', pg_temp.id('BM1')), '23514', '[T4]');
SELECT pg_temp.refuses_at('T4b an approved bill message''s start is frozen',
  format('UPDATE public.bill_messages SET effective_start = DATE ''2026-02-01'' WHERE id = %L', pg_temp.id('BM1')), '23514', '[T4]');
SELECT pg_temp.admits('T4c an approved bill message may be ended and archived',
  format('UPDATE public.bill_messages SET effective_end = DATE ''2026-12-31'', status = ''archived'' WHERE id = %L', pg_temp.id('BM1')));
SELECT pg_temp.admits('T4d a draft bill message may still change',
  format('UPDATE public.bill_messages SET message_body = ''Draft, edited'' WHERE id = %L', pg_temp.id('BM2')));

-- ============================================================== L the record of what was sent
SELECT pg_temp.admits('L1a a general letter, no wording template needed', pg_temp.com('G1', 'c1', 'general', 'mail'));
SELECT pg_temp.ok('L1b the database stamps who and when',
  (SELECT recorded_by = pg_temp.u('b1') AND recorded_at IS NOT NULL FROM public.communications WHERE id = pg_temp.id('G1')));
SELECT pg_temp.refuses_state('L1c no update', format('UPDATE public.communications SET channel = ''email'' WHERE id = %L', pg_temp.id('G1')), '42501');
SELECT pg_temp.refuses_state('L1d no delete', format('DELETE FROM public.communications WHERE id = %L', pg_temp.id('G1')), '42501');
SELECT pg_temp.refuses_at('L1e not sent in the future', pg_temp.com('G2', 'c1', 'general', 'mail', p_sent => now() + interval '1 hour'), '23514', '[L1a]');
SELECT pg_temp.refuses_at('L1f the content is referenced and fingerprinted', pg_temp.com('G3', 'c1', 'general', 'mail', p_sha => 'nothex'), '23514', 'communications_content_check');
SELECT pg_temp.refuses_at('L1g an address is recorded',
  replace(pg_temp.com('G4', 'c1', 'general', 'mail'), '''1 Main, Brenham TX 77833''', ''' ''' ), '23514', 'communications_address_check');
SELECT pg_temp.refuses_at('L1h a recorder is a user', 'SELECT set_config(''app.user_id'', '''', true);' || pg_temp.com('G5', 'c1', 'general', 'mail'), '23514', '[L1b]');
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('L2a a kind from the vocabulary', pg_temp.com('G6', 'c1', 'flyer', 'mail'), '23514', 'communications_kind_check');
SELECT pg_temp.refuses_at('L4a a channel from the vocabulary', pg_temp.com('G7', 'c1', 'general', 'pigeon'), '23514', 'communications_channel_check');
SELECT pg_temp.refuses_at('L2b a regulated notice names its wording', pg_temp.com('R1', 'c1', 'reminder', 'mail', p_invoice => '01'), '23514', '[L2a]');
SELECT pg_temp.refuses_at('L2c the wording is of its own kind', pg_temp.com('R2', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VL1en'), '23514', '[L2b]');
SELECT pg_temp.refuses_at('L2d the wording is approved',
  pg_temp.ver('VR3', 'TR', 3, DATE '2028-01-01') || ';' || pg_temp.var('VR3en', 'VR3', 'en') || ';' ||
  pg_temp.com('R3', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VR3en'), '23514', '[L2b]');
SELECT pg_temp.refuses_at('L2e the wording is in effect on the day sent',
  pg_temp.com('R4', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VR1en', p_sent => TIMESTAMPTZ '2025-12-15 12:00Z'), '23514', '[L2b]');
SELECT pg_temp.refuses_at('L2f a retired version is cited only for a day it was in effect', pg_temp.com('R5', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VR2en'), '23514', '[L2b]');
SELECT pg_temp.refuses_at('L3a the language sent is the variant''s', pg_temp.com('R6', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VR1en', p_lang => 'es'), '23514', '[L3]');
SELECT pg_temp.refuses_at('L3b the format sent is the variant''s',
  pg_temp.com('R7', 'c1', 'disconnection_notice', 'mail', p_invoice => '01', p_loc => 'd1', p_var => 'VD2en', p_format => 'large_print'), '23514', '[L3]');
SELECT pg_temp.refuses_at('L3c a language is from the vocabulary', pg_temp.com('G8', 'c1', 'general', 'mail', p_lang => 'xx'), '23514', 'communications_language_check');
SELECT pg_temp.admits('L2g a reminder with its wording', pg_temp.com('R8', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VR1en'));
SELECT pg_temp.refuses_at('L9a a bill named is the customer''s own', pg_temp.com('R9', 'c2', 'reminder', 'mail', p_invoice => '01', p_var => 'VR1en'), '23514', '[L9]');
SELECT pg_temp.refuses_at('L9b a location named is the customer''s own', pg_temp.com('G9', 'c1', 'general', 'mail', p_loc => 'd2'), '23514', '[L9]');
SELECT pg_temp.admits('L4b an email with no consent is still recorded (Kyle 5.1)', pg_temp.com('G10', 'c1', 'general', 'email'));
-- L5 copies
SELECT pg_temp.refuses_at('L5a a recipient contact is the customer''s own', pg_temp.com('G11', 'c1', 'general', 'mail', p_contact => 'f2'), '23514', '[L5]');
SELECT pg_temp.refuses_at('L5b a copy names a contact', pg_temp.com('CP1', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VR1en', p_sha => pg_temp.h('R8'), p_copies => 'R8'), '23514', '[L5]');
SELECT pg_temp.refuses_at('L5c a copy carries its original''s content',
  pg_temp.com('CP2', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VR1en', p_contact => 'f1', p_copies => 'R8'), '23514', '[L5]');
SELECT pg_temp.refuses_at('L5d a copy is of the same customer''s communication',
  pg_temp.com('CP3', 'c2', 'reminder', 'mail', p_var => 'VR1en', p_sha => pg_temp.h('R8'), p_contact => 'f2', p_copies => 'R8'), '23514', '[L5]');
SELECT pg_temp.admits('L5e a copy to the landlord',
  pg_temp.com('CP4', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VR1en', p_sha => pg_temp.h('R8'), p_contact => 'f1', p_copies => 'R8'));
SELECT pg_temp.refuses_at('L5f a copy is never copied',
  pg_temp.com('CP5', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VR1en', p_sha => pg_temp.h('R8'), p_contact => 'f1', p_copies => 'CP4'), '23514', '[L5]');
SELECT pg_temp.refuses_at('L5g a copy keeps its original''s kind',
  pg_temp.com('CP6', 'c1', 'general', 'mail', p_sha => pg_temp.h('R8'), p_contact => 'f1', p_copies => 'R8'), '23514', '[L5]');
-- door hanger kind and channel
SELECT pg_temp.refuses_at('L2h a door hanger is left by hand', pg_temp.com('H1', 'c1', 'door_hanger', 'mail', p_loc => 'd1', p_var => 'VH0en'), '23514', '[L2c]');
SELECT pg_temp.refuses_at('L2i a door hanger names its premises', pg_temp.com('H2', 'c1', 'door_hanger', 'door_hanger', p_var => 'VH0en'), '23514', '[L2c]');

-- ============================================================== E outcomes after sending (L6)
SELECT pg_temp.admits('E1a the vendor accepted, then delivered', pg_temp.out('O1', 'G1', 'vendor_accepted') || ';' || pg_temp.out('O2', 'G1', 'delivered'));
SELECT pg_temp.refuses_at('E1b an outcome from the vocabulary', pg_temp.out('O3', 'G1', 'lost'), '23514', 'communication_events_outcome_check');
SELECT pg_temp.refuses_at('E1c a return names its reason', pg_temp.out('O4', 'G10', 'returned'), '23514', 'communication_events_reason_check');
SELECT pg_temp.admits('E1d an email bounced', pg_temp.out('O5', 'G10', 'bounced'));
SELECT pg_temp.refuses_at('E1e no delivery after a bounce', pg_temp.out('O6', 'G10', 'delivered'), '23514', '[L6]');
SELECT pg_temp.refuses_at('E1f nothing happens before it was sent', pg_temp.out('O7', 'R8', 'delivered', p_at => now() - interval '400 days'), '23514', '[L6]');
SELECT pg_temp.refuses_at('E1g nothing is reported from the future', pg_temp.out('O8', 'R8', 'delivered', p_at => now() + interval '1 day'), '23514', '[L6]');
SELECT pg_temp.refuses_state('E1h no update of an outcome', format('UPDATE public.communication_events SET outcome = ''bounced'' WHERE id = %L', pg_temp.id('O2')), '42501');
SELECT pg_temp.admits('E1i a letter returned, the customer deceased', pg_temp.out('O9', 'R8', 'returned', 'deceased'));
SELECT pg_temp.refuses_at('E1j no delivery after a return', pg_temp.out('O10', 'R8', 'delivered'), '23514', '[L6]');

-- ============================================================== B a bill's sending
SELECT pg_temp.refuses_at('B1a a draft bill is not sent', pg_temp.com('S2', 'c1', 'bill', 'mail', p_invoice => '02', p_sha => pg_temp.h('bill/B34-I2')), '23514', '[B1]');
SELECT pg_temp.refuses_at('B1b a held bill is not sent', pg_temp.com('S6', 'c1', 'bill', 'mail', p_invoice => '06', p_sha => pg_temp.h('bill/B34-I6')), '23514', '[B1]');
SELECT pg_temp.refuses_at('B1c a bill with an open blocking exception is not sent', pg_temp.com('S4', 'c1', 'bill', 'mail', p_invoice => '04', p_sha => pg_temp.h('bill/B34-I4')), '23514', 'control gate) [B1]');
SELECT pg_temp.refuses_at('B1d a bill''s sending carries the bill''s image', pg_temp.com('S1x', 'c1', 'bill', 'mail', p_invoice => '01'), '23514', '[B1]');
SELECT pg_temp.refuses_at('B1e a bill''s sending names its bill', pg_temp.com('S0', 'c1', 'bill', 'mail', p_sha => pg_temp.h('bill/B34-I1')), '23514', '[B1]');
SELECT pg_temp.refuses_at('B2a a bill is not set sent directly', format('UPDATE public.invoices SET status = ''sent'' WHERE id = %L', pg_temp.u('01')), '23514', '[B2]');
SELECT pg_temp.refuses_at('B2b sent_at is not written directly', format('UPDATE public.invoices SET sent_at = now() WHERE id = %L', pg_temp.u('01')), '23514', '[B2]');
SELECT pg_temp.refuses_at('B3a the delivery columns are not written directly',
  format('UPDATE public.invoices SET delivery_attempts = 3 WHERE id = %L', pg_temp.u('01')), '23514', '[B3]');
SELECT pg_temp.refuses_at('B3w the failure reason is not written directly',
  format('UPDATE public.invoices SET delivery_failed_reason = ''bounced'' WHERE id = %L', pg_temp.u('01')), '23514', '[B3]');
SELECT pg_temp.refuses_at('B3x the confirmation is not written directly',
  format('UPDATE public.invoices SET delivery_confirmed_at = now() WHERE id = %L', pg_temp.u('01')), '23514', '[B3]');
SELECT pg_temp.refuses_at('B3y a bill is not inserted with attempts',
  format($q$INSERT INTO public.invoices (tenant_id, invoice_number, customer_id, location_id, is_consolidated, invoice_date, billing_period, period_start, period_end, due_date, amount_due, delivery_attempts)
            VALUES (%L, 'B34-IY', %L, %L, false, DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00, 1)$q$,
         pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('d1')), '23514', '[B3]');
SELECT pg_temp.refuses_at('B3z … nor with a confirmation',
  format($q$INSERT INTO public.invoices (tenant_id, invoice_number, customer_id, location_id, is_consolidated, invoice_date, billing_period, period_start, period_end, due_date, amount_due, delivery_confirmed_at)
            VALUES (%L, 'B34-IZ', %L, %L, false, DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00, now())$q$,
         pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('d1')), '23514', '[B3]');
SELECT pg_temp.refuses_at('B3v … nor with a failure reason',
  format($q$INSERT INTO public.invoices (tenant_id, invoice_number, customer_id, location_id, is_consolidated, invoice_date, billing_period, period_start, period_end, due_date, amount_due, delivery_failed_reason)
            VALUES (%L, 'B34-IW', %L, %L, false, DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00, 'bounced')$q$,
         pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('d1')), '23514', '[B3]');
SELECT pg_temp.refuses_at('B2g a bill is not inserted already sent',
  format($q$INSERT INTO public.invoices (tenant_id, invoice_number, customer_id, location_id, is_consolidated, invoice_date, billing_period, period_start, period_end, due_date, amount_due, status, sent_at)
            VALUES (%L, 'B34-IX', %L, %L, false, DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00, 'sent', now())$q$,
         pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('d1')), '23514', '[B2]');
SELECT pg_temp.admits('B2c the first emailing sends the bill',
  pg_temp.com('S1', 'c1', 'bill', 'email', p_invoice => '01', p_sha => pg_temp.h('bill/B34-I1'), p_sent => now() - interval '3 days'));
SELECT pg_temp.ok('B2d the bill is sent, at the communication''s time, once',
  (SELECT status = 'sent' AND sent_at = now() - interval '3 days' AND delivery_attempts = 1 FROM pg_temp.inv('01')));
SELECT pg_temp.admits('B3b it bounced, then was mailed',
  pg_temp.out('O11', 'S1', 'bounced', 'mailbox full', now() - interval '2 days')
  || ';' || pg_temp.com('S1b', 'c1', 'bill', 'mail', p_invoice => '01', p_sha => pg_temp.h('bill/B34-I1')));
SELECT pg_temp.ok('B3c attempts counted, the failure kept, sent_at unchanged',
  (SELECT sent_at = now() - interval '3 days' AND delivery_attempts = 2 AND delivery_failed_reason ~ 'mailbox full' AND delivery_confirmed_at IS NULL FROM pg_temp.inv('01')));
SELECT pg_temp.admits('B3d the mailing delivered', pg_temp.out('O12', 'S1b', 'delivered'));
SELECT pg_temp.ok('B3e delivery confirmed from the record', (SELECT delivery_confirmed_at IS NOT NULL FROM pg_temp.inv('01')));
SELECT pg_temp.admits('B2e a bill already paid gets its sent_at only',
  pg_temp.com('S7', 'c1', 'bill', 'mail', p_invoice => '07', p_sha => pg_temp.h('bill/B34-I7')));
SELECT pg_temp.ok('B2f the paid bill stays paid', (SELECT status = 'paid' AND sent_at IS NOT NULL FROM pg_temp.inv('07')));
SELECT pg_temp.refuses_at('B1f a void bill is not sent',
  format('SELECT public.void_invoice(%L, %L, ''wrong_rate'', ''bat34 void'', true)', pg_temp.u('08'), pg_temp.u('b2')) || ';' ||
  pg_temp.com('S8', 'c1', 'bill', 'mail', p_invoice => '08', p_sha => pg_temp.h('bill/B34-I8')), '23514', '[B1]');

-- ============================================================== N acts cite what was sent
-- N1 the shutoff notice
RESET ROLE;
SELECT pg_temp.as_user('b1');
SET LOCAL ROLE tally_app;
SELECT pg_temp.admits('N1a a notice decision for bill 03 at d2', pg_temp.dec('DN', 'notice', 'c2', '03', 'd2', NULL, pg_temp.today()));
RESET ROLE;
SELECT pg_temp.backdate_dec('DN', interval '2 minutes');
SET LOCAL ROLE tally_app;
SELECT pg_temp.refuses_at('N1b a disconnection notice names its decision',
  pg_temp.com('N0', 'c2', 'disconnection_notice', 'mail', p_invoice => '03', p_loc => 'd2', p_var => 'VD2en'), '23514', '[N1a]');
SELECT pg_temp.refuses_at('N1c the decision is for its bill',
  pg_temp.com('N2', 'c1', 'disconnection_notice', 'mail', p_invoice => '01', p_loc => 'd1', p_dec => 'DN', p_var => 'VD2en'), '23514', 'is about bill');
SELECT pg_temp.admits('N1d the notice, under its live decision',
  pg_temp.com('N1', 'c2', 'disconnection_notice', 'mail', p_invoice => '03', p_loc => 'd2', p_dec => 'DN', p_var => 'VD2en', p_sent => now() - interval '1 minute'));
SELECT pg_temp.refuses_at('N1e a shutoff notice step cites its communication', pg_temp.dun('DE0', '03', 'c2', 'shutoff_notice_sent', 'DN', NULL), '23514', '[N1b]');
SELECT pg_temp.refuses_at('N1f the step cites a notice of its own bill and decision', pg_temp.dun('DE1', '03', 'c2', 'shutoff_notice_sent', 'DN', 'R8'), '23514', '[N1b]');
SELECT pg_temp.admits('N1g the step cites its notice', pg_temp.dun('DE2', '03', 'c2', 'shutoff_notice_sent', 'DN', 'N1'));
SELECT pg_temp.refuses_at('N1h a reminder step cites a reminder communication', pg_temp.dun('DE3', '01', 'c1', 'reminder_sent', NULL, NULL), '23514', '[N1b]');
SELECT pg_temp.admits('N1i a reminder step cites its reminder', pg_temp.dun('DE4', '01', 'c1', 'reminder_sent', NULL, 'R8'));
SELECT pg_temp.refuses_at('N1j a step that sends nothing cites nothing',
  pg_temp.dun('DE5', '01', 'c1', 'resolved', NULL, 'R8'), '23514', '[N1b]');
SELECT pg_temp.admits('N1k a superseding decision', pg_temp.dec('DN2', 'notice', 'c2', '03', 'd2', NULL, pg_temp.today(), 'DN', 'fp-DN2'));
SELECT pg_temp.refuses_at('N1l a notice under a superseded decision is refused',
  pg_temp.com('N3', 'c2', 'disconnection_notice', 'mail', p_invoice => '03', p_loc => 'd2', p_dec => 'DN', p_var => 'VD2en'), '23514', 'is superseded');

-- N2 the executed disconnect
SELECT pg_temp.admits('N2a an execute decision and its order at d1',
  pg_temp.dec('DX', 'disconnect_execute', 'c1', NULL, 'd1', NULL, pg_temp.today()) || ';' ||
  pg_temp.dec('DO', 'disconnect_order', 'c1', NULL, 'd1', NULL, pg_temp.today()) || ';' || pg_temp.so('SO1', 'c1', 'd1', 'e1', 'DO'));
SELECT pg_temp.refuses_at('N2b an executed disconnect cites the notice left (required by default)',
  pg_temp.visit('VI0', 'SO1', 'DX', NULL, '71'), '23514', '[N2a]');
SELECT pg_temp.refuses_at('N2c the notice left is a door hanger at the order''s premises',
  pg_temp.visit('VI1', 'SO1', 'DX', 'G1', '71'), '23514', '[N2a]');
SELECT pg_temp.admits('N2d the door hanger left', pg_temp.com('H3', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VH0en'));
SELECT pg_temp.refuses_at('N2e an executed disconnect cites its final read', pg_temp.visit('VI2', 'SO1', 'DX', 'H3', NULL), '23514', '[N2b]');
SELECT pg_temp.refuses_at('N2f the final read is of the order''s meter', pg_temp.visit('VI3', 'SO1', 'DX', 'H3', '72'), '23514', '[N2b]');
SELECT pg_temp.refuses_at('N2c2 a letter at the premises is not a door hanger',
  pg_temp.com('G12', 'c1', 'general', 'hand_delivery', p_loc => 'd1') || ';' || pg_temp.visit('VI1b', 'SO1', 'DX', 'G12', '71'), '23514', '[N2a]');
SELECT pg_temp.refuses_at('N2c3 a copy of the door hanger (to the landlord) is not the notice left',
  pg_temp.com('HC', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VH0en', p_sha => pg_temp.h('H3'), p_contact => 'f1', p_copies => 'H3')
  || ';' || pg_temp.visit('VI5', 'SO1', 'DX', 'HC', '71'), '23514', '[N2a]');
SELECT pg_temp.refuses_at('N2f2 a 2023 cycle read is not the final read', pg_temp.visit('VI6', 'SO1', 'DX', 'H3', '73'), '23514', '[N2b]');
SELECT pg_temp.refuses_at('N2f3 yesterday''s turn-off read is not the visit''s', pg_temp.visit('VI7', 'SO1', 'DX', 'H3', '74'), '23514', '[N2b]');
SELECT pg_temp.refuses_at('N2f4 today''s cycle read is not a final read', pg_temp.visit('VI8', 'SO1', 'DX', 'H3', '75'), '23514', '[N2b]');
-- r5 item 8: the door hanger's day; the final read's utility (the owner sees every utility's rows)
SELECT pg_temp.refuses_at('R5-8a yesterday''s door hanger at the premises is not the notice left today',
  pg_temp.com('H6', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VH0en', p_sent => now() - interval '1 day')
  || ';' || pg_temp.visit('VI15', 'SO1', 'DX', 'H6', '71'), '23514', '[N2a]');
SELECT pg_temp.refuses_at('R5-8b a read stored under another utility on the order''s meter is not the final read (as the owner)',
  'RESET ROLE; ' || format($q$INSERT INTO public.meter_readings (id, tenant_id, meter_id, reading_date, reading_value, reading_purpose) VALUES (%L, %L, %L, %L, 9, 'final_read'); $q$,
                          pg_temp.u('7f'), pg_temp.u('a3'), pg_temp.u('e1'), pg_temp.today())
  || pg_temp.visit('VI16', 'SO1', 'DX', 'H3', '7f'), '23514', '[N2b]');
SELECT pg_temp.admits('N2g with the notice left and the read', pg_temp.visit('VI4', 'SO1', 'DX', 'H3', '71'));
RESET ROLE;
SELECT pg_temp.ok('N2h the setting reads required when unset, off where turned off',
  public.disconnect_notice_left_required_as_of(pg_temp.u('a1'), clock_timestamp())
  AND NOT public.disconnect_notice_left_required_as_of(pg_temp.u('a3'), clock_timestamp()));
SELECT pg_temp.refuses_at('N2i the setting is a boolean',
  format('UPDATE public.tenants SET settings = settings || ''{"disconnect_notice_left_required": "no"}''::jsonb WHERE id = %L', pg_temp.u('a2')), '23514', 'disconnect_notice_left');
SELECT pg_temp.refuses_state('N2j the reader takes a finite instant', format('SELECT public.disconnect_notice_left_required_as_of(%L, ''infinity'')', pg_temp.u('a1')), '22004');

-- N3 a lapse cites its notice (-33 R3)
RESET ROLE;
CREATE FUNCTION pg_temp.lapse(p_com text, p_ref text DEFAULT NULL, p_on date DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason, notice_ref, notice_sent_on, notice_communication_id)
                   VALUES (%L, %L, 'expired', %L, 'bat34 lapsed', %L, %L, %L)$q$,
                pg_temp.u('a1'), pg_temp.id('EN1'), pg_temp.today(), p_ref, p_on, pg_temp.id(p_com))
$$;
GRANT EXECUTE ON FUNCTION pg_temp.lapse(text, text, date) TO tally_app;
INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, effective_end_date, expiry_type)
VALUES (pg_temp.id('EN1'), pg_temp.u('a1'), pg_temp.u('c2'), 'elderly_disabled', DATE '2026-01-01', pg_temp.today() - 10, 'calendar');
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('N3a the enrollment is active',
  format($q$INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason)
            VALUES (%L, %L, 'active', DATE '2026-01-01', 'bat34 enrolled')$q$, pg_temp.u('a1'), pg_temp.id('EN1')));
SELECT pg_temp.refuses_at('N3b after go-live a lapse cites its communication, not only a reference', pg_temp.lapse(NULL, 'letter 12', pg_temp.today() - 5), '23514', '[N3]');
SELECT pg_temp.refuses_at('N3c the communication is a lapse notice (a reminder sent five days ago is not)',
  pg_temp.com('G9', 'c2', 'reminder', 'mail', p_var => 'VR1en', p_sent => now() - interval '5 days') || ';' || pg_temp.lapse('G9'), '23514', '[N3]');
SELECT pg_temp.admits('N3d the lapse notice, sent five days ago',
  pg_temp.com('LN1', 'c2', 'lapse_notice', 'mail', p_var => 'VL1en', p_sent => now() - interval '5 days'));
SELECT pg_temp.refuses_at('N3e the notice is of the enrollment''s customer',
  pg_temp.com('LN2', 'c1', 'lapse_notice', 'mail', p_var => 'VL1en', p_sent => now() - interval '5 days') || ';' || pg_temp.lapse('LN2'), '23514', '[N3]');
SELECT pg_temp.refuses_at('N3e2 with no session user, the lapse citing its notice meets -33''s refusal first (the fill refuses nothing)',
  'SELECT set_config(''app.user_id'', '''', true); ' || pg_temp.lapse('LN1'), '23514', '[S1c]');
SELECT pg_temp.refuses_at('N3e3 with a malformed session user, -33''s refusal comes first too',
  'SELECT set_config(''app.user_id'', ''not-a-uuid'', true); ' || pg_temp.lapse('LN1'), '23514', '[S1c]');
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('N3f the lapse cites its notice', pg_temp.lapse('LN1'));
SELECT pg_temp.refuses_at('T2e an end date before the day of a sending that used the wording (LN1, five days ago) is refused',
  format('UPDATE public.notice_template_versions SET effective_end = %L WHERE id = %L', pg_temp.today() - 10, pg_temp.id('VL1')), '23514', '[T2e]');
SELECT pg_temp.admits('T2f … an end date on or after that day is admitted',
  format('UPDATE public.notice_template_versions SET effective_end = %L WHERE id = %L', pg_temp.today() - 5, pg_temp.id('VL1')));
SELECT pg_temp.ok('N3g the database fills the notice''s date and reference',
  (SELECT notice_sent_on = ((now() - interval '5 days') AT TIME ZONE 'UTC')::date AND notice_ref IS NOT NULL
     FROM public.customer_program_enrollment_events WHERE enrollment_id = pg_temp.id('EN1') AND to_status = 'expired'));

-- ============================================================== P format needs and consent
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('P1a large print from March 1', pg_temp.need('FN1', 'c1', 'large_print', 'start', DATE '2026-03-01'));
SELECT pg_temp.refuses_at('P1b a need from the vocabulary', pg_temp.need('FN2', 'c1', 'calligraphy', 'start', DATE '2026-03-01'), '23514', 'customer_format_needs_need_check');
SELECT pg_temp.refuses_at('P1c a need already in effect is not started again', pg_temp.need('FN3', 'c1', 'large_print', 'start', DATE '2026-04-01'), '23514', '[P1]');
SELECT pg_temp.refuses_at('P1d a need not in effect is not ended', pg_temp.need('FN4', 'c1', 'braille', 'end', DATE '2026-04-01'), '23514', '[P1]');
SELECT pg_temp.refuses_at('P1e an end is after its start', pg_temp.need('FN5', 'c1', 'large_print', 'end', DATE '2026-02-01'), '23514', '[P1]');
SELECT pg_temp.admits('P1f ended June 1', pg_temp.need('FN6', 'c1', 'large_print', 'end', DATE '2026-06-01'));
SELECT pg_temp.ok('P1g the needs on a day',
  public.customer_format_needs_on(pg_temp.u('c1'), DATE '2026-04-15') = ARRAY['large_print']
  AND cardinality(public.customer_format_needs_on(pg_temp.u('c1'), DATE '2026-06-01')) = 0
  AND cardinality(public.customer_format_needs_on(pg_temp.u('c1'), DATE '2026-02-28')) = 0);
SELECT pg_temp.refuses_state('P1h no update of a need', format('UPDATE public.customer_format_needs SET need = ''braille'' WHERE id = %L', pg_temp.id('FN1')), '42501');
-- P2, P3 consent
SELECT pg_temp.refuses_at('P3a electing email bills needs a live grant',
  format('UPDATE public.customers SET billing_delivery_method = ''email'' WHERE id = %L', pg_temp.u('c2')), '23514', '[P3]');
SELECT pg_temp.refuses_at('P2a a grant is given on the portal or by a confirmed email',
  pg_temp.consent('CG0', 'c2', 'grant', 'email', 'bills', 'phone_call'), '23514', 'customer_delivery_consents_via_check');
SELECT pg_temp.admits('P2b a grant for bills by email', pg_temp.consent('CG1', 'c2', 'grant', 'email', 'bills'));
SELECT pg_temp.ok('P2c the grant is live for bills, not for notices',
  public.customer_consent_live(pg_temp.u('c2'), 'email', 'bills', clock_timestamp())
  AND NOT public.customer_consent_live(pg_temp.u('c2'), 'email', 'notices', clock_timestamp()));
SELECT pg_temp.admits('P3b then email bills may be elected',
  format('UPDATE public.customers SET billing_delivery_method = ''email'' WHERE id = %L', pg_temp.u('c2')));
SELECT pg_temp.refuses_at('P2d a withdrawal names a live grant of the same customer',
  pg_temp.consent('CW0', 'c1', 'withdraw', 'email', 'bills', p_withdraws => 'CG1'), '23514', '[P2]');
SELECT pg_temp.admits('P3c the withdrawal always succeeds', pg_temp.consent('CW1', 'c2', 'withdraw', 'email', 'bills', p_withdraws => 'CG1'));
SELECT pg_temp.ok('P3d and moves the election to mail',
  (SELECT billing_delivery_method = 'mail' FROM public.customers WHERE id = pg_temp.u('c2'))
  AND NOT public.customer_consent_live(pg_temp.u('c2'), 'email', 'bills', clock_timestamp()));
SELECT pg_temp.refuses_at('P2e a grant is withdrawn once', pg_temp.consent('CW2', 'c2', 'withdraw', 'email', 'bills', p_withdraws => 'CG1'), '23514', '[P2]');
SELECT pg_temp.admits('P2f an "all" grant covers bills', pg_temp.consent('CG2', 'c1', 'grant', 'portal', 'all'));
SELECT pg_temp.ok('P2g scope all covers both', public.customer_consent_live(pg_temp.u('c1'), 'portal', 'bills', clock_timestamp())
  AND public.customer_consent_live(pg_temp.u('c1'), 'portal', 'notices', clock_timestamp()));
SELECT pg_temp.refuses_state('P2h no update of a consent', format('UPDATE public.customer_delivery_consents SET scope = ''all'' WHERE id = %L', pg_temp.id('CG1')), '42501');
-- P4 language dated
SELECT pg_temp.admits('P4a the language changes', format('UPDATE public.customers SET preferred_language = ''es'' WHERE id = %L', pg_temp.u('c1')));
SELECT pg_temp.ok('P4b and the change to Spanish is in the dated history, with its old value and time',
  EXISTS (SELECT 1 FROM public.customer_attribute_history WHERE customer_id = pg_temp.u('c1') AND attribute = 'preferred_language'
             AND new_value = 'es' AND old_value IS DISTINCT FROM 'es' AND old_value IS NOT NULL AND effective_at >= now()));

-- ============================================================== M loads before go-live
SELECT pg_temp.as_user('b3');
SELECT pg_temp.admits('M1a a2 (not yet live) loads a reminder from the old system with no wording',
  pg_temp.com('LD1', 'c3', 'reminder', 'mail', p_invoice => '05', p_load => true, p_tenant => 'a2', p_sent => TIMESTAMPTZ '2025-06-01 12:00Z'));
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('M1b a1 (live) loads nothing', pg_temp.com('LD2', 'c1', 'reminder', 'mail', p_invoice => '01', p_load => true), '23514', '[M]');

-- ============================================================== R2 round 1's findings (v5.4.2-34-r2-plan.md)
SELECT pg_temp.as_user('b1');
-- item 9: retirement closes the bracket; no sending before approval; a retired version's own days
SELECT pg_temp.admits('R2-9a a quarterly reminder template, approved today from 2020',
  pg_temp.tpl('TQ', 'reminder_q', 'reminder') || ';' || pg_temp.ver('VQ', 'TQ', 1, DATE '2020-01-01') || ';' || pg_temp.var('VQen', 'VQ', 'en') || ';' || pg_temp.approve('VQ'));
SELECT pg_temp.refuses_at('R2-9b nothing is sent in wording before it was approved (sent ten days ago, approved today)',
  pg_temp.com('RQ1', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VQen', p_sent => now() - interval '10 days'), '23514', '[L2d]');
SELECT pg_temp.refuses_at('R2-9c retirement needs an end date', format('UPDATE public.notice_template_versions SET status = ''retired'' WHERE id = %L', pg_temp.id('VQ')), '23514', '[T2f]');
SELECT pg_temp.refuses_at('R2-9d … no later than today',
  format('UPDATE public.notice_template_versions SET status = ''retired'', effective_end = %L WHERE id = %L', pg_temp.today() + 1, pg_temp.id('VQ')), '23514', '[T2f]');
SELECT pg_temp.admits('R2-9e a reminder in VQ today, then VQ retired today',
  pg_temp.com('RQ2', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VQen')
  || format(';UPDATE public.notice_template_versions SET status = ''retired'', effective_end = %L WHERE id = %L', pg_temp.today(), pg_temp.id('VQ')));
SELECT pg_temp.admits('R2-9f a reminder recorded late, sent today in the now-retired wording, cites it',
  pg_temp.com('RQ3', 'c2', 'reminder', 'mail', p_invoice => '03', p_var => 'VQen'));
SELECT pg_temp.refuses_at('R2-9g a new version does not claim the retired one''s days',
  pg_temp.ver('VQ2', 'TQ', 2, DATE '2020-01-01') || ';' || pg_temp.var('VQ2en', 'VQ2', 'en') || ';' || pg_temp.approve('VQ2'), '23P01', 'notice_template_versions_no_overlap');
-- item 11: a bill is not sent before it was issued
SELECT pg_temp.refuses_at('R2-11 a bill''s sending is not dated before its issue (issued 30 days ago, sent 40)',
  pg_temp.com('SA0', 'c1', 'bill', 'mail', p_invoice => '0a', p_sha => pg_temp.h('bill/B34-IA'), p_sent => now() - interval '40 days'), '23514', '[B1]');
-- item 6: a copy's outcomes are not the bill's
SELECT pg_temp.admits('R2-6a bill 0a mailed, and a copy to the landlord',
  pg_temp.com('SA1', 'c1', 'bill', 'mail', p_invoice => '0a', p_sha => pg_temp.h('bill/B34-IA'), p_sent => now() - interval '2 days')
  || ';' || pg_temp.com('SA1c', 'c1', 'bill', 'mail', p_invoice => '0a', p_sha => pg_temp.h('bill/B34-IA'), p_sent => now() - interval '2 days', p_contact => 'f1', p_copies => 'SA1'));
SELECT pg_temp.admits('R2-6b the copy delivered, then returned; the original accepted by the vendor',
  pg_temp.out('OA1', 'SA1c', 'delivered', p_at => now() - interval '1 day') || ';' || pg_temp.out('OA2', 'SA1c', 'returned', 'moved', now() - interval '12 hours')
  || ';' || pg_temp.out('OA3', 'SA1', 'vendor_accepted', p_at => now() - interval '36 hours'));
SELECT pg_temp.ok('R2-6c the bill is neither confirmed nor failed by its copy; one attempt',
  (SELECT delivery_confirmed_at IS NULL AND delivery_failed_reason IS NULL AND delivery_attempts = 1 FROM pg_temp.inv('0a')));
-- item 14: outcomes by when they happened
SELECT pg_temp.admits('R2-14a a letter sent two days ago, delivered yesterday',
  pg_temp.com('G13', 'c1', 'general', 'mail', p_sent => now() - interval '2 days') || ';' || pg_temp.out('OG1', 'G13', 'delivered', p_at => now() - interval '1 day'));
SELECT pg_temp.refuses_at('R2-14b a bounce reported late, dated before the delivery, is refused',
  pg_temp.out('OG2', 'G13', 'bounced', p_at => now() - interval '36 hours'), '23514', '[L6]');
SELECT pg_temp.admits('R2-14c a return dated after the delivery is recorded', pg_temp.out('OG3', 'G13', 'returned', 'refused', now() - interval '12 hours'));
-- item 5: the step's day; one step per mailing
-- (a notice logged after its decision was superseded needs separate transactions: races CM10)
SELECT pg_temp.refuses_at('R2-5d a mailing is logged by one step', pg_temp.dun('DE7', '01', 'c1', 'reminder_sent', NULL, 'R8'), '23505', 'dunning_events_one_per_communication');
SELECT pg_temp.refuses_at('R2-5e the step is dated the day its communication went out',
  pg_temp.com('R10', 'c1', 'reminder', 'mail', p_invoice => '01', p_var => 'VR1en', p_sent => now() - interval '1 day') || ';'
  || pg_temp.dun('DE8', '01', 'c1', 'reminder_sent', NULL, 'R10'), '23514', '[N1b]');
-- item 13: a lapse notice is not older than its enrollment, and is cited once
RESET ROLE;
INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, effective_end_date, expiry_type) VALUES
  (pg_temp.id('EN3'), pg_temp.u('a1'), pg_temp.u('c1'), 'elderly_disabled', DATE '2026-01-01', pg_temp.today() - 10, 'calendar');
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('R2-13a c1''s enrollment active, its lapse notice sent five days ago, the lapse',
  format($q$INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason) VALUES (%L, %L, 'active', DATE '2026-01-01', 'bat34 enrolled')$q$, pg_temp.u('a1'), pg_temp.id('EN3'))
  || ';' || pg_temp.com('LN4', 'c1', 'lapse_notice', 'mail', p_var => 'VL1en', p_sent => now() - interval '5 days')
  || ';' || replace(pg_temp.lapse('LN4'), pg_temp.id('EN1')::text, pg_temp.id('EN3')::text));
RESET ROLE;
INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, effective_end_date, expiry_type) VALUES
  (pg_temp.id('EN2'), pg_temp.u('a1'), pg_temp.u('c1'), 'elderly_disabled', DATE '2026-02-01', pg_temp.today() - 8, 'calendar');
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('R2-13b a second enrollment of c1, from February, active',
  format($q$INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason) VALUES (%L, %L, 'active', DATE '2026-02-01', 'bat34 enrolled')$q$, pg_temp.u('a1'), pg_temp.id('EN2')));
SELECT pg_temp.refuses_at('R2-13c a lapse notice sent before the enrollment began does not warn of its lapse',
  pg_temp.com('LN5', 'c1', 'lapse_notice', 'mail', p_var => 'VL1en', p_sent => TIMESTAMPTZ '2026-01-20 15:00Z')
  || ';' || replace(pg_temp.lapse('LN5'), pg_temp.id('EN1')::text, pg_temp.id('EN2')::text), '23514', '[N3]');
SELECT pg_temp.refuses_at('R2-13d one lapse notice is cited by one lapse',
  replace(pg_temp.lapse('LN4'), pg_temp.id('EN1')::text, pg_temp.id('EN2')::text), '23505', 'customer_program_enrollment_events_one_per_notice');
-- item 1 and Q1/Q2: consent read as committed; duplicates; grandfathered loads
SELECT pg_temp.refuses_at('R2-1a no second live grant of the same channel and scope',
  pg_temp.consent('CG3', 'c1', 'grant', 'portal', 'all'), '23514', '[P2]');
SELECT pg_temp.admits('R2-1b c2: an email grant for bills and one for all; email elected',
  pg_temp.consent('CG4', 'c2', 'grant', 'email', 'bills') || ';' || pg_temp.consent('CG5', 'c2', 'grant', 'email', 'all')
  || format(';UPDATE public.customers SET billing_delivery_method = ''email'' WHERE id = %L', pg_temp.u('c2')));
SELECT pg_temp.admits('R2-1c the "all" grant withdrawn', pg_temp.consent('CW5', 'c2', 'withdraw', 'email', 'all', p_withdraws => 'CG5'));
SELECT pg_temp.ok('R2-1d the bills grant still stands, so c2 stays on email (Ryan 2026-12-22)',
  (SELECT billing_delivery_method = 'email' FROM public.customers WHERE id = pg_temp.u('c2')));
SELECT pg_temp.admits('R2-1e the bills grant withdrawn too', pg_temp.consent('CW4', 'c2', 'withdraw', 'email', 'bills', p_withdraws => 'CG4'));
SELECT pg_temp.ok('R2-1f … and c2 is on mail', (SELECT billing_delivery_method = 'mail' FROM public.customers WHERE id = pg_temp.u('c2')));
SELECT pg_temp.refuses_at('R2-1g a grant for notices does not admit email bills',
  pg_temp.consent('CG6', 'c2', 'grant', 'email', 'notices') || format(';UPDATE public.customers SET billing_delivery_method = ''both'' WHERE id = %L', pg_temp.u('c2')), '23514', '[P3]');
SELECT pg_temp.refuses_at('R2-1h a portal grant does not admit email bills',
  format('UPDATE public.customers SET billing_delivery_method = ''email'' WHERE id = %L', pg_temp.u('c1')), '23514', '[P3]');
SELECT pg_temp.admits('R2-1i … but admits portal-only bills', format('UPDATE public.customers SET billing_delivery_method = ''portal_only'' WHERE id = %L', pg_temp.u('c1')));
SELECT pg_temp.refuses_at('R2-1j after go-live a customer is not created on email bills',
  format($q$INSERT INTO public.customers (tenant_id, customer_number, customer_type, billing_delivery_method) VALUES (%L, 'B34-CX', 'residential', 'email')$q$, pg_temp.u('a1')), '23514', '[P3]');
SELECT pg_temp.as_user('b3');
SELECT pg_temp.admits('R2-1k before go-live, a customer paperless in the old system is loaded as it stood (no grant)',
  format('UPDATE public.customers SET billing_delivery_method = ''email'' WHERE id = %L', pg_temp.u('c3')));
SELECT pg_temp.ok('R2-1l and is listed for the consent campaign (grandfathered, Kyle coda R-3)',
  EXISTS (SELECT 1 FROM public.customers_electronic_without_consent(pg_temp.u('a2')) WHERE customer_id = pg_temp.u('c3'))
  AND NOT EXISTS (SELECT 1 FROM public.customer_delivery_consents WHERE customer_id = pg_temp.u('c3')));
SELECT pg_temp.as_user('b1');
-- item 4: after go-live the notice-left setting takes effect when recorded
SELECT pg_temp.refuses_at('R2-4a a backdated setting row is refused after go-live',
  format($q$INSERT INTO public.tenant_configuration_history (tenant_id, config_key, old_value, new_value, effective_from, change_source, change_reason)
            VALUES (%L, 'settings.disconnect_notice_left_required', NULL, 'false', now() - interval '2 days', 'manual', 'bat34')$q$, pg_temp.u('a1')), '23514', '[N2c]');
SELECT pg_temp.as_user('b3');
SELECT pg_temp.admits('R2-4b before go-live the utility''s history may be loaded with its dates',
  format($q$INSERT INTO public.tenant_configuration_history (tenant_id, config_key, old_value, new_value, effective_from, change_source, change_reason)
            VALUES (%L, 'settings.disconnect_notice_left_required', NULL, 'false', TIMESTAMPTZ '2020-01-01 00:00Z', 'backfill', 'bat34')$q$, pg_temp.u('a2')));
SELECT pg_temp.as_user('b1');
-- r3 -- items 1 and 2: the notice is checked as of its mailing; its step is a log line
RESET ROLE;
SELECT pg_temp.backdate_dec('DN2', interval '1 minute');
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('R3-1a a notice under DN2, mailed 30 seconds ago',
  pg_temp.com('N4', 'c2', 'disconnection_notice', 'mail', p_invoice => '03', p_loc => 'd2', p_dec => 'DN2', p_var => 'VD2en', p_sent => now() - interval '30 seconds'));
SELECT pg_temp.admits('R3-1b DN3 supersedes DN2 now', pg_temp.dec('DN3', 'notice', 'c2', '03', 'd2', NULL, pg_temp.today(), 'DN2', 'fp-DN3'));
SELECT pg_temp.admits('R3-1c the notice''s step is logged after its decision was superseded (a log line, not checked live)',
  pg_temp.dun('DE9', '03', 'c2', 'shutoff_notice_sent', 'DN2', 'N4'));
SELECT pg_temp.admits('R3-2a a notice mailed under DN2 before it was superseded, recorded late, cites DN2',
  pg_temp.com('N6', 'c2', 'disconnection_notice', 'mail', p_invoice => '03', p_loc => 'd2', p_dec => 'DN2', p_var => 'VD2en', p_sent => now() - interval '20 seconds'));
SELECT pg_temp.refuses_at('R3-1c0 the step names the decision its notice went out under',
  pg_temp.dun('DE10', '03', 'c2', 'shutoff_notice_sent', 'DN3', 'N6'), '23514', '[N1b]');
SELECT pg_temp.refuses_at('R3-1c1 the step does not cite a copy of its notice',
  pg_temp.com('N6c', 'c2', 'disconnection_notice', 'mail', p_invoice => '03', p_loc => 'd2', p_dec => 'DN2', p_var => 'VD2en', p_sent => now() - interval '20 seconds',
              p_sha => pg_temp.h('N6'), p_contact => 'f2', p_copies => 'N6')
  || ';' || pg_temp.dun('DE11', '03', 'c2', 'shutoff_notice_sent', 'DN2', 'N6c'), '23514', '[N1b]');
SELECT pg_temp.refuses_at('R3-1c2 a reminder step cites a reminder about its own bill',
  pg_temp.dun('DE12', '0a', 'c1', 'reminder_sent', NULL, 'R8'), '23514', '[N1b]');
SELECT pg_temp.refuses_at('R3-2b a notice mailed before DN3 was recorded does not cite DN3',
  pg_temp.com('N5', 'c2', 'disconnection_notice', 'mail', p_invoice => '03', p_loc => 'd2', p_dec => 'DN3', p_var => 'VD2en', p_sent => now() - interval '10 minutes'),
  '23514', 'before its decision');
SELECT pg_temp.refuses_at('R3-2c a notice mailed after DN3 was recorded does not cite DN2',
  pg_temp.com('N8', 'c2', 'disconnection_notice', 'mail', p_invoice => '03', p_loc => 'd2', p_dec => 'DN2', p_var => 'VD2en'), '23514', 'is superseded');
SELECT pg_temp.refuses_at('R3-2d a successor stamped at the instant of a notice under its predecessor is retried',
  pg_temp.com('N7', 'c2', 'disconnection_notice', 'mail', p_invoice => '03', p_loc => 'd2', p_dec => 'DN3', p_var => 'VD2en')
  || ';' || pg_temp.dec('DN4', 'notice', 'c2', '03', 'd2', NULL, pg_temp.today(), 'DN3', 'fp-DN4'), '40001', 'retry');
-- r4 item 2: not only a successor; any decision covering the notice's subject
SELECT pg_temp.refuses_at('R4-2a a location-wide decision stamped at the instant of a notice under a meter''s decision there is retried',
  pg_temp.dec('DM', 'notice', 'c2', '03', 'd2', 'e2', pg_temp.today())
  || ';' || pg_temp.com('N9', 'c2', 'disconnection_notice', 'mail', p_invoice => '03', p_loc => 'd2', p_dec => 'DM', p_var => 'VD2en')
  || ';' || pg_temp.dec('DN5', 'notice', 'c2', '03', 'd2', NULL, pg_temp.today(), 'DN3', 'fp-DN5'), '40001', 'retry');
-- r5 item 6: the retry's other direction: a notice under the whole location, then a meter's decision there
SELECT pg_temp.refuses_at('R5-6a a meter''s decision stamped at the instant of a notice under the location-wide decision is retried',
  pg_temp.com('N10', 'c2', 'disconnection_notice', 'mail', p_invoice => '03', p_loc => 'd2', p_dec => 'DN3', p_var => 'VD2en')
  || ';' || pg_temp.dec('DM2', 'notice', 'c2', '03', 'd2', 'e2', pg_temp.today()), '40001', 'retry');
SELECT pg_temp.refuses_at('R4-7a a reminder step does not cite a disconnection notice',
  pg_temp.dun('DE13', '03', 'c2', 'reminder_sent', NULL, 'N6'), '23514', '[N1b]');
-- item 2: an outcome for a bill voided after it was sent
SELECT pg_temp.admits('R2-2a bill 03 mailed, then voided',
  pg_temp.com('S3', 'c2', 'bill', 'mail', p_invoice => '03', p_sha => pg_temp.h('bill/B34-I3'), p_sent => now() - interval '1 day')
  || format(';SELECT public.void_invoice(%L, %L, ''wrong_rate'', ''bat34 void'', true)', pg_temp.u('03'), pg_temp.u('b2')));
SELECT pg_temp.admits('R2-2b the post office returns it, the customer deceased', pg_temp.out('OS3', 'S3', 'returned', 'deceased'));
SELECT pg_temp.ok('R2-2c the return is on record; the void bill is as it was at the void',
  EXISTS (SELECT 1 FROM public.communication_events WHERE id = pg_temp.id('OS3'))
  AND (SELECT status = 'void' AND delivery_failed_reason IS NULL AND delivery_attempts = 1 FROM pg_temp.inv('03')));

-- item 16: shapes and branches round 1 found untested (bill 0b: pending, never sent)
RESET ROLE;
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('0b'), 'B34-IB', pg_temp.u('c1'), pg_temp.u('d1'), true);
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('R2-16a a template''s kind is fixed',
  format('UPDATE public.notice_templates SET kind = ''reminder'' WHERE id = %L', pg_temp.id('TD')), '23514', '[T1]');
SELECT pg_temp.admits('R2-16b … its title may change',
  format('UPDATE public.notice_templates SET title = ''bat34 retitled'' WHERE id = %L', pg_temp.id('TD')));
SELECT pg_temp.refuses_at('R2-16c a version is not inserted approved',
  format($q$INSERT INTO public.notice_template_versions (id, tenant_id, template_id, version_number, effective_start, status)
            VALUES (%L, %L, %L, 9, %L, 'approved')$q$, pg_temp.id('VZ1'), pg_temp.u('a1'), pg_temp.id('TD'), pg_temp.today() + 900), '23514', '[T2a]');
SELECT pg_temp.refuses_at('R2-16d a draft is not retired directly',
  pg_temp.ver('VZ2', 'TD', 9, pg_temp.today() + 900)
  || format(';UPDATE public.notice_template_versions SET status = ''retired'', effective_end = %L WHERE id = %L', pg_temp.today(), pg_temp.id('VZ2')),
  '23514', 'approved before it is retired');
SELECT pg_temp.refuses_at('R2-16e a retired version''s end date is not moved',
  format('UPDATE public.notice_template_versions SET effective_end = %L WHERE id = %L', pg_temp.today() + 40, pg_temp.id('VR2')), '23514', '[T2b]');
SELECT pg_temp.refuses_at('R2-16f a bill is not set sent through a writable CTE',
  format('WITH x AS (UPDATE public.invoices SET status = ''sent'' WHERE id = %L RETURNING 1) SELECT count(*) FROM x', pg_temp.u('0b')), '23514', '[B2]');
SELECT pg_temp.refuses_at('R2-16g … nor its sent_at, with several bills in one statement',
  format('UPDATE public.invoices SET sent_at = now() WHERE id IN (%L, %L)', pg_temp.u('0b'), pg_temp.u('01')), '23514', '[B2]');
-- the load window's branches of the step (N1b) and the lapse (N3): a2 is not yet live
SELECT pg_temp.as_user('b3');
SELECT pg_temp.admits('R2-16h before go-live a loaded reminder step needs no communication',
  format($q$INSERT INTO public.dunning_events (id, tenant_id, invoice_id, customer_id, event_type, event_date)
            VALUES (%L, %L, %L, %L, 'reminder_sent', TIMESTAMPTZ '2025-06-01 12:00Z')$q$, pg_temp.id('DZ1'), pg_temp.u('a2'), pg_temp.u('05'), pg_temp.u('c3')));
-- r4 item 4: a step citing a loaded notice is checked live (the notice never was)
SELECT pg_temp.refuses_at('R4-4a a step citing a loaded notice is refused under a decision superseded since',
  replace(pg_temp.dec('PB1', 'notice', 'c3', '05', 'd3', NULL, DATE '2025-05-20')
          || ';' || pg_temp.com('NL1', 'c3', 'disconnection_notice', 'mail', p_invoice => '05', p_loc => 'd3', p_dec => 'PB1', p_sent => TIMESTAMPTZ '2025-06-01 12:00Z', p_load => true, p_tenant => 'a2')
          || ';' || pg_temp.dec('PB2', 'notice', 'c3', '05', 'd3', NULL, DATE '2025-05-25', 'PB1', 'fp-PB2')
          || ';' || format($q$INSERT INTO public.dunning_events (id, tenant_id, invoice_id, customer_id, event_type, event_date, collections_decision_id, communication_id)
                              VALUES (%L, %L, %L, %L, 'shutoff_notice_sent', TIMESTAMPTZ '2025-06-01 12:00Z', %L, %L)$q$,
                           pg_temp.id('DZ3'), pg_temp.u('a2'), pg_temp.u('05'), pg_temp.u('c3'), pg_temp.id('PB1'), pg_temp.id('NL1')),
          pg_temp.u('a1')::text, pg_temp.u('a2')::text),
  '23514', 'is superseded');
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('R2-16i after go-live the same step is refused',
  format($q$INSERT INTO public.dunning_events (id, tenant_id, invoice_id, customer_id, event_type, event_date)
            VALUES (%L, %L, %L, %L, 'reminder_sent', now())$q$, pg_temp.id('DZ2'), pg_temp.u('a1'), pg_temp.u('01'), pg_temp.u('c1')), '23514', '[N1b]');
RESET ROLE;
INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, effective_end_date, expiry_type)
VALUES (pg_temp.id('ENZ'), pg_temp.u('a2'), pg_temp.u('c3'), 'elderly_disabled', DATE '2026-01-01', pg_temp.today() - 10, 'calendar');
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b3');
SELECT pg_temp.admits('R2-16j before go-live a lapse loaded with a reference and a day',
  format($q$INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason)
            VALUES (%L, %L, 'active', DATE '2026-01-01', 'bat34 enrolled')$q$, pg_temp.u('a2'), pg_temp.id('ENZ'))
  || format($q$;INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason, notice_ref, notice_sent_on)
            VALUES (%L, %L, 'expired', %L, 'bat34 lapsed', 'old letter 7', %L)$q$, pg_temp.u('a2'), pg_temp.id('ENZ'), pg_temp.today(), pg_temp.today() - 5));
SELECT pg_temp.as_user('b1');
RESET ROLE;
SET LOCAL session_replication_role = replica;
SELECT pg_temp.refuses_at('R2-16k in replica mode, as the owner, sent_at is still not written directly',
  format('UPDATE public.invoices SET sent_at = now() WHERE id = %L', pg_temp.u('0b')), '23514', '[B2]');
SET LOCAL session_replication_role = origin;
SELECT pg_temp.ok('R2-16l bill 0b is still pending and unsent', (SELECT status = 'pending' AND sent_at IS NULL FROM pg_temp.inv('0b')));
SET LOCAL ROLE tally_app;

-- ============================================================== R3 (round 2's findings)
-- item 4: an order naming no meter reads a meter at its own location
SELECT pg_temp.admits('R3-4a an order at d1 naming no meter',
  pg_temp.dec('DO2', 'disconnect_order', 'c1', NULL, 'd1', NULL, pg_temp.today(), 'DO', 'fp-DO2') || ';' || pg_temp.so('SO2', 'c1', 'd1', NULL, 'DO2')
  || ';' || pg_temp.com('H4', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VH0en'));
SELECT pg_temp.refuses_at('R3-4b its final read is not another customer''s meter''s', pg_temp.visit('VI9', 'SO2', 'DX', 'H4', '72'), '23514', '[N2b]');
RESET ROLE;
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip)
VALUES (pg_temp.u('d4'), pg_temp.u('a1'), pg_temp.u('c1'), 'L4', '4 Main', 'Brenham', 'TX', '77833');
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('R3-4c the door hanger left at the customer''s other premises is not the notice left at this one',
  pg_temp.com('H5', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd4', p_var => 'VH0en') || ';' || pg_temp.visit('VI13', 'SO2', 'DX', 'H5', '71'), '23514', '[N2a]');
-- item 5: retirement brings an end earlier; a version retired before its start claims no day
SELECT pg_temp.admits('R3-5a a reminder wording in effect, ending in 60 days',
  pg_temp.tpl('TF', 'reminder_f', 'reminder') || ';' || pg_temp.ver('VF1', 'TF', 1, pg_temp.today() - 30, pg_temp.today() + 60)
  || ';' || pg_temp.var('VF1en', 'VF1', 'en') || ';' || pg_temp.approve('VF1'));
SELECT pg_temp.refuses_at('R3-5b retirement does not move a future end later, past today',
  format('UPDATE public.notice_template_versions SET status = ''retired'', effective_end = %L WHERE id = %L', pg_temp.today() + 61, pg_temp.id('VF1')), '23514', '[T2f]');
SELECT pg_temp.admits('R3-5c retirement brings the end to today',
  format('UPDATE public.notice_template_versions SET status = ''retired'', effective_end = %L WHERE id = %L', pg_temp.today(), pg_temp.id('VF1')));
SELECT pg_temp.admits('R3-5d the next wording takes the days the retired one gave up',
  pg_temp.ver('VF2', 'TF', 2, pg_temp.today() + 1) || ';' || pg_temp.var('VF2en', 'VF2', 'en') || ';' || pg_temp.approve('VF2'));
SELECT pg_temp.admits('R3-5e VR2, retired before its start, leaves its days to the next version',
  pg_temp.ver('VR3', 'TR', 3, pg_temp.today() + 10) || ';' || pg_temp.var('VR3en', 'VR3', 'en') || ';' || pg_temp.approve('VR3'));
SELECT pg_temp.refuses_at('R3-5g a version not yet in effect does not retire claiming its start day',
  format('UPDATE public.notice_template_versions SET status = ''retired'', effective_end = effective_start WHERE id = %L', pg_temp.id('VR3')), '23514', '[T2f]');
SELECT pg_temp.ok('R3-5f VR2''s bracket is empty', (SELECT status = 'retired' AND effective_end = effective_start - 1 FROM public.notice_template_versions WHERE id = pg_temp.id('VR2')));
-- r4 item 1: never later than an end already set; a version in effect keeps its start day
SELECT pg_temp.admits('R4-1a a wording that was in effect from 60 to 30 days ago',
  pg_temp.tpl('TG', 'reminder_g', 'reminder') || ';' || pg_temp.ver('VG1', 'TG', 1, pg_temp.today() - 60, pg_temp.today() - 30)
  || ';' || pg_temp.var('VG1en', 'VG1', 'en') || ';' || pg_temp.approve('VG1')
  || ';' || pg_temp.ver('VG2', 'TG', 2, pg_temp.today() - 10) || ';' || pg_temp.var('VG2en', 'VG2', 'en') || ';' || pg_temp.approve('VG2'));
SELECT pg_temp.refuses_at('R4-1b retiring an ended wording does not move its end to today',
  format('UPDATE public.notice_template_versions SET status = ''retired'', effective_end = %L WHERE id = %L', pg_temp.today(), pg_temp.id('VG1')), '23514', '[T2f]');
SELECT pg_temp.refuses_at('R4-1c … nor to a later past day',
  format('UPDATE public.notice_template_versions SET status = ''retired'', effective_end = %L WHERE id = %L', pg_temp.today() - 20, pg_temp.id('VG1')), '23514', '[T2f]');
SELECT pg_temp.refuses_at('R4-1d a wording in effect does not retire giving up its start day',
  format('UPDATE public.notice_template_versions SET status = ''retired'', effective_end = effective_start - 1 WHERE id = %L', pg_temp.id('VG2')), '23514', '[T2f]');
SELECT pg_temp.admits('R4-1e retiring an ended wording keeps its end',
  format('UPDATE public.notice_template_versions SET status = ''retired'', effective_end = %L WHERE id = %L', pg_temp.today() - 30, pg_temp.id('VG1')));
-- item 3: after go-live the setting's history follows tenants.settings, stamped at the clock
RESET ROLE;
SELECT pg_temp.refuses_at('R3-3a after go-live a hand-written setting row is refused, even dated now',
  format($q$INSERT INTO public.tenant_configuration_history (tenant_id, config_key, old_value, new_value, effective_from, change_source, change_reason)
            VALUES (%L, 'settings.disconnect_notice_left_required', NULL, 'false', now(), 'manual', 'bat34')$q$, pg_temp.u('a1')), '23514', '[N2c]');
SELECT pg_temp.ok('R3-3b before the change, an arrival now reads required', public.disconnect_notice_left_required_as_of(pg_temp.u('a1'), now()));
SELECT pg_temp.admits('R3-3c the utility switches the requirement off',
  format('UPDATE public.tenants SET settings = settings || ''{"disconnect_notice_left_required": false}''::jsonb WHERE id = %L', pg_temp.u('a1')));
SELECT pg_temp.ok('R3-3d the change takes effect at the clock when written, after this transaction began',
  (SELECT bool_and(effective_from > now()) FROM public.tenant_configuration_history
    WHERE tenant_id = pg_temp.u('a1') AND config_key = 'settings.disconnect_notice_left_required'));
SELECT pg_temp.ok('R3-3e the same arrival still reads required; an arrival after the change reads off',
  public.disconnect_notice_left_required_as_of(pg_temp.u('a1'), now())
  AND NOT public.disconnect_notice_left_required_as_of(pg_temp.u('a1'), clock_timestamp()));
-- item 6: delivery history one loaded sending cannot represent is refused by name
SELECT pg_temp.refuses_at('R3-6a the backfill refuses a bill with three attempts before -34',
  'SET CONSTRAINTS ALL IMMEDIATE; ALTER TABLE public.invoices DISABLE TRIGGER a_enforce_invoice_sending_record; '
  || format('UPDATE public.invoices SET sent_at = now() - interval ''40 days'', delivery_attempts = 3 WHERE id = %L; ', pg_temp.u('0b'))
  || 'ALTER TABLE public.invoices ENABLE ALWAYS TRIGGER a_enforce_invoice_sending_record; SELECT public.backfill_bill_sendings()',
  '23514', 'B34-IB');
SELECT pg_temp.refuses_at('R3-6b the backfill is the owner''s alone', 'SET LOCAL ROLE tally_app; SELECT public.backfill_bill_sendings()', '42501', 'permission denied for function backfill_bill_sendings');
-- r4 item 3: a notice-left setting row loaded before go-live records the past (a2 is not yet live)
SELECT pg_temp.refuses_at('R4-3a before go-live a setting row dated later than now is refused',
  format($q$INSERT INTO public.tenant_configuration_history (tenant_id, config_key, old_value, new_value, effective_from, change_source, change_reason)
            VALUES (%L, 'settings.disconnect_notice_left_required', NULL, 'false', clock_timestamp() + interval '30 days', 'manual', 'bat34')$q$, pg_temp.u('a2')), '23514', 'records the past');
SELECT pg_temp.admits('R4-3b … one dated in the past loads',
  format($q$INSERT INTO public.tenant_configuration_history (tenant_id, config_key, old_value, new_value, effective_from, change_source, change_reason)
            VALUES (%L, 'settings.disconnect_notice_left_required', 'false', 'true', TIMESTAMPTZ '2021-01-01 00:00Z', 'manual', 'bat34')$q$, pg_temp.u('a2')));
-- r4 item 5: the backfill's other refusals, a zero-attempt bill, a second call (bill 0b)
SELECT pg_temp.refuses_at('R4-5a the backfill refuses a bill with a failure before -34',
  'SET CONSTRAINTS ALL IMMEDIATE; ALTER TABLE public.invoices DISABLE TRIGGER a_enforce_invoice_sending_record; '
  || format('UPDATE public.invoices SET sent_at = now() - interval ''40 days'', delivery_attempts = 1, delivery_failed_reason = ''returned'' WHERE id = %L; ', pg_temp.u('0b'))
  || 'ALTER TABLE public.invoices ENABLE ALWAYS TRIGGER a_enforce_invoice_sending_record; SELECT public.backfill_bill_sendings()',
  '23514', 'B34-IB');
SELECT pg_temp.refuses_at('R4-5b … or a confirmation',
  'SET CONSTRAINTS ALL IMMEDIATE; ALTER TABLE public.invoices DISABLE TRIGGER a_enforce_invoice_sending_record; '
  || format('UPDATE public.invoices SET sent_at = now() - interval ''40 days'', delivery_attempts = 1, delivery_confirmed_at = now() - interval ''39 days'' WHERE id = %L; ', pg_temp.u('0b'))
  || 'ALTER TABLE public.invoices ENABLE ALWAYS TRIGGER a_enforce_invoice_sending_record; SELECT public.backfill_bill_sendings()',
  '23514', 'B34-IB');
SET CONSTRAINTS ALL IMMEDIATE;
ALTER TABLE public.invoices DISABLE TRIGGER a_enforce_invoice_sending_record;
UPDATE public.invoices SET status = 'sent', sent_at = now() - interval '40 days', delivery_attempts = 0 WHERE id = pg_temp.u('0b');
ALTER TABLE public.invoices ENABLE ALWAYS TRIGGER a_enforce_invoice_sending_record;
SELECT pg_temp.ok('R4-5c the backfill records one sending, for the one sent bill with none on record', public.backfill_bill_sendings() = 1);
SELECT pg_temp.ok('R4-5d the bill sent before -34 with zero attempts now has one, as its record',
  (SELECT delivery_attempts = 1 AND sent_at = now() - interval '40 days' FROM pg_temp.inv('0b'))
  AND (SELECT count(*) = 1 FROM public.communications WHERE invoice_id = pg_temp.u('0b') AND kind = 'bill' AND is_load));
SELECT pg_temp.ok('R4-5e a second call records nothing', public.backfill_bill_sendings() = 0);
-- the one-visit and active-read rules (r2, untested until r3)
RESET ROLE;
INSERT INTO public.meter_readings (id, tenant_id, meter_id, reading_date, reading_value, reading_purpose, status)
VALUES (pg_temp.u('76'), pg_temp.u('a1'), pg_temp.u('e1'), pg_temp.today(), 52, 'turn_off', 'under_review');
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('R3-8a a turn-off read under review is not the final read', pg_temp.visit('VI11', 'SO2', 'DX', 'H4', '76'), '23514', '[N2b]');
SET CONSTRAINTS public.z_enforce_disconnect_rules_cited DEFERRED;    -- v5.4.2-37: the decision's rules follow it
SELECT pg_temp.refuses_at('R3-8b one door hanger is the notice left at one visit',
  pg_temp.dec('DX2', 'disconnect_execute', 'c1', NULL, 'd1', NULL, pg_temp.today(), 'DX', 'fp-DX2') || ';' || pg_temp.visit('VI12', 'SO2', 'DX2', 'H3', '71'),
  '23505', 'service_order_field_visits_one_per_notice_left');

-- ============================================================== H tenancy, invariants
SELECT pg_temp.ok('H1 a1 sees none of a2''s communications', NOT EXISTS (SELECT 1 FROM public.communications WHERE tenant_id = pg_temp.u('a2')));
SELECT pg_temp.refuses_state('H2 a1 writes none of a2''s', pg_temp.com('X1', 'c3', 'general', 'mail', p_tenant => 'a2'), '42501');
RESET ROLE;
SELECT pg_temp.refuses_at('H3 the invariant refuses an added trigger',
  'CREATE TRIGGER zz_bat34 BEFORE INSERT ON public.communications FOR EACH ROW EXECUTE FUNCTION public.update_updated_at();'
  || 'SELECT public.assert_communication_guard_invariants()', '0LP01', 'v5.4.2-34');
SELECT pg_temp.admits('V5 the invariant holds as built', 'SELECT public.assert_communication_guard_invariants()');
SELECT pg_temp.admits('H4 -26''s invariant still holds (manifest refilled)', 'SELECT public.assert_collections_guard_invariants()');
SELECT pg_temp.admits('H5 -33''s invariant still holds', 'SELECT public.assert_enrollment_guard_invariants()');

DO $$ BEGIN RAISE NOTICE 'battery-34: all checks passed'; END $$;
ROLLBACK;

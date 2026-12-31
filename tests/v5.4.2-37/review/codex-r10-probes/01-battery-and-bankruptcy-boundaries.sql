-- Codex r10 probe 01: NOT EXECUTED by reviewer.
-- Run as owner tally on its OWN fresh scratch clone with frozen r10 applied.
-- Full frozen r10 battery plus diagnostic notices and independent R2p controls.
-- Fixture setup uses owner rights; battery guards run under tally_app as supplied.
-- No role DDL. Enrollment triggers are disabled ONLY in rolled-back synthetic
-- history fixtures. These test the citing guard, not legal enrollment creation.
-- No COPY, external includes, or psql variable substitution.
-- Success requires all PASS results, the completion marker AND final ROLLBACK.
\set ON_ERROR_STOP on
-- ============================================================================
-- BATTERY v5.4.2-37 — when service may be cut off: the rules, the notices a
-- cut-off rests on, weather, medical holds, pledges (2026-12-29)
-- Run: psql -U tally -d <db-with-37> -v ON_ERROR_STOP=1 -f battery-37.sql
--      (and again with PGOPTIONS='-c plan_cache_mode=force_generic_plan')
-- One transaction, rolled back. Fixtures as the owner; every guard the
-- application meets is exercised as tally_app under app.user_id.
-- Each check names its requirement in
-- application/collections-rules-build-2026-12-23/v5.4.2-37-design.md.
--
--   V  objects, kinds, vocabularies, grants   N  the notice: its day, its content (R3, R4)
--   K  the Texas rows                         D  a decision cites its rules and notices (R1, R2, R8)
--   F1 a tariff against the law               W  weather (R5)
--   F2 law in other states' shapes            M  medical holds (R6)   L pledges (R7)
--                                             H  history, tenancy, invariants
--
-- Written before the patch: it fails first, at V1, the first object -37 creates.
--
-- Contract the patch must meet (names fixed here):
--   tables  disconnect_grounds (ground_code, description, source_note)
--           disconnect_rules, disconnect_tariffs       (the -17 template; key customer_class, ground)
--           notice_contents (content_code, description)
--           disconnect_notice_facts (communication_id PK, tenant_id, cutoff_date, created_at)
--           collections_decision_notices (id, tenant_id, decision_id, service_type, step_id, communication_id, created_at)
--           weather_station_readings (id, station_code, reading_date, high_f, low_f, source_ref, supersedes_id, recorded_at)
--           weather_forecasts (id, station_code, issued_at, hours, high_f, low_f, source_ref, supersedes_id, recorded_at)
--           heat_advisories (id, county_place_id, starts_on, ends_on, source_ref, supersedes_id, recorded_at)
--           collections_decision_weather (id, tenant_id, decision_id, reading_id | forecast_id | heat_advisory_id, created_at)
--           medical_hold_terms (enrollment_id PK, tenant_id, request_received_on, statement_received_on, hold_days,
--             state_code, service_type, system_kind, customer_class, disconnect_rule_id, disconnect_tariff_id, created_at)
--           notice_language_exemptions (id, tenant_id, language, effective_from, effective_to, regulator_reference, created_at)
--   columns collections_decision_rules.ground, disconnect_rule_id, disconnect_tariff_id
--           notice_template_versions.contents text[] NOT NULL DEFAULT '{}'
--           agency_pledges.received_on
--   trigger z_enforce_disconnect_rules_cited, a constraint trigger on collections_decisions, deferred to commit
--   function assert_disconnect_guard_invariants()
--   Every refusal the patch raises itself names its requirement in brackets,
--   e.g. "[R2d]"; the comparison's own begin with the part's name, "notices:".
--
-- Settled in writing these tests (the design's wording follows them):
--   * no Texas row is wholly delegated: a bankruptcy (11 U.S.C. 366) stops a
--     cut-off of any customer, so "governs" is always "law" [K1];
--   * a sending has one language, so each language a step requires is covered by
--     its own cited sending; one sheet in two languages is recorded as two [R2e];
--   * an exemption does not loosen a tariff, which stays at the law's languages;
--     it excuses the missing sending on the days it covers, by the day sent [R8];
--   * an exemption's effective_to is the first day it no longer covers, as a rule row's [D5h];
--     it is given once, and never before a sending a decision rested on it for [R8a];
--   * a hold's terms are written once; a mistake is a new hold [M1h];
--   * how long a notice stays good is calendar days, so the database checks it [R2i];
--   * an order may be written before the day its notice names, once the wait has
--     run; only the cut-off itself waits for that day [R3d];
--   * a small shop has the notice, closed-day and debt rules of 7.45, and none of
--     the medical, freeze and pledge rules, which protect residential customers [K1];
--   * a weather rule needs the reading of the day before and a forecast issued
--     that day or the day before, covering its hours; what they mean is the core's [R5a, R5c].
-- Not checked here, left to the core: counting working days; judging weather;
-- whether a pledge is enough; that the class is the customer's.
-- What one transaction cannot show is in races/disconnect-37.sh.
-- ============================================================================
BEGIN;
SET LOCAL TIME ZONE 'UTC';
-- BEGIN CODEX R10 SEED NOTE PINS
DO $probe$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.disconnect_rules
    WHERE state_code = 'TX' AND service_type = 'gas'
      AND owner_types = ARRAY['cooperative','investor_owned']::text[]
      AND customer_class = 'residential' AND ground = 'nonpayment'
      AND effective_from = DATE '2023-12-05'
      AND source_note = $note$16 TAC 7.45(4): the Termination Notice and its 5 working days (C), days with no staff (F), debts that cannot ground a cut-off (E), illness (H); 16 TAC 7.460: freezes and agency pledges. In force from 7.460's latest amendment (effective December 5, 2023), the only text read; earlier days have no row. A pledge protects the amount pledged to the later of the billing period's end and the agency's pay-by date; what it does not cover, to the end of the billing period. A short pledge protects nothing, not even to the end of the billing period, until the customer pays the rest or the utility accepts it (Kyle, 2026-12-02). The five working days, and the time to ask for a medical hold, are counted from the first working day after the bill becomes delinquent, which is the day after it is due. Due Monday, January 25, 2027, a bill is delinquent January 26; the five are January 27, 28, 29, February 1 and 2; the first day for a cut-off is February 3, the day after the fifth, and the last day to ask for a medical hold is February 2. The notice's five may run beside them, allow the cut-off on the fifth working day after mailing, and the cut-off clears both. A payment plan or a medical hold stops the notice too. A broken plan does not shorten the hold's 20 days. The freeze forecast is the high: predicted to remain at or below 32 F over the 24 hours after the cut-off (all Kyle, 2026-12-30). A bankruptcy: 11 U.S.C. 366. The senior delay: Tex. Util. Code 182.002. Inside a city 7.45 yields to standards the city has set (its opening paragraph); the row binds everywhere, the protective reading.$note$) THEN
    RAISE EXCEPTION 'FAIL r10 residential permanent source note';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.disconnect_rules
    WHERE state_code = 'TX' AND service_type = 'gas'
      AND owner_types = ARRAY['cooperative','investor_owned']::text[]
      AND customer_class = 'small_commercial' AND ground = 'nonpayment'
      AND effective_from = DATE '2004-07-12'
      AND source_note = $note$16 TAC 7.45(4): the Termination Notice and its 5 working days (C), days with no staff (F), debts that cannot ground a cut-off (E). The five working days are counted from the first working day after the bill becomes delinquent (Kyle's reading of (C), 2026-12-30). Due Monday, January 25, 2027, a bill is delinquent January 26; the five are January 27, 28, 29, February 1 and 2; the first day for a cut-off is February 3, the day after the fifth. The notice's five may run beside them and allow the cut-off on the fifth working day after mailing. The payment plan (C) speaks of is (2)(D)'s, for residential accounts; a plan's effect here is the utility's own rule. The illness rule (H) and 16 TAC 7.460 name residential customers only. A bankruptcy: 11 U.S.C. 366.$note$) THEN
    RAISE EXCEPTION 'FAIL r10 small_commercial permanent source note';
  END IF;
  RAISE NOTICE 'PASS r10 permanent source notes SQLSTATE=00000';
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'CAUGHT SQLSTATE=% MESSAGE=%', SQLSTATE, SQLERRM;
  RAISE;
END $probe$;
-- END CODEX R10 SEED NOTE PINS

CREATE FUNCTION pg_temp.refuses_at(p_label text, p_sql text, p_state text, p_guard text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_con text;
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'CAUGHT SQLSTATE=% MESSAGE=%', SQLSTATE, SQLERRM;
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
    RAISE NOTICE 'CAUGHT SQLSTATE=% MESSAGE=%', SQLSTATE, SQLERRM;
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
    RAISE NOTICE 'CAUGHT SQLSTATE=% MESSAGE=%', SQLSTATE, SQLERRM;
  RAISE EXCEPTION 'FAIL %: refused with % (%)', p_label, SQLSTATE, SQLERRM;
END $$;
-- u('c1') is the fixture uuid ending 37c1; id('name') a named record's uuid.
CREATE FUNCTION pg_temp.u(p_code text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('00000000-0000-4000-8000-00000000' || '37' || p_code)::uuid $$;
CREATE FUNCTION pg_temp.id(p_name text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT CASE WHEN p_name IS NULL THEN NULL ELSE md5('b37/' || p_name)::uuid END $$;
CREATE FUNCTION pg_temp.today() RETURNS date LANGUAGE sql STABLE AS $$ SELECT (now() AT TIME ZONE 'UTC')::date $$;
CREATE FUNCTION pg_temp.as_user(p_code text) RETURNS void LANGUAGE sql AS $$ SELECT set_config('app.user_id', pg_temp.u(p_code)::text, true) $$;
-- undone(): admitted, then rolled back, so one side of a boundary leaves no row.
CREATE FUNCTION pg_temp.undone(p_label text, p_sql text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
    RAISE EXCEPTION 'undo' USING ERRCODE = 'P0098';
  EXCEPTION WHEN SQLSTATE 'P0098' THEN
    RAISE NOTICE 'CAUGHT SQLSTATE=% MESSAGE=%', SQLSTATE, SQLERRM;
    RAISE NOTICE 'PASS %', p_label;
    RETURN;
  WHEN OTHERS THEN
    RAISE NOTICE 'CAUGHT SQLSTATE=% MESSAGE=%', SQLSTATE, SQLERRM;
    RAISE EXCEPTION 'FAIL %: refused with % (%)', p_label, SQLSTATE, SQLERRM;
  END;
END $$;
-- chk(): the statement, with what is checked at commit checked at its end.
CREATE FUNCTION pg_temp.chk(p_sql text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT 'SET CONSTRAINTS ALL DEFERRED; ' || p_sql || '; SET CONSTRAINTS ALL IMMEDIATE'
$$;
-- h(): a 64-hex fingerprint for a name.
CREATE FUNCTION pg_temp.h(p_name text) RETURNS text LANGUAGE sql IMMUTABLE AS $$ SELECT md5(p_name) || md5('x' || p_name) $$;

-- tpl(), ver(), var(): wording, as SQL.
CREATE FUNCTION pg_temp.tpl(p_name text, p_key text, p_kind text, p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.notice_templates (id, tenant_id, template_key, kind, title, answers_rule_ref)
                   VALUES (%L, %L, %L, %L, 'bat37 template', 'Tariff §9')$q$,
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
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.id(p_ver), p_lang, p_format, 's3://bat37/' || p_name, pg_temp.h(p_name))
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
                's3://bat37/c/' || p_name, coalesce(p_sha, pg_temp.h(p_name)), coalesce(p_sent, now()), p_load)
$$;
CREATE FUNCTION pg_temp.out(p_name text, p_com text, p_outcome text, p_reason text DEFAULT NULL, p_at timestamptz DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.communication_events (id, tenant_id, communication_id, outcome, reason, occurred_at, source)
                   VALUES (%L, %L, %L, %L, %L, %L, 'bat37 vendor')$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.id(p_com), p_outcome, p_reason, coalesce(p_at, now()))
$$;
CREATE FUNCTION pg_temp.so(p_name text, p_customer text, p_loc text, p_meter text, p_dec text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, status, description, customer_id, location_id, meter_id, collections_decision_id)
                   VALUES (%L, %L, %L, 'disconnect', 'open', 'bat37 order', %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), 'B37-' || p_name, pg_temp.u(p_customer), pg_temp.u(p_loc), pg_temp.u(p_meter), pg_temp.id(p_dec))
$$;
CREATE FUNCTION pg_temp.visit(p_name text, p_order text, p_dec text, p_notice text, p_read text,
                              p_ne text DEFAULT NULL, p_serial text DEFAULT 'SN-E1', p_locnum text DEFAULT 'L1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.service_order_field_visits (id, tenant_id, service_order_id, arrived_at, captured_meter_serial, captured_location_number,
                     outcome, collections_decision_id, no_evidence_approval_id, evidence_refs, notice_left_communication_id, final_reading_id)
                   VALUES (%L, %L, %L, now(), %L, %L, 'executed', %L, %L, '{photo-1}'::text[], %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.id(p_order), p_serial, p_locnum, pg_temp.id(p_dec), pg_temp.id(p_ne),
                pg_temp.id(p_notice), CASE WHEN p_read IS NULL THEN NULL ELSE pg_temp.u(p_read) END)
$$;
-- snap(), bill(): an issued bill with its image (as battery-34).
CREATE FUNCTION pg_temp.snap(p_inv uuid, p_valid date, p_rec timestamptz) RETURNS void LANGUAGE plpgsql AS $$
DECLARE i public.invoices%ROWTYPE;
BEGIN
  SELECT * INTO i FROM public.invoices WHERE id = p_inv;
  INSERT INTO public.invoice_calculation_snapshots
    (tenant_id, invoice_id, billing_run_id, valid_at, recorded_at, snapshot_schema_version, formula_version,
     rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items)
  VALUES (i.tenant_id, i.id, i.billing_run_id, p_valid, p_rec, 'v1', 'bat37',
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
          's3://bat37/bill/' || p_num, pg_temp.h('bill/' || p_num));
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
-- law(): the Texas gas law row for an owner type, class and ground.
CREATE FUNCTION pg_temp.law(p_owner text, p_class text DEFAULT 'residential', p_ground text DEFAULT 'nonpayment') RETURNS uuid LANGUAGE plpgsql STABLE AS $$
BEGIN
  RETURN (SELECT id FROM public.disconnect_rules WHERE state_code = 'TX' AND service_type = 'gas' AND customer_class = p_class AND ground = p_ground
             AND p_owner = ANY (owner_types) AND daterange(effective_from, effective_to, '[)') @> pg_temp.today());
END $$;
-- lawrow(): a law row, as SQL (the owner writes law).
CREATE FUNCTION pg_temp.lawrow(p_name text, p_owner text, p_class text, p_ground text, p_doc jsonb, p_service text DEFAULT 'gas', p_from date DEFAULT DATE '2026-01-01') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.disconnect_rules (id, state_code, service_type, owner_types, system_kinds, commission_jurisdiction, customer_class, ground,
                     effective_from, source_note, terms_kind, terms_version, terms_source)
                   VALUES (%L, 'TX', %L, %L, '{distribution}', NULL, %L, %L, %L, 'battery rule', 'disconnect', 1, %L)$q$,
                pg_temp.id(p_name), p_service, ARRAY[p_owner], p_class, p_ground, p_from, p_doc::text)
$$;
-- tar(): a tariff row, as SQL.
CREATE FUNCTION pg_temp.tar(p_name text, p_tenant text, p_class text, p_doc jsonb, p_ground text DEFAULT 'nonpayment', p_from date DEFAULT DATE '2026-01-01',
                            p_service text DEFAULT 'gas') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.disconnect_tariffs (id, tenant_id, state_code, service_type, system_kind, customer_class, ground, effective_from, tariff_reference,
                     terms_kind, terms_version, terms_source)
                   VALUES (%L, %L, 'TX', %L, 'distribution', %L, %L, %L, 'battery tariff', 'disconnect_tariff', 1, %L)$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), p_service, p_class, p_ground, p_from, p_doc::text)
$$;
-- step(): one notice step. city(), iou(): tariff documents, their parts replaced
-- as asked: a city's own (10 days' notice), and one that is exactly 7.45's.
CREATE FUNCTION pg_temp.step(p_over jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT '{"id": "n1", "notice": "disconnection_notice", "channels": ["mail", "hand_delivery"], "languages": ["en"], "contents": ["dispute_route", "cutoff_date"],
           "wait": {"count": 10, "unit": "calendar_days"}, "wait_until": "cutoff", "good_for": {"kind": "no_limit"}}'::jsonb || p_over
$$;
CREATE FUNCTION pg_temp.steps(VARIADIC p_steps jsonb[]) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object('notices', jsonb_build_object('kind', 'steps', 'steps', to_jsonb(p_steps)))
$$;
CREATE FUNCTION pg_temp.city(p_over jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT '{"citation": "Battery tariff, cut-offs", "earliest": {"kind": "after_due", "count": 1, "unit": "calendar_days"}, "closed_days": {"kind": "none"},
           "weather": {"kind": "none"}, "pledge": {"kind": "none"}, "debts": {"codes": ["previous_occupant"]},
           "medical": {"kind": "rule", "file_within": {"count": 5, "unit": "calendar_days", "from": "due_date"}, "hold": {"days": 20, "from": "receipt", "shorter_by_agreement": true},
                       "renewals": 0, "plan_required": true, "on_plan_breach": "hold_stands"},
           "stops": {"notice": ["bankruptcy_stay"],
             "disconnect_order": ["agency_pledge", "arrears_below_floor", "bankruptcy_stay", "elderly_due_date_delay", "medical_hold", "non_disconnectable_debt", "notice_sequence_incomplete"],
             "disconnect_execute": ["agency_pledge", "arrears_below_floor", "bankruptcy_stay", "closed_day", "elderly_due_date_delay", "medical_hold", "non_disconnectable_debt", "notice_sequence_incomplete", "weather_moratorium"]},
           "floor": {"kind": "none"}, "charge": {"kind": "flat", "amount": 20}}'::jsonb || pg_temp.steps(pg_temp.step()) || p_over
$$;
CREATE FUNCTION pg_temp.istep(p_over jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT pg_temp.step('{"languages": ["en", "es"], "contents": ["termination_words", "cutoff_date", "where_to_pay", "emergency_relief", "dispute_route"],
                        "wait": {"count": 5, "unit": "working_days"}}'::jsonb || p_over)
$$;
CREATE FUNCTION pg_temp.iou(p_over jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT pg_temp.city('{"earliest": {"kind": "after_delinquent", "count": 5, "unit": "working_days"},
           "closed_days": {"kind": "rule", "staffed_that_day": true, "staffed_next_day": true, "barred_weekdays": []},
           "weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "low", "forecast_f": 32, "forecast_hours": 24},
                       "heat": {"kind": "none"}, "season": {"kind": "all_year"}},
           "medical": {"kind": "rule", "file_within": {"count": 5, "unit": "working_days", "from": "delinquent_day"}, "hold": {"days": 20, "from": "receipt", "shorter_by_agreement": true},
                       "renewals": 0, "plan_required": true, "on_plan_breach": "hold_stands"},
           "pledge": {"kind": "rule", "protects": "later_of_billing_period_and_pay_by_date", "short_pledge": "when_made_up_or_accepted"},
           "debts": {"codes": ["previous_occupant", "merchandise", "other_service", "guarantor_unwritten", "rate_error_over_six_months", "faulty_meter", "estimated_bill"]},
           "stops": {"notice": ["bankruptcy_stay", "medical_hold", "payment_arrangement"],
             "disconnect_order": ["agency_pledge", "arrears_below_floor", "bankruptcy_stay", "dispute", "elderly_due_date_delay", "medical_hold", "non_disconnectable_debt", "notice_sequence_incomplete", "payment_arrangement"],
             "disconnect_execute": ["agency_pledge", "arrears_below_floor", "bankruptcy_stay", "closed_day", "dispute", "elderly_due_date_delay", "medical_hold", "non_disconnectable_debt", "notice_sequence_incomplete", "payment_arrangement", "weather_moratorium"]}}'::jsonb
         || pg_temp.steps(pg_temp.istep()) || p_over)
$$;
-- nostop(): the document with one condition taken off one act's list (or off both the order's and the cut-off's).
CREATE FUNCTION pg_temp.nostop(p_doc jsonb, p_cond text, p_act text DEFAULT NULL) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_set(jsonb_set(p_doc, '{stops,disconnect_order}', (p_doc #> '{stops,disconnect_order}') - CASE WHEN coalesce(p_act, 'disconnect_order') = 'disconnect_order' THEN p_cond ELSE '' END),
                   '{stops,disconnect_execute}', (p_doc #> '{stops,disconnect_execute}') - CASE WHEN coalesce(p_act, 'disconnect_execute') = 'disconnect_execute' THEN p_cond ELSE '' END)
$$;
-- lawdoc(): a law document of the battery's own: every part a stated "none" but
-- for the parts replaced.
CREATE FUNCTION pg_temp.lawdoc(p_over jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT (SELECT jsonb_object_agg(k, '{"kind": "delegated", "note": "battery"}'::jsonb)
            FROM unnest(ARRAY['notices', 'earliest', 'closed_days', 'weather', 'medical', 'pledge', 'debts', 'stops', 'floor', 'charge']) k)
         || '{"governs": "law", "citation": "Battery law"}'::jsonb || p_over
$$;
-- dec(): a decision, as SQL. A notice's names its bill; an order's and an execution's, the premises.
CREATE FUNCTION pg_temp.dec(p_name text, p_act text, p_customer text, p_loc text, p_eval date, p_invoice text DEFAULT NULL, p_tenant text DEFAULT 'a1',
                            p_outcome text DEFAULT 'eligible', p_meter text DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, location_id, meter_id, evaluation_date, outcome,
                     active_conditions, unevaluable_conditions, governing_condition, valid_until, inputs, inputs_fingerprint, calculated_by)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L, %L, '{}', %L, NULL, %L, '{"bat37": true}', %L, 'core bat37')$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.u(p_customer), p_act, CASE WHEN p_invoice IS NOT NULL THEN pg_temp.u(p_invoice) END, pg_temp.u(p_loc),
                CASE WHEN p_meter IS NOT NULL THEN pg_temp.u(p_meter) END, p_eval, p_outcome,
                CASE WHEN p_outcome = 'unevaluable' THEN ARRAY['no_rule_in_force'] ELSE '{}'::text[] END,
                CASE WHEN p_outcome <> 'eligible' THEN NULL WHEN p_act = 'disconnect_execute' THEN p_eval ELSE p_eval + 30 END, 'fp-' || p_name)
$$;
-- cite(): the law row and the tariff row a decision read (either may be NULL).
CREATE FUNCTION pg_temp.cite(p_dec text, p_rule uuid, p_tariff uuid, p_class text DEFAULT 'residential', p_tenant text DEFAULT 'a1', p_ground text DEFAULT 'nonpayment',
                             p_service text DEFAULT 'gas') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT concat_ws('; ', CASE WHEN p_rule IS NOT NULL THEN c.a || format('%L, NULL)', p_rule) END, CASE WHEN p_tariff IS NOT NULL THEN c.a || format('NULL, %L)', p_tariff) END)
    FROM (SELECT format($q$INSERT INTO public.collections_decision_rules (tenant_id, decision_id, state_code, service_type, system_kind, customer_class, ground, disconnect_rule_id, disconnect_tariff_id)
                   VALUES (%L, %L, 'TX', %L, 'distribution', %L, %L, $q$, pg_temp.u(p_tenant), pg_temp.id(p_dec), p_service, p_class, p_ground) AS a) c
$$;
-- cn(): one sending a decision rests on, for one step.
CREATE FUNCTION pg_temp.cn(p_dec text, p_step text, p_com text, p_tenant text DEFAULT 'a1', p_service text DEFAULT 'gas') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('INSERT INTO public.collections_decision_notices (tenant_id, decision_id, service_type, step_id, communication_id) VALUES (%L, %L, %L, %L, %L)',
                pg_temp.u(p_tenant), pg_temp.id(p_dec), p_service, p_step, pg_temp.id(p_com))
$$;
-- cw(): one weather record a decision read.
CREATE FUNCTION pg_temp.cw(p_dec text, p_column text, p_name text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('INSERT INTO public.collections_decision_weather (tenant_id, decision_id, %I) VALUES (%L, %L, %L)', p_column, pg_temp.u('a1'), pg_temp.id(p_dec), pg_temp.id(p_name))
$$;
-- cut(): c1's order or execution at d1 today, under the city's rules, resting on
-- one sending; checked as at commit.
CREATE FUNCTION pg_temp.cut(p_com text, p_act text DEFAULT 'disconnect_execute', p_tariff text DEFAULT 'TA', p_eval date DEFAULT pg_temp.today()) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT pg_temp.chk(concat_ws('; ', pg_temp.dec('x', p_act, 'c1', 'd1', p_eval), pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id(p_tariff)),
                               CASE WHEN p_com IS NOT NULL THEN pg_temp.cn('x', 'n1', p_com) END))
$$;
-- shop(): the same for the shop c2 at d2, whose tariff has a freeze rule; p_more cites weather.
CREATE FUNCTION pg_temp.shop(p_more text, p_com text DEFAULT 'S1', p_eval date DEFAULT pg_temp.today()) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c2', 'd2', p_eval),
                               pg_temp.cite('x', pg_temp.law('municipal', 'small_commercial'), pg_temp.id('TW'), 'small_commercial'), pg_temp.cn('x', 'n1', p_com), p_more))
$$;
-- fact(): the day a notice names. contents(): what a draft version says.
CREATE FUNCTION pg_temp.fact(p_com text, p_day date, p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('INSERT INTO public.disconnect_notice_facts (communication_id, tenant_id, cutoff_date) VALUES (%L, %L, %L)', pg_temp.id(p_com), pg_temp.u(p_tenant), p_day)
$$;
CREATE FUNCTION pg_temp.contents(p_ver text, p_codes text[]) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('UPDATE public.notice_template_versions SET contents = %L WHERE id = %L', p_codes, pg_temp.id(p_ver))
$$;
-- sent(): c1's notice for bill 01 at d1, sent p_days ago, naming p_names.
CREATE FUNCTION pg_temp.sent(p_name text, p_days int, p_names date, p_var text DEFAULT 'VAen', p_channel text DEFAULT 'mail', p_lang text DEFAULT 'en') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT pg_temp.com(p_name, 'c1', 'disconnection_notice', p_channel, '01', 'd1', 'DN', p_var, p_lang, p_sent => now() - make_interval(days => p_days))
         || '; ' || pg_temp.fact(p_name, p_names)
$$;
-- reading(), forecast(): the platform's weather, as SQL.
CREATE FUNCTION pg_temp.reading(p_name text, p_day date, p_high numeric, p_sup text DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.weather_station_readings (id, station_code, reading_date, high_f, low_f, source_ref, supersedes_id) VALUES (%L, 'KCLL', %L, %L, 20, 'nws bat37', %L)$q$,
                pg_temp.id(p_name), p_day, p_high, pg_temp.id(p_sup))
$$;
CREATE FUNCTION pg_temp.forecast(p_name text, p_at timestamptz, p_hours int, p_sup text DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.weather_forecasts (id, station_code, issued_at, hours, high_f, low_f, source_ref, supersedes_id) VALUES (%L, 'KCLL', %L, %L, 61, 44, 'nws bat37', %L)$q$,
                pg_temp.id(p_name), p_at, p_hours, pg_temp.id(p_sup))
$$;
-- hold(), holdterms(), act(): a medical hold of c1.
CREATE FUNCTION pg_temp.hold(p_name text, p_type text DEFAULT 'medical_certificate') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, effective_end_date, expiry_type, attestation_artifact_url, attestation_received_at)
                   VALUES (%L, %L, %L, %L, %L, %L, 'calendar', 's3://certs/bat37.pdf', now())$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.u('c1'), p_type, pg_temp.today() - 3, pg_temp.today() + 17)
$$;
CREATE FUNCTION pg_temp.holdterms(p_enr text, p_days int DEFAULT 20, p_statement date DEFAULT pg_temp.today() - 3, p_tariff text DEFAULT 'TA') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.medical_hold_terms (enrollment_id, tenant_id, request_received_on, statement_received_on, hold_days, state_code, service_type, system_kind, customer_class,
                     disconnect_rule_id, disconnect_tariff_id) VALUES (%L, %L, %L, %L, %L, 'TX', 'gas', 'distribution', 'residential', %L, %L)$q$,
                pg_temp.id(p_enr), pg_temp.u('a1'), pg_temp.today() - 4, p_statement, p_days, pg_temp.law('municipal'), pg_temp.id(p_tariff))
$$;
-- short(): those terms, with the day the customer agreed to fewer. requested(): with another day for the request.
CREATE FUNCTION pg_temp.short(p_terms text, p_day date) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_replace(replace(p_terms, 'disconnect_tariff_id) VALUES', 'disconnect_tariff_id, shorter_agreed_on) VALUES'), '\)$', format(', %L)', p_day))
$$;
CREATE FUNCTION pg_temp.requested(p_terms text, p_day date) RETURNS text LANGUAGE sql STABLE AS $$ SELECT replace(p_terms, quote_literal(pg_temp.today() - 4), quote_literal(p_day)) $$;
CREATE FUNCTION pg_temp.act(p_enr text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason)
                   SELECT tenant_id, id, 'active', effective_start_date, 'bat37 certified' FROM public.customer_program_enrollments WHERE id = %L$q$, pg_temp.id(p_enr))
$$;
CREATE FUNCTION pg_temp.pledge(p_name text, p_pledged date, p_received date) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.agency_pledges (id, tenant_id, customer_id, agency_id, amount, pledged_on, received_on, form, agency_reference, recorded_by)
                   VALUES (%L, %L, %L, %L, 100.00, %L, %L, 'written', %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('AG'), p_pledged, p_received, 'PL-' || p_name, pg_temp.u('b1'))
$$;
CREATE FUNCTION pg_temp.exempt(p_name text, p_from date, p_to date, p_tenant text DEFAULT 'a2') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.notice_language_exemptions (id, tenant_id, language, effective_from, effective_to, regulator_reference) VALUES (%L, %L, 'es', %L, %L, 'RRC letter bat37')$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), p_from, p_to)
$$;
-- oth(): a1 writes a nonpayment rule for class 'other', the city's changed by p_over, and cuts c1 off at d1 under it.
CREATE FUNCTION pg_temp.oth(p_over jsonb, p_more text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT pg_temp.chk(concat_ws('; ', pg_temp.tar('TO', 'a1', 'other', pg_temp.city(p_over)), pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()),
                               pg_temp.cite('x', pg_temp.law('municipal', 'other'), pg_temp.id('TO'), 'other'), p_more))
$$;
-- stopped(): c1's cut-off at d1 on p_com, under a rule whose list of what stops a notice is p_list.
CREATE FUNCTION pg_temp.stopped(p_list jsonb, p_com text DEFAULT 'N1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT pg_temp.oth(jsonb_build_object('stops', jsonb_set(pg_temp.city() -> 'stops', '{notice}', p_list)), pg_temp.cn('x', 'n1', p_com))
$$;
-- granted(): c1's medical hold, in force. planned(): c1's payment plan, or another hold, in force. ended(): either canceled today.
CREATE FUNCTION pg_temp.granted() RETURNS text LANGUAGE sql STABLE AS $$ SELECT concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM'), pg_temp.act('EM')) $$;
CREATE FUNCTION pg_temp.planned(p_type text DEFAULT 'payment_arrangement') RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT format($q$RESET ROLE; ALTER TABLE public.customer_program_enrollment_events DISABLE TRIGGER USER; ALTER TABLE public.customer_program_enrollments DISABLE TRIGGER USER;
    INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, effective_end_date, status) VALUES (%1$L, %2$L, %3$L, %6$L, %4$L, %4$L::date + 60, 'active');
    INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, from_status, effective_date, reason, recorded_by) VALUES (%2$L, %1$L, 'active', 'pending_application', %4$L, 'bat37 plan', %5$L);
    SET LOCAL ROLE tally_app$q$, pg_temp.id('EM'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today(), pg_temp.u('b1'), p_type)
$f$;
-- past(): that hold or plan began p_on before now and, where given, was ended p_off before now, its last day p_end.
CREATE FUNCTION pg_temp.past(p_on interval, p_off interval DEFAULT NULL, p_end date DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT format($q$RESET ROLE; ALTER TABLE public.customer_program_enrollment_events DISABLE TRIGGER USER; ALTER TABLE public.customer_program_enrollments DISABLE TRIGGER USER;
    UPDATE public.customer_program_enrollment_events SET recorded_at = now() - %2$L::interval WHERE enrollment_id = %1$L;
    INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, from_status, effective_date, reason, recorded_by, recorded_at)
      SELECT %3$L, %1$L, 'canceled', 'active', %6$L, 'bat37 ended', %4$L, now() - %5$L::interval WHERE %5$L IS NOT NULL;
    UPDATE public.customer_program_enrollments SET effective_start_date = %6$L::date - 60, effective_end_date = coalesce(%7$L, effective_end_date) WHERE id = %1$L;
    SET LOCAL ROLE tally_app$q$, pg_temp.id('EM'), p_on, pg_temp.u('a1'), pg_temp.u('b1'), p_off, pg_temp.today(), p_end)
$f$;
-- asks(): a medical rule, for either side, whose request is in time for p_count days from p_from.
CREATE FUNCTION pg_temp.asks(p_count int, p_unit text, p_from text) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object('medical', '{"kind": "rule", "hold": {"days": 20, "from": "receipt", "shorter_by_agreement": true}, "renewals": 0, "plan_required": true, "on_plan_breach": "hold_stands", "citation": "x"}'::jsonb
           || jsonb_build_object('file_within', jsonb_build_object('count', p_count, 'unit', p_unit, 'from', p_from)))
$$;
-- two(): a rule of two notices, the first's wait p_first, until the second or the cut-off, resting on one sending for each.
CREATE FUNCTION pg_temp.two(p_first int, p_n1 text, p_n2 text, p_until text DEFAULT 'next_step') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT pg_temp.oth(pg_temp.steps(pg_temp.step(jsonb_build_object('wait_until', p_until, 'wait', jsonb_build_object('count', p_first, 'unit', 'calendar_days'))), pg_temp.step('{"id": "n2"}')),
                     concat_ws('; ', pg_temp.cn('x', 'n1', p_n1), CASE WHEN p_n2 IS NOT NULL THEN pg_temp.cn('x', 'n2', p_n2) END))
$$;
-- next(): the same decision, taking the place of an earlier one.
CREATE FUNCTION pg_temp.next(p_sql text, p_prior text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT replace(replace(replace(p_sql, '''fp-x''', '''fp-next'''), 'calculated_by)', 'calculated_by, supersedes_id)'), '''core bat37'')', format('''core bat37'', %L)', pg_temp.id(p_prior)))
$$;
-- high(): a freeze rule on the forecast high alone.
CREATE FUNCTION pg_temp.high(p_season jsonb DEFAULT '{"kind": "all_year"}') RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object('weather', jsonb_build_object('kind', 'rule', 'heat', '{"kind": "none"}'::jsonb, 'season', p_season,
           'cold', '{"kind": "forecast_only", "forecast": "high", "forecast_f": 32, "forecast_hours": 24}'::jsonb))
$$;
-- icut(): the investor-owned system's cut-off at d3, resting on the English notice; p_more adds.
CREATE FUNCTION pg_temp.icut(p_more text DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c3', 'd3', pg_temp.today(), p_tenant => 'a2'), pg_temp.cite('x', pg_temp.law('investor_owned'), pg_temp.id('TI'), p_tenant => 'a2'),
    pg_temp.cn('x', 'n1', 'IE', 'a2'), p_more, replace(pg_temp.cw('x', 'reading_id', 'RI') || '; ' || pg_temp.cw('x', 'forecast_id', 'FI'), pg_temp.u('a1')::text, pg_temp.u('a2')::text)))
$$;
-- close(): a tariff row given its end.
CREATE FUNCTION pg_temp.close(p_name text, p_to date) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('UPDATE public.disconnect_tariffs SET effective_to = %L WHERE id = %L', p_to, pg_temp.id(p_name))
$$;
-- ren(): the city's rule for class 'other' changes after a notice. T1 (steps p_old) runs until p_change days ago, T2 (steps p_new) from p_from days ago;
-- NB, decided 20 days ago under T1, goes out at p_at and names the day p_names days ago; a cut-off today under T2 rests on it as step p_id.
CREATE FUNCTION pg_temp.ren(p_old jsonb, p_new jsonb, p_id text, p_names int DEFAULT 9, p_change int DEFAULT 3, p_from int DEFAULT 3,
                            p_at timestamptz DEFAULT date_trunc('day', now()) - interval '12 days' + interval '18 hours', p_ground text DEFAULT 'nonpayment', p_law uuid DEFAULT NULL, p_then text DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', 'SET LOCAL ROLE tally_app', pg_temp.tar('T1', 'a1', 'other', pg_temp.city(p_old), p_ground),
    pg_temp.chk(pg_temp.next(pg_temp.dec('DB', 'notice', 'c1', 'd1', pg_temp.today() - 20, '01'), 'DN') || '; ' || pg_temp.cite('DB', l.id, pg_temp.id('T1'), 'other', p_ground => p_ground)),
    'RESET ROLE; SELECT pg_temp.backdate_dec(''DB'', interval ''20 days''); SET LOCAL ROLE tally_app',
    pg_temp.close('T1', pg_temp.today() - p_change), pg_temp.tar('T2', 'a1', 'other', pg_temp.city(p_new), p_ground, pg_temp.today() - p_from),
    pg_temp.chk(pg_temp.com('NB', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DB', 'VAen', p_sent => p_at) || '; ' || pg_temp.fact('NB', pg_temp.today() - p_names)), p_then,
    pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()), pg_temp.cite('x', l.id, pg_temp.id('T2'), 'other', p_ground => p_ground), pg_temp.cn('x', p_id, 'NB'))))
    FROM (SELECT coalesce(p_law, pg_temp.law('municipal', 'other')) AS id) l
$f$;
-- done(): c1's service at d1 cut off on N1, decided for the premises (order x, execution X2). again(): another decision on N1, naming a meter or none.
CREATE FUNCTION pg_temp.visited(p_visit text, p_order text, p_dec text, p_hanger text) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT pg_temp.com(p_hanger, 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VHen') || '; ' || pg_temp.visit(p_visit, p_order, p_dec, p_hanger, '71')
$f$;
CREATE FUNCTION pg_temp.done() RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', 'SET LOCAL ROLE tally_app', pg_temp.cut('N1', 'disconnect_order'), replace(pg_temp.cut('N1'), pg_temp.id('x')::text, pg_temp.id('X2')::text),
    pg_temp.so('SO1', 'c1', 'd1', 'e1', 'x'), pg_temp.visited('VI1', 'SO1', 'X2', 'H1'))
$f$;
CREATE FUNCTION pg_temp.again(p_name text, p_act text, p_meter text) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT pg_temp.chk(concat_ws('; ', pg_temp.dec(p_name, p_act, 'c1', 'd1', pg_temp.today(), p_meter => p_meter), pg_temp.cite(p_name, pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn(p_name, 'n1', 'N1')))
$f$;
CREATE FUNCTION pg_temp.meter(p_code text, p_from date) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT format($q$RESET ROLE; INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES (%L, %L, %L, %L, %L, 'gas', %L); SET LOCAL ROLE tally_app$q$,
                pg_temp.u(p_code), pg_temp.u('a1'), 'B37-M' || p_code, 'SN-' || p_code, pg_temp.u('d1'), p_from)
$f$;
-- billst(): a bill's status, as the owner alone can set it.
CREATE FUNCTION pg_temp.billst(p_code text, p_status text) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT format('RESET ROLE; SET LOCAL session_replication_role = replica; ALTER TABLE public.invoices DISABLE TRIGGER USER; UPDATE public.invoices SET status = %1$L, first_issued_at = CASE %1$L WHEN ''draft'' THEN NULL WHEN ''void'' THEN first_issued_at ELSE coalesce(first_issued_at, now() - interval ''100 days'') END WHERE id = %2$L;
    ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin; SET LOCAL ROLE tally_app', p_status, pg_temp.u(p_code))
$f$;
-- cons(): bill 04, consolidated, and the one bill inside it, 05, for gas at d5; a notice NK of it sent 12 days ago; then 05 becomes p_child and p_more runs.
CREATE FUNCTION pg_temp.cons(p_child text, p_more text) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', 'RESET ROLE', format('SELECT pg_temp.bill(%L, %L, ''B37-I4'', %L, NULL, false), pg_temp.bill(%L, %L, ''B37-I5'', %L, %L, false)', pg_temp.u('a1'), pg_temp.u('04'), pg_temp.u('c1'), pg_temp.u('a1'), pg_temp.u('05'), pg_temp.u('c1'), pg_temp.u('d5')),
    format('UPDATE public.invoices SET parent_invoice_id = %L WHERE id = %L', pg_temp.u('04'), pg_temp.u('05')), pg_temp.billst('04', 'sent'), pg_temp.billst('05', 'sent'),
    pg_temp.chk(pg_temp.dec('DC', 'notice', 'c1', 'd5', pg_temp.today() - 20, '04') || '; ' || pg_temp.cite('DC', pg_temp.law('municipal'), pg_temp.id('TA'))),
    'RESET ROLE; SELECT pg_temp.backdate_dec(''DC'', interval ''20 days''); SET LOCAL ROLE tally_app',
    pg_temp.chk(pg_temp.com('NK', 'c1', 'disconnection_notice', 'mail', '04', 'd5', 'DC', 'VAen', p_sent => now() - interval '12 days') || '; ' || pg_temp.fact('NK', pg_temp.today())),
    pg_temp.billst('05', p_child), p_more)
$f$;
CREATE FUNCTION pg_temp.cutk() RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd5', pg_temp.today(), p_meter => 'e5'), pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x', 'n1', 'NK')))
$f$;
-- line(): what service a bill's lines charge. kid(): another bill inside a consolidated one (04), for a service at some premises, first issued p_first ago.
CREATE FUNCTION pg_temp.line(p_code text, p_service text) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT format('RESET ROLE; SET LOCAL session_replication_role = replica; ALTER TABLE public.invoice_line_items DISABLE TRIGGER USER; UPDATE public.invoice_line_items SET service_type = %L WHERE invoice_id = %L;
    ALTER TABLE public.invoice_line_items ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin; SET LOCAL ROLE tally_app', p_service, pg_temp.u(p_code))
$f$;
CREATE FUNCTION pg_temp.kid(p_code text, p_loc text, p_service text, p_status text, p_first interval DEFAULT '100 days', p_parent text DEFAULT '04') RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', 'RESET ROLE', format('SELECT pg_temp.bill(%L, %L, %L, %L, %L, false)', pg_temp.u('a1'), pg_temp.u(p_code), 'B37-K' || p_code, pg_temp.u('c1'), pg_temp.u(p_loc)),
    format('SET LOCAL session_replication_role = replica; ALTER TABLE public.invoices DISABLE TRIGGER USER; UPDATE public.invoices SET parent_invoice_id = %L, first_issued_at = now() - %L::interval WHERE id = %L; ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin',
           pg_temp.u(p_parent), p_first, pg_temp.u(p_code)), pg_temp.line(p_code, p_service), pg_temp.billst(p_code, p_status))
$f$;
-- svc(): what the notice decision DC would stop, as things now stand.
CREATE FUNCTION pg_temp.same(p_got text[], p_want text[]) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN IF p_got IS DISTINCT FROM p_want THEN RAISE EXCEPTION 'got %, wanted %', p_got, p_want; END IF; END $f$;
CREATE FUNCTION pg_temp.svc(p_want text[]) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT format('SELECT pg_temp.same(public.disconnect_services(d), %L::text[]) FROM public.collections_decisions d WHERE d.id = %L', p_want, pg_temp.id('DC'))
$f$;
-- bounced(): c1's payment, returned by the bank p_ago before now, of an agency or the customer, for one bill or for none in particular.
CREATE FUNCTION pg_temp.bounced(p_ago interval, p_payer text DEFAULT 'agency', p_bill text DEFAULT NULL, p_status text DEFAULT 'nsf') RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT format($q$RESET ROLE; SET LOCAL session_replication_role = replica; ALTER TABLE public.payments DISABLE TRIGGER USER;
    INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method, status, nsf_date, effective_date, effective_date_method, payer_class, agency_id, restricted_to_invoice_id, status_recorded_at)
    VALUES (%L, %L, 'B37-PB', %L, %L, 20.00, 'check', %L, %L, %L, 'battery', %L, %L, %L, now() - %L::interval);
    ALTER TABLE public.payments ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin; SET LOCAL ROLE tally_app$q$,
    pg_temp.id('PB'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today() - 30, p_status, CASE WHEN p_status = 'nsf' THEN pg_temp.today() - 1 END, pg_temp.today() - 30, p_payer, CASE WHEN p_payer = 'agency' THEN pg_temp.id('AG') END, CASE WHEN p_bill IS NOT NULL THEN pg_temp.u(p_bill) END, p_ago)
$f$;
-- cash(): c1's agency payment as the application records it: pending, on the ledger, posted; p_back of it returned under its entry; p_end, how the payment then ends.
CREATE FUNCTION pg_temp.cash(p_back numeric, p_end text DEFAULT NULL, p_bill text DEFAULT NULL, p_line uuid DEFAULT NULL, p_code text DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ',
    format($q$INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method, payer_class, agency_id, restricted_to_invoice_id, restricted_to_line_item_id)
      VALUES (%L, %L, 'B37-PC', %L, %L, 20, 'check', 'agency', %L, %L, %L)$q$, pg_temp.id('PC'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today() - 30, pg_temp.id('AG'), CASE WHEN p_bill IS NOT NULL THEN pg_temp.u(p_bill) END, p_line),
    format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
      VALUES (%L, %L, %L, %L, 'payment', 'agency', -20, 'payment', %L)$q$, pg_temp.id('PCL'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today() - 30, pg_temp.id('PC')),
    format($q$UPDATE public.payments SET status = 'posted', status_cause_id = %L, effective_date = payment_date, effective_date_method = 'other' WHERE id = %L$q$, pg_temp.id('PCL'), pg_temp.id('PC')),
    CASE WHEN p_back > 0 THEN format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
      VALUES (%L, %L, %L, %L, %L, 'returned', %s, 'payment', %L, %L, 'returned by the bank')$q$, pg_temp.id('PCR'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today(), CASE WHEN p_end = 'reversed' THEN 'adjustment' ELSE 'nsf' END, p_back, pg_temp.id('PC'), pg_temp.id('PCL')) END,
    CASE WHEN p_end IS NOT NULL THEN format('UPDATE public.payments SET status = %L, nsf_date = %L, return_code = %L, status_cause_id = %L WHERE id = %L', p_end, CASE WHEN p_end = 'nsf' THEN pg_temp.today() END, p_code, pg_temp.id('PCR'), pg_temp.id('PC')) END)
$f$;
-- refund(): the utility sends that money back to the agency, and its check comes back.
CREATE FUNCTION pg_temp.refund() RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ',
    format($q$INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method, payer_class, agency_id, refunds_payment_id)
      VALUES (%L, %L, 'B37-PF', %L, %L, -20, 'refund', 'agency', %L, %L)$q$, pg_temp.id('PF'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today() - 5, pg_temp.id('AG'), pg_temp.id('PC')),
    format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
      VALUES (%L, %L, %L, %L, 'refund', 'to the agency', 20, 'payment', %L)$q$, pg_temp.id('PFL'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today() - 5, pg_temp.id('PF')),
    format($q$UPDATE public.payments SET status = 'posted', status_cause_id = %L, effective_date = payment_date, effective_date_method = 'other' WHERE id = %L$q$, pg_temp.id('PFL'), pg_temp.id('PF')),
    format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
      VALUES (%L, %L, %L, %L, 'nsf', 'returned', -20, 'payment', %L, %L, 'returned by the bank')$q$, pg_temp.id('PFR'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today(), pg_temp.id('PF'), pg_temp.id('PFL')),
    format('UPDATE public.payments SET status = ''nsf'', nsf_date = %L, status_cause_id = %L WHERE id = %L', pg_temp.today(), pg_temp.id('PFR'), pg_temp.id('PF')))
$f$;
-- waterline(): a water line on gas bill 01.
CREATE FUNCTION pg_temp.waterline() RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT format($q$RESET ROLE; SET LOCAL session_replication_role = replica; ALTER TABLE public.invoice_line_items DISABLE TRIGGER USER;
    INSERT INTO public.invoice_line_items (id, tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class) VALUES (%L, %L, %L, 10, 'water', 'base_charge', 'water', 10, 10, 'unregulated');
    ALTER TABLE public.invoice_line_items ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin; SET LOCAL ROLE tally_app$q$, pg_temp.id('LW'), pg_temp.u('a1'), pg_temp.u('01'))
$f$;
-- inner5(): a notice about bill 05 itself, which stands inside consolidated bill 04; then p_more; then the cut-off on it.
CREATE FUNCTION pg_temp.inner5(p_more text) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', pg_temp.cons('sent', 'SELECT 1'),
    pg_temp.chk(pg_temp.dec('DZ', 'notice', 'c1', 'd5', pg_temp.today() - 20, '05') || '; ' || pg_temp.cite('DZ', pg_temp.law('municipal'), pg_temp.id('TA'))),
    'RESET ROLE; SELECT pg_temp.backdate_dec(''DZ'', interval ''15 days''); SET LOCAL ROLE tally_app',
    pg_temp.chk(pg_temp.com('NZ', 'c1', 'disconnection_notice', 'mail', '05', 'd5', 'DZ', 'VAen', p_sent => now() - interval '12 days') || '; ' || pg_temp.fact('NZ', pg_temp.today())), p_more, replace(pg_temp.cutk(), pg_temp.id('NK')::text, pg_temp.id('NZ')::text))
$f$;
-- floored(): a notice sent at p_at under T1, which then closes on p_close.
CREATE FUNCTION pg_temp.floored(p_at timestamptz, p_close date) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', pg_temp.tar('T1', 'a1', 'other', pg_temp.city()),
    pg_temp.chk(pg_temp.next(pg_temp.dec('DB', 'notice', 'c1', 'd1', pg_temp.today() - 20, '01'), 'DN') || '; ' || pg_temp.cite('DB', pg_temp.law('municipal', 'other'), pg_temp.id('T1'), 'other')),
    'RESET ROLE; SELECT pg_temp.backdate_dec(''DB'', interval ''20 days''); SET LOCAL ROLE tally_app',
    pg_temp.chk(pg_temp.com('NB', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DB', 'VAen', p_sent => p_at) || '; ' || pg_temp.fact('NB', pg_temp.today() + 20)), pg_temp.close('T1', p_close))
$f$;
-- aged(): that return was recorded p_ago before now. undo(): p_amount of it is taken back on the ledger.
CREATE FUNCTION pg_temp.aged(p_ago interval) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT format('RESET ROLE; ALTER TABLE public.account_ledger DISABLE TRIGGER USER; UPDATE public.account_ledger SET created_at = now() - %L::interval WHERE id = %L; ALTER TABLE public.account_ledger ENABLE TRIGGER USER; %s; SET LOCAL ROLE tally_app',
    p_ago, pg_temp.id('PCR'), (SELECT string_agg(format('ALTER TABLE public.account_ledger ENABLE ALWAYS TRIGGER %I', t.tgname), '; ') FROM pg_trigger t WHERE t.tgrelid = 'public.account_ledger'::regclass AND t.tgenabled = 'A'))
$f$;
CREATE FUNCTION pg_temp.undo(p_amount numeric) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
    VALUES (%L, %L, %L, %L, 'adjustment', 'the bank had not returned it', -%s, 'payment', %L, %L, 'keyed in error')$q$, pg_temp.id('PCU'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today(), p_amount, pg_temp.id('PC'), pg_temp.id('PCR'))
$f$;
-- noday(): a bill with no day of issue on record. rebilled(): bill 7a is void and 7b, its correction, is owed; a notice about 7b; then p_more; then the cut-off on it.
CREATE FUNCTION pg_temp.own(p_sql text) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', 'RESET ROLE; SET LOCAL session_replication_role = replica; ALTER TABLE public.invoices DISABLE TRIGGER USER', p_sql, 'ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin; SET LOCAL ROLE tally_app')
$f$;
CREATE FUNCTION pg_temp.noday(p_code text) RETURNS text LANGUAGE sql STABLE AS $f$ SELECT pg_temp.own(format('UPDATE public.invoices SET first_issued_at = NULL WHERE id = %L', pg_temp.u(p_code))) $f$;
CREATE FUNCTION pg_temp.corrects(p_new text, p_old text) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', 'RESET ROLE', format('SELECT pg_temp.bill(%L, %L, %L, %L, %L, false)', pg_temp.u('a1'), pg_temp.u(p_old), 'B37-I' || p_old, pg_temp.u('c1'), pg_temp.u('d5')), pg_temp.billst(p_old, 'sent'), pg_temp.billst(p_old, 'void'),
    pg_temp.own(format('UPDATE public.invoices SET invoice_type = ''correction'', replaces_invoice_id = %L WHERE id = %L', pg_temp.u(p_old), pg_temp.u(p_new))))
$f$;
CREATE FUNCTION pg_temp.rebilled(p_more text) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', 'RESET ROLE', format('SELECT pg_temp.bill(%L, %L, ''B37-I7b'', %L, %L, false)', pg_temp.u('a1'), pg_temp.u('7b'), pg_temp.u('c1'), pg_temp.u('d5')), pg_temp.billst('7b', 'sent'), pg_temp.corrects('7b', '7a'),
    pg_temp.chk(pg_temp.dec('DZ', 'notice', 'c1', 'd5', pg_temp.today() - 20, '7b') || '; ' || pg_temp.cite('DZ', pg_temp.law('municipal'), pg_temp.id('TA'))),
    'RESET ROLE; SELECT pg_temp.backdate_dec(''DZ'', interval ''15 days''); SET LOCAL ROLE tally_app',
    pg_temp.chk(pg_temp.com('NZ', 'c1', 'disconnection_notice', 'mail', '7b', 'd5', 'DZ', 'VAen', p_sent => now() - interval '12 days') || '; ' || pg_temp.fact('NZ', pg_temp.today())), p_more, replace(pg_temp.cutk(), pg_temp.id('NK')::text, pg_temp.id('NZ')::text))
$f$;
-- pair(): a rule of two notices, the first waiting 3 days for the second, sent at these times.
CREATE FUNCTION pg_temp.pair(p_first timestamptz, p_second timestamptz) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', pg_temp.chk(concat_ws('; ', pg_temp.com('NG', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen', p_sent => p_first), pg_temp.fact('NG', pg_temp.today()),
      pg_temp.com('NH', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen', p_sent => p_second), pg_temp.fact('NH', pg_temp.today()))), pg_temp.two(3, 'NG', 'NH'))
$f$;
-- nometer(): the visit to an order that names no meter where two stand: stopped, approved by the supervisor, carried out.
CREATE FUNCTION pg_temp.nometer() RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', format($q$INSERT INTO public.service_order_field_visits (id, tenant_id, service_order_id, arrived_at, captured_meter_serial, captured_location_number, outcome, abort_reason)
      VALUES (%L, %L, %L, now(), 'SN-E1', 'L1', 'aborted', 'meter_mismatch')$q$, pg_temp.id('VI0'), pg_temp.u('a1'), pg_temp.id('SO1')),
    format('SELECT set_config(''app.user_id'', %L, true)', pg_temp.u('b2')),
    format($q$INSERT INTO public.service_order_field_approvals (id, tenant_id, service_order_id, kind, visit_id, reason_code, evidence_ref) VALUES (%L, %L, %L, 'meter_mismatch', %L, 'dispatch_confirmed', 'ticket-77')$q$,
      pg_temp.id('AP'), pg_temp.u('a1'), pg_temp.id('SO1'), pg_temp.id('VI0')), format('SELECT set_config(''app.user_id'', %L, true)', pg_temp.u('b1')),
    replace(replace(pg_temp.visited('VI1', 'SO1', 'X2', 'H1'), 'no_evidence_approval_id,', 'no_evidence_approval_id, mismatch_approval_id,'), '''{photo-1}''', quote_literal(pg_temp.id('AP')) || ', ''{photo-1}'''))
$f$;
CREATE FUNCTION pg_temp.accept(p_pledge text, p_day date, p_reason text DEFAULT 'the customer pays the rest on Friday') RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT format('INSERT INTO public.agency_pledge_acceptances (agency_pledge_id, tenant_id, accepted_on, reason) VALUES (%L, %L, %L, %L)', pg_temp.id(p_pledge), pg_temp.u('a1'), p_day, p_reason)
$f$;
DO $$
DECLARE f regprocedure;
BEGIN
  FOR f IN SELECT p.oid::regprocedure FROM pg_proc p WHERE p.pronamespace = pg_my_temp_schema() LOOP
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app', f);
  END LOOP;
END $$;

-- ============================================================== fixtures (owner)
-- a1 a city gas system, live; a2 an investor-owned one (7.45 binds it); a3 a city
-- with nothing entered; a4 a special district. b1 a1's operator, b2 its supervisor;
-- b3, b6 a2's; b4 a4's; b7 a3's.
-- c1 (a1, home, premises d1 and d5), c2 (a1, a shop, d2), c3 (a2, home, d3), c4 (a3, home, d4).
-- d5 has a gas and a water meter. Bills 01 (c1, d1), 02 (c1, d5), 03 (c2, d2), 08 (c3, d3).
INSERT INTO public.tenants (id, name, slug, cutover_date) VALUES
  (pg_temp.u('a1'), 'T1 City Gas 37', 'bat37-t1', DATE '2025-01-01'), (pg_temp.u('a2'), 'T2 Gasco 37', 'bat37-t2', DATE '2025-01-01'),
  (pg_temp.u('a3'), 'T3 Town Gas 37', 'bat37-t3', DATE '2025-01-01'), (pg_temp.u('a4'), 'T4 District Gas 37', 'bat37-t4', DATE '2025-01-01');
INSERT INTO public.users (id, tenant_id, display_name, email, role, is_active) VALUES
  (pg_temp.u('b1'), pg_temp.u('a1'), 'Op1', 'op1@bat37.test', 'operator', true), (pg_temp.u('b2'), pg_temp.u('a1'), 'Sup1', 'sup1@bat37.test', 'tenant_admin', true),
  (pg_temp.u('b3'), pg_temp.u('a2'), 'Op2', 'op2@bat37.test', 'operator', true), (pg_temp.u('b6'), pg_temp.u('a2'), 'Sup2', 'sup2@bat37.test', 'tenant_admin', true),
  (pg_temp.u('b4'), pg_temp.u('a4'), 'Op4', 'op4@bat37.test', 'operator', true), (pg_temp.u('b7'), pg_temp.u('a3'), 'Op3', 'op3@bat37.test', 'operator', true);
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES
  (pg_temp.u('c1'), pg_temp.u('a1'), 'B37-C1', 'residential'), (pg_temp.u('c2'), pg_temp.u('a1'), 'B37-C2', 'small_commercial'),
  (pg_temp.u('c3'), pg_temp.u('a2'), 'B37-C3', 'residential'), (pg_temp.u('c4'), pg_temp.u('a3'), 'B37-C4', 'residential');
INSERT INTO public.customer_contacts (id, tenant_id, customer_id, contact_type, first_name, last_name) VALUES
  (pg_temp.u('f1'), pg_temp.u('a1'), pg_temp.u('c1'), 'property_manager', 'Lan', 'Lord');
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES
  (pg_temp.u('d1'), pg_temp.u('a1'), pg_temp.u('c1'), 'L1', '1 Main', 'Brenham', 'TX', '77833'), (pg_temp.u('d2'), pg_temp.u('a1'), pg_temp.u('c2'), 'L2', '2 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d3'), pg_temp.u('a2'), pg_temp.u('c3'), 'L3', '3 Main', 'Austin', 'TX', '78701'), (pg_temp.u('d4'), pg_temp.u('a3'), pg_temp.u('c4'), 'L4', '4 Main', 'Smalltown', 'TX', '75001'),
  (pg_temp.u('d5'), pg_temp.u('a1'), pg_temp.u('c1'), 'L5', '5 Main', 'Brenham', 'TX', '77833');
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT pg_temp.u(v.code), v.kind, 'TX', 'TX-B37-' || upper(v.code), 'Battery place 37 ' || v.code, s.id, DATE '2000-01-01', 'battery-37 fixture'
  FROM public.places s, (VALUES ('a7', 'municipality'), ('a8', 'municipality'), ('a9', 'special_purpose_district')) v(code, kind)
 WHERE s.kind_code = 'state' AND s.state_code = 'TX';
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, owning_place_id, effective_from, evidence_reference, evidence_date) VALUES
  (pg_temp.u('a1'), 'gas', 'distribution', 'TX', 'municipal', false, pg_temp.u('a7'), DATE '2000-01-01', 'Battery charter 1', DATE '2000-01-01'),
  (pg_temp.u('a1'), 'water', 'distribution', 'TX', 'municipal', false, pg_temp.u('a7'), DATE '2000-01-01', 'Battery charter 1', DATE '2000-01-01'),
  (pg_temp.u('a2'), 'gas', 'distribution', 'TX', 'investor_owned', true, NULL, DATE '2000-01-01', 'RRC certificate bat37', DATE '2000-01-01'),
  (pg_temp.u('a3'), 'gas', 'distribution', 'TX', 'municipal', false, pg_temp.u('a8'), DATE '2000-01-01', 'Battery charter 3', DATE '2000-01-01'),
  (pg_temp.u('a4'), 'gas', 'distribution', 'TX', 'special_district', false, pg_temp.u('a9'), DATE '2000-01-01', 'Battery district order', DATE '2000-01-01');
INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES
  (pg_temp.u('e1'), pg_temp.u('a1'), 'B37-M1', 'SN-E1', pg_temp.u('d1'), 'gas', DATE '2020-01-01'), (pg_temp.u('e2'), pg_temp.u('a1'), 'B37-M2', 'SN-E2', pg_temp.u('d2'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('e3'), pg_temp.u('a2'), 'B37-M3', 'SN-E3', pg_temp.u('d3'), 'gas', DATE '2020-01-01'), (pg_temp.u('e4'), pg_temp.u('a3'), 'B37-M4', 'SN-E4', pg_temp.u('d4'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('e5'), pg_temp.u('a1'), 'B37-M5', 'SN-E5', pg_temp.u('d5'), 'gas', DATE '2020-01-01'), (pg_temp.u('e6'), pg_temp.u('a1'), 'B37-M6', 'SN-E6', pg_temp.u('d5'), 'water', DATE '2020-01-01');
INSERT INTO public.meter_readings (id, tenant_id, meter_id, reading_date, reading_value, reading_purpose) VALUES
  (pg_temp.u('71'), pg_temp.u('a1'), pg_temp.u('e1'), pg_temp.today(), 50, 'final_read');
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('01'), 'B37-I1', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('02'), 'B37-I2', pg_temp.u('c1'), pg_temp.u('d5'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('03'), 'B37-I3', pg_temp.u('c2'), pg_temp.u('d2'), true);
SELECT pg_temp.bill(pg_temp.u('a2'), pg_temp.u('08'), 'B37-I8', pg_temp.u('c3'), pg_temp.u('d3'), true);
UPDATE public.invoices SET first_issued_at = now() - interval '100 days' WHERE tenant_id IN (pg_temp.u('a1'), pg_temp.u('a2'));
INSERT INTO public.assistance_agencies (id, tenant_id, name, program_kind, recorded_by) VALUES (pg_temp.id('AG'), pg_temp.u('a1'), 'Battery Community Action 37', 'liheap_ceap', pg_temp.u('b1'));
--@fixtures-end
SET CONSTRAINTS ALL IMMEDIATE;

-- ============================================================== V objects, kinds, vocabularies, grants
SELECT pg_temp.ok('V1 the twelve tables exist',
  (SELECT count(*) FROM pg_class WHERE relnamespace = 'public'::regnamespace AND relkind = 'r'
     AND relname IN ('disconnect_grounds', 'disconnect_rules', 'disconnect_tariffs', 'notice_contents', 'disconnect_notice_facts', 'collections_decision_notices', 'weather_station_readings',
                     'weather_forecasts', 'heat_advisories', 'collections_decision_weather', 'medical_hold_terms', 'notice_language_exemptions')) = 12);
SELECT pg_temp.ok('V2 the five new columns exist',
  (SELECT count(*) = 5 FROM information_schema.columns WHERE table_schema = 'public'
     AND (table_name, column_name) IN (('collections_decision_rules', 'ground'), ('collections_decision_rules', 'disconnect_rule_id'), ('collections_decision_rules', 'disconnect_tariff_id'),
                                       ('notice_template_versions', 'contents'), ('agency_pledges', 'received_on'))));
SELECT pg_temp.ok('V3 the two kinds are registered, one law and one tariff, under the committed files'' ids',
  (SELECT count(*) = 2 AND bool_and(accepts_new_rows AND rule_role = CASE WHEN terms_kind = 'disconnect_tariff' THEN 'tariff' ELSE 'law' END
          AND schema_hash ~ '^sha256:[0-9a-f]{64}$' AND json_schema ->> '$id' = format('https://tally-utility/law/disconnect/%s.v1.schema.json', terms_kind))
     FROM public.rule_term_schemas WHERE terms_version = 1 AND terms_kind IN ('disconnect', 'disconnect_tariff')));
SELECT pg_temp.ok('V4 the pair is on the template, keyed by class and ground, the tariff measured against the law, and both have a close floor',
  (SELECT count(*) = 2 AND bool_and(area_key @> '{customer_class,ground}' AND cardinality(area_key) = 2 AND close_floor IS NOT NULL
          AND CASE WHEN rule_role = 'tariff' THEN compare_function IS NOT NULL AND law_table = 'public.disconnect_rules'::regclass ELSE law_table IS NULL END)
     FROM public.rule_tables WHERE table_name IN ('public.disconnect_rules'::regclass, 'public.disconnect_tariffs'::regclass)));
SELECT pg_temp.ok('V5 six grounds', (SELECT array_agg(ground_code ORDER BY ground_code)
     = ARRAY['customer_request', 'dangerous_condition', 'deposit_not_made', 'nonpayment', 'rule_violation', 'tampering'] FROM public.disconnect_grounds));
SELECT pg_temp.ok('V6 five things a notice can say', (SELECT array_agg(content_code ORDER BY content_code)
     = ARRAY['cutoff_date', 'dispute_route', 'emergency_relief', 'termination_words', 'where_to_pay'] FROM public.notice_contents));
SELECT pg_temp.ok('V7 the application adds records and never changes or removes one',
  (SELECT bool_and(has_table_privilege('tally_app', t, 'INSERT') AND NOT has_table_privilege('tally_app', t, 'UPDATE') AND NOT has_table_privilege('tally_app', t, 'DELETE')
                   AND NOT has_table_privilege('tally_app', t, 'TRUNCATE'))
     FROM unnest(ARRAY['public.disconnect_notice_facts', 'public.collections_decision_notices', 'public.collections_decision_weather', 'public.medical_hold_terms']) t));
SELECT pg_temp.ok('V8 … and only reads the law, the vocabularies and the platform''s weather',
  (SELECT bool_and(has_table_privilege('tally_app', t, 'SELECT') AND NOT has_table_privilege('tally_app', t, 'INSERT') AND NOT has_table_privilege('tally_app', t, 'UPDATE')
                   AND NOT has_table_privilege('tally_app', t, 'DELETE'))
     FROM unnest(ARRAY['public.disconnect_rules', 'public.disconnect_grounds', 'public.notice_contents', 'public.weather_station_readings', 'public.weather_forecasts', 'public.heat_advisories']) t));
SELECT pg_temp.ok('V9 forced row security on every table that holds a utility''s rows',
  (SELECT count(*) = 6 AND bool_and(relrowsecurity AND relforcerowsecurity) FROM pg_class WHERE relnamespace = 'public'::regnamespace
     AND relname IN ('disconnect_tariffs', 'disconnect_notice_facts', 'collections_decision_notices', 'collections_decision_weather', 'medical_hold_terms', 'notice_language_exemptions')));

-- ============================================================== K the Texas rows
CREATE TEMP TABLE k37 (owners text[], class text, doc jsonb);
INSERT INTO k37 VALUES
  ('{cooperative,investor_owned}', 'residential',
   '{"governs": "law",
     "citation": "16 TAC 7.45(4); 16 TAC 7.460",
     "notices": {"kind": "rule", "steps": [{"id": "n1", "notice": "disconnection_notice", "channels": ["mail", "certified_mail", "hand_delivery"], "languages": ["en", "es"], "contents": ["termination_words", "cutoff_date", "where_to_pay", "emergency_relief"], "wait": {"count": 5, "unit": "working_days"}, "wait_until": "cutoff", "good_for": {"kind": "no_limit"}}], "citation": "16 TAC 7.45(4)(C)"},
     "earliest": {"kind": "after_delinquent", "count": 5, "unit": "working_days", "citation": "16 TAC 7.45(4)(C)"},
     "closed_days": {"kind": "rule", "staffed_that_day": true, "staffed_next_day": true, "barred_weekdays": [], "citation": "16 TAC 7.45(4)(F)"},
     "weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "high", "forecast_f": 32, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}, "citation": "16 TAC 7.460(b)(1)"},
     "medical": {"kind": "rule", "file_within": {"count": 5, "unit": "working_days", "from": "delinquent_day"}, "hold": {"days": 20, "from": "receipt", "shorter_by_agreement": true}, "renewals": 0, "plan_required": true, "on_plan_breach": "hold_stands", "citation": "16 TAC 7.45(4)(H)"},
     "pledge": {"kind": "rule", "protects": "later_of_billing_period_and_pay_by_date", "short_pledge": "when_made_up_or_accepted", "citation": "16 TAC 7.460(b)(2)"},
     "debts": {"kind": "rule", "codes": ["previous_occupant", "merchandise", "other_service", "guarantor_unwritten", "rate_error_over_six_months", "faulty_meter", "estimated_bill"], "citation": "16 TAC 7.45(4)(E)"},
     "stops": {"kind": "rule", "notice": ["bankruptcy_stay", "medical_hold", "payment_arrangement"], "disconnect_order": ["agency_pledge", "bankruptcy_stay", "dispute", "elderly_due_date_delay", "medical_hold", "non_disconnectable_debt", "notice_sequence_incomplete", "payment_arrangement"], "disconnect_execute": ["agency_pledge", "bankruptcy_stay", "closed_day", "dispute", "elderly_due_date_delay", "medical_hold", "non_disconnectable_debt", "notice_sequence_incomplete", "payment_arrangement", "weather_moratorium"], "citation": "16 TAC 7.45(4), (6)(D); 16 TAC 7.460; 11 U.S.C. 366; Tex. Util. Code 182.002"},
     "floor": {"kind": "none", "citation": "16 TAC 7.45(4)"},
     "charge": {"kind": "delegated", "note": "A charge at the cut-off is the utility''s filed tariff."}}'),
  ('{municipal}', 'residential',
   '{"governs": "law",
     "citation": "Tex. Util. Code 101.003(7), 182.002; Tex. Loc. Gov''t Code 552.0025(a); 11 U.S.C. 366",
     "notices": {"kind": "delegated", "note": "The city''s tariff. The platform requires one written notice that says how to dispute the bill (Ryan 2026-12-23)."},
     "earliest": {"kind": "delegated", "note": "The city''s tariff."},
     "closed_days": {"kind": "delegated", "note": "The city''s tariff."},
     "weather": {"kind": "delegated", "note": "No weather law read binds a Texas city; its tariff says so or says none."},
     "medical": {"kind": "delegated", "note": "The city''s tariff."},
     "pledge": {"kind": "delegated", "note": "The city''s tariff."},
     "debts": {"kind": "rule", "codes": ["previous_occupant"], "citation": "Tex. Loc. Gov''t Code 552.0025(a)"},
     "stops": {"kind": "rule", "notice": ["bankruptcy_stay"], "disconnect_order": ["bankruptcy_stay", "elderly_due_date_delay", "non_disconnectable_debt"], "disconnect_execute": ["bankruptcy_stay", "elderly_due_date_delay", "non_disconnectable_debt"], "citation": "11 U.S.C. 366; Tex. Util. Code 182.002; Tex. Loc. Gov''t Code 552.0025(a)"},
     "floor": {"kind": "delegated", "note": "The city''s tariff."},
     "charge": {"kind": "delegated", "note": "The city''s tariff."}}'),
  ('{political_subdivision,special_district}', 'residential',
   '{"governs": "law",
     "citation": "11 U.S.C. 366; Tex. Util. Code 182.002",
     "notices": {"kind": "unverified", "note": "What law governs a cut-off by a district''s or county''s gas system has not been read."},
     "earliest": {"kind": "unverified", "note": "Not read."},
     "closed_days": {"kind": "unverified", "note": "Not read."},
     "weather": {"kind": "unverified", "note": "Not read."},
     "medical": {"kind": "unverified", "note": "Not read."},
     "pledge": {"kind": "unverified", "note": "Not read."},
     "debts": {"kind": "unverified", "note": "Not read."},
     "stops": {"kind": "rule", "notice": ["bankruptcy_stay"], "disconnect_order": ["bankruptcy_stay", "elderly_due_date_delay"], "disconnect_execute": ["bankruptcy_stay", "elderly_due_date_delay"], "citation": "11 U.S.C. 366; Tex. Util. Code 182.002"},
     "floor": {"kind": "unverified", "note": "Not read."},
     "charge": {"kind": "unverified", "note": "Not read."}}'),
  ('{cooperative,investor_owned}', 'small_commercial',
   '{"governs": "law",
     "citation": "16 TAC 7.45(4)",
     "notices": {"kind": "rule", "steps": [{"id": "n1", "notice": "disconnection_notice", "channels": ["mail", "certified_mail", "hand_delivery"], "languages": ["en", "es"], "contents": ["termination_words", "cutoff_date", "where_to_pay", "emergency_relief"], "wait": {"count": 5, "unit": "working_days"}, "wait_until": "cutoff", "good_for": {"kind": "no_limit"}}], "citation": "16 TAC 7.45(4)(C)"},
     "earliest": {"kind": "after_delinquent", "count": 5, "unit": "working_days", "citation": "16 TAC 7.45(4)(C)"},
     "closed_days": {"kind": "rule", "staffed_that_day": true, "staffed_next_day": true, "barred_weekdays": [], "citation": "16 TAC 7.45(4)(F)"},
     "weather": {"kind": "none", "citation": "16 TAC 7.460(b)"},
     "medical": {"kind": "none", "citation": "16 TAC 7.45(4)(H)"},
     "pledge": {"kind": "none", "citation": "16 TAC 7.460(b)(2)"},
     "debts": {"kind": "rule", "codes": ["previous_occupant", "merchandise", "other_service", "guarantor_unwritten", "rate_error_over_six_months", "faulty_meter", "estimated_bill"], "citation": "16 TAC 7.45(4)(E)"},
     "stops": {"kind": "rule", "notice": ["bankruptcy_stay"], "disconnect_order": ["bankruptcy_stay", "dispute", "non_disconnectable_debt", "notice_sequence_incomplete"], "disconnect_execute": ["bankruptcy_stay", "closed_day", "dispute", "non_disconnectable_debt", "notice_sequence_incomplete"], "citation": "16 TAC 7.45(4), (6)(D); 11 U.S.C. 366"},
     "floor": {"kind": "none", "citation": "16 TAC 7.45(4)"},
     "charge": {"kind": "delegated", "note": "A charge at the cut-off is the utility''s filed tariff."}}'),
  ('{municipal}', 'small_commercial',
   '{"governs": "law",
     "citation": "Tex. Util. Code 101.003(7); Tex. Loc. Gov''t Code 552.0025(a); 11 U.S.C. 366",
     "notices": {"kind": "delegated", "note": "The city''s tariff. The platform requires one written notice that says how to dispute the bill (Ryan 2026-12-23)."},
     "earliest": {"kind": "delegated", "note": "The city''s tariff."},
     "closed_days": {"kind": "delegated", "note": "The city''s tariff."},
     "weather": {"kind": "delegated", "note": "No weather law read binds a Texas city; its tariff says so or says none."},
     "medical": {"kind": "delegated", "note": "The city''s tariff."},
     "pledge": {"kind": "delegated", "note": "The city''s tariff."},
     "debts": {"kind": "rule", "codes": ["previous_occupant"], "citation": "Tex. Loc. Gov''t Code 552.0025(a)"},
     "stops": {"kind": "rule", "notice": ["bankruptcy_stay"], "disconnect_order": ["bankruptcy_stay", "non_disconnectable_debt"], "disconnect_execute": ["bankruptcy_stay", "non_disconnectable_debt"], "citation": "11 U.S.C. 366; Tex. Loc. Gov''t Code 552.0025(a)"},
     "floor": {"kind": "delegated", "note": "The city''s tariff."},
     "charge": {"kind": "delegated", "note": "The city''s tariff."}}'),
  ('{political_subdivision,special_district}', 'small_commercial',
   '{"governs": "law",
     "citation": "11 U.S.C. 366",
     "notices": {"kind": "unverified", "note": "What law governs a cut-off by a district''s or county''s gas system has not been read."},
     "earliest": {"kind": "unverified", "note": "Not read."},
     "closed_days": {"kind": "unverified", "note": "Not read."},
     "weather": {"kind": "unverified", "note": "Not read."},
     "medical": {"kind": "unverified", "note": "Not read."},
     "pledge": {"kind": "unverified", "note": "Not read."},
     "debts": {"kind": "unverified", "note": "Not read."},
     "stops": {"kind": "rule", "notice": ["bankruptcy_stay"], "disconnect_order": ["bankruptcy_stay"], "disconnect_execute": ["bankruptcy_stay"], "citation": "11 U.S.C. 366"},
     "floor": {"kind": "unverified", "note": "Not read."},
     "charge": {"kind": "unverified", "note": "Not read."}}'),
  ('{cooperative,investor_owned}', 'other',
   '{"governs": "law",
     "citation": "16 TAC 7.45 (opening paragraph); 11 U.S.C. 366",
     "notices": {"kind": "delegated", "note": "The utility''s tariff. The platform requires one written notice that says how to dispute the bill (Ryan 2026-12-23)."},
     "earliest": {"kind": "delegated", "note": "The utility''s tariff."},
     "closed_days": {"kind": "delegated", "note": "The utility''s tariff."},
     "weather": {"kind": "delegated", "note": "The utility''s tariff."},
     "medical": {"kind": "delegated", "note": "The utility''s tariff."},
     "pledge": {"kind": "delegated", "note": "The utility''s tariff."},
     "debts": {"kind": "delegated", "note": "The utility''s tariff."},
     "stops": {"kind": "rule", "notice": ["bankruptcy_stay"], "disconnect_order": ["bankruptcy_stay"], "disconnect_execute": ["bankruptcy_stay"], "citation": "11 U.S.C. 366"},
     "floor": {"kind": "delegated", "note": "The utility''s tariff."},
     "charge": {"kind": "delegated", "note": "The utility''s tariff."}}'),
  ('{municipal}', 'other',
   '{"governs": "law",
     "citation": "Tex. Util. Code 101.003(7); Tex. Loc. Gov''t Code 552.0025(a); 11 U.S.C. 366",
     "notices": {"kind": "delegated", "note": "The city''s tariff. The platform requires one written notice that says how to dispute the bill (Ryan 2026-12-23)."},
     "earliest": {"kind": "delegated", "note": "The city''s tariff."},
     "closed_days": {"kind": "delegated", "note": "The city''s tariff."},
     "weather": {"kind": "delegated", "note": "No weather law read binds a Texas city; its tariff says so or says none."},
     "medical": {"kind": "delegated", "note": "The city''s tariff."},
     "pledge": {"kind": "delegated", "note": "The city''s tariff."},
     "debts": {"kind": "rule", "codes": ["previous_occupant"], "citation": "Tex. Loc. Gov''t Code 552.0025(a)"},
     "stops": {"kind": "rule", "notice": ["bankruptcy_stay"], "disconnect_order": ["bankruptcy_stay", "non_disconnectable_debt"], "disconnect_execute": ["bankruptcy_stay", "non_disconnectable_debt"], "citation": "11 U.S.C. 366; Tex. Loc. Gov''t Code 552.0025(a)"},
     "floor": {"kind": "delegated", "note": "The city''s tariff."},
     "charge": {"kind": "delegated", "note": "The city''s tariff."}}'),
  ('{political_subdivision,special_district}', 'other',
   '{"governs": "law",
     "citation": "11 U.S.C. 366",
     "notices": {"kind": "unverified", "note": "What law governs a cut-off by a district''s or county''s gas system has not been read."},
     "earliest": {"kind": "unverified", "note": "Not read."},
     "closed_days": {"kind": "unverified", "note": "Not read."},
     "weather": {"kind": "unverified", "note": "Not read."},
     "medical": {"kind": "unverified", "note": "Not read."},
     "pledge": {"kind": "unverified", "note": "Not read."},
     "debts": {"kind": "unverified", "note": "Not read."},
     "stops": {"kind": "rule", "notice": ["bankruptcy_stay"], "disconnect_order": ["bankruptcy_stay"], "disconnect_execute": ["bankruptcy_stay"], "citation": "11 U.S.C. 366"},
     "floor": {"kind": "unverified", "note": "Not read."},
     "charge": {"kind": "unverified", "note": "Not read."}}');
SELECT pg_temp.ok('K1 the nine seeded rows are exactly these, all for nonpayment, all in force at the start of 2026',
  (SELECT count(*) = 9 FROM public.disconnect_rules WHERE state_code = 'TX' AND service_type = 'gas')
  AND (SELECT count(*) = 9 FROM k37 k JOIN public.disconnect_rules r ON r.customer_class = k.class AND r.owner_types @> k.owners AND r.owner_types <@ k.owners
        AND r.terms = k.doc AND r.ground = 'nonpayment' AND r.state_code = 'TX' AND r.service_type = 'gas' AND r.effective_from <= DATE '2026-01-01' AND r.effective_to IS NULL));
SELECT pg_temp.ok('K2 a bankruptcy stops all three acts for every owner and class',
  (SELECT bool_and(r.terms #> '{stops,notice}' ? 'bankruptcy_stay' AND r.terms #> '{stops,disconnect_order}' ? 'bankruptcy_stay' AND r.terms #> '{stops,disconnect_execute}' ? 'bankruptcy_stay')
     FROM public.disconnect_rules r));
SELECT pg_temp.ok('K3 no governmental row, until chapter 2251 is read', NOT EXISTS (SELECT 1 FROM public.disconnect_rules WHERE customer_class = 'governmental'));

-- ============================================================== F1 a tariff against the law
SET ROLE tally_app;
SELECT pg_temp.as_user('b3');
SELECT pg_temp.undone('F1a an investor-owned system''s tariff as 7.45 and 7.460 require, on the forecast low, its order waiting for neither the weather nor an open office', pg_temp.tar('x', 'a2', 'residential', pg_temp.iou()));
SELECT pg_temp.undone('F1a2 our standard setup (law/disconnect/examples/disconnect_tariff.tx_standard.yaml)', pg_temp.tar('x', 'a2', 'residential', '{"citation": "Standard setup under 16 TAC 7.45(4) and 7.460; the forecast low and the medical window are the platform''s margin, not the rule''s", "notices": {"kind": "steps", "steps": [{"id": "n1", "notice": "disconnection_notice", "channels": ["mail", "certified_mail", "hand_delivery"], "languages": ["en", "es"], "contents": ["termination_words", "cutoff_date", "where_to_pay", "emergency_relief", "dispute_route"], "wait": {"count": 5, "unit": "working_days"}, "wait_until": "cutoff", "good_for": {"kind": "no_limit"}}]}, "earliest": {"kind": "after_delinquent", "count": 5, "unit": "working_days"}, "closed_days": {"kind": "rule", "staffed_that_day": true, "staffed_next_day": true, "barred_weekdays": []}, "weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "low", "forecast_f": 32, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}}, "medical": {"kind": "rule", "file_within": {"count": 0, "unit": "calendar_days", "from": "cutoff_date"}, "hold": {"days": 20, "from": "receipt", "shorter_by_agreement": true}, "renewals": 0, "plan_required": true, "on_plan_breach": "hold_stands"}, "pledge": {"kind": "rule", "protects": "later_of_billing_period_and_pay_by_date", "short_pledge": "when_made_up_or_accepted"}, "debts": {"codes": ["previous_occupant", "merchandise", "other_service", "guarantor_unwritten", "rate_error_over_six_months", "faulty_meter", "estimated_bill"]}, "stops": {"notice": ["bankruptcy_stay", "medical_hold", "payment_arrangement"], "disconnect_order": ["agency_pledge", "bankruptcy_stay", "dispute", "elderly_due_date_delay", "medical_hold", "non_disconnectable_debt", "notice_sequence_incomplete", "payment_arrangement"], "disconnect_execute": ["agency_pledge", "bankruptcy_stay", "closed_day", "dispute", "elderly_due_date_delay", "medical_hold", "non_disconnectable_debt", "notice_sequence_incomplete", "payment_arrangement", "weather_moratorium"]}, "floor": {"kind": "none"}, "charge": {"kind": "none"}}'));
-- each part, one step looser than the law, and at or past it
SELECT pg_temp.refuses_at('F1b ' || v.why, pg_temp.tar('x', 'a2', 'residential', pg_temp.iou(v.over)), '23514', v.part || ':') FROM (VALUES
  ('4 working days'' notice against 5', 'notices', pg_temp.steps(pg_temp.istep('{"wait": {"count": 4, "unit": "working_days"}}'))),
  ('7 calendar days against 5 working days: they cannot be ranked', 'notices', pg_temp.steps(pg_temp.istep('{"wait": {"count": 7, "unit": "calendar_days"}}'))),
  ('a notice in English only', 'notices', pg_temp.steps(pg_temp.istep('{"languages": ["en"]}'))),
  ('a notice by e-mail as well', 'notices', pg_temp.steps(pg_temp.istep('{"channels": ["mail", "email"]}'))),
  ('a notice without the words Termination Notice', 'notices', pg_temp.steps(pg_temp.istep('{"contents": ["cutoff_date", "where_to_pay", "emergency_relief", "dispute_route"]}'))),
  ('4 working days after delinquency against 5', 'earliest', '{"earliest": {"kind": "after_delinquent", "count": 4, "unit": "working_days"}}'),
  ('5 working days from the due date, a day short of 5 after delinquency (Kyle 2026-12-30)', 'earliest', '{"earliest": {"kind": "after_due", "count": 5, "unit": "working_days"}}'),
  ('6 calendar days after delinquency against 5 working days', 'earliest', '{"earliest": {"kind": "after_delinquent", "count": 6, "unit": "calendar_days"}}'),
  ('a fixed day of the month against 5 working days', 'earliest', '{"earliest": {"kind": "day_of_month", "day": 28}}'),
  ('no earliest day', 'earliest', '{"earliest": {"kind": "none"}}'),
  ('a cut-off the day before the office closes', 'closed_days', '{"closed_days": {"kind": "rule", "staffed_that_day": true, "staffed_next_day": false, "barred_weekdays": [5, 6, 7]}}'),
  ('no freeze protection', 'weather', '{"weather": {"kind": "none"}}'),
  ('protection only when yesterday''s high was 31 or less', 'weather', '{"weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 31, "forecast": "low", "forecast_f": 32, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}}}'),
  ('protection only when the forecast is 31 or less', 'weather', '{"weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "low", "forecast_f": 31, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}}}'),
  ('protection only when the high of the next 36 hours, not 24, is 32 or less', 'weather', '{"weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "high", "forecast_f": 32, "forecast_hours": 36}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}}}'),
  ('protection in winter months only', 'weather', '{"weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "low", "forecast_f": 32, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "window", "from_month": 11, "from_day": 1, "to_month": 3, "to_day": 31}}}'),
  ('no medical hold', 'medical', '{"medical": {"kind": "none"}}'),
  ('a medical hold of 19 days', 'medical', '{"medical": {"kind": "rule", "file_within": {"count": 5, "unit": "working_days", "from": "delinquent_day"}, "hold": {"days": 19, "from": "receipt", "shorter_by_agreement": true}, "renewals": 0, "plan_required": true, "on_plan_breach": "hold_stands"}}'),
  ('4 working days to ask for a medical hold', 'medical', '{"medical": {"kind": "rule", "file_within": {"count": 4, "unit": "working_days", "from": "delinquent_day"}, "hold": {"days": 20, "from": "receipt", "shorter_by_agreement": true}, "renewals": 0, "plan_required": true, "on_plan_breach": "hold_stands"}}'),
  ('… 5 of them from the due date', 'medical', '{"medical": {"kind": "rule", "file_within": {"count": 5, "unit": "working_days", "from": "due_date"}, "hold": {"days": 20, "from": "receipt", "shorter_by_agreement": true}, "renewals": 0, "plan_required": true, "on_plan_breach": "hold_stands"}}'),
  ('… up to the day before the cut-off', 'medical', '{"medical": {"kind": "rule", "file_within": {"count": 1, "unit": "calendar_days", "from": "cutoff_date"}, "hold": {"days": 20, "from": "receipt", "shorter_by_agreement": true}, "renewals": 0, "plan_required": true, "on_plan_breach": "hold_stands"}}'),
  ('a medical hold that ends when its plan is broken', 'medical', '{"medical": {"kind": "rule", "file_within": {"count": 5, "unit": "working_days", "from": "delinquent_day"}, "hold": {"days": 20, "from": "receipt", "shorter_by_agreement": true}, "renewals": 0, "plan_required": true, "on_plan_breach": "hold_ends"}}'),
  ('no pledge protection', 'pledge', '{"pledge": {"kind": "none"}}'),
  ('a pledge good for the billing period alone', 'pledge', '{"pledge": {"kind": "rule", "protects": "billing_period", "short_pledge": "protects"}}'),
  ('a pledge good to its pay-by date alone', 'pledge', '{"pledge": {"kind": "rule", "protects": "pay_by_date", "short_pledge": "protects"}}'),
  ('a short pledge never enough', 'pledge', '{"pledge": {"kind": "rule", "protects": "later_of_billing_period_and_pay_by_date", "short_pledge": "no_protection"}}'),
  ('a cut-off for a faulty meter''s debt', 'debts', '{"debts": {"codes": ["previous_occupant", "merchandise", "other_service", "guarantor_unwritten", "rate_error_over_six_months", "estimated_bill"]}}'),
  ('a notice sent to a customer with a payment plan', 'stops', jsonb_build_object('stops', jsonb_set(pg_temp.iou() -> 'stops', '{notice}', '["bankruptcy_stay", "medical_hold"]'))),
  ('a cut-off on a disputed bill', 'stops', jsonb_build_object('stops', pg_temp.nostop(pg_temp.iou(), 'dispute') -> 'stops'))
) v(why, part, over);
SELECT pg_temp.undone('F1c ' || v.why, pg_temp.tar('x', 'a2', 'residential', pg_temp.iou(v.over::jsonb))) FROM (VALUES
  ('6 working days'' notice', pg_temp.steps(pg_temp.istep('{"wait": {"count": 6, "unit": "working_days"}}'))),
  ('a second notice of the utility''s own', pg_temp.steps(pg_temp.istep(), pg_temp.step('{"id": "n2", "channels": ["email"]}'))),
  ('a notice good for 60 days, where the law sets no limit', pg_temp.steps(pg_temp.istep('{"good_for": {"kind": "days", "days": 60}}'))),
  ('no cut-off on Friday either', '{"closed_days": {"kind": "rule", "staffed_that_day": true, "staffed_next_day": true, "barred_weekdays": [5]}}'),
  ('protection from 35 degrees, on a longer forecast, and a heat advisory', '{"weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 35, "forecast": "low", "forecast_f": 35, "forecast_hours": 36}, "heat": {"kind": "advisory", "days_after": 2}, "season": {"kind": "all_year"}}}'),
  ('the forecast high, as the rule itself reads (Kyle 2026-12-30)', '{"weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "high", "forecast_f": 32, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}}}'),
  ('the low of the next 12 hours: never above the high of 24', '{"weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "low", "forecast_f": 32, "forecast_hours": 12}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}}}'),
  ('6 working days from the due date', '{"earliest": {"kind": "after_due", "count": 6, "unit": "working_days"}}'),
  ('a medical hold asked for until the gas is cut off', '{"medical": {"kind": "rule", "file_within": {"count": 0, "unit": "calendar_days", "from": "cutoff_date"}, "hold": {"days": 20, "from": "receipt", "shorter_by_agreement": true}, "renewals": 0, "plan_required": true, "on_plan_breach": "hold_stands"}}'),
  ('a medical hold of 21 days, no plan asked', '{"medical": {"kind": "rule", "file_within": {"count": 6, "unit": "working_days", "from": "due_date"}, "hold": {"days": 21, "from": "receipt", "shorter_by_agreement": true}, "renewals": 1, "plan_required": false, "on_plan_breach": "hold_stands"}}'),
  ('a part award counts', '{"pledge": {"kind": "rule", "protects": "later_of_billing_period_and_pay_by_date", "short_pledge": "protects"}}'),
  ('no cut-off under $10', '{"floor": {"kind": "amount", "amount": 10}}')
) v(why, over);
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('F1d a city''s nonpayment rule with no notice at all (Ryan 2026-12-23: a city too)', pg_temp.tar('x', 'a1', 'residential', pg_temp.city('{"notices": {"kind": "none"}}')), '23514', '[F1a]');
SELECT pg_temp.refuses_at('F1e … or whose notice does not say how to dispute the bill', pg_temp.tar('x', 'a1', 'residential', pg_temp.city(pg_temp.steps(pg_temp.step('{"contents": ["cutoff_date"]}')))), '23514', '[F1a]');
SELECT pg_temp.refuses_at('F1e2 … nor may it name something a notice cannot say', pg_temp.tar('x', 'a1', 'residential', pg_temp.city(pg_temp.steps(pg_temp.step('{"contents": ["dispute_route", "poem"]}')))), '23514', '/notices/steps/0/contents');
SELECT pg_temp.refuses_at('F1e3 two steps under one name', pg_temp.tar('x', 'a1', 'residential', pg_temp.city(pg_temp.steps(pg_temp.step(), pg_temp.step('{"channels": ["mail"]}')))), '23514', 'component ids must be unique');
SELECT pg_temp.refuses_at('F1f a city collecting a previous occupant''s debt', pg_temp.tar('x', 'a1', 'residential', pg_temp.city('{"debts": {"codes": []}}')), '23514', 'debts:');
SELECT pg_temp.undone('F1f2 a city that cuts nobody off for a late charge alone, its bill paid, can say so', pg_temp.tar('x', 'a1', 'residential', pg_temp.city('{"debts": {"codes": ["previous_occupant", "late_charge_alone"]}}')));
SELECT pg_temp.refuses_at('F1g a city cutting off through a bankruptcy', pg_temp.tar('x', 'a1', 'residential', pg_temp.nostop(pg_temp.city(), 'bankruptcy_stay', 'disconnect_execute')), '23514', 'stops:');
SELECT pg_temp.refuses_at('F1g2 a city cutting off a senior before the delayed due date (Util. Code 182.002 binds a city too)', pg_temp.tar('x', 'a1', 'residential', pg_temp.nostop(pg_temp.city(), 'elderly_due_date_delay')), '23514', 'stops:');
SELECT pg_temp.undone('F1g3 … the delay is for homes: its shops'' rule need not name it', pg_temp.tar('x', 'a1', 'small_commercial', pg_temp.nostop(pg_temp.city(), 'elderly_due_date_delay')));
-- a protection stated, and left out of what stops the act
SELECT pg_temp.refuses_at('F1s a last notice that waits for a next one', pg_temp.tar('x', 'a1', 'other', pg_temp.city(pg_temp.steps(pg_temp.step('{"wait_until": "next_step"}')))), '23514', '[F1e]');
SELECT pg_temp.refuses_at('F1q ' || v.cond || ' left out of what stops ' || v.act, pg_temp.tar('x', 'a1', 'other', pg_temp.nostop(pg_temp.iou('{"floor": {"kind": "amount", "amount": 10}}'), v.cond, v.act)), '23514', v.cond || ' in ' || v.act || ' [F1c]')
  FROM (VALUES ('notice_sequence_incomplete', 'disconnect_order'), ('medical_hold', 'disconnect_order'), ('agency_pledge', 'disconnect_order'), ('non_disconnectable_debt', 'disconnect_order'),
               ('arrears_below_floor', 'disconnect_order'), ('notice_sequence_incomplete', 'disconnect_execute'), ('medical_hold', 'disconnect_execute'), ('agency_pledge', 'disconnect_execute'),
               ('non_disconnectable_debt', 'disconnect_execute'), ('arrears_below_floor', 'disconnect_execute'), ('closed_day', 'disconnect_execute'), ('weather_moratorium', 'disconnect_execute')) v(cond, act);
SELECT pg_temp.refuses_at('F1h a stop that is not a condition', pg_temp.tar('x', 'a1', 'residential', jsonb_set(pg_temp.city(), '{stops,disconnect_execute}', (pg_temp.city() #> '{stops,disconnect_execute}') || '["full_moon"]')), '23514', 'full_moon');
SELECT pg_temp.refuses_at('F1i a governmental customer: no law is known', pg_temp.tar('x', 'a1', 'governmental', pg_temp.city()), 'P0002', 'no law is known');
SELECT pg_temp.refuses_at('F1j a ground whose law has not been read', pg_temp.tar('x', 'a1', 'residential', pg_temp.city(), 'tampering'), 'P0002', 'no law is known');
SELECT pg_temp.refuses_state('F1j2 a ground that does not exist', pg_temp.tar('x', 'a1', 'residential', pg_temp.city(), 'spite'), '23503');
SELECT pg_temp.admits('F1k the city''s own residential rule: 10 calendar days'' notice, no freeze or pledge protection, stated', pg_temp.tar('TA', 'a1', 'residential', pg_temp.city()));
SELECT pg_temp.admits('F1l … its shops'' rule, with a freeze test', pg_temp.tar('TW', 'a1', 'small_commercial', pg_temp.city('{"weather": {"kind": "rule",
  "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "low", "forecast_f": 32, "forecast_hours": 24}, "heat": {"kind": "advisory", "days_after": 2}, "season": {"kind": "all_year"}}}')));
SELECT pg_temp.as_user('b4');
SELECT pg_temp.refuses_at('F1m a district''s rule, however strict: the law on it has not been read', pg_temp.tar('x', 'a4', 'residential', pg_temp.iou()), '23514', 'unverified');
SELECT pg_temp.refuses_at('F1n another utility writes a rule for a1', pg_temp.tar('x', 'a1', 'other', pg_temp.city()), '42501', 'a utility writes its own rows only');
SELECT pg_temp.as_user('b3');
SELECT pg_temp.admits('F1o the investor-owned system''s rule', pg_temp.tar('TI', 'a2', 'residential', pg_temp.iou()));
SELECT pg_temp.ok('F1p a part in a form the comparison cannot read is refused, never waved through',
  array_to_string(public.disconnect_tariff_compare(jsonb_build_object('terms', pg_temp.iou('{"earliest": {"kind": "new_form"}}')),
    jsonb_build_array(jsonb_build_object('id', 'x', 'terms', (SELECT terms FROM public.disconnect_rules WHERE id = pg_temp.law('investor_owned'))))), '; ') ~ 'earliest:');

SELECT pg_temp.ok('F1p2 … nor a law in a form it does not know',
  array_to_string(public.disconnect_tariff_compare(jsonb_build_object('terms', pg_temp.iou()), jsonb_build_array(jsonb_build_object('id', 'x', 'terms', pg_temp.lawdoc('{"earliest": {"kind": "new_form"}}')))), '; ') ~ 'does not know');

-- ============================================================== F2 law in other states' shapes (a district's, for a ground no seeded row takes)
RESET ROLE;
SELECT pg_temp.refuses_at('F1d2 a law row that leaves the whole matter to the utility (a bankruptcy stops a cut-off of any customer)',
  pg_temp.lawrow('x', 'special_district', 'residential', 'tampering', '{"governs": "delegated_to_utility", "citation": "Battery law"}'), '23514', '[F1d]');
SELECT pg_temp.admits('F2a a $25 floor and no cut-off Friday to Sunday (Pennsylvania''s)', pg_temp.lawrow('LP', 'special_district', 'residential', 'rule_violation', pg_temp.lawdoc(
  '{"floor": {"kind": "amount", "amount": 25, "citation": "x"}, "closed_days": {"kind": "rule", "staffed_that_day": true, "staffed_next_day": true, "barred_weekdays": [5, 6, 7], "citation": "x"}}')));
SELECT pg_temp.admits('F2b a forecast-only test at 20 degrees (Illinois'')', pg_temp.lawrow('LI', 'special_district', 'small_commercial', 'rule_violation', pg_temp.lawdoc(
  '{"weather": {"kind": "rule", "cold": {"kind": "forecast_only", "forecast": "low", "forecast_f": 20, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}, "citation": "x"}}')));
SET ROLE tally_app;
SELECT pg_temp.as_user('b4');
SELECT pg_temp.ok('F2i a hold the customer may agree to shorten, where the law lets nobody shorten it, is looser; the other way round is not',
  (SELECT array_to_string(public.disconnect_tariff_compare(jsonb_build_object('terms', pg_temp.iou()), jsonb_build_array(jsonb_build_object('id', 'x', 'terms', pg_temp.lawdoc(jsonb_build_object('medical', m.no))))), '; ') ~ '^medical:'
          AND public.disconnect_tariff_compare(jsonb_build_object('terms', pg_temp.iou(jsonb_build_object('medical', m.no))), jsonb_build_array(jsonb_build_object('id', 'x', 'terms', pg_temp.lawdoc(jsonb_build_object('medical', m.yes))))) = '{}'
     FROM (SELECT pg_temp.iou() -> 'medical' AS yes, jsonb_set(pg_temp.iou() -> 'medical', '{hold,shorter_by_agreement}', 'false') AS no) m));
SELECT pg_temp.ok('F2l days counted from the due date or from delinquency are ranked, one day apart one way; and a forecast low over fewer hours is looser than one over 24',
  (SELECT bool_and((public.disconnect_tariff_compare(jsonb_build_object('terms', t.d), jsonb_build_array(jsonb_build_object('terms', pg_temp.lawdoc(t.l)))) = '{}') = t.fine) FROM (VALUES
     ('{"earliest": {"kind": "after_delinquent", "count": 5, "unit": "working_days"}}'::jsonb, '{"earliest": {"kind": "after_due", "count": 5, "unit": "working_days", "citation": "x"}}'::jsonb, true),
     ('{"earliest": {"kind": "after_due", "count": 5, "unit": "working_days"}}', '{"earliest": {"kind": "after_due", "count": 5, "unit": "working_days", "citation": "x"}}', true),
     ('{"earliest": {"kind": "after_delinquent", "count": 5, "unit": "calendar_days"}}', '{"earliest": {"kind": "after_due", "count": 6, "unit": "calendar_days", "citation": "x"}}', true),
     ('{"earliest": {"kind": "after_delinquent", "count": 4, "unit": "calendar_days"}}', '{"earliest": {"kind": "after_due", "count": 6, "unit": "calendar_days", "citation": "x"}}', false),
     ('{"earliest": {"kind": "after_delinquent", "count": 5, "unit": "working_days"}}', '{"earliest": {"kind": "after_due", "count": 6, "unit": "working_days", "citation": "x"}}', false),
     ('{"earliest": {"kind": "after_due", "count": 0, "unit": "calendar_days"}}', '{"earliest": {"kind": "after_due", "count": 1, "unit": "calendar_days", "citation": "x"}}', false),
     (pg_temp.asks(5, 'calendar_days', 'delinquent_day'), pg_temp.asks(6, 'calendar_days', 'due_date'), true),
     (pg_temp.asks(4, 'calendar_days', 'delinquent_day'), pg_temp.asks(6, 'calendar_days', 'due_date'), false),
     (pg_temp.asks(5, 'working_days', 'delinquent_day'), pg_temp.asks(6, 'working_days', 'due_date'), false),
     ('{"earliest": {"kind": "after_due", "count": 4, "unit": "working_days"}}', '{"earliest": {"kind": "after_due", "count": 5, "unit": "working_days", "citation": "x"}}', false),
     ('{"weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "low", "forecast_f": 32, "forecast_hours": 12}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}}}', '{"weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "low", "forecast_f": 32, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}, "citation": "x"}}', false), ('{"weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "low", "forecast_f": 32, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}}}', '{"weather": {"kind": "rule", "cold": {"kind": "at_or_below", "day_before_high_f": 32, "forecast": "low", "forecast_f": 32, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}, "citation": "x"}}', true)) t(d, l, fine)));
SELECT pg_temp.ok('F2j a wait until the cut-off is looser than the law''s wait until the next notice; the other way round is not',
  (SELECT array_to_string(public.disconnect_tariff_compare(jsonb_build_object('terms', d.cutoff), jsonb_build_array(jsonb_build_object('id', 'x', 'terms', pg_temp.lawdoc(jsonb_build_object('notices', d.next -> 'notices' || '{"kind": "rule"}'))))), '; ') ~ '^notices:.*before the next step'
          AND public.disconnect_tariff_compare(jsonb_build_object('terms', d.next), jsonb_build_array(jsonb_build_object('id', 'x', 'terms', pg_temp.lawdoc(jsonb_build_object('notices', d.cutoff -> 'notices' || '{"kind": "rule"}'))))) = '{}'
     FROM (SELECT pg_temp.steps(pg_temp.step(), pg_temp.step('{"id": "n2"}')) AS cutoff, pg_temp.steps(pg_temp.step('{"wait_until": "next_step"}'), pg_temp.step('{"id": "n2"}')) AS next) d));
SELECT pg_temp.ok('F2k a pledge good for the later of two ends meets a law that names either one; one end does not meet the other',
  (SELECT bool_and((public.disconnect_tariff_compare(jsonb_build_object('terms', jsonb_build_object('pledge', jsonb_build_object('kind', 'rule', 'protects', v.t, 'short_pledge', 'protects'))),
             jsonb_build_array(jsonb_build_object('id', 'x', 'terms', pg_temp.lawdoc(jsonb_build_object('pledge', jsonb_build_object('kind', 'rule', 'protects', v.l, 'short_pledge', 'no_protection', 'citation', 'x')))))) = '{}') = v.meets)
     FROM (VALUES ('later_of_billing_period_and_pay_by_date', 'billing_period', true), ('later_of_billing_period_and_pay_by_date', 'pay_by_date', true), ('billing_period', 'billing_period', true),
                  ('billing_period', 'pay_by_date', false), ('pay_by_date', 'billing_period', false)) v(t, l, meets)));
SELECT pg_temp.refuses_at('F2c a $24 floor against $25', pg_temp.tar('x', 'a4', 'residential', pg_temp.iou('{"floor": {"kind": "amount", "amount": 24}, "closed_days": {"kind": "rule", "staffed_that_day": true, "staffed_next_day": true, "barred_weekdays": [5, 6, 7]}}'), 'rule_violation'), '23514', 'floor:');
SELECT pg_temp.refuses_at('F2d Friday allowed where the law bars it', pg_temp.tar('x', 'a4', 'residential', pg_temp.iou('{"floor": {"kind": "amount", "amount": 25}, "closed_days": {"kind": "rule", "staffed_that_day": true, "staffed_next_day": true, "barred_weekdays": [6, 7]}}'), 'rule_violation'), '23514', 'closed_days:');
SELECT pg_temp.undone('F2e … $25 and the three days is allowed', pg_temp.tar('x', 'a4', 'residential', pg_temp.iou('{"floor": {"kind": "amount", "amount": 25}, "closed_days": {"kind": "rule", "staffed_that_day": true, "staffed_next_day": true, "barred_weekdays": [5, 6, 7]}}'), 'rule_violation'));
SELECT pg_temp.refuses_at('F2f a test that also needs yesterday''s high, where the forecast alone protects', pg_temp.tar('x', 'a4', 'small_commercial', pg_temp.iou(), 'rule_violation'), '23514', 'weather:');
SELECT pg_temp.undone('F2g … forecast alone, at 25, is allowed', pg_temp.tar('x', 'a4', 'small_commercial', pg_temp.iou(
  '{"weather": {"kind": "rule", "cold": {"kind": "forecast_only", "forecast": "low", "forecast_f": 25, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}}}'), 'rule_violation'));
SELECT pg_temp.undone('F2h only nonpayment must have a notice', pg_temp.tar('x', 'a4', 'small_commercial', pg_temp.iou(
  '{"notices": {"kind": "none"}, "weather": {"kind": "rule", "cold": {"kind": "forecast_only", "forecast": "low", "forecast_f": 20, "forecast_hours": 24}, "heat": {"kind": "none"}, "season": {"kind": "all_year"}}}'), 'rule_violation'));

-- ============================================================== N the notice: what it says, the day it names (R4, R3)
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('N1a wording that says what it contains', concat_ws('; ', pg_temp.tpl('TD', 'cutoff', 'disconnection_notice'), pg_temp.ver('VA', 'TD', 1, DATE '2026-01-01'),
  pg_temp.var('VAen', 'VA', 'en'), pg_temp.var('VAes', 'VA', 'es'), pg_temp.contents('VA', '{dispute_route,cutoff_date,where_to_pay}'), pg_temp.approve('VA')));
SELECT pg_temp.admits('N1b … and wording that says less', concat_ws('; ', pg_temp.tpl('TP', 'cutoff_plain', 'disconnection_notice'), pg_temp.ver('VP', 'TP', 1, DATE '2026-01-01'),
  pg_temp.var('VPen', 'VP', 'en'), pg_temp.contents('VP', '{cutoff_date}'), pg_temp.approve('VP')));
SELECT pg_temp.refuses_at('N1c what approved wording says is fixed', pg_temp.contents('VP', '{cutoff_date,dispute_route}'), '23514', '[T2b]');
SELECT pg_temp.refuses_at('N1d wording says only what is in the vocabulary', concat_ws('; ', pg_temp.ver('VQ', 'TP', 2, DATE '2099-01-01'), pg_temp.contents('VQ', '{poem}')), '23514', '[R4]');
SELECT pg_temp.refuses_at('N1e … each once', concat_ws('; ', pg_temp.ver('VQ', 'TP', 2, DATE '2099-01-01'), pg_temp.contents('VQ', '{cutoff_date,cutoff_date}')), '23514', '[R4]');
SELECT pg_temp.admits('N1f a reminder''s and a door hanger''s wording', concat_ws('; ', pg_temp.tpl('TR', 'reminder', 'reminder'), pg_temp.ver('VR', 'TR', 1, DATE '2026-01-01'), pg_temp.var('VRen', 'VR', 'en'),
  pg_temp.contents('VR', '{dispute_route,cutoff_date}'), pg_temp.approve('VR'), pg_temp.tpl('TH', 'door_hanger', 'door_hanger'), pg_temp.ver('VH', 'TH', 1, DATE '2026-01-01'), pg_temp.var('VHen', 'VH', 'en'), pg_temp.approve('VH')));
RESET ROLE;
SELECT pg_temp.backdate(v, 90) FROM unnest(ARRAY['VA', 'VP', 'VR', 'VH']) v;
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
-- The notice decisions, recorded 20 days ago (below), so a notice may be dated days back.
SELECT pg_temp.refuses_at('N2a an eligible notice decision cites its rules too', pg_temp.chk(pg_temp.dec('x', 'notice', 'c1', 'd1', pg_temp.today() - 20, '01')), '23514', '[R1a]');
SELECT pg_temp.admits('N2b the notice decision for bill 01', pg_temp.chk(pg_temp.dec('DN', 'notice', 'c1', 'd1', pg_temp.today() - 20, '01') || '; ' || pg_temp.cite('DN', pg_temp.law('municipal'), pg_temp.id('TA'))));
SELECT pg_temp.admits('N2c … and for the shop''s bill 03 and c1''s other premises', pg_temp.chk(concat_ws('; ',
  pg_temp.dec('DS', 'notice', 'c2', 'd2', pg_temp.today() - 20, '03'), pg_temp.cite('DS', pg_temp.law('municipal', 'small_commercial'), pg_temp.id('TW'), 'small_commercial'),
  pg_temp.dec('D5', 'notice', 'c1', 'd5', pg_temp.today() - 20, '02'), pg_temp.cite('D5', pg_temp.law('municipal'), pg_temp.id('TA')))));
RESET ROLE;
SELECT pg_temp.backdate_dec(v, interval '20 days') FROM unnest(ARRAY['DN', 'DS', 'D5']) v;
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('N3a a cut-off notice with no day named', pg_temp.chk(pg_temp.com('x', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen')), '23514', '[R3a]');
SELECT pg_temp.refuses_at('N3b a named day before the notice was sent', pg_temp.chk(pg_temp.sent('x', 5, pg_temp.today() - 6)), '23514', '[R3b]');
SELECT pg_temp.refuses_at('N3c a named day on a reminder', pg_temp.chk(pg_temp.com('x', 'c1', 'reminder', 'mail', '01', p_var => 'VRen') || '; ' || pg_temp.fact('x', pg_temp.today() + 9)), '23514', '[R3c]');
SELECT pg_temp.admits('N3d the notice sent 12 days ago, naming the day before yesterday', pg_temp.chk(pg_temp.sent('N1', 12, pg_temp.today() - 2)));
SELECT pg_temp.refuses_state('N3e one named day per notice', pg_temp.fact('N1', pg_temp.today()), '23505');
RESET ROLE;
-- An older notice with no day: written past the guards, as the owner alone can.
SELECT pg_temp.refuses_at('N3e2 a day is written with its notice, never later', 'ALTER TABLE public.communications DISABLE TRIGGER USER; '
  || regexp_replace(replace(pg_temp.com('x', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen'), 'is_load)', 'is_load, recorded_at, recorded_by)'), '\)$', format(', now() - interval ''1 day'', %L)', pg_temp.u('b1'))) || '; ' || pg_temp.fact('x', pg_temp.today() + 9), '23514', '[R3e]');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('N3f … never moved', format('UPDATE public.disconnect_notice_facts SET cutoff_date = cutoff_date - 1 WHERE communication_id = %L', pg_temp.id('N1')), '42501', 'disconnect_notice_facts');
SELECT pg_temp.admits('N3g notices that each miss one thing', pg_temp.chk(concat_ws('; ',
  pg_temp.sent('NF', 12, pg_temp.today() + 1),                    -- names tomorrow
  pg_temp.sent('NT', 12, pg_temp.today()),                        -- names today
  pg_temp.sent('N9', 9, pg_temp.today()), pg_temp.sent('N10', 10, pg_temp.today()),
  pg_temp.sent('NP', 12, pg_temp.today(), 'VPen'),                -- wording that does not say how to dispute
  pg_temp.sent('NE', 12, pg_temp.today(), 'VAen', 'email'), pg_temp.sent('NS', 12, pg_temp.today(), 'VAes', 'mail', 'es'),
  pg_temp.com('NR', 'c1', 'reminder', 'mail', '01', p_var => 'VRen', p_sent => now() - interval '12 days'),
  pg_temp.com('NC', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen', p_sha => pg_temp.h('N1'), p_sent => now() - interval '12 days', p_contact => 'f1', p_copies => 'N1'),
  pg_temp.com('N5', 'c1', 'disconnection_notice', 'mail', '02', 'd5', 'D5', 'VAen', p_sent => now() - interval '12 days'), pg_temp.fact('N5', pg_temp.today()),
  pg_temp.com('N5S', 'c1', 'disconnection_notice', 'mail', '02', 'd5', 'D5', 'VAes', 'es', p_sent => now() - interval '12 days'), pg_temp.fact('N5S', pg_temp.today()),
  pg_temp.sent('NQ', 12, pg_temp.today() - 9),                    -- named a day 3 days off, where the rule gives 10
  pg_temp.com('S1', 'c2', 'disconnection_notice', 'mail', '03', 'd2', 'DS', 'VAen', p_sent => now() - interval '12 days'), pg_temp.fact('S1', pg_temp.today()),
  pg_temp.com('S2', 'c2', 'disconnection_notice', 'mail', '03', 'd2', 'DS', 'VAen', p_sent => now() - interval '12 days'), pg_temp.fact('S2', pg_temp.today() - 1))));  -- names yesterday
SELECT pg_temp.refuses_at('N4a gas''s rules on a notice whose bill the premises'' other meter, water, has nothing to do with', pg_temp.chk(pg_temp.dec('x', 'notice', 'c1', 'd5', pg_temp.today(), '02', p_meter => 'e6') || '; '
  || pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA'))), '23514', 'nothing its bill charges for');
SELECT pg_temp.refuses_at('N4b … nor does such a notice pass with nothing cited', pg_temp.chk(pg_temp.dec('x', 'notice', 'c1', 'd5', pg_temp.today(), '02', p_meter => 'e6')), '23514', 'its bill charges for no service');
SELECT pg_temp.undone('N4c … the gas meter''s does', pg_temp.chk(pg_temp.dec('x', 'notice', 'c1', 'd5', pg_temp.today(), '02', p_meter => 'e5') || '; ' || pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA'))));
RESET ROLE;
SAVEPOINT n4d;
-- As the owner alone can: bill 04 is a consolidated bill with a gas line of its own, whose one child, 05, charges gas at d5; 06 charges a fee, and no service.
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('04'), 'B37-I4', pg_temp.u('c1'), NULL, false);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('05'), 'B37-I5', pg_temp.u('c1'), pg_temp.u('d5'), false);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('06'), 'B37-I6', pg_temp.u('c1'), pg_temp.u('d1'), false);
UPDATE public.invoice_line_items SET service_type = 'general' WHERE invoice_id = pg_temp.u('06');
UPDATE public.invoices SET parent_invoice_id = pg_temp.u('04') WHERE id = pg_temp.u('05');
SET LOCAL session_replication_role = replica;
ALTER TABLE public.invoices DISABLE TRIGGER USER;
UPDATE public.invoices SET status = 'sent', first_issued_at = now() - interval '100 days' WHERE id IN (pg_temp.u('04'), pg_temp.u('05'), pg_temp.u('06'));
ALTER TABLE public.invoices ENABLE TRIGGER USER;
SET LOCAL session_replication_role = origin;
SELECT pg_temp.ok('N4d a consolidated bill threatens gas where a child bill charges it, not at the customer''s other premises; a bill for no service, whatever the meters serve',
  (SELECT public.disconnect_services(jsonb_populate_record(x, jsonb_build_object('invoice_id', pg_temp.u('04'), 'location_id', pg_temp.u('d1'), 'evaluation_date', pg_temp.today()))) IS NULL
      AND public.disconnect_services(jsonb_populate_record(x, jsonb_build_object('invoice_id', pg_temp.u('04'), 'location_id', pg_temp.u('d5'), 'evaluation_date', pg_temp.today()))) = '{gas}'
      AND public.disconnect_services(jsonb_populate_record(x, jsonb_build_object('invoice_id', pg_temp.u('06'), 'location_id', pg_temp.u('d1'), 'evaluation_date', pg_temp.today()))) = '{gas}'
     FROM public.collections_decisions x WHERE x.id = pg_temp.id('DN')));
ROLLBACK TO SAVEPOINT n4d;
SELECT pg_temp.undone('N4e a new notice rests on a consolidated bill whose bill for these premises stands', pg_temp.cons('sent', pg_temp.chk(pg_temp.next(pg_temp.dec('DE', 'notice', 'c1', 'd5', pg_temp.today(), '04'), 'DC') || '; ' || pg_temp.cite('DE', pg_temp.law('municipal'), pg_temp.id('TA')))));
SELECT pg_temp.refuses_at('N4f … not where that one was voided', pg_temp.cons('void', pg_temp.chk(pg_temp.next(pg_temp.dec('DE', 'notice', 'c1', 'd5', pg_temp.today(), '04'), 'DC') || '; ' || pg_temp.cite('DE', pg_temp.law('municipal'), pg_temp.id('TA')))), '23514', '[R1e]');
SELECT pg_temp.undone('N4g … a bill here for a fee alone, one for other premises voided: whatever the meters serve', pg_temp.cons('sent', concat_ws('; ', pg_temp.line('05', 'general'), pg_temp.kid('07', 'd1', 'gas', 'void'), pg_temp.svc('{gas,water}'))));
SELECT pg_temp.undone('N4h … a fee alone, the gas bill beside it voided: nothing', pg_temp.cons('void', concat_ws('; ', pg_temp.kid('07', 'd5', 'general', 'sent'), pg_temp.svc(NULL))));
SELECT pg_temp.undone('N4i … a fee alone, at other premises: nothing here', pg_temp.cons('sent', concat_ws('; ', format('RESET ROLE; SET LOCAL session_replication_role = replica; ALTER TABLE public.invoices DISABLE TRIGGER USER; UPDATE public.invoices SET location_id = %L WHERE id = %L; ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin', pg_temp.u('d1'), pg_temp.u('05')),
  pg_temp.line('05', 'general'), pg_temp.svc(NULL))));
SELECT pg_temp.undone('N4j … not yet issued: nothing', pg_temp.cons('draft', pg_temp.svc(NULL)));
SELECT pg_temp.undone('N4k … a draft discarded beside a fee''s bill says nothing', pg_temp.cons('sent', concat_ws('; ', pg_temp.line('05', 'general'), pg_temp.kid('07', 'd5', 'gas', 'void', NULL), pg_temp.svc('{gas,water}'))));
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('N3h a copy names no day of its own', pg_temp.fact('NC', pg_temp.today()), '23514', '[R3c]');

-- ============================================================== D a decision cites its rules (R1)
SELECT pg_temp.undone('D1a the cut-off: the law, the city''s rule, the notice', pg_temp.cut('N1'));
SELECT pg_temp.refuses_at('D1b … without the law', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()), pg_temp.cite('x', NULL, pg_temp.id('TA')), pg_temp.cn('x', 'n1', 'N1'))), '23514', '[R1a]');
SELECT pg_temp.refuses_at('D1c … without the city''s rule', pg_temp.chk(pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()) || '; ' || pg_temp.cite('x', pg_temp.law('municipal'), NULL)), '23514', '[R1b]');
SELECT pg_temp.refuses_at('D1d an order likewise', pg_temp.chk(pg_temp.dec('x', 'disconnect_order', 'c1', 'd1', pg_temp.today())), '23514', '[R1a]');
SELECT pg_temp.refuses_at('D1e the investor-owned systems'' law cited by a city', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()),
  pg_temp.cite('x', pg_temp.law('investor_owned'), pg_temp.id('TA')), pg_temp.cn('x', 'n1', 'N1'))), '23514', '[R1c]');
SELECT pg_temp.refuses_at('D1f the shops'' rows cited as a home''s', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()),
  pg_temp.cite('x', pg_temp.law('municipal', 'small_commercial'), pg_temp.id('TW')), pg_temp.cn('x', 'n1', 'N1'))), '23514', '[R1c]');
SELECT pg_temp.refuses_at('D1g the law of one class with the rule of another', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()),
  pg_temp.cite('x', pg_temp.law('municipal'), NULL), pg_temp.cite('x', NULL, pg_temp.id('TW'), 'small_commercial'), pg_temp.cn('x', 'n1', 'N1'))), '23514', '[R1c]');
SELECT pg_temp.refuses_at('D1h nonpayment''s rows cited for tampering', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()),
  pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA'), p_ground => 'tampering'), pg_temp.cn('x', 'n1', 'N1'))), '23514', '[R1c]');
SELECT pg_temp.refuses_at('D1i a cut-off rule cited by a late fee', pg_temp.chk(replace(pg_temp.dec('x', 'late_fee', 'c1', 'd1', pg_temp.today(), '01', p_outcome => 'unevaluable'), quote_literal(pg_temp.u('d1')), 'NULL')
  || '; ' || pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA'))), '23514', '[R1f]');
SELECT pg_temp.refuses_at('D1j another utility''s rule', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()),
  pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TI')))), '23503', 'collections_decision_rules_disconnect_tariff_fkey');
SELECT pg_temp.refuses_at('D1k both services at the premises, only gas cited', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd5', pg_temp.today()),
  pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x', 'n1', 'N5'))), '23514', '[R1a]');
SELECT pg_temp.undone('D1l … the gas meter alone is cut off under gas''s rules', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd5', pg_temp.today(), p_meter => 'e5'),
  pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x', 'n1', 'N5'))));
SELECT pg_temp.refuses_at('D1l2 … the water meter alone is not', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd5', pg_temp.today(), p_meter => 'e6'),
  pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x', 'n1', 'N5'))), '23514', '[R1e]');
SELECT pg_temp.refuses_at('D1l3 a rule for premises in another state', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()),
  replace(pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), '''TX''', '''OK'''))), '23514', '[R1e]');
SELECT pg_temp.as_user('b7');
SELECT pg_temp.refuses_at('D1m a city with no rule entered cuts nobody off', pg_temp.chk(pg_temp.dec('x', 'disconnect_execute', 'c4', 'd4', pg_temp.today(), p_tenant => 'a3') || '; '
  || pg_temp.cite('x', pg_temp.law('municipal'), NULL, p_tenant => 'a3')), '23514', '[R1b]');
SELECT pg_temp.undone('D1n … its decision says no rule is in force, and needs no citation', pg_temp.chk(pg_temp.dec('x', 'disconnect_execute', 'c4', 'd4', pg_temp.today(), p_tenant => 'a3', p_outcome => 'unevaluable')));
SELECT pg_temp.as_user('b1');

-- … and its notices (R2)
SELECT pg_temp.refuses_at('D2a a cut-off for nonpayment with no notice cited', pg_temp.cut(NULL), '23514', '[R2a]');
SELECT pg_temp.refuses_at('D2a2 … nor an order', pg_temp.cut(NULL, 'disconnect_order'), '23514', '[R2a]');
SELECT pg_temp.refuses_at('D2b ' || v.why, pg_temp.cut(v.com), '23514', v.tag) FROM (VALUES
  ('another customer''s notice', 'S1', '[R2b]'), ('the customer''s notice for other premises', 'N5', '[R2b]'), ('a copy sent to the landlord', 'NC', '[R2c]'), ('a reminder', 'NR', '[R2d]'),
  ('a notice sent by e-mail, where the rule says mail or hand', 'NE', '[R2d]'), ('a notice in Spanish only', 'NS', '[R2e]'), ('a notice that does not say how to dispute the bill', 'NP', '[R2f]'),
  ('a notice sent 9 days ago, where the rule is 10', 'N9', '[R2g]')) v(why, com, tag);
SELECT pg_temp.undone('D2c … sent 10 days ago is enough', pg_temp.cut('N10'));
SELECT pg_temp.undone('D2c2 the English notice stands with a Spanish one beside it', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()),
  pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x', 'n1', 'N1'), pg_temp.cn('x', 'n1', 'NS'))));
SELECT pg_temp.refuses_at('D2d a step the rule does not have', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()),
  pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x', 'n1', 'N1'), pg_temp.cn('x', 'n7', 'N10'))), '23514', 'has no step n7');
SELECT pg_temp.refuses_at('D2e a decision for a day before the notice went out', pg_temp.cut('N9', 'disconnect_order', 'TA', pg_temp.today() - 10), '23514', '[R2h]');
SELECT pg_temp.refuses_at('D2f a notice that names tomorrow', pg_temp.cut('NF'), '23514', '[R3d]');
SELECT pg_temp.undone('D2g … names today', pg_temp.cut('NT'));
SELECT pg_temp.undone('D2h … the order may be written the day before the day named', pg_temp.cut('NF', 'disconnect_order'));
SELECT pg_temp.refuses_at('D2i a notice cited by a late fee', pg_temp.chk(replace(pg_temp.dec('x', 'late_fee', 'c1', 'd1', pg_temp.today(), '01', p_outcome => 'unevaluable'), quote_literal(pg_temp.u('d1')), 'NULL')
  || '; ' || pg_temp.cn('x', 'n1', 'N1')), '23514', '[R2j]');
SELECT pg_temp.refuses_at('D2k a citation is never edited', 'UPDATE public.collections_decision_notices SET step_id = ''n2''', '42501', 'collections_decision_notices');
-- a rule of two notices (class 'other', which has no rule of its own yet)
SELECT pg_temp.refuses_at('D2l one sending does not serve as two steps', pg_temp.two(2, 'N1', 'N1'), '23514', '[R2k]');
SELECT pg_temp.refuses_at('D2m … nor is the second left out', pg_temp.two(2, 'N1', NULL), '23514', '[R2a]');
SELECT pg_temp.undone('D2n … two sendings do, the second 2 days after the first, where the first waits 2', pg_temp.two(2, 'N1', 'N10'));
SELECT pg_temp.refuses_at('D2n2 … not where it waits 3', pg_temp.two(3, 'N1', 'N10'), '23514', '[R2k]');
SELECT pg_temp.refuses_at('D2n3 … nor the second before the first', pg_temp.two(1, 'N10', 'N1'), '23514', '[R2k]');
SELECT pg_temp.undone('D2n4 where both wait for the cut-off (CPS''s shape), both sent at least 10 days before it, 2 days apart', pg_temp.two(10, 'N1', 'N10', 'cutoff'));
SELECT pg_temp.refuses_at('D2n5 … still in order', pg_temp.two(10, 'N10', 'N1', 'cutoff'), '23514', 'which comes first');
SELECT pg_temp.refuses_at('D2n6 … and still one sending to a step', pg_temp.two(10, 'N1', 'N1', 'cutoff'), '23514', 'one sending is one step');
SELECT pg_temp.refuses_at('D2n7 the days before the next step run from this one''s last sending', concat_ws('; ', pg_temp.chk(pg_temp.sent('N14', 14, pg_temp.today())),
  pg_temp.oth(pg_temp.steps(pg_temp.step('{"wait_until": "next_step", "wait": {"count": 3, "unit": "calendar_days"}}'), pg_temp.step('{"id": "n2"}')),
  concat_ws('; ', pg_temp.cn('x', 'n1', 'N14'), pg_temp.cn('x', 'n1', 'N1'), pg_temp.cn('x', 'n2', 'N10')))), '23514', 'before the next');
SELECT pg_temp.refuses_at('D2n10 … nor may it go out between the first step''s two sendings', concat_ws('; ', pg_temp.chk(pg_temp.sent('N14', 14, pg_temp.today())),
  pg_temp.oth(pg_temp.steps(pg_temp.step(), pg_temp.step('{"id": "n2"}')), concat_ws('; ', pg_temp.cn('x', 'n1', 'N14'), pg_temp.cn('x', 'n1', 'N10'), pg_temp.cn('x', 'n2', 'N1')))), '23514', 'which comes first');
SELECT pg_temp.refuses_at('D2n13 … counted to the next step''s first sending, not its last', concat_ws('; ', pg_temp.chk(concat_ws('; ', pg_temp.sent('N16', 16, pg_temp.today()), pg_temp.sent('N14', 14, pg_temp.today()))),
  pg_temp.oth(pg_temp.steps(pg_temp.step('{"wait": {"count": 3, "unit": "calendar_days"}, "wait_until": "next_step"}'), pg_temp.step('{"id": "n2"}')), concat_ws('; ', pg_temp.cn('x', 'n1', 'N16'), pg_temp.cn('x', 'n2', 'N14'), pg_temp.cn('x', 'n2', 'N1')))), '23514', 'before the next');
SELECT pg_temp.refuses_at('D2n8 a first notice at noon, the second 2 days on, where it waits 3', pg_temp.pair(date_trunc('day', now()) - interval '15 days' + interval '18 hours', date_trunc('day', now()) - interval '13 days' + interval '18 hours'), '23514', 'before the next');
SELECT pg_temp.undone('D2n9 … the first at 7 p.m. in Texas the evening before, already the next day in UTC: 3 days there', pg_temp.pair(date_trunc('day', now()) - interval '15 days' + interval '1 hour', date_trunc('day', now()) - interval '13 days' + interval '18 hours'));
SELECT pg_temp.refuses_at('D2n11 … not both at 7 p.m., 2 evenings apart', pg_temp.pair(date_trunc('day', now()) - interval '15 days' + interval '1 hour', date_trunc('day', now()) - interval '13 days' + interval '1 hour'), '23514', 'before the next');
SELECT pg_temp.undone('D2n12 … 3 evenings apart', pg_temp.pair(date_trunc('day', now()) - interval '16 days' + interval '1 hour', date_trunc('day', now()) - interval '13 days' + interval '1 hour'));
SELECT pg_temp.refuses_at('D2n14 … the first at noon, the second at 7 p.m. 2 days on, already the third in UTC', pg_temp.pair(date_trunc('day', now()) - interval '16 days' + interval '18 hours', date_trunc('day', now()) - interval '13 days' + interval '1 hour'), '23514', 'before the next');
SELECT pg_temp.undone('D2n15 … the first at 11:30 p.m. in the East in summer, the second at 0:30 a.m., 3 dates on', pg_temp.pair(date_trunc('day', now()) - interval '15 days' + interval '3 hours 30 minutes', date_trunc('day', now()) - interval '13 days' + interval '4 hours 30 minutes'));
SELECT pg_temp.undone('D2n16 … at 11:30 p.m. in Hawaii and 0:30 a.m., 3 dates on', pg_temp.pair(date_trunc('day', now()) - interval '15 days' + interval '9 hours 30 minutes', date_trunc('day', now()) - interval '13 days' + interval '10 hours 30 minutes'));
SELECT pg_temp.ok('D2n17 … at 11:30 p.m. in Chicago and 0:15 a.m., 3 dates on, the clocks gone forward between', public.disconnect_notice_days('2026-03-07 05:30+00', '2026-03-09 05:15+00') = 3);
SELECT pg_temp.ok('D2n18 … the same hours a week later: 2 dates', public.disconnect_notice_days('2026-03-14 05:30+00', '2026-03-16 05:15+00') = 2);
SELECT pg_temp.refuses_at('D2n19 … and the refusal says how many', pg_temp.pair(date_trunc('day', now()) - interval '16 days' + interval '18 hours', date_trunc('day', now()) - interval '13 days' + interval '1 hour'), '23514', 'went out 2 days after');
-- which notices serve at all
SELECT pg_temp.refuses_at('D2o a notice that named a day 3 days off, where its rule gave 10: 12 days have passed since, and it still warned of nothing', pg_temp.cut('NQ'), '23514', '[R3f]');
SELECT pg_temp.refuses_at('D2o2 … nor may an order rest on it', pg_temp.cut('NQ', 'disconnect_order'), '23514', '[R3f]');
-- NB names a day 3 days off unless it says otherwise; the rule changes after it, or before
SELECT pg_temp.refuses_at('D2o3 … nor once the rule calls its step something else', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step('{"id": "cutoff"}')), 'cutoff'), '23514', 'at least 10 days');
SELECT pg_temp.refuses_at('D2o4 … nor where the old rule gave that name to a door hanger', pg_temp.ren(pg_temp.steps(
  pg_temp.step('{"notice": "door_hanger", "channels": ["door_hanger"], "contents": [], "wait": {"count": 1, "unit": "calendar_days"}}'), pg_temp.step('{"id": "n2"}')), pg_temp.steps(pg_temp.step()), 'n1'), '23514', 'at least 10 days');
SELECT pg_temp.refuses_at('D2o5 … nor by the shorter of the old rule''s two waits', pg_temp.ren(pg_temp.steps(pg_temp.step('{"id": "first"}'), pg_temp.step('{"id": "final", "wait": {"count": 3, "unit": "calendar_days"}}')), pg_temp.steps(pg_temp.step()), 'n1'), '23514', 'at least 10 days');
SELECT pg_temp.undone('D2o6 … though a step that kept its name keeps its own wait', pg_temp.ren(pg_temp.steps(pg_temp.step('{"id": "first"}'), pg_temp.step('{"id": "final", "wait": {"count": 3, "unit": "calendar_days"}}')),
  pg_temp.steps(pg_temp.step('{"id": "final", "wait": {"count": 3, "unit": "calendar_days"}}')), 'final'));
SELECT pg_temp.refuses_at('D2o7 decided under 5 days, sent 6 before the day it names, after the rule became 10', pg_temp.ren(pg_temp.steps(pg_temp.step('{"wait": {"count": 5, "unit": "calendar_days"}}')), pg_temp.steps(pg_temp.step()), 'n1', 6, 15, 15), '23514', 'at least 10 days');
SELECT pg_temp.undone('D2o8 … decided under 10, sent after the rule became 5', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step('{"wait": {"count": 5, "unit": "calendar_days"}}')), 'n1', 6, 15, 15));
SELECT pg_temp.refuses_at('D2o9 … sent on a day the city had no rule', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 1, 15, 3), '23514', 'had no rule for such a notice');
SELECT pg_temp.refuses_at('D2o10 a day 9 days off, sent at noon', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 3), '23514', '[R3f]');
SELECT pg_temp.undone('D2o11 … sent at 7 p.m. in Texas, already the next day in UTC: the 10th day there', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 3, p_at => date_trunc('day', now()) - interval '12 days' + interval '1 hour'));
SELECT pg_temp.undone('D2o12 … to the last minute it is still that day in Hawaii', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 3, p_at => date_trunc('day', now()) - interval '12 days' + interval '9 hours 59 minutes'));
SELECT pg_temp.refuses_at('D2o13 … and not a minute more', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 3, p_at => date_trunc('day', now()) - interval '12 days' + interval '10 hours'), '23514', '[R3f]');
SELECT pg_temp.refuses_at('D2o14 the rule goes from 10 days to 5 that night: 5 days from the evening before is short by both', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step('{"wait": {"count": 5, "unit": "calendar_days"}}')), 'n1', 8, 12, 12, date_trunc('day', now()) - interval '12 days' + interval '1 hour'), '23514', '[R3f]');
SELECT pg_temp.undone('D2o15 … from 5 to 10: enough by the rule of that evening', pg_temp.ren(pg_temp.steps(pg_temp.step('{"wait": {"count": 5, "unit": "calendar_days"}}')), pg_temp.steps(pg_temp.step()), 'n1', 8, 12, 12, date_trunc('day', now()) - interval '12 days' + interval '1 hour'));
SELECT pg_temp.undone('D2o16 a rule for another ground, of 20 days, does not measure it', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 1, p_then => concat_ws('; ', 'RESET ROLE', pg_temp.lawrow('LR', 'municipal', 'other', 'rule_violation', pg_temp.lawdoc()), 'SET LOCAL ROLE tally_app',
  pg_temp.tar('TG', 'a1', 'other', pg_temp.city(pg_temp.steps(pg_temp.step('{"wait": {"count": 20, "unit": "calendar_days"}}'))), 'rule_violation'))));
RESET ROLE;
SELECT pg_temp.refuses_at('D2p a notice of a bill since ' || v.st, format('SET LOCAL session_replication_role = replica; ALTER TABLE public.invoices DISABLE TRIGGER USER; UPDATE public.invoices SET status = %L WHERE id = %L;
  ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin; SET LOCAL ROLE tally_app; ', v.st, pg_temp.u('01')) || pg_temp.cut('N1'), '23514', '[R2l]') FROM (VALUES ('paid'), ('void')) v(st);
SELECT pg_temp.undone('D2p2 a consolidated bill''s notice, the bill inside it for these premises still owed', pg_temp.cons('sent', pg_temp.cutk()));
SELECT pg_temp.refuses_at('D2p3 … that one since ' || v.st, pg_temp.cons(v.st, pg_temp.cutk()), '23514', '[R2l]') FROM (VALUES ('paid'), ('void')) v(st);
SELECT pg_temp.refuses_at('D2p5 … the gas bill voided, a water bill beside it still owed', pg_temp.cons('void', concat_ws('; ', pg_temp.kid('07', 'd5', 'water', 'sent'), pg_temp.cutk())), '23514', '[R2l]');
SELECT pg_temp.refuses_at('D2p6 … the gas bill paid, the water bill still owed', pg_temp.cons('paid', concat_ws('; ', pg_temp.kid('07', 'd5', 'water', 'sent'), pg_temp.cutk())), '23514', '[R2l]');
SELECT pg_temp.refuses_at('D2p7 … voided and issued again since the notice: the new one has had none', pg_temp.cons('void', concat_ws('; ', pg_temp.kid('07', 'd5', 'gas', 'sent', '1 day'), pg_temp.cutk())), '23514', '[R2l]');
SELECT pg_temp.undone('D2p8 … voided, another gas bill the notice was also about still owed', pg_temp.cons('void', concat_ws('; ', pg_temp.kid('07', 'd5', 'gas', 'sent'), pg_temp.cutk())));
SELECT pg_temp.refuses_at('D2p9 … voided, gas owed at other premises', pg_temp.cons('void', concat_ws('; ', pg_temp.kid('07', 'd1', 'gas', 'sent'), pg_temp.cutk())), '23514', '[R2l]');
SELECT pg_temp.refuses_at('D2p10 … voided, the next one not yet issued', pg_temp.cons('void', concat_ws('; ', pg_temp.kid('07', 'd5', 'gas', 'draft'), pg_temp.cutk())), '23514', '[R2l]');
SELECT pg_temp.refuses_at('D2p11 … voided, a fee still owed', pg_temp.cons('void', concat_ws('; ', pg_temp.kid('07', 'd5', 'general', 'sent'), pg_temp.cutk())), '23514', '[R2l]');
SELECT pg_temp.undone('D2p12 … its one bill here for a fee alone, still owed', pg_temp.cons('sent', concat_ws('; ', pg_temp.line('05', 'general'), pg_temp.cutk())));
SELECT pg_temp.undone('D2p21 … and a gas bill beside it not yet issued', pg_temp.cons('sent', concat_ws('; ', pg_temp.line('05', 'general'), pg_temp.kid('07', 'd5', 'gas', 'draft'), pg_temp.cutk())));
SELECT pg_temp.undone('D2p33 … a bill inside it brought over with no day of issue: long ago', pg_temp.cons('sent', concat_ws('; ', 'RESET ROLE; SET LOCAL session_replication_role = replica; ALTER TABLE public.invoices DISABLE TRIGGER USER',
  format('UPDATE public.invoices SET first_issued_at = NULL WHERE id = %L', pg_temp.u('05')), 'ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin; SET LOCAL ROLE tally_app', pg_temp.cutk())));
SELECT pg_temp.undone('D2p46 a fee''s notice beside a gas draft discarded', pg_temp.cons('sent', concat_ws('; ', pg_temp.line('05', 'general'), pg_temp.kid('07', 'd5', 'gas', 'void', NULL), pg_temp.cutk())));
SELECT pg_temp.undone('D2p47 … beside a gas bill issued since', pg_temp.cons('sent', concat_ws('; ', pg_temp.line('05', 'general'), pg_temp.kid('07', 'd5', 'gas', 'sent', '5 days'), pg_temp.cutk())));
SELECT pg_temp.refuses_at('D2p48 … not beside a paid gas bill with no day of issue', pg_temp.cons('sent', concat_ws('; ', pg_temp.line('05', 'general'), pg_temp.kid('07', 'd5', 'gas', 'paid'), pg_temp.noday('07'), pg_temp.cutk())), '23514', '[R2l]');
SELECT pg_temp.refuses_at('D2p13 an agency''s payment returned after the notice went out: the customer is told again (Kyle 2026-12-02)', pg_temp.bounced('1 day') || '; ' || pg_temp.cut('N1'), '23514', '[R2o]');
SELECT pg_temp.refuses_at('D2p14 … one meant for its bill', pg_temp.bounced('1 day', p_bill => '01') || '; ' || pg_temp.cut('N1'), '23514', '[R2o]');
SELECT pg_temp.refuses_at('D2p15 … or for a bill inside it', pg_temp.cons('sent', pg_temp.bounced('1 day', p_bill => '05') || '; ' || pg_temp.cutk()), '23514', '[R2o]');
SELECT pg_temp.undone('D2p16 … not one meant for another bill', pg_temp.bounced('1 day', p_bill => '02') || '; ' || pg_temp.cut('N1'));
SELECT pg_temp.undone('D2p17 … nor one returned before the notice went out', pg_temp.bounced('40 days') || '; ' || pg_temp.cut('N1'));
SELECT pg_temp.undone('D2p18 … nor the customer''s own', pg_temp.bounced('1 day', 'customer') || '; ' || pg_temp.cut('N1'));
SELECT pg_temp.undone('D2p19 … nor one the utility itself took back', pg_temp.bounced('1 day', p_status => 'reversed') || '; ' || pg_temp.cut('N1'));
SELECT pg_temp.refuses_at('D2p22 … returned on the ledger, the payment still posted', pg_temp.cash(20) || '; ' || pg_temp.cut('N1'), '23514', '[R2o]');
SELECT pg_temp.refuses_at('D2p23 … or part of it', pg_temp.cash(10) || '; ' || pg_temp.cut('N1'), '23514', '[R2o]');
SELECT pg_temp.undone('D2p24 … not one that stands', pg_temp.cash(0) || '; ' || pg_temp.cut('N1'));
SELECT pg_temp.undone('D2p35 … nor one whose return was a mistake, undone on the ledger', concat_ws('; ', pg_temp.cash(20),
  format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
    VALUES (%L, %L, %L, %L, 'adjustment', 'the bank had not returned it', -20, 'payment', %L, %L, 'keyed in error')$q$, pg_temp.id('PCU'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today(), pg_temp.id('PC'), pg_temp.id('PCR')), pg_temp.cut('N1')));
SELECT pg_temp.refuses_at('D2p36 … undone in part', concat_ws('; ', pg_temp.cash(20), pg_temp.undo(10), pg_temp.cut('N1')), '23514', '[R2o]');
SELECT pg_temp.undone('D2p37 … returned on the ledger before the notice went out', concat_ws('; ', pg_temp.cash(20), pg_temp.aged('40 days'), pg_temp.cut('N1')));
SELECT pg_temp.undone('D2p38 … and the payment ended for it since', concat_ws('; ', pg_temp.cash(20, 'nsf'), pg_temp.aged('40 days'), pg_temp.cut('N1')));
SELECT pg_temp.undone('D2p39 … nor the utility''s own correction on the ledger', replace(pg_temp.cash(20), '''nsf''', '''adjustment''') || '; ' || pg_temp.cut('N1'));
SELECT pg_temp.refuses_at('D2p40 … one meant for a fee''s bill inside the notice''s', pg_temp.cons('sent', concat_ws('; ', pg_temp.kid('07', 'd5', 'general', 'sent'), pg_temp.bounced('1 day', p_bill => '07'), pg_temp.cutk())), '23514', '[R2o]');
SELECT pg_temp.refuses_at('D2p41 … or for a fee''s line of its bill', concat_ws('; ', replace(pg_temp.waterline(), '''water''', '''general'''), pg_temp.cash(20, p_bill => '01', p_line => pg_temp.id('LW')), pg_temp.cut('N1')), '23514', '[R2o]');
SELECT pg_temp.undone('D2p42 a notice of a corrected bill serves', pg_temp.rebilled(NULL));
SELECT pg_temp.refuses_at('D2p43 … not once an agency''s payment meant for the bill it corrects is returned', pg_temp.rebilled(pg_temp.bounced('1 day', p_bill => '7a')), '23514', '[R2o]');
SELECT pg_temp.refuses_at('D2p44 … the same of a bill inside a consolidated one', pg_temp.cons('sent', concat_ws('; ', pg_temp.corrects('05', '7a'), pg_temp.bounced('1 day', p_bill => '7a'), pg_temp.cutk())), '23514', '[R2o]');
SELECT pg_temp.refuses_at('D2p45 … and of the one around it', pg_temp.inner5(pg_temp.corrects('04', '7a') || '; ' || pg_temp.bounced('1 day', p_bill => '7a')), '23514', '[R2o]');
SELECT pg_temp.refuses_at('D2p49 … nor after a bill corrected twice, for the first of them', pg_temp.rebilled(pg_temp.corrects('7a', '7c') || '; ' || pg_temp.bounced('1 day', p_bill => '7c')), '23514', '[R2o]');
SELECT pg_temp.refuses_at('D2p50 an agency''s payment returned as the application records it: on the ledger, and ended as returned', pg_temp.cash(20, 'nsf') || '; ' || pg_temp.cut('N1'), '23514', '[R2o]');
SELECT pg_temp.refuses_at('D2p51 … in two halves, one before the notice and one after', concat_ws('; ', pg_temp.cash(10), pg_temp.aged('40 days'),
  format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
    VALUES (%L, %L, %L, %L, 'nsf', 'returned', 10, 'payment', %L, %L, 'returned by the bank')$q$, pg_temp.id('PCS'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today(), pg_temp.id('PC'), pg_temp.id('PCL')), pg_temp.cut('N1')), '23514', '[R2o]');
SELECT pg_temp.refuses_at('D2p52 … half before, the rest reversed with the bank''s code after', concat_ws('; ', pg_temp.cash(10), pg_temp.aged('40 days'),
  format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
    VALUES (%L, %L, %L, %L, 'adjustment', 'returned', 10, 'payment', %L, %L, 'returned by the bank')$q$, pg_temp.id('PCS'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today(), pg_temp.id('PC'), pg_temp.id('PCL')),
  format('UPDATE public.payments SET status = ''reversed'', return_code = ''R01'', status_cause_id = %L WHERE id = %L', pg_temp.id('PCS'), pg_temp.id('PC')), pg_temp.cut('N1')), '23514', '[R2o]');
SELECT pg_temp.undone('D2r1 a notice under a rule by which a medical hold or a plan stops a notice, the customer with neither', concat_ws('; ', pg_temp.stopped('["bankruptcy_stay", "medical_hold"]')));
SELECT pg_temp.refuses_at('D2r2 … a medical hold granted since it went out (Kyle 2026-12-30)', concat_ws('; ', pg_temp.granted(), pg_temp.stopped('["bankruptcy_stay", "medical_hold"]')), '23514', '[R2p]');
SELECT pg_temp.undone('D2r3 … where the rule has a hold stop no notice', concat_ws('; ', pg_temp.granted(), pg_temp.stopped('["bankruptcy_stay", "payment_arrangement"]')));
SELECT pg_temp.refuses_at('D2r4 … a payment plan entered since', concat_ws('; ', pg_temp.planned(), pg_temp.stopped('["bankruptcy_stay", "payment_arrangement"]')), '23514', '[R2p]');
SELECT pg_temp.undone('D2r5 … where the rule has a plan stop no notice', concat_ws('; ', pg_temp.planned(), pg_temp.stopped('["bankruptcy_stay", "medical_hold"]')));
SELECT pg_temp.refuses_at('D2r6 … a hold granted before it went out, and ended since', concat_ws('; ', pg_temp.granted(), pg_temp.past('60 days', '1 hour'), pg_temp.stopped('["bankruptcy_stay", "medical_hold"]')), '23514', '[R2p]');
SELECT pg_temp.undone('D2r7 … ended before it went out', concat_ws('; ', pg_temp.granted(), pg_temp.past('60 days', '40 days'), pg_temp.stopped('["bankruptcy_stay", "medical_hold"]')));
SELECT pg_temp.undone('D2r8 … whose last day had passed when it went out, though nobody had recorded its end', concat_ws('; ', pg_temp.granted(), pg_temp.past('60 days', NULL, pg_temp.today() - 40), pg_temp.stopped('["bankruptcy_stay", "medical_hold"]')));
SELECT pg_temp.refuses_at('D2r9 … not so a plan, which stands until its end is recorded', concat_ws('; ', pg_temp.planned(), pg_temp.past('60 days', NULL, pg_temp.today() - 40), pg_temp.stopped('["bankruptcy_stay", "payment_arrangement"]')), '23514', '[R2p]');
SELECT pg_temp.refuses_at('D2r10 … a notice sent on the evening of a hold''s last day', concat_ws('; ', pg_temp.chk(pg_temp.com('CE', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen', p_sent => date_trunc('day', now()) - interval '12 days' + interval '3 hours') || '; ' || pg_temp.fact('CE', pg_temp.today())), pg_temp.granted(), pg_temp.past('60 days', NULL, pg_temp.today() - 13), pg_temp.stopped('["bankruptcy_stay", "medical_hold"]', 'CE')), '23514', '[R2p]');
SELECT pg_temp.undone('D2r11 … not one sent at noon the day after', concat_ws('; ', pg_temp.chk(pg_temp.com('CE', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen', p_sent => date_trunc('day', now()) - interval '12 days' + interval '18 hours') || '; ' || pg_temp.fact('CE', pg_temp.today())), pg_temp.granted(), pg_temp.past('60 days', NULL, pg_temp.today() - 13), pg_temp.stopped('["bankruptcy_stay", "medical_hold"]', 'CE')));
SELECT pg_temp.refuses_at('D2r12 … a bankruptcy since', concat_ws('; ', pg_temp.planned('bankruptcy_automatic_stay'), pg_temp.stopped('["bankruptcy_stay", "dispute"]')), '23514', '[R2p]');
SELECT pg_temp.refuses_at('D2r13 … a military deployment since', concat_ws('; ', pg_temp.planned('military_deployment_scra'), pg_temp.stopped('["bankruptcy_stay", "military_scra"]')), '23514', '[R2p]');
SELECT pg_temp.refuses_at('D2r14 … a regulator''s moratorium since', concat_ws('; ', pg_temp.planned('regulatory_moratorium'), pg_temp.stopped('["bankruptcy_stay", "regulatory_moratorium"]')), '23514', '[R2p]');
SELECT pg_temp.undone('D2r15 … a bankruptcy already open when it went out: the core''s to weigh (11 U.S.C. 366)', concat_ws('; ', pg_temp.planned('bankruptcy_automatic_stay'), pg_temp.past('60 days'), pg_temp.stopped('["bankruptcy_stay", "dispute"]')));
SELECT pg_temp.refuses_at('D2r16 … not so a moratorium open since before it', concat_ws('; ', pg_temp.planned('regulatory_moratorium'), pg_temp.past('60 days'), pg_temp.stopped('["bankruptcy_stay", "regulatory_moratorium"]')), '23514', '[R2p]');
-- BEGIN CODEX R10 CONTROLS
RESET ROLE;
-- Place activation at an exact offset from N1, avoiding time-of-day assumptions.
CREATE FUNCTION pg_temp.r10_activation(p_delta interval) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT format($q$RESET ROLE;
    UPDATE public.customer_program_enrollment_events
       SET recorded_at = (SELECT sent_at FROM public.communications WHERE id = %1$L) + %2$L::interval
     WHERE enrollment_id = %3$L AND to_status = 'active';
    SET LOCAL ROLE tally_app$q$, pg_temp.id('N1'), p_delta, pg_temp.id('EM'))
$f$;
SET LOCAL ROLE tally_app;
SELECT pg_temp.undone('R10-BEFORE bankruptcy activation one microsecond before sending', concat_ws('; ', pg_temp.planned('bankruptcy_automatic_stay'), pg_temp.r10_activation('-1 microsecond'), pg_temp.stopped('["bankruptcy_stay"]')));
SELECT pg_temp.undone('R10-EQUAL bankruptcy activation exactly at sending', concat_ws('; ', pg_temp.planned('bankruptcy_automatic_stay'), pg_temp.r10_activation('0 seconds'), pg_temp.stopped('["bankruptcy_stay"]')));
SELECT pg_temp.refuses_at('R10-AFTER bankruptcy activation one microsecond after sending', concat_ws('; ', pg_temp.planned('bankruptcy_automatic_stay'), pg_temp.r10_activation('1 microsecond'), pg_temp.stopped('["bankruptcy_stay"]')), '23514', '[R2p]');
SELECT pg_temp.undone('R10-OLD-END-AFTER bankruptcy opened before notice, ended since', concat_ws('; ', pg_temp.planned('bankruptcy_automatic_stay'), pg_temp.past('60 days', '1 hour'), pg_temp.stopped('["bankruptcy_stay"]')));
SELECT pg_temp.undone('R10-OLD-END-BEFORE bankruptcy ended before notice', concat_ws('; ', pg_temp.planned('bankruptcy_automatic_stay'), pg_temp.past('60 days', '40 days'), pg_temp.stopped('["bankruptcy_stay"]')));
SELECT pg_temp.refuses_at('R10-NEW-END-AFTER bankruptcy opened and ended since notice', concat_ws('; ', pg_temp.planned('bankruptcy_automatic_stay'), pg_temp.past('2 days', '1 hour'), pg_temp.stopped('["bankruptcy_stay"]')), '23514', '[R2p]');
SELECT pg_temp.refuses_at('R10-PLAN-OLD old active plan still spends notice', concat_ws('; ', pg_temp.planned(), pg_temp.past('60 days'), pg_temp.stopped('["bankruptcy_stay", "payment_arrangement"]')), '23514', '[R2p]');
SELECT pg_temp.refuses_at('R10-MILITARY-OLD old listed deployment still spends notice', concat_ws('; ', pg_temp.planned('military_deployment_scra'), pg_temp.past('60 days'), pg_temp.stopped('["bankruptcy_stay", "military_scra"]')), '23514', '[R2p]');
SELECT pg_temp.refuses_at('R10-MORATORIUM-EQUAL equal-time listed moratorium still spends notice', concat_ws('; ', pg_temp.planned('regulatory_moratorium'), pg_temp.r10_activation('0 seconds'), pg_temp.stopped('["bankruptcy_stay", "regulatory_moratorium"]')), '23514', '[R2p]');
SELECT pg_temp.undone('R10-MILITARY-UNLISTED unlisted deployment does not spend notice', concat_ws('; ', pg_temp.planned('military_deployment_scra'), pg_temp.stopped('["bankruptcy_stay"]')));
SELECT pg_temp.undone('R10-MORATORIUM-UNLISTED unlisted moratorium does not spend notice', concat_ws('; ', pg_temp.planned('regulatory_moratorium'), pg_temp.stopped('["bankruptcy_stay"]')));
-- END CODEX R10 CONTROLS

SELECT pg_temp.refuses_at('D2s1 a notice that came back undelivered (Kyle 2026-12-30)', pg_temp.out('EO', 'N1', 'returned', 'undeliverable') || '; ' || pg_temp.cut('N1'), '23514', '[R2q]');
SELECT pg_temp.refuses_at('D2s2 … or bounced', pg_temp.out('EO', 'N1', 'bounced') || '; ' || pg_temp.cut('N1'), '23514', '[R2q]');
SELECT pg_temp.undone('D2s3 … not one known to be delivered', pg_temp.out('EO', 'N1', 'delivered') || '; ' || pg_temp.cut('N1'));
SELECT pg_temp.undone('D2s4 … nor one whose fellow came back', pg_temp.out('EO', 'N9', 'returned', 'moved') || '; ' || pg_temp.cut('N1'));
SELECT pg_temp.refuses_at('D2p25 … nor one ended as reversed with the bank''s code', pg_temp.cash(20, 'reversed', p_code => 'R01') || '; ' || pg_temp.cut('N1'), '23514', '[R2o]');
SELECT pg_temp.undone('D2p26 … a refund to the agency that came back is not one', concat_ws('; ', pg_temp.cash(0), pg_temp.refund(), pg_temp.cut('N1')));
SELECT pg_temp.refuses_at('D2p27 … one meant for the consolidated bill around the notice''s', pg_temp.inner5(pg_temp.bounced('1 day', p_bill => '04')), '23514', '[R2o]');
SELECT pg_temp.undone('D2p28 … none: the same notice serves', pg_temp.inner5(NULL));
SELECT pg_temp.undone('D2p29 … one for a water bill inside it leaves the gas notice', pg_temp.cons('sent', concat_ws('; ', pg_temp.kid('07', 'd5', 'water', 'sent'), pg_temp.bounced('1 day', p_bill => '07'), pg_temp.cutk())));
SELECT pg_temp.undone('D2p30 … and one for a gas bill inside it at other premises', pg_temp.cons('sent', concat_ws('; ', pg_temp.kid('07', 'd1', 'gas', 'sent'), pg_temp.bounced('1 day', p_bill => '07'), pg_temp.cutk())));
SELECT pg_temp.undone('D2p31 … another customer''s', replace(pg_temp.bounced('1 day'), pg_temp.u('c1')::text, pg_temp.u('c2')::text) || '; ' || pg_temp.cut('N1'));
SELECT pg_temp.undone('D2p32 … one for the water line of the notice''s own bill', concat_ws('; ', pg_temp.waterline(), pg_temp.cash(20, p_bill => '01', p_line => pg_temp.id('LW')), pg_temp.cut('N1')));
SELECT pg_temp.undone('D2p34 … a door hanger that went out before it still counts as the first step', concat_ws('; ',
  pg_temp.chk(pg_temp.com('NRB', 'c1', 'door_hanger', 'door_hanger', '01', 'd1', p_var => 'VHen', p_sent => now() - interval '12 days')), pg_temp.bounced('11 days'),
  pg_temp.oth(pg_temp.steps(pg_temp.step('{"notice": "door_hanger", "channels": ["door_hanger"], "contents": [], "wait": {"count": 1, "unit": "calendar_days"}, "wait_until": "next_step"}'), pg_temp.step('{"id": "n2"}')),
              concat_ws('; ', pg_temp.cn('x', 'n1', 'NRB'), pg_temp.cn('x', 'n2', 'N10')))));
SELECT pg_temp.undone('D2p4 on another ground than nonpayment, a paid bill leaves its notice standing', pg_temp.lawrow('LR', 'municipal', 'other', 'rule_violation', pg_temp.lawdoc()) || '; '
  || pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 1, p_ground => 'rule_violation', p_law => pg_temp.id('LR'), p_then => pg_temp.billst('01', 'paid')));
SELECT pg_temp.undone('D2p20 … nor does a paid bill inside a consolidated one', pg_temp.lawrow('LR', 'municipal', 'other', 'rule_violation', pg_temp.lawdoc()) || '; '
  || pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 1, p_ground => 'rule_violation', p_law => pg_temp.id('LR'), p_then => pg_temp.kid('07', 'd1', 'gas', 'paid', p_parent => '01')));
SELECT pg_temp.refuses_at('D2q a notice brought over from the old system, though it was given a day and wording', format('UPDATE public.tenants SET cutover_date = %L WHERE id = %L; SET LOCAL ROLE tally_app; ', pg_temp.today() + 300, pg_temp.u('a1'))
  || pg_temp.chk(pg_temp.com('NL', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen', p_sent => now() - interval '12 days', p_load => true) || '; ' || pg_temp.fact('NL', pg_temp.today())) || '; ' || pg_temp.cut('NL'), '23514', '[R2n]');
-- NO: a notice from before -37, which named no day (written past the guards, as the owner alone can).
SELECT pg_temp.refuses_at('D2r a notice from before this patch, which names no day', 'ALTER TABLE public.communications DISABLE TRIGGER USER; ' || pg_temp.chk(
  regexp_replace(replace(pg_temp.com('NO', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen', p_sent => now() - interval '12 days'), 'is_load)', 'is_load, recorded_at, recorded_by)'), '\)$', format(', now(), %L)', pg_temp.u('b1'))))
  || '; ALTER TABLE public.communications ENABLE TRIGGER USER; SET LOCAL ROLE tally_app; ' || pg_temp.cut('NO', 'disconnect_order'), '23514', 'no day');
-- bill 02 made a water bill, with law and a rule for water: its notice, about the premises and no one meter, threatens water, not gas
SELECT pg_temp.refuses_at('D2t a notice about the premises'' water', concat_ws('; ', 'SET LOCAL session_replication_role = replica; ALTER TABLE public.invoice_line_items DISABLE TRIGGER USER',
  format('UPDATE public.invoice_line_items SET service_type = ''water'' WHERE invoice_id = %L', pg_temp.u('02')), 'ALTER TABLE public.invoice_line_items ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin',
  'INSERT INTO public.collections_customer_classes SELECT (jsonb_populate_record(c, ''{"service_type": "water"}'')).* FROM public.collections_customer_classes c WHERE state_code = ''TX'' AND service_type = ''gas'' AND class_code = ''residential''',
  pg_temp.lawrow('LW', 'municipal', 'residential', 'nonpayment', pg_temp.lawdoc(), 'water'), 'SET LOCAL ROLE tally_app', pg_temp.tar('TV', 'a1', 'residential', pg_temp.city(), p_service => 'water'),
  pg_temp.chk(pg_temp.next(pg_temp.dec('DW', 'notice', 'c1', 'd5', pg_temp.today() - 20, '02'), 'D5') || '; ' || pg_temp.cite('DW', pg_temp.id('LW'), pg_temp.id('TV'), p_service => 'water')),
  'RESET ROLE; SELECT pg_temp.backdate_dec(''DW'', interval ''20 days''); SET LOCAL ROLE tally_app',
  pg_temp.chk(pg_temp.com('NW', 'c1', 'disconnection_notice', 'mail', '02', 'd5', 'DW', 'VAen', p_sent => now() - interval '12 days') || '; ' || pg_temp.fact('NW', pg_temp.today())),
  pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd5', pg_temp.today()), pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cite('x', pg_temp.id('LW'), pg_temp.id('TV'), p_service => 'water'),
    pg_temp.cn('x', 'n1', 'NW'), pg_temp.cn('x', 'n1', 'NW', p_service => 'water')))), '23514', 'cut-off of gas');
SELECT pg_temp.undone('D2t2 … the gas''s own notice beside it, each rule calling its step n1', concat_ws('; ', 'SET LOCAL session_replication_role = replica; ALTER TABLE public.invoice_line_items DISABLE TRIGGER USER',
  format('UPDATE public.invoice_line_items SET service_type = ''water'' WHERE invoice_id = %L', pg_temp.u('02')), 'ALTER TABLE public.invoice_line_items ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin',
  'INSERT INTO public.collections_customer_classes SELECT (jsonb_populate_record(c, ''{"service_type": "water"}'')).* FROM public.collections_customer_classes c WHERE state_code = ''TX'' AND service_type = ''gas'' AND class_code = ''residential''',
  pg_temp.lawrow('LW', 'municipal', 'residential', 'nonpayment', pg_temp.lawdoc(), 'water'), 'SET LOCAL ROLE tally_app', pg_temp.tar('TV', 'a1', 'residential', pg_temp.city(), p_service => 'water'),
  pg_temp.chk(pg_temp.next(pg_temp.dec('DW', 'notice', 'c1', 'd5', pg_temp.today() - 20, '02'), 'D5') || '; ' || pg_temp.cite('DW', pg_temp.id('LW'), pg_temp.id('TV'), p_service => 'water')),
  'RESET ROLE; SELECT pg_temp.backdate_dec(''DW'', interval ''20 days''); SET LOCAL ROLE tally_app',
  pg_temp.chk(pg_temp.com('NW', 'c1', 'disconnection_notice', 'mail', '02', 'd5', 'DW', 'VAen', p_sent => now() - interval '12 days') || '; ' || pg_temp.fact('NW', pg_temp.today())),
  pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd5', pg_temp.today()), pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cite('x', pg_temp.id('LW'), pg_temp.id('TV'), p_service => 'water'),
    pg_temp.cn('x', 'n1', 'N5'), pg_temp.cn('x', 'n1', 'NW', p_service => 'water')))));
SELECT pg_temp.undone('D2t4 … the water''s sent the day before the gas''s: each service''s notices are in their own order', concat_ws('; ', 'SET LOCAL session_replication_role = replica; ALTER TABLE public.invoice_line_items DISABLE TRIGGER USER',
  format('UPDATE public.invoice_line_items SET service_type = ''water'' WHERE invoice_id = %L', pg_temp.u('02')), 'ALTER TABLE public.invoice_line_items ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin',
  'INSERT INTO public.collections_customer_classes SELECT (jsonb_populate_record(c, ''{"service_type": "water"}'')).* FROM public.collections_customer_classes c WHERE state_code = ''TX'' AND service_type = ''gas'' AND class_code = ''residential''',
  pg_temp.lawrow('LW', 'municipal', 'residential', 'nonpayment', pg_temp.lawdoc(), 'water'), 'SET LOCAL ROLE tally_app', pg_temp.tar('TV', 'a1', 'residential', pg_temp.city(), p_service => 'water'),
  pg_temp.chk(pg_temp.next(pg_temp.dec('DW', 'notice', 'c1', 'd5', pg_temp.today() - 20, '02'), 'D5') || '; ' || pg_temp.cite('DW', pg_temp.id('LW'), pg_temp.id('TV'), p_service => 'water')),
  'RESET ROLE; SELECT pg_temp.backdate_dec(''DW'', interval ''20 days''); SET LOCAL ROLE tally_app',
  pg_temp.chk(pg_temp.com('NW', 'c1', 'disconnection_notice', 'mail', '02', 'd5', 'DW', 'VAen', p_sent => now() - interval '13 days') || '; ' || pg_temp.fact('NW', pg_temp.today())),
  pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd5', pg_temp.today()), pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cite('x', pg_temp.id('LW'), pg_temp.id('TV'), p_service => 'water'),
    pg_temp.cn('x', 'n1', 'N5'), pg_temp.cn('x', 'n1', 'NW', p_service => 'water')))));
SELECT pg_temp.refuses_at('D2t3 … the gas''s Spanish notice is not the water''s, whose rule asks for one', concat_ws('; ', 'SET LOCAL session_replication_role = replica; ALTER TABLE public.invoice_line_items DISABLE TRIGGER USER',
  format('UPDATE public.invoice_line_items SET service_type = ''water'' WHERE invoice_id = %L', pg_temp.u('02')), 'ALTER TABLE public.invoice_line_items ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin',
  'INSERT INTO public.collections_customer_classes SELECT (jsonb_populate_record(c, ''{"service_type": "water"}'')).* FROM public.collections_customer_classes c WHERE state_code = ''TX'' AND service_type = ''gas'' AND class_code = ''residential''',
  pg_temp.lawrow('LW', 'municipal', 'residential', 'nonpayment', pg_temp.lawdoc(), 'water'), 'SET LOCAL ROLE tally_app', pg_temp.tar('TV', 'a1', 'residential', pg_temp.city(pg_temp.steps(pg_temp.step('{"languages": ["en", "es"]}'))), p_service => 'water'),
  pg_temp.chk(pg_temp.next(pg_temp.dec('DW', 'notice', 'c1', 'd5', pg_temp.today() - 20, '02'), 'D5') || '; ' || pg_temp.cite('DW', pg_temp.id('LW'), pg_temp.id('TV'), p_service => 'water')),
  'RESET ROLE; SELECT pg_temp.backdate_dec(''DW'', interval ''20 days''); SET LOCAL ROLE tally_app',
  pg_temp.chk(pg_temp.com('NW', 'c1', 'disconnection_notice', 'mail', '02', 'd5', 'DW', 'VAen', p_sent => now() - interval '12 days') || '; ' || pg_temp.fact('NW', pg_temp.today())),
  pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd5', pg_temp.today()), pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cite('x', pg_temp.id('LW'), pg_temp.id('TV'), p_service => 'water'),
    pg_temp.cn('x', 'n1', 'N5'), pg_temp.cn('x', 'n1', 'N5S'), pg_temp.cn('x', 'n1', 'NW', p_service => 'water')))), '23514', '[R2e]');
-- a second gas meter at d1, and what a notice about the one says of the other
SELECT pg_temp.refuses_at('D2s a notice about the premises'' other gas meter', format($q$INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES (%L, %L, 'B37-M7', 'SN-E7', %L, 'gas', DATE '2020-01-01')$q$,
  pg_temp.u('e7'), pg_temp.u('a1'), pg_temp.u('d1')) || '; SET LOCAL ROLE tally_app; ' || pg_temp.chk(concat_ws('; ', pg_temp.dec('D7', 'notice', 'c1', 'd1', pg_temp.today() - 20, '01', p_meter => 'e7'),
    pg_temp.cite('D7', pg_temp.law('municipal'), pg_temp.id('TA')))) || format('; RESET ROLE; SELECT pg_temp.backdate_dec(''D7'', interval ''20 days''); SET LOCAL ROLE tally_app; ')
  || pg_temp.chk(replace(pg_temp.sent('N7', 12, pg_temp.today()), pg_temp.id('DN')::text, pg_temp.id('D7')::text)) || '; '
  || pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today(), p_meter => 'e1'), pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x', 'n1', 'N7'))), '23514', '[R2b]');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');

-- the crew's visit, end to end
SELECT pg_temp.undone('D3 order, execution, door hanger and final read', concat_ws('; ', pg_temp.cut('N1', 'disconnect_order'), replace(pg_temp.cut('N1'), pg_temp.id('x')::text, pg_temp.id('X2')::text),
  pg_temp.so('SO1', 'c1', 'd1', 'e1', 'x'), pg_temp.com('H1', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VHen'), pg_temp.visit('VI1', 'SO1', 'X2', 'H1', '71')));
SELECT pg_temp.refuses_at('D3b … the notice it rested on does not serve again', concat_ws('; ', pg_temp.cut('N1', 'disconnect_order'), replace(pg_temp.cut('N1'), pg_temp.id('x')::text, pg_temp.id('X2')::text),
  pg_temp.so('SO1', 'c1', 'd1', 'e1', 'x'), pg_temp.com('H1', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VHen'), pg_temp.visit('VI1', 'SO1', 'X2', 'H1', '71'),
  pg_temp.next(replace(pg_temp.cut('N1', 'disconnect_order'), pg_temp.id('x')::text, pg_temp.id('X3')::text), 'x')), '23514', '[R2m]');
SELECT pg_temp.undone('D3c … another does', concat_ws('; ', pg_temp.cut('N1', 'disconnect_order'), replace(pg_temp.cut('N1'), pg_temp.id('x')::text, pg_temp.id('X2')::text),
  pg_temp.so('SO1', 'c1', 'd1', 'e1', 'x'), pg_temp.com('H1', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VHen'), pg_temp.visit('VI1', 'SO1', 'X2', 'H1', '71'),
  pg_temp.next(replace(pg_temp.cut('NT', 'disconnect_order'), pg_temp.id('x')::text, pg_temp.id('X3')::text), 'x')));

SELECT pg_temp.undone('D3d the same, decided and carried out in one transaction, checked at its end: an order''s own cut-off is not an earlier one', concat_ws('; ',
  'SET CONSTRAINTS ALL DEFERRED', replace(replace(pg_temp.done(), 'SET CONSTRAINTS ALL IMMEDIATE', 'SELECT 1'), 'SET CONSTRAINTS ALL DEFERRED', 'SELECT 1'), 'SET CONSTRAINTS ALL IMMEDIATE'));
SELECT pg_temp.refuses_at('D3e two cut-offs on one notice, both decided before either visit: the second visit', concat_ws('; ', pg_temp.cut('N1', 'disconnect_order'), replace(pg_temp.cut('N1'), pg_temp.id('x')::text, pg_temp.id('X2')::text),
  pg_temp.again('X4', 'disconnect_order', 'e1'), pg_temp.again('X5', 'disconnect_execute', 'e1'), pg_temp.so('SO1', 'c1', 'd1', 'e1', 'x'), pg_temp.so('SO2', 'c1', 'd1', 'e1', 'X4'),
  pg_temp.visited('VI1', 'SO1', 'X2', 'H1'), pg_temp.visited('VI2', 'SO2', 'X5', 'H2')), '23514', 'field visit: service has already been cut off');
SELECT pg_temp.refuses_at('D3f a meter set the day of the cut-off is the same service, restored', concat_ws('; ', pg_temp.done(), format('RESET ROLE; UPDATE public.meters SET end_date = %L WHERE id = %L', pg_temp.today(), pg_temp.u('e1')),
  pg_temp.meter('e9', pg_temp.today()), pg_temp.again('X4', 'disconnect_execute', 'e9')), '23514', '[R2m]');
SELECT pg_temp.undone('D3g … a second one there all along may be cut off on the same notice', concat_ws('; ', pg_temp.meter('e9', DATE '2020-01-01'), pg_temp.done(), pg_temp.again('X4', 'disconnect_execute', 'e9')));
SELECT pg_temp.refuses_at('D3h … not one taken away before that cut-off and brought back since', concat_ws('; ', pg_temp.meter('e9', DATE '2020-01-01'), format('RESET ROLE; UPDATE public.meter_deployments SET removal_date = %L WHERE meter_id = %L; '
  || 'INSERT INTO public.meter_deployments (tenant_id, meter_id, deployment_number, location_id, install_date) VALUES (%L, %L, 2, %L, %L)', pg_temp.today() - 1, pg_temp.u('e9'), pg_temp.u('a1'), pg_temp.u('e9'), pg_temp.u('d1'), pg_temp.today()),
  pg_temp.done(), pg_temp.again('X4', 'disconnect_execute', 'e9')), '23514', '[R2m]');
SELECT pg_temp.refuses_at('D3i … nor where that cut-off named no meter, a supervisor approving it', concat_ws('; ', pg_temp.meter('e9', DATE '2020-01-01'), 'SET LOCAL ROLE tally_app', pg_temp.cut('N1', 'disconnect_order'),
  replace(pg_temp.cut('N1'), pg_temp.id('x')::text, pg_temp.id('X2')::text), replace(pg_temp.so('SO1', 'c1', 'd1', 'e1', 'x'), quote_literal(pg_temp.u('e1')), 'NULL'), pg_temp.nometer(), pg_temp.again('X4', 'disconnect_execute', 'e9')), '23514', '[R2m]');
SELECT pg_temp.undone('D3j two meters, each ordered and decided on one notice before either visit: both are cut off', concat_ws('; ', pg_temp.meter('e9', DATE '2020-01-01'),
  format('RESET ROLE; INSERT INTO public.meter_readings (id, tenant_id, meter_id, reading_date, reading_value, reading_purpose) VALUES (%L, %L, %L, %L, 50, ''final_read''); SET LOCAL ROLE tally_app', pg_temp.u('72'), pg_temp.u('a1'), pg_temp.u('e9'), pg_temp.today()),
  pg_temp.again('X4', 'disconnect_order', 'e1'), pg_temp.again('X5', 'disconnect_execute', 'e1'), pg_temp.again('X6', 'disconnect_order', 'e9'), pg_temp.again('X7', 'disconnect_execute', 'e9'),
  pg_temp.so('SO1', 'c1', 'd1', 'e1', 'X4'), pg_temp.so('SO2', 'c1', 'd1', 'e9', 'X6'), pg_temp.visited('VI1', 'SO1', 'X5', 'H1'),
  pg_temp.com('H2', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VHen'), pg_temp.visit('VI2', 'SO2', 'X7', 'H2', '72', p_serial => 'SN-e9')));

-- a ground that needs no notice
RESET ROLE;
SELECT pg_temp.admits('D4a law for a known danger, leaving it to the city', pg_temp.lawrow('LD', 'municipal', 'residential', 'dangerous_condition', pg_temp.lawdoc()));
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('D4b the city''s rule: no notice, no wait', pg_temp.tar('TK', 'a1', 'residential', pg_temp.city('{"notices": {"kind": "none"}, "earliest": {"kind": "none"}}'), 'dangerous_condition'));
SELECT pg_temp.undone('D4c a known danger is cut off without a notice', pg_temp.chk(pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()) || '; '
  || pg_temp.cite('x', pg_temp.id('LD'), pg_temp.id('TK'), p_ground => 'dangerous_condition')));
SELECT pg_temp.refuses_at('D4d … but nonpayment is not waved through on the danger''s law', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()),
  pg_temp.cite('x', pg_temp.id('LD'), NULL, p_ground => 'dangerous_condition'), pg_temp.cite('x', NULL, pg_temp.id('TA')), pg_temp.cn('x', 'n1', 'N1'))), '23514', '[R1c]');
RESET ROLE;
SELECT pg_temp.admits('D4e law for a known danger to a large customer, left to the city', pg_temp.lawrow('LO', 'municipal', 'other', 'dangerous_condition', pg_temp.lawdoc()));
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('D4f a notice for nonpayment is no notice of a cut-off for a danger', pg_temp.chk(concat_ws('; ', pg_temp.tar('TO', 'a1', 'other', pg_temp.city(), 'dangerous_condition'),
  pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()), pg_temp.cite('x', pg_temp.id('LO'), pg_temp.id('TO'), 'other', p_ground => 'dangerous_condition'), pg_temp.cn('x', 'n1', 'N1'))), '23514', '[R2b]');

-- both languages, and the exemption (R8): the investor-owned system
SELECT pg_temp.as_user('b3');
SELECT pg_temp.admits('D5a its wording, in both languages', replace(concat_ws('; ', pg_temp.tpl('IT', 'termination', 'disconnection_notice', 'a2'), pg_temp.ver('IV', 'IT', 1, DATE '2026-01-01', NULL, 'a2'),
  pg_temp.var('IVen', 'IV', 'en', p_tenant => 'a2'), pg_temp.var('IVes', 'IV', 'es', p_tenant => 'a2'),
  pg_temp.contents('IV', '{termination_words,cutoff_date,where_to_pay,emergency_relief,dispute_route}'), pg_temp.approve('IV', 'b6')), pg_temp.u('b1')::text, pg_temp.u('b3')::text));
SELECT pg_temp.admits('D5b its notice decision', pg_temp.chk(pg_temp.dec('DI', 'notice', 'c3', 'd3', pg_temp.today() - 20, '08', 'a2') || '; ' || pg_temp.cite('DI', pg_temp.law('investor_owned'), pg_temp.id('TI'), p_tenant => 'a2')));
RESET ROLE;
SELECT pg_temp.backdate('IV', 90); SELECT pg_temp.backdate_dec('DI', interval '20 days');
SELECT pg_temp.admits('D5b2 the weather read for it', pg_temp.reading('RI', pg_temp.today() - 1, 58) || '; ' || pg_temp.forecast('FI', date_trunc('day', now()), 24));
SET ROLE tally_app;
SELECT pg_temp.as_user('b3');
SELECT pg_temp.admits('D5c its notice, sent in English 12 days ago and in Spanish the same day', pg_temp.chk(concat_ws('; ',
  pg_temp.com('IE', 'c3', 'disconnection_notice', 'mail', '08', 'd3', 'DI', 'IVen', p_sent => now() - interval '12 days', p_tenant => 'a2'), pg_temp.fact('IE', pg_temp.today(), 'a2'),
  pg_temp.com('IS', 'c3', 'disconnection_notice', 'mail', '08', 'd3', 'DI', 'IVes', 'es', p_sent => now() - interval '12 days', p_tenant => 'a2'), pg_temp.fact('IS', pg_temp.today(), 'a2'))));
SELECT pg_temp.refuses_at('D5d the English notice alone', pg_temp.icut(), '23514', '[R2e]');
SELECT pg_temp.undone('D5e … with the Spanish one', pg_temp.icut(pg_temp.cn('x', 'n1', 'IS', 'a2')));
SELECT pg_temp.undone('D5f … or under an exemption in force the day it was sent', pg_temp.exempt('EX', pg_temp.today() - 12, pg_temp.today() - 11) || '; ' || pg_temp.icut());
SELECT pg_temp.refuses_at('D5g … not one that began the day after', pg_temp.exempt('EX', pg_temp.today() - 11, NULL) || '; ' || pg_temp.icut(), '23514', '[R2e]');
SELECT pg_temp.refuses_at('D5h … nor one that had ended', pg_temp.exempt('EX', pg_temp.today() - 60, pg_temp.today() - 12) || '; ' || pg_temp.icut(), '23514', '[R2e]');
SELECT pg_temp.refuses_at('D5h2 … nor is one ended before a sending a decision rested on it for', concat_ws('; ', pg_temp.exempt('EX', pg_temp.today() - 60, NULL), pg_temp.icut(),
  format('UPDATE public.notice_language_exemptions SET effective_to = %L WHERE id = %L', pg_temp.today() - 12, pg_temp.id('EX'))), '23514', '[R8a]');
SELECT pg_temp.undone('D5h3 … the day after it is', concat_ws('; ', pg_temp.exempt('EX', pg_temp.today() - 60, NULL), pg_temp.icut(),
  format('UPDATE public.notice_language_exemptions SET effective_to = %L WHERE id = %L', pg_temp.today() - 11, pg_temp.id('EX'))));
SELECT pg_temp.refuses_at('D5i an exemption with a blank reference', replace(pg_temp.exempt('EX', pg_temp.today() - 60, NULL), 'RRC letter bat37', '  -'), '23514', 'notice_language_exemptions');
SELECT pg_temp.refuses_at('D5j English is never exempt', replace(pg_temp.exempt('EX', pg_temp.today() - 60, NULL), '''es''', '''en'''), '23514', 'notice_language_exemptions');
SELECT pg_temp.refuses_at('D5k two exemptions over the same days', pg_temp.exempt('EX', pg_temp.today() - 60, NULL) || '; ' || pg_temp.exempt('EY', pg_temp.today() - 10, NULL), '23P01', 'notice_language_exemptions');
SELECT pg_temp.refuses_at('D5l an exemption for another utility', pg_temp.exempt('EX', pg_temp.today() - 60, NULL, 'a1'), '42501', 'a utility writes its own rows only');
SELECT pg_temp.refuses_at('D5m an end is given once', concat_ws('; ', pg_temp.exempt('EX', pg_temp.today() - 60, pg_temp.today() + 5),
  format('UPDATE public.notice_language_exemptions SET effective_to = %L WHERE id = %L', pg_temp.today() + 9, pg_temp.id('EX'))), '23514', '[R8b]');
SELECT pg_temp.refuses_at('D5n … and nothing else changes', pg_temp.exempt('EX', pg_temp.today() - 60, NULL) || '; UPDATE public.notice_language_exemptions SET language = ''vi''', '42501', 'notice_language_exemptions');

-- ============================================================== W weather (R5)
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('W1a the application writes no weather', pg_temp.reading('x', pg_temp.today() - 1, 80), '42501', 'weather_station_readings');
RESET ROLE;
SELECT pg_temp.admits('W1b forecasts: 12 hours ahead from yesterday noon, two days old, and 48 hours ahead; an old reading', concat_ws('; ', pg_temp.forecast('F12', date_trunc('day', now()) - interval '12 hours', 12),
  pg_temp.forecast('FO', date_trunc('day', now()) - interval '2 days', 72), pg_temp.forecast('F48', date_trunc('day', now()) - interval '2 hours', 48), pg_temp.reading('RO', pg_temp.today() - 2, 58),
  pg_temp.forecast('FE', date_trunc('day', now()) - interval '6 hours', 24), pg_temp.forecast('FG', date_trunc('day', now()) - interval '6 hours', 30),
  replace(pg_temp.forecast('FX', date_trunc('day', now()), 24), 'KCLL', 'KAMA')));
SELECT pg_temp.refuses_at('W1c a second reading of one day names the one it corrects', pg_temp.reading('x', pg_temp.today() - 1, 30), '23514', '[R5d]');
SELECT pg_temp.refuses_at('W1d a reading of a day that is not over', pg_temp.reading('x', pg_temp.today() + 1, 30), '23514', '[R5e]');
SELECT pg_temp.refuses_at('W1e a reading is never edited', 'UPDATE public.weather_station_readings SET high_f = 80', '23001', 'weather_station_readings');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('W2a a cut-off under a freeze rule that cites no weather', pg_temp.shop(NULL), '23514', '[R5a]');
SELECT pg_temp.refuses_at('W2b … the reading only', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RI')), '23514', '[R5a]');
SELECT pg_temp.refuses_at('W2c … the forecast only', pg_temp.shop(pg_temp.cw('x', 'forecast_id', 'FI')), '23514', '[R5a]');
SELECT pg_temp.undone('W2d … both', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RI') || '; ' || pg_temp.cw('x', 'forecast_id', 'FI')));
SELECT pg_temp.refuses_at('W2e the high of two days ago', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RO') || '; ' || pg_temp.cw('x', 'forecast_id', 'FI')), '23514', '[R5c]');
SELECT pg_temp.refuses_at('W2f a forecast two days old', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RI') || '; ' || pg_temp.cw('x', 'forecast_id', 'FO')), '23514', '[R5c]');
-- Decided for yesterday: F12, issued at noon, reaches the end of that day, so only its hours are short.
SELECT pg_temp.refuses_at('W2g a 12-hour forecast for a 24-hour rule, though it reaches the day''s end', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RO') || '; ' || pg_temp.cw('x', 'forecast_id', 'F12'), 'S2', pg_temp.today() - 1), '23514', 'it cites 12 hours issued');
SELECT pg_temp.undone('W2g2 … the same cut-off on a 48-hour one', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RO') || '; ' || pg_temp.cw('x', 'forecast_id', 'F48'), 'S2', pg_temp.today() - 1));
SELECT pg_temp.undone('W2h a 48-hour one covers it', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RI') || '; ' || pg_temp.cw('x', 'forecast_id', 'F48')));
SELECT pg_temp.refuses_at('W2h2 yesterday evening''s 24 hours end before this day''s do', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RI') || '; ' || pg_temp.cw('x', 'forecast_id', 'FE')), '23514', '[R5c]');
SELECT pg_temp.undone('W2h3 … its 30 hours reach', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RI') || '; ' || pg_temp.cw('x', 'forecast_id', 'FG')));
SELECT pg_temp.refuses_at('W2h4 the reading of one place and the forecast of another', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RI') || '; ' || pg_temp.cw('x', 'forecast_id', 'FX')), '23514', '[R5g]');
SELECT pg_temp.refuses_at('W2i a citation names one weather record, not two', pg_temp.shop(format('INSERT INTO public.collections_decision_weather (tenant_id, decision_id, reading_id, forecast_id) VALUES (%L, %L, %L, %L)',
  pg_temp.u('a1'), pg_temp.id('x'), pg_temp.id('RI'), pg_temp.id('FI'))), '23514', 'collections_decision_weather_one_record_check');
SELECT pg_temp.undone('W2j the order needs no weather; the day of the cut-off does', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_order', 'c2', 'd2', pg_temp.today()),
  pg_temp.cite('x', pg_temp.law('municipal', 'small_commercial'), pg_temp.id('TW'), 'small_commercial'), pg_temp.cn('x', 'n1', 'S1'))));
SELECT pg_temp.refuses_at('W2k weather cited by a late fee', pg_temp.chk(replace(pg_temp.dec('x', 'late_fee', 'c1', 'd1', pg_temp.today(), '01', p_outcome => 'unevaluable'), quote_literal(pg_temp.u('d1')), 'NULL')
  || '; ' || pg_temp.cw('x', 'reading_id', 'RI')), '23514', '[R5f]');
-- a rule on the forecast high: more hours may hide that its own stay cold
SELECT pg_temp.refuses_at('W2l a 48-hour forecast for a rule on the 24-hour high', pg_temp.oth(pg_temp.high(), pg_temp.cn('x', 'n1', 'N1') || '; ' || pg_temp.cw('x', 'forecast_id', 'F48')), '23514', '[R5c]');
SELECT pg_temp.undone('W2m … the 24-hour one', pg_temp.oth(pg_temp.high(), pg_temp.cn('x', 'n1', 'N1') || '; ' || pg_temp.cw('x', 'forecast_id', 'FI')));
SELECT pg_temp.undone('W2n out of season nothing is asked', pg_temp.oth(pg_temp.high(jsonb_build_object('kind', 'window', 'from_month', extract(month FROM pg_temp.today() + 40), 'from_day', 1,
  'to_month', extract(month FROM pg_temp.today() + 40), 'to_day', 28)), pg_temp.cn('x', 'n1', 'N1')));
RESET ROLE;
SELECT pg_temp.admits('W3a yesterday''s high is corrected from 58 to 30', pg_temp.reading('RC', pg_temp.today() - 1, 30, 'RI'));
SELECT pg_temp.refuses_at('W3b … a correction corrects the live entry only', pg_temp.reading('x', pg_temp.today() - 1, 31, 'RI'), '23514', '[R5d]');
SELECT pg_temp.refuses_at('W3c … of the same day', pg_temp.reading('x', pg_temp.today() - 2, 31, 'RC'), '23514', '[R5d]');
SELECT pg_temp.refuses_at('W3e a forecast not yet issued', pg_temp.forecast('x', now() + interval '1 hour', 24), '23514', '[R5e]');
SELECT pg_temp.refuses_at('W3f a heat advisory for something that is not a county', format($q$INSERT INTO public.heat_advisories (county_place_id, starts_on, ends_on, source_ref)
  VALUES (%L, %L, %L, 'nws bat37')$q$, pg_temp.u('a7'), pg_temp.today(), pg_temp.today() + 1), '23503', 'not a county');
SELECT pg_temp.admits('W3g … for a county', format($q$INSERT INTO public.heat_advisories (id, county_place_id, starts_on, ends_on, source_ref)
  SELECT %L, id, %L, %L, 'nws bat37' FROM public.places WHERE kind_code = 'county' AND state_code = 'TX' ORDER BY place_code LIMIT 1$q$, pg_temp.id('HA'), pg_temp.today(), pg_temp.today() + 1));
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('W3d a decision no longer rests on the corrected reading', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RI') || '; ' || pg_temp.cw('x', 'forecast_id', 'FI')), '23514', '[R5b]');
SELECT pg_temp.undone('W3h a decision may cite the advisory it read', pg_temp.shop(concat_ws('; ', pg_temp.cw('x', 'reading_id', 'RC'), pg_temp.cw('x', 'forecast_id', 'FI'), pg_temp.cw('x', 'heat_advisory_id', 'HA'))));

-- ============================================================== M medical holds (R6)
SELECT pg_temp.refuses_at('M1a a hold activated with no terms', pg_temp.hold('EM') || '; ' || pg_temp.act('EM'), '23514', '[R6a]');
SELECT pg_temp.refuses_at('M1b a hold of 19 days where the city''s rule is 20', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM', 19), pg_temp.act('EM')), '23514', '[R6c]');
SELECT pg_temp.undone('M1b2 … unless the customer agreed to it, and the day they did is given (16 TAC 7.45(4)(H))', concat_ws('; ', pg_temp.hold('EM'), pg_temp.short(pg_temp.holdterms('EM', 10), pg_temp.today()), pg_temp.act('EM')));
SELECT pg_temp.refuses_at('M1b3 … not a day to come', concat_ws('; ', pg_temp.hold('EM'), pg_temp.short(pg_temp.holdterms('EM', 10), pg_temp.today() + 1)), '23514', '[R6e]');
SELECT pg_temp.refuses_at('M1b4 … nor an agreement to shorten nothing', concat_ws('; ', pg_temp.hold('EM'), pg_temp.short(pg_temp.holdterms('EM', 20), pg_temp.today()), pg_temp.act('EM')), '23514', 'nothing to agree');
SELECT pg_temp.refuses_at('M1b5 … nor where the city''s rule lets nobody shorten it', concat_ws('; ', pg_temp.tar('TO', 'a1', 'other', jsonb_set(pg_temp.city(), '{medical,hold,shorter_by_agreement}', 'false')), pg_temp.hold('EM'),
  replace(replace(pg_temp.short(pg_temp.holdterms('EM', 10, p_tariff => 'TO'), pg_temp.today()), '''residential''', '''other'''), pg_temp.law('municipal')::text, pg_temp.law('municipal', 'other')::text), pg_temp.act('EM')), '23514', '[R6c]');
SELECT pg_temp.undone('M1b6 … agreed the day the hold was asked for', concat_ws('; ', pg_temp.hold('EM'), pg_temp.short(pg_temp.holdterms('EM', 10), pg_temp.today() - 4), pg_temp.act('EM')));
SELECT pg_temp.refuses_at('M1b7 … not the day before', concat_ws('; ', pg_temp.hold('EM'), pg_temp.short(pg_temp.holdterms('EM', 10), pg_temp.today() - 5)), '23514', 'once the hold is asked for');
SELECT pg_temp.refuses_at('M1c a statement received after today', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM', 20, pg_temp.today() + 1)), '23514', '[R6e]');
SELECT pg_temp.refuses_at('M1d a hold that ends before its days are up', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM', 21), pg_temp.act('EM')), '23514', '[R6f]');
SELECT pg_temp.refuses_at('M1d2 … counted from the later of the two: a request that came 2 days after the statement', concat_ws('; ', pg_temp.hold('EM'), pg_temp.requested(pg_temp.holdterms('EM'), pg_temp.today() - 1), pg_temp.act('EM')), '23514', '[R6f]');
SELECT pg_temp.undone('M1d3 … 2 days longer is enough', concat_ws('; ', replace(pg_temp.hold('EM'), quote_literal(pg_temp.today() + 17), quote_literal(pg_temp.today() + 19)), pg_temp.requested(pg_temp.holdterms('EM'), pg_temp.today() - 1), pg_temp.act('EM')));
SELECT pg_temp.refuses_at('M1d4 a hold that starts the day after both were in', concat_ws('; ', replace(pg_temp.hold('EM'), quote_literal(pg_temp.today() - 3), quote_literal(pg_temp.today() - 2)), pg_temp.holdterms('EM'), pg_temp.act('EM')), '23514', '[R6g]');
SELECT pg_temp.refuses_at('M1e the shops'' rule on a home''s hold', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM', p_tariff => 'TW'), pg_temp.act('EM')), '23514', '[R6d]');
SELECT pg_temp.refuses_at('M1f a hold''s terms on something else', pg_temp.hold('EO', 'elderly_disabled') || '; ' || pg_temp.holdterms('EO'), '23514', '[R6b]');
SELECT pg_temp.undone('M1g the hold with its terms: 20 days from the statement', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM'), pg_temp.act('EM')));
SELECT pg_temp.refuses_at('M1h … written once', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM'), 'UPDATE public.medical_hold_terms SET hold_days = 5'), '42501', 'medical_hold_terms');
SELECT pg_temp.refuses_at('M1i a rule cannot close before a hold granted under it', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM'), pg_temp.act('EM'), pg_temp.close('TA', pg_temp.today() - 3)), '23514', 'cannot close on');
SELECT pg_temp.refuses_at('M1i2 … nor before the day its request came, the later of the two', concat_ws('; ', replace(pg_temp.hold('EM'), quote_literal(pg_temp.today() + 17), quote_literal(pg_temp.today() + 19)),
  pg_temp.requested(pg_temp.holdterms('EM'), pg_temp.today() - 1), pg_temp.act('EM'), pg_temp.close('TA', pg_temp.today() - 1)), '23514', 'cannot close on');
SELECT pg_temp.refuses_at('M1j a hold already granted takes no terms', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM'), pg_temp.act('EM'), pg_temp.holdterms('EM')), '23514', '[R6b]');
SELECT pg_temp.refuses_at('M1k a hold with terms is not made something else', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM'),
  format('UPDATE public.customer_program_enrollments SET program_type = ''elderly_disabled'' WHERE id = %L', pg_temp.id('EM'))), '23514', '[R6b]');
SELECT pg_temp.undone('M1l a rule closes past a hold never granted', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM', p_tariff => 'TW'), pg_temp.close('TW', pg_temp.today() - 3)));

-- ============================================================== L a pledge's day (R7)
SELECT pg_temp.refuses_at('L1a a pledge with no received day', pg_temp.pledge('PX', pg_temp.today() - 3, NULL), '23514', '[R7a]');
SELECT pg_temp.refuses_at('L1b received before it was made', pg_temp.pledge('PX', pg_temp.today() - 3, pg_temp.today() - 4), '23514', '[R7b]');
SELECT pg_temp.refuses_at('L1c received after it is keyed', pg_temp.pledge('PX', pg_temp.today() - 3, pg_temp.today() + 1), '23514', '[R7b]');
SELECT pg_temp.admits('L1d received the day it was made', pg_temp.pledge('P1', pg_temp.today() - 3, pg_temp.today() - 3));
SELECT pg_temp.refuses_at('L1e … written once', format('UPDATE public.agency_pledges SET received_on = received_on + 1 WHERE id = %L', pg_temp.id('P1')), '42501', 'agency_pledges');
SELECT pg_temp.refuses_at('L2a a short pledge accepted before it came', pg_temp.accept('P1', pg_temp.today() - 4), '23514', '[R7d]');
SELECT pg_temp.refuses_at('L2b … on a day to come', pg_temp.accept('P1', pg_temp.today() + 1), '23514', '[R7d]');
SELECT pg_temp.refuses_at('L2c … for no reason', pg_temp.accept('P1', pg_temp.today(), ' '), '23514', 'agency_pledge_acceptances_reason_check');
SELECT pg_temp.refuses_at('L2d … once it has been withdrawn', format('INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, event_on, reason, recorded_by) VALUES (%L, %L, ''withdrawn'', %L, ''bat37'', %L); ',
  pg_temp.u('a1'), pg_temp.id('P1'), pg_temp.today(), pg_temp.u('b1')) || pg_temp.accept('P1', pg_temp.today()), '23514', '[R7c]');
SELECT pg_temp.admits('L2e accepted the day it came', pg_temp.accept('P1', pg_temp.today() - 3));
SELECT pg_temp.ok('L2f … by the session''s user', (SELECT created_by = pg_temp.u('b1') FROM public.agency_pledge_acceptances WHERE agency_pledge_id = pg_temp.id('P1')));
SELECT pg_temp.refuses_at('L2g … once', pg_temp.accept('P1', pg_temp.today()), '23505', 'agency_pledge_acceptances_pkey');
SELECT pg_temp.refuses_at('L2h … and never rewritten', format('UPDATE public.agency_pledge_acceptances SET reason = ''x'' WHERE agency_pledge_id = %L', pg_temp.id('P1')), '42501', 'agency_pledge_acceptances');
SELECT pg_temp.as_user('b3');
SELECT pg_temp.refuses_at('L2i … nor by another utility', replace(pg_temp.accept('P1', pg_temp.today()), pg_temp.u('a1')::text, pg_temp.u('a2')::text), '23503', 'agency_pledge_acceptances_pledge_fkey');
SELECT pg_temp.as_user('b1');

-- ============================================================== Q the rule of the day of the cut-off (Ryan 2026-12-29)
-- The city lengthens its notice from 10 days to 12, from 3 days ago. A notice sent 10 days ago was good under the old rule.
SELECT pg_temp.refuses_at('Q1 the city''s rule cannot close before the day of a decision that rests on it', pg_temp.close('TA', pg_temp.today() - 20), '23514', 'cannot close on');
SELECT pg_temp.refuses_at('Q1b … nor before the day of a notice that went out under it', pg_temp.close('TA', pg_temp.today() - 15), '23514', 'cannot close on');
SELECT pg_temp.undone('Q1d … a copy to someone else holds nothing', concat_ws('; ', pg_temp.chk(pg_temp.com('NCOPY', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen', p_sha => pg_temp.h('N1'), p_contact => 'f1', p_copies => 'N1')), pg_temp.close('TA', pg_temp.today() - 3)));
SELECT pg_temp.undone('Q1g … nor does a notice to another class of customer', concat_ws('; ', replace(pg_temp.floored(now(), pg_temp.today() + 1), pg_temp.close('T1', pg_temp.today() + 1), 'SELECT 1'), pg_temp.close('TA', pg_temp.today() - 3)));
SELECT pg_temp.undone('Q1h … nor one brought over from the old system', concat_ws('; ', 'RESET ROLE', format('UPDATE public.tenants SET cutover_date = %L WHERE id = %L; SET LOCAL ROLE tally_app', pg_temp.today() + 300, pg_temp.u('a1')),
  pg_temp.chk(pg_temp.com('NL', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen', p_load => true) || '; ' || pg_temp.fact('NL', pg_temp.today() + 20)), pg_temp.close('TA', pg_temp.today() - 3)));
SELECT pg_temp.undone('Q1e … a rule ends on its last day after an evening''s sending', pg_temp.floored(date_trunc('day', now()) - interval '3 days' + interval '1 hour', pg_temp.today() - 3));
SELECT pg_temp.refuses_at('Q1f … not after one sent the next noon', pg_temp.floored(date_trunc('day', now()) - interval '3 days' + interval '18 hours', pg_temp.today() - 3), '23514', 'cannot close on');
SELECT pg_temp.refuses_at('Q1c … a decision whose notice never went out', concat_ws('; ', pg_temp.tar('T1', 'a1', 'other', pg_temp.city()),
  pg_temp.chk(pg_temp.next(pg_temp.dec('DB', 'notice', 'c1', 'd1', pg_temp.today() - 5, '01'), 'DN') || '; ' || pg_temp.cite('DB', pg_temp.law('municipal', 'other'), pg_temp.id('T1'), 'other')), pg_temp.close('T1', pg_temp.today() - 5)), '23514', 'cannot close on');
SELECT pg_temp.admits('Q3 12 days'' notice from 3 days ago', pg_temp.close('TA', pg_temp.today() - 3) || '; '
  || pg_temp.tar('TB', 'a1', 'residential', pg_temp.city(pg_temp.steps(pg_temp.step('{"wait": {"count": 12, "unit": "calendar_days"}, "good_for": {"kind": "days", "days": 12}}'))), 'nonpayment', pg_temp.today() - 3));
SELECT pg_temp.refuses_at('Q4 a cut-off today under the rule in force when the notice went out', pg_temp.cut('N10'), '23514', '[R1d]');
SELECT pg_temp.refuses_at('Q5 … under today''s rule, that notice has not run its 12 days', pg_temp.cut('N10', p_tariff => 'TB'), '23514', '[R2g]');
SELECT pg_temp.undone('Q6 … a notice sent 12 days ago, naming today, has', pg_temp.cut('NT', p_tariff => 'TB'));
SELECT pg_temp.undone('Q7 … and one that named the 10th day, as the rule it was sent under allowed (Ryan: the day of the cut-off governs the wait, not the wording)', pg_temp.cut('N1', p_tariff => 'TB'));
SELECT pg_temp.admits('Q8 a notice sent 13 days ago', pg_temp.chk(pg_temp.sent('N13', 13, pg_temp.today())));
SELECT pg_temp.refuses_at('Q9 … is a day past the 12 it stays good', pg_temp.cut('N13', p_tariff => 'TB'), '23514', '[R2i]');
-- The law for a known danger tightens today; the city's rule, written under the old law, is not yet changed.
RESET ROLE;
SELECT pg_temp.admits('Q10 the law now bars a cut-off under $50', format('UPDATE public.disconnect_rules SET effective_to = %L WHERE id = %L', pg_temp.today(), pg_temp.id('LD')) || '; '
  || pg_temp.lawrow('LE', 'municipal', 'residential', 'dangerous_condition', pg_temp.lawdoc('{"floor": {"kind": "amount", "amount": 50, "citation": "x"}}'), p_from => pg_temp.today()));
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('Q11 a cut-off under the city''s older, now looser rule', pg_temp.chk(pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()) || '; '
  || pg_temp.cite('x', pg_temp.id('LE'), pg_temp.id('TK'), p_ground => 'dangerous_condition')), '23514', '[R1h]');

-- The law on homes tightens 3 days ago: nobody may shorten a hold. The city's rule, written before, still lets them.
RESET ROLE;
SELECT pg_temp.refuses_at('Q12 a shorter hold the city''s older rule allows and the law no longer does', concat_ws('; ', format('UPDATE public.disconnect_rules SET effective_to = %L WHERE id = %L', pg_temp.today() - 3, pg_temp.law('municipal')),
  pg_temp.lawrow('LH', 'municipal', 'residential', 'nonpayment', pg_temp.lawdoc(jsonb_build_object('medical', jsonb_set(pg_temp.city() -> 'medical', '{hold,shorter_by_agreement}', 'false') || '{"citation": "x"}')), p_from => pg_temp.today() - 3), 'SET LOCAL ROLE tally_app',
  pg_temp.hold('EM'), pg_temp.short(replace(pg_temp.holdterms('EM', 10, p_tariff => 'TB'), pg_temp.law('municipal')::text, pg_temp.id('LH')::text), pg_temp.today()), pg_temp.act('EM')), '23514', '[R6c]');
SET ROLE tally_app;

-- ============================================================== H history, tenancy, invariants
SELECT pg_temp.as_user('b3');
SELECT pg_temp.ok('H1 another utility sees none of a1''s cut-off records',
  NOT EXISTS (SELECT 1 FROM public.disconnect_tariffs WHERE tenant_id = pg_temp.u('a1')) AND NOT EXISTS (SELECT 1 FROM public.disconnect_notice_facts WHERE tenant_id = pg_temp.u('a1'))
  AND NOT EXISTS (SELECT 1 FROM public.collections_decision_rules WHERE tenant_id = pg_temp.u('a1')));
SELECT pg_temp.refuses_at('H2 nor names the day on a1''s notice', pg_temp.fact('NC', pg_temp.today()), '42501', 'a utility writes its own rows only');
RESET ROLE;
SELECT pg_temp.refuses_at('H3 the owner cannot delete a named day', 'DELETE FROM public.disconnect_notice_facts', '23001', 'disconnect_notice_facts');
SELECT pg_temp.refuses_at('H4 nor truncate the notices a decision cites', 'TRUNCATE public.collections_decision_notices CASCADE', '23001', 'collections_decision_notices');
SELECT pg_temp.admits('H5 -37''s guard invariant holds as built', 'SELECT public.assert_disconnect_guard_invariants()');
SELECT pg_temp.refuses_at('H5a … and catches the commit-time check switched off',
  'ALTER TABLE public.collections_decisions DISABLE TRIGGER z_enforce_disconnect_rules_cited; SELECT public.assert_disconnect_guard_invariants()', '0LP01', 'z_enforce_disconnect_rules_cited');
SELECT pg_temp.refuses_at('H5b … an UPDATE granted on the named day', 'GRANT UPDATE ON public.disconnect_notice_facts TO tally_app; SELECT public.assert_disconnect_guard_invariants()', '0LP01', 'disconnect_notice_facts');
SELECT pg_temp.refuses_at('H5c … weather the application may write', 'GRANT INSERT ON public.weather_forecasts TO tally_app; SELECT public.assert_disconnect_guard_invariants()', '0LP01', 'weather_forecasts');
SELECT pg_temp.admits('H6 every earlier invariant this patch refills, and the platform''s, hold', $q$SELECT public.assert_lateness_guard_invariants(), public.assert_collections_guard_invariants(),
  public.assert_enrollment_guard_invariants(), public.assert_communication_guard_invariants(), public.assert_suspense_pledge_guard_invariants(), public.assert_rule_table_invariants(), public.assert_tenant_isolation_invariants(), public.assert_no_hard_delete_invariants(),
  public.assert_core_role_invariants(), public.assert_seal_role_invariants()$q$);

SELECT 'CODEX R10 PROBE 01: ALL CHECKS PASSED; ROLLBACK FOLLOWS' AS result;
ROLLBACK;

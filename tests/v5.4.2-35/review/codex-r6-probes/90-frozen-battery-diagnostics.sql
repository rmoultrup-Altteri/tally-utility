-- Unexecuted Codex r6 source-review probe.
-- Run as owner on a FRESH clone of tally with patch-35-frozen-r6.sql strictly applied.
-- Revoke clone TEMP from PUBLIC, tally_app and tally_core before running.
-- No role changes. Fixture failures are inconclusive. Do not reuse a visited clone:
-- the separately tracked billing_runs/autovacuum permission defect can interfere.
\set ON_ERROR_STOP on
-- ============================================================================
-- BATTERY v5.4.2-35 — what lateness costs: due dates, late fees, the senior
-- delay, payment-plan breach terms (2026-12-23)
-- Run: psql -U tally -d <db-with-35> -v ON_ERROR_STOP=1 -f battery-35.sql
-- One transaction, rolled back. Fixtures as the owner (whose stamps are kept,
-- so a reader can be tested across recorded instants); every guard the
-- application meets is exercised as tally_app under app.user_id.
-- Each check names its requirement in
-- application/collections-rules-build-2026-12-23/v5.4.2-35-design.md.
--
--   V  objects, kinds, vocabularies, grants   F1 when a bill is due
--   K  the Texas rows                         F2 what a late fee is
--   C  the utility's calendar (R1)            F3 a payment plan's terms
--   S  the senior's delay (R2, R3)            D  a decision cites its rules (R4)
--   P  a plan keeps its terms (R5)            H  history, tenancy, invariants
--
-- Written before the patch: it fails first, at V1, the first object -35 creates.
--
-- Contract the patch must meet (names fixed here):
--   tables  collections_customer_classes (state_code, service_type, class_code, description, source_note)
--           payment_due_rules, late_fee_rules, payment_plan_rules          (law; key customer_class)
--           payment_due_tariffs, late_fee_tariffs, payment_plan_tariffs    (tariff; key customer_class)
--           the late-fee pair has one facet, exempt_program_codes (vocabulary program_types); the others none
--           utility_calendar_weeks (id, tenant_id, effective_from, business_days int[], staffed_days int[] (ISO 1-7),
--             reason, supersedes_id, created_at, created_by)
--           utility_calendar_days (id, tenant_id, calendar_date, is_business_day, is_staffed_day, reason,
--             supersedes_id, created_at, created_by)
--           due_date_delay_requests (id, tenant_id, customer_id, location_id, invoice_id, scope one_bill|this_and_later,
--             requested_on, state_code, service_type, system_kind, attests_residential, attests_entire_premises,
--             created_at, created_by)
--           due_date_delay_events (id, tenant_id, request_id, event_type proof_accepted|ended, occurred_on,
--             evidence_ref, reason, created_at, created_by)
--           collections_decision_rules (id, tenant_id, decision_id, state_code, service_type, system_kind,
--             customer_class, late_fee_rule_id, late_fee_tariff_id, governing_date (filled by the database), created_at)
--   columns payment_plan_terms.state_code, service_type, system_kind, customer_class, plan_rule_id, plan_tariff_id,
--           rules_cited_on (filled by the database)
--   readers utility_day_open(p_tenant uuid, p_day date, p_recorded_at timestamptz)
--             RETURNS TABLE (is_business_day boolean, is_staffed_day boolean)
--           utility_next_business_day(p_tenant uuid, p_from date, p_recorded_at timestamptz) RETURNS date (p_from itself if open)
--           invoice_due_date_as_of(p_invoice_id uuid, p_recorded_at timestamptz) RETURNS date
--           assert_lateness_guard_invariants()
--   trigger z_enforce_late_fee_rules_cited, a constraint trigger on collections_decisions, deferred to commit
--   Every refusal the patch raises itself names its requirement in brackets,
--   e.g. "[R4d]"; the checks below match on that tag. The template's own
--   refusals match on their words; constraint refusals on the constraint's name.
--
-- Settled in writing these tests (the design's wording follows them):
--   * the issue day is invoice_date, the date printed on the bill — the anchor
--     disputes already count "60 days from issue" from (-25), never the moment
--     the record was issued (first_issued_at) [R4];
--   * where a correction replaces a bill, the original is found by following
--     replaces_invoice_id to its start, however many corrections (the schema's
--     own invoice_lineage_root()) [R4];
--   * an eligible late fee always cites a law row AND a tariff row, whether the
--     law delegates or caps: a cap says the most, never the amount, and no
--     tariff row means no fee (F2) [R4a, R4b];
--   * one law and one tariff per SERVICE on the bill: a gas-and-water bill
--     cites both services' rules [R4c];
--   * a plan that is not a history load is activated only with both rows cited,
--     in force on the plan's first day or the day they were cited, whichever is later [R5b];
--   * a late fee rests on a tariff recorded before its bill was first issued, or
--     while the utility was being set up (Ryan 2026-12-23, r2) [R4j];
--   * a district's or county's minimum due days have not been read, so its law row
--     says "unverified" and no due-date tariff can be written under it, while
--     the senior delay (every owner type) still binds [F1];
--   * a correction of a bill with a delay is delayed too, from its own issue day [R3].
-- Not checked here, left to the core: that the class named is the customer's
-- (as -25); any sum or date worked out (design L4).
-- At the build: earlier batteries' eligible late fees and activated plans (-21,
-- -22, -26, -33, -34 at least) need rule citations; ci.sh gains this battery, terms-35.py and the races.
-- What one transaction cannot show is in races/lateness-35.sh.
-- ============================================================================
BEGIN;

CREATE FUNCTION pg_temp.refuses_at(p_label text, p_sql text, p_state text, p_guard text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_con text;
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'codex-r6 caught SQLSTATE=% message=%', SQLSTATE, SQLERRM;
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
    RAISE NOTICE 'codex-r6 caught SQLSTATE=% message=%', SQLSTATE, SQLERRM;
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
  RAISE NOTICE 'codex-r6 caught SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  RAISE EXCEPTION 'FAIL %: refused with % (%)', p_label, SQLSTATE, SQLERRM;
END $$;
-- u('c1') is the fixture uuid ending 35c1; id('name') a named record's uuid.
CREATE FUNCTION pg_temp.u(p_code text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('00000000-0000-4000-8000-00000000' || '35' || p_code)::uuid $$;
CREATE FUNCTION pg_temp.id(p_name text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT CASE WHEN p_name IS NULL THEN NULL ELSE md5('b35/' || p_name)::uuid END $$;
CREATE FUNCTION pg_temp.today() RETURNS date LANGUAGE sql STABLE AS $$ SELECT (now() AT TIME ZONE 'UTC')::date $$;
CREATE FUNCTION pg_temp.as_user(p_code text) RETURNS void LANGUAGE sql AS $$ SELECT set_config('app.user_id', pg_temp.u(p_code)::text, true) $$;
-- undone(): admitted, then rolled back, so one side of a boundary leaves no row.
CREATE FUNCTION pg_temp.undone(p_label text, p_sql text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
    RAISE EXCEPTION 'undo' USING ERRCODE = 'P0098';
  EXCEPTION WHEN SQLSTATE 'P0098' THEN
    RAISE NOTICE 'codex-r6 caught SQLSTATE=% message=%', SQLSTATE, SQLERRM;
    RAISE NOTICE 'PASS %', p_label;
    RETURN;
  WHEN OTHERS THEN
    RAISE NOTICE 'codex-r6 caught SQLSTATE=% message=%', SQLSTATE, SQLERRM;
    RAISE EXCEPTION 'FAIL %: refused with % (%)', p_label, SQLSTATE, SQLERRM;
  END;
END $$;
-- chk(): the statement, with what is checked at commit checked at its end.
CREATE FUNCTION pg_temp.chk(p_sql text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT 'SET CONSTRAINTS ALL DEFERRED; ' || p_sql || '; SET CONSTRAINTS ALL IMMEDIATE'
$$;
-- law(): the Texas gas law row of a table for an owner type and class.
CREATE FUNCTION pg_temp.law(p_table text, p_owner text, p_class text, p_on date DEFAULT DATE '2026-06-01') RETURNS uuid LANGUAGE plpgsql STABLE AS $$
DECLARE v uuid;
BEGIN
  EXECUTE format('SELECT id FROM public.%I WHERE state_code = ''TX'' AND service_type = ''gas'' AND customer_class = $1 AND $2 = ANY (owner_types)
                   AND daterange(effective_from, effective_to, ''[)'') @> $3', p_table) INTO v USING p_class, p_owner, p_on;
  RETURN v;
END $$;
-- lawrow(): a law row of the special districts (a4), as SQL (the owner writes law).
CREATE FUNCTION pg_temp.lawrow(p_name text, p_table text, p_kind text, p_class text, p_doc jsonb, p_from date DEFAULT DATE '2026-01-01',
                               p_owner text DEFAULT 'special_district', p_service text DEFAULT 'gas') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.%I (id, state_code, service_type, owner_types, system_kinds, commission_jurisdiction, customer_class,
                     effective_from, source_note, terms_kind, terms_version, terms_source)
                   VALUES (%L, 'TX', %L, %L, '{distribution}', NULL, %L, %L, 'battery rule', %L, 1, %L)$q$,
                p_table, pg_temp.id(p_name), p_service, ARRAY[p_owner], p_class, p_from, p_kind, p_doc::text)
$$;
-- tar(): a tariff row, as SQL.
CREATE FUNCTION pg_temp.tar(p_name text, p_table text, p_tenant text, p_class text, p_from date, p_doc jsonb,
                            p_service text DEFAULT 'gas') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.%I (id, tenant_id, state_code, service_type, system_kind, customer_class, effective_from, tariff_reference,
                     terms_kind, terms_version, terms_source)
                   VALUES (%L, %L, 'TX', %L, 'distribution', %L, %L, 'battery tariff', %L, 1, %L)$q$,
                p_table, pg_temp.id(p_name), pg_temp.u(p_tenant), p_service, p_class, p_from,
                replace(p_table, '_tariffs', '_tariff'), p_doc::text)
$$;
CREATE FUNCTION pg_temp.close(p_table text, p_id uuid, p_to date) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('UPDATE public.%I SET effective_to = %L WHERE id = %L', p_table, p_to, p_id)
$$;
-- due(), fee(), plan(): tariff documents, their sections replaced as asked.
CREATE FUNCTION pg_temp.due(p_over jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT '{"citation": "Battery tariff, payment", "due": {"kind": "days_after_issue", "days": 15}, "roll": "next_business_day"}'::jsonb || p_over
$$;
CREATE FUNCTION pg_temp.fee(p_over jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT '{"citation": "Battery tariff, late charge", "charged": "yes", "type": "penalty", "amount": {"kind": "percent", "percent": 5},
           "base": {"kind": "current_bill"}, "attaches": {"kind": "days_after_due", "days": 1}, "exempt_programs": {"codes": []}}'::jsonb || p_over
$$;
CREATE FUNCTION pg_temp.plan(p_over jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT '{"citation": "Battery tariff, payment plans",
           "breach": {"missed_installments": 1, "new_arrears": {"kind": "any"}, "late_current_bills": {"kind": "not_a_trigger"}},
           "grace_days": 0, "on_breach": {"full_balance_due": true}, "one_time_penalty": {"kind": "none"}}'::jsonb || p_over
$$;
-- dec(): a late-fee decision, as SQL. cite(): one rule it read.
CREATE FUNCTION pg_temp.dec(p_name text, p_customer text, p_invoice text, p_eval date, p_tenant text DEFAULT 'a1',
                            p_outcome text DEFAULT 'eligible', p_sup text DEFAULT NULL, p_act text DEFAULT 'late_fee') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, evaluation_date, outcome,
                     active_conditions, unevaluable_conditions, governing_condition, valid_until, supersedes_id, inputs, inputs_fingerprint, calculated_by)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L, %L, NULL, %L, %L, '{"bat35": true}', %L, 'core bat35')$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.u(p_customer), p_act, pg_temp.u(p_invoice), p_eval, p_outcome,
                '{}'::text[], CASE WHEN p_outcome = 'unevaluable' THEN ARRAY['no_rule_in_force'] ELSE '{}'::text[] END,
                CASE WHEN p_outcome = 'eligible' THEN p_eval + 30 END, pg_temp.id(p_sup), 'fp-' || p_name)
$$;
CREATE FUNCTION pg_temp.cite(p_dec text, p_rule uuid, p_tariff uuid, p_class text DEFAULT 'residential', p_tenant text DEFAULT 'a1',
                             p_service text DEFAULT 'gas', p_state text DEFAULT 'TX') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.collections_decision_rules (tenant_id, decision_id, state_code, service_type, system_kind, customer_class, late_fee_rule_id, late_fee_tariff_id)
                   VALUES (%L, %L, %L, %L, 'distribution', %L, %L, %L)$q$,
                pg_temp.u(p_tenant), pg_temp.id(p_dec), p_state, p_service, p_class, p_rule, p_tariff)
$$;
-- fees(): a decision with its law and tariff cited, checked as at commit.
CREATE FUNCTION pg_temp.fees(p_name text, p_customer text, p_invoice text, p_eval date, p_rule uuid, p_tariff uuid,
                             p_class text DEFAULT 'residential', p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT pg_temp.chk(pg_temp.dec(p_name, p_customer, p_invoice, p_eval, p_tenant) || '; '
                     || pg_temp.cite(p_name, p_rule, NULL, p_class, p_tenant) || '; ' || pg_temp.cite(p_name, NULL, p_tariff, p_class, p_tenant))
$$;
-- week(), day(): the calendar. req(), rev(): the senior's request and its events.
CREATE FUNCTION pg_temp.week(p_name text, p_from date, p_business int[], p_staffed int[], p_at timestamptz DEFAULT now(),
                             p_sup text DEFAULT NULL, p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.utility_calendar_weeks (id, tenant_id, effective_from, business_days, staffed_days, reason, supersedes_id, created_at)
                   VALUES (%L, %L, %L, %L, %L, 'bat35 hours', %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), p_from, p_business, p_staffed, pg_temp.id(p_sup), p_at)
$$;
CREATE FUNCTION pg_temp.day(p_name text, p_day date, p_business boolean, p_staffed boolean, p_at timestamptz DEFAULT now(),
                            p_sup text DEFAULT NULL, p_reason text DEFAULT 'bat35 closure', p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.utility_calendar_days (id, tenant_id, calendar_date, is_business_day, is_staffed_day, reason, supersedes_id, created_at)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), p_day, p_business, p_staffed, p_reason, pg_temp.id(p_sup), p_at)
$$;
CREATE FUNCTION pg_temp.req(p_name text, p_customer text, p_loc text, p_invoice text, p_scope text, p_on date, p_at timestamptz DEFAULT now(),
                            p_residential boolean DEFAULT true, p_entire boolean DEFAULT true, p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.due_date_delay_requests (id, tenant_id, customer_id, location_id, invoice_id, scope, requested_on, state_code, service_type,
                     system_kind, attests_residential, attests_entire_premises, created_at)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, 'TX', 'gas', 'distribution', %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.u(p_customer), pg_temp.u(p_loc), pg_temp.u(p_invoice), p_scope, p_on, p_residential, p_entire, p_at)
$$;
CREATE FUNCTION pg_temp.rev(p_req text, p_type text, p_on date, p_at timestamptz DEFAULT now(), p_evidence text DEFAULT 'driver licence seen, born 1963',
                            p_reason text DEFAULT 'bat35 reason', p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.due_date_delay_events (tenant_id, request_id, event_type, occurred_on, evidence_ref, reason, created_at)
                   VALUES (%L, %L, %L, %L, %L, %L, %L)$q$,
                pg_temp.u(p_tenant), pg_temp.id(p_req), p_type, p_on, CASE WHEN p_type = 'proof_accepted' THEN p_evidence END, p_reason, p_at)
$$;
CREATE FUNCTION pg_temp.due_on(p_invoice text, p_at timestamptz DEFAULT now()) RETURNS date LANGUAGE plpgsql STABLE AS $$
BEGIN
  RETURN public.invoice_due_date_as_of(pg_temp.u(p_invoice), p_at);
END $$;
-- reads(): as SQL, fails unless the bill reads the day given.
CREATE FUNCTION pg_temp.must_read(p_invoice text, p_day date) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF pg_temp.due_on(p_invoice) IS DISTINCT FROM p_day THEN
    RAISE EXCEPTION 'bill % reads %, not %', p_invoice, pg_temp.due_on(p_invoice), p_day;
  END IF;
END $$;
CREATE FUNCTION pg_temp.reads(p_invoice text, p_day date) RETURNS text LANGUAGE sql STABLE AS $$ SELECT format('SELECT pg_temp.must_read(%L, %L)', p_invoice, p_day) $$;
-- newbill(): bill(), as SQL.
CREATE FUNCTION pg_temp.newbill(p_id text, p_customer text, p_loc text, p_date date, p_due date, p_replaces text DEFAULT NULL, p_services text[] DEFAULT '{gas}')
RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('SET CONSTRAINTS ALL DEFERRED; SELECT pg_temp.bill(%L, %L, %L, %L, %L, %L, ''a1'', %L); SET CONSTRAINTS ALL IMMEDIATE', p_id, p_customer, p_loc, p_date, p_due, p_replaces, p_services)
$$;
-- onrecord(): as SQL (the owner's), the instant a late-fee tariff was recorded.
CREATE FUNCTION pg_temp.onrecord(p_name text, p_at timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('ALTER TABLE public.late_fee_tariffs DISABLE TRIGGER USER; UPDATE public.late_fee_tariffs SET created_at = %L WHERE id = %L', p_at, pg_temp.id(p_name))
$$;
-- a5(): a plan written for a1's c1, moved to a5's c7 (the utility being set up).
CREATE FUNCTION pg_temp.a5(p_sql text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT replace(replace(p_sql, pg_temp.u('a1')::text, pg_temp.u('a5')::text), pg_temp.u('c1')::text, pg_temp.u('c7')::text)
$$;
-- issued(): as SQL (the owner's), the instant a bill first went out.
CREATE FUNCTION pg_temp.issued(p_id text, p_at timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('UPDATE public.invoices SET first_issued_at = %L WHERE id = %L', p_at, pg_temp.u(p_id))
$$;
-- enr(), terms(), inst(), act(): a payment plan (as battery-33).
CREATE FUNCTION pg_temp.enr(p_name text, p_customer text, p_start date) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, effective_end_date, expiry_type)
                   VALUES (%L, %L, %L, 'payment_arrangement', %L, NULL, 'calendar')$q$, pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.u(p_customer), p_start)
$$;
CREATE FUNCTION pg_temp.terms(p_enr text, p_rule uuid, p_tariff uuid, p_class text DEFAULT 'residential') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.payment_plan_terms (enrollment_id, tenant_id, covered_amount, current_bills_required, state_code, service_type, system_kind,
                     customer_class, plan_rule_id, plan_tariff_id)
                   VALUES (%L, %L, 100.00, true, 'TX', 'gas', 'distribution', %L, %L, %L)$q$,
                pg_temp.id(p_enr), pg_temp.u('a1'), p_class, p_rule, p_tariff)
$$;
CREATE FUNCTION pg_temp.inst(p_enr text, p_due date) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.payment_plan_installments (tenant_id, enrollment_id, installment_number, due_date, amount) VALUES (%L, %L, 1, %L, 100.00)$q$,
                pg_temp.u('a1'), pg_temp.id(p_enr), p_due)
$$;
CREATE FUNCTION pg_temp.act(p_enr text, p_load boolean DEFAULT false) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason, is_load)
                   SELECT tenant_id, id, 'active', effective_start_date, 'bat35 signed', %L FROM public.customer_program_enrollments WHERE id = %L$q$,
                p_load, pg_temp.id(p_enr))
$$;
CREATE FUNCTION pg_temp.snap(p_inv uuid, p_valid date, p_rec timestamptz) RETURNS void LANGUAGE plpgsql AS $$
DECLARE i public.invoices%ROWTYPE;
BEGIN
  SELECT * INTO i FROM public.invoices WHERE id = p_inv;
  INSERT INTO public.invoice_calculation_snapshots
    (tenant_id, invoice_id, billing_run_id, valid_at, recorded_at, snapshot_schema_version, formula_version,
     rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items)
  VALUES (i.tenant_id, i.id, i.billing_run_id, p_valid, p_rec, 'v1', 'bat35',
     '{"rate_schedule_id":null,"rate_schedule_version_id":null,"rate_schedule_code":null,"customer_type":null,"partial_period_policy":null,"items":[]}',
     '{"pga_factor":null,"btu_factor":null,"pressure_factor":null,"temperature_factor":null,"meter_multiplier":null,"factor_stack_intermediates":{}}',
     '{"applied":false}', '{"jurisdictions":[],"exemptions":[],"franchise_fees":[]}', '{"reads":[]}',
     jsonb_build_object('customer_id', i.customer_id, 'customer_class', null, 'location_id', i.location_id, 'premise_zones', '{}'::jsonb),
     jsonb_build_object('period_start', i.period_start, 'period_end', i.period_end, 'days_in_period', i.period_end - i.period_start + 1, 'proration_policy', null),
     (SELECT coalesce(jsonb_agg(jsonb_build_object('invoice_line_item_id', l.id, 'charge_type', l.charge_type, 'amount', l.amount)), '[]'::jsonb)
        FROM public.invoice_line_items l WHERE l.invoice_id = i.id));
END $$;
-- bill(): an issued bill of $100 a service, dated and due as given; a correction
-- voids the bill it replaces first, and sits on its own correction run. Its record is
-- issued now, months after its printed date: only invoice_date is the issue day.
CREATE FUNCTION pg_temp.bill(p_id text, p_customer text, p_loc text, p_date date, p_due date, p_replaces text DEFAULT NULL,
                             p_tenant text DEFAULT 'a1', p_services text[] DEFAULT '{gas}', p_issue boolean DEFAULT true) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_first date := p_date;  -- a correction covers its original's period
BEGIN
  IF p_replaces IS NOT NULL THEN
    SELECT i.period_end + 1 INTO v_first FROM public.invoices i WHERE i.id = pg_temp.u(p_replaces);
    INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
    VALUES (pg_temp.u(p_tenant), pg_temp.u(p_customer), least(p_date, pg_temp.today()), 'charge', 'B35-' || p_replaces, 100.00, 'invoice', pg_temp.u(p_replaces));
    PERFORM pg_temp.as_user('b1');
    PERFORM public.void_invoice(pg_temp.u(p_replaces), pg_temp.u('b1'), 'wrong_rate', 'bat35 correction', true);
    INSERT INTO public.billing_runs (id, tenant_id, run_number, billing_period, period_start, period_end, run_type, status, started_at, correction_rate_mode)
    VALUES (pg_temp.id('run/' || p_id), pg_temp.u(p_tenant), 'B35-RUN-' || p_id, to_char(v_first - 1, 'YYYY-MM'), date_trunc('month', v_first - 1)::date, v_first - 1,
            'correction', 'in_progress', now(), 'historical');
    INSERT INTO public.correction_run_targets (tenant_id, billing_run_id, voided_invoice_id, meter_id, customer_id, rate_date_mode, rate_date_override)
    SELECT pg_temp.u(p_tenant), pg_temp.id('run/' || p_id), pg_temp.u(p_replaces), m.id, pg_temp.u(p_customer), 'custom', v_first - 1
      FROM public.meters m WHERE m.location_id = pg_temp.u(p_loc);
  END IF;
  INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, billing_run_id, invoice_type, replaces_invoice_id, invoice_date, billing_period,
                               period_start, period_end, due_date, amount_due)
  VALUES (pg_temp.u(p_id), pg_temp.u(p_tenant), 'B35-' || p_id, pg_temp.u(p_customer), pg_temp.u(p_loc),
          CASE WHEN p_replaces IS NOT NULL THEN pg_temp.id('run/' || p_id) END, CASE WHEN p_replaces IS NULL THEN 'regular' ELSE 'correction' END, CASE WHEN p_replaces IS NOT NULL THEN pg_temp.u(p_replaces) END,
          p_date, to_char(v_first - 1, 'YYYY-MM'), date_trunc('month', v_first - 1)::date, v_first - 1, p_due, 100.00 * cardinality(p_services));
  INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class)
  SELECT pg_temp.u(p_tenant), pg_temp.u(p_id), s.n - 1, s.svc, 'base_charge', s.svc || ' service', 100.00, 100.00, 'regulated'
    FROM unnest(p_services) WITH ORDINALITY s(svc, n);
  IF p_issue THEN
    PERFORM pg_temp.snap(pg_temp.u(p_id), v_first - 1, now());
    UPDATE public.invoices SET status = 'pending' WHERE id = pg_temp.u(p_id);
  END IF;
END $$;
DO $$
DECLARE f regprocedure;
BEGIN
  FOR f IN SELECT p.oid::regprocedure FROM pg_proc p WHERE p.pronamespace = pg_my_temp_schema() LOOP
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app', f);
  END LOOP;
END $$;

-- ============================================================== fixtures (owner)
-- a1 a city gas and water system, live; a2 an investor-owned gas system (16 TAC
-- 7.45 binds it); a3 a second city with nothing entered; a4 a special district
-- (its law below is the battery's own, in other states' shapes).
-- b1-b4 their operators. Customers: c1 (a1, the senior, premises d1 and d5),
-- c2 (a1, a small shop, d2), c3 (a2, d3), c4 (a3, d4), c5 (a1, d6), c6 (a4, d7).
-- a1's late fee goes from 5% to 10% on 2026-07-01. Bills of c1 at d1:
--   01 issued June 16, 02 July 1 (the first day of 10%), 03 June 30 (the last of 5%),
--   05 June 20, corrected by 04 on July 10, corrected again by 06 on July 20,
--   0f July 12 (gas and water), 1d August 1, 1e August 3, 1a August 5 (gas and a
--   general charge), 1b August 6 (a general charge only), 19 December 20 (after the
--   end of the delay was recorded), 1f Nov 20 (water only).
-- a5 a city still being set up (its go-live is today), its ownership record from
-- December 10: customer c7 at d8, bills 20 (Dec 1) and 21 (Dec 12), operator b5.
-- The senior's: 0b Oct 16, 0a Nov 16 (the bill named), 0c Dec 16, 0e Dec 18 (due
-- Jan 20 as printed), 11 Dec 18; 0d Nov 16 at c1's other premise.
INSERT INTO public.tenants (id, name, slug, cutover_date) VALUES
  (pg_temp.u('a1'), 'T1 City Gas 35', 'bat35-t1', DATE '2025-01-01'),
  (pg_temp.u('a2'), 'T2 Gasco 35', 'bat35-t2', DATE '2025-01-01'),
  (pg_temp.u('a3'), 'T3 Town Gas 35', 'bat35-t3', DATE '2025-01-01'),
  (pg_temp.u('a4'), 'T4 District Gas 35', 'bat35-t4', DATE '2025-01-01'),
  (pg_temp.u('a5'), 'T5 New City Gas 35', 'bat35-t5', (now() AT TIME ZONE 'UTC')::date);
INSERT INTO public.users (id, tenant_id, display_name, email, role, is_active) VALUES
  (pg_temp.u('b1'), pg_temp.u('a1'), 'Op1', 'op1@bat35.test', 'operator', true),
  (pg_temp.u('b2'), pg_temp.u('a2'), 'Op2', 'op2@bat35.test', 'operator', true),
  (pg_temp.u('b3'), pg_temp.u('a3'), 'Op3', 'op3@bat35.test', 'operator', true),
  (pg_temp.u('b4'), pg_temp.u('a4'), 'Op4', 'op4@bat35.test', 'operator', true),
  (pg_temp.u('b5'), pg_temp.u('a5'), 'Op5', 'op5@bat35.test', 'operator', true);
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES
  (pg_temp.u('c1'), pg_temp.u('a1'), 'B35-C1', 'residential'),
  (pg_temp.u('c2'), pg_temp.u('a1'), 'B35-C2', 'small_commercial'),
  (pg_temp.u('c3'), pg_temp.u('a2'), 'B35-C3', 'residential'),
  (pg_temp.u('c4'), pg_temp.u('a3'), 'B35-C4', 'residential'),
  (pg_temp.u('c5'), pg_temp.u('a1'), 'B35-C5', 'residential'),
  (pg_temp.u('c6'), pg_temp.u('a4'), 'B35-C6', 'small_commercial'),
  (pg_temp.u('c7'), pg_temp.u('a5'), 'B35-C7', 'residential');
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES
  (pg_temp.u('d1'), pg_temp.u('a1'), pg_temp.u('c1'), 'L1', '1 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d2'), pg_temp.u('a1'), pg_temp.u('c2'), 'L2', '2 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d3'), pg_temp.u('a2'), pg_temp.u('c3'), 'L3', '3 Main', 'Austin', 'TX', '78701'),
  (pg_temp.u('d4'), pg_temp.u('a3'), pg_temp.u('c4'), 'L4', '4 Main', 'Smalltown', 'TX', '75001'),
  (pg_temp.u('d5'), pg_temp.u('a1'), pg_temp.u('c1'), 'L5', '5 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d6'), pg_temp.u('a1'), pg_temp.u('c5'), 'L6', '6 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d7'), pg_temp.u('a4'), pg_temp.u('c6'), 'L7', '7 Main', 'Lakeside', 'TX', '78669'),
  (pg_temp.u('d8'), pg_temp.u('a5'), pg_temp.u('c7'), 'L8', '8 Main', 'Newtown', 'TX', '75002');
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT pg_temp.u(v.code), v.kind, 'TX', 'TX-B35-' || upper(v.code), 'Battery place 35 ' || v.code, s.id, DATE '2000-01-01', 'battery-35 fixture'
  FROM public.places s, (VALUES ('a7', 'municipality'), ('a8', 'municipality'), ('a6', 'municipality'), ('a9', 'special_purpose_district')) v(code, kind)
 WHERE s.kind_code = 'state' AND s.state_code = 'TX';
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction,
                                             owning_place_id, effective_from, evidence_reference, evidence_date) VALUES
  (pg_temp.u('a1'), 'gas', 'distribution', 'TX', 'municipal', false, pg_temp.u('a7'), DATE '2000-01-01', 'Battery charter 1', DATE '2000-01-01'),
  (pg_temp.u('a1'), 'water', 'distribution', 'TX', 'municipal', false, pg_temp.u('a7'), DATE '2000-01-01', 'Battery charter 1', DATE '2000-01-01'),
  (pg_temp.u('a2'), 'gas', 'distribution', 'TX', 'investor_owned', true, NULL, DATE '2000-01-01', 'RRC certificate bat35', DATE '2000-01-01'),
  (pg_temp.u('a3'), 'gas', 'distribution', 'TX', 'municipal', false, pg_temp.u('a8'), DATE '2000-01-01', 'Battery charter 3', DATE '2000-01-01'),
  (pg_temp.u('a4'), 'gas', 'distribution', 'TX', 'special_district', false, pg_temp.u('a9'), DATE '2000-01-01', 'Battery district order', DATE '2000-01-01'),
  (pg_temp.u('a5'), 'gas', 'distribution', 'TX', 'municipal', false, pg_temp.u('a6'), DATE '2026-12-10', 'Battery charter 5', DATE '2026-12-10');
INSERT INTO public.meters (id, tenant_id, meter_number, location_id, service_type) VALUES
  (pg_temp.u('e1'), pg_temp.u('a1'), 'B35-M1', pg_temp.u('d1'), 'gas'),
  (pg_temp.u('e5'), pg_temp.u('a1'), 'B35-M5', pg_temp.u('d5'), 'gas'),
  (pg_temp.u('e6'), pg_temp.u('a1'), 'B35-M6', pg_temp.u('d6'), 'gas');
SELECT pg_temp.bill('01', 'c1', 'd1', DATE '2026-06-16', DATE '2026-07-01');
SELECT pg_temp.bill('02', 'c1', 'd1', DATE '2026-07-01', DATE '2026-07-16');
SELECT pg_temp.bill('03', 'c1', 'd1', DATE '2026-06-30', DATE '2026-07-15');
SELECT pg_temp.bill('05', 'c1', 'd1', DATE '2026-06-20', DATE '2026-07-06');
SELECT pg_temp.bill('04', 'c1', 'd1', DATE '2026-07-10', DATE '2026-07-27', '05');
-- 04's issue is checked while it is the live correction, before 06 replaces it.
SET CONSTRAINTS ALL IMMEDIATE;
SET CONSTRAINTS ALL DEFERRED;
SELECT pg_temp.bill('06', 'c1', 'd1', DATE '2026-07-20', DATE '2026-08-04', '04');
SELECT pg_temp.bill('07', 'c2', 'd2', DATE '2026-07-05', DATE '2026-07-20');
SELECT pg_temp.bill('08', 'c3', 'd3', DATE '2026-11-16', DATE '2026-12-01', NULL, 'a2');
SELECT pg_temp.bill('09', 'c4', 'd4', DATE '2026-07-05', DATE '2026-07-20', NULL, 'a3');
SELECT pg_temp.bill('0a', 'c1', 'd1', DATE '2026-11-16', DATE '2026-12-01');
SELECT pg_temp.bill('0b', 'c1', 'd1', DATE '2026-10-16', DATE '2026-11-02');
SELECT pg_temp.bill('0c', 'c1', 'd1', DATE '2026-12-16', DATE '2026-12-31');
SELECT pg_temp.bill('0d', 'c1', 'd5', DATE '2026-11-16', DATE '2026-12-01');
SELECT pg_temp.bill('0e', 'c1', 'd1', DATE '2026-12-18', DATE '2027-01-20');
SELECT pg_temp.bill('0f', 'c1', 'd1', DATE '2026-07-12', DATE '2026-07-27', NULL, 'a1', '{gas,water}');
SELECT pg_temp.bill('10', 'c6', 'd7', DATE '2026-09-05', DATE '2026-09-21', NULL, 'a4');
SELECT pg_temp.bill('11', 'c1', 'd1', DATE '2026-12-18', DATE '2027-01-02');
SELECT pg_temp.bill('12', 'c5', 'd6', DATE '2026-11-16', DATE '2026-12-01');
SELECT pg_temp.bill('13', 'c5', 'd6', DATE '2026-12-16', DATE '2026-12-31');
SELECT pg_temp.bill('14', 'c5', 'd6', DATE '2026-10-01', DATE '2026-10-16');
SELECT pg_temp.bill('15', 'c5', 'd6', DATE '2026-09-01', DATE '2026-09-16');
SELECT pg_temp.bill('17', 'c5', 'd6', DATE '2026-12-01', DATE '2026-12-16', NULL, 'a1', '{gas}', false);
SELECT pg_temp.bill('1d', 'c1', 'd1', DATE '2026-08-01', DATE '2026-08-17');
SELECT pg_temp.bill('1e', 'c1', 'd1', DATE '2026-08-03', DATE '2026-08-18');
SELECT pg_temp.bill('1f', 'c1', 'd1', DATE '2026-11-20', DATE '2026-12-05', NULL, 'a1', '{water}');
SELECT pg_temp.bill('1a', 'c1', 'd1', DATE '2026-08-05', DATE '2026-08-20', NULL, 'a1', '{gas,general}');
SELECT pg_temp.bill('19', 'c1', 'd1', DATE '2026-12-20', DATE '2027-01-04');
SELECT pg_temp.bill('1b', 'c1', 'd1', DATE '2026-08-06', DATE '2026-08-21', NULL, 'a1', '{general}');
SELECT pg_temp.bill('20', 'c7', 'd8', DATE '2026-12-01', DATE '2026-12-16', NULL, 'a5');
SELECT pg_temp.bill('21', 'c7', 'd8', DATE '2026-12-12', DATE '2026-12-27', NULL, 'a5');
SELECT pg_temp.bill('25', 'c6', 'd7', DATE '2026-11-05', DATE '2026-11-20', NULL, 'a4');
SELECT pg_temp.bill('26', 'c5', 'd6', DATE '2026-12-16', DATE '2026-12-31');
--@fixtures-end
-- The fixtures' deferred checks run here, as the owner; immediate from here on
-- (chk() defers and flushes its own).
SET CONSTRAINTS ALL IMMEDIATE;

-- ============================================================== V objects, kinds, vocabularies, grants
SELECT pg_temp.ok('V1 the twelve tables exist',
  (SELECT count(*) FROM pg_class WHERE relnamespace = 'public'::regnamespace AND relkind = 'r'
     AND relname IN ('collections_customer_classes', 'payment_due_rules', 'payment_due_tariffs', 'late_fee_rules', 'late_fee_tariffs',
                     'payment_plan_rules', 'payment_plan_tariffs', 'utility_calendar_weeks', 'utility_calendar_days',
                     'due_date_delay_requests', 'due_date_delay_events', 'collections_decision_rules')) = 12);
SELECT pg_temp.ok('V2 a plan''s terms gain their seven columns',
  (SELECT count(*) FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'payment_plan_terms'
     AND column_name IN ('state_code', 'service_type', 'system_kind', 'customer_class', 'plan_rule_id', 'plan_tariff_id', 'rules_cited_on')) = 7);
SELECT pg_temp.ok('V3 the six kinds are registered, three law and three tariff, each open to new rows',
  (SELECT count(*) = 6 AND bool_and(accepts_new_rows AND rule_role = CASE WHEN terms_kind LIKE '%\_tariff' THEN 'tariff' ELSE 'law' END)
     FROM public.rule_term_schemas WHERE terms_version = 1
      AND terms_kind IN ('payment_due', 'payment_due_tariff', 'late_fee', 'late_fee_tariff', 'payment_plan', 'payment_plan_tariff')));
SELECT pg_temp.ok('V4 the registered schemas carry the committed files'' ids, and a hash (lawfiles W4 compares their text)',
  (SELECT bool_and(schema_hash ~ '^sha256:[0-9a-f]{64}$'
                   AND json_schema ->> '$id' = format('https://tally-utility/law/%s/%s.v1.schema.json', replace(terms_kind, '_tariff', ''), terms_kind))
          AND count(*) = 6
     FROM public.rule_term_schemas WHERE terms_version = 1
      AND terms_kind IN ('payment_due', 'payment_due_tariff', 'late_fee', 'late_fee_tariff', 'payment_plan', 'payment_plan_tariff')));
SELECT pg_temp.ok('V5 the late-fee kinds have the one facet, the exempt programs, checked against the programs; the other four have none',
  (SELECT count(*) = 2 AND bool_and(terms_kind IN ('late_fee', 'late_fee_tariff') AND facet_name = 'exempt_program_codes' AND facet_type = 'text[]'
                                    AND vocabulary_table = 'program_types' AND json_path = '$.exempt_programs.codes[*]')
     FROM public.rule_term_facets WHERE terms_kind IN ('payment_due', 'payment_due_tariff', 'late_fee', 'late_fee_tariff', 'payment_plan', 'payment_plan_tariff')));
SELECT pg_temp.ok('V6 the six tables are on the template, keyed by class, each tariff measured against its own family''s law',
  (SELECT count(*) = 6 AND bool_and(area_key = '{customer_class}' AND NOT adopts_legacy_rows AND insert_check IS NOT NULL
          AND CASE WHEN rule_role = 'tariff' THEN compare_function IS NOT NULL
                        AND law_table::text = replace(table_name::text, '_tariffs', '_rules')
                   ELSE law_table IS NULL AND compare_function IS NULL AND close_floor IS NOT NULL END)
     FROM public.rule_tables WHERE table_name::text IN ('payment_due_rules', 'payment_due_tariffs', 'late_fee_rules', 'late_fee_tariffs', 'payment_plan_rules', 'payment_plan_tariffs')));
SELECT pg_temp.ok('V7 … the cited tariffs have a close floor too',
  (SELECT count(*) = 2 FROM public.rule_tables WHERE table_name::text IN ('late_fee_tariffs', 'payment_plan_tariffs') AND close_floor IS NOT NULL));
SELECT pg_temp.ok('V8 one vocabulary of four Texas gas classes for the three families',
  (SELECT array_agg(class_code ORDER BY class_code) = ARRAY['governmental', 'other', 'residential', 'small_commercial']
     FROM public.collections_customer_classes WHERE state_code = 'TX' AND service_type = 'gas'));
SELECT pg_temp.ok('V9 each law table''s class is a foreign key into it',
  (SELECT count(DISTINCT conrelid) = 3 FROM pg_constraint WHERE contype = 'f' AND confrelid = 'public.collections_customer_classes'::regclass
      AND conrelid IN ('public.payment_due_rules'::regclass, 'public.late_fee_rules'::regclass, 'public.payment_plan_rules'::regclass)));
SELECT pg_temp.ok('V10 the law and the vocabulary are the platform''s: the application reads them and writes none',
  (SELECT bool_and(has_table_privilege('tally_app', t, 'SELECT') AND NOT has_table_privilege('tally_app', t, 'INSERT')
                   AND NOT has_table_privilege('tally_app', t, 'UPDATE') AND NOT has_table_privilege('tally_app', t, 'DELETE'))
     FROM unnest(ARRAY['public.collections_customer_classes', 'public.payment_due_rules', 'public.late_fee_rules', 'public.payment_plan_rules']) t));
SELECT pg_temp.ok('V11 the application adds the calendar, the requests, their events and the citations, and edits or deletes none of them',
  (SELECT bool_and(has_table_privilege('tally_app', t, 'INSERT') AND has_table_privilege('tally_app', t, 'SELECT')
                   AND NOT has_table_privilege('tally_app', t, 'UPDATE') AND NOT has_table_privilege('tally_app', t, 'DELETE')
                   AND NOT has_table_privilege('tally_app', t, 'TRUNCATE'))
     FROM unnest(ARRAY['public.utility_calendar_weeks', 'public.utility_calendar_days', 'public.due_date_delay_requests',
                       'public.due_date_delay_events', 'public.collections_decision_rules']) t));
SELECT pg_temp.ok('V12 the core reads all of it and writes none',
  (SELECT bool_and(has_table_privilege('tally_core', t, 'SELECT') AND NOT has_table_privilege('tally_core', t, 'INSERT'))
     FROM unnest(ARRAY['public.payment_due_rules', 'public.payment_due_tariffs', 'public.late_fee_rules', 'public.late_fee_tariffs', 'public.payment_plan_rules',
                       'public.payment_plan_tariffs', 'public.utility_calendar_weeks', 'public.utility_calendar_days', 'public.due_date_delay_requests',
                       'public.due_date_delay_events', 'public.collections_decision_rules']) t));

-- ============================================================== K the Texas rows
CREATE TEMP TABLE k35 (tbl text, owners text[], class text, from_date date, doc jsonb);
INSERT INTO k35 VALUES
  ('payment_due_rules', '{cooperative,investor_owned}', 'residential', DATE '2004-07-12',
   '{"governs": "law", "citation": "16 TAC 7.45(4)(A); Tex. Util. Code 182.002",
     "minimum_days": {"kind": "days", "days": 15, "citation": "16 TAC 7.45(4)(A)"},
     "delay_on_request": {"kind": "until_day", "minimum_age": 60, "until_day": 25, "scopes": ["one_bill", "this_and_later"],
                          "conditions": ["residential_customer", "occupies_entire_premises"], "citation": "Tex. Util. Code 182.001-182.003"}}'),
  ('payment_due_rules', '{cooperative,investor_owned}', 'small_commercial', DATE '2004-07-12',
   '{"governs": "law", "citation": "16 TAC 7.45(4)(A)",
     "minimum_days": {"kind": "days", "days": 15, "citation": "16 TAC 7.45(4)(A)"},
     "delay_on_request": {"kind": "none", "citation": "Tex. Util. Code 182.002(b)(1)"}}'),
  ('payment_due_rules', '{municipal}', 'residential', DATE '1997-09-01',
   '{"governs": "law", "citation": "Tex. Util. Code 182.002",
     "minimum_days": {"kind": "none", "citation": "Tex. Util. Code 101.003(7)"},
     "delay_on_request": {"kind": "until_day", "minimum_age": 60, "until_day": 25, "scopes": ["one_bill", "this_and_later"],
                          "conditions": ["residential_customer", "occupies_entire_premises"], "citation": "Tex. Util. Code 182.001-182.003"}}'),
  ('payment_due_rules', '{political_subdivision,special_district}', 'residential', DATE '1997-09-01',
   '{"governs": "law", "citation": "Tex. Util. Code 182.002",
     "minimum_days": {"kind": "unverified", "note": "Whether 16 TAC 7.45 binds a district or county gas system has not been read."},
     "delay_on_request": {"kind": "until_day", "minimum_age": 60, "until_day": 25, "scopes": ["one_bill", "this_and_later"],
                          "conditions": ["residential_customer", "occupies_entire_premises"], "citation": "Tex. Util. Code 182.001-182.003"}}'),
  ('payment_plan_rules', '{cooperative,investor_owned}', 'residential', DATE '2004-07-12',
   '{"governs": "law", "citation": "16 TAC 7.45(2)(D)(iv)",
     "one_time_penalty": {"kind": "percent", "percent": 5, "barred_on_utility_error": true, "citation": "16 TAC 7.45(2)(D)(iv)"},
     "finance_charge": {"kind": "not_allowed", "citation": "16 TAC 7.45(2)(D)(iv)"}}');
SELECT pg_temp.ok('K1 the rows that state law hold exactly these documents, for these owners, from these dates, open-ended',
  (SELECT count(*) = 5 FROM k35 k WHERE k.doc = (
     SELECT x.terms FROM (SELECT 'payment_due_rules' AS tbl, state_code, service_type, owner_types, system_kinds, customer_class, effective_from, effective_to, terms FROM public.payment_due_rules
                          UNION ALL SELECT 'payment_plan_rules', state_code, service_type, owner_types, system_kinds, customer_class, effective_from, effective_to, terms FROM public.payment_plan_rules) x
      WHERE x.tbl = k.tbl AND x.state_code = 'TX' AND x.service_type = 'gas' AND x.owner_types = k.owners AND x.system_kinds = '{distribution}'
        AND x.customer_class = k.class AND x.effective_from = k.from_date AND x.effective_to IS NULL)));
SELECT pg_temp.ok('K2 seven due-date rows, four late-fee rows and six plan rows, all Texas gas: no other state or service is claimed',
  (SELECT count(*) = 7 AND bool_and(state_code = 'TX' AND service_type = 'gas') FROM public.payment_due_rules)
  AND (SELECT count(*) = 4 AND bool_and(state_code = 'TX' AND service_type = 'gas') FROM public.late_fee_rules)
  AND (SELECT count(*) = 6 AND bool_and(state_code = 'TX' AND service_type = 'gas') FROM public.payment_plan_rules));
SELECT pg_temp.ok('K3 the late fees left to the utility: a city''s for every class (Util. Code 101.003(7)), an investor-owned or cooperative system''s outside 16 TAC 7.45''s classes only',
  (SELECT count(*) = 4 AND bool_and(terms ->> 'governs' = 'delegated_to_utility' AND exempt_program_codes = '{}'
            AND CASE WHEN owner_types = '{municipal}' THEN terms ->> 'citation' = 'Tex. Util. Code 101.003(7)'
                     ELSE customer_class = 'other' AND terms ->> 'citation' = '16 TAC 7.315(d)(1)(A)' END)
     FROM public.late_fee_rules));
SELECT pg_temp.ok('K4 the seven other delegations: due dates outside 16 TAC 7.45''s classes, and plans outside its residential rule',
  (SELECT count(*) = 3 AND bool_and(CASE WHEN owner_types = '{municipal}' THEN customer_class IN ('small_commercial', 'other') ELSE customer_class = 'other' END)
     FROM public.payment_due_rules WHERE terms ->> 'governs' = 'delegated_to_utility')
  AND (SELECT count(*) = 5 AND bool_and(owner_types = '{municipal}' OR customer_class <> 'residential')
     FROM public.payment_plan_rules WHERE terms ->> 'governs' = 'delegated_to_utility'));
SELECT pg_temp.ok('K5 a governmental customer has no row in any family until the ch. 2251 question is read at its source: unknown law is not permission',
  NOT EXISTS (SELECT 1 FROM public.payment_due_rules WHERE customer_class = 'governmental')
  AND NOT EXISTS (SELECT 1 FROM public.late_fee_rules WHERE customer_class = 'governmental')
  AND NOT EXISTS (SELECT 1 FROM public.payment_plan_rules WHERE customer_class = 'governmental'));
SELECT pg_temp.ok('K6 every owner type has the senior delay (Kyle, answer 18: the statute binds public and private utilities)',
  (SELECT bool_and(EXISTS (SELECT 1 FROM public.payment_due_rules r WHERE r.customer_class = 'residential' AND o.owner_type = ANY (r.owner_types)
                              AND r.terms #>> '{delay_on_request,until_day}' = '25'))
     FROM public.utility_owner_types o));
SELECT pg_temp.ok('K7 the investor-owned row''s note says when 182.005 lets such a utility out (no late fee, no cut-off before day 26, regulated)',
  (SELECT source_note ~ '182\.005' FROM public.payment_due_rules WHERE id = pg_temp.law('payment_due_rules', 'investor_owned', 'residential')));

-- ============================================================== F1 when a bill is due
SET ROLE tally_app;
SELECT pg_temp.as_user('b2');
SELECT pg_temp.refuses_at('K8 an investor-owned system''s residential late fee waits for 16 TAC 7.45(4)(B) to be read: unknown law is not permission',
  pg_temp.tar('x', 'late_fee_tariffs', 'a2', 'residential', DATE '2026-01-01', pg_temp.fee()), 'P0002', 'no law is known');
SELECT pg_temp.refuses_at('F1a an investor-owned system''s bill due 14 days after issue, against the law''s 15',
  pg_temp.tar('x', 'payment_due_tariffs', 'a2', 'residential', DATE '2026-01-01', pg_temp.due('{"due": {"kind": "days_after_issue", "days": 14}}')), '23514', 'minimum_days');
SELECT pg_temp.undone('F1b … 15 days is allowed',
  pg_temp.tar('x', 'payment_due_tariffs', 'a2', 'residential', DATE '2026-01-01', pg_temp.due()));
SELECT pg_temp.refuses_at('F1c a fixed day of the month at least 14 days after issue',
  pg_temp.tar('x', 'payment_due_tariffs', 'a2', 'residential', DATE '2026-01-01', pg_temp.due('{"due": {"kind": "day_of_month", "day": 1, "at_least_days": 14}}')), '23514', 'minimum_days');
SELECT pg_temp.ok('F1c2 a due date in a form the comparison cannot read is refused, never waved through',
  array_to_string(public.payment_due_tariff_compare('{"terms": {"due": {"kind": "new_form", "days": 15}}}',
    '[{"id": "x", "terms": {"governs": "law", "minimum_days": {"kind": "days", "days": 15}}}]'), '; ') ~ '^minimum_days');
SELECT pg_temp.undone('F1d … at least 15 is allowed',
  pg_temp.tar('x', 'payment_due_tariffs', 'a2', 'residential', DATE '2026-01-01', pg_temp.due('{"due": {"kind": "day_of_month", "day": 1, "at_least_days": 15}}')));
SELECT pg_temp.refuses_at('F1e the same 14 days for a small shop (7.45 protects it too)',
  pg_temp.tar('x', 'payment_due_tariffs', 'a2', 'small_commercial', DATE '2026-01-01', pg_temp.due('{"due": {"kind": "days_after_issue", "days": 14}}')), '23514', 'minimum_days');
SELECT pg_temp.undone('F1f … but a large customer''s terms are the utility''s own: 5 days is allowed',
  pg_temp.tar('x', 'payment_due_tariffs', 'a2', 'other', DATE '2026-01-01', pg_temp.due('{"due": {"kind": "days_after_issue", "days": 5}}')));
SELECT pg_temp.as_user('b1');
SELECT pg_temp.undone('F1g a city sets its own: 5 days, no roll',
  pg_temp.tar('x', 'payment_due_tariffs', 'a1', 'residential', DATE '2026-01-01', pg_temp.due('{"due": {"kind": "days_after_issue", "days": 5}, "roll": "none"}')));
SELECT pg_temp.admits('F1h the city''s own row: 15 days after issue, rolling to a business day',
  pg_temp.tar('DUE1', 'payment_due_tariffs', 'a1', 'residential', DATE '2026-01-01', pg_temp.due()));
SELECT pg_temp.refuses_at('F1i a governmental customer''s terms: no law is known for them',
  pg_temp.tar('x', 'payment_due_tariffs', 'a1', 'governmental', DATE '2026-01-01', pg_temp.due()), 'P0002', 'no law is known');
SELECT pg_temp.as_user('b4');
SELECT pg_temp.refuses_at('F1j a district''s due date, whose minimum has not been read, even at 60 days',
  pg_temp.tar('x', 'payment_due_tariffs', 'a4', 'residential', DATE '2026-01-01', pg_temp.due('{"due": {"kind": "days_after_issue", "days": 60}}')), '23514', 'unverified');
SELECT pg_temp.as_user('b2');
SELECT pg_temp.refuses_at('F1k another utility writes a tariff for a1',
  pg_temp.tar('x', 'payment_due_tariffs', 'a1', 'other', DATE '2026-01-01', pg_temp.due()), '42501', 'a utility writes its own rows only');
RESET ROLE;

-- ============================================================== F2 what a late fee is
-- a4's law, in other states' shapes: Pennsylvania's (1.5% a month, 18% a year), a
-- one-time cap (Texas electric's, 5%), none allowed, and a yearly cap below twelve monthly ones.
SELECT pg_temp.admits('F2a law in the shapes of other states is admitted',
  pg_temp.lawrow('LPA', 'late_fee_rules', 'late_fee', 'residential',
    '{"governs": "law", "citation": "52 Pa. Code 56.22", "cap": {"kind": "monthly", "percent_per_month": 1.5, "percent_per_year": 18, "citation": "52 Pa. Code 56.22(a)"},
      "once_per_balance": {"required": false, "citation": "52 Pa. Code 56.22"}, "exempt_programs": {"codes": ["elderly_disabled"], "citation": "battery"}}') || '; '
  || pg_temp.lawrow('LONE', 'late_fee_rules', 'late_fee', 'small_commercial',
    '{"governs": "law", "citation": "16 TAC 25.28(b)", "cap": {"kind": "one_time", "percent": 5, "citation": "16 TAC 25.28(b)"},
      "once_per_balance": {"required": true, "citation": "16 TAC 25.28(b)"}, "exempt_programs": {"codes": [], "citation": "16 TAC 25.28(b)"}}') || '; '
  || pg_temp.lawrow('LNO', 'late_fee_rules', 'late_fee', 'other',
    '{"governs": "law", "citation": "battery", "cap": {"kind": "not_allowed", "citation": "battery"},
      "once_per_balance": {"required": true, "citation": "battery"}, "exempt_programs": {"codes": [], "citation": "battery"}}') || '; '
  || pg_temp.lawrow('LYR', 'late_fee_rules', 'late_fee', 'governmental',
    '{"governs": "law", "citation": "battery", "cap": {"kind": "monthly", "percent_per_month": 1.5, "percent_per_year": 12, "citation": "battery"},
      "once_per_balance": {"required": false, "citation": "battery"}, "exempt_programs": {"codes": [], "citation": "battery"}}'));
SELECT pg_temp.ok('F2b its exempt programs are read from its document', (SELECT exempt_program_codes = '{elderly_disabled}' FROM public.late_fee_rules WHERE id = pg_temp.id('LPA')));
SELECT pg_temp.refuses_at('F2c a law row exempting a program that does not exist',
  pg_temp.lawrow('x', 'late_fee_rules', 'late_fee', 'residential',
    '{"governs": "law", "citation": "x", "cap": {"kind": "none", "citation": "x"}, "once_per_balance": {"required": false, "citation": "x"},
      "exempt_programs": {"codes": ["over_ninety"], "citation": "x"}}', DATE '2026-01-01', 'political_subdivision'), '23503', 'over_ninety');
SELECT pg_temp.refuses_at('F2d a law row for a class the vocabulary lacks',
  pg_temp.lawrow('x', 'late_fee_rules', 'late_fee', 'protected', '{"governs": "delegated_to_utility", "citation": "x", "note": "x"}'), '23503', 'collections_customer_classes');
SET ROLE tally_app;
SELECT pg_temp.as_user('b4');
-- one-time cap 5, each balance once
SELECT pg_temp.refuses_at('F2e 5.01% against a one-time 5%',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'small_commercial', DATE '2026-01-01', pg_temp.fee('{"amount": {"kind": "percent", "percent": 5.01}}')), '23514', 'cap');
SELECT pg_temp.undone('F2f … 5% is allowed', pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'small_commercial', DATE '2026-01-01', pg_temp.fee()));
SELECT pg_temp.refuses_at('F2g a flat $5, which cannot be ranked against a percent',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'small_commercial', DATE '2026-01-01', pg_temp.fee('{"amount": {"kind": "flat", "amount": 5}}')), '23514', 'cap');
SELECT pg_temp.refuses_at('F2h 1% a month against a one-time cap',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'small_commercial', DATE '2026-01-01', pg_temp.fee('{"amount": {"kind": "percent_per_month", "percent": 1}}')), '23514', 'cap');
SELECT pg_temp.refuses_at('F2i 1% of everything owed charged again each month, where the law allows one penalty on a balance',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'small_commercial', DATE '2026-01-01',
              pg_temp.fee('{"amount": {"kind": "percent", "percent": 1}, "base": {"kind": "full_amount_owed", "repeat": "each_month"}}')), '23514', 'once_per_balance');
SELECT pg_temp.undone('F2j … each balance once is allowed',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'small_commercial', DATE '2026-01-01',
              pg_temp.fee('{"amount": {"kind": "percent", "percent": 1}, "base": {"kind": "full_amount_owed", "repeat": "once"}}')));
-- monthly cap 1.5, yearly 18; elderly_disabled exempt
SELECT pg_temp.ok('F2j2 a monthly rate is charged again each month too: looser than a one-fee rule that has no cap',
  array_to_string(public.late_fee_tariff_compare(jsonb_build_object('terms', pg_temp.fee('{"amount": {"kind": "percent_per_month", "percent": 1}}')),
    '[{"id": "x", "customer_class": "other", "terms": {"governs": "law", "citation": "x", "cap": {"kind": "none", "citation": "x"},
       "once_per_balance": {"required": true, "citation": "x"}, "exempt_programs": {"codes": [], "citation": "x"}}}]'), '; ') ~ '^once_per_balance');
SELECT pg_temp.refuses_at('F2k 1.51% a month against 1.5%',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'residential', DATE '2026-01-01',
              pg_temp.fee('{"amount": {"kind": "percent_per_month", "percent": 1.51}, "exempt_programs": {"codes": ["elderly_disabled"]}}')), '23514', 'percent a month; the tariff charges 1.51');
SELECT pg_temp.undone('F2l … 1.5% a month is allowed (18% a year exactly)',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'residential', DATE '2026-01-01',
              pg_temp.fee('{"amount": {"kind": "percent_per_month", "percent": 1.5}, "exempt_programs": {"codes": ["elderly_disabled"]}}')));
SELECT pg_temp.ok('F2l2 a fee in a form the comparison cannot read is refused under either cap',
  array_to_string(public.late_fee_tariff_compare('{"terms": {"charged": "yes", "amount": {"kind": "new_form", "percent": 1}}}',
    '[{"id": "x", "terms": {"governs": "law", "cap": {"kind": "one_time", "percent": 5}}}]'), '; ') ~ '^cap');
SELECT pg_temp.ok('F2l3 … the monthly cap likewise',
  array_to_string(public.late_fee_tariff_compare('{"terms": {"charged": "yes", "amount": {"kind": "new_form", "percent": 1}}}',
    '[{"id": "x", "terms": {"governs": "law", "cap": {"kind": "monthly", "percent_per_month": 1.5, "percent_per_year": 18}}}]'), '; ') ~ '^cap');
SELECT pg_temp.refuses_at('F2m the same 1.5% a month where the year is capped at 12%',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'governmental', DATE '2026-01-01', pg_temp.fee('{"amount": {"kind": "percent_per_month", "percent": 1.5}}')), '23514', 'percent_per_year');
SELECT pg_temp.undone('F2n … 1% a month is allowed there',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'governmental', DATE '2026-01-01', pg_temp.fee('{"amount": {"kind": "percent_per_month", "percent": 1}}')));
SELECT pg_temp.refuses_at('F2o a one-time 2% is over a 1.5% month',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'residential', DATE '2026-01-01',
              pg_temp.fee('{"amount": {"kind": "percent", "percent": 2}, "exempt_programs": {"codes": ["elderly_disabled"]}}')), '23514', 'cap');
SELECT pg_temp.refuses_at('F2p 1.5% of everything owed charged again each month, 18% a year, where the year is capped at 12%',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'governmental', DATE '2026-01-01',
              pg_temp.fee('{"amount": {"kind": "percent", "percent": 1.5}, "base": {"kind": "full_amount_owed", "repeat": "each_month"}}')), '23514', 'percent_per_year');
SELECT pg_temp.refuses_at('F2q a program the law exempts, not exempted',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'residential', DATE '2026-01-01', pg_temp.fee('{"amount": {"kind": "percent_per_month", "percent": 1}}')), '23514', 'elderly_disabled');
SELECT pg_temp.refuses_at('F2r any fee where the law allows none',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'other', DATE '2026-01-01', pg_temp.fee('{"amount": {"kind": "percent", "percent": 0.01}}')), '23514', 'not_allowed');
SELECT pg_temp.undone('F2s … "we charge no late fee" is allowed there, and is written down',
  pg_temp.tar('x', 'late_fee_tariffs', 'a4', 'other', DATE '2026-01-01', '{"citation": "Battery tariff", "charged": "none"}'));
SELECT pg_temp.admits('F2t the district''s small-commercial fee, 5% once', pg_temp.tar('LF4', 'late_fee_tariffs', 'a4', 'small_commercial', DATE '2026-01-01', pg_temp.fee()));
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('F2u a tariff at odds with itself: a monthly rate on everything owed, charged once',
  pg_temp.tar('x', 'late_fee_tariffs', 'a1', 'small_commercial', DATE '2026-01-01',
              pg_temp.fee('{"amount": {"kind": "percent_per_month", "percent": 1.5}, "base": {"kind": "full_amount_owed", "repeat": "once"}}')), '23514', '[F2a]');
SELECT pg_temp.refuses_at('F2v an exempt program named twice',
  pg_temp.tar('x', 'late_fee_tariffs', 'a1', 'small_commercial', DATE '2026-01-01', pg_temp.fee('{"exempt_programs": {"codes": ["budget_billing", "budget_billing"]}}')), '23514', '[F2b]');
SELECT pg_temp.refuses_at('F2w an exempt program that does not exist',
  pg_temp.tar('x', 'late_fee_tariffs', 'a1', 'small_commercial', DATE '2026-01-01', pg_temp.fee('{"exempt_programs": {"codes": ["over_ninety"]}}')), '23503', 'over_ninety');
SELECT pg_temp.admits('F2x the city''s residential fee: 5% until July 1, then 10%; its shop fee, 5%',
  pg_temp.tar('LF5', 'late_fee_tariffs', 'a1', 'residential', DATE '2020-01-01', pg_temp.fee()) || '; '
  || pg_temp.close('late_fee_tariffs', pg_temp.id('LF5'), DATE '2026-07-01') || '; '
  || pg_temp.tar('LF10', 'late_fee_tariffs', 'a1', 'residential', DATE '2026-07-01', pg_temp.fee('{"type": "forfeited_discount", "amount": {"kind": "percent", "percent": 10}}')) || '; '
  || pg_temp.tar('LFS', 'late_fee_tariffs', 'a1', 'small_commercial', DATE '2020-01-01', pg_temp.fee()));
SELECT pg_temp.refuses_at('F2y a second fee over the same dates',
  pg_temp.tar('x', 'late_fee_tariffs', 'a1', 'residential', DATE '2026-08-01', pg_temp.fee()), '23P01', 'late_fee_tariffs');
SELECT pg_temp.refuses_at('F2z a fee is never edited',
  format($q$UPDATE public.late_fee_tariffs SET tariff_reference = 'changed' WHERE id = %L$q$, pg_temp.id('LF10')), '23001', 'late_fee_tariffs');

-- ============================================================== F3 a payment plan's terms
SELECT pg_temp.as_user('b2');
SELECT pg_temp.refuses_at('F3a a 5.01% plan penalty against the law''s 5%',
  pg_temp.tar('x', 'payment_plan_tariffs', 'a2', 'residential', DATE '2026-01-01', pg_temp.plan('{"one_time_penalty": {"kind": "percent", "percent": 5.01}}')), '23514', 'one_time_penalty');
SELECT pg_temp.undone('F3b … 5% is allowed',
  pg_temp.tar('x', 'payment_plan_tariffs', 'a2', 'residential', DATE '2026-01-01', pg_temp.plan('{"one_time_penalty": {"kind": "percent", "percent": 5}}')));
SELECT pg_temp.ok('F3b2 a plan penalty in a form the comparison cannot read is refused',
  array_to_string(public.payment_plan_tariff_compare('{"terms": {"one_time_penalty": {"kind": "new_form", "percent": 1}}}',
    '[{"id": "x", "terms": {"governs": "law", "one_time_penalty": {"kind": "percent", "percent": 5}}}]'), '; ') ~ '^one_time_penalty');
SELECT pg_temp.ok('F3b3 any plan penalty where the law allows none',
  array_to_string(public.payment_plan_tariff_compare(jsonb_build_object('terms', pg_temp.plan('{"one_time_penalty": {"kind": "percent", "percent": 1}}')),
    '[{"id": "x", "terms": {"governs": "law", "one_time_penalty": {"kind": "not_allowed"}}}]'), '; ') ~ 'allows none');
SELECT pg_temp.undone('F3c … a shop''s plan is the utility''s own: 8%',
  pg_temp.tar('x', 'payment_plan_tariffs', 'a2', 'small_commercial', DATE '2026-01-01', pg_temp.plan('{"one_time_penalty": {"kind": "percent", "percent": 8}}')));
SELECT pg_temp.refuses_at('F3d a plan that nothing can break',
  pg_temp.tar('x', 'payment_plan_tariffs', 'a2', 'small_commercial', DATE '2026-01-01',
    pg_temp.plan('{"breach": {"missed_installments": 0, "new_arrears": {"kind": "not_a_trigger"}, "late_current_bills": {"kind": "not_a_trigger"}}}')), '23514', 'missed_installments');
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('F3e the city''s plan terms: two late current bills in twelve months, or new arrears over $25, five days'' grace',
  pg_temp.tar('PP1', 'payment_plan_tariffs', 'a1', 'residential', DATE '2020-01-01',
    pg_temp.plan('{"breach": {"missed_installments": 1, "new_arrears": {"kind": "over_amount", "amount": 25}, "late_current_bills": {"kind": "count", "count": 2, "months": 12}}, "grace_days": 5}')));

-- ============================================================== C the utility's calendar (R1)
RESET ROLE;
-- 2026-11-26 is a Thursday. The office is open Monday to Friday; a crew works Saturday.
SELECT pg_temp.admits('C1a the city''s week, and Thanksgiving with the Friday after it, all entered in January',
  pg_temp.week('W1', DATE '2026-01-01', '{1,2,3,4,5}', '{1,2,3,4,5,6}', '2026-01-02 15:00+00') || '; '
  || pg_temp.day('H1', DATE '2026-11-26', false, false, '2026-01-02 15:00+00') || '; '
  || pg_temp.day('H2', DATE '2026-11-27', false, true, '2026-01-02 15:00+00'));
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.ok('C1b a Saturday is staffed but not open for business: two flags, not one',
  (SELECT NOT is_business_day AND is_staffed_day FROM public.utility_day_open(pg_temp.u('a1'), DATE '2026-11-28', now())));
SELECT pg_temp.ok('C1c a Monday is both; a Sunday is neither; the holiday overrides its weekday',
  (SELECT is_business_day AND is_staffed_day FROM public.utility_day_open(pg_temp.u('a1'), DATE '2026-11-30', now()))
  AND (SELECT NOT is_business_day AND NOT is_staffed_day FROM public.utility_day_open(pg_temp.u('a1'), DATE '2026-11-29', now()))
  AND (SELECT NOT is_business_day AND NOT is_staffed_day FROM public.utility_day_open(pg_temp.u('a1'), DATE '2026-11-26', now())));
SELECT pg_temp.ok('C2a a due date on Thanksgiving rolls over the closed Friday and the weekend to Monday',
  public.utility_next_business_day(pg_temp.u('a1'), DATE '2026-11-26', now()) = DATE '2026-11-30');
SELECT pg_temp.ok('C2b a day that is open stays where it is',
  public.utility_next_business_day(pg_temp.u('a1'), DATE '2026-12-01', now()) = DATE '2026-12-01');
RESET ROLE;
SELECT pg_temp.admits('C3a a storm closes Monday December 7, recorded on the 8th', pg_temp.day('ST', DATE '2026-12-07', false, true, '2026-12-08 15:00+00'));
SELECT pg_temp.ok('C3b … a date worked out on the 6th still reads Monday; one worked out on the 9th reads Tuesday',
  public.utility_next_business_day(pg_temp.u('a1'), DATE '2026-12-05', '2026-12-06 15:00+00') = DATE '2026-12-07'
  AND public.utility_next_business_day(pg_temp.u('a1'), DATE '2026-12-05', '2026-12-09 15:00+00') = DATE '2026-12-08');
SELECT pg_temp.admits('C3c the closure is corrected on the 10th: the office did open',
  pg_temp.day('ST2', DATE '2026-12-07', true, true, '2026-12-10 15:00+00', 'ST'));
SELECT pg_temp.ok('C3d … read on the 11th, Monday was open; read as known on the 9th, it is still closed',
  public.utility_next_business_day(pg_temp.u('a1'), DATE '2026-12-05', '2026-12-11 15:00+00') = DATE '2026-12-07'
  AND public.utility_next_business_day(pg_temp.u('a1'), DATE '2026-12-05', '2026-12-09 15:00+00') = DATE '2026-12-08');
SELECT pg_temp.admits('C4a a four-day week from January 4', pg_temp.week('W2', DATE '2027-01-04', '{1,2,3,4}', '{1,2,3,4}', '2026-12-10 15:00+00'));
SELECT pg_temp.ok('C4b … Friday January 1 is still open under the old week, Friday January 8 is not',
  (SELECT is_business_day FROM public.utility_day_open(pg_temp.u('a1'), DATE '2027-01-01', now()))
  AND (SELECT NOT is_business_day FROM public.utility_day_open(pg_temp.u('a1'), DATE '2027-01-08', now())));
SET ROLE tally_app;
SELECT pg_temp.refuses_at('C5a a second entry for a day already entered, naming nothing', pg_temp.day('x', DATE '2026-11-26', true, true), '23514', '[R1c]');
SELECT pg_temp.refuses_at('C5b a correction naming an entry already corrected', pg_temp.day('x', DATE '2026-12-07', true, true, now(), 'ST'), '23514', '[R1c]');
SELECT pg_temp.refuses_at('C5c a correction naming another day''s entry', pg_temp.day('x', DATE '2026-11-27', true, true, now(), 'H1'), '23514', '[R1c]');
SELECT pg_temp.refuses_at('C5d a second week from the same day, naming nothing', pg_temp.week('x', DATE '2026-01-01', '{1,2,3}', '{1,2,3}'), '23514', '[R1c]');
SELECT pg_temp.undone('C5e … naming the one it corrects is allowed', pg_temp.week('x', DATE '2026-01-01', '{1,2,3}', '{1,2,3}', now(), 'W1'));
RESET ROLE;
SELECT pg_temp.admits('C5f an entry recorded an hour from now (a transaction that began later)', pg_temp.day('LATE', DATE '2028-02-01', false, false, now() + interval '1 hour'));
SET ROLE tally_app;
SELECT pg_temp.refuses_at('C5g … its correction by a transaction that began before it is a retry', pg_temp.day('x', DATE '2028-02-01', true, true, now(), 'LATE'), '40001', 'retry the correction');
SELECT pg_temp.admits('C5h an entry naming another user as its recorder',
  $q$INSERT INTO public.utility_calendar_days (tenant_id, calendar_date, is_business_day, is_staffed_day, reason, created_by, created_at)
     VALUES ('00000000-0000-4000-8000-0000000035a1', DATE '2028-03-01', false, false, 'bat35 closure', '00000000-0000-4000-8000-0000000035b3', '2020-01-01')$q$);
SELECT pg_temp.ok('C5i … is stamped with the session''s user and the present',
  (SELECT created_by = pg_temp.u('b1') AND created_at = now() FROM public.utility_calendar_days WHERE calendar_date = DATE '2028-03-01'));
SELECT pg_temp.refuses_at('C6a a week with a day 8', pg_temp.week('x', DATE '2028-01-01', '{1,8}', '{1}'), '23514', 'utility_calendar_weeks_days_check');
SELECT pg_temp.refuses_at('C6b a week that names Monday twice', pg_temp.week('x', DATE '2028-01-01', '{1,1}', '{1}'), '23514', 'utility_calendar_weeks_days_check');
SELECT pg_temp.refuses_at('C6c a week with no business day (a due date could never roll)', pg_temp.week('x', DATE '2028-01-01', '{}', '{1}'), '23514', 'utility_calendar_weeks_days_check');
SELECT pg_temp.undone('C6d … a week with no staffed day is a fact a utility may have', pg_temp.week('x', DATE '2028-01-01', '{1}', '{}'));
SELECT pg_temp.refuses_at('C6e a closure with no reason', pg_temp.day('x', DATE '2028-01-03', false, false, now(), NULL, ' '), '23514', 'utility_calendar_days_reason_check');
SELECT pg_temp.refuses_at('C7a a day before the first week entered: the reader stops, it does not guess',
  $q$SELECT * FROM public.utility_day_open('00000000-0000-4000-8000-0000000035a1', DATE '2025-12-31', now())$q$, 'P0002', '[R1a]');
SELECT pg_temp.refuses_at('C7b a day read as known before the week was entered',
  $q$SELECT * FROM public.utility_day_open('00000000-0000-4000-8000-0000000035a1', DATE '2026-03-02', '2026-01-01 00:00+00')$q$, 'P0002', '[R1a]');
SELECT pg_temp.as_user('b3');
SELECT pg_temp.refuses_at('C7c a utility that has entered no week: never Monday to Friday by assumption (K-07)',
  $q$SELECT public.utility_next_business_day('00000000-0000-4000-8000-0000000035a3', DATE '2026-11-30', now())$q$, 'P0002', '[R1a]');
RESET ROLE;
SELECT pg_temp.refuses_at('C7d a utility open on Mondays only, every Monday of a year closed: the roll stops, it does not run on',
  pg_temp.week('MON', DATE '2027-01-04', '{1}', '{1}', now(), NULL, 'a3') || $q$;
  INSERT INTO public.utility_calendar_days (tenant_id, calendar_date, is_business_day, is_staffed_day, reason)
  SELECT '00000000-0000-4000-8000-0000000035a3', DATE '2027-01-04' + 7 * n, false, false, 'bat35 closed' FROM generate_series(0, 60) n;
  SELECT public.utility_next_business_day('00000000-0000-4000-8000-0000000035a3', DATE '2027-01-04', now())$q$, 'P0002', '[R1d]');
SET ROLE tally_app;
SELECT pg_temp.refuses_at('C8 another utility enters a day for a1', pg_temp.day('x', DATE '2028-01-03', false, false), '42501', 'a utility writes its own rows only');
RESET ROLE;

RESET ROLE;
SELECT pg_temp.undone('C9a a day entered and corrected in one transaction', pg_temp.day('DX', DATE '2027-08-02', false, false) || '; ' || pg_temp.day('DY', DATE '2027-08-02', true, true, now(), 'DX'));
SELECT pg_temp.undone('C9b a closure of more than a month rolls to the day it ends',
  (SELECT string_agg(pg_temp.day('DZ' || n, DATE '2027-06-01' + n, false, false), '; ') FROM generate_series(0, 40) n)
  || $q$; DO $x$ BEGIN
      IF public.utility_next_business_day(pg_temp.u('a1'), DATE '2027-06-01', now()) <> DATE '2027-07-12' THEN RAISE EXCEPTION 'rolled elsewhere'; END IF; END $x$$q$);

-- ============================================================== S the senior's delay (R2, R3)
-- The 25th day after November 16 is December 11; after December 16, January 10; after December 18, January 12.
SELECT pg_temp.ok('S1 with no request, the date that counts is the printed one', pg_temp.due_on('0a') = DATE '2026-12-01');
SELECT pg_temp.admits('S2a c1 asks on November 20 for bill 0a and every later one', pg_temp.req('Q1', 'c1', 'd1', '0a', 'this_and_later', DATE '2026-11-20', '2026-11-20 15:00+00'));
SELECT pg_temp.ok('S2b … with no proof of age accepted, nothing moves', pg_temp.due_on('0a') = DATE '2026-12-01');
SELECT pg_temp.admits('S2c proof is accepted on December 2, the day after the printed date', pg_temp.rev('Q1', 'proof_accepted', DATE '2026-12-02', '2026-12-02 15:00+00'));
SELECT pg_temp.ok('S2d … the bill is due December 11, the 25th day after issue', pg_temp.due_on('0a') = DATE '2026-12-11');
SELECT pg_temp.ok('S2e … read as known before the proof, still December 1', pg_temp.due_on('0a', '2026-12-02 14:59+00') = DATE '2026-12-01'
  AND pg_temp.due_on('0a', '2026-12-02 15:00+00') = DATE '2026-12-11');
SELECT pg_temp.ok('S2f … the bill itself is untouched: December 1 is still what was printed',
  (SELECT due_date = DATE '2026-12-01' FROM public.invoices WHERE id = pg_temp.u('0a')));
SELECT pg_temp.ok('S3a a later bill is covered', pg_temp.due_on('0c') = DATE '2027-01-10');
SELECT pg_temp.undone('S3b a bill issued before the one named is not', pg_temp.issued('0b', '2026-10-16 15:00+00') || '; ' || pg_temp.reads('0b', DATE '2026-11-02'));
SELECT pg_temp.undone('S3b2 … though its own 25 days had not run when the customer asked',
  pg_temp.issued('1d', '2026-08-01 15:00+00') || '; ' || pg_temp.req('QY', 'c1', 'd1', '1e', 'this_and_later', DATE '2026-08-04') || '; ' || pg_temp.rev('QY', 'proof_accepted', DATE '2026-08-04')
  || $q$; DO $x$ BEGIN
      IF pg_temp.due_on('1d') <> DATE '2026-08-17' OR pg_temp.due_on('1e') <> DATE '2026-08-28' THEN
        RAISE EXCEPTION 'read % and %', pg_temp.due_on('1d'), pg_temp.due_on('1e');
      END IF; END $x$$q$);
SELECT pg_temp.ok('S3c a bill at the customer''s other premise is not (the delay is for the premises asked about)', pg_temp.due_on('0d') = DATE '2026-12-01');
SELECT pg_temp.ok('S3c2 a later bill for another service alone (water) is not: the request was for gas', pg_temp.due_on('1f') = DATE '2026-12-05');
SELECT pg_temp.ok('S3d a bill already due later than its 25th day keeps its printed date: a delay never shortens', pg_temp.due_on('0e') = DATE '2027-01-20');
SELECT pg_temp.ok('S3e bill 11, issued December 18, is due January 12', pg_temp.due_on('11') = DATE '2027-01-12');
SELECT pg_temp.undone('S3f a corrected bill issued while the delay stands is a later bill too, though its original came before the one named',
  pg_temp.issued('0b', '2026-10-16 15:00+00') || '; ' || pg_temp.newbill('28', 'c1', 'd1', DATE '2026-12-17', DATE '2026-12-18', '0b') || '; ' || pg_temp.reads('28', DATE '2027-01-11'));
SELECT pg_temp.undone('S3g a correction of the bill named keeps the delay when it moves to another premise',
  pg_temp.newbill('29', 'c1', 'd5', DATE '2026-11-25', DATE '2026-12-10', '0a') || '; ' || pg_temp.reads('29', DATE '2026-12-20'));
SELECT pg_temp.admits('S4a the delay ends on December 17, recorded on the 19th', pg_temp.rev('Q1', 'ended', DATE '2026-12-17', '2026-12-19 15:00+00'));
SELECT pg_temp.ok('S4b … an end never reaches back: bill 11, issued before it was recorded, keeps the delay; bill 19, issued after, has none',
  pg_temp.due_on('0c') = DATE '2027-01-10' AND pg_temp.due_on('11') = DATE '2027-01-12' AND pg_temp.due_on('19') = DATE '2027-01-04');
SELECT pg_temp.ok('S4c … read as known before the end was recorded, bill 19 is delayed too', pg_temp.due_on('19', '2026-12-19 14:59+00') = DATE '2027-01-14');
SELECT pg_temp.undone('S4d … a correction issued after the end, of a bill the delay never covered, has none',
  pg_temp.issued('0b', '2026-10-16 15:00+00') || '; ' || pg_temp.newbill('28', 'c1', 'd1', DATE '2026-12-20', DATE '2026-12-21', '0b') || '; ' || pg_temp.reads('28', DATE '2026-12-21'));
SELECT pg_temp.undone('S4e … of a bill it did cover, keeps it, from its own issue day',
  pg_temp.newbill('28', 'c1', 'd1', DATE '2026-12-20', DATE '2026-12-21', '0c') || '; ' || pg_temp.reads('28', DATE '2027-01-14'));
SELECT pg_temp.undone('S4f a bill issued on the very day the end is recorded keeps the delay; the next one has none',
  pg_temp.req('QE', 'c5', 'd6', '14', 'this_and_later', DATE '2026-10-05', '2026-10-05 15:00+00') || '; ' || pg_temp.rev('QE', 'proof_accepted', DATE '2026-10-05', '2026-10-05 15:00+00') || '; '
  || pg_temp.rev('QE', 'ended', DATE '2026-10-06', '2026-11-16 12:00+00') || '; ' || pg_temp.reads('12', DATE '2026-12-11') || '; ' || pg_temp.reads('13', DATE '2026-12-31'));
SELECT pg_temp.undone('S4g a standing delay covers another bill of the same day as the one named',
  pg_temp.issued('13', '2026-12-16 15:00+00') || '; ' || pg_temp.req('QE', 'c5', 'd6', '26', 'this_and_later', DATE '2026-12-17') || '; ' || pg_temp.rev('QE', 'proof_accepted', DATE '2026-12-17') || '; ' || pg_temp.reads('13', DATE '2027-01-10'));
-- A bill sent today and dated three days ahead is in the customer's hands today (r3).
SELECT pg_temp.undone('S4g2 … and a correction of that other bill, sent after the delay ended, keeps it',
  pg_temp.req('QE', 'c5', 'd6', '26', 'this_and_later', DATE '2026-12-17', '2026-12-17 15:00+00') || '; ' || pg_temp.rev('QE', 'proof_accepted', DATE '2026-12-17', '2026-12-17 15:00+00') || '; ' || pg_temp.rev('QE', 'ended', DATE '2026-12-18', '2026-12-18 15:00+00') || '; '
  || pg_temp.issued('13', '2026-12-16 15:00+00') || '; ' || pg_temp.newbill('28', 'c5', 'd6', pg_temp.today(), pg_temp.today() + 15, '13') || '; ' || pg_temp.reads('28', pg_temp.today() + 25));
SELECT pg_temp.undone('S4h an end recorded today does not take the delay from a bill already sent, though it is dated ahead',
  pg_temp.req('QE', 'c5', 'd6', '14', 'this_and_later', DATE '2026-10-05') || '; ' || pg_temp.rev('QE', 'proof_accepted', DATE '2026-10-05') || '; '
  || pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() + 3, pg_temp.today() + 18) || '; ' || pg_temp.rev('QE', 'ended', pg_temp.today()) || '; '
  || pg_temp.reads('28', pg_temp.today() + 28));
SELECT pg_temp.undone('S4h2 … and it reads so before it is sent: the paper carries the date that will count',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 3, now() - interval '3 days') || '; ' || format('SET CONSTRAINTS ALL DEFERRED; SELECT pg_temp.bill(''29'', ''c5'', ''d6'', %L, %L, NULL, ''a1'', ''{gas}'', false)', pg_temp.today() + 3, pg_temp.today() + 18) || '; ' || pg_temp.rev('QE', 'ended', pg_temp.today()) || '; ' || pg_temp.reads('29', pg_temp.today() + 28));
SELECT pg_temp.undone('S4h3 … as does a correction not yet sent, of a bill from before the one named',
  pg_temp.issued('12', '2026-11-16 15:00+00') || '; ' || pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 3, now() - interval '3 days') || '; ' || format('SET CONSTRAINTS ALL DEFERRED; SELECT pg_temp.bill(''29'', ''c5'', ''d6'', %L, %L, ''12'', ''a1'', ''{gas}'', false)', pg_temp.today() + 3, pg_temp.today() + 18) || '; ' || pg_temp.rev('QE', 'ended', pg_temp.today()) || '; ' || pg_temp.reads('29', pg_temp.today() + 28));
-- "Issued" is one day on both sides of every comparison (r4).
SELECT pg_temp.undone('S4i … nor from the bill named, asked about and ended on the day it went out',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() + 3, pg_temp.today() + 18) || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'one_bill', pg_temp.today()) || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today()) || '; ' || pg_temp.rev('QE', 'ended', pg_temp.today()) || '; '
  || pg_temp.reads('28', pg_temp.today() + 28));
SELECT pg_temp.undone('S4j a bill entered late counts from its own date: an end recorded since that date leaves its delay',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 10, pg_temp.today() + 5) || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'one_bill', pg_temp.today() - 9, now() - interval '9 days') || '; '
  || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 9, now() - interval '9 days') || '; ' || pg_temp.rev('QE', 'ended', pg_temp.today() - 5, now() - interval '5 days') || '; '
  || pg_temp.reads('28', pg_temp.today() + 15));
SELECT pg_temp.undone('S4k a correction dated ahead, sent on the day an end is recorded, keeps the delay',
  pg_temp.issued('12', '2026-11-16 15:00+00') || '; ' || pg_temp.req('QE', 'c5', 'd6', '13', 'this_and_later', DATE '2026-12-17') || '; ' || pg_temp.rev('QE', 'proof_accepted', DATE '2026-12-17') || '; ' || pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() + 3, pg_temp.today() + 18, '12') || '; '
  || pg_temp.rev('QE', 'ended', pg_temp.today()) || '; ' || pg_temp.reads('28', pg_temp.today() + 28));
SELECT pg_temp.undone('S4l a standing delay asked for on a bill dated ahead reaches the next bill, though that one is dated earlier',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() + 4, pg_temp.today() + 19) || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today()) || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today()) || '; '
  || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() + 1, pg_temp.today() + 16) || '; ' || pg_temp.reads('29', pg_temp.today() + 26));
SELECT pg_temp.undone('S4m … and a correction sent since, of a bill from before the one named',
  pg_temp.issued('12', '2026-11-16 15:00+00') || '; ' || pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() + 4, pg_temp.today() + 19) || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today()) || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today()) || '; '
  || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() + 1, pg_temp.today() + 16, '12') || '; ' || pg_temp.reads('29', pg_temp.today() + 26));
SELECT pg_temp.undone('S4n … not a bill the customer already had before the one named went out, though it is dated later',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today(), pg_temp.today() + 15) || '; ' || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() + 3, pg_temp.today() + 18) || '; ' || pg_temp.issued('29', now() - interval '2 days') || '; '
  || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today()) || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today()) || '; ' || pg_temp.reads('29', pg_temp.today() + 18));
-- A bill first sent after the customer asked is later, whatever date it bears (Ryan 2026-12-24, r5).
SELECT pg_temp.undone('S4o a bill first sent after the customer asked is a later bill, though it is dated before the one named',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() - 4, pg_temp.today() + 11) || '; ' || pg_temp.reads('29', pg_temp.today() + 21));
SELECT pg_temp.undone('S4o2 … sent later on the very day they asked',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today(), now() - interval '2 minutes') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today()) || '; ' || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() - 4, pg_temp.today() + 11) || '; ' || pg_temp.reads('29', pg_temp.today() + 21));
SELECT pg_temp.undone('S4o3 … or sent after they asked and before the request was typed in',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() - 4, pg_temp.today() + 11) || '; ' || pg_temp.issued('29', now() - interval '1 day') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 3) || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today()) || '; ' || pg_temp.reads('29', pg_temp.today() + 21));
SELECT pg_temp.undone('S4o4 … and a correction sent since, of a bill from before the one named',
  pg_temp.issued('12', '2026-11-16 15:00+00') || '; ' || pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() - 4, pg_temp.today() + 11, '12') || '; ' || pg_temp.reads('29', pg_temp.today() + 21));
SELECT pg_temp.undone('S4o5 … and one not sent yet reads so already: the paper carries the date that will count',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 3, now() - interval '3 days') || '; '
  || format('SELECT pg_temp.bill(''29'', ''c5'', ''d6'', %L, %L, NULL, ''a1'', ''{gas}'', false); ', pg_temp.today() - 4, pg_temp.today() + 11) || pg_temp.reads('29', pg_temp.today() + 21));
SELECT pg_temp.undone('S4o6 … a correction not yet sent, of a bill from before the one named, too',
  pg_temp.issued('12', '2026-11-16 15:00+00') || '; ' || pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 3, now() - interval '3 days') || '; ' || format('SET CONSTRAINTS ALL DEFERRED; SELECT pg_temp.bill(''29'', ''c5'', ''d6'', %L, %L, ''12'', ''a1'', ''{gas}'', false)', pg_temp.today() - 4, pg_temp.today() + 11) || '; ' || pg_temp.reads('29', pg_temp.today() + 21));
SELECT pg_temp.undone('S4o7 … and one sent later on the very day they asked',
  pg_temp.issued('12', '2026-11-16 15:00+00') || '; ' || pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today(), now() - interval '2 minutes') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today()) || '; ' || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() - 4, pg_temp.today() + 11, '12') || '; ' || pg_temp.reads('29', pg_temp.today() + 21));
SELECT pg_temp.undone('S4o8 … or before the request was typed in',
  pg_temp.issued('12', '2026-11-16 15:00+00') || '; ' || pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() - 4, pg_temp.today() + 11, '12') || '; ' || pg_temp.issued('29', now() - interval '1 day') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 3) || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today()) || '; ' || pg_temp.reads('29', pg_temp.today() + 21));
SELECT pg_temp.undone('S4p … not one sent after the bill named but before they asked: they had it, and could name it',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() - 4, pg_temp.today() + 11) || '; ' || pg_temp.issued('29', now() - interval '2 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 1, now() - interval '1 day') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today()) || '; ' || pg_temp.reads('29', pg_temp.today() + 11));
SELECT pg_temp.undone('S4p2 … nor one sent on the very day they asked, before the request was recorded',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() - 4, pg_temp.today() + 11) || '; ' || pg_temp.issued('29', now() - interval '1 day 1 minute') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 1, now() - interval '1 day') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today()) || '; ' || pg_temp.reads('29', pg_temp.today() + 11));
SELECT pg_temp.undone('S4q such a bill is counted from the day it went out: sent after the delay ended, it has none',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.rev('QE', 'ended', pg_temp.today() - 2, now() - interval '2 days') || '; ' || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() - 4, pg_temp.today() + 11) || '; ' || pg_temp.reads('29', pg_temp.today() + 11));
SELECT pg_temp.undone('S4q2 … nor has a correction sent after the end, of a bill from before the one named',
  pg_temp.issued('12', '2026-11-16 15:00+00') || '; ' || pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 3, pg_temp.today() + 12) || '; ' || pg_temp.issued('28', now() - interval '3 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.rev('QE', 'ended', pg_temp.today() - 2, now() - interval '2 days') || '; ' || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() - 4, pg_temp.today() + 11, '12') || '; ' || pg_temp.reads('29', pg_temp.today() + 11));
SELECT pg_temp.undone('S4r … and a correction of such a bill keeps the day its original went out, before the end',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 5, pg_temp.today() + 10) || '; ' || pg_temp.issued('28', now() - interval '5 days') || '; ' || pg_temp.newbill('29', 'c5', 'd6', pg_temp.today() - 6, pg_temp.today() + 9) || '; ' || pg_temp.issued('29', now() - interval '3 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 5, now() - interval '5 days') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 5, now() - interval '5 days') || '; ' || pg_temp.rev('QE', 'ended', pg_temp.today() - 2, now() - interval '2 days') || '; ' || pg_temp.newbill('2a', 'c5', 'd6', pg_temp.today() - 1, pg_temp.today() + 14, '29') || '; ' || pg_temp.reads('2a', pg_temp.today() + 24));
SELECT pg_temp.undone('S4s a copy of a bill that never went out counts from its own day, not from each day it is read',
  pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 10, pg_temp.today() + 5) || '; ' || pg_temp.issued('28', now() - interval '10 days') || '; ' || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 9, now() - interval '9 days') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 9, now() - interval '9 days') || '; ' || format('SET CONSTRAINTS ALL DEFERRED; SELECT pg_temp.bill(''29'', ''c5'', ''d6'', %L, %L, NULL, ''a1'', ''{gas}'', false)', pg_temp.today() - 12, pg_temp.today() + 3) || '; ' || format('SELECT pg_temp.as_user(''b1''); UPDATE public.invoices SET status = ''held'', held_at = now(), held_by = %1$L, hold_reason = ''bat35'' WHERE id = %2$L; SELECT public.void_invoice(%2$L, %1$L, ''wrong_read'', ''bat35 never sent'', true)', pg_temp.u('b1'), pg_temp.u('29')) || '; ' || format($q$INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_type, replaces_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
      SELECT %1$L, tenant_id, 'B35-2a', customer_id, location_id, 'duplicate', id, %3$L, billing_period, period_start, period_end, %4$L, 100 FROM public.invoices WHERE id = %2$L;
    INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class) VALUES (%5$L, %1$L, 0, 'gas', 'base_charge', 'gas service', 100, 100, 'regulated');
    SELECT pg_temp.snap(id, period_end, now()) FROM public.invoices WHERE id = %1$L; UPDATE public.invoices SET status = 'pending' WHERE id = %1$L; SET CONSTRAINTS ALL IMMEDIATE$q$,
    pg_temp.u('2a'), pg_temp.u('29'), pg_temp.today() - 5, pg_temp.today() + 10, pg_temp.u('a1')) || '; ' || pg_temp.issued('2a', now() - interval '5 days') || '; ' || pg_temp.rev('QE', 'ended', pg_temp.today() - 1, now() - interval '1 day') || '; ' || pg_temp.reads('2a', pg_temp.today() + 20));
SELECT pg_temp.admits('S5a c5 asks for one bill only, 12', pg_temp.req('Q2', 'c5', 'd6', '12', 'one_bill', DATE '2026-11-20') || '; ' || pg_temp.rev('Q2', 'proof_accepted', DATE '2026-11-20'));
SELECT pg_temp.ok('S5b … that bill is delayed and the next is not', pg_temp.due_on('12') = DATE '2026-12-11' AND pg_temp.due_on('13') = DATE '2026-12-31');
-- Bill 12 is then voided and corrected (after the request, as it would happen).
SET CONSTRAINTS ALL DEFERRED;
SELECT pg_temp.bill('16', 'c5', 'd6', DATE '2026-11-25', DATE '2026-12-10', '12');
SET CONSTRAINTS ALL IMMEDIATE;
SELECT pg_temp.ok('S5c … its correction (16, issued November 25) is delayed too, from its own issue day', pg_temp.due_on('16') = DATE '2026-12-20');
SELECT pg_temp.admits('S6a c5 asks for bill 14 on its 25th day, and for bill 15 the day after its 25th',
  pg_temp.req('Q3', 'c5', 'd6', '14', 'one_bill', DATE '2026-10-26') || '; ' || pg_temp.rev('Q3', 'proof_accepted', DATE '2026-10-26') || '; '
  || pg_temp.req('Q4', 'c5', 'd6', '15', 'one_bill', DATE '2026-09-27') || '; ' || pg_temp.rev('Q4', 'proof_accepted', DATE '2026-09-27'));
SELECT pg_temp.ok('S6b … on the 25th day it counts; the day after, there is nothing left to delay',
  pg_temp.due_on('14') = DATE '2026-10-26' AND pg_temp.due_on('15') = DATE '2026-09-16');
SET CONSTRAINTS ALL DEFERRED;
SELECT pg_temp.bill('18', 'c5', 'd6', DATE '2026-10-05', DATE '2026-10-20', '15');
SET CONSTRAINTS ALL IMMEDIATE;
SELECT pg_temp.ok('S6c … but bill 15''s correction, issued October 5, has 25 days of its own, and the request was in time for those (limit L6)', pg_temp.due_on('18') = DATE '2026-10-30');
SELECT pg_temp.admits('S7a a customer of an investor-owned system', pg_temp.req('Q5', 'c3', 'd3', '08', 'one_bill', DATE '2026-11-20', now(), true, true, 'a2') || '; '
  || pg_temp.rev('Q5', 'proof_accepted', DATE '2026-11-20', now(), 'passport seen', 'bat35 reason', 'a2'));
SELECT pg_temp.ok('S7b … has the same delay: the statute binds every owner type', pg_temp.due_on('08') = DATE '2026-12-11');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('S8a a request from a customer who is not residential', pg_temp.req('x', 'c1', 'd1', '0c', 'one_bill', DATE '2026-12-18', now(), false), '23514', '[R2a]');
SELECT pg_temp.refuses_at('S8b a request from one who does not occupy the entire premises', pg_temp.req('x', 'c1', 'd1', '0c', 'one_bill', DATE '2026-12-18', now(), true, false), '23514', '[R2a]');
SELECT pg_temp.refuses_at('S8c a request naming another premise''s bill', pg_temp.req('x', 'c1', 'd5', '0c', 'one_bill', DATE '2026-12-18'), '23514', '[R2b]');
SELECT pg_temp.refuses_at('S8d a request naming a bill not issued', pg_temp.req('x', 'c5', 'd6', '17', 'one_bill', DATE '2026-12-18'), '23514', '[R2b]');
SELECT pg_temp.refuses_at('S8d2 a request for a service the bill does not carry', replace(pg_temp.req('x', 'c1', 'd1', '1f', 'one_bill', DATE '2026-12-10'), '''water''', '''gas'''), '23514', '[R2b]');
SELECT pg_temp.refuses_at('S8d3 a request in a state the premise is not in', replace(pg_temp.req('x', 'c1', 'd1', '0c', 'one_bill', DATE '2026-12-18'), '''TX''', '''OK'''), '23514', '[R2b]');
SELECT pg_temp.refuses_at('S8e a request dated tomorrow', pg_temp.req('x', 'c1', 'd1', '0c', 'one_bill', pg_temp.today() + 1), '23514', '[R2g]');
SELECT pg_temp.refuses_at('S8f a request dated before the bill it names was issued', pg_temp.req('x', 'c1', 'd1', '0c', 'one_bill', DATE '2026-12-15'), '23514', 'before the bill it names was issued');
SELECT pg_temp.undone('S8h … on the bill''s own day it is taken', pg_temp.req('x', 'c1', 'd1', '19', 'one_bill', DATE '2026-12-20'));
RESET ROLE;
SELECT pg_temp.undone('S8i a bill sent today and dated ahead: the customer asks today, or this evening by a clock a day behind',
  pg_temp.newbill('28', 'c1', 'd1', pg_temp.today() + 3, pg_temp.today() + 18) || '; ' || pg_temp.req('x', 'c1', 'd1', '28', 'one_bill', pg_temp.today()) || '; '
  || pg_temp.req('y', 'c1', 'd1', '28', 'one_bill', pg_temp.today() - 1));
SELECT pg_temp.refuses_at('S8j … not a day before that',
  pg_temp.newbill('28', 'c1', 'd1', pg_temp.today() + 3, pg_temp.today() + 18) || '; ' || pg_temp.req('x', 'c1', 'd1', '28', 'one_bill', pg_temp.today() - 2), '23514', '[R2g]');
SET ROLE tally_app;
SELECT pg_temp.refuses_at('S8g a request for a bill issued before the utility''s ownership record begins: no law can be read for that bill',
  'SELECT pg_temp.as_user(''b5''); ' || pg_temp.req('x', 'c7', 'd8', '20', 'one_bill', DATE '2026-12-12', now(), true, true, 'a5'), '23514', 'on 2026-12-01');
SELECT pg_temp.admits('S9a a request, waiting for proof', pg_temp.req('Q6', 'c1', 'd1', '0c', 'one_bill', DATE '2026-12-18'));
SELECT pg_temp.refuses_at('S9b proof accepted with nothing said of what was seen', pg_temp.rev('Q6', 'proof_accepted', DATE '2026-12-18', now(), ' '), '23514', '[R2e]');
SELECT pg_temp.refuses_at('S9c an end with no reason', pg_temp.rev('Q6', 'ended', DATE '2026-12-18', now(), NULL, ' '), '23514', '[R2e]');
SELECT pg_temp.refuses_at('S9c2 proof accepted the day before the request was made', pg_temp.rev('Q6', 'proof_accepted', DATE '2026-12-17'), '23514', '[R2d]');
SELECT pg_temp.refuses_at('S9c3 an event dated tomorrow', pg_temp.rev('Q6', 'proof_accepted', pg_temp.today() + 1), '23514', '[R2g]');
SELECT pg_temp.refuses_at('S9c4 an event on another utility''s request', pg_temp.rev('Q5', 'ended', DATE '2026-12-18'), '23514', '[R2f]');
SELECT pg_temp.admits('S9d proof accepted', pg_temp.rev('Q6', 'proof_accepted', DATE '2026-12-18'));
SELECT pg_temp.refuses_at('S9e proof accepted twice', pg_temp.rev('Q6', 'proof_accepted', DATE '2026-12-18'), '23514', '[R2d]');
SELECT pg_temp.refuses_at('S9f anything after the end', pg_temp.rev('Q1', 'proof_accepted', DATE '2026-12-20'), '23514', '[R2d]');
SELECT pg_temp.refuses_at('S9f2 … on a request that never had its proof',
  pg_temp.req('x', 'c1', 'd1', '0c', 'one_bill', DATE '2026-12-18') || '; ' || pg_temp.rev('x', 'ended', DATE '2026-12-18') || '; '
  || pg_temp.rev('x', 'proof_accepted', DATE '2026-12-19'), '23514', '[R2d]');
SELECT pg_temp.refuses_at('S9g a request is never edited', format($q$UPDATE public.due_date_delay_requests SET scope = 'one_bill' WHERE id = %L$q$, pg_temp.id('Q6')), '42501', 'due_date_delay_requests');
RESET ROLE;
SELECT pg_temp.refuses_at('S9h … not by the owner either', format($q$UPDATE public.due_date_delay_requests SET scope = 'one_bill' WHERE id = %L$q$, pg_temp.id('Q6')), '23001', 'due_date_delay_requests');
SELECT pg_temp.refuses_at('S9i nor an event deleted', format($q$DELETE FROM public.due_date_delay_events WHERE request_id = %L$q$, pg_temp.id('Q6')), '23001', 'due_date_delay_events');
SELECT pg_temp.refuses_at('S10a the city''s law row, read for bills up to December 18, cannot close on the 18th',
  pg_temp.close('payment_due_rules', pg_temp.law('payment_due_rules', 'municipal', 'residential'), DATE '2026-12-18'), '23514', 'cannot close on');
SELECT pg_temp.undone('S10b … the 19th is fine (bill 19, issued on the 20th, came after the delay ended)', pg_temp.close('payment_due_rules', pg_temp.law('payment_due_rules', 'municipal', 'residential'), DATE '2026-12-19'));
SELECT pg_temp.refuses_at('S10b2 … but a bill issued on the day an end was recorded holds it to that day',
  pg_temp.req('QE', 'c5', 'd6', '14', 'this_and_later', DATE '2026-10-05', '2026-10-05 15:00+00') || '; ' || pg_temp.rev('QE', 'proof_accepted', DATE '2026-10-05', '2026-10-05 15:00+00') || '; '
  || pg_temp.newbill('28', 'c5', 'd6', DATE '2026-12-22', DATE '2027-01-06') || '; ' || pg_temp.rev('QE', 'ended', DATE '2026-12-22', '2026-12-22 12:00+00') || '; '
  || pg_temp.close('payment_due_rules', pg_temp.law('payment_due_rules', 'municipal', 'residential'), DATE '2026-12-22'), '23514', 'cannot close on');
SELECT pg_temp.undone('S10c a later bill for another service holds nothing open',
  pg_temp.req('QE', 'c5', 'd6', '14', 'this_and_later', DATE '2026-10-05') || '; ' || pg_temp.rev('QE', 'proof_accepted', DATE '2026-10-05') || '; '
  || pg_temp.newbill('28', 'c5', 'd6', DATE '2026-12-22', DATE '2027-01-06', NULL, '{water}') || '; '
  || pg_temp.close('payment_due_rules', pg_temp.law('payment_due_rules', 'municipal', 'residential'), DATE '2026-12-22'));
SELECT pg_temp.undone('S10d nor does a voided bill with a mistyped date',
  pg_temp.req('QE', 'c5', 'd6', '14', 'this_and_later', DATE '2026-10-05') || '; ' || pg_temp.rev('QE', 'proof_accepted', DATE '2026-10-05') || '; '
  || pg_temp.newbill('28', 'c5', 'd6', DATE '2072-12-16', DATE '2072-12-31') || '; '
  || format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
               VALUES (%L, %L, DATE '2026-12-22', 'charge', 'B35-28', 100.00, 'invoice', %L); SELECT public.void_invoice(%L, %L, 'wrong_rate', 'bat35 mistyped', true); $q$,
            pg_temp.u('a1'), pg_temp.u('c5'), pg_temp.u('28'), pg_temp.u('28'), pg_temp.u('b1'))
  || pg_temp.close('payment_due_rules', pg_temp.law('payment_due_rules', 'municipal', 'residential'), DATE '2027-06-01'));
SELECT pg_temp.undone('S10e nor a bill not yet issued',
  pg_temp.req('QE', 'c5', 'd6', '14', 'this_and_later', DATE '2026-10-05') || '; ' || pg_temp.rev('QE', 'proof_accepted', DATE '2026-10-05')
  || '; SELECT pg_temp.bill(''28'', ''c5'', ''d6'', DATE ''2072-12-16'', DATE ''2072-12-31'', NULL, ''a1'', ''{gas}'', false); '
  || pg_temp.close('payment_due_rules', pg_temp.law('payment_due_rules', 'municipal', 'residential'), DATE '2027-06-01'));
SELECT pg_temp.undone('S10f a correction is delayed by the law of its own issue day, not its original''s',
  pg_temp.close('payment_due_rules', pg_temp.law('payment_due_rules', 'municipal', 'residential'), DATE '2026-12-19') || '; '
  || pg_temp.lawrow('LN', 'payment_due_rules', 'payment_due', 'residential',
       (SELECT jsonb_set(r.terms, '{delay_on_request,until_day}', '30') FROM public.payment_due_rules r WHERE r.id = pg_temp.law('payment_due_rules', 'municipal', 'residential')),
       DATE '2026-12-19', 'municipal') || '; '
  || pg_temp.newbill('28', 'c1', 'd1', DATE '2026-12-20', DATE '2026-12-21', '0c') || '; ' || pg_temp.reads('28', DATE '2027-01-19'));
SELECT pg_temp.refuses_at('S11 a request where the law gives no delay (the law closed and nothing in its place)',
  pg_temp.close('payment_due_rules', pg_temp.law('payment_due_rules', 'municipal', 'residential'), DATE '2026-12-19') || '; '
  || pg_temp.req('x', 'c1', 'd1', '11', 'one_bill', DATE '2026-12-20'), '23514', '[R2c]');
SELECT pg_temp.refuses_at('S11b … or where the law then in force states that there is none',
  pg_temp.close('payment_due_rules', pg_temp.law('payment_due_rules', 'municipal', 'residential'), DATE '2026-12-19') || '; '
  || pg_temp.lawrow('LN', 'payment_due_rules', 'payment_due', 'residential', jsonb_build_object('governs', 'law', 'citation', 'battery', 'minimum_days', '{"kind": "none", "citation": "battery"}'::jsonb, 'delay_on_request', '{"kind": "none", "citation": "battery"}'::jsonb), DATE '2026-12-19', 'municipal') || '; '
  || pg_temp.req('x', 'c1', 'd1', '11', 'one_bill', DATE '2026-12-20'), '23514', 'gives no delay of the scope one_bill');
SELECT pg_temp.refuses_at('S11c … or gives it for one bill only, and a standing one is asked for',
  pg_temp.close('payment_due_rules', pg_temp.law('payment_due_rules', 'municipal', 'residential'), DATE '2026-12-19') || '; '
  || pg_temp.lawrow('LN', 'payment_due_rules', 'payment_due', 'residential', jsonb_build_object('governs', 'law', 'citation', 'battery', 'minimum_days', '{"kind": "none", "citation": "battery"}'::jsonb, 'delay_on_request', '{"kind": "until_day", "minimum_age": 60, "until_day": 25, "scopes": ["one_bill"], "conditions": ["residential_customer", "occupies_entire_premises"], "citation": "battery"}'::jsonb), DATE '2026-12-19', 'municipal') || '; '
  || pg_temp.req('x', 'c1', 'd1', '11', 'this_and_later', DATE '2026-12-20'), '23514', 'gives no delay of the scope this_and_later');
SELECT pg_temp.undone('S12 a request recorded after its proof (the proof''s transaction began first) counts from its own recording',
  pg_temp.req('QZ', 'c1', 'd5', '0d', 'one_bill', DATE '2026-12-02', '2026-12-03 10:05+00') || '; ' || pg_temp.rev('QZ', 'proof_accepted', DATE '2026-12-02', '2026-12-03 10:00+00')
  || $q$; DO $x$ BEGIN
      IF pg_temp.due_on('0d', '2026-12-03 10:02+00') <> DATE '2026-12-01' OR pg_temp.due_on('0d', '2026-12-03 10:06+00') <> DATE '2026-12-11' THEN
        RAISE EXCEPTION 'read % then %', pg_temp.due_on('0d', '2026-12-03 10:02+00'), pg_temp.due_on('0d', '2026-12-03 10:06+00');
      END IF; END $x$$q$);

-- ============================================================== D a decision cites its rules (R4)
-- Every decision here is made on August 20, long after the fee went to 10%.
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('D1a an eligible late fee citing no rule at all', pg_temp.chk(pg_temp.dec('x', 'c1', '01', DATE '2026-08-20')), '23514', '[R4a]');
SELECT pg_temp.refuses_at('D1b … citing the law only', pg_temp.chk(pg_temp.dec('x', 'c1', '01', DATE '2026-08-20') || '; '
  || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL)), '23514', '[R4b]');
SELECT pg_temp.refuses_at('D1c … citing the city''s tariff only', pg_temp.chk(pg_temp.dec('x', 'c1', '01', DATE '2026-08-20') || '; '
  || pg_temp.cite('x', NULL, pg_temp.id('LF5'))), '23514', '[R4a]');
-- The issue day governs (Ryan, 2026-12-23).
SELECT pg_temp.refuses_at('D2a a bill issued June 16 charged under July''s 10%',
  pg_temp.fees('x', 'c1', '01', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10')), '23514', 'is not in force on 2026-06-16');
SELECT pg_temp.admits('D2b … under the 5% in force when it was issued',
  pg_temp.fees('D01', 'c1', '01', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF5')));
SELECT pg_temp.admits('D2c a bill issued June 30, the last day of 5%, takes 5%',
  pg_temp.fees('D03', 'c1', '03', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF5')));
SELECT pg_temp.refuses_at('D2d a bill issued July 1, the first day of 10%, does not take 5%',
  pg_temp.fees('x', 'c1', '02', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF5')), '23514', 'is not in force on 2026-07-01');
SELECT pg_temp.admits('D2e … it takes 10%',
  pg_temp.fees('D02', 'c1', '02', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10')));
SELECT pg_temp.refuses_at('D2f a second correction, issued July 20, of a bill first issued June 20: not 10%',
  pg_temp.fees('x', 'c1', '06', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10')), '23514', 'is not in force on 2026-06-20');
SELECT pg_temp.admits('D2g … the original''s 5%, found through both corrections',
  pg_temp.fees('D06', 'c1', '06', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF5')));
SELECT pg_temp.ok('D2h the database records the day it judged each citation by',
  (SELECT count(*) = 2 AND bool_and(governing_date = DATE '2026-06-20') FROM public.collections_decision_rules WHERE decision_id = pg_temp.id('D06'))
  AND (SELECT count(*) = 2 AND bool_and(governing_date = DATE '2026-07-01') FROM public.collections_decision_rules WHERE decision_id = pg_temp.id('D02')));
SELECT pg_temp.admits('D2i a decision taken again in September cites the same 5%',
  pg_temp.chk(pg_temp.dec('D01b', 'c1', '01', DATE '2026-09-20', 'a1', 'eligible', 'D01') || '; '
    || pg_temp.cite('D01b', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL) || '; ' || pg_temp.cite('D01b', NULL, pg_temp.id('LF5'))));
-- The rule cited is this utility's, of this service, state and class.
SELECT pg_temp.refuses_at('D3a the investor-owned systems'' law row cited by a city',
  pg_temp.fees('x', 'c1', '1d', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'investor_owned', 'other'), pg_temp.id('LF10')), '23514', '[R4d]');
SELECT pg_temp.refuses_at('D3b a shop''s bill under the residential law row',
  pg_temp.fees('x', 'c2', '07', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LFS'), 'small_commercial'), '23514', '[R4d]');
SELECT pg_temp.refuses_at('D3c a shop''s bill under the residential tariff',
  pg_temp.fees('x', 'c2', '07', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'small_commercial'), pg_temp.id('LF10'), 'small_commercial'), '23514', '[R4d]');
SELECT pg_temp.refuses_at('D3d the law cited for one class and the tariff for another',
  pg_temp.chk(pg_temp.dec('x', 'c2', '07', DATE '2026-08-20') || '; '
    || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'small_commercial'), NULL, 'small_commercial') || '; '
    || pg_temp.cite('x', NULL, pg_temp.id('LF10'), 'residential')), '23514', '[R4c]');
RESET ROLE;
SELECT pg_temp.refuses_at('D3d2 … or for another kind of system',
  format($q$INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, owning_place_id, effective_from, evidence_reference, evidence_date)
            VALUES (%L, 'gas', 'master_meter', 'TX', 'municipal', false, %L, DATE '2000-01-01', 'Battery charter 1', DATE '2000-01-01'); $q$, pg_temp.u('a1'), pg_temp.u('a7'))
  || replace(pg_temp.lawrow('LT', 'late_fee_rules', 'late_fee', 'residential', '{"governs": "delegated_to_utility", "citation": "battery", "note": "battery"}', DATE '2020-01-01', 'municipal'), '{distribution}', '{master_meter}') || '; '
  || replace(pg_temp.tar('LFT', 'late_fee_tariffs', 'a1', 'residential', DATE '2026-01-01', pg_temp.fee()), '''distribution''', '''master_meter''') || '; '
  || pg_temp.chk(pg_temp.dec('x', 'c1', '1d', DATE '2026-08-20') || '; ' || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL) || '; '
    || replace(pg_temp.cite('x', NULL, pg_temp.id('LFT')), '''distribution''', '''master_meter''')), '23514', '[R4c]');
SET ROLE tally_app;
SELECT pg_temp.admits('D3e … its own rows',
  pg_temp.fees('D07', 'c2', '07', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'small_commercial'), pg_temp.id('LFS'), 'small_commercial'));
SELECT pg_temp.refuses_at('D3f another utility''s tariff',
  pg_temp.fees('x', 'c1', '1d', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF4')), '23514', '[R4d]');
SELECT pg_temp.refuses_at('D3g a citation for a service the bill does not carry',
  pg_temp.chk(pg_temp.dec('x', 'c1', '1d', DATE '2026-08-20') || '; '
    || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL, 'residential', 'a1', 'water')), '23514', '[R4i]');
SELECT pg_temp.refuses_at('D3h a citation for a state the bill''s premise is not in',
  pg_temp.chk(pg_temp.dec('x', 'c1', '1d', DATE '2026-08-20') || '; '
    || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL, 'residential', 'a1', 'gas', 'PA')), '23514', '[R4i]');
-- The citation's shape.
SELECT pg_temp.refuses_at('D4a a citation naming neither a law nor a tariff', pg_temp.chk(pg_temp.dec('x', 'c1', '1d', DATE '2026-08-20') || '; ' || pg_temp.cite('x', NULL, NULL)),
  '23514', 'collections_decision_rules_one_rule_check');
SELECT pg_temp.refuses_at('D4b a citation naming both', pg_temp.chk(pg_temp.dec('x', 'c1', '1d', DATE '2026-08-20') || '; '
  || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10'))), '23514', 'collections_decision_rules_one_rule_check');
SELECT pg_temp.refuses_at('D4c the law cited twice', pg_temp.chk(pg_temp.dec('x', 'c1', '1d', DATE '2026-08-20') || '; '
  || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL) || '; '
  || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL)), '23505', 'collections_decision_rules_law_once');
SELECT pg_temp.refuses_at('D4d the tariff cited twice', pg_temp.chk(pg_temp.dec('x', 'c1', '1d', DATE '2026-08-20') || '; '
  || pg_temp.cite('x', NULL, pg_temp.id('LF10')) || '; ' || pg_temp.cite('x', NULL, pg_temp.id('LF10'))), '23505', 'collections_decision_rules_tariff_once');
SELECT pg_temp.refuses_at('D4e a late-fee rule cited by a decision that is not about a late fee',
  pg_temp.chk(pg_temp.dec('x', 'c1', '1d', DATE '2026-08-20', 'a1', 'eligible', NULL, 'collections_referral') || '; '
    || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL)), '23514', '[R4g]');
SELECT pg_temp.refuses_at('D4f a citation is never edited', $q$UPDATE public.collections_decision_rules SET customer_class = 'other'$q$, '42501', 'collections_decision_rules');
-- No rule, no fee.
SELECT pg_temp.as_user('b3');
SELECT pg_temp.refuses_at('D5a a city with no late-fee row charges none', pg_temp.chk(pg_temp.dec('x', 'c4', '09', DATE '2026-08-20', 'a3') || '; '
  || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL, 'residential', 'a3')), '23514', '[R4b]');
SELECT pg_temp.admits('D5b … its decision says so, and may cite the law it did find', pg_temp.chk(pg_temp.dec('D09', 'c4', '09', DATE '2026-08-20', 'a3', 'unevaluable') || '; '
  || pg_temp.cite('D09', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL, 'residential', 'a3')));
SELECT pg_temp.admits('D5c the city then states that it charges none, from 2026 on',
  pg_temp.tar('LF3', 'late_fee_tariffs', 'a3', 'residential', DATE '2026-01-01', '{"citation": "Battery ordinance", "charged": "none"}'));
SELECT pg_temp.refuses_at('D5d … and no fee can rest on that', pg_temp.chk(pg_temp.dec('x', 'c4', '09', DATE '2026-08-21', 'a3', 'eligible', 'D09') || '; '
  || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL, 'residential', 'a3') || '; '
  || pg_temp.cite('x', NULL, pg_temp.id('LF3'), 'residential', 'a3')), '23514', '[R4e]');
-- A law that tightens after the tariff was written: none allowed from September 1.
RESET ROLE;
SELECT pg_temp.admits('D6a the district''s small-commercial law becomes "none allowed" on September 1; its 5% tariff stands',
  pg_temp.close('late_fee_rules', pg_temp.id('LONE'), DATE '2026-09-01') || '; '
  || pg_temp.lawrow('LONE2', 'late_fee_rules', 'late_fee', 'small_commercial',
    '{"governs": "law", "citation": "battery", "cap": {"kind": "not_allowed", "citation": "battery"},
      "once_per_balance": {"required": true, "citation": "battery"}, "exempt_programs": {"codes": [], "citation": "battery"}}', DATE '2026-09-01'));
SET ROLE tally_app;
SELECT pg_temp.as_user('b4');
SELECT pg_temp.refuses_at('D6b … a bill issued September 5 takes no fee, whatever the tariff says',
  pg_temp.fees('x', 'c6', '10', DATE '2026-10-10', pg_temp.id('LONE2'), pg_temp.id('LF4'), 'small_commercial', 'a4'), '23514', '[R4f]');
RESET ROLE;
SELECT pg_temp.refuses_at('D6c a cap lowered to 3% after the 5% tariff was written: the fee cannot rest on the old tariff',
  pg_temp.close('late_fee_rules', pg_temp.id('LONE2'), DATE '2026-10-01') || '; '
  || pg_temp.lawrow('LONE3', 'late_fee_rules', 'late_fee', 'small_commercial',
    '{"governs": "law", "citation": "battery", "cap": {"kind": "one_time", "percent": 3, "citation": "battery"},
      "once_per_balance": {"required": true, "citation": "battery"}, "exempt_programs": {"codes": [], "citation": "battery"}}', DATE '2026-10-01') || '; '
  || pg_temp.fees('x', 'c6', '25', DATE '2026-12-10', pg_temp.id('LONE3'), pg_temp.id('LF4'), 'small_commercial', 'a4'), '23514', 'caps the fee at 3 percent');
-- (Ryan 2026-12-23, r3: no fee on the bills sent before the utility conformed.)
SELECT pg_temp.refuses_at('D6d … nor on the 3% the utility recorded after the bill went out: that bill takes no fee',
  pg_temp.issued('25', '2026-11-05 12:00+00') || '; ' || pg_temp.close('late_fee_rules', pg_temp.id('LONE2'), DATE '2026-10-01') || '; '
  || pg_temp.lawrow('LONE3', 'late_fee_rules', 'late_fee', 'small_commercial',
    '{"governs": "law", "citation": "battery", "cap": {"kind": "one_time", "percent": 3, "citation": "battery"},
      "once_per_balance": {"required": true, "citation": "battery"}, "exempt_programs": {"codes": [], "citation": "battery"}}', DATE '2026-10-01') || '; '
  || pg_temp.close('late_fee_tariffs', pg_temp.id('LF4'), DATE '2026-11-01') || '; '
  || pg_temp.tar('LF43', 'late_fee_tariffs', 'a4', 'small_commercial', DATE '2026-11-01', jsonb_set(pg_temp.fee(), '{amount,percent}', '3')) || '; '
  || pg_temp.fees('x', 'c6', '25', DATE '2026-12-10', pg_temp.id('LONE3'), pg_temp.id('LF43'), 'small_commercial', 'a4'), '23514', '[R4j]');
-- The fee must have been on record when the bill went out (Ryan 2026-12-23, r2).
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('D9a a fee recorded after the bill went out, though dated from before it',
  pg_temp.issued('1d', '2026-08-01 12:00+00') || '; ' || pg_temp.fees('x', 'c1', '1d', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10')), '23514', '[R4j]');
SELECT pg_temp.refuses_at('D9a2 … nor does correcting the bill since bring it under the fee: the original''s sending counts',
  pg_temp.issued('1d', '2026-08-01 12:00+00') || '; ' || pg_temp.newbill('28', 'c1', 'd1', DATE '2026-08-18', DATE '2026-09-02', '1d') || '; '
  || pg_temp.fees('x', 'c1', '28', DATE '2026-09-20', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10')), '23514', '[R4j]');
-- (The setting is aged first: a go-live typed today may be corrected today, -33 M2.)
SELECT pg_temp.refuses_at('D9b … moving a go-live that has passed does not reopen the setup',
  format($q$ALTER TABLE public.tenant_configuration_history DISABLE TRIGGER enforce_tenant_configuration_history_immutable;
            UPDATE public.tenant_configuration_history SET effective_from = effective_from - interval '60 days' WHERE tenant_id = %L AND config_key = 'cutover_date';
            ALTER TABLE public.tenant_configuration_history ENABLE ALWAYS TRIGGER enforce_tenant_configuration_history_immutable; $q$, pg_temp.u('a1'))
  || format('UPDATE public.tenants SET cutover_date = %L WHERE id = %L; ', pg_temp.today(), pg_temp.u('a1')) || pg_temp.issued('1d', '2026-08-01 12:00+00') || '; '
  || pg_temp.fees('x', 'c1', '1d', DATE '2026-08-20', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10')), '23514', '[R4j]');
SELECT pg_temp.ok('D9b2 a bill with no record of when it went out takes no fee recorded after setup', NOT public.lateness_tariff_on_record(pg_temp.u('a1'), now(), NULL));
SELECT pg_temp.undone('D9b3 a bill dated today may be decided today',
  pg_temp.newbill('28', 'c1', 'd1', pg_temp.today(), pg_temp.today() + 15) || '; '
  || pg_temp.fees('x', 'c1', '28', pg_temp.today(), pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10')));
SELECT pg_temp.as_user('b5');
SELECT pg_temp.undone('D9c a fee recorded while the utility is being set up covers the bills it brings over',
  pg_temp.tar('LF9', 'late_fee_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.fee()) || '; ' || pg_temp.issued('21', '2026-12-12 12:00+00') || '; '
  || pg_temp.fees('x', 'c7', '21', DATE '2026-12-22', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF9'), 'residential', 'a5'));
SELECT pg_temp.undone('D9d … or has no go-live day yet',
  format('UPDATE public.tenants SET cutover_date = NULL WHERE id = %L; ', pg_temp.u('a5'))
  || pg_temp.tar('LF9', 'late_fee_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.fee()) || '; ' || pg_temp.issued('21', '2026-12-12 12:00+00') || '; '
  || pg_temp.fees('x', 'c7', '21', DATE '2026-12-22', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF9'), 'residential', 'a5'));
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('D9e no decision rests on a rule for a day that has not come (a bill with a mistyped date)',
  pg_temp.newbill('28', 'c1', 'd1', DATE '2072-12-16', DATE '2072-12-31') || '; ' || pg_temp.chk(pg_temp.dec('x', 'c1', '28', DATE '2026-12-20', 'a1', 'unevaluable') || '; '
  || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL)), '23514', '[R4k]');
-- One bill, two services: one law and one tariff for each.
RESET ROLE;
INSERT INTO public.collections_customer_classes (state_code, service_type, class_code, description, source_note)
VALUES ('TX', 'water', 'residential', 'battery class', 'battery-35 fixture');
SELECT pg_temp.admits('D7a a water law row and the city''s water fee', pg_temp.lawrow('LW', 'late_fee_rules', 'late_fee', 'residential',
    '{"governs": "delegated_to_utility", "citation": "battery", "note": "battery"}', DATE '2020-01-01', 'municipal', 'water') || '; '
  || pg_temp.tar('LFW', 'late_fee_tariffs', 'a1', 'residential', DATE '2020-01-01', pg_temp.fee(), 'water'));
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('D7b a gas-and-water bill whose decision cites the water law but no water tariff',
  pg_temp.chk(pg_temp.dec('x', 'c1', '0f', DATE '2026-08-20') || '; ' || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL) || '; '
    || pg_temp.cite('x', NULL, pg_temp.id('LF10')) || '; ' || pg_temp.cite('x', pg_temp.id('LW'), NULL, 'residential', 'a1', 'water')), '23514', '[R4b]');
SELECT pg_temp.undone('D7b2 … where the water tariff charges no fee, the gas fee still stands on the one decision (limit L4)',
  pg_temp.close('late_fee_tariffs', pg_temp.id('LFW'), DATE '2026-07-01') || '; '
  || pg_temp.tar('LFWN', 'late_fee_tariffs', 'a1', 'residential', DATE '2026-07-01', '{"citation": "Battery tariff", "charged": "none"}', 'water') || '; '
  || pg_temp.chk(pg_temp.dec('x', 'c1', '0f', DATE '2026-08-20') || '; ' || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL) || '; '
    || pg_temp.cite('x', NULL, pg_temp.id('LF10')) || '; ' || pg_temp.cite('x', pg_temp.id('LW'), NULL, 'residential', 'a1', 'water') || '; '
    || pg_temp.cite('x', NULL, pg_temp.id('LFWN'), 'residential', 'a1', 'water')));
RESET ROLE;
SELECT pg_temp.undone('D7b2a … where the water fee was recorded after the bill went out, the gas fee stands',
  pg_temp.onrecord('LF10', '2026-07-01 12:00+00') || '; ' || pg_temp.issued('0f', '2026-07-12 12:00+00') || '; '
  || pg_temp.chk(pg_temp.dec('x', 'c1', '0f', DATE '2026-08-20') || '; ' || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL) || '; '
    || pg_temp.cite('x', NULL, pg_temp.id('LF10')) || '; ' || pg_temp.cite('x', pg_temp.id('LW'), NULL, 'residential', 'a1', 'water') || '; '
    || pg_temp.cite('x', NULL, pg_temp.id('LFW'), 'residential', 'a1', 'water')));
SELECT pg_temp.refuses_at('D7b2b … where both were, there is no fee',
  pg_temp.issued('0f', '2026-07-12 12:00+00') || '; ' || pg_temp.chk(pg_temp.dec('x', 'c1', '0f', DATE '2026-08-20') || '; ' || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL) || '; '
    || pg_temp.cite('x', NULL, pg_temp.id('LF10')) || '; ' || pg_temp.cite('x', pg_temp.id('LW'), NULL, 'residential', 'a1', 'water') || '; '
    || pg_temp.cite('x', NULL, pg_temp.id('LFW'), 'residential', 'a1', 'water')), '23514', '[R4j]');
SELECT pg_temp.undone('D7b2c … where the water fee breaks the water law, the gas fee stands',
  pg_temp.close('late_fee_rules', pg_temp.id('LW'), DATE '2026-07-01') || '; '
  || pg_temp.lawrow('LW3', 'late_fee_rules', 'late_fee', 'residential',
    '{"governs": "law", "citation": "battery", "cap": {"kind": "one_time", "percent": 3, "citation": "battery"},
      "once_per_balance": {"required": true, "citation": "battery"}, "exempt_programs": {"codes": [], "citation": "battery"}}', DATE '2026-07-01', 'municipal', 'water') || '; '
  || pg_temp.chk(pg_temp.dec('x', 'c1', '0f', DATE '2026-08-20') || '; ' || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL) || '; '
    || pg_temp.cite('x', NULL, pg_temp.id('LF10')) || '; ' || pg_temp.cite('x', pg_temp.id('LW3'), NULL, 'residential', 'a1', 'water') || '; '
    || pg_temp.cite('x', NULL, pg_temp.id('LFW'), 'residential', 'a1', 'water')));
SET ROLE tally_app;
SELECT pg_temp.undone('D7b3 a general charge beside the gas needs no rule of its own',
  pg_temp.fees('x', 'c1', '1a', DATE '2026-08-25', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10')));
SELECT pg_temp.refuses_at('D7b4 a bill of a general charge only: no service, no rule, no fee', pg_temp.chk(pg_temp.dec('x', 'c1', '1b', DATE '2026-08-25')), '23514', '[R4a]');
RESET ROLE;
INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, is_consolidated, invoice_type, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
SELECT pg_temp.id(v.n), pg_temp.u('a1'), 'B35-' || v.n, pg_temp.u('c1'), true, 'consolidated', DATE '2026-08-07', '2026-07', DATE '2026-07-01', DATE '2026-07-31', DATE '2026-08-22', 100.00
  FROM (VALUES ('CP1'), ('CP2')) v(n);
INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class)
VALUES (pg_temp.u('a1'), pg_temp.id('CP1'), 0, 'general', 'consolidated_summary', 'child bills', 100.00, 100.00, 'regulated'),
       (pg_temp.u('a1'), pg_temp.id('CP2'), 0, 'gas', 'base_charge', 'gas service', 100.00, 100.00, 'regulated');
INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, is_consolidated_child, parent_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
VALUES (pg_temp.id('CC1'), pg_temp.u('a1'), 'B35-CC1', pg_temp.u('c1'), pg_temp.u('d5'), true, pg_temp.id('CP1'), DATE '2026-08-07', '2026-07', DATE '2026-07-01', DATE '2026-07-31', DATE '2026-08-22', 100.00);
INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class)
VALUES (pg_temp.u('a1'), pg_temp.id('CC1'), 0, 'gas', 'base_charge', 'gas service', 100.00, 100.00, 'regulated');
SELECT pg_temp.snap(pg_temp.id('CC1'), DATE '2026-07-31', now()), pg_temp.snap(pg_temp.id('CP1'), DATE '2026-07-31', now()), pg_temp.snap(pg_temp.id('CP2'), DATE '2026-07-31', now());
UPDATE public.invoices SET status = 'pending' WHERE id = pg_temp.id('CC1');
UPDATE public.invoices SET status = 'pending' WHERE id IN (pg_temp.id('CP1'), pg_temp.id('CP2'));
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.undone('D7b5 a consolidated bill takes its service and premise from its child bill',
  replace(pg_temp.fees('x', 'c1', '01', DATE '2026-08-25', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10')), pg_temp.u('01')::text, pg_temp.id('CP1')::text));
SELECT pg_temp.refuses_at('D7b6 … and cites the rules of the child''s service',
  replace(pg_temp.chk(pg_temp.dec('x', 'c1', '01', DATE '2026-08-25')), pg_temp.u('01')::text, pg_temp.id('CP1')::text), '23514', 'gas charges');
SELECT pg_temp.refuses_at('D7b7 … not of a service neither it nor its child carries',
  pg_temp.chk(replace(pg_temp.dec('x', 'c1', '01', DATE '2026-08-25'), pg_temp.u('01')::text, pg_temp.id('CP1')::text) || '; ' || pg_temp.cite('x', pg_temp.id('LW'), NULL, 'residential', 'a1', 'water')), '23514', '[R4i]');
SELECT pg_temp.refuses_at('D7b8 … nor of a state its child''s premise is not in',
  pg_temp.chk(replace(pg_temp.dec('x', 'c1', '01', DATE '2026-08-25'), pg_temp.u('01')::text, pg_temp.id('CP1')::text) || '; '
  || pg_temp.cite('x', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL, 'residential', 'a1', 'gas', 'OK')), '23514', '[R4i]');
SELECT pg_temp.undone('D7b9 a consolidated bill that names no premise at all: the state the utility serves under',
  replace(pg_temp.fees('x', 'c1', '01', DATE '2026-08-25', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10')), pg_temp.u('01')::text, pg_temp.id('CP2')::text));
RESET ROLE;
SELECT pg_temp.undone('D7b10 a child bill not yet issued is no part of the consolidated bill', format($q$INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, is_consolidated_child, parent_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
             VALUES (%L, %L, 'B35-CC2', %L, %L, true, %L, DATE '2026-08-07', '2026-07', DATE '2026-07-01', DATE '2026-07-31', DATE '2026-08-22', 100.00);
             INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class)
             VALUES (%L, %L, 0, 'water', 'base_charge', 'water service', 100.00, 100.00, 'regulated'); $q$,
          pg_temp.id('CC2'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('d5'), pg_temp.id('CP1'), pg_temp.u('a1'), pg_temp.id('CC2'))
  || replace(pg_temp.fees('x', 'c1', '01', DATE '2026-08-25', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10')), pg_temp.u('01')::text, pg_temp.id('CP1')::text));
SELECT pg_temp.undone('D7b11 nor is one issued and since voided', format($q$INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, is_consolidated_child, parent_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
             VALUES (%L, %L, 'B35-CC2', %L, %L, true, %L, DATE '2026-08-07', '2026-07', DATE '2026-07-01', DATE '2026-07-31', DATE '2026-08-22', 100.00);
             INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class)
             VALUES (%L, %L, 0, 'water', 'base_charge', 'water service', 100.00, 100.00, 'regulated'); $q$,
          pg_temp.id('CC2'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('d5'), pg_temp.id('CP1'), pg_temp.u('a1'), pg_temp.id('CC2'))
  || format($q$SELECT pg_temp.snap(%L, DATE '2026-07-31', now()); UPDATE public.invoices SET status = 'pending' WHERE id = %L;
             INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
             VALUES (%L, %L, DATE '2026-08-07', 'charge', 'B35-CC2', 100.00, 'invoice', %L); SELECT public.void_invoice(%L, %L, 'wrong_rate', 'bat35 child', true); $q$,
            pg_temp.id('CC2'), pg_temp.id('CC2'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CC2'), pg_temp.id('CC2'), pg_temp.u('b1'))
  || replace(pg_temp.fees('x', 'c1', '01', DATE '2026-08-25', pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id('LF10')), pg_temp.u('01')::text, pg_temp.id('CP1')::text));
SET ROLE tally_app;
SELECT pg_temp.admits('D7c … both services'' rows, on the one decision',
  pg_temp.chk(pg_temp.dec('D0f', 'c1', '0f', DATE '2026-08-20') || '; ' || pg_temp.cite('D0f', pg_temp.law('late_fee_rules', 'municipal', 'residential'), NULL) || '; '
    || pg_temp.cite('D0f', NULL, pg_temp.id('LF10')) || '; ' || pg_temp.cite('D0f', pg_temp.id('LW'), NULL, 'residential', 'a1', 'water') || '; '
    || pg_temp.cite('D0f', NULL, pg_temp.id('LFW'), 'residential', 'a1', 'water')));
SELECT pg_temp.refuses_at('D3i the utility''s tariff of another service', format('SELECT public.lateness_rules_cite(''x'', ''R4d'', ''public.late_fee_rules'', NULL, ''public.late_fee_tariffs'', %L, %L, ''gas'', ''distribution'', ''TX'', ''residential'', DATE ''2026-08-01'')',
  pg_temp.id('LFW'), pg_temp.u('a1')), '23514', '[R4d]');
SELECT pg_temp.refuses_at('D3j … of another state', format('SELECT public.lateness_rules_cite(''x'', ''R4d'', ''public.late_fee_rules'', NULL, ''public.late_fee_tariffs'', %L, %L, ''gas'', ''distribution'', ''OK'', ''residential'', DATE ''2026-08-01'')',
  pg_temp.id('LF10'), pg_temp.u('a1')), '23514', '[R4d]');
SELECT pg_temp.refuses_at('D3k … of another kind of system', format('SELECT public.lateness_rules_cite(''x'', ''R4d'', ''public.late_fee_rules'', NULL, ''public.late_fee_tariffs'', %L, %L, ''gas'', ''transmission'', ''TX'', ''residential'', DATE ''2026-08-01'')',
  pg_temp.id('LF10'), pg_temp.u('a1')), '23514', '[R4d]');
-- A cited rule stays in force on the day it was cited for: the issue day, not the decision's.
SELECT pg_temp.refuses_at('D8a the 10% row, cited for a bill issued July 12, cannot close on July 12',
  pg_temp.close('late_fee_tariffs', pg_temp.id('LF10'), DATE '2026-07-12'), '23514', 'cannot close on');
SELECT pg_temp.undone('D8b … July 13 is fine, though the decision was made in August', pg_temp.close('late_fee_tariffs', pg_temp.id('LF10'), DATE '2026-07-13'));
RESET ROLE;
SELECT pg_temp.refuses_at('D8c the city law row, cited for the same bill, cannot close on July 12',
  pg_temp.close('late_fee_rules', pg_temp.law('late_fee_rules', 'municipal', 'residential'), DATE '2026-07-12'), '23514', 'cannot close on');
SELECT pg_temp.undone('D8d … July 13 is fine', pg_temp.close('late_fee_rules', pg_temp.law('late_fee_rules', 'municipal', 'residential'), DATE '2026-07-13'));

-- ============================================================== P a plan keeps the terms it was made under (R5)
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('P1a a plan starting today, its terms citing nothing',
  pg_temp.enr('E1', 'c5', pg_temp.today()) || '; ' || pg_temp.terms('E1', NULL, NULL) || '; ' || pg_temp.inst('E1', pg_temp.today() + 30));
SELECT pg_temp.refuses_at('P1b … is not activated: what would break it is not known', pg_temp.chk(pg_temp.act('E1')), '23514', '[R5b]');
SELECT pg_temp.refuses_at('P1c … nor with the law alone', pg_temp.chk(format('UPDATE public.payment_plan_terms SET plan_rule_id = %L WHERE enrollment_id = %L',
    pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('E1')) || '; ' || pg_temp.act('E1')), '23514', '[R5b]');
SELECT pg_temp.refuses_at('P2a another owner type''s law row', format('UPDATE public.payment_plan_terms SET plan_rule_id = %L, plan_tariff_id = %L WHERE enrollment_id = %L',
    pg_temp.law('payment_plan_rules', 'investor_owned', 'residential'), pg_temp.id('PP1'), pg_temp.id('E1')), '23514', '[R5a]');
SELECT pg_temp.refuses_at('P2b another class''s law row', format('UPDATE public.payment_plan_terms SET plan_rule_id = %L, plan_tariff_id = %L WHERE enrollment_id = %L',
    pg_temp.law('payment_plan_rules', 'municipal', 'other'), pg_temp.id('PP1'), pg_temp.id('E1')), '23514', '[R5a]');
SELECT pg_temp.refuses_at('P2c a tariff not yet in force on the plan''s first day',
  pg_temp.close('payment_plan_tariffs', pg_temp.id('PP1'), pg_temp.today() + 1) || '; '
  || pg_temp.tar('PP2', 'payment_plan_tariffs', 'a1', 'residential', pg_temp.today() + 1, pg_temp.plan()) || '; '
  || format('UPDATE public.payment_plan_terms SET plan_rule_id = %L, plan_tariff_id = %L WHERE enrollment_id = %L',
            pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PP2'), pg_temp.id('E1')), '23514', 'is not in force on');
-- A plan rests on its rules once activated, on its first day or the day they were cited, whichever is later.
RESET ROLE;
SELECT pg_temp.refuses_at('P5a a plan whose cited tariff was closed while it waited is not activated',
  pg_temp.enr('E5', 'c1', pg_temp.today()) || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PP1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 30) || '; ' || pg_temp.close('payment_plan_tariffs', pg_temp.id('PP1'), pg_temp.today()) || '; ' || pg_temp.act('E5'), '23514', 'is not in force on');
SELECT pg_temp.refuses_at('P5b a plan recorded today and dated back does not take a tariff since replaced',
  pg_temp.close('payment_plan_tariffs', pg_temp.id('PP1'), pg_temp.today() - 10) || '; ' || pg_temp.enr('E5', 'c1', pg_temp.today() - 40) || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PP1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 30), '23514', 'is not in force on');
SELECT pg_temp.undone('P5c … it takes the one in force today',
  pg_temp.close('payment_plan_tariffs', pg_temp.id('PP1'), pg_temp.today() - 10) || '; '
  || pg_temp.tar('PPN', 'payment_plan_tariffs', 'a1', 'residential', pg_temp.today() - 10, pg_temp.plan()) || '; ' || pg_temp.enr('E5', 'c1', pg_temp.today() - 40) || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PPN')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 30) || '; ' || pg_temp.act('E5'));
SELECT pg_temp.undone('P5d the day its rules were cited is the database''s, and stays when other terms are edited',
  pg_temp.enr('E5', 'c1', pg_temp.today()) || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PP1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 30) || format($q$; UPDATE public.payment_plan_terms SET rules_cited_on = DATE '2020-01-01', covered_amount = 100.00 WHERE enrollment_id = %L;
    DO $x$ BEGIN IF (SELECT rules_cited_on FROM public.payment_plan_terms WHERE enrollment_id = %L) IS DISTINCT FROM pg_temp.today() THEN RAISE EXCEPTION 'the caller''s day was kept'; END IF; END $x$$q$,
    pg_temp.id('E5'), pg_temp.id('E5')));
SELECT pg_temp.refuses_at('P5e a plan is activated no earlier than its first day', pg_temp.enr('E5', 'c1', pg_temp.today() + 1) || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PP1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 30) || '; ' || pg_temp.act('E5'), '23514', 'the day it is signed');
SELECT pg_temp.refuses_at('P5f a penalty the law has since forbidden: the plan cannot rest on the old tariff',
  pg_temp.close('payment_plan_tariffs', pg_temp.id('PP1'), pg_temp.today() - 5) || '; '
  || pg_temp.tar('PPX', 'payment_plan_tariffs', 'a1', 'residential', pg_temp.today() - 5, pg_temp.plan('{"one_time_penalty": {"kind": "percent", "percent": 5}}')) || '; '
  || pg_temp.close('payment_plan_rules', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.today() - 3) || '; '
  || pg_temp.lawrow('LPN', 'payment_plan_rules', 'payment_plan', 'residential',
       '{"governs": "law", "citation": "battery", "one_time_penalty": {"kind": "not_allowed", "citation": "battery"}, "finance_charge": {"kind": "not_allowed", "citation": "battery"}}',
       pg_temp.today() - 3, 'municipal') || '; ' || pg_temp.enr('E5', 'c1', pg_temp.today()) || '; ' || pg_temp.terms('E5', pg_temp.id('LPN'), pg_temp.id('PPX')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 30) || '; ' || pg_temp.act('E5'), '23514', '[R5d]');
SELECT pg_temp.undone('P5g a plan mistyped for 2099 and cancelled holds neither the tariff nor the law open',
  pg_temp.enr('E5', 'c1', DATE '2099-01-01') || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PP1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 30) || format($q$; INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason) VALUES (%L, %L, 'canceled', pg_temp.today(), 'bat35 mistyped'); $q$, pg_temp.u('a1'), pg_temp.id('E5'))
  || pg_temp.close('payment_plan_tariffs', pg_temp.id('PP1'), pg_temp.today() + 1) || '; ' || pg_temp.close('payment_plan_rules', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.today() + 1));
SELECT pg_temp.as_user('b5');
SELECT pg_temp.undone('P5h while the utility is being set up, a plan brought over keeps the tariff it was signed under',
  pg_temp.tar('PL1', 'payment_plan_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.plan()) || '; ' || pg_temp.close('payment_plan_tariffs', pg_temp.id('PL1'), DATE '2026-12-13') || '; '
  || replace(replace(pg_temp.enr('E5', 'c1', DATE '2026-12-11') || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PL1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 30), pg_temp.u('a1')::text, pg_temp.u('a5')::text), pg_temp.u('c1')::text, pg_temp.u('c7')::text) || '; ' || pg_temp.act('E5', true));
-- What a load cites is judged like any plan's (r3).
SELECT pg_temp.refuses_at('P6a a plan brought over citing a tariff closed before its first day',
  pg_temp.tar('PL1', 'payment_plan_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.plan()) || '; ' || pg_temp.a5(pg_temp.enr('E5', 'c1', DATE '2026-12-20') || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PL1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40)) || '; ' || pg_temp.close('payment_plan_tariffs', pg_temp.id('PL1'), DATE '2026-12-13') || '; ' || pg_temp.act('E5', true), '23514', 'is not in force on');
SELECT pg_temp.refuses_at('P6b … or one its own law forbids',
  pg_temp.tar('PL1', 'payment_plan_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.plan('{"one_time_penalty": {"kind": "percent", "percent": 5}}')) || '; '
  || pg_temp.close('payment_plan_rules', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.today() - 3) || '; '
  || pg_temp.lawrow('LPN', 'payment_plan_rules', 'payment_plan', 'residential',
       '{"governs": "law", "citation": "battery", "one_time_penalty": {"kind": "not_allowed", "citation": "battery"}, "finance_charge": {"kind": "not_allowed", "citation": "battery"}}',
       pg_temp.today() - 3, 'municipal') || '; ' || pg_temp.a5(pg_temp.enr('E5', 'c1', pg_temp.today() - 1) || '; ' || pg_temp.terms('E5', pg_temp.id('LPN'), pg_temp.id('PL1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40)) || '; ' || pg_temp.act('E5', true), '23514', '[R5d]');
SELECT pg_temp.refuses_at('P6b2 … nor may it leave the law off and cite the tariff alone',
  pg_temp.tar('PL1', 'payment_plan_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.plan()) || '; ' || pg_temp.a5(pg_temp.enr('E5', 'c1', pg_temp.today() - 1) || '; ' || pg_temp.terms('E5', NULL, pg_temp.id('PL1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40)) || '; ' || pg_temp.act('E5', true), '23514', 'cites both or neither [R5b]');
SELECT pg_temp.refuses_at('P6b3 … or the law alone',
  pg_temp.a5(pg_temp.enr('E5', 'c1', pg_temp.today() - 1) || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), NULL) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40)) || '; ' || pg_temp.act('E5', true), '23514', '[R5b]');
SELECT pg_temp.undone('P6b4 during setup, an edit of the amount leaves the citation unjudged, though its tariff has closed',
  pg_temp.tar('PL1', 'payment_plan_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.plan()) || '; ' || pg_temp.a5(pg_temp.enr('E5', 'c1', DATE '2026-12-11') || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PL1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40)) || '; ' || pg_temp.close('payment_plan_tariffs', pg_temp.id('PL1'), DATE '2026-12-11') || '; ' || format('UPDATE public.payment_plan_terms SET covered_amount = 130 WHERE enrollment_id = %L', pg_temp.id('E5')));
SELECT pg_temp.undone('P6c … one that cites nothing may start later than today', pg_temp.a5(pg_temp.enr('E5', 'c1', pg_temp.today() + 10) || '; ' || pg_temp.terms('E5', NULL, NULL) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40)) || '; ' || pg_temp.act('E5', true));
SELECT pg_temp.refuses_at('P6d … one that cites its rules may not: they would be held open to that day',
  pg_temp.tar('PL1', 'payment_plan_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.plan()) || '; ' || pg_temp.a5(pg_temp.enr('E5', 'c1', pg_temp.today() + 10) || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PL1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40)) || '; ' || pg_temp.act('E5', true), '23514', '[R5c]');
SELECT pg_temp.refuses_at('P6e0 a plan left pending from setup is not activated after go-live on the terms written then',
  pg_temp.tar('PL1', 'payment_plan_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.plan()) || '; ' || pg_temp.a5(pg_temp.enr('E5', 'c1', DATE '2026-12-11') || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PL1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40)) || '; ' || format('UPDATE public.tenants SET cutover_date = %L WHERE id = %L; ', pg_temp.today() - 1, pg_temp.u('a5')) || pg_temp.act('E5'), '23514', '[R5e]');
SELECT pg_temp.refuses_at('P6e … nor edited at all on a tariff since withdrawn, and the refusal says why',
  pg_temp.tar('PL1', 'payment_plan_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.plan()) || '; ' || pg_temp.a5(pg_temp.enr('E5', 'c1', DATE '2026-12-11') || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PL1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40)) || '; ' || pg_temp.close('payment_plan_tariffs', pg_temp.id('PL1'), DATE '2026-12-13') || '; ' || format('UPDATE public.tenants SET cutover_date = %L WHERE id = %L; ', pg_temp.today() - 1, pg_temp.u('a5')) || format('UPDATE public.payment_plan_terms SET covered_amount = 130 WHERE enrollment_id = %L', pg_temp.id('E5')), '23514', 'first edit after that judges them by its first day or today, whichever is later');
SELECT pg_temp.refuses_at('P6e2 … nor where no service profile covers today: it names the plan there too',
  pg_temp.tar('PL1', 'payment_plan_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.plan()) || '; ' || pg_temp.a5(pg_temp.enr('E5', 'c1', DATE '2026-12-11') || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PL1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40)) || '; ' || format('UPDATE public.tenants SET cutover_date = %L WHERE id = %L; ', pg_temp.today() - 1, pg_temp.u('a5')) || format('UPDATE public.utility_service_profiles SET effective_to = %L WHERE tenant_id = %L; ', pg_temp.today() - 1, pg_temp.u('a5')) || format('UPDATE public.payment_plan_terms SET covered_amount = 130 WHERE enrollment_id = %L', pg_temp.id('E5')), 'P0002', 'first edit after that judges them');
SELECT pg_temp.undone('P6e3 … a citation changed since is refused in its own words, not those of a first edit',
  pg_temp.tar('PL1', 'payment_plan_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.plan()) || '; ' || pg_temp.a5(pg_temp.enr('E5', 'c1', DATE '2026-12-11') || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PL1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40)) || '; ' || pg_temp.close('payment_plan_tariffs', pg_temp.id('PL1'), DATE '2026-12-13') || '; ' || format('UPDATE public.tenants SET cutover_date = %L WHERE id = %L; ', pg_temp.today() - 1, pg_temp.u('a5')) || format($q$DO $x$ BEGIN
      UPDATE public.payment_plan_terms SET customer_class = 'small_commercial' WHERE enrollment_id = %L;
      RAISE EXCEPTION 'the changed citation was accepted' USING ERRCODE = 'P0097';
    EXCEPTION WHEN check_violation THEN
      RAISE NOTICE 'codex-r6 caught SQLSTATE=%% message=%%', SQLSTATE, SQLERRM;
      IF strpos(SQLERRM, '[R5a]') = 0 OR strpos(SQLERRM, 'first edit') > 0 THEN RAISE EXCEPTION 'refused with: %%', SQLERRM; END IF;
    END $x$$q$, pg_temp.id('E5')));
SELECT pg_temp.undone('P6f … its terms written again are judged by today, and dated so',
  pg_temp.tar('PL1', 'payment_plan_tariffs', 'a5', 'residential', DATE '2026-12-10', pg_temp.plan()) || '; ' || pg_temp.a5(pg_temp.enr('E5', 'c1', DATE '2026-12-11') || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PL1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40)) || '; ' || format('UPDATE public.tenants SET cutover_date = %L WHERE id = %L; ', pg_temp.today() - 1, pg_temp.u('a5')) || format('UPDATE public.payment_plan_terms SET rules_cited_on = NULL WHERE enrollment_id = %L; ', pg_temp.id('E5')) || pg_temp.act('E5')
  || format($q$; DO $x$ BEGIN IF (SELECT rules_cited_on FROM public.payment_plan_terms WHERE enrollment_id = %L) IS DISTINCT FROM pg_temp.today() THEN RAISE EXCEPTION 'not dated today'; END IF; END $x$$q$, pg_temp.id('E5')));
SELECT pg_temp.as_user('b1');
SELECT pg_temp.undone('P6f2 once dated, an edit of the amount leaves the citation and its day, though its tariff has closed since',
  pg_temp.enr('E5', 'c1', pg_temp.today() - 5) || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PP1')) || '; ' || pg_temp.close('payment_plan_tariffs', pg_temp.id('PP1'), pg_temp.today()) || '; ' || format('UPDATE public.payment_plan_terms SET covered_amount = 130 WHERE enrollment_id = %L', pg_temp.id('E5')));
SELECT pg_temp.refuses_at('P6g a plan dated back holds its tariff to the day it was cited, not only its first day',
  pg_temp.enr('E5', 'c1', pg_temp.today() - 5) || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PP1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40) || '; ' || pg_temp.act('E5') || '; ' || pg_temp.close('payment_plan_tariffs', pg_temp.id('PP1'), pg_temp.today() - 2), '23514', 'cannot close on');
SELECT pg_temp.refuses_at('P6h … and its law',
  pg_temp.enr('E5', 'c1', pg_temp.today() - 5) || '; ' || pg_temp.terms('E5', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PP1')) || '; ' || pg_temp.inst('E5', pg_temp.today() + 40) || '; ' || pg_temp.act('E5') || '; ' || pg_temp.close('payment_plan_rules', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.today() - 2), '23514', 'cannot close on');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('P3a both rows written while the plan is pending, and the plan activated',
  pg_temp.chk(format('UPDATE public.payment_plan_terms SET plan_rule_id = %L, plan_tariff_id = %L WHERE enrollment_id = %L',
    pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PP1'), pg_temp.id('E1')) || '; ' || pg_temp.act('E1')));
SELECT pg_temp.refuses_at('P3b the terms are fixed from activation', format('UPDATE public.payment_plan_terms SET plan_tariff_id = NULL WHERE enrollment_id = %L', pg_temp.id('E1')), '23514', '[P3c]');
SELECT pg_temp.refuses_at('P3c the cited tariff cannot close on the plan''s first day', pg_temp.close('payment_plan_tariffs', pg_temp.id('PP1'), pg_temp.today()), '23514', 'cannot close on');
RESET ROLE;
SELECT pg_temp.refuses_at('P3f nor the cited plan law', pg_temp.close('payment_plan_rules', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.today()), '23514', 'cannot close on');
SET ROLE tally_app;
SELECT pg_temp.admits('P3d … it may close the day after, and a harsher one follow it',
  pg_temp.close('payment_plan_tariffs', pg_temp.id('PP1'), pg_temp.today() + 1) || '; '
  || pg_temp.tar('PP3', 'payment_plan_tariffs', 'a1', 'residential', pg_temp.today() + 1, pg_temp.plan('{"one_time_penalty": {"kind": "percent", "percent": 20}}')));
SELECT pg_temp.ok('P3e … the signed plan keeps its own', (SELECT plan_tariff_id = pg_temp.id('PP1') FROM public.payment_plan_terms WHERE enrollment_id = pg_temp.id('E1')));

SELECT pg_temp.admits('P4a a second plan, starting today, citing the city''s rows',
  pg_temp.enr('E2', 'c1', pg_temp.today()) || '; ' || pg_temp.terms('E2', pg_temp.law('payment_plan_rules', 'municipal', 'residential'), pg_temp.id('PP1')) || '; '
  || pg_temp.inst('E2', pg_temp.today() + 30));
SELECT pg_temp.refuses_at('P4b … does not lose its class while it cites them', format('UPDATE public.payment_plan_terms SET customer_class = NULL WHERE enrollment_id = %L', pg_temp.id('E2')),
  '23514', 'payment_plan_terms_rules_check');

-- ============================================================== H history, tenancy, invariants
SELECT pg_temp.as_user('b2');
SELECT pg_temp.ok('H1 a utility sees none of another''s rows',
  NOT EXISTS (SELECT 1 FROM public.late_fee_tariffs WHERE tenant_id <> pg_temp.u('a2')) AND NOT EXISTS (SELECT 1 FROM public.payment_due_tariffs WHERE tenant_id <> pg_temp.u('a2'))
  AND NOT EXISTS (SELECT 1 FROM public.payment_plan_tariffs WHERE tenant_id <> pg_temp.u('a2')) AND NOT EXISTS (SELECT 1 FROM public.collections_decision_rules)
  AND NOT EXISTS (SELECT 1 FROM public.utility_calendar_weeks) AND NOT EXISTS (SELECT 1 FROM public.utility_calendar_days)
  AND (SELECT count(*) = 1 FROM public.due_date_delay_requests) AND (SELECT count(*) = 1 FROM public.due_date_delay_events));
SELECT pg_temp.refuses_at('H2 nor reads the date that counts on another''s bill',
  $q$SELECT public.invoice_due_date_as_of('00000000-0000-4000-8000-00000000350a', now())$q$, 'P0002', '[R3a]');
SELECT pg_temp.refuses_at('H3 nor asks for a delay in another''s name', pg_temp.req('x', 'c1', 'd1', '0c', 'one_bill', DATE '2026-12-18'), '42501', 'a utility writes its own rows only');
RESET ROLE;
SELECT pg_temp.refuses_at('H4 a law row is never edited', $q$UPDATE public.late_fee_rules SET source_note = 'x'$q$, '23001', 'late_fee_rules');
SELECT pg_temp.refuses_at('H5 a calendar entry is never edited, by the owner either', $q$UPDATE public.utility_calendar_days SET is_business_day = true$q$, '23001', 'utility_calendar_days');
SELECT pg_temp.refuses_at('H5b nor a citation', $q$UPDATE public.collections_decision_rules SET customer_class = 'other'$q$, '23001', 'collections_decision_rules');
SELECT pg_temp.refuses_at('H6 a citation is never truncated, even with CASCADE', 'TRUNCATE public.collections_decision_rules CASCADE', '23001', 'collections_decision_rules');
SELECT pg_temp.ok('H7 the comments say the core works out amounts and dates, and that a bill''s due date is read through its reader',
  (SELECT bool_and(obj_description(t, 'pg_class') ~* 'core') FROM unnest(ARRAY['public.payment_due_tariffs'::regclass, 'public.late_fee_tariffs'::regclass, 'public.payment_plan_tariffs'::regclass]) t)
  AND obj_description('public.invoice_due_date_as_of(uuid, timestamptz)'::regprocedure, 'pg_proc') ~ 'due_date');
SELECT pg_temp.ok('H8 the comment carried from -34 stands on its version guard',
  length(obj_description('public.enforce_notice_template_version()'::regprocedure, 'pg_proc')) > 0
  AND obj_description('public.enforce_notice_template_version()'::regprocedure, 'pg_proc') ~ 'v5\.4\.2-35');
SELECT pg_temp.admits('H9 -35''s guard invariant holds as built', $q$SELECT public.assert_lateness_guard_invariants()$q$);
SELECT pg_temp.refuses_at('H9a … and catches the commit-time check switched off',
  $q$ALTER TABLE public.collections_decisions DISABLE TRIGGER z_enforce_late_fee_rules_cited; SELECT public.assert_lateness_guard_invariants()$q$, '0LP01', 'z_enforce_late_fee_rules_cited');
SELECT pg_temp.refuses_at('H9b … an UPDATE granted on a citation',
  $q$GRANT UPDATE ON public.collections_decision_rules TO tally_app; SELECT public.assert_lateness_guard_invariants()$q$, '0LP01', 'collections_decision_rules');
SELECT pg_temp.refuses_at('H9c … a second policy on the requests',
  $q$CREATE POLICY wide ON public.due_date_delay_requests USING (true); SELECT public.assert_lateness_guard_invariants()$q$, '0LP01', 'unlisted');
SELECT pg_temp.refuses_at('H9d … a NOT NULL dropped',
  $q$ALTER TABLE public.utility_calendar_days ALTER COLUMN is_staffed_day DROP NOT NULL; SELECT public.assert_lateness_guard_invariants()$q$, '0LP01', 'lost NOT NULL');
SELECT pg_temp.refuses_at('H9e … a constraint dropped',
  $q$ALTER TABLE public.collections_decision_rules DROP CONSTRAINT collections_decision_rules_one_rule_check; SELECT public.assert_lateness_guard_invariants()$q$, '0LP01', 'collections_decision_rules_one_rule_check');
SELECT pg_temp.refuses_at('H9e2 … a grant on one column of a rule table',
  $q$GRANT UPDATE (created_at) ON public.late_fee_tariffs TO tally_app; SELECT public.assert_lateness_guard_invariants()$q$, '0LP01', 'late_fee_tariffs.created_at');
SELECT pg_temp.refuses_at('H9e3 … a column''s type changed',
  $q$ALTER TABLE public.payment_plan_terms ALTER COLUMN rules_cited_on TYPE text; SELECT public.assert_lateness_guard_invariants()$q$, '0LP01', 'rules_cited_on');
SELECT pg_temp.refuses_at('H9e4 … a rule table''s column no longer required',
  $q$ALTER TABLE public.late_fee_tariffs ALTER COLUMN created_at DROP NOT NULL; SELECT public.assert_lateness_guard_invariants()$q$, '0LP01', 'late_fee_tariffs.created_at');
SELECT pg_temp.refuses_at('H9e5 … or of another type',
  $q$ALTER TABLE public.late_fee_rules ALTER COLUMN source_note TYPE varchar(500); SELECT public.assert_lateness_guard_invariants()$q$, '0LP01', 'late_fee_rules.source_note');
SELECT pg_temp.refuses_at('H9f … the reader''s body replaced',
  $q$CREATE OR REPLACE FUNCTION public.invoice_due_date_as_of(p_invoice_id uuid, p_recorded_at timestamptz) RETURNS date LANGUAGE sql STABLE SET search_path = public, pg_temp
       AS 'SELECT due_date FROM public.invoices WHERE id = p_invoice_id'; SELECT public.assert_lateness_guard_invariants()$q$, '0LP01', 'invoice_due_date_as_of');
SELECT pg_temp.admits('H10 the decisions'' invariant holds with the new trigger listed', $q$SELECT public.assert_collections_guard_invariants()$q$);
SELECT pg_temp.admits('H11 the plans'' invariant holds with the new columns listed', $q$SELECT public.assert_enrollment_guard_invariants()$q$);
SELECT pg_temp.admits('H12 the rule template, tenancy, retention, core-role and seal invariants hold', $q$SELECT public.assert_rule_table_invariants(), public.assert_tenant_isolation_invariants(),
  public.assert_no_hard_delete_invariants(), public.assert_core_role_invariants(), public.assert_seal_role_invariants()$q$);

SELECT 'battery-35: all checks passed' AS result;
ROLLBACK;

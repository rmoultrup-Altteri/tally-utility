-- SOURCE ONLY: not executed by Codex. Run as owner on a fresh clone of tally
-- with frozen r6 applied and TEMP revoked from PUBLIC, tally_app, tally_core.
-- Fixture backdating/bypasses are owner-only. Every change rolls back.
\set ON_ERROR_STOP 1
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
    RAISE NOTICE 'PASS %', p_label;
    RETURN;
  WHEN OTHERS THEN
    RAISE NOTICE 'caught SQLSTATE=% message=%', SQLSTATE, SQLERRM;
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

-- ============================================================== more helpers
-- copyof(): a sent copy (duplicate) of a bill that was held and voided before it went out.
CREATE FUNCTION pg_temp.copyof(p_id text, p_orig text, p_date date, p_due date, p_orig_date date, p_orig_due date, p_sent timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('SET CONSTRAINTS ALL DEFERRED; SELECT pg_temp.bill(%L, ''c5'', ''d6'', %L, %L, NULL, ''a1'', ''{gas}'', false)', p_orig, p_orig_date, p_orig_due) || '; '
      || format('SELECT pg_temp.as_user(''b1''); UPDATE public.invoices SET status = ''held'', held_at = now(), held_by = %1$L, hold_reason = ''bat36'' WHERE id = %2$L; SELECT public.void_invoice(%2$L, %1$L, ''wrong_read'', ''bat36 never sent'', true)', pg_temp.u('b1'), pg_temp.u(p_orig)) || '; '
      || format($q$INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_type, replaces_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
         SELECT %1$L, tenant_id, 'B36-copy', customer_id, location_id, 'duplicate', id, %3$L, billing_period, period_start, period_end, %4$L, 100 FROM public.invoices WHERE id = %2$L;
       INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class) VALUES (%5$L, %1$L, 0, 'gas', 'base_charge', 'gas service', 100, 100, 'regulated');
       SELECT pg_temp.snap(id, period_end, now()) FROM public.invoices WHERE id = %1$L; UPDATE public.invoices SET status = 'pending' WHERE id = %1$L; SET CONSTRAINTS ALL IMMEDIATE$q$,
       pg_temp.u(p_id), pg_temp.u(p_orig), p_date, p_due, pg_temp.u('a1')) || '; ' || pg_temp.issued(p_id, p_sent)
$$;
-- standing(): c5's bill 28, dated and sent ten days ago, and a standing delay asked for and proved the day after.
CREATE FUNCTION pg_temp.standing() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT pg_temp.newbill('28', 'c5', 'd6', pg_temp.today() - 10, pg_temp.today() + 5) || '; ' || pg_temp.issued('28', now() - interval '10 days') || '; '
      || pg_temp.req('QE', 'c5', 'd6', '28', 'this_and_later', pg_temp.today() - 9, now() - interval '9 days') || '; '
      || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 9, now() - interval '9 days')
$$;
GRANT EXECUTE ON FUNCTION pg_temp.copyof(text, text, date, date, date, date, timestamptz), pg_temp.standing() TO tally_app;

-- A real run and a dry one; a reading of meter e6 locked by the real run to bill 26, and one not locked.
INSERT INTO public.billing_runs (id, tenant_id, run_number, billing_period, period_start, period_end, is_dry_run) VALUES
  (pg_temp.id('run/real'), pg_temp.u('a1'), 'B36-REAL', '2026-11', DATE '2026-11-01', DATE '2026-11-30', false),
  (pg_temp.id('run/dry'), pg_temp.u('a1'), 'B36-DRY', '2026-11', DATE '2026-11-01', DATE '2026-11-30', true);
INSERT INTO public.meter_readings (id, tenant_id, meter_id, reading_date, reading_value) VALUES
  (pg_temp.id('read/1'), pg_temp.u('a1'), pg_temp.u('e6'), DATE '2026-11-30', 50),
  (pg_temp.id('read/2'), pg_temp.u('a1'), pg_temp.u('e1'), DATE '2026-11-30', 60);
UPDATE public.meter_readings SET validation_status = 'approved', consumption = 10 WHERE id IN (pg_temp.id('read/1'), pg_temp.id('read/2'));
UPDATE public.meter_readings SET validation_status = 'released_to_billing' WHERE id IN (pg_temp.id('read/1'), pg_temp.id('read/2'));
UPDATE public.meter_readings SET validation_status = 'locked', billing_period_locked = true, locked_by_billing_run_id = pg_temp.id('run/real'), locked_by_invoice_id = pg_temp.u('26')
 WHERE id = pg_temp.id('read/1');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id) VALUES
  (pg_temp.id('led/26'), pg_temp.u('a1'), pg_temp.u('c5'), DATE '2026-12-16', 'charge', 'B36 bill 26', 100.00, 'invoice', pg_temp.u('26')),
  (pg_temp.id('led/0c'), pg_temp.u('a1'), pg_temp.u('c1'), DATE '2026-12-16', 'charge', 'B36 bill 0c', 100.00, 'invoice', pg_temp.u('0c'));

CREATE FUNCTION pg_temp.unsent(p_id text, p_date date, p_due date, p_void boolean) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('SET CONSTRAINTS ALL DEFERRED; SELECT pg_temp.bill(%L, ''c5'', ''d6'', %L, %L, NULL, ''a1'', ''{gas}'', false)', p_id, p_date, p_due)
      || format('; SELECT pg_temp.as_user(''b1''); UPDATE public.invoices SET status = ''held'', held_at = now(), held_by = %L, hold_reason = ''bat36'' WHERE id = %L', pg_temp.u('b1'), pg_temp.u(p_id))
      || CASE WHEN p_void THEN format('; SELECT public.void_invoice(%L, %L, ''wrong_read'', ''bat36 never sent'', true)', pg_temp.u(p_id), pg_temp.u('b1')) ELSE '' END
      || '; SET CONSTRAINTS ALL IMMEDIATE'
$$;
CREATE FUNCTION pg_temp.dup(p_id text, p_orig text, p_date date, p_due date, p_sent timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT 'SET CONSTRAINTS ALL DEFERRED; '
      || format($q$INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_type, replaces_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
         SELECT %1$L, tenant_id, 'B36-copy-' || %6$L, customer_id, location_id, 'duplicate', id, %3$L, billing_period, period_start, period_end, %4$L, 100 FROM public.invoices WHERE id = %2$L;
       INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class) VALUES (%5$L, %1$L, 0, 'gas', 'base_charge', 'gas service', 100, 100, 'regulated')$q$,
       pg_temp.u(p_id), pg_temp.u(p_orig), p_date, p_due, pg_temp.u('a1'), p_id)
      || CASE WHEN p_sent IS NULL THEN '' ELSE
           format('; SELECT pg_temp.snap(id, period_end, now()) FROM public.invoices WHERE id = %1$L; UPDATE public.invoices SET status = ''pending'' WHERE id = %1$L', pg_temp.u(p_id)) END
      || '; SET CONSTRAINTS ALL IMMEDIATE' || CASE WHEN p_sent IS NULL THEN '' ELSE '; ' || pg_temp.issued(p_id, p_sent) END
$$;
CREATE FUNCTION pg_temp.send(p_id text, p_at timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('SET CONSTRAINTS ALL DEFERRED; SELECT pg_temp.snap(id, period_end, now()) FROM public.invoices WHERE id = %1$L; UPDATE public.invoices SET status = ''pending'' WHERE id = %1$L; SET CONSTRAINTS ALL IMMEDIATE; ', pg_temp.u(p_id)) || pg_temp.issued(p_id, p_at)
$$;
CREATE FUNCTION pg_temp.memo(p_id text, p_orig text, p_date date, p_due date, p_sent timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT replace(pg_temp.dup(p_id, p_orig, p_date, p_due, p_sent), '''duplicate''', '''credit_memo''')
$$;
CREATE FUNCTION pg_temp.deep(p_orig text, p_n int, p_sent timestamptz) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_prev uuid := pg_temp.u(p_orig);
BEGIN
  FOR k IN 1..p_n LOOP
    INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_type, replaces_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
    SELECT pg_temp.id('deep/' || k), tenant_id, 'B36-deep-' || k, customer_id, location_id, 'duplicate', v_prev, invoice_date, billing_period, period_start, period_end, due_date, 100 FROM public.invoices WHERE id = v_prev;
    v_prev := pg_temp.id('deep/' || k);
  END LOOP;
  UPDATE public.invoices SET first_issued_at = p_sent WHERE id = v_prev;
END $$;
CREATE FUNCTION pg_temp.firstis(p_id uuid, p_want uuid) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v uuid := public.invoice_lineage_first_issued(p_id);
BEGIN IF v IS DISTINCT FROM p_want THEN RAISE EXCEPTION 'first bill sent: %, expected %', v, p_want; END IF; END $$;
CREATE FUNCTION pg_temp.feerows(p_at timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT pg_temp.tar('LF5', 'late_fee_tariffs', 'a1', 'residential', DATE '2020-01-01', pg_temp.fee()) || '; ' || pg_temp.close('late_fee_tariffs', pg_temp.id('LF5'), pg_temp.today() - 35) || '; '
      || pg_temp.tar('LF10', 'late_fee_tariffs', 'a1', 'residential', pg_temp.today() - 35, pg_temp.fee('{"amount": {"kind": "percent", "percent": 10}}')) || '; '
      || pg_temp.onrecord('LF5', p_at) || '; ' || pg_temp.onrecord('LF10', p_at)
$$;
CREATE FUNCTION pg_temp.latefee(p_invoice text, p_tariff text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT pg_temp.fees('F36', 'c5', p_invoice, pg_temp.today(), pg_temp.law('late_fee_rules', 'municipal', 'residential'), pg_temp.id(p_tariff))
$$;
DO $$ DECLARE f regprocedure; BEGIN
 FOR f IN SELECT oid::regprocedure FROM pg_proc WHERE pronamespace=pg_my_temp_schema() LOOP
  EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app,tally_core',f);
 END LOOP;
END $$;

CREATE FUNCTION pg_temp.day_roles(p_expected date) RETURNS void LANGUAGE plpgsql AS $$
DECLARE who text; got date;
BEGIN
 FOREACH who IN ARRAY ARRAY[current_user::text,'tally_app','tally_core'] LOOP
  EXECUTE format('SET LOCAL ROLE %I',who);
  got:=public.due_date_delay_bill_day(pg_temp.id('QE'),pg_temp.u('2c'));
  IF got IS DISTINCT FROM p_expected THEN RAISE EXCEPTION 'role=% got=% expected=%',current_user,got,p_expected; END IF;
  RAISE NOTICE 'PASS role=% day=% due=%',current_user,got,public.invoice_due_date_as_of(pg_temp.u('2c'),'infinity');
  RESET ROLE;
 END LOOP;
EXCEPTION WHEN OTHERS THEN
 RAISE NOTICE 'caught SQLSTATE=% message=%',SQLSTATE,SQLERRM; RAISE;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.day_roles(date) TO tally_app,tally_core;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.undone('named regular, family first earlier',
 pg_temp.unsent('29',pg_temp.today()-12,pg_temp.today()+3,false) || '; ' ||
 pg_temp.send('29',now()-interval '12 days') || '; ' ||
 pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7) || '; ' ||
 pg_temp.issued('2c',now()-interval '8 days') || '; ' ||
 pg_temp.req('QE','c5','d6','29','this_and_later',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 pg_temp.rev('QE','proof_accepted',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 'SELECT pg_temp.day_roles(pg_temp.today()-8)');
SELECT pg_temp.undone('named duplicate, family first earlier',
 pg_temp.unsent('29',pg_temp.today()-12,pg_temp.today()+3,false) || '; ' ||
 pg_temp.send('29',now()-interval '12 days') || '; ' ||
 pg_temp.dup('2a','29',pg_temp.today()-10,pg_temp.today()+5,now()-interval '10 days') || '; ' ||
 pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7) || '; ' ||
 pg_temp.issued('2c',now()-interval '8 days') || '; ' ||
 pg_temp.req('QE','c5','d6','2a','this_and_later',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 pg_temp.rev('QE','proof_accepted',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 'SELECT pg_temp.day_roles(pg_temp.today()-8)');
SELECT pg_temp.undone('named memo, family first later',
 pg_temp.unsent('29',pg_temp.today()-1,pg_temp.today()+14,false) || '; ' ||
 pg_temp.memo('2a','29',pg_temp.today()-10,pg_temp.today()+5,now()-interval '10 days') || '; ' ||
 pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7) || '; ' ||
 pg_temp.issued('2c',now()-interval '8 days') || '; ' ||
 pg_temp.req('QE','c5','d6','2a','this_and_later',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 pg_temp.rev('QE','proof_accepted',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 'SELECT pg_temp.day_roles(pg_temp.today()-8)' || '; ' ||
 pg_temp.send('29',now()-interval '1 day') || '; ' ||
 'SELECT pg_temp.day_roles(pg_temp.today()-8)');
SELECT pg_temp.undone('named memo, family first earlier',
 pg_temp.unsent('29',pg_temp.today()-12,pg_temp.today()+3,false) || '; ' ||
 pg_temp.send('29',now()-interval '12 days') || '; ' ||
 pg_temp.memo('2a','29',pg_temp.today()-10,pg_temp.today()+5,now()-interval '10 days') || '; ' ||
 pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7) || '; ' ||
 pg_temp.issued('2c',now()-interval '8 days') || '; ' ||
 pg_temp.req('QE','c5','d6','2a','this_and_later',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 pg_temp.rev('QE','proof_accepted',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 'SELECT pg_temp.day_roles(pg_temp.today()-8)');
SELECT pg_temp.undone('named memo, family first loaded',
 pg_temp.unsent('29',pg_temp.today()-12,pg_temp.today()+3,false) || '; ' ||
 pg_temp.send('29',now()-interval '12 days') || '; ' ||
 pg_temp.issued('29',NULL) || '; ' ||
 pg_temp.memo('2a','29',pg_temp.today()-10,pg_temp.today()+5,now()-interval '10 days') || '; ' ||
 pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7) || '; ' ||
 pg_temp.issued('2c',now()-interval '8 days') || '; ' ||
 pg_temp.req('QE','c5','d6','2a','this_and_later',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 pg_temp.rev('QE','proof_accepted',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 'SELECT pg_temp.day_roles(pg_temp.today()-8)');
SELECT pg_temp.undone('named memo_copy, family first later',
 pg_temp.unsent('29',pg_temp.today()-1,pg_temp.today()+14,false) || '; ' ||
 pg_temp.memo('2a','29',pg_temp.today()-10,pg_temp.today()+5,now()-interval '10 days') || '; ' ||
 pg_temp.dup('2b','2a',pg_temp.today()-9,pg_temp.today()+6,now()-interval '9 days') || '; ' ||
 pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7) || '; ' ||
 pg_temp.issued('2c',now()-interval '8 days') || '; ' ||
 pg_temp.req('QE','c5','d6','2b','this_and_later',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 pg_temp.rev('QE','proof_accepted',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 'SELECT pg_temp.day_roles(pg_temp.today()-8)' || '; ' ||
 pg_temp.send('29',now()-interval '1 day') || '; ' ||
 'SELECT pg_temp.day_roles(pg_temp.today()-8)');
SELECT pg_temp.undone('named memo_copy, family first earlier',
 pg_temp.unsent('29',pg_temp.today()-12,pg_temp.today()+3,false) || '; ' ||
 pg_temp.send('29',now()-interval '12 days') || '; ' ||
 pg_temp.memo('2a','29',pg_temp.today()-10,pg_temp.today()+5,now()-interval '10 days') || '; ' ||
 pg_temp.dup('2b','2a',pg_temp.today()-9,pg_temp.today()+6,now()-interval '9 days') || '; ' ||
 pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7) || '; ' ||
 pg_temp.issued('2c',now()-interval '8 days') || '; ' ||
 pg_temp.req('QE','c5','d6','2b','this_and_later',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 pg_temp.rev('QE','proof_accepted',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 'SELECT pg_temp.day_roles(pg_temp.today()-8)');
SELECT pg_temp.undone('named memo_copy, family first loaded',
 pg_temp.unsent('29',pg_temp.today()-12,pg_temp.today()+3,false) || '; ' ||
 pg_temp.send('29',now()-interval '12 days') || '; ' ||
 pg_temp.issued('29',NULL) || '; ' ||
 pg_temp.memo('2a','29',pg_temp.today()-10,pg_temp.today()+5,now()-interval '10 days') || '; ' ||
 pg_temp.dup('2b','2a',pg_temp.today()-9,pg_temp.today()+6,now()-interval '9 days') || '; ' ||
 pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7) || '; ' ||
 pg_temp.issued('2c',now()-interval '8 days') || '; ' ||
 pg_temp.req('QE','c5','d6','2b','this_and_later',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 pg_temp.rev('QE','proof_accepted',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 'SELECT pg_temp.day_roles(pg_temp.today()-8)');
SELECT pg_temp.undone('named standalone_memo, family first earlier',
 pg_temp.unsent('29',pg_temp.today()-10,pg_temp.today()+5,false) || '; ' ||
 format('UPDATE public.invoices SET invoice_type=''credit_memo'' WHERE id=%L',pg_temp.u('29')) || '; ' ||
 pg_temp.send('29',now()-interval '10 days') || '; ' ||
 pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7) || '; ' ||
 pg_temp.issued('2c',now()-interval '8 days') || '; ' ||
 pg_temp.req('QE','c5','d6','29','this_and_later',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 pg_temp.rev('QE','proof_accepted',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 'SELECT pg_temp.day_roles(pg_temp.today()-8)');
SELECT pg_temp.undone('named standalone_copy, family first earlier',
 pg_temp.unsent('29',pg_temp.today()-10,pg_temp.today()+5,false) || '; ' ||
 format('UPDATE public.invoices SET invoice_type=''credit_memo'' WHERE id=%L',pg_temp.u('29')) || '; ' ||
 pg_temp.send('29',now()-interval '10 days') || '; ' ||
 pg_temp.dup('2a','29',pg_temp.today()-9,pg_temp.today()+6,now()-interval '9 days') || '; ' ||
 pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7) || '; ' ||
 pg_temp.issued('2c',now()-interval '8 days') || '; ' ||
 pg_temp.req('QE','c5','d6','2a','this_and_later',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 pg_temp.rev('QE','proof_accepted',pg_temp.today()-6,now()-interval '6 days') || '; ' ||
 'SELECT pg_temp.day_roles(pg_temp.today()-8)');

-- Loaded invoice without a sending stamp cannot itself be named in a new request.
SELECT pg_temp.refuses_at('loaded named row requires recorded sending',
 pg_temp.newbill('29','c5','d6',pg_temp.today()-10,pg_temp.today()+5)||'; '||pg_temp.issued('29',NULL)||'; '
 ||pg_temp.req('QE','c5','d6','29','this_and_later',pg_temp.today()-6,now()-interval '6 days'),'23514','R2b');
-- Exact sending ties choose the family's first bill; documents should not imply strict-before only.
SELECT pg_temp.undone('equal sending: family wins the tie',
 pg_temp.newbill('29','c5','d6',pg_temp.today()-5,pg_temp.today()+10)||'; '||pg_temp.issued('29',now()-interval '10 days')||'; '
 ||pg_temp.memo('2a','29',pg_temp.today()-12,pg_temp.today()+3,now()-interval '10 days')||'; '
 ||pg_temp.newbill('2c','c5','d6',pg_temp.today()-11,pg_temp.today()+4)||'; '||pg_temp.issued('2c',now()-interval '11 days')||'; '
 ||pg_temp.req('QE','c5','d6','2a','this_and_later',pg_temp.today()-6,now()-interval '6 days')||'; '
 ||pg_temp.rev('QE','proof_accepted',pg_temp.today()-6,now()-interval '6 days')||'; SELECT pg_temp.day_roles(NULL)');
ROLLBACK;

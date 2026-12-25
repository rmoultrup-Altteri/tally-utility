-- SOURCE ONLY: Codex r2 has NOT executed this file.
-- Run as owner/superuser on a fresh clone of tally with frozen r2 applied.
-- First revoke TEMP on that clone from PUBLIC, tally_app and tally_core.
-- This file embeds frozen r2's battery, with LOCAL role switches and full caught-error notices.
\set ON_ERROR_STOP 1
-- ============================================================================
-- BATTERY v5.4.2-36 — cancelling a bill under any query plan; the delay of a
-- copy of a bill that never went out (2026-12-24)
-- Run: psql -U tally -d <db-with-36> -v ON_ERROR_STOP=1 -f battery-36.sql
-- One transaction, rolled back.
--
--   A  the dry-run guards still refuse, and only what they should
--   B  a void under a generic plan. PostgreSQL drops the read of billing_runs
--      from a custom plan (the label is a known constant there) and keeps it in
--      a generic one, which a session may choose after five uses; so a void
--      failed only sometimes. plan_cache_mode fixes the plan, and the check
--      does not depend on the table's statistics.
--   C  a copy (duplicate) of a bill cancelled before it went out (-35 r6, Fable
--      S1): the bill that never went out counts no later than the first bill
--      after it that did, for every bill of the chain and for the bill a
--      request names (r2).
--   H  the invariants
--
-- Written before the patch: on tu.sql with -35, B1, B2, C1, C2 and C3 fail.
-- C5 to C11 were written before r2: on r1, C5, C6, C8 and C9 fail.
-- From BEGIN to the end of the fixtures the text is battery-35's own.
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
    RAISE NOTICE 'caught SQLSTATE=% message=%', SQLSTATE, SQLERRM;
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

-- ============================================================== A the dry-run guards still refuse
CREATE FUNCTION pg_temp.led(p_type text, p_run text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id) VALUES (%L, %L, DATE ''2026-12-16'', ''adjustment'', ''B36'', 1.00, %L, %L)',
                pg_temp.u('a1'), pg_temp.u('c5'), p_type, pg_temp.id(p_run))
$$;
CREATE FUNCTION pg_temp.lock(p_run text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format('UPDATE public.meter_readings SET validation_status = ''locked'', billing_period_locked = true, locked_by_billing_run_id = %L WHERE id = %L', pg_temp.id(p_run), pg_temp.id('read/2'))
$$;
SELECT pg_temp.refuses_at('A1 a ledger row naming a dry run', pg_temp.led('billing_run', 'run/dry'), 'P0001', 'ledger entries may not reference it');
SELECT pg_temp.undone('A2 … one naming a real run is written', pg_temp.led('billing_run', 'run/real'));
SELECT pg_temp.undone('A3 … and one naming no run', pg_temp.led('billing_run', NULL));
SELECT pg_temp.refuses_at('A4 a dry run locks no reading', pg_temp.lock('run/dry'), 'P0001', 'it may not lock readings');
SELECT pg_temp.undone('A5 … a real run does', pg_temp.lock('run/real'));
SET LOCAL plan_cache_mode = force_generic_plan;
SELECT pg_temp.refuses_at('A6 the same under a generic plan: a ledger row naming a dry run', pg_temp.led('billing_run', 'run/dry'), 'P0001', 'ledger entries may not reference it');
SELECT pg_temp.refuses_at('A7 … and a dry run''s lock', pg_temp.lock('run/dry'), 'P0001', 'it may not lock readings');

-- ============================================================== B a void under a generic plan
GRANT EXECUTE ON FUNCTION pg_temp.led(text, text), pg_temp.lock(text) TO tally_app;
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('B1 a bill with no locked reading is cancelled (its ledger entry is reversed)', format('SELECT public.void_invoice(%L, %L, ''wrong_rate'', ''bat36'', true)', pg_temp.u('0c'), pg_temp.u('b1')));
SELECT pg_temp.admits('B2 a bill that locks a reading is cancelled', format('SELECT public.void_invoice(%L, %L, ''wrong_read'', ''bat36'', true)', pg_temp.u('26'), pg_temp.u('b1')));
RESET ROLE;
SELECT pg_temp.ok('B3 … both are void, the reading is released and still names its run, and each charge is reversed',
  (SELECT count(*) = 2 FROM public.invoices WHERE id IN (pg_temp.u('0c'), pg_temp.u('26')) AND status = 'void')
  AND (SELECT validation_status = 'void_released' AND locked_by_invoice_id IS NULL AND voided_from_invoice_id = pg_temp.u('26') AND locked_by_billing_run_id = pg_temp.id('run/real')
         FROM public.meter_readings WHERE id = pg_temp.id('read/1'))
  AND (SELECT count(*) = 2 AND count(DISTINCT reverses_ledger_entry_id) = 2 AND bool_and(amount = -100)
         FROM public.account_ledger WHERE reverses_ledger_entry_id IN (pg_temp.id('led/26'), pg_temp.id('led/0c'))));
SELECT pg_temp.ok('B4 the void''s role still may not read billing runs: the guards changed, not its grants',
  NOT has_any_column_privilege('tally_void', 'public.billing_runs', 'SELECT'));
SET LOCAL plan_cache_mode = auto;

-- ============================================================== C a copy of a bill that never went out
SELECT pg_temp.undone('C1 a copy sent before the delay ended keeps it, though the bill that never went out was dated after the end',
  pg_temp.standing() || '; ' || pg_temp.copyof('2a', '29', pg_temp.today() + 3, pg_temp.today() + 18, pg_temp.today() + 3, pg_temp.today() + 18, now() - interval '1 day') || '; '
  || pg_temp.rev('QE', 'ended', pg_temp.today(), now() - interval '1 hour') || '; ' || pg_temp.reads('2a', pg_temp.today() + 28));
SELECT pg_temp.undone('C2 … as does such a copy asked about by name',
  pg_temp.copyof('2a', '29', pg_temp.today() + 3, pg_temp.today() + 18, pg_temp.today() + 3, pg_temp.today() + 18, now() - interval '2 days') || '; '
  || pg_temp.req('QE', 'c5', 'd6', '2a', 'one_bill', pg_temp.today() - 1, now() - interval '1 day') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 1, now() - interval '1 day') || '; '
  || pg_temp.rev('QE', 'ended', pg_temp.today(), now() - interval '1 hour') || '; ' || pg_temp.reads('2a', pg_temp.today() + 28));
SELECT pg_temp.undone('C3 … and one dated and sent before the end, of a bill dated after it',
  pg_temp.standing() || '; ' || pg_temp.copyof('2a', '29', pg_temp.today() - 5, pg_temp.today() + 10, pg_temp.today() - 1, pg_temp.today() + 14, now() - interval '5 days') || '; '
  || pg_temp.rev('QE', 'ended', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.reads('2a', pg_temp.today() + 20));
SELECT pg_temp.undone('C4 a copy sent after the delay ended has none',
  pg_temp.standing() || '; ' || pg_temp.copyof('2a', '29', pg_temp.today() + 3, pg_temp.today() + 18, pg_temp.today() + 3, pg_temp.today() + 18, now() - interval '1 day') || '; '
  || pg_temp.rev('QE', 'ended', pg_temp.today() - 2, now() - interval '2 days') || '; ' || pg_temp.reads('2a', pg_temp.today() + 18));

-- Round 2: the first bill of a chain that went out stands for an original that never did, on both sides.
SELECT pg_temp.undone('C5 a second copy, sent after the delay ended, keeps the delay of the first, sent before',
  pg_temp.standing() || '; ' || pg_temp.copyof('2a', '29', pg_temp.today() + 3, pg_temp.today() + 18, pg_temp.today() + 3, pg_temp.today() + 18, now() - interval '3 days') || '; '
  || pg_temp.rev('QE', 'ended', pg_temp.today() - 2, now() - interval '2 days') || '; ' || pg_temp.newbill('2b', 'c5', 'd6', pg_temp.today() - 1, pg_temp.today() + 14, '2a') || '; ' || pg_temp.issued('2b', now() - interval '1 day') || '; '
  || pg_temp.reads('2a', pg_temp.today() + 28) || '; ' || pg_temp.reads('2b', pg_temp.today() + 24));
SELECT pg_temp.undone('C6 … also where the first copy is dated before the bill named and is later only by the day it went out',
  pg_temp.standing() || '; ' || pg_temp.copyof('2a', '29', pg_temp.today() - 12, pg_temp.today() + 3, pg_temp.today() - 12, pg_temp.today() + 3, now() - interval '5 days') || '; '
  || pg_temp.rev('QE', 'ended', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.newbill('2b', 'c5', 'd6', pg_temp.today() - 1, pg_temp.today() + 14, '2a') || '; ' || pg_temp.issued('2b', now() - interval '1 day') || '; '
  || pg_temp.reads('2b', pg_temp.today() + 24));
SELECT pg_temp.undone('C7 a second copy sent while the delay stands has it, though the first came before the bill named',
  pg_temp.standing() || '; ' || pg_temp.copyof('2a', '29', pg_temp.today() - 12, pg_temp.today() + 3, pg_temp.today() - 12, pg_temp.today() + 3, now() - interval '12 days') || '; '
  || pg_temp.newbill('2b', 'c5', 'd6', pg_temp.today() - 1, pg_temp.today() + 14, '2a') || '; ' || pg_temp.issued('2b', now() - interval '1 day') || '; '
  || pg_temp.reads('2a', pg_temp.today() + 3) || '; ' || pg_temp.reads('2b', pg_temp.today() + 24));
SELECT pg_temp.undone('C8 a standing delay asked for on a copy reaches a bill sent after that copy, though the bill that never went out was dated later',
  pg_temp.copyof('2a', '29', pg_temp.today() - 10, pg_temp.today() + 5, pg_temp.today() - 2, pg_temp.today() + 13, now() - interval '10 days') || '; '
  || pg_temp.newbill('2c', 'c5', 'd6', pg_temp.today() - 6, pg_temp.today() + 9) || '; ' || pg_temp.issued('2c', now() - interval '6 days') || '; '
  || pg_temp.req('QE', 'c5', 'd6', '2a', 'this_and_later', pg_temp.today() - 4, now() - interval '4 days') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 4, now() - interval '4 days') || '; '
  || pg_temp.reads('2c', pg_temp.today() + 19));
SELECT pg_temp.undone('C9 … and asked for on a second copy, a bill sent since the first',
  pg_temp.copyof('2a', '29', pg_temp.today() - 10, pg_temp.today() + 5, pg_temp.today() - 2, pg_temp.today() + 13, now() - interval '10 days') || '; '
  || pg_temp.newbill('2c', 'c5', 'd6', pg_temp.today() - 6, pg_temp.today() + 9) || '; ' || pg_temp.issued('2c', now() - interval '6 days') || '; '
  || pg_temp.newbill('2b', 'c5', 'd6', pg_temp.today() - 5, pg_temp.today() + 10, '2a') || '; ' || pg_temp.issued('2b', now() - interval '5 days') || '; '
  || pg_temp.req('QE', 'c5', 'd6', '2b', 'this_and_later', pg_temp.today() - 4, now() - interval '4 days') || '; ' || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 4, now() - interval '4 days') || '; '
  || pg_temp.reads('2c', pg_temp.today() + 19));
-- Ryan 2026-12-24: such a copy is treated like any other bill sent that day (battery-35 S4n, S4p).
SELECT pg_temp.undone('C10 a copy the customer had before the bill named went out has no delay, though the bill that never went out was dated after it',
  pg_temp.standing() || '; ' || pg_temp.copyof('2a', '29', pg_temp.today() - 14, pg_temp.today() + 1, pg_temp.today() - 5, pg_temp.today() + 10, now() - interval '14 days') || '; '
  || pg_temp.reads('2a', pg_temp.today() + 1));

SELECT pg_temp.undone('C11 a copy sent after the delay ended, of a bill never sent and dated before the end, still has it (as in -35)',
  pg_temp.standing() || '; ' || pg_temp.copyof('2a', '29', pg_temp.today() - 1, pg_temp.today() + 14, pg_temp.today() - 6, pg_temp.today() + 9, now() - interval '1 day') || '; '
  || pg_temp.rev('QE', 'ended', pg_temp.today() - 3, now() - interval '3 days') || '; ' || pg_temp.reads('2a', pg_temp.today() + 24));

-- ============================================================== H the invariants
SELECT pg_temp.admits('H1 the lateness, seal, core, tenant and rule-table invariants hold',
  'SELECT public.assert_lateness_guard_invariants(), public.assert_seal_role_invariants(), public.assert_core_role_invariants(), public.assert_tenant_isolation_invariants(), public.assert_rule_table_invariants()');

-- D: real helper-created five-link chain, plus a draft sixth link.
-- The -35 functions below are copied from the last definitions in tu.sql.
CREATE OR REPLACE FUNCTION pg_temp.old_day(p_request_id uuid, p_invoice_id uuid) RETURNS date
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT CASE
               WHEN ir.id = qr.id THEN d.root
               WHEN q.scope = 'this_and_later' AND i.location_id = q.location_id
                    AND EXISTS (SELECT 1 FROM public.invoice_line_items l WHERE l.invoice_id = i.id AND l.service_type = q.service_type)
               THEN CASE WHEN d.root >= d.named THEN d.root
                         WHEN s.root_at > q.created_at OR d.root_sent > q.requested_on THEN d.root_sent
                         WHEN d.own >= d.named THEN d.own
                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END
           END
      FROM public.due_date_delay_requests q
      JOIN public.invoices i ON i.id = p_invoice_id AND i.tenant_id = q.tenant_id AND i.customer_id = q.customer_id
      JOIN public.invoices ir ON ir.id = public.invoice_lineage_root(i.id)
      JOIN public.invoices qr ON qr.id = public.invoice_lineage_root(q.invoice_id)
     -- One meaning of issued on both sides (r4); and a bill first sent after the
     -- customer asked is a later bill whatever date it bears, from the day it
     -- went out (r5). The original's days come before the correction's own.
     -- A bill not yet sent is read as if sent now, in every comparison (r6); an
     -- original behind a later bill that never went out never will, and has no such day.
     CROSS JOIN LATERAL (SELECT CASE WHEN ir.id = i.id THEN coalesce(ir.first_issued_at, now()) ELSE ir.first_issued_at END AS root_at,
                                coalesce(i.first_issued_at, now()) AS own_at) s
     CROSS JOIN LATERAL (SELECT least(ir.invoice_date, (s.root_at AT TIME ZONE 'UTC')::date) AS root,
                                least(i.invoice_date, (s.own_at AT TIME ZONE 'UTC')::date) AS own,
                                least(qr.invoice_date, (qr.first_issued_at AT TIME ZONE 'UTC')::date) AS named,
                                (s.root_at AT TIME ZONE 'UTC')::date AS root_sent,
                                (s.own_at AT TIME ZONE 'UTC')::date AS own_sent) d
     WHERE q.id = p_request_id
$fn$;
CREATE OR REPLACE FUNCTION pg_temp.old_due(p_invoice_id uuid, p_recorded_at timestamp with time zone) RETURNS date
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    i           public.invoices%ROWTYPE;
    q           public.due_date_delay_requests%ROWTYPE;
    v_day       date;
    v_due       date;
    v_delay     jsonb;
    v_last      date;
BEGIN
    IF p_invoice_id IS NULL OR p_recorded_at IS NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = 'invoice_due_date_as_of: a bill and the instant it is read as known at are both required (v5.4.2-35)',
            ERRCODE = 'null_value_not_allowed';
    END IF;
    SELECT * INTO i FROM public.invoices x WHERE x.id = p_invoice_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION USING
            MESSAGE = format('invoice_due_date_as_of: no bill %s (or it is not visible) [R3a] (v5.4.2-35)', p_invoice_id),
            ERRCODE = 'no_data_found';
    END IF;
    v_due := i.due_date;
    IF v_due IS NULL OR i.invoice_date IS NULL THEN
        RETURN v_due;    -- a draft not yet dated
    END IF;
    FOR q IN
        SELECT r.* FROM public.due_date_delay_requests r
         WHERE r.tenant_id = i.tenant_id AND r.customer_id = i.customer_id AND r.created_at <= p_recorded_at
           AND EXISTS (SELECT 1 FROM public.due_date_delay_events e WHERE e.request_id = r.id AND e.event_type = 'proof_accepted' AND e.created_at <= p_recorded_at)
         ORDER BY r.created_at, r.id
    LOOP
        -- The bills the request reaches, less those issued after the day its
        -- end was recorded. A correction is delayed from its own issue day.
        v_day := pg_temp.old_day(q.id, i.id);
        CONTINUE WHEN v_day IS NULL
                  OR EXISTS (SELECT 1 FROM public.due_date_delay_events e WHERE e.request_id = q.id AND e.event_type = 'ended'
                                AND e.created_at <= p_recorded_at AND (e.created_at AT TIME ZONE 'UTC')::date < v_day);
        SELECT r.terms -> 'delay_on_request' INTO v_delay FROM public.payment_due_rules r
         WHERE r.id = public.rule_law_row_as_of('public.payment_due_rules', q.tenant_id, q.service_type, q.system_kind, q.state_code,
                                                '{"customer_class": "residential"}'::jsonb, i.invoice_date);
        CONTINUE WHEN v_delay ->> 'kind' IS DISTINCT FROM 'until_day';
        v_last := i.invoice_date + (v_delay ->> 'until_day')::integer;
        IF q.requested_on <= v_last THEN
            v_due := greatest(v_due, v_last);
        END IF;
    END LOOP;
    RETURN v_due;
END;
$fn$;
SAVEPOINT long_chain;
DO $$ BEGIN
  EXECUTE pg_temp.standing() || '; ' ||
    pg_temp.copyof('2a','29',pg_temp.today()+3,pg_temp.today()+18,
                  pg_temp.today()+3,pg_temp.today()+18,now()-interval '6 days') || '; ' ||
    pg_temp.rev('QE','ended',pg_temp.today()-3,now()-interval '3 days');
  EXECUTE pg_temp.newbill('2b','c5','d6',pg_temp.today()-5,pg_temp.today()+10,'2a') || '; ' || pg_temp.issued('2b',now()-interval '5 days');
  EXECUTE pg_temp.newbill('2c','c5','d6',pg_temp.today()-4,pg_temp.today()+11,'2b') || '; ' || pg_temp.issued('2c',now()-interval '4 days');
  EXECUTE pg_temp.newbill('2d','c5','d6',pg_temp.today()-1,pg_temp.today()+14,'2c') || '; ' || pg_temp.issued('2d',now()-interval '1 day');
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'D fixture SQLSTATE=% message=%',SQLSTATE,SQLERRM; RAISE;
END $$;
SELECT pg_temp.ok('D1 fifth link retains first sending day', public.due_date_delay_bill_day(pg_temp.id('QE'),pg_temp.u('2d'))=pg_temp.today()-6);
SELECT pg_temp.must_read('2d',pg_temp.today()+24);
-- Build a genuine draft correction (no first_issued_at, no snapshot yet).
SET CONSTRAINTS ALL DEFERRED;
SELECT pg_temp.bill('2e','c5','d6',pg_temp.today(),pg_temp.today()+15,'2d','a1','{gas}',false);
SET CONSTRAINTS ALL IMMEDIATE;
SELECT pg_temp.ok('D2 draft sixth link retains first sending day', public.due_date_delay_bill_day(pg_temp.id('QE'),pg_temp.u('2e'))=pg_temp.today()-6);
SELECT pg_temp.must_read('2e',pg_temp.today()+25);
-- Named-side recursion now traverses five links as well.
DO $$ BEGIN
  EXECUTE pg_temp.req('QLONG','c5','d6','2d','this_and_later',pg_temp.today(),now()) || '; ' ||
    pg_temp.rev('QLONG','proof_accepted',pg_temp.today(),now());
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'D named request SQLSTATE=% message=%',SQLSTATE,SQLERRM; RAISE;
END $$;
CREATE TEMP TABLE role_expected AS
SELECT q.id AS request_id, i.id AS invoice_id,
       public.due_date_delay_bill_day(q.id,i.id) AS day,
       public.invoice_due_date_as_of(i.id,now()) AS due
FROM public.due_date_delay_requests q CROSS JOIN public.invoices i
WHERE q.id IN (pg_temp.id('QE'),pg_temp.id('QLONG'))
  AND i.id IN (pg_temp.u('2d'),pg_temp.u('2e'));
GRANT SELECT ON role_expected TO tally_app,tally_core;
CREATE FUNCTION pg_temp.compare_role(hidden boolean) RETURNS void LANGUAGE plpgsql AS $$
DECLARE r record; actual_day date; actual_due date;
BEGIN
  FOR r IN SELECT * FROM pg_temp.role_expected LOOP
    actual_day := public.due_date_delay_bill_day(r.request_id,r.invoice_id);
    IF hidden THEN
      IF actual_day IS NOT NULL THEN RAISE EXCEPTION 'foreign tenant day leaked'; END IF;
      BEGIN
        actual_due := public.invoice_due_date_as_of(r.invoice_id,now());
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'foreign tenant role=% SQLSTATE=% message=%',current_user,SQLSTATE,SQLERRM;
        IF SQLSTATE <> 'P0002' THEN RAISE; END IF;
        CONTINUE;
      END;
      RAISE EXCEPTION 'foreign tenant due reader did not refuse';
    END IF;
    actual_due := public.invoice_due_date_as_of(r.invoice_id,now());
    IF actual_day IS DISTINCT FROM r.day OR actual_due IS DISTINCT FROM r.due THEN
      RAISE EXCEPTION 'role % differs: day %, expected %; due %, expected %',current_user,actual_day,r.day,actual_due,r.due;
    END IF;
  END LOOP;
  RAISE NOTICE 'PASS role=% hidden=%',current_user,hidden;
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'role check SQLSTATE=% message=%',SQLSTATE,SQLERRM; RAISE;
END $$;
-- Explicit grants precede every role switch; defaults do not grant EXECUTE here.
DO $$ DECLARE f regprocedure; BEGIN
  FOR f IN SELECT oid::regprocedure FROM pg_proc WHERE pronamespace=pg_my_temp_schema() LOOP
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app,tally_core',f);
  END LOOP;
END $$;
SET LOCAL ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.compare_role(false);
SELECT pg_temp.as_user('b2');
SELECT pg_temp.compare_role(true);
RESET ROLE;
SET LOCAL ROLE tally_core;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.compare_role(false);
SELECT pg_temp.as_user('b2');
SELECT pg_temp.compare_role(true);
RESET ROLE;
ROLLBACK TO SAVEPOINT long_chain;
RELEASE SAVEPOINT long_chain;

-- E: precise exception to an unqualified "ordinary target bills are unchanged".
SAVEPOINT named_chain;
DO $$ BEGIN
  EXECUTE pg_temp.copyof('2a','29',pg_temp.today()-10,pg_temp.today()+5,
                        pg_temp.today()-2,pg_temp.today()+13,now()-interval '10 days') || '; ' ||
    pg_temp.newbill('2c','c5','d6',pg_temp.today()-6,pg_temp.today()+9) || '; ' || pg_temp.issued('2c',now()-interval '6 days') || '; ' ||
    pg_temp.req('QE','c5','d6','2a','this_and_later',pg_temp.today()-4,now()-interval '4 days') || '; ' ||
    pg_temp.rev('QE','proof_accepted',pg_temp.today()-4,now()-interval '4 days');
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'E fixture SQLSTATE=% message=%',SQLSTATE,SQLERRM; RAISE;
END $$;
SELECT pg_temp.ok('E1 old ordinary target was not reached',pg_temp.old_day(pg_temp.id('QE'),pg_temp.u('2c')) IS NULL);
SELECT pg_temp.ok('E2 new ordinary target reached by named-side fix',public.due_date_delay_bill_day(pg_temp.id('QE'),pg_temp.u('2c'))=pg_temp.today()-6);
SELECT pg_temp.ok('E3 old due = T+9',pg_temp.old_due(pg_temp.u('2c'),now())=pg_temp.today()+9);
SELECT pg_temp.must_read('2c',pg_temp.today()+19);
ROLLBACK TO SAVEPOINT named_chain;
RELEASE SAVEPOINT named_chain;
ROLLBACK;

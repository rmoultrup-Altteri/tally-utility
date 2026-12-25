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
-- Synthetic reader fixtures, like chains-36.sql: deliberately bypass workflow
-- triggers for bulk histories. These are NOT claims that every generated history
-- can be produced through application writes. Probe 01 covers real workflows.
-- Two independent chains; lengths include the 64-hop limit. Every request names
-- a sent leaf. Targets include sent leaves, draft leaves and wholly unsent chains.
SELECT setseed(0.362);
CREATE TEMP TABLE scenarios AS
SELECT n, (ARRAY[1,2,4,8,16,32,65])[1+(n%7)] AS len,
       CASE WHEN n%3=0 THEN 'one_bill' ELSE 'this_and_later' END AS scope
FROM generate_series(1,140) n;
CREATE TEMP TABLE nodes AS
SELECT s.n, side, pos, s.len,
       md5('codex-r2/'||s.n||'/'||side||'/'||pos)::uuid AS id,
       CASE WHEN pos>1 THEN md5('codex-r2/'||s.n||'/'||side||'/'||(pos-1))::uuid END AS parent,
       pg_temp.today() + floor(random()*18)::integer - 13 AS day,
       CASE
         WHEN side='named' AND pos=s.len THEN now()-interval '3 days'
         WHEN side='target' AND s.n%4=3 THEN NULL
         WHEN pos < CASE WHEN s.n%4=0 THEN 1 WHEN s.n%4=1 THEN greatest(1,s.len/2) ELSE s.len END THEN NULL
         WHEN side='target' AND s.n%3=0 THEN NULL
         ELSE now()-interval '10 days' + interval '6 days'*(pos::numeric/s.len)
       END AS sent
FROM scenarios s CROSS JOIN (VALUES ('target'),('named')) sides(side)
CROSS JOIN LATERAL generate_series(1,s.len) pos;
SET LOCAL session_replication_role=replica;
INSERT INTO public.invoices(id,tenant_id,customer_id,location_id,invoice_number,invoice_type,replaces_invoice_id,
                            invoice_date,billing_period,period_start,period_end,due_date,first_issued_at)
SELECT id,pg_temp.u('a1'),pg_temp.u('c5'),pg_temp.u('d6'),'CR2-'||n||'-'||side||'-'||pos,
       CASE WHEN parent IS NULL THEN 'regular' ELSE 'duplicate' END,parent,
       day,'2026-11',DATE '2026-11-01',DATE '2026-11-30',day+15,sent FROM nodes;
INSERT INTO public.invoice_line_items(tenant_id,invoice_id,line_order,service_type,charge_type,description,amount,rate,regulatory_class)
SELECT pg_temp.u('a1'),id,0,'gas','base_charge','Codex reader grid',100,100,'regulated' FROM nodes;
ALTER TABLE public.due_date_delay_requests DISABLE TRIGGER USER;
INSERT INTO public.due_date_delay_requests(id,tenant_id,customer_id,location_id,invoice_id,scope,requested_on,
                                         state_code,service_type,system_kind,attests_residential,attests_entire_premises,created_at)
SELECT md5('codex-r2/request/'||s.n)::uuid,pg_temp.u('a1'),pg_temp.u('c5'),pg_temp.u('d6'),
       b.id,s.scope,pg_temp.today()-2,'TX','gas','distribution',true,true,now()-interval '2 days'
FROM scenarios s JOIN nodes b ON b.n=s.n AND b.side='named' AND b.pos=b.len;
ALTER TABLE public.due_date_delay_requests ENABLE TRIGGER USER;
ALTER TABLE public.due_date_delay_events DISABLE TRIGGER USER;
INSERT INTO public.due_date_delay_events(tenant_id,request_id,event_type,occurred_on,evidence_ref,reason,created_at)
SELECT pg_temp.u('a1'),md5('codex-r2/request/'||n)::uuid,'proof_accepted',pg_temp.today()-2,'reader probe proof','reader probe',now()-interval '2 days' FROM scenarios;
INSERT INTO public.due_date_delay_events(tenant_id,request_id,event_type,occurred_on,reason,created_at)
SELECT pg_temp.u('a1'),md5('codex-r2/request/'||n)::uuid,'ended',pg_temp.today()-1,'reader probe end',now()-interval '1 day' FROM scenarios WHERE n%2=0;
ALTER TABLE public.due_date_delay_events ENABLE TRIGGER USER;
SET LOCAL session_replication_role=origin;
CREATE FUNCTION pg_temp.probe_due(p_id uuid,p_old boolean) RETURNS date LANGUAGE plpgsql AS $$
BEGIN
  IF p_old THEN RETURN pg_temp.old_due(p_id,now()); END IF;
  RETURN public.invoice_due_date_as_of(p_id,now());
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'due id=% old=% SQLSTATE=% message=%',p_id,p_old,SQLSTATE,SQLERRM;
  RAISE;
END $$;
CREATE TEMP TABLE actual AS
SELECT s.n,b.id,b.sent,
       public.due_date_delay_bill_day(md5('codex-r2/request/'||s.n)::uuid,b.id) AS day,
       pg_temp.old_day(md5('codex-r2/request/'||s.n)::uuid,b.id) AS old_day,
       pg_temp.probe_due(b.id,false) AS due,
       pg_temp.probe_due(b.id,true) AS old_due
FROM scenarios s JOIN nodes b ON b.n=s.n AND b.side='target' AND b.pos=b.len;
CREATE TEMP TABLE cuts AS
SELECT n,side,coalesce(min(pos) FILTER(WHERE sent IS NOT NULL),max(pos)) AS pos
FROM nodes GROUP BY n,side;
-- Detach BOTH chains at their first sent bill. With no sent bill, detach the
-- previewed leaf: it is the hypothetical first issuance at now(). Descendants'
-- dates, printed due dates, service, customer, request and event times stay fixed.
SET LOCAL session_replication_role=replica;
UPDATE public.invoices i SET replaces_invoice_id=NULL,invoice_type='regular'
FROM cuts c JOIN nodes b USING(n,side,pos) WHERE i.id=b.id;
SET LOCAL session_replication_role=origin;
CREATE TEMP TABLE comparison AS
SELECT a.*,pg_temp.old_day(md5('codex-r2/request/'||a.n)::uuid,a.id) AS twin_day,
       pg_temp.probe_due(a.id,true) AS twin_due
FROM actual a;
SELECT pg_temp.ok('T1 no later day than ordinary twin',NOT EXISTS(
 SELECT 1 FROM comparison WHERE twin_day IS NOT NULL AND (day IS NULL OR day>twin_day)));
SELECT pg_temp.ok('T2 no earlier effective due date than ordinary twin',NOT EXISTS(
 SELECT 1 FROM comparison WHERE due<twin_due));
-- Equality to -35 is asserted only when BOTH chains have their original sent.
SELECT pg_temp.ok('T3 unchanged named side and sent original/no ancestor: old/new equal',NOT EXISTS(
 SELECT 1 FROM comparison c JOIN nodes t ON t.n=c.n AND t.side='target' AND t.pos=1
 JOIN nodes q ON q.n=c.n AND q.side='named' AND q.pos=1
 WHERE (t.sent IS NOT NULL OR t.len=1) AND q.sent IS NOT NULL
   AND (c.day IS DISTINCT FROM c.old_day OR c.due IS DISTINCT FROM c.old_due)));
SELECT count(*) AS pairs,count(*) FILTER(WHERE sent IS NULL) AS previews,
       count(*) FILTER(WHERE day<twin_day OR (day IS NOT NULL AND twin_day IS NULL)) AS better_days,
       count(*) FILTER(WHERE due>twin_due) AS better_dues FROM comparison;
-- Necessary condition for a strict benefit over the twin: an omitted original
-- date on at least one side lowers that side's effective issue day. This includes
-- named-side threshold reductions; C11 is not the only observable benefit shape.
SELECT pg_temp.ok('T4 every strict benefit has an earlier omitted original date',NOT EXISTS(
 SELECT 1 FROM comparison x
 JOIN cuts ct ON ct.n=x.n AND ct.side='target'
 JOIN cuts cq ON cq.n=x.n AND cq.side='named'
 JOIN nodes rt ON rt.n=x.n AND rt.side='target' AND rt.pos=1
 JOIN nodes rq ON rq.n=x.n AND rq.side='named' AND rq.pos=1
 JOIN nodes ft ON ft.n=x.n AND ft.side='target' AND ft.pos=ct.pos
 JOIN nodes fq ON fq.n=x.n AND fq.side='named' AND fq.pos=cq.pos
 WHERE (x.day<x.twin_day OR (x.day IS NOT NULL AND x.twin_day IS NULL) OR x.due>x.twin_due)
 AND NOT (
   (ct.pos>1 AND rt.day<least(ft.day,(coalesce(ft.sent,now()) AT TIME ZONE 'UTC')::date))
   OR (cq.pos>1 AND rq.day<least(fq.day,(fq.sent AT TIME ZONE 'UTC')::date))
 )));
-- Print source contracts for the role result in probe 01 (do not infer behavior
-- solely from this inventory). The owner sees the complete catalog.
SELECT conname,convalidated,pg_get_constraintdef(oid) FROM pg_constraint
 WHERE conrelid='public.invoices'::regclass AND conname='invoices_replaces_invoice_fkey';
SELECT tablename,policyname,roles,qual FROM pg_policies
 WHERE schemaname='public' AND tablename IN ('invoices','invoice_line_items','due_date_delay_requests','due_date_delay_events');
-- Exactly 65 bills (64 edges) were included above. A cycle must be refused.
DO $$ DECLARE leaf uuid; BEGIN
  SELECT id INTO leaf FROM nodes WHERE len=65 AND side='target' ORDER BY n,pos DESC LIMIT 1;
  -- Directly call the root traversal on a synthetic cycle: isolated subtransaction.
  BEGIN
    PERFORM set_config('session_replication_role','replica',true);
    UPDATE public.invoices SET replaces_invoice_id=id WHERE id=leaf;
    PERFORM set_config('session_replication_role','origin',true);
    PERFORM public.invoice_lineage_root(leaf);
    RAISE EXCEPTION 'cycle unexpectedly admitted';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'cycle guard SQLSTATE=% message=%',SQLSTATE,SQLERRM;
    IF strpos(SQLERRM,'exceeds 64 hops or cycles')=0 THEN RAISE; END IF;
  WHEN OTHERS THEN
    RAISE NOTICE 'cycle unexpected SQLSTATE=% message=%',SQLSTATE,SQLERRM; RAISE;
  END;
END $$;
ROLLBACK;

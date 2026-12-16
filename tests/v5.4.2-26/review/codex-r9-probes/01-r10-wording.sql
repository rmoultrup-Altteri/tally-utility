-- Codex r9 SOURCE ONLY: predicted; not executed by Codex.
-- AUTHOR: run as owner on a separate fresh disposable clone with frozen r9
-- strictly applied (search_path='', check_function_bodies=on). Revoke TEMP
-- from PUBLIC, tally_app and tally_core immediately after cloning.
-- No role creation/alteration. Setup errors invalidate the result.
-- No COPY or two-session work. Drop the clone afterward.
\set ON_ERROR_STOP on
\set VERBOSITY verbose
-- ============================================================================
-- BATTERY v5.4.2-26 — collections decisions and field verification (2026-10-19)
-- Run: psql -U tally -d <db-with-23-25-26> -v ON_ERROR_STOP=1 -f battery-26.sql
-- One transaction, rolled back. Fixtures as the owner; every guard the
-- application meets is exercised as tally_app under app.user_id.
-- Each check names its requirement in
-- application/wave3-build-2026-10-18/v5.4.2-26-design.md.
--
--   V  vocabulary, grants, columns           C  the decision record (C2-C5)
--   A  acts cite their decision (C7)         E  dunning keys, stage, projections (E1-E4)
--   F  field visits, approvals, orders (F1-F4)
--   H  history, grants, tenancy, invariants
--
-- Written before the patch: it fails first, at the first object -26 creates.
--
-- Contract the patch must meet (names fixed here):
--   tables  collections_conditions (condition_code, kind, description)
--           collections_decisions (tenant_id, customer_id, act, invoice_id, location_id, meter_id,
--             evaluation_date, outcome, active_conditions, unevaluable_conditions, governing_condition,
--             valid_until, supersedes_id, inputs, inputs_fingerprint, calculated_by, record_seq,
--             recorded_txid, created_at, created_by)
--           service_order_field_visits (tenant_id, service_order_id, arrived_at, captured_meter_serial,
--             captured_location_number, expected_location_id, expected_location_number, expected_meter_id,
--             expected_meter_serial, matched, outcome, abort_reason, collections_decision_id,
--             mismatch_approval_id, no_evidence_approval_id, evidence_refs, record_seq, created_at, created_by)
--           service_order_field_approvals (tenant_id, service_order_id, kind, visit_id, reason_code,
--             evidence_ref, approved_by, created_at)
--   columns dunning_events.collections_decision_id, adhoc_charges.collections_decision_id,
--           service_orders.collections_decision_id
--   Every refusal the patch raises itself names its requirement in brackets,
--   e.g. "[C3f]"; the checks below match on that tag. Constraint refusals
--   match on the constraint's name.
-- What one transaction cannot show (one live decision under two writers, an
-- act against a concurrent supersession, two acts on one decision, two
-- executed visits) is in races/collections-26.sh.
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
CREATE FUNCTION pg_temp.admits_undone(p_label text, p_sql text) RETURNS void
LANGUAGE plpgsql AS $$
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
-- u('c1') is the fixture uuid ending 26c1; id('name') a named record's uuid.
CREATE FUNCTION pg_temp.u(p_code text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('00000000-0000-4000-8000-00000000' || '26' || p_code)::uuid $$;
CREATE FUNCTION pg_temp.id(p_name text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT CASE WHEN p_name IS NULL THEN NULL ELSE md5('b26/' || p_name)::uuid END $$;
-- The database's current date, as -26 reads it (UTC).
CREATE FUNCTION pg_temp.today() RETURNS date LANGUAGE sql STABLE AS $$ SELECT (now() AT TIME ZONE 'UTC')::date $$;
CREATE FUNCTION pg_temp.as_user(p_code text) RETURNS void LANGUAGE sql AS $$ SELECT set_config('app.user_id', pg_temp.u(p_code)::text, true) $$;

-- dec(): a decision, as SQL. p_sup names the decision it supersedes.
CREATE FUNCTION pg_temp.dec(p_name text, p_act text, p_customer text, p_invoice text, p_loc text, p_meter text,
                            p_eval date, p_outcome text, p_active text[], p_uneval text[], p_gov text, p_until date,
                            p_sup text, p_fp text, p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, location_id, meter_id,
                     evaluation_date, outcome, active_conditions, unevaluable_conditions, governing_condition, valid_until,
                     supersedes_id, inputs, inputs_fingerprint, calculated_by)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L, %L, %L::text[], %L::text[], %L, %L, %L, '{"bat26": true}', %L, 'core bat26')$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.u(p_customer), p_act,
                CASE WHEN p_invoice IS NULL THEN NULL ELSE pg_temp.u(p_invoice) END,
                CASE WHEN p_loc IS NULL THEN NULL ELSE pg_temp.u(p_loc) END,
                CASE WHEN p_meter IS NULL THEN NULL ELSE pg_temp.u(p_meter) END,
                p_eval, p_outcome, coalesce(p_active, '{}'), coalesce(p_uneval, '{}'), p_gov, p_until, pg_temp.id(p_sup), p_fp)
$$;
-- ev(): a dunning event, as SQL.
CREATE FUNCTION pg_temp.ev(p_name text, p_invoice text, p_customer text, p_type text, p_at timestamptz, p_dec text,
                           p_new text DEFAULT NULL, p_prev text DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.dunning_events (id, tenant_id, invoice_id, customer_id, event_type, event_date, collections_decision_id, new_stage, previous_stage)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.u(p_invoice), pg_temp.u(p_customer), p_type, p_at, pg_temp.id(p_dec), p_new, p_prev)
$$;
-- chg(): an adhoc charge, as SQL.
CREATE FUNCTION pg_temp.chg(p_name text, p_customer text, p_invoice text, p_eff date, p_dec text, p_type text DEFAULT 'late_fee') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.adhoc_charges (id, tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class,
                     effective_date, triggered_by_invoice_id, collections_decision_id)
                   VALUES (%L, %L, %L, %L, %L, 'bat26 charge', 5.00, 'regulated', %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), 'B26-' || p_name, pg_temp.u(p_customer), p_type, p_eff,
                CASE WHEN p_invoice IS NULL THEN NULL ELSE pg_temp.u(p_invoice) END, pg_temp.id(p_dec))
$$;
-- so(): a service order, as SQL.
CREATE FUNCTION pg_temp.so(p_name text, p_customer text, p_loc text, p_meter text, p_dec text,
                           p_type text DEFAULT 'disconnect', p_status text DEFAULT 'open') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, status, description, customer_id, location_id, meter_id, collections_decision_id)
                   VALUES (%L, %L, %L, %L, %L, 'bat26 order', %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), 'B26-' || p_name, p_type, p_status, pg_temp.u(p_customer), pg_temp.u(p_loc),
                CASE WHEN p_meter IS NULL THEN NULL ELSE pg_temp.u(p_meter) END, pg_temp.id(p_dec))
$$;
-- visit(): a field visit, as SQL.
CREATE FUNCTION pg_temp.visit(p_name text, p_order text, p_at timestamptz, p_serial text, p_locnum text, p_outcome text,
                              p_reason text, p_dec text, p_mm text, p_ne text, p_evidence text[], p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.service_order_field_visits (id, tenant_id, service_order_id, arrived_at, captured_meter_serial, captured_location_number,
                     outcome, abort_reason, collections_decision_id, mismatch_approval_id, no_evidence_approval_id, evidence_refs)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L, %L, %L, %L, %L::text[])$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.id(p_order), p_at, p_serial, p_locnum, p_outcome, p_reason,
                pg_temp.id(p_dec), pg_temp.id(p_mm), pg_temp.id(p_ne), coalesce(p_evidence, '{}'))
$$;
-- appr(): a supervisor's approval, as SQL.
CREATE FUNCTION pg_temp.appr(p_name text, p_order text, p_kind text, p_visit text, p_reason text, p_evidence text,
                             p_approved_by text DEFAULT NULL, p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.service_order_field_approvals (id, tenant_id, service_order_id, kind, visit_id, reason_code, evidence_ref, approved_by)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.id(p_order), p_kind, pg_temp.id(p_visit), p_reason, p_evidence,
                CASE WHEN p_approved_by IS NULL THEN NULL ELSE pg_temp.u(p_approved_by) END)
$$;
-- snap(), bill(): an issued bill (as battery-25).
CREATE FUNCTION pg_temp.snap(p_inv uuid, p_valid date, p_rec timestamptz) RETURNS void LANGUAGE plpgsql AS $$
DECLARE i public.invoices%ROWTYPE;
BEGIN
  SELECT * INTO i FROM public.invoices WHERE id = p_inv;
  INSERT INTO public.invoice_calculation_snapshots
    (tenant_id, invoice_id, billing_run_id, valid_at, recorded_at, snapshot_schema_version, formula_version,
     rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items)
  VALUES (i.tenant_id, i.id, i.billing_run_id, p_valid, p_rec, 'v1', 'bat26',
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
  INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, is_consolidated, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
  VALUES (p_id, p_tenant, p_num, p_customer, p_loc, p_loc IS NULL, DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00);
  INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class)
  VALUES (p_tenant, p_id, 0, 'gas', 'base_charge', 'Gas service', 60.00, 60.00, 'regulated');
  IF p_issue THEN
    PERFORM pg_temp.snap(p_id, DATE '2026-02-28', now());
    UPDATE public.invoices SET status = 'pending' WHERE id = p_id;
  END IF;
END $$;
DO $$
DECLARE f regprocedure;
BEGIN
  FOR f IN SELECT p.oid::regprocedure FROM pg_proc p WHERE p.pronamespace = pg_my_temp_schema() LOOP
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app', f);
  END LOOP;
END $$;

-- ------------------------------------------------------------------ fixtures
-- T1 (a1) a Texas city gas system; T2 (a2) another utility.
-- b1 an operator (the field tech's and the core's session), b2 a tenant_admin
-- (a supervisor), b3 T2's operator. c1, c2 T1's customers; c3 T2's.
-- Locations: d1 L1 (c1, meter e1), d2 L2 (c2, meter e2), d4 L4 (c1, no meter),
-- d5 L5 (c1: e5 until April 1, e7 from April 1), d6 L6 (c1: two meters, e8
-- and e9), d3 L3 (T2's). Bills 01 (c1 at d1), 02 (c1, no location), 03 (c2
-- at d2), 04 (c1, a draft), 05 (T2's). A bill with no location is a
-- consolidated one (invoices_check).
INSERT INTO public.tenants (id, name, slug) VALUES
  (pg_temp.u('a1'), 'T1 City Gas 26', 'bat26-t1'),
  (pg_temp.u('a2'), 'T2 Gas 26', 'bat26-t2');
INSERT INTO public.users (id, tenant_id, display_name, email, role, is_active) VALUES
  (pg_temp.u('b1'), pg_temp.u('a1'), 'Op1', 'op1@bat26.test', 'operator', true),
  (pg_temp.u('b2'), pg_temp.u('a1'), 'Sup1', 'sup1@bat26.test', 'tenant_admin', true),
  (pg_temp.u('b3'), pg_temp.u('a2'), 'Op3', 'op3@bat26.test', 'operator', true);
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES
  (pg_temp.u('c1'), pg_temp.u('a1'), 'B26-C1', 'residential'),
  (pg_temp.u('c2'), pg_temp.u('a1'), 'B26-C2', 'residential'),
  (pg_temp.u('c3'), pg_temp.u('a2'), 'B26-C3', 'residential');
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES
  (pg_temp.u('d1'), pg_temp.u('a1'), pg_temp.u('c1'), 'L1', '1 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d2'), pg_temp.u('a1'), pg_temp.u('c2'), 'L2', '2 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d4'), pg_temp.u('a1'), pg_temp.u('c1'), 'L4', '4 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d5'), pg_temp.u('a1'), pg_temp.u('c1'), 'L5', '5 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d6'), pg_temp.u('a1'), pg_temp.u('c1'), 'L6', '6 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d3'), pg_temp.u('a2'), pg_temp.u('c3'), 'L3', '3 Main', 'Austin', 'TX', '78701');
INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES
  (pg_temp.u('e1'), pg_temp.u('a1'), 'B26-M1', 'SN-E1', pg_temp.u('d1'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('e2'), pg_temp.u('a1'), 'B26-M2', 'SN-E2', pg_temp.u('d2'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('e5'), pg_temp.u('a1'), 'B26-M5', 'SN-E5', pg_temp.u('d5'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('e8'), pg_temp.u('a1'), 'B26-M8', 'SN-E8', pg_temp.u('d6'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('e9'), pg_temp.u('a1'), 'B26-M9', 'SN-E9', pg_temp.u('d6'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('e3'), pg_temp.u('a2'), 'B26-M3', 'SN-E3', pg_temp.u('d3'), 'gas', DATE '2020-01-01');
-- e5 came out of L5 on April 1 (the owner's history path) and e7 went in.
UPDATE public.meter_deployments SET removal_date = DATE '2026-04-01', removal_reason = 'upgrade_size' WHERE meter_id = pg_temp.u('e5');
INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES
  (pg_temp.u('e7'), pg_temp.u('a1'), 'B26-M7', 'SN-E7', pg_temp.u('d5'), 'gas', DATE '2026-04-01');
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('01'), 'B26-I1', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('02'), 'B26-I2', pg_temp.u('c1'), NULL, true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('03'), 'B26-I3', pg_temp.u('c2'), pg_temp.u('d2'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('04'), 'B26-I4', pg_temp.u('c1'), pg_temp.u('d1'), false);
SELECT pg_temp.bill(pg_temp.u('a2'), pg_temp.u('05'), 'B26-I5', pg_temp.u('c3'), pg_temp.u('d3'), true);
-- A T2 order (a meter test) T1 cannot see.
INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, description, customer_id, location_id, meter_id)
VALUES (pg_temp.id('SOT2'), pg_temp.u('a2'), 'B26-SOT2', 'meter_test', 'bat26 T2 order', pg_temp.u('c3'), pg_temp.u('d3'), pg_temp.u('e3'));


-- ============================================================== V vocabulary, grants, columns
SELECT pg_temp.ok('V1 the conditions vocabulary names the protections, the bars and the missing rule (C1)',
  (SELECT array_agg(condition_code ORDER BY condition_code COLLATE "C") FROM public.collections_conditions)
  = ARRAY['aged_suspense', 'agency_pledge', 'arrears_below_floor', 'bankruptcy_stay', 'closed_day', 'deceased_hold', 'dispute',
          'elderly_due_date_delay', 'medical_hold', 'military_scra', 'no_rule_in_force', 'non_disconnectable_debt',
          'notice_sequence_incomplete', 'payment_arrangement', 'payment_pending', 'protected_status', 'regulatory_moratorium',
          'tariff_protection', 'third_party_notice_pending', 'weather_moratorium']);
SELECT pg_temp.ok('V2 each condition has its kind: a protection, a bar or a missing rule',
  NOT EXISTS (SELECT 1 FROM public.collections_conditions WHERE kind NOT IN ('protection', 'bar', 'rule'))
  AND (SELECT kind FROM public.collections_conditions WHERE condition_code = 'no_rule_in_force') = 'rule'
  AND (SELECT kind FROM public.collections_conditions WHERE condition_code = 'dispute') = 'protection'
  AND (SELECT kind FROM public.collections_conditions WHERE condition_code = 'closed_day') = 'bar');
SELECT pg_temp.refuses_at('V3 the vocabulary is never edited', $q$UPDATE public.collections_conditions SET description = 'x' WHERE condition_code = 'dispute'$q$, '23001', 'collections_conditions');
SELECT pg_temp.ok('V4 the application writes decisions, visits and approvals, and updates or deletes none of them',
  (SELECT bool_and(has_table_privilege('tally_app', t, 'INSERT') AND has_table_privilege('tally_app', t, 'SELECT')
                   AND NOT has_table_privilege('tally_app', t, 'UPDATE') AND NOT has_table_privilege('tally_app', t, 'DELETE')
                   AND NOT has_table_privilege('tally_app', t, 'TRUNCATE'))
     FROM unnest(ARRAY['public.collections_decisions', 'public.service_order_field_visits', 'public.service_order_field_approvals']) t));
SELECT pg_temp.ok('V5 tally_core reads them and writes none',
  (SELECT bool_and(has_table_privilege('tally_core', t, 'SELECT') AND NOT has_table_privilege('tally_core', t, 'INSERT'))
     FROM unnest(ARRAY['public.collections_decisions', 'public.service_order_field_visits', 'public.service_order_field_approvals',
                       'public.collections_conditions']) t));
SELECT pg_temp.ok('V6 the bill''s late-fee counters are gone (E3: derive, do not store)',
  NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'invoices'
                 AND column_name IN ('late_fee_assessed', 'late_fee_amount')));
SELECT pg_temp.ok('V7 dunning events, charges and service orders can cite a decision (C7)',
  (SELECT count(*) = 3 FROM information_schema.columns WHERE table_schema = 'public' AND column_name = 'collections_decision_id'
      AND table_name IN ('dunning_events', 'adhoc_charges', 'service_orders')));


-- ============================================================== C the decision record (C2-C5)
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('C0 a notice decision: bill 01 at its location L1, eligible April 2 to 20',
  pg_temp.dec('D1', 'notice', 'c1', '01', 'd1', NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'f1'));
SELECT pg_temp.ok('C0b the database stamps who and when, the transaction and the order',
  (SELECT created_by = pg_temp.u('b1') AND created_at = now() AND recorded_txid = txid_current() AND record_seq IS NOT NULL
     FROM public.collections_decisions WHERE id = pg_temp.id('D1')));
-- C3a the subject's shape, act by act.
SELECT pg_temp.refuses_at('C3a1 a notice names the service it threatens (CCK-7)',
  pg_temp.dec('x', 'notice', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C3a]');
SELECT pg_temp.refuses_at('C3a2 a late fee is the bill''s alone: no location',
  pg_temp.dec('x', 'late_fee', 'c1', '01', 'd1', NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C3a]');
SELECT pg_temp.refuses_at('C3a3 a disconnect order names no bill',
  pg_temp.dec('x', 'disconnect_order', 'c1', '01', 'd1', NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C3a]');
SELECT pg_temp.refuses_at('C3a4 a late fee names its bill',
  pg_temp.dec('x', 'late_fee', 'c1', NULL, NULL, NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C3a]');
SELECT pg_temp.refuses_at('C3a5 an execute decision names its location',
  pg_temp.dec('x', 'disconnect_execute', 'c1', NULL, NULL, NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-02', NULL, 'x'), '23514', '[C3a]');
SELECT pg_temp.refuses_at('C3a6 a referral names no meter',
  pg_temp.dec('x', 'collections_referral', 'c1', '01', NULL, 'e1', DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C3a]');
SELECT pg_temp.refuses_at('C3b1 a decision about a bill never issued (04, a draft)',
  pg_temp.dec('x', 'late_fee', 'c1', '04', NULL, NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C3b]');
SELECT pg_temp.refuses_at('C3b2 a decision about another customer''s bill (03 is C2''s)',
  pg_temp.dec('x', 'late_fee', 'c1', '03', NULL, NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23503', 'collections_decisions_invoice_fkey');
SELECT pg_temp.refuses_at('C3c a disconnect at another customer''s location (L2 is C2''s)',
  pg_temp.dec('x', 'disconnect_order', 'c1', NULL, 'd2', NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C3c]');
SELECT pg_temp.refuses_at('C3d1 a notice for bill 01 threatening L4, not the bill''s own L1',
  pg_temp.dec('x', 'notice', 'c1', '01', 'd4', NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C3d]');
SELECT pg_temp.admits_undone('C3d2 … a bill that names no location (02) may threaten any of the customer''s',
  pg_temp.dec('x', 'notice', 'c1', '02', 'd4', NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'));
SELECT pg_temp.refuses_at('C3e1 a meter not deployed at the location (E2 is at L2)',
  pg_temp.dec('x', 'disconnect_order', 'c1', NULL, 'd1', 'e2', DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C3e]');
SELECT pg_temp.admits_undone('C3e2 E5 at L5 on March 31, its last day there',
  pg_temp.dec('x', 'disconnect_order', 'c1', NULL, 'd5', 'e5', DATE '2026-03-31', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'x'));
SELECT pg_temp.refuses_at('C3e3 … not on April 1, the day it came out',
  pg_temp.dec('x', 'disconnect_order', 'c1', NULL, 'd5', 'e5', DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'x'), '23514', '[C3e]');
-- C3f the outcome's shape.
SELECT pg_temp.refuses_at('C3f1 eligible with an active condition',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'eligible', '{dispute}', NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.refuses_at('C3f2 eligible with a condition it could not evaluate',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'eligible', NULL, '{weather_moratorium}', NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.refuses_at('C3f3 eligible with no last day',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, NULL, NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.refuses_at('C3f4 eligible until the day before it was evaluated',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-01', NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.admits_undone('C3f5 … until the day it was evaluated is fine',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-02', NULL, 'x'));
SELECT pg_temp.refuses_at('C3f6 blocked with nothing active',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'blocked', NULL, NULL, NULL, NULL, NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.refuses_at('C3f7 blocked, crediting a condition that is not active',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'blocked', '{dispute}', NULL, 'medical_hold', NULL, NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.refuses_at('C3f8 blocked, crediting nothing',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'blocked', '{dispute}', NULL, NULL, NULL, NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.refuses_at('C3f9 blocked, with a last day (a block holds until the next decision)',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'blocked', '{dispute}', NULL, 'dispute', DATE '2026-04-20', NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.refuses_at('C3f10 unevaluable with an active condition (a known bar is blocked)',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'unevaluable', '{dispute}', '{weather_moratorium}', NULL, NULL, NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.refuses_at('C3f11 unevaluable with nothing it could not evaluate',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'unevaluable', NULL, NULL, NULL, NULL, NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.refuses_at('C3f12 unevaluable, crediting a condition',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'unevaluable', NULL, '{weather_moratorium}', 'weather_moratorium', NULL, NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.refuses_at('C3f15 eligible, crediting a condition',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'eligible', NULL, NULL, 'dispute', DATE '2026-04-20', NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.refuses_at('C3f16 unevaluable, with a last day',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'unevaluable', NULL, '{weather_moratorium}', NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C3f]');
SELECT pg_temp.admits_undone('C3f13 blocked by a known bar while another is unknown',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'blocked', '{dispute}', '{weather_moratorium}', 'dispute', NULL, NULL, 'x'));
SELECT pg_temp.admits_undone('C3f14 unevaluable: nothing known active, one unknown',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'unevaluable', NULL, '{weather_moratorium}', NULL, NULL, NULL, 'x'));
SELECT pg_temp.refuses_at('C3g1 an active condition outside the vocabulary',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'blocked', '{sunspots}', NULL, 'sunspots', NULL, NULL, 'x'), '23514', '[C3g]');
SELECT pg_temp.refuses_at('C3g2 a condition named twice',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'blocked', '{dispute,dispute}', NULL, 'dispute', NULL, NULL, 'x'), '23514', '[C3g]');
SELECT pg_temp.refuses_at('C3g3 an unevaluable condition outside the vocabulary',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'unevaluable', NULL, '{sunspots}', NULL, NULL, NULL, 'x'), '23514', '[C3g]');
SELECT pg_temp.refuses_at('C3g4 an unevaluable condition named twice',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-02', 'unevaluable', NULL, '{weather_moratorium,weather_moratorium}', NULL, NULL, NULL, 'x'), '23514', '[C3g]');
SELECT pg_temp.refuses_at('C3h1 an execute decision holding past its own day',
  pg_temp.dec('x', 'disconnect_execute', 'c1', NULL, 'd5', NULL, DATE '2026-04-12', 'eligible', NULL, NULL, NULL, DATE '2026-04-13', NULL, 'x'), '23514', '[C3h]');
SELECT pg_temp.admits_undone('C3h2 … holding for its own day',
  pg_temp.dec('x', 'disconnect_execute', 'c1', NULL, 'd5', NULL, DATE '2026-04-12', 'eligible', NULL, NULL, NULL, DATE '2026-04-12', NULL, 'x'));
SELECT pg_temp.refuses_at('C3j1 a decision evaluated for tomorrow',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, pg_temp.today() + 1, 'eligible', NULL, NULL, NULL, pg_temp.today() + 2, NULL, 'x'), '23514', '[C3j]');
SELECT pg_temp.admits_undone('C3j2 … for today',
  pg_temp.dec('x', 'late_fee', 'c1', '01', NULL, NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 1, NULL, 'x'));
SELECT pg_temp.refuses_at('C3k a decision''s inputs are an object',
  $q$INSERT INTO public.collections_decisions (tenant_id, customer_id, act, invoice_id, evaluation_date, outcome, valid_until, inputs, inputs_fingerprint, calculated_by)
     VALUES ('00000000-0000-4000-8000-0000000026a1', '00000000-0000-4000-8000-0000000026c1', 'late_fee', '00000000-0000-4000-8000-000000002601',
             DATE '2026-04-02', 'eligible', DATE '2026-04-20', '[]', 'x', 'core')$q$, '23514', 'collections_decisions_inputs_check');
-- C4, C5 one live decision per act and subject; idempotent against it.
SELECT pg_temp.refuses_at('C4a1 a second decision for the notice on 01 at L1 that names no live row',
  pg_temp.dec('x', 'notice', 'c1', '01', 'd1', NULL, DATE '2026-04-03', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23514', '[C4a]');
SELECT pg_temp.refuses_at('C4a2 a first decision for another subject superseding D1',
  pg_temp.dec('x', 'notice', 'c1', '02', 'd4', NULL, DATE '2026-04-03', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', 'D1', 'x'), '23514', '[C4a]');
SELECT pg_temp.admits('C4 D2 supersedes D1: on April 2 a dispute arrived (facts f2), so the notice is blocked',
  pg_temp.dec('D2', 'notice', 'c1', '01', 'd1', NULL, DATE '2026-04-02', 'blocked', '{dispute}', NULL, 'dispute', NULL, 'D1', 'f2'));
SELECT pg_temp.refuses_at('C4a3 superseding D1 again (no longer live)',
  pg_temp.dec('x', 'notice', 'c1', '01', 'd1', NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', 'D1', 'x'), '23514', '[C4a]');
SELECT pg_temp.admits('C5b D3: the same day the facts return to f1 (the dispute withdrawn); A to B to A is recorded, not wedged',
  pg_temp.dec('D3', 'notice', 'c1', '01', 'd1', NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', 'D2', 'f1'));
SELECT pg_temp.refuses_at('C5a the engine re-runs April 2 on the same facts (f1): refused, nothing changed',
  pg_temp.dec('x', 'notice', 'c1', '01', 'd1', NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', 'D3', 'f1'), '23514', '[C5]');
SELECT pg_temp.admits_undone('C5c … April 3 on the same facts is a new evaluation',
  pg_temp.dec('x', 'notice', 'c1', '01', 'd1', NULL, DATE '2026-04-03', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', 'D3', 'f1'));
SELECT pg_temp.refuses_at('C4b a successor evaluated before the live decision (April 1 after April 2)',
  pg_temp.dec('x', 'notice', 'c1', '01', 'd1', NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', 'D3', 'f9'), '23514', '[C4b]');
SELECT pg_temp.admits('C4c a late fee on the same bill is another subject: its first decision names nothing (L1, April 5 to 10)',
  pg_temp.dec('L1', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-05', 'eligible', NULL, NULL, NULL, DATE '2026-04-10', NULL, 'l1'));


-- ============================================================== A acts cite their decision (C7)
-- A0: each is the first decision of its subject — subjects differing only by
-- bill (R1, R2), by location (O1b, O2, O3) or by meter (O1b, O7) are apart.
SELECT pg_temp.admits('A0 decisions for the acts below, each its subject''s first', concat_ws('; ',
  pg_temp.dec('R1', 'collections_referral', 'c1', '01', NULL, NULL, DATE '2026-04-05', 'blocked', '{bankruptcy_stay}', NULL, 'bankruptcy_stay', NULL, NULL, 'r1'),
  pg_temp.dec('R2', 'collections_referral', 'c1', '02', NULL, NULL, DATE '2026-04-05', 'unevaluable', NULL, '{no_rule_in_force}', NULL, NULL, NULL, 'r2'),
  pg_temp.dec('R3', 'collections_referral', 'c2', '03', NULL, NULL, DATE '2026-04-05', 'eligible', NULL, NULL, NULL, DATE '2026-04-30', NULL, 'r3'),
  pg_temp.dec('O1', 'disconnect_order', 'c2', NULL, 'd2', 'e2', pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, NULL, 'o1'),
  pg_temp.dec('O1b', 'disconnect_order', 'c1', NULL, 'd5', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, NULL, 'o1b'),
  pg_temp.dec('O2', 'disconnect_order', 'c1', NULL, 'd4', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, NULL, 'o2'),
  pg_temp.dec('O3', 'disconnect_order', 'c1', NULL, 'd6', NULL, pg_temp.today() - 10, 'eligible', NULL, NULL, NULL, pg_temp.today() - 1, NULL, 'o3'),
  pg_temp.dec('O7', 'disconnect_order', 'c1', NULL, 'd5', 'e7', pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, NULL, 'o7'),
  pg_temp.dec('X0', 'disconnect_execute', 'c2', NULL, 'd2', NULL, pg_temp.today(), 'blocked', '{payment_pending}', NULL, 'payment_pending', NULL, NULL, 'x0'),
  pg_temp.dec('X1', 'disconnect_execute', 'c2', NULL, 'd2', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today(), 'X0', 'x1'),
  pg_temp.dec('X2', 'disconnect_execute', 'c1', NULL, 'd5', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today(), NULL, 'x2')));
-- The notice (the event is the act: the live decision).
SELECT pg_temp.refuses_at('A1a a shutoff notice with no decision',
  pg_temp.ev('x', '01', 'c1', 'shutoff_notice_sent', TIMESTAMPTZ '2026-04-10 12:00Z', NULL), '23514', '[A1]');
SELECT pg_temp.refuses_at('A1b a reminder citing a decision (reminders are not gated)',
  pg_temp.ev('x', '01', 'c1', 'reminder_sent', TIMESTAMPTZ '2026-04-10 12:00Z', 'D3'), '23514', '[A1]');
SELECT pg_temp.refuses_at('A2a a shutoff notice citing a late-fee decision',
  pg_temp.ev('x', '01', 'c1', 'shutoff_notice_sent', TIMESTAMPTZ '2026-04-06 12:00Z', 'L1'), '23514', '[A2]');
SELECT pg_temp.refuses_at('A3a a referral citing a blocked decision',
  pg_temp.ev('x', '01', 'c1', 'sent_to_collections', TIMESTAMPTZ '2026-04-06 12:00Z', 'R1'), '23514', '[A3]');
SELECT pg_temp.refuses_at('A3b a referral citing an unevaluable decision (unevaluable blocks, C6)',
  pg_temp.ev('x', '02', 'c1', 'sent_to_collections', TIMESTAMPTZ '2026-04-06 12:00Z', 'R2'), '23514', '[A3]');
SELECT pg_temp.refuses_at('A4a a shutoff notice citing D1, which D2 superseded',
  pg_temp.ev('x', '01', 'c1', 'shutoff_notice_sent', TIMESTAMPTZ '2026-04-10 12:00Z', 'D1'), '23514', '[A4]');
SELECT pg_temp.refuses_at('A5a a notice for bill 02 citing the decision for bill 01',
  pg_temp.ev('x', '02', 'c1', 'shutoff_notice_sent', TIMESTAMPTZ '2026-04-10 12:00Z', 'D3'), '23514', '[A5]');
SELECT pg_temp.refuses_at('A6a a notice the day after the decision''s last day (April 21)',
  pg_temp.ev('x', '01', 'c1', 'shutoff_notice_sent', TIMESTAMPTZ '2026-04-21 00:00Z', 'D3'), '23514', '[A6]');
SELECT pg_temp.refuses_at('A6b a notice the day before the decision was evaluated (April 1)',
  pg_temp.ev('x', '01', 'c1', 'shutoff_notice_sent', TIMESTAMPTZ '2026-04-01 23:59Z', 'D3'), '23514', '[A6]');
SELECT pg_temp.admits('A6c the notice on April 20, the decision''s last day',
  pg_temp.ev('N1', '01', 'c1', 'shutoff_notice_sent', TIMESTAMPTZ '2026-04-20 23:59Z', 'D3'));
SELECT pg_temp.ok('A6d the database moved bill 01 to shutoff_warning and wrote both stages on the event (E2)',
  (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('01')) = 'shutoff_warning'
  AND (SELECT previous_stage = 'current' AND new_stage = 'shutoff_warning' FROM public.dunning_events WHERE id = pg_temp.id('N1')));
SELECT pg_temp.refuses_at('A7a a second notice on the same decision',
  pg_temp.ev('x', '01', 'c1', 'shutoff_notice_sent', TIMESTAMPTZ '2026-04-12 12:00Z', 'D3'), '23505', 'dunning_events_one_per_decision');
-- The late fee: the charge is the act; the event logs it.
SELECT pg_temp.refuses_at('A8a a late fee logged before any late-fee charge cites its decision',
  pg_temp.ev('x', '01', 'c1', 'late_fee_applied', TIMESTAMPTZ '2026-04-06 12:00Z', 'L1'), '23514', '[A8]');
SELECT pg_temp.refuses_at('A1c a late-fee charge with no decision',
  pg_temp.chg('x', 'c1', '01', DATE '2026-04-06', NULL), '23514', '[A1]');
SELECT pg_temp.refuses_at('A1d another kind of charge citing a decision',
  pg_temp.chg('x', 'c1', '01', DATE '2026-04-06', 'L1', 'miscellaneous'), '23514', '[A1]');
SELECT pg_temp.admits('A1e … another kind of charge, with no decision, as before',
  pg_temp.chg('misc', 'c1', '01', DATE '2026-04-06', NULL, 'miscellaneous'));
SELECT pg_temp.refuses_at('A2b a late-fee charge citing the notice decision',
  pg_temp.chg('x', 'c1', '01', DATE '2026-04-06', 'D3'), '23514', '[A2]');
SELECT pg_temp.refuses_at('A5c a late-fee charge on bill 02 citing bill 01''s decision',
  pg_temp.chg('x', 'c1', '02', DATE '2026-04-06', 'L1'), '23514', '[A5]');
SELECT pg_temp.refuses_at('A5d a late-fee charge that names no bill',
  pg_temp.chg('x', 'c1', NULL, DATE '2026-04-06', 'L1'), '23514', '[A5]');
SELECT pg_temp.refuses_at('A6e a late-fee charge dated April 11, after its decision''s last day',
  pg_temp.chg('x', 'c1', '01', DATE '2026-04-11', 'L1'), '23514', '[A6]');
SELECT pg_temp.admits('A6f the late-fee charge dated April 10',
  pg_temp.chg('LF1', 'c1', '01', DATE '2026-04-10', 'L1'));
SELECT pg_temp.refuses_at('A7b a second late fee on the same decision',
  pg_temp.chg('x', 'c1', '01', DATE '2026-04-10', 'L1'), '23505', 'adhoc_charges_one_per_decision');
SELECT pg_temp.refuses_at('A9a the late fee''s decision cleared',
  format($q$UPDATE public.adhoc_charges SET collections_decision_id = NULL WHERE id = %L$q$, pg_temp.id('LF1')), '23514', '[A9]');
SELECT pg_temp.refuses_at('A9b the late fee moved to another bill',
  format($q$UPDATE public.adhoc_charges SET triggered_by_invoice_id = %L WHERE id = %L$q$, pg_temp.u('02'), pg_temp.id('LF1')), '23514', '[A9]');
SELECT pg_temp.admits('A9c … another charge''s bill may still be named later, as before',
  format($q$UPDATE public.adhoc_charges SET triggered_by_invoice_id = %L WHERE id = %L$q$, pg_temp.u('02'), pg_temp.id('misc')));
SELECT pg_temp.admits('A4b the next day''s sweep supersedes L1 (a dispute: blocked)',
  pg_temp.dec('L2', 'late_fee', 'c1', '01', NULL, NULL, DATE '2026-04-06', 'blocked', '{dispute}', NULL, 'dispute', NULL, 'L1', 'l2'));
SELECT pg_temp.refuses_at('A4c a late-fee charge citing L1 now (the charge is the act: the live decision)',
  pg_temp.chg('x', 'c1', '01', DATE '2026-04-06', 'L1'), '23514', '[A4]');
SELECT pg_temp.admits('A8b … but the charge already made is logged against L1 (its log needs the charge, not a live decision)',
  pg_temp.ev('LE1', '01', 'c1', 'late_fee_applied', TIMESTAMPTZ '2026-04-06 12:00Z', 'L1'));
SELECT pg_temp.ok('A8c bill 01 stays at shutoff_warning: a late fee after the shutoff notice moves no stage back (r2, forward only)',
  (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('01')) = 'shutoff_warning'
  AND (SELECT previous_stage = 'shutoff_warning' AND new_stage = 'shutoff_warning' FROM public.dunning_events WHERE id = pg_temp.id('LE1')));
-- The disconnect order: the order is the act; shutoff_scheduled logs it.
SELECT pg_temp.refuses_at('A1f a disconnect order with no decision',
  pg_temp.so('x', 'c2', 'd2', 'e2', NULL), '23514', '[A1]');
SELECT pg_temp.refuses_at('A1g another kind of order citing a decision',
  pg_temp.so('x', 'c2', 'd2', 'e2', 'O1', 'meter_test'), '23514', '[A1]');
SELECT pg_temp.refuses_at('A2c a disconnect order citing an execute decision',
  pg_temp.so('x', 'c2', 'd2', NULL, 'X1'), '23514', '[A2]');
SELECT pg_temp.refuses_at('A5e an order at L1 citing the decision for L5',
  pg_temp.so('x', 'c1', 'd1', NULL, 'O1b'), '23514', '[A5]');
SELECT pg_temp.refuses_at('A5f an order naming no meter, under a decision that names E2',
  pg_temp.so('x', 'c2', 'd2', NULL, 'O1'), '23514', '[A5]');
SELECT pg_temp.refuses_at('A5g C1''s order at C2''s location citing C2''s decision (the customer is the key''s)',
  pg_temp.so('x', 'c1', 'd2', 'e2', 'O1'), '23503', 'service_orders_decision_fkey');
SELECT pg_temp.refuses_at('A6g an order today under a decision whose window ended yesterday',
  pg_temp.so('x', 'c1', 'd6', NULL, 'O3'), '23514', '[A6]');
SELECT pg_temp.refuses_at('F4e a disconnect order born completed',
  pg_temp.so('x', 'c1', 'd4', NULL, 'O2', 'disconnect', 'completed'), '23514', '[F4e]');
SELECT pg_temp.admits('A6h SO1: C2''s disconnect at L2, meter E2, under O1',
  pg_temp.so('SO1', 'c2', 'd2', 'e2', 'O1'));
SELECT pg_temp.refuses_at('A7c a second order on the same decision',
  pg_temp.so('x', 'c2', 'd2', 'e2', 'O1'), '23505', 'service_orders_one_per_decision');
SELECT pg_temp.refuses_at('A8d a shutoff scheduled under a decision no order cites (O2)',
  pg_temp.ev('x', '01', 'c1', 'shutoff_scheduled', now(), 'O2'), '23514', '[A8]');
SELECT pg_temp.admits('A8e SO1''s shutoff logged on bill 03',
  pg_temp.ev('SE1', '03', 'c2', 'shutoff_scheduled', now(), 'O1'));
SELECT pg_temp.admits('A9 C2''s bill 03 referred to collections under R3',
  pg_temp.ev('RE1', '03', 'c2', 'sent_to_collections', TIMESTAMPTZ '2026-04-15 12:00Z', 'R3'));
SELECT pg_temp.ok('A9b bill 03 is at collections',
  (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('03')) = 'collections');


-- ============================================================== E dunning keys, stage, projections
SELECT pg_temp.refuses_at('E1a a dunning event naming C1 on C2''s bill',
  pg_temp.ev('x', '03', 'c1', 'reminder_sent', TIMESTAMPTZ '2026-04-10 12:00Z', NULL), '23503', 'dunning_events_invoice_id_fkey');
RESET ROLE;
SELECT pg_temp.refuses_at('E1b a T1 dunning event on T2''s bill and customer (the owner, past row security)',
  format($q$INSERT INTO public.dunning_events (tenant_id, invoice_id, customer_id, event_type) VALUES (%L, %L, %L, 'reminder_sent')$q$,
         pg_temp.u('a1'), pg_temp.u('05'), pg_temp.u('c3')), '23503', 'dunning_events_invoice_id_fkey');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('E2-1 reminder on bill 02', pg_temp.ev('S1', '02', 'c1', 'reminder_sent', TIMESTAMPTZ '2026-04-01 12:00Z', NULL));
SELECT pg_temp.admits('E2-2 a payment plan', pg_temp.ev('S2', '02', 'c1', 'payment_plan_created', TIMESTAMPTZ '2026-04-02 12:00Z', NULL));
SELECT pg_temp.admits('E2-3 the plan broken', pg_temp.ev('S3', '02', 'c1', 'payment_plan_broken', TIMESTAMPTZ '2026-04-03 12:00Z', NULL));
SELECT pg_temp.admits('E2-4 reconnected', pg_temp.ev('S4', '02', 'c1', 'reconnected', TIMESTAMPTZ '2026-04-04 12:00Z', NULL));
SELECT pg_temp.ok('E2-5 a broken plan and a reconnection move no stage: bill 02 stays at payment_plan, and those events carry no stages',
  (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('02')) = 'payment_plan'
  AND (SELECT bool_and(previous_stage IS NULL AND new_stage IS NULL) FROM public.dunning_events WHERE id IN (pg_temp.id('S3'), pg_temp.id('S4'))));
SELECT pg_temp.admits('E2-6 written off', pg_temp.ev('S5', '02', 'c1', 'written_off', TIMESTAMPTZ '2026-04-05 12:00Z', NULL));
SELECT pg_temp.admits('E2-7 resolved', pg_temp.ev('S6', '02', 'c1', 'resolved', TIMESTAMPTZ '2026-04-06 12:00Z', NULL));
SELECT pg_temp.ok('E2-8 each event moved bill 02 by the fixed mapping, the previous stage written by the database',
  (SELECT array_agg(previous_stage || '>' || new_stage ORDER BY event_date) FROM public.dunning_events
    WHERE invoice_id = pg_temp.u('02') AND new_stage IS NOT NULL)
  = ARRAY['current>reminder_sent', 'reminder_sent>payment_plan', 'payment_plan>written_off', 'written_off>resolved']
  AND (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('02')) = 'resolved');
SELECT pg_temp.refuses_at('E2a1 the application writes a bill''s stage directly',
  format($q$UPDATE public.invoices SET dunning_stage = 'current' WHERE id = %L$q$, pg_temp.u('02')), '23514', '[E2a]');
SELECT pg_temp.refuses_at('E2a2 a new bill born past current',
  format($q$INSERT INTO public.invoices (tenant_id, invoice_number, customer_id, location_id, invoice_date, billing_period, period_start, period_end, due_date, dunning_stage)
            VALUES (%L, 'B26-X', %L, %L, DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 'collections')$q$,
         pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('d1')), '23514', '[E2a]');
SELECT pg_temp.refuses_at('E2b1 a reminder that claims to move the bill to disconnected',
  pg_temp.ev('x', '02', 'c1', 'reminder_sent', TIMESTAMPTZ '2026-04-07 12:00Z', NULL, 'disconnected'), '23514', '[E2b]');
SELECT pg_temp.refuses_at('E2b2 an event claiming the bill was at current (it is at resolved), its new stage right',
  pg_temp.ev('x', '02', 'c1', 'written_off', TIMESTAMPTZ '2026-04-07 12:00Z', NULL, 'written_off', 'current'), '23514', '[E2b]');
SELECT pg_temp.refuses_at('E2b3 a reconnection that names a stage',
  pg_temp.ev('x', '02', 'c1', 'reconnected', TIMESTAMPTZ '2026-04-07 12:00Z', NULL, 'resolved'), '23514', '[E2b]');
SELECT pg_temp.admits('E2b4 … stages the caller gives that agree are kept: a reminder leaves a resolved bill where it is (r3: it reopens only on a gated step)',
  pg_temp.ev('S7', '02', 'c1', 'reminder_sent', TIMESTAMPTZ '2026-04-07 12:00Z', NULL, 'resolved', 'resolved'));
RESET ROLE;
SELECT pg_temp.refuses_at('E2a3 the owner writes a bill''s stage directly too',
  format($q$UPDATE public.invoices SET dunning_stage = 'current' WHERE id = %L$q$, pg_temp.u('02')), '23514', '[E2a]');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
-- E4 do_not_disconnect follows the enrollments.
SELECT pg_temp.refuses_at('E4a the application sets do_not_disconnect directly',
  format($q$UPDATE public.customers SET do_not_disconnect = true WHERE id = %L$q$, pg_temp.u('c1')), '23514', '[E4]');
SELECT pg_temp.refuses_at('E4b a customer born protected with no enrollment',
  format($q$INSERT INTO public.customers (tenant_id, customer_number, customer_type, do_not_disconnect) VALUES (%L, 'B26-CX', 'residential', true)$q$,
         pg_temp.u('a1')), '23514', '[E4]');
SELECT pg_temp.admits('E4c C2 enrolled in a protective program (SCRA) …',
  format($q$INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, status)
            VALUES (%L, %L, %L, 'military_deployment_scra', DATE '2026-04-01', 'active')$q$, pg_temp.id('EN1'), pg_temp.u('a1'), pg_temp.u('c2')));
SELECT pg_temp.ok('E4d … is protected, by the enrollment trigger',
  (SELECT do_not_disconnect FROM public.customers WHERE id = pg_temp.u('c2')));
SELECT pg_temp.admits('E4e the enrollment canceled …',
  format($q$UPDATE public.customer_program_enrollments SET status = 'canceled' WHERE id = %L$q$, pg_temp.id('EN1')));
SELECT pg_temp.ok('E4f … and the protection is gone',
  NOT (SELECT do_not_disconnect FROM public.customers WHERE id = pg_temp.u('c2')));
SELECT pg_temp.admits('E4g a write to another column leaves the flag alone',
  format($q$UPDATE public.customers SET notes = 'bat26' WHERE id = %L$q$, pg_temp.u('c1')));
RESET ROLE;
SELECT pg_temp.refuses_at('E4h the owner sets do_not_disconnect directly too',
  format($q$UPDATE public.customers SET do_not_disconnect = true WHERE id = %L$q$, pg_temp.u('c1')), '23514', '[E4]');


-- ============================================================== F field visits, approvals, orders
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
DO $$ BEGIN
  EXECUTE pg_temp.so('SOX', 'c1', 'd1', 'e1', NULL, 'meter_test');
  EXECUTE pg_temp.so('SO3', 'c1', 'd5', NULL, 'O1b');
  EXECUTE pg_temp.dec('O5', 'disconnect_order', 'c1', NULL, 'd5', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, 'O1b', 'o5');
  EXECUTE pg_temp.so('SO5', 'c1', 'd5', 'e5', 'O5');
  EXECUTE pg_temp.dec('O6', 'disconnect_order', 'c1', NULL, 'd6', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, 'O3', 'o6');
  EXECUTE pg_temp.so('SO6', 'c1', 'd6', NULL, 'O6');
  EXECUTE pg_temp.dec('O4', 'disconnect_order', 'c2', NULL, 'd2', 'e2', pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, 'O1', 'o4');
  EXECUTE pg_temp.so('SO4', 'c2', 'd2', 'e2', 'O4');
END $$;
SELECT pg_temp.refuses_at('A4d an order citing O1, which O4 superseded',
  pg_temp.so('x', 'c2', 'd2', 'e2', 'O1'), '23514', '[A4]');
SELECT pg_temp.refuses_at('F1a a field visit to an order that is not a disconnect',
  pg_temp.visit('x', 'SOX', TIMESTAMPTZ '2026-04-09 10:00Z', 'SN-E1', 'L1', 'aborted', 'no_access', NULL, NULL, NULL, NULL), '23514', '[F1a]');
SELECT pg_temp.admits('F1 V1: SO1 visited April 9, " sn-e2 " and "l2" captured, aborted (payment shown)',
  pg_temp.visit('V1', 'SO1', TIMESTAMPTZ '2026-04-09 10:00Z', ' sn-e2 ', 'l2', 'aborted', 'payment_shown', NULL, NULL, NULL, NULL));
SELECT pg_temp.ok('F1b the database filled what was expected (L2, E2, SN-E2) and found a match, case and blanks aside',
  (SELECT matched AND expected_location_id = pg_temp.u('d2') AND expected_location_number = 'L2' AND expected_meter_id = pg_temp.u('e2')
          AND expected_meter_serial = 'SN-E2' AND created_by = pg_temp.u('b1')
     FROM public.service_order_field_visits WHERE id = pg_temp.id('V1')));
SELECT pg_temp.refuses_at('F1c1 an abort with no reason',
  pg_temp.visit('x', 'SO1', TIMESTAMPTZ '2026-04-09 11:00Z', 'SN-E2', 'L2', 'aborted', NULL, NULL, NULL, NULL, NULL), '23514', 'service_order_field_visits_outcome_check');
SELECT pg_temp.refuses_at('F1c2 an execution with an abort reason',
  pg_temp.visit('x', 'SO1', now(), 'SN-E2', 'L2', 'executed', 'safety', 'X1', NULL, NULL, '{photo-1}'), '23514', 'service_order_field_visits_outcome_check');
SELECT pg_temp.refuses_at('F1c3 an abort citing a decision',
  pg_temp.visit('x', 'SO1', TIMESTAMPTZ '2026-04-10 11:00Z', 'SN-E2', 'L2', 'aborted', 'no_access', 'X1', NULL, NULL, NULL), '23514', 'service_order_field_visits_outcome_check');
SELECT pg_temp.refuses_at('F1e an evidence reference that is blank',
  pg_temp.visit('x', 'SO1', TIMESTAMPTZ '2026-04-09 11:00Z', 'SN-E2', 'L2', 'aborted', 'no_access', NULL, NULL, NULL, '{photo-1," "}'), '23514', '[F1e]');
SELECT pg_temp.admits('F1f V2: SO1 visited April 10, "SN-E9" captured at L2 — the caller claims a match and an expected SN-E9',
  format($q$INSERT INTO public.service_order_field_visits (id, tenant_id, service_order_id, arrived_at, captured_meter_serial, captured_location_number,
                     outcome, abort_reason, matched, expected_meter_serial)
            VALUES (%L, %L, %L, TIMESTAMPTZ '2026-04-10 10:00Z', 'SN-E9', 'L2', 'aborted', 'meter_mismatch', true, 'SN-E9')$q$,
         pg_temp.id('V2'), pg_temp.u('a1'), pg_temp.id('SO1')));
SELECT pg_temp.ok('F1g … the database''s expectation and its finding stand: SN-E2 expected, no match',
  (SELECT NOT matched AND expected_meter_serial = 'SN-E2' FROM public.service_order_field_visits WHERE id = pg_temp.id('V2')));
SELECT pg_temp.admits('F1h VD: SO5 names E5 at L5; on April 12 E5 is no longer there and the tech reads SN-E5 at L5',
  pg_temp.visit('VD', 'SO5', TIMESTAMPTZ '2026-04-12 10:00Z', 'SN-E5', 'L5', 'aborted', 'meter_mismatch', NULL, NULL, NULL, NULL));
SELECT pg_temp.ok('F1j … the address matches but the meter drifted: a mismatch (axis A14)',
  (SELECT NOT matched AND expected_meter_id = pg_temp.u('e5') FROM public.service_order_field_visits WHERE id = pg_temp.id('VD')));
SELECT pg_temp.admits('F1k V6: SO6 names no meter and L6 has two',
  pg_temp.visit('V6', 'SO6', TIMESTAMPTZ '2026-04-12 10:00Z', 'SN-E8', 'L6', 'aborted', 'meter_mismatch', NULL, NULL, NULL, NULL));
SELECT pg_temp.ok('F1m … nothing single to expect, so nothing can match',
  (SELECT NOT matched AND expected_meter_id IS NULL AND expected_location_number = 'L6' FROM public.service_order_field_visits WHERE id = pg_temp.id('V6')));
SELECT pg_temp.admits('F1n2 VP: SO1''s meter read at the wrong service point (L9)',
  pg_temp.visit('VP', 'SO1', TIMESTAMPTZ '2026-04-09 12:00Z', 'SN-E2', 'L9', 'aborted', 'meter_mismatch', NULL, NULL, NULL, NULL));
SELECT pg_temp.ok('F1p … the serial matches, the service point does not: a mismatch',
  (SELECT NOT matched FROM public.service_order_field_visits WHERE id = pg_temp.id('VP')));
-- F2 an executed visit.
SELECT pg_temp.refuses_at('F2a1 an execution with no decision',
  pg_temp.visit('x', 'SO1', now(), 'SN-E2', 'L2', 'executed', NULL, NULL, NULL, NULL, '{photo-1}'), '23514', '[A1]');
SELECT pg_temp.refuses_at('F2a2 an execution citing the order decision',
  pg_temp.visit('x', 'SO1', now(), 'SN-E2', 'L2', 'executed', NULL, 'O1', NULL, NULL, '{photo-1}'), '23514', '[A2]');
SELECT pg_temp.refuses_at('F2a3 an execution citing a blocked decision (X0)',
  pg_temp.visit('x', 'SO1', now(), 'SN-E2', 'L2', 'executed', NULL, 'X0', NULL, NULL, '{photo-1}'), '23514', '[A3]');
SELECT pg_temp.refuses_at('F2a4 an execution yesterday under X1, which holds for today only',
  pg_temp.visit('x', 'SO1', now() - interval '1 day', 'SN-E2', 'L2', 'executed', NULL, 'X1', NULL, NULL, '{photo-1}'), '23514', '[A6]');
SELECT pg_temp.refuses_at('F2a5 an execution at L2 citing the decision for L5',
  pg_temp.visit('x', 'SO1', now(), 'SN-E2', 'L2', 'executed', NULL, 'X2', NULL, NULL, '{photo-1}'), '23514', 'is about location');
SELECT pg_temp.refuses_at('F2a6 an execution that records no captured serial (CI-071: the pair is recorded)',
  pg_temp.visit('x', 'SO1', now(), NULL, 'L2', 'executed', NULL, 'X1', NULL, NULL, '{photo-1}'), '23514', '[F2e]');
SELECT pg_temp.refuses_at('F2b an execution on a mismatch with no supervisor''s approval',
  pg_temp.visit('x', 'SO1', now(), 'SN-E9', 'L2', 'executed', NULL, 'X1', NULL, NULL, '{photo-1}'), '23514', '[F2b]');
SELECT pg_temp.refuses_at('F2c an execution with no evidence and no supervisor''s approval (D9-1)',
  pg_temp.visit('x', 'SO1', now(), 'SN-E2', 'L2', 'executed', NULL, 'X1', NULL, NULL, NULL), '23514', '[F2c]');
-- F3 approvals.
SELECT pg_temp.refuses_at('F3a an operator approves',
  pg_temp.appr('x', 'SO1', 'no_evidence', NULL, 'camera_failure', NULL), '42501', '[F3a]');
SELECT pg_temp.as_user('b2');
SELECT pg_temp.refuses_at('F3b1 a mismatch approval naming no visit',
  pg_temp.appr('x', 'SO1', 'meter_mismatch', NULL, 'dispatch_confirmed', 'ticket-77'), '23514', '[F3b]');
SELECT pg_temp.refuses_at('F3b2 a mismatch approval naming a visit that matched',
  pg_temp.appr('x', 'SO1', 'meter_mismatch', 'V1', 'dispatch_confirmed', 'ticket-77'), '23514', '[F3b]');
SELECT pg_temp.refuses_at('F3b3 a mismatch approval with no evidence reference (R-38)',
  pg_temp.appr('x', 'SO1', 'meter_mismatch', 'V2', 'dispatch_confirmed', NULL), '23514', '[F3b]');
SELECT pg_temp.refuses_at('F3b4 a mismatch approval for SO3 naming SO1''s visit',
  pg_temp.appr('x', 'SO3', 'meter_mismatch', 'V2', 'dispatch_confirmed', 'ticket-77'), '23514', '[F3b]');
SELECT pg_temp.refuses_at('F3b5 a no-evidence approval naming a visit',
  pg_temp.appr('x', 'SO1', 'no_evidence', 'V2', 'camera_failure', NULL), '23514', '[F3b]');
SELECT pg_temp.refuses_at('F3b6 an approval for an order that is not a disconnect',
  pg_temp.appr('x', 'SOX', 'no_evidence', NULL, 'camera_failure', NULL), '23514', '[F3b]');
SELECT pg_temp.refuses_at('F3b7 a reason code that is not a code',
  pg_temp.appr('x', 'SO1', 'no_evidence', NULL, 'Bad Code', NULL), '23514', 'service_order_field_approvals_reason_code_check');
SELECT pg_temp.admits('F3 AM: the supervisor approves SO1''s mismatch seen on V2 (naming the operator as approver)',
  pg_temp.appr('AM', 'SO1', 'meter_mismatch', 'V2', 'dispatch_confirmed', 'ticket-77', 'b1'));
SELECT pg_temp.ok('F3c the approver is the session''s supervisor, not the name given',
  (SELECT approved_by = pg_temp.u('b2') FROM public.service_order_field_approvals WHERE id = pg_temp.id('AM')));
SELECT pg_temp.admits('F3d AN: a no-evidence approval for SO1', pg_temp.appr('AN', 'SO1', 'no_evidence', NULL, 'camera_failure', NULL));
SELECT pg_temp.admits('F3d2 AX: a no-evidence approval for SO3', pg_temp.appr('AX', 'SO3', 'no_evidence', NULL, 'camera_failure', NULL));
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('F3e an execution under AM capturing other values than V2 did',
  pg_temp.visit('x', 'SO1', now(), 'SN-E8', 'L2', 'executed', NULL, 'X1', 'AM', 'AN', NULL), '23514', '[F3c]');
SELECT pg_temp.refuses_at('F3f an execution on SO1 citing SO3''s approval',
  pg_temp.visit('x', 'SO1', now(), 'SN-E2', 'L2', 'executed', NULL, 'X1', NULL, 'AX', NULL), '23514', '[F3d]');
SELECT pg_temp.refuses_at('F3g an execution citing a no-evidence approval as a mismatch approval',
  pg_temp.visit('x', 'SO1', now(), 'SN-E9', 'L2', 'executed', NULL, 'X1', 'AN', NULL, '{photo-1}'), '23514', '[F3d]');
SELECT pg_temp.admits('F2 VX: SO1 executed today against SN-E9 at L2, under X1, AM and AN',
  pg_temp.visit('VX', 'SO1', now(), 'SN-E9', 'L2', 'executed', NULL, 'X1', 'AM', 'AN', NULL));
SELECT pg_temp.as_user('b2');
SELECT pg_temp.refuses_at('F3b8 a mismatch approval naming an execution (VX), not an abort',
  pg_temp.appr('x', 'SO1', 'meter_mismatch', 'VX', 'dispatch_confirmed', 'ticket-78'), '23514', '[F3b]');
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('F2d an execution on SO4 citing X1, which VX used',
  pg_temp.visit('x', 'SO4', now(), 'SN-E2', 'L2', 'executed', NULL, 'X1', NULL, NULL, '{photo-1}'), '23505', 'service_order_field_visits_one_per_decision');
SELECT pg_temp.admits('F2e X3: a later execute decision for L2 the same day (new facts) supersedes X1',
  pg_temp.dec('X3', 'disconnect_execute', 'c2', NULL, 'd2', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today(), 'X1', 'x3'));
SELECT pg_temp.refuses_at('F2f a second execution of SO1',
  pg_temp.visit('x', 'SO1', now(), 'SN-E2', 'L2', 'executed', NULL, 'X3', NULL, NULL, '{photo-1}'), '23505', 'service_order_field_visits_one_executed');
SELECT pg_temp.admits('A8f the disconnection logged on bill 03 against X1 (the visit is the act; X1 is no longer live)',
  pg_temp.ev('DE1', '03', 'c2', 'disconnected', now(), 'X1'));
SELECT pg_temp.refuses_at('A8g a disconnection logged against X3, which no executed visit cites',
  pg_temp.ev('x', '03', 'c2', 'disconnected', now(), 'X3'), '23514', '[A8]');
SELECT pg_temp.ok('A8h bill 03 stays at collections: the disconnection logged after its referral moves no stage back (r2, forward only)',
  (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('03')) = 'collections'
  AND (SELECT previous_stage = 'collections' AND new_stage = 'collections' FROM public.dunning_events WHERE id = pg_temp.id('DE1')));
-- F4 the order guard.
SELECT pg_temp.refuses_at('F4a1 SO1''s meter changed after its approval',
  format($q$UPDATE public.service_orders SET meter_id = NULL WHERE id = %L$q$, pg_temp.id('SO1')), '23514', '[F4a]');
SELECT pg_temp.refuses_at('F4a2 SO1 turned into a reconnect',
  format($q$UPDATE public.service_orders SET order_type = 'reconnect' WHERE id = %L$q$, pg_temp.id('SO1')), '23514', '[F4a]');
SELECT pg_temp.refuses_at('F4a3 a meter test turned into a disconnect',
  format($q$UPDATE public.service_orders SET order_type = 'disconnect' WHERE id = %L$q$, pg_temp.id('SOX')), '23514', '[F4a]');
SELECT pg_temp.refuses_at('F4a4 SO1 re-pointed at another decision',
  format($q$UPDATE public.service_orders SET collections_decision_id = %L WHERE id = %L$q$, pg_temp.id('O4'), pg_temp.id('SO1')), '23514', '[F4a]');
SELECT pg_temp.refuses_at('F4b SO4 completed with no executed visit',
  format($q$UPDATE public.service_orders SET status = 'completed' WHERE id = %L$q$, pg_temp.id('SO4')), '23514', '[F4b]');
SELECT pg_temp.admits('F4b2 SO4 scheduled (dispatch bookkeeping is free)',
  format($q$UPDATE public.service_orders SET status = 'scheduled' WHERE id = %L$q$, pg_temp.id('SO4')));
SELECT pg_temp.refuses_at('F4d1 SO1, executed, put on hold',
  format($q$UPDATE public.service_orders SET status = 'on_hold' WHERE id = %L$q$, pg_temp.id('SO1')), '23514', '[F4d]');
SELECT pg_temp.refuses_at('F4d2 SO1, executed, cancelled',
  format($q$UPDATE public.service_orders SET status = 'cancelled', cancellation_reason = 'x' WHERE id = %L$q$, pg_temp.id('SO1')), '23514', '[F4d]');
SELECT pg_temp.admits('F4 SO1 completed',
  format($q$UPDATE public.service_orders SET status = 'completed' WHERE id = %L$q$, pg_temp.id('SO1')));
SELECT pg_temp.refuses_at('F4c SO1 reopened',
  format($q$UPDATE public.service_orders SET status = 'in_progress' WHERE id = %L$q$, pg_temp.id('SO1')), '23514', '[F4c]');
SELECT pg_temp.refuses_at('F1n a visit to a completed order',
  pg_temp.visit('x', 'SO1', TIMESTAMPTZ '2026-04-11 10:00Z', 'SN-E2', 'L2', 'aborted', 'no_access', NULL, NULL, NULL, NULL), '23514', '[F1b]');
SELECT pg_temp.admits('F2g VX3: SO3 executed today, SN-E7 read at L5 (E7 is the meter there), a photo, under X2',
  pg_temp.visit('VX3', 'SO3', now(), 'SN-E7', 'L5', 'executed', NULL, 'X2', NULL, NULL, '{photo-3}'));
SELECT pg_temp.ok('F2h … a match: the order named no meter and E7 was the one deployed',
  (SELECT matched AND expected_meter_id = pg_temp.u('e7') FROM public.service_order_field_visits WHERE id = pg_temp.id('VX3')));
SELECT pg_temp.refuses_at('A5b a disconnection logged for C2 under C1''s execute decision (the customer is the key''s)',
  pg_temp.ev('x', '03', 'c2', 'disconnected', now(), 'X2'), '23503', 'dunning_events_decision_fkey');
SELECT pg_temp.refuses_at('F4d3 SO3, executed, cancelled',
  format($q$UPDATE public.service_orders SET status = 'cancelled', cancellation_reason = 'x' WHERE id = %L$q$, pg_temp.id('SO3')), '23514', '[F4d]');
SELECT pg_temp.admits('F4f other order types are as before: the meter test completed with no visit',
  format($q$UPDATE public.service_orders SET status = 'completed' WHERE id = %L$q$, pg_temp.id('SOX')));


-- ============================================================== H history, grants, tenancy, invariants
SELECT pg_temp.refuses_at('H1 T1''s session writes a decision for T2',
  pg_temp.dec('x', 'late_fee', 'c3', '05', NULL, NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x', 'a2'), '42501', 'row-level security');
SELECT pg_temp.refuses_at('H2 T1''s session writes a visit to T2''s order, which it cannot see (refused as row security, not "not found")',
  pg_temp.visit('x', 'SOT2', TIMESTAMPTZ '2026-04-10 11:00Z', 'SN-E3', 'L3', 'aborted', 'no_access', NULL, NULL, NULL, NULL, 'a2'), '42501', 'row-level security');
SELECT pg_temp.as_user('b2');
SELECT pg_temp.refuses_at('H3 T1''s supervisor writes an approval for T2 (refused as no supervisor of T2: 42501, reading nothing of T2''s)',
  pg_temp.appr('x', 'SO1', 'no_evidence', NULL, 'camera_failure', NULL, NULL, 'a2'), '42501', '[F3a]');
SELECT pg_temp.refuses_at('H4 the application edits a decision',
  format($q$UPDATE public.collections_decisions SET calculated_by = 'x' WHERE id = %L$q$, pg_temp.id('D3')), '42501', 'permission denied');
SELECT pg_temp.as_user('b3');
SELECT pg_temp.ok('H5 T2 sees none of T1''s decisions, visits or approvals',
  NOT EXISTS (SELECT 1 FROM public.collections_decisions) AND NOT EXISTS (SELECT 1 FROM public.service_order_field_visits)
  AND NOT EXISTS (SELECT 1 FROM public.service_order_field_approvals));
RESET ROLE;
SELECT pg_temp.refuses_at('H6 the owner edits a decision', format($q$UPDATE public.collections_decisions SET calculated_by = 'x' WHERE id = %L$q$, pg_temp.id('D3')), '23001', 'collections_decisions');
SELECT pg_temp.refuses_at('H7 the owner deletes a visit', format($q$DELETE FROM public.service_order_field_visits WHERE id = %L$q$, pg_temp.id('V1')), '23001', 'service_order_field_visits');
SELECT pg_temp.refuses_at('H8 the owner deletes an approval', format($q$DELETE FROM public.service_order_field_approvals WHERE id = %L$q$, pg_temp.id('AN')), '23001', 'service_order_field_approvals');
SELECT pg_temp.refuses_at('H9 a decision is never truncated, even with CASCADE', 'TRUNCATE public.collections_decisions CASCADE', '23001', 'collections_decisions');
SELECT pg_temp.admits('H10 tenant isolation holds over the new tables', $q$SELECT public.assert_tenant_isolation_invariants()$q$);
SELECT pg_temp.admits('H11 the retention invariants hold: no new table can be deleted from', $q$SELECT public.assert_no_hard_delete_invariants()$q$);
SELECT pg_temp.admits('H12 the core role invariants still hold', $q$SELECT public.assert_core_role_invariants()$q$);
SELECT pg_temp.ok('H13 the decision table''s comment says the core decides, and that unevaluable blocks',
  obj_description('public.collections_decisions'::regclass, 'pg_class') ~* 'core'
  AND obj_description('public.collections_conditions'::regclass, 'pg_class') ~* 'unevaluable');


-- ============================================================== R round 1's findings (r2)
-- Fixtures: bills 06 and 07 (C1 at L1), 08 (C1 at L1, to be voided), 09 (C2
-- at L2); b4 a platform administrator of T2, b5 T2's tenant_admin. Each check names the r2 plan's
-- item (application/wave3-build-2026-10-18/v5.4.2-26-r2-plan.md).
RESET ROLE;
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('06'), 'B26-I6', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('07'), 'B26-I7', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('08'), 'B26-I8', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('09'), 'B26-I9', pg_temp.u('c2'), pg_temp.u('d2'), true);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
VALUES (pg_temp.id('LG08'), pg_temp.u('a1'), pg_temp.u('c1'), DATE '2026-03-01', 'charge', 'B26-I8', 60.00, 'invoice', pg_temp.u('08'));
INSERT INTO public.users (id, tenant_id, display_name, email, role, is_active) VALUES
  (pg_temp.u('b4'), pg_temp.u('a2'), 'Tally staff', 'staff@bat26.test', 'platform_admin', true),
  (pg_temp.u('b5'), pg_temp.u('a2'), 'Sup2', 'sup2@bat26.test', 'tenant_admin', true);
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');

-- Item 1: an execution under another customer's decision (Opus B1, Codex B1).
SELECT pg_temp.admits('R1a SO2: C1''s disconnect at L4 under O2, and C1''s execute decision there is blocked (a medical hold)', concat_ws('; ',
  pg_temp.so('SO2', 'c1', 'd4', NULL, 'O2'),
  pg_temp.dec('XB1', 'disconnect_execute', 'c1', NULL, 'd4', NULL, pg_temp.today(), 'blocked', '{medical_hold}', NULL, 'medical_hold', NULL, NULL, 'xb1')));
SELECT pg_temp.admits('R1b L4 passes to C2, and C2''s execute decision there is eligible', concat_ws('; ',
  format($q$UPDATE public.service_locations SET customer_id = %L WHERE id = %L$q$, pg_temp.u('c2'), pg_temp.u('d4')),
  pg_temp.dec('XC2', 'disconnect_execute', 'c2', NULL, 'd4', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today(), NULL, 'xc2')));
SELECT pg_temp.refuses_at('R1c C1''s order executed under C2''s decision',
  pg_temp.visit('x', 'SO2', now(), 'SN-X', 'L4', 'executed', NULL, 'XC2', NULL, NULL, '{photo-r1}'), '23514', '[A5]');

-- Item 2: a location-wide block binds every meter there (Opus B2).
SELECT pg_temp.admits('R2a L6''s order decision turns blocked for the whole location (O8, a medical hold), and E8 gets an eligible one of its own (O9)', concat_ws('; ',
  pg_temp.dec('O8', 'disconnect_order', 'c1', NULL, 'd6', NULL, pg_temp.today(), 'blocked', '{medical_hold}', NULL, 'medical_hold', NULL, 'O6', 'o8'),
  pg_temp.dec('O9', 'disconnect_order', 'c1', NULL, 'd6', 'e8', pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, NULL, 'o9')));
SELECT pg_temp.refuses_at('R2b an order for E8 under O9 while the location is blocked',
  pg_temp.so('x', 'c1', 'd6', 'e8', 'O9'), '23514', '[A10]');
SELECT pg_temp.admits('R2c at L5 the location-wide decision O5 is eligible and E7''s turns blocked (O7b)',
  pg_temp.dec('O7b', 'disconnect_order', 'c1', NULL, 'd5', 'e7', pg_temp.today(), 'blocked', '{payment_pending}', NULL, 'payment_pending', NULL, 'O7', 'o7b'));
SELECT pg_temp.refuses_at('R2d an order for E7 under the location-wide O5',
  pg_temp.so('x', 'c1', 'd5', 'e7', 'O5'), '23514', '[A10]');
SELECT pg_temp.refuses_at('R2e an order naming no meter at L5 under O5 (it covers E7 too)',
  pg_temp.so('x', 'c1', 'd5', NULL, 'O5'), '23514', '[A10]');
SELECT pg_temp.admits('R2f the notice for bill 01 at L1: an eligible decision for E1 (NM1), then the location-wide D3 superseded blocked (D4, a dispute)', concat_ws('; ',
  pg_temp.dec('NM1', 'notice', 'c1', '01', 'd1', 'e1', DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-30', NULL, 'nm1'),
  pg_temp.dec('D4', 'notice', 'c1', '01', 'd1', NULL, DATE '2026-04-03', 'blocked', '{dispute}', NULL, 'dispute', NULL, 'D3', 'f4')));
SELECT pg_temp.refuses_at('R2g a shutoff notice under NM1 while the location-wide notice decision is blocked',
  pg_temp.ev('x', '01', 'c1', 'shutoff_notice_sent', TIMESTAMPTZ '2026-04-10 12:00Z', 'NM1'), '23514', '[A10]');

-- Item 4: the stage when one statement records several steps on a bill (Codex B2).
SELECT pg_temp.admits('R4a bill 06: a reminder and a payment plan in one INSERT',
  format($q$INSERT INTO public.dunning_events (id, tenant_id, invoice_id, customer_id, event_type, event_date) VALUES
              (%L, %L, %L, %L, 'reminder_sent', TIMESTAMPTZ '2026-04-01 12:00Z'),
              (%L, %L, %L, %L, 'payment_plan_created', TIMESTAMPTZ '2026-04-02 12:00Z')$q$,
         pg_temp.id('M1'), pg_temp.u('a1'), pg_temp.u('06'), pg_temp.u('c1'), pg_temp.id('M2'), pg_temp.u('a1'), pg_temp.u('06'), pg_temp.u('c1')));
SELECT pg_temp.ok('R4b … each step''s previous stage is the one before it, and the bill is at payment_plan',
  (SELECT array_agg(previous_stage || '>' || new_stage ORDER BY record_seq) FROM public.dunning_events WHERE invoice_id = pg_temp.u('06'))
    = ARRAY['current>reminder_sent', 'reminder_sent>payment_plan']
  AND (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('06')) = 'payment_plan');
SELECT pg_temp.admits('R4c bill 06: a write-off and a resolution in one INSERT … SELECT, inside a writable CTE',
  format($q$WITH w AS (INSERT INTO public.dunning_events (tenant_id, invoice_id, customer_id, event_type, event_date)
                       SELECT %L, %L, %L, t, TIMESTAMPTZ '2026-04-05 12:00Z' FROM unnest(ARRAY['written_off', 'resolved']) WITH ORDINALITY u(t, n) ORDER BY n
                       RETURNING 1) SELECT count(*) FROM w$q$, pg_temp.u('a1'), pg_temp.u('06'), pg_temp.u('c1')));
SELECT pg_temp.ok('R4d … the chain holds and the bill is at resolved',
  (SELECT array_agg(previous_stage || '>' || new_stage ORDER BY record_seq) FROM public.dunning_events WHERE invoice_id = pg_temp.u('06'))
    = ARRAY['current>reminder_sent', 'reminder_sent>payment_plan', 'payment_plan>written_off', 'written_off>resolved']
  AND (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('06')) = 'resolved');

-- Item 5: user links are the utility's (Opus B4, Fable S4, Codex S2).
SELECT pg_temp.as_user('b4');
SELECT pg_temp.refuses_at('R5a Tally staff approve T1''s order as themselves (a platform administrator, not T1''s Tally User)',
  pg_temp.appr('x', 'SO4', 'no_evidence', NULL, 'camera_failure', NULL), '42501', '[F3a]');
SELECT pg_temp.as_user('b5');
SELECT pg_temp.refuses_at('R5d T2''s supervisor approves T1''s order (refused as no supervisor of T1, before row security)',
  pg_temp.appr('x', 'SO4', 'no_evidence', NULL, 'camera_failure', NULL), '42501', '[F3a]');
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('R5b an operator of T1 approves', pg_temp.appr('x', 'SO4', 'no_evidence', NULL, 'camera_failure', NULL), '42501', '[F3a]');
RESET ROLE;
SELECT pg_temp.as_user('b3');
SELECT pg_temp.refuses_at('R5c a T1 decision stamped with T2''s user (the owner, past row security)',
  pg_temp.dec('x', 'late_fee', 'c1', '06', NULL, NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'x'), '23503', 'collections_decisions_created_by_fkey');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');

-- Items 6 and 15: a monthly late fee moves no stage back; a log line needs a standing charge.
SELECT pg_temp.admits('R6a bill 07: April''s late fee (LA1, its charge, its log)', concat_ws('; ',
  pg_temp.dec('LA1', 'late_fee', 'c1', '07', NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'la1'),
  pg_temp.chg('CA1', 'c1', '07', DATE '2026-04-01', 'LA1'),
  pg_temp.ev('LG1', '07', 'c1', 'late_fee_applied', TIMESTAMPTZ '2026-04-01 12:00Z', 'LA1')));
SELECT pg_temp.admits('R6b a shutoff notice on bill 07 moves it on', concat_ws('; ',
  pg_temp.dec('NA1', 'notice', 'c1', '07', 'd1', NULL, DATE '2026-04-10', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'na1'),
  pg_temp.ev('NG1', '07', 'c1', 'shutoff_notice_sent', TIMESTAMPTZ '2026-04-10 12:00Z', 'NA1')));
SELECT pg_temp.admits('R6c May''s late fee (LA2), its charge voided before it is logged', concat_ws('; ',
  pg_temp.dec('LA2', 'late_fee', 'c1', '07', NULL, NULL, DATE '2026-05-01', 'eligible', NULL, NULL, NULL, DATE '2026-05-05', 'LA1', 'la2'),
  pg_temp.chg('CA2', 'c1', '07', DATE '2026-05-01', 'LA2'),
  format($q$UPDATE public.adhoc_charges SET status = 'void', void_reason = 'keyed twice' WHERE id = %L$q$, pg_temp.id('CA2'))));
SELECT pg_temp.refuses_at('R15 a late fee logged whose only charge is void',
  pg_temp.ev('x', '07', 'c1', 'late_fee_applied', TIMESTAMPTZ '2026-05-01 12:00Z', 'LA2'), '23514', '[A8]');
SELECT pg_temp.admits('R6d June''s late fee (LA3), charged and logged, and a reminder after it', concat_ws('; ',
  pg_temp.dec('LA3', 'late_fee', 'c1', '07', NULL, NULL, DATE '2026-06-01', 'eligible', NULL, NULL, NULL, DATE '2026-06-05', 'LA2', 'la3'),
  pg_temp.chg('CA3', 'c1', '07', DATE '2026-06-01', 'LA3'),
  pg_temp.ev('LG3', '07', 'c1', 'late_fee_applied', TIMESTAMPTZ '2026-06-01 12:00Z', 'LA3'),
  pg_temp.ev('RG3', '07', 'c1', 'reminder_sent', TIMESTAMPTZ '2026-06-02 12:00Z', NULL)));
SELECT pg_temp.ok('R6e bill 07 carries two standing late fees and stays at shutoff_warning: the repeat fee and the reminder moved nothing back',
  (SELECT count(*) FROM public.adhoc_charges WHERE triggered_by_invoice_id = pg_temp.u('07') AND charge_type = 'late_fee' AND status <> 'void') = 2
  AND (SELECT array_agg(previous_stage || '>' || new_stage ORDER BY record_seq) FROM public.dunning_events WHERE invoice_id = pg_temp.u('07'))
      = ARRAY['current>late_fee_assessed', 'late_fee_assessed>shutoff_warning', 'shutoff_warning>shutoff_warning', 'shutoff_warning>shutoff_warning']
  AND (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('07')) = 'shutoff_warning');
SELECT pg_temp.admits('R6f a gated step reopens a resolved bill: bill 02 (resolved; the reminder left it) takes a late fee', concat_ws('; ',
  pg_temp.dec('LB1', 'late_fee', 'c1', '02', NULL, NULL, DATE '2026-04-08', 'eligible', NULL, NULL, NULL, DATE '2026-04-10', NULL, 'lb1'),
  pg_temp.chg('CB1', 'c1', '02', DATE '2026-04-08', 'LB1'),
  pg_temp.ev('LGB', '02', 'c1', 'late_fee_applied', TIMESTAMPTZ '2026-04-08 12:00Z', 'LB1')));
SELECT pg_temp.ok('R6g … bill 02 is at late_fee_assessed', (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('02')) = 'late_fee_assessed');

-- Item 7: a late fee under any name is gated (Opus S2).
SELECT pg_temp.refuses_at('R7a a penalty charge with no decision', pg_temp.chg('x', 'c1', '07', DATE '2026-06-01', NULL, 'penalty'), '23514', '[A1]');
SELECT pg_temp.refuses_at('R7b a late-fee line on a bill naming no charge',
  format($q$INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, regulatory_class)
            VALUES (%L, %L, 1, 'gas', 'late_fee', 'Late fee', 5.00, 'regulated')$q$, pg_temp.u('a1'), pg_temp.u('04')), '23514', '[A1]');
SELECT pg_temp.refuses_at('R7c a penalty line naming a charge that is not a gated late fee',
  format($q$INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, regulatory_class, adhoc_charge_id)
            VALUES (%L, %L, 1, 'gas', 'penalty', 'Penalty', 5.00, 'regulated', %L)$q$, pg_temp.u('a1'), pg_temp.u('04'), pg_temp.id('misc')), '23514', '[A1]');
SELECT pg_temp.admits('R7d the late-fee line billing CA3, a gated charge',
  format($q$INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, regulatory_class, adhoc_charge_id)
            VALUES (%L, %L, 1, 'gas', 'late_fee', 'Late fee', 5.00, 'regulated', %L)$q$, pg_temp.u('a1'), pg_temp.u('04'), pg_temp.id('CA3')));
SELECT pg_temp.refuses_at('R7e a late fee turned into another kind of charge',
  format($q$UPDATE public.adhoc_charges SET charge_type = 'miscellaneous' WHERE id = %L$q$, pg_temp.id('CA3')), '23514', '[A9]');

-- Items 8, 9, 13: an execution's approvals, its date and what it captured.
SELECT pg_temp.refuses_at('R8a a matched execution with evidence naming SO3''s no-evidence approval (not needed)',
  pg_temp.visit('x', 'SO4', now(), 'SN-E2', 'L2', 'executed', NULL, 'X3', NULL, 'AX', '{photo-r8}'), '23514', '[F3e]');
SELECT pg_temp.refuses_at('R8b a matched execution naming a mismatch approval',
  pg_temp.visit('x', 'SO4', now(), 'SN-E2', 'L2', 'executed', NULL, 'X3', 'AM', NULL, '{photo-r8}'), '23514', '[F3e]');
SELECT pg_temp.refuses_at('R9a an execution a second before its order and decision were recorded',
  pg_temp.visit('x', 'SO4', now() - interval '1 second', 'SN-E2', 'L2', 'executed', NULL, 'X3', NULL, NULL, '{photo-r9}'), '23514', '[F2f]');
SELECT pg_temp.refuses_at('R9b an execution a second in the future',
  pg_temp.visit('x', 'SO4', now() + interval '1 second', 'SN-E2', 'L2', 'executed', NULL, 'X3', NULL, NULL, '{photo-r9}'), '23514', '[F2f]');
SELECT pg_temp.refuses_at('R13 an execution capturing a blank serial',
  pg_temp.visit('x', 'SO4', now(), ' ', 'L2', 'executed', NULL, 'X3', NULL, NULL, '{photo-r13}'), '23514', '[F2e]');

-- Item 14: one disconnection, logged on each bill of its customer.
SELECT pg_temp.admits('R14a the disconnection under X1 logged on C2''s bill 09 too',
  pg_temp.ev('DE9', '09', 'c2', 'disconnected', now(), 'X1'));
SELECT pg_temp.refuses_at('R14b … once',
  pg_temp.ev('x', '09', 'c2', 'disconnected', now(), 'X1'), '23505', 'dunning_events_one_per_decision');

-- Item 12: a void bill.
SELECT pg_temp.admits('R12a an eligible late-fee decision for bill 08 (LV1), then bill 08 voided', concat_ws('; ',
  pg_temp.dec('LV1', 'late_fee', 'c1', '08', NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-30', NULL, 'lv1'),
  format($q$SELECT public.void_invoice(%L, %L, 'wrong_rate', 'battery-26 R12', true)$q$, pg_temp.u('08'), pg_temp.u('b1'))));
SELECT pg_temp.refuses_at('R12b a late fee on the void bill under LV1',
  pg_temp.chg('x', 'c1', '08', DATE '2026-04-02', 'LV1'), '23514', '[A11]');
SELECT pg_temp.refuses_at('R12c a new decision about the void bill',
  pg_temp.dec('x', 'late_fee', 'c1', '08', NULL, NULL, DATE '2026-04-02', 'eligible', NULL, NULL, NULL, DATE '2026-04-30', 'LV1', 'x'), '23514', '[C3b]');

-- Item 10: a replica-mode load recomputes do_not_disconnect (Opus S4).
RESET ROLE;
SET LOCAL session_replication_role = replica;
INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, status)
VALUES (pg_temp.id('EN2'), pg_temp.u('a1'), pg_temp.u('c1'), 'military_deployment_scra', DATE '2026-04-01', 'active');
SET LOCAL session_replication_role = origin;
SELECT pg_temp.ok('R10 a protective enrollment loaded in replica mode protects its customer',
  (SELECT do_not_disconnect FROM public.customers WHERE id = pg_temp.u('c1')));

-- ============================================================== S round 2's findings (r3)
-- Each check names the r3 plan's item (v5.4.2-26-r3-plan.md). Fixtures:
-- locations d7 (C1, meter f7), d8 (C1, meter f8), d9 (C1: f1 until April 1,
-- f2 since), da (C1, meter fa), db (C1, meter fb); draft bill 0a (C1 at L1);
-- issued bill 0b (C1 at L1).
RESET ROLE;
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES
  (pg_temp.u('d7'), pg_temp.u('a1'), pg_temp.u('c1'), 'L7', '7 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d8'), pg_temp.u('a1'), pg_temp.u('c1'), 'L8', '8 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('d9'), pg_temp.u('a1'), pg_temp.u('c1'), 'L9', '9 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('da'), pg_temp.u('a1'), pg_temp.u('c1'), 'LA', '10 Main', 'Brenham', 'TX', '77833'),
  (pg_temp.u('db'), pg_temp.u('a1'), pg_temp.u('c1'), 'LB', '11 Main', 'Brenham', 'TX', '77833');
INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES
  (pg_temp.u('f7'), pg_temp.u('a1'), 'B26-MF7', 'SN-F7', pg_temp.u('d7'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('f8'), pg_temp.u('a1'), 'B26-MF8', 'SN-F8', pg_temp.u('d8'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('f1'), pg_temp.u('a1'), 'B26-MF1', 'SN-F1', pg_temp.u('d9'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('fa'), pg_temp.u('a1'), 'B26-MFA', 'SN-FA', pg_temp.u('da'), 'gas', DATE '2020-01-01'),
  (pg_temp.u('fb'), pg_temp.u('a1'), 'B26-MFB', 'SN-FB', pg_temp.u('db'), 'gas', DATE '2020-01-01');
UPDATE public.meter_deployments SET removal_date = DATE '2026-04-01', removal_reason = 'upgrade_size' WHERE meter_id = pg_temp.u('f1');
INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES
  (pg_temp.u('f2'), pg_temp.u('a1'), 'B26-MF2', 'SN-F2', pg_temp.u('d9'), 'gas', DATE '2026-04-01');
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('0b'), 'B26-IB', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('0a'), 'B26-IA', pg_temp.u('c1'), pg_temp.u('d1'), false);
-- dec_at(): a decision with the owner's recorded time (a history load keeps it).
CREATE FUNCTION pg_temp.dec_at(p_sql text, p_at timestamptz) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE replace(replace(p_sql, 'supersedes_id, inputs,', 'supersedes_id, created_at, inputs,'),
                  $r$, '{"bat26": true}',$r$, format($r$, %L, '{"bat26": true}',$r$, p_at));
END $$;

-- Item 1: an execution is judged as of its arrival (Opus B1).
SELECT pg_temp.dec_at(pg_temp.dec('X4', 'disconnect_execute', 'c2', NULL, 'd2', NULL, pg_temp.today(), 'blocked', '{payment_pending}', NULL, 'payment_pending', NULL, 'X3', 'x4'),
                      now() + interval '1 second');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('S1a the crew executed SO4 under X3; the core blocked it a second later (X4); the late sync citing X3 is recorded',
  pg_temp.visit('VS1', 'SO4', now(), 'SN-E2', 'L2', 'executed', NULL, 'X3', NULL, NULL, '{photo-s1}'));
SELECT pg_temp.refuses_at('S1b … a successor recorded at the arrival or before it still supersedes (X1, superseded by X3 in this transaction)',
  pg_temp.visit('x', 'SO4', now(), 'SN-E2', 'L2', 'executed', NULL, 'X1', NULL, NULL, '{photo-s1}'), '23514', '[A4]');

-- Item 2: the premises are still the order's customer's (Opus B2).
SELECT pg_temp.admits('S2a C1''s order, order decision and execute decision at L7', concat_ws('; ',
  pg_temp.dec('OD7', 'disconnect_order', 'c1', NULL, 'd7', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, NULL, 'od7'),
  pg_temp.so('SO7', 'c1', 'd7', 'f7', 'OD7'),
  pg_temp.dec('XD7', 'disconnect_execute', 'c1', NULL, 'd7', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today(), NULL, 'xd7'),
  format($q$UPDATE public.service_locations SET customer_id = %L WHERE id = %L$q$, pg_temp.u('c2'), pg_temp.u('d7'))));
SELECT pg_temp.refuses_at('S2b C1''s order executed at L7 after L7 passed to C2, under C1''s own decisions',
  pg_temp.visit('x', 'SO7', now(), 'SN-F7', 'L7', 'executed', NULL, 'XD7', NULL, NULL, '{photo-s2}'), '23514', '[F2g]');

-- Items 5 and 8: the order's decision turns blocked; the order's recorded time is the database's.
SELECT pg_temp.admits('S5a C1''s order at L8, its recorded time given as 2020 (the caller''s)', concat_ws('; ',
  pg_temp.dec('OD8', 'disconnect_order', 'c1', NULL, 'd8', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, NULL, 'od8'),
  format($q$INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, status, description, customer_id, location_id, meter_id, collections_decision_id, created_at)
            VALUES (%L, %L, 'B26-SO8', 'disconnect', 'open', 'bat26 order', %L, %L, %L, %L, TIMESTAMPTZ '2020-01-01 00:00Z')$q$,
         pg_temp.id('SO8'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('d8'), pg_temp.u('f8'), pg_temp.id('OD8'))));
SELECT pg_temp.ok('S8a … the database recorded it now, not 2020', (SELECT created_at = now() FROM public.service_orders WHERE id = pg_temp.id('SO8')));
SELECT pg_temp.refuses_at('S8b the order''s recorded time moved back',
  format($q$UPDATE public.service_orders SET created_at = TIMESTAMPTZ '2020-01-01 00:00Z' WHERE id = %L$q$, pg_temp.id('SO8')), '23514', '[F4a]');
SELECT pg_temp.admits('S5b the order decision turns blocked (a medical hold), and a fresh execute decision is eligible', concat_ws('; ',
  pg_temp.dec('OD8b', 'disconnect_order', 'c1', NULL, 'd8', NULL, pg_temp.today(), 'blocked', '{medical_hold}', NULL, 'medical_hold', NULL, 'OD8', 'od8b'),
  pg_temp.dec('XD8', 'disconnect_execute', 'c1', NULL, 'd8', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today(), NULL, 'xd8')));
SELECT pg_temp.refuses_at('S5c SO8 executed while its order decision is blocked',
  pg_temp.visit('x', 'SO8', now(), 'SN-F8', 'L8', 'executed', NULL, 'XD8', NULL, NULL, '{photo-s5}'), '23514', '[F2h]');
RESET ROLE;
-- Each bound of an execution's date alone (owner fixtures keep their recorded times).
SELECT pg_temp.dec_at(pg_temp.dec('ODA', 'disconnect_order', 'c1', NULL, 'da', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, NULL, 'oda'), now() - interval '1 hour');
SELECT pg_temp.dec_at(pg_temp.dec('XDA', 'disconnect_execute', 'c1', NULL, 'da', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today(), NULL, 'xda'), now() - interval '1 hour');
INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, status, description, customer_id, location_id, meter_id, collections_decision_id)
VALUES (pg_temp.id('SOA'), pg_temp.u('a1'), 'B26-SOA', 'disconnect', 'open', 'bat26 order', pg_temp.u('c1'), pg_temp.u('da'), pg_temp.u('fa'), pg_temp.id('ODA'));
SELECT pg_temp.dec_at(pg_temp.dec('ODB', 'disconnect_order', 'c1', NULL, 'db', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, NULL, 'odb'), now() - interval '1 hour');
SELECT pg_temp.dec_at(pg_temp.dec('XDB', 'disconnect_execute', 'c1', NULL, 'db', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today(), NULL, 'xdb'), now());
INSERT INTO public.service_orders (id, tenant_id, order_number, order_type, status, description, customer_id, location_id, meter_id, collections_decision_id, created_at)
VALUES (pg_temp.id('SOB'), pg_temp.u('a1'), 'B26-SOB', 'disconnect', 'open', 'bat26 order', pg_temp.u('c1'), pg_temp.u('db'), pg_temp.u('fb'), pg_temp.id('ODB'), now() - interval '1 hour');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('S8c an arrival after its decision was recorded but before its order was',
  pg_temp.visit('x', 'SOA', now() - interval '1 second', 'SN-FA', 'LA', 'executed', NULL, 'XDA', NULL, NULL, '{photo-s8}'), '23514', '[F2f]');
SELECT pg_temp.refuses_at('S8d an arrival after its order was recorded but before its decision was',
  pg_temp.visit('x', 'SOB', now() - interval '1 second', 'SN-FB', 'LB', 'executed', NULL, 'XDB', NULL, NULL, '{photo-s8}'), '23514', '[F2f]');

-- Item 6: a removed meter's block binds nothing (Opus S3, Fable S2).
SELECT pg_temp.admits('S6a F1 at L9 blocked in March (it came out April 1); the location-wide order decision eligible today', concat_ws('; ',
  pg_temp.dec('OF1', 'disconnect_order', 'c1', NULL, 'd9', 'f1', DATE '2026-03-30', 'blocked', '{medical_hold}', NULL, 'medical_hold', NULL, NULL, 'of1'),
  pg_temp.dec('OD9', 'disconnect_order', 'c1', NULL, 'd9', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, NULL, 'od9')));
SELECT pg_temp.admits('S6b an order at L9 naming no meter: the removed meter''s block does not bind it', pg_temp.so('SO9', 'c1', 'd9', NULL, 'OD9'));
SELECT pg_temp.admits('S6c F2, the meter there now, turns blocked', pg_temp.dec('OF2', 'disconnect_order', 'c1', NULL, 'd9', 'f2', pg_temp.today(), 'blocked', '{payment_pending}', NULL, 'payment_pending', NULL, NULL, 'of2'));
SELECT pg_temp.refuses_at('S6d … and its block binds an order naming no meter', pg_temp.so('x', 'c1', 'd9', NULL, 'OD9'), '23514', '[A10]');

-- Item 3: a late-fee line bills a standing charge, at its amount, once (Fable B1).
SELECT pg_temp.admits('S3 a late fee on bill 0b (LC1, its $5 charge CC1), not yet billed', concat_ws('; ',
  pg_temp.dec('LC1', 'late_fee', 'c1', '0b', NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'lc1'),
  pg_temp.chg('CC1', 'c1', '0b', DATE '2026-04-01', 'LC1')));
SELECT pg_temp.refuses_at('S3a a line billing CC1 ($5) at $500',
  format($q$INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, regulatory_class, adhoc_charge_id)
            VALUES (%L, %L, 1, 'gas', 'penalty', 'Penalty', 500.00, 'regulated', %L)$q$, pg_temp.u('a1'), pg_temp.u('0a'), pg_temp.id('CC1')), '23514', '[A12]');
SELECT pg_temp.refuses_at('S3b a second line billing CA3, already billed on bill 04',
  format($q$INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, regulatory_class, adhoc_charge_id)
            VALUES (%L, %L, 1, 'gas', 'late_fee', 'Late fee', 5.00, 'regulated', %L)$q$, pg_temp.u('a1'), pg_temp.u('0a'), pg_temp.id('CA3')), '23514', '[A12]');
SELECT pg_temp.refuses_at('S3c a line billing CA2, which is void',
  format($q$INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, regulatory_class, adhoc_charge_id)
            VALUES (%L, %L, 1, 'gas', 'late_fee', 'Late fee', 5.00, 'regulated', %L)$q$, pg_temp.u('a1'), pg_temp.u('0a'), pg_temp.id('CA2')), '23514', '[A12]');
SELECT pg_temp.refuses_at('S3d CA3''s line raised to $500 afterwards',
  format($q$UPDATE public.invoice_line_items SET amount = 500.00 WHERE adhoc_charge_id = %L$q$, pg_temp.id('CA3')), '23514', '[A12]');

-- Item 4: a late fee on the ledger posts a standing gated charge, once (Opus S1).
SELECT pg_temp.refuses_at('S4a a late fee on the ledger with no charge',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type)
            VALUES (%L, %L, DATE '2026-06-01', 'late_fee', 'late fee', 25.00, 'manual')$q$, pg_temp.u('a1'), pg_temp.u('c1')), '23514', '[A13]');
SELECT pg_temp.refuses_at('S4b … posting CC1 (not billed) at $1 (under its amount: only the amount check refuses it)',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
            VALUES (%L, %L, DATE '2026-06-01', 'late_fee', 'late fee', 1.00, 'adhoc_charge', %L)$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CC1')), '23514', '[A13]');
SELECT pg_temp.admits('S4c … posting CC1 at its $5',
  format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
            VALUES (%L, %L, %L, DATE '2026-06-01', 'late_fee', 'late fee', 5.00, 'adhoc_charge', %L)$q$, pg_temp.id('LP3'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CC1')));
SELECT pg_temp.refuses_at('S4d … and again',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
            VALUES (%L, %L, DATE '2026-06-02', 'late_fee', 'late fee', 5.00, 'adhoc_charge', %L)$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CC1')), '23514', '[A13]');
SELECT pg_temp.refuses_at('S4e … posting CA2, which is void',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
            VALUES (%L, %L, DATE '2026-06-02', 'late_fee', 'late fee', 5.00, 'adhoc_charge', %L)$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CA2')), '23514', '[A13]');
SELECT pg_temp.refuses_at('S4f a late fee row that names an entry (r4: the ledger''s own CHECK; a late fee is undone by a reversal-type row)',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason)
            VALUES (%L, %L, DATE '2026-06-02', 'late_fee', 'undo', -5.00, %L, 'keyed twice')$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('LP3')), '23514', 'account_ledger_reversal_types_only_check');

-- Item 7: a closed bill reopens only on a gated step; a plan resumes on any (Opus S4, Fable N2).
SELECT pg_temp.admits('S7a bill 06 (resolved) takes a reminder, and stays resolved',
  pg_temp.ev('x7a', '06', 'c1', 'reminder_sent', TIMESTAMPTZ '2026-04-09 12:00Z', NULL));
SELECT pg_temp.ok('S7b … bill 06 is at resolved', (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('06')) = 'resolved');
SELECT pg_temp.admits('S7c bill 0b: a payment plan, then a reminder (collections resume)', concat_ws('; ',
  pg_temp.ev('x7c', '0b', 'c1', 'payment_plan_created', TIMESTAMPTZ '2026-04-01 12:00Z', NULL),
  pg_temp.ev('x7d', '0b', 'c1', 'reminder_sent', TIMESTAMPTZ '2026-04-09 12:00Z', NULL)));
SELECT pg_temp.ok('S7d … bill 0b is at reminder_sent', (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('0b')) = 'reminder_sent');

-- Note: a step on a void bill.
SELECT pg_temp.refuses_at('S12 a reminder on void bill 08', pg_temp.ev('x', '08', 'c1', 'reminder_sent', TIMESTAMPTZ '2026-04-09 12:00Z', NULL), '23514', '[E2c]');

-- ============================================================== T round 3's findings (r4)
-- Each check names the r4 plan's item (v5.4.2-26-r4-plan.md). Fixtures:
-- issued bills 0c, 0d, 0e, 0f (C1 at L1), each with an eligible late-fee
-- decision (LC2..LC5) and its $5 charge (CC2..CC5); draft bill 1a (C1 at L1)
-- for a line that is voided with its bill; issued bills 1b, 1c (C2 at L2);
-- location dc (C1, meter fc) for an order decision blocked after the arrival.
RESET ROLE;
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('0c'), 'B26-IC', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('0d'), 'B26-ID', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('0e'), 'B26-IE', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('0f'), 'B26-IF', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('1a'), 'B26-II', pg_temp.u('c1'), pg_temp.u('d1'), false);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('1b'), 'B26-IG', pg_temp.u('c2'), pg_temp.u('d2'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('1c'), 'B26-IH', pg_temp.u('c2'), pg_temp.u('d2'), true);
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES
  (pg_temp.u('dc'), pg_temp.u('a1'), pg_temp.u('c1'), 'LC', '12 Main', 'Brenham', 'TX', '77833');
INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES
  (pg_temp.u('fc'), pg_temp.u('a1'), 'B26-MFC', 'SN-FC', pg_temp.u('dc'), 'gas', DATE '2020-01-01');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('T0 four late fees, each on its own bill: decisions LC2..LC5 and their $5 charges CC2..CC5', concat_ws('; ',
  pg_temp.dec('LC2', 'late_fee', 'c1', '0c', NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'lc2'),
  pg_temp.chg('CC2', 'c1', '0c', DATE '2026-04-01', 'LC2'),
  pg_temp.dec('LC3', 'late_fee', 'c1', '0d', NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'lc3'),
  pg_temp.chg('CC3', 'c1', '0d', DATE '2026-04-01', 'LC3'),
  pg_temp.dec('LC4', 'late_fee', 'c1', '0e', NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'lc4'),
  pg_temp.chg('CC4', 'c1', '0e', DATE '2026-04-01', 'LC4'),
  pg_temp.dec('LC5', 'late_fee', 'c1', '0f', NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'lc5'),
  pg_temp.chg('CC5', 'c1', '0f', DATE '2026-04-01', 'LC5')));
RESET ROLE;
-- post(), undo(): a late-fee posting of a charge, and a row that reverses an entry, as SQL.
CREATE FUNCTION pg_temp.post(p_name text, p_charge text, p_amount numeric) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
                   VALUES (%L, %L, %L, DATE '2026-06-05', 'late_fee', 'late fee', %s, 'adhoc_charge', %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.u('c1'), p_amount, pg_temp.id(p_charge))
$$;
CREATE FUNCTION pg_temp.undo(p_name text, p_of text, p_amount numeric, p_type text DEFAULT 'adjustment') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason)
                   VALUES (%L, %L, %L, DATE '2026-06-05', %L, 'correction', %s, %L, 'correction')$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.u('c1'), p_type, p_amount, pg_temp.id(p_of))
$$;
-- line(): a late-fee line billing a charge, as SQL.
CREATE FUNCTION pg_temp.line(p_invoice text, p_charge text, p_order int) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, regulatory_class, adhoc_charge_id)
                   VALUES (%L, %L, %s, 'gas', 'late_fee', 'Late fee', 5.00, 'regulated', %L)$q$, pg_temp.u('a1'), pg_temp.u(p_invoice), p_order, pg_temp.id(p_charge))
$$;
DO $$
BEGIN
  EXECUTE 'GRANT EXECUTE ON FUNCTION pg_temp.post(text, text, numeric), pg_temp.undo(text, text, numeric, text), pg_temp.line(text, text, int) TO tally_app';
END $$;
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');

-- Item 2: a charge's net on the ledger never exceeds its amount (Codex B1, Opus B1c, Fable S1).
SELECT pg_temp.admits('T1a CC2 posted at its $5 (LP2)', pg_temp.post('LP2', 'CC2', 5.00));
SELECT pg_temp.admits('T1b … one cent of it taken back', pg_temp.undo('LU2a', 'LP2', -0.01));
SELECT pg_temp.refuses_at('T1c … CC2 posted again in full while $4.99 of it stands', pg_temp.post('x', 'CC2', 5.00), '23514', '[A13]');
SELECT pg_temp.admits('T1d … the rest of it taken back', pg_temp.undo('LU2b', 'LP2', -4.99));
SELECT pg_temp.ok('T1e … nothing of LP2 stands', public.ledger_entry_remaining(pg_temp.id('LP2')) = 0);
SELECT pg_temp.admits('T1f … and CC2 is posted again (a repost after a full reversal)', pg_temp.post('LP2b', 'CC2', 5.00));
SELECT pg_temp.refuses_at('T1g … restoring the reversal under LP2 while the repost stands', pg_temp.undo('x', 'LU2b', 4.99), '23514', '[A13]');
SELECT pg_temp.admits('T1h … taking back the repost in full, then restoring the $4.99 reversal', concat_ws('; ',
  pg_temp.undo('LU2c', 'LP2b', -5.00), pg_temp.undo('LU2d', 'LU2b', 4.99)));
SELECT pg_temp.ok('T1i … CC2''s net on the ledger is $4.99 (the one cent stays taken back)',
  (SELECT sum(public.ledger_entry_remaining(l.id)) FROM public.account_ledger l
    WHERE l.transaction_type = 'late_fee' AND l.reference_type = 'adhoc_charge' AND l.reference_id = pg_temp.id('CC2')) = 4.99
  AND public.collections_late_fee_net(pg_temp.id('CC2')) = 4.99);

-- Item 3: a charge reaches the account by one route (Fable S2; settled by rule).
SELECT pg_temp.admits('T3a CC3 billed as a line on draft bill 0a', pg_temp.line('0a', 'CC3', 5));
SELECT pg_temp.refuses_at('T3b … and then posted to the ledger as its own late fee', pg_temp.post('x', 'CC3', 5.00), '23514', '[A14]');
SELECT pg_temp.admits('T3c CC4 posted to the ledger (LP4)', pg_temp.post('LP4', 'CC4', 5.00));
SELECT pg_temp.refuses_at('T3d … and then billed as a line', pg_temp.line('0a', 'CC4', 6), '23514', '[A14]');
SELECT pg_temp.admits('T3e … once LP4 is taken back in full, CC4 may be billed', concat_ws('; ', pg_temp.undo('LU4', 'LP4', -5.00), pg_temp.line('0a', 'CC4', 6)));
-- A charge billed again after its bill is voided (Fable S4).
SELECT pg_temp.admits('T3f CC5 billed on draft bill 1a', pg_temp.line('1a', 'CC5', 5));
RESET ROLE;
SELECT pg_temp.snap(pg_temp.u('1a'), DATE '2026-02-28', now());
UPDATE public.invoices SET status = 'pending' WHERE id = pg_temp.u('1a');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
VALUES (pg_temp.id('LG1a'), pg_temp.u('a1'), pg_temp.u('c1'), DATE '2026-03-01', 'charge', 'B26-II', 65.00, 'invoice', pg_temp.u('1a'));
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('T3g … and not on another bill while 1a stands', pg_temp.line('0a', 'CC5', 7), '23514', '[A12]');
SELECT pg_temp.admits('T3h … bill 1a voided', format($q$SELECT public.void_invoice(%L, %L, 'wrong_rate', 'battery-26 T3', true)$q$, pg_temp.u('1a'), pg_temp.u('b1')));
SELECT pg_temp.admits('T3i … and CC5 billed on the corrected bill', pg_temp.line('0a', 'CC5', 7));

-- Item 4: a closed bill reopens only on a step whose decision names it (Opus S2, Fable N4; settled by rule).
SELECT pg_temp.admits('T4a C2''s bill 1b written off', pg_temp.ev('x4a', '1b', 'c2', 'written_off', TIMESTAMPTZ '2026-04-09 12:00Z', NULL));
SELECT pg_temp.admits('T4b … the disconnection under X1 (at L2, naming no bill) logged on it', pg_temp.ev('x4b', '1b', 'c2', 'disconnected', now(), 'X1'));
SELECT pg_temp.ok('T4c … bill 1b stays written off', (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('1b')) = 'written_off');
SELECT pg_temp.admits('T4d … a shutoff notice decided for bill 1b itself, sent', concat_ws('; ',
  pg_temp.dec('NG0', 'notice', 'c2', '1b', 'd2', NULL, DATE '2026-04-10', 'eligible', NULL, NULL, NULL, DATE '2026-04-20', NULL, 'ng0'),
  pg_temp.ev('x4d', '1b', 'c2', 'shutoff_notice_sent', TIMESTAMPTZ '2026-04-10 12:00Z', 'NG0')));
SELECT pg_temp.ok('T4e … reopens it (its own decision)', (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('1b')) = 'shutoff_warning');
SELECT pg_temp.admits('T4f C2''s bill 1c on a payment plan, then the disconnection logged on it', concat_ws('; ',
  pg_temp.ev('x4f', '1c', 'c2', 'payment_plan_created', TIMESTAMPTZ '2026-04-01 12:00Z', NULL),
  pg_temp.ev('x4g', '1c', 'c2', 'disconnected', now(), 'X1')));
SELECT pg_temp.ok('T4g … a plan resumes on any step: 1c is at disconnected', (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('1c')) = 'disconnected');

-- Notes: a block recorded after the arrival is recorded on the visit (Fable N1, R8);
-- the order's block recorded after the arrival does not stop a late sync [F2h] (Fable S4).
SELECT pg_temp.ok('T6a S1a''s execution (VS1) records X4, the block recorded after its arrival',
  (SELECT later_blocks FROM public.service_order_field_visits WHERE id = pg_temp.id('VS1')) LIKE '%' || pg_temp.id('X4') || '%');
SELECT pg_temp.ok('T6b an execution with no later block records none (VX3)',
  (SELECT later_blocks FROM public.service_order_field_visits WHERE id = pg_temp.id('VX3')) IS NULL);
SELECT pg_temp.admits('T8a C1''s order, order decision and execute decision at LC', concat_ws('; ',
  pg_temp.dec('ODC', 'disconnect_order', 'c1', NULL, 'dc', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, NULL, 'odc'),
  pg_temp.so('SOC', 'c1', 'dc', 'fc', 'ODC'),
  pg_temp.dec('XDC', 'disconnect_execute', 'c1', NULL, 'dc', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today(), NULL, 'xdc')));
RESET ROLE;
SELECT pg_temp.dec_at(pg_temp.dec('ODCb', 'disconnect_order', 'c1', NULL, 'dc', NULL, pg_temp.today(), 'blocked', '{medical_hold}', NULL, 'medical_hold', NULL, 'ODC', 'odcb'),
                      now() + interval '1 second');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('T8b the crew executed SOC; its order decision was blocked a second later; the late sync is recorded',
  pg_temp.visit('VSC', 'SOC', now(), 'SN-FC', 'LC', 'executed', NULL, 'XDC', NULL, NULL, '{photo-t8}'));
SELECT pg_temp.ok('T8c … and records the order''s block', (SELECT later_blocks FROM public.service_order_field_visits WHERE id = pg_temp.id('VSC')) LIKE '%' || pg_temp.id('ODCb') || '%');

-- ============================================================== U round 4's findings (r5)
-- Each check names the r5 plan's item (v5.4.2-26-r5-plan.md). Fixtures:
-- issued bills 2a..2e (C1 at L1), each with an eligible late-fee decision
-- (LD1..LD5) and its $5 charge (CD1..CD5); 2f (no decision); draft bill 30
-- (C1 at L1); issued bill 31 of C2 at L2.
RESET ROLE;
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('2a'), 'B26-JA', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('2b'), 'B26-JB', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('2c'), 'B26-JC', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('2d'), 'B26-JD', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('2e'), 'B26-JE', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('2f'), 'B26-JF', pg_temp.u('c1'), pg_temp.u('d1'), true);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('30'), 'B26-JG', pg_temp.u('c1'), pg_temp.u('d1'), false);
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u('31'), 'B26-JH', pg_temp.u('c2'), pg_temp.u('d2'), true);
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('U0 five late fees, each on its own bill: decisions LD1..LD5 and their $5 charges CD1..CD5', concat_ws('; ',
  pg_temp.dec('LD1', 'late_fee', 'c1', '2a', NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'ld1'),
  pg_temp.chg('CD1', 'c1', '2a', DATE '2026-04-01', 'LD1'),
  pg_temp.dec('LD2', 'late_fee', 'c1', '2b', NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'ld2'),
  pg_temp.chg('CD2', 'c1', '2b', DATE '2026-04-01', 'LD2'),
  pg_temp.dec('LD3', 'late_fee', 'c1', '2c', NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'ld3'),
  pg_temp.chg('CD3', 'c1', '2c', DATE '2026-04-01', 'LD3'),
  pg_temp.dec('LD4', 'late_fee', 'c1', '2d', NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'ld4'),
  pg_temp.chg('CD4', 'c1', '2d', DATE '2026-04-01', 'LD4'),
  pg_temp.dec('LD5', 'late_fee', 'c1', '2e', NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'ld5'),
  pg_temp.chg('CD5', 'c1', '2e', DATE '2026-04-01', 'LD5')));

-- Item 1: a restoration is held to a fresh posting's conditions (Codex B1, Fable B1, Opus B2).
SELECT pg_temp.refuses_at('U1a CC4 is billed on 0a (T3e, after LP4 was taken back): restoring the take-back LU4', pg_temp.undo('x', 'LU4', 5.00), '23514', '[A14]');
SELECT pg_temp.admits('U1b CD1 posted (PD1), then written off in full (WD1)', concat_ws('; ',
  pg_temp.post('PD1', 'CD1', 5.00), pg_temp.undo('WD1', 'PD1', -5.00, 'write_off')));
SELECT pg_temp.ok('U1c … nothing of CD1 stands, and $5 of it is written off',
  public.collections_late_fee_net(pg_temp.id('CD1')) = 0 AND public.collections_late_fee_written_off(pg_temp.id('CD1')) = 5);
SELECT pg_temp.refuses_at('U1d … a written-off fee is not billed (K-22 default)', pg_temp.line('0a', 'CD1', 20), '23514', '[A14]');
SELECT pg_temp.refuses_at('U1e … nor posted again', pg_temp.post('x', 'CD1', 5.00), '23514', '[A13]');
SELECT pg_temp.admits('U1f … it returns by its recovery (RD1)', pg_temp.undo('RD1', 'WD1', 5.00, 'write_off_recovery'));
SELECT pg_temp.ok('U1g … $5 of CD1 stands again, none written off',
  public.collections_late_fee_net(pg_temp.id('CD1')) = 5 AND public.collections_late_fee_written_off(pg_temp.id('CD1')) = 0);
SELECT pg_temp.admits('U1h CD2 posted (PD2) and taken back in full (UD2)', concat_ws('; ',
  pg_temp.post('PD2', 'CD2', 5.00), pg_temp.undo('UD2', 'PD2', -5.00)));
SELECT pg_temp.admits('U1i … CD2 waived', format($q$UPDATE public.adhoc_charges SET status = 'waived', waive_reason = 'bat26' WHERE id = %L$q$, pg_temp.id('CD2')));
SELECT pg_temp.refuses_at('U1j … restoring UD2 for a waived charge', pg_temp.undo('x', 'UD2', 5.00), '23514', '[A13]');
SELECT pg_temp.admits('U1k CD3 posted (PD3) and written off (WD3)', concat_ws('; ',
  pg_temp.post('PD3', 'CD3', 5.00), pg_temp.undo('WD3', 'PD3', -5.00, 'write_off')));
-- r6: beneath a write-off a row adds nothing to what the charge holds (by
-- position), so -26 admits it; -23 refuses it (only a recovery names a write-off).
SELECT pg_temp.refuses_at('U1l … a plain adjustment naming the write-off itself (not a recovery): -23''s rule', pg_temp.undo('x', 'WD3', 5.00), '23514', 'only a write_off_recovery names a write-off');
SELECT pg_temp.refuses_at('U1m … CD3 waived (its write-off standing): its recovery is refused (fails closed)', concat_ws('; ',
  format($q$UPDATE public.adhoc_charges SET status = 'waived', waive_reason = 'bat26' WHERE id = %L$q$, pg_temp.id('CD3')),
  pg_temp.undo('x', 'WD3', 5.00, 'write_off_recovery')), '23514', '[A13]');

-- Item 2: the charge, not the label, says what a row is (Opus B1).
SELECT pg_temp.refuses_at('U2a an adhoc line billing late-fee charge CD4',
  format($q$INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, regulatory_class, adhoc_charge_id)
            VALUES (%L, %L, 21, 'gas', 'adhoc', 'Fee', 5.00, 'regulated', %L)$q$, pg_temp.u('a1'), pg_temp.u('0a'), pg_temp.id('CD4')), '23514', '[A15]');
SELECT pg_temp.refuses_at('U2b a charge ledger row naming late-fee charge CD4',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
            VALUES (%L, %L, DATE '2026-06-05', 'charge', 'fee', 5.00, 'adhoc_charge', %L)$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CD4')), '23514', '[A15]');
SELECT pg_temp.refuses_at('U2c an adjustment ledger row (no link) naming CD4',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
            VALUES (%L, %L, DATE '2026-06-05', 'adjustment', 'fee', 5.00, 'adhoc_charge', %L)$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CD4')), '23514', '[A15]');
SELECT pg_temp.refuses_at('U2d a take-back under CD1''s posting naming CD4',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
            VALUES (%L, %L, DATE '2026-06-05', 'adjustment', 'fee', -0.01, 'adhoc_charge', %L, %L, 'correction')$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CD4'), pg_temp.id('PD1')), '23514', '[A15]');
SELECT pg_temp.refuses_at('U2j a row adding a cent under another tree (bill 1a''s charge) naming CD4',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
            VALUES (%L, %L, DATE '2026-06-05', 'adjustment', 'fee', 0.01, 'adhoc_charge', %L, %L, 'correction')$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CD4'), pg_temp.id('LG1a')), '23514', '[A15]');
SELECT pg_temp.admits('U2e a take-back under CD1''s posting naming CD1 itself',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
            VALUES (%L, %L, DATE '2026-06-05', 'adjustment', 'fee', -0.01, 'adhoc_charge', %L, %L, 'correction')$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CD1'), pg_temp.id('PD1')));
SELECT pg_temp.admits('U2f CD5 marked billed on draft bill 30',
  format($q$UPDATE public.adhoc_charges SET status = 'billed', billed_on_invoice_id = %L, billed_at = now() WHERE id = %L$q$, pg_temp.u('30'), pg_temp.id('CD5')));
SELECT pg_temp.refuses_at('U2g … CD5 posted while marked billed', pg_temp.post('x', 'CD5', 5.00), '23514', '[A14]');
SELECT pg_temp.refuses_at('U2h … CD5 billed on another bill that is not void', pg_temp.line('0a', 'CD5', 22), '23514', '[A12]');
SELECT pg_temp.admits('U2i … CD5 billed on its own bill', pg_temp.line('30', 'CD5', 1));

-- Item 3: a late fee is an amount above zero (Fable S1).
SELECT pg_temp.refuses_at('U3a a late-fee charge of -$5',
  format($q$INSERT INTO public.adhoc_charges (tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date, triggered_by_invoice_id, collections_decision_id)
            VALUES (%L, 'B26-NEG', %L, 'late_fee', 'neg', -5.00, 'regulated', DATE '2026-04-01', %L, %L)$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('2f'), pg_temp.id('LD1')), '23514', 'above zero');
SELECT pg_temp.refuses_at('U3b … and of $0',
  format($q$INSERT INTO public.adhoc_charges (tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date, triggered_by_invoice_id, collections_decision_id)
            VALUES (%L, 'B26-ZERO', %L, 'late_fee', 'zero', 0, 'regulated', DATE '2026-04-01', %L, %L)$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('2f'), pg_temp.id('LD1')), '23514', 'above zero');

-- Item 6: tests the claims lacked (Opus S2, Codex N5).
RESET ROLE;
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES
  (pg_temp.u('de'), pg_temp.u('a1'), pg_temp.u('c1'), 'LE', '14 Main', 'Brenham', 'TX', '77833');
INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES
  (pg_temp.u('fe'), pg_temp.u('a1'), 'B26-MFE', 'SN-FE', pg_temp.u('de'), 'gas', DATE '2020-01-01');
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('U6 an open order SOE at LE', concat_ws('; ',
  pg_temp.dec('ODE', 'disconnect_order', 'c1', NULL, 'de', NULL, pg_temp.today(), 'eligible', NULL, NULL, NULL, pg_temp.today() + 7, NULL, 'ode'),
  pg_temp.so('SOE', 'c1', 'de', 'fe', 'ODE')));
SELECT pg_temp.admits('U6a an aborted visit to SOE with a caller''s later_blocks',
  format($q$INSERT INTO public.service_order_field_visits (id, tenant_id, service_order_id, arrived_at, captured_meter_serial, captured_location_number, outcome, abort_reason, evidence_refs, later_blocks)
            VALUES (%L, %L, %L, now(), 'SN-FE', 'LE', 'aborted', 'payment_shown', '{}', 'forged by the caller')$q$, pg_temp.id('VU6'), pg_temp.u('a1'), pg_temp.id('SOE')));
SELECT pg_temp.ok('U6b … records none (the database fills it)', (SELECT later_blocks FROM public.service_order_field_visits WHERE id = pg_temp.id('VU6')) IS NULL);
SELECT pg_temp.admits('U6c C2''s bill 31 resolved, then the disconnection under X1 logged on it', concat_ws('; ',
  pg_temp.ev('x6c', '31', 'c2', 'resolved', TIMESTAMPTZ '2026-04-09 12:00Z', NULL),
  pg_temp.ev('x6d', '31', 'c2', 'disconnected', now(), 'X1')));
SELECT pg_temp.ok('U6d … a resolved bill stays resolved', (SELECT dunning_stage FROM public.invoices WHERE id = pg_temp.u('31')) = 'resolved');

-- ============================================================== W round 5's findings (r6)
-- Each check names the r6 plan's item (v5.4.2-26-r6-plan.md). Fixtures:
-- issued bills 4a..4f, 5a..5c (C1 at L1), each with an eligible late-fee decision
-- (LF1..LF9) and its $5 charge (CF1..CF9). "held" is what the charge holds
-- on the ledger: what stands (collections_late_fee_net) plus what is
-- written off and not recovered (collections_late_fee_written_off).
RESET ROLE;
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u(x), 'B26-K' || x, pg_temp.u('c1'), pg_temp.u('d1'), true)
  FROM unnest(ARRAY['4a', '4b', '4c', '4d', '4e', '4f', '5a', '5b', '5c']) x;
CREATE FUNCTION pg_temp.held(p_charge text, p_net numeric, p_off numeric) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT public.collections_late_fee_net(pg_temp.id(p_charge)) = p_net AND public.collections_late_fee_written_off(pg_temp.id(p_charge)) = p_off
$$;
DO $$
BEGIN
  EXECUTE 'GRANT EXECUTE ON FUNCTION pg_temp.held(text, numeric, numeric) TO tally_app';
END $$;
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('W0 nine late fees, each on its own bill: decisions LF1..LF9 and their $5 charges CF1..CF9',
  (SELECT string_agg(concat_ws('; ',
     pg_temp.dec('LF' || n, 'late_fee', 'c1', x, NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'lf' || n),
     pg_temp.chg('CF' || n, 'c1', x, DATE '2026-04-01', 'LF' || n)), '; ' ORDER BY n)
     FROM unnest(ARRAY['4a', '4b', '4c', '4d', '4e', '4f', '5a', '5b', '5c']) WITH ORDINALITY AS u(x, n)));

-- Item 1: what is written off is counted by position (Codex B1, Fable B1, Opus B1).
-- A recovery taken back by an adjustment.
SELECT pg_temp.admits('W1a CF1 posted (PF1), written off (WF1), recovered (RF1), and the recovery taken back by an adjustment (AF1)', concat_ws('; ',
  pg_temp.post('PF1', 'CF1', 5.00), pg_temp.undo('WF1', 'PF1', -5.00, 'write_off'),
  pg_temp.undo('RF1', 'WF1', 5.00, 'write_off_recovery'), pg_temp.undo('AF1', 'RF1', -5.00)));
SELECT pg_temp.ok('W1b … nothing of CF1 stands, and $5 is written off again', pg_temp.held('CF1', 0, 5));
SELECT pg_temp.refuses_at('W1c … CF1 is not posted again', pg_temp.post('x', 'CF1', 5.00), '23514', '[A13]');
SELECT pg_temp.refuses_at('W1d … nor billed', pg_temp.line('0a', 'CF1', 40), '23514', '[A14]');
SELECT pg_temp.admits('W1e … it returns by a second recovery (RF1b)', pg_temp.undo('RF1b', 'WF1', 5.00, 'write_off_recovery'));
SELECT pg_temp.ok('W1f … $5 stands, none written off', pg_temp.held('CF1', 5, 0));
SELECT pg_temp.refuses_at('W1g … and CF1 is still not posted again', pg_temp.post('x', 'CF1', 5.00), '23514', '[A13]');
-- A positive write-off: a credit written off under a take-back.
SELECT pg_temp.admits('W2a CF2 posted (PF2), taken back (UF2), and $2 of the credit written off (WP2, a positive write_off)', concat_ws('; ',
  pg_temp.post('PF2', 'CF2', 5.00), pg_temp.undo('UF2', 'PF2', -5.00), pg_temp.undo('WP2', 'UF2', 2.00, 'write_off')));
SELECT pg_temp.ok('W2b … $2 of CF2 stands, and nothing is written off (a positive write-off is not one)', pg_temp.held('CF2', 2, 0));
SELECT pg_temp.refuses_at('W2c … CF2 is not billed', pg_temp.line('0a', 'CF2', 41), '23514', '[A14]');
SELECT pg_temp.refuses_at('W2d … nor posted again ($7 from $5)', pg_temp.post('x', 'CF2', 5.00), '23514', '[A13]');
SELECT pg_temp.admits('W2e … the other $3 of the take-back restored', pg_temp.undo('RP2', 'UF2', 3.00));
SELECT pg_temp.ok('W2f … $5 stands', pg_temp.held('CF2', 5, 0));
-- A write-off of a partly taken-back posting (Opus S3).
SELECT pg_temp.admits('W3a CF3 posted (PF3), $2 taken back (UF3), the other $3 written off (WF3)', concat_ws('; ',
  pg_temp.post('PF3', 'CF3', 5.00), pg_temp.undo('UF3', 'PF3', -2.00), pg_temp.undo('WF3', 'PF3', -3.00, 'write_off')));
SELECT pg_temp.ok('W3b … nothing stands, $3 written off', pg_temp.held('CF3', 0, 3));
SELECT pg_temp.refuses_at('W3c … CF3 is not billed', pg_temp.line('0a', 'CF3', 42), '23514', '[A14]');
SELECT pg_temp.refuses_at('W3d … nor posted again', pg_temp.post('x', 'CF3', 5.00), '23514', '[A13]');
SELECT pg_temp.admits('W3e … the $2 taken back is restored, and the $3 recovered', concat_ws('; ',
  pg_temp.undo('RU3', 'UF3', 2.00), pg_temp.undo('RF3', 'WF3', 3.00, 'write_off_recovery')));
SELECT pg_temp.ok('W3f … $5 stands, none written off', pg_temp.held('CF3', 5, 0));
SELECT pg_temp.refuses_at('W3g … a fresh posting of one cent is refused: a late fee posts at its amount (r7 note, Codex r6 N3)', pg_temp.post('x', 'CF3', 0.01), '23514', 'posts its charge at its amount');
-- Two postings: one taken back, one written off (Opus S3).
SELECT pg_temp.admits('W4a CF4 posted (PF4) and taken back (UF4), posted again (PF4b) and written off (WF4)', concat_ws('; ',
  pg_temp.post('PF4', 'CF4', 5.00), pg_temp.undo('UF4', 'PF4', -5.00),
  pg_temp.post('PF4b', 'CF4', 5.00), pg_temp.undo('WF4', 'PF4b', -5.00, 'write_off')));
SELECT pg_temp.ok('W4b … nothing stands, $5 written off', pg_temp.held('CF4', 0, 5));
SELECT pg_temp.refuses_at('W4c … the first take-back is not restored while the second is written off', pg_temp.undo('x', 'UF4', 5.00), '23514', '[A13]');
SELECT pg_temp.admits('W4d … the write-off is recovered', pg_temp.undo('RF4', 'WF4', 5.00, 'write_off_recovery'));
SELECT pg_temp.ok('W4e … $5 stands', pg_temp.held('CF4', 5, 0));
SELECT pg_temp.refuses_at('W4f … and the first take-back is still not restored', pg_temp.undo('x', 'UF4', 5.00), '23514', '[A13]');
SELECT pg_temp.refuses_at('W4g … not one cent of it: room under the take-back, none under the charge (r7 note, Codex r6 N3)', pg_temp.undo('x', 'UF4', 0.01), '23514', 'never more of it than its amount');
-- A row restoring a recovery that was taken back: beneath the write-off, it adds nothing (Fable N5).
SELECT pg_temp.admits('W5a CF5 posted, written off, recovered, the recovery taken back (AF5), and that take-back restored by an adjustment (BF5)', concat_ws('; ',
  pg_temp.post('PF5', 'CF5', 5.00), pg_temp.undo('WF5', 'PF5', -5.00, 'write_off'),
  pg_temp.undo('RF5', 'WF5', 5.00, 'write_off_recovery'), pg_temp.undo('AF5', 'RF5', -5.00), pg_temp.undo('BF5', 'AF5', 5.00)));
SELECT pg_temp.ok('W5b … $5 stands, none written off', pg_temp.held('CF5', 5, 0));
SELECT pg_temp.refuses_at('W5c … CF5 is not posted again', pg_temp.post('x', 'CF5', 5.00), '23514', '[A13]');
-- Nested write-offs: a write-off beneath another counts once.
SELECT pg_temp.admits('W6a CF6 posted, written off (WF6), recovered (RF6), and $3 of the recovery written off (WN6, beneath WF6)', concat_ws('; ',
  pg_temp.post('PF6', 'CF6', 5.00), pg_temp.undo('WF6', 'PF6', -5.00, 'write_off'),
  pg_temp.undo('RF6', 'WF6', 5.00, 'write_off_recovery'), pg_temp.undo('WN6', 'RF6', -3.00, 'write_off')));
SELECT pg_temp.ok('W6b … $2 stands, $3 written off (not $6)', pg_temp.held('CF6', 2, 3));
SELECT pg_temp.refuses_at('W6c … CF6 is not posted again', pg_temp.post('x', 'CF6', 5.00), '23514', '[A13]');
SELECT pg_temp.admits('W6d … the inner write-off is recovered (RN6)', pg_temp.undo('RN6', 'WN6', 3.00, 'write_off_recovery'));
SELECT pg_temp.ok('W6e … $5 stands, none written off', pg_temp.held('CF6', 5, 0));

-- Item 2: a row in a late-fee posting's tree that names a charge names the tree's own (Codex S1, Opus S1, Fable S2).
SELECT pg_temp.admits('W7a CF7 posted (PF7) and taken back (UF7); CF8 waived', concat_ws('; ',
  pg_temp.post('PF7', 'CF7', 5.00), pg_temp.undo('UF7', 'PF7', -5.00),
  format($q$UPDATE public.adhoc_charges SET status = 'waived', waive_reason = 'bat26' WHERE id = %L$q$, pg_temp.id('CF8'))));
SELECT pg_temp.refuses_at('W7b … a row restoring UF7 that names waived CF8',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
            VALUES (%L, %L, DATE '2026-06-05', 'adjustment', 'fee', 5.00, 'adhoc_charge', %L, %L, 'correction')$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CF8'), pg_temp.id('UF7')), '23514', '[A15]');
SELECT pg_temp.admits('W7c … a row restoring UF7 that names CF7 itself',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
            VALUES (%L, %L, DATE '2026-06-05', 'adjustment', 'fee', 5.00, 'adhoc_charge', %L, %L, 'correction')$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CF7'), pg_temp.id('UF7')));

-- Item 3: a late fee of NaN (Fable S1).
SELECT pg_temp.refuses_at('W8a a late-fee charge of NaN',
  format($q$INSERT INTO public.adhoc_charges (tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date, triggered_by_invoice_id, collections_decision_id)
            VALUES (%L, 'B26-NAN', %L, 'late_fee', 'nan', 'NaN', 'regulated', DATE '2026-04-01', %L, %L)$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.u('2f'), pg_temp.id('LD1')), '23514', 'above zero');

-- Item 5: a deep positive row of any type reaches the tail (Codex r5 probe 02's lost case).
SELECT pg_temp.admits('W9a CF9 posted (PF9), taken back (UF9), restored by a positive nsf (NF9), taken back again (UF9b)', concat_ws('; ',
  pg_temp.post('PF9', 'CF9', 5.00), pg_temp.undo('UF9', 'PF9', -5.00), pg_temp.undo('NF9', 'UF9', 5.00, 'nsf'), pg_temp.undo('UF9b', 'NF9', -5.00)));
SELECT pg_temp.admits('W9b … nothing stands, so CF9 is billed on 0a', pg_temp.line('0a', 'CF9', 43));
SELECT pg_temp.refuses_at('W9c … a positive adjustment four levels down sees the line', pg_temp.undo('x', 'UF9b', 5.00), '23514', '[A14]');
SELECT pg_temp.refuses_at('W9d … and a positive nsf there too', pg_temp.undo('x', 'UF9b', 5.00, 'nsf'), '23514', '[A14]');

-- ============================================================== X round 6's findings (r7)
-- Each check names the r7 plan's item (v5.4.2-26-r7-plan.md). Fixtures:
-- issued bills 5d, 5e, 5f, 6a (C1 at L1), each with an eligible late-fee
-- decision (LG1..LG4) and its $5 charge (CG1..CG4); CO1, an ordinary charge
-- (no decision). rows() writes several ledger rows in ONE statement, in the
-- order given: each element is name, entry it names, amount, type.
RESET ROLE;
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u(x), 'B26-K' || x, pg_temp.u('c1'), pg_temp.u('d1'), true)
  FROM unnest(ARRAY['5d', '5e', '5f', '6a']) x;
CREATE FUNCTION pg_temp.rows(VARIADIC p text[]) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT 'INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason) VALUES '
         || string_agg(format('(%L, %L, %L, DATE ''2026-06-05'', %L, ''correction'', %s, %L, ''correction'')',
                              pg_temp.id(p[i]), pg_temp.u('a1'), pg_temp.u('c1'), p[i + 3], p[i + 2], pg_temp.id(p[i + 1])), ', ' ORDER BY i)
    FROM generate_series(1, cardinality(p), 4) i
$$;
DO $$
BEGIN
  EXECUTE 'GRANT EXECUTE ON FUNCTION pg_temp.rows(text[]) TO tally_app';
END $$;
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('X0 four late fees, each on its own bill: decisions LG1..LG4 and their $5 charges CG1..CG4; and CO1, an ordinary charge',
  concat_ws('; ', (SELECT string_agg(concat_ws('; ',
     pg_temp.dec('LG' || n, 'late_fee', 'c1', x, NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'lg' || n),
     pg_temp.chg('CG' || n, 'c1', x, DATE '2026-04-01', 'LG' || n)), '; ' ORDER BY n)
     FROM unnest(ARRAY['5d', '5e', '5f', '6a']) WITH ORDINALITY AS u(x, n)),
   pg_temp.chg('CO1', 'c1', NULL, DATE '2026-04-01', NULL, 'miscellaneous')));

-- Item 1: rows of one statement, each entry first, are judged in order (Opus S1;
-- a row naming an entry later in its statement is residual R10, Ryan 2026-12-01).
SELECT pg_temp.admits('X1a CG1 posted (PG1)', pg_temp.post('PG1', 'CG1', 5.00));
SELECT pg_temp.refuses_at('X1d one INSERT, each entry first: a take-back, its restoration written off, and a second restoration: the second is judged and refused',
  pg_temp.rows('XT1', 'PG1', '-5.00', 'adjustment', 'XG1', 'XT1', '5.00', 'adjustment',
               'XW1', 'XG1', '-5.00', 'write_off', 'XG2', 'XT1', '5.00', 'adjustment'), '23514', '[A13]');
SELECT pg_temp.admits('X1e … taken back, restored and written off, entry first, in one INSERT',
  pg_temp.rows('XT1', 'PG1', '-5.00', 'adjustment', 'XG1', 'XT1', '5.00', 'adjustment', 'XW1', 'XG1', '-5.00', 'write_off'));
SELECT pg_temp.ok('X1f … nothing stands, $5 written off', pg_temp.held('CG1', 0, 5));

-- Item 2: a negative row in a late-fee tree names the tree's own charge, whatever the charge (Codex S1, Opus N2).
SELECT pg_temp.refuses_at('X2a a take-back of a cent under PF7 naming ordinary charge CO1',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
            VALUES (%L, %L, DATE '2026-06-05', 'adjustment', 'fee', -0.01, 'adhoc_charge', %L, %L, 'correction')$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CO1'), pg_temp.id('PF7')), '23514', 'names that charge or none');
SELECT pg_temp.admits('X2b … one naming CF7 itself',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
            VALUES (%L, %L, DATE '2026-06-05', 'adjustment', 'fee', -0.01, 'adhoc_charge', %L, %L, 'correction')$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CF7'), pg_temp.id('PF7')));

-- Item 3: the walks' sign and depth (Fable S1).
-- A row beneath a positive write-off adds its amount (the up-walk's sign).
SELECT pg_temp.admits('X3a CG2 posted, taken back, $2 of the credit written off (WX3, positive), and that taken back by its recovery (NX3)', concat_ws('; ',
  pg_temp.post('PX3', 'CG2', 5.00), pg_temp.undo('UX3', 'PX3', -5.00), pg_temp.undo('WX3', 'UX3', 2.00, 'write_off'),
  pg_temp.undo('NX3', 'WX3', -2.00, 'write_off_recovery')));
SELECT pg_temp.ok('X3b … nothing stands, nothing written off', pg_temp.held('CG2', 0, 0));
SELECT pg_temp.admits('X3c … CG2 posted again (PX3b)', pg_temp.post('PX3b', 'CG2', 5.00));
SELECT pg_temp.refuses_at('X3d … a $2 row beneath the positive write-off adds $2: refused ($7 from $5)', pg_temp.undo('x', 'NX3', 2.00), '23514', '[A13]');
-- A negative write-off beneath a positive one is counted (the down-walk's stop).
SELECT pg_temp.admits('X4a CG3 posted, taken back, $2 of the credit written off (WX4, positive), taken back by its recovery, restored (AX4), and that written off (WN4)', concat_ws('; ',
  pg_temp.post('PX4', 'CG3', 5.00), pg_temp.undo('UX4', 'PX4', -5.00), pg_temp.undo('WX4', 'UX4', 2.00, 'write_off'),
  pg_temp.undo('NX4', 'WX4', -2.00, 'write_off_recovery'), pg_temp.undo('AX4', 'NX4', 2.00), pg_temp.undo('WN4', 'AX4', -2.00, 'write_off')));
SELECT pg_temp.ok('X4b … nothing stands, $2 written off beneath the positive write-off', pg_temp.held('CG3', 0, 2));
SELECT pg_temp.refuses_at('X4c … CG3 is not posted again ($7 from $5)', pg_temp.post('x', 'CG3', 5.00), '23514', '[A13]');
-- A write-off four levels down is counted (the down-walk's depth), and a row
-- five levels beneath a write-off adds nothing (the up-walk's depth).
SELECT pg_temp.admits('X5a CG4 posted, taken back, restored (RX5), and the restoration written off (WX5, four levels down)', concat_ws('; ',
  pg_temp.post('PX5', 'CG4', 5.00), pg_temp.undo('UX5', 'PX5', -5.00), pg_temp.undo('RX5', 'UX5', 5.00),
  pg_temp.undo('WX5', 'RX5', -5.00, 'write_off')));
SELECT pg_temp.ok('X5b … nothing stands, $5 written off', pg_temp.held('CG4', 0, 5));
SELECT pg_temp.refuses_at('X5c … CG4 is not posted again ($10 from $5)', pg_temp.post('x', 'CG4', 5.00), '23514', '[A13]');
SELECT pg_temp.admits('X6a … recovered (CX5), the recovery taken back and restored, and taken back again (TX5b)', concat_ws('; ',
  pg_temp.undo('CX5', 'WX5', 5.00, 'write_off_recovery'), pg_temp.undo('TX5', 'CX5', -5.00),
  pg_temp.undo('QX5', 'TX5', 5.00), pg_temp.undo('TX5b', 'QX5', -5.00)));
SELECT pg_temp.admits('X6b … a row five levels beneath the write-off restores it, adding nothing', pg_temp.undo('QX5b', 'TX5b', 5.00));
SELECT pg_temp.ok('X6c … $5 stands, none written off', pg_temp.held('CG4', 5, 0));
SELECT pg_temp.refuses_at('X6d … and CG4 is still not posted again', pg_temp.post('x', 'CG4', 5.00), '23514', '[A13]');

-- ============================================================== Y round 7's findings (r8)
-- Each check names the r8 plan's item (v5.4.2-26-r8-plan.md).
-- Item 1: the tree's-own-charge rule for a negative row applies inside a
-- late-fee posting's tree only (Fable r7 S1). Outside one, a take-back
-- naming an ordinary charge is admitted, whatever its entry names.
SELECT pg_temp.admits('Y1a CO2, a second ordinary charge; YO1, a ledger row naming CO1; YP1, a ledger charge naming none', concat_ws('; ',
  pg_temp.chg('CO2', 'c1', NULL, DATE '2026-04-01', NULL, 'miscellaneous'),
  format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
            VALUES (%L, %L, %L, DATE '2026-06-05', 'adjustment', 'fee', 5.00, 'adhoc_charge', %L)$q$, pg_temp.id('YO1'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CO1')),
  format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount)
            VALUES (%L, %L, %L, DATE '2026-06-05', 'adjustment', 'fee', 5.00)$q$, pg_temp.id('YP1'), pg_temp.u('a1'), pg_temp.u('c1'))));
SELECT pg_temp.admits('Y1b … a take-back of a cent under YO1 (an ordinary charge''s row) naming ordinary charge CO2',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
            VALUES (%L, %L, DATE '2026-06-05', 'adjustment', 'fee', -0.01, 'adhoc_charge', %L, %L, 'correction')$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CO2'), pg_temp.id('YO1')));
SELECT pg_temp.admits('Y1c … a take-back of a cent under YP1 (naming no charge) naming ordinary charge CO1',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
            VALUES (%L, %L, DATE '2026-06-05', 'adjustment', 'fee', -0.01, 'adhoc_charge', %L, %L, 'correction')$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CO1'), pg_temp.id('YP1')));
SELECT pg_temp.refuses_at('Y1d … but one under YO1 naming late-fee charge CG1 is refused (outside its tree)',
  format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
            VALUES (%L, %L, DATE '2026-06-05', 'adjustment', 'fee', -0.01, 'adhoc_charge', %L, %L, 'correction')$q$, pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('CG1'), pg_temp.id('YO1')), '23514', 'is a late fee');

-- Item 10: the invariant catches the drift round 2 found it missed (Codex S3, Fable S3).
RESET ROLE;
SELECT pg_temp.refuses_at('S10a … a policy made allow-all',
  $q$ALTER POLICY tenant_isolation ON public.collections_decisions USING (true); SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'row-security policies');
SELECT pg_temp.refuses_at('S10b … a NOT NULL dropped',
  $q$ALTER TABLE public.service_order_field_visits ALTER COLUMN evidence_refs DROP NOT NULL; SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'lost NOT NULL');
SELECT pg_temp.refuses_at('S10c … a column grant',
  $q$GRANT SELECT (inputs) ON public.collections_decisions TO tally_core; GRANT UPDATE (inputs) ON public.collections_decisions TO tally_app; SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'column grants');
SELECT pg_temp.refuses_at('S10d … a helper''s volatility changed',
  $q$ALTER FUNCTION public.collections_live_decision(uuid, text, uuid, uuid, uuid, uuid) VOLATILE; SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'function is missing');
SELECT pg_temp.refuses_at('S10e … dunning_events'' add-only trigger switched to ORIGIN only',
  $q$ALTER TABLE public.dunning_events ENABLE TRIGGER append_only; SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'trigger is missing');
SELECT pg_temp.refuses_at('S10f … an update granted on dunning_events',
  $q$GRANT UPDATE ON public.dunning_events TO tally_app; SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'grants or row security');
SELECT pg_temp.refuses_at('S10h … a permissive policy added beside the tenant one',
  $q$CREATE POLICY extra ON public.collections_decisions USING (true); SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'row-security policies');
SELECT pg_temp.refuses_at('S10i … a trigger added on dunning_events (r4 item 7)',
  $q$CREATE TRIGGER c_extra BEFORE INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION public.stamp_log_created_at(); SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'a trigger was added');
SELECT pg_temp.refuses_at('S10j … a shared helper''s body replaced (r4 item 7)',
  $q$CREATE OR REPLACE FUNCTION public.is_invoice_issued(p_status text) RETURNS boolean LANGUAGE sql IMMUTABLE AS 'SELECT true'; SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'function is missing');
SELECT pg_temp.refuses_at('S10k … a guard made STRICT (r4 item 9)',
  $q$ALTER FUNCTION public.collections_dunning_stage(text, text) STRICT; SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'function is missing');
SELECT pg_temp.refuses_at('S10l … service_orders.created_at loses NOT NULL (r4 item 7)',
  $q$ALTER TABLE public.service_orders ALTER COLUMN created_at DROP NOT NULL; SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'lost NOT NULL');
SELECT pg_temp.refuses_at('S10m … the lines'' charge index dropped (r6 item 5)',
  $q$DROP INDEX public.invoice_line_items_adhoc_charge_idx; SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'index is missing');
SELECT pg_temp.admits('S10g every invariant holds at the end', $q$SELECT public.assert_collections_guard_invariants(), public.assert_cash_guard_invariants(), public.assert_tenant_isolation_invariants()$q$);

RESET ROLE;
-- r2 item 11: -26's invariants, and that they catch drift. Every behavioural
-- check runs before S10a, the first call of the invariant, so a mutated guard
-- body is caught at its named check first (and then at S10a).
SELECT pg_temp.admits('R11a -26''s invariants hold', $q$SELECT public.assert_collections_guard_invariants()$q$);
SELECT pg_temp.refuses_at('R11b … and catch a guard switched to ORIGIN only',
  $q$ALTER TABLE public.service_order_field_visits ENABLE TRIGGER b_enforce_field_visit; SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'trigger is missing');
SELECT pg_temp.refuses_at('R11c … an update granted on decisions',
  $q$GRANT UPDATE ON public.collections_decisions TO tally_app; SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'grants or row security');
SELECT pg_temp.refuses_at('R11d … and a guard''s body changed',
  $q$CREATE OR REPLACE FUNCTION public.collections_dunning_act(p_event_type text) RETURNS text LANGUAGE sql IMMUTABLE SET search_path = public, pg_temp AS 'SELECT NULL::text'; SELECT public.assert_collections_guard_invariants()$q$, '0LP01', 'function is missing');
SELECT pg_temp.admits('R11e the earlier patches'' invariants hold with -26', $q$SELECT public.assert_dispute_guard_invariants(), public.assert_shortfall_guard_invariants(), public.assert_suspense_pledge_guard_invariants(), public.assert_cash_guard_invariants()$q$);


SELECT 'battery-26: all checks passed' AS result;

-- Retained author-run r7/r8 cases, now predicted on frozen r9.
-- Additional r7 cases; all start with the full frozen battery above.
RESET ROLE;
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u(x), 'R7-' || x, pg_temp.u('c1'), pg_temp.u('d1'), true)
FROM unnest(ARRAY['6b','6c','6d','6e']) x;
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('R7 fixture charges', (SELECT string_agg(concat_ws('; ',
 pg_temp.dec('R7D'||n, 'late_fee', 'c1', x, NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'r7d'||n),
 pg_temp.chg('R7C'||n, 'c1', x, DATE '2026-04-01', 'R7D'||n)), '; ' ORDER BY n)
 FROM unnest(ARRAY['6b','6c','6d','6e']) WITH ORDINALITY u(x,n)));
SELECT pg_temp.admits('R10 root', pg_temp.post('R7P1','R7C1',5));
SELECT pg_temp.admits('R10 child-first two written-off restorations',
 pg_temp.rows('R7R1','R7U1','5','adjustment','R7W1','R7R1','-5','write_off',
              'R7R2','R7U1','5','adjustment','R7W2','R7R2','-5','write_off',
              'R7U1','R7P1','-5','adjustment'));
SELECT pg_temp.ok('R10 net zero, off ten from five',pg_temp.held('R7C1',0,10));
SELECT pg_temp.refuses_at('R10 recovery stuck', pg_temp.undo('R7REC','R7W1',5,'write_off_recovery'),'23514','[A13]');
SELECT pg_temp.refuses_at('R10 second recovery stuck', pg_temp.undo('R7REC2','R7W2',5,'write_off_recovery'),'23514','[A13]');
SELECT pg_temp.refuses_at('R10 repost refused',pg_temp.post('R7EXTRA','R7C1',5),'23514','[A13]');
SELECT pg_temp.refuses_at('R10 line refused',pg_temp.line('0a','R7C1',91),'23514','[A14]');

-- Try to leave $10 net in one root. Both restorations bypass -26; -23 must
-- refuse the completed tree. It is NOT evidence for a fee-wide mutex.
SELECT pg_temp.admits('R7 second root fixture',pg_temp.post('R7P2','R7C2',5));
SELECT pg_temp.refuses_at('R10 two unoffset restorations fail base cap',
 pg_temp.rows('R7R21','R7U2','5','adjustment','R7R22','R7U2','5','adjustment','R7U2','R7P2','-5','adjustment'),
 '23514','reversals of an entry total at most');
SELECT pg_temp.ok('R10 failed statement left root at five',pg_temp.held('R7C2',5,0));

-- Parent is present but its ancestor is not: tree lookup still finds no root.
-- An ordinary explicit reference can pass A15 through R10, without moving
-- value to that other charge. The connecting take-back leaves net four.
SELECT pg_temp.admits('R10 disconnected ordinary-reference descendant',
 format($q$INSERT INTO public.account_ledger
 (id,tenant_id,customer_id,transaction_date,transaction_type,description,amount,
  reference_type,reference_id,reverses_ledger_entry_id,reversal_reason) VALUES
 (%L,%L,%L,DATE '2026-06-05','adjustment','r7',1,'adhoc_charge',%L,%L,'correction'),
 (%L,%L,%L,DATE '2026-06-05','adjustment','r7',-1,'adhoc_charge',%L,%L,'correction'),
 (%L,%L,%L,DATE '2026-06-05','adjustment','r7',-1,NULL,NULL,%L,'correction')$q$,
 pg_temp.id('R7MR'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.id('CO1'),pg_temp.id('R7MU'),
 pg_temp.id('R7MN'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.id('CO1'),pg_temp.id('R7MR'),
 pg_temp.id('R7MU'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.id('R7P2')));
SELECT pg_temp.ok('R10 explicit other-charge reference persists but net only four',
 pg_temp.held('R7C2',4,0) AND (SELECT reference_id=pg_temp.id('CO1') FROM public.account_ledger WHERE id=pg_temp.id('R7MN')));

-- A new positive frontier connecting to an existing negative row is visible
-- and guarded, even if its descendants were listed before it.
SELECT pg_temp.admits('R7 two-root setup',concat_ws('; ',pg_temp.post('R7P3','R7C3',5),
 pg_temp.undo('R7U3','R7P3',-5),pg_temp.post('R7Q3','R7C3',5)));
SELECT pg_temp.refuses_at('R10 hidden descendants do not bypass second-root cap',
 pg_temp.rows('R7S3','R7N3','5','adjustment','R7N3','R7R3','-5','adjustment','R7R3','R7U3','5','adjustment'),
 '23514','[A13]');
SELECT pg_temp.ok('R10 total still five across two roots',pg_temp.held('R7C3',5,0));
SELECT pg_temp.admits('R7 billed-route setup',concat_ws('; ',pg_temp.post('R7P4','R7C4',5),
 pg_temp.undo('R7U4','R7P4',-5),pg_temp.line('0a','R7C4',92)));
SELECT pg_temp.refuses_at('R10 hidden descendants do not bypass live line',
 pg_temp.rows('R7S4','R7N4','5','adjustment','R7N4','R7R4','-5','adjustment','R7R4','R7U4','5','adjustment'),
 '23514','[A14]');
SELECT pg_temp.ok('R10 billed charge ledger still zero',pg_temp.held('R7C4',0,0));

-- Ordinary charge, outside a late-fee tree: new negative branch permits it.
SELECT pg_temp.admits('ordinary root outside fee tree',format($q$
 INSERT INTO public.account_ledger (id,tenant_id,customer_id,transaction_date,transaction_type,description,amount,reference_type,reference_id)
 VALUES (%L,%L,%L,DATE '2026-06-05','adjustment','ordinary',5,'adhoc_charge',%L)$q$,
 pg_temp.id('R7OP'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.id('CO1')));
SELECT pg_temp.admits('ordinary negative outside fee tree',format($q$
 INSERT INTO public.account_ledger (tenant_id,customer_id,transaction_date,transaction_type,description,amount,reference_type,reference_id,reverses_ledger_entry_id,reversal_reason)
 VALUES (%L,%L,DATE '2026-06-05','adjustment','ordinary',-1,'adhoc_charge',%L,%L,'correction')$q$,
 pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.id('CO1'),pg_temp.id('R7OP')));
RESET ROLE;
SELECT pg_temp.ok('both figures and every table-reading arithmetic helper STABLE',
 (SELECT count(*)=4 AND bool_and(provolatile='s') FROM pg_proc
 WHERE oid IN ('public.collections_late_fee_net(uuid)'::regprocedure,
 'public.collections_late_fee_written_off(uuid)'::regprocedure,
 'public.ledger_entry_remaining(uuid)'::regprocedure,'public.ledger_tree_ids(uuid)'::regprocedure)));
SELECT pg_temp.ok('ledger guard has combined SELECT',
 strpos(pg_get_functiondef('public.enforce_late_fee_ledger()'::regprocedure),
 'SELECT public.collections_late_fee_net(c.id), public.collections_late_fee_written_off(c.id) INTO v_net, v_off;')>0);

-- r8 header's additional end states, independent $5 charges.
RESET ROLE;
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u(x), 'R8-' || x, pg_temp.u('c1'), pg_temp.u('d1'), true)
FROM unnest(ARRAY['6f','70','71','72']) x;
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('R8 fixture charges', (SELECT string_agg(concat_ws('; ',
 pg_temp.dec('R8D'||n, 'late_fee', 'c1', x, NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'r8d'||n),
 pg_temp.chg('R8C'||n, 'c1', x, DATE '2026-04-01', 'R8D'||n),
 pg_temp.post('R8P'||n,'R8C'||n,5)), '; ' ORDER BY n)
 FROM unnest(ARRAY['6f','70','71','72']) WITH ORDINALITY u(x,n)));
SELECT pg_temp.admits('R8 waived setup', concat_ws('; ',
 pg_temp.undo('R8U3','R8P3',-5),
 format($q$UPDATE public.adhoc_charges SET status='waived', waive_reason='r8 probe' WHERE id=%L$q$,pg_temp.id('R8C3'))));
SELECT pg_temp.admits('R8 line-billed setup', concat_ws('; ',
 pg_temp.undo('R8U4','R8P4',-5), pg_temp.line('0a','R8C4',93)));
-- Each branch closes at zero: -5 + 5 -5 +5. The negative connector
-- is written last; both positive descendants have no discoverable root.
SELECT pg_temp.admits('R8 standing plus off, waived off, line-billed off',
 (SELECT string_agg(pg_temp.rows('R8A'||n,'R8N'||n,'5','adjustment',
   'R8W'||n,'R8A'||n,'-5','write_off','R8B'||n,'R8N'||n,'5','adjustment',
   'R8N'||n,'R8P'||n,'-5','adjustment'), '; ' ORDER BY n)
  FROM unnest(ARRAY[1,3,4]) n));
SELECT pg_temp.ok('R8 five stands and five off',pg_temp.held('R8C1',5,5));
SELECT pg_temp.ok('R8 waived fee has off five',pg_temp.held('R8C3',0,5)
 AND (SELECT status='waived' FROM public.adhoc_charges WHERE id=pg_temp.id('R8C3')));
SELECT pg_temp.ok('R8 line-billed fee has off five',pg_temp.held('R8C4',0,5)
 AND EXISTS (SELECT 1 FROM public.invoice_line_items WHERE adhoc_charge_id=pg_temp.id('R8C4')));
SELECT pg_temp.admits('R8 three written-off siblings: fifteen from five',
 pg_temp.rows('R8A21','R8N2','5','adjustment','R8W21','R8A21','-5','write_off',
              'R8A22','R8N2','5','adjustment','R8W22','R8A22','-5','write_off',
              'R8A23','R8N2','5','adjustment','R8W23','R8A23','-5','write_off',
              'R8N2','R8P2','-5','adjustment'));
SELECT pg_temp.ok('R8 zero stands and fifteen off',pg_temp.held('R8C2',0,15));
-- More zero-net (+5,-5 write-off) sibling pairs repeat this construction;
-- no code predicate limits their count. This is not an infinite execution.
SELECT pg_temp.refuses_at('R8 standing-plus-off recovery refused',pg_temp.undo('R8X','R8W1',5,'write_off_recovery'),'23514','[A13]');
SELECT pg_temp.refuses_at('R8 waived recovery refused',pg_temp.undo('R8X','R8W3',5,'write_off_recovery'),'23514','[A13]');
SELECT pg_temp.refuses_at('R8 line-billed recovery refused',pg_temp.undo('R8X','R8W4',5,'write_off_recovery'),'23514','[A14]');

-- An explicit late-fee reference is refused before the unseen parent is
-- written. Check both signs, both the eventual tree's own and another fee.
DO $probe$
DECLARE ref_name text;
BEGIN
 FOREACH ref_name IN ARRAY ARRAY['R7C2','CG1'] LOOP
  PERFORM pg_temp.refuses_at('R8 unresolved positive naming '||ref_name,
   format($q$INSERT INTO public.account_ledger
    (id,tenant_id,customer_id,transaction_date,transaction_type,description,amount,
     reference_type,reference_id,reverses_ledger_entry_id,reversal_reason) VALUES
    (%L,%L,%L,DATE '2026-06-05','adjustment','r8',1,'adhoc_charge',%L,%L,'correction'),
    (%L,%L,%L,DATE '2026-06-05','adjustment','r8',-1,NULL,NULL,%L,'correction')$q$,
    pg_temp.id('R8REFP'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.id(ref_name),pg_temp.id('R8REFN'),
    pg_temp.id('R8REFN'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.id('R7P2')),
   '23514','is a late fee');
  PERFORM pg_temp.refuses_at('R8 unresolved negative naming '||ref_name,
   format($q$INSERT INTO public.account_ledger
    (id,tenant_id,customer_id,transaction_date,transaction_type,description,amount,
     reference_type,reference_id,reverses_ledger_entry_id,reversal_reason) VALUES
    (%L,%L,%L,DATE '2026-06-05','adjustment','r8',-1,'adhoc_charge',%L,%L,'correction'),
    (%L,%L,%L,DATE '2026-06-05','adjustment','r8',1,NULL,NULL,%L,'correction')$q$,
    pg_temp.id('R8REFN'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.id(ref_name),pg_temp.id('R8REFP'),
    pg_temp.id('R8REFP'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.id('R7MU')),
   '23514','is a late fee');
 END LOOP;
END $probe$;
-- Literal boundary of the header's "every later positive row": another
-- out-of-order statement admits a positive row, but does not unstick the fee.
SELECT pg_temp.admits('R8 a stuck fee still admits a disconnected positive row in a zero-net branch',
 pg_temp.rows('R8LATERPOS','R8LATERNEG','1','adjustment',
              'R8LATERNEG','R7R1','-1','adjustment'));
SELECT pg_temp.ok('R8 later positive row persists; fee remains net zero off ten',
 pg_temp.held('R7C1',0,10) AND EXISTS (SELECT 1 FROM public.account_ledger
 WHERE id=pg_temp.id('R8LATERPOS') AND amount=1));
-- r9 wording additions: independent void and waived charges.
-- Predicted: all admissions and held/status assertions pass; each refusal
-- prints SQLSTATE 23514 and an A13 diagnostic. No database was run by Codex.
RESET ROLE;
SELECT pg_temp.bill(pg_temp.u('a1'), pg_temp.u(x), 'R9-' || x, pg_temp.u('c1'), pg_temp.u('d1'), true)
FROM unnest(ARRAY['73','74']) x;
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('R9 fixture charges', (SELECT string_agg(concat_ws('; ',
 pg_temp.dec('R9D'||n, 'late_fee', 'c1', x, NULL, NULL, DATE '2026-04-01', 'eligible', NULL, NULL, NULL, DATE '2026-04-05', NULL, 'r9d'||n),
 pg_temp.chg('R9C'||n, 'c1', x, DATE '2026-04-01', 'R9D'||n),
 pg_temp.post('R9P'||n,'R9C'||n,5)), '; ' ORDER BY n)
 FROM unnest(ARRAY['73','74']) WITH ORDINALITY u(x,n)));
SELECT pg_temp.admits('R9 void setup', concat_ws('; ',
 pg_temp.undo('R9U1','R9P1',-5),
 format($q$UPDATE public.adhoc_charges SET status='void', void_reason='r9 probe' WHERE id=%L$q$,pg_temp.id('R9C1'))));
SELECT pg_temp.admits('R9 void charge acquires a write-off through unresolved ancestry',
 pg_temp.rows('R9A1','R9N1','5','adjustment',
              'R9W1','R9A1','-5','write_off',
              'R9B1','R9N1','5','adjustment',
              'R9N1','R9P1','-5','adjustment'));
SELECT pg_temp.ok('R9 void charge: zero stands, five written off',
 pg_temp.held('R9C1',0,5) AND
 (SELECT status='void' FROM public.adhoc_charges WHERE id=pg_temp.id('R9C1')));
SELECT pg_temp.refuses_at('R9 void recovery refused',
 pg_temp.undo('R9REC1','R9W1',5,'write_off_recovery'),'23514','[A13]');
SELECT pg_temp.admits('R9 waive charge while posting remains',
 format($q$UPDATE public.adhoc_charges SET status='waived', waive_reason='r9 probe' WHERE id=%L$q$,pg_temp.id('R9C2')));
SELECT pg_temp.ok('R9 waived charge retains five standing',pg_temp.held('R9C2',5,0));
SELECT pg_temp.admits('R9 write off waived charge in order',
 pg_temp.undo('R9W2','R9P2',-5,'write_off'));
SELECT pg_temp.ok('R9 waived charge: zero stands, five written off',
 pg_temp.held('R9C2',0,5) AND
 (SELECT status='waived' FROM public.adhoc_charges WHERE id=pg_temp.id('R9C2')));
SELECT pg_temp.refuses_at('R9 waived in-order write-off recovery refused',
 pg_temp.undo('R9REC2','R9W2',5,'write_off_recovery'),'23514','[A13]');
ROLLBACK;

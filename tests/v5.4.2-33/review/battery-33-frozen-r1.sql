-- ============================================================================
-- BATTERY v5.4.2-33 — program enrollments (2026-12-17)
-- Run: psql -U tally -d <db-with-33> -v ON_ERROR_STOP=1 -f battery-33.sql
-- One transaction, rolled back. Fixtures as the owner; every guard the
-- application meets is exercised as tally_app under app.user_id.
-- Each check names its requirement in
-- application/enrollments-build-2026-12-16/v5.4.2-33-design.md.
--
--   V  objects, grants                      S  status moved by events (S1-S7)
--   F  facts frozen once active (F1-F3)     P  payment plans (P1-P6)
--   M  loads before go-live (M2)            C  carried rules (-19, -24, -25, -26, CI-064)
--   H  tenancy, invariants
--
-- Written before the patch: it fails first, at the first object -33 creates.
--
-- Contract the patch must meet (names fixed here):
--   tables  customer_program_enrollment_events (id, tenant_id, enrollment_id, to_status, from_status,
--             effective_date, reason, evidence_ref, notice_ref, notice_sent_on, breach_cause,
--             installment_id, is_load, recorded_by, recorded_at)
--           payment_plan_terms (enrollment_id PK, tenant_id, covered_amount, current_bills_required)
--           payment_plan_installments (id, tenant_id, enrollment_id, installment_number, due_date, amount)
--   columns customer_program_enrollments.installment_agreement_id; program_types.breach_applies;
--           status value 'completed'
--   function enrollments_past_end(p_tenant uuid, p_on date)
--             RETURNS TABLE (enrollment_id uuid, customer_id uuid, program_type text, effective_end_date date)
--           assert_enrollment_guard_invariants()
--   Every refusal the patch raises itself names its requirement in brackets,
--   e.g. "[S4a]"; the checks below match on that tag. Constraint refusals
--   match on the constraint's name.
--
-- Settled in writing these tests (design wording follows them):
--   * a calendar lapse takes effect after the end date (the end date is the
--     last protected day): a lapse effective on the end date is refused [S4d];
--   * an activation takes effect on the enrollment's start date [S3b];
--   * "before go-live" is tenants.cutover_date (v5.4.2-12, set by the
--     platform): a load event is dated on or before it, or the utility has
--     none yet [M2].
-- What one transaction cannot show (two renewals of one predecessor, a
-- cancel racing a renewal, an installment edit racing an activation) is in
-- races/enrollments-33.sh.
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
-- refused with a state, any message (privilege and row-security refusals).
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
-- u('c1') is the fixture uuid ending 33c1; id('name') a named record's uuid.
CREATE FUNCTION pg_temp.u(p_code text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('00000000-0000-4000-8000-00000000' || '33' || p_code)::uuid $$;
CREATE FUNCTION pg_temp.id(p_name text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT CASE WHEN p_name IS NULL THEN NULL ELSE md5('b33/' || p_name)::uuid END $$;
-- The database's current date (UTC, as -26 R1).
CREATE FUNCTION pg_temp.today() RETURNS date LANGUAGE sql STABLE AS $$ SELECT (now() AT TIME ZONE 'UTC')::date $$;
CREATE FUNCTION pg_temp.as_user(p_code text) RETURNS void LANGUAGE sql AS $$ SELECT set_config('app.user_id', pg_temp.u(p_code)::text, true) $$;

-- enr(): a new enrollment (pending by default), as SQL.
CREATE FUNCTION pg_temp.enr(p_name text, p_customer text, p_type text, p_start date, p_end date,
                            p_expiry text DEFAULT 'calendar', p_sup text DEFAULT NULL, p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_program_enrollments (id, tenant_id, customer_id, program_type, effective_start_date, effective_end_date, expiry_type, supersedes_enrollment_id)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.u(p_customer), p_type, p_start, p_end, p_expiry, pg_temp.id(p_sup))
$$;
-- ev(): a status event, as SQL.
CREATE FUNCTION pg_temp.ev(p_name text, p_enr text, p_to text, p_eff date,
                           p_reason text DEFAULT 'bat33 reason', p_evidence text DEFAULT NULL,
                           p_notice text DEFAULT NULL, p_notice_on date DEFAULT NULL,
                           p_cause text DEFAULT NULL, p_inst text DEFAULT NULL,
                           p_load boolean DEFAULT false, p_tenant text DEFAULT 'a1') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_program_enrollment_events (id, tenant_id, enrollment_id, to_status, effective_date, reason,
                     evidence_ref, notice_ref, notice_sent_on, breach_cause, installment_id, is_load)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L, %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.id(p_enr), p_to, p_eff, p_reason,
                p_evidence, p_notice, p_notice_on, p_cause, pg_temp.id(p_inst), p_load)
$$;
-- act(): activate an enrollment on its start date (read when the statement
-- runs, so an enrollment created earlier in the same string is seen).
CREATE FUNCTION pg_temp.act(p_enr text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_program_enrollment_events (id, tenant_id, enrollment_id, to_status, effective_date, reason)
                   SELECT %L, e.tenant_id, e.id, 'active', e.effective_start_date, 'bat33 reason'
                     FROM public.customer_program_enrollments e WHERE e.id = %L$q$,
                pg_temp.id('act/' || p_enr), pg_temp.id(p_enr))
$$;
-- terms(), inst(): a payment plan's terms and an installment, as SQL.
CREATE FUNCTION pg_temp.terms(p_enr text, p_amount numeric, p_current boolean) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.payment_plan_terms (enrollment_id, tenant_id, covered_amount, current_bills_required) VALUES (%L, %L, %L, %L)$q$,
                pg_temp.id(p_enr), pg_temp.u('a1'), p_amount, p_current)
$$;
CREATE FUNCTION pg_temp.inst(p_name text, p_enr text, p_no int, p_due date, p_amount numeric) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.payment_plan_installments (id, tenant_id, enrollment_id, installment_number, due_date, amount) VALUES (%L, %L, %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u('a1'), pg_temp.id(p_enr), p_no, p_due, p_amount)
$$;
CREATE FUNCTION pg_temp.st(p_enr text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT status FROM public.customer_program_enrollments WHERE id = pg_temp.id(p_enr)
$$;
CREATE FUNCTION pg_temp.flag(p_customer text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT do_not_disconnect FROM public.customers WHERE id = pg_temp.u(p_customer)
$$;

DO $$
DECLARE f regprocedure;
BEGIN
  FOR f IN SELECT p.oid::regprocedure FROM pg_proc p WHERE p.pronamespace = pg_my_temp_schema() LOOP
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app', f);
  END LOOP;
END $$;

-- ============================================================== fixtures (owner)
-- a1 went live 400 days ago; a2 has not gone live.
INSERT INTO public.tenants (id, name, slug, cutover_date) VALUES
  (pg_temp.u('a1'), 'T1 City Gas 33', 'bat33-t1', pg_temp.today() - 400),
  (pg_temp.u('a2'), 'T2 Gas 33', 'bat33-t2', NULL);
INSERT INTO public.users (id, tenant_id, display_name, email, role, is_active) VALUES
  (pg_temp.u('b1'), pg_temp.u('a1'), 'Op1', 'op1@bat33.test', 'operator', true),
  (pg_temp.u('b2'), pg_temp.u('a1'), 'Sup1', 'sup1@bat33.test', 'tenant_admin', true),
  (pg_temp.u('b3'), pg_temp.u('a2'), 'Op3', 'op3@bat33.test', 'operator', true),
  (pg_temp.u('b4'), pg_temp.u('a2'), 'Plat', 'plat@bat33.test', 'platform_admin', true),
  (pg_temp.u('b5'), pg_temp.u('a1'), 'SupGone', 'supgone@bat33.test', 'tenant_admin', false),
  (pg_temp.u('b6'), pg_temp.u('a2'), 'Sup2', 'sup2@bat33.test', 'tenant_admin', true);
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES
  (pg_temp.u('c1'), pg_temp.u('a1'), 'B33-C1', 'residential'),
  (pg_temp.u('c2'), pg_temp.u('a1'), 'B33-C2', 'residential'),
  (pg_temp.u('c3'), pg_temp.u('a1'), 'B33-C3', 'residential'),
  (pg_temp.u('c4'), pg_temp.u('a1'), 'B33-C4', 'residential'),
  (pg_temp.u('c5'), pg_temp.u('a1'), 'B33-C5', 'residential'),
  (pg_temp.u('c6'), pg_temp.u('a1'), 'B33-C6', 'residential'),
  (pg_temp.u('c7'), pg_temp.u('a1'), 'B33-C7', 'residential'),
  (pg_temp.u('c8'), pg_temp.u('a1'), 'B33-C8', 'residential'),
  (pg_temp.u('c9'), pg_temp.u('a2'), 'B33-C9', 'residential');

-- ============================================================== V objects, grants
SELECT pg_temp.ok('V1 the status list adds completed (S3)',
  (SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname = 'customer_program_enrollments_status_check') ~ '''completed''');
SELECT pg_temp.ok('V2 breach applies to payment_arrangement alone (P5)',
  (SELECT array_agg(code ORDER BY code) FROM public.program_types WHERE breach_applies) = ARRAY['payment_arrangement']);
SELECT pg_temp.ok('V3 the app adds events and reads them; never updates or deletes them (S1)',
  has_table_privilege('tally_app', 'public.customer_program_enrollment_events', 'INSERT')
  AND has_table_privilege('tally_app', 'public.customer_program_enrollment_events', 'SELECT')
  AND NOT has_table_privilege('tally_app', 'public.customer_program_enrollment_events', 'UPDATE')
  AND NOT has_table_privilege('tally_app', 'public.customer_program_enrollment_events', 'DELETE')
  AND NOT has_table_privilege('tally_app', 'public.customer_program_enrollment_events', 'TRUNCATE'));
SELECT pg_temp.ok('V4 the core reads events and plans',
  has_table_privilege('tally_core', 'public.customer_program_enrollment_events', 'SELECT')
  AND has_table_privilege('tally_core', 'public.payment_plan_terms', 'SELECT')
  AND has_table_privilege('tally_core', 'public.payment_plan_installments', 'SELECT'));
SELECT pg_temp.ok('V5 the app writes plans while pending, and never deletes them (P3)',
  has_table_privilege('tally_app', 'public.payment_plan_terms', 'INSERT, UPDATE, SELECT')
  AND has_table_privilege('tally_app', 'public.payment_plan_installments', 'INSERT, UPDATE, SELECT')
  AND NOT has_table_privilege('tally_app', 'public.payment_plan_terms', 'DELETE')
  AND NOT has_table_privilege('tally_app', 'public.payment_plan_installments', 'DELETE'));
SELECT pg_temp.ok('V6 the three new tables have forced row security',
  (SELECT bool_and(relrowsecurity AND relforcerowsecurity) FROM pg_class
    WHERE oid IN ('public.customer_program_enrollment_events'::regclass, 'public.payment_plan_terms'::regclass, 'public.payment_plan_installments'::regclass)));

SET ROLE tally_app;
SELECT pg_temp.as_user('b1');

-- ============================================================== S2 inserts start pending; status is the database's
SELECT pg_temp.refuses_at('S2b an enrollment inserted as active',
  format($q$INSERT INTO public.customer_program_enrollments (tenant_id, customer_id, program_type, effective_start_date, status)
            VALUES (%L, %L, 'elderly_disabled', DATE '2026-01-01', 'active')$q$, pg_temp.u('a1'), pg_temp.u('c1')), '23514', '[S2b]');
SELECT pg_temp.admits('S2c … inserted pending (no status given)', pg_temp.enr('EA', 'c1', 'elderly_disabled', DATE '2026-01-01', NULL));
SELECT pg_temp.ok('S2d … and it is pending', pg_temp.st('EA') = 'pending_application');
SELECT pg_temp.refuses_at('S2a status written directly by the app',
  format($q$UPDATE public.customer_program_enrollments SET status = 'active' WHERE id = %L$q$, pg_temp.id('EA')), '23514', '[S2a]');

-- ============================================================== S1 the event record
SELECT pg_temp.refuses_at('S1a a reason of spaces',
  pg_temp.ev('x1', 'EA', 'active', DATE '2026-01-01', '   '), '23514', '[S1a]');
SELECT pg_temp.refuses_at('S1a2 … a reason of a tab',
  pg_temp.ev('x2', 'EA', 'active', DATE '2026-01-01', E'\t'), '23514', '[S1a]');
SELECT pg_temp.refuses_at('S1a3 … no reason',
  pg_temp.ev('x3', 'EA', 'active', DATE '2026-01-01', NULL), '23514', '[S1a]');
SELECT pg_temp.refuses_at('S1b a caller''s from_status that disagrees',
  format($q$INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, from_status, effective_date, reason)
            VALUES (%L, %L, 'active', 'canceled', DATE '2026-01-01', 'r')$q$, pg_temp.u('a1'), pg_temp.id('EA')), '23514', '[S1b]');
SELECT pg_temp.refuses_at('S1c a caller''s recorder that is not the session''s user',
  format($q$INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason, recorded_by)
            VALUES (%L, %L, 'active', DATE '2026-01-01', 'r', %L)$q$, pg_temp.u('a1'), pg_temp.id('EA'), pg_temp.u('b2')), '23514', '[S1c]');
SELECT pg_temp.admits('S1d EA activated (backdated: toward protection)', pg_temp.act('EA'));
SELECT pg_temp.ok('S1e … the event carries from-status, recorder and time; the row is active; the flag is set',
  (SELECT from_status = 'pending_application' AND recorded_by = pg_temp.u('b1') AND recorded_at IS NOT NULL AND NOT is_load
     FROM public.customer_program_enrollment_events WHERE id = pg_temp.id('act/EA'))
  AND pg_temp.st('EA') = 'active' AND pg_temp.flag('c1'));
SELECT pg_temp.refuses_state('S1f the app updates an event', format($q$UPDATE public.customer_program_enrollment_events SET reason = 'x' WHERE id = %L$q$, pg_temp.id('act/EA')), '42501');
SELECT pg_temp.refuses_state('S1g the app deletes an event', format($q$DELETE FROM public.customer_program_enrollment_events WHERE id = %L$q$, pg_temp.id('act/EA')), '42501');

-- ============================================================== S3 allowed moves
SELECT pg_temp.admits('S3a EB (a bankruptcy stay, event-terminated) enrolled', pg_temp.enr('EB', 'c2', 'bankruptcy_automatic_stay', pg_temp.today() - 20, NULL, 'event'));
SELECT pg_temp.refuses_at('S3b an activation dated other than the start date',
  pg_temp.ev('x4', 'EB', 'active', pg_temp.today() - 19), '23514', '[S3b]');
SELECT pg_temp.refuses_at('S3c pending to expired', pg_temp.ev('x5', 'EB', 'expired', pg_temp.today()), '23514', '[S3]');
SELECT pg_temp.refuses_at('S3d pending to completed', pg_temp.ev('x6', 'EB', 'completed', pg_temp.today()), '23514', '[S3]');
SELECT pg_temp.refuses_at('S3e pending to breached', pg_temp.ev('x7', 'EB', 'breached', pg_temp.today(), p_cause => 'new_arrears'), '23514', '[S3]');
SELECT pg_temp.refuses_at('S3f pending to pending', pg_temp.ev('x8', 'EB', 'pending_application', pg_temp.today()), '23514', '[S3]');
SELECT pg_temp.admits('S3g EB activated', pg_temp.act('EB'));
SELECT pg_temp.refuses_at('S3h active to active', pg_temp.ev('x9', 'EB', 'active', pg_temp.today()), '23514', '[S3]');
SELECT pg_temp.refuses_at('S3i active back to pending', pg_temp.ev('x10', 'EB', 'pending_application', pg_temp.today()), '23514', '[S3]');
-- A withdrawn application: pending to canceled, then nothing.
SELECT pg_temp.admits('S3j EW (budget billing) enrolled and withdrawn', pg_temp.enr('EW', 'c3', 'budget_billing', pg_temp.today(), NULL)
  || '; ' || pg_temp.ev('EW-x', 'EW', 'canceled', pg_temp.today(), 'customer withdrew'));
SELECT pg_temp.refuses_at('S3k canceled to active', pg_temp.ev('x11', 'EW', 'active', pg_temp.today()), '23514', '[S3]');

-- ============================================================== S4 lifting a protection
-- An early end (cancel) of a protective enrollment: a supervisor of its own utility, with evidence.
SELECT pg_temp.refuses_at('S4a an operator ends a protection early',
  pg_temp.ev('x12', 'EA', 'canceled', pg_temp.today(), p_evidence => 'letter 2026-12-01'), '23514', '[S4a]');
SELECT pg_temp.as_user('b4');
SELECT pg_temp.refuses_at('S4a2 … a platform administrator as themselves',
  pg_temp.ev('x13', 'EA', 'canceled', pg_temp.today(), p_evidence => 'letter 2026-12-01'), '23514', '[S4a]');
SELECT pg_temp.as_user('b2');
SELECT pg_temp.refuses_at('S4b … a supervisor with no evidence',
  pg_temp.ev('x14', 'EA', 'canceled', pg_temp.today()), '23514', '[S4b]');
SELECT pg_temp.refuses_at('S4b2 … with evidence of spaces and a no-break space',
  pg_temp.ev('x15', 'EA', 'canceled', pg_temp.today(), p_evidence => E'   '), '23514', '[S4b]');
SELECT pg_temp.refuses_at('S5a … dated yesterday (never retroactive)',
  pg_temp.ev('x16', 'EA', 'canceled', pg_temp.today() - 1, p_evidence => 'letter 2026-12-01'), '23514', '[S5a]');
SELECT pg_temp.admits('S4c … a supervisor with evidence, today', pg_temp.ev('EA-end', 'EA', 'canceled', pg_temp.today(), p_evidence => 'letter 2026-12-01'));
SELECT pg_temp.ok('S4d … ended, and the protection with it (E4 through events)', pg_temp.st('EA') = 'canceled' AND NOT pg_temp.flag('c1'));
SELECT pg_temp.refuses_at('S3l a canceled enrollment cannot be ended again', pg_temp.ev('x17', 'EA', 'canceled', pg_temp.today(), p_evidence => 'x'), '23514', '[S3]');

-- An event-terminated protection (the stay) ends on a document read by a supervisor.
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('S4e an operator records the stay''s end',
  pg_temp.ev('x18', 'EB', 'expired', pg_temp.today(), p_evidence => 'dismissal order 26-1234'), '23514', '[S4a]');
SELECT pg_temp.as_user('b2');
SELECT pg_temp.refuses_at('S4f … a supervisor, with no evidence', pg_temp.ev('x19', 'EB', 'expired', pg_temp.today()), '23514', '[S4b]');
SELECT pg_temp.admits('S4g … a supervisor with the order', pg_temp.ev('EB-end', 'EB', 'expired', pg_temp.today(), p_evidence => 'dismissal order 26-1234'));
SELECT pg_temp.ok('S4h … the stay has ended', pg_temp.st('EB') = 'expired' AND NOT pg_temp.flag('c2'));

-- A dated protection lapses after its end date, with a notice sent before; no supervisor.
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('S7a EC (ended yesterday) enrolled and active',
  pg_temp.enr('EC', 'c3', 'elderly_disabled', pg_temp.today() - 100, pg_temp.today() - 1) || '; ' || pg_temp.act('EC'));
SELECT pg_temp.admits('S7b ED (ends in 30 days) and EE (ends today) enrolled and active',
  pg_temp.enr('ED', 'c4', 'elderly_disabled', pg_temp.today() - 100, pg_temp.today() + 30) || '; ' || pg_temp.act('ED') || '; '
  || pg_temp.enr('EE', 'c8', 'elderly_disabled', pg_temp.today() - 100, pg_temp.today()) || '; ' || pg_temp.act('EE'));
SELECT pg_temp.ok('S7c an end date alone ends nothing: EC still protects (Ryan 2026-12-16)', pg_temp.st('EC') = 'active' AND pg_temp.flag('c3'));
SELECT pg_temp.ok('S7d … and is listed as past its end, alone of the three',
  (SELECT array_agg(p.enrollment_id) FROM public.enrollments_past_end(pg_temp.u('a1'), pg_temp.today()) p
    WHERE p.enrollment_id IN (pg_temp.id('EC'), pg_temp.id('ED'), pg_temp.id('EE'))) = ARRAY[pg_temp.id('EC')]);
SELECT pg_temp.ok('S7e … tomorrow EE is listed too',
  (SELECT count(*) FROM public.enrollments_past_end(pg_temp.u('a1'), pg_temp.today() + 1) p
    WHERE p.enrollment_id IN (pg_temp.id('EC'), pg_temp.id('EE'))) = 2);
SELECT pg_temp.refuses_at('S4i a lapse before the end date (an early end is a cancel)',
  pg_temp.ev('x20', 'ED', 'expired', pg_temp.today(), p_notice => 'N-1', p_notice_on => pg_temp.today() - 5), '23514', '[S4d]');
SELECT pg_temp.refuses_at('S4j a lapse on the end date itself (the last protected day)',
  pg_temp.ev('x21', 'EE', 'expired', pg_temp.today(), p_notice => 'N-2', p_notice_on => pg_temp.today() - 5), '23514', '[S4d]');
SELECT pg_temp.refuses_at('S4k a lapse with no notice',
  pg_temp.ev('x22', 'EC', 'expired', pg_temp.today()), '23514', '[S4e]');
SELECT pg_temp.refuses_at('S4l … a notice reference of spaces',
  pg_temp.ev('x23', 'EC', 'expired', pg_temp.today(), p_notice => '  ', p_notice_on => pg_temp.today() - 5), '23514', '[S4e]');
SELECT pg_temp.refuses_at('S4m … a notice sent the day the lapse takes effect',
  pg_temp.ev('x24', 'EC', 'expired', pg_temp.today(), p_notice => 'N-3', p_notice_on => pg_temp.today()), '23514', '[S4e]');
SELECT pg_temp.refuses_at('S4n … a notice with no date',
  pg_temp.ev('x25', 'EC', 'expired', pg_temp.today(), p_notice => 'N-3'), '23514', '[S4e]');
SELECT pg_temp.admits('S4o … an operator records the lapse, the notice sent before',
  pg_temp.ev('EC-end', 'EC', 'expired', pg_temp.today(), p_notice => 'N-3', p_notice_on => pg_temp.today() - 5));
SELECT pg_temp.ok('S4p … lapsed, unprotected, no longer listed',
  pg_temp.st('EC') = 'expired' AND NOT pg_temp.flag('c3')
  AND NOT EXISTS (SELECT 1 FROM public.enrollments_past_end(pg_temp.u('a1'), pg_temp.today()) p WHERE p.enrollment_id = pg_temp.id('EC')));
SELECT pg_temp.admits('S4q a calendar enrollment with no end date', pg_temp.enr('EN', 'c8', 'military_deployment_scra', pg_temp.today() - 5, NULL) || '; ' || pg_temp.act('EN'));
SELECT pg_temp.refuses_at('S4r … cannot lapse (it has no end; end it by a cancel)',
  pg_temp.ev('x26', 'EN', 'expired', pg_temp.today(), p_notice => 'N-4', p_notice_on => pg_temp.today() - 5), '23514', '[S4d]');
-- Completion lifts nothing against the customer: reason only, but never backdated.
SELECT pg_temp.refuses_at('S5b a completion dated yesterday', pg_temp.ev('x27', 'ED', 'completed', pg_temp.today() - 1), '23514', '[S5a]');
SELECT pg_temp.admits('S4s an operator records a completion today', pg_temp.ev('ED-end', 'ED', 'completed', pg_temp.today(), 'program finished'));
SELECT pg_temp.ok('S4t … completed', pg_temp.st('ED') = 'completed' AND NOT pg_temp.flag('c4'));
-- A program that protects nothing: an operator, any date, reason only.
SELECT pg_temp.admits('S4u budget billing (not protective) ended by an operator, backdated, no evidence',
  pg_temp.enr('EF0', 'c4', 'budget_billing', pg_temp.today() - 60, NULL) || '; ' || pg_temp.act('EF0') || '; '
  || pg_temp.ev('EF0-end', 'EF0', 'canceled', pg_temp.today() - 3, 'customer asked'));

-- ============================================================== S6 renewal is one act
SELECT pg_temp.admits('S6a EG1 (ends in 5 days) active', pg_temp.enr('EG1', 'c5', 'elderly_disabled', pg_temp.today() - 300, pg_temp.today() + 5) || '; ' || pg_temp.act('EG1'));
RESET ROLE;
CREATE TEMP TABLE b33_hist AS
  SELECT count(*) AS n FROM public.customer_attribute_history WHERE customer_id = pg_temp.u('c5') AND attribute = 'do_not_disconnect';
GRANT SELECT ON b33_hist TO tally_app;
SET ROLE tally_app;
SELECT pg_temp.admits('S6b EG2 renews EG1 and is activated',
  pg_temp.enr('EG2', 'c5', 'elderly_disabled', pg_temp.today(), pg_temp.today() + 365, p_sup => 'EG1') || '; ' || pg_temp.act('EG2'));
SELECT pg_temp.ok('S6c … EG1 superseded in the same act, by a database-written event naming EG2',
  pg_temp.st('EG1') = 'superseded' AND pg_temp.st('EG2') = 'active'
  AND (SELECT count(*) FROM public.customer_program_enrollment_events v
        WHERE v.enrollment_id = pg_temp.id('EG1') AND v.to_status = 'superseded' AND v.from_status = 'active'
          AND v.recorded_by = pg_temp.u('b1') AND strpos(v.reason, pg_temp.id('EG2')::text) > 0) = 1);
RESET ROLE;
SELECT pg_temp.ok('S6d … the customer stayed protected, and no flip was logged',
  pg_temp.flag('c5')
  AND (SELECT count(*) FROM public.customer_attribute_history WHERE customer_id = pg_temp.u('c5') AND attribute = 'do_not_disconnect') = (SELECT n FROM b33_hist));
SET ROLE tally_app;
SELECT pg_temp.refuses_at('S6e a caller''s superseded event (only a renewal supersedes)',
  pg_temp.ev('x28', 'EG2', 'superseded', pg_temp.today()), '23514', '[S6b]');
-- A renewal of an enrollment already ended leaves it as it was.
SELECT pg_temp.admits('S6f EH1 (SCRA) active, then ended by a supervisor',
  pg_temp.enr('EH1', 'c5', 'military_deployment_scra', pg_temp.today() - 50, NULL, 'event') || '; ' || pg_temp.act('EH1'));
SELECT pg_temp.as_user('b2');
SELECT pg_temp.admits('S6g …', pg_temp.ev('EH1-end', 'EH1', 'expired', pg_temp.today(), p_evidence => 'orders ended DD-214'));
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('S6h EH2 renews the ended EH1',
  pg_temp.enr('EH2', 'c5', 'military_deployment_scra', pg_temp.today(), NULL, 'event', p_sup => 'EH1') || '; ' || pg_temp.act('EH2'));
SELECT pg_temp.ok('S6i … EH1 stays expired', pg_temp.st('EH1') = 'expired' AND pg_temp.st('EH2') = 'active');

-- ============================================================== F facts frozen once active
SELECT pg_temp.admits('F2a a pending enrollment''s dates and type may be corrected',
  pg_temp.enr('EF', 'c4', 'budget_billing', pg_temp.today() - 10, NULL)
  || format($q$; UPDATE public.customer_program_enrollments SET effective_start_date = %L, effective_end_date = %L, expiry_type = 'calendar' WHERE id = %L$q$,
            pg_temp.today() - 5, pg_temp.today() + 360, pg_temp.id('EF')));
SELECT pg_temp.admits('F2b … then activated', pg_temp.act('EF'));
SELECT pg_temp.refuses_at('F1a the type, once active',
  format($q$UPDATE public.customer_program_enrollments SET program_type = 'elderly_disabled' WHERE id = %L$q$, pg_temp.id('EF')), '23514', '[F1]');
SELECT pg_temp.refuses_at('F1b the start date (a petition date cannot move)',
  format($q$UPDATE public.customer_program_enrollments SET effective_start_date = effective_start_date - 1 WHERE id = %L$q$, pg_temp.id('EF')), '23514', '[F1]');
SELECT pg_temp.refuses_at('F1c the end date',
  format($q$UPDATE public.customer_program_enrollments SET effective_end_date = effective_end_date + 30 WHERE id = %L$q$, pg_temp.id('EF')), '23514', '[F1]');
SELECT pg_temp.refuses_at('F1d the expiry type',
  format($q$UPDATE public.customer_program_enrollments SET expiry_type = 'event' WHERE id = %L$q$, pg_temp.id('EF')), '23514', '[F1]');
SELECT pg_temp.refuses_at('F1e the renewal link',
  format($q$UPDATE public.customer_program_enrollments SET supersedes_enrollment_id = %L WHERE id = %L$q$, pg_temp.id('EF'), pg_temp.id('EF')), '23514', '[F1]');
SELECT pg_temp.refuses_at('F1f … and frozen once ended too (EB, expired)',
  format($q$UPDATE public.customer_program_enrollments SET effective_start_date = effective_start_date + 1 WHERE id = %L$q$, pg_temp.id('EB')), '23514', '[F1]');
SELECT pg_temp.admits('F3a notes stay writable',
  format($q$UPDATE public.customer_program_enrollments SET notes = 'called 12-17' WHERE id = %L$q$, pg_temp.id('EF')));
RESET ROLE;
SELECT pg_temp.refuses_at('F1g the tenant, by the owner',
  format($q$UPDATE public.customer_program_enrollments SET tenant_id = %L WHERE id = %L$q$, pg_temp.u('a2'), pg_temp.id('EF')), '23514', '[F1]');
SELECT pg_temp.refuses_at('S2a2 status written directly by the owner (the fence holds for every role)',
  format($q$UPDATE public.customer_program_enrollments SET status = 'canceled' WHERE id = %L$q$, pg_temp.id('EF')), '23514', '[S2a]');
SELECT pg_temp.refuses_at('S1h the owner updates an event',
  format($q$UPDATE public.customer_program_enrollment_events SET reason = 'x' WHERE id = %L$q$, pg_temp.id('act/EF')), '23514', '[S1d]');
SELECT pg_temp.refuses_at('S1i the owner deletes an event',
  format($q$DELETE FROM public.customer_program_enrollment_events WHERE id = %L$q$, pg_temp.id('act/EF')), '23514', '[S1d]');
SET ROLE tally_app;

-- ============================================================== P payment plans
SELECT pg_temp.admits('P0 EM (medical hold, with its certificate) and EP (a payment plan) enrolled for c6',
  pg_temp.enr('EM', 'c6', 'medical_certificate', pg_temp.today() - 3, pg_temp.today() + 17)
  || format($q$; UPDATE public.customer_program_enrollments SET attestation_artifact_url = 's3://certs/c6.pdf', attestation_received_at = now() WHERE id = %L$q$, pg_temp.id('EM'))
  || '; ' || pg_temp.enr('EP', 'c6', 'payment_arrangement', pg_temp.today() - 40, pg_temp.today() + 60));
SELECT pg_temp.refuses_at('P3d terms on a medical hold', pg_temp.terms('EM', 100.00, true), '23514', '[P3d]');
SELECT pg_temp.refuses_at('P3d2 an installment on a medical hold', pg_temp.inst('EM-i1', 'EM', 1, pg_temp.today(), 100.00), '23514', '[P3d]');
SELECT pg_temp.refuses_at('P3a a plan activated with no terms', pg_temp.act('EP'), '23514', '[P3a]');
SELECT pg_temp.refuses_state('P1a terms with no stated current-bills rule (no default)',
  format($q$INSERT INTO public.payment_plan_terms (enrollment_id, tenant_id, covered_amount) VALUES (%L, %L, 300.00)$q$, pg_temp.id('EP'), pg_temp.u('a1')), '23502');
SELECT pg_temp.refuses_at('P1b a covered amount of NaN', pg_temp.terms('EP', 'NaN', true), '23514', 'payment_plan_terms_covered_amount_check');
SELECT pg_temp.refuses_at('P1c a covered amount of zero', pg_temp.terms('EP', 0, true), '23514', 'payment_plan_terms_covered_amount_check');
SELECT pg_temp.admits('P1d terms: $300.00, current bills required', pg_temp.terms('EP', 300.00, true));
SELECT pg_temp.refuses_at('P3a2 a plan activated with no installments', pg_temp.act('EP'), '23514', '[P3a]');
SELECT pg_temp.refuses_at('P2a an installment of zero', pg_temp.inst('EP-i0', 'EP', 1, pg_temp.today() - 10, 0), '23514', 'payment_plan_installments_amount_check');
SELECT pg_temp.refuses_at('P2b an installment of NaN', pg_temp.inst('EP-i0', 'EP', 1, pg_temp.today() - 10, 'NaN'), '23514', 'payment_plan_installments_amount_check');
SELECT pg_temp.admits('P2c three installments, a cent short',
  pg_temp.inst('EP-i1', 'EP', 1, pg_temp.today() - 10, 100.00) || '; '
  || pg_temp.inst('EP-i2', 'EP', 2, pg_temp.today() + 20, 100.00) || '; '
  || pg_temp.inst('EP-i3', 'EP', 3, pg_temp.today() + 50, 99.99));
SELECT pg_temp.refuses_at('P3b … activation refused: the installments do not sum to the covered amount', pg_temp.act('EP'), '23514', '[P3b]');
SELECT pg_temp.admits('P2d … corrected while pending, and a fifth added (a gap)',
  format($q$UPDATE public.payment_plan_installments SET amount = 100.00 WHERE id = %L$q$, pg_temp.id('EP-i3'))
  || '; ' || pg_temp.inst('EP-i5', 'EP', 5, pg_temp.today() + 80, 50.00)
  || format($q$; UPDATE public.payment_plan_terms SET covered_amount = 350.00 WHERE enrollment_id = %L$q$, pg_temp.id('EP')));
SELECT pg_temp.refuses_at('P3e … activation refused: installment 4 is missing', pg_temp.act('EP'), '23514', '[P3e]');
SELECT pg_temp.admits('P2e … renumbered 4, but dated before 3',
  format($q$UPDATE public.payment_plan_installments SET installment_number = 4, due_date = %L WHERE id = %L$q$, pg_temp.today() + 10, pg_temp.id('EP-i5')));
SELECT pg_temp.refuses_at('P3e2 … activation refused: due dates out of order', pg_temp.act('EP'), '23514', '[P3e]');
SELECT pg_temp.admits('P2e3 … dated the same day as 3',
  format($q$UPDATE public.payment_plan_installments SET due_date = %L WHERE id = %L$q$, pg_temp.today() + 50, pg_temp.id('EP-i5')));
SELECT pg_temp.refuses_at('P3e3 … activation refused: two installments due the same day', pg_temp.act('EP'), '23514', '[P3e]');
SELECT pg_temp.admits('P2f … dated after 3, and the plan activated',
  format($q$UPDATE public.payment_plan_installments SET due_date = %L WHERE id = %L$q$, pg_temp.today() + 80, pg_temp.id('EP-i5'))
  || '; ' || pg_temp.act('EP'));
SELECT pg_temp.ok('P2g … active; the customer protected', pg_temp.st('EP') = 'active' AND pg_temp.flag('c6'));
SELECT pg_temp.refuses_at('P3c an installment changed once the plan is active',
  format($q$UPDATE public.payment_plan_installments SET amount = 90.00 WHERE id = %L$q$, pg_temp.id('EP-i1')), '23514', '[P3c]');
SELECT pg_temp.refuses_at('P3c2 an installment added once the plan is active', pg_temp.inst('EP-i6', 'EP', 5, pg_temp.today() + 110, 10.00), '23514', '[P3c]');
SELECT pg_temp.refuses_at('P3c3 the terms changed once the plan is active',
  format($q$UPDATE public.payment_plan_terms SET current_bills_required = false WHERE enrollment_id = %L$q$, pg_temp.id('EP')), '23514', '[P3c]');

-- P6 the medical hold names its installment agreement.
SELECT pg_temp.admits('P6a another customer''s plan (EQ, c1, pending) and a budget plan of c6 (EBB)',
  pg_temp.enr('EQ', 'c1', 'payment_arrangement', pg_temp.today(), NULL) || '; ' || pg_temp.terms('EQ', 10.00, false) || '; '
  || pg_temp.inst('EQ-i1', 'EQ', 1, pg_temp.today() - 30, 10.00) || '; '
  || pg_temp.enr('EBB', 'c6', 'budget_billing', pg_temp.today(), NULL));
SELECT pg_temp.refuses_at('P6b a hold naming another customer''s plan',
  format($q$UPDATE public.customer_program_enrollments SET installment_agreement_id = %L WHERE id = %L$q$, pg_temp.id('EQ'), pg_temp.id('EM')), '23514', '[P6a]');
SELECT pg_temp.refuses_at('P6c a hold naming a budget-billing enrollment',
  format($q$UPDATE public.customer_program_enrollments SET installment_agreement_id = %L WHERE id = %L$q$, pg_temp.id('EBB'), pg_temp.id('EM')), '23514', '[P6a]');
SELECT pg_temp.refuses_at('P6d a plan naming a plan (only a medical hold names one)',
  format($q$UPDATE public.customer_program_enrollments SET installment_agreement_id = %L WHERE id = %L$q$, pg_temp.id('EP'), pg_temp.id('EBB')), '23514', '[P6a]');
SELECT pg_temp.admits('P6e the hold names c6''s plan, and is activated',
  format($q$UPDATE public.customer_program_enrollments SET installment_agreement_id = %L WHERE id = %L$q$, pg_temp.id('EP'), pg_temp.id('EM'))
  || '; ' || pg_temp.act('EM'));
SELECT pg_temp.admits('P6f a second plan of c6, pending', pg_temp.enr('EP2', 'c6', 'payment_arrangement', pg_temp.today(), NULL));
SELECT pg_temp.refuses_at('P3c4 an installment moved to another plan (both pending)',
  format($q$UPDATE public.payment_plan_installments SET enrollment_id = %L WHERE id = %L$q$, pg_temp.id('EP2'), pg_temp.id('EQ-i1')), '23514', '[P3c]');
SELECT pg_temp.refuses_at('P6g the hold''s agreement changed',
  format($q$UPDATE public.customer_program_enrollments SET installment_agreement_id = %L WHERE id = %L$q$, pg_temp.id('EP2'), pg_temp.id('EM')), '23514', '[P6b]');
SELECT pg_temp.refuses_at('P6h … or cleared',
  format($q$UPDATE public.customer_program_enrollments SET installment_agreement_id = NULL WHERE id = %L$q$, pg_temp.id('EM')), '23514', '[P6b]');

-- P4 a breach names its cause.
SELECT pg_temp.refuses_at('P4a a breach with no cause', pg_temp.ev('x30', 'EP', 'breached', pg_temp.today()), '23514', '[P4a]');
SELECT pg_temp.refuses_at('P4a2 a cause not on the list',
  pg_temp.ev('x31', 'EP', 'breached', pg_temp.today(), p_cause => 'operator_judgment'), '23514', 'customer_program_enrollment_events_breach_cause_check');
SELECT pg_temp.refuses_at('P4a3 a cause on a move that is not a breach',
  pg_temp.ev('x32', 'EP', 'completed', pg_temp.today(), p_cause => 'new_arrears'), '23514', '[P4a]');
SELECT pg_temp.refuses_at('P4b a missed installment, not named',
  pg_temp.ev('x33', 'EP', 'breached', pg_temp.today(), p_cause => 'missed_installment'), '23514', '[P4b]');
SELECT pg_temp.refuses_at('P4b2 … naming one not yet due',
  pg_temp.ev('x34', 'EP', 'breached', pg_temp.today(), p_cause => 'missed_installment', p_inst => 'EP-i2'), '23514', '[P4b]');
SELECT pg_temp.refuses_at('P4b3 … naming another plan''s installment',
  pg_temp.ev('x35', 'EP', 'breached', pg_temp.today(), p_cause => 'missed_installment', p_inst => 'EQ-i1'), '23514', '[P4b]');
SELECT pg_temp.refuses_at('P4b4 an installment named for a cause that is not a missed installment',
  pg_temp.ev('x36', 'EP', 'breached', pg_temp.today(), p_cause => 'new_arrears', p_inst => 'EP-i1'), '23514', '[P4b]');
SELECT pg_temp.refuses_at('P5a a breach of a program no breach applies to',
  pg_temp.ev('x37', 'EG2', 'breached', pg_temp.today(), p_cause => 'new_arrears'), '23514', '[P5]');
SELECT pg_temp.refuses_at('S5c a breach dated yesterday',
  pg_temp.ev('x38', 'EP', 'breached', pg_temp.today() - 1, p_cause => 'missed_installment', p_inst => 'EP-i1'), '23514', '[S5a]');
SELECT pg_temp.admits('P4c an operator records the missed first installment, today (no supervisor: the rule''s outcome)',
  pg_temp.ev('EP-breach', 'EP', 'breached', pg_temp.today(), 'installment 1 unpaid', p_cause => 'missed_installment', p_inst => 'EP-i1'));
SELECT pg_temp.ok('P4d … breached; the medical hold still protects (composition)',
  pg_temp.st('EP') = 'breached' AND pg_temp.st('EM') = 'active' AND pg_temp.flag('c6'));

-- ============================================================== M loads from the old system before go-live
-- a2 has not gone live: a load may backdate an end and needs no supervisor.
SELECT pg_temp.as_user('b3');
SELECT pg_temp.admits('M2a a2: a load of an old enrollment, activated and ended last year by an operator',
  pg_temp.enr('EL9', 'c9', 'elderly_disabled', DATE '2025-01-01', DATE '2025-12-31', p_tenant => 'a2') || '; '
  || pg_temp.ev('EL9-a', 'EL9', 'active', DATE '2025-01-01', 'loaded from the old system', p_load => true, p_tenant => 'a2') || '; '
  || pg_temp.ev('EL9-c', 'EL9', 'canceled', DATE '2025-06-01', 'loaded from the old system', p_load => true, p_tenant => 'a2'));
SELECT pg_temp.ok('M2b … recorded as a load, by its operator', pg_temp.st('EL9') = 'canceled'
  AND (SELECT bool_and(is_load AND recorded_by = pg_temp.u('b3')) FROM public.customer_program_enrollment_events WHERE enrollment_id = pg_temp.id('EL9')));
SELECT pg_temp.refuses_at('M2c a load still needs a reason',
  pg_temp.enr('EL9b', 'c9', 'budget_billing', DATE '2025-01-01', NULL, p_tenant => 'a2') || '; '
  || pg_temp.ev('EL9b-a', 'EL9b', 'active', DATE '2025-01-01', ' ', p_load => true, p_tenant => 'a2'), '23514', '[S1a]');
SELECT pg_temp.refuses_at('M2d a load still keeps the allowed moves',
  pg_temp.enr('EL9c', 'c9', 'budget_billing', DATE '2025-02-01', NULL, p_tenant => 'a2') || '; '
  || pg_temp.ev('EL9c-a', 'EL9c', 'completed', DATE '2025-03-01', 'loaded', p_load => true, p_tenant => 'a2'), '23514', '[S3]');
-- a1 went live 400 days ago: a load is dated on or before that day.
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('M2e a1: a load dated before go-live, ended by an operator',
  pg_temp.enr('EL1', 'c8', 'regulatory_moratorium', pg_temp.today() - 500, NULL, 'event') || '; '
  || pg_temp.ev('EL1-a', 'EL1', 'active', pg_temp.today() - 500, 'loaded', p_load => true) || '; '
  || pg_temp.ev('EL1-c', 'EL1', 'expired', pg_temp.today() - 410, 'loaded: moratorium lifted', p_load => true));
SELECT pg_temp.admits('M2i a1: a load dated on go-live day itself',
  pg_temp.enr('EL4', 'c4', 'other', pg_temp.today() - 400, NULL, 'event') || '; '
  || pg_temp.ev('EL4-a', 'EL4', 'active', pg_temp.today() - 400, 'loaded', p_load => true));
SELECT pg_temp.admits('M2f a1: a moratorium enrolled the ordinary way', pg_temp.enr('EL2', 'c7', 'regulatory_moratorium', pg_temp.today() - 30, NULL, 'event') || '; ' || pg_temp.act('EL2'));
SELECT pg_temp.refuses_at('M2g … a "load" dated after go-live (the go-live exception is spent)',
  pg_temp.ev('x40', 'EL2', 'expired', pg_temp.today() - 1, 'loaded', p_load => true), '23514', '[M2]');
SELECT pg_temp.refuses_at('M2h … a load dated today',
  pg_temp.ev('x41', 'EL2', 'canceled', pg_temp.today(), 'loaded', p_load => true), '23514', '[M2]');

-- ============================================================== C carried rules
SELECT pg_temp.admits('C1a a medical hold with no certificate, pending', pg_temp.enr('EMX', 'c7', 'medical_certificate', pg_temp.today(), pg_temp.today() + 20));
SELECT pg_temp.refuses_at('C1b … not activated (-19, CI-062, on the event path)', pg_temp.act('EMX'), '23514', 'CI-062');
SELECT pg_temp.refuses_at('C2 a retired type (-24)',
  pg_temp.enr('EAP', 'c7', 'agency_pledge', pg_temp.today(), NULL), '23514', 'agency_pledges row');
SELECT pg_temp.refuses_at('C3 a retired type (-25)',
  pg_temp.enr('EPD', 'c7', 'pending_dispute', pg_temp.today(), NULL), '23514', 'pending_dispute is retired');
-- CI-064: c7 has the moratorium (EL2); add two more protections, end one.
SELECT pg_temp.admits('C4a c7: elderly and SCRA as well',
  pg_temp.enr('EK1', 'c7', 'elderly_disabled', pg_temp.today() - 10, pg_temp.today() + 100) || '; ' || pg_temp.act('EK1') || '; '
  || pg_temp.enr('EK2', 'c7', 'military_deployment_scra', pg_temp.today() - 10, NULL, 'event') || '; ' || pg_temp.act('EK2'));
SELECT pg_temp.as_user('b2');
SELECT pg_temp.admits('C4b … one ended by a supervisor', pg_temp.ev('EK1-end', 'EK1', 'canceled', pg_temp.today(), p_evidence => 'customer request form 77'));
SELECT pg_temp.ok('C4c … the others still protect (composition, not precedence)', pg_temp.flag('c7'));
SELECT pg_temp.admits('C4d … all ended',
  pg_temp.ev('EK2-end', 'EK2', 'expired', pg_temp.today(), p_evidence => 'orders ended') || '; '
  || pg_temp.ev('EL2-end', 'EL2', 'expired', pg_temp.today(), p_evidence => 'commission order lifted'));
SELECT pg_temp.ok('C4e … the flag follows (E4)', NOT pg_temp.flag('c7'));
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('C5 the flag is still never written directly (-26 E4)',
  format($q$UPDATE public.customers SET do_not_disconnect = true WHERE id = %L$q$, pg_temp.u('c7')), '23514', '[E4]');

-- ============================================================== H tenancy, invariants
SELECT pg_temp.refuses_at('H1 an event naming another utility''s enrollment',
  pg_temp.ev('x50', 'EL9', 'canceled', pg_temp.today(), p_evidence => 'x'), '23514', '[S1e]');
SELECT pg_temp.as_user('b3');
SELECT pg_temp.ok('H2 a2 sees none of a1''s events, terms or installments',
  NOT EXISTS (SELECT 1 FROM public.customer_program_enrollment_events WHERE tenant_id = pg_temp.u('a1'))
  AND NOT EXISTS (SELECT 1 FROM public.payment_plan_terms WHERE tenant_id = pg_temp.u('a1'))
  AND NOT EXISTS (SELECT 1 FROM public.payment_plan_installments WHERE tenant_id = pg_temp.u('a1')));
SELECT pg_temp.ok('H3 … nor a1''s enrollments past their end',
  NOT EXISTS (SELECT 1 FROM public.enrollments_past_end(pg_temp.u('a1'), pg_temp.today() + 1)));
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('H4 terms naming an enrollment of another utility',
  format($q$INSERT INTO public.payment_plan_terms (enrollment_id, tenant_id, covered_amount, current_bills_required) VALUES (%L, %L, 5.00, true)$q$,
         pg_temp.id('EL9b'), pg_temp.u('a1')), '23514', '[P3d]');
SELECT pg_temp.refuses_at('S1c2 an event with no session user',
  'SELECT set_config(''app.user_id'', '''', true); ' || pg_temp.ev('x51', 'EF', 'canceled', pg_temp.today()), '23514', '[S1c]');
SELECT pg_temp.as_user('b1');

RESET ROLE;
SELECT pg_temp.admits('H5a -33''s invariants hold', $q$SELECT public.assert_enrollment_guard_invariants()$q$);
SELECT pg_temp.refuses_at('H5b … and catch a guard switched to ORIGIN only',
  $q$ALTER TABLE public.customer_program_enrollment_events ENABLE TRIGGER ALL; SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'trigger');
SELECT pg_temp.refuses_at('H5c … an update granted on events',
  $q$GRANT UPDATE ON public.customer_program_enrollment_events TO tally_app; SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'grants');
SELECT pg_temp.admits('H5d the earlier patches'' invariants hold with -33',
  $q$SELECT public.assert_collections_guard_invariants(), public.assert_dispute_guard_invariants(), public.assert_suspense_pledge_guard_invariants(), public.assert_tenant_isolation_invariants(), public.assert_no_hard_delete_invariants()$q$);

SELECT 'battery-33: all checks passed' AS result;
ROLLBACK;

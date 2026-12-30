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
--   M  loads before go-live (M2, M3)        C  carried rules (-19, -24, -25, -26, CI-064)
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
--     platform): r2, a load is recorded on or before it (today), or the
--     utility has none yet [M2].
-- What one transaction cannot show (two renewals of one predecessor, a
-- cancel racing a renewal, an installment edit racing an activation) is in
-- races/enrollments-33.sh.
--
-- r2 (review round 1; application/enrollments-build-2026-12-16/v5.4.2-33-r2-plan.md):
--   * the trigger fills an event's id: events are found by enrollment and
--     move, never by a chosen id; the ON CONFLICT shape for an activation, a
--     completion and a renewal (S1j-S1l, plan item 1);
--   * a move out of active is dated today: never later (any move), never
--     earlier (except a load) [S5a] (item 2);
--   * a protective completion needs a supervisor and evidence (item 3);
--   * loads close at go-live and never follow live history [M2, M3] (item 4);
--   * a renewal's identity, and a renewal that ends a protection earlier,
--     checked by the event path itself, also under replica mode
--     [S6c, S6d, S6e]; the customer frozen always [F1] (items 5, 6, 8);
--   * a pending type fixed once something hangs on it [F2] (item 7);
--   * the invariant pins column grants, NOT NULL, two older constraints and
--     program_types' grants (item 10); V5 split, F2a's type, P4b2's label,
--     future-dated S4o, S4s (item 11).
-- r3 (review round 2; .../v5.4.2-33-r3-plan.md):
--   * one active per type checked by the event path, also under replica
--     mode [S6f] (item 1);
--   * the load window stays closed once any go-live has passed, though the
--     date is moved later or cleared [M2] (item 2);
--   * a breach for new arrears or late payments cites its evidence [P4c]
--     (item 3, Ryan 2026-12-17); a plan's first installment is due on or
--     after its start [P3f] (item 4);
--   * a check for each r2 guard that had none (item 5); the invariant pins
--     the enrollments' NOT NULL, the events' indexes, and the go-live
--     history recorder (item 6).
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
         -- v5.4.2-37 (R6): a medical hold carries its terms: the statement arrived the day it starts, for 20 days.
      || CASE WHEN p_type = 'medical_certificate' THEN format($q$; INSERT INTO public.medical_hold_terms (enrollment_id, tenant_id, request_received_on, statement_received_on, hold_days, state_code, service_type,
                     system_kind, customer_class, disconnect_rule_id, disconnect_tariff_id)
                   VALUES (%L, %L, %L, %L, 20, 'TX', 'gas', 'distribution', 'residential',
                     (SELECT r.id FROM public.disconnect_rules r WHERE r.state_code = 'TX' AND r.service_type = 'gas' AND r.customer_class = 'residential' AND r.ground = 'nonpayment' AND 'municipal' = ANY (r.owner_types) AND r.effective_to IS NULL),
                     md5('cut-off tariff/B33')::uuid)$q$, pg_temp.id(p_name), pg_temp.u(p_tenant), p_start, p_start)
         ELSE '' END
$$;
-- ev(): a status event, as SQL.
CREATE FUNCTION pg_temp.ev(p_name text, p_enr text, p_to text, p_eff date,
                           p_reason text DEFAULT 'bat33 reason', p_evidence text DEFAULT NULL,
                           p_notice text DEFAULT NULL, p_notice_on date DEFAULT NULL,
                           p_cause text DEFAULT NULL, p_inst text DEFAULT NULL,
                           p_load boolean DEFAULT false, p_tenant text DEFAULT 'a1',
                           p_comm text DEFAULT NULL) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_program_enrollment_events (id, tenant_id, enrollment_id, to_status, effective_date, reason,
                     evidence_ref, notice_ref, notice_sent_on, breach_cause, installment_id, is_load, notice_communication_id)
                   VALUES (%L, %L, %L, %L, %L, %L, %L, %L, %L, %L, %L, %L, %L)$q$,
                pg_temp.id(p_name), pg_temp.u(p_tenant), pg_temp.id(p_enr), p_to, p_eff, p_reason,
                p_evidence, p_notice, p_notice_on, p_cause, pg_temp.id(p_inst), p_load, pg_temp.id(p_comm))
$$;
-- act(): activate an enrollment on its start date (read when the statement
-- runs, so an enrollment created earlier in the same string is seen).
CREATE FUNCTION pg_temp.act(p_enr text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_program_enrollment_events (id, tenant_id, enrollment_id, to_status, effective_date, reason)
                   SELECT %L, e.tenant_id, e.id, 'active', e.effective_start_date, 'bat33 reason'
                     FROM public.customer_program_enrollments e WHERE e.id = %L$q$,
                pg_temp.id('act/' || p_enr), pg_temp.id(p_enr))
$$;
-- age_active(): r4, as owner: the enrollment's activation recorded p_days ago
-- (the battery runs in one transaction, so every event is recorded today).
CREATE FUNCTION pg_temp.age_active(p_enr text, p_days int) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  ALTER TABLE public.customer_program_enrollment_events DISABLE TRIGGER b_enforce_enrollment_event_append_only;
  UPDATE public.customer_program_enrollment_events SET recorded_at = recorded_at - make_interval(days => p_days)
   WHERE enrollment_id = pg_temp.id(p_enr) AND to_status = 'active';
  ALTER TABLE public.customer_program_enrollment_events ENABLE ALWAYS TRIGGER b_enforce_enrollment_event_append_only;
END $$;
-- age_history(): r5, as owner: a tenant's go-live recorder rows dated p_days earlier.
CREATE FUNCTION pg_temp.age_history(p_tenant text, p_days int) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  ALTER TABLE public.tenant_configuration_history DISABLE TRIGGER enforce_tenant_configuration_history_immutable;
  UPDATE public.tenant_configuration_history SET effective_from = effective_from - make_interval(days => p_days)
   WHERE tenant_id = pg_temp.u(p_tenant) AND config_key = 'cutover_date';
  ALTER TABLE public.tenant_configuration_history ENABLE ALWAYS TRIGGER enforce_tenant_configuration_history_immutable;
END $$;
-- terms(), inst(): a payment plan's terms and an installment, as SQL.
-- v5.4.2-35 (R5): the terms cite the plan law and T1's plan tariff, without
-- which a plan is not activated.
CREATE FUNCTION pg_temp.terms(p_enr text, p_amount numeric, p_current boolean) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.payment_plan_terms (enrollment_id, tenant_id, covered_amount, current_bills_required,
                     state_code, service_type, system_kind, customer_class, plan_rule_id, plan_tariff_id)
                   VALUES (%L, %L, %L, %L, 'TX', 'gas', 'distribution', 'residential',
                     (SELECT r.id FROM public.payment_plan_rules r WHERE r.state_code = 'TX' AND r.service_type = 'gas' AND r.customer_class = 'residential' AND 'municipal' = ANY (r.owner_types) AND r.effective_to IS NULL),
                     md5('tariff/B33')::uuid)$q$,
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

-- ev_oc(): an event inserted ON CONFLICT (id) DO NOTHING, reusing an existing event's id (r2 item 1).
CREATE FUNCTION pg_temp.ev_oc(p_enr text, p_to text, p_reason text DEFAULT 'bat33 on conflict') RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format($q$INSERT INTO public.customer_program_enrollment_events (id, tenant_id, enrollment_id, to_status, effective_date, reason)
                   SELECT (SELECT min(v.id::text)::uuid FROM public.customer_program_enrollment_events v WHERE v.enrollment_id = %L),
                          e.tenant_id, e.id, %L, CASE WHEN %L = 'active' THEN e.effective_start_date ELSE (now() AT TIME ZONE 'UTC')::date END, %L
                     FROM public.customer_program_enrollments e WHERE e.id = %L
                   ON CONFLICT (id) DO NOTHING$q$,
                pg_temp.id('EA'), p_to, p_to, p_reason, pg_temp.id(p_enr))
$$;
CREATE FUNCTION pg_temp.has_ev(p_enr text, p_to text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM public.customer_program_enrollment_events WHERE enrollment_id = pg_temp.id(p_enr) AND to_status = p_to)
$$;

DO $$
DECLARE f regprocedure;
BEGIN
  FOR f IN SELECT p.oid::regprocedure FROM pg_proc p WHERE p.pronamespace = pg_my_temp_schema() LOOP
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app', f);
  END LOOP;
END $$;

-- r4 (review round 3; .../v5.4.2-33-r4-plan.md):
--   * a missed installment fell due on or after the day the plan was
--     recorded active, and before the breach [P4b] (item 1, Ryan 2026-12-19);
--     P3f withdrawn. Plans recorded "days ago" are made so by aging their
--     activation event's recorded_at as owner (pg_temp.age_active);
--   * the load window's closure is a stored fact written at once by a
--     trigger on tenants [M2] (items 2-4): one statement moving a passed
--     go-live and loading; typed history read by nothing; a go-live typed in
--     the past and corrected the same day. Tenants a4, a6, a9 are made with
--     the go-live recorder off, standing for go-lives set before today.
-- r5 (review round 4; .../v5.4.2-33-r5-plan.md): the closing trigger reads
--   the latest recorder row; tenants aa, ab, ac have recorder rows aged to
--   earlier days as owner (pg_temp.age_history): aa's go-live set 60 days
--   ago (the main branch, M2x); ab's earlier go-live retyped and corrected
--   today (M2y); ac's go-live changed today while the recorder was off, its
--   latest row naming another date: closes (M2z). P4k: an
--   installment due one day before the recorded day.
-- r6 (review round 5): M2x1, a go-live recorded yesterday, passed, moved
--   today (Opus S1: the "set today" edge one day out).
-- ============================================================== fixtures (owner)
-- a1 went live 400 days ago; a2 has not gone live; a3 goes live today.
INSERT INTO public.tenants (id, name, slug, cutover_date) VALUES
  (pg_temp.u('a1'), 'T1 City Gas 33', 'bat33-t1', pg_temp.today() - 400),
  (pg_temp.u('a2'), 'T2 Gas 33', 'bat33-t2', NULL),
  (pg_temp.u('a3'), 'T3 Gas 33', 'bat33-t3', pg_temp.today()),
  (pg_temp.u('a5'), 'T5 Gas 33', 'bat33-t5', pg_temp.today() + 30),
  (pg_temp.u('a7'), 'T7 Gas 33', 'bat33-t7', pg_temp.today() - 5),
  (pg_temp.u('a8'), 'T8 Gas 33', 'bat33-t8', pg_temp.today() - 1);
INSERT INTO public.tenants (id, name, slug, cutover_date) VALUES
  (pg_temp.u('aa'), 'TA Gas 33', 'bat33-ta', pg_temp.today() - 50),
  (pg_temp.u('ab'), 'TB Gas 33', 'bat33-tb', pg_temp.today() - 5),
  (pg_temp.u('ac'), 'TC Gas 33', 'bat33-tc', pg_temp.today() + 30),
  (pg_temp.u('ad'), 'TD Gas 33', 'bat33-td', pg_temp.today() - 5);
-- ab: go-live moved later (no closure: set today), then both rows aged.
UPDATE public.tenants SET cutover_date = pg_temp.today() + 30 WHERE id = pg_temp.u('ab');
SELECT pg_temp.age_history('aa', 60);
SELECT pg_temp.age_history('ad', 1);
SELECT pg_temp.age_history('ab', 150);
-- ac: recorded today+30 today, then changed to today-5 with the recorder off
-- (when that date was set is unknown: the latest row names another).
ALTER TABLE public.tenants DISABLE TRIGGER trg_record_tenant_configuration_change;
UPDATE public.tenants SET cutover_date = pg_temp.today() - 5 WHERE id = pg_temp.u('ac');
INSERT INTO public.tenants (id, name, slug, cutover_date) VALUES
  (pg_temp.u('a4'), 'T4 Gas 33', 'bat33-t4', pg_temp.today() - 300),
  (pg_temp.u('a6'), 'T6 Gas 33', 'bat33-t6', pg_temp.today()),
  (pg_temp.u('a9'), 'T9 Gas 33', 'bat33-t9', pg_temp.today() - 300);
ALTER TABLE public.tenants ENABLE ALWAYS TRIGGER trg_record_tenant_configuration_change;
-- v5.4.2-35 (R5): T1 is a Texas city's gas system with a payment-plan tariff.
INSERT INTO public.places (id, kind_code, state_code, place_code, name, parent_place_id, effective_from, source_note)
SELECT md5('place/B33')::uuid, 'municipality', 'TX', 'TX-B33', 'Fixture city B33', s.id, DATE '2000-01-01', 'test fixture'
  FROM public.places s WHERE s.kind_code = 'state' AND s.state_code = 'TX';
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, owning_place_id, effective_from, evidence_reference, evidence_date)
VALUES (pg_temp.u('a1'), 'gas', 'distribution', 'TX', 'municipal', false, md5('place/B33')::uuid, DATE '2000-01-01', 'Fixture charter', DATE '2000-01-01');
INSERT INTO public.payment_plan_tariffs (id, tenant_id, state_code, service_type, system_kind, customer_class, effective_from, tariff_reference, terms_kind, terms_version, terms_source)
VALUES (md5('tariff/B33')::uuid, pg_temp.u('a1'), 'TX', 'gas', 'distribution', 'residential', DATE '2020-01-01', 'Fixture tariff', 'payment_plan_tariff', 1, '{"citation": "Battery tariff, payment plans", "breach": {"missed_installments": 1, "new_arrears": {"kind": "any"}, "late_current_bills": {"kind": "not_a_trigger"}}, "grace_days": 0, "on_breach": {"full_balance_due": true}, "one_time_penalty": {"kind": "none"}}');
-- v5.4.2-37 (R6): and a cut-off tariff for nonpayment, which its medical holds are granted under.
INSERT INTO public.disconnect_tariffs (id, tenant_id, state_code, service_type, system_kind, customer_class, ground, effective_from, tariff_reference, terms_kind, terms_version, terms_source)
VALUES (md5('cut-off tariff/B33')::uuid, pg_temp.u('a1'), 'TX', 'gas', 'distribution', 'residential', 'nonpayment', DATE '2020-01-01', 'Fixture tariff', 'disconnect_tariff', 1, '{"citation": "Fixture tariff", "notices": {"kind": "steps", "steps": [{"id": "n1", "notice": "disconnection_notice", "channels": ["mail"], "languages": ["en"], "contents": ["dispute_route"], "wait": {"count": 10, "unit": "calendar_days"}, "wait_until": "cutoff", "good_for": {"kind": "no_limit"}}]}, "earliest": {"kind": "none"}, "closed_days": {"kind": "none"}, "weather": {"kind": "none"}, "medical": {"kind": "rule", "file_within": {"count": 5, "unit": "working_days", "from": "due_date"}, "hold": {"days": 20, "from": "receipt", "shorter_by_agreement": false}, "renewals": 0, "plan_required": false, "on_plan_breach": "hold_stands"}, "pledge": {"kind": "none"}, "debts": {"codes": ["previous_occupant"]}, "stops": {"notice": ["bankruptcy_stay"], "disconnect_order": ["bankruptcy_stay", "elderly_due_date_delay", "medical_hold", "non_disconnectable_debt", "notice_sequence_incomplete"], "disconnect_execute": ["bankruptcy_stay", "elderly_due_date_delay", "medical_hold", "non_disconnectable_debt", "notice_sequence_incomplete"]}, "floor": {"kind": "none"}, "charge": {"kind": "none"}}');
INSERT INTO public.users (id, tenant_id, display_name, email, role, is_active) VALUES
  (pg_temp.u('b1'), pg_temp.u('a1'), 'Op1', 'op1@bat33.test', 'operator', true),
  (pg_temp.u('b2'), pg_temp.u('a1'), 'Sup1', 'sup1@bat33.test', 'tenant_admin', true),
  (pg_temp.u('b3'), pg_temp.u('a2'), 'Op3', 'op3@bat33.test', 'operator', true),
  (pg_temp.u('b4'), pg_temp.u('a2'), 'Plat', 'plat@bat33.test', 'platform_admin', true),
  (pg_temp.u('b5'), pg_temp.u('a1'), 'SupGone', 'supgone@bat33.test', 'tenant_admin', false),
  (pg_temp.u('b6'), pg_temp.u('a2'), 'Sup2', 'sup2@bat33.test', 'tenant_admin', true),
  (pg_temp.u('b7'), pg_temp.u('a3'), 'Op7', 'op7@bat33.test', 'operator', true),
  (pg_temp.u('b8'), pg_temp.u('a4'), 'Op8', 'op8@bat33.test', 'operator', true),
  (pg_temp.u('b9'), pg_temp.u('a5'), 'Op9', 'op9@bat33.test', 'operator', true),
  (pg_temp.u('ba'), pg_temp.u('a6'), 'OpA', 'opa@bat33.test', 'operator', true),
  (pg_temp.u('bb'), pg_temp.u('a7'), 'OpB', 'opb@bat33.test', 'operator', true),
  (pg_temp.u('bc'), pg_temp.u('a8'), 'OpC', 'opc@bat33.test', 'operator', true),
  (pg_temp.u('bd'), pg_temp.u('a9'), 'OpD', 'opd@bat33.test', 'operator', true),
  (pg_temp.u('be'), pg_temp.u('aa'), 'OpE', 'ope@bat33.test', 'operator', true),
  (pg_temp.u('bf'), pg_temp.u('ab'), 'OpF', 'opf@bat33.test', 'operator', true),
  (pg_temp.u('b0'), pg_temp.u('ac'), 'Op0', 'op0@bat33.test', 'operator', true),
  (pg_temp.u('c0'), pg_temp.u('ad'), 'Op4', 'op4@bat33.test', 'operator', true);
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES
  (pg_temp.u('c1'), pg_temp.u('a1'), 'B33-C1', 'residential'),
  (pg_temp.u('c2'), pg_temp.u('a1'), 'B33-C2', 'residential'),
  (pg_temp.u('c3'), pg_temp.u('a1'), 'B33-C3', 'residential'),
  (pg_temp.u('c4'), pg_temp.u('a1'), 'B33-C4', 'residential'),
  (pg_temp.u('c5'), pg_temp.u('a1'), 'B33-C5', 'residential'),
  (pg_temp.u('c6'), pg_temp.u('a1'), 'B33-C6', 'residential'),
  (pg_temp.u('c7'), pg_temp.u('a1'), 'B33-C7', 'residential'),
  (pg_temp.u('c8'), pg_temp.u('a1'), 'B33-C8', 'residential'),
  (pg_temp.u('c9'), pg_temp.u('a2'), 'B33-C9', 'residential'),
  (pg_temp.u('ca'), pg_temp.u('a1'), 'B33-CA', 'residential'),
  (pg_temp.u('cb'), pg_temp.u('a1'), 'B33-CB', 'residential'),
  (pg_temp.u('cc'), pg_temp.u('a1'), 'B33-CC', 'residential'),
  (pg_temp.u('ce'), pg_temp.u('a1'), 'B33-CE', 'residential'),
  (pg_temp.u('cf'), pg_temp.u('a1'), 'B33-CF', 'residential'),
  (pg_temp.u('d1'), pg_temp.u('a1'), 'B33-D1', 'residential'),
  (pg_temp.u('d2'), pg_temp.u('a1'), 'B33-D2', 'residential'),
  (pg_temp.u('d3'), pg_temp.u('a1'), 'B33-D3', 'residential'),
  (pg_temp.u('d4'), pg_temp.u('a1'), 'B33-D4', 'residential'),
  (pg_temp.u('d5'), pg_temp.u('a1'), 'B33-D5', 'residential'),
  (pg_temp.u('d6'), pg_temp.u('a2'), 'B33-D6', 'residential'),
  (pg_temp.u('d7'), pg_temp.u('a3'), 'B33-D7', 'residential'),
  (pg_temp.u('d8'), pg_temp.u('a4'), 'B33-D8', 'residential'),
  (pg_temp.u('d9'), pg_temp.u('a5'), 'B33-D9', 'residential'),
  (pg_temp.u('da'), pg_temp.u('a6'), 'B33-DA', 'residential'),
  (pg_temp.u('db'), pg_temp.u('a1'), 'B33-DB', 'residential'),
  (pg_temp.u('dc'), pg_temp.u('a1'), 'B33-DC', 'residential'),
  (pg_temp.u('dd'), pg_temp.u('a1'), 'B33-DD', 'residential'),
  (pg_temp.u('de'), pg_temp.u('a7'), 'B33-DE', 'residential'),
  (pg_temp.u('df'), pg_temp.u('a8'), 'B33-DF', 'residential'),
  (pg_temp.u('d0'), pg_temp.u('a9'), 'B33-D0', 'residential'),
  (pg_temp.u('e1'), pg_temp.u('aa'), 'B33-E1', 'residential'),
  (pg_temp.u('e2'), pg_temp.u('ab'), 'B33-E2', 'residential'),
  (pg_temp.u('e3'), pg_temp.u('ac'), 'B33-E3', 'residential'),
  (pg_temp.u('e4'), pg_temp.u('a1'), 'B33-E4', 'residential'),
  (pg_temp.u('e5'), pg_temp.u('ad'), 'B33-E5', 'residential');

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
-- r2 (Codex S4): one privilege per call; a list passes if any one is held.
SELECT pg_temp.ok('V5 the app writes plans while pending, and never deletes them (P3)',
  has_table_privilege('tally_app', 'public.payment_plan_terms', 'INSERT')
  AND has_table_privilege('tally_app', 'public.payment_plan_terms', 'UPDATE')
  AND has_table_privilege('tally_app', 'public.payment_plan_terms', 'SELECT')
  AND has_table_privilege('tally_app', 'public.payment_plan_installments', 'INSERT')
  AND has_table_privilege('tally_app', 'public.payment_plan_installments', 'UPDATE')
  AND has_table_privilege('tally_app', 'public.payment_plan_installments', 'SELECT')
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
     FROM public.customer_program_enrollment_events WHERE enrollment_id = pg_temp.id('EA') AND to_status = 'active')
  AND pg_temp.st('EA') = 'active' AND pg_temp.flag('c1'));
SELECT pg_temp.refuses_state('S1f the app updates an event', format($q$UPDATE public.customer_program_enrollment_events SET reason = 'x' WHERE enrollment_id = %L$q$, pg_temp.id('EA')), '42501');
SELECT pg_temp.refuses_state('S1g the app deletes an event', format($q$DELETE FROM public.customer_program_enrollment_events WHERE enrollment_id = %L$q$, pg_temp.id('EA')), '42501');
-- r2 item 1 (Codex B1, Fable B1): ON CONFLICT DO NOTHING with an existing
-- event's id must not move a status and drop the event that moved it.
SELECT pg_temp.admits('S1j an activation inserted ON CONFLICT (id) DO NOTHING with an existing event''s id',
  pg_temp.enr('EOC1', 'd3', 'budget_billing', pg_temp.today(), NULL) || '; ' || pg_temp.ev_oc('EOC1', 'active'));
SELECT pg_temp.ok('S1j2 … moved, and its event kept', pg_temp.st('EOC1') = 'active' AND pg_temp.has_ev('EOC1', 'active'));
SELECT pg_temp.admits('S1k a completion, the same shape', pg_temp.ev_oc('EOC1', 'completed'));
SELECT pg_temp.ok('S1k2 … moved, and its event kept', pg_temp.st('EOC1') = 'completed' AND pg_temp.has_ev('EOC1', 'completed'));
SELECT pg_temp.admits('S1l a renewal, the same shape',
  pg_temp.enr('EOC3', 'd5', 'elderly_disabled', pg_temp.today() - 10, pg_temp.today() + 10) || '; ' || pg_temp.act('EOC3') || '; '
  || pg_temp.enr('EOC4', 'd5', 'elderly_disabled', pg_temp.today(), pg_temp.today() + 100, p_sup => 'EOC3') || '; ' || pg_temp.ev_oc('EOC4', 'active'));
SELECT pg_temp.ok('S1l2 … both moved, both events kept',
  pg_temp.st('EOC3') = 'superseded' AND pg_temp.st('EOC4') = 'active'
  AND pg_temp.has_ev('EOC3', 'superseded') AND pg_temp.has_ev('EOC4', 'active'));
SELECT pg_temp.ok('S1e2 … the database chose the event''s id, not the caller''s',
  NOT EXISTS (SELECT 1 FROM public.customer_program_enrollment_events WHERE id = pg_temp.id('act/EA')));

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
-- r2 item 2 (Opus B1, Fable S1, Codex B3): the move applies now, so it is dated now.
SELECT pg_temp.refuses_at('S5d … dated tomorrow (it would take effect today)',
  pg_temp.ev('x16b', 'EA', 'canceled', pg_temp.today() + 1, p_evidence => 'letter 2026-12-01'), '23514', '[S5a]');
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
SELECT pg_temp.refuses_at('S4i2 a lapse dated after a distant end date, its notice "sent" in the future (r2 item 2)',
  pg_temp.ev('x20b', 'ED', 'expired', pg_temp.today() + 31, p_notice => 'N-1', p_notice_on => pg_temp.today() + 1), '23514', '[S5a]');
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
-- v5.4.2-34 (N3, -33 R3): after go-live a protective calendar lapse cites the
-- lapse notice that was sent, as a communication; the database fills its
-- reference and day from it. The utility's lapse wording, approved by its
-- supervisor, and the notice sent to C3 five days ago:
SELECT pg_temp.as_user('b2');
SELECT pg_temp.admits('S4o0 the utility''s lapse-notice wording, approved', format($q$
  INSERT INTO public.notice_templates (id, tenant_id, template_key, kind, title, answers_rule_ref)
  VALUES (%1$L, %2$L, 'lapse_notice', 'lapse_notice', 'bat33 lapse notice', 'Tariff §9');
  INSERT INTO public.notice_template_versions (id, tenant_id, template_id, version_number, effective_start)
  VALUES (%3$L, %2$L, %1$L, 1, DATE '2020-01-01');
  INSERT INTO public.notice_template_variants (id, tenant_id, version_id, language, format, content_ref, content_sha256)
  VALUES (%4$L, %2$L, %3$L, 'en', 'standard', 's3://bat33/lapse-v1-en', md5('v1') || md5('xv1'));
  UPDATE public.notice_template_versions SET status = 'approved' WHERE id = %3$L$q$,
  pg_temp.id('TL'), pg_temp.u('a1'), pg_temp.id('VL1'), pg_temp.id('VL1en')));
-- v5.4.2-34 r2 (L2d): nothing goes out in wording before its approval; the
-- fixture dates the approval a year back (the owner sets the guard aside for
-- that statement only).
RESET ROLE;
ALTER TABLE public.notice_template_versions DISABLE TRIGGER a_enforce_notice_template_version;
UPDATE public.notice_template_versions SET approved_at = approved_at - interval '365 days' WHERE id = pg_temp.id('VL1');
ALTER TABLE public.notice_template_versions ENABLE ALWAYS TRIGGER a_enforce_notice_template_version;
SET ROLE tally_app;
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('S4o1 … the lapse notice sent to C3 five days ago', format($q$
  INSERT INTO public.communications (id, tenant_id, customer_id, kind, channel, template_variant_id, language, format, address_used,
                                     content_ref, content_sha256, sent_at)
  VALUES (%L, %L, %L, 'lapse_notice', 'mail', %L, 'en', 'standard', '3 Main, Brenham TX 77833', 's3://bat33/c/LN3', md5('LN3') || md5('xLN3'), now() - interval '5 days')$q$,
  pg_temp.id('LN3'), pg_temp.u('a1'), pg_temp.u('c3'), pg_temp.id('VL1en')));
SELECT pg_temp.refuses_at('S4o2 … the lapse with a reference and a day but not the communication',
  pg_temp.ev('x25b', 'EC', 'expired', pg_temp.today(), p_notice => 'N-3', p_notice_on => pg_temp.today() - 5), '23514', '[N3]');
SELECT pg_temp.admits('S4o … an operator records the lapse, the notice sent before',
  pg_temp.ev('EC-end', 'EC', 'expired', pg_temp.today(), p_notice => 'N-3', p_comm => 'LN3'));
SELECT pg_temp.ok('S4o3 … its notice day is the communication''s',
  (SELECT notice_sent_on = ((now() - interval '5 days') AT TIME ZONE 'UTC')::date AND notice_ref = 'N-3' AND notice_communication_id = pg_temp.id('LN3')
     FROM public.customer_program_enrollment_events WHERE enrollment_id = pg_temp.id('EC') AND to_status = 'expired'));
SELECT pg_temp.ok('S4p … lapsed, unprotected, no longer listed',
  pg_temp.st('EC') = 'expired' AND NOT pg_temp.flag('c3')
  AND NOT EXISTS (SELECT 1 FROM public.enrollments_past_end(pg_temp.u('a1'), pg_temp.today()) p WHERE p.enrollment_id = pg_temp.id('EC')));
SELECT pg_temp.admits('S4q a calendar enrollment with no end date', pg_temp.enr('EN', 'c8', 'military_deployment_scra', pg_temp.today() - 5, NULL) || '; ' || pg_temp.act('EN'));
SELECT pg_temp.refuses_at('S4r … cannot lapse (it has no end; end it by a cancel)',
  pg_temp.ev('x26', 'EN', 'expired', pg_temp.today(), p_notice => 'N-4', p_notice_on => pg_temp.today() - 5), '23514', '[S4d]');
-- r2 item 3 (Opus B2, Fable B3): completing a protection lifts it like a
-- cancel: a supervisor and evidence; dated today.
SELECT pg_temp.refuses_at('S5b a completion dated yesterday', pg_temp.ev('x27', 'ED', 'completed', pg_temp.today() - 1), '23514', '[S5a]');
SELECT pg_temp.refuses_at('S4s an operator records a protection''s completion', pg_temp.ev('x27b', 'ED', 'completed', pg_temp.today(), 'program finished'), '23514', '[S4a]');
SELECT pg_temp.as_user('b2');
SELECT pg_temp.refuses_at('S4s2 … a supervisor, no evidence', pg_temp.ev('x27c', 'ED', 'completed', pg_temp.today(), 'program finished'), '23514', '[S4b]');
SELECT pg_temp.refuses_at('S4s3 … a supervisor with evidence, dated tomorrow',
  pg_temp.ev('x27d', 'ED', 'completed', pg_temp.today() + 1, 'program finished', p_evidence => 'renewal declined form 12'), '23514', '[S5a]');
SELECT pg_temp.admits('S4s4 … a supervisor with evidence, today',
  pg_temp.ev('ED-end', 'ED', 'completed', pg_temp.today(), 'program finished', p_evidence => 'renewal declined form 12'));
SELECT pg_temp.ok('S4t … completed', pg_temp.st('ED') = 'completed' AND NOT pg_temp.flag('c4'));
SELECT pg_temp.as_user('b1');
-- A program that protects nothing: an operator, reason only, but dated today too.
SELECT pg_temp.admits('S4u0 budget billing (not protective) enrolled and active',
  pg_temp.enr('EF0', 'c4', 'budget_billing', pg_temp.today() - 60, NULL) || '; ' || pg_temp.act('EF0'));
SELECT pg_temp.refuses_at('S5e … its end backdated (every move out of active is dated today)',
  pg_temp.ev('x27e', 'EF0', 'canceled', pg_temp.today() - 3, 'customer asked'), '23514', '[S5a]');
SELECT pg_temp.admits('S4u … ended by an operator today, no evidence',
  pg_temp.ev('EF0-end', 'EF0', 'canceled', pg_temp.today(), 'customer asked'));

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
          AND v.recorded_by = pg_temp.u('b1') AND strpos(v.reason, pg_temp.id('EG2')::text) > 0
          AND v.effective_date = pg_temp.today()) = 1);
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
-- r2 item 6 (Fable S2): a renewal whose protection ends earlier than its
-- active predecessor's is a lift: a supervisor and evidence.
SELECT pg_temp.admits('S6j0 ES1 (ends in 60 days) active; ES2 renews it, ending in 30',
  pg_temp.enr('ES1', 'ca', 'elderly_disabled', pg_temp.today() - 100, pg_temp.today() + 60) || '; ' || pg_temp.act('ES1') || '; '
  || pg_temp.enr('ES2', 'ca', 'elderly_disabled', pg_temp.today(), pg_temp.today() + 30, p_sup => 'ES1'));
SELECT pg_temp.refuses_at('S6j an operator activates the shorter renewal', pg_temp.act('ES2'), '23514', '[S6d]');
SELECT pg_temp.as_user('b2');
SELECT pg_temp.refuses_at('S6k … a supervisor, no evidence', pg_temp.act('ES2'), '23514', '[S6e]');
SELECT pg_temp.admits('S6l … a supervisor with evidence',
  pg_temp.ev('ES2-a', 'ES2', 'active', pg_temp.today(), 'shorter renewal', p_evidence => 'eligibility letter 4'));
SELECT pg_temp.ok('S6m … ES1 superseded, ES2 active, still protected', pg_temp.st('ES1') = 'superseded' AND pg_temp.st('ES2') = 'active' AND pg_temp.flag('ca'));
SELECT pg_temp.as_user('b1');
-- ET1 has an expected end date, but ends only on its event: any calendar end
-- is earlier, even one after that date.
SELECT pg_temp.refuses_at('S6n an event-terminated stay renewed by one with a calendar end (later than its expected date), by an operator',
  pg_temp.enr('ET1', 'cb', 'bankruptcy_automatic_stay', pg_temp.today() - 30, pg_temp.today() + 5, 'event') || '; ' || pg_temp.act('ET1') || '; '
  || pg_temp.enr('ET2', 'cb', 'bankruptcy_automatic_stay', pg_temp.today(), pg_temp.today() + 100, p_sup => 'ET1') || '; ' || pg_temp.act('ET2'), '23514', '[S6d]');
SELECT pg_temp.refuses_at('S6o a calendar protection with no end renewed by one with an end, by an operator',
  pg_temp.enr('EU1', 'cc', 'military_deployment_scra', pg_temp.today() - 30, NULL) || '; ' || pg_temp.act('EU1') || '; '
  || pg_temp.enr('EU2', 'cc', 'military_deployment_scra', pg_temp.today(), pg_temp.today() + 100, p_sup => 'EU1') || '; ' || pg_temp.act('EU2'), '23514', '[S6d]');
SELECT pg_temp.admits('S6p a renewal ending the same day as its predecessor, by an operator (not earlier)',
  pg_temp.enr('EV1', 'ce', 'elderly_disabled', pg_temp.today() - 30, pg_temp.today() + 40) || '; ' || pg_temp.act('EV1') || '; '
  || pg_temp.enr('EV2', 'ce', 'elderly_disabled', pg_temp.today(), pg_temp.today() + 40, p_sup => 'EV1') || '; ' || pg_temp.act('EV2'));
-- r2 items 5, 8 (Codex B5, S2): the renewal's identity, checked by the event path.
SELECT pg_temp.refuses_at('S6q an enrollment that renews itself',
  pg_temp.enr('ESELF', 'cf', 'elderly_disabled', pg_temp.today(), NULL, p_sup => 'ESELF') || '; ' || pg_temp.act('ESELF'), '23514', '[S6c]');
RESET ROLE;
SELECT pg_temp.refuses_at('S6r under replica mode, a budget plan renewing a protective enrollment (-19''s chain check is ORIGIN only)',
  'SET LOCAL session_replication_role = replica; ' || pg_temp.enr('EXR', 'c5', 'budget_billing', pg_temp.today(), NULL, p_sup => 'EG2') || '; ' || pg_temp.act('EXR'), '23514', '[S6c]');
SET session_replication_role = origin;
SELECT pg_temp.refuses_at('F1h under replica mode, an active enrollment moved to another customer',
  'SET LOCAL session_replication_role = replica; ' || format($q$UPDATE public.customer_program_enrollments SET customer_id = %L WHERE id = %L$q$, pg_temp.u('c1'), pg_temp.id('EG2')), '23514', '[F1]');
SET session_replication_role = origin;
SELECT pg_temp.ok('S6s … EG2 as it was', pg_temp.st('EG2') = 'active' AND (SELECT customer_id FROM public.customer_program_enrollments WHERE id = pg_temp.id('EG2')) = pg_temp.u('c5') AND pg_temp.flag('c5'));
-- r3 item 1 (Fable B1): the one-active rule's recheck is ORIGIN only; the event path checks it too.
SELECT pg_temp.refuses_at('S6t under replica mode, a second active moratorium for one customer, no renewal link',
  'SET LOCAL session_replication_role = replica; '
  || pg_temp.enr('EZ1', 'd3', 'regulatory_moratorium', pg_temp.today() - 5, NULL, 'event') || '; ' || pg_temp.act('EZ1') || '; '
  || pg_temp.enr('EZ2', 'd3', 'regulatory_moratorium', pg_temp.today() - 2, NULL, 'event') || '; ' || pg_temp.act('EZ2'), '23514', '[S6f]');
SET session_replication_role = origin;
SELECT pg_temp.refuses_at('S6t2 … a second active payment plan',
  'SET LOCAL session_replication_role = replica; '
  || pg_temp.enr('EZP1', 'd4', 'payment_arrangement', pg_temp.today(), NULL) || '; ' || pg_temp.terms('EZP1', 20.00, true) || '; '
  || pg_temp.inst('EZP1-i1', 'EZP1', 1, pg_temp.today() + 10, 20.00) || '; ' || pg_temp.act('EZP1') || '; '
  || pg_temp.enr('EZP2', 'd4', 'payment_arrangement', pg_temp.today(), NULL) || '; ' || pg_temp.terms('EZP2', 30.00, true) || '; '
  || pg_temp.inst('EZP2-i1', 'EZP2', 1, pg_temp.today() + 10, 30.00) || '; ' || pg_temp.act('EZP2'), '23514', '[S6f]');
SET session_replication_role = origin;
SET ROLE tally_app;
-- r3 item 5 (Fable S2): what the shortening gate spares.
SELECT pg_temp.admits('S6u an event-terminated renewal with an expected end date, of a calendar protection, by an operator (not shorter: it ends on its event)',
  pg_temp.enr('EW1', 'cf', 'other', pg_temp.today() - 10, pg_temp.today() + 60) || '; ' || pg_temp.act('EW1') || '; '
  || pg_temp.enr('EW2', 'cf', 'other', pg_temp.today(), pg_temp.today() + 10, 'event', p_sup => 'EW1') || '; ' || pg_temp.act('EW2'));
SELECT pg_temp.admits('S6v0 EX1 active, then ended by a supervisor',
  pg_temp.enr('EX1', 'd2', 'elderly_disabled', pg_temp.today() - 10, pg_temp.today() + 60) || '; ' || pg_temp.act('EX1'));
SELECT pg_temp.as_user('b2');
SELECT pg_temp.admits('S6v1 …', pg_temp.ev('EX1-end', 'EX1', 'canceled', pg_temp.today(), p_evidence => 'customer request form 9'));
SELECT pg_temp.as_user('b1');
SELECT pg_temp.admits('S6v a shorter renewal of an ended protection, by an operator (nothing is lifted)',
  pg_temp.enr('EX2', 'd2', 'elderly_disabled', pg_temp.today(), pg_temp.today() + 10, p_sup => 'EX1') || '; ' || pg_temp.act('EX2'));
SELECT pg_temp.admits('S6w a shorter budget-billing renewal, by an operator (not protective)',
  pg_temp.enr('EY1', 'd4', 'budget_billing', pg_temp.today() - 10, pg_temp.today() + 60) || '; ' || pg_temp.act('EY1') || '; '
  || pg_temp.enr('EY2', 'd4', 'budget_billing', pg_temp.today(), pg_temp.today() + 30, p_sup => 'EY1') || '; ' || pg_temp.act('EY2'));

-- ============================================================== F facts frozen once active
SELECT pg_temp.admits('F2a a pending enrollment''s dates and type may be corrected (nothing hangs on it)',
  pg_temp.enr('EF', 'c4', 'elderly_disabled', pg_temp.today() - 10, NULL, 'event')
  || format($q$; UPDATE public.customer_program_enrollments SET program_type = 'budget_billing', effective_start_date = %L, effective_end_date = %L, expiry_type = 'calendar' WHERE id = %L$q$,
            pg_temp.today() - 5, pg_temp.today() + 360, pg_temp.id('EF')));
SELECT pg_temp.ok('F2a2 … corrected', (SELECT program_type = 'budget_billing' AND expiry_type = 'calendar' FROM public.customer_program_enrollments WHERE id = pg_temp.id('EF')));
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
  format($q$UPDATE public.customer_program_enrollment_events SET reason = 'x' WHERE enrollment_id = %L$q$, pg_temp.id('EF')), '23514', '[S1d]');
SELECT pg_temp.refuses_at('S1i the owner deletes an event',
  format($q$DELETE FROM public.customer_program_enrollment_events WHERE enrollment_id = %L$q$, pg_temp.id('EF')), '23514', '[S1d]');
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
-- r2 item 7 (Codex B4, Opus S2, Fable S4): a pending type is fixed once
-- something hangs on it.
SELECT pg_temp.refuses_at('F2c a pending plan with terms, retyped',
  pg_temp.enr('EP3', 'd1', 'payment_arrangement', pg_temp.today(), NULL) || '; ' || pg_temp.terms('EP3', 10.00, true)
  || format($q$; UPDATE public.customer_program_enrollments SET program_type = 'budget_billing' WHERE id = %L$q$, pg_temp.id('EP3')), '23514', '[F2]');
SELECT pg_temp.refuses_at('F2d a pending plan with an installment, retyped',
  pg_temp.enr('EP4', 'd2', 'payment_arrangement', pg_temp.today(), NULL) || '; ' || pg_temp.inst('EP4-i1', 'EP4', 1, pg_temp.today() + 30, 10.00)
  || format($q$; UPDATE public.customer_program_enrollments SET program_type = 'budget_billing' WHERE id = %L$q$, pg_temp.id('EP4')), '23514', '[F2]');
SELECT pg_temp.admits('F2e0 a pending hold (EM2) names c6''s pending plan EP2',
  pg_temp.enr('EM2', 'c6', 'medical_certificate', pg_temp.today(), pg_temp.today() + 30)
  || format($q$; UPDATE public.customer_program_enrollments SET installment_agreement_id = %L WHERE id = %L$q$, pg_temp.id('EP2'), pg_temp.id('EM2')));
SELECT pg_temp.refuses_at('F2e … the hold retyped, its link kept',
  format($q$UPDATE public.customer_program_enrollments SET program_type = 'other' WHERE id = %L$q$, pg_temp.id('EM2')), '23514', '[F2]');
SELECT pg_temp.refuses_at('F2f … the plan it names retyped',
  format($q$UPDATE public.customer_program_enrollments SET program_type = 'budget_billing' WHERE id = %L$q$, pg_temp.id('EP2')), '23514', '[F2]');

-- r4: EP was activated (recorded) today; its first installment fell due ten
-- days ago. EP stands for a plan recorded forty days ago, on its start (so
-- P4b3's other plan's installment, due 30 days ago, fails only by its plan).
RESET ROLE;
SELECT pg_temp.age_active('EP', 40);
SET ROLE tally_app;
-- P4 a breach names its cause.
SELECT pg_temp.refuses_at('P4a a breach with no cause', pg_temp.ev('x30', 'EP', 'breached', pg_temp.today()), '23514', '[P4a]');
SELECT pg_temp.refuses_at('P4a2 a cause not on the list',
  pg_temp.ev('x31', 'EP', 'breached', pg_temp.today(), p_cause => 'operator_judgment'), '23514', 'customer_program_enrollment_events_breach_cause_check');
SELECT pg_temp.refuses_at('P4a3 a cause on a move that is not a breach',
  pg_temp.ev('x32', 'EP', 'completed', pg_temp.today(), p_cause => 'new_arrears'), '23514', '[P4a]');
SELECT pg_temp.refuses_at('P4b a missed installment, not named',
  pg_temp.ev('x33', 'EP', 'breached', pg_temp.today(), p_cause => 'missed_installment'), '23514', '[P4b]');
SELECT pg_temp.refuses_at('P4b2 … naming one due after the breach (today)',
  pg_temp.ev('x34', 'EP', 'breached', pg_temp.today(), p_cause => 'missed_installment', p_inst => 'EP-i2'), '23514', '[P4b]');
SELECT pg_temp.refuses_at('P4b5 … a breach dated after that installment''s due date, in the future (r2 item 2)',
  pg_temp.ev('x34b', 'EP', 'breached', pg_temp.today() + 25, p_cause => 'missed_installment', p_inst => 'EP-i2'), '23514', '[S5a]');
SELECT pg_temp.refuses_at('P4b3 … naming another plan''s installment',
  pg_temp.ev('x35', 'EP', 'breached', pg_temp.today(), p_cause => 'missed_installment', p_inst => 'EQ-i1'), '23514', '[P4b]');
SELECT pg_temp.refuses_at('P4b4 an installment named for a cause that is not a missed installment',
  pg_temp.ev('x36', 'EP', 'breached', pg_temp.today(), p_cause => 'new_arrears', p_inst => 'EP-i1'), '23514', '[P4b]');
SELECT pg_temp.refuses_at('P5a a breach of a program no breach applies to',
  pg_temp.ev('x37', 'EG2', 'breached', pg_temp.today(), p_cause => 'new_arrears'), '23514', '[P5]');
SELECT pg_temp.refuses_at('S5c a breach dated yesterday',
  pg_temp.ev('x38', 'EP', 'breached', pg_temp.today() - 1, p_cause => 'missed_installment', p_inst => 'EP-i1'), '23514', '[S5a]');
-- r3 item 3 (Ryan 2026-12-17): new arrears and late payments cite their evidence.
SELECT pg_temp.refuses_at('P4e a breach for new arrears with no evidence', pg_temp.ev('x36b', 'EP', 'breached', pg_temp.today(), p_cause => 'new_arrears'), '23514', '[P4c]');
SELECT pg_temp.refuses_at('P4f … for late payments, evidence of spaces', pg_temp.ev('x36c', 'EP', 'breached', pg_temp.today(), p_cause => 'late_payments', p_evidence => '  '), '23514', '[P4c]');
SELECT pg_temp.admits('P4c an operator records the missed first installment, today (no supervisor: the rule''s outcome)',
  pg_temp.ev('EP-breach', 'EP', 'breached', pg_temp.today(), 'installment 1 unpaid', p_cause => 'missed_installment', p_inst => 'EP-i1'));
SELECT pg_temp.ok('P4d … breached; the medical hold still protects (composition)',
  pg_temp.st('EP') = 'breached' AND pg_temp.st('EM') = 'active' AND pg_temp.flag('c6'));
-- r4 (P3f withdrawn, Fable N4): a down payment before the start is admitted.
SELECT pg_temp.admits('P3g a plan whose first installment (a down payment) fell due before its start',
  pg_temp.enr('EP6', 'db', 'payment_arrangement', pg_temp.today(), NULL) || '; ' || pg_temp.terms('EP6', 40.00, true) || '; '
  || pg_temp.inst('EP6-i1', 'EP6', 1, pg_temp.today() - 1, 40.00) || '; ' || pg_temp.act('EP6'));
SELECT pg_temp.admits('P3f2 a plan whose first installment is due today, activated today',
  pg_temp.enr('EP5', 'd1', 'payment_arrangement', pg_temp.today(), NULL) || '; ' || pg_temp.terms('EP5', 50.00, true) || '; '
  || pg_temp.inst('EP5-i1', 'EP5', 1, pg_temp.today(), 50.00) || '; ' || pg_temp.act('EP5'));
-- r4 item 1 (Ryan 2026-12-19): missed only if due on or after the day the
-- plan was recorded active, and before the breach.
SELECT pg_temp.refuses_at('P4i an installment due today, breached today (not missed until tomorrow)',
  pg_temp.ev('x50', 'EP5', 'breached', pg_temp.today(), p_cause => 'missed_installment', p_inst => 'EP5-i1'), '23514', '[P4b]');
SELECT pg_temp.refuses_at('P4h a real plan replaced by a backdated renewal whose installment fell due before it was recorded, then breached',
  pg_temp.enr('ER1p', 'dc', 'payment_arrangement', pg_temp.today(), NULL) || '; ' || pg_temp.terms('ER1p', 200.00, true) || '; '
  || pg_temp.inst('ER1p-i1', 'ER1p', 1, pg_temp.today() + 30, 100.00) || '; ' || pg_temp.inst('ER1p-i2', 'ER1p', 2, pg_temp.today() + 60, 100.00) || '; '
  || pg_temp.act('ER1p') || '; '
  || pg_temp.enr('ER2p', 'dc', 'payment_arrangement', pg_temp.today() - 30, NULL, p_sup => 'ER1p') || '; ' || pg_temp.terms('ER2p', 1.00, true) || '; '
  || pg_temp.inst('ER2p-i1', 'ER2p', 1, pg_temp.today() - 29, 1.00) || '; ' || pg_temp.act('ER2p') || '; '
  || pg_temp.ev('x51', 'ER2p', 'breached', pg_temp.today(), 'one dollar unpaid', p_cause => 'missed_installment', p_inst => 'ER2p-i1'), '23514', '[P4b]');
SELECT pg_temp.admits('P4j0 a plan whose installment fell due five days ago, recorded active five days ago',
  pg_temp.enr('EPD', 'dd', 'payment_arrangement', pg_temp.today() - 5, NULL) || '; ' || pg_temp.terms('EPD', 30.00, true) || '; '
  || pg_temp.inst('EPD-i1', 'EPD', 1, pg_temp.today() - 5, 30.00) || '; ' || pg_temp.act('EPD'));
RESET ROLE;
SELECT pg_temp.age_active('EPD', 5);
SET ROLE tally_app;
SELECT pg_temp.admits('P4j … breached for it today (due on the day recorded: counted; boundary)',
  pg_temp.ev('EPD-b', 'EPD', 'breached', pg_temp.today(), 'installment 1 unpaid', p_cause => 'missed_installment', p_inst => 'EPD-i1'));
-- r5 (Fable N9): the lower edge one day out.
SELECT pg_temp.admits('P4k0 a plan whose installment fell due six days ago, recorded active five days ago',
  pg_temp.enr('EPE', 'e4', 'payment_arrangement', pg_temp.today() - 6, NULL) || '; ' || pg_temp.terms('EPE', 30.00, true) || '; '
  || pg_temp.inst('EPE-i1', 'EPE', 1, pg_temp.today() - 6, 30.00) || '; ' || pg_temp.act('EPE'));
RESET ROLE;
SELECT pg_temp.age_active('EPE', 5);
SET ROLE tally_app;
SELECT pg_temp.refuses_at('P4k … breached for it (due the day before it was recorded)',
  pg_temp.ev('x52', 'EPE', 'breached', pg_temp.today(), 'installment 1 unpaid', p_cause => 'missed_installment', p_inst => 'EPE-i1'), '23514', '[P4b]');
SELECT pg_temp.admits('P4g a breach for new arrears citing the unpaid bill, by an operator',
  pg_temp.ev('EP5-b', 'EP5', 'breached', pg_temp.today(), 'bill unpaid', p_cause => 'new_arrears', p_evidence => 'bill 2026-11 unpaid'));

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
SELECT pg_temp.admits('M2j0 a2: an enrollment recorded live, the ordinary way',
  pg_temp.enr('EL9d', 'd6', 'elderly_disabled', pg_temp.today() - 10, NULL, p_tenant => 'a2') || '; '
  || replace(pg_temp.act('EL9d'), 'bat33 reason', 'recorded live'));
SELECT pg_temp.refuses_at('M2j … a load cannot rewrite live history (r2 item 4)',
  pg_temp.ev('x39', 'EL9d', 'canceled', pg_temp.today() - 5, 'loaded', p_load => true, p_tenant => 'a2'), '23514', '[M3]');
SELECT pg_temp.refuses_at('M2k a2: a load that ends an enrollment tomorrow (r2 item 2)',
  pg_temp.enr('EL9e', 'd6', 'other', DATE '2025-01-01', NULL, 'event', p_tenant => 'a2') || '; '
  || pg_temp.ev('EL9e-a', 'EL9e', 'active', DATE '2025-01-01', 'loaded', p_load => true, p_tenant => 'a2') || '; '
  || pg_temp.ev('EL9e-c', 'EL9e', 'canceled', pg_temp.today() + 1, 'loaded', p_load => true, p_tenant => 'a2'), '23514', '[S5a]');
-- a3 goes live today: its window is still open today (it closes after go-live day).
SELECT pg_temp.as_user('b7');
SELECT pg_temp.admits('M2i a3: a load on go-live day itself',
  pg_temp.enr('EL7', 'd7', 'elderly_disabled', pg_temp.today() - 30, NULL, p_tenant => 'a3') || '; '
  || pg_temp.ev('EL7-a', 'EL7', 'active', pg_temp.today() - 30, 'loaded', p_load => true, p_tenant => 'a3'));
-- a1 went live 400 days ago: the window is closed, whatever the load's date (r2 item 4: Opus B3, Fable B2, Codex B2).
SELECT pg_temp.as_user('b1');
SELECT pg_temp.refuses_at('M2e a1: a load dated before go-live, recorded after it',
  pg_temp.enr('EL1', 'c8', 'regulatory_moratorium', pg_temp.today() - 500, NULL, 'event') || '; '
  || pg_temp.ev('EL1-a', 'EL1', 'active', pg_temp.today() - 500, 'loaded', p_load => true), '23514', '[M2]');
SELECT pg_temp.admits('M2f a1: a moratorium enrolled the ordinary way', pg_temp.enr('EL2', 'c7', 'regulatory_moratorium', pg_temp.today() - 30, NULL, 'event') || '; ' || pg_temp.act('EL2'));
SELECT pg_temp.refuses_at('M2g … a "load" ending it, dated on go-live day (the r1 path around the supervisor)',
  pg_temp.ev('x40', 'EL2', 'expired', pg_temp.today() - 400, 'loaded', p_load => true), '23514', '[M2]');
SELECT pg_temp.refuses_at('M2h … a load dated today',
  pg_temp.ev('x41', 'EL2', 'canceled', pg_temp.today(), 'loaded', p_load => true), '23514', '[M2]');
-- r3 item 2 (Opus S1): a go-live once passed keeps the window closed, though
-- the date is moved later or cleared. a4 went live 300 days ago; a5 goes live
-- in 30 days; a6 today: each date is moved later now.
RESET ROLE;
UPDATE public.tenants SET cutover_date = pg_temp.today() + 10 WHERE id = pg_temp.u('a4');
UPDATE public.tenants SET cutover_date = pg_temp.today() + 60 WHERE id = pg_temp.u('a5');
UPDATE public.tenants SET cutover_date = pg_temp.today() + 10 WHERE id = pg_temp.u('a6');
SET ROLE tally_app;
SELECT pg_temp.as_user('b8');
SELECT pg_temp.refuses_at('M2l a4: its passed go-live moved to a later day; a load',
  pg_temp.enr('EL8', 'd8', 'elderly_disabled', pg_temp.today() - 400, NULL, p_tenant => 'a4') || '; '
  || pg_temp.ev('EL8-a', 'EL8', 'active', pg_temp.today() - 400, 'loaded', p_load => true, p_tenant => 'a4'), '23514', '[M2]');
RESET ROLE;
UPDATE public.tenants SET cutover_date = NULL WHERE id = pg_temp.u('a4');
SET ROLE tally_app;
SELECT pg_temp.refuses_at('M2m … then cleared; a load',
  pg_temp.enr('EL8', 'd8', 'elderly_disabled', pg_temp.today() - 400, NULL, p_tenant => 'a4') || '; '
  || pg_temp.ev('EL8-a', 'EL8', 'active', pg_temp.today() - 400, 'loaded', p_load => true, p_tenant => 'a4'), '23514', '[M2]');
SELECT pg_temp.as_user('b9');
SELECT pg_temp.admits('M2n a5: go-live moved later before it came; a load',
  pg_temp.enr('EL5', 'd9', 'elderly_disabled', pg_temp.today() - 400, NULL, p_tenant => 'a5') || '; '
  || pg_temp.ev('EL5-a', 'EL5', 'active', pg_temp.today() - 400, 'loaded', p_load => true, p_tenant => 'a5'));
SELECT pg_temp.as_user('ba');
SELECT pg_temp.admits('M2o a6: go-live moved later on go-live day itself (not yet passed); a load (boundary)',
  pg_temp.enr('EL6', 'da', 'elderly_disabled', pg_temp.today() - 400, NULL, p_tenant => 'a6') || '; '
  || pg_temp.ev('EL6-a', 'EL6', 'active', pg_temp.today() - 400, 'loaded', p_load => true, p_tenant => 'a6'));
-- r5 (Codex S1, Fable S1, Opus S1, Opus N1): the closing trigger's branches.
RESET ROLE;
UPDATE public.tenants SET cutover_date = pg_temp.today() + 10 WHERE id = pg_temp.u('aa');
UPDATE public.tenants SET cutover_date = pg_temp.today() + 10 WHERE id = pg_temp.u('ad');
UPDATE public.tenants SET cutover_date = pg_temp.today() - 5 WHERE id = pg_temp.u('ab');
UPDATE public.tenants SET cutover_date = pg_temp.today() + 30 WHERE id = pg_temp.u('ab');
UPDATE public.tenants SET cutover_date = pg_temp.today() + 20 WHERE id = pg_temp.u('ac');
SET ROLE tally_app;
SELECT pg_temp.as_user('be');
SELECT pg_temp.refuses_at('M2x aa: go-live recorded 60 days ago, passed, moved later; a load (the main branch)',
  pg_temp.enr('ELx', 'e1', 'elderly_disabled', pg_temp.today() - 400, NULL, p_tenant => 'aa') || '; '
  || pg_temp.ev('ELx-a', 'ELx', 'active', pg_temp.today() - 400, 'loaded', p_load => true, p_tenant => 'aa'), '23514', '[M2]');
SELECT pg_temp.as_user('c0');
SELECT pg_temp.refuses_at('M2x1 ad: go-live recorded yesterday, passed, moved later today; a load (the edge one day out)',
  pg_temp.enr('ELw', 'e5', 'elderly_disabled', pg_temp.today() - 400, NULL, p_tenant => 'ad') || '; '
  || pg_temp.ev('ELw-a', 'ELw', 'active', pg_temp.today() - 400, 'loaded', p_load => true, p_tenant => 'ad'), '23514', '[M2]');
SELECT pg_temp.as_user('bf');
SELECT pg_temp.admits('M2y ab: an earlier go-live date retyped today and corrected the same day; a load',
  pg_temp.enr('ELy', 'e2', 'elderly_disabled', pg_temp.today() - 400, NULL, p_tenant => 'ab') || '; '
  || pg_temp.ev('ELy-a', 'ELy', 'active', pg_temp.today() - 400, 'loaded', p_load => true, p_tenant => 'ab'));
SELECT pg_temp.as_user('b0');
SELECT pg_temp.refuses_at('M2z ac: a passed go-live set while the recorder was off (latest row names another date), moved later; a load',
  pg_temp.enr('ELz', 'e3', 'elderly_disabled', pg_temp.today() - 400, NULL, p_tenant => 'ac') || '; '
  || pg_temp.ev('ELz-a', 'ELz', 'active', pg_temp.today() - 400, 'loaded', p_load => true, p_tenant => 'ac'), '23514', '[M2]');
-- r4 items 2-4, 7.
SELECT pg_temp.as_user('bc');
SELECT pg_temp.refuses_at('M2v a8: go-live was yesterday; a load (the closing edge)',
  pg_temp.enr('ELc', 'df', 'elderly_disabled', pg_temp.today() - 400, NULL, p_tenant => 'a8') || '; '
  || pg_temp.ev('ELc-a', 'ELc', 'active', pg_temp.today() - 400, 'loaded', p_load => true, p_tenant => 'a8'), '23514', '[M2]');
SELECT pg_temp.as_user('bb');
SELECT pg_temp.admits('M2s0 a7: go-live typed five days in the past today; an operator''s typed history row claims it was set a month ago',
  format($q$INSERT INTO public.tenant_configuration_history (tenant_id, config_key, old_value, new_value, change_source, effective_from)
            VALUES (%L, 'cutover_date', 'null'::jsonb, to_jsonb(%L::date), 'manual', now() - interval '30 days')$q$, pg_temp.u('a7'), pg_temp.today() - 5));
RESET ROLE;
UPDATE public.tenants SET cutover_date = pg_temp.today() + 20 WHERE id = pg_temp.u('a7');
SET ROLE tally_app;
SELECT pg_temp.admits('M2s … corrected the same day: loading stays open (typed history is read by nothing)',
  pg_temp.enr('ELb', 'de', 'elderly_disabled', pg_temp.today() - 400, NULL, p_tenant => 'a7') || '; '
  || pg_temp.ev('ELb-a', 'ELb', 'active', pg_temp.today() - 400, 'loaded', p_load => true, p_tenant => 'a7'));
SELECT pg_temp.ok('M2s2 … no closure recorded for a7',
  NOT EXISTS (SELECT 1 FROM public.tenant_load_window_closures WHERE tenant_id = pg_temp.u('a7')));
SELECT pg_temp.as_user('b9');
SELECT pg_temp.admits('M2u0 a5 (open): an operator types a history row saying a go-live passed long ago, and one that is not a date',
  format($q$INSERT INTO public.tenant_configuration_history (tenant_id, config_key, old_value, new_value, change_source)
            VALUES (%L, 'cutover_date', to_jsonb('2020-01-01'::text), 'null'::jsonb, 'manual'), (%L, 'cutover_date', '"not-a-date"'::jsonb, 'null'::jsonb, 'manual')$q$, pg_temp.u('a5'), pg_temp.u('a5')));
SELECT pg_temp.admits('M2u … a load on a5 still admitted',
  pg_temp.enr('EL5b', 'd9', 'other', pg_temp.today() - 30, pg_temp.today() + 30, p_tenant => 'a5') || '; '
  || pg_temp.ev('EL5b-a', 'EL5b', 'active', pg_temp.today() - 30, 'loaded', p_load => true, p_tenant => 'a5'));
SELECT pg_temp.refuses_at('H5m an operator writes a closure row itself',
  format($q$INSERT INTO public.tenant_load_window_closures (tenant_id, go_live) VALUES (%L, %L)$q$, pg_temp.u('a5'), pg_temp.today() - 1), '23514', '[M2]');
-- Codex r3 B1: one statement moves a9's passed go-live (set before today)
-- later and loads; the owner under replica mode.
SELECT pg_temp.as_user('bd');
SELECT pg_temp.admits('M2t0 a9: a pending enrollment',
  pg_temp.enr('ELd', 'd0', 'elderly_disabled', pg_temp.today() - 400, NULL, p_tenant => 'a9'));
RESET ROLE;
SELECT pg_temp.refuses_at('M2t a9: in one statement, its passed go-live moved later and a load recorded',
  format($q$SET LOCAL session_replication_role = replica;
            WITH moved AS (UPDATE public.tenants SET cutover_date = %L WHERE id = %L RETURNING id)
            INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason, is_load)
            SELECT moved.id, %L, 'active', %L, 'loaded', true FROM moved$q$,
         pg_temp.today() + 10, pg_temp.u('a9'), pg_temp.id('ELd'), pg_temp.today() - 400), '23514', '[M2]');
SET session_replication_role = origin;
SELECT pg_temp.refuses_at('H5n the owner removes a4''s closure',
  format($q$DELETE FROM public.tenant_load_window_closures WHERE tenant_id = %L$q$, pg_temp.u('a4')), '23514', '[M2]');
SELECT pg_temp.refuses_at('H5n2 … or changes it',
  format($q$UPDATE public.tenant_load_window_closures SET go_live = go_live + 1000 WHERE tenant_id = %L$q$, pg_temp.u('a4')), '23514', '[M2]');
SET ROLE tally_app;
-- r3 item 5 (Fable S2), item 8 (Opus N5): a load renewal before go-live.
SELECT pg_temp.as_user('b3');
SELECT pg_temp.admits('M2p a2: a load renewal that shortens a loaded protection, by an operator (a load skips the shortening gate)',
  pg_temp.enr('EL9f', 'd6', 'military_deployment_scra', DATE '2025-01-01', pg_temp.today() + 60, p_tenant => 'a2') || '; '
  || pg_temp.ev('EL9f-a', 'EL9f', 'active', DATE '2025-01-01', 'loaded', p_load => true, p_tenant => 'a2') || '; '
  || pg_temp.enr('EL9g', 'd6', 'military_deployment_scra', DATE '2025-06-01', pg_temp.today() + 30, p_sup => 'EL9f', p_tenant => 'a2') || '; '
  || pg_temp.ev('EL9g-a', 'EL9g', 'active', DATE '2025-06-01', 'loaded', p_load => true, p_tenant => 'a2'));
SELECT pg_temp.ok('M2q … its predecessor superseded by a load event, dated the renewal''s start',
  (SELECT is_load AND effective_date = DATE '2025-06-01' FROM public.customer_program_enrollment_events
    WHERE enrollment_id = pg_temp.id('EL9f') AND to_status = 'superseded'));
SELECT pg_temp.admits('M2r a2: a loaded plan''s breach for new arrears, no evidence (the old system''s records may have none)',
  pg_temp.enr('EL9h', 'd6', 'payment_arrangement', DATE '2025-01-01', NULL, p_tenant => 'a2')
  || format($q$; INSERT INTO public.payment_plan_terms (enrollment_id, tenant_id, covered_amount, current_bills_required) VALUES (%L, %L, 10.00, true)$q$, pg_temp.id('EL9h'), pg_temp.u('a2'))
  || format($q$; INSERT INTO public.payment_plan_installments (tenant_id, enrollment_id, installment_number, due_date, amount) VALUES (%L, %L, 1, DATE '2025-02-01', 10.00)$q$, pg_temp.u('a2'), pg_temp.id('EL9h')) || '; '
  || pg_temp.ev('EL9h-a', 'EL9h', 'active', DATE '2025-01-01', 'loaded', p_load => true, p_tenant => 'a2') || '; '
  || pg_temp.ev('EL9h-b', 'EL9h', 'breached', DATE '2025-03-01', 'loaded', p_cause => 'new_arrears', p_load => true, p_tenant => 'a2'));
SELECT pg_temp.admits('M2w a2: a loaded plan''s breach for the installment due that day (a load keeps due on or before)',
  pg_temp.enr('EL9i', 'd6', 'payment_arrangement', DATE '2025-01-01', NULL, p_tenant => 'a2')
  || format($q$; INSERT INTO public.payment_plan_terms (enrollment_id, tenant_id, covered_amount, current_bills_required) VALUES (%L, %L, 10.00, true)$q$, pg_temp.id('EL9i'), pg_temp.u('a2'))
  || format($q$; INSERT INTO public.payment_plan_installments (id, tenant_id, enrollment_id, installment_number, due_date, amount) VALUES (%L, %L, %L, 1, DATE '2025-02-01', 10.00)$q$, pg_temp.id('EL9i-i1'), pg_temp.u('a2'), pg_temp.id('EL9i')) || '; '
  || pg_temp.ev('EL9i-a', 'EL9i', 'active', DATE '2025-01-01', 'loaded', p_load => true, p_tenant => 'a2') || '; '
  || pg_temp.ev('EL9i-b', 'EL9i', 'breached', DATE '2025-02-01', 'loaded', p_cause => 'missed_installment', p_inst => 'EL9i-i1', p_load => true, p_tenant => 'a2'));
SELECT pg_temp.as_user('b1');
-- r3 item 5 (Fable S2, Opus N1): S6c's customer and utility legs, under replica mode.
RESET ROLE;
SELECT pg_temp.refuses_at('S6x under replica mode, a renewal naming another customer''s enrollment',
  'SET LOCAL session_replication_role = replica; ' || pg_temp.enr('EXC', 'c1', 'elderly_disabled', pg_temp.today(), NULL, p_sup => 'EG2') || '; ' || pg_temp.act('EXC'), '23514', '[S6c]');
SET session_replication_role = origin;
SELECT pg_temp.refuses_at('S6y under replica mode, a renewal naming another utility''s enrollment of the same customer',
  'SET LOCAL session_replication_role = replica; ' || pg_temp.enr('EXT', 'd6', 'elderly_disabled', pg_temp.today(), NULL, p_sup => 'EL9d') || '; ' || pg_temp.act('EXT'), '23514', '[S6c]');
SET session_replication_role = origin;
SET ROLE tally_app;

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
-- r2 item 10 (Codex S3, Opus S3, Fable S5, N5).
SELECT pg_temp.refuses_at('H5e … a column grant on events',
  $q$GRANT UPDATE (reason) ON public.customer_program_enrollment_events TO tally_core; SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'column');
SELECT pg_temp.refuses_at('H5f … a column grant on the enrollments',
  $q$GRANT UPDATE (status) ON public.customer_program_enrollments TO tally_core; SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'column');
SELECT pg_temp.refuses_at('H5g … NOT NULL dropped from a plan''s current-bills rule',
  $q$ALTER TABLE public.payment_plan_terms ALTER COLUMN current_bills_required DROP NOT NULL; SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'column');
SELECT pg_temp.refuses_at('H5h … the expiry-type check dropped',
  $q$ALTER TABLE public.customer_program_enrollments DROP CONSTRAINT customer_program_enrollments_expiry_type_check; SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'constraint');
SELECT pg_temp.refuses_at('H5i … an update granted on program_types (which every gate reads)',
  $q$GRANT UPDATE ON public.program_types TO tally_app; SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'grants');
-- r3 item 6 (Opus N2, Fable N2).
SELECT pg_temp.refuses_at('H5j … NOT NULL dropped from the enrollments'' expiry type',
  $q$ALTER TABLE public.customer_program_enrollments ALTER COLUMN expiry_type DROP NOT NULL; SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'column');
SELECT pg_temp.refuses_at('H5k … a unique index added on events (ON CONFLICT could drop an event again)',
  $q$CREATE UNIQUE INDEX bat33_x ON public.customer_program_enrollment_events (enrollment_id, id); SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'index');
SELECT pg_temp.refuses_at('H5l … the go-live history recorder switched to ORIGIN only',
  $q$ALTER TABLE public.tenants ENABLE TRIGGER trg_record_tenant_configuration_change; SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'trigger');
SELECT pg_temp.refuses_at('H5o … the load window''s closing trigger switched to ORIGIN only',
  $q$ALTER TABLE public.tenants ENABLE TRIGGER b_close_tenant_load_window; SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'trigger');
SELECT pg_temp.refuses_at('H5p … the go-live history''s add-only trigger dropped',
  $q$DROP TRIGGER enforce_tenant_configuration_history_immutable ON public.tenant_configuration_history; SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'trigger');
SELECT pg_temp.refuses_at('H5q … -12''s go-live rule on tenants switched to ORIGIN only',
  $q$ALTER TABLE public.tenants ENABLE TRIGGER a_enforce_tenant_cutover_date; SELECT public.assert_enrollment_guard_invariants()$q$, '0LP01', 'trigger');
SELECT pg_temp.admits('H5d the earlier patches'' invariants hold with -33',
  $q$SELECT public.assert_collections_guard_invariants(), public.assert_dispute_guard_invariants(), public.assert_suspense_pledge_guard_invariants(), public.assert_tenant_isolation_invariants(), public.assert_no_hard_delete_invariants()$q$);

SELECT 'battery-33: all checks passed' AS result;
ROLLBACK;

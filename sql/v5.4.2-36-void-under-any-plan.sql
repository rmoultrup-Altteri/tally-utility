-- ============================================================================
-- PATCH v5.4.2-36 — cancelling a bill under any query plan; the delay of a copy
--                   of a bill that never went out (r3, 2026-12-29)
-- ============================================================================
-- Authority. Ryan 2026-12-24: "fix the bill-cancelling bug first". The defect was
--   found by Opus in -35's review; the second part is carried from -35 r6 (Fable
--   S1, Opus N2; DECISION-LOG 2026-12-24). No table, column, grant or trigger
--   changes: three function bodies, and the invariant that pins one of them.
--
-- 1. A void was refused, sometimes: "permission denied for table billing_runs".
--   enforce_dry_run_no_ledger() (on account_ledger) and
--   enforce_dry_run_no_read_locks() (on meter_readings), both from v5.4.0-05, test
--   whether a row names a billing run AND whether that run is a dry one, in one
--   condition. PL/pgSQL runs a condition as one query. Planned for the values at
--   hand (a custom plan) the first half is a constant false and the read of
--   billing_runs falls away; planned once for all values (a generic plan) it stays,
--   and the right to read every table in a query is checked before it runs.
--   void_invoice() runs as tally_void, which may not read billing_runs, so the void
--   failed whenever PostgreSQL chose the generic plan: from the sixth ledger row or
--   reading change in a session, where that plan is judged the cheaper. That depends
--   on the table's size and statistics: refused with 3 billing runs on record, not
--   with 100; with none, only once the empty table has been vacuumed or analysed
--   (r1, Opus N2). A ledger row with a run's id and no label was refused under
--   either plan, since NULL AND ... is not folded away (r1, Fable N1).
--   Now the run is read in a condition of its own, reached only by a row that names
--   one. tally_void is given no new right: it has no need to read billing runs.
--   What the guards refuse is unchanged.
--
--   Checked for the same fault: every trigger function on a table that tally_void,
--   tally_seal, tally_close or tally_dispute writes. With these two fixed, the
--   plain batteries pass with the generic plan forced (9 failed before), and ci.sh
--   now runs that way each time those that failed, and -22's and -25's, which act as
--   the closing and the dispute roles.
--   enforce_dry_run_no_invoices() has the same shape and is left as it is: it fires
--   on a new bill or a change of a bill's run, which none of those roles may write.
--
-- 2. A copy of a bill that never went out (due_date_delay_bill_day, -35 R3).
--   A bill dated ahead is held and voided before it goes out, and a copy of it is
--   sent. -35 counted the copy from the date on the bill nobody received, even where
--   that was later than the day the copy went out: a delay that ended in between was
--   lost, though the customer's bill had promised it.
--   Now the date on a bill that never went out counts nowhere (Ryan 2026-12-29,
--   "never counts"; and 2026-12-24, "go with no"). The first bill that went out, of
--   an original and every bill that replaces it, directly or not, has the original's
--   part, for the bill asked about and for the bill the request names. So a copy of
--   a bill never sent is treated as an ordinary bill of its own dates, and a second
--   copy as a correction of the first, whichever of the two bills it names.
--   chains-36.sql: over random families the answer is the one -35 gives for the same
--   bills without those that never went out: never better, never worse.
--   Where the original went out before any copy of it, and so did the original of
--   the bill named, nothing changes.
--
--   What a customer gains against -35. In each, a $100 bill is cancelled unsent:
--   a. It is dated December 27; its copy goes out December 23; the delay ends December
--      24. The copy is due on its 25th day, not as printed.
--   b. A second copy goes out December 28, naming the first copy or the bill never
--      sent: it too has the delay, from the first.
--   c. The request names a copy: a bill sent since that copy is reached, though the
--      bill never sent was dated later.
--   What a customer loses against -35, each as for an ordinary bill of the same dates:
--   d. A copy the customer had before they asked, and dated or sent before the bill
--      named, is not a later bill, though the bill never sent was dated after the one
--      named. A copy sent December 10, due December 25, of a bill dated December 19;
--      they ask December 15 on the bill of December 14: due December 25, not January 4.
--   e. A later copy of such a copy counts from its own day: sent after the end, it
--      has no delay.
--   f. A copy sent after the delay ended has none, though the bill never sent was
--      dated before the end. Dated December 19, the end December 22, the copy dated
--      and sent December 24, due January 8: due January 8, not January 18.
--   g. The request names a copy: a bill the customer had before that copy went out is
--      not reached, though the bill never sent was dated before it.
--   h. A second copy dated before the first counts from the first, as a correction
--      of any bill does.
--
--   Kept from -35: the family is read whole, whoever its bills are made out to.
--   This narrows -35's limit L6, whose last sentence should read: a correction of a
--   bill dated before the one named, whose original first went out after the delay
--   ended, has none, whatever date the correction bears.
--
-- Tests. battery-36, mutations-36.py and chains-36.sql (tests/v5.4.2-36). The carried invariant is
--   written by tests/v5.4.2-36/build-invariant.py.
--
-- PRECONDITION. v5.4.2-35 applied. Applied by a superuser. A second run writes the
--   same bodies again.
-- ============================================================================
BEGIN;

DO $$
BEGIN
    IF pg_catalog.to_regprocedure('public.assert_lateness_guard_invariants()') IS NULL THEN
        RAISE EXCEPTION USING MESSAGE = 'v5.4.2-36 needs v5.4.2-35 (assert_lateness_guard_invariants() does not exist)', ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
END $$;

-- 1. The dry-run guards ------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_dry_run_no_ledger() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- v5.4.2-36: billing_runs is read only for a row that names a run, in a
    -- statement of its own. In one condition with the label, the read was part of
    -- the same query, and under a generic plan PostgreSQL checks the caller's right
    -- to every table a query names: void_invoice() runs as tally_void, which may
    -- not read billing_runs, and was refused (42501).
    IF NEW.reference_type = 'billing_run'
       AND NEW.reference_id IS NOT NULL THEN
        IF EXISTS (SELECT 1 FROM public.billing_runs r WHERE r.id = NEW.reference_id AND r.is_dry_run) THEN
            RAISE EXCEPTION 'billing run % is a dry run (is_dry_run=true); ledger entries may not reference it (D3C-6 guard)', NEW.reference_id;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.enforce_dry_run_no_read_locks() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- v5.4.2-36: billing_runs is read only for a row that names a run, in a
    -- statement of its own. In one condition with the label, the read was part of
    -- the same query, and under a generic plan PostgreSQL checks the caller's right
    -- to every table a query names: void_invoice() runs as tally_void, which may
    -- not read billing_runs, and was refused (42501).
    IF NEW.locked_by_billing_run_id IS NOT NULL
       AND NEW.locked_by_billing_run_id IS DISTINCT FROM OLD.locked_by_billing_run_id THEN
        IF EXISTS (SELECT 1 FROM public.billing_runs r WHERE r.id = NEW.locked_by_billing_run_id AND r.is_dry_run) THEN
            RAISE EXCEPTION 'billing run % is a dry run (is_dry_run=true); it may not lock readings (D3C-6 guard)', NEW.locked_by_billing_run_id;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

-- 2. A copy of a bill that never went out ------------------------------------
CREATE OR REPLACE FUNCTION public.due_date_delay_bill_day(p_request_id uuid, p_invoice_id uuid) RETURNS date
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT CASE
               WHEN ir.id = qr.id THEN d.first
               WHEN q.scope = 'this_and_later' AND i.location_id = q.location_id
                    AND EXISTS (SELECT 1 FROM public.invoice_line_items l WHERE l.invoice_id = i.id AND l.service_type = q.service_type)
               THEN CASE WHEN d.first >= d.named THEN d.first
                         WHEN s.first_at > q.created_at OR d.first_sent > q.requested_on THEN d.first_sent
                         WHEN d.own >= d.named THEN d.own
                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END
           END
      FROM public.due_date_delay_requests q
      JOIN public.invoices i ON i.id = p_invoice_id AND i.tenant_id = q.tenant_id AND i.customer_id = q.customer_id
      JOIN public.invoices ir ON ir.id = public.invoice_lineage_root(i.id)
      JOIN public.invoices qr ON qr.id = public.invoice_lineage_root(q.invoice_id)
     -- The first bill that went out of an original and everything that replaces
     -- it, directly or not: for the bill asked about, and for the bill named
     -- (-36). That is the original, where it went out before any copy of it. Of
     -- bills sent at one instant, the nearest to the original, then the one dated
     -- first. The depth is invoice_lineage_root()'s, which refuses a longer chain.
      LEFT JOIN LATERAL (WITH RECURSIVE f AS (
                             SELECT ir.id, ir.invoice_date AS day, ir.first_issued_at AS sent, 0 AS n
                              UNION ALL
                             SELECT x.id, x.invoice_date, x.first_issued_at, f.n + 1 FROM f JOIN public.invoices x ON x.replaces_invoice_id = f.id WHERE f.n < 64)
                         SELECT f.day, f.sent FROM f WHERE f.sent IS NOT NULL ORDER BY f.sent, f.n, f.day LIMIT 1) fi ON true
      LEFT JOIN LATERAL (WITH RECURSIVE f AS (
                             SELECT qr.id, qr.invoice_date AS day, qr.first_issued_at AS sent, 0 AS n
                              UNION ALL
                             SELECT x.id, x.invoice_date, x.first_issued_at, f.n + 1 FROM f JOIN public.invoices x ON x.replaces_invoice_id = f.id WHERE f.n < 64)
                         SELECT f.day, f.sent FROM f WHERE f.sent IS NOT NULL ORDER BY f.sent, f.n, f.day LIMIT 1) fq ON true
     -- One meaning of issued on both sides (r4); and a bill first sent after the
     -- customer asked is a later bill whatever date it bears, from the day it
     -- went out (r5). The first bill's days come before the bill's own.
     -- A bill not yet sent is read as if sent now, in every comparison (r6). The
     -- date on a bill that never went out counts nowhere (-36): where no bill of
     -- the family went out, the bill asked about is read by its own.
     CROSS JOIN LATERAL (SELECT coalesce(fi.sent, now()) AS first_at, coalesce(i.first_issued_at, now()) AS own_at) s
     CROSS JOIN LATERAL (SELECT least(CASE WHEN fi.sent IS NULL THEN i.invoice_date ELSE fi.day END, (s.first_at AT TIME ZONE 'UTC')::date) AS first,
                                least(i.invoice_date, (s.own_at AT TIME ZONE 'UTC')::date) AS own,
                                least(fq.day, (fq.sent AT TIME ZONE 'UTC')::date) AS named,
                                (s.first_at AT TIME ZONE 'UTC')::date AS first_sent,
                                (s.own_at AT TIME ZONE 'UTC')::date AS own_sent) d
     WHERE q.id = p_request_id
$fn$;
COMMENT ON FUNCTION public.due_date_delay_bill_day(uuid, uuid) IS
    'v5.4.2-35 (R3), v5.4.2-36. The day by which a bill falls under a delay request, or NULL where the request does not reach it. The bill named and every correction of it, at whatever premise: the original''s issue day. For a standing request, a bill of that customer for that service at that premise: its original''s issue day where that is on or after the named bill''s, or else the day its original first went out, where that was after the customer asked (after the day asked, or after the request was recorded); failing both, a correction''s own, by the same two tests. The original is the first bill that went out of the original and every bill that replaces it, directly or not, for the bill asked about and for the bill named: the date on a bill that never went out counts nowhere. A bill not yet sent is read as if it went out now, so it is printed with the date that will count. An issue day is the bill''s date, or the UTC day it first went out where it was dated ahead: a bill in the customer''s hands is issued. Says nothing of proof or of an end.';

-- 3. The invariant that pins it: -35's text, that one fingerprint changed ------
-- @@CARRIED assert_lateness_guard_invariants@@
CREATE OR REPLACE FUNCTION public.assert_lateness_guard_invariants() RETURNS void
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_bad text;
    c_triggers CONSTANT text[] := ARRAY[
        -- @@TRIGGERS@@
        'CREATE CONSTRAINT TRIGGER z_enforce_late_fee_rules_cited AFTER INSERT ON public.collections_decisions DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (((new.act = ''late_fee''::text) AND (new.outcome = ''eligible''::text))) EXECUTE FUNCTION enforce_late_fee_rules_cited() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_customer_classes FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_decision_rules FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.due_date_delay_events FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.due_date_delay_requests FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.utility_calendar_days FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.utility_calendar_weeks FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.collections_decision_rules FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.due_date_delay_events FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.due_date_delay_requests FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.utility_calendar_days FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.utility_calendar_weeks FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_recorder BEFORE INSERT ON public.due_date_delay_events FOR EACH ROW EXECUTE FUNCTION stamp_lateness_recorder() | A',
        'CREATE TRIGGER a_stamp_recorder BEFORE INSERT ON public.due_date_delay_requests FOR EACH ROW EXECUTE FUNCTION stamp_lateness_recorder() | A',
        'CREATE TRIGGER a_stamp_recorder BEFORE INSERT ON public.utility_calendar_days FOR EACH ROW EXECUTE FUNCTION stamp_lateness_recorder() | A',
        'CREATE TRIGGER a_stamp_recorder BEFORE INSERT ON public.utility_calendar_weeks FOR EACH ROW EXECUTE FUNCTION stamp_lateness_recorder() | A',
        'CREATE TRIGGER b_enforce_collections_decision_rule BEFORE INSERT ON public.collections_decision_rules FOR EACH ROW EXECUTE FUNCTION enforce_collections_decision_rule() | A',
        'CREATE TRIGGER b_enforce_due_date_delay_event BEFORE INSERT ON public.due_date_delay_events FOR EACH ROW EXECUTE FUNCTION enforce_due_date_delay_event() | A',
        'CREATE TRIGGER b_enforce_due_date_delay_request BEFORE INSERT ON public.due_date_delay_requests FOR EACH ROW EXECUTE FUNCTION enforce_due_date_delay_request() | A',
        'CREATE TRIGGER b_enforce_payment_plan_rules BEFORE INSERT OR UPDATE ON public.payment_plan_terms FOR EACH ROW EXECUTE FUNCTION enforce_payment_plan_rules() | A',
        'CREATE TRIGGER b_enforce_utility_calendar_entry BEFORE INSERT ON public.utility_calendar_days FOR EACH ROW EXECUTE FUNCTION enforce_utility_calendar_entry() | A',
        'CREATE TRIGGER b_enforce_utility_calendar_entry BEFORE INSERT ON public.utility_calendar_weeks FOR EACH ROW EXECUTE FUNCTION enforce_utility_calendar_entry() | A',
        'CREATE TRIGGER d_require_payment_plan_rules BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION require_payment_plan_rules() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_customer_classes FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_decision_rules FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.due_date_delay_events FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.due_date_delay_requests FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.utility_calendar_days FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.utility_calendar_weeks FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A'
    ]::text[];
    c_constraints CONSTANT text[] := ARRAY[
        -- @@CONSTRAINTS@@
        'collections_customer_classes collections_customer_classes_class_code_check CHECK ((class_code ~ ''^[a-z][a-z0-9_]*$''::text))',
        'collections_customer_classes collections_customer_classes_pkey PRIMARY KEY (state_code, service_type, class_code)',
        'collections_customer_classes collections_customer_classes_source_note_check CHECK ((source_note ~ ''[[:alnum:]]''::text))',
        'collections_decision_rules collections_decision_rules_decision_fkey FOREIGN KEY (decision_id, tenant_id) REFERENCES collections_decisions(id, tenant_id)',
        'collections_decision_rules collections_decision_rules_late_fee_rule_fkey FOREIGN KEY (late_fee_rule_id) REFERENCES late_fee_rules(id)',
        'collections_decision_rules collections_decision_rules_late_fee_tariff_fkey FOREIGN KEY (late_fee_tariff_id, tenant_id) REFERENCES late_fee_tariffs(id, tenant_id)',
        'collections_decision_rules collections_decision_rules_one_rule_check CHECK ((num_nonnulls(late_fee_rule_id, late_fee_tariff_id) = 1))',
        'collections_decision_rules collections_decision_rules_pkey PRIMARY KEY (id)',
        'collections_decision_rules collections_decision_rules_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'due_date_delay_events due_date_delay_events_created_by_fkey FOREIGN KEY (created_by) REFERENCES users(id)',
        'due_date_delay_events due_date_delay_events_pkey PRIMARY KEY (id)',
        'due_date_delay_events due_date_delay_events_request_fkey FOREIGN KEY (request_id, tenant_id) REFERENCES due_date_delay_requests(id, tenant_id)',
        'due_date_delay_events due_date_delay_events_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'due_date_delay_events due_date_delay_events_type_check CHECK ((event_type = ANY (ARRAY[''proof_accepted''::text, ''ended''::text])))',
        'due_date_delay_requests due_date_delay_requests_created_by_fkey FOREIGN KEY (created_by) REFERENCES users(id)',
        'due_date_delay_requests due_date_delay_requests_id_tenant_key UNIQUE (id, tenant_id)',
        'due_date_delay_requests due_date_delay_requests_invoice_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES invoices(id, tenant_id, customer_id)',
        'due_date_delay_requests due_date_delay_requests_location_fkey FOREIGN KEY (location_id, tenant_id) REFERENCES service_locations(id, tenant_id)',
        'due_date_delay_requests due_date_delay_requests_pkey PRIMARY KEY (id)',
        'due_date_delay_requests due_date_delay_requests_scope_check CHECK ((scope = ANY (ARRAY[''one_bill''::text, ''this_and_later''::text])))',
        'due_date_delay_requests due_date_delay_requests_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'late_fee_rules late_fee_rules_customer_class_fkey FOREIGN KEY (state_code, service_type, customer_class) REFERENCES collections_customer_classes(state_code, service_type, class_code)',
        'late_fee_tariffs late_fee_tariffs_id_tenant_key UNIQUE (id, tenant_id)',
        'payment_due_rules payment_due_rules_customer_class_fkey FOREIGN KEY (state_code, service_type, customer_class) REFERENCES collections_customer_classes(state_code, service_type, class_code)',
        'payment_plan_rules payment_plan_rules_customer_class_fkey FOREIGN KEY (state_code, service_type, customer_class) REFERENCES collections_customer_classes(state_code, service_type, class_code)',
        'payment_plan_tariffs payment_plan_tariffs_id_tenant_key UNIQUE (id, tenant_id)',
        'payment_plan_terms payment_plan_terms_plan_rule_fkey FOREIGN KEY (plan_rule_id) REFERENCES payment_plan_rules(id)',
        'payment_plan_terms payment_plan_terms_plan_tariff_fkey FOREIGN KEY (plan_tariff_id, tenant_id) REFERENCES payment_plan_tariffs(id, tenant_id)',
        'payment_plan_terms payment_plan_terms_rules_check CHECK (((num_nonnulls(plan_rule_id, plan_tariff_id) = 0) OR (num_nonnulls(state_code, service_type, system_kind, customer_class) = 4)))',
        'utility_calendar_days utility_calendar_days_created_by_fkey FOREIGN KEY (created_by) REFERENCES users(id)',
        'utility_calendar_days utility_calendar_days_date_check CHECK (isfinite(calendar_date))',
        'utility_calendar_days utility_calendar_days_id_tenant_key UNIQUE (id, tenant_id)',
        'utility_calendar_days utility_calendar_days_pkey PRIMARY KEY (id)',
        'utility_calendar_days utility_calendar_days_reason_check CHECK ((reason ~ ''[[:alnum:]]''::text))',
        'utility_calendar_days utility_calendar_days_supersedes_fkey FOREIGN KEY (supersedes_id, tenant_id) REFERENCES utility_calendar_days(id, tenant_id)',
        'utility_calendar_days utility_calendar_days_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'utility_calendar_weeks utility_calendar_weeks_created_by_fkey FOREIGN KEY (created_by) REFERENCES users(id)',
        'utility_calendar_weeks utility_calendar_weeks_date_check CHECK (isfinite(effective_from))',
        'utility_calendar_weeks utility_calendar_weeks_days_check CHECK (((cardinality(business_days) >= 1) AND (array_position(business_days, NULL::integer) IS NULL) AND (array_position(staffed_days, NULL::integer) IS NULL) AND (cardinality(business_days) = ((((((((1 = ANY (business_days)))::integer + ((2 = ANY (business_days)))::integer) + ((3 = ANY (business_days)))::integer) + ((4 = ANY (business_days)))::integer) + ((5 = ANY (business_days)))::integer) + ((6 = ANY (business_days)))::integer) + ((7 = ANY (business_days)))::integer)) AND (cardinality(staffed_days) = ((((((((1 = ANY (staffed_days)))::integer + ((2 = ANY (staffed_days)))::integer) + ((3 = ANY (staffed_days)))::integer) + ((4 = ANY (staffed_days)))::integer) + ((5 = ANY (staffed_days)))::integer) + ((6 = ANY (staffed_days)))::integer) + ((7 = ANY (staffed_days)))::integer))))',
        'utility_calendar_weeks utility_calendar_weeks_id_tenant_key UNIQUE (id, tenant_id)',
        'utility_calendar_weeks utility_calendar_weeks_pkey PRIMARY KEY (id)',
        'utility_calendar_weeks utility_calendar_weeks_reason_check CHECK ((reason ~ ''[[:alnum:]]''::text))',
        'utility_calendar_weeks utility_calendar_weeks_supersedes_fkey FOREIGN KEY (supersedes_id, tenant_id) REFERENCES utility_calendar_weeks(id, tenant_id)',
        'utility_calendar_weeks utility_calendar_weeks_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)'
    ]::text[];
    c_tables CONSTANT text[] := ARRAY[
        -- @@TABLES@@
        'collections_customer_classes | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'collections_decision_rules | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'due_date_delay_events | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'due_date_delay_requests | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'late_fee_rules | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'late_fee_tariffs | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'payment_due_rules | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'payment_due_tariffs | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'payment_plan_rules | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'payment_plan_tariffs | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'utility_calendar_days | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'utility_calendar_weeks | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true'
    ]::text[];
    c_funcs CONSTANT text[] := ARRAY[
        -- @@FUNCS@@
        'assert_rule_read_committed(text) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | bbe697c1556aa47d7af712bb3f7a1d0c',
        'due_date_delay_bill_day(uuid,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 2e8f692bb66b58612874ecd00fa95f51',
        'enforce_append_only() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 70eaae82893a6a4a07b3801d57467534',
        'enforce_collections_decision() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | efbcf1af725d232c5880344d5e529360',
        'enforce_collections_decision_rule() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 3bee5fa0d2521c4bf7001cdd56740e7f',
        'enforce_due_date_delay_event() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 7ae2de1630c95bffbc68e379d88802b2',
        'enforce_due_date_delay_request() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | ef94fe1a57296bdf369f3d7bd2899e18',
        'enforce_late_fee_rules_cited() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 49e495fb1829b7aed7fb639eecb5baee',
        'enforce_no_hard_delete() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fc1ecc8886fea2127daec177a2142b24',
        'enforce_payment_plan_row() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 94f57db4dc0452146fdbe8e41e1816b7',
        'enforce_payment_plan_rules() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 6528b4f0983e322db6b331bad72c9a24',
        'enforce_utility_calendar_entry() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 94bb450ab7acd2170dd03a52db46ea10',
        'invoice_due_date_as_of(uuid,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 4ba857ff1ff473a2ebc4cf828f3a66d2',
        'invoice_lineage_root(uuid) | false | s | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | b5aa3f3d537335c0f7180c81488cdf7e',
        'is_invoice_issued(text) | false | i | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ae7902d156c2325132cef9149cae622f',
        'late_fee_rule_close_floor(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally} | 63b6940ce87a22ad240f307d740b7d71',
        'late_fee_tariff_close_floor(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 7e9a02dcbb8102ef86c0911dce1f7cdc',
        'late_fee_tariff_compare(jsonb,jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 4683950a9d76cc53688099195b14e9f9',
        'lateness_rule_insert_check(jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally} | 4e61762f729a85439f444e0c241aefdd',
        'lateness_rules_cite(text,text,regclass,uuid,regclass,uuid,uuid,text,text,text,text,date) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | f48eee37fd3cfce8a8cb9d8f7b359cfb',
        'lateness_tariff_insert_check(jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 78656ca79a67f32f5fcb1c92274f7882',
        'lateness_tariff_on_record(uuid,timestamp with time zone,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 1646cfda8c05c25e11cd0edf9e82dab8',
        'lateness_tenant_check(text,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | a6930e96ce5020a20b048358ec2a1502',
        'lateness_terms_check(text,jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 75824f04919cfe25f82a9e1a6a254539',
        'payment_due_rule_close_floor(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally} | b905186052b321278891c78baa8c0715',
        'payment_due_tariff_compare(jsonb,jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | e034d29b6872ab688f3372a57f48566e',
        'payment_plan_rule_close_floor(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally} | 919f09d68070d336cccf5db155f181d2',
        'payment_plan_tariff_close_floor(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | fb6df92969890b8a7b69b5299a5d4cb4',
        'payment_plan_tariff_compare(jsonb,jsonb) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 942d479f0420ee85d3ffb4fee4469d4f',
        'require_payment_plan_rules() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 06dedab2eaf7d74aa6273bc1eae4860f',
        'rule_law_row_as_of(regclass,uuid,text,text,text,jsonb,date) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ad13b28249e9193bcada04283b362943',
        'rule_row_cite(regclass,uuid,date) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 2275e986ae8318c8c0ada095dd6c23db',
        'stamp_lateness_recorder() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 30a9f6a87fd828ec91683e7c3d01b529',
        'stamp_log_created_at() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 557d1880e43c1e30af14dbb05b16ece3',
        'tenant_load_window_open(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 28e38bf6fa829bdabe26d1d1ffdb6ada',
        'utility_day_open(uuid,date,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | b7be46029da9443de4ebb429a3322772',
        'utility_next_business_day(uuid,date,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 185d40d4b9b46e4c0e06f2255b19d7c2'
    ]::text[];
    c_policies CONSTANT text[] := ARRAY[
        -- @@POLICIES@@
        'collections_decision_rules | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'due_date_delay_events | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'due_date_delay_requests | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'utility_calendar_days | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'utility_calendar_weeks | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -'
    ]::text[];
    c_columns CONSTANT text[] := ARRAY[
        -- @@COLUMNS@@
        'collections_customer_classes.class_code | text | true | -',
        'collections_customer_classes.description | text | true | -',
        'collections_customer_classes.service_type | text | true | -',
        'collections_customer_classes.source_note | text | true | -',
        'collections_customer_classes.state_code | text | true | -',
        'collections_decision_rules.created_at | timestamp with time zone | true | -',
        'collections_decision_rules.customer_class | text | true | -',
        'collections_decision_rules.decision_id | uuid | true | -',
        'collections_decision_rules.governing_date | date | true | -',
        'collections_decision_rules.id | uuid | true | -',
        'collections_decision_rules.late_fee_rule_id | uuid | false | -',
        'collections_decision_rules.late_fee_tariff_id | uuid | false | -',
        'collections_decision_rules.service_type | text | true | -',
        'collections_decision_rules.state_code | text | true | -',
        'collections_decision_rules.system_kind | text | true | -',
        'collections_decision_rules.tenant_id | uuid | true | -',
        'due_date_delay_events.created_at | timestamp with time zone | true | -',
        'due_date_delay_events.created_by | uuid | false | -',
        'due_date_delay_events.event_type | text | true | -',
        'due_date_delay_events.evidence_ref | text | false | -',
        'due_date_delay_events.id | uuid | true | -',
        'due_date_delay_events.occurred_on | date | true | -',
        'due_date_delay_events.reason | text | false | -',
        'due_date_delay_events.request_id | uuid | true | -',
        'due_date_delay_events.tenant_id | uuid | true | -',
        'due_date_delay_requests.attests_entire_premises | boolean | true | -',
        'due_date_delay_requests.attests_residential | boolean | true | -',
        'due_date_delay_requests.created_at | timestamp with time zone | true | -',
        'due_date_delay_requests.created_by | uuid | false | -',
        'due_date_delay_requests.customer_id | uuid | true | -',
        'due_date_delay_requests.id | uuid | true | -',
        'due_date_delay_requests.invoice_id | uuid | true | -',
        'due_date_delay_requests.location_id | uuid | true | -',
        'due_date_delay_requests.requested_on | date | true | -',
        'due_date_delay_requests.scope | text | true | -',
        'due_date_delay_requests.service_type | text | true | -',
        'due_date_delay_requests.state_code | text | true | -',
        'due_date_delay_requests.system_kind | text | true | -',
        'due_date_delay_requests.tenant_id | uuid | true | -',
        'late_fee_rules.closed_at | timestamp with time zone | false | -',
        'late_fee_rules.closed_by | text | false | -',
        'late_fee_rules.commission_jurisdiction | boolean | false | -',
        'late_fee_rules.created_at | timestamp with time zone | true | -',
        'late_fee_rules.customer_class | text | true | -',
        'late_fee_rules.effective_from | date | true | -',
        'late_fee_rules.effective_to | date | false | -',
        'late_fee_rules.exempt_program_codes | text[] | true | -',
        'late_fee_rules.id | uuid | true | -',
        'late_fee_rules.jurisdiction_span | int4range | true | -',
        'late_fee_rules.owner_span | int4multirange | true | -',
        'late_fee_rules.owner_types | text[] | false | -',
        'late_fee_rules.recorded_txid | bigint | false | -',
        'late_fee_rules.service_type | text | true | -',
        'late_fee_rules.source_note | text | true | -',
        'late_fee_rules.state_code | text | true | -',
        'late_fee_rules.system_kinds | text[] | false | -',
        'late_fee_rules.system_span | int4multirange | true | -',
        'late_fee_rules.terms | jsonb | true | -',
        'late_fee_rules.terms_kind | text | true | -',
        'late_fee_rules.terms_source | text | true | -',
        'late_fee_rules.terms_version | integer | true | -',
        'late_fee_tariffs.closed_at | timestamp with time zone | false | -',
        'late_fee_tariffs.closed_by | uuid | false | -',
        'late_fee_tariffs.created_at | timestamp with time zone | true | -',
        'late_fee_tariffs.created_by | uuid | false | -',
        'late_fee_tariffs.customer_class | text | true | -',
        'late_fee_tariffs.effective_from | date | true | -',
        'late_fee_tariffs.effective_to | date | false | -',
        'late_fee_tariffs.exempt_program_codes | text[] | true | -',
        'late_fee_tariffs.id | uuid | true | -',
        'late_fee_tariffs.recorded_txid | bigint | false | -',
        'late_fee_tariffs.service_type | text | true | -',
        'late_fee_tariffs.state_code | text | true | -',
        'late_fee_tariffs.system_kind | text | true | -',
        'late_fee_tariffs.tariff_reference | text | true | -',
        'late_fee_tariffs.tenant_id | uuid | true | -',
        'late_fee_tariffs.terms | jsonb | true | -',
        'late_fee_tariffs.terms_kind | text | true | -',
        'late_fee_tariffs.terms_source | text | true | -',
        'late_fee_tariffs.terms_version | integer | true | -',
        'payment_due_rules.closed_at | timestamp with time zone | false | -',
        'payment_due_rules.closed_by | text | false | -',
        'payment_due_rules.commission_jurisdiction | boolean | false | -',
        'payment_due_rules.created_at | timestamp with time zone | true | -',
        'payment_due_rules.customer_class | text | true | -',
        'payment_due_rules.effective_from | date | true | -',
        'payment_due_rules.effective_to | date | false | -',
        'payment_due_rules.id | uuid | true | -',
        'payment_due_rules.jurisdiction_span | int4range | true | -',
        'payment_due_rules.owner_span | int4multirange | true | -',
        'payment_due_rules.owner_types | text[] | false | -',
        'payment_due_rules.recorded_txid | bigint | false | -',
        'payment_due_rules.service_type | text | true | -',
        'payment_due_rules.source_note | text | true | -',
        'payment_due_rules.state_code | text | true | -',
        'payment_due_rules.system_kinds | text[] | false | -',
        'payment_due_rules.system_span | int4multirange | true | -',
        'payment_due_rules.terms | jsonb | true | -',
        'payment_due_rules.terms_kind | text | true | -',
        'payment_due_rules.terms_source | text | true | -',
        'payment_due_rules.terms_version | integer | true | -',
        'payment_due_tariffs.closed_at | timestamp with time zone | false | -',
        'payment_due_tariffs.closed_by | uuid | false | -',
        'payment_due_tariffs.created_at | timestamp with time zone | true | -',
        'payment_due_tariffs.created_by | uuid | false | -',
        'payment_due_tariffs.customer_class | text | true | -',
        'payment_due_tariffs.effective_from | date | true | -',
        'payment_due_tariffs.effective_to | date | false | -',
        'payment_due_tariffs.id | uuid | true | -',
        'payment_due_tariffs.recorded_txid | bigint | false | -',
        'payment_due_tariffs.service_type | text | true | -',
        'payment_due_tariffs.state_code | text | true | -',
        'payment_due_tariffs.system_kind | text | true | -',
        'payment_due_tariffs.tariff_reference | text | true | -',
        'payment_due_tariffs.tenant_id | uuid | true | -',
        'payment_due_tariffs.terms | jsonb | true | -',
        'payment_due_tariffs.terms_kind | text | true | -',
        'payment_due_tariffs.terms_source | text | true | -',
        'payment_due_tariffs.terms_version | integer | true | -',
        'payment_plan_rules.closed_at | timestamp with time zone | false | -',
        'payment_plan_rules.closed_by | text | false | -',
        'payment_plan_rules.commission_jurisdiction | boolean | false | -',
        'payment_plan_rules.created_at | timestamp with time zone | true | -',
        'payment_plan_rules.customer_class | text | true | -',
        'payment_plan_rules.effective_from | date | true | -',
        'payment_plan_rules.effective_to | date | false | -',
        'payment_plan_rules.id | uuid | true | -',
        'payment_plan_rules.jurisdiction_span | int4range | true | -',
        'payment_plan_rules.owner_span | int4multirange | true | -',
        'payment_plan_rules.owner_types | text[] | false | -',
        'payment_plan_rules.recorded_txid | bigint | false | -',
        'payment_plan_rules.service_type | text | true | -',
        'payment_plan_rules.source_note | text | true | -',
        'payment_plan_rules.state_code | text | true | -',
        'payment_plan_rules.system_kinds | text[] | false | -',
        'payment_plan_rules.system_span | int4multirange | true | -',
        'payment_plan_rules.terms | jsonb | true | -',
        'payment_plan_rules.terms_kind | text | true | -',
        'payment_plan_rules.terms_source | text | true | -',
        'payment_plan_rules.terms_version | integer | true | -',
        'payment_plan_tariffs.closed_at | timestamp with time zone | false | -',
        'payment_plan_tariffs.closed_by | uuid | false | -',
        'payment_plan_tariffs.created_at | timestamp with time zone | true | -',
        'payment_plan_tariffs.created_by | uuid | false | -',
        'payment_plan_tariffs.customer_class | text | true | -',
        'payment_plan_tariffs.effective_from | date | true | -',
        'payment_plan_tariffs.effective_to | date | false | -',
        'payment_plan_tariffs.id | uuid | true | -',
        'payment_plan_tariffs.recorded_txid | bigint | false | -',
        'payment_plan_tariffs.service_type | text | true | -',
        'payment_plan_tariffs.state_code | text | true | -',
        'payment_plan_tariffs.system_kind | text | true | -',
        'payment_plan_tariffs.tariff_reference | text | true | -',
        'payment_plan_tariffs.tenant_id | uuid | true | -',
        'payment_plan_tariffs.terms | jsonb | true | -',
        'payment_plan_tariffs.terms_kind | text | true | -',
        'payment_plan_tariffs.terms_source | text | true | -',
        'payment_plan_tariffs.terms_version | integer | true | -',
        'payment_plan_terms.customer_class | text | false | -',
        'payment_plan_terms.plan_rule_id | uuid | false | -',
        'payment_plan_terms.plan_tariff_id | uuid | false | -',
        'payment_plan_terms.rules_cited_on | date | false | -',
        'payment_plan_terms.service_type | text | false | -',
        'payment_plan_terms.state_code | text | false | -',
        'payment_plan_terms.system_kind | text | false | -',
        'utility_calendar_days.calendar_date | date | true | -',
        'utility_calendar_days.created_at | timestamp with time zone | true | -',
        'utility_calendar_days.created_by | uuid | false | -',
        'utility_calendar_days.id | uuid | true | -',
        'utility_calendar_days.is_business_day | boolean | true | -',
        'utility_calendar_days.is_staffed_day | boolean | true | -',
        'utility_calendar_days.reason | text | true | -',
        'utility_calendar_days.supersedes_id | uuid | false | -',
        'utility_calendar_days.tenant_id | uuid | true | -',
        'utility_calendar_weeks.business_days | integer[] | true | -',
        'utility_calendar_weeks.created_at | timestamp with time zone | true | -',
        'utility_calendar_weeks.created_by | uuid | false | -',
        'utility_calendar_weeks.effective_from | date | true | -',
        'utility_calendar_weeks.id | uuid | true | -',
        'utility_calendar_weeks.reason | text | true | -',
        'utility_calendar_weeks.staffed_days | integer[] | true | -',
        'utility_calendar_weeks.supersedes_id | uuid | false | -',
        'utility_calendar_weeks.tenant_id | uuid | true | -'
    ]::text[];
    c_tabset CONSTANT text[] := ARRAY['collections_customer_classes', 'utility_calendar_weeks', 'utility_calendar_days', 'due_date_delay_requests', 'due_date_delay_events', 'collections_decision_rules'];
    c_newtabs CONSTANT text[] := c_tabset;
    c_oldcols CONSTANT text[] := ARRAY['payment_plan_terms.state_code', 'payment_plan_terms.service_type', 'payment_plan_terms.system_kind', 'payment_plan_terms.customer_class', 'payment_plan_terms.plan_rule_id', 'payment_plan_terms.plan_tariff_id', 'payment_plan_terms.rules_cited_on'];
    c_indexes CONSTANT text[] := ARRAY[
        -- @@INDEXES@@
        'CREATE INDEX collections_decision_rules_rule_idx ON public.collections_decision_rules USING btree (late_fee_rule_id) WHERE (late_fee_rule_id IS NOT NULL)',
        'CREATE INDEX collections_decision_rules_tariff_idx ON public.collections_decision_rules USING btree (late_fee_tariff_id) WHERE (late_fee_tariff_id IS NOT NULL)',
        'CREATE INDEX collections_decision_rules_tenant_idx ON public.collections_decision_rules USING btree (tenant_id)',
        'CREATE INDEX due_date_delay_requests_invoice_idx ON public.due_date_delay_requests USING btree (invoice_id)',
        'CREATE INDEX due_date_delay_requests_premise_idx ON public.due_date_delay_requests USING btree (tenant_id, customer_id, location_id)',
        'CREATE INDEX payment_plan_terms_plan_rule_idx ON public.payment_plan_terms USING btree (plan_rule_id) WHERE (plan_rule_id IS NOT NULL)',
        'CREATE INDEX payment_plan_terms_plan_tariff_idx ON public.payment_plan_terms USING btree (plan_tariff_id) WHERE (plan_tariff_id IS NOT NULL)',
        'CREATE UNIQUE INDEX collections_customer_classes_pkey ON public.collections_customer_classes USING btree (state_code, service_type, class_code)',
        'CREATE UNIQUE INDEX collections_decision_rules_law_once ON public.collections_decision_rules USING btree (decision_id, service_type) WHERE (late_fee_rule_id IS NOT NULL)',
        'CREATE UNIQUE INDEX collections_decision_rules_pkey ON public.collections_decision_rules USING btree (id)',
        'CREATE UNIQUE INDEX collections_decision_rules_tariff_once ON public.collections_decision_rules USING btree (decision_id, service_type) WHERE (late_fee_tariff_id IS NOT NULL)',
        'CREATE UNIQUE INDEX due_date_delay_events_each_once ON public.due_date_delay_events USING btree (request_id, event_type)',
        'CREATE UNIQUE INDEX due_date_delay_events_pkey ON public.due_date_delay_events USING btree (id)',
        'CREATE UNIQUE INDEX due_date_delay_requests_id_tenant_key ON public.due_date_delay_requests USING btree (id, tenant_id)',
        'CREATE UNIQUE INDEX due_date_delay_requests_pkey ON public.due_date_delay_requests USING btree (id)',
        'CREATE UNIQUE INDEX utility_calendar_days_first_once ON public.utility_calendar_days USING btree (tenant_id, calendar_date) WHERE (supersedes_id IS NULL)',
        'CREATE UNIQUE INDEX utility_calendar_days_id_tenant_key ON public.utility_calendar_days USING btree (id, tenant_id)',
        'CREATE UNIQUE INDEX utility_calendar_days_pkey ON public.utility_calendar_days USING btree (id)',
        'CREATE UNIQUE INDEX utility_calendar_days_superseded_once ON public.utility_calendar_days USING btree (supersedes_id) WHERE (supersedes_id IS NOT NULL)',
        'CREATE UNIQUE INDEX utility_calendar_weeks_first_once ON public.utility_calendar_weeks USING btree (tenant_id, effective_from) WHERE (supersedes_id IS NULL)',
        'CREATE UNIQUE INDEX utility_calendar_weeks_id_tenant_key ON public.utility_calendar_weeks USING btree (id, tenant_id)',
        'CREATE UNIQUE INDEX utility_calendar_weeks_pkey ON public.utility_calendar_weeks USING btree (id)',
        'CREATE UNIQUE INDEX utility_calendar_weeks_superseded_once ON public.utility_calendar_weeks USING btree (supersedes_id) WHERE (supersedes_id IS NOT NULL)'
    ]::text[];
BEGIN
    -- Every trigger on the six new tables, exactly, and every -35 trigger on an older table, with its enabled mode.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text AS x
           FROM pg_catalog.pg_trigger t JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
          WHERE NOT t.tgisinternal AND c.relnamespace = 'public'::regnamespace AND c.relname = ANY (c_tabset)
         EXCEPT SELECT unnest(c_triggers))
        UNION ALL
        (SELECT unnest(c_triggers)
         EXCEPT SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text
                  FROM pg_catalog.pg_trigger t WHERE NOT t.tgisinternal)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 trigger is missing, changed, unlisted or not ENABLE ALWAYS:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_constraints) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint k
                        WHERE k.convalidated AND k.conrelid::regclass::text || ' ' || k.conname || ' ' || pg_catalog.pg_get_constraintdef(k.oid) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 constraint is missing, changed or not validated:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_tables) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                        WHERE c.oid = pg_catalog.to_regclass('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || coalesce(c.relacl::text, '-') || ' | ' || c.relrowsecurity::text || ' | ' || c.relforcerowsecurity::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 table''s grants or row security have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Every column of the six new tables and the six rule tables, and -35's
    -- columns on an older table, with its type, NOT NULL and column grants.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT c.relname || '.' || a.attname || ' | ' || pg_catalog.format_type(a.atttypid, a.atttypmod) || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-') AS x
           FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
          WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped
            AND (c.relname = ANY (c_newtabs) OR c.relname || '.' || a.attname = ANY (c_oldcols)
                 OR c.relname IN ('payment_due_rules', 'payment_due_tariffs', 'late_fee_rules', 'late_fee_tariffs', 'payment_plan_rules', 'payment_plan_tariffs'))
         EXCEPT SELECT unnest(c_columns))
        UNION ALL
        (SELECT unnest(c_columns)
         EXCEPT SELECT c.relname || '.' || a.attname || ' | ' || pg_catalog.format_type(a.atttypid, a.atttypmod) || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-')
                  FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
                 WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 column is missing or unlisted, lost NOT NULL, or changed its type, nullability or column grants:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Every index of the six new tables, exactly, and -35's on an older one.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT i.indexdef AS x FROM pg_catalog.pg_indexes i
          WHERE i.schemaname = 'public' AND i.tablename = ANY (c_tabset)
         EXCEPT SELECT unnest(c_indexes))
        UNION ALL
        (SELECT unnest(c_indexes)
         EXCEPT SELECT i.indexdef FROM pg_catalog.pg_indexes i WHERE i.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 index is missing, changed or unlisted:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_funcs) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc f
                        WHERE f.oid = pg_catalog.to_regprocedure('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || f.prosecdef::text || ' | ' || f.provolatile::text || ' | ' || f.proisstrict::text
                              || ' | ' || coalesce(array_to_string(f.proconfig, ';'), '-')
                              || ' | ' || coalesce(f.proacl::text, '-') || ' | ' || pg_catalog.md5(f.prosrc) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 function is missing, or its body, security, volatility, strictness, settings or grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-') AS x
           FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public' AND p.tablename = ANY (c_tabset)
         EXCEPT SELECT unnest(c_policies))
        UNION ALL
        (SELECT unnest(c_policies)
         EXCEPT SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                       || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-')
                  FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-35 table''s row-security policy is missing, changed or unlisted:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
END;
$fn$;
-- @@END CARRIED@@

DO $$ BEGIN
    PERFORM public.assert_lateness_guard_invariants();
    PERFORM public.assert_communication_guard_invariants();
    PERFORM public.assert_enrollment_guard_invariants();
    PERFORM public.assert_collections_guard_invariants();
    PERFORM public.assert_dispute_guard_invariants();
    PERFORM public.assert_seal_role_invariants();
    PERFORM public.assert_core_role_invariants();
    PERFORM public.assert_tenant_isolation_invariants();
    PERFORM public.assert_rule_table_invariants();
END $$;

-- ============================================================================
-- END PATCH v5.4.2-36
-- ============================================================================

COMMIT;

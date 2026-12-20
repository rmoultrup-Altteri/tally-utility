-- ============================================================================
-- PATCH v5.4.2-33 — program enrollments (2026-12-17; r2, r3 2026-12-17; r4, r5, r6 2026-12-19)
-- ============================================================================
-- Authority: Ryan 2026-12-16 ("go with your default, claim -33 and start the
-- design"; "build the patch", 2026-12-17). DECISION-LOG 2026-12-16: an end
-- date alone does not end a protection. Rulings: Kyle R-07 (an add-only
-- history of status changes with effective dates; a lapse is preceded by a
-- notice and never silently drops the customer), R-38 attachment 2 (lifting a
-- protection needs a supervisor and an evidence reference; a move toward
-- protection needs only a recorded reason), CCK-15 (the same shape; the
-- automatic path has no operator gate; never retroactive), K-CCK (fail toward
-- protection), K-07 (no assumed defaults).
-- Invariants: CI-065 (lifecycle), CI-060 (payment plan breach), CI-081 (a
-- medical hold names its installment agreement), CI-082 and CI-083 (the
-- stay's facts are written once); CI-062 and CI-064 carried.
-- Design: application/enrollments-build-2026-12-16/v5.4.2-33-design.md
-- r2:      application/enrollments-build-2026-12-16/v5.4.2-33-r2-plan.md (review
--          round 1: five ways around the gates on lifting a protection)
-- r3:      .../v5.4.2-33-r3-plan.md (review round 2: the one-active rule under
--          replica mode; a go-live moved later; a breach that cites nothing).
--          Ryan 2026-12-17 (DECISION-LOG): a breach for new arrears or late
--          payments cites its evidence; any user of the utility may record it.
-- r4:      .../v5.4.2-33-r4-plan.md (review round 3: one statement moving a
--          passed go-live and loading; typed history closing loads; a plan
--          replaced by one already failed). Ryan 2026-12-19 (DECISION-LOG): an
--          installment counts as missed only if it fell due on or after the
--          day its plan was recorded active.
-- r5:      .../v5.4.2-33-r5-plan.md (review round 4, all ready: a go-live
--          retyped as an earlier one and corrected the same day; tests; pins;
--          the UTC day stated).
-- r6:      .../v5.4.2-33-r6-plan.md (review round 5, all ready: the UTC note
--          corrected; a test). Ryan 2026-12-19 (DECISION-LOG): the core waits
--          for the utility's local due day to end before breaching (AC-69).
-- Tests:   tests/v5.4.2-33/battery-33.sql, races/enrollments-33.sh
--
-- What it builds
--   * customer_program_enrollment_events (add-only): every status move, with
--     the date it takes effect, a reason, and where a gate needs one an
--     evidence reference, a notice, a breach cause; the database fills the
--     event's id (r2: so ON CONFLICT can never drop the row whose trigger
--     already moved the status), the status moved from, who recorded it
--     (app.user_id) and when [S1].
--   * customer_program_enrollments.status is moved only by that table's
--     trigger: a direct write is refused for every role [S2a]; a new
--     enrollment is inserted pending [S2b]. Allowed moves [S3]:
--       pending_application -> active | canceled
--       active -> expired | breached | completed | canceled | superseded
--     every other status is final. An activation takes effect on the start
--     date [S3b]. 'completed' is new.
--   * Every move out of active takes effect the day it is recorded (UTC):
--     it applies now, so it is never dated later, and never earlier unless
--     it is a load (CCK-15: never retroactive) [S5a]. A calendar lapse is
--     therefore recorded only once today is past the end date, its notice
--     sent before today, and a missed installment was due on or before
--     today. An activation is dated its start date, earlier or later: a
--     protection that begins early fails toward protection [S3b].
--   * Lifting a protection (a protective type leaving active) [S4]:
--       canceled, completed       a tenant_admin of the enrollment's own
--                                 utility [S4a] and an evidence reference [S4b]
--                                 (r2: a completion, a paid-off plan's too, is
--                                 a lift like a cancel);
--       expired, event type       the same;
--       expired, calendar type    after the end date [S4d], with a notice sent
--                                 before the lapse takes effect [S4e];
--       breached                  the reason and the breach's cause (P4): a
--                                 missed installment names one of the plan's,
--                                 already due; new arrears or late payments
--                                 cite their evidence [P4c] (r3, Ryan
--                                 2026-12-17); no supervisor (the automatic
--                                 path, CCK-15).
--     Toward protection needs only the reason.
--   * Renewal is one act: activating an enrollment that names an active
--     predecessor supersedes it in the same trigger, by a database-written
--     event naming the successor, dated today [S6a]; a caller's
--     'superseded' is refused [S6b]. The one-active-per-type rule becomes a
--     deferrable exclusion constraint (same name), deferred across the swap,
--     so the protection flag is never recomputed false between the two rows.
--     r3: the event path also refuses an activation that leaves two actives
--     of one type, since the constraint's recheck runs ORIGIN only [S6f].
--     The event path checks the renewal's identity itself (same utility,
--     customer and type; not the enrollment itself), since -19's chain check
--     runs ORIGIN only [S6c]. A protective renewal whose protection ends
--     earlier than its active predecessor's (a calendar end before the
--     predecessor's, or where the predecessor had none or was
--     event-terminated) is a lift: a supervisor [S6d] and evidence [S6e].
--   * Facts frozen once an enrollment leaves pending: type, start and end
--     dates, expiry type, renewal link; the tenant and the customer always,
--     also under replica mode [F1]. While pending, the type is fixed once
--     anything hangs on it: plan rows, an installment agreement it names, a
--     hold that names it [F2].
--   * enrollments_past_end(tenant, day): active calendar enrollments past
--     their end date with no lapse recorded (S7). An end date alone ends
--     nothing: recompute_do_not_disconnect is unchanged.
--   * Payment plans: payment_plan_terms (covered amount; whether current
--     bills must be paid too, no default) and payment_plan_installments
--     (numbered, dated, positive); a plan activates only with terms and
--     installments numbered 1..n, dated in order, summing to the covered
--     amount [P3a, P3b, P3e]; written only while pending [P3c]; only for a
--     payment_arrangement of the same utility [P3d]. A breach names its cause
--     [P4a]; a missed installment names one of the plan's that fell due on or
--     after the day the plan was recorded active and before the breach (r4,
--     Ryan 2026-12-19; a load: due on or before the breach) [P4b];
--     a breach only where program_types.breach_applies [P5].
--   * A medical hold may name its installment agreement
--     (installment_agreement_id): a payment_arrangement of the same customer
--     [P6a], set once, never changed or cleared [P6b].
--   * Loads from the old system (is_load): recorded on or before the
--     utility's go-live day (tenants.cutover_date), or it has none yet: the
--     window closes when go-live passes, whatever the load's date, and stays
--     closed though the date is later moved or cleared (r3, r4): moving or
--     clearing a go-live that has passed, and was in force before that day,
--     records tenant_load_window_closures at once, from a BEFORE trigger on
--     tenants, so a load later in the same statement sees it; a date typed in
--     the past and corrected the same day closes nothing. The closures table
--     is written only by that trigger, never changed or removed [M2]; never on an enrollment that already has a live (non-load)
--     event [M3]. A load may backdate a lift and needs no supervisor or
--     evidence; still a reason and the allowed moves; a load out of active is
--     never dated after today. A load renewal's superseded event is a load,
--     dated the earlier of the renewal's start and today. History found after
--     go-live is recorded the ordinary way, through its gates.
--   * assert_enrollment_guard_invariants().
--
-- Migration: existing enrollments get one event each (their current status,
-- loaded at this patch, no recorder; stated as an approximation). An active
-- payment plan with no terms is listed by a NOTICE, not refused: P3 applies
-- at activation.
--
-- Lock order (a rule): an event locks its enrollment (FOR UPDATE), then its
-- predecessor (S6, FOR UPDATE, r2: before the successor's update), then the
-- customer (through recompute_do_not_disconnect). A plan row locks its
-- enrollment (FOR SHARE); a hold naming a plan locks the plan (FOR SHARE),
-- which a retype of the plan's row waits on, and the reverse. Events, plan
-- rows, a pending retype and a link run only under READ COMMITTED (25000
-- otherwise). Every writer retries 40P01, 40001: two writers of one pending
-- plan that each then activate it can deadlock (share then update), and the
-- retry covers it.
--
-- Who writes (r2 notes): the core's lapse run (enrollments_past_end, then
-- the notice, then the lapse) records through tally_app under a user, like
-- deposit_events; tally_core reads only. A superuser history load sets
-- app.user_id like any writer (the recorder is required). A hold may name a
-- plan in any status; what a breached or ended plan does to its hold is
-- wave 7's (R5).
--
-- Residuals (left on purpose)
--   R1. Days are UTC dates (as -26 R1): forward-only and a load's go-live
--       bound compare UTC dates.
--   R2. Budget billing, SCRA and third-party notification keep their
--       payloads in enrollment_data (the core's; SCRA's cap is wave 7's).
--   R3. A lapse's notice is a reference and a date until the notices patch
--       gives it a row to cite.
--   R4. dunning_events' payment_plan_created / payment_plan_broken cite no
--       enrollment event (-26's pinned table; a later patch).
--   R5. What a breached installment agreement does to its medical hold, and
--       whether a hold must have one, wait for wave 7's rule data (16 TAC
--       §7.45 binds GURA utilities only).
--   R6. Any app user of the utility may enroll and activate: no gate toward
--       protection has a source.
--   R7. Which program types are protective, and breach_applies, are
--       platform data in program_types (unchanged in kind).
--   R8. A breach's evidence (new arrears, late payments) is a reference the
--       recorder gives, as a notice is (R3), until those records can be cited.
--   Notes (r6, correcting r5): every day here is the UTC day (R1), which
--   turns at 6 pm Central (7 pm in summer). These are the accepted UTC
--   boundaries, and they cut both ways:
--     * against the customer: an installment due today counts as missed
--       from the next UTC day, which in Texas begins at 6 pm on the due date
--       itself; the database admits that breach. The core's breach run and
--       the app wait for the utility's local due day to end (AC-69, Ryan
--       2026-12-19);
--     * toward protection: a plan recorded active after 6 pm Central is
--       recorded on the next UTC day, so an installment due that local day is
--       never counted;
--     * either way, for a go-live typed wrong and corrected (r7 wording,
--       review round 6, Opus S1): typed before 6 pm Central and corrected
--       after it falls on two UTC days and closes loading, though both were
--       one local day; typed after 6 pm and corrected the next morning before
--       6 pm falls on one UTC day and leaves loading open, though they were
--       two local days.
--   "Latest" recorder row means highest seq (an identity, uncached, in write
--   order; writers on one utility wait on its row). A restore or failover
--   that reorders the sequence could make a latest row name another date,
--   which closes loading (toward protection).
--   Notes (r4): a transaction open across midnight UTC sees the day it
--   began (R1). The go-live history's source guard runs ORIGIN only: the
--   owner under replica mode may write recorder rows (the owner is trusted).
--   A plan may be activated today with a later start date.
--   Notes (r3): a plan entered with no end date and renewed with one counts
--   as shorter and needs a supervisor (fails toward protection: enter plans
--   with their end date). Two pending enrollments naming each other never
--   activate. A lapse notice may be dated after the end date (R3).
-- ============================================================================

SELECT to_regclass('public.customer_program_enrollment_events') IS NOT NULL AS already \gset
\if :already
DO $$ BEGIN RAISE NOTICE 'v5.4.2-33: already applied (customer_program_enrollment_events exists); nothing to do'; END $$;
\else
BEGIN;

-- ----------------------------------------------------------------------------
-- 1. program_types.breach_applies; the status list; the medical hold's link
-- ----------------------------------------------------------------------------
ALTER TABLE public.program_types ADD COLUMN breach_applies boolean NOT NULL DEFAULT false;
UPDATE public.program_types SET breach_applies = true WHERE code = 'payment_arrangement';
ALTER TABLE public.program_types ALTER COLUMN breach_applies DROP DEFAULT;
COMMENT ON COLUMN public.program_types.breach_applies IS
    'v5.4.2-33 (P5). Whether an enrollment of this type can be breached (its terms broken): true for payment_arrangement alone (CI-060). No default: a new type states it.';

ALTER TABLE public.customer_program_enrollments DROP CONSTRAINT customer_program_enrollments_status_check;
ALTER TABLE public.customer_program_enrollments ADD CONSTRAINT customer_program_enrollments_status_check
    CHECK (status = ANY (ARRAY['pending_application'::text, 'active'::text, 'expired'::text, 'breached'::text,
                               'completed'::text, 'canceled'::text, 'superseded'::text]));

ALTER TABLE public.customer_program_enrollments
    ADD COLUMN installment_agreement_id uuid
        CONSTRAINT customer_program_enrollments_installment_agreement_fkey REFERENCES public.customer_program_enrollments(id);
COMMENT ON COLUMN public.customer_program_enrollments.installment_agreement_id IS
    'v5.4.2-33 (P6, CI-081). A medical hold''s installment agreement: a payment_arrangement of the same customer. Set once, never changed or cleared. Whether a hold must name one is jurisdiction rule data (wave 7).';

-- One active enrollment per type and customer, now deferrable so a renewal
-- can activate its successor before superseding its predecessor (S6).
DROP INDEX public.idx_cpe_one_active_per_type;
ALTER TABLE public.customer_program_enrollments ADD CONSTRAINT idx_cpe_one_active_per_type
    EXCLUDE USING btree (tenant_id WITH =, customer_id WITH =, program_type WITH =) WHERE (status = 'active')
    DEFERRABLE INITIALLY IMMEDIATE;

-- ----------------------------------------------------------------------------
-- 2. Payment plans (P1, P2)
-- ----------------------------------------------------------------------------
CREATE TABLE public.payment_plan_terms (
    enrollment_id          uuid PRIMARY KEY REFERENCES public.customer_program_enrollments(id),
    tenant_id              uuid NOT NULL REFERENCES public.tenants(id),
    covered_amount         numeric(12,2) NOT NULL,
    current_bills_required boolean NOT NULL,
    created_at             timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT payment_plan_terms_covered_amount_check CHECK (covered_amount > 0 AND covered_amount <> 'NaN'::numeric)
);
COMMENT ON TABLE public.payment_plan_terms IS
    'v5.4.2-33 (P1, CI-060). A payment_arrangement''s terms: the amount the plan covers and whether the customer must also pay each current bill (no default: 16 TAC §7.45 requires it, a city''s plan may not). Written only while the enrollment is pending; frozen from activation.';

CREATE TABLE public.payment_plan_installments (
    id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id          uuid NOT NULL REFERENCES public.tenants(id),
    enrollment_id      uuid NOT NULL REFERENCES public.customer_program_enrollments(id),
    installment_number integer NOT NULL,
    due_date           date NOT NULL,
    amount             numeric(12,2) NOT NULL,
    created_at         timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT payment_plan_installments_number_check CHECK (installment_number > 0),
    CONSTRAINT payment_plan_installments_amount_check CHECK (amount > 0 AND amount <> 'NaN'::numeric),
    CONSTRAINT payment_plan_installments_one_number UNIQUE (enrollment_id, installment_number)
);
COMMENT ON TABLE public.payment_plan_installments IS
    'v5.4.2-33 (P2, CI-060). A payment_arrangement''s installments, numbered 1..n, dated in order, summing to the covered amount at activation (P3). Written only while the enrollment is pending; frozen from activation.';

-- ----------------------------------------------------------------------------
-- 3. The event record (S1)
-- ----------------------------------------------------------------------------
CREATE TABLE public.customer_program_enrollment_events (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id      uuid NOT NULL REFERENCES public.tenants(id),
    enrollment_id  uuid NOT NULL REFERENCES public.customer_program_enrollments(id),
    to_status      text NOT NULL,
    from_status    text,
    effective_date date NOT NULL,
    reason         text NOT NULL,
    evidence_ref   text,
    notice_ref     text,
    notice_sent_on date,
    breach_cause   text,
    installment_id uuid REFERENCES public.payment_plan_installments(id),
    is_load        boolean DEFAULT false NOT NULL,
    recorded_by    uuid REFERENCES public.users(id),
    recorded_at    timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT customer_program_enrollment_events_to_status_check
        CHECK (to_status = ANY (ARRAY['pending_application'::text, 'active'::text, 'expired'::text, 'breached'::text,
                                      'completed'::text, 'canceled'::text, 'superseded'::text])),
    CONSTRAINT customer_program_enrollment_events_breach_cause_check
        CHECK (breach_cause = ANY (ARRAY['missed_installment'::text, 'new_arrears'::text, 'late_payments'::text])),
    -- Only the migration's one event per enrollment has no recorder (M1).
    CONSTRAINT customer_program_enrollment_events_recorder_check CHECK (recorded_by IS NOT NULL OR from_status IS NULL)
);
CREATE INDEX customer_program_enrollment_events_enrollment_idx ON public.customer_program_enrollment_events (enrollment_id, recorded_at);
COMMENT ON TABLE public.customer_program_enrollment_events IS
    'v5.4.2-33 (S1, Kyle R-07, CI-065). Add-only: every status move of a program enrollment, with the date it takes effect, a reason, and the gate''s evidence (an evidence reference, a lapse notice, a breach cause). The database fills from_status, recorded_by (app.user_id) and recorded_at, and moves the enrollment''s status. A protection is lifted only through the gates of S4 (R-38 attachment 2, CCK-15).';

-- M1: one event per existing enrollment, before the guards exist.
INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, from_status, effective_date, reason, is_load, recorded_by)
SELECT e.tenant_id, e.id, e.status, NULL,
       CASE WHEN e.status NOT IN ('pending_application', 'active') AND e.effective_end_date IS NOT NULL THEN e.effective_end_date
            ELSE e.effective_start_date END,
       'loaded at v5.4.2-33: earlier history was not recorded', true, NULL
  FROM public.customer_program_enrollments e;

DO $$
DECLARE
    v_list text;
BEGIN
    SELECT string_agg(e.id::text, ', ' ORDER BY e.id) INTO v_list
      FROM public.customer_program_enrollments e
     WHERE e.program_type = 'payment_arrangement' AND e.status = 'active'
       AND NOT EXISTS (SELECT 1 FROM public.payment_plan_terms t WHERE t.enrollment_id = e.id);
    IF v_list IS NOT NULL THEN
        RAISE NOTICE 'v5.4.2-33: active payment plans with no terms (left as they are; P3 applies at activation): %', v_list;
    END IF;
END $$;

-- ----------------------------------------------------------------------------
-- 4. Row security and grants
-- ----------------------------------------------------------------------------
ALTER TABLE public.customer_program_enrollment_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customer_program_enrollment_events FORCE ROW LEVEL SECURITY;
ALTER TABLE public.payment_plan_terms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_plan_terms FORCE ROW LEVEL SECURITY;
ALTER TABLE public.payment_plan_installments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_plan_installments FORCE ROW LEVEL SECURITY;
CREATE POLICY tenant_isolation ON public.customer_program_enrollment_events
    USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())));
CREATE POLICY tenant_isolation ON public.payment_plan_terms
    USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())));
CREATE POLICY tenant_isolation ON public.payment_plan_installments
    USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())));

REVOKE ALL ON public.customer_program_enrollment_events, public.payment_plan_terms, public.payment_plan_installments FROM PUBLIC;
REVOKE ALL ON public.customer_program_enrollment_events, public.payment_plan_terms, public.payment_plan_installments FROM tally_app;
REVOKE ALL ON public.customer_program_enrollment_events, public.payment_plan_terms, public.payment_plan_installments FROM tally_core;
GRANT SELECT, INSERT ON public.customer_program_enrollment_events TO tally_app;
GRANT SELECT, INSERT, UPDATE ON public.payment_plan_terms, public.payment_plan_installments TO tally_app;
GRANT SELECT ON public.customer_program_enrollment_events, public.payment_plan_terms, public.payment_plan_installments TO tally_core;

-- ----------------------------------------------------------------------------
-- 5. The enrollment row's guard (S2, F1, P6)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_enrollment_lifecycle() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_t public.customer_program_enrollments%ROWTYPE;
BEGIN
    -- r2: a pending retype and a link read other rows after a lock (lesson
    -- every-guard-reading-other-rows-pins-isolation).
    IF ((TG_OP = 'UPDATE' AND NEW.program_type IS DISTINCT FROM OLD.program_type)
        OR (NEW.installment_agreement_id IS NOT NULL
            AND (TG_OP = 'INSERT' OR NEW.installment_agreement_id IS DISTINCT FROM OLD.installment_agreement_id)))
       AND pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: a type change or an installment agreement is written only under READ COMMITTED (this transaction is %s): its check reads rows after waiting on their locks (v5.4.2-33)', NEW.id, pg_catalog.current_setting('transaction_isolation')),
            ERRCODE = 'invalid_transaction_state';
    END IF;
    IF TG_OP = 'INSERT' THEN
        IF NEW.status IS DISTINCT FROM 'pending_application' THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: a new enrollment starts pending_application; it becomes %s by an event in customer_program_enrollment_events [S2b] (v5.4.2-33)', NEW.id, NEW.status),
                ERRCODE = 'check_violation';
        END IF;
    ELSE
        -- Facts first, before any branch (lesson early-return-branches-skip-fences).
        IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id
           OR NEW.customer_id IS DISTINCT FROM OLD.customer_id
           OR (OLD.status <> 'pending_application'
               AND (NEW.program_type, NEW.effective_start_date, NEW.effective_end_date, NEW.expiry_type, NEW.supersedes_enrollment_id)
                   IS DISTINCT FROM (OLD.program_type, OLD.effective_start_date, OLD.effective_end_date, OLD.expiry_type, OLD.supersedes_enrollment_id)) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: once an enrollment has left pending its type, dates, expiry type and renewal link are fixed, and its utility and customer always are; to correct one, end it with a reason and enroll anew [F1] (v5.4.2-33)', OLD.id),
                ERRCODE = 'check_violation';
        END IF;
        -- F2 (r2): a pending type is fixed once anything hangs on it. The
        -- retype holds this row, which a plan row and a link lock FOR SHARE.
        IF NEW.program_type IS DISTINCT FROM OLD.program_type
           AND (OLD.installment_agreement_id IS NOT NULL
                OR EXISTS (SELECT 1 FROM public.payment_plan_terms t WHERE t.enrollment_id = OLD.id)
                OR EXISTS (SELECT 1 FROM public.payment_plan_installments i WHERE i.enrollment_id = OLD.id)
                OR EXISTS (SELECT 1 FROM public.customer_program_enrollments h WHERE h.installment_agreement_id = OLD.id)) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: its type is fixed once a payment plan''s terms or installments, an installment agreement it names, or a hold naming it hang on it; to correct one, cancel it and enroll anew [F2] (v5.4.2-33)', OLD.id),
                ERRCODE = 'check_violation';
        END IF;
        IF NEW.status IS DISTINCT FROM OLD.status AND pg_catalog.pg_trigger_depth() < 2 THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: status is the database''s — it moves when an event is recorded in customer_program_enrollment_events [S2a] (v5.4.2-33)', OLD.id),
                ERRCODE = 'check_violation';
        END IF;
        IF NEW.installment_agreement_id IS DISTINCT FROM OLD.installment_agreement_id
           AND (OLD.installment_agreement_id IS NOT NULL OR OLD.status NOT IN ('pending_application', 'active')) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: a medical hold''s installment agreement is set once, while it is pending or active, and never changed or cleared [P6b] (v5.4.2-33)', OLD.id),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    IF NEW.installment_agreement_id IS NOT NULL
       AND (TG_OP = 'INSERT' OR NEW.installment_agreement_id IS DISTINCT FROM OLD.installment_agreement_id) THEN
        -- r2: FOR SHARE, so a retype of the plan and this link serialize (F2).
        SELECT * INTO v_t FROM public.customer_program_enrollments WHERE id = NEW.installment_agreement_id FOR SHARE;
        IF NEW.program_type <> 'medical_certificate' OR NOT FOUND
           OR v_t.tenant_id IS DISTINCT FROM NEW.tenant_id OR v_t.customer_id IS DISTINCT FROM NEW.customer_id
           OR v_t.program_type <> 'payment_arrangement' THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: only a medical hold names an installment agreement, and it is a payment_arrangement of the same customer [P6a] (v5.4.2-33, CI-081)', NEW.id),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_enrollment_lifecycle() IS
    'v5.4.2-33 (S2, F1, F2, P6). BEFORE INSERT OR UPDATE on customer_program_enrollments: born pending [S2b]; status moved only by the event trigger (depth fence) [S2a]; facts fixed once it leaves pending, the tenant and customer always [F1]; a pending type fixed once something hangs on it [F2]; a medical hold''s installment agreement valid, its plan locked FOR SHARE [P6a], and set once [P6b]; a retype or a link only under READ COMMITTED.';
CREATE TRIGGER a_enforce_enrollment_lifecycle BEFORE INSERT OR UPDATE ON public.customer_program_enrollments
    FOR EACH ROW EXECUTE FUNCTION public.enforce_enrollment_lifecycle();
ALTER TABLE public.customer_program_enrollments ENABLE ALWAYS TRIGGER a_enforce_enrollment_lifecycle;

-- ----------------------------------------------------------------------------
-- 6. Payment plan rows' guard (P3c, P3d)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_payment_plan_row() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_enrollment uuid;
    v_tenant     uuid;
    v_e          public.customer_program_enrollments%ROWTYPE;
BEGIN
    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: a payment plan is written only under READ COMMITTED (this transaction is %s): its activation check must see it (v5.4.2-33)', TG_TABLE_NAME, pg_catalog.current_setting('transaction_isolation')),
            ERRCODE = 'invalid_transaction_state';
    END IF;
    IF TG_OP = 'DELETE' THEN
        v_enrollment := OLD.enrollment_id; v_tenant := OLD.tenant_id;
    ELSE
        IF TG_OP = 'UPDATE' AND (NEW.enrollment_id, NEW.tenant_id) IS DISTINCT FROM (OLD.enrollment_id, OLD.tenant_id) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: the plan a row belongs to never changes [P3c] (v5.4.2-33)', TG_TABLE_NAME),
                ERRCODE = 'check_violation';
        END IF;
        v_enrollment := NEW.enrollment_id; v_tenant := NEW.tenant_id;
    END IF;
    -- Lock order: the enrollment, which an activation holds FOR UPDATE.
    SELECT * INTO v_e FROM public.customer_program_enrollments WHERE id = v_enrollment FOR SHARE;
    IF NOT FOUND OR v_e.program_type <> 'payment_arrangement' OR v_e.tenant_id IS DISTINCT FROM v_tenant THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: terms and installments belong to a payment_arrangement enrollment of the same utility; %s is not one [P3d] (v5.4.2-33)', TG_TABLE_NAME, v_enrollment),
            ERRCODE = 'check_violation';
    END IF;
    IF v_e.status <> 'pending_application' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: plan %s is %s — its terms and installments are fixed from activation; a changed schedule is a renewal [P3c] (v5.4.2-33)', TG_TABLE_NAME, v_enrollment, v_e.status),
            ERRCODE = 'check_violation';
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_payment_plan_row() IS
    'v5.4.2-33 (P3c, P3d). BEFORE INSERT OR UPDATE OR DELETE on payment_plan_terms and payment_plan_installments: a payment_arrangement of the row''s own utility [P3d], still pending [P3c], its enrollment locked FOR SHARE; READ COMMITTED only.';
CREATE TRIGGER a_enforce_payment_plan_row BEFORE INSERT OR UPDATE OR DELETE ON public.payment_plan_terms
    FOR EACH ROW EXECUTE FUNCTION public.enforce_payment_plan_row();
CREATE TRIGGER a_enforce_payment_plan_row BEFORE INSERT OR UPDATE OR DELETE ON public.payment_plan_installments
    FOR EACH ROW EXECUTE FUNCTION public.enforce_payment_plan_row();
ALTER TABLE public.payment_plan_terms ENABLE ALWAYS TRIGGER a_enforce_payment_plan_row;
ALTER TABLE public.payment_plan_installments ENABLE ALWAYS TRIGGER a_enforce_payment_plan_row;
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.payment_plan_terms FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.payment_plan_installments FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.payment_plan_terms ENABLE ALWAYS TRIGGER no_truncate;
ALTER TABLE public.payment_plan_installments ENABLE ALWAYS TRIGGER no_truncate;

-- ----------------------------------------------------------------------------
-- 7. The event guard: the move, its gates, and the status (S1, S3-S6, P3-P5, M2)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_enrollment_event() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_user       uuid;
    v_u          public.users%ROWTYPE;
    v_e          public.customer_program_enrollments%ROWTYPE;
    v_p          public.customer_program_enrollments%ROWTYPE;
    v_type       public.program_types%ROWTYPE;
    v_today      date := (pg_catalog.now() AT TIME ZONE 'UTC')::date;
    v_cutover    date;
    v_lifting    boolean;
    v_covered    numeric;
    v_n          integer;
    v_max        integer;
    v_sum        numeric;
    v_disorder   boolean;
    v_recorded   date;
BEGIN
    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment event: recorded only under READ COMMITTED (this transaction is %s): its checks read rows after waiting on their locks (v5.4.2-33)', pg_catalog.current_setting('transaction_isolation')),
            ERRCODE = 'invalid_transaction_state';
    END IF;
    -- S1c: the recorder is the session's user, active, of this utility (a
    -- platform administrator acts through the utility's Tally User).
    BEGIN
        v_user := NULLIF(pg_catalog.current_setting('app.user_id', true), '')::uuid;
    EXCEPTION WHEN OTHERS THEN
        v_user := NULL;
    END;
    IF v_user IS NOT NULL THEN
        SELECT * INTO v_u FROM public.users u WHERE u.id = v_user AND u.is_active;
    END IF;
    IF v_user IS NULL OR v_u.id IS NULL OR (v_u.tenant_id IS DISTINCT FROM NEW.tenant_id AND v_u.role <> 'platform_admin')
       OR (NEW.recorded_by IS NOT NULL AND NEW.recorded_by IS DISTINCT FROM v_user) THEN
        RAISE EXCEPTION USING
            MESSAGE = 'enrollment event: recorded by the session''s own user (app.user_id), an active user of the utility; the database fills recorded_by [S1c] (v5.4.2-33)',
            ERRCODE = 'check_violation';
    END IF;
    NEW.recorded_by := v_user;
    NEW.recorded_at := pg_catalog.now();
    -- r2 (lesson before-trigger-effects-survive-on-conflict): this trigger
    -- moves the status, so no caller's row may conflict and be dropped after
    -- it ran. The id is the table's only unique key.
    NEW.id := pg_catalog.gen_random_uuid();
    IF NEW.reason IS NULL OR NEW.reason !~ '[[:alnum:]]' THEN
        RAISE EXCEPTION USING
            MESSAGE = 'enrollment event: every move states its reason (at least one letter or digit) [S1a] (v5.4.2-33)',
            ERRCODE = 'check_violation';
    END IF;
    -- Lock order: the enrollment first.
    SELECT * INTO v_e FROM public.customer_program_enrollments WHERE id = NEW.enrollment_id FOR UPDATE;
    IF NOT FOUND OR v_e.tenant_id IS DISTINCT FROM NEW.tenant_id THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment event: %s is not an enrollment of this utility [S1e] (v5.4.2-33)', NEW.enrollment_id),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.from_status IS NOT NULL AND NEW.from_status IS DISTINCT FROM v_e.status THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment event: enrollment %s is %s, not %s; the database fills from_status [S1b] (v5.4.2-33)', v_e.id, v_e.status, NEW.from_status),
            ERRCODE = 'check_violation';
    END IF;
    NEW.from_status := v_e.status;
    IF NEW.to_status = 'superseded' AND pg_catalog.pg_trigger_depth() < 2 THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: only a renewal supersedes an enrollment — activate the enrollment that names it [S6b] (v5.4.2-33)', v_e.id),
            ERRCODE = 'check_violation';
    END IF;
    IF NOT ((v_e.status = 'pending_application' AND NEW.to_status IN ('active', 'canceled'))
            OR (v_e.status = 'active' AND NEW.to_status IN ('expired', 'breached', 'completed', 'canceled', 'superseded'))) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: no move from %s to %s (pending becomes active or canceled; active becomes expired, breached, completed, canceled or superseded; the rest are final) [S3] (v5.4.2-33)', v_e.id, v_e.status, NEW.to_status),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.to_status = 'active' AND NEW.effective_date IS DISTINCT FROM v_e.effective_start_date THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: an activation takes effect on the start date, %s [S3b] (v5.4.2-33)', v_e.id, v_e.effective_start_date),
            ERRCODE = 'check_violation';
    END IF;
    -- S5 (r2; lesson effective-date-of-an-immediate-move): a move out of
    -- active applies now, so it is dated today: never later, and never
    -- earlier unless it is a load (CCK-15).
    IF v_e.status = 'active'
       AND (NEW.effective_date > v_today OR (NEW.effective_date < v_today AND NOT NEW.is_load)) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: a move out of active takes effect the day it is recorded, today (%s): never later (it applies now), never earlier (never retroactive) [S5a] (v5.4.2-33, CCK-15)', v_e.id, v_today),
            ERRCODE = 'check_violation';
    END IF;
    SELECT * INTO v_type FROM public.program_types WHERE code = v_e.program_type;
    -- P4, P5: a breach and its cause.
    IF NEW.to_status = 'breached' THEN
        IF NOT v_type.breach_applies THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: a %s enrollment has no terms to breach [P5] (v5.4.2-33)', v_e.id, v_e.program_type),
                ERRCODE = 'check_violation';
        END IF;
        IF NEW.breach_cause IS NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: a breach names its cause (missed_installment, new_arrears, late_payments) [P4a] (v5.4.2-33, CI-060)', v_e.id),
                ERRCODE = 'check_violation';
        END IF;
        -- r4 (Ryan 2026-12-19): missed only if it fell due on or after the
        -- day the plan was recorded active, and before the breach; a load
        -- keeps due on or before the breach.
        SELECT (x.recorded_at AT TIME ZONE 'UTC')::date INTO v_recorded
          FROM public.customer_program_enrollment_events x
         WHERE x.enrollment_id = v_e.id AND x.to_status = 'active';
        IF (NEW.breach_cause = 'missed_installment') <> (NEW.installment_id IS NOT NULL)
           OR (NEW.installment_id IS NOT NULL AND NOT EXISTS (
                   SELECT 1 FROM public.payment_plan_installments i
                    WHERE i.id = NEW.installment_id AND i.enrollment_id = v_e.id
                      AND CASE WHEN NEW.is_load THEN i.due_date <= NEW.effective_date
                               ELSE i.due_date < NEW.effective_date AND i.due_date >= v_recorded END)) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: a missed installment names one of this plan''s installments that fell due on or after the day the plan was recorded active (%s) and before the breach; no other cause names one [P4b] (v5.4.2-33)', v_e.id, v_recorded),
                ERRCODE = 'check_violation';
        END IF;
        -- P4c (r3, Ryan 2026-12-17): the other causes cite their evidence.
        IF NEW.breach_cause IN ('new_arrears', 'late_payments') AND NOT NEW.is_load
           AND (NEW.evidence_ref IS NULL OR NEW.evidence_ref !~ '[[:alnum:]]') THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: a breach for new arrears or late payments cites its evidence (the unpaid bill, the late payments: a reference with at least one letter or digit) [P4c] (v5.4.2-33, R-38 attachment 2)', v_e.id),
                ERRCODE = 'check_violation';
        END IF;
    ELSIF NEW.breach_cause IS NOT NULL OR NEW.installment_id IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: only a breach names a cause or an installment [P4a] (v5.4.2-33)', v_e.id),
            ERRCODE = 'check_violation';
    END IF;
    -- M2, M3 (r2): loads are recorded only until go-live day has passed,
    -- and never on an enrollment with a live event.
    IF NEW.is_load THEN
        SELECT t.cutover_date INTO v_cutover FROM public.tenants t WHERE t.id = v_e.tenant_id;
        IF (v_cutover IS NOT NULL AND v_today > v_cutover)
           OR EXISTS (SELECT 1 FROM public.tenant_load_window_closures w WHERE w.tenant_id = v_e.tenant_id) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: loads from the old system close when go-live (%s now) has passed, and stay closed though it is later moved or cleared; record the move the ordinary way, through its gates [M2] (v5.4.2-33)', v_e.id, coalesce(v_cutover::text, 'none')),
                ERRCODE = 'check_violation';
        END IF;
        IF EXISTS (SELECT 1 FROM public.customer_program_enrollment_events x WHERE x.enrollment_id = v_e.id AND NOT x.is_load) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: it has live history; a load from the old system never follows a recorded move [M3] (v5.4.2-33)', v_e.id),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    -- S4, S5: lifting a protection.
    v_lifting := v_type.is_disconnect_protective AND v_e.status = 'active'
                 AND NEW.to_status IN ('expired', 'breached', 'completed', 'canceled');
    IF v_lifting AND NOT NEW.is_load THEN
        IF NEW.to_status IN ('canceled', 'completed') OR (NEW.to_status = 'expired' AND v_e.expiry_type = 'event') THEN
            IF NOT (v_u.role = 'tenant_admin' AND v_u.tenant_id = v_e.tenant_id) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('enrollment %s: ending a protection early, on a document, or as completed is a supervisor''s act (a tenant_admin of the enrollment''s own utility) [S4a] (v5.4.2-33, R-38 attachment 2)', v_e.id),
                    ERRCODE = 'check_violation';
            END IF;
            IF NEW.evidence_ref IS NULL OR NEW.evidence_ref !~ '[[:alnum:]]' THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('enrollment %s: ending a protection cites its evidence (a reference with at least one letter or digit) [S4b] (v5.4.2-33, R-38 attachment 2)', v_e.id),
                    ERRCODE = 'check_violation';
            END IF;
        ELSIF NEW.to_status = 'expired' THEN
            IF v_e.effective_end_date IS NULL OR NEW.effective_date <= v_e.effective_end_date THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('enrollment %s: a lapse takes effect after the end date (%s, the last protected day); an earlier end is a cancel [S4d] (v5.4.2-33)', v_e.id, coalesce(v_e.effective_end_date::text, 'none')),
                    ERRCODE = 'check_violation';
            END IF;
            IF NEW.notice_ref IS NULL OR NEW.notice_ref !~ '[[:alnum:]]' OR NEW.notice_sent_on IS NULL
               OR NEW.notice_sent_on >= NEW.effective_date THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('enrollment %s: a lapse names the notice sent before it takes effect (notice_ref, notice_sent_on) [S4e] (v5.4.2-33, Kyle R-07)', v_e.id),
                    ERRCODE = 'check_violation';
            END IF;
        END IF;
    END IF;
    -- S6 (r2): the renewal's predecessor, locked before the successor's
    -- update takes the customer (the lock order); its identity checked here,
    -- since -19's chain check runs ORIGIN only; a shorter protection is a lift.
    IF NEW.to_status = 'active' AND v_e.supersedes_enrollment_id IS NOT NULL THEN
        SELECT * INTO v_p FROM public.customer_program_enrollments p WHERE p.id = v_e.supersedes_enrollment_id FOR UPDATE;
        IF v_p.id IS NOT DISTINCT FROM v_e.id
           OR v_p.tenant_id IS DISTINCT FROM v_e.tenant_id
           OR v_p.customer_id IS DISTINCT FROM v_e.customer_id
           OR v_p.program_type IS DISTINCT FROM v_e.program_type THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: a renewal names another enrollment of the same utility, customer and program type, not itself [S6c] (v5.4.2-33)', v_e.id),
                ERRCODE = 'check_violation';
        END IF;
        IF v_p.status = 'active' AND v_type.is_disconnect_protective AND NOT NEW.is_load
           AND v_e.expiry_type = 'calendar' AND v_e.effective_end_date IS NOT NULL
           AND (v_p.expiry_type = 'event' OR v_p.effective_end_date IS NULL OR v_e.effective_end_date < v_p.effective_end_date) THEN
            IF NOT (v_u.role = 'tenant_admin' AND v_u.tenant_id = v_e.tenant_id) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('enrollment %s: this renewal ends the protection earlier than the one it replaces, which is a supervisor''s act (a tenant_admin of the enrollment''s own utility) [S6d] (v5.4.2-33, R-38 attachment 2)', v_e.id),
                    ERRCODE = 'check_violation';
            END IF;
            IF NEW.evidence_ref IS NULL OR NEW.evidence_ref !~ '[[:alnum:]]' THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('enrollment %s: a renewal that ends the protection earlier cites its evidence (a reference with at least one letter or digit) [S6e] (v5.4.2-33, R-38 attachment 2)', v_e.id),
                    ERRCODE = 'check_violation';
            END IF;
        END IF;
    END IF;
    -- P3: a plan activates only with its whole schedule.
    IF NEW.to_status = 'active' AND v_e.program_type = 'payment_arrangement' THEN
        SELECT t.covered_amount INTO v_covered FROM public.payment_plan_terms t WHERE t.enrollment_id = v_e.id;
        SELECT count(*), max(i.installment_number), sum(i.amount),
               bool_or(i.due_date <= coalesce(lag_due, i.due_date - 1))
          INTO v_n, v_max, v_sum, v_disorder
          FROM (SELECT i2.*, lag(i2.due_date) OVER (ORDER BY i2.installment_number) AS lag_due
                  FROM public.payment_plan_installments i2 WHERE i2.enrollment_id = v_e.id) i;
        IF v_covered IS NULL OR v_n = 0 THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: a payment plan activates with its terms and at least one installment [P3a] (v5.4.2-33, CI-060)', v_e.id),
                ERRCODE = 'check_violation';
        END IF;
        IF v_max <> v_n OR v_disorder THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: installments are numbered 1 to %s with no gap, each due after the one before [P3e] (v5.4.2-33)', v_e.id, v_n),
                ERRCODE = 'check_violation';
        END IF;
        IF v_sum <> v_covered THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: the installments sum to %s, not the covered amount %s [P3b] (v5.4.2-33)', v_e.id, v_sum, v_covered),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    -- The move. An activation renewing an active predecessor supersedes it in
    -- the same act, successor first, the one-active rule deferred across both
    -- (S6): the protection flag is never recomputed false between them.
    IF NEW.to_status = 'active' THEN
        SET CONSTRAINTS public.idx_cpe_one_active_per_type DEFERRED;
        UPDATE public.customer_program_enrollments SET status = 'active' WHERE id = v_e.id;
        IF v_p.status = 'active' THEN
            INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, effective_date, reason, is_load)
            VALUES (v_e.tenant_id, v_p.id, 'superseded',
                    CASE WHEN NEW.is_load THEN LEAST(NEW.effective_date, v_today) ELSE v_today END,
                    format('superseded by renewal %s (v5.4.2-33)', v_e.id), NEW.is_load);
        END IF;
        SET CONSTRAINTS public.idx_cpe_one_active_per_type IMMEDIATE;
        -- S6f (r3, Fable B1): the constraint's recheck trigger runs ORIGIN
        -- only; this trigger runs ALWAYS, and holds the customer by now.
        IF EXISTS (SELECT 1 FROM public.customer_program_enrollments o
                    WHERE o.tenant_id = v_e.tenant_id AND o.customer_id = v_e.customer_id
                      AND o.program_type = v_e.program_type AND o.status = 'active' AND o.id <> v_e.id) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: the customer already has an active %s enrollment; one active per type, a renewal names the one it replaces [S6f] (v5.4.2-33)', v_e.id, v_e.program_type),
                ERRCODE = 'check_violation';
        END IF;
    ELSE
        UPDATE public.customer_program_enrollments SET status = NEW.to_status WHERE id = v_e.id;
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_enrollment_event() IS
    'v5.4.2-33 (S1, S3-S6, P3-P5, M2, M3). BEFORE INSERT on customer_program_enrollment_events: fills the id, recorder and from-status [S1b, S1c]; the reason [S1a]; the allowed move [S3]; activation on the start date [S3b]; a move out of active dated today [S5a]; a breach''s cause [P4, P5]; loads only until go-live, never after live history [M2, M3]; the gates on lifting a protection [S4a-S4e]; a renewal''s identity and a shorter renewal''s gate, the predecessor locked first [S6c-S6e]; a plan''s whole schedule [P3]; then moves the status, superseding an active predecessor on a renewal [S6]. READ COMMITTED only.';
CREATE TRIGGER a_enforce_enrollment_event BEFORE INSERT ON public.customer_program_enrollment_events
    FOR EACH ROW EXECUTE FUNCTION public.enforce_enrollment_event();
ALTER TABLE public.customer_program_enrollment_events ENABLE ALWAYS TRIGGER a_enforce_enrollment_event;

CREATE OR REPLACE FUNCTION public.enforce_enrollment_event_append_only() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    RAISE EXCEPTION USING
        MESSAGE = format('customer_program_enrollment_events is add-only: an event is never %s [S1d] (v5.4.2-33)', CASE TG_OP WHEN 'UPDATE' THEN 'changed' ELSE 'deleted' END),
        ERRCODE = 'check_violation';
END;
$fn$;
CREATE TRIGGER b_enforce_enrollment_event_append_only BEFORE UPDATE OR DELETE ON public.customer_program_enrollment_events
    FOR EACH ROW EXECUTE FUNCTION public.enforce_enrollment_event_append_only();
ALTER TABLE public.customer_program_enrollment_events ENABLE ALWAYS TRIGGER b_enforce_enrollment_event_append_only;
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.customer_program_enrollment_events FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.customer_program_enrollment_events ENABLE ALWAYS TRIGGER no_truncate;

-- ----------------------------------------------------------------------------
-- 7b. The load window's closure (r4: M2)
-- ----------------------------------------------------------------------------
CREATE TABLE public.tenant_load_window_closures (
    tenant_id uuid PRIMARY KEY REFERENCES public.tenants(id),
    go_live   date NOT NULL,
    closed_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);
COMMENT ON TABLE public.tenant_load_window_closures IS
    'v5.4.2-33 r4 (M2). One row per utility whose passed go-live was moved or cleared: loads from the old system stay closed. Written only by close_tenant_load_window() (nested), never changed, removed or truncated.';
-- Backfill (an approximation: the same-day correction rule is not applied):
-- recorder rows whose change came after the old date had passed.
INSERT INTO public.tenant_load_window_closures (tenant_id, go_live, closed_at)
SELECT DISTINCT ON (h.tenant_id) h.tenant_id, (h.old_value #>> '{}')::date, h.effective_from
  FROM (SELECT * FROM public.tenant_configuration_history
         WHERE config_key = 'cutover_date' AND change_source = 'trigger'
           AND jsonb_typeof(old_value) = 'string' AND (old_value #>> '{}') ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
        OFFSET 0) h
 WHERE (h.effective_from AT TIME ZONE 'UTC')::date > (h.old_value #>> '{}')::date
 ORDER BY h.tenant_id, h.effective_from;

CREATE OR REPLACE FUNCTION public.enforce_load_window_closure_written_once() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    IF TG_OP <> 'INSERT' OR pg_catalog.pg_trigger_depth() < 2 THEN
        RAISE EXCEPTION USING
            MESSAGE = 'tenant_load_window_closures is written only when a passed go-live is moved or cleared, and never changed or removed [M2] (v5.4.2-33)',
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
CREATE TRIGGER a_enforce_load_window_closure_written_once BEFORE INSERT OR UPDATE OR DELETE ON public.tenant_load_window_closures
    FOR EACH ROW EXECUTE FUNCTION public.enforce_load_window_closure_written_once();
ALTER TABLE public.tenant_load_window_closures ENABLE ALWAYS TRIGGER a_enforce_load_window_closure_written_once;
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.tenant_load_window_closures FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.tenant_load_window_closures ENABLE ALWAYS TRIGGER no_truncate;
ALTER TABLE public.tenant_load_window_closures ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tenant_load_window_closures FORCE ROW LEVEL SECURITY;
CREATE POLICY tenant_isolation ON public.tenant_load_window_closures
    USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())));
REVOKE ALL ON public.tenant_load_window_closures FROM PUBLIC, tally_app, tally_core;
GRANT SELECT, INSERT ON public.tenant_load_window_closures TO tally_app;
GRANT SELECT ON public.tenant_load_window_closures TO tally_core;

CREATE OR REPLACE FUNCTION public.close_tenant_load_window() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_today     date := (pg_catalog.now() AT TIME ZONE 'UTC')::date;
    v_set_today boolean;
BEGIN
    -- A passed go-live, in force before today, moved or cleared. r5 (Opus
    -- S1): set today only if the latest recorder row (by seq) set this very
    -- date today; no recorder row (older than the recorder), or a latest row
    -- naming another value (changed while the recorder was off), counts as in
    -- force before today: closing fails toward protection.
    SELECT (h.effective_from AT TIME ZONE 'UTC')::date >= v_today
           AND h.new_value = pg_catalog.to_jsonb(OLD.cutover_date)
      INTO v_set_today
      FROM public.tenant_configuration_history h
     WHERE h.tenant_id = OLD.id AND h.config_key = 'cutover_date'
       AND h.change_source IN ('onboarding', 'trigger')
     ORDER BY h.seq DESC
     LIMIT 1;
    IF OLD.cutover_date IS NOT NULL AND OLD.cutover_date < v_today
       AND NEW.cutover_date IS DISTINCT FROM OLD.cutover_date
       AND NOT coalesce(v_set_today, false) THEN
        INSERT INTO public.tenant_load_window_closures (tenant_id, go_live)
        VALUES (OLD.id, OLD.cutover_date) ON CONFLICT (tenant_id) DO NOTHING;
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.close_tenant_load_window() IS
    'v5.4.2-33 r4, r5 (M2). BEFORE UPDATE OF cutover_date on tenants, ENABLE ALWAYS: moving or clearing a go-live that has passed, and was in force before today (not set today by the latest recorder row), records tenant_load_window_closures at once, so a load in the same statement (a writable CTE) sees it. Reads only recorder rows of tenant_configuration_history.';
CREATE TRIGGER b_close_tenant_load_window BEFORE UPDATE OF cutover_date ON public.tenants
    FOR EACH ROW EXECUTE FUNCTION public.close_tenant_load_window();
ALTER TABLE public.tenants ENABLE ALWAYS TRIGGER b_close_tenant_load_window;

-- ----------------------------------------------------------------------------
-- 8. The reader (S7)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enrollments_past_end(p_tenant uuid, p_on date)
    RETURNS TABLE (enrollment_id uuid, customer_id uuid, program_type text, effective_end_date date)
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT e.id, e.customer_id, e.program_type, e.effective_end_date
      FROM public.customer_program_enrollments e
     WHERE e.tenant_id = p_tenant AND e.status = 'active' AND e.expiry_type = 'calendar'
       AND e.effective_end_date < p_on
     ORDER BY e.effective_end_date, e.id
$fn$;
COMMENT ON FUNCTION public.enrollments_past_end(uuid, date) IS
    'v5.4.2-33 (S7). Active calendar enrollments of a utility whose end date is before the given day and whose lapse is not yet recorded: an end date alone ends nothing (Ryan 2026-12-16). For the core''s notice and lapse run; decides nothing. Row security applies.';
REVOKE ALL ON FUNCTION public.enrollments_past_end(uuid, date) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.enrollments_past_end(uuid, date) TO tally_app, tally_core;

-- ----------------------------------------------------------------------------
-- 9. The invariants
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.assert_enrollment_guard_invariants() RETURNS void
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_bad text;
    c_triggers CONSTANT text[] := ARRAY[
        -- @@TRIGGERS@@
        'CREATE TRIGGER a_enforce_enrollment_attestation BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_attestation() | A',
        'CREATE TRIGGER a_enforce_enrollment_event BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_event() | A',
        'CREATE TRIGGER a_enforce_enrollment_lifecycle BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_lifecycle() | A',
        'CREATE TRIGGER a_enforce_enrollment_not_pending_dispute BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_not_pending_dispute() | A',
        'CREATE TRIGGER a_enforce_load_window_closure_written_once BEFORE INSERT OR DELETE OR UPDATE ON public.tenant_load_window_closures FOR EACH ROW EXECUTE FUNCTION enforce_load_window_closure_written_once() | A',
        'CREATE TRIGGER a_enforce_payment_plan_row BEFORE INSERT OR DELETE OR UPDATE ON public.payment_plan_installments FOR EACH ROW EXECUTE FUNCTION enforce_payment_plan_row() | A',
        'CREATE TRIGGER a_enforce_payment_plan_row BEFORE INSERT OR DELETE OR UPDATE ON public.payment_plan_terms FOR EACH ROW EXECUTE FUNCTION enforce_payment_plan_row() | A',
        'CREATE TRIGGER a_enforce_tenant_cutover_date BEFORE INSERT OR UPDATE OF cutover_date ON public.tenants FOR EACH ROW EXECUTE FUNCTION enforce_tenant_cutover_date() | A',
        'CREATE TRIGGER b_close_tenant_load_window BEFORE UPDATE OF cutover_date ON public.tenants FOR EACH ROW EXECUTE FUNCTION close_tenant_load_window() | A',
        'CREATE TRIGGER b_enforce_enrollment_event_append_only BEFORE DELETE OR UPDATE ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_event_append_only() | A',
        'CREATE TRIGGER enforce_enrollment_not_agency_pledge BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_not_agency_pledge() | A',
        'CREATE TRIGGER enforce_tenant_configuration_history_immutable BEFORE DELETE OR UPDATE ON public.tenant_configuration_history FOR EACH ROW EXECUTE FUNCTION enforce_tenant_configuration_history_immutable() | A',
        'CREATE TRIGGER enforce_tenant_configuration_history_no_truncate BEFORE TRUNCATE ON public.tenant_configuration_history FOR EACH STATEMENT EXECUTE FUNCTION enforce_tenant_configuration_history_immutable() | A',
        'CREATE TRIGGER enrollment_customer_immutable BEFORE UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_customer_immutable() | O',
        'CREATE TRIGGER enrollment_recompute_dnd AFTER INSERT OR DELETE OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION recompute_do_not_disconnect() | A',
        'CREATE TRIGGER enrollment_supersedes_chain BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION validate_enrollment_supersedes_chain() | O',
        'CREATE TRIGGER guard_tenant_configuration_history_source BEFORE INSERT ON public.tenant_configuration_history FOR EACH ROW EXECUTE FUNCTION guard_tenant_configuration_history_source() | O',
        'CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.customer_program_enrollment_events FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.customer_program_enrollments FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.payment_plan_installments FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.payment_plan_terms FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.tenant_load_window_closures FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER set_updated_at BEFORE UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION update_updated_at() | O',
        'CREATE TRIGGER trg_record_tenant_configuration_change AFTER INSERT OR UPDATE ON public.tenants FOR EACH ROW EXECUTE FUNCTION record_tenant_configuration_change() | A'
    ]::text[];
    c_constraints CONSTANT text[] := ARRAY[
        -- @@CONSTRAINTS@@
        'customer_program_enrollment_events customer_program_enrollment_events_breach_cause_check CHECK ((breach_cause = ANY (ARRAY[''missed_installment''::text, ''new_arrears''::text, ''late_payments''::text])))',
        'customer_program_enrollment_events customer_program_enrollment_events_enrollment_id_fkey FOREIGN KEY (enrollment_id) REFERENCES customer_program_enrollments(id)',
        'customer_program_enrollment_events customer_program_enrollment_events_installment_id_fkey FOREIGN KEY (installment_id) REFERENCES payment_plan_installments(id)',
        'customer_program_enrollment_events customer_program_enrollment_events_pkey PRIMARY KEY (id)',
        'customer_program_enrollment_events customer_program_enrollment_events_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES users(id)',
        'customer_program_enrollment_events customer_program_enrollment_events_recorder_check CHECK (((recorded_by IS NOT NULL) OR (from_status IS NULL)))',
        'customer_program_enrollment_events customer_program_enrollment_events_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'customer_program_enrollment_events customer_program_enrollment_events_to_status_check CHECK ((to_status = ANY (ARRAY[''pending_application''::text, ''active''::text, ''expired''::text, ''breached''::text, ''completed''::text, ''canceled''::text, ''superseded''::text])))',
        'customer_program_enrollments customer_program_enrollments_expiry_type_check CHECK ((expiry_type = ANY (ARRAY[''calendar''::text, ''event''::text])))',
        'customer_program_enrollments customer_program_enrollments_installment_agreement_fkey FOREIGN KEY (installment_agreement_id) REFERENCES customer_program_enrollments(id)',
        'customer_program_enrollments customer_program_enrollments_status_check CHECK ((status = ANY (ARRAY[''pending_application''::text, ''active''::text, ''expired''::text, ''breached''::text, ''completed''::text, ''canceled''::text, ''superseded''::text])))',
        'customer_program_enrollments customer_program_enrollments_supersedes_enrollment_id_fkey FOREIGN KEY (supersedes_enrollment_id) REFERENCES customer_program_enrollments(id)',
        'customer_program_enrollments idx_cpe_one_active_per_type EXCLUDE USING btree (tenant_id WITH =, customer_id WITH =, program_type WITH =) WHERE ((status = ''active''::text)) DEFERRABLE',
        'payment_plan_installments payment_plan_installments_amount_check CHECK (((amount > (0)::numeric) AND (amount <> ''NaN''::numeric)))',
        'payment_plan_installments payment_plan_installments_enrollment_id_fkey FOREIGN KEY (enrollment_id) REFERENCES customer_program_enrollments(id)',
        'payment_plan_installments payment_plan_installments_number_check CHECK ((installment_number > 0))',
        'payment_plan_installments payment_plan_installments_one_number UNIQUE (enrollment_id, installment_number)',
        'payment_plan_installments payment_plan_installments_pkey PRIMARY KEY (id)',
        'payment_plan_installments payment_plan_installments_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'payment_plan_terms payment_plan_terms_covered_amount_check CHECK (((covered_amount > (0)::numeric) AND (covered_amount <> ''NaN''::numeric)))',
        'payment_plan_terms payment_plan_terms_enrollment_id_fkey FOREIGN KEY (enrollment_id) REFERENCES customer_program_enrollments(id)',
        'payment_plan_terms payment_plan_terms_pkey PRIMARY KEY (enrollment_id)',
        'payment_plan_terms payment_plan_terms_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'tenant_load_window_closures tenant_load_window_closures_pkey PRIMARY KEY (tenant_id)',
        'tenant_load_window_closures tenant_load_window_closures_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)'
    ]::text[];
    c_tables CONSTANT text[] := ARRAY[
        -- @@TABLES@@
        'customer_program_enrollment_events | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'customer_program_enrollments | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'payment_plan_installments | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'payment_plan_terms | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'program_types | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'tenant_load_window_closures | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true'
    ]::text[];
    c_funcs CONSTANT text[] := ARRAY[
        -- @@FUNCS@@
        'close_tenant_load_window() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 1fe992786321ce3b9541c7ddd2dad56b',
        'enforce_enrollment_attestation() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | b24cc97c5b1cda1f0e043fe817a8f0cf',
        'enforce_enrollment_customer_immutable() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | abf7a92651dbc77991084cdeb68c4890',
        'enforce_enrollment_event() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | bbbb09a36efd6b0b294819a1bf2f8fee',
        'enforce_enrollment_event_append_only() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 5453116c119c1ad8720dce4e039514b0',
        'enforce_enrollment_lifecycle() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 1abfe87e3f383ea7f99e6d591c8833a3',
        'enforce_enrollment_not_agency_pledge() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | e67a818838dcf71b63104d9b3fbc3536',
        'enforce_enrollment_not_pending_dispute() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 7fe658b78d6e6c4684198f163f6c1a5a',
        'enforce_load_window_closure_written_once() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | c106533797a92cdc0574f015bba4248c',
        'enforce_no_hard_delete() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fc1ecc8886fea2127daec177a2142b24',
        'enforce_payment_plan_row() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 94f57db4dc0452146fdbe8e41e1816b7',
        'enforce_tenant_configuration_history_immutable() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | d34ab1fdb3ad108bd5bc970299aaa524',
        'enforce_tenant_cutover_date() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 21353602aaffe3806affd4c7303b6560',
        'enrollments_past_end(uuid,date) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 0f33ddcd1af044a5ddfca04803cecebe',
        'guard_tenant_configuration_history_source() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 443bbc86163c3e8d09b8e709c059fa35',
        'recompute_do_not_disconnect() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ca1d56c5057c24aca744cb8229d03777',
        'record_tenant_configuration_change() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | f0b833c5be9a5e73c4717bd8d766b937',
        'update_updated_at() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 5b733ab523bad442e4b10f836de9e4ba',
        'validate_enrollment_supersedes_chain() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | b5ad559c24d75ffd96ef1842da5c0d57'
    ]::text[];
    c_policies CONSTANT text[] := ARRAY[
        -- @@POLICIES@@
        'customer_program_enrollment_events | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'customer_program_enrollments | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'payment_plan_installments | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'payment_plan_terms | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'tenant_load_window_closures | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -'
    ]::text[];
    c_columns CONSTANT text[] := ARRAY[
        -- @@COLUMNS@@
        'customer_program_enrollment_events.breach_cause | false | -',
        'customer_program_enrollment_events.effective_date | true | -',
        'customer_program_enrollment_events.enrollment_id | true | -',
        'customer_program_enrollment_events.evidence_ref | false | -',
        'customer_program_enrollment_events.from_status | false | -',
        'customer_program_enrollment_events.id | true | -',
        'customer_program_enrollment_events.installment_id | false | -',
        'customer_program_enrollment_events.is_load | true | -',
        'customer_program_enrollment_events.notice_ref | false | -',
        'customer_program_enrollment_events.notice_sent_on | false | -',
        'customer_program_enrollment_events.reason | true | -',
        'customer_program_enrollment_events.recorded_at | true | -',
        'customer_program_enrollment_events.recorded_by | false | -',
        'customer_program_enrollment_events.tenant_id | true | -',
        'customer_program_enrollment_events.to_status | true | -',
        'customer_program_enrollments.customer_id | true | -',
        'customer_program_enrollments.effective_start_date | true | -',
        'customer_program_enrollments.expiry_type | true | -',
        'customer_program_enrollments.program_type | true | -',
        'customer_program_enrollments.status | true | -',
        'customer_program_enrollments.tenant_id | true | -',
        'payment_plan_installments.amount | true | -',
        'payment_plan_installments.created_at | true | -',
        'payment_plan_installments.due_date | true | -',
        'payment_plan_installments.enrollment_id | true | -',
        'payment_plan_installments.id | true | -',
        'payment_plan_installments.installment_number | true | -',
        'payment_plan_installments.tenant_id | true | -',
        'payment_plan_terms.covered_amount | true | -',
        'payment_plan_terms.created_at | true | -',
        'payment_plan_terms.current_bills_required | true | -',
        'payment_plan_terms.enrollment_id | true | -',
        'payment_plan_terms.tenant_id | true | -',
        'tenant_load_window_closures.closed_at | true | -',
        'tenant_load_window_closures.go_live | true | -',
        'tenant_load_window_closures.tenant_id | true | -'
    ]::text[];
    c_tabset CONSTANT text[] := ARRAY['customer_program_enrollments', 'customer_program_enrollment_events', 'payment_plan_terms', 'payment_plan_installments', 'tenant_load_window_closures'];
    c_newtabs CONSTANT text[] := ARRAY['customer_program_enrollment_events', 'payment_plan_terms', 'payment_plan_installments', 'tenant_load_window_closures'];
    c_gatecols CONSTANT text[] := ARRAY['tenant_id', 'customer_id', 'program_type', 'status', 'effective_start_date', 'expiry_type'];
    c_indexes CONSTANT text[] := ARRAY[
        -- @@INDEXES@@
        'CREATE INDEX customer_program_enrollment_events_enrollment_idx ON public.customer_program_enrollment_events USING btree (enrollment_id, recorded_at)',
        'CREATE UNIQUE INDEX customer_program_enrollment_events_pkey ON public.customer_program_enrollment_events USING btree (id)'
    ]::text[];
BEGIN
    -- Every trigger on the four tables, exactly, with its enabled mode.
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
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 trigger is missing, changed, added or not ENABLE ALWAYS:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_constraints) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint k
                        WHERE k.convalidated AND k.conrelid::regclass::text || ' ' || k.conname || ' ' || pg_catalog.pg_get_constraintdef(k.oid) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 constraint is missing, changed or not validated:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_tables) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                        WHERE c.oid = pg_catalog.to_regclass('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || coalesce(c.relacl::text, '-') || ' | ' || c.relrowsecurity::text || ' | ' || c.relforcerowsecurity::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 table''s grants or row security have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- r2 (Codex S3, Opus S3): every column of the three new tables with its
    -- NOT NULL and column grants; any column grant on the enrollments or
    -- program_types.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT c.relname || '.' || a.attname || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-') AS x
           FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
          WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped
            AND (c.relname = ANY (c_newtabs)
                 OR (c.relname = 'customer_program_enrollments' AND a.attname = ANY (c_gatecols))
                 OR (c.relname IN ('customer_program_enrollments', 'program_types') AND a.attacl IS NOT NULL))
         EXCEPT SELECT unnest(c_columns))
        UNION ALL
        (SELECT unnest(c_columns)
         EXCEPT SELECT c.relname || '.' || a.attname || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-')
                  FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
                 WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 column''s nullability or column grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- r3 (Fable N2): the events' indexes, exactly: an added unique index
    -- would let ON CONFLICT drop an event whose trigger already moved a status.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT i.indexdef AS x FROM pg_catalog.pg_indexes i
          WHERE i.schemaname = 'public' AND i.tablename = 'customer_program_enrollment_events'
         EXCEPT SELECT unnest(c_indexes))
        UNION ALL
        (SELECT unnest(c_indexes)
         EXCEPT SELECT i.indexdef FROM pg_catalog.pg_indexes i WHERE i.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 index on customer_program_enrollment_events is missing, changed or added:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_funcs) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc f
                        WHERE f.oid = pg_catalog.to_regprocedure('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || f.prosecdef::text || ' | ' || f.provolatile::text || ' | ' || f.proisstrict::text
                              || ' | ' || coalesce(array_to_string(f.proconfig, ';'), '-')
                              || ' | ' || coalesce(f.proacl::text, '-') || ' | ' || pg_catalog.md5(f.prosrc) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 function is missing, or its body, security, volatility, strictness, settings or grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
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
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-33 table''s row-security policies have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.assert_enrollment_guard_invariants() IS
    'v5.4.2-33. Raises invalid_grant_operation (0LP01) unless, as built: every trigger on customer_program_enrollments and -33''s three tables (exactly, ENABLE ALWAYS where so built), -33''s constraints and the two older ones its gates rely on (expiry type, renewal link), the grants and row security of the four tables and program_types, every column of the three new tables with its NOT NULL and column grants, the NOT NULL of the enrollment columns the gates read, and any column grant on the enrollments or program_types, the events'' indexes exactly, -33''s functions and the enrollment helpers they rest on, the go-live closures table, its closing trigger on tenants, the go-live history recorder and the history table''s triggers (r4: M2), and -12''s go-live rule on tenants (r5), and the four tables'' policies.';
REVOKE ALL ON FUNCTION public.assert_enrollment_guard_invariants() FROM PUBLIC;

DO $$ BEGIN
    PERFORM public.assert_enrollment_guard_invariants();
    PERFORM public.assert_collections_guard_invariants();
    PERFORM public.assert_dispute_guard_invariants();
    PERFORM public.assert_shortfall_guard_invariants();
    PERFORM public.assert_suspense_pledge_guard_invariants();
    PERFORM public.assert_cash_guard_invariants();
    PERFORM public.assert_periods_guard_invariants();
    PERFORM public.assert_seal_role_invariants();
    PERFORM public.assert_core_role_invariants();
    PERFORM public.assert_tenant_isolation_invariants();
    PERFORM public.assert_rule_table_invariants();
    PERFORM public.assert_no_hard_delete_invariants();
    PERFORM public.assert_wave1_guard_invariants();
END $$;

-- ============================================================================
-- END PATCH v5.4.2-33
-- ============================================================================

COMMIT;
\endif

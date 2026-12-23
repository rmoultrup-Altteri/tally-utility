-- ============================================================================
-- PATCH v5.4.2-34 — one record of everything sent (notices, wave 5)
-- Draft r1, 2026-12-21; r2, 2026-12-22 (round 1's findings,
-- application/notices-build-2026-12-21/v5.4.2-34-r2-plan.md); r3, 2026-12-22
-- (round 2's, v5.4.2-34-r3-plan.md); r4, 2026-12-22 (round 3's,
-- v5.4.2-34-r4-plan.md); r5, 2026-12-22 (round 4's, words and tests,
-- v5.4.2-34-r5-plan.md); r6, 2026-12-23 (round 5's, words only,
-- v5.4.2-34-r6-plan.md). Money stream.
--
-- Authority: Ryan 2026-12-21 ("go ahead with notices, claim -34"; "one record
-- for everything sent, bills included"; the notice left at a disconnection is
-- a utility setting, required by default). DECISION-LOG 2026-12-21 (two
-- entries). Spec: application/notices-build-2026-12-21/source-inventory.md;
-- design: application/notices-build-2026-12-21/v5.4.2-34-design.md.
-- Rulings: Kyle 5.1 (a termination notice's method is recorded, an unlawful
-- one included), R-3/R-6 (electronic delivery only with a live grant;
-- withdrawal always succeeds and forces mail; delivery elected, DEFAULT
-- 'mail'), K-06 (an accessible-format preference and the format sent), R-07
-- (a lapse follows its notice), D-3 (a third party is a customer_contacts
-- row), D9-1 (the supervisor's no-evidence approval).
-- Invariants: CI-094 (versioned wording), CI-095 (no entry = not sent),
-- CI-097, CI-068 (a notice step's content), CI-070 (notice left, final read),
-- CI-066 (copies), CI-093.
--
-- What it does
--   T Wording. notice_templates (per utility and key), notice_template_versions
--     (numbered, dated, draft -> approved -> retired; approval by an active
--     tenant_admin of the utility, the session's user, stamped [T2a]; an
--     approved version is frozen: only an end date, once, and retirement
--     [T2b]; approved only with a variant [T2c]; approved versions of one
--     template never overlap), notice_template_variants (one per language and
--     format; frozen with their version). An approved bill message is frozen
--     the same way [T4].
--   L The record. communications: add-only (no UPDATE or DELETE for any app
--     role), one row per item sent to one recipient: kind, channel, the bill,
--     location, decision or dispute it concerns, the wording variant used,
--     language and format sent, the address used, a content reference and its
--     SHA-256, sent_at (the caller's moment it left, never after the database's
--     recorded_at) [L1a], the recorder (the session's active user of the
--     utility) [L1b]. A regulated kind names an approved variant of its own
--     kind in effect on the day sent [L2a, L2b]; the language and format sent
--     are the variant's [L3]; a door hanger is left by hand at a named
--     premises [L2c]; a bill, location or contact named is the customer's own
--     [L9, L5]; a copy names a contact, its original's kind and content, and
--     is never copied [L5]. Any channel is recorded, consented or not (Kyle
--     5.1). communication_events: add-only outcomes (vendor_accepted,
--     delivered, bounced, returned with its reason), between the sending and
--     now, no delivery after a bounce or return [L6].
--   B A bill's sending. A bill communication names an issued bill that is not
--     held or void, carries its image's hash [B1], and passes the pre-delivery
--     gate (CI-115). The first moves a pending bill to sent and writes
--     sent_at once; delivery_attempts, delivery_failed_reason and
--     delivery_confirmed_at are projections of the record. A direct write of
--     any of them, or of status 'sent', is refused [B2, B3].
--   N Acts cite what was sent. A disconnection notice names its bill,
--     location and decision and is checked against the decision as live on
--     its sent day [N1a]; a shutoff_notice_sent or reminder_sent step cites
--     its communication (of its bill, customer and, for a notice, decision);
--     no other step cites one [N1b]. An executed disconnect cites its final
--     read (of the order's meter) unless it has the supervisor's no-evidence
--     approval [N2b], and the notice left at the premises on the visit's day
--     unless the utility's setting disconnect_notice_left_required is false
--     as of the arrival [N2a]. A lapse of a protective calendar enrollment
--     cites its lapse_notice communication once loads have closed; the
--     database fills notice_sent_on and notice_ref from it [N3].
--   P Preferences. customer_format_needs (add-only, dated start and end)
--     [P1]; customer_delivery_consents (add-only grants and withdrawals) [P2];
--     electing electronic bill delivery needs a live grant for bills, a
--     withdrawal moves the election to mail, and the default is now 'mail'
--     [P3]; preferred_language joins the dated attribute history [P4].
--   M Loads (is_load) are recorded only while the utility's load window is
--     open (-33's rule) [M]; a load needs no wording or decision.
--
-- r2 (round 1): consent guards read what is committed, not what the
--   caller's transaction start saw, and an electronic election runs under
--   READ COMMITTED; no second live grant of a channel and scope (Ryan
--   2026-12-22); before go-live an election is loaded as it stood, with no
--   grant invented (Kyle coda R-3: grandfathered; listed by
--   customers_electronic_without_consent). The bill's projection locks the
--   bill first, leaves a void bill as it was, ignores copies. Version updates under READ COMMITTED; retirement closes
--   the bracket and the exclusion covers retired versions; nothing is sent
--   before its wording was approved, nor a bill before it was issued [T2f,
--   L2d, B1]. A notice step logged late is dated its notice's day; one step, one visit, one lapse per
--   communication. The final read is a final or turn-off read, active, on
--   the visit's day; the notice left is not a copy. After go-live the
--   notice-left setting takes effect when recorded, never backdated [N2c].
--   Outcomes are ordered by when they happened. Approved bill messages: going
--   active is a supervisor's approval, stamped [T4].
-- r3 (round 2): a shutoff notice step citing its communication is a log
--   line, not checked live (-26's enforce_dunning_event carried, its live
--   flag only). A disconnection notice is checked against its decision as of
--   its mailing, never one recorded after it; a successor decision begun
--   before a mailing it did not see is retried 40001
--   (c_enforce_decision_after_notices). After go-live the notice-left
--   setting's history is written only by a change to tenants.settings,
--   stamped at the clock, and a visit share-locks its utility's row before
--   reading it [N2c]. An order naming no meter reads a meter at its location.
--   Retirement may bring an end date earlier, and a version not yet in effect
--   retires with an empty bracket [T2f]. The delivery columns are the
--   record's exactly; the backfill refuses delivery history it cannot
--   represent (backfill_bill_sendings).
-- r4 (round 3): retirement never moves an end date later, and a version in
--   effect keeps its start day and every day a sending cites it [T2f, T2e]
--   (r5: an end may still come back toward the last sending's day, so a
--   later version may take days no sending of this one cites). The retry covers every decision that
--   can change a notice's A10 answer (the same act, customer, bill and
--   location; the whole location or the notice's meter), not only its
--   decision's successor. A notice-left setting row loaded before go-live
--   records the past [N2c]. A step citing a loaded notice is checked live.
--   The backfill records only bills with no sending on record (a second call
--   records nothing) and projects the one sending onto the bill. A notice's
--   sent_at is an instant compared with its decision's stamp: the
--   application stores the true instant, not a mail date at midnight.
-- r5 (round 4; words and tests only): R16 and AC-66's second reason state
--   both outcomes; stale comments corrected; the backfill's two edges named
--   (R20); the retry's second direction tested.
-- r6 (round 5; words only): R16 tells a decision that supersedes the
--   notice's decision from one that only covers it; the backfill's and the
--   retry's comments say exactly what they rely on.
--
-- Lock order (rows actually taken):
--   a communication: its wording's version FOR SHARE; a bill's sending, the
--     bill FOR NO KEY UPDATE; a disconnection notice, -26's subject lock
--     (collections_act_check), then the bill FOR SHARE (-26's own order).
--   the projection (AFTER): the bill FOR NO KEY UPDATE, then reads the record.
--   an outcome, a format need, a consent: the customer row, then (outcome of
--     a bill) the bill. An electronic election: the customer row (its UPDATE).
--   a version update: the version row (sendings hold FOR SHARE on it).
--   a disconnect visit (r3): after -26's locks, its utility's tenants row FOR
--     SHARE (a setting change updates that row and takes nothing after it).
--   a decision (r3, r4): -26's subject lock, then reads the notices under the
--     decisions it supersedes or covers at that location.
-- Within one statement nothing takes the bill then the customer, or the bill
-- then a subject lock; a transaction composing several writers may deadlock
-- (r3, Fable): every writer retries 40P01, and a decision 40001.
--
-- Residuals (left on purpose)
--   R1. One consent grant or two for bills and notices (Kyle): scope holds
--       either answer.
--   R2. Whether a step completes on sending or on delivery, and working days:
--       the core's, over sent_at and the outcomes.
--   R3. Notice sequences, minimum days, §7.45's mail-or-hand rule, the
--       Spanish duty and exemption: wave 7 rule rows by owner type.
--   R4. Language variants of bill messages.
--   R5. Oral results; a dispute's duties citing their communication (-25's).
--   R6. Annual, ch. 182 and new-customer notices: the record holds them; the
--       duty is wave 7's.
--   R7. The object store's retention of content references.
--   R8. CI-135: the vendor's per-envelope match and the breach record.
--   R9. Days are UTC dates (as -26 R1). A door hanger left in the evening
--       (Central) can fall on the next UTC day from the arrival.
--   R10. A pending bill can move to overdue without being sent: the bill
--       status clean-up (DECISION-LOG 2026-12-21).
--   R11. An approval does not record the variants' hashes the supervisor saw.
--   R12. A notice naming no location is checked against the customer's
--       locations, not its bill's.
--   R13. delivery_failed_reason is the latest failure and stays after a later
--       delivery: read the confirmation first.
--   R14. A load runs under a session user of the utility, the owner's
--       included (communication_recorder). A grandfathered electronic
--       election needs none: the open load window alone admits it.
--   R15. Loads skip the not-before-issue check, as they skip wording and
--       decision (r3, Opus). A utility with no go-live date keeps its load
--       window open: -33's rule (r3, Opus); hand-written notice-left
--       setting rows stay possible there until it has one (r4, Fable N9).
--   R16. (r4, Opus S2, Fable S1; settled by AC-66) A notice mailed while a
--       later decision that supersedes or covers its decision is in an open
--       transaction, and recorded after that transaction commits, is placed
--       after the later decision by the stamps (a decision is stamped at its
--       transaction's start; -26 R8). (r5, r6: Opus S1, Fable S1, Codex S1)
--       If the later decision supersedes the notice's decision, the notice is
--       refused under its own decision [A4]; under the later decision it is
--       refused too when that one is blocked or unevaluable [A3], so it
--       cannot be recorded, and admitted when that one is eligible, though it
--       was not committed at the mailing. If the later decision only covers
--       it (a whole-location decision over a meter's notice), the notice
--       under its own decision is admitted when the cover is eligible (a true
--       citation) and refused [A10] when the cover is blocked or unevaluable,
--       which cannot itself authorize the notice [A3]. No
--       stamp fixes it: the core writes decisions in short transactions, one
--       subject at a time (AC-66), so the window is one subject's write. Such
--       a mailing is the decision run's operator's to resolve: never cite a
--       decision that was not committed at the mailing, and a clerk never
--       restates its instant. Composition is a caller rule (r5): in one
--       transaction, a notice mailed at the transaction's start, written
--       before a decision covering it, makes that decision retry on every
--       attempt, so the core does not write a notice and then a decision
--       covering it in one transaction (deciding, then notifying, is
--       admitted).
--   R17. (r4, Fable N4) Two changes of the notice-left setting in one
--       transaction leave their interval in the history (both named).
--   R18. (r5, Fable N2) The retry compares mailings with the transaction's
--       start, which -26's stamp gives a decision written by the app; the
--       owner, who can supply created_at, is outside the guards by design.
--   R19. (r5, Opus N4) A transaction begun before go-live and held past it
--       can still write a notice-left setting row with its own date (the
--       load window is read as of its start); onboarding is the owner's.
--   R20. (r5, Opus N2) The backfill: a void legacy bill gets its one loaded
--       sending but keeps its delivery columns (sealed, -12); a legacy
--       pending bill with a send date and an open delivery-blocking exception
--       stops the patch at -05's gate, which names the bill.
-- ============================================================================

SELECT to_regclass('public.communications') IS NOT NULL AS already \gset
\if :already
DO $$ BEGIN RAISE NOTICE 'v5.4.2-34: already applied (communications exists); nothing to do'; END $$;
\else
BEGIN;

-- ----------------------------------------------------------------------------
-- 0. Shared helpers
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.communication_recorder(p_tenant uuid, p_what text) RETURNS uuid
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_user uuid;
    v_u    public.users%ROWTYPE;
BEGIN
    BEGIN
        v_user := NULLIF(pg_catalog.current_setting('app.user_id', true), '')::uuid;
    EXCEPTION WHEN OTHERS THEN
        v_user := NULL;
    END;
    SELECT * INTO v_u FROM public.users u WHERE u.id = v_user;
    IF v_u.id IS NULL OR NOT v_u.is_active THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: recorded by the session''s active user (app.user_id) [L1b] (v5.4.2-34)', p_what),
            ERRCODE = 'check_violation';
    END IF;
    IF v_u.tenant_id IS DISTINCT FROM p_tenant THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: recorded by a user of the same utility [L1b] (v5.4.2-34)', p_what),
            ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN v_u.id;
END;
$fn$;
COMMENT ON FUNCTION public.communication_recorder(uuid, text) IS
    'v5.4.2-34 (L1b). The session''s active user (app.user_id) of the given utility, or raises: check_violation when there is none, insufficient_privilege when the user is another utility''s (a platform administrator acts through the utility''s Tally User).';

CREATE OR REPLACE FUNCTION public.tenant_load_window_open(p_tenant uuid) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT NOT EXISTS (SELECT 1 FROM public.tenant_load_window_closures w WHERE w.tenant_id = p_tenant)
       AND coalesce((SELECT (pg_catalog.now() AT TIME ZONE 'UTC')::date <= t.cutover_date OR t.cutover_date IS NULL
                       FROM public.tenants t WHERE t.id = p_tenant), false)
$fn$;
COMMENT ON FUNCTION public.tenant_load_window_open(uuid) IS
    'v5.4.2-34 (M). -33''s load window: open while the utility''s go-live (tenants.cutover_date, UTC day) has not passed, or it has none, and no closure is recorded (tenant_load_window_closures).';

-- ----------------------------------------------------------------------------
-- 1. Wording (T1-T3)
-- ----------------------------------------------------------------------------
CREATE TABLE public.notice_templates (
    id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id        uuid NOT NULL REFERENCES public.tenants(id),
    template_key     text NOT NULL,
    kind             text NOT NULL,
    title            text NOT NULL,
    answers_rule_ref text,
    created_by       uuid REFERENCES public.users(id),
    created_at       timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT notice_templates_tenant_id_template_key_key UNIQUE (tenant_id, template_key),
    CONSTRAINT notice_templates_id_tenant_key UNIQUE (id, tenant_id),
    CONSTRAINT notice_templates_kind_check CHECK (kind = ANY (ARRAY['reminder'::text, 'disconnection_notice'::text, 'door_hanger'::text,
        'lapse_notice'::text, 'plan_breach_notice'::text, 'dispute_result'::text, 'deposit_notice'::text, 'escheat_notice'::text,
        'exemption_renewal_notice'::text, 'rate_change_notice'::text, 'annual_notice'::text, 'general'::text])),
    CONSTRAINT notice_templates_key_check CHECK (template_key IS NOT NULL AND template_key ~ '[[:alnum:]]'),
    CONSTRAINT notice_templates_title_check CHECK (title IS NOT NULL AND title ~ '[[:alnum:]]')
);
COMMENT ON TABLE public.notice_templates IS
    'v5.4.2-34 (T1, CI-094). A utility''s notice wording, one per key. answers_rule_ref names the tariff section or law clause it answers (a reference, never a copy of the law: utility owns regulated values). A bill''s wording is its image, not a template.';

CREATE TABLE public.notice_template_versions (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id       uuid NOT NULL REFERENCES public.tenants(id),
    template_id     uuid NOT NULL,
    version_number  integer NOT NULL,
    effective_start date NOT NULL,
    effective_end   date,
    status          text DEFAULT 'draft'::text NOT NULL,
    approved_by     uuid REFERENCES public.users(id),
    approved_at     timestamp with time zone,
    created_at      timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT notice_template_versions_template_fkey FOREIGN KEY (template_id, tenant_id) REFERENCES public.notice_templates(id, tenant_id),
    CONSTRAINT notice_template_versions_template_number_key UNIQUE (template_id, version_number),
    CONSTRAINT notice_template_versions_id_tenant_key UNIQUE (id, tenant_id),
    CONSTRAINT notice_template_versions_status_check CHECK (status = ANY (ARRAY['draft'::text, 'approved'::text, 'retired'::text])),
    CONSTRAINT notice_template_versions_number_check CHECK (version_number >= 1),
    CONSTRAINT notice_template_versions_bracket_check CHECK (effective_end IS NULL OR effective_end >= effective_start
                                                            OR (status = 'retired' AND effective_end = effective_start - 1)),
    CONSTRAINT notice_template_versions_approval_check CHECK ((status = 'draft') = (approved_by IS NULL AND approved_at IS NULL)),
    CONSTRAINT notice_template_versions_no_overlap EXCLUDE USING gist
        (template_id WITH =, daterange(effective_start, effective_end, '[]') WITH &&)
        WHERE (status = 'approved' OR (status = 'retired' AND (effective_end IS NULL OR effective_end >= effective_start)))
);
COMMENT ON TABLE public.notice_template_versions IS
    'v5.4.2-34 (T2, CI-094). A numbered, dated version of a template: draft, then approved by an active tenant_admin of the utility (the session''s user, stamped) [T2a], then retired. Approved: frozen but for one end date and retirement [T2b]; approved only with a variant [T2c]; approved or retired versions of one template do not overlap (r2: a retired version keeps its bracket, closed at retirement [T2f]).';

CREATE TABLE public.notice_template_variants (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id      uuid NOT NULL REFERENCES public.tenants(id),
    version_id     uuid NOT NULL,
    language       text NOT NULL,
    format         text DEFAULT 'standard'::text NOT NULL,
    content_ref    text,
    content_sha256 text,
    body_text      text,
    created_at     timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT notice_template_variants_version_fkey FOREIGN KEY (version_id, tenant_id) REFERENCES public.notice_template_versions(id, tenant_id),
    CONSTRAINT notice_template_variants_version_language_format_key UNIQUE (version_id, language, format),
    CONSTRAINT notice_template_variants_language_check CHECK (language = ANY (ARRAY['en'::text, 'es'::text, 'vi'::text, 'zh'::text, 'ko'::text, 'other'::text])),
    CONSTRAINT notice_template_variants_format_check CHECK (format = ANY (ARRAY['standard'::text, 'large_print'::text, 'braille'::text, 'screen_reader'::text])),
    CONSTRAINT notice_template_variants_content_check CHECK (
        (content_ref IS NOT NULL AND content_ref ~ '[[:alnum:]]' AND content_sha256 IS NOT NULL AND content_sha256 ~ '^[0-9a-f]{64}$')
        OR (content_ref IS NULL AND content_sha256 IS NULL AND body_text IS NOT NULL AND body_text ~ '[[:alnum:]]'))
);
COMMENT ON TABLE public.notice_template_variants IS
    'v5.4.2-34 (T3, K-06). One wording of a version per language and format: a content reference with its SHA-256, or text. Frozen with its version once approved [T2b]; never deleted.';

CREATE OR REPLACE FUNCTION public.enforce_notice_template() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    IF TG_OP = 'INSERT' THEN
        NEW.created_by := public.communication_recorder(NEW.tenant_id, 'notice template');
        NEW.created_at := pg_catalog.now();
        RETURN NEW;
    END IF;
    IF NEW.id IS DISTINCT FROM OLD.id OR NEW.tenant_id IS DISTINCT FROM OLD.tenant_id OR NEW.template_key IS DISTINCT FROM OLD.template_key
       OR NEW.kind IS DISTINCT FROM OLD.kind OR NEW.created_by IS DISTINCT FROM OLD.created_by OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template %s: its utility, key, kind and creation are fixed; only the title and rule reference change [T1] (v5.4.2-34)', OLD.id),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_notice_template() IS
    'v5.4.2-34 (T1). BEFORE INSERT OR UPDATE on notice_templates: stamps the creator (the session''s user of the utility) and time; the utility, key, kind and creation are fixed.';
CREATE TRIGGER a_enforce_notice_template BEFORE INSERT OR UPDATE ON public.notice_templates
    FOR EACH ROW EXECUTE FUNCTION public.enforce_notice_template();
ALTER TABLE public.notice_templates ENABLE ALWAYS TRIGGER a_enforce_notice_template;

CREATE OR REPLACE FUNCTION public.enforce_notice_template_version() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_user uuid;
    v_u    public.users%ROWTYPE;
BEGIN
    IF TG_OP = 'INSERT' THEN
        PERFORM public.communication_recorder(NEW.tenant_id, 'notice template version');
        IF NEW.status <> 'draft' OR NEW.approved_by IS NOT NULL OR NEW.approved_at IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('notice template version %s: a version starts as a draft and is approved by an update [T2a] (v5.4.2-34)', NEW.id),
                ERRCODE = 'check_violation';
        END IF;
        NEW.created_at := pg_catalog.now();
        RETURN NEW;
    END IF;
    -- r2 (Fable B3, Codex S4): T2e and T2c read other rows; READ COMMITTED
    -- reads what a sending it waited on committed.
    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template version %s: changed only under READ COMMITTED (this transaction is %s): its checks read the sendings after waiting on their locks (v5.4.2-34)', OLD.id, pg_catalog.current_setting('transaction_isolation')),
            ERRCODE = 'invalid_transaction_state';
    END IF;
    IF NEW.id IS DISTINCT FROM OLD.id OR NEW.tenant_id IS DISTINCT FROM OLD.tenant_id OR NEW.template_id IS DISTINCT FROM OLD.template_id
       OR NEW.version_number IS DISTINCT FROM OLD.version_number OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template version %s: its identity is fixed [T2b] (v5.4.2-34)', OLD.id),
            ERRCODE = 'check_violation';
    END IF;
    IF OLD.status = 'draft' THEN
        IF NEW.status = 'retired' THEN
            RAISE EXCEPTION USING
                MESSAGE = format('notice template version %s: a draft is approved before it is retired [T2b] (v5.4.2-34)', OLD.id),
                ERRCODE = 'check_violation';
        END IF;
        IF NEW.status = 'approved' THEN
            BEGIN
                v_user := NULLIF(pg_catalog.current_setting('app.user_id', true), '')::uuid;
            EXCEPTION WHEN OTHERS THEN
                v_user := NULL;
            END;
            SELECT * INTO v_u FROM public.users u WHERE u.id = v_user;
            IF NOT (v_u.id IS NOT NULL AND v_u.is_active AND v_u.role = 'tenant_admin' AND v_u.tenant_id = OLD.tenant_id) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('notice template version %s: approval is a supervisor''s act (the session''s active tenant_admin of the utility) [T2a] (v5.4.2-34)', OLD.id),
                    ERRCODE = 'check_violation';
            END IF;
            IF NOT EXISTS (SELECT 1 FROM public.notice_template_variants v WHERE v.version_id = OLD.id) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('notice template version %s: a version is approved with at least one variant [T2c] (v5.4.2-34)', OLD.id),
                    ERRCODE = 'check_violation';
            END IF;
            NEW.approved_by := v_u.id;
            NEW.approved_at := pg_catalog.now();
        ELSIF NEW.approved_by IS NOT NULL OR NEW.approved_at IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('notice template version %s: the approval is stamped by the database at approval [T2a] (v5.4.2-34)', OLD.id),
                ERRCODE = 'check_violation';
        END IF;
        RETURN NEW;
    END IF;
    -- T2e an end date never falls before the day of a sending that cites the
    -- version (sendings hold a share lock on it until they commit).
    IF NEW.effective_end IS DISTINCT FROM OLD.effective_end AND NEW.effective_end IS NOT NULL
       AND EXISTS (SELECT 1 FROM public.communications c JOIN public.notice_template_variants x ON x.id = c.template_variant_id
                    WHERE x.version_id = OLD.id AND (c.sent_at AT TIME ZONE 'UTC')::date > NEW.effective_end) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template version %s: its end date (%s) falls before the day of a sending that used it [T2e] (v5.4.2-34, CI-094)', OLD.id, NEW.effective_end),
            ERRCODE = 'check_violation';
    END IF;
    -- r2 (Opus S6, Fable S4, Codex N2): retirement closes the bracket, so a
    -- retired version still answers for the days it was in effect and no
    -- later version claims them (the exclusion covers retired versions).
    -- r3 (Opus S3, Fable S3, Codex N2): a version in effect retires with an
    -- end date no later than today, which may bring an end date already set
    -- earlier (the one move an end date makes once set); a version retired
    -- before its start claims no day: its end is the day before its start
    -- (an empty bracket, left out of the no-overlap rule).
    -- r4 (Opus B1, Fable B1, Codex B1): never later than an end already set
    -- (it is not implied: an end in the past is below today), and a version
    -- already in effect keeps its start day (only one not yet in effect takes
    -- the empty bracket); with T2e an end never comes back before the day of
    -- a sending that cites the version (r5: it may come back toward that
    -- day, freeing days no sending of this version cites).
    IF OLD.status = 'approved' AND NEW.status = 'retired'
       AND (NEW.effective_end IS NULL
            OR NEW.effective_end > OLD.effective_end
            OR (OLD.effective_start <= (pg_catalog.now() AT TIME ZONE 'UTC')::date
                AND (NEW.effective_end > (pg_catalog.now() AT TIME ZONE 'UTC')::date OR NEW.effective_end < OLD.effective_start))
            OR (OLD.effective_start > (pg_catalog.now() AT TIME ZONE 'UTC')::date AND NEW.effective_end <> OLD.effective_start - 1)) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template version %s: retirement closes its bracket: an end date no later than today, nor than an end already set, and for a version in effect not before its start; a version not yet in effect retires the day before its start, claiming no day [T2f] (v5.4.2-34, CI-094)', OLD.id),
            ERRCODE = 'check_violation';
    END IF;
    -- Approved or retired: frozen but for one end date and retirement (r3:
    -- which may bring the end date earlier, never later, by the rule above).
    IF NEW.effective_start IS DISTINCT FROM OLD.effective_start
       OR NEW.approved_by IS DISTINCT FROM OLD.approved_by OR NEW.approved_at IS DISTINCT FROM OLD.approved_at
       OR (OLD.effective_end IS NOT NULL AND NEW.effective_end IS DISTINCT FROM OLD.effective_end
           AND NOT (OLD.status = 'approved' AND NEW.status = 'retired'))
       OR NOT (NEW.status = OLD.status OR (OLD.status = 'approved' AND NEW.status = 'retired')) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template version %s is %s: its wording and start are frozen; it may be given an end date once, or retired; a change of wording is a new version [T2b] (v5.4.2-34, CI-094)', OLD.id, OLD.status),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_notice_template_version() IS
    'v5.4.2-34 (T2). BEFORE INSERT OR UPDATE on notice_template_versions: a version starts as a draft; approval by the session''s active tenant_admin of the utility, stamped, with at least one variant; approved or retired, frozen but for one end date and retirement; retirement closes the bracket at today or earlier, never later than an end already set, for a version in effect not before its start, and, for one not yet in effect, at exactly the day before its start (an empty bracket, claiming no day) [T2f] (r2-r4); an end date never before the day of a sending that cites the version (T2e; sendings share-lock the version). Updates only under READ COMMITTED (r2).';
CREATE TRIGGER a_enforce_notice_template_version BEFORE INSERT OR UPDATE ON public.notice_template_versions
    FOR EACH ROW EXECUTE FUNCTION public.enforce_notice_template_version();
ALTER TABLE public.notice_template_versions ENABLE ALWAYS TRIGGER a_enforce_notice_template_version;

CREATE OR REPLACE FUNCTION public.enforce_notice_template_variant() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_status text;
BEGIN
    IF TG_OP = 'UPDATE' AND (NEW.id IS DISTINCT FROM OLD.id OR NEW.tenant_id IS DISTINCT FROM OLD.tenant_id OR NEW.version_id IS DISTINCT FROM OLD.version_id) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template variant %s: its version is fixed [T2b] (v5.4.2-34)', OLD.id),
            ERRCODE = 'check_violation';
    END IF;
    IF TG_OP = 'INSERT' THEN
        PERFORM public.communication_recorder(NEW.tenant_id, 'notice template variant');
        NEW.created_at := pg_catalog.now();
    ELSIF NEW.created_at IS DISTINCT FROM OLD.created_at THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template variant %s: its creation is fixed [T2b] (v5.4.2-34)', OLD.id),
            ERRCODE = 'check_violation';
    END IF;
    -- The version's row is the lock its approval takes.
    SELECT v.status INTO v_status FROM public.notice_template_versions v WHERE v.id = NEW.version_id FOR NO KEY UPDATE;
    IF v_status IS DISTINCT FROM 'draft' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template variant: version %s is %s; its variants are frozen [T2b] (v5.4.2-34, CI-094)', NEW.version_id, coalesce(v_status, 'not found')),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_notice_template_variant() IS
    'v5.4.2-34 (T3, T2b). BEFORE INSERT OR UPDATE on notice_template_variants: added or changed only while its version is a draft (under the version''s row lock); its version is fixed.';
CREATE TRIGGER a_enforce_notice_template_variant BEFORE INSERT OR UPDATE ON public.notice_template_variants
    FOR EACH ROW EXECUTE FUNCTION public.enforce_notice_template_variant();
ALTER TABLE public.notice_template_variants ENABLE ALWAYS TRIGGER a_enforce_notice_template_variant;
-- r2 (Fable N10): wording is never deleted, by any role.
CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.notice_templates FOR EACH ROW EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.notice_templates ENABLE ALWAYS TRIGGER no_hard_delete;
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.notice_templates FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.notice_templates ENABLE ALWAYS TRIGGER no_truncate;
CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.notice_template_versions FOR EACH ROW EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.notice_template_versions ENABLE ALWAYS TRIGGER no_hard_delete;
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.notice_template_versions FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.notice_template_versions ENABLE ALWAYS TRIGGER no_truncate;
CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.notice_template_variants FOR EACH ROW EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.notice_template_variants ENABLE ALWAYS TRIGGER no_hard_delete;
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.notice_template_variants FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.notice_template_variants ENABLE ALWAYS TRIGGER no_truncate;

-- T4 a bill message goes active by a supervisor's approval, then is frozen.
-- r2 (Opus S7, Fable S5): guard the act, not the label: going active is the
-- approval, stamped from the session's active tenant_admin (as T2a); an
-- active or archived message is frozen whatever its stamp says.
CREATE OR REPLACE FUNCTION public.enforce_bill_message_frozen() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_user uuid;
    v_u    public.users%ROWTYPE;
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status IS DISTINCT FROM 'draft' OR NEW.approved_by IS NOT NULL OR NEW.approved_at IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('bill message %s: a message starts as a draft and goes active by a supervisor''s approval [T4] (v5.4.2-34, CI-094)', NEW.id),
                ERRCODE = 'check_violation';
        END IF;
        RETURN NEW;
    END IF;
    IF OLD.status = 'draft' THEN
        IF NEW.status = 'active' THEN
            BEGIN
                v_user := NULLIF(pg_catalog.current_setting('app.user_id', true), '')::uuid;
            EXCEPTION WHEN OTHERS THEN
                v_user := NULL;
            END;
            SELECT * INTO v_u FROM public.users u WHERE u.id = v_user;
            IF NOT (v_u.id IS NOT NULL AND v_u.is_active AND v_u.role = 'tenant_admin' AND v_u.tenant_id = OLD.tenant_id) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('bill message %s: going active is a supervisor''s approval (the session''s active tenant_admin of the utility) [T4] (v5.4.2-34, CI-094)', OLD.id),
                    ERRCODE = 'check_violation';
            END IF;
            NEW.approved_by := v_u.id;
            NEW.approved_at := pg_catalog.now();
        ELSIF NEW.approved_by IS DISTINCT FROM OLD.approved_by OR NEW.approved_at IS DISTINCT FROM OLD.approved_at THEN
            RAISE EXCEPTION USING
                MESSAGE = format('bill message %s: the approval is stamped by the database when the message goes active [T4] (v5.4.2-34)', OLD.id),
                ERRCODE = 'check_violation';
        END IF;
        RETURN NEW;
    END IF;
    IF NEW.id IS DISTINCT FROM OLD.id OR NEW.tenant_id IS DISTINCT FROM OLD.tenant_id OR NEW.title IS DISTINCT FROM OLD.title
       OR NEW.message_body IS DISTINCT FROM OLD.message_body OR NEW.effective_start IS DISTINCT FROM OLD.effective_start
       OR NEW.target_customer_classes IS DISTINCT FROM OLD.target_customer_classes OR NEW.target_service_types IS DISTINCT FROM OLD.target_service_types
       OR NEW.target_service_areas IS DISTINCT FROM OLD.target_service_areas OR NEW.target_billing_cycle_ids IS DISTINCT FROM OLD.target_billing_cycle_ids
       OR NEW.priority IS DISTINCT FROM OLD.priority OR NEW.display_group IS DISTINCT FROM OLD.display_group
       OR NEW.created_by IS DISTINCT FROM OLD.created_by OR NEW.approved_by IS DISTINCT FROM OLD.approved_by
       OR NEW.approved_at IS DISTINCT FROM OLD.approved_at OR NEW.metadata IS DISTINCT FROM OLD.metadata OR NEW.created_at IS DISTINCT FROM OLD.created_at
       OR (OLD.effective_end IS NOT NULL AND NEW.effective_end IS DISTINCT FROM OLD.effective_end)
       OR (NEW.status IS DISTINCT FROM OLD.status AND NOT (OLD.status = 'active' AND NEW.status = 'archived')) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('bill message %s is %s: its wording, targets, start and approval are frozen; it may be ended once and archived; a change is a new message [T4] (v5.4.2-34, CI-094)', OLD.id, OLD.status),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_bill_message_frozen() IS
    'v5.4.2-34 (T4, CI-094; r2). BEFORE INSERT OR UPDATE on bill_messages: a message is inserted as an unapproved draft; draft -> active is the approval, by the session''s active tenant_admin of the utility, stamped by the database; a draft may change (its stamp never written by hand); active or archived, only one end date and active -> archived.';
CREATE TRIGGER a_enforce_bill_message_frozen BEFORE INSERT OR UPDATE ON public.bill_messages
    FOR EACH ROW EXECUTE FUNCTION public.enforce_bill_message_frozen();
ALTER TABLE public.bill_messages ENABLE ALWAYS TRIGGER a_enforce_bill_message_frozen;

-- ----------------------------------------------------------------------------
-- 2. The record of what was sent (L1-L6)
-- ----------------------------------------------------------------------------
CREATE TABLE public.communications (
    id                      uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id               uuid NOT NULL REFERENCES public.tenants(id),
    customer_id             uuid NOT NULL,
    recipient_contact_id    uuid REFERENCES public.customer_contacts(id),
    copies_communication_id uuid REFERENCES public.communications(id),
    kind                    text NOT NULL,
    channel                 text NOT NULL,
    invoice_id              uuid,
    location_id             uuid REFERENCES public.service_locations(id),
    collections_decision_id uuid,
    dispute_id              uuid REFERENCES public.disputes(id),
    template_variant_id     uuid REFERENCES public.notice_template_variants(id),
    language                text NOT NULL,
    format                  text DEFAULT 'standard'::text NOT NULL,
    address_used            text,
    content_ref             text,
    content_sha256          text,
    sent_at                 timestamp with time zone NOT NULL,
    campaign_id             uuid,
    is_load                 boolean DEFAULT false NOT NULL,
    recorded_by             uuid REFERENCES public.users(id),
    recorded_at             timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT communications_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES public.customers(id, tenant_id),
    CONSTRAINT communications_invoice_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES public.invoices(id, tenant_id, customer_id),
    CONSTRAINT communications_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id) REFERENCES public.collections_decisions(id, tenant_id, customer_id),
    CONSTRAINT communications_id_tenant_key UNIQUE (id, tenant_id),
    CONSTRAINT communications_kind_check CHECK (kind = ANY (ARRAY['bill'::text, 'reminder'::text, 'disconnection_notice'::text, 'door_hanger'::text,
        'lapse_notice'::text, 'plan_breach_notice'::text, 'dispute_result'::text, 'deposit_notice'::text, 'escheat_notice'::text,
        'exemption_renewal_notice'::text, 'rate_change_notice'::text, 'annual_notice'::text, 'general'::text])),
    CONSTRAINT communications_channel_check CHECK (channel = ANY (ARRAY['mail'::text, 'certified_mail'::text, 'hand_delivery'::text,
        'door_hanger'::text, 'email'::text, 'text_message'::text, 'portal'::text])),
    CONSTRAINT communications_language_check CHECK (language = ANY (ARRAY['en'::text, 'es'::text, 'vi'::text, 'zh'::text, 'ko'::text, 'other'::text])),
    CONSTRAINT communications_format_check CHECK (format = ANY (ARRAY['standard'::text, 'large_print'::text, 'braille'::text, 'screen_reader'::text])),
    CONSTRAINT communications_address_check CHECK (address_used IS NOT NULL AND address_used ~ '[[:alnum:]]'),
    CONSTRAINT communications_content_check CHECK (
        (content_ref IS NOT NULL AND content_ref ~ '[[:alnum:]]' AND content_sha256 IS NOT NULL AND content_sha256 ~ '^[0-9a-f]{64}$')
        OR (is_load AND content_ref IS NULL AND content_sha256 IS NULL)),
    CONSTRAINT communications_copy_check CHECK ((copies_communication_id IS NULL) OR (recipient_contact_id IS NOT NULL)),
    CONSTRAINT communications_recorder_check CHECK (recorded_by IS NOT NULL OR is_load)
);
CREATE INDEX communications_customer_idx ON public.communications (customer_id, sent_at);
CREATE INDEX communications_invoice_idx ON public.communications (invoice_id) WHERE invoice_id IS NOT NULL;
CREATE INDEX communications_tenant_kind_idx ON public.communications (tenant_id, kind, sent_at);
COMMENT ON TABLE public.communications IS
    'v5.4.2-34 (L1, CI-095, CI-093; Ryan 2026-12-21: one record of everything sent, bills included). Add-only: one row per item sent to one recipient (the customer, or a contact for a copy): kind, channel, subject (bill, location, decision, dispute), the wording variant, language and format sent, address used, content reference and SHA-256, and sent_at (the caller''s moment it left). No entry = legally not sent. Any channel is recorded, consented or not (Kyle 5.1); whether it was served is the core''s.';
COMMENT ON COLUMN public.communications.sent_at IS
    'v5.4.2-34 (L1a). When it left (deposited in the mail, handed over, accepted by the email or text provider): the caller''s statement, never after recorded_at. AC-61''s waiting periods count from the later of the two.';

CREATE OR REPLACE FUNCTION public.enforce_communication() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_inv    public.invoices%ROWTYPE;
    v_orig   public.communications%ROWTYPE;
    v_var    public.notice_template_variants%ROWTYPE;
    v_ver    public.notice_template_versions%ROWTYPE;
    v_tpl    public.notice_templates%ROWTYPE;
    v_dec    public.collections_decisions%ROWTYPE;
    v_day    date;
    v_crit   text;
BEGIN
    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication: recorded only under READ COMMITTED (this transaction is %s): its checks read rows after waiting on their locks (v5.4.2-34)', pg_catalog.current_setting('transaction_isolation')),
            ERRCODE = 'invalid_transaction_state';
    END IF;
    NEW.recorded_by := public.communication_recorder(NEW.tenant_id, 'communication');
    NEW.recorded_at := pg_catalog.now();
    -- L1a
    IF NEW.sent_at IS NULL OR NOT pg_catalog.isfinite(NEW.sent_at) OR NEW.sent_at > NEW.recorded_at THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication: sent_at (%s) is when it left, never after it is recorded (%s) [L1a] (v5.4.2-34)', NEW.sent_at, NEW.recorded_at),
            ERRCODE = 'check_violation';
    END IF;
    v_day := (NEW.sent_at AT TIME ZONE 'UTC')::date;
    -- M
    IF NEW.is_load AND NOT public.tenant_load_window_open(NEW.tenant_id) THEN
        RAISE EXCEPTION USING
            MESSAGE = 'communication: loads from the old system close when go-live has passed, and stay closed [M] (v5.4.2-34, -33 M2)',
            ERRCODE = 'check_violation';
    END IF;
    -- L9 the subject is the customer's own.
    IF NEW.invoice_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.invoices i WHERE i.id = NEW.invoice_id AND i.tenant_id = NEW.tenant_id AND i.customer_id = NEW.customer_id) THEN
        RAISE EXCEPTION USING MESSAGE = format('communication: bill %s is not this customer''s [L9] (v5.4.2-34)', NEW.invoice_id), ERRCODE = 'check_violation';
    END IF;
    IF NEW.location_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.service_locations l WHERE l.id = NEW.location_id AND l.tenant_id = NEW.tenant_id AND l.customer_id = NEW.customer_id) THEN
        RAISE EXCEPTION USING MESSAGE = format('communication: location %s is not this customer''s [L9] (v5.4.2-34)', NEW.location_id), ERRCODE = 'check_violation';
    END IF;
    IF NEW.dispute_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.disputes d WHERE d.id = NEW.dispute_id AND d.tenant_id = NEW.tenant_id AND d.customer_id = NEW.customer_id) THEN
        RAISE EXCEPTION USING MESSAGE = format('communication: dispute %s is not this customer''s [L9] (v5.4.2-34)', NEW.dispute_id), ERRCODE = 'check_violation';
    END IF;
    -- L5 a contact, a copy.
    IF NEW.recipient_contact_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.customer_contacts k WHERE k.id = NEW.recipient_contact_id AND k.tenant_id = NEW.tenant_id AND k.customer_id = NEW.customer_id) THEN
        RAISE EXCEPTION USING MESSAGE = format('communication: contact %s is not this customer''s [L5] (v5.4.2-34, D-3)', NEW.recipient_contact_id), ERRCODE = 'check_violation';
    END IF;
    IF NEW.copies_communication_id IS NOT NULL THEN
        SELECT * INTO v_orig FROM public.communications c WHERE c.id = NEW.copies_communication_id;
        IF NEW.recipient_contact_id IS NULL OR v_orig.id IS NULL OR v_orig.tenant_id IS DISTINCT FROM NEW.tenant_id OR v_orig.customer_id IS DISTINCT FROM NEW.customer_id
           OR v_orig.copies_communication_id IS NOT NULL OR v_orig.kind IS DISTINCT FROM NEW.kind OR v_orig.content_sha256 IS DISTINCT FROM NEW.content_sha256 THEN
            RAISE EXCEPTION USING
                MESSAGE = 'communication: a copy names a contact of the customer and an original of the same customer that is not itself a copy, and carries its kind and content [L5] (v5.4.2-34, CI-066)',
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    -- L2c a door hanger is left by hand at a premises.
    IF NEW.kind = 'door_hanger' AND (NEW.channel NOT IN ('door_hanger', 'hand_delivery') OR NEW.location_id IS NULL) THEN
        RAISE EXCEPTION USING
            MESSAGE = 'communication: a door hanger is left by hand (channel door_hanger or hand_delivery) at a named premises [L2c] (v5.4.2-34, CI-070)',
            ERRCODE = 'check_violation';
    END IF;
    -- L2a, L2b, L3 the wording.
    IF NEW.template_variant_id IS NOT NULL THEN
        SELECT * INTO v_var FROM public.notice_template_variants x WHERE x.id = NEW.template_variant_id;
        -- A share lock on the version: an end date set at the same time waits
        -- for this sending and then sees it (T2e); this sending waits for an
        -- end date being set and then reads it.
        SELECT * INTO v_ver FROM public.notice_template_versions x WHERE x.id = v_var.version_id FOR SHARE;
        SELECT * INTO v_tpl FROM public.notice_templates x WHERE x.id = v_ver.template_id;
        -- r2: a retired version answers for the days it was in effect (a
        -- notice recorded late cites the wording it went out in).
        IF v_var.tenant_id IS DISTINCT FROM NEW.tenant_id OR v_tpl.kind IS DISTINCT FROM NEW.kind OR v_ver.status NOT IN ('approved', 'retired')
           OR v_day < v_ver.effective_start OR (v_ver.effective_end IS NOT NULL AND v_day > v_ver.effective_end) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('communication: the wording named is an approved (or since retired) version of this utility''s %s template in effect on the day sent (%s) [L2b] (v5.4.2-34, CI-094)', NEW.kind, v_day),
                ERRCODE = 'check_violation';
        END IF;
        -- r2 (Fable S4): nothing goes out in wording before it was approved.
        IF NOT NEW.is_load AND v_day < (v_ver.approved_at AT TIME ZONE 'UTC')::date THEN
            RAISE EXCEPTION USING
                MESSAGE = format('communication: sent %s, before its wording was approved (%s) [L2d] (v5.4.2-34, CI-094)', v_day, (v_ver.approved_at AT TIME ZONE 'UTC')::date),
                ERRCODE = 'check_violation';
        END IF;
        IF v_var.language IS DISTINCT FROM NEW.language OR v_var.format IS DISTINCT FROM NEW.format THEN
            RAISE EXCEPTION USING
                MESSAGE = format('communication: the language and format sent (%s, %s) are the variant''s (%s, %s) [L3] (v5.4.2-34, K-06)', NEW.language, NEW.format, v_var.language, v_var.format),
                ERRCODE = 'check_violation';
        END IF;
    ELSIF NEW.kind IN ('reminder', 'disconnection_notice', 'door_hanger', 'lapse_notice', 'plan_breach_notice', 'dispute_result', 'deposit_notice',
                       'escheat_notice', 'exemption_renewal_notice', 'rate_change_notice', 'annual_notice') AND NOT NEW.is_load THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication: a %s names its approved wording (template_variant_id) [L2a] (v5.4.2-34, CI-094)', NEW.kind),
            ERRCODE = 'check_violation';
    END IF;
    -- B1 a bill's sending.
    IF NEW.kind = 'bill' THEN
        IF NEW.invoice_id IS NULL THEN
            RAISE EXCEPTION USING MESSAGE = 'communication: a bill''s sending names its bill [B1] (v5.4.2-34)', ERRCODE = 'check_violation';
        END IF;
        SELECT * INTO v_inv FROM public.invoices i WHERE i.id = NEW.invoice_id FOR NO KEY UPDATE;
        IF v_inv.status IN ('draft', 'held', 'void') THEN
            RAISE EXCEPTION USING
                MESSAGE = format('communication: bill %s is %s; only an issued bill is sent (a held bill is released first) [B1] (v5.4.2-34)', v_inv.invoice_number, v_inv.status),
                ERRCODE = 'check_violation';
        END IF;
        IF NOT NEW.is_load THEN
            SELECT string_agg(e.criterion || ' (' || e.queue || ')', ', ' ORDER BY e.criterion) INTO v_crit
              FROM public.invoice_exceptions e WHERE e.invoice_id = NEW.invoice_id AND e.status = 'open' AND e.blocks_delivery;
            IF v_crit IS NOT NULL THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('communication: bill %s has open delivery-blocking exception(s) %s (CI-115 pre-delivery control gate) [B1] (v5.4.2-34)', v_inv.invoice_number, v_crit),
                    ERRCODE = 'check_violation';
            END IF;
            IF v_inv.pdf_sha256 IS NULL OR NEW.content_sha256 IS DISTINCT FROM v_inv.pdf_sha256 THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('communication: a bill''s sending carries the bill''s own image (its pdf_sha256) [B1] (v5.4.2-34, AC-39)'),
                    ERRCODE = 'check_violation';
            END IF;
            -- r2 (Opus S4): a bill is not sent before it was issued.
            IF NEW.sent_at < coalesce(v_inv.first_issued_at, v_inv.created_at) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('communication: bill %s was issued %s; it is not sent before (%s) [B1] (v5.4.2-34)', v_inv.invoice_number, coalesce(v_inv.first_issued_at, v_inv.created_at), NEW.sent_at),
                    ERRCODE = 'check_violation';
            END IF;
        END IF;
    END IF;
    -- N1a a disconnection notice.
    IF NEW.kind = 'disconnection_notice' AND NOT NEW.is_load THEN
        IF NEW.invoice_id IS NULL OR NEW.location_id IS NULL OR NEW.collections_decision_id IS NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = 'communication: a disconnection notice names its bill, the service it threatens and its collections decision [N1a] (v5.4.2-34, AC-61)',
                ERRCODE = 'check_violation';
        END IF;
        -- r3 (Opus B1): the notice is checked against its decision as it
        -- stood when the notice was mailed (decisions recorded by sent_at), so
        -- a notice recorded late cites the decision it went out under, and
        -- never one recorded after it was mailed. A successor whose
        -- transaction began before a mailing it did not see is retried
        -- (c_enforce_decision_after_notices), so the stamps order them.
        v_dec := public.collections_act_check(NEW.collections_decision_id, 'notice', NEW.invoice_id, NULL, NULL, v_day, true, 'communication disconnection_notice', NEW.sent_at);
        IF v_dec.created_at > NEW.sent_at THEN
            RAISE EXCEPTION USING
                MESSAGE = format('communication: the notice was mailed %s, before its decision %s was recorded (%s) [N1a] (v5.4.2-34)', NEW.sent_at, v_dec.id, v_dec.created_at),
                ERRCODE = 'check_violation';
        END IF;
        -- r2 (Opus S1): after -26's subject lock (its own order: subject,
        -- then bill), the bill is read FOR SHARE, so a void in flight is
        -- waited on and then seen.
        IF (SELECT i.status FROM public.invoices i WHERE i.id = NEW.invoice_id FOR SHARE) = 'void' THEN
            RAISE EXCEPTION USING
                MESSAGE = format('communication: bill %s is void; no disconnection notice is sent for it [N1a] (v5.4.2-34)', NEW.invoice_id),
                ERRCODE = 'check_violation';
        END IF;
        IF v_dec.location_id IS NOT NULL AND v_dec.location_id IS DISTINCT FROM NEW.location_id THEN
            RAISE EXCEPTION USING
                MESSAGE = format('communication: the notice threatens the service its decision names (%s) [N1a] (v5.4.2-34)', v_dec.location_id),
                ERRCODE = 'check_violation';
        END IF;
    ELSIF NEW.collections_decision_id IS NOT NULL AND NEW.kind <> 'disconnection_notice' THEN
        RAISE EXCEPTION USING
            MESSAGE = 'communication: only a disconnection notice cites a collections decision [N1a] (v5.4.2-34)',
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_communication() IS
    'v5.4.2-34 (L1-L5, L9, B1, N1a, M). BEFORE INSERT on communications: stamps the recorder and time; sent_at never after; loads only while the load window is open; the subject and contact the customer''s own; a copy''s shape; a door hanger left by hand at a premises; a regulated kind''s approved (or since retired) wording in effect, never before its approval, its language and format; a bill''s sending (issued, not held or void, no open blocking exception, its own image, not before its issue); a disconnection notice''s decision checked live (-26''s collections_act_check), then its bill read FOR SHARE and not void (r2).';
CREATE TRIGGER a_enforce_communication BEFORE INSERT ON public.communications
    FOR EACH ROW EXECUTE FUNCTION public.enforce_communication();
ALTER TABLE public.communications ENABLE ALWAYS TRIGGER a_enforce_communication;
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON public.communications
    FOR EACH ROW EXECUTE FUNCTION public.enforce_append_only();
ALTER TABLE public.communications ENABLE ALWAYS TRIGGER append_only;
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.communications FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.communications ENABLE ALWAYS TRIGGER no_truncate;

CREATE TABLE public.communication_events (
    id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id        uuid NOT NULL REFERENCES public.tenants(id),
    communication_id uuid NOT NULL,
    outcome          text NOT NULL,
    reason           text,
    occurred_at      timestamp with time zone NOT NULL,
    source           text NOT NULL,
    recorded_by      uuid NOT NULL REFERENCES public.users(id),
    recorded_at      timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT communication_events_communication_fkey FOREIGN KEY (communication_id, tenant_id) REFERENCES public.communications(id, tenant_id),
    CONSTRAINT communication_events_outcome_check CHECK (outcome = ANY (ARRAY['vendor_accepted'::text, 'delivered'::text, 'bounced'::text, 'returned'::text])),
    CONSTRAINT communication_events_reason_check CHECK (
        (outcome <> 'returned' OR (reason IS NOT NULL AND reason = ANY (ARRAY['undeliverable'::text, 'refused'::text, 'deceased'::text, 'moved'::text, 'other'::text])))
        AND (reason IS NULL OR reason ~ '[[:alnum:]]')),
    CONSTRAINT communication_events_source_check CHECK (source IS NOT NULL AND source ~ '[[:alnum:]]')
);
CREATE INDEX communication_events_communication_idx ON public.communication_events (communication_id, occurred_at);
COMMENT ON TABLE public.communication_events IS
    'v5.4.2-34 (L6, CI-095). Add-only: what happened after sending (vendor_accepted, delivered, bounced, returned with its reason), from a source (a vendor feed, a clerk), between the sending and now. No delivery after a bounce or return. A bill''s outcomes fill its delivery columns.';

CREATE OR REPLACE FUNCTION public.enforce_communication_event() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_c public.communications%ROWTYPE;
BEGIN
    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication event: recorded only under READ COMMITTED (this transaction is %s) (v5.4.2-34)', pg_catalog.current_setting('transaction_isolation')),
            ERRCODE = 'invalid_transaction_state';
    END IF;
    NEW.recorded_by := public.communication_recorder(NEW.tenant_id, 'communication event');
    NEW.recorded_at := pg_catalog.now();
    SELECT * INTO v_c FROM public.communications c WHERE c.id = NEW.communication_id;
    -- The customer's row is the lock outcomes of its communications take.
    PERFORM 1 FROM public.customers k WHERE k.id = v_c.customer_id FOR NO KEY UPDATE;
    IF NEW.occurred_at IS NULL OR NOT pg_catalog.isfinite(NEW.occurred_at) OR NEW.occurred_at < v_c.sent_at OR NEW.occurred_at > NEW.recorded_at THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication event: it happened between the sending (%s) and now (%s) [L6] (v5.4.2-34)', v_c.sent_at, NEW.recorded_at),
            ERRCODE = 'check_violation';
    END IF;
    -- r2 (Opus N1, Fable N5, Codex S1): by when they happened, not when they
    -- arrived: the same facts are accepted whatever order the feeds report.
    IF (NEW.outcome = 'delivered' AND EXISTS (SELECT 1 FROM public.communication_events e WHERE e.communication_id = NEW.communication_id
                                                 AND e.outcome IN ('bounced', 'returned') AND e.occurred_at <= NEW.occurred_at))
       OR (NEW.outcome IN ('bounced', 'returned') AND EXISTS (SELECT 1 FROM public.communication_events e WHERE e.communication_id = NEW.communication_id
                                                                AND e.outcome = 'delivered' AND e.occurred_at >= NEW.occurred_at)) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication event: %s bounced or was returned; it is not delivered after that (send it again) [L6] (v5.4.2-34)', NEW.communication_id),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_communication_event() IS
    'v5.4.2-34 (L6). BEFORE INSERT on communication_events: stamps the recorder and time; under the customer''s row lock, the outcome happened between the sending and now, and no delivery happened at or after a bounce or return, whichever is recorded first (r2).';
CREATE TRIGGER a_enforce_communication_event BEFORE INSERT ON public.communication_events
    FOR EACH ROW EXECUTE FUNCTION public.enforce_communication_event();
ALTER TABLE public.communication_events ENABLE ALWAYS TRIGGER a_enforce_communication_event;
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON public.communication_events
    FOR EACH ROW EXECUTE FUNCTION public.enforce_append_only();
ALTER TABLE public.communication_events ENABLE ALWAYS TRIGGER append_only;
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.communication_events FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.communication_events ENABLE ALWAYS TRIGGER no_truncate;

-- ----------------------------------------------------------------------------
-- 3. A bill's sending is its communications (B2, B3)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.project_bill_sending(p_invoice uuid) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_status  text;
    v_first   timestamptz;
    v_count   integer;
    v_fail    text;
    v_confirm timestamptz;
BEGIN
    -- r2 (Fable S1, Codex S4): the bill's row is locked before the record is
    -- read, so a sending and an outcome of one bill project one after the
    -- other, each from what the other committed.
    SELECT i.status INTO v_status FROM public.invoices i WHERE i.id = p_invoice FOR NO KEY UPDATE;
    -- r2 (Opus B2, Fable B2): a void bill is sealed (-12); its delivery
    -- columns stay as they were at the void, and the record holds the rest.
    IF v_status IS NULL OR v_status = 'void' THEN
        RETURN;
    END IF;
    SELECT min(c.sent_at), count(*) INTO v_first, v_count
      FROM public.communications c WHERE c.invoice_id = p_invoice AND c.kind = 'bill' AND c.copies_communication_id IS NULL;
    -- r2 (Opus S5, Fable S2, Codex B3): a copy's outcomes are its recipient's,
    -- not the bill's.
    SELECT e.outcome || CASE WHEN e.reason IS NULL THEN '' ELSE ': ' || e.reason END INTO v_fail
      FROM public.communication_events e JOIN public.communications c ON c.id = e.communication_id
     WHERE c.invoice_id = p_invoice AND c.kind = 'bill' AND c.copies_communication_id IS NULL AND e.outcome IN ('bounced', 'returned')
     ORDER BY e.occurred_at DESC, e.recorded_at DESC LIMIT 1;
    SELECT min(e.occurred_at) INTO v_confirm
      FROM public.communication_events e JOIN public.communications c ON c.id = e.communication_id
     WHERE c.invoice_id = p_invoice AND c.kind = 'bill' AND c.copies_communication_id IS NULL AND e.outcome = 'delivered';
    -- r3 (Codex S1, Fable, Opus): the delivery columns are the record's,
    -- exactly (read under the bill's lock); a bill whose pre-34 values one
    -- loaded sending cannot represent is refused at the backfill.
    UPDATE public.invoices i
       SET sent_at = coalesce(i.sent_at, v_first),
           status = CASE WHEN i.status = 'pending' THEN 'sent' ELSE i.status END,
           delivery_attempts = v_count,
           delivery_failed_reason = v_fail,
           delivery_confirmed_at = v_confirm
     WHERE i.id = p_invoice;
END;
$fn$;
COMMENT ON FUNCTION public.project_bill_sending(uuid) IS
    'v5.4.2-34 (B2, B3; r2). Writes a bill''s sending from its record, under the bill''s row lock taken first: sent_at once (the first sending), pending -> sent, delivery_attempts (its sendings, not copies), delivery_failed_reason (the latest bounce or return of an original), delivery_confirmed_at (the first delivery of an original), each exactly the record''s (r3). A void bill is left as it was at the void. Called from the record''s AFTER triggers; a direct call changes nothing (the fence at depth 1).';
REVOKE ALL ON FUNCTION public.project_bill_sending(uuid) FROM PUBLIC;
-- tally_app keeps EXECUTE (default privileges): the record's AFTER triggers run
-- it as the inserting role. Called directly it runs its UPDATE at trigger
-- depth 1, where enforce_invoice_sending_record refuses any change it would
-- make that the record does not already say (Opus r1 N4).

CREATE OR REPLACE FUNCTION public.communication_project_bill() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_invoice uuid;
BEGIN
    IF TG_TABLE_NAME = 'communications' THEN
        IF NEW.kind = 'bill' AND NEW.copies_communication_id IS NULL THEN
            v_invoice := NEW.invoice_id;
        END IF;
    ELSE
        SELECT c.invoice_id INTO v_invoice FROM public.communications c
         WHERE c.id = NEW.communication_id AND c.kind = 'bill' AND c.copies_communication_id IS NULL;
    END IF;
    IF v_invoice IS NOT NULL THEN
        PERFORM public.project_bill_sending(v_invoice);
    END IF;
    RETURN NULL;
END;
$fn$;
COMMENT ON FUNCTION public.communication_project_bill() IS
    'v5.4.2-34 (B2, B3). AFTER INSERT on communications and communication_events: a bill''s sending or outcome refreshes the bill''s delivery columns (project_bill_sending).';
CREATE TRIGGER z_project_bill_sending AFTER INSERT ON public.communications
    FOR EACH ROW EXECUTE FUNCTION public.communication_project_bill();
ALTER TABLE public.communications ENABLE ALWAYS TRIGGER z_project_bill_sending;
CREATE TRIGGER z_project_bill_sending AFTER INSERT ON public.communication_events
    FOR EACH ROW EXECUTE FUNCTION public.communication_project_bill();
ALTER TABLE public.communication_events ENABLE ALWAYS TRIGGER z_project_bill_sending;

CREATE OR REPLACE FUNCTION public.enforce_invoice_sending_record() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    -- Inside this trigger a direct statement is depth 1; the record's
    -- projection runs at depth 2 or more (lesson trigger-depth-fence-inside-guard).
    IF pg_catalog.pg_trigger_depth() >= 2 THEN
        RETURN NEW;
    END IF;
    IF TG_OP = 'INSERT' THEN
        IF NEW.status = 'sent' OR NEW.sent_at IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('invoice %s: a bill is sent only by its record (a bill communication) [B2] (v5.4.2-34)', NEW.invoice_number),
                ERRCODE = 'check_violation';
        END IF;
        IF NEW.delivery_attempts IS DISTINCT FROM 0 OR NEW.delivery_failed_reason IS NOT NULL OR NEW.delivery_confirmed_at IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('invoice %s: delivery_attempts, delivery_failed_reason and delivery_confirmed_at are written from the record [B3] (v5.4.2-34)', NEW.invoice_number),
                ERRCODE = 'check_violation';
        END IF;
        RETURN NEW;
    END IF;
    IF (NEW.status = 'sent' AND OLD.status IS DISTINCT FROM 'sent') OR NEW.sent_at IS DISTINCT FROM OLD.sent_at THEN
        RAISE EXCEPTION USING
            MESSAGE = format('invoice %s: a bill is sent, and its sent_at written, only by its record (a bill communication) [B2] (v5.4.2-34)', OLD.invoice_number),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.delivery_attempts IS DISTINCT FROM OLD.delivery_attempts OR NEW.delivery_failed_reason IS DISTINCT FROM OLD.delivery_failed_reason
       OR NEW.delivery_confirmed_at IS DISTINCT FROM OLD.delivery_confirmed_at THEN
        RAISE EXCEPTION USING
            MESSAGE = format('invoice %s: delivery_attempts, delivery_failed_reason and delivery_confirmed_at are written from the record [B3] (v5.4.2-34)', OLD.invoice_number),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_invoice_sending_record() IS
    'v5.4.2-34 (B2, B3). BEFORE INSERT OR UPDATE on invoices: status ''sent'', sent_at and the delivery columns are written only by the record''s projection (trigger depth 2 or more), never by a direct statement.';
CREATE TRIGGER a_enforce_invoice_sending_record BEFORE INSERT OR UPDATE ON public.invoices
    FOR EACH ROW EXECUTE FUNCTION public.enforce_invoice_sending_record();
ALTER TABLE public.invoices ENABLE ALWAYS TRIGGER a_enforce_invoice_sending_record;

-- ----------------------------------------------------------------------------
-- 4. Acts that cite what was sent (N1-N3)
-- ----------------------------------------------------------------------------
ALTER TABLE public.dunning_events ADD COLUMN communication_id uuid
    CONSTRAINT dunning_events_communication_fkey REFERENCES public.communications(id);
COMMENT ON COLUMN public.dunning_events.communication_id IS
    'v5.4.2-34 (N1b, CI-068). The communication a reminder_sent or shutoff_notice_sent step logs: of the step''s bill and customer (and, for a notice, its decision). Required once loads have closed; no other step names one.';

CREATE OR REPLACE FUNCTION public.enforce_dunning_communication() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_c    public.communications%ROWTYPE;
    v_kind text := CASE NEW.event_type WHEN 'reminder_sent' THEN 'reminder' WHEN 'shutoff_notice_sent' THEN 'disconnection_notice' END;
BEGIN
    IF v_kind IS NULL THEN
        IF NEW.communication_id IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('dunning event: %s sends nothing and cites no communication [N1b] (v5.4.2-34)', NEW.event_type),
                ERRCODE = 'check_violation';
        END IF;
        RETURN NEW;
    END IF;
    IF NEW.communication_id IS NULL THEN
        IF public.tenant_load_window_open(NEW.tenant_id) THEN
            RETURN NEW;
        END IF;
        RAISE EXCEPTION USING
            MESSAGE = format('dunning event: %s cites the communication it logs (no entry = not sent) [N1b] (v5.4.2-34, CI-095)', NEW.event_type),
            ERRCODE = 'check_violation';
    END IF;
    SELECT * INTO v_c FROM public.communications c WHERE c.id = NEW.communication_id;
    IF v_c.id IS NULL OR v_c.tenant_id IS DISTINCT FROM NEW.tenant_id OR v_c.customer_id IS DISTINCT FROM NEW.customer_id
       OR v_c.invoice_id IS DISTINCT FROM NEW.invoice_id OR v_c.kind IS DISTINCT FROM v_kind OR v_c.copies_communication_id IS NOT NULL
       OR (v_kind = 'disconnection_notice' AND v_c.collections_decision_id IS DISTINCT FROM NEW.collections_decision_id) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('dunning event: %s cites a %s sent to this customer about this bill%s, not a copy [N1b] (v5.4.2-34)', NEW.event_type, v_kind,
                             CASE WHEN v_kind = 'disconnection_notice' THEN ' under the same decision' ELSE '' END),
            ERRCODE = 'check_violation';
    END IF;
    -- r2 (Codex B2): the step is the day its communication went out (UTC),
    -- so a late log is checked as of the sending (-26's guard, carried).
    IF (NEW.event_date AT TIME ZONE 'UTC')::date IS DISTINCT FROM (v_c.sent_at AT TIME ZONE 'UTC')::date THEN
        RAISE EXCEPTION USING
            MESSAGE = format('dunning event: %s is dated the day its communication was sent (%s) [N1b] (v5.4.2-34)', NEW.event_type, (v_c.sent_at AT TIME ZONE 'UTC')::date),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_dunning_communication() IS
    'v5.4.2-34 (N1b, CI-068, CI-095). BEFORE INSERT on dunning_events: a reminder_sent or shutoff_notice_sent step cites its communication (kind reminder or disconnection_notice, the step''s customer and bill, a notice''s decision, not a copy) once loads have closed; no other step cites one; r2: the step is dated its communication''s UTC day, and a communication is logged by one step (dunning_events_one_per_communication).';
CREATE TRIGGER b_enforce_dunning_communication BEFORE INSERT ON public.dunning_events
    FOR EACH ROW EXECUTE FUNCTION public.enforce_dunning_communication();
ALTER TABLE public.dunning_events ENABLE ALWAYS TRIGGER b_enforce_dunning_communication;
-- r3 (Opus B1, Fable B1): a notice is checked against its decision as of its
-- mailing (decisions recorded by its sent_at). A successor decision whose
-- transaction began at or before the mailing of a notice it did not see (the
-- notice committed under the subject's lock first) would be stamped before
-- that mailing, so the record would say the notice went out under a
-- superseded decision: it is refused 40001, to be retried (-26's own rule for
-- a decision racing an execution), and is then recorded after the mailing.
CREATE OR REPLACE FUNCTION public.enforce_decision_after_notices() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    -- -26's guard (b_enforce_collections_decision, before this by name) holds
    -- the subject's lock and pins READ COMMITTED.
    -- r4 (Codex B2, Fable N5): not only a successor of the notice's decision
    -- but any decision that can change the notice's A10 answer: the same act,
    -- customer, bill and location, the whole location or the notice's meter
    -- (A10's coverage, without its deployment test: a wider retry costs only
    -- a retry). r5, r6 (Fable r4 S1, r5 S2): for a checked notice,
    -- x.id = NEW.supersedes_id is implied by the coverage clause (-26's C4a:
    -- a successor names the live decision of its own subject; C3a: a notice
    -- decision names its location). A loaded notice is not checked and may
    -- cite a decision naming no location (a late fee's); for its successor
    -- only this first clause retries, so it stays.
    IF EXISTS (
           SELECT 1 FROM public.communications c JOIN public.collections_decisions x ON x.id = c.collections_decision_id
            WHERE c.kind = 'disconnection_notice' AND c.sent_at >= pg_catalog.now()
              AND (x.id = NEW.supersedes_id
                   OR (x.tenant_id = NEW.tenant_id AND x.act = NEW.act AND x.customer_id = NEW.customer_id
                       AND x.invoice_id IS NOT DISTINCT FROM NEW.invoice_id AND x.location_id = NEW.location_id
                       AND (x.meter_id IS NULL OR NEW.meter_id IS NULL OR x.meter_id = NEW.meter_id)))) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision: a disconnection notice under a decision this one would supersede or cover was mailed after this transaction began (%s), and this decision would be stamped before it: retry; a notice and a decision covering it are not written in one transaction [N1a] (v5.4.2-34)', pg_catalog.now()),
            ERRCODE = 'serialization_failure';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_decision_after_notices() IS
    'v5.4.2-34 (N1a, r3, r4). BEFORE INSERT on collections_decisions, after -26''s guard (which holds the subject''s lock): a decision whose transaction began at or before the mailing of a disconnection notice under a decision it supersedes or covers (the same act, customer, bill and location; the whole location or the same meter) is refused 40001, to be retried, so its stamp follows every notice it could change. A notice recorded after such a decision commits is residual R16.';
REVOKE ALL ON FUNCTION public.enforce_decision_after_notices() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER c_enforce_decision_after_notices BEFORE INSERT ON public.collections_decisions
    FOR EACH ROW EXECUTE FUNCTION public.enforce_decision_after_notices();
ALTER TABLE public.collections_decisions ENABLE ALWAYS TRIGGER c_enforce_decision_after_notices;

-- r2/r3 (Codex B2, Fable B1, Opus S2): -26's dunning guard, carried: a
-- shutoff notice step citing its communication is a log line (not checked
-- live). Only the act check's live flag differs from -26's body.
CREATE OR REPLACE FUNCTION public.enforce_dunning_event() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
DECLARE
    v_act   text := public.collections_dunning_act(NEW.event_type);
    v_new   text;
    v_prev  text;
    v_log   boolean := NEW.event_type IN ('late_fee_applied', 'shutoff_scheduled', 'disconnected');
    v_status text;
    d       public.collections_decisions%ROWTYPE;
BEGIN
    IF (v_act IS NULL) <> (NEW.collections_decision_id IS NULL) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('dunning event: %s %s [A1] (v5.4.2-26)', NEW.event_type,
                             CASE WHEN v_act IS NULL THEN 'is not a gated act and cites no decision' ELSE 'is a collections act and cites its decision (act ' || v_act || ')' END),
            ERRCODE = 'check_violation';
    END IF;
    IF v_act IS NOT NULL THEN
        -- v5.4.2-34 r3 (Codex B2, Fable B1, Opus S2): a shutoff notice step
        -- citing its communication is a log line: the communication is the
        -- act, checked against its decision when it was recorded. So, like
        -- -26's other log lines, it is not checked live (a decision superseded
        -- since does not refuse a faithful late log). The notice's own guard
        -- binds the step to that communication, decision, bill, customer and
        -- day (enforce_dunning_communication, which runs first). r4 (Fable
        -- S3): a loaded notice was never checked, so its step is, live.
        d := public.collections_act_check(NEW.collections_decision_id, v_act, NEW.invoice_id, NULL, NULL,
                                          (NEW.event_date AT TIME ZONE 'UTC')::date,
                                          NOT (v_log OR (NEW.event_type = 'shutoff_notice_sent' AND NEW.communication_id IS NOT NULL
                                                         AND EXISTS (SELECT 1 FROM public.communications c WHERE c.id = NEW.communication_id AND NOT c.is_load))),
                                          'dunning event ' || NEW.event_type, NULL);
        -- A8 a log line needs the act's own record.
        IF (NEW.event_type = 'late_fee_applied'
              AND NOT EXISTS (SELECT 1 FROM public.adhoc_charges c WHERE c.collections_decision_id = d.id AND c.status NOT IN ('void', 'waived', 'void_pending_rebill')))
           OR (NEW.event_type = 'shutoff_scheduled'
              AND NOT EXISTS (SELECT 1 FROM public.service_orders o WHERE o.collections_decision_id = d.id))
           OR (NEW.event_type = 'disconnected'
              AND NOT EXISTS (SELECT 1 FROM public.service_order_field_visits v WHERE v.collections_decision_id = d.id)) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('dunning event: %s logs an act, and no %s cites decision %s [A8] (v5.4.2-26)', NEW.event_type,
                                 CASE NEW.event_type WHEN 'late_fee_applied' THEN 'standing (not void or waived) late-fee charge' WHEN 'shutoff_scheduled' THEN 'disconnect order'
                                                     ELSE 'executed field visit' END, d.id),
                ERRCODE = 'check_violation';
        END IF;
    END IF;

    -- E2 the stage: the bill's row is the stage's lock. The stage it is at is
    -- the latest stage-moving event's, read from the events (r2, Codex B2):
    -- the projection on the bill moves in an AFTER trigger, which an earlier
    -- row of the same statement has not yet run; the events it has inserted
    -- are visible here.
    SELECT i.status INTO v_status FROM public.invoices i WHERE i.id = NEW.invoice_id FOR NO KEY UPDATE;
    -- r3 (Opus N3, Fable N6): no step on a void bill. (A step on a draft
    -- bill is the core's to avoid, R7: earlier patches' tests log steps on
    -- draft bills.)
    IF v_status = 'void' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('dunning event: bill %s is void — no collections step is recorded on it [E2c] (v5.4.2-26)', NEW.invoice_id),
            ERRCODE = 'check_violation';
    END IF;
    SELECT e.new_stage INTO v_prev FROM public.dunning_events e
     WHERE e.invoice_id = NEW.invoice_id AND e.new_stage IS NOT NULL
     ORDER BY e.record_seq DESC LIMIT 1;
    v_prev := coalesce(v_prev, 'current');
    v_new  := public.collections_dunning_stage(NEW.event_type, v_prev);
    -- r4 (Opus S2, Fable N4; settled by rule): a closed bill reopens only on
    -- a step whose decision is about this bill (a notice, a late fee, a
    -- referral). A disconnection's or an order's decision names a location,
    -- not a bill: logged on a resolved or written-off bill, it leaves it.
    IF v_prev IN ('resolved', 'written_off') AND v_new IS NOT NULL AND v_act IS NOT NULL
       AND d.invoice_id IS DISTINCT FROM NEW.invoice_id THEN
        v_new := v_prev;
    END IF;
    NEW.record_seq := nextval('public.collections_record_seq');
    IF v_new IS NULL THEN
        IF NEW.new_stage IS NOT NULL OR NEW.previous_stage IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('dunning event: %s moves no stage and names none [E2b] (v5.4.2-26)', NEW.event_type),
                ERRCODE = 'check_violation';
        END IF;
    ELSE
        IF NEW.new_stage IS DISTINCT FROM v_new AND NEW.new_stage IS NOT NULL
           OR NEW.previous_stage IS DISTINCT FROM v_prev AND NEW.previous_stage IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('dunning event: %s moves the bill from %s to %s, not from %s to %s [E2b] (v5.4.2-26)', NEW.event_type, v_prev, v_new,
                                 coalesce(NEW.previous_stage, '(any)'), coalesce(NEW.new_stage, '(any)')),
                ERRCODE = 'check_violation';
        END IF;
        NEW.previous_stage := v_prev;
        NEW.new_stage      := v_new;
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION public.enforce_dunning_event() IS
    'v5.4.2-26 (C7, E2), carried by v5.4.2-34 r2. BEFORE INSERT on dunning_events: a gated step cites a decision and no other does [A1]; the decision is checked by collections_act_check on the event''s UTC date — live for a notice or a referral, which are the act (a shutoff_notice_sent step citing its communication is a log line of that communication, which was checked when recorded: not live, -34 r3); for late_fee_applied, shutoff_scheduled and disconnected, which log an act with its own record, that record (the late-fee charge, the disconnect order, the executed visit) cites the decision [A8]. Then, under the bill''s row lock: no step on a void bill [E2c] (r3); fills previous_stage (the latest stage-moving event''s, by record_seq) and new_stage from collections_dunning_stage — a resolved or written-off bill stays where it is unless the step''s decision is about this bill (r4) — refusing a caller''s that disagree [E2b]; stamps record_seq; z_dunning_move_stage moves the bill.';
REVOKE ALL ON FUNCTION public.enforce_dunning_event() FROM PUBLIC, tally_app, tally_core;

-- r2 (Fable S7): one mailing is one step.
CREATE UNIQUE INDEX dunning_events_one_per_communication ON public.dunning_events (communication_id) WHERE communication_id IS NOT NULL;

ALTER TABLE public.service_order_field_visits
    ADD COLUMN notice_left_communication_id uuid CONSTRAINT service_order_field_visits_notice_left_fkey REFERENCES public.communications(id),
    ADD COLUMN final_reading_id uuid CONSTRAINT service_order_field_visits_final_reading_fkey REFERENCES public.meter_readings(id);
COMMENT ON COLUMN public.service_order_field_visits.notice_left_communication_id IS
    'v5.4.2-34 (N2a, CI-070; Ryan 2026-12-21). The notice left at the premises at an executed disconnect: a door_hanger communication at the order''s location, sent on the visit''s UTC day. Required unless the utility''s setting disconnect_notice_left_required is false as of the arrival.';
COMMENT ON COLUMN public.service_order_field_visits.final_reading_id IS
    'v5.4.2-34 (N2b, CI-070, Kyle D9-1). The final read at an executed disconnect, of the order''s meter; required unless the visit has the supervisor''s no-evidence approval.';

ALTER TABLE public.tenants ADD CONSTRAINT tenants_disconnect_notice_left_check
    CHECK (NOT (settings ? 'disconnect_notice_left_required') OR jsonb_typeof(settings -> 'disconnect_notice_left_required') = 'boolean');
ALTER TABLE public.tenant_configuration_history ADD CONSTRAINT tenant_configuration_history_disconnect_notice_left_check
    CHECK (config_key <> 'settings.disconnect_notice_left_required' OR new_value IS NULL OR jsonb_typeof(new_value) IN ('boolean', 'null'));

CREATE OR REPLACE FUNCTION public.disconnect_notice_left_required_as_of(p_tenant uuid, p_at timestamp with time zone) RETURNS boolean
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_val jsonb;
BEGIN
    IF p_tenant IS NULL OR p_at IS NULL OR NOT pg_catalog.isfinite(p_at) THEN
        RAISE EXCEPTION USING
            MESSAGE = 'disconnect_notice_left_required_as_of: tenant and a finite instant are both given; never default to now (v5.4.2-34)',
            ERRCODE = 'null_value_not_allowed';
    END IF;
    SELECT h.new_value INTO v_val
      FROM public.tenant_configuration_history h
     WHERE h.tenant_id = p_tenant AND h.config_key = 'settings.disconnect_notice_left_required' AND h.effective_from <= p_at
     ORDER BY h.effective_from DESC, h.seq DESC
     LIMIT 1;
    IF v_val IS NULL OR jsonb_typeof(v_val) <> 'boolean' THEN
        RETURN true;
    END IF;
    RETURN (v_val #>> '{}')::boolean;
END;
$fn$;
COMMENT ON FUNCTION public.disconnect_notice_left_required_as_of(uuid, timestamp with time zone) IS
    'v5.4.2-34 (N2a; Ryan 2026-12-21). Whether the utility requires a notice left at an executed disconnect, as of the instant: its recorded setting (tenant_configuration_history, settings.disconnect_notice_left_required), true when never set or cleared. Raises on a missing or infinite instant.';
GRANT EXECUTE ON FUNCTION public.disconnect_notice_left_required_as_of(uuid, timestamp with time zone) TO tally_app, tally_core;

-- r2/r3 (Codex B1, Opus S1, Fable S2): the setting a disconnect is judged by
-- is never changed for a moment already past. Once the utility's load window
-- has closed, a history row for this key is written only by a change to
-- tenants.settings (the tenants trigger, at depth 2: who changes a utility's
-- settings is the tenants table's own rule, and the history always agrees with
-- the setting), and takes effect at the database clock when it is written,
-- not at its transaction's start. A visit share-locks its utility's tenants
-- row before reading the setting, so a change in flight is wholly before or
-- after it. Before go-live, history may be loaded with its own dates.
CREATE OR REPLACE FUNCTION public.enforce_notice_left_setting_forward() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    IF NEW.config_key = 'settings.disconnect_notice_left_required' AND NOT public.tenant_load_window_open(NEW.tenant_id) THEN
        IF pg_catalog.pg_trigger_depth() < 2 THEN
            RAISE EXCEPTION USING
                MESSAGE = 'tenant configuration: once go-live has passed, disconnect_notice_left_required''s history is written by a change to the utility''s settings (tenants.settings), not by hand [N2c] (v5.4.2-34; Ryan 2026-12-21)',
                ERRCODE = 'check_violation';
        END IF;
        NEW.effective_from := pg_catalog.clock_timestamp();
    ELSIF NEW.config_key = 'settings.disconnect_notice_left_required' AND NEW.effective_from > pg_catalog.clock_timestamp() THEN
        -- r4 (Opus S1, Fable S2): a load records the past; a change to come
        -- is made after go-live, through tenants.settings.
        RAISE EXCEPTION USING
            MESSAGE = format('tenant configuration: disconnect_notice_left_required''s history loaded before go-live records the past; effective %s is later than now [N2c] (v5.4.2-34)', NEW.effective_from),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_notice_left_setting_forward() IS
    'v5.4.2-34 (N2c, r2, r3). BEFORE INSERT on tenant_configuration_history: once the utility''s load window has closed, a row for settings.disconnect_notice_left_required is written only by the tenants trigger (a change to tenants.settings; a direct insert is refused) and takes effect at the database clock when written; before go-live, history may be loaded with its own past dates (r4: a date later than the clock is refused).';
REVOKE ALL ON FUNCTION public.enforce_notice_left_setting_forward() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER a_enforce_notice_left_setting_forward BEFORE INSERT ON public.tenant_configuration_history
    FOR EACH ROW EXECUTE FUNCTION public.enforce_notice_left_setting_forward();
ALTER TABLE public.tenant_configuration_history ENABLE ALWAYS TRIGGER a_enforce_notice_left_setting_forward;

CREATE OR REPLACE FUNCTION public.enforce_visit_notice_and_read() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_o public.service_orders%ROWTYPE;
    v_c public.communications%ROWTYPE;
    v_r public.meter_readings%ROWTYPE;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF NEW.notice_left_communication_id IS DISTINCT FROM OLD.notice_left_communication_id OR NEW.final_reading_id IS DISTINCT FROM OLD.final_reading_id THEN
            RAISE EXCEPTION USING MESSAGE = 'field visit: its notice left and final read are written once [N2a] (v5.4.2-34)', ERRCODE = 'check_violation';
        END IF;
        RETURN NEW;
    END IF;
    -- A row the table's own CHECK refuses (an execution naming an abort
    -- reason) meets that CHECK, not these rules.
    IF NEW.outcome = 'executed' AND NEW.abort_reason IS NOT NULL THEN
        RETURN NEW;
    END IF;
    SELECT * INTO v_o FROM public.service_orders o WHERE o.id = NEW.service_order_id;
    IF NEW.outcome <> 'executed' OR v_o.order_type IS DISTINCT FROM 'disconnect' THEN
        IF NEW.notice_left_communication_id IS NOT NULL OR NEW.final_reading_id IS NOT NULL THEN
            RAISE EXCEPTION USING MESSAGE = 'field visit: only an executed disconnect cites a notice left and a final read [N2a] (v5.4.2-34)', ERRCODE = 'check_violation';
        END IF;
        RETURN NEW;
    END IF;
    -- N2a the notice left.
    IF NEW.notice_left_communication_id IS NOT NULL THEN
        SELECT * INTO v_c FROM public.communications c WHERE c.id = NEW.notice_left_communication_id;
        IF v_c.tenant_id IS DISTINCT FROM NEW.tenant_id OR v_c.kind IS DISTINCT FROM 'door_hanger' OR v_c.location_id IS DISTINCT FROM v_o.location_id
           OR v_c.copies_communication_id IS NOT NULL
           OR (v_c.sent_at AT TIME ZONE 'UTC')::date IS DISTINCT FROM (NEW.arrived_at AT TIME ZONE 'UTC')::date THEN
            RAISE EXCEPTION USING
                MESSAGE = format('field visit: the notice left is a door hanger (not a copy) at the order''s premises (%s), left on the visit''s day [N2a] (v5.4.2-34, CI-070)', v_o.location_id),
                ERRCODE = 'check_violation';
        END IF;
    ELSE
        -- r3 (Opus S1, Fable S2): the utility's row is share-locked before the
        -- setting is read, so a setting change in flight (it updates that
        -- row) is waited for and is wholly before or after this visit.
        PERFORM 1 FROM public.tenants t WHERE t.id = NEW.tenant_id FOR SHARE;
        IF public.disconnect_notice_left_required_as_of(NEW.tenant_id, NEW.arrived_at) THEN
            RAISE EXCEPTION USING
                MESSAGE = 'field visit: an executed disconnect cites the notice left at the premises (the utility requires it: disconnect_notice_left_required) [N2a] (v5.4.2-34, CI-070; Ryan 2026-12-21)',
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    -- N2b the final read.
    IF NEW.final_reading_id IS NOT NULL THEN
        SELECT * INTO v_r FROM public.meter_readings r WHERE r.id = NEW.final_reading_id;
        -- r2 (Opus S3, Fable S6): the read taken at the disconnect: a final or
        -- turn-off read, standing (active), on the visit's UTC day.
        IF v_r.tenant_id IS DISTINCT FROM NEW.tenant_id
           -- r3 (Fable S1): coalesced, so an order naming no meter reads only
           -- a meter at its own location (a NULL here admitted any meter).
           OR NOT coalesce(v_r.meter_id = v_o.meter_id
                           OR (v_o.meter_id IS NULL AND EXISTS (SELECT 1 FROM public.meters m WHERE m.id = v_r.meter_id AND m.location_id = v_o.location_id)), false)
           OR v_r.reading_purpose NOT IN ('final_read', 'turn_off') OR v_r.status IS DISTINCT FROM 'active'
           OR v_r.reading_date IS DISTINCT FROM (NEW.arrived_at AT TIME ZONE 'UTC')::date THEN
            RAISE EXCEPTION USING
                MESSAGE = 'field visit: the final read is a final or turn-off read of the order''s meter, active, taken on the visit''s day [N2b] (v5.4.2-34, CI-070)',
                ERRCODE = 'check_violation';
        END IF;
    ELSIF NEW.no_evidence_approval_id IS NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = 'field visit: an executed disconnect cites its final read, or the supervisor''s no-evidence approval [N2b] (v5.4.2-34, CI-070, Kyle D9-1)',
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_visit_notice_and_read() IS
    'v5.4.2-34 (N2a, N2b, CI-070). BEFORE INSERT OR UPDATE on service_order_field_visits: an executed disconnect cites the door hanger (not a copy) left at the order''s premises on the visit''s UTC day (unless the utility''s setting, as of the arrival, does not require it) and its final read (final_read or turn_off, active, of the order''s meter, on the visit''s UTC day) unless the supervisor''s no-evidence approval; written once; no other visit cites either; a door hanger is cited by one visit (r2).';
CREATE TRIGGER b_enforce_visit_notice_and_read BEFORE INSERT OR UPDATE ON public.service_order_field_visits
    FOR EACH ROW EXECUTE FUNCTION public.enforce_visit_notice_and_read();
ALTER TABLE public.service_order_field_visits ENABLE ALWAYS TRIGGER b_enforce_visit_notice_and_read;
-- r2 (Fable S6): one door hanger, one visit.
CREATE UNIQUE INDEX service_order_field_visits_one_per_notice_left ON public.service_order_field_visits (notice_left_communication_id) WHERE notice_left_communication_id IS NOT NULL;

ALTER TABLE public.customer_program_enrollment_events ADD COLUMN notice_communication_id uuid
    CONSTRAINT customer_program_enrollment_events_notice_communication_fkey REFERENCES public.communications(id);
COMMENT ON COLUMN public.customer_program_enrollment_events.notice_communication_id IS
    'v5.4.2-34 (N3, -33 R3, Kyle R-07). The lapse notice a lapse cites: a lapse_notice communication to the enrollment''s customer. The database fills notice_sent_on (its UTC day) and notice_ref from it. Required for a protective calendar lapse once loads have closed.';

CREATE OR REPLACE FUNCTION public.fill_enrollment_event_notice() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_c public.communications%ROWTYPE;
BEGIN
    -- Fills only; it refuses nothing, so -33's guard (next by name) refuses
    -- first: an event with no session user reads nothing here (the row
    -- security functions need one) and -33 refuses it [S1c]. The cited
    -- communication is checked against the enrollment after -33's guard
    -- (require_enrollment_lapse_notice).
    -- r2 (Opus N3): a malformed session user reads nothing either.
    IF NEW.notice_communication_id IS NULL OR NULLIF(pg_catalog.current_setting('app.user_id', true), '') IS NULL
       OR NULLIF(pg_catalog.current_setting('app.user_id', true), '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
        RETURN NEW;
    END IF;
    SELECT * INTO v_c FROM public.communications c WHERE c.id = NEW.notice_communication_id;
    IF FOUND THEN
        NEW.notice_sent_on := (v_c.sent_at AT TIME ZONE 'UTC')::date;
        NEW.notice_ref := coalesce(NEW.notice_ref, 'communication ' || v_c.id::text);
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.fill_enrollment_event_notice() IS
    'v5.4.2-34 (N3). BEFORE INSERT on customer_program_enrollment_events, before -33''s guard (name order): the cited communication''s UTC day fills notice_sent_on and its id notice_ref (when none is given), which -33''s guard then checks. Refuses nothing: the communication is checked after -33''s guard (require_enrollment_lapse_notice).';
CREATE TRIGGER a0_fill_enrollment_event_notice BEFORE INSERT ON public.customer_program_enrollment_events
    FOR EACH ROW EXECUTE FUNCTION public.fill_enrollment_event_notice();
ALTER TABLE public.customer_program_enrollment_events ENABLE ALWAYS TRIGGER a0_fill_enrollment_event_notice;

CREATE OR REPLACE FUNCTION public.require_enrollment_lapse_notice() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_e    public.customer_program_enrollments%ROWTYPE;
    v_prot boolean;
    v_c    public.communications%ROWTYPE;
BEGIN
    SELECT * INTO v_e FROM public.customer_program_enrollments e WHERE e.id = NEW.enrollment_id;
    IF NEW.notice_communication_id IS NOT NULL THEN
        SELECT * INTO v_c FROM public.communications c WHERE c.id = NEW.notice_communication_id;
        IF NEW.to_status IS DISTINCT FROM 'expired' OR v_c.tenant_id IS DISTINCT FROM v_e.tenant_id OR v_c.customer_id IS DISTINCT FROM v_e.customer_id
           OR v_c.kind IS DISTINCT FROM 'lapse_notice' OR v_c.copies_communication_id IS NOT NULL
           OR NEW.notice_sent_on IS DISTINCT FROM (v_c.sent_at AT TIME ZONE 'UTC')::date
           -- r2 (Fable S7): the notice warns of this enrollment's lapse, so it
           -- is not older than the enrollment.
           OR (v_c.sent_at AT TIME ZONE 'UTC')::date < v_e.effective_start_date THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: a lapse cites a lapse notice sent to the enrollment''s customer (not a copy) on or after the enrollment''s start, and its notice day is that notice''s; no other move cites one [N3] (v5.4.2-34, Kyle R-07)', v_e.id),
                ERRCODE = 'check_violation';
        END IF;
        RETURN NEW;
    END IF;
    IF NEW.to_status IS DISTINCT FROM 'expired' OR NEW.is_load THEN
        RETURN NEW;
    END IF;
    SELECT t.is_disconnect_protective INTO v_prot FROM public.program_types t WHERE t.code = v_e.program_type;
    IF v_e.expiry_type = 'calendar' AND coalesce(v_prot, true) AND NOT public.tenant_load_window_open(v_e.tenant_id) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: a lapse cites its lapse notice (notice_communication_id); a reference and a date alone are for history loaded before go-live [N3] (v5.4.2-34, -33 R3)', v_e.id),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.require_enrollment_lapse_notice() IS
    'v5.4.2-34 (N3, -33 R3). BEFORE INSERT on customer_program_enrollment_events, after -33''s guard (name order, so -33''s own refusals come first): a cited communication is a lapse notice to the enrollment''s customer, not a copy, cited by a lapse whose notice day is its UTC day; once loads have closed, a protective calendar lapse that is not a load cites one.';
CREATE TRIGGER c_require_enrollment_lapse_notice BEFORE INSERT ON public.customer_program_enrollment_events
    FOR EACH ROW EXECUTE FUNCTION public.require_enrollment_lapse_notice();
ALTER TABLE public.customer_program_enrollment_events ENABLE ALWAYS TRIGGER c_require_enrollment_lapse_notice;
-- r2 (Fable S7): one lapse notice, one lapse.
CREATE UNIQUE INDEX customer_program_enrollment_events_one_per_notice ON public.customer_program_enrollment_events (notice_communication_id) WHERE notice_communication_id IS NOT NULL;

-- ----------------------------------------------------------------------------
-- 5. Format needs and consent (P1-P4)
-- ----------------------------------------------------------------------------
CREATE TABLE public.customer_format_needs (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id      uuid NOT NULL REFERENCES public.tenants(id),
    customer_id    uuid NOT NULL,
    need           text NOT NULL,
    action         text NOT NULL,
    effective_date date NOT NULL,
    reason         text NOT NULL,
    recorded_by    uuid NOT NULL REFERENCES public.users(id),
    recorded_at    timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT customer_format_needs_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES public.customers(id, tenant_id),
    CONSTRAINT customer_format_needs_need_check CHECK (need = ANY (ARRAY['large_print'::text, 'braille'::text, 'screen_reader'::text, 'paper_required'::text])),
    CONSTRAINT customer_format_needs_action_check CHECK (action = ANY (ARRAY['start'::text, 'end'::text])),
    CONSTRAINT customer_format_needs_reason_check CHECK (reason IS NOT NULL AND reason ~ '[[:alnum:]]')
);
CREATE INDEX customer_format_needs_customer_idx ON public.customer_format_needs (customer_id, need, effective_date);
COMMENT ON TABLE public.customer_format_needs IS
    'v5.4.2-34 (P1, K-06, CI-097). Add-only, dated: a customer''s accessible-format needs (large print, braille, screen reader, paper required despite an electronic election), each started and ended by a row, in date order. Read with customer_format_needs_on.';

CREATE OR REPLACE FUNCTION public.enforce_customer_format_need() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_last public.customer_format_needs%ROWTYPE;
BEGIN
    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('format need: recorded only under READ COMMITTED (this transaction is %s) (v5.4.2-34)', pg_catalog.current_setting('transaction_isolation')),
            ERRCODE = 'invalid_transaction_state';
    END IF;
    NEW.recorded_by := public.communication_recorder(NEW.tenant_id, 'format need');
    NEW.recorded_at := pg_catalog.now();
    PERFORM 1 FROM public.customers k WHERE k.id = NEW.customer_id FOR NO KEY UPDATE;
    SELECT * INTO v_last FROM public.customer_format_needs f
     WHERE f.customer_id = NEW.customer_id AND f.need = NEW.need
     ORDER BY f.effective_date DESC, f.recorded_at DESC, f.id DESC LIMIT 1;
    IF (NEW.action = 'start' AND v_last.action = 'start')
       OR (NEW.action = 'end' AND v_last.action IS DISTINCT FROM 'start')
       OR (v_last.id IS NOT NULL AND NEW.effective_date <= v_last.effective_date) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('format need: %s %s on %s: a need starts when not in effect and ends when in effect, after its last change (%s %s) [P1] (v5.4.2-34)',
                             NEW.action, NEW.need, NEW.effective_date, coalesce(v_last.action, 'none'), coalesce(v_last.effective_date::text, '-')),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_customer_format_need() IS
    'v5.4.2-34 (P1). BEFORE INSERT on customer_format_needs: stamps the recorder and time; under the customer''s row lock, a need starts only when not in effect and ends only when in effect, dated after its last change.';
CREATE TRIGGER a_enforce_customer_format_need BEFORE INSERT ON public.customer_format_needs
    FOR EACH ROW EXECUTE FUNCTION public.enforce_customer_format_need();
ALTER TABLE public.customer_format_needs ENABLE ALWAYS TRIGGER a_enforce_customer_format_need;
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON public.customer_format_needs
    FOR EACH ROW EXECUTE FUNCTION public.enforce_append_only();
ALTER TABLE public.customer_format_needs ENABLE ALWAYS TRIGGER append_only;
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.customer_format_needs FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.customer_format_needs ENABLE ALWAYS TRIGGER no_truncate;

CREATE OR REPLACE FUNCTION public.customer_format_needs_on(p_customer uuid, p_on date) RETURNS text[]
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT coalesce(array_agg(x.need ORDER BY x.need), '{}'::text[])
      FROM (SELECT DISTINCT ON (f.need) f.need, f.action
              FROM public.customer_format_needs f
             WHERE f.customer_id = p_customer AND f.effective_date <= p_on
             ORDER BY f.need, f.effective_date DESC, f.recorded_at DESC, f.id DESC) x
     WHERE x.action = 'start'
$fn$;
COMMENT ON FUNCTION public.customer_format_needs_on(uuid, date) IS
    'v5.4.2-34 (P1). The customer''s format needs in effect on the day: each need whose latest change on or before the day is a start (an end takes effect on its date). Sorted; empty when none.';
GRANT EXECUTE ON FUNCTION public.customer_format_needs_on(uuid, date) TO tally_app, tally_core;

CREATE TABLE public.customer_delivery_consents (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id    uuid NOT NULL REFERENCES public.tenants(id),
    customer_id  uuid NOT NULL,
    action       text NOT NULL,
    channel      text NOT NULL,
    scope        text NOT NULL,
    granted_via  text,
    withdraws_id uuid REFERENCES public.customer_delivery_consents(id),
    recorded_by  uuid NOT NULL REFERENCES public.users(id),
    recorded_at  timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT customer_delivery_consents_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES public.customers(id, tenant_id),
    CONSTRAINT customer_delivery_consents_action_check CHECK (action = ANY (ARRAY['grant'::text, 'withdraw'::text])),
    CONSTRAINT customer_delivery_consents_channel_check CHECK (channel = ANY (ARRAY['email'::text, 'text_message'::text, 'portal'::text])),
    CONSTRAINT customer_delivery_consents_scope_check CHECK (scope = ANY (ARRAY['bills'::text, 'notices'::text, 'all'::text])),
    CONSTRAINT customer_delivery_consents_via_check CHECK (
        (action = 'grant' AND granted_via IS NOT NULL AND granted_via = ANY (ARRAY['portal'::text, 'email_confirmed'::text]) AND withdraws_id IS NULL)
        OR (action = 'withdraw' AND granted_via IS NULL AND withdraws_id IS NOT NULL))
);
CREATE UNIQUE INDEX customer_delivery_consents_one_withdrawal ON public.customer_delivery_consents (withdraws_id) WHERE withdraws_id IS NOT NULL;
CREATE INDEX customer_delivery_consents_customer_idx ON public.customer_delivery_consents (customer_id, channel);
COMMENT ON TABLE public.customer_delivery_consents IS
    'v5.4.2-34 (P2, Kyle R-3/R-6). Add-only: a grant of electronic delivery (channel, scope bills, notices or all, given on the portal or by a confirmed email) or the withdrawal of one. Whether bills and notices need separate grants is Kyle''s (R1): the scope holds either answer. Read with customer_consent_live.';

CREATE OR REPLACE FUNCTION public.customer_consent_live(p_customer uuid, p_channel text, p_scope text, p_at timestamp with time zone) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT EXISTS (
        SELECT 1 FROM public.customer_delivery_consents g
         WHERE g.customer_id = p_customer AND g.action = 'grant' AND g.channel = p_channel
           AND (g.scope = p_scope OR g.scope = 'all') AND g.recorded_at <= p_at
           AND NOT EXISTS (SELECT 1 FROM public.customer_delivery_consents w
                            WHERE w.withdraws_id = g.id AND w.recorded_at <= p_at))
$fn$;
COMMENT ON FUNCTION public.customer_consent_live(uuid, text, text, timestamp with time zone) IS
    'v5.4.2-34 (P2). Whether the customer had, at the instant, a grant of the channel covering the scope (its own or ''all'') not yet withdrawn.';
GRANT EXECUTE ON FUNCTION public.customer_consent_live(uuid, text, text, timestamp with time zone) TO tally_app, tally_core;

-- r2 (Opus B1, Fable B1, Codex B4): the guards ask what is committed now, not
-- what was recorded by the caller's transaction start: a grant is live when no
-- withdrawal names it. customer_consent_live (as of an instant) is for history.
CREATE OR REPLACE FUNCTION public.customer_consent_live_now(p_customer uuid, p_channel text, p_scope text) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT EXISTS (
        SELECT 1 FROM public.customer_delivery_consents g
         WHERE g.customer_id = p_customer AND g.action = 'grant' AND g.channel = p_channel
           AND (g.scope = p_scope OR g.scope = 'all')
           AND NOT EXISTS (SELECT 1 FROM public.customer_delivery_consents w WHERE w.withdraws_id = g.id))
$fn$;
COMMENT ON FUNCTION public.customer_consent_live_now(uuid, text, text) IS
    'v5.4.2-34 (P2, P3; r2). Whether the customer has a grant of the channel covering the scope (its own or ''all'') that no withdrawal names, in what the statement sees. The guards read it after the customer''s row lock, under READ COMMITTED.';
GRANT EXECUTE ON FUNCTION public.customer_consent_live_now(uuid, text, text) TO tally_app, tally_core;

CREATE OR REPLACE FUNCTION public.enforce_delivery_consent() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_g public.customer_delivery_consents%ROWTYPE;
BEGIN
    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('delivery consent: recorded only under READ COMMITTED (this transaction is %s) (v5.4.2-34)', pg_catalog.current_setting('transaction_isolation')),
            ERRCODE = 'invalid_transaction_state';
    END IF;
    NEW.recorded_by := public.communication_recorder(NEW.tenant_id, 'delivery consent');
    -- r2: the moment it is recorded, so history read as of an instant agrees
    -- with the order the rows were written in.
    NEW.recorded_at := pg_catalog.clock_timestamp();
    PERFORM 1 FROM public.customers k WHERE k.id = NEW.customer_id FOR NO KEY UPDATE;
    -- r2 (Ryan 2026-12-22): no second live grant of the same channel and scope.
    IF NEW.action = 'grant' AND EXISTS (SELECT 1 FROM public.customer_delivery_consents g
                                         WHERE g.customer_id = NEW.customer_id AND g.action = 'grant' AND g.channel = NEW.channel AND g.scope = NEW.scope
                                           AND NOT EXISTS (SELECT 1 FROM public.customer_delivery_consents w WHERE w.withdraws_id = g.id)) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('delivery consent: the customer already has a live %s grant for %s; a second is not recorded [P2] (v5.4.2-34; Ryan 2026-12-22)', NEW.channel, NEW.scope),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.action = 'withdraw' THEN
        SELECT * INTO v_g FROM public.customer_delivery_consents g WHERE g.id = NEW.withdraws_id;
        IF v_g.action IS DISTINCT FROM 'grant' OR v_g.customer_id IS DISTINCT FROM NEW.customer_id OR v_g.tenant_id IS DISTINCT FROM NEW.tenant_id
           OR v_g.channel IS DISTINCT FROM NEW.channel OR v_g.scope IS DISTINCT FROM NEW.scope
           OR EXISTS (SELECT 1 FROM public.customer_delivery_consents w WHERE w.withdraws_id = v_g.id) THEN
            RAISE EXCEPTION USING
                MESSAGE = 'delivery consent: a withdrawal names a live grant of the same customer, channel and scope [P2] (v5.4.2-34, Kyle R-6)',
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_delivery_consent() IS
    'v5.4.2-34 (P2). BEFORE INSERT on customer_delivery_consents: stamps the recorder and time; under the customer''s row lock, a withdrawal names a live grant of the same customer, channel and scope, and a grant is not a second live grant of the same channel and scope (r2; Ryan 2026-12-22). recorded_at is clock_timestamp() (r2).';
CREATE TRIGGER a_enforce_delivery_consent BEFORE INSERT ON public.customer_delivery_consents
    FOR EACH ROW EXECUTE FUNCTION public.enforce_delivery_consent();
ALTER TABLE public.customer_delivery_consents ENABLE ALWAYS TRIGGER a_enforce_delivery_consent;
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON public.customer_delivery_consents
    FOR EACH ROW EXECUTE FUNCTION public.enforce_append_only();
ALTER TABLE public.customer_delivery_consents ENABLE ALWAYS TRIGGER append_only;
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.customer_delivery_consents FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.customer_delivery_consents ENABLE ALWAYS TRIGGER no_truncate;

-- P3 electing electronic delivery; a withdrawal forces mail.
CREATE OR REPLACE FUNCTION public.delivery_method_channel(p_method text) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT CASE p_method WHEN 'email' THEN 'email' WHEN 'both' THEN 'email' WHEN 'portal_only' THEN 'portal' END
$fn$;
COMMENT ON FUNCTION public.delivery_method_channel(text) IS
    'v5.4.2-34 (P3). The electronic channel a billing_delivery_method needs consent for (email, both -> email; portal_only -> portal); NULL for mail.';

CREATE OR REPLACE FUNCTION public.enforce_delivery_election() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_channel text := public.delivery_method_channel(NEW.billing_delivery_method);
BEGIN
    IF v_channel IS NULL OR (TG_OP = 'UPDATE' AND NEW.billing_delivery_method IS NOT DISTINCT FROM OLD.billing_delivery_method) THEN
        RETURN NEW;
    END IF;
    -- r2 (Fable B1 route 3): an electronic election reads the consents, so it
    -- runs under READ COMMITTED (other writers of customers are not refused).
    IF pg_catalog.current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('customer %s: an electronic election is recorded only under READ COMMITTED (this transaction is %s) [P3] (v5.4.2-34)', NEW.id, pg_catalog.current_setting('transaction_isolation')),
            ERRCODE = 'invalid_transaction_state';
    END IF;
    -- r2 (Kyle coda R-3: existing rows are grandfathered, not force-migrated):
    -- before go-live an election from the old system is loaded as it stood,
    -- with no grant invented; customers_electronic_without_consent lists them.
    IF public.tenant_load_window_open(NEW.tenant_id) THEN
        RETURN NEW;
    END IF;
    -- The customer's row is held by this statement; the read sees every
    -- consent committed before it (r2: committed now, not as of the
    -- transaction's start).
    IF TG_OP = 'INSERT' OR NOT public.customer_consent_live_now(NEW.id, v_channel, 'bills') THEN
        RAISE EXCEPTION USING
            MESSAGE = format('customer %s: electronic bill delivery (%s) is elected only with a live %s grant for bills; record the grant first [P3] (v5.4.2-34, Kyle R-6)',
                             NEW.id, NEW.billing_delivery_method, v_channel),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_delivery_election() IS
    'v5.4.2-34 (P3, Kyle R-3/R-6; r2). BEFORE INSERT OR UPDATE OF billing_delivery_method on customers: an electronic election (email, both, portal_only) runs under READ COMMITTED and, once go-live has passed, needs a live grant of its channel for bills that no withdrawal names (a new customer starts on mail); before go-live an election is loaded as it stood (grandfathered, Kyle coda R-3).';
CREATE TRIGGER a_enforce_delivery_election BEFORE INSERT OR UPDATE OF billing_delivery_method ON public.customers
    FOR EACH ROW EXECUTE FUNCTION public.enforce_delivery_election();
ALTER TABLE public.customers ENABLE ALWAYS TRIGGER a_enforce_delivery_election;
ALTER TABLE public.customers ALTER COLUMN billing_delivery_method SET DEFAULT 'mail'::text;

CREATE OR REPLACE FUNCTION public.consent_withdrawal_forces_mail() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    IF NEW.action = 'withdraw' AND NEW.scope IN ('bills', 'all') THEN
        UPDATE public.customers k SET billing_delivery_method = 'mail'
         WHERE k.id = NEW.customer_id
           AND public.delivery_method_channel(k.billing_delivery_method) = NEW.channel
           AND NOT public.customer_consent_live_now(k.id, NEW.channel, 'bills');
    END IF;
    RETURN NULL;
END;
$fn$;
COMMENT ON FUNCTION public.consent_withdrawal_forces_mail() IS
    'v5.4.2-34 (P3, Kyle R-6). AFTER INSERT on customer_delivery_consents: a withdrawal covering bills moves an election that needed that channel to mail when no other live grant covers it (a withdrawal always succeeds).';
CREATE TRIGGER z_consent_withdrawal_forces_mail AFTER INSERT ON public.customer_delivery_consents
    FOR EACH ROW EXECUTE FUNCTION public.consent_withdrawal_forces_mail();
ALTER TABLE public.customer_delivery_consents ENABLE ALWAYS TRIGGER z_consent_withdrawal_forces_mail;

-- r2 (Kyle coda R-3/R-6): the grandfathered group, for the consent campaign.
CREATE OR REPLACE FUNCTION public.customers_electronic_without_consent(p_tenant uuid)
    RETURNS TABLE (customer_id uuid, billing_delivery_method text)
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    SELECT k.id, k.billing_delivery_method
      FROM public.customers k
     WHERE k.tenant_id = p_tenant AND public.delivery_method_channel(k.billing_delivery_method) IS NOT NULL
       AND NOT public.customer_consent_live_now(k.id, public.delivery_method_channel(k.billing_delivery_method), 'bills')
     ORDER BY k.id
$fn$;
COMMENT ON FUNCTION public.customers_electronic_without_consent(uuid) IS
    'v5.4.2-34 (P3, r2; Kyle coda R-3/R-6). Customers of the utility on electronic bill delivery with no live grant for it: those loaded before go-live and those on email before -34 (grandfathered, not force-migrated). Remediated by a portal or email-confirmed grant.';
GRANT EXECUTE ON FUNCTION public.customers_electronic_without_consent(uuid) TO tally_app, tally_core;

-- P4 preferred_language joins the dated attribute history.
ALTER TABLE public.customer_attribute_history DROP CONSTRAINT customer_attribute_history_attribute_check;
ALTER TABLE public.customer_attribute_history ADD CONSTRAINT customer_attribute_history_attribute_check CHECK ((attribute = ANY (ARRAY['billing_delivery_method'::text, 'billing_hold'::text, 'consolidate_invoices'::text, 'do_not_disconnect'::text, 'landlord_responsible'::text, 'customer_type'::text, 'autopay_enabled'::text, 'deposit_status'::text, 'is_state_agency'::text, 'state_agency_basis'::text, 'preferred_language'::text])));
CREATE OR REPLACE FUNCTION public.log_customer_attribute_changes()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO public.customer_attribute_history (tenant_id, customer_id, attribute, old_value, new_value, effective_at, source)
        SELECT NEW.tenant_id, NEW.id, a.attribute, NULL,
               CASE a.attribute
                   WHEN 'billing_delivery_method' THEN NEW.billing_delivery_method
                   WHEN 'billing_hold' THEN NEW.billing_hold::text
                   WHEN 'consolidate_invoices' THEN NEW.consolidate_invoices::text
                   WHEN 'do_not_disconnect' THEN NEW.do_not_disconnect::text
                   WHEN 'landlord_responsible' THEN NEW.landlord_responsible::text
                   WHEN 'customer_type' THEN NEW.customer_type
                   WHEN 'deposit_status' THEN NEW.deposit_status
                   WHEN 'autopay_enabled' THEN 'false'
                   WHEN 'is_state_agency' THEN NEW.is_state_agency::text
                   WHEN 'state_agency_basis' THEN NEW.state_agency_basis
                   WHEN 'preferred_language' THEN NEW.preferred_language
               END,
               NEW.status_changed_at, 'initial'
          FROM (SELECT unnest(ARRAY['billing_delivery_method', 'billing_hold', 'consolidate_invoices', 'do_not_disconnect', 'landlord_responsible', 'customer_type', 'deposit_status', 'autopay_enabled', 'is_state_agency', 'state_agency_basis', 'preferred_language']) AS attribute) a;
        RETURN NULL;
    END IF;
    IF OLD.billing_delivery_method IS DISTINCT FROM NEW.billing_delivery_method THEN
        INSERT INTO public.customer_attribute_history (tenant_id, customer_id, attribute, old_value, new_value, effective_at) VALUES (NEW.tenant_id, NEW.id, 'billing_delivery_method', OLD.billing_delivery_method, NEW.billing_delivery_method, clock_timestamp());
    END IF;
    IF OLD.billing_hold IS DISTINCT FROM NEW.billing_hold THEN
        INSERT INTO public.customer_attribute_history (tenant_id, customer_id, attribute, old_value, new_value, effective_at, changed_by) VALUES (NEW.tenant_id, NEW.id, 'billing_hold', OLD.billing_hold::text, NEW.billing_hold::text, clock_timestamp(), NEW.billing_hold_set_by);
    END IF;
    IF OLD.consolidate_invoices IS DISTINCT FROM NEW.consolidate_invoices THEN
        INSERT INTO public.customer_attribute_history (tenant_id, customer_id, attribute, old_value, new_value, effective_at) VALUES (NEW.tenant_id, NEW.id, 'consolidate_invoices', OLD.consolidate_invoices::text, NEW.consolidate_invoices::text, clock_timestamp());
    END IF;
    IF OLD.do_not_disconnect IS DISTINCT FROM NEW.do_not_disconnect THEN
        INSERT INTO public.customer_attribute_history (tenant_id, customer_id, attribute, old_value, new_value, effective_at) VALUES (NEW.tenant_id, NEW.id, 'do_not_disconnect', OLD.do_not_disconnect::text, NEW.do_not_disconnect::text, clock_timestamp());
    END IF;
    IF OLD.landlord_responsible IS DISTINCT FROM NEW.landlord_responsible THEN
        INSERT INTO public.customer_attribute_history (tenant_id, customer_id, attribute, old_value, new_value, effective_at) VALUES (NEW.tenant_id, NEW.id, 'landlord_responsible', OLD.landlord_responsible::text, NEW.landlord_responsible::text, clock_timestamp());
    END IF;
    IF OLD.customer_type IS DISTINCT FROM NEW.customer_type THEN
        INSERT INTO public.customer_attribute_history (tenant_id, customer_id, attribute, old_value, new_value, effective_at) VALUES (NEW.tenant_id, NEW.id, 'customer_type', OLD.customer_type, NEW.customer_type, clock_timestamp());
    END IF;
    IF OLD.deposit_status IS DISTINCT FROM NEW.deposit_status THEN
        INSERT INTO public.customer_attribute_history (tenant_id, customer_id, attribute, old_value, new_value, effective_at, source) VALUES (NEW.tenant_id, NEW.id, 'deposit_status', OLD.deposit_status, NEW.deposit_status, clock_timestamp(), 'system');
    END IF;
    IF OLD.is_state_agency IS DISTINCT FROM NEW.is_state_agency THEN
        INSERT INTO public.customer_attribute_history (tenant_id, customer_id, attribute, old_value, new_value, effective_at) VALUES (NEW.tenant_id, NEW.id, 'is_state_agency', OLD.is_state_agency::text, NEW.is_state_agency::text, clock_timestamp());
    END IF;
    IF OLD.state_agency_basis IS DISTINCT FROM NEW.state_agency_basis THEN
        INSERT INTO public.customer_attribute_history (tenant_id, customer_id, attribute, old_value, new_value, effective_at) VALUES (NEW.tenant_id, NEW.id, 'state_agency_basis', OLD.state_agency_basis, NEW.state_agency_basis, clock_timestamp());
    END IF;
    IF OLD.preferred_language IS DISTINCT FROM NEW.preferred_language THEN
        INSERT INTO public.customer_attribute_history (tenant_id, customer_id, attribute, old_value, new_value, effective_at) VALUES (NEW.tenant_id, NEW.id, 'preferred_language', OLD.preferred_language, NEW.preferred_language, clock_timestamp());
    END IF;
    RETURN NULL;
END;
$function$;
COMMENT ON FUNCTION public.log_customer_attribute_changes() IS
    'CI-121 (v5.4.2-06, re-issued v5.4.2-07 for is_state_agency, v5.4.2-30 for state_agency_basis and v5.4.2-34 for preferred_language, P4): writes customer_attribute_history — the initial value of every tracked attribute at INSERT (effective_at = status_changed_at, source initial) and one row per changed attribute at UPDATE (effective_at = clock_timestamp()). Eleven attributes.';
-- ----------------------------------------------------------------------------
-- 6. Row security, grants
-- ----------------------------------------------------------------------------
ALTER TABLE public.notice_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notice_templates FORCE ROW LEVEL SECURITY;
ALTER TABLE public.notice_template_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notice_template_versions FORCE ROW LEVEL SECURITY;
ALTER TABLE public.notice_template_variants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notice_template_variants FORCE ROW LEVEL SECURITY;
ALTER TABLE public.communications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.communications FORCE ROW LEVEL SECURITY;
ALTER TABLE public.communication_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.communication_events FORCE ROW LEVEL SECURITY;
ALTER TABLE public.customer_format_needs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customer_format_needs FORCE ROW LEVEL SECURITY;
ALTER TABLE public.customer_delivery_consents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customer_delivery_consents FORCE ROW LEVEL SECURITY;
CREATE POLICY tenant_isolation ON public.notice_templates USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())));
CREATE POLICY tenant_isolation ON public.notice_template_versions USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())));
CREATE POLICY tenant_isolation ON public.notice_template_variants USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())));
CREATE POLICY tenant_isolation ON public.communications USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())));
CREATE POLICY tenant_isolation ON public.communication_events USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())));
CREATE POLICY tenant_isolation ON public.customer_format_needs USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())));
CREATE POLICY tenant_isolation ON public.customer_delivery_consents USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())));

REVOKE ALL ON public.notice_templates, public.notice_template_versions, public.notice_template_variants, public.communications,
              public.communication_events, public.customer_format_needs, public.customer_delivery_consents FROM PUBLIC, tally_app, tally_core;
GRANT SELECT, INSERT, UPDATE ON public.notice_templates, public.notice_template_versions, public.notice_template_variants TO tally_app;
GRANT SELECT, INSERT ON public.communications, public.communication_events, public.customer_format_needs, public.customer_delivery_consents TO tally_app;
GRANT SELECT ON public.notice_templates, public.notice_template_versions, public.notice_template_variants, public.communications,
               public.communication_events, public.customer_format_needs, public.customer_delivery_consents TO tally_core;

REVOKE ALL ON FUNCTION public.communication_recorder(uuid, text), public.tenant_load_window_open(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.communication_recorder(uuid, text), public.tenant_load_window_open(uuid) TO tally_app, tally_core;

-- ----------------------------------------------------------------------------
-- 7. Existing sent bills (M): one stated-approximate sending each.
--    r2 (Opus N5, Fable N8): a sent bill with half an image pair is refused
--    by name, not skipped. r3 (Codex S1): a bill whose delivery history one
--    loaded sending cannot represent is refused by name too. Nothing is live;
--    tally has no bills.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.backfill_bill_sendings() RETURNS integer
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_list text;
    v_n    integer;
BEGIN
    SELECT string_agg(i.invoice_number, ', ' ORDER BY i.invoice_number) INTO v_list
      FROM public.invoices i
     WHERE ((i.sent_at IS NOT NULL AND (i.pdf_url IS NULL) <> (i.pdf_sha256 IS NULL)) OR (i.status = 'sent' AND i.sent_at IS NULL))
       AND NOT EXISTS (SELECT 1 FROM public.communications c WHERE c.invoice_id = i.id AND c.kind = 'bill');
    IF v_list IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('v5.4.2-34: sent bill(s) with an image reference but no hash, or a hash but no reference, cannot be backfilled as sent (or are sent with no sent_at): %s', v_list),
            ERRCODE = 'check_violation';
    END IF;
    -- r3 (Codex S1): one loaded sending stands for a bill's sending before
    -- -34; delivery history it cannot represent (more attempts, a failure, a
    -- confirmation) is refused by name, not approximated.
    SELECT string_agg(i.invoice_number, ', ' ORDER BY i.invoice_number) INTO v_list
      FROM public.invoices i
     WHERE (coalesce(i.delivery_attempts, 0) > (i.sent_at IS NOT NULL)::int
            OR i.delivery_failed_reason IS NOT NULL OR i.delivery_confirmed_at IS NOT NULL)
       AND NOT EXISTS (SELECT 1 FROM public.communications c WHERE c.invoice_id = i.id AND c.kind = 'bill');
    IF v_list IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('v5.4.2-34: bill(s) whose delivery history one loaded sending cannot represent (attempts beyond one, a failure or a confirmation): %s; a data migration records their history', v_list),
            ERRCODE = 'check_violation';
    END IF;
    -- r4 (Codex S1, Fable S4): only bills with no bill sending on record, so
    -- a second call records nothing; the projection runs, so a sent bill's
    -- attempts become its one sending (0 before -34, the column's default,
    -- or 1).
    ALTER TABLE public.communications DISABLE TRIGGER a_enforce_communication;
    INSERT INTO public.communications (tenant_id, customer_id, kind, channel, invoice_id, language, format, address_used,
                                       content_ref, content_sha256, sent_at, is_load, recorded_by)
    SELECT i.tenant_id, i.customer_id, 'bill',
           CASE i.delivery_method WHEN 'email' THEN 'email' WHEN 'text_message' THEN 'text_message' WHEN 'portal_only' THEN 'portal' ELSE 'mail' END,
           i.id, coalesce(k.preferred_language, 'en'), 'standard', 'loaded at v5.4.2-34: address not recorded',
           i.pdf_url, i.pdf_sha256, i.sent_at, true, NULL
      FROM public.invoices i JOIN public.customers k ON k.id = i.customer_id
     WHERE i.sent_at IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM public.communications c WHERE c.invoice_id = i.id AND c.kind = 'bill');
    GET DIAGNOSTICS v_n = ROW_COUNT;
    ALTER TABLE public.communications ENABLE ALWAYS TRIGGER a_enforce_communication;
    RETURN v_n;
END;
$fn$;
COMMENT ON FUNCTION public.backfill_bill_sendings() IS
    'v5.4.2-34 (M, r3). Run once by the patch, as the owner: refuses by name a sent bill with half an image pair, a bill marked sent with no sent_at, and a bill whose delivery history one loaded sending cannot represent; then records one stated-approximate loaded sending per sent bill with none on record (r4: a second call records nothing), projected onto the bill (its attempts become 1; r6: a void bill keeps its columns, sealed, and a pending bill with a send date and an open delivery-blocking exception stops the patch at -05''s gate, which names it: R20). Returns the count. Owner only.';
REVOKE ALL ON FUNCTION public.backfill_bill_sendings() FROM PUBLIC, tally_app, tally_core;
DO $$ BEGIN PERFORM public.backfill_bill_sendings(); END $$;

-- ----------------------------------------------------------------------------
-- 8. Invariants: -34's own; -26's and -33's carried forward with their lists
--    refilled (-34 adds triggers and columns on tables they pin). Filled by
--    tests/v5.4.2-34/fill-manifest.py; only the lists differ from tu.sql.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.assert_communication_guard_invariants() RETURNS void
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_bad text;
    c_triggers CONSTANT text[] := ARRAY[
        -- @@TRIGGERS@@
        'CREATE TRIGGER a0_fill_enrollment_event_notice BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION fill_enrollment_event_notice() | A',
        'CREATE TRIGGER a_enforce_bill_message_frozen BEFORE INSERT OR UPDATE ON public.bill_messages FOR EACH ROW EXECUTE FUNCTION enforce_bill_message_frozen() | A',
        'CREATE TRIGGER a_enforce_communication BEFORE INSERT ON public.communications FOR EACH ROW EXECUTE FUNCTION enforce_communication() | A',
        'CREATE TRIGGER a_enforce_communication_event BEFORE INSERT ON public.communication_events FOR EACH ROW EXECUTE FUNCTION enforce_communication_event() | A',
        'CREATE TRIGGER a_enforce_customer_format_need BEFORE INSERT ON public.customer_format_needs FOR EACH ROW EXECUTE FUNCTION enforce_customer_format_need() | A',
        'CREATE TRIGGER a_enforce_delivery_consent BEFORE INSERT ON public.customer_delivery_consents FOR EACH ROW EXECUTE FUNCTION enforce_delivery_consent() | A',
        'CREATE TRIGGER a_enforce_delivery_election BEFORE INSERT OR UPDATE OF billing_delivery_method ON public.customers FOR EACH ROW EXECUTE FUNCTION enforce_delivery_election() | A',
        'CREATE TRIGGER a_enforce_invoice_sending_record BEFORE INSERT OR UPDATE ON public.invoices FOR EACH ROW EXECUTE FUNCTION enforce_invoice_sending_record() | A',
        'CREATE TRIGGER a_enforce_notice_left_setting_forward BEFORE INSERT ON public.tenant_configuration_history FOR EACH ROW EXECUTE FUNCTION enforce_notice_left_setting_forward() | A',
        'CREATE TRIGGER a_enforce_notice_template BEFORE INSERT OR UPDATE ON public.notice_templates FOR EACH ROW EXECUTE FUNCTION enforce_notice_template() | A',
        'CREATE TRIGGER a_enforce_notice_template_variant BEFORE INSERT OR UPDATE ON public.notice_template_variants FOR EACH ROW EXECUTE FUNCTION enforce_notice_template_variant() | A',
        'CREATE TRIGGER a_enforce_notice_template_version BEFORE INSERT OR UPDATE ON public.notice_template_versions FOR EACH ROW EXECUTE FUNCTION enforce_notice_template_version() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.communication_events FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.communications FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.customer_delivery_consents FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.customer_format_needs FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER b_enforce_dunning_communication BEFORE INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_dunning_communication() | A',
        'CREATE TRIGGER b_enforce_visit_notice_and_read BEFORE INSERT OR UPDATE ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION enforce_visit_notice_and_read() | A',
        'CREATE TRIGGER c_enforce_decision_after_notices BEFORE INSERT ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION enforce_decision_after_notices() | A',
        'CREATE TRIGGER c_require_enrollment_lapse_notice BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION require_enrollment_lapse_notice() | A',
        'CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.notice_templates FOR EACH ROW EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.notice_template_variants FOR EACH ROW EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.notice_template_versions FOR EACH ROW EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.communication_events FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.communications FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.customer_delivery_consents FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.customer_format_needs FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.notice_templates FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.notice_template_variants FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.notice_template_versions FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER z_consent_withdrawal_forces_mail AFTER INSERT ON public.customer_delivery_consents FOR EACH ROW EXECUTE FUNCTION consent_withdrawal_forces_mail() | A',
        'CREATE TRIGGER z_log_customer_attribute_changes AFTER INSERT OR UPDATE ON public.customers FOR EACH ROW EXECUTE FUNCTION log_customer_attribute_changes() | A',
        'CREATE TRIGGER z_project_bill_sending AFTER INSERT ON public.communication_events FOR EACH ROW EXECUTE FUNCTION communication_project_bill() | A',
        'CREATE TRIGGER z_project_bill_sending AFTER INSERT ON public.communications FOR EACH ROW EXECUTE FUNCTION communication_project_bill() | A'
    ]::text[];
    c_constraints CONSTANT text[] := ARRAY[
        -- @@CONSTRAINTS@@
        'communication_events communication_events_communication_fkey FOREIGN KEY (communication_id, tenant_id) REFERENCES communications(id, tenant_id)',
        'communication_events communication_events_outcome_check CHECK ((outcome = ANY (ARRAY[''vendor_accepted''::text, ''delivered''::text, ''bounced''::text, ''returned''::text])))',
        'communication_events communication_events_pkey PRIMARY KEY (id)',
        'communication_events communication_events_reason_check CHECK ((((outcome <> ''returned''::text) OR ((reason IS NOT NULL) AND (reason = ANY (ARRAY[''undeliverable''::text, ''refused''::text, ''deceased''::text, ''moved''::text, ''other''::text])))) AND ((reason IS NULL) OR (reason ~ ''[[:alnum:]]''::text))))',
        'communication_events communication_events_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES users(id)',
        'communication_events communication_events_source_check CHECK (((source IS NOT NULL) AND (source ~ ''[[:alnum:]]''::text)))',
        'communication_events communication_events_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'communications communications_address_check CHECK (((address_used IS NOT NULL) AND (address_used ~ ''[[:alnum:]]''::text)))',
        'communications communications_channel_check CHECK ((channel = ANY (ARRAY[''mail''::text, ''certified_mail''::text, ''hand_delivery''::text, ''door_hanger''::text, ''email''::text, ''text_message''::text, ''portal''::text])))',
        'communications communications_content_check CHECK ((((content_ref IS NOT NULL) AND (content_ref ~ ''[[:alnum:]]''::text) AND (content_sha256 IS NOT NULL) AND (content_sha256 ~ ''^[0-9a-f]{64}$''::text)) OR (is_load AND (content_ref IS NULL) AND (content_sha256 IS NULL))))',
        'communications communications_copies_communication_id_fkey FOREIGN KEY (copies_communication_id) REFERENCES communications(id)',
        'communications communications_copy_check CHECK (((copies_communication_id IS NULL) OR (recipient_contact_id IS NOT NULL)))',
        'communications communications_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES customers(id, tenant_id)',
        'communications communications_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)',
        'communications communications_dispute_id_fkey FOREIGN KEY (dispute_id) REFERENCES disputes(id)',
        'communications communications_format_check CHECK ((format = ANY (ARRAY[''standard''::text, ''large_print''::text, ''braille''::text, ''screen_reader''::text])))',
        'communications communications_id_tenant_key UNIQUE (id, tenant_id)',
        'communications communications_invoice_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES invoices(id, tenant_id, customer_id)',
        'communications communications_kind_check CHECK ((kind = ANY (ARRAY[''bill''::text, ''reminder''::text, ''disconnection_notice''::text, ''door_hanger''::text, ''lapse_notice''::text, ''plan_breach_notice''::text, ''dispute_result''::text, ''deposit_notice''::text, ''escheat_notice''::text, ''exemption_renewal_notice''::text, ''rate_change_notice''::text, ''annual_notice''::text, ''general''::text])))',
        'communications communications_language_check CHECK ((language = ANY (ARRAY[''en''::text, ''es''::text, ''vi''::text, ''zh''::text, ''ko''::text, ''other''::text])))',
        'communications communications_location_id_fkey FOREIGN KEY (location_id) REFERENCES service_locations(id)',
        'communications communications_pkey PRIMARY KEY (id)',
        'communications communications_recipient_contact_id_fkey FOREIGN KEY (recipient_contact_id) REFERENCES customer_contacts(id)',
        'communications communications_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES users(id)',
        'communications communications_recorder_check CHECK (((recorded_by IS NOT NULL) OR is_load))',
        'communications communications_template_variant_id_fkey FOREIGN KEY (template_variant_id) REFERENCES notice_template_variants(id)',
        'communications communications_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'customer_attribute_history customer_attribute_history_attribute_check CHECK ((attribute = ANY (ARRAY[''billing_delivery_method''::text, ''billing_hold''::text, ''consolidate_invoices''::text, ''do_not_disconnect''::text, ''landlord_responsible''::text, ''customer_type''::text, ''autopay_enabled''::text, ''deposit_status''::text, ''is_state_agency''::text, ''state_agency_basis''::text, ''preferred_language''::text])))',
        'customer_delivery_consents customer_delivery_consents_action_check CHECK ((action = ANY (ARRAY[''grant''::text, ''withdraw''::text])))',
        'customer_delivery_consents customer_delivery_consents_channel_check CHECK ((channel = ANY (ARRAY[''email''::text, ''text_message''::text, ''portal''::text])))',
        'customer_delivery_consents customer_delivery_consents_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES customers(id, tenant_id)',
        'customer_delivery_consents customer_delivery_consents_pkey PRIMARY KEY (id)',
        'customer_delivery_consents customer_delivery_consents_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES users(id)',
        'customer_delivery_consents customer_delivery_consents_scope_check CHECK ((scope = ANY (ARRAY[''bills''::text, ''notices''::text, ''all''::text])))',
        'customer_delivery_consents customer_delivery_consents_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'customer_delivery_consents customer_delivery_consents_via_check CHECK ((((action = ''grant''::text) AND (granted_via IS NOT NULL) AND (granted_via = ANY (ARRAY[''portal''::text, ''email_confirmed''::text])) AND (withdraws_id IS NULL)) OR ((action = ''withdraw''::text) AND (granted_via IS NULL) AND (withdraws_id IS NOT NULL))))',
        'customer_delivery_consents customer_delivery_consents_withdraws_id_fkey FOREIGN KEY (withdraws_id) REFERENCES customer_delivery_consents(id)',
        'customer_format_needs customer_format_needs_action_check CHECK ((action = ANY (ARRAY[''start''::text, ''end''::text])))',
        'customer_format_needs customer_format_needs_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES customers(id, tenant_id)',
        'customer_format_needs customer_format_needs_need_check CHECK ((need = ANY (ARRAY[''large_print''::text, ''braille''::text, ''screen_reader''::text, ''paper_required''::text])))',
        'customer_format_needs customer_format_needs_pkey PRIMARY KEY (id)',
        'customer_format_needs customer_format_needs_reason_check CHECK (((reason IS NOT NULL) AND (reason ~ ''[[:alnum:]]''::text)))',
        'customer_format_needs customer_format_needs_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES users(id)',
        'customer_format_needs customer_format_needs_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'customer_program_enrollment_events customer_program_enrollment_events_notice_communication_fkey FOREIGN KEY (notice_communication_id) REFERENCES communications(id)',
        'dunning_events dunning_events_communication_fkey FOREIGN KEY (communication_id) REFERENCES communications(id)',
        'notice_template_variants notice_template_variants_content_check CHECK ((((content_ref IS NOT NULL) AND (content_ref ~ ''[[:alnum:]]''::text) AND (content_sha256 IS NOT NULL) AND (content_sha256 ~ ''^[0-9a-f]{64}$''::text)) OR ((content_ref IS NULL) AND (content_sha256 IS NULL) AND (body_text IS NOT NULL) AND (body_text ~ ''[[:alnum:]]''::text))))',
        'notice_template_variants notice_template_variants_format_check CHECK ((format = ANY (ARRAY[''standard''::text, ''large_print''::text, ''braille''::text, ''screen_reader''::text])))',
        'notice_template_variants notice_template_variants_language_check CHECK ((language = ANY (ARRAY[''en''::text, ''es''::text, ''vi''::text, ''zh''::text, ''ko''::text, ''other''::text])))',
        'notice_template_variants notice_template_variants_pkey PRIMARY KEY (id)',
        'notice_template_variants notice_template_variants_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'notice_template_variants notice_template_variants_version_fkey FOREIGN KEY (version_id, tenant_id) REFERENCES notice_template_versions(id, tenant_id)',
        'notice_template_variants notice_template_variants_version_language_format_key UNIQUE (version_id, language, format)',
        'notice_template_versions notice_template_versions_approval_check CHECK (((status = ''draft''::text) = ((approved_by IS NULL) AND (approved_at IS NULL))))',
        'notice_template_versions notice_template_versions_approved_by_fkey FOREIGN KEY (approved_by) REFERENCES users(id)',
        'notice_template_versions notice_template_versions_bracket_check CHECK (((effective_end IS NULL) OR (effective_end >= effective_start) OR ((status = ''retired''::text) AND (effective_end = (effective_start - 1)))))',
        'notice_template_versions notice_template_versions_id_tenant_key UNIQUE (id, tenant_id)',
        'notice_template_versions notice_template_versions_no_overlap EXCLUDE USING gist (template_id WITH =, daterange(effective_start, effective_end, ''[]''::text) WITH &&) WHERE (((status = ''approved''::text) OR ((status = ''retired''::text) AND ((effective_end IS NULL) OR (effective_end >= effective_start)))))',
        'notice_template_versions notice_template_versions_number_check CHECK ((version_number >= 1))',
        'notice_template_versions notice_template_versions_pkey PRIMARY KEY (id)',
        'notice_template_versions notice_template_versions_status_check CHECK ((status = ANY (ARRAY[''draft''::text, ''approved''::text, ''retired''::text])))',
        'notice_template_versions notice_template_versions_template_fkey FOREIGN KEY (template_id, tenant_id) REFERENCES notice_templates(id, tenant_id)',
        'notice_template_versions notice_template_versions_template_number_key UNIQUE (template_id, version_number)',
        'notice_template_versions notice_template_versions_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'notice_templates notice_templates_created_by_fkey FOREIGN KEY (created_by) REFERENCES users(id)',
        'notice_templates notice_templates_id_tenant_key UNIQUE (id, tenant_id)',
        'notice_templates notice_templates_key_check CHECK (((template_key IS NOT NULL) AND (template_key ~ ''[[:alnum:]]''::text)))',
        'notice_templates notice_templates_kind_check CHECK ((kind = ANY (ARRAY[''reminder''::text, ''disconnection_notice''::text, ''door_hanger''::text, ''lapse_notice''::text, ''plan_breach_notice''::text, ''dispute_result''::text, ''deposit_notice''::text, ''escheat_notice''::text, ''exemption_renewal_notice''::text, ''rate_change_notice''::text, ''annual_notice''::text, ''general''::text])))',
        'notice_templates notice_templates_pkey PRIMARY KEY (id)',
        'notice_templates notice_templates_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES tenants(id)',
        'notice_templates notice_templates_tenant_id_template_key_key UNIQUE (tenant_id, template_key)',
        'notice_templates notice_templates_title_check CHECK (((title IS NOT NULL) AND (title ~ ''[[:alnum:]]''::text)))',
        'service_order_field_visits service_order_field_visits_final_reading_fkey FOREIGN KEY (final_reading_id) REFERENCES meter_readings(id)',
        'service_order_field_visits service_order_field_visits_notice_left_fkey FOREIGN KEY (notice_left_communication_id) REFERENCES communications(id)',
        'tenant_configuration_history tenant_configuration_history_disconnect_notice_left_check CHECK (((config_key <> ''settings.disconnect_notice_left_required''::text) OR (new_value IS NULL) OR (jsonb_typeof(new_value) = ANY (ARRAY[''boolean''::text, ''null''::text]))))',
        'tenants tenants_disconnect_notice_left_check CHECK (((NOT (settings ? ''disconnect_notice_left_required''::text)) OR (jsonb_typeof((settings -> ''disconnect_notice_left_required''::text)) = ''boolean''::text)))'
    ]::text[];
    c_tables CONSTANT text[] := ARRAY[
        -- @@TABLES@@
        'communication_events | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'communications | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'customer_delivery_consents | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'customer_format_needs | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'notice_template_variants | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'notice_template_versions | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true',
        'notice_templates | {tally=arwdDxt/tally,tally_app=arw/tally,tally_core=r/tally} | true | true'
    ]::text[];
    c_funcs CONSTANT text[] := ARRAY[
        -- @@FUNCS@@
        'backfill_bill_sendings() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 47abf07f6690f60a24be599c05b0eae1',
        'collections_act_check(uuid,text,uuid,uuid,uuid,date,boolean,text,timestamp with time zone) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | d5419967809482361f181503a96af31b',
        'communication_project_bill() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | d0982d8bc7d0a3cef5018c1ae5003296',
        'communication_recorder(uuid,text) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 07654e9900a3061e666485543a5451e7',
        'consent_withdrawal_forces_mail() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 0eb24637fc7f3c03b392f7d4670168ee',
        'customer_consent_live(uuid,text,text,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fde1247108303219a7d4652c7cce760b',
        'customer_consent_live_now(uuid,text,text) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 05b8ec7d088c5157c8cee11803debcb2',
        'customer_format_needs_on(uuid,date) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 038342b303977b6958fc9ba9e4ac9239',
        'customers_electronic_without_consent(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | c9fdb0e9ad9f71a81b1085d79b76b120',
        'delivery_method_channel(text) | false | i | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | ecc4b29b3de3d0fef12da8e4a384351b',
        'disconnect_notice_left_required_as_of(uuid,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | f13cc5e074b59ee2ca75e7783a26fdd7',
        'enforce_append_only() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 70eaae82893a6a4a07b3801d57467534',
        'enforce_bill_message_frozen() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 18891e35db36f015516a0af23e7567c0',
        'enforce_communication() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 3736f2909db2cbea4e95be49cb569b5a',
        'enforce_communication_event() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 08857616914d91086aa3d364bf842c4d',
        'enforce_customer_format_need() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | f9aead9906c514b730b8adc479d72ff6',
        'enforce_decision_after_notices() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 48945f307be4732996734dc2adc30a12',
        'enforce_delivery_consent() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 93a3a727632e2945665ac6210d63901b',
        'enforce_delivery_election() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 4338f1acd49ada42f09c8cadc7f0deac',
        'enforce_dunning_communication() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 9a5495eb52d034ca87f9e251ed1d093b',
        'enforce_dunning_event() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 599f71ad2eb0f3dc1a2b957cb309e752',
        'enforce_event_written_by_db() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 1d2baccfe45ae3c6addde8336c0c6802',
        'enforce_invoice_sending_record() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 431e8ded79b044118629818bc51ed914',
        'enforce_no_hard_delete() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fc1ecc8886fea2127daec177a2142b24',
        'enforce_notice_left_setting_forward() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 673f860fbe306a37cf1f7e183aec4f24',
        'enforce_notice_template() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | ff36b043f0b4be9dd96e50480da6743f',
        'enforce_notice_template_variant() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 7a1cc4843918711f0b8e742af6e60a5a',
        'enforce_notice_template_version() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 784e0ebce6e7b8265ba9e20fe65bc637',
        'enforce_visit_notice_and_read() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 5a60e0cb1f4256aafbe35d9e72498d52',
        'fill_enrollment_event_notice() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 3351d694e6ef857784422464d7298335',
        'log_customer_attribute_changes() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 233120056ca80b2effb06254fc25c936',
        'project_bill_sending(uuid) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 2e0bcc5aa1f2643b70bce1b1bad72fa6',
        'record_tenant_configuration_change() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | f0b833c5be9a5e73c4717bd8d766b937',
        'require_enrollment_lapse_notice() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 4710c7197c657eb38ec15f5cd4d3c4f2',
        'tenant_load_window_open(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 28e38bf6fa829bdabe26d1d1ffdb6ada'
    ]::text[];
    c_policies CONSTANT text[] := ARRAY[
        -- @@POLICIES@@
        'communication_events | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'communications | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'customer_delivery_consents | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'customer_format_needs | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'notice_template_variants | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'notice_template_versions | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'notice_templates | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -'
    ]::text[];
    c_columns CONSTANT text[] := ARRAY[
        -- @@COLUMNS@@
        'communication_events.communication_id | true | -',
        'communication_events.id | true | -',
        'communication_events.occurred_at | true | -',
        'communication_events.outcome | true | -',
        'communication_events.reason | false | -',
        'communication_events.recorded_at | true | -',
        'communication_events.recorded_by | true | -',
        'communication_events.source | true | -',
        'communication_events.tenant_id | true | -',
        'communications.address_used | false | -',
        'communications.campaign_id | false | -',
        'communications.channel | true | -',
        'communications.collections_decision_id | false | -',
        'communications.content_ref | false | -',
        'communications.content_sha256 | false | -',
        'communications.copies_communication_id | false | -',
        'communications.customer_id | true | -',
        'communications.dispute_id | false | -',
        'communications.format | true | -',
        'communications.id | true | -',
        'communications.invoice_id | false | -',
        'communications.is_load | true | -',
        'communications.kind | true | -',
        'communications.language | true | -',
        'communications.location_id | false | -',
        'communications.recipient_contact_id | false | -',
        'communications.recorded_at | true | -',
        'communications.recorded_by | false | -',
        'communications.sent_at | true | -',
        'communications.template_variant_id | false | -',
        'communications.tenant_id | true | -',
        'customer_delivery_consents.action | true | -',
        'customer_delivery_consents.channel | true | -',
        'customer_delivery_consents.customer_id | true | -',
        'customer_delivery_consents.granted_via | false | -',
        'customer_delivery_consents.id | true | -',
        'customer_delivery_consents.recorded_at | true | -',
        'customer_delivery_consents.recorded_by | true | -',
        'customer_delivery_consents.scope | true | -',
        'customer_delivery_consents.tenant_id | true | -',
        'customer_delivery_consents.withdraws_id | false | -',
        'customer_format_needs.action | true | -',
        'customer_format_needs.customer_id | true | -',
        'customer_format_needs.effective_date | true | -',
        'customer_format_needs.id | true | -',
        'customer_format_needs.need | true | -',
        'customer_format_needs.reason | true | -',
        'customer_format_needs.recorded_at | true | -',
        'customer_format_needs.recorded_by | true | -',
        'customer_format_needs.tenant_id | true | -',
        'customer_program_enrollment_events.notice_communication_id | false | -',
        'customers.billing_delivery_method | true | -',
        'customers.preferred_language | false | -',
        'dunning_events.communication_id | false | -',
        'notice_template_variants.body_text | false | -',
        'notice_template_variants.content_ref | false | -',
        'notice_template_variants.content_sha256 | false | -',
        'notice_template_variants.created_at | true | -',
        'notice_template_variants.format | true | -',
        'notice_template_variants.id | true | -',
        'notice_template_variants.language | true | -',
        'notice_template_variants.tenant_id | true | -',
        'notice_template_variants.version_id | true | -',
        'notice_template_versions.approved_at | false | -',
        'notice_template_versions.approved_by | false | -',
        'notice_template_versions.created_at | true | -',
        'notice_template_versions.effective_end | false | -',
        'notice_template_versions.effective_start | true | -',
        'notice_template_versions.id | true | -',
        'notice_template_versions.status | true | -',
        'notice_template_versions.template_id | true | -',
        'notice_template_versions.tenant_id | true | -',
        'notice_template_versions.version_number | true | -',
        'notice_templates.answers_rule_ref | false | -',
        'notice_templates.created_at | true | -',
        'notice_templates.created_by | false | -',
        'notice_templates.id | true | -',
        'notice_templates.kind | true | -',
        'notice_templates.template_key | true | -',
        'notice_templates.tenant_id | true | -',
        'notice_templates.title | true | -',
        'service_order_field_visits.final_reading_id | false | -',
        'service_order_field_visits.notice_left_communication_id | false | -'
    ]::text[];
    c_tabset CONSTANT text[] := ARRAY['notice_templates', 'notice_template_versions', 'notice_template_variants', 'communications', 'communication_events', 'customer_format_needs', 'customer_delivery_consents'];
    c_newtabs CONSTANT text[] := c_tabset;
    c_oldcols CONSTANT text[] := ARRAY['dunning_events.communication_id', 'service_order_field_visits.notice_left_communication_id', 'service_order_field_visits.final_reading_id', 'customer_program_enrollment_events.notice_communication_id', 'customers.billing_delivery_method', 'customers.preferred_language'];
    c_indexes CONSTANT text[] := ARRAY[
        -- @@INDEXES@@
        'CREATE INDEX communications_customer_idx ON public.communications USING btree (customer_id, sent_at)',
        'CREATE INDEX communications_invoice_idx ON public.communications USING btree (invoice_id) WHERE (invoice_id IS NOT NULL)',
        'CREATE INDEX communications_tenant_kind_idx ON public.communications USING btree (tenant_id, kind, sent_at)',
        'CREATE INDEX customer_delivery_consents_customer_idx ON public.customer_delivery_consents USING btree (customer_id, channel)',
        'CREATE UNIQUE INDEX communications_id_tenant_key ON public.communications USING btree (id, tenant_id)',
        'CREATE UNIQUE INDEX communications_pkey ON public.communications USING btree (id)',
        'CREATE UNIQUE INDEX customer_delivery_consents_one_withdrawal ON public.customer_delivery_consents USING btree (withdraws_id) WHERE (withdraws_id IS NOT NULL)',
        'CREATE UNIQUE INDEX customer_delivery_consents_pkey ON public.customer_delivery_consents USING btree (id)',
        'CREATE UNIQUE INDEX customer_program_enrollment_events_one_per_notice ON public.customer_program_enrollment_events USING btree (notice_communication_id) WHERE (notice_communication_id IS NOT NULL)',
        'CREATE UNIQUE INDEX dunning_events_one_per_communication ON public.dunning_events USING btree (communication_id) WHERE (communication_id IS NOT NULL)',
        'CREATE UNIQUE INDEX service_order_field_visits_one_per_notice_left ON public.service_order_field_visits USING btree (notice_left_communication_id) WHERE (notice_left_communication_id IS NOT NULL)'
    ]::text[];
BEGIN
    -- Every trigger on the seven new tables, exactly, and every -34 trigger on an older table, with its enabled mode.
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
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 trigger is missing, changed, added or not ENABLE ALWAYS:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_constraints) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint k
                        WHERE k.convalidated AND k.conrelid::regclass::text || ' ' || k.conname || ' ' || pg_catalog.pg_get_constraintdef(k.oid) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 constraint is missing, changed or not validated:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_tables) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                        WHERE c.oid = pg_catalog.to_regclass('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || coalesce(c.relacl::text, '-') || ' | ' || c.relrowsecurity::text || ' | ' || c.relforcerowsecurity::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 table''s grants or row security have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Every column of the seven new tables, and -34's columns on older
    -- tables, with its NOT NULL and column grants.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT c.relname || '.' || a.attname || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-') AS x
           FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
          WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped
            AND (c.relname = ANY (c_newtabs) OR c.relname || '.' || a.attname = ANY (c_oldcols))
         EXCEPT SELECT unnest(c_columns))
        UNION ALL
        (SELECT unnest(c_columns)
         EXCEPT SELECT c.relname || '.' || a.attname || ' | ' || a.attnotnull::text || ' | ' || coalesce(a.attacl::text, '-')
                  FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
                 WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 column''s nullability or column grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- The indexes of communications and consents, exactly, and -34's unique
    -- indexes on older tables (r2: one step, one visit, one lapse per
    -- communication): an added unique index would let ON CONFLICT drop a
    -- row whose trigger already projected it.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT i.indexdef AS x FROM pg_catalog.pg_indexes i
          WHERE i.schemaname = 'public' AND i.tablename IN ('communications', 'customer_delivery_consents')
         EXCEPT SELECT unnest(c_indexes))
        UNION ALL
        (SELECT unnest(c_indexes)
         EXCEPT SELECT i.indexdef FROM pg_catalog.pg_indexes i WHERE i.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 index is missing, changed or added:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_funcs) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc f
                        WHERE f.oid = pg_catalog.to_regprocedure('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || f.prosecdef::text || ' | ' || f.provolatile::text || ' | ' || f.proisstrict::text
                              || ' | ' || coalesce(array_to_string(f.proconfig, ';'), '-')
                              || ' | ' || coalesce(f.proacl::text, '-') || ' | ' || pg_catalog.md5(f.prosrc) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 function is missing, or its body, security, volatility, strictness, settings or grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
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
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-34 table''s row-security policies have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- r2 (Fable N10): delivery is elected, never defaulted (Kyle R-3/R-6).
    IF (SELECT pg_catalog.pg_get_expr(d.adbin, d.adrelid) FROM pg_catalog.pg_attrdef d JOIN pg_catalog.pg_attribute a ON a.attrelid = d.adrelid AND a.attnum = d.adnum
         WHERE d.adrelid = 'public.customers'::regclass AND a.attname = 'billing_delivery_method') IS DISTINCT FROM '''mail''::text' THEN
        RAISE EXCEPTION USING MESSAGE = 'customers.billing_delivery_method''s default is not ''mail'' (v5.4.2-34, Kyle R-3/R-6)', ERRCODE = 'invalid_grant_operation';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.assert_communication_guard_invariants() IS
    'v5.4.2-34. Raises invalid_grant_operation (0LP01) unless, as built: every trigger on -34''s seven tables (exactly) and -34''s triggers on older tables (invoices, dunning_events, service_order_field_visits, customer_program_enrollment_events, customers, bill_messages), with their enabled mode; -34''s constraints on its tables and on older ones; the grants and row security of the seven tables; every column of the seven tables and -34''s columns on older ones (NOT NULL, column grants); the indexes of communications exactly; -34''s functions and the helpers they rest on; the seven tables'' policies.';
REVOKE ALL ON FUNCTION public.assert_communication_guard_invariants() FROM PUBLIC;

-- @@CARRIED assert_collections_guard_invariants@@
CREATE OR REPLACE FUNCTION public.assert_collections_guard_invariants() RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path = public, pg_temp
    AS $fn$
DECLARE
    v_bad text;
    c_triggers CONSTANT text[] := ARRAY[
        -- @@TRIGGERS@@
        'CREATE TRIGGER a_enforce_adhoc_charge_decision BEFORE INSERT OR UPDATE OF collections_decision_id, triggered_by_invoice_id, charge_type ON public.adhoc_charges FOR EACH ROW EXECUTE FUNCTION enforce_adhoc_charge_decision() | A',
        'CREATE TRIGGER a_enforce_disconnect_order BEFORE INSERT OR UPDATE ON public.service_orders FOR EACH ROW EXECUTE FUNCTION enforce_disconnect_order() | A',
        'CREATE TRIGGER a_enforce_do_not_disconnect_projection BEFORE INSERT OR UPDATE OF do_not_disconnect ON public.customers FOR EACH ROW EXECUTE FUNCTION enforce_do_not_disconnect_projection() | A',
        'CREATE TRIGGER a_enforce_dunning_stage_projection BEFORE INSERT OR UPDATE OF dunning_stage ON public.invoices FOR EACH ROW EXECUTE FUNCTION enforce_dunning_stage_projection() | A',
        'CREATE TRIGGER a_enforce_late_fee_ledger BEFORE INSERT ON public.account_ledger FOR EACH ROW EXECUTE FUNCTION enforce_late_fee_ledger() | A',
        'CREATE TRIGGER a_enforce_late_fee_line BEFORE INSERT OR UPDATE OF charge_type, adhoc_charge_id, invoice_id, amount ON public.invoice_line_items FOR EACH ROW EXECUTE FUNCTION enforce_late_fee_line() | A',
        'CREATE TRIGGER a_enforce_meter_deployment_history BEFORE INSERT OR UPDATE ON public.meter_deployments FOR EACH ROW EXECUTE FUNCTION enforce_meter_deployment_history() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_conditions FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.service_order_field_approvals FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.service_order_field_approvals FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER b_enforce_collections_decision BEFORE INSERT ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION enforce_collections_decision() | A',
        'CREATE TRIGGER b_enforce_dunning_communication BEFORE INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_dunning_communication() | A',
        'CREATE TRIGGER b_enforce_dunning_event BEFORE INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_dunning_event() | A',
        'CREATE TRIGGER b_enforce_field_approval BEFORE INSERT ON public.service_order_field_approvals FOR EACH ROW EXECUTE FUNCTION enforce_field_approval() | A',
        'CREATE TRIGGER b_enforce_field_visit BEFORE INSERT ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION enforce_field_visit() | A',
        'CREATE TRIGGER b_enforce_visit_notice_and_read BEFORE INSERT OR UPDATE ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION enforce_visit_notice_and_read() | A',
        'CREATE TRIGGER c_enforce_decision_after_notices BEFORE INSERT ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION enforce_decision_after_notices() | A',
        'CREATE TRIGGER enrollment_recompute_dnd AFTER INSERT OR DELETE OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION recompute_do_not_disconnect() | A',
        'CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_conditions FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_decisions FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.dunning_events FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.service_order_field_approvals FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.service_order_field_visits FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER z_dunning_move_stage AFTER INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION dunning_move_stage() | A'
    ]::text[];
    c_constraints CONSTANT text[] := ARRAY[
        -- @@CONSTRAINTS@@
        'adhoc_charges adhoc_charges_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)',
        'collections_conditions collections_conditions_code_check CHECK ((condition_code ~ ''^[a-z][a-z0-9_]*$''::text))',
        'collections_conditions collections_conditions_description_check CHECK ((description ~ ''[[:alnum:]]''::text))',
        'collections_conditions collections_conditions_kind_check CHECK ((kind = ANY (ARRAY[''protection''::text, ''bar''::text, ''rule''::text])))',
        'collections_conditions collections_conditions_pkey PRIMARY KEY (condition_code)',
        'collections_decisions collections_decisions_act_check CHECK ((act = ANY (ARRAY[''notice''::text, ''late_fee''::text, ''disconnect_order''::text, ''disconnect_execute''::text, ''collections_referral''::text])))',
        'collections_decisions collections_decisions_calculated_by_check CHECK ((calculated_by ~ ''[[:alnum:]]''::text))',
        'collections_decisions collections_decisions_created_by_fkey FOREIGN KEY (created_by, tenant_id) REFERENCES users(id, tenant_id)',
        'collections_decisions collections_decisions_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES customers(id, tenant_id)',
        'collections_decisions collections_decisions_id_tenant_customer_key UNIQUE (id, tenant_id, customer_id)',
        'collections_decisions collections_decisions_id_tenant_id_key UNIQUE (id, tenant_id)',
        'collections_decisions collections_decisions_inputs_check CHECK (((jsonb_typeof(inputs) = ''object''::text) AND (inputs_fingerprint ~ ''[[:alnum:]]''::text)))',
        'collections_decisions collections_decisions_invoice_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES invoices(id, tenant_id, customer_id)',
        'collections_decisions collections_decisions_location_fkey FOREIGN KEY (location_id, tenant_id) REFERENCES service_locations(id, tenant_id)',
        'collections_decisions collections_decisions_meter_fkey FOREIGN KEY (meter_id, tenant_id) REFERENCES meters(id, tenant_id)',
        'collections_decisions collections_decisions_outcome_check CHECK ((outcome = ANY (ARRAY[''eligible''::text, ''blocked''::text, ''unevaluable''::text])))',
        'collections_decisions collections_decisions_pkey PRIMARY KEY (id)',
        'collections_decisions collections_decisions_supersedes_fkey FOREIGN KEY (supersedes_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)',
        'dunning_events dunning_events_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)',
        'dunning_events dunning_events_invoice_id_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES invoices(id, tenant_id, customer_id)',
        'service_order_field_approvals service_order_field_approvals_approved_by_fkey FOREIGN KEY (approved_by, tenant_id) REFERENCES users(id, tenant_id)',
        'service_order_field_approvals service_order_field_approvals_id_tenant_id_key UNIQUE (id, tenant_id)',
        'service_order_field_approvals service_order_field_approvals_kind_check CHECK ((kind = ANY (ARRAY[''meter_mismatch''::text, ''no_evidence''::text])))',
        'service_order_field_approvals service_order_field_approvals_order_fkey FOREIGN KEY (service_order_id, tenant_id) REFERENCES service_orders(id, tenant_id)',
        'service_order_field_approvals service_order_field_approvals_pkey PRIMARY KEY (id)',
        'service_order_field_approvals service_order_field_approvals_reason_code_check CHECK ((reason_code ~ ''^[a-z][a-z0-9_]*$''::text))',
        'service_order_field_approvals service_order_field_approvals_visit_fkey FOREIGN KEY (visit_id, tenant_id) REFERENCES service_order_field_visits(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_created_by_fkey FOREIGN KEY (created_by, tenant_id) REFERENCES users(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id) REFERENCES collections_decisions(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_final_reading_fkey FOREIGN KEY (final_reading_id) REFERENCES meter_readings(id)',
        'service_order_field_visits service_order_field_visits_id_tenant_id_key UNIQUE (id, tenant_id)',
        'service_order_field_visits service_order_field_visits_mismatch_approval_fkey FOREIGN KEY (mismatch_approval_id, tenant_id) REFERENCES service_order_field_approvals(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_no_evidence_approval_fkey FOREIGN KEY (no_evidence_approval_id, tenant_id) REFERENCES service_order_field_approvals(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_notice_left_fkey FOREIGN KEY (notice_left_communication_id) REFERENCES communications(id)',
        'service_order_field_visits service_order_field_visits_order_fkey FOREIGN KEY (service_order_id, tenant_id) REFERENCES service_orders(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_outcome_check CHECK (((outcome = ANY (ARRAY[''executed''::text, ''aborted''::text])) AND ((outcome = ''aborted''::text) = (abort_reason IS NOT NULL)) AND ((abort_reason IS NULL) OR (abort_reason = ANY (ARRAY[''meter_mismatch''::text, ''payment_shown''::text, ''medical_evidence''::text, ''dispute_pending''::text, ''no_access''::text, ''safety''::text, ''other''::text]))) AND ((outcome = ''executed''::text) OR ((collections_decision_id IS NULL) AND (mismatch_approval_id IS NULL) AND (no_evidence_approval_id IS NULL)))))',
        'service_order_field_visits service_order_field_visits_pkey PRIMARY KEY (id)',
        'service_orders service_orders_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)'
    ]::text[];
    c_indexes CONSTANT text[] := ARRAY[
        -- @@INDEXES@@
        'CREATE INDEX invoice_line_items_adhoc_charge_idx ON public.invoice_line_items USING btree (adhoc_charge_id) WHERE (adhoc_charge_id IS NOT NULL)',
        'CREATE UNIQUE INDEX adhoc_charges_one_per_decision ON public.adhoc_charges USING btree (collections_decision_id) WHERE (collections_decision_id IS NOT NULL)',
        'CREATE UNIQUE INDEX dunning_events_one_per_decision ON public.dunning_events USING btree (collections_decision_id, invoice_id) WHERE (collections_decision_id IS NOT NULL)',
        'CREATE UNIQUE INDEX service_order_field_visits_one_executed ON public.service_order_field_visits USING btree (service_order_id) WHERE (outcome = ''executed''::text)',
        'CREATE UNIQUE INDEX service_order_field_visits_one_per_decision ON public.service_order_field_visits USING btree (collections_decision_id) WHERE (collections_decision_id IS NOT NULL)',
        'CREATE UNIQUE INDEX service_orders_one_per_decision ON public.service_orders USING btree (collections_decision_id) WHERE (collections_decision_id IS NOT NULL)'
    ]::text[];
    c_tables CONSTANT text[] := ARRAY[
        -- @@TABLES@@
        'collections_conditions | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'collections_decisions | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'collections_record_seq | {tally=rwU/tally,tally_app=U/tally} | false | false',
        'dunning_events | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'service_order_field_approvals | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'service_order_field_visits | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true'
    ]::text[];
    c_funcs CONSTANT text[] := ARRAY[
        -- @@FUNCS@@
        'collections_act_check(uuid,text,uuid,uuid,uuid,date,boolean,text,timestamp with time zone) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | d5419967809482361f181503a96af31b',
        'collections_cover_blocks(uuid,text,uuid,uuid,uuid,uuid,date,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | a9e558630568708d0ad2c39d7cdc1e57',
        'collections_dunning_act(text) | false | i | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | d0b1c60d4468467c60f3e1267a768cb5',
        'collections_dunning_stage(text,text) | false | i | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | c81411c23e59e0300dc393ab1421fb3b',
        'collections_is_late_fee_charge(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 83e4d2eed15378e7c151787b95ac3d42',
        'collections_late_fee_lock(uuid,text) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | c26f3b5f2061796fb3832144b299b1b1',
        'collections_late_fee_net(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 22a86bbb89007ab19a4234072a8eb0f3',
        'collections_late_fee_written_off(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 1008feb38ceec1e54001cb2fee8a9058',
        'collections_ledger_beneath_write_off(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 0d2ffafdec333b5f4afe5c88a5f3ffb5',
        'collections_live_decision(uuid,text,uuid,uuid,uuid,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 5664aca156e9333ca55bc3f1b7687092',
        'collections_subject_lock(uuid,text,uuid,uuid,uuid,uuid,text) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 989726561d9a07397fcd5366645c3762',
        'collections_tenant_check(text,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 34b48e32230558f03f17bc0e9c0dd94b',
        'dunning_move_stage() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 10f3561dd34ee3cbce9cd28ea3a5372c',
        'enforce_adhoc_charge_decision() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 0a3389337298bece0d426d406e25bff4',
        'enforce_append_only() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 70eaae82893a6a4a07b3801d57467534',
        'enforce_collections_decision() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | efbcf1af725d232c5880344d5e529360',
        'enforce_disconnect_order() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 989a3f28e2be4d6b1faec6fa1751f60f',
        'enforce_do_not_disconnect_projection() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | a24841f9cbd29ed54831ad5d322a73b8',
        'enforce_dunning_event() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 599f71ad2eb0f3dc1a2b957cb309e752',
        'enforce_dunning_stage_projection() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | aa535ee6ca418d9d92d23e83ea207a13',
        'enforce_field_approval() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 84da1f4fb9c30a4c995bd941b7641d58',
        'enforce_field_visit() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 03006f8bda3335ed3d492ef9839195c7',
        'enforce_late_fee_ledger() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | e53776f7d63feb6b9256592933abb117',
        'enforce_late_fee_line() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 792786c9b663d7a8375c22ef519e5101',
        'enforce_meter_deployment_history() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 34a44840ded78b0d8414d725d4194a64',
        'enforce_no_hard_delete() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fc1ecc8886fea2127daec177a2142b24',
        'is_invoice_issued(text) | false | i | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ae7902d156c2325132cef9149cae622f',
        'ledger_entry_remaining(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally,tally_void=X/tally} | 4bd52ff6c58d57ed77ffab4dd4e3c982',
        'ledger_tree_ids(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally,tally_void=X/tally} | 4134bdab5a0142f442fa6e358d5d0e94',
        'ledger_tree_root(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally,tally_void=X/tally} | acbde38a331aa6e2311194dd657707c3',
        'recompute_do_not_disconnect() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ca1d56c5057c24aca744cb8229d03777',
        'stamp_log_created_at() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 557d1880e43c1e30af14dbb05b16ece3'
    ]::text[];
    c_policies CONSTANT text[] := ARRAY[
        -- @@POLICIES@@
        'collections_decisions | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'dunning_events | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'service_order_field_approvals | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'service_order_field_visits | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -'
    ]::text[];
    c_notnull CONSTANT text[] := ARRAY[
        -- @@NOTNULL@@
        'collections_conditions.condition_code',
        'collections_conditions.created_at',
        'collections_conditions.description',
        'collections_conditions.kind',
        'collections_decisions.act',
        'collections_decisions.active_conditions',
        'collections_decisions.calculated_by',
        'collections_decisions.created_at',
        'collections_decisions.customer_id',
        'collections_decisions.evaluation_date',
        'collections_decisions.id',
        'collections_decisions.inputs',
        'collections_decisions.inputs_fingerprint',
        'collections_decisions.outcome',
        'collections_decisions.tenant_id',
        'collections_decisions.unevaluable_conditions',
        'dunning_events.created_at',
        'dunning_events.customer_id',
        'dunning_events.event_date',
        'dunning_events.event_type',
        'dunning_events.id',
        'dunning_events.invoice_id',
        'dunning_events.metadata',
        'dunning_events.tenant_id',
        'dunning_events.triggered_automatically',
        'service_order_field_approvals.approved_by',
        'service_order_field_approvals.created_at',
        'service_order_field_approvals.id',
        'service_order_field_approvals.kind',
        'service_order_field_approvals.reason_code',
        'service_order_field_approvals.service_order_id',
        'service_order_field_approvals.tenant_id',
        'service_order_field_visits.arrived_at',
        'service_order_field_visits.created_at',
        'service_order_field_visits.evidence_refs',
        'service_order_field_visits.id',
        'service_order_field_visits.matched',
        'service_order_field_visits.outcome',
        'service_order_field_visits.service_order_id',
        'service_order_field_visits.tenant_id',
        'service_orders.created_at'
    ]::text[];
    c_col_acls CONSTANT text[] := ARRAY[
        -- @@COLACLS@@

    ]::text[];
    c_tabset CONSTANT text[] := ARRAY['collections_conditions', 'collections_decisions', 'service_order_field_visits', 'service_order_field_approvals', 'dunning_events'];
BEGIN
    -- Triggers: each as built, with its enabled mode (A for -26's own).
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_triggers) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                        WHERE NOT t.tgisinternal AND pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 trigger is missing, changed, or not ENABLE ALWAYS:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- r4 (Opus S3): on the new tables and dunning_events, no other trigger.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text AS x
          FROM pg_catalog.pg_trigger t JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
         WHERE NOT t.tgisinternal AND c.relnamespace = 'public'::regnamespace AND c.relname = ANY (c_tabset)
        EXCEPT SELECT unnest(c_triggers)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a trigger was added to a v5.4.2-26 table:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_constraints) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint k
                        WHERE k.convalidated AND k.conrelid::regclass::text || ' ' || k.conname || ' ' || pg_catalog.pg_get_constraintdef(k.oid) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 constraint is missing, changed or not validated:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_indexes) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_indexes x
                         JOIN pg_catalog.pg_class i ON i.relname = x.indexname AND i.relnamespace = 'public'::regnamespace
                         JOIN pg_catalog.pg_index n ON n.indexrelid = i.oid
                        WHERE x.schemaname = 'public' AND n.indisvalid AND x.indexdef = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 index is missing, changed or not valid:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_tables) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                        WHERE c.oid = pg_catalog.to_regclass('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || coalesce(c.relacl::text, '-') || ' | ' || c.relrowsecurity::text || ' | ' || c.relforcerowsecurity::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 table''s grants or row security have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_funcs) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc f
                        WHERE f.oid = pg_catalog.to_regprocedure('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || f.prosecdef::text || ' | ' || f.provolatile::text || ' | ' || f.proisstrict::text
                              || ' | ' || coalesce(array_to_string(f.proconfig, ';'), '-')
                              || ' | ' || coalesce(f.proacl::text, '-') || ' | ' || pg_catalog.md5(f.prosrc) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 function is missing, or its body, security, volatility, strictness, settings or grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- r3 (Codex S3): the new tables' policies, exactly, and no other.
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
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 table''s row-security policies have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Every NOT NULL column of the new tables and dunning_events, and
    -- service_orders.created_at (r4), still NOT NULL (one way: a column made
    -- NOT NULL later is not refused).
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_notnull) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                        WHERE a.attrelid = pg_catalog.to_regclass('public.' || split_part(d, '.', 1)) AND a.attname = split_part(d, '.', 2)
                          AND a.attnotnull AND NOT a.attisdropped);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 column has lost NOT NULL:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Column grants on the new tables and dunning_events, exactly, and no other.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT c.relname || '.' || a.attname || ' | ' || a.attacl::text AS x
           FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
          WHERE c.relnamespace = 'public'::regnamespace AND c.relname = ANY (c_tabset)
            AND a.attnum > 0 AND NOT a.attisdropped AND a.attacl IS NOT NULL
         EXCEPT SELECT unnest(c_col_acls))
        UNION ALL
        (SELECT unnest(c_col_acls)
         EXCEPT SELECT c.relname || '.' || a.attname || ' | ' || a.attacl::text
                  FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
                 WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped AND a.attacl IS NOT NULL)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 table''s column grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.assert_collections_guard_invariants() IS
    'v5.4.2-26 (r2-r4). Raises invalid_grant_operation (0LP01) unless, as built: every -26 trigger, dunning_events'' (on which the stage rests) and meter_deployments'' history guard (on which a removed meter''s rule rests), with its enabled mode — and on the new tables and dunning_events no other trigger; every -26 constraint and unique index, valid; the grants and row security of the four new tables, the record sequence and dunning_events; the body, security, volatility, strictness, settings and grants of every -26 function and of the earlier helpers its guards rest on (stamp_log_created_at, enforce_append_only, enforce_no_hard_delete, is_invoice_issued, recompute_do_not_disconnect, enforce_meter_deployment_history, ledger_entry_remaining, ledger_tree_ids, ledger_tree_root; r4: no other patch''s invariant pins them); exactly, the policies and column grants of the new tables and dunning_events; and their NOT NULL columns and service_orders.created_at still NOT NULL (one way). It reads catalogue state only. The lists are the catalogue''s own text (tests/v5.4.2-26/fill-manifest.py).';
REVOKE ALL ON FUNCTION public.assert_collections_guard_invariants() FROM PUBLIC;
-- @@END CARRIED@@

-- @@CARRIED assert_enrollment_guard_invariants@@
CREATE OR REPLACE FUNCTION public.assert_enrollment_guard_invariants() RETURNS void
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_bad text;
    c_triggers CONSTANT text[] := ARRAY[
        -- @@TRIGGERS@@
        'CREATE TRIGGER a0_fill_enrollment_event_notice BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION fill_enrollment_event_notice() | A',
        'CREATE TRIGGER a_enforce_enrollment_attestation BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_attestation() | A',
        'CREATE TRIGGER a_enforce_enrollment_event BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_event() | A',
        'CREATE TRIGGER a_enforce_enrollment_lifecycle BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_lifecycle() | A',
        'CREATE TRIGGER a_enforce_enrollment_not_pending_dispute BEFORE INSERT OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_not_pending_dispute() | A',
        'CREATE TRIGGER a_enforce_load_window_closure_written_once BEFORE INSERT OR DELETE OR UPDATE ON public.tenant_load_window_closures FOR EACH ROW EXECUTE FUNCTION enforce_load_window_closure_written_once() | A',
        'CREATE TRIGGER a_enforce_notice_left_setting_forward BEFORE INSERT ON public.tenant_configuration_history FOR EACH ROW EXECUTE FUNCTION enforce_notice_left_setting_forward() | A',
        'CREATE TRIGGER a_enforce_payment_plan_row BEFORE INSERT OR DELETE OR UPDATE ON public.payment_plan_installments FOR EACH ROW EXECUTE FUNCTION enforce_payment_plan_row() | A',
        'CREATE TRIGGER a_enforce_payment_plan_row BEFORE INSERT OR DELETE OR UPDATE ON public.payment_plan_terms FOR EACH ROW EXECUTE FUNCTION enforce_payment_plan_row() | A',
        'CREATE TRIGGER a_enforce_tenant_cutover_date BEFORE INSERT OR UPDATE OF cutover_date ON public.tenants FOR EACH ROW EXECUTE FUNCTION enforce_tenant_cutover_date() | A',
        'CREATE TRIGGER b_close_tenant_load_window BEFORE UPDATE OF cutover_date ON public.tenants FOR EACH ROW EXECUTE FUNCTION close_tenant_load_window() | A',
        'CREATE TRIGGER b_enforce_enrollment_event_append_only BEFORE DELETE OR UPDATE ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION enforce_enrollment_event_append_only() | A',
        'CREATE TRIGGER c_require_enrollment_lapse_notice BEFORE INSERT ON public.customer_program_enrollment_events FOR EACH ROW EXECUTE FUNCTION require_enrollment_lapse_notice() | A',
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
        'customer_program_enrollment_events customer_program_enrollment_events_notice_communication_fkey FOREIGN KEY (notice_communication_id) REFERENCES communications(id)',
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
        'customer_program_enrollment_events.notice_communication_id | false | -',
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
        'CREATE UNIQUE INDEX customer_program_enrollment_events_one_per_notice ON public.customer_program_enrollment_events USING btree (notice_communication_id) WHERE (notice_communication_id IS NOT NULL)',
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
-- @@END CARRIED@@

DO $$ BEGIN
    PERFORM public.assert_communication_guard_invariants();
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
-- END PATCH v5.4.2-34
-- ============================================================================

COMMIT;
\endif

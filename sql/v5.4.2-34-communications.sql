-- ============================================================================
-- PATCH v5.4.2-34 — one record of everything sent (notices, wave 5)
-- Draft r1, 2026-12-21. Money stream.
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
-- Lock order: a communication locks its bill (FOR NO KEY UPDATE) and then
-- -26's decision locks; an outcome, a format need and a consent lock the
-- customer row, then the bill. Every writer retries 40P01.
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
--   R9. Days are UTC dates (as -26 R1).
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
    CONSTRAINT notice_template_versions_bracket_check CHECK (effective_end IS NULL OR effective_end >= effective_start),
    CONSTRAINT notice_template_versions_approval_check CHECK ((status = 'draft') = (approved_by IS NULL AND approved_at IS NULL)),
    CONSTRAINT notice_template_versions_no_overlap EXCLUDE USING gist
        (template_id WITH =, daterange(effective_start, effective_end, '[]') WITH &&) WHERE (status = 'approved')
);
COMMENT ON TABLE public.notice_template_versions IS
    'v5.4.2-34 (T2, CI-094). A numbered, dated version of a template: draft, then approved by an active tenant_admin of the utility (the session''s user, stamped) [T2a], then retired. Approved: frozen but for one end date and retirement [T2b]; approved only with a variant [T2c]; approved versions of one template do not overlap.';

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
    -- Approved or retired: frozen but for one end date and retirement.
    IF NEW.effective_start IS DISTINCT FROM OLD.effective_start
       OR NEW.approved_by IS DISTINCT FROM OLD.approved_by OR NEW.approved_at IS DISTINCT FROM OLD.approved_at
       OR (OLD.effective_end IS NOT NULL AND NEW.effective_end IS DISTINCT FROM OLD.effective_end)
       OR NOT (NEW.status = OLD.status OR (OLD.status = 'approved' AND NEW.status = 'retired')) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('notice template version %s is %s: its wording and start are frozen; it may be given an end date once, or retired; a change of wording is a new version [T2b] (v5.4.2-34, CI-094)', OLD.id, OLD.status),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_notice_template_version() IS
    'v5.4.2-34 (T2). BEFORE INSERT OR UPDATE on notice_template_versions: a version starts as a draft; approval by the session''s active tenant_admin of the utility, stamped, with at least one variant; approved or retired, frozen but for one end date and retirement.';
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

-- T4 an approved bill message is frozen.
CREATE OR REPLACE FUNCTION public.enforce_bill_message_frozen() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
BEGIN
    IF OLD.approved_by IS NOT NULL OR OLD.approved_at IS NOT NULL THEN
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
                MESSAGE = format('bill message %s is approved: its wording, targets and start are frozen; it may be ended once and archived; a change is a new message [T4] (v5.4.2-34, CI-094)', OLD.id),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_bill_message_frozen() IS
    'v5.4.2-34 (T4, CI-094). BEFORE UPDATE on bill_messages: once approved (approved_by or approved_at set), only one end date and active -> archived change.';
CREATE TRIGGER a_enforce_bill_message_frozen BEFORE UPDATE ON public.bill_messages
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
        SELECT * INTO v_ver FROM public.notice_template_versions x WHERE x.id = v_var.version_id;
        SELECT * INTO v_tpl FROM public.notice_templates x WHERE x.id = v_ver.template_id;
        IF v_var.tenant_id IS DISTINCT FROM NEW.tenant_id OR v_tpl.kind IS DISTINCT FROM NEW.kind OR v_ver.status IS DISTINCT FROM 'approved'
           OR v_day < v_ver.effective_start OR (v_ver.effective_end IS NOT NULL AND v_day > v_ver.effective_end) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('communication: the wording named is an approved version of this utility''s %s template in effect on the day sent (%s) [L2b] (v5.4.2-34, CI-094)', NEW.kind, v_day),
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
        END IF;
    END IF;
    -- N1a a disconnection notice.
    IF NEW.kind = 'disconnection_notice' AND NOT NEW.is_load THEN
        IF NEW.invoice_id IS NULL OR NEW.location_id IS NULL OR NEW.collections_decision_id IS NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = 'communication: a disconnection notice names its bill, the service it threatens and its collections decision [N1a] (v5.4.2-34, AC-61)',
                ERRCODE = 'check_violation';
        END IF;
        v_dec := public.collections_act_check(NEW.collections_decision_id, 'notice', NEW.invoice_id, NULL, NULL, v_day, true, 'communication disconnection_notice', NULL);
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
    'v5.4.2-34 (L1-L5, L9, B1, N1a, M). BEFORE INSERT on communications: stamps the recorder and time; sent_at never after; loads only while the load window is open; the subject and contact the customer''s own; a copy''s shape; a door hanger left by hand at a premises; a regulated kind''s approved wording in effect, its language and format; a bill''s sending (issued, not held or void, no open blocking exception, its own image); a disconnection notice''s decision checked live (-26''s collections_act_check).';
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
    IF NEW.outcome = 'delivered' AND EXISTS (SELECT 1 FROM public.communication_events e WHERE e.communication_id = NEW.communication_id AND e.outcome IN ('bounced', 'returned')) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('communication event: %s bounced or was returned; it is not then delivered (send it again) [L6] (v5.4.2-34)', NEW.communication_id),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_communication_event() IS
    'v5.4.2-34 (L6). BEFORE INSERT on communication_events: stamps the recorder and time; under the customer''s row lock, the outcome happened between the sending and now, and no delivery follows a bounce or return.';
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
    v_first   timestamptz;
    v_count   integer;
    v_fail    text;
    v_confirm timestamptz;
BEGIN
    SELECT min(c.sent_at) FILTER (WHERE true), count(*) INTO v_first, v_count
      FROM public.communications c WHERE c.invoice_id = p_invoice AND c.kind = 'bill' AND c.copies_communication_id IS NULL;
    SELECT e.outcome || CASE WHEN e.reason IS NULL THEN '' ELSE ': ' || e.reason END INTO v_fail
      FROM public.communication_events e JOIN public.communications c ON c.id = e.communication_id
     WHERE c.invoice_id = p_invoice AND c.kind = 'bill' AND e.outcome IN ('bounced', 'returned')
     ORDER BY e.occurred_at DESC, e.recorded_at DESC LIMIT 1;
    SELECT min(e.occurred_at) INTO v_confirm
      FROM public.communication_events e JOIN public.communications c ON c.id = e.communication_id
     WHERE c.invoice_id = p_invoice AND c.kind = 'bill' AND e.outcome = 'delivered';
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
    'v5.4.2-34 (B2, B3). Writes a bill''s sending from its record: sent_at once (the first sending), pending -> sent, delivery_attempts (its sendings), delivery_failed_reason (the latest bounce or return), delivery_confirmed_at (the first delivery). Called from the record''s AFTER triggers only.';
REVOKE ALL ON FUNCTION public.project_bill_sending(uuid) FROM PUBLIC;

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
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_dunning_communication() IS
    'v5.4.2-34 (N1b, CI-068, CI-095). BEFORE INSERT on dunning_events: a reminder_sent or shutoff_notice_sent step cites its communication (kind reminder or disconnection_notice, the step''s customer and bill, a notice''s decision, not a copy) once loads have closed; no other step cites one.';
CREATE TRIGGER b_enforce_dunning_communication BEFORE INSERT ON public.dunning_events
    FOR EACH ROW EXECUTE FUNCTION public.enforce_dunning_communication();
ALTER TABLE public.dunning_events ENABLE ALWAYS TRIGGER b_enforce_dunning_communication;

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
           OR (v_c.sent_at AT TIME ZONE 'UTC')::date IS DISTINCT FROM (NEW.arrived_at AT TIME ZONE 'UTC')::date THEN
            RAISE EXCEPTION USING
                MESSAGE = format('field visit: the notice left is a door hanger at the order''s premises (%s), left on the visit''s day [N2a] (v5.4.2-34, CI-070)', v_o.location_id),
                ERRCODE = 'check_violation';
        END IF;
    ELSIF public.disconnect_notice_left_required_as_of(NEW.tenant_id, NEW.arrived_at) THEN
        RAISE EXCEPTION USING
            MESSAGE = 'field visit: an executed disconnect cites the notice left at the premises (the utility requires it: disconnect_notice_left_required) [N2a] (v5.4.2-34, CI-070; Ryan 2026-12-21)',
            ERRCODE = 'check_violation';
    END IF;
    -- N2b the final read.
    IF NEW.final_reading_id IS NOT NULL THEN
        SELECT * INTO v_r FROM public.meter_readings r WHERE r.id = NEW.final_reading_id;
        IF v_r.tenant_id IS DISTINCT FROM NEW.tenant_id
           OR NOT (v_r.meter_id = v_o.meter_id
                   OR (v_o.meter_id IS NULL AND EXISTS (SELECT 1 FROM public.meters m WHERE m.id = v_r.meter_id AND m.location_id = v_o.location_id))) THEN
            RAISE EXCEPTION USING
                MESSAGE = 'field visit: the final read is of the order''s meter [N2b] (v5.4.2-34, CI-070)',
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
    'v5.4.2-34 (N2a, N2b, CI-070). BEFORE INSERT OR UPDATE on service_order_field_visits: an executed disconnect cites the door hanger left at the order''s premises on the visit''s UTC day (unless the utility''s setting, as of the arrival, does not require it) and its final read of the order''s meter (unless the supervisor''s no-evidence approval); written once; no other visit cites either.';
CREATE TRIGGER b_enforce_visit_notice_and_read BEFORE INSERT OR UPDATE ON public.service_order_field_visits
    FOR EACH ROW EXECUTE FUNCTION public.enforce_visit_notice_and_read();
ALTER TABLE public.service_order_field_visits ENABLE ALWAYS TRIGGER b_enforce_visit_notice_and_read;

ALTER TABLE public.customer_program_enrollment_events ADD COLUMN notice_communication_id uuid
    CONSTRAINT customer_program_enrollment_events_notice_communication_fkey REFERENCES public.communications(id);
COMMENT ON COLUMN public.customer_program_enrollment_events.notice_communication_id IS
    'v5.4.2-34 (N3, -33 R3, Kyle R-07). The lapse notice a lapse cites: a lapse_notice communication to the enrollment''s customer. The database fills notice_sent_on (its UTC day) and notice_ref from it. Required for a protective calendar lapse once loads have closed.';

CREATE OR REPLACE FUNCTION public.fill_enrollment_event_notice() RETURNS trigger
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
           OR v_c.kind IS DISTINCT FROM 'lapse_notice' OR v_c.copies_communication_id IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('enrollment %s: a lapse cites a lapse notice sent to the enrollment''s customer (not a copy); no other move cites one [N3] (v5.4.2-34, Kyle R-07)', v_e.id),
                ERRCODE = 'check_violation';
        END IF;
        NEW.notice_sent_on := (v_c.sent_at AT TIME ZONE 'UTC')::date;
        NEW.notice_ref := coalesce(NEW.notice_ref, 'communication ' || v_c.id::text);
        RETURN NEW;
    END IF;
    SELECT t.is_disconnect_protective INTO v_prot FROM public.program_types t WHERE t.code = v_e.program_type;
    IF NEW.to_status = 'expired' AND v_e.expiry_type = 'calendar' AND coalesce(v_prot, true) AND NOT NEW.is_load
       AND NOT public.tenant_load_window_open(v_e.tenant_id) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('enrollment %s: a lapse cites its lapse notice (notice_communication_id); a reference and a date alone are for history loaded before go-live [N3] (v5.4.2-34, -33 R3)', v_e.id),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.fill_enrollment_event_notice() IS
    'v5.4.2-34 (N3). BEFORE INSERT on customer_program_enrollment_events, before -33''s guard (name order): a lapse''s lapse_notice communication fills notice_sent_on and notice_ref; once loads have closed, a protective calendar lapse cites one.';
CREATE TRIGGER a0_fill_enrollment_event_notice BEFORE INSERT ON public.customer_program_enrollment_events
    FOR EACH ROW EXECUTE FUNCTION public.fill_enrollment_event_notice();
ALTER TABLE public.customer_program_enrollment_events ENABLE ALWAYS TRIGGER a0_fill_enrollment_event_notice;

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
    NEW.recorded_at := pg_catalog.now();
    PERFORM 1 FROM public.customers k WHERE k.id = NEW.customer_id FOR NO KEY UPDATE;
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
    'v5.4.2-34 (P2). BEFORE INSERT on customer_delivery_consents: stamps the recorder and time; under the customer''s row lock, a withdrawal names a live grant of the same customer, channel and scope.';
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
    IF TG_OP = 'INSERT' OR NOT public.customer_consent_live(NEW.id, v_channel, 'bills', pg_catalog.now()) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('customer %s: electronic bill delivery (%s) is elected only with a live %s grant for bills; record the grant first [P3] (v5.4.2-34, Kyle R-6)',
                             NEW.id, NEW.billing_delivery_method, v_channel),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$fn$;
COMMENT ON FUNCTION public.enforce_delivery_election() IS
    'v5.4.2-34 (P3, Kyle R-3/R-6). BEFORE INSERT OR UPDATE OF billing_delivery_method on customers: an electronic election (email, both, portal_only) needs a live grant of its channel for bills; a new customer starts on mail.';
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
           AND NOT public.customer_consent_live(k.id, NEW.channel, 'bills', pg_catalog.now());
    END IF;
    RETURN NULL;
END;
$fn$;
COMMENT ON FUNCTION public.consent_withdrawal_forces_mail() IS
    'v5.4.2-34 (P3, Kyle R-6). AFTER INSERT on customer_delivery_consents: a withdrawal covering bills moves an election that needed that channel to mail when no other live grant covers it (a withdrawal always succeeds).';
CREATE TRIGGER z_consent_withdrawal_forces_mail AFTER INSERT ON public.customer_delivery_consents
    FOR EACH ROW EXECUTE FUNCTION public.consent_withdrawal_forces_mail();
ALTER TABLE public.customer_delivery_consents ENABLE ALWAYS TRIGGER z_consent_withdrawal_forces_mail;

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
-- ----------------------------------------------------------------------------
ALTER TABLE public.communications DISABLE TRIGGER a_enforce_communication;
ALTER TABLE public.communications DISABLE TRIGGER z_project_bill_sending;
INSERT INTO public.communications (tenant_id, customer_id, kind, channel, invoice_id, language, format, address_used,
                                   content_ref, content_sha256, sent_at, is_load, recorded_by)
SELECT i.tenant_id, i.customer_id, 'bill',
       CASE i.delivery_method WHEN 'email' THEN 'email' WHEN 'text_message' THEN 'text_message' WHEN 'portal_only' THEN 'portal' ELSE 'mail' END,
       i.id, coalesce(k.preferred_language, 'en'), 'standard', 'loaded at v5.4.2-34: address not recorded',
       i.pdf_url, i.pdf_sha256, i.sent_at, true, NULL
  FROM public.invoices i JOIN public.customers k ON k.id = i.customer_id
 WHERE i.sent_at IS NOT NULL AND (i.pdf_url IS NULL) = (i.pdf_sha256 IS NULL);
ALTER TABLE public.communications ENABLE ALWAYS TRIGGER a_enforce_communication;
ALTER TABLE public.communications ENABLE ALWAYS TRIGGER z_project_bill_sending;

-- @@INVARIANTS@@

-- ============================================================================
-- END PATCH v5.4.2-34
-- ============================================================================

COMMIT;
\endif

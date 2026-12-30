-- ============================================================================
-- PATCH v5.4.2-31 — franchise fees, keyed to the city as a place
--                    (r4, 2026-12-29; r1 to r3 frozen and reviewed the same day)
-- ============================================================================
-- Authority:   Kyle 2026-11-06 (GBM application/kyle-decisions-2026-11-06-
--              franchise-fee-base.md: two bases, no default; several rules a
--              city by customer class, no overlap; classes required); Kyle
--              2026-10-14 (answers 2 and 4: source and citation; the liability
--              only); Kyle D6-1, 2026-07-10 (one reference date, no
--              proration); Kyle 2026-09-02 (the size-tier defect); Ryan
--              2026-12-29 (a security deposit is in neither base; a bill stops
--              where a city has no row, on the period's first day too when a
--              row reads it); Ryan 2026-11-02 (AC-45: percent).
--              Board claim -31 (rates stream).
-- Design:      application/franchise-build-2026-12-29/v5.4.2-31-design.md;
--              rounds 2 to 4: v5.4.2-31-r2-plan.md, -r3-plan.md; sources
--              and triage: franchise-inventory.md; for the core:
--              contract-draft.md. All beside it.
-- Invariants:  CI-044 (the franchise fee traces to its city), the rule side.
--              It stays PARTIAL: the bill line's link to its row and the
--              liability by city and period are the money stream's.
--
-- What it does
--   1. franchise_fee_tariffs, on the rule-terms template, in place of
--      franchise_fee_rules (empty; keyed on a typed city name): one row per
--      utility, city (by kind and code), customer type, service and dates. A
--      row charges a percent of one of two bases, or states that none is
--      charged.
--   2. A city is not closed from under a fee row (at commit, as -30's levies).
--   3. franchise_fee_as_of(): the row in force on a date as known at an instant.
--   4. franchise_fee_setup_gaps(): what would stop a bill.
--   5. A bill's snapshot may cite a fee row or a tax levy: one in force on a
--      day of the bill or, for a correction, on the date the operator elected.
--
-- Known limits
--   L1. The bases, the reference date, the exclusions and the programs are
--       stated here and computed by the core. The database does not check a
--       fee line against its row until a line can name one (money stream).
--   L2. A template row's first day is never undone: a wrong row is closed no
--       earlier than the day after it starts (the template's range rule; the
--       same for every rule table). Where a row says period_start, that day
--       can decide a whole month's bill, and no later entry repairs it: hold
--       the bill for a reviewed repair.
--   L3. The setup report is a check before billing, never in place of the
--       core's own stop. It reads the premise's customer, that customer's type
--       and the meter's status as they stand now, against rows and places on
--       the date. It does not see: a service with no meter (nothing else
--       records that a premise takes a service); a meter inactive or removed;
--       which of a utility's systems serves a premise (-16, R21), so a row for
--       one system it runs answers for the service.
--   L4. A row, or a close, recorded by a transaction still open at a bill's
--       instant can be seen by a later replay and not by the bill (-30 limit
--       L7; AC-47). A citation of a row so closed is refused where the close
--       leaves it in force on none of the bill's days nor on its rate date;
--       otherwise it is accepted, and a replay differs.
--   L5. A citation proves the row could be read for the bill, on the day it is
--       written: not that the run read it, nor that its city, customer type or
--       service is the bill's (L1). A correction may cite a row of its own
--       period as well as one of its elected date. Any other bill's days run to
--       its invoice date, so one dated long after its period (a credit memo, a
--       late bill) may cite a row begun since. A draft's invoice date can still
--       move after; the core settles it before citing.
--
-- Preconditions: franchise_fee_rules holds no row (each would need its city,
-- base and classes decided, not guessed). On a re-apply it is already gone.
-- ============================================================================

BEGIN;

DO $pre31$
DECLARE
    v integer;
BEGIN
    IF current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION 'v5.4.2-31: run under READ COMMITTED (got %)', current_setting('transaction_isolation');
    END IF;
    IF to_regclass('public.franchise_fee_rules') IS NOT NULL THEN
        LOCK TABLE public.franchise_fee_rules IN ACCESS EXCLUSIVE MODE;
        SELECT count(*) INTO v FROM public.franchise_fee_rules;
        IF v > 0 THEN
            RAISE EXCEPTION 'v5.4.2-31 precondition: % franchise fee rule(s) exist, naming their city by text; each needs its city, base and customer types decided (Kyle 2026-11-06), not guessed', v;
        END IF;
    END IF;
END
$pre31$;

-- ----------------------------------------------------------------------------
-- 1. The fee rows
-- ----------------------------------------------------------------------------
DO $schema31$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.rule_term_schemas WHERE terms_kind = 'franchise_fee' AND terms_version = 1) THEN
    INSERT INTO public.rule_term_schemas (terms_kind, terms_version, rule_role, json_schema, introduced_on, description, source_note)
    VALUES ('franchise_fee', 1, 'tariff', $schema${
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://tally-utility/law/franchise/franchise_fee.v1.schema.json",
  "title": "Franchise fee, version 1",
  "description": "What a utility charges one customer type for one city's franchise fee, or that it charges none: the rate in percent, which lines it is charged on, the riders and programs left out, the day that decides the rate, and its source (Kyle 2026-11-06; D6-1). The core works the fee out.",
  "oneOf": [
    {
      "$ref": "#/$defs/fee_charged"
    },
    {
      "$ref": "#/$defs/fee_none"
    }
  ],
  "$defs": {
    "citation": {
      "type": "string",
      "pattern": "[A-Za-z0-9]"
    },
    "source_kind": {
      "description": "agreement: a fee paid under a contract with the city (a city-owned system serving inside another city; Tax Code 182.026).",
      "type": "string",
      "enum": [
        "ordinance",
        "agreement",
        "statute",
        "tariff"
      ]
    },
    "fee_none": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "charged",
        "source_kind",
        "citation"
      ],
      "properties": {
        "charged": {
          "type": "string",
          "const": "none"
        },
        "source_kind": {
          "$ref": "#/$defs/source_kind"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        }
      }
    },
    "fee_charged": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "charged",
        "rate_percent",
        "base",
        "excluded_rate_items",
        "exempt_programs",
        "reference_date",
        "source_kind",
        "citation"
      ],
      "properties": {
        "charged": {
          "type": "string",
          "const": "percent"
        },
        "rate_percent": {
          "description": "Percent, at most four decimals (checked by the table's insert check); 2 means 2 percent. Not capped at Tax Code 182.025's 2: a contract may pay more (182.026(b)(2)).",
          "type": "number",
          "exclusiveMinimum": 0,
          "maximum": 100
        },
        "base": {
          "description": "gas_sales: customer charge, usage, gas cost, riders, a minimum-bill top-up. all_billed_lines: those and every fee and other charge. Never a tax, the franchise fee itself or a security deposit.",
          "type": "string",
          "enum": [
            "gas_sales",
            "all_billed_lines"
          ]
        },
        "excluded_rate_items": {
          "description": "The utility's rate item codes left out of the base. Empty: none. A rider excluded from every tax base (the pipeline safety fee) is out without being named.",
          "type": "array",
          "uniqueItems": true,
          "items": {
            "type": "string",
            "pattern": "[A-Za-z0-9]"
          }
        },
        "exempt_programs": {
          "description": "Assistance programs whose customers are not charged. Empty: none.",
          "type": "array",
          "uniqueItems": true,
          "items": {
            "type": "string",
            "pattern": "^[a-z][a-z0-9_]*$"
          }
        },
        "reference_date": {
          "description": "The one day of the billing period whose city and row decide the fee (D6-1: no proration).",
          "type": "string",
          "enum": [
            "period_end",
            "period_start"
          ]
        },
        "source_kind": {
          "$ref": "#/$defs/source_kind"
        },
        "citation": {
          "$ref": "#/$defs/citation"
        },
        "remittance_frequency": {
          "description": "Information only: payments to the city stay in the utility's own accounting.",
          "type": "string",
          "enum": [
            "monthly",
            "quarterly",
            "annually"
          ]
        }
      }
    }
  }
}$schema$::jsonb, DATE '2026-12-29',
            'Franchise fee: what the utility charges one customer type for one city''s franchise fee, or that it charges none',
            'application/franchise-build-2026-12-29/v5.4.2-31-design.md section 2 (v5.4.2-31)');
    INSERT INTO public.rule_term_facets (terms_kind, terms_version, facet_name, facet_type, json_path, vocabulary_table, vocabulary_column, vocabulary_scope, description) VALUES
        ('franchise_fee', 1, 'exempt_program_codes', 'text[]', '$.exempt_programs[*]', 'public.program_types', 'code', NULL,
         'The assistance programs whose customers the franchise fee is not charged: each a program_types row. Empty when the row names none, or charges none.');
    END IF;
END
$schema31$;

CREATE TABLE IF NOT EXISTS public.franchise_fee_tariffs (
    id                   uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id            uuid NOT NULL,
    state_code           text NOT NULL,
    service_type         text NOT NULL,
    system_kind          text NOT NULL,
    place_kind           text NOT NULL,
    place_code           text NOT NULL,
    customer_type        text NOT NULL,
    effective_from       date NOT NULL,
    effective_to         date,
    tariff_reference     text NOT NULL,
    terms_kind           text NOT NULL,
    terms_version        integer NOT NULL,
    terms_source         text NOT NULL,
    terms                jsonb NOT NULL,
    exempt_program_codes text[] NOT NULL,
    created_at           timestamp with time zone DEFAULT now() NOT NULL,
    recorded_txid        bigint,
    created_by           uuid,
    closed_at            timestamp with time zone,
    closed_by            uuid,
    CONSTRAINT franchise_fee_tariffs_pkey PRIMARY KEY (id),
    CONSTRAINT franchise_fee_tariffs_place_kind_fkey FOREIGN KEY (place_kind) REFERENCES public.place_kinds (kind_code),
    CONSTRAINT franchise_fee_tariffs_customer_type_check CHECK ((customer_type = ANY (ARRAY['residential'::text, 'commercial'::text, 'small_commercial'::text,
        'large_commercial'::text, 'industrial'::text, 'government'::text, 'wholesale'::text])))
);

CREATE OR REPLACE FUNCTION public.franchise_fee_insert_check(p_row jsonb) RETURNS void
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
DECLARE
    v_cover   datemultirange;
    v_range   daterange := daterange((p_row ->> 'effective_from')::date, (p_row ->> 'effective_to')::date, '[)');
    v_rate    numeric := (p_row -> 'terms' ->> 'rate_percent')::numeric;
    v_missing text;
    v_place   uuid;
    v_locked  uuid[] := ARRAY[]::uuid[];
    v_now     uuid[];
BEGIN
    IF NOT public.is_platform_admin() AND (p_row ->> 'tenant_id')::uuid IS DISTINCT FROM public.get_user_tenant_id()
       AND NOT coalesce((SELECT r.rolsuper OR r.rolbypassrls FROM pg_catalog.pg_roles r WHERE r.rolname = current_user), false) THEN
        RAISE EXCEPTION USING
            MESSAGE = 'new row violates row-level security policy for table "franchise_fee_tariffs": a utility writes its own franchise fees only (v5.4.2-31)',
            ERRCODE = 'insufficient_privilege';
    END IF;
    IF p_row ->> 'place_kind' <> 'municipality' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('franchise fee: a franchise fee is a city''s (place kind municipality), not a %s''s (v5.4.2-31)', p_row ->> 'place_kind'),
            ERRCODE = 'check_violation';
    END IF;
    IF v_rate IS DISTINCT FROM round(v_rate, 4) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('franchise fee: a rate carries at most four decimals, in percent (AC-45); got %s (v5.4.2-31)', v_rate),
            ERRCODE = 'check_violation';
    END IF;
    IF p_row -> 'terms' ->> 'base' = 'gas_sales' AND p_row ->> 'service_type' <> 'gas' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('franchise fee: base gas_sales is for gas service, not %s (v5.4.2-31)', p_row ->> 'service_type'),
            ERRCODE = 'check_violation';
    END IF;
    -- A rate item's code never changes and is never deleted (-03), so a code
    -- found here stays the utility's.
    SELECT string_agg(c, ', ' ORDER BY c) INTO v_missing
      FROM jsonb_array_elements_text(coalesce(p_row -> 'terms' -> 'excluded_rate_items', '[]'::jsonb)) c
     WHERE NOT EXISTS (SELECT 1 FROM public.rate_items i WHERE i.tenant_id = (p_row ->> 'tenant_id')::uuid AND i.item_code = c);
    IF v_missing IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('franchise fee: excluded_rate_items names %s, not a rate item of this utility (v5.4.2-31)', v_missing),
            ERRCODE = 'foreign_key_violation';
    END IF;
    -- The city, by kind and code in the row's state: its rows together cover
    -- the fee's dates. As tax_levy_insert_check (-30): each row's lock is taken
    -- shared first, so a close of it waits for this row's commit and then sees
    -- it (section 2); a row of the code committed while this waited was never
    -- locked, so it is not trusted and the writer retries.
    PERFORM public.assert_place_read_committed('recording a franchise fee');
    FOR v_place IN SELECT p.id FROM public.places p
                    WHERE p.kind_code = p_row ->> 'place_kind' AND p.state_code = p_row ->> 'state_code' AND p.place_code = p_row ->> 'place_code'
                    ORDER BY p.id LOOP
        PERFORM pg_advisory_xact_lock_shared(public.place_lock_key(v_place));
        v_locked := v_locked || v_place;
    END LOOP;
    SELECT coalesce(array_agg(p.id ORDER BY p.id), ARRAY[]::uuid[]) INTO v_now FROM public.places p
     WHERE p.kind_code = p_row ->> 'place_kind' AND p.state_code = p_row ->> 'state_code' AND p.place_code = p_row ->> 'place_code';
    IF v_now <> v_locked THEN
        RAISE EXCEPTION USING
            MESSAGE = format('franchise fee: the rows of %s in %s changed while this waited; retry (v5.4.2-31)', p_row ->> 'place_code', p_row ->> 'state_code'),
            ERRCODE = 'serialization_failure';
    END IF;
    SELECT range_agg(daterange(p.effective_from, p.effective_to, '[)')) INTO v_cover
      FROM public.places p WHERE p.id = ANY (v_locked);
    IF v_cover IS NULL OR NOT v_cover @> v_range THEN
        RAISE EXCEPTION USING
            MESSAGE = format('franchise fee: no city %s in %s is in force over the whole of %s (its rows: %s; v5.4.2-31)',
                             p_row ->> 'place_code', p_row ->> 'state_code', v_range, coalesce(v_cover::text, 'none')),
            ERRCODE = 'check_violation';
    END IF;
END;
$$;
COMMENT ON FUNCTION public.franchise_fee_insert_check(jsonb) IS
    'v5.4.2-31. The area predicate of franchise_fee_tariffs (rule_tables.insert_check), over the new row with its document: the writer is the row''s own utility; the place is a municipality of the row''s state in force over the row''s dates (locked shared against a close); the rate has at most four decimals; base gas_sales only on gas; every excluded rate item is one of the utility''s own.';

DO $reg31$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.rule_tables WHERE table_name = 'public.franchise_fee_tariffs'::regclass) THEN
        PERFORM public.rule_table_register('public.franchise_fee_tariffs', 'tariff', 'franchise_fee', ARRAY['place_kind', 'place_code', 'customer_type'],
                                           ARRAY['exempt_program_codes'], NULL, 'public.franchise_fee_insert_check(jsonb)');
    END IF;
END
$reg31$;
REVOKE ALL ON FUNCTION public.franchise_fee_insert_check(jsonb) FROM PUBLIC, tally_core;
GRANT EXECUTE ON FUNCTION public.franchise_fee_insert_check(jsonb) TO tally_app;
COMMENT ON TABLE public.franchise_fee_tariffs IS
    'v5.4.2-31 (Kyle 2026-11-06; Ryan 2026-12-29), on the rule-terms convention; replaces franchise_fee_rules, which named its city by text. The utility''s own record of a city''s franchise fee, per (tenant, state, service, system, place kind and code, customer type, dates): one franchise_fee document, charged (rate in percent, base, excluded riders, exempt programs, reference date, source and citation) or stated as none. One row per customer type: an ordinance covering several types is a row for each. No row for a customer''s type in a city is a setup error that stops the bill, never a zero; a spared type, and a city-owned system''s own city (Tax Code 182.026(a)), are rows stating none, and so is the time before a fee began. Never edited; closed once, stamped; a change is a close and a successor. Read through franchise_fee_as_of(); what is missing: franchise_fee_setup_gaps().';

-- ----------------------------------------------------------------------------
-- 2. A city is not closed from under a fee row
-- ----------------------------------------------------------------------------
-- At commit, as check_place_levy_coverage (-30): a succession is a close and
-- then a successor row. The closer holds the place's exclusive lock until
-- commit; a fee row's insert takes it shared, so the two serialise.
CREATE OR REPLACE FUNCTION public.check_place_franchise_coverage() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
DECLARE
    v_fee uuid;
    v_sees_all boolean;
BEGIN
    SELECT r.rolsuper OR r.rolbypassrls INTO v_sees_all FROM pg_catalog.pg_roles r WHERE r.rolname = current_user;
    IF v_sees_all IS NOT TRUE THEN
        RAISE EXCEPTION USING
            MESSAGE = format('place %s: its close is checked against every tenant''s franchise fees, which needs a role that sees them all (superuser or BYPASSRLS); %s does not (v5.4.2-31)', OLD.id, current_user),
            ERRCODE = 'insufficient_privilege';
    END IF;
    SELECT t.id INTO v_fee FROM public.franchise_fee_tariffs t
     WHERE t.place_kind = OLD.kind_code AND t.state_code = OLD.state_code AND t.place_code = OLD.place_code
       AND NOT coalesce((SELECT range_agg(daterange(p.effective_from, p.effective_to, '[)')) FROM public.places p
                          WHERE p.kind_code = t.place_kind AND p.state_code = t.state_code AND p.place_code = t.place_code)
                        @> daterange(t.effective_from, t.effective_to, '[)'), false)
     ORDER BY t.id LIMIT 1;
    IF v_fee IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('place %s: closed at %s, a franchise fee row %s of %s runs past what the city''s rows cover; add the successor row in the same transaction, or have the utility close its row first (v5.4.2-31)',
                             OLD.id, NEW.effective_to, v_fee, OLD.place_code),
            ERRCODE = 'restrict_violation';
    END IF;
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION public.check_place_franchise_coverage() IS
    'v5.4.2-31. Deferred (at commit) AFTER UPDATE OF effective_to on places, every role: after a city row''s close, every franchise fee row of its state and code must still be covered by that code''s rows. A succession in one transaction passes; a dissolution waits for the utility''s close of its row.';
REVOKE ALL ON FUNCTION public.check_place_franchise_coverage() FROM PUBLIC;
DROP TRIGGER IF EXISTS z_check_place_franchise_coverage ON public.places;
CREATE CONSTRAINT TRIGGER z_check_place_franchise_coverage AFTER UPDATE OF effective_to ON public.places
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION public.check_place_franchise_coverage();
ALTER TABLE public.places ENABLE ALWAYS TRIGGER z_check_place_franchise_coverage;

-- ----------------------------------------------------------------------------
-- 3. Reading a fee row
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.franchise_fee_as_of(p_tenant_id uuid, p_state_code text, p_place_kind text, p_place_code text, p_customer_type text,
                                                      p_service_type text, p_system_kind text, p_on date, p_recorded_at timestamp with time zone)
    RETURNS SETOF public.franchise_fee_tariffs
    LANGUAGE plpgsql STABLE
    SET search_path = public, pg_temp
    AS $$
DECLARE
    v_n integer;
BEGIN
    IF p_tenant_id IS NULL OR p_state_code IS NULL OR p_place_kind IS NULL OR p_place_code IS NULL OR p_customer_type IS NULL
       OR p_service_type IS NULL OR p_system_kind IS NULL OR p_on IS NULL OR p_recorded_at IS NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = 'franchise_fee_as_of: every argument is required — never default to today or to now() (v5.4.2-31)',
            ERRCODE = 'null_value_not_allowed';
    END IF;
    RETURN QUERY
    SELECT t.* FROM public.franchise_fee_tariffs t
     WHERE t.tenant_id = p_tenant_id AND t.state_code = p_state_code AND t.place_kind = p_place_kind AND t.place_code = p_place_code
       AND t.customer_type = p_customer_type AND t.service_type = p_service_type AND t.system_kind = p_system_kind
       AND t.created_at <= p_recorded_at
       AND daterange(t.effective_from, public.end_as_known(t.effective_to, t.closed_at, p_recorded_at), '[)') @> p_on;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    IF v_n > 1 THEN
        RAISE EXCEPTION USING
            MESSAGE = format('franchise_fee_as_of: %s rows of %s for %s in force on %s as known at %s (v5.4.2-31)', v_n, p_place_code, p_customer_type, p_on, p_recorded_at),
            ERRCODE = 'cardinality_violation';
    END IF;
END;
$$;
COMMENT ON FUNCTION public.franchise_fee_as_of(uuid, text, text, text, text, text, text, date, timestamp with time zone) IS
    'v5.4.2-31. The franchise fee row of a utility for a city (by kind and code) and customer type, in force on p_on as known at p_recorded_at: recorded by then, its end only if its close was recorded by then. Every argument required. No row means nobody recorded one: the core stops the bill (Ryan 2026-12-29), never bills zero, on the period''s first day as on its last; a row stating none is the zero. Two rows (overlapping writers, as known between them) refuse with 21000.';

-- What would stop a bill. Read as the caller: a utility sees its own.
CREATE OR REPLACE FUNCTION public.franchise_fee_setup_gaps(p_tenant_id uuid, p_on date)
    RETURNS TABLE (gap text, service_type text, state_code text, place_code text, place_name text, customer_type text, premises integer)
    LANGUAGE plpgsql STABLE
    SET search_path = public, pg_temp
    AS $$
BEGIN
    IF p_tenant_id IS NULL OR p_on IS NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = 'franchise_fee_setup_gaps: the utility and the date are required (v5.4.2-31)',
            ERRCODE = 'null_value_not_allowed';
    END IF;
    RETURN QUERY
    WITH served AS (      -- a premise and service with a meter that bills (a failed one, or one out for a test, still does), and its customer's type
        SELECT DISTINCT l.id AS premise, m.service_type AS service, upper(btrim(l.state)) AS state, c.customer_type AS ctype
          FROM public.service_locations l
          JOIN public.customers c ON c.id = l.customer_id
          JOIN public.meters m ON m.location_id = l.id AND m.status IN ('active', 'failed', 'testing')
         WHERE l.tenant_id = p_tenant_id
    ), status AS (        -- where the premise stands: in a city, or in ground outside every city
        SELECT s.premise, s.service, s.state, s.ctype, w.kind_code AS kind, w.place_code AS code, w.name AS pname
          FROM served s
          LEFT JOIN LATERAL (
              SELECT p.kind_code, p.place_code, p.name
                FROM public.premise_place_memberships pm
                JOIN public.places p ON p.id = pm.place_id
               WHERE pm.service_location_id = s.premise AND pm.axis = 'regulatory' AND pm.relation = 'within' AND pm.voided_at IS NULL
                 AND pm.exclusivity_group = 'municipal_status'
                 AND daterange(pm.valid_from, pm.valid_to, '[)') @> p_on) w ON true      -- its place is of the premise's state and in force throughout it (-16)
    )
    SELECT 'no_city_status'::text, x.service, x.state, NULL::text, NULL::text, NULL::text, count(*)::integer
      FROM status x WHERE x.kind IS NULL
     GROUP BY x.service, x.state
    UNION ALL
    SELECT 'no_fee_row'::text, x.service, x.state, x.code, x.pname, x.ctype, count(*)::integer
      FROM status x
     WHERE x.kind = 'municipality'
       AND NOT EXISTS (SELECT 1 FROM public.franchise_fee_tariffs t
                        WHERE t.tenant_id = p_tenant_id AND t.state_code = x.state AND t.service_type = x.service
                          AND t.place_kind = 'municipality' AND t.place_code = x.code AND t.customer_type = x.ctype
                          AND daterange(t.effective_from, t.effective_to, '[)') @> p_on
                          -- a row for a system the utility does not run answers for nothing
                          AND EXISTS (SELECT 1 FROM public.utility_service_profiles u
                                       WHERE u.tenant_id = p_tenant_id AND u.state_code = t.state_code AND u.service_type = t.service_type
                                         AND u.system_kind = t.system_kind AND u.voided_at IS NULL
                                         AND daterange(u.effective_from, u.effective_to, '[)') @> p_on))
     GROUP BY x.service, x.state, x.code, x.pname, x.ctype
     ORDER BY 1, 2, 3, 4, 6;
END;
$$;
COMMENT ON FUNCTION public.franchise_fee_setup_gaps(uuid, date) IS
    'v5.4.2-31 (Ryan 2026-12-29: a bill stops where a city has no row). What would stop a bill on p_on, counted in premises whose meter is active, failed or testing: no_fee_row, a city and customer type with no franchise fee row in force for a system the utility runs (a row that is there does not count where the utility has no service profile for its state, service and system in force on p_on: record the profile, not the row again); no_city_status, premises with nothing recorded on the regulatory axis about being in a city or outside every city. The premise''s customer, that customer''s type and the meter''s status are as they stand now. It does not see a service with no meter. Run it as the utility (another''s id returns nothing), for the last day of the first billed period and, where a row says period_start, its first day.';

REVOKE ALL ON FUNCTION public.franchise_fee_as_of(uuid, text, text, text, text, text, text, date, timestamp with time zone),
                       public.franchise_fee_setup_gaps(uuid, date) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.franchise_fee_as_of(uuid, text, text, text, text, text, text, date, timestamp with time zone),
                          public.franchise_fee_setup_gaps(uuid, date) TO tally_app, tally_core;

-- ----------------------------------------------------------------------------
-- 4. A bill's snapshot cites a fee row or a tax levy
-- ----------------------------------------------------------------------------
ALTER TABLE public.invoice_snapshot_references DROP CONSTRAINT IF EXISTS invoice_snapshot_references_source_table_check;
ALTER TABLE public.invoice_snapshot_references ADD CONSTRAINT invoice_snapshot_references_source_table_check CHECK ((source_table = ANY (ARRAY[
    'rate_schedule_versions'::text, 'wna_zone_versions'::text, 'rate_item_versions'::text, 'rate_schedule_items'::text, 'customer_tax_exemptions'::text,
    'wna_monthly_adjustments'::text, 'regulatory_surcharge_rules'::text, 'franchise_fee_tariffs'::text, 'tax_levies'::text])));

CREATE OR REPLACE FUNCTION public.validate_snapshot_reference() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
DECLARE
    v_snap    public.invoice_calculation_snapshots%ROWTYPE;
    v_inv     public.invoices%ROWTYPE;
    v_to      date;
    v_visible boolean;
BEGIN
    SELECT * INTO v_snap FROM public.invoice_calculation_snapshots s WHERE s.id = NEW.snapshot_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION USING
            MESSAGE = format('snapshot reference rejected: snapshot %s not found (or not visible to this tenant)', NEW.snapshot_id),
            ERRCODE = 'foreign_key_violation';
    END IF;
    IF v_snap.tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION USING
            MESSAGE = 'snapshot reference rejected: tenant_id must equal the snapshot''s tenant',
            ERRCODE = 'check_violation';
    END IF;
    SELECT i.* INTO v_inv FROM public.invoices i WHERE i.id = v_snap.invoice_id FOR SHARE;
    IF NOT FOUND THEN      -- r2: never read a bill that is not there as one without dates
        RAISE EXCEPTION USING
            MESSAGE = format('snapshot reference rejected: invoice %s of snapshot %s not found (or not visible to this tenant) (v5.4.2-31)', v_snap.invoice_id, NEW.snapshot_id),
            ERRCODE = 'foreign_key_violation';
    END IF;
    IF public.is_invoice_issued(v_inv.status) THEN
        RAISE EXCEPTION USING
            MESSAGE = 'snapshot reference rejected: the invoice is issued and its snapshot is frozen (CI-015)',
            ERRCODE = 'check_violation';
    END IF;
    -- v5.4.2-31: rule-template rows (created_at, closed_at, effective_from/to).
    -- A closed row still governs the days before its end, so a close does not
    -- hide it: the row was recorded by the snapshot's instant and, as known
    -- then, is in force on some day of the bill (its period, to its invoice
    -- date when later) or on the snapshot's valid_at: the period's end, or the
    -- date a correction's operator elected (AC-31; r2). A correction is dated
    -- when it is written, long after its period, so its days end with its
    -- period (r3). Which day decides is the core's.
    IF NEW.source_table = ANY (ARRAY['franchise_fee_tariffs', 'tax_levies']) THEN
        IF v_inv.period_end < v_inv.period_start THEN
            RAISE EXCEPTION USING
                MESSAGE = format('snapshot reference rejected: invoice %s has a period that ends (%s) before it starts (%s) (v5.4.2-31)', v_inv.invoice_number, v_inv.period_end, v_inv.period_start),
                ERRCODE = 'check_violation';
        END IF;
        v_to := CASE WHEN v_inv.invoice_type = 'correction' THEN v_inv.period_end ELSE greatest(v_inv.period_end, v_inv.invoice_date) END;
        EXECUTE format(
            'SELECT k.span && daterange($4, $5, ''[]'') OR k.span @> $6
               FROM public.%I r, LATERAL (SELECT daterange(r.effective_from, public.end_as_known(r.effective_to, r.closed_at, $3), ''[)'') AS span) k
              WHERE r.id = $1 AND r.tenant_id = $2 AND r.created_at <= $3', NEW.source_table)
        INTO v_visible
        USING NEW.source_row_id, NEW.tenant_id, v_snap.recorded_at, v_inv.period_start, v_to, v_snap.valid_at;
        IF v_visible IS NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('snapshot reference rejected: %s row %s was not recorded by %s in this tenant — the run could not have read it (AC-15 / CI-003; v5.4.2-31)', NEW.source_table, NEW.source_row_id, v_snap.recorded_at),
                ERRCODE = 'check_violation';
        ELSIF NOT v_visible THEN
            RAISE EXCEPTION USING
                MESSAGE = format('snapshot reference rejected: %s row %s is not in force on any day of the bill, %s to %s, nor on its rate date %s (v5.4.2-31)', NEW.source_table, NEW.source_row_id, v_inv.period_start, v_to, v_snap.valid_at),
                ERRCODE = 'check_violation';
        END IF;
        RETURN NEW;
    END IF;
    -- The cited row must have been OPEN on the transaction-time axis at the
    -- snapshot's recorded_at, in the same tenant (each of these tables carries
    -- recorded_at / recorded_until). The table name is re-checked here
    -- because this BEFORE trigger runs before the CHECK constraint would.
    IF NEW.source_table <> ALL (ARRAY['rate_schedule_versions', 'wna_zone_versions', 'rate_item_versions',
                                      'rate_schedule_items', 'customer_tax_exemptions', 'wna_monthly_adjustments',
                                      'regulatory_surcharge_rules']) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('snapshot reference rejected: %L is not one of the nine reference tables a snapshot cites (invoice_snapshot_references_source_table_check)', NEW.source_table),
            ERRCODE = 'check_violation';
    END IF;
    EXECUTE format(
        'SELECT EXISTS (SELECT 1 FROM public.%I r WHERE r.id = $1 AND r.tenant_id = $2 AND r.recorded_at IS NOT NULL AND r.recorded_at <= $3 AND (r.recorded_until IS NULL OR r.recorded_until > $3))',
        NEW.source_table)
    INTO v_visible
    USING NEW.source_row_id, NEW.tenant_id, v_snap.recorded_at;
    IF NOT v_visible THEN
        RAISE EXCEPTION USING
            MESSAGE = format('snapshot reference rejected: %s row %s was not an open assertion at recorded_at %s in this tenant — the run could not have read it at that coordinate (AC-15 / CI-003)', NEW.source_table, NEW.source_row_id, v_snap.recorded_at),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION public.validate_snapshot_reference() IS
    'A-3 (v5.4.2-04; re-issued v5.4.2-07 for regulatory_surcharge_rules, v5.4.2-31 for the rule-template tables): BEFORE INSERT on invoice_snapshot_references — the snapshot and its invoice exist in this tenant and the invoice is not issued; source_table is one of nine. A row of the seven recorded_at tables was an open assertion at the snapshot''s recorded_at in the same tenant. A franchise_fee_tariffs or tax_levies row was recorded by that instant in the same tenant and, as known then, is in force on some day from the bill''s first day to the later of its last day and its invoice date (a correction''s: to its last day), or on the snapshot''s valid_at (a correction''s elected date); a later close does not refuse it.';
COMMENT ON TABLE public.invoice_snapshot_references IS
    'Provenance for a calculation snapshot (v5.4.2-04, A-3 → A-1; -07 adds regulatory_surcharge_rules, -31 franchise_fee_tariffs in place of franchise_fee_rules, and tax_levies): each row cites one dated reference row the calculation read. The guard proves the citation was readable at the snapshot''s recorded_at in the same tenant (validate_snapshot_reference). "Which rows did this bill use, and were they really what we knew then?" is answerable from this table; the values themselves are in the snapshot sections. Optional per snapshot; same immutability as the snapshot.';

-- ----------------------------------------------------------------------------
-- 5. The old table and its lookup by a typed city name
-- ----------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.franchise_fee_as_of(uuid, text, date, timestamp with time zone);
DROP TABLE IF EXISTS public.franchise_fee_rules;
COMMENT ON COLUMN public.service_locations.franchise_city IS
    'As entered; no fee, tax or rule reads it (v5.4.2-31). A premise''s franchise fee follows the city it is recorded within, on the regulatory axis (premise_place_memberships), and that city''s franchise_fee_tariffs row.';
COMMENT ON COLUMN public.service_locations.inside_city_limits IS
    'As entered, and true unless changed, so it proves nothing; no fee, tax or rule reads it (v5.4.2-31). Whether a premise is in a city is its recorded place membership (premise_place_memberships).';
COMMENT ON COLUMN public.rate_schedule_versions.franchise_city IS
    'As entered; no franchise fee reads it (v5.4.2-31): the premise''s own city decides the fee, never its schedule''s.';
COMMENT ON COLUMN public.invoice_calculation_snapshots.tax_inputs IS
    'v1 keys: jurisdictions[] (each: jurisdiction_id, authority, rate, taxable_base), exemptions[] (each: customer_tax_exemption_id, exemption_type), franchise_fees[] (each: franchise_fee_tariff_id, rate, base; since v5.4.2-31 the id is a franchise_fee_tariffs row). Supersedes invoices.tax_breakdown as the input record (tax_breakdown remains the display record).';

COMMENT ON FUNCTION public.get_correction_rate_date(uuid, uuid) IS
    'Returns the rate effective date ceiling for Phase 5 of a correction billing run — the operator''s recorded valid-time election. Resolution: custom date > per-target historical/current > run-level default. Pass the returned date to all rate_item, rate_schedule_item and wna_monthly_adjustments queries as: WHERE effective_date <= get_correction_rate_date(...); and, since v5.4.2-31, to franchise_fee_as_of() and tax_levy_as_of() as their p_on (franchise_fee_rules is gone). SECURITY INVOKER since v5.4.2-11 (was DEFINER, which resolved ANY tenant''s election from a bare id pair): RLS now scopes it, and a target that is not visible returns NULL exactly as an absent one does. Returns NULL if the target is not found or not visible — the billing engine must substitute and log, never pass this NULL into a *_as_of helper (those RAISE on a NULL coordinate). The v5.4.2-10 caller, calculation_snapshot_coordinate_violation(), has already proved the run, the replaced invoice and the target row visible under the writer''s own rights before consulting this resolver.';

-- ----------------------------------------------------------------------------
-- 6. The standing invariants
-- ----------------------------------------------------------------------------
DO $inv31$
BEGIN
    PERFORM public.assert_tenant_isolation_invariants();
    PERFORM public.assert_rule_table_invariants();
    PERFORM public.assert_no_hard_delete_invariants();
    RAISE NOTICE 'v5.4.2-31: tenant isolation, rule-table and no-delete invariants hold';
END
$inv31$;

COMMIT;

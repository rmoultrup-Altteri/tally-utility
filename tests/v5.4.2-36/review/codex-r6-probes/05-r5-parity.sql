-- SOURCE ONLY: not executed by Codex. Run as owner on a fresh clone of tally
-- with frozen r6 applied and TEMP revoked from PUBLIC, tally_app, tally_core.
-- Fixture backdating/bypasses are owner-only. Every change rolls back.
\set ON_ERROR_STOP 1
-- v5.4.2-36: random families of bills. The day and the due date a bill reads must be
-- exactly what -35's own body gives for its "ordinary twin": the same bills without
-- those that never went out (r3; Ryan 2026-12-29, the date on a bill never sent counts
-- nowhere). In the twin the first bill sent is the original and every other bill
-- replaces it, which is all that -35 reads of a chain; in a family where nothing went
-- out, each bill stands alone. A family is a tree of 1 to 7 bills (any earlier bill
-- may be the one replaced), for the bill asked about and, half the time, a second one
-- for the bill named. Bills of one instant, and instants at midnight UTC, are common.
-- Some are credit memos, which are never the first bill, nor is what replaces one (r5);
-- some were loaded as issued with no sending on record: such a bill went out as soon as
-- the nearest bill above it that did (r5). Some bills are cancelled, before or after they
-- went out, or held (r6).
-- Run on a clone with -36, rolled back; it stops at the first line that fails:
--   psql -U tally -d <db> -v N=20000 -f chains-36.sql     (N defaults to 2000)
\set ON_ERROR_STOP 1
\if :{?N}
\else
  \set N 2000
\endif
BEGIN;
SELECT setseed(0.36);
CREATE FUNCTION pg_temp.today() RETURNS date LANGUAGE sql STABLE AS $$ SELECT (now() AT TIME ZONE 'UTC')::date $$;
CREATE FUNCTION pg_temp.k(p text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('rv36/' || p)::uuid $$;
-- an instant on that day: just after midnight, noon, or just before midnight; never later than now
CREATE FUNCTION pg_temp.at(p_off int, p_t int) RETURNS timestamptz LANGUAGE sql STABLE AS $$
  SELECT least(now() - interval '1 second', ((pg_temp.today() + p_off)::timestamp + (ARRAY[interval '0', interval '30 seconds', interval '12 hours', interval '23 hours 59 minutes 30 seconds'])[1 + p_t]) AT TIME ZONE 'UTC') $$;
CREATE FUNCTION pg_temp.expect(p_label text, p_n bigint) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_n <> 0 THEN RAISE EXCEPTION 'FAIL %: %', p_label, p_n; END IF;
  RAISE NOTICE 'PASS %', p_label;
END $$;

CREATE TEMP TABLE scn AS
SELECT g AS n, 1 + floor(random()*7)::int AS len, random() < 0.5 AS other,       -- other: the bill named is of a second family
       (ARRAY['one_bill','this_and_later'])[1 + (random() < 0.7)::int] AS scope,
       random() < 0.95 AS same_loc, random() < 0.95 AS has_line,
       -floor(random()*9)::int AS req_off, pg_temp.at(-floor(random()*9)::int, floor(random()*4)::int) AS asked_at,
       CASE WHEN random() < 0.65 THEN pg_temp.at(-floor(random()*9)::int, floor(random()*4)::int) END AS ended_at
  FROM generate_series(1, :N) g;
CREATE TEMP TABLE bills AS                                                       -- family 0: asked about; 1: a second one
SELECT s.n, f.fam, k AS pos, pg_temp.k(s.n || '/' || f.fam || '/' || k) AS id,
       CASE WHEN k > 1 THEN 1 + floor(random()*(k - 1))::int END AS parent,
       pg_temp.today() + (floor(random()*15)::int - 10) AS invoice_date,
       CASE WHEN random() < CASE WHEN k <= u.lead THEN 1 ELSE 0.3 END THEN NULL
            ELSE pg_temp.at(-floor(random()*9)::int, floor(random()*4)::int) END AS sent
  FROM scn s CROSS JOIN LATERAL (SELECT 0 AS fam, s.len AS len UNION ALL SELECT 1, 1 + floor(random()*4 + s.n*0)::int WHERE s.other) f
  CROSS JOIN LATERAL (SELECT floor(random()*3.3 + f.fam*0 + s.n*0)::int AS lead) u   -- up to three in a row never sent
  CROSS JOIN LATERAL generate_series(1, f.len) k;
ALTER TABLE bills ADD memo boolean, ADD loaded boolean;
UPDATE bills SET memo = false;
UPDATE bills SET loaded = sent IS NULL AND NOT memo AND random() < 0.2;
-- path: the instants of the bills above, nearest last ('-infinity': loaded, or none)
CREATE TEMP TABLE depth AS
WITH RECURSIVE d AS (SELECT n, fam, pos, 0 AS d, false AS of_memo, ARRAY['-infinity'::timestamptz] || sent AS path FROM bills WHERE parent IS NULL
                     UNION ALL SELECT b.n, b.fam, b.pos, d.d + 1, d.of_memo OR b.memo, d.path || b.sent
                                 FROM d JOIN bills b ON b.n = d.n AND b.fam = d.fam AND b.parent = d.pos)
SELECT n, fam, pos, d, of_memo, (SELECT p FROM unnest(path) WITH ORDINALITY u(p, o) WHERE p IS NOT NULL ORDER BY o DESC LIMIT 1) AS since FROM d;
CREATE TEMP TABLE firsts AS SELECT DISTINCT ON (b.n, b.fam) b.n, b.fam, b.pos, b.id FROM bills b JOIN depth d USING (n, fam, pos)
 WHERE (b.sent IS NOT NULL OR b.loaded) AND NOT d.of_memo ORDER BY b.n, b.fam, d.since, d.d, b.invoice_date, b.id;
-- the bill named: a bill that went out [R2b], of the second family where there is one. Not
-- a credit memo in a family of which no bill had gone out by then: a request naming one
-- counts from the memo itself, which has no ordinary twin (battery-36, C30)
CREATE TEMP TABLE named AS SELECT DISTINCT ON (s.n) s.n, b.id FROM scn s JOIN bills b ON b.n = s.n AND b.fam = s.other::int AND b.sent IS NOT NULL
  JOIN firsts f ON f.n = b.n AND f.fam = b.fam JOIN bills w ON w.id = f.id AND (w.sent IS NULL OR w.sent <= b.sent) ORDER BY s.n, random();

-- an issued bill's lines and links are immutable even in this mode (ENABLE ALWAYS)
ALTER TABLE public.invoices DISABLE TRIGGER USER; ALTER TABLE public.invoice_line_items DISABLE TRIGGER USER;
SET LOCAL session_replication_role = replica;
INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_type, replaces_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, first_issued_at)
SELECT b.id, pg_temp.k('t'), 'RV36-' || b.n || '-' || b.fam || '-' || b.pos, pg_temp.k('c' || b.n), pg_temp.k(CASE WHEN b.fam = 1 OR s.same_loc THEN 'l' ELSE 'l2' END),
       CASE WHEN b.memo THEN 'credit_memo' WHEN b.pos > 1 THEN 'duplicate' ELSE 'regular' END, pg_temp.k(b.n || '/' || b.fam || '/' || b.parent), b.invoice_date, '2026-11', DATE '2026-11-01', DATE '2026-11-30', b.invoice_date + 15, b.sent
  FROM bills b JOIN scn s USING (n);
INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class)
SELECT pg_temp.k('t'), b.id, 0, CASE WHEN s.has_line OR b.fam = 1 THEN 'gas' ELSE 'water' END, 'base_charge', 'x', 100, 100, 'regulated' FROM bills b JOIN scn s USING (n);
UPDATE public.invoices i SET status = CASE WHEN b.loaded THEN 'pending' WHEN b.sent IS NOT NULL THEN CASE WHEN random() < 0.2 THEN 'void' ELSE 'pending' END
       ELSE (ARRAY['draft', 'held', 'void'])[1 + floor(random()*3)::int] END FROM bills b WHERE i.id = b.id;
-- a city's own gas system, so that the due-date law can be found
ALTER TABLE public.utility_service_profiles DISABLE TRIGGER USER;
INSERT INTO public.utility_service_profiles (tenant_id, service_type, system_kind, state_code, owner_type, commission_jurisdiction, owning_place_id, effective_from, evidence_reference, evidence_date)
VALUES (pg_temp.k('t'), 'gas', 'distribution', 'TX', 'municipal', false, pg_temp.k('place'), DATE '2000-01-01', 'chains-36', DATE '2000-01-01');
ALTER TABLE public.utility_service_profiles ENABLE TRIGGER USER;
-- the requests' and events' own guards fire even so (ENABLE ALWAYS)
ALTER TABLE public.due_date_delay_requests DISABLE TRIGGER USER; ALTER TABLE public.due_date_delay_events DISABLE TRIGGER USER;
INSERT INTO public.due_date_delay_requests (id, tenant_id, customer_id, location_id, invoice_id, scope, requested_on, state_code, service_type, system_kind, attests_residential, attests_entire_premises, created_at)
SELECT pg_temp.k('q' || s.n), pg_temp.k('t'), pg_temp.k('c' || s.n), pg_temp.k('l'), m.id, s.scope, pg_temp.today() + s.req_off, 'TX', 'gas', 'distribution', true, true, s.asked_at
  FROM scn s JOIN named m USING (n);
INSERT INTO public.due_date_delay_events (tenant_id, request_id, event_type, occurred_on, evidence_ref, created_at)
SELECT pg_temp.k('t'), pg_temp.k('q' || s.n), 'proof_accepted', s.asked_at::date, 'x', s.asked_at FROM scn s JOIN named m USING (n);
INSERT INTO public.due_date_delay_events (tenant_id, request_id, event_type, occurred_on, reason, created_at)
SELECT pg_temp.k('t'), pg_temp.k('q' || s.n), 'ended', s.ended_at::date, 'x', s.ended_at FROM scn s JOIN named m USING (n) WHERE s.ended_at IS NOT NULL;
ALTER TABLE public.due_date_delay_requests ENABLE TRIGGER USER; ALTER TABLE public.due_date_delay_events ENABLE TRIGGER USER;
INSERT INTO public.users (id, tenant_id, display_name, email, role) VALUES (pg_temp.k('u'), pg_temp.k('t'), 'chains-36', 'chains-36@example.invalid', 'operator');
SET LOCAL session_replication_role = origin;
ANALYZE public.invoices; ANALYZE public.invoice_line_items; ANALYZE public.due_date_delay_requests; ANALYZE public.due_date_delay_events;

CREATE OR REPLACE FUNCTION pg_temp.r5_first(p_invoice_id uuid) RETURNS uuid
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
DECLARE
    v_root  uuid := public.invoice_lineage_root(p_invoice_id);
    v_depth integer;
    v_first uuid;
BEGIN
    -- Down from the original to every bill that replaces it. Two copies may both
    -- name the original, so a walk up from one of them can miss the other. A credit
    -- memo that names a bill does not replace it: neither it nor a copy of it is read.
    -- sent: when the bill went out. One in an issued status with no sending on record
    -- went out no one knows when: as soon as the bills above it (floor), so before
    -- any reprint of it. NULL: it never went out.
    WITH RECURSIVE f AS (
        SELECT o.id, o.invoice_date AS day, w.sent, coalesce(w.sent, '-infinity') AS floor, 0 AS n
          FROM public.invoices o
         CROSS JOIN LATERAL (SELECT coalesce(o.first_issued_at, CASE WHEN o.status <> 'void' AND public.is_invoice_issued(o.status) THEN '-infinity'::timestamptz END) AS sent) w
         WHERE o.id = v_root
         UNION ALL
        SELECT x.id, x.invoice_date, w.sent, coalesce(w.sent, f.floor), f.n + 1
          FROM f JOIN public.invoices x ON x.replaces_invoice_id = f.id AND x.invoice_type <> 'credit_memo'
         CROSS JOIN LATERAL (SELECT coalesce(x.first_issued_at, CASE WHEN x.status <> 'void' AND public.is_invoice_issued(x.status) THEN f.floor END) AS sent) w
         WHERE f.n < 65)
    SELECT max(f.n), (array_agg(f.id ORDER BY f.sent, f.n, f.day, f.id) FILTER (WHERE f.sent IS NOT NULL))[1] INTO v_depth, v_first FROM f;
    -- One level past what invoice_lineage_root() climbs: an answer from part of the
    -- family could name the wrong bill.
    IF v_depth > 64 THEN
        RAISE EXCEPTION USING
            MESSAGE = format('invoice %s: its original %s has more than 64 levels of bills replacing it; the first that went out cannot be told (v5.4.2-36)', p_invoice_id, v_root),
            ERRCODE = 'check_violation';
    END IF;
    RETURN v_first;
END;
$fn$;
CREATE OR REPLACE FUNCTION pg_temp.r5_day(p_request_id uuid, p_invoice_id uuid) RETURNS date
    LANGUAGE sql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $fn$
    -- The four reads of a family are made first, and joined on as values: under row
    -- security a join on a function of a column reads every bill of the table.
    -- fi, fq: the first bill of the family that went out, for the bill asked about
    -- and for the bill named (-36): the original, where it went out before any copy;
    -- the bill itself, where none of its family has.
    WITH k AS MATERIALIZED (
        SELECT public.invoice_lineage_root(i.id) AS ir, public.invoice_lineage_root(q.invoice_id) AS qr,
               coalesce(pg_temp.r5_first(i.id), i.id) AS fi,
               coalesce(pg_temp.r5_first(q.invoice_id), q.invoice_id) AS fq
          FROM public.due_date_delay_requests q
          JOIN public.invoices i ON i.id = p_invoice_id AND i.tenant_id = q.tenant_id AND i.customer_id = q.customer_id
         WHERE q.id = p_request_id)
    SELECT CASE
               WHEN k.ir = k.qr THEN d.first
               WHEN q.scope = 'this_and_later' AND i.location_id = q.location_id
                    AND EXISTS (SELECT 1 FROM public.invoice_line_items l WHERE l.invoice_id = i.id AND l.service_type = q.service_type)
               THEN CASE WHEN d.first >= d.named THEN d.first
                         WHEN s.first_at > q.created_at OR d.first_sent > q.requested_on THEN d.first_sent
                         WHEN d.own >= d.named THEN d.own
                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END
           END
      FROM k
      JOIN public.due_date_delay_requests q ON q.id = p_request_id
      JOIN public.invoices i ON i.id = p_invoice_id
      JOIN public.invoices fi ON fi.id = k.fi
      JOIN public.invoices fq ON fq.id = k.fq
     -- One meaning of issued on both sides (r4); and a bill first sent after the
     -- customer asked is a later bill whatever date it bears, from the day it
     -- went out (r5). The first bill's days come before the bill's own.
     -- A bill not yet sent is read as if sent now, in every comparison (r6); a first
     -- bill with no sending on record behind a later one has no such day.
     CROSS JOIN LATERAL (SELECT CASE WHEN fi.id = i.id THEN coalesce(fi.first_issued_at, now()) ELSE fi.first_issued_at END AS first_at,
                                coalesce(i.first_issued_at, now()) AS own_at) s
     CROSS JOIN LATERAL (SELECT least(fi.invoice_date, (s.first_at AT TIME ZONE 'UTC')::date) AS first,
                                least(i.invoice_date, (s.own_at AT TIME ZONE 'UTC')::date) AS own,
                                least(fq.invoice_date, (fq.first_issued_at AT TIME ZONE 'UTC')::date) AS named,
                                (s.first_at AT TIME ZONE 'UTC')::date AS first_sent,
                                (s.own_at AT TIME ZONE 'UTC')::date AS own_sent) d
$fn$;

CREATE OR REPLACE FUNCTION pg_temp.r5_due(p_invoice_id uuid, p_recorded_at timestamp with time zone) RETURNS date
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
        v_day := pg_temp.r5_day(q.id, i.id);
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

CREATE TEMP TABLE compare AS SELECT b.n,b.id,
 public.invoice_lineage_first_issued(b.id) AS first6,pg_temp.r5_first(b.id) AS first5,
 public.due_date_delay_bill_day(pg_temp.k('q'||b.n),b.id) AS day6,pg_temp.r5_day(pg_temp.k('q'||b.n),b.id) AS day5,
 public.invoice_due_date_as_of(b.id,'infinity') AS due6,pg_temp.r5_due(b.id,'infinity') AS due5
 FROM bills b JOIN named USING(n);
GRANT SELECT,UPDATE ON compare TO tally_app,tally_core;
DO $$ DECLARE f regprocedure; BEGIN
 FOR f IN SELECT oid::regprocedure FROM pg_proc WHERE pronamespace=pg_my_temp_schema() LOOP
  EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app,tally_core',f);
 END LOOP;
END $$;

SELECT set_config('app.user_id',pg_temp.k('u')::text,true);
CREATE TEMP TABLE owner_result AS TABLE compare;
GRANT SELECT ON owner_result TO tally_app,tally_core;
SELECT pg_temp.expect('owner r5=r6',count(*)) FROM compare WHERE first6 IS DISTINCT FROM first5 OR day6 IS DISTINCT FROM day5 OR due6 IS DISTINCT FROM due5;
SET LOCAL ROLE tally_app;
UPDATE compare SET first6=public.invoice_lineage_first_issued(id),first5=pg_temp.r5_first(id),day6=public.due_date_delay_bill_day(pg_temp.k('q'||n),id),day5=pg_temp.r5_day(pg_temp.k('q'||n),id),due6=public.invoice_due_date_as_of(id,'infinity'),due5=pg_temp.r5_due(id,'infinity');
SELECT pg_temp.expect('tally_app r5=r6 and owner',count(*)) FROM compare c JOIN owner_result o USING(id)
 WHERE c.first6 IS DISTINCT FROM c.first5 OR c.day6 IS DISTINCT FROM c.day5 OR c.first6 IS DISTINCT FROM o.first6 OR c.day6 IS DISTINCT FROM o.day6 OR c.due6 IS DISTINCT FROM c.due5 OR c.due6 IS DISTINCT FROM o.due6;
RESET ROLE;
SET LOCAL ROLE tally_core;
UPDATE compare SET first6=public.invoice_lineage_first_issued(id),first5=pg_temp.r5_first(id),day6=public.due_date_delay_bill_day(pg_temp.k('q'||n),id),day5=pg_temp.r5_day(pg_temp.k('q'||n),id),due6=public.invoice_due_date_as_of(id,'infinity'),due5=pg_temp.r5_due(id,'infinity');
SELECT pg_temp.expect('tally_core r5=r6 and owner',count(*)) FROM compare c JOIN owner_result o USING(id)
 WHERE c.first6 IS DISTINCT FROM c.first5 OR c.day6 IS DISTINCT FROM c.day5 OR c.first6 IS DISTINCT FROM o.first6 OR c.day6 IS DISTINCT FROM o.day6 OR c.due6 IS DISTINCT FROM c.due5 OR c.due6 IS DISTINCT FROM o.due6;
RESET ROLE;
SELECT count(*) AS compared_pairs FROM compare;
ROLLBACK;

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
UPDATE bills SET memo = pos > 1 AND random() < 0.1;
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

-- every bill of both families, as -36 reads it
CREATE TEMP TABLE new AS SELECT b.*, public.due_date_delay_bill_day(pg_temp.k('q' || b.n), b.id) AS day, public.invoice_due_date_as_of(b.id, 'infinity') AS due FROM bills b JOIN named USING (n);
-- the same, for some bills, as the application's role reads them, and how many bills it read one after another to do so
CREATE TEMP TABLE app AS SELECT id, n FROM new ORDER BY id LIMIT 200;
ALTER TABLE app ADD day date;
GRANT SELECT, UPDATE ON app TO tally_app;
CREATE FUNCTION pg_temp.scanned() RETURNS bigint LANGUAGE sql VOLATILE AS $$ SELECT seq_tup_read FROM pg_stat_xact_all_tables WHERE relid = 'public.invoices'::regclass $$;
SELECT pg_temp.scanned() AS before \gset
SELECT set_config('app.user_id', pg_temp.k('u')::text, true);
GRANT EXECUTE ON FUNCTION pg_temp.k(text) TO tally_app;
SET LOCAL ROLE tally_app;
UPDATE app SET day = public.due_date_delay_bill_day(pg_temp.k('q' || n), id);
RESET ROLE;
SELECT pg_temp.scanned() - :before AS scanned \gset
-- from here on the due-date reader runs on -35's own body
CREATE OR REPLACE FUNCTION public.due_date_delay_bill_day(p_request_id uuid, p_invoice_id uuid) RETURNS date LANGUAGE sql STABLE SET search_path TO 'public', 'pg_temp' AS $old$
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
$old$;
CREATE TEMP TABLE old AS SELECT b.id, public.due_date_delay_bill_day(pg_temp.k('q' || b.n), b.id) AS day, public.invoice_due_date_as_of(b.id, 'infinity') AS due FROM bills b JOIN named USING (n);
SET LOCAL session_replication_role = replica;
UPDATE public.invoices i SET replaces_invoice_id = nullif(f.id, b.id), invoice_type = CASE WHEN f.id IS NULL OR f.id = b.id THEN 'regular' ELSE 'duplicate' END
  FROM bills b LEFT JOIN firsts f USING (n, fam) WHERE i.id = b.id;
SET LOCAL session_replication_role = origin;
CREATE TEMP TABLE cmp AS
SELECT w.n, w.fam, w.pos, w.sent, w.invoice_date + 15 AS printed, w.day AS new_day, w.due AS new_due, o.day AS old_day, o.due AS old_due, f.pos AS first_pos,
       public.due_date_delay_bill_day(pg_temp.k('q' || w.n), w.id) AS twin_day, public.invoice_due_date_as_of(w.id, 'infinity') AS twin_due,
       coalesce(f.pos = 1, w.pos = 1) AND NOT EXISTS (SELECT 1 FROM firsts x WHERE x.n = w.n AND x.pos <> 1 AND x.fam = s.other::int) AS ordinary
  FROM new w JOIN old o USING (id) JOIN scn s USING (n) LEFT JOIN firsts f USING (n, fam);

SELECT pg_temp.expect('X1 a bill''s day is its ordinary twin''s under -35', (SELECT count(*) FROM cmp WHERE new_day IS DISTINCT FROM twin_day));
SELECT pg_temp.expect('X2 … and so is its due date', (SELECT count(*) FROM cmp WHERE new_due IS DISTINCT FROM twin_due));
SELECT pg_temp.expect('X3 where each original went out first, or the bill is an original in a family not yet sent, nothing changes from -35',
  (SELECT count(*) FROM cmp WHERE ordinary AND (new_day IS DISTINCT FROM old_day OR new_due IS DISTINCT FROM old_due)));
SELECT pg_temp.expect('X5 the application''s role, under row security, reads the same days as the owner', (SELECT count(*) FROM app a JOIN new w USING (id) WHERE a.day IS DISTINCT FROM w.day));
SELECT pg_temp.expect('X6 … without reading the table of bills from end to end', :scanned);
\echo == bills read; of these: ordinary, not yet sent, in a family not sent at all, of the second family
SELECT count(*), count(*) FILTER (WHERE ordinary), count(*) FILTER (WHERE sent IS NULL), count(*) FILTER (WHERE first_pos IS NULL), count(*) FILTER (WHERE fam = 1) FROM cmp;
\echo == due dates delayed; later than under -35 (gained); earlier (lost)
SELECT count(*) FILTER (WHERE new_due > printed), count(*) FILTER (WHERE new_due > old_due), count(*) FILTER (WHERE new_due < old_due) FROM cmp;
SELECT pg_temp.expect('X4 the run is not empty: due dates are delayed, gained and lost', (SELECT (count(*) FILTER (WHERE new_due > printed) = 0 OR count(*) FILTER (WHERE new_due > old_due) = 0 OR count(*) FILTER (WHERE new_due < old_due) = 0)::int FROM cmp));
ROLLBACK;

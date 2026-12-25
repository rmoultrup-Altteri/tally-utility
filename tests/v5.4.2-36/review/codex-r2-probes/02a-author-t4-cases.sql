-- v5.4.2-36: random chains, the day under -36 against -35's own body and against the
-- "ordinary twin": the same chain with every bill before the first one sent taken away.
-- Generator: Fable's, from the r1 review. Run on a clone with -36, rolled back:
--   psql -U tally -d <db> -v N=20000 -f chains-36.sql   (every line "must be 0" reads 0)
\set ON_ERROR_STOP 1
BEGIN;
SELECT setseed(0.36);
CREATE FUNCTION pg_temp.old_day(p_request_id uuid, p_invoice_id uuid) RETURNS date LANGUAGE sql STABLE SET search_path TO 'public','pg_temp' AS $old$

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
SET LOCAL session_replication_role = replica;
CREATE TEMP TABLE scn AS
SELECT g AS n,
       1 + floor(random()*3)::int AS len,
       (ARRAY['one_bill','this_and_later'])[1 + floor(random()*2)::int] AS scope,
       floor(random()*5)::int AS named_pos,       -- 0,4 = a separate bill; 1..3 = chain position (capped to len)
       random() < 0.9 AS same_loc, random() < 0.9 AS has_line,
       -floor(random()*9)::int AS req_off, -floor(random()*9)::int AS cre_off, floor(random()*3)::int AS cre_t
  FROM generate_series(1, :N) g;
CREATE TEMP TABLE bills AS
SELECT s.n, k AS pos,                               -- pos 1 = the root; pos 0 = the separate named bill
       md5('rv36/' || s.n || '/' || k)::uuid AS id,
       CASE WHEN k > 1 THEN md5('rv36/' || s.n || '/' || (k - 1))::uuid END AS replaces,
       ((now() AT TIME ZONE 'UTC')::date + (floor(random()*14)::int - 9)) AS invoice_date,
       CASE WHEN random() < CASE WHEN k = 0 THEN 0.1 ELSE 0.4 END THEN NULL
            ELSE least(now() - interval '1 second',
                       (((now() AT TIME ZONE 'UTC')::date - floor(random()*9)::int)::timestamp
                        + (ARRAY[interval '30 seconds', interval '12 hours', interval '23 hours 59 minutes 30 seconds'])[1 + floor(random()*3)::int]) AT TIME ZONE 'UTC') END AS sent
  FROM scn s CROSS JOIN LATERAL generate_series(0, s.len) k;
INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_type, replaces_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, first_issued_at)
SELECT b.id, md5('rv36/t')::uuid, 'RV36-' || b.n || '-' || b.pos, md5('rv36/c')::uuid,
       CASE WHEN b.pos = 0 OR s.same_loc THEN md5('rv36/l')::uuid ELSE md5('rv36/l2')::uuid END,
       CASE WHEN b.pos > 1 THEN 'correction' ELSE 'regular' END, b.replaces, b.invoice_date, '2026-11', DATE '2026-11-01', DATE '2026-11-30', b.invoice_date + 15, b.sent
  FROM bills b JOIN scn s USING (n);
INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class)
SELECT md5('rv36/t')::uuid, b.id, 0, CASE WHEN s.has_line OR b.pos = 0 THEN 'gas' ELSE 'water' END, 'base_charge', 'x', 100, 100, 'regulated'
  FROM bills b JOIN scn s USING (n);
ALTER TABLE public.due_date_delay_requests DISABLE TRIGGER USER;
INSERT INTO public.due_date_delay_requests (id, tenant_id, customer_id, location_id, invoice_id, scope, requested_on, state_code, service_type, system_kind, attests_residential, attests_entire_premises, created_at)
SELECT md5('rv36/q/' || s.n)::uuid, md5('rv36/t')::uuid, md5('rv36/c')::uuid, md5('rv36/l')::uuid,
       md5('rv36/' || s.n || '/' || CASE WHEN s.named_pos IN (0, 4) THEN 0 ELSE least(s.named_pos, s.len) END)::uuid,
       s.scope, (now() AT TIME ZONE 'UTC')::date + s.req_off, 'TX', 'gas', 'distribution', true, true,
       least(now(), (((now() AT TIME ZONE 'UTC')::date + s.cre_off)::timestamp + (ARRAY[interval '30 seconds', interval '12 hours', interval '23 hours 59 minutes 30 seconds'])[1 + s.cre_t]) AT TIME ZONE 'UTC')
  FROM scn s;
ALTER TABLE public.due_date_delay_requests ENABLE TRIGGER USER;
SET LOCAL session_replication_role = origin;
ANALYZE public.invoices; ANALYZE public.invoice_line_items; ANALYZE public.due_date_delay_requests; ANALYZE bills; ANALYZE scn;
\timing on
CREATE TEMP TABLE res AS
SELECT s.*, b.pos, b.id, b.invoice_date, b.sent,
       r.id AS root_id, r.invoice_date AS root_date, r.sent AS root_sent,
       CASE WHEN s.named_pos IN (0, 4) THEN 0 ELSE least(s.named_pos, s.len) END AS npos,
       pg_temp.old_day(md5('rv36/q/' || s.n)::uuid, b.id) AS old_day,
       public.due_date_delay_bill_day(md5('rv36/q/' || s.n)::uuid, b.id) AS new_day
  FROM scn s JOIN bills b ON b.n = s.n AND b.pos >= 1 JOIN bills r ON r.n = s.n AND r.pos = 1;
-- The ordinary twin: the first bill sent replaces nothing. -35's body reads it.
SET LOCAL session_replication_role = replica;
CREATE TEMP TABLE firsts AS SELECT n, min(pos) AS pos FROM bills WHERE pos >= 1 AND sent IS NOT NULL GROUP BY n;
UPDATE public.invoices i SET replaces_invoice_id = NULL, invoice_type = 'regular' FROM firsts f JOIN bills b USING (n, pos) WHERE i.id = b.id;
SET LOCAL session_replication_role = origin;
CREATE TEMP TABLE cmp AS
SELECT r.*, f.pos AS first_pos, nb.sent AS named_sent, f.pos > 1 AS changed,
       pg_temp.old_day(md5('rv36/q/' || r.n)::uuid, r.id) AS twin_day
  FROM res r JOIN firsts f ON f.n = r.n JOIN bills nb ON nb.n = r.n AND nb.pos = r.npos
 WHERE r.pos >= f.pos AND nb.sent IS NOT NULL;   -- a request names a bill that went out [R2b]
\echo == pairs, and those with an original that never went out
SELECT count(*), count(*) FILTER (WHERE changed) FROM cmp;
\echo == original went out: differs from -35 (must be 0)
SELECT count(*) FROM cmp WHERE NOT changed AND new_day IS DISTINCT FROM old_day;
\echo == worse than the ordinary twin: none where it has a day, or a later one (must be 0)
SELECT count(*) FROM cmp WHERE twin_day IS NOT NULL AND (new_day IS NULL OR new_day > twin_day);
\echo == later than -35 (a second copy dated before the first): all, and those not as the ordinary twin (must be 0)
SELECT count(*), count(*) FILTER (WHERE new_day IS DISTINCT FROM twin_day) FROM cmp WHERE new_day > old_day;
\echo == against -35: gained, earlier, lost
SELECT count(*) FILTER (WHERE old_day IS NULL AND new_day IS NOT NULL), count(*) FILTER (WHERE new_day < old_day), count(*) FILTER (WHERE old_day IS NOT NULL AND new_day IS NULL) FROM cmp;
\echo == lost against -35 where the ordinary twin has a day (must be 0)
SELECT count(*) FROM cmp WHERE old_day IS NOT NULL AND new_day IS NULL AND twin_day IS NOT NULL;
\echo == better than the ordinary twin, by the date on the bill that never went out: reached, earlier
SELECT count(*) FILTER (WHERE twin_day IS NULL AND new_day IS NOT NULL), count(*) FILTER (WHERE new_day < twin_day) FROM cmp;

\echo == reached only through the never-sent date (twin none, r2 a day)
SELECT c.n, c.pos, c.first_pos, c.scope, c.npos, c.old_day, c.new_day, c.root_date - current_date AS root, fb.invoice_date - current_date AS first_date, (fb.sent at time zone 'UTC')::date - current_date AS first_sent,
       (c.sent at time zone 'UTC')::date - current_date AS own_sent, c.invoice_date - current_date AS own_date,
       least(nb.invoice_date,(nb.sent at time zone 'UTC')::date) - current_date AS named, q.requested_on - current_date AS asked, (q.created_at at time zone 'UTC')::date - current_date AS recorded
  FROM cmp c JOIN bills fb ON fb.n=c.n AND fb.pos=c.first_pos JOIN bills nb ON nb.n=c.n AND nb.pos=c.npos
  JOIN public.due_date_delay_requests q ON q.id = md5('rv36/q/' || c.n)::uuid
 WHERE c.twin_day IS NULL AND c.new_day IS NOT NULL;
\echo == earlier than the twin: by whether the never-sent date is before the first copy's issue day
SELECT c.root_date < least(fb.invoice_date,(fb.sent at time zone 'UTC')::date) AS root_earlier, count(*), min(c.twin_day-c.new_day), max(c.twin_day-c.new_day)
  FROM cmp c JOIN bills fb ON fb.n=c.n AND fb.pos=c.first_pos WHERE c.new_day < c.twin_day GROUP BY 1;
ROLLBACK;

-- r3 trial: the never-sent bill's date does not count; the first of all the bills of a lineage that went out stands for the original. Not final.
CREATE OR REPLACE FUNCTION public.due_date_delay_bill_day(p_request_id uuid, p_invoice_id uuid) RETURNS date
    LANGUAGE sql STABLE SET search_path TO 'public', 'pg_temp' AS $fn$
    SELECT CASE WHEN ir.id = qr.id THEN d.first
               WHEN q.scope = 'this_and_later' AND i.location_id = q.location_id
                    AND EXISTS (SELECT 1 FROM public.invoice_line_items l WHERE l.invoice_id = i.id AND l.service_type = q.service_type)
               THEN CASE WHEN d.first >= d.named THEN d.first
                         WHEN s.first_at > q.created_at OR d.first_sent > q.requested_on THEN d.first_sent
                         WHEN d.own >= d.named THEN d.own
                         WHEN s.own_at > q.created_at OR d.own_sent > q.requested_on THEN d.own_sent END END
      FROM public.due_date_delay_requests q
      JOIN public.invoices i ON i.id = p_invoice_id AND i.tenant_id = q.tenant_id AND i.customer_id = q.customer_id
      JOIN public.invoices ir ON ir.id = public.invoice_lineage_root(i.id)
      JOIN public.invoices qr ON qr.id = public.invoice_lineage_root(q.invoice_id)
      LEFT JOIN LATERAL (WITH RECURSIVE c AS (
                             SELECT o.id, o.invoice_date AS day, o.first_issued_at AS sent, 0 AS n FROM public.invoices o WHERE o.id = ir.id
                              UNION ALL
                             SELECT x.id, x.invoice_date, x.first_issued_at, c.n + 1 FROM c JOIN public.invoices x ON x.replaces_invoice_id = c.id WHERE c.n < 64)
                         SELECT c.day, c.sent FROM c WHERE c.sent IS NOT NULL ORDER BY c.sent, c.n LIMIT 1) fi ON true
      LEFT JOIN LATERAL (WITH RECURSIVE c AS (
                             SELECT o.id, o.invoice_date AS day, o.first_issued_at AS sent, 0 AS n FROM public.invoices o WHERE o.id = qr.id
                              UNION ALL
                             SELECT x.id, x.invoice_date, x.first_issued_at, c.n + 1 FROM c JOIN public.invoices x ON x.replaces_invoice_id = c.id WHERE c.n < 64)
                         SELECT c.day, c.sent FROM c WHERE c.sent IS NOT NULL ORDER BY c.sent, c.n LIMIT 1) fq ON true
     CROSS JOIN LATERAL (SELECT coalesce(fi.sent, now()) AS first_at, coalesce(i.first_issued_at, now()) AS own_at) s
     CROSS JOIN LATERAL (SELECT least(CASE WHEN fi.sent IS NULL THEN i.invoice_date ELSE fi.day END, (s.first_at AT TIME ZONE 'UTC')::date) AS first,
                                least(i.invoice_date, (s.own_at AT TIME ZONE 'UTC')::date) AS own,
                                least(fq.day, (fq.sent AT TIME ZONE 'UTC')::date) AS named,
                                (s.first_at AT TIME ZONE 'UTC')::date AS first_sent,
                                (s.own_at AT TIME ZONE 'UTC')::date AS own_sent) d
     WHERE q.id = p_request_id
$fn$;

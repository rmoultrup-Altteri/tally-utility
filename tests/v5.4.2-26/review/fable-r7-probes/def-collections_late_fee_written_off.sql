CREATE OR REPLACE FUNCTION public.collections_late_fee_written_off(p_charge_id uuid)
 RETURNS numeric
 LANGUAGE sql
 STABLE
 SET search_path TO 'public', 'pg_temp'
 SET enable_seqscan TO 'off'
 SET enable_hashjoin TO 'off'
 SET enable_mergejoin TO 'off'
AS $function$
    WITH RECURSIVE t(id, transaction_type, amount, depth) AS (
        SELECT l.id, l.transaction_type, l.amount, 1
          FROM public.account_ledger l
         WHERE l.transaction_type = 'late_fee' AND l.reference_type = 'adhoc_charge' AND l.reference_id = p_charge_id
           AND l.reverses_ledger_entry_id IS NULL
        UNION ALL
        SELECT x.id, x.transaction_type, x.amount, t.depth + 1
          FROM t JOIN public.account_ledger x ON x.reverses_ledger_entry_id = t.id
         WHERE t.depth < 1000 AND NOT (t.transaction_type = 'write_off' AND t.amount < 0)
    )
    SELECT coalesce(-sum(public.ledger_entry_remaining(t.id)), 0)
      FROM t WHERE t.transaction_type = 'write_off' AND t.amount < 0
$function$

;

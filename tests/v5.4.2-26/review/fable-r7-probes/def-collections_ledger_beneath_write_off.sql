CREATE OR REPLACE FUNCTION public.collections_ledger_beneath_write_off(p_entry uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO 'public', 'pg_temp'
 SET enable_seqscan TO 'off'
 SET enable_hashjoin TO 'off'
 SET enable_mergejoin TO 'off'
AS $function$
    WITH RECURSIVE up(id, next_id, transaction_type, amount, depth) AS (
        SELECT l.id, l.reverses_ledger_entry_id, l.transaction_type, l.amount, 1 FROM public.account_ledger l WHERE l.id = p_entry
        UNION ALL
        SELECT l.id, l.reverses_ledger_entry_id, l.transaction_type, l.amount, u.depth + 1
          FROM up u JOIN public.account_ledger l ON l.id = u.next_id
         WHERE u.depth < 1000
    )
    SELECT EXISTS (SELECT 1 FROM up u WHERE u.transaction_type = 'write_off' AND u.amount < 0)
$function$

;

\echo == J one INSERT, the positive row listed before the negative row it names
SELECT pg_temp.try('J1 post; take back -5 (j1u); restore +5 (j1x); take back the posting again -5', concat_ws('; ', pg_temp.post('j1p','CG1',5.00), pg_temp.undo('j1u','j1p',-5.00), pg_temp.undo('j1x','j1u',5.00), pg_temp.undo('j1v','j1p',-5.00)),'CG1');
SELECT pg_temp.try('J2 line on draft bill 0a', pg_temp.line('0a','CG1',80),'CG1');
SELECT pg_temp.try('J3 control: -5 on j1x, then +5 on that, as two statements', concat_ws('; ', pg_temp.undo('j1n','j1x',-5.00), pg_temp.undo('x','j1n',5.00)),'CG1');
SELECT pg_temp.try('J4 one INSERT: (+5 naming N), (N: -5 naming j1x)', format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason)
   VALUES (%1$L, %3$L, %4$L, DATE '2026-06-05', 'adjustment', 'c', 5.00, %2$L, 'c'), (%2$L, %3$L, %4$L, DATE '2026-06-05', 'adjustment', 'c', -5.00, %5$L, 'c')$q$,
   pg_temp.id('j4x'), pg_temp.id('j4n'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('j1x')),'CG1');
SELECT pg_temp.try('J5 one INSERT: (+5 naming N), (N: -3 naming j4x)', format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason)
   VALUES (%1$L, %3$L, %4$L, DATE '2026-06-05', 'adjustment', 'c', 5.00, %2$L, 'c'), (%2$L, %3$L, %4$L, DATE '2026-06-05', 'adjustment', 'c', -3.00, %5$L, 'c')$q$,
   pg_temp.id('j5x'), pg_temp.id('j5n'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.id('j4x')),'CG1');
ROLLBACK;

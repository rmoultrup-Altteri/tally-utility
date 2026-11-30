. ./lib.sh
fixtures 7
K=$(chg 7); P=$(u 201)
try "PH0 K7 posted" "$(row $P NULL 5.00 late_fee $K)"
cat <<SQL
DO \$\$ DECLARE prev uuid := '$P'; cur uuid; d int; BEGIN
  FOR d IN 2..999 LOOP
    cur := gen_random_uuid();
    INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason)
    VALUES (cur, '$T', '$C', DATE '2026-06-05', 'adjustment', 'op6', CASE WHEN d % 2 = 0 THEN -5.00 ELSE 5.00 END, prev, 'correction');
    prev := cur;
  END LOOP;
  PERFORM set_config('op6.leaf', prev::text, true);
  RAISE NOTICE 'built chain to depth 999 at %', clock_timestamp();
END \$\$;
SQL
held "PH1 depth 999 (expect 5/0)" $K
echo "SELECT 'depth of leaf: ' || (WITH RECURSIVE up(id, n) AS (SELECT reverses_ledger_entry_id, 1 FROM public.account_ledger WHERE id = current_setting('op6.leaf')::uuid UNION ALL SELECT l.reverses_ledger_entry_id, n+1 FROM up JOIN public.account_ledger l ON l.id = up.id) SELECT max(n) FROM up WHERE id IS NOT NULL) + 1;"
W=$(u 202)
echo "DO \$\$ BEGIN INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id, reversal_reason) VALUES ('$W', '$T', '$C', DATE '2026-06-05', 'write_off', 'op6', -5.00, current_setting('op6.leaf')::uuid, 'correction'); RAISE NOTICE 'ADMITTED  PH2 a write-off at depth 1000'; EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'REFUSED PH2 % %', SQLSTATE, SQLERRM; END \$\$;"
held "PH2 (expect 0/5)" $K
try "PH3 line of K7 (expect A14)" "$(line $K 53)"
try "PH4 repost K7 (expect A13)" "$(row $(u 203) NULL 5.00 late_fee $K)"
try "PH5 recovery at depth 1001 (expect the lineage bound)" "$(row $(u 204) $W 5.00 write_off_recovery)"
echo "SELECT 'beneath(W) = ' || public.collections_ledger_beneath_write_off('$W') || ', root(W) = ' || coalesce(public.ledger_tree_root('$W')::text, 'NULL');"
echo "ROLLBACK;"

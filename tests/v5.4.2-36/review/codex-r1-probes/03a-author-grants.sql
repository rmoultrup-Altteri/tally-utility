-- SOURCE-ONLY, not executed. Owner on fresh tally clone with frozen r1 applied.
-- Reconcile source audit with actual grants, attached triggers and live bodies.
BEGIN;
SET LOCAL plan_cache_mode = force_generic_plan;
CREATE FUNCTION pg_temp.role_inventory() RETURNS void LANGUAGE plpgsql AS $f$
DECLARE r record;
BEGIN
 RAISE NOTICE 'role=%',current_user;
 FOR r IN
  SELECT c.oid,c.relname,
    has_any_column_privilege(current_user,c.oid,'SELECT') AS any_select,
    has_table_privilege(current_user,c.oid,'INSERT') AS ins,
    has_any_column_privilege(current_user,c.oid,'UPDATE') AS upd
  FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE n.nspname='public' AND c.relkind IN ('r','p')
    AND (has_table_privilege(current_user,c.oid,'INSERT') OR has_any_column_privilege(current_user,c.oid,'UPDATE'))
  ORDER BY c.relname
 LOOP
  RAISE NOTICE 'WRITE TABLE % insert=% update=% any_select=%',r.relname,r.ins,r.upd,r.any_select;
 END LOOP;
 FOR r IN
  SELECT c.relname,a.attname,has_column_privilege(current_user,c.oid,a.attnum,'SELECT') AS readable
  FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  JOIN pg_attribute a ON a.attrelid=c.oid AND a.attnum>0 AND NOT a.attisdropped
  WHERE n.nspname='public' AND c.relname IN ('billing_runs','dispute_events','accounting_close_heads','accounting_periods','reference_version_receipts')
  ORDER BY c.relname,a.attnum
 LOOP
  RAISE NOTICE 'READ COLUMN %.% allowed=%',r.relname,r.attname,r.readable;
 END LOOP;
EXCEPTION WHEN OTHERS THEN
 RAISE NOTICE 'inventory SQLSTATE=% message=%',SQLSTATE,SQLERRM;
END $f$;
GRANT EXECUTE ON FUNCTION pg_temp.role_inventory() TO tally_void,tally_seal,tally_close,tally_dispute;
SET LOCAL ROLE tally_void;
SELECT pg_temp.role_inventory();
RESET ROLE;
SET LOCAL ROLE tally_seal;
SELECT pg_temp.role_inventory();
RESET ROLE;
SET LOCAL ROLE tally_close;
SELECT pg_temp.role_inventory();
RESET ROLE;
SET LOCAL ROLE tally_dispute;
SELECT pg_temp.role_inventory();
RESET ROLE;
-- Include internal constraint triggers in this inventory; user-trigger bodies
-- are printed separately. This is evidence for scope, not a path-coverage proof.
WITH writers AS (
 SELECT DISTINCT c.oid FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
 CROSS JOIN unnest(ARRAY['tally_void','tally_seal','tally_close','tally_dispute']) AS roles(role_name)
 WHERE n.nspname='public' AND c.relkind IN ('r','p')
 AND (has_table_privilege(roles.role_name,c.oid,'INSERT') OR has_any_column_privilege(roles.role_name,c.oid,'UPDATE'))
)
SELECT t.tgrelid::regclass AS relation,t.tgname,t.tgisinternal,t.tgenabled,
       pg_get_triggerdef(t.oid) AS definition,p.oid::regprocedure AS function,
       p.prosecdef,pg_get_userbyid(p.proowner) AS owner
FROM writers w JOIN pg_trigger t ON t.tgrelid=w.oid JOIN pg_proc p ON p.oid=t.tgfoid
ORDER BY t.tgrelid::regclass::text,t.tgname;
SELECT p.oid::regprocedure, pg_get_functiondef(p.oid)
FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname IN (
 'enforce_dry_run_no_ledger','enforce_dry_run_no_read_locks','enforce_dry_run_no_invoices',
 'enforce_reference_header','reference_version_receipt_held','enforce_rate_schedule_lifecycle',
 'stamp_reference_version_receipt','enforce_accounting_period','enforce_accounting_close_head',
 'enforce_accounting_snapshot_write','enforce_dispute_update','enforce_read_exception_gate',
 'enforce_invoice_predelivery_gate','enforce_invoice_has_snapshot','enforce_invoice_line_arithmetic',
 'enforce_invoice_line_class','enforce_invoice_surcharge_lines_and_bases','enforce_ledger_reversal',
 'enforce_ledger_suspense_posted','enforce_shortfall_reissue_rows','enforce_ledger_shortfall_source',
 'enforce_late_fee_ledger','ledger_tree_root','ledger_tree_ids','ledger_entry_remaining')
ORDER BY p.proname;
ROLLBACK;

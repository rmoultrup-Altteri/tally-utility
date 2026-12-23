-- Codex r5 SOURCE ONLY: NOT EXECUTED. Owner, fresh clone with frozen r5 applied.
-- Revoke clone TEMP from PUBLIC/tally_app/tally_core beforehand. No role DDL.
\set ON_ERROR_STOP on
BEGIN;

SELECT current_user, current_database(), current_setting('transaction_isolation');
SELECT rolname, rolsuper, rolbypassrls, rolinherit FROM pg_roles WHERE rolname IN ('tally','tally_app','tally_core');
SELECT has_database_privilege('tally_app', current_database(), 'TEMP') AS app_temp,
       has_database_privilege('tally_core', current_database(), 'TEMP') AS core_temp;
SELECT t.tgrelid::regclass, t.tgname, t.tgenabled, pg_get_triggerdef(t.oid)
FROM pg_trigger t WHERE NOT t.tgisinternal AND t.tgrelid IN
 ('public.collections_decisions'::regclass,'public.tenants'::regclass,
 'public.tenant_configuration_history'::regclass,'public.service_order_field_visits'::regclass,
 'public.dunning_events'::regclass) ORDER BY 1,2;
SELECT p.oid::regprocedure, p.prosecdef, p.provolatile, p.proconfig, p.proacl, md5(p.prosrc), pg_get_functiondef(p.oid)
FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname IN
 ('collections_subject_lock','collections_act_check','collections_cover_blocks','enforce_collections_decision',
 'enforce_decision_after_notices','enforce_dunning_event','enforce_dunning_communication',
 'enforce_notice_left_setting_forward','record_tenant_configuration_change','close_tenant_load_window',
 'enforce_visit_notice_and_read','project_bill_sending','backfill_bill_sendings','tenant_load_window_open',
 'enforce_invoice_predelivery_gate','enforce_invoice_exception','enforce_invoice_immutable','enforce_disconnect_order',
 'stamp_log_created_at','enforce_communication','enforce_notice_template_version','enforce_notice_template_variant') ORDER BY 1;
SELECT * FROM pg_policies WHERE schemaname='public' AND tablename IN ('communications','collections_decisions','tenants');
SELECT r, has_table_privilege(r,'public.communications','SELECT') AS notice_select,
 has_table_privilege(r,'public.collections_decisions','INSERT') AS decision_insert,
 has_function_privilege(r,'public.backfill_bill_sendings()','EXECUTE') AS backfill_execute
FROM unnest(ARRAY['tally_app','tally_core']) r;
SELECT conname,pg_get_constraintdef(oid) FROM pg_constraint
WHERE conrelid='public.notice_template_versions'::regclass ORDER BY conname;
-- All earlier invariants, not just the three refilled manifests. A caught
-- error is printed in full and does not prevent the next invariant's output.
DO $$ DECLARE f regprocedure; BEGIN
 FOR f IN SELECT p.oid::regprocedure FROM pg_proc p
 WHERE p.pronamespace='public'::regnamespace AND p.pronargs=0
 AND p.proname LIKE 'assert_%_invariants' ORDER BY p.proname LOOP
  BEGIN
   EXECUTE format('SELECT %s',f);
   RAISE NOTICE 'invariant % SQLSTATE=00000 message=passed',f;
  EXCEPTION WHEN OTHERS THEN
   RAISE NOTICE 'invariant % SQLSTATE=% message=%',f,SQLSTATE,SQLERRM;
  END;
 END LOOP;
END $$;
-- This is a catalogue audit, not a two-session race. CM17/CM18/CM19/CM20 still
-- need author execution on separate disposable clones. No COPY is used.
SELECT conrelid::regclass,conname,pg_get_constraintdef(oid)
FROM pg_constraint WHERE conrelid IN ('public.communications'::regclass,'public.dunning_events'::regclass,
'public.invoices'::regclass,'public.service_order_field_visits'::regclass,'public.meter_readings'::regclass)
AND contype='f' ORDER BY 1,2;

SELECT conrelid::regclass,conname,convalidated,pg_get_constraintdef(oid)
FROM pg_constraint WHERE conrelid IN ('public.communications'::regclass,'public.invoices'::regclass,
'public.collections_decisions'::regclass,'public.service_orders'::regclass)
AND (contype='f' OR conname='invoices_pdf_sha256_pair_check') ORDER BY 1,2;
SELECT p.oid::regprocedure,obj_description(p.oid,'pg_proc') AS comment
FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname IN
('enforce_notice_template_version','enforce_decision_after_notices','project_bill_sending',
 'enforce_notice_left_setting_forward','backfill_bill_sendings') ORDER BY 1;
ROLLBACK;

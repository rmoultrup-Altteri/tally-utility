-- Codex round 4: SOURCE-ONLY; NOT EXECUTED.
-- Author: run independently as owner tally on a fresh disposable clone with
-- patch-33-frozen-r4.sql strictly applied. Revoke clone TEMP from PUBLIC,
-- tally_app and tally_core before running. No role DDL. All changes roll back.
\set ON_ERROR_STOP on
\set VERBOSITY verbose
BEGIN;
SET LOCAL search_path = public, pg_temp;
SET LOCAL statement_timeout = '15s';
-- Catalog diagnostics, not a concurrency execution or an altered-schema test.
DO $$
DECLARE name text;
BEGIN
 FOREACH name IN ARRAY ARRAY[
 'assert_enrollment_guard_invariants','assert_collections_guard_invariants',
 'assert_dispute_guard_invariants','assert_shortfall_guard_invariants',
 'assert_suspense_pledge_guard_invariants','assert_cash_guard_invariants',
 'assert_periods_guard_invariants','assert_seal_role_invariants',
 'assert_core_role_invariants','assert_tenant_isolation_invariants',
 'assert_rule_table_invariants','assert_no_hard_delete_invariants',
 'assert_wave1_guard_invariants'] LOOP
   BEGIN
     EXECUTE format('SELECT public.%I()', name);
     RAISE NOTICE '%: SQLSTATE=00000 message=accepted', name;
   EXCEPTION WHEN OTHERS THEN
     RAISE NOTICE '%: SQLSTATE=% message=%', name, SQLSTATE, SQLERRM;
   END;
 END LOOP;
END $$;
SELECT c.relname, t.tgname, t.tgenabled, pg_get_triggerdef(t.oid)
 FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid
 WHERE NOT t.tgisinternal AND c.relnamespace='public'::regnamespace
 AND c.relname IN ('tenants','tenant_configuration_history',
 'tenant_load_window_closures','customer_program_enrollments',
 'customer_program_enrollment_events','payment_plan_terms','payment_plan_installments')
 ORDER BY c.relname,t.tgname;
-- Full definitions expose the order of explicit locks, stamps and recorder writes.
SELECT p.oid::regprocedure, p.prosecdef, p.provolatile, p.proconfig, pg_get_functiondef(p.oid)
 FROM pg_proc p WHERE p.pronamespace='public'::regnamespace
 AND p.proname IN ('enforce_tenant_cutover_date','record_tenant_configuration_change',
 'guard_tenant_configuration_history_source','close_tenant_load_window',
 'enforce_load_window_closure_written_once','enforce_enrollment_event',
 'enforce_enrollment_lifecycle','enforce_payment_plan_row',
 'recompute_do_not_disconnect','enforce_enrollment_attestation',
 'enforce_enrollment_not_pending_dispute','enforce_enrollment_not_agency_pledge')
 ORDER BY p.proname;
SELECT c.relname,c.relacl,c.relrowsecurity,c.relforcerowsecurity
 FROM pg_class c WHERE c.oid IN ('public.tenant_load_window_closures'::regclass,
 'public.customer_program_enrollment_events'::regclass,'public.program_types'::regclass);
SELECT rolname, has_database_privilege(rolname,current_database(),'TEMP') AS has_temp,
 has_database_privilege(rolname,current_database(),'CREATE') AS database_create,
 has_schema_privilege(rolname,'public','CREATE') AS public_create
 FROM pg_roles WHERE rolname IN ('tally_app','tally_core');
-- Diagnostic for currently active rows, including M1's approximate migration rows.
-- Expected: no rows. Final pre-patch enrollments need not have an active event.
SELECT e.id,e.status,count(v.id) AS activations
 FROM public.customer_program_enrollments e
 LEFT JOIN public.customer_program_enrollment_events v ON v.enrollment_id=e.id AND v.to_status='active'
 WHERE e.status='active' GROUP BY e.id,e.status HAVING count(v.id)<>1;
-- Every closure in the apply-time backfill candidate set should exist after apply.
-- This does not recreate a pre-apply database or certify strict apply twice.
SELECT DISTINCT h.tenant_id AS qualifying_history_without_closure
 FROM public.tenant_configuration_history h
 WHERE h.config_key='cutover_date' AND h.change_source='trigger'
 AND jsonb_typeof(h.old_value)='string'
 AND (h.old_value #>> '{}') ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
 AND CASE WHEN (h.old_value #>> '{}') ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
 THEN (h.effective_from AT TIME ZONE 'UTC')::date > (h.old_value #>> '{}')::date ELSE false END
 AND NOT EXISTS (SELECT 1 FROM public.tenant_load_window_closures w WHERE w.tenant_id=h.tenant_id);
ROLLBACK;

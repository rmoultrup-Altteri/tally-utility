-- Codex r3 SOURCE-ONLY prediction; NOT EXECUTED.
-- Author: run as owner tally on a fresh disposable clone with frozen r3 applied.
-- Revoke clone TEMP from PUBLIC, tally_app, tally_core before running.
-- No roles are created/altered. Helpers are owner-created, SECURITY INVOKER.
\set ON_ERROR_STOP on
\set VERBOSITY verbose
BEGIN;
SET LOCAL search_path = public, pg_temp;
SET LOCAL statement_timeout = '15s';
CREATE FUNCTION pg_temp.u(n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('codex33r1/' || n)::uuid $$;
CREATE FUNCTION pg_temp.day() RETURNS date LANGUAGE sql STABLE AS $$ SELECT (now() AT TIME ZONE 'UTC')::date $$;
CREATE FUNCTION pg_temp.attempt(label text, command text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE n bigint;
BEGIN
  EXECUTE command;
  GET DIAGNOSTICS n = ROW_COUNT;
  RAISE NOTICE '%: SQLSTATE=00000 message=accepted row_count=%', label, n;
  RETURN '00000';
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE '%: SQLSTATE=% message=%', label, SQLSTATE, SQLERRM;
  RETURN SQLSTATE;
END $$;
CREATE FUNCTION pg_temp.enr(n text, c text, typ text DEFAULT 'elderly_disabled', start_day date DEFAULT pg_temp.day(), end_day date DEFAULT NULL, pred text DEFAULT NULL) RETURNS void LANGUAGE sql AS $$
 INSERT INTO public.customer_program_enrollments(id,tenant_id,customer_id,program_type,effective_start_date,effective_end_date,supersedes_enrollment_id)
 VALUES(pg_temp.u(n),pg_temp.u('tenant'),pg_temp.u(c),typ,start_day,end_day,CASE WHEN pred IS NULL THEN NULL ELSE pg_temp.u(pred) END)
$$;
CREATE FUNCTION pg_temp.act(n text) RETURNS void LANGUAGE sql AS $$
 INSERT INTO public.customer_program_enrollment_events(id,tenant_id,enrollment_id,to_status,effective_date,reason)
 SELECT pg_temp.u('act/'||n),tenant_id,id,'active',effective_start_date,'probe activation'
 FROM public.customer_program_enrollments WHERE id=pg_temp.u(n)
$$;
CREATE FUNCTION pg_temp.show(n text) RETURNS jsonb LANGUAGE sql AS $$
 SELECT jsonb_build_object('name',n,'status',e.status,'program_type',e.program_type,'customer',e.customer_id,
 'protected_now',c.do_not_disconnect,'events',(SELECT jsonb_agg(jsonb_build_object('from',v.from_status,'to',v.to_status,'effective',v.effective_date,'load',v.is_load)) FROM public.customer_program_enrollment_events v WHERE v.enrollment_id=e.id))
 FROM public.customer_program_enrollments e JOIN public.customers c ON c.id=e.customer_id WHERE e.id=pg_temp.u(n)
$$;
GRANT EXECUTE ON FUNCTION pg_temp.u(text),pg_temp.day(),pg_temp.attempt(text,text),pg_temp.enr(text,text,text,date,date,text),pg_temp.act(text),pg_temp.show(text) TO tally_app, tally_core;
INSERT INTO public.tenants(id,name,slug,cutover_date) VALUES(pg_temp.u('tenant'),'Codex 33 r1','codex-33-r1',pg_temp.day()-400);
INSERT INTO public.users(id,tenant_id,display_name,email,role,is_active) VALUES
 (pg_temp.u('op'),pg_temp.u('tenant'),'Operator','op@codex33.test','operator',true),
 (pg_temp.u('admin'),pg_temp.u('tenant'),'Supervisor','admin@codex33.test','tenant_admin',true);
INSERT INTO public.customers(id,tenant_id,customer_number,customer_type)
 SELECT pg_temp.u('c'||i),pg_temp.u('tenant'),'CODEX33-'||i,'residential' FROM generate_series(1,20) i;
SELECT set_config('app.user_id',pg_temp.u('op')::text,true);

-- Normal invariant calls; each failure reports its exact state/message.
DO $$ DECLARE f text; BEGIN
 FOREACH f IN ARRAY ARRAY['assert_enrollment_guard_invariants','assert_collections_guard_invariants',
 'assert_dispute_guard_invariants','assert_suspense_pledge_guard_invariants','assert_wave1_guard_invariants',
 'assert_shortfall_guard_invariants','assert_cash_guard_invariants','assert_periods_guard_invariants',
 'assert_seal_role_invariants','assert_core_role_invariants','assert_tenant_isolation_invariants',
 'assert_rule_table_invariants','assert_no_hard_delete_invariants'] LOOP
 PERFORM pg_temp.attempt(f,format('SELECT public.%I()',f));
 END LOOP;
END $$;
SAVEPOINT column_acl;
GRANT UPDATE(reason) ON public.customer_program_enrollment_events TO tally_core;
SELECT pg_temp.attempt('S invariant should detect column grant', 'SELECT public.assert_enrollment_guard_invariants()');
ROLLBACK TO column_acl;
SAVEPOINT required_value;
ALTER TABLE public.payment_plan_terms ALTER COLUMN current_bills_required DROP NOT NULL;
SELECT pg_temp.attempt('S invariant should detect missing required value', 'SELECT public.assert_enrollment_guard_invariants()');
ROLLBACK TO required_value;
SAVEPOINT extra_trigger;
CREATE TRIGGER codex_extra BEFORE UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION public.update_updated_at();
SELECT pg_temp.attempt('control extra trigger should fail', 'SELECT public.assert_enrollment_guard_invariants()');
ROLLBACK TO extra_trigger;
SAVEPOINT table_acl;
GRANT UPDATE ON public.customer_program_enrollment_events TO tally_core;
SELECT pg_temp.attempt('control table grant should fail', 'SELECT public.assert_enrollment_guard_invariants()');
ROLLBACK TO table_acl;
SAVEPOINT renewal_fk;
ALTER TABLE public.customer_program_enrollments DROP CONSTRAINT customer_program_enrollments_supersedes_enrollment_id_fkey;
SELECT pg_temp.attempt('renewal_fk must be detected','SELECT public.assert_enrollment_guard_invariants()');
ROLLBACK TO renewal_fk;
SAVEPOINT expiry_check;
ALTER TABLE public.customer_program_enrollments DROP CONSTRAINT customer_program_enrollments_expiry_type_check;
SELECT pg_temp.attempt('expiry_check must be detected','SELECT public.assert_enrollment_guard_invariants()');
ROLLBACK TO expiry_check;
SAVEPOINT type_acl;
GRANT UPDATE ON public.program_types TO tally_app;
SELECT pg_temp.attempt('type_acl must be detected','SELECT public.assert_enrollment_guard_invariants()');
ROLLBACK TO type_acl;
SAVEPOINT type_column_acl;
GRANT UPDATE (is_disconnect_protective) ON public.program_types TO tally_app;
SELECT pg_temp.attempt('type_column_acl must be detected','SELECT public.assert_enrollment_guard_invariants()');
ROLLBACK TO type_column_acl;
-- Old battery V5 used a comma-separated privilege list. This control demonstrates
-- why individual privilege predicates are needed: core has SELECT alone.
SELECT has_table_privilege('tally_core','public.payment_plan_terms','INSERT, UPDATE, SELECT') AS combined,
 has_table_privilege('tally_core','public.payment_plan_terms','INSERT') AS insert_priv,
 has_table_privilege('tally_core','public.payment_plan_terms','UPDATE') AS update_priv,
 has_table_privilege('tally_core','public.payment_plan_terms','SELECT') AS select_priv;
-- r2 catalogue evidence: predecessor FOR UPDATE must precede successor UPDATE.
-- This is not a two-session race or a measured deadlock result.
SELECT pg_get_functiondef('public.enforce_enrollment_event()'::regprocedure),
 pg_get_functiondef('public.recompute_do_not_disconnect()'::regprocedure);
SELECT t.tgname,t.tgenabled,pg_get_triggerdef(t.oid) FROM pg_trigger t
 WHERE t.tgrelid='public.customer_program_enrollments'::regclass AND NOT t.tgisinternal ORDER BY t.tgname;
SELECT r.rolname,c.relname,
 has_table_privilege(r.oid,c.oid,'SELECT') AS can_read,
 has_table_privilege(r.oid,c.oid,'INSERT') AS can_insert,
 has_table_privilege(r.oid,c.oid,'UPDATE') AS can_update,
 has_any_column_privilege(r.oid,c.oid,'UPDATE') AS any_update_column,
 has_database_privilege(r.oid,current_database(),'TEMP') AS has_temp
 FROM pg_roles r CROSS JOIN pg_class c
 WHERE r.rolname LIKE 'tally%' AND c.oid IN('public.customer_program_enrollments'::regclass,
 'public.customer_program_enrollment_events'::regclass,'public.payment_plan_terms'::regclass,'public.payment_plan_installments'::regclass)
 ORDER BY r.rolname,c.relname;

RESET ROLE;
ROLLBACK;

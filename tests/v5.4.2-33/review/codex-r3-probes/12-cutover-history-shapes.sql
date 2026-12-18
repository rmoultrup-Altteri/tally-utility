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
INSERT INTO public.tenants(id,name,slug,cutover_date) VALUES(pg_temp.u('tenant'),'Codex 33 r1','codex-33-r1',pg_temp.day());
INSERT INTO public.users(id,tenant_id,display_name,email,role,is_active) VALUES
 (pg_temp.u('op'),pg_temp.u('tenant'),'Operator','op@codex33.test','operator',true),
 (pg_temp.u('admin'),pg_temp.u('tenant'),'Supervisor','admin@codex33.test','tenant_admin',true);
INSERT INTO public.customers(id,tenant_id,customer_number,customer_type)
 SELECT pg_temp.u('c'||i),pg_temp.u('tenant'),'CODEX33-'||i,'residential' FROM generate_series(1,20) i;
SELECT set_config('app.user_id',pg_temp.u('op')::text,true);



-- A loaded protection is entered while the window is open, then go-live passes.
SELECT pg_temp.enr('loaded','c1','elderly_disabled',pg_temp.day()-400);
INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('loaded'),'active',pg_temp.day()-400,'migration',true);
UPDATE public.tenants SET cutover_date=pg_temp.day()-300 WHERE id=pg_temp.u('tenant');
SAVEPOINT closed_window;
-- Control: separate statements must retain the closed window.
UPDATE public.tenants SET cutover_date=pg_temp.day()+30 WHERE id=pg_temp.u('tenant');
SET LOCAL ROLE tally_app;
SELECT pg_temp.attempt('separate statements: expect M2', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('loaded'),'expired',pg_temp.day()-200,'migration end',true)$q$);
RESET ROLE;
ROLLBACK TO closed_window;
-- Platform-admin app user is allowed to change cutover; no role DDL.
INSERT INTO public.users(id,tenant_id,display_name,email,role,is_active)
 VALUES(pg_temp.u('platform'),pg_temp.u('tenant'),'Platform','platform@codex33.test','platform_admin',true);
SELECT set_config('app.user_id',pg_temp.u('platform')::text,true);
SET LOCAL ROLE tally_app;
SELECT pg_temp.attempt('B1 dependent CTE: predicted admitted before AFTER history recorder', $q$
 WITH moved AS (
   UPDATE public.tenants SET cutover_date=pg_temp.day()+30 WHERE id=pg_temp.u('tenant') RETURNING id
 )
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 SELECT id,pg_temp.u('loaded'),'expired',pg_temp.day()-200,'migration end',true FROM moved$q$);
SELECT pg_temp.show('loaded');
SELECT cutover_date FROM public.tenants WHERE id=pg_temp.u('tenant');
SELECT old_value,new_value,effective_from,change_source FROM public.tenant_configuration_history
 WHERE tenant_id=pg_temp.u('tenant') AND config_key='cutover_date' ORDER BY seq;
RESET ROLE;
ROLLBACK TO closed_window;
-- Owner replica: same statement shape, no ALTER/DISABLE of guards.
SET LOCAL session_replication_role=replica;
SELECT pg_temp.attempt('B1 owner replica CTE: predicted admitted', $q$
 WITH moved AS (UPDATE public.tenants SET cutover_date=NULL WHERE id=pg_temp.u('tenant') RETURNING id)
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 SELECT id,pg_temp.u('loaded'),'expired',pg_temp.day()-200,'migration end',true FROM moved$q$);
SELECT pg_temp.show('loaded');
SET LOCAL session_replication_role=origin;
ROLLBACK TO closed_window;
-- End the closed-window fixture, returning to open-window setup.
ROLLBACK;

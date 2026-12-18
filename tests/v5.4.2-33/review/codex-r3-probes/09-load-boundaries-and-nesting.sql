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


-- Start on go-live day, then clear it before it has passed (r3); user roles themselves are never changed.
UPDATE public.tenants SET cutover_date=NULL WHERE id=pg_temp.u('tenant');
SET LOCAL ROLE tally_app;
SELECT pg_temp.enr('live','c1'); SELECT pg_temp.act('live');
SELECT pg_temp.attempt('open window but live history: M3',$q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('live'),'expired',pg_temp.day()-1,'load',true)$q$);
-- A load renewal also tests the predecessor's history through its nested event.
SELECT pg_temp.enr('load-renewal','c1','elderly_disabled',pg_temp.day(),NULL,'live');
SELECT pg_temp.attempt('load renewal of live predecessor: M3 and rollback both projections',$q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('load-renewal'),'active',pg_temp.day(),'load',true)$q$);
SELECT pg_temp.show('live'),pg_temp.show('load-renewal');
SELECT pg_temp.enr('loaded','c2','elderly_disabled',pg_temp.day()-30);
SELECT pg_temp.attempt('null cutover allows load activation',$q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('loaded'),'active',pg_temp.day()-30,'load',true)$q$);
SELECT pg_temp.attempt('future load end refused S5a',$q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('loaded'),'canceled',pg_temp.day()+1,'load',true)$q$);
SELECT pg_temp.attempt('historical load end accepted without supervisor',$q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('loaded'),'canceled',pg_temp.day()-10,'load',true)$q$);
SELECT pg_temp.show('loaded');
SELECT pg_temp.enr('same-statement','c3');
SELECT pg_temp.attempt('live then load in one VALUES statement: M3, no partial activation',$q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('same-statement'),'active',pg_temp.day(),'live',false),
       (pg_temp.u('tenant'),pg_temp.u('same-statement'),'expired',pg_temp.day(),'load',true)$q$);
SELECT pg_temp.show('same-statement');
RESET ROLE;
UPDATE public.tenants SET cutover_date=pg_temp.day() WHERE id=pg_temp.u('tenant');
SET LOCAL ROLE tally_app;
SELECT pg_temp.enr('cutover-day','c4','elderly_disabled',pg_temp.day()+10);
SELECT pg_temp.attempt('cutover day and future activation allowed',$q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('cutover-day'),'active',pg_temp.day()+10,'load',true)$q$);
SELECT pg_temp.show('cutover-day');
SELECT pg_temp.enr('load-pred','c5','elderly_disabled',pg_temp.day()-10,pg_temp.day()+50);
INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('load-pred'),'active',pg_temp.day()-10,'load',true);
SELECT pg_temp.enr('load-succ','c5','elderly_disabled',pg_temp.day()-5,pg_temp.day()+5,'load-pred');
SELECT pg_temp.attempt('load renewal of loaded predecessor allowed, nested event dated renewal start (five days ago)',$q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('load-succ'),'active',pg_temp.day()-5,'load renewal',true)$q$);
SELECT pg_temp.show('load-pred'),pg_temp.show('load-succ');
RESET ROLE;
UPDATE public.tenants SET cutover_date=pg_temp.day()-1 WHERE id=pg_temp.u('tenant');
-- Owner also reaches M2; replica mode is not loading authorization.
SET LOCAL session_replication_role=replica;
SELECT pg_temp.enr('owner-load','c6');
SELECT pg_temp.attempt('owner replica after go-live M2',$q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('owner-load'),'active',pg_temp.day(),'load',true)$q$);
SET LOCAL session_replication_role=origin;
ROLLBACK;

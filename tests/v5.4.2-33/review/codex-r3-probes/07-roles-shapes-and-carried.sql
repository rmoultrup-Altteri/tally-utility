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


INSERT INTO public.tenants(id,name,slug) VALUES(pg_temp.u('tenant2'),'Other probe utility','codex33-other');
INSERT INTO public.users(id,tenant_id,display_name,email,role,is_active) VALUES
 (pg_temp.u('platform'),pg_temp.u('tenant2'),'Platform','plat@codex33.test','platform_admin',true),
 (pg_temp.u('otheradmin'),pg_temp.u('tenant2'),'Other admin','other@codex33.test','tenant_admin',true),
 (pg_temp.u('inactive'),pg_temp.u('tenant'),'Inactive','inactive@codex33.test','tenant_admin',false);
-- Direct status attempts under each existing tally role, including owners.
SELECT pg_temp.enr('direct','c1');
DO $$ DECLARE r text; BEGIN
 FOR r IN SELECT rolname FROM pg_roles WHERE rolname LIKE 'tally%' ORDER BY rolname LOOP
  BEGIN
   EXECUTE format('SET LOCAL ROLE %I',r);
   PERFORM pg_temp.attempt('direct status as '||r,$q$UPDATE public.customer_program_enrollments SET status='active' WHERE id=pg_temp.u('direct')$q$);
   RESET ROLE;
  EXCEPTION WHEN OTHERS THEN
   RAISE NOTICE 'role %: SQLSTATE=% message=%',r,SQLSTATE,SQLERRM;
   RESET ROLE;
  END;
 END LOOP;
END $$;
SET LOCAL ROLE tally_app;
SELECT pg_temp.enr('multi','c2','budget_billing');
SELECT pg_temp.attempt('multi-row activation then completion',$q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 VALUES(pg_temp.u('tenant'),pg_temp.u('multi'),'active',pg_temp.day(),'activate'),
       (pg_temp.u('tenant'),pg_temp.u('multi'),'completed',pg_temp.day(),'finish')$q$);
SELECT pg_temp.show('multi');
SELECT pg_temp.enr('cte','c3','budget_billing');
SELECT pg_temp.attempt('dependent writable CTE',$q$
 WITH a AS (
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 VALUES(pg_temp.u('tenant'),pg_temp.u('cte'),'active',pg_temp.day(),'activate') RETURNING enrollment_id,tenant_id)
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 SELECT tenant_id,enrollment_id,'completed',pg_temp.day(),'finish' FROM a$q$);
SELECT pg_temp.show('cte');
SELECT pg_temp.attempt('backfill forgery no user',$q$
 SELECT set_config('app.user_id','',true);
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,from_status,recorded_by,effective_date,reason,is_load)
 VALUES(pg_temp.u('tenant'),pg_temp.u('direct'),'active',NULL,NULL,pg_temp.day(),'backfill',true)$q$);
SELECT set_config('app.user_id',pg_temp.u('op')::text,true);
SELECT pg_temp.enr('med','c4','medical_certificate');
SELECT pg_temp.attempt('-19 certificate required', $q$SELECT pg_temp.act('med')$q$);
SELECT pg_temp.attempt('-24 retired pledge', $q$SELECT pg_temp.enr('pledge','c5','agency_pledge')$q$);
SELECT pg_temp.attempt('-25 retired dispute', $q$SELECT pg_temp.enr('dispute','c5','pending_dispute')$q$);
SELECT pg_temp.enr('pred','c6'); SELECT pg_temp.act('pred');
SELECT pg_temp.enr('succ','c6','elderly_disabled',pg_temp.day(),NULL,'pred');
RESET ROLE;
SELECT count(*) AS history_before FROM public.customer_attribute_history WHERE customer_id=pg_temp.u('c6') AND attribute='do_not_disconnect';
SET LOCAL ROLE tally_app;
SELECT pg_temp.attempt('normal renewal', $q$SELECT pg_temp.act('succ')$q$);
SELECT pg_temp.show('pred'),pg_temp.show('succ');
RESET ROLE;
SELECT count(*) AS history_after FROM public.customer_attribute_history WHERE customer_id=pg_temp.u('c6') AND attribute='do_not_disconnect';
SET LOCAL ROLE tally_app;
SELECT pg_temp.attempt('second independent active refused', $q$
 SELECT pg_temp.enr('duplicate','c6'); SELECT pg_temp.act('duplicate')$q$);
SELECT pg_temp.attempt('facts frozen', $q$UPDATE public.customer_program_enrollments SET effective_start_date=effective_start_date-1 WHERE id=pg_temp.u('succ')$q$);
SELECT pg_temp.attempt('operator cancel gate', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,evidence_ref)
 VALUES(pg_temp.u('tenant'),pg_temp.u('succ'),'canceled',pg_temp.day(),'end','letter')$q$);
SELECT set_config('app.user_id',pg_temp.u('platform')::text,true);
SELECT pg_temp.attempt('platform cannot cancel', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,evidence_ref)
 VALUES(pg_temp.u('tenant'),pg_temp.u('succ'),'canceled',pg_temp.day(),'end','letter')$q$);
SELECT set_config('app.user_id',pg_temp.u('otheradmin')::text,true);
SELECT pg_temp.attempt('otheradmin cannot cancel', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,evidence_ref)
 VALUES(pg_temp.u('tenant'),pg_temp.u('succ'),'canceled',pg_temp.day(),'end','letter')$q$);
SELECT set_config('app.user_id',pg_temp.u('inactive')::text,true);
SELECT pg_temp.attempt('inactive cannot cancel', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,evidence_ref)
 VALUES(pg_temp.u('tenant'),pg_temp.u('succ'),'canceled',pg_temp.day(),'end','letter')$q$);
SELECT set_config('app.user_id',pg_temp.u('admin')::text,true);
SELECT pg_temp.attempt('supervisor cancellation', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,evidence_ref)
 VALUES(pg_temp.u('tenant'),pg_temp.u('succ'),'canceled',pg_temp.day(),'end','letter')$q$);
SELECT pg_temp.show('succ');
SELECT pg_temp.attempt('final stays final', $q$SELECT pg_temp.act('succ')$q$);
RESET ROLE;
-- COPY runs as owner: print the COPY error itself with verbose SQLSTATE;
-- NEVER infer a COPY outcome from LAST_ERROR_SQLSTATE.
SELECT set_config('app.user_id',pg_temp.u('op')::text,true);
SELECT pg_temp.enr('copy','c7','elderly_disabled',DATE '2026-01-01');
SAVEPOINT copy_failure;
\set ON_ERROR_STOP off
COPY public.customer_program_enrollments(tenant_id,customer_id,program_type,effective_start_date,status) FROM STDIN;
2486567b-2d63-15dc-7c6c-3a1c43de86d7	174acc29-d80d-3943-b891-7c47b739e0fe	elderly_disabled	2026-01-01	active
\.
\errverbose
ROLLBACK TO copy_failure;
\set ON_ERROR_STOP on
COPY public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason) FROM STDIN;
2486567b-2d63-15dc-7c6c-3a1c43de86d7	0087528d-8614-f81b-64b2-9b406a6aa67a	active	2026-01-01	COPY activation
\.
SELECT pg_temp.show('copy');
SAVEPOINT copy_final;
\set ON_ERROR_STOP off
COPY public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason) FROM STDIN;
2486567b-2d63-15dc-7c6c-3a1c43de86d7	0087528d-8614-f81b-64b2-9b406a6aa67a	superseded	2026-01-01	COPY forbidden supersession
\.
\errverbose
ROLLBACK TO copy_final;
\set ON_ERROR_STOP on
ROLLBACK;
-- Separate transactions: SET TRANSACTION must precede all reads.
BEGIN ISOLATION LEVEL REPEATABLE READ;
SET LOCAL ROLE tally_app;
DO $$ BEGIN
 BEGIN
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 VALUES('00000000-0000-0000-0000-000000000000','00000000-0000-0000-0000-000000000000','active',CURRENT_DATE,'isolation');
 RAISE NOTICE 'RR event: SQLSTATE=00000 message=accepted';
 EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'RR event: SQLSTATE=% message=%',SQLSTATE,SQLERRM; END;
END $$;
RESET ROLE;
ROLLBACK;
BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL ROLE tally_app;
DO $$ BEGIN
 BEGIN
 INSERT INTO public.payment_plan_terms(enrollment_id,tenant_id,covered_amount,current_bills_required)
 VALUES('00000000-0000-0000-0000-000000000000','00000000-0000-0000-0000-000000000000',1,true);
 RAISE NOTICE 'serializable plan: SQLSTATE=00000 message=accepted';
 EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'serializable plan: SQLSTATE=% message=%',SQLSTATE,SQLERRM; END;
END $$;
RESET ROLE;
ROLLBACK;

-- Codex round 4: SOURCE-ONLY; NOT EXECUTED.
-- Author: run independently as owner tally on a fresh disposable clone with
-- patch-33-frozen-r4.sql strictly applied. Revoke clone TEMP from PUBLIC,
-- tally_app and tally_core before running. No role DDL. All changes roll back.
\set ON_ERROR_STOP on
\set VERBOSITY verbose
BEGIN;
SET LOCAL search_path = public, pg_temp;
SET LOCAL statement_timeout = '15s';
CREATE FUNCTION pg_temp.u(n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
 SELECT md5('codex33r4/' || n)::uuid
$$;
CREATE FUNCTION pg_temp.day() RETURNS date LANGUAGE sql STABLE AS $$
 SELECT (now() AT TIME ZONE 'UTC')::date
$$;
CREATE FUNCTION pg_temp.check_result(label text, good boolean) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
 IF good IS DISTINCT FROM true THEN
   RAISE EXCEPTION 'FAIL %', label;
 END IF;
 RAISE NOTICE 'PASS %', label;
END $$;
CREATE FUNCTION pg_temp.expect(label text, command text, wanted text, tag text DEFAULT '') RETURNS void LANGUAGE plpgsql AS $$
DECLARE actual text := '00000'; message text := 'accepted';
BEGIN
 BEGIN
   EXECUTE command;
 EXCEPTION WHEN OTHERS THEN
   actual := SQLSTATE; message := SQLERRM;
   RAISE NOTICE '%: SQLSTATE=% message=%', label, actual, message;
 END;
 IF actual = '00000' THEN RAISE NOTICE '%: SQLSTATE=00000 message=accepted', label; END IF;
 IF actual <> wanted OR strpos(message, tag) = 0 THEN
   RAISE EXCEPTION 'FAIL %: expected % / %, got % / %', label, wanted, tag, actual, message;
 END IF;
END $$;

INSERT INTO public.tenants(id,name,slug,cutover_date)
 VALUES(pg_temp.u('tenant'),'Codex r4 plans','codex-r4-plans',NULL);
INSERT INTO public.users(id,tenant_id,display_name,email,role,is_active) VALUES
 (pg_temp.u('op'),pg_temp.u('tenant'),'Operator','op@codex-r4.test','operator',true),
 (pg_temp.u('supervisor'),pg_temp.u('tenant'),'Supervisor','supervisor@codex-r4.test','tenant_admin',true);
INSERT INTO public.customers(id,tenant_id,customer_number,customer_type)
 SELECT pg_temp.u('c'||i),pg_temp.u('tenant'),'R4-'||i,'residential' FROM generate_series(1,8) i;
CREATE FUNCTION pg_temp.plan(n text,c text,starts date,due date,loaded boolean DEFAULT false,pred text DEFAULT NULL)
 RETURNS void LANGUAGE plpgsql AS $$
BEGIN
 INSERT INTO public.customer_program_enrollments(id,tenant_id,customer_id,program_type,effective_start_date,supersedes_enrollment_id)
 VALUES(pg_temp.u(n),pg_temp.u('tenant'),pg_temp.u(c),'payment_arrangement',starts,
 CASE WHEN pred IS NULL THEN NULL ELSE pg_temp.u(pred) END);
 INSERT INTO public.payment_plan_terms(enrollment_id,tenant_id,covered_amount,current_bills_required)
 VALUES(pg_temp.u(n),pg_temp.u('tenant'),10,true);
 INSERT INTO public.payment_plan_installments(id,tenant_id,enrollment_id,installment_number,due_date,amount)
 VALUES(pg_temp.u(n||'/i'),pg_temp.u('tenant'),pg_temp.u(n),1,due,10);
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load,recorded_at)
 VALUES(pg_temp.u('tenant'),pg_temp.u(n),'active',starts,'r4 functional activation',loaded,TIMESTAMPTZ '2000-01-01 00:00:00+00');
END $$;
CREATE FUNCTION pg_temp.miss(n text,on_day date,loaded boolean DEFAULT false) RETURNS void LANGUAGE sql AS $$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load,breach_cause,installment_id)
 VALUES(pg_temp.u('tenant'),pg_temp.u(n),'breached',on_day,'installment unpaid',loaded,'missed_installment',pg_temp.u(n||'/i'))
$$;
DO $$
DECLARE f regprocedure;
BEGIN
 FOR f IN SELECT p.oid::regprocedure FROM pg_proc p WHERE p.pronamespace=pg_my_temp_schema() LOOP
   EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app, tally_core', f);
 END LOOP;
END $$;
SELECT set_config('app.user_id',pg_temp.u('op')::text,true);
SET LOCAL ROLE tally_app;
SELECT pg_temp.plan('down-payment','c1',pg_temp.day(),pg_temp.day()-1);
SELECT pg_temp.expect('earlier down payment is not a live missed installment',
 $q$SELECT pg_temp.miss('down-payment',pg_temp.day())$q$,'23514','[P4b]');
SELECT pg_temp.plan('today','c2',pg_temp.day(),pg_temp.day());
SELECT pg_temp.expect('due today is not missed today',
 $q$SELECT pg_temp.miss('today',pg_temp.day())$q$,'23514','[P4b]');
SELECT pg_temp.plan('recorded-earlier','c3',pg_temp.day()-5,pg_temp.day()-5);
RESET ROLE;
-- Historical test fixture only, matching the battery's documented aging technique.
ALTER TABLE public.customer_program_enrollment_events DISABLE TRIGGER b_enforce_enrollment_event_append_only;
UPDATE public.customer_program_enrollment_events SET recorded_at=recorded_at-interval '5 days'
 WHERE enrollment_id=pg_temp.u('recorded-earlier') AND to_status='active';
ALTER TABLE public.customer_program_enrollment_events ENABLE ALWAYS TRIGGER b_enforce_enrollment_event_append_only;
SET LOCAL ROLE tally_app;
SELECT pg_temp.expect('due on recorded day, before breach',
 $q$SELECT pg_temp.miss('recorded-earlier',pg_temp.day())$q$,'00000');
SELECT pg_temp.plan('load','c4',pg_temp.day()-20,pg_temp.day()-10,true);
SELECT pg_temp.expect('historical load permits due-on-breach equality',
 $q$SELECT pg_temp.miss('load',pg_temp.day()-10,true)$q$,'00000');
SELECT pg_temp.plan('predecessor','c5',pg_temp.day(),pg_temp.day()+10);
SELECT pg_temp.plan('successor','c5',pg_temp.day(),pg_temp.day()+20,false,'predecessor');
RESET ROLE;
SET LOCAL session_replication_role=replica;
SELECT pg_temp.plan('replica','c6',pg_temp.day(),pg_temp.day()+10);
SET LOCAL session_replication_role=origin;
-- Caller timestamps are ignored by the normal event API, including replica mode.
SELECT pg_temp.check_result('one database-stamped activation for every new plan',
 NOT EXISTS (
 SELECT e.id FROM public.customer_program_enrollments e
 LEFT JOIN public.customer_program_enrollment_events v ON v.enrollment_id=e.id AND v.to_status='active'
 WHERE e.tenant_id=pg_temp.u('tenant') AND e.id<>pg_temp.u('recorded-earlier')
 GROUP BY e.id HAVING count(v.id)<>1 OR bool_and(v.recorded_at=now()) IS DISTINCT FROM true));
SELECT pg_temp.check_result('normal renewal retained both moves',
 (SELECT status='superseded' FROM public.customer_program_enrollments WHERE id=pg_temp.u('predecessor'))
 AND (SELECT status='active' FROM public.customer_program_enrollments WHERE id=pg_temp.u('successor'))
 AND (SELECT count(*)=1 FROM public.customer_program_enrollment_events WHERE enrollment_id=pg_temp.u('predecessor') AND to_status='superseded'));
-- Completion's supported supervisor path, with evidence.
SELECT set_config('app.user_id',pg_temp.u('supervisor')::text,true);
SET LOCAL ROLE tally_app;
SELECT pg_temp.expect('protective completion with supervisor and evidence', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,evidence_ref)
 VALUES(pg_temp.u('tenant'),pg_temp.u('today'),'completed',pg_temp.day(),'paid in full','receipt r4')$q$,'00000');
RESET ROLE;
SELECT e.id,e.status,v.to_status,v.effective_date,v.recorded_at,c.do_not_disconnect
 FROM public.customer_program_enrollments e
 JOIN public.customer_program_enrollment_events v ON v.enrollment_id=e.id
 JOIN public.customers c ON c.id=e.customer_id
 WHERE e.tenant_id=pg_temp.u('tenant') ORDER BY e.id,v.to_status;
ROLLBACK;

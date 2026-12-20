-- Codex round 6: SOURCE-ONLY; NOT EXECUTED.
-- Author: run independently as owner tally on a fresh disposable clone with
-- patch-33-frozen-r6.sql strictly applied. Revoke clone TEMP from PUBLIC,
-- tally_app and tally_core before running. No role DDL. All changes roll back.
\set ON_ERROR_STOP on
\set VERBOSITY verbose
BEGIN ISOLATION LEVEL READ COMMITTED;
SET LOCAL TIME ZONE 'UTC';
SET LOCAL search_path = public, pg_temp;
SET LOCAL statement_timeout = '15s';
CREATE FUNCTION pg_temp.u(n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
 SELECT md5('codex33r6/' || n)::uuid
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

DO $$ BEGIN
 IF current_user <> 'tally' THEN RAISE EXCEPTION 'Run as owner tally on a fresh disposable r6 clone'; END IF;
END $$;
INSERT INTO public.tenants(id,name,slug,cutover_date)
 VALUES(pg_temp.u('tenant'),'Codex r6 plans','codex-r6-plans',NULL);
INSERT INTO public.users(id,tenant_id,display_name,email,role,is_active) VALUES
 (pg_temp.u('op'),pg_temp.u('tenant'),'Operator','op@codex-r6.test','operator',true),
 (pg_temp.u('supervisor'),pg_temp.u('tenant'),'Supervisor','supervisor@codex-r6.test','tenant_admin',true);
INSERT INTO public.customers(id,tenant_id,customer_number,customer_type)
 SELECT pg_temp.u('c'||i),pg_temp.u('tenant'),'R6-'||i,'residential' FROM generate_series(1,8) i;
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
 VALUES(pg_temp.u('tenant'),pg_temp.u(n),'active',starts,'r6 functional activation',loaded,TIMESTAMPTZ '2000-01-01 00:00:00+00');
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

SELECT pg_temp.plan('before','c1',pg_temp.day()-6,pg_temp.day()-6);
SELECT pg_temp.plan('equal','c2',pg_temp.day()-6,pg_temp.day()-5);
SELECT pg_temp.plan('due-today','c3',pg_temp.day()-6,pg_temp.day());
RESET ROLE;
CREATE TEMP TABLE events_before AS SELECT * FROM public.customer_program_enrollment_events
 WHERE tenant_id=pg_temp.u('tenant');
ALTER TABLE public.customer_program_enrollment_events DISABLE TRIGGER b_enforce_enrollment_event_append_only;
UPDATE public.customer_program_enrollment_events SET recorded_at=recorded_at-interval '5 days'
 WHERE tenant_id=pg_temp.u('tenant') AND to_status='active';
ALTER TABLE public.customer_program_enrollment_events ENABLE ALWAYS TRIGGER b_enforce_enrollment_event_append_only;
SELECT pg_temp.check_result('aging changes only recorded_at on three stamped activations',
 (SELECT count(*)=3 AND bool_and(b.recorded_at=now()) AND
 bool_and((to_jsonb(v)-'recorded_at')=(to_jsonb(b)-'recorded_at'))
 FROM public.customer_program_enrollment_events v JOIN events_before b USING(id)));
SELECT pg_temp.expect('invariant after active-event aging',
 'SELECT public.assert_enrollment_guard_invariants()','00000');
SELECT pg_temp.expect('activation append-only restored',
 $q$UPDATE public.customer_program_enrollment_events SET recorded_at=now() WHERE enrollment_id=pg_temp.u('before')$q$,
 '23514','[S1d]');
SET LOCAL ROLE tally_app;
SELECT pg_temp.expect('one day before recorded day is refused',
 $q$SELECT pg_temp.miss('before',pg_temp.day())$q$,'23514','[P4b]');
SELECT pg_temp.expect('due on recorded day and before breach is admitted',
 $q$SELECT pg_temp.miss('equal',pg_temp.day())$q$,'00000');
SELECT pg_temp.expect('due today remains refused',
 $q$SELECT pg_temp.miss('due-today',pg_temp.day())$q$,'23514','[P4b]');
SELECT pg_temp.plan('load','c4',pg_temp.day()-20,pg_temp.day()-10,true);
SELECT pg_temp.expect('historical load retains due-on-breach equality',
 $q$SELECT pg_temp.miss('load',pg_temp.day()-10,true)$q$,'00000');
SELECT pg_temp.check_result('refused lower edge retains protection and has no breach',
 (SELECT e.status='active' AND c.do_not_disconnect FROM public.customer_program_enrollments e
 JOIN public.customers c ON c.id=e.customer_id WHERE e.id=pg_temp.u('before'))
 AND NOT EXISTS(SELECT 1 FROM public.customer_program_enrollment_events
 WHERE enrollment_id=pg_temp.u('before') AND to_status='breached'));
RESET ROLE;
SELECT e.id,e.status,i.due_date,v.recorded_at,(v.recorded_at AT TIME ZONE 'UTC')::date AS recorded_day
 FROM public.customer_program_enrollments e JOIN public.payment_plan_installments i ON i.enrollment_id=e.id
 JOIN public.customer_program_enrollment_events v ON v.enrollment_id=e.id AND v.to_status='active'
 WHERE e.tenant_id=pg_temp.u('tenant') ORDER BY e.id;
-- Fixed coordinates illustrate AC-69 without changing the database clock.
-- These are predicate models, not timed executions of a breach or of the core.
WITH samples(label,instant,due,utc_next,local_ended) AS (VALUES
 ('winter before turn',TIMESTAMPTZ '2026-12-20 23:59:59+00',DATE '2026-12-20',false,false),
 ('winter UTC turn',TIMESTAMPTZ '2026-12-21 00:00:00+00',DATE '2026-12-20',true,false),
 ('winter local midnight',TIMESTAMPTZ '2026-12-21 06:00:00+00',DATE '2026-12-20',true,true),
 ('summer before turn',TIMESTAMPTZ '2026-07-20 23:59:59+00',DATE '2026-07-20',false,false),
 ('summer UTC turn',TIMESTAMPTZ '2026-07-21 00:00:00+00',DATE '2026-07-20',true,false),
 ('summer local midnight',TIMESTAMPTZ '2026-07-21 05:00:00+00',DATE '2026-07-20',true,true))
SELECT pg_temp.check_result(label,
 (due < (instant AT TIME ZONE 'UTC')::date)=utc_next
 AND (due < (instant AT TIME ZONE 'America/Chicago')::date)=local_ended)
 FROM samples;
SELECT pg_temp.check_result('evening activation excludes that local due date',
 DATE '2026-12-20' < (TIMESTAMPTZ '2026-12-21 00:00:00+00' AT TIME ZONE 'UTC')::date);
SELECT pg_temp.check_result('correction across winter UTC turn is on a later UTC day',
 (TIMESTAMPTZ '2026-12-20 23:59:59+00' AT TIME ZONE 'UTC')::date
 < (TIMESTAMPTZ '2026-12-21 00:00:00+00' AT TIME ZONE 'UTC')::date);
ROLLBACK;

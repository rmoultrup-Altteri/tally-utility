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
-- Baseline functional boundary only: this file does not install M86k.
-- The predicate comparison below independently identifies its changed day.
INSERT INTO public.tenants(id,name,slug,cutover_date)
 SELECT pg_temp.u(n),'R6 '||n,'codex-r6-'||n,pg_temp.day()-5
 FROM unnest(ARRAY['yesterday','today','older']) n;
CREATE TEMP TABLE history_before AS SELECT * FROM public.tenant_configuration_history
 WHERE config_key='cutover_date' AND tenant_id IN
 (pg_temp.u('yesterday'),pg_temp.u('today'),pg_temp.u('older'));
ALTER TABLE public.tenant_configuration_history DISABLE TRIGGER enforce_tenant_configuration_history_immutable;
UPDATE public.tenant_configuration_history
 SET effective_from=effective_from-make_interval(days => CASE WHEN tenant_id=pg_temp.u('yesterday') THEN 1 ELSE 60 END)
 WHERE config_key='cutover_date' AND tenant_id IN (pg_temp.u('yesterday'),pg_temp.u('older'));
ALTER TABLE public.tenant_configuration_history ENABLE ALWAYS TRIGGER enforce_tenant_configuration_history_immutable;
SELECT pg_temp.check_result('three real recorder rows, only timestamps aged',
 (SELECT count(*)=3 AND bool_and((to_jsonb(h)-'effective_from')=(to_jsonb(b)-'effective_from'))
 FROM public.tenant_configuration_history h JOIN history_before b USING(id)));
SELECT pg_temp.check_result('exact yesterday versus today predicate and M86k distinction',
 (SELECT count(*)=1 AND bool_and(
 (effective_from AT TIME ZONE 'UTC')::date=pg_temp.day()-1
 AND new_value=to_jsonb(pg_temp.day()-5)
 AND NOT ((effective_from AT TIME ZONE 'UTC')::date>=pg_temp.day())
 AND ((effective_from AT TIME ZONE 'UTC')::date>=pg_temp.day()-1))
 FROM public.tenant_configuration_history WHERE tenant_id=pg_temp.u('yesterday')
 AND config_key='cutover_date' AND change_source IN ('onboarding','trigger')));
SELECT pg_temp.check_result('no fixture starts with closure',
 NOT EXISTS(SELECT 1 FROM public.tenant_load_window_closures
 WHERE tenant_id IN (pg_temp.u('yesterday'),pg_temp.u('today'),pg_temp.u('older'))));
INSERT INTO public.users(id,tenant_id,display_name,email,role,is_active)
 SELECT pg_temp.u(n||'/op'),pg_temp.u(n),'Operator',n||'@codex-r6.test','operator',true
 FROM unnest(ARRAY['yesterday','today','older']) n;
INSERT INTO public.customers(id,tenant_id,customer_number,customer_type)
 SELECT pg_temp.u(n||'/c'),pg_temp.u(n),'R6-'||n,'residential'
 FROM unnest(ARRAY['yesterday','today','older']) n;
-- Same owner update and final cutover as frozen M2x1; no past-current-cutover refusal.
UPDATE public.tenants SET cutover_date=pg_temp.day()+10
 WHERE id IN (pg_temp.u('yesterday'),pg_temp.u('today'),pg_temp.u('older'));
SELECT pg_temp.check_result('yesterday and older close with the original passed date',
 (SELECT count(*)=2 AND bool_and(go_live=pg_temp.day()-5)
 FROM public.tenant_load_window_closures
 WHERE tenant_id IN (pg_temp.u('yesterday'),pg_temp.u('older'))));
SELECT pg_temp.check_result('same-day control stays open',
 NOT EXISTS(SELECT 1 FROM public.tenant_load_window_closures WHERE tenant_id=pg_temp.u('today')));
SELECT pg_temp.expect('guards restored after fixture aging',
 'SELECT public.assert_enrollment_guard_invariants()','00000');
SELECT pg_temp.expect('history remains append-only',
 $q$UPDATE public.tenant_configuration_history SET effective_from=now()
 WHERE tenant_id=pg_temp.u('yesterday') AND config_key='cutover_date'$q$,'P0001','append-only');
DO $$ DECLARE f regprocedure; BEGIN
 FOR f IN SELECT p.oid::regprocedure FROM pg_proc p WHERE p.pronamespace=pg_my_temp_schema() LOOP
  EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app',f);
 END LOOP;
END $$;
SET LOCAL ROLE tally_app;
DO $$ DECLARE n text; BEGIN
 FOREACH n IN ARRAY ARRAY['yesterday','today','older'] LOOP
  PERFORM set_config('app.user_id',pg_temp.u(n||'/op')::text,true);
  -- Both statements share the caught subtransaction, like frozen refuses_at.
  PERFORM pg_temp.expect('load '||n,format(
   $q$INSERT INTO public.customer_program_enrollments
       (id,tenant_id,customer_id,program_type,effective_start_date,effective_end_date,expiry_type)
       VALUES(%L,%L,%L,'elderly_disabled',%L,NULL,'calendar');
      INSERT INTO public.customer_program_enrollment_events
       (tenant_id,enrollment_id,to_status,effective_date,reason,is_load)
       VALUES(%L,%L,'active',%L,'historical enrollment',true)$q$,
   pg_temp.u(n||'/e'),pg_temp.u(n),pg_temp.u(n||'/c'),pg_temp.day()-400,
   pg_temp.u(n),pg_temp.u(n||'/e'),pg_temp.day()-400),
   CASE WHEN n='today' THEN '00000' ELSE '23514' END,
   CASE WHEN n='today' THEN '' ELSE '[M2]' END);
  PERFORM pg_temp.check_result('load readback '||n,
   CASE WHEN n='today' THEN
     EXISTS(SELECT 1 FROM public.customer_program_enrollments WHERE id=pg_temp.u(n||'/e') AND status='active')
   ELSE NOT EXISTS(SELECT 1 FROM public.customer_program_enrollments WHERE id=pg_temp.u(n||'/e')) END);
 END LOOP;
END $$;
RESET ROLE;
-- Catalog/source diagnostics for the sequence note, not a failover simulation.
SELECT a.attidentity,s.seqincrement,s.seqcache,s.seqcycle
 FROM pg_attribute a JOIN pg_sequence s
 ON s.seqrelid=pg_get_serial_sequence('public.tenant_configuration_history','seq')::regclass
 WHERE a.attrelid='public.tenant_configuration_history'::regclass AND a.attname='seq';
SELECT pg_get_functiondef('public.close_tenant_load_window()'::regprocedure);
ROLLBACK;

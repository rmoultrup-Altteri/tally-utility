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

-- Cases: real recorder from an earlier day, same-day correction, future move,
-- go-live-day move, NULL, and a utility predating the recorder.
INSERT INTO public.tenants(id,name,slug,cutover_date) VALUES
 (pg_temp.u('old'),'R4 old recorder','r4-old',pg_temp.day()-2),
 (pg_temp.u('same'),'R4 same day','r4-same',pg_temp.day()-2),
 (pg_temp.u('future'),'R4 future','r4-future',pg_temp.day()+2),
 (pg_temp.u('today'),'R4 today','r4-today',pg_temp.day()),
 (pg_temp.u('none'),'R4 no go-live','r4-none',NULL);
-- Age an actual recorder row, preserving its production JSON representation.
-- This is owner-only fixture preparation, not a production correction workflow.
ALTER TABLE public.tenant_configuration_history DISABLE TRIGGER enforce_tenant_configuration_history_immutable;
UPDATE public.tenant_configuration_history SET effective_from=now()-interval '3 days'
 WHERE tenant_id=pg_temp.u('old') AND config_key='cutover_date' AND change_source='onboarding';
ALTER TABLE public.tenant_configuration_history ENABLE ALWAYS TRIGGER enforce_tenant_configuration_history_immutable;
ALTER TABLE public.tenants DISABLE TRIGGER trg_record_tenant_configuration_change;
INSERT INTO public.tenants(id,name,slug,cutover_date)
 VALUES(pg_temp.u('pre-recorder'),'R4 pre recorder','r4-pre-recorder',pg_temp.day()-2);
ALTER TABLE public.tenants ENABLE ALWAYS TRIGGER trg_record_tenant_configuration_change;
INSERT INTO public.users(id,tenant_id,display_name,email,role,is_active)
 VALUES(pg_temp.u('platform'),pg_temp.u('none'),'Platform','platform@r4.test','platform_admin',true);
DO $$
DECLARE f regprocedure;
BEGIN
 FOR f IN SELECT p.oid::regprocedure FROM pg_proc p WHERE p.pronamespace=pg_my_temp_schema() LOOP
   EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app, tally_core', f);
 END LOOP;
END $$;
SELECT set_config('app.user_id',pg_temp.u('platform')::text,true);
SET LOCAL ROLE tally_app;
UPDATE public.tenants SET cutover_date=pg_temp.day()+10
 WHERE id IN (pg_temp.u('old'),pg_temp.u('same'),pg_temp.u('future'),pg_temp.u('today'),pg_temp.u('pre-recorder'));
SELECT pg_temp.check_result('real older recorder closes the window',
 EXISTS (SELECT 1 FROM public.tenant_load_window_closures WHERE tenant_id=pg_temp.u('old') AND go_live=pg_temp.day()-2));
SELECT pg_temp.check_result('pre-recorder date closes the window',
 EXISTS (SELECT 1 FROM public.tenant_load_window_closures WHERE tenant_id=pg_temp.u('pre-recorder')));
SELECT pg_temp.check_result('same-day correction, future move, today and NULL remain open',
 NOT EXISTS (SELECT 1 FROM public.tenant_load_window_closures WHERE tenant_id IN
 (pg_temp.u('same'),pg_temp.u('future'),pg_temp.u('today'),pg_temp.u('none'))));
-- Repeated permitted future edits preserve the original closure fact.
UPDATE public.tenants SET cutover_date=pg_temp.day()+20 WHERE id=pg_temp.u('old');
SELECT pg_temp.check_result('one unchanged closure',
 (SELECT count(*)=1 AND min(go_live)=pg_temp.day()-2 FROM public.tenant_load_window_closures WHERE tenant_id=pg_temp.u('old')));
-- Ordinary load admission/refusal in separate statements after configuration.
RESET ROLE;
INSERT INTO public.customers(id,tenant_id,customer_number,customer_type)
 SELECT pg_temp.u(n||'/customer'),pg_temp.u(n),'R4-'||n,'residential'
 FROM unnest(ARRAY['old','same','future','today','none','pre-recorder']) n;
SET LOCAL ROLE tally_app;
INSERT INTO public.customer_program_enrollments(id,tenant_id,customer_id,program_type,effective_start_date)
 SELECT pg_temp.u(n||'/enrollment'),pg_temp.u(n),pg_temp.u(n||'/customer'),'budget_billing',pg_temp.day()-30
 FROM unnest(ARRAY['old','same','future','today','none','pre-recorder']) n;
DO $$
DECLARE n text;
BEGIN
 FOREACH n IN ARRAY ARRAY['old','same','future','today','none','pre-recorder'] LOOP
 PERFORM pg_temp.expect('load boundary '||n, format(
 'INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load) VALUES (%L,%L,%L,%L,%L,true)',
 pg_temp.u(n),pg_temp.u(n||'/enrollment'),'active',pg_temp.day()-30,'historical enrollment'),
 CASE WHEN n IN ('old','pre-recorder') THEN '23514' ELSE '00000' END,
 CASE WHEN n IN ('old','pre-recorder') THEN '[M2]' ELSE '' END);
 END LOOP;
END $$;
RESET ROLE;
SELECT tenant_id,go_live,closed_at FROM public.tenant_load_window_closures
 WHERE tenant_id IN (pg_temp.u('old'),pg_temp.u('pre-recorder')) ORDER BY tenant_id;
SELECT tenant_id,new_value,effective_from,change_source FROM public.tenant_configuration_history
 WHERE config_key='cutover_date' AND tenant_id IN (pg_temp.u('old'),pg_temp.u('same')) ORDER BY tenant_id,seq;
ROLLBACK;

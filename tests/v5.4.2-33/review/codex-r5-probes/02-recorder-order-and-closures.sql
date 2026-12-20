-- Codex round 5: SOURCE-ONLY; NOT EXECUTED.
-- Author: run independently as owner tally on a fresh disposable clone with
-- patch-33-frozen-r5.sql strictly applied. Revoke clone TEMP from PUBLIC,
-- tally_app and tally_core before running. No role DDL. All changes roll back.
\set ON_ERROR_STOP on
\set VERBOSITY verbose
BEGIN ISOLATION LEVEL READ COMMITTED;
SET LOCAL search_path = public, pg_temp;
SET LOCAL statement_timeout = '15s';
CREATE FUNCTION pg_temp.u(n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
 SELECT md5('codex33r5/' || n)::uuid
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
 IF current_user <> 'tally' THEN RAISE EXCEPTION 'Run as owner tally on a fresh disposable r5 clone'; END IF;
END $$;

-- Real recorder rows; fixture aging changes only effective_from.
INSERT INTO public.tenants(id,name,slug,cutover_date) VALUES
 (pg_temp.u('old'),'R5 old','codex-r5-old',pg_temp.day()-50),
 (pg_temp.u('retyped'),'R5 retyped','codex-r5-retyped',pg_temp.day()-5),
 (pg_temp.u('mismatch'),'R5 mismatch','codex-r5-mismatch',pg_temp.day()+30),
 (pg_temp.u('same'),'R5 same','codex-r5-same',pg_temp.day()-5),
 (pg_temp.u('today'),'R5 today','codex-r5-today',pg_temp.day()),
 (pg_temp.u('future'),'R5 future','codex-r5-future',pg_temp.day()+10),
 (pg_temp.u('none'),'R5 none','codex-r5-none',NULL),
 (pg_temp.u('manual'),'R5 manual','codex-r5-manual',pg_temp.day()-5);
UPDATE public.tenants SET cutover_date=pg_temp.day()+30 WHERE id=pg_temp.u('retyped');
CREATE TEMP TABLE history_before AS SELECT * FROM public.tenant_configuration_history
 WHERE config_key='cutover_date' AND tenant_id IN (pg_temp.u('old'),pg_temp.u('retyped'));
ALTER TABLE public.tenant_configuration_history DISABLE TRIGGER enforce_tenant_configuration_history_immutable;
UPDATE public.tenant_configuration_history SET effective_from=effective_from-interval '150 days'
 WHERE config_key='cutover_date' AND tenant_id IN (pg_temp.u('old'),pg_temp.u('retyped'));
ALTER TABLE public.tenant_configuration_history ENABLE ALWAYS TRIGGER enforce_tenant_configuration_history_immutable;
SELECT pg_temp.check_result('aging preserves all non-time fields',
 (SELECT count(*)=3 AND bool_and((to_jsonb(h)-'effective_from')=(to_jsonb(b)-'effective_from'))
 FROM public.tenant_configuration_history h JOIN history_before b USING(id)));
-- Unknown history is an explicit conservative fixture, not a normal recorder path.
ALTER TABLE public.tenants DISABLE TRIGGER trg_record_tenant_configuration_change;
UPDATE public.tenants SET cutover_date=pg_temp.day()-5 WHERE id=pg_temp.u('mismatch');
INSERT INTO public.tenants(id,name,slug,cutover_date)
 VALUES(pg_temp.u('absent'),'R5 absent','codex-r5-absent',pg_temp.day()-5);
ALTER TABLE public.tenants ENABLE ALWAYS TRIGGER trg_record_tenant_configuration_change;
INSERT INTO public.users(id,tenant_id,display_name,email,role,is_active)
 VALUES(pg_temp.u('platform'),pg_temp.u('none'),'Platform','platform@codex-r5.test','platform_admin',true);
-- Later untrusted history must not displace a real recorder row.
INSERT INTO public.tenant_configuration_history(tenant_id,config_key,old_value,new_value,change_source,effective_from)
 VALUES(pg_temp.u('manual'),'cutover_date','null'::jsonb,to_jsonb(pg_temp.day()-5),'manual',now()-interval '30 days');
SELECT set_config('app.user_id',pg_temp.u('platform')::text,true);
DO $$ DECLARE f regprocedure; BEGIN
 FOR f IN SELECT p.oid::regprocedure FROM pg_proc p WHERE p.pronamespace=pg_my_temp_schema() LOOP
  EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app',f);
 END LOOP;
END $$;
SET LOCAL ROLE tally_app;
-- Four successive changes in the same transaction; seq, not now(), distinguishes them.
UPDATE public.tenants SET cutover_date=pg_temp.day()-5 WHERE id=pg_temp.u('retyped');
SELECT pg_temp.check_result('latest recorder names retyped past date today',
 (SELECT new_value=to_jsonb(pg_temp.day()-5) AND effective_from=now()
 FROM public.tenant_configuration_history WHERE tenant_id=pg_temp.u('retyped')
 AND config_key='cutover_date' AND change_source IN ('onboarding','trigger') ORDER BY seq DESC LIMIT 1));
UPDATE public.tenants SET cutover_date=pg_temp.day()+30 WHERE id=pg_temp.u('retyped');
UPDATE public.tenants SET cutover_date=pg_temp.day()-5 WHERE id=pg_temp.u('retyped');
UPDATE public.tenants SET cutover_date=pg_temp.day()+30 WHERE id=pg_temp.u('retyped');
UPDATE public.tenants SET cutover_date=pg_temp.day()+20 WHERE id IN
 (pg_temp.u('old'),pg_temp.u('mismatch'),pg_temp.u('absent'),pg_temp.u('same'),
 pg_temp.u('today'),pg_temp.u('future'),pg_temp.u('manual'));
-- NULL -> past -> NULL is also a normal same-day onboarding correction.
UPDATE public.tenants SET cutover_date=pg_temp.day()-2 WHERE id=pg_temp.u('none');
UPDATE public.tenants SET cutover_date=NULL WHERE id=pg_temp.u('none');
SELECT pg_temp.check_result('older real, mismatching, and absent recorder histories close',
 (SELECT count(*)=3 FROM public.tenant_load_window_closures
 WHERE tenant_id IN (pg_temp.u('old'),pg_temp.u('mismatch'),pg_temp.u('absent'))));
SELECT pg_temp.check_result('normal same-day/retyped/today/future/NULL/manual-history controls stay open',
 NOT EXISTS(SELECT 1 FROM public.tenant_load_window_closures WHERE tenant_id IN
 (pg_temp.u('retyped'),pg_temp.u('same'),pg_temp.u('today'),pg_temp.u('future'),pg_temp.u('none'),pg_temp.u('manual'))));
UPDATE public.tenants SET cutover_date=pg_temp.day()+40 WHERE id=pg_temp.u('old');
SELECT pg_temp.check_result('closure retained unchanged',
 (SELECT count(*)=1 AND min(go_live)=pg_temp.day()-50 FROM public.tenant_load_window_closures WHERE tenant_id=pg_temp.u('old')));
RESET ROLE;
-- Catalog pin and direct update refusal establish guards are restored before observations.
SELECT pg_temp.expect('invariant after fixture aging','SELECT public.assert_enrollment_guard_invariants()','00000');
SELECT pg_temp.expect('history append-only restored',
 $q$UPDATE public.tenant_configuration_history SET effective_from=now() WHERE tenant_id=pg_temp.u('old') AND config_key='cutover_date'$q$,
 'P0001','append-only');
SELECT seq,old_value,new_value,effective_from,change_source FROM public.tenant_configuration_history
 WHERE tenant_id=pg_temp.u('retyped') AND config_key='cutover_date' ORDER BY seq;
SELECT pg_temp.check_result('repeated changes form recorder chain in seq order',
 NOT EXISTS(SELECT 1 FROM
 (SELECT old_value,lag(new_value) OVER (ORDER BY seq) AS previous_value,
 row_number() OVER (ORDER BY seq) AS position
 FROM public.tenant_configuration_history WHERE tenant_id=pg_temp.u('retyped')
 AND config_key='cutover_date' AND change_source IN ('onboarding','trigger')) s
 WHERE position>1 AND old_value IS DISTINCT FROM previous_value));
INSERT INTO public.customers(id,tenant_id,customer_number,customer_type)
 SELECT pg_temp.u(n||'/c'),pg_temp.u(n),'R5-'||n,'residential'
 FROM unnest(ARRAY['old','mismatch','absent','retyped','same','today','future','none','manual']) n;
SET LOCAL ROLE tally_app;
INSERT INTO public.customer_program_enrollments(id,tenant_id,customer_id,program_type,effective_start_date)
 SELECT pg_temp.u(n||'/e'),pg_temp.u(n),pg_temp.u(n||'/c'),'elderly_disabled',pg_temp.day()-400
 FROM unnest(ARRAY['old','mismatch','absent','retyped','same','today','future','none','manual']) n;
DO $$ DECLARE n text; BEGIN
 FOREACH n IN ARRAY ARRAY['old','mismatch','absent','retyped','same','today','future','none','manual'] LOOP
  PERFORM pg_temp.expect('load '||n,format(
   'INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,is_load) VALUES(%L,%L,%L,%L,%L,true)',
   pg_temp.u(n),pg_temp.u(n||'/e'),'active',pg_temp.day()-400,'historical enrollment'),
   CASE WHEN n IN ('old','mismatch','absent') THEN '23514' ELSE '00000' END,
   CASE WHEN n IN ('old','mismatch','absent') THEN '[M2]' ELSE '' END);
 END LOOP;
END $$;
RESET ROLE;
ROLLBACK;

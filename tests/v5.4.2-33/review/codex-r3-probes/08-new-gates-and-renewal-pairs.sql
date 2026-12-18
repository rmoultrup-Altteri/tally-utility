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


-- New r2 gates and expiry pairs. Each expected refusal prints its guard tag.
SET LOCAL ROLE tally_app;
SELECT pg_temp.enr('complete','c1'); SELECT pg_temp.act('complete');
SELECT pg_temp.attempt('completion operator: expect S4a', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 VALUES(pg_temp.u('tenant'),pg_temp.u('complete'),'completed',pg_temp.day(),'finished')$q$);
SELECT set_config('app.user_id',pg_temp.u('admin')::text,true);
SELECT pg_temp.attempt('completion admin without evidence: expect S4b', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 VALUES(pg_temp.u('tenant'),pg_temp.u('complete'),'completed',pg_temp.day(),'finished')$q$);

SELECT pg_temp.attempt('future completion with supervisor and evidence S5a',$q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,evidence_ref)
 VALUES(pg_temp.u('tenant'),pg_temp.u('complete'),'completed',pg_temp.day()+1,'finished','proof')$q$);
SELECT pg_temp.attempt('completion admin with evidence: accepted', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,evidence_ref)
 VALUES(pg_temp.u('tenant'),pg_temp.u('complete'),'completed',pg_temp.day(),'finished','paid off proof')$q$);
SELECT pg_temp.show('complete');
SELECT set_config('app.user_id',pg_temp.u('op')::text,true);
-- Matrix: event predecessors stay open despite an expected end date.
DO $$ DECLARE r record; i int:=1; pred text; succ text; BEGIN
 FOR r IN SELECT * FROM (VALUES
 ('calendar',30,'calendar',20,'S6d'),
 ('calendar',30,'calendar',30,'00000'),
 ('calendar',30,'calendar',40,'00000'),
 ('calendar',NULL::int,'calendar',40,'S6d'),
 ('event',10,'calendar',40,'S6d'),
 ('event',NULL::int,'calendar',40,'S6d'),
 ('calendar',30,'event',20,'00000'),
 ('event',10,'event',20,'00000'),
 ('event',10,'calendar',NULL::int,'00000')
 ) x(pt,pd,st,sd,want) LOOP
 i:=i+1; pred:='matrix/p'||i; succ:='matrix/s'||i;
 PERFORM pg_temp.enr(pred,'c'||i,'elderly_disabled',pg_temp.day()-30,pg_temp.day()+r.pd);
 UPDATE public.customer_program_enrollments SET expiry_type=r.pt WHERE id=pg_temp.u(pred);
 PERFORM pg_temp.act(pred);
 PERFORM pg_temp.enr(succ,'c'||i,'elderly_disabled',pg_temp.day(),pg_temp.day()+r.sd,pred);
 UPDATE public.customer_program_enrollments SET expiry_type=r.st WHERE id=pg_temp.u(succ);
 PERFORM pg_temp.attempt(format('expiry pair %s expected %s',i,r.want),format('SELECT pg_temp.act(%L)',succ));
 RAISE NOTICE 'pair % predecessor=% successor=%',i,pg_temp.show(pred),pg_temp.show(succ);
 END LOOP;
END $$;
-- Shorter renewal: operator, then admin without and with evidence.
SELECT set_config('app.user_id',pg_temp.u('admin')::text,true);
SELECT pg_temp.attempt('shorter renewal supervisor no evidence S6e', $q$SELECT pg_temp.act('matrix/s2')$q$);
SELECT pg_temp.attempt('shorter renewal supervisor with evidence accepted', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,evidence_ref)
 VALUES(pg_temp.u('tenant'),pg_temp.u('matrix/s2'),'active',pg_temp.day(),'shorter renewal','eligibility decision')$q$);
SELECT pg_temp.show('matrix/p2'),pg_temp.show('matrix/s2');
SELECT set_config('app.user_id',pg_temp.u('op')::text,true);
-- Retyping with plan terms alone (no hold), and installment alone.
SELECT pg_temp.enr('terms-only','c11','payment_arrangement');
INSERT INTO public.payment_plan_terms VALUES(pg_temp.u('terms-only'),pg_temp.u('tenant'),100,true,now());
SELECT pg_temp.attempt('terms-only retype F2',$q$UPDATE public.customer_program_enrollments SET program_type='budget_billing' WHERE id=pg_temp.u('terms-only')$q$);
SELECT pg_temp.enr('inst-only','c12','payment_arrangement');
INSERT INTO public.payment_plan_installments(tenant_id,enrollment_id,installment_number,due_date,amount)
 VALUES(pg_temp.u('tenant'),pg_temp.u('inst-only'),1,pg_temp.day(),100);
SELECT pg_temp.attempt('installment-only retype F2',$q$UPDATE public.customer_program_enrollments SET program_type='budget_billing' WHERE id=pg_temp.u('inst-only')$q$);
-- Multi-row protective completion must roll back its earlier activation, too.
SELECT pg_temp.enr('protective-multi','c13');
SELECT pg_temp.attempt('operator multi-row completion S4a, no partial activation',$q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 VALUES(pg_temp.u('tenant'),pg_temp.u('protective-multi'),'active',pg_temp.day(),'start'),
       (pg_temp.u('tenant'),pg_temp.u('protective-multi'),'completed',pg_temp.day(),'finish')$q$);
SELECT pg_temp.show('protective-multi');

SELECT pg_temp.enr('protective-cte','c15');
SELECT pg_temp.attempt('protective CTE operator completion S4a, atomic rollback',$q$
 WITH a AS (
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 VALUES(pg_temp.u('tenant'),pg_temp.u('protective-cte'),'active',pg_temp.day(),'activate') RETURNING tenant_id,enrollment_id)
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 SELECT tenant_id,enrollment_id,'completed',pg_temp.day(),'finish' FROM a$q$);
SELECT pg_temp.show('protective-cte');
-- Nonprotective dating is intentionally tightened, both directions.
SELECT pg_temp.enr('budget','c14','budget_billing'); SELECT pg_temp.act('budget');
DO $$ DECLARE delta int; BEGIN
 FOREACH delta IN ARRAY ARRAY[-1,1,0] LOOP
 PERFORM pg_temp.attempt('budget end offset '||delta,format($q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 VALUES(%L,%L,'completed',%L,'finish')$q$,pg_temp.u('tenant'),pg_temp.u('budget'),pg_temp.day()+delta));
 END LOOP;
END $$;
RESET ROLE;
ROLLBACK;

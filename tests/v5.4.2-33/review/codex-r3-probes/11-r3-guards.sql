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



-- S6f: sequential, multi-row and dependent CTE shapes under replica mode.
SET LOCAL session_replication_role=replica;
SELECT pg_temp.enr('s6a','c1'); SELECT pg_temp.enr('s6b','c1');
SELECT pg_temp.act('s6a');
SELECT pg_temp.attempt('second active in replica: expect S6f', $q$SELECT pg_temp.act('s6b')$q$);
SELECT pg_temp.show('s6a'),pg_temp.show('s6b');
SELECT pg_temp.enr('s6c','c2'); SELECT pg_temp.enr('s6d','c2');
SELECT pg_temp.attempt('multi-row replica: expect S6f and neither active', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 VALUES(pg_temp.u('tenant'),pg_temp.u('s6c'),'active',pg_temp.day(),'first'),
       (pg_temp.u('tenant'),pg_temp.u('s6d'),'active',pg_temp.day(),'second')$q$);
SELECT pg_temp.show('s6c'),pg_temp.show('s6d');
SELECT pg_temp.attempt('dependent CTE replica: expect S6f and neither active', $q$
 WITH a AS (INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 VALUES(pg_temp.u('tenant'),pg_temp.u('s6c'),'active',pg_temp.day(),'first') RETURNING tenant_id)
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason)
 SELECT tenant_id,pg_temp.u('s6d'),'active',pg_temp.day(),'second' FROM a$q$);
SELECT pg_temp.show('s6c'),pg_temp.show('s6d');
-- Payment plans use the same replica fallback after schedule validation.
SELECT pg_temp.enr('rep-plan-a','c5','payment_arrangement');
SELECT pg_temp.enr('rep-plan-b','c5','payment_arrangement');
INSERT INTO public.payment_plan_terms(tenant_id,enrollment_id,covered_amount,current_bills_required)
 SELECT pg_temp.u('tenant'),pg_temp.u(n),10,true FROM (VALUES('rep-plan-a'),('rep-plan-b')) x(n);
INSERT INTO public.payment_plan_installments(tenant_id,enrollment_id,installment_number,due_date,amount)
 SELECT pg_temp.u('tenant'),pg_temp.u(n),1,pg_temp.day()+10,10 FROM (VALUES('rep-plan-a'),('rep-plan-b')) x(n);
SELECT pg_temp.act('rep-plan-a');
SELECT pg_temp.attempt('second payment plan in replica: S6f', $q$SELECT pg_temp.act('rep-plan-b')$q$);
SELECT pg_temp.show('rep-plan-a'),pg_temp.show('rep-plan-b');
SET LOCAL session_replication_role=origin;
SET LOCAL ROLE tally_app;
SELECT pg_temp.enr('plan','c3','payment_arrangement');
INSERT INTO public.payment_plan_terms(tenant_id,enrollment_id,covered_amount,current_bills_required)
 VALUES(pg_temp.u('tenant'),pg_temp.u('plan'),10,true);
INSERT INTO public.payment_plan_installments(tenant_id,enrollment_id,installment_number,due_date,amount)
 VALUES(pg_temp.u('tenant'),pg_temp.u('plan'),1,pg_temp.day()-1,10);
SELECT pg_temp.attempt('P3f before start refused', $q$SELECT pg_temp.act('plan')$q$);
UPDATE public.payment_plan_installments SET due_date=pg_temp.day() WHERE enrollment_id=pg_temp.u('plan');
SELECT pg_temp.act('plan');
SELECT pg_temp.attempt('P4c null evidence refused', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,breach_cause)
 VALUES(pg_temp.u('tenant'),pg_temp.u('plan'),'breached',pg_temp.day(),'breach','new_arrears')$q$);
SELECT pg_temp.attempt('P4c blank evidence refused', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,breach_cause,evidence_ref)
 VALUES(pg_temp.u('tenant'),pg_temp.u('plan'),'breached',pg_temp.day(),'breach','late_payments','  ')$q$);
SELECT pg_temp.attempt('P4c operator cited evidence accepted', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,breach_cause,evidence_ref)
 VALUES(pg_temp.u('tenant'),pg_temp.u('plan'),'breached',pg_temp.day(),'breach','late_payments','payment 1')$q$);
SELECT pg_temp.show('plan');
-- Historic starts remain allowed; P3f is relative to start, not recording day.
SELECT pg_temp.enr('historic','c4','payment_arrangement',pg_temp.day()-2);
INSERT INTO public.payment_plan_terms(tenant_id,enrollment_id,covered_amount,current_bills_required)
 VALUES(pg_temp.u('tenant'),pg_temp.u('historic'),10,true);
INSERT INTO public.payment_plan_installments(id,tenant_id,enrollment_id,installment_number,due_date,amount)
 VALUES(pg_temp.u('historic-i'),pg_temp.u('tenant'),pg_temp.u('historic'),1,pg_temp.day()-1,10);
SELECT pg_temp.act('historic');
SELECT pg_temp.attempt('historic live plan immediately breached: admitted by literal P3f', $q$
 INSERT INTO public.customer_program_enrollment_events(tenant_id,enrollment_id,to_status,effective_date,reason,breach_cause,installment_id)
 VALUES(pg_temp.u('tenant'),pg_temp.u('historic'),'breached',pg_temp.day(),'missed','missed_installment',pg_temp.u('historic-i'))$q$);
SELECT pg_temp.show('historic');
RESET ROLE;
SAVEPOINT pin;
ALTER TABLE public.customer_program_enrollments ALTER COLUMN expiry_type DROP NOT NULL;
SELECT pg_temp.attempt('new nullability pin 0LP01', 'SELECT public.assert_enrollment_guard_invariants()');
ROLLBACK TO pin;
CREATE UNIQUE INDEX codex_r3_extra ON public.customer_program_enrollment_events(enrollment_id,id);
SELECT pg_temp.attempt('new index pin 0LP01', 'SELECT public.assert_enrollment_guard_invariants()');
ROLLBACK TO pin;
ALTER TABLE public.tenants ENABLE TRIGGER trg_record_tenant_configuration_change;
SELECT pg_temp.attempt('new recorder pin 0LP01', 'SELECT public.assert_enrollment_guard_invariants()');
ROLLBACK TO pin;
ROLLBACK;

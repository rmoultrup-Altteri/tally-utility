-- Codex r2 SOURCE-ONLY prediction; NOT EXECUTED.
-- Author: run as owner tally on a fresh disposable clone with frozen r2 applied.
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

SET LOCAL ROLE tally_app;
SELECT pg_temp.enr('plan','c1','payment_arrangement');
INSERT INTO public.payment_plan_terms VALUES(pg_temp.u('plan'),pg_temp.u('tenant'),100,true,now());
INSERT INTO public.payment_plan_installments(tenant_id,enrollment_id,installment_number,due_date,amount)
 VALUES(pg_temp.u('tenant'),pg_temp.u('plan'),1,pg_temp.day(),100);
SELECT pg_temp.enr('hold','c1','medical_certificate');
UPDATE public.customer_program_enrollments SET installment_agreement_id=pg_temp.u('plan'),attestation_artifact_url='probe certificate',attestation_received_at=now() WHERE id=pg_temp.u('hold');
SELECT pg_temp.act('hold');
SELECT pg_temp.attempt('B4 retype pending target of active medical hold', $q$
 UPDATE public.customer_program_enrollments SET program_type='budget_billing' WHERE id=pg_temp.u('plan')$q$);
SELECT pg_temp.attempt('B4 activate retyped target with plan rows', $q$SELECT pg_temp.act('plan')$q$);
SELECT h.status AS hold_status,p.program_type AS agreement_type,
 EXISTS(SELECT 1 FROM public.payment_plan_terms t WHERE t.enrollment_id=p.id) AS has_terms
 FROM public.customer_program_enrollments h JOIN public.customer_program_enrollments p ON p.id=h.installment_agreement_id
 WHERE h.id=pg_temp.u('hold');
SELECT pg_temp.enr('plan2','c2','payment_arrangement');
SELECT pg_temp.enr('hold2','c2','medical_certificate');
UPDATE public.customer_program_enrollments SET installment_agreement_id=pg_temp.u('plan2') WHERE id=pg_temp.u('hold2');
SELECT pg_temp.attempt('B4 retype pending source without changing link', $q$
 UPDATE public.customer_program_enrollments SET program_type='budget_billing' WHERE id=pg_temp.u('hold2')$q$);
SELECT program_type,installment_agreement_id FROM public.customer_program_enrollments WHERE id=pg_temp.u('hold2');
-- S: a self-renewal violates the promised active-successor condition.
SELECT pg_temp.attempt('self renewal insert', $q$SELECT pg_temp.enr('self','c3','elderly_disabled',pg_temp.day(),NULL,'self')$q$);
SELECT pg_temp.attempt('self renewal activation', $q$SELECT pg_temp.act('self')$q$);
SELECT pg_temp.show('self');

RESET ROLE;
ROLLBACK;

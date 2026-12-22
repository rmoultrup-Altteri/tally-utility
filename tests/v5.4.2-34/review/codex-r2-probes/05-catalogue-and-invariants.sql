-- Codex r2: unexecuted, owner, fresh clone with frozen r2 applied.
-- Read-only source/catalogue evidence; NOT a concurrency reproduction.
\set ON_ERROR_STOP on
BEGIN;
DO $$ DECLARE f record; BEGIN
 FOR f IN SELECT p.proname FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.pronargs=0 AND p.proname LIKE 'assert%invariants'
  ORDER BY p.proname LOOP
  BEGIN
   EXECUTE format('SELECT public.%I()',f.proname);
   RAISE NOTICE 'invariant % SQLSTATE=00000',f.proname;
  EXCEPTION WHEN OTHERS THEN
   RAISE NOTICE 'invariant % SQLSTATE=% message=%',f.proname,SQLSTATE,SQLERRM;
  END;
 END LOOP;
END $$;
SELECT p.proname,p.provolatile,p.prosecdef,p.proacl,pg_get_functiondef(p.oid)
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='public' AND p.proname IN
 ('tenant_load_window_open','enforce_delivery_election','enforce_delivery_consent',
 'consent_withdrawal_forces_mail','customer_consent_live_now','customer_consent_live',
 'customers_electronic_without_consent','enforce_communication','enforce_communication_event',
 'project_bill_sending','communication_project_bill','enforce_invoice_sending_record',
 'enforce_notice_template_version','enforce_notice_template_variant','enforce_bill_message_frozen',
 'enforce_dunning_event','collections_act_check','enforce_collections_decision',
 'enforce_enrollment_event','enforce_visit_notice_and_read','require_enrollment_lapse_notice',
 'fill_enrollment_event_notice','record_tenant_configuration_change','enforce_notice_left_setting_forward')
ORDER BY p.proname;
SELECT c.relname,pg_get_indexdef(i.indexrelid) FROM pg_index i JOIN pg_class c ON c.oid=i.indrelid
WHERE c.relname IN ('customer_delivery_consents','dunning_events','service_order_field_visits','customer_program_enrollment_events')
ORDER BY 1,2;
SELECT pg_get_expr(d.adbin,d.adrelid) AS billing_delivery_default
FROM pg_attrdef d JOIN pg_attribute a ON a.attrelid=d.adrelid AND a.attnum=d.adnum
WHERE a.attrelid='public.customers'::regclass AND a.attname='billing_delivery_method';
-- Schedules still requiring the author's runtime evidence: CM11 older election /
-- committed withdrawal; CM11b overlapping withdrawals; CM12 isolation refusal;
-- CM13 send/outcome; CM14 notice/void; CM15 duplicate grant; CM16 outcome/void.
-- No claim of reproducing any race is made by this source dump.
ROLLBACK;

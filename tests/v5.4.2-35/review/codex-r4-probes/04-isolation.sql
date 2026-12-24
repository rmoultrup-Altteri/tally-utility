-- Unexecuted Codex r4 source-review probe.
-- Run as owner on a separate fresh clone of tally with frozen r4 strictly applied.
-- Revoke clone TEMP from PUBLIC, tally_app and tally_core before running.
-- No role is created, dropped or altered. All persistent changes roll back.
\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL REPEATABLE READ;
DO $$ DECLARE t uuid; BEGIN
 INSERT INTO public.tenants(name,slug) VALUES ('Codex isolation','codex-r4-isolation') RETURNING id INTO t;
 BEGIN
  INSERT INTO public.utility_calendar_weeks(tenant_id,effective_from,business_days,staffed_days,reason)
  VALUES(t,DATE '2026-01-01','{1,2,3,4,5}','{1,2,3,4,5}','isolation probe');
  RAISE NOTICE 'REPEATABLE READ: unexpectedly admitted';
 EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'REPEATABLE READ: SQLSTATE=% message=%',SQLSTATE,SQLERRM;
 END;
END $$;

DO $$ BEGIN
 BEGIN
  PERFORM public.rule_row_cite('public.payment_plan_rules',
    (SELECT id FROM public.payment_plan_rules LIMIT 1), (now() AT TIME ZONE 'UTC')::date);
  RAISE EXCEPTION 'citation unexpectedly admitted';
 EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'citation isolation SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  IF SQLSTATE <> '25000' THEN RAISE; END IF;
 END;
END $$;
ROLLBACK;
BEGIN ISOLATION LEVEL SERIALIZABLE;
DO $$ DECLARE t uuid; BEGIN
 INSERT INTO public.tenants(name,slug) VALUES ('Codex isolation','codex-r4-isolation') RETURNING id INTO t;
 BEGIN
  INSERT INTO public.utility_calendar_weeks(tenant_id,effective_from,business_days,staffed_days,reason)
  VALUES(t,DATE '2026-01-01','{1,2,3,4,5}','{1,2,3,4,5}','isolation probe');
  RAISE NOTICE 'SERIALIZABLE: unexpectedly admitted';
 EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'SERIALIZABLE: SQLSTATE=% message=%',SQLSTATE,SQLERRM;
 END;
END $$;

DO $$ BEGIN
 BEGIN
  PERFORM public.rule_row_cite('public.payment_plan_rules',
    (SELECT id FROM public.payment_plan_rules LIMIT 1), (now() AT TIME ZONE 'UTC')::date);
  RAISE EXCEPTION 'citation unexpectedly admitted';
 EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'citation isolation SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  IF SQLSTATE <> '25000' THEN RAISE; END IF;
 END;
END $$;
ROLLBACK;

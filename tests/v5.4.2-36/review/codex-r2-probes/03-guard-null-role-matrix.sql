\set ON_ERROR_STOP 1
-- SOURCE-ONLY, not executed. Run as owner/superuser on a fresh clone with frozen r2 applied.
-- Isolated trigger harness: temporary tables intentionally have no unrelated
-- constraints/RLS. Real billing_runs and its RLS are retained. This tests the
-- changed guards themselves; probe 01 exercises the full public-table workflow.
BEGIN;
SET LOCAL plan_cache_mode = force_generic_plan;
INSERT INTO public.tenants (id,name,slug,cutover_date)
VALUES ('36200000-0000-4000-8000-000000000001','Codex36','codex36-guard',DATE '2025-01-01');
INSERT INTO public.users (id,tenant_id,display_name,email,role,is_active)
VALUES ('36200000-0000-4000-8000-000000000002','36200000-0000-4000-8000-000000000001','Codex36','codex36@example.test','operator',true);
SELECT set_config('app.user_id','36200000-0000-4000-8000-000000000002',true);
INSERT INTO public.billing_runs (id,tenant_id,run_number,billing_period,period_start,period_end,is_dry_run)
VALUES ('36200000-0000-4000-8000-000000000003','36200000-0000-4000-8000-000000000001','codex36-real','2026-11',DATE '2026-11-01',DATE '2026-11-30',false),
       ('36200000-0000-4000-8000-000000000004','36200000-0000-4000-8000-000000000001','codex36-dry','2026-11',DATE '2026-11-01',DATE '2026-11-30',true);
CREATE OR REPLACE FUNCTION pg_temp.old_enforce_dry_run_no_ledger() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.reference_type = 'billing_run'
       AND NEW.reference_id IS NOT NULL
       AND EXISTS (SELECT 1 FROM public.billing_runs r WHERE r.id = NEW.reference_id AND r.is_dry_run) THEN
        RAISE EXCEPTION 'billing run % is a dry run (is_dry_run=true); ledger entries may not reference it (D3C-6 guard)', NEW.reference_id;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION pg_temp.old_enforce_dry_run_no_read_locks() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.locked_by_billing_run_id IS NOT NULL
       AND NEW.locked_by_billing_run_id IS DISTINCT FROM OLD.locked_by_billing_run_id
       AND EXISTS (SELECT 1 FROM public.billing_runs r WHERE r.id = NEW.locked_by_billing_run_id AND r.is_dry_run) THEN
        RAISE EXCEPTION 'billing run % is a dry run (is_dry_run=true); it may not lock readings (D3C-6 guard)', NEW.locked_by_billing_run_id;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TEMP TABLE old_led(reference_type text,reference_id uuid);
CREATE TEMP TABLE new_led(LIKE old_led);
CREATE TEMP TABLE old_read(locked_by_billing_run_id uuid);
CREATE TEMP TABLE new_read(LIKE old_read);
INSERT INTO old_read VALUES (NULL);
INSERT INTO new_read VALUES (NULL);
CREATE TRIGGER dry BEFORE INSERT ON old_led FOR EACH ROW EXECUTE FUNCTION pg_temp.old_enforce_dry_run_no_ledger();
CREATE TRIGGER dry BEFORE INSERT ON new_led FOR EACH ROW EXECUTE FUNCTION public.enforce_dry_run_no_ledger();
CREATE TRIGGER dry BEFORE UPDATE ON old_read FOR EACH ROW EXECUTE FUNCTION pg_temp.old_enforce_dry_run_no_read_locks();
CREATE TRIGGER dry BEFORE UPDATE ON new_read FOR EACH ROW EXECUTE FUNCTION public.enforce_dry_run_no_read_locks();
GRANT SELECT,INSERT,UPDATE,DELETE ON old_led,new_led,old_read,new_read TO tally_app,tally_core,tally_void,tally_seal,tally_close,tally_dispute;
CREATE FUNCTION pg_temp.attempt(label text,stmt text) RETURNS text LANGUAGE plpgsql AS $f$
BEGIN
 BEGIN
  EXECUTE stmt;
  RAISE EXCEPTION USING ERRCODE='P0098',MESSAGE='probe rollback after success';
 EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE '% role=% SQLSTATE=% message=%',label,current_user,SQLSTATE,SQLERRM;
  RETURN CASE WHEN SQLSTATE='P0098' THEN '00000' ELSE SQLSTATE END;
 END;
END $f$;
CREATE FUNCTION pg_temp.matrix() RETURNS void LANGUAGE plpgsql AS $f$
DECLARE typ text; id uuid; prior uuid; version text; result text;
        real_id uuid := '36200000-0000-4000-8000-000000000003';
        dry_id uuid := '36200000-0000-4000-8000-000000000004';
BEGIN
 RAISE NOTICE 'role=% billing_runs any SELECT=%',current_user,has_any_column_privilege(current_user,'public.billing_runs','SELECT');
 FOREACH typ IN ARRAY ARRAY[NULL::text,'invoice_void','billing_run'] LOOP
  FOREACH id IN ARRAY ARRAY[NULL::uuid,real_id,dry_id,'36200000-0000-4000-8000-000000000099'::uuid] LOOP
   FOREACH version IN ARRAY ARRAY['old','new'] LOOP
    result:=pg_temp.attempt(format('ledger %s type=%s id=%s',version,typ,id),format('INSERT INTO pg_temp.%I VALUES (%L,%L)',version||'_led',typ,id));
   END LOOP;
  END LOOP;
 END LOOP;
 FOREACH prior IN ARRAY ARRAY[NULL::uuid,real_id,dry_id] LOOP
  -- INSERT does not fire the UPDATE-only read guard; initializes OLD independently.
  DELETE FROM pg_temp.old_read; DELETE FROM pg_temp.new_read;
  INSERT INTO pg_temp.old_read VALUES(prior); INSERT INTO pg_temp.new_read VALUES(prior);
  FOREACH id IN ARRAY ARRAY[NULL::uuid,real_id,dry_id] LOOP
   FOREACH version IN ARRAY ARRAY['old','new'] LOOP
    result:=pg_temp.attempt(format('read %s old=%s new=%s',version,prior,id),format('UPDATE pg_temp.%I SET locked_by_billing_run_id=%L',version||'_read',id));
   END LOOP;
  END LOOP;
 END LOOP;
END $f$;
DO $$ DECLARE f regprocedure; BEGIN
 FOR f IN SELECT oid::regprocedure FROM pg_proc WHERE pronamespace=pg_my_temp_schema() LOOP
  EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO tally_app,tally_core,tally_void,tally_seal,tally_close,tally_dispute',f);
 END LOOP;
END $$;
-- All notices print the effective role; no owner query stands in for a role's view.
SELECT pg_temp.matrix();
SET LOCAL ROLE tally_app;
SELECT pg_temp.matrix();
RESET ROLE;
SET LOCAL ROLE tally_core;
SELECT pg_temp.matrix();
RESET ROLE;
SET LOCAL ROLE tally_void;
SELECT pg_temp.matrix();
RESET ROLE;
SET LOCAL ROLE tally_seal;
SELECT pg_temp.matrix();
RESET ROLE;
SET LOCAL ROLE tally_close;
SELECT pg_temp.matrix();
RESET ROLE;
SET LOCAL ROLE tally_dispute;
SELECT pg_temp.matrix();
RESET ROLE;
-- Expected: for roles that can read billing_runs, old/new match; actual dry
-- references raise the original P0001 guard. For roles without SELECT, generic
-- old guards may raise 42501 even when the run query is irrelevant. New guards
-- omit that query when the outer predicate is false or NULL; when true they
-- still require permission. NULL reference_type is intentionally included.
ROLLBACK;

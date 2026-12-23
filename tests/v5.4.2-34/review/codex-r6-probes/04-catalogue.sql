-- Codex round 6: SOURCE ONLY, NOT EXECUTED.
-- Author: run as database owner on a fresh disposable clone with frozen r6
-- applied strictly. Revoke clone TEMP from PUBLIC/tally_app/tally_core first.
-- This file stays owner throughout; app.user_id supplies the fixture identity.
-- No role DDL or COPY. Fixture-only trigger changes are restored before checks.
-- Expected errors print SQLSTATE and message; all work ends in ROLLBACK.
\set ON_ERROR_STOP on
BEGIN;
SELECT p.oid::regprocedure,md5(p.prosrc),obj_description(p.oid,'pg_proc') AS comment
FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname IN
('enforce_decision_after_notices','enforce_notice_template_version','backfill_bill_sendings');
DO $$ BEGIN
 IF (SELECT md5(prosrc) FROM pg_proc WHERE oid='public.enforce_decision_after_notices()'::regprocedure)
 IS DISTINCT FROM '48945f307be4732996734dc2adc30a12' THEN
  RAISE EXCEPTION 'r6 retry source pin differs';
 END IF;
 RAISE NOTICE 'retry pin SQLSTATE=00000 message=matches';
 PERFORM public.assert_communication_guard_invariants();
 RAISE NOTICE 'communication invariant SQLSTATE=00000 message=passed';
EXCEPTION WHEN OTHERS THEN
 RAISE NOTICE 'caught SQLSTATE=% message=%',SQLSTATE,SQLERRM;
 RAISE;
END $$;
ROLLBACK;

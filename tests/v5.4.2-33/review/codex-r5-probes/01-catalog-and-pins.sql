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

-- Catalog/source diagnostic supporting the ordering argument, NOT a race.
SELECT current_database(), current_user, current_setting('transaction_isolation');
SELECT a.attname,a.attidentity,a.attnotnull,
       pg_get_serial_sequence('public.tenant_configuration_history','seq') AS identity_sequence
 FROM pg_attribute a WHERE a.attrelid='public.tenant_configuration_history'::regclass
 AND a.attname='seq';
SELECT s.seqrelid::regclass,s.seqincrement,s.seqcache,s.seqcycle
 FROM pg_sequence s
 WHERE s.seqrelid=pg_get_serial_sequence('public.tenant_configuration_history','seq')::regclass;
SELECT pg_temp.check_result('recorder identity is ALWAYS',
 (SELECT attidentity='a' FROM pg_attribute
  WHERE attrelid='public.tenant_configuration_history'::regclass AND attname='seq'));
SELECT pg_temp.check_result('sequence has increasing uncached noncycling allocation',
 (SELECT seqincrement=1 AND seqcache=1 AND NOT seqcycle FROM pg_sequence
  WHERE seqrelid=pg_get_serial_sequence('public.tenant_configuration_history','seq')::regclass));
SELECT pg_get_functiondef(p.oid) FROM pg_proc p
 WHERE p.oid IN ('public.record_tenant_configuration_change()'::regprocedure,
 'public.close_tenant_load_window()'::regprocedure,
 'public.enforce_tenant_cutover_date()'::regprocedure,
 'public.guard_tenant_configuration_history_source()'::regprocedure);
SELECT tgrelid::regclass,tgname,tgenabled,pg_get_triggerdef(oid)
 FROM pg_trigger WHERE NOT tgisinternal AND tgrelid IN
 ('public.tenants'::regclass,'public.tenant_configuration_history'::regclass)
 ORDER BY tgrelid,tgname;
SELECT pg_temp.expect('baseline enrollment invariant',
 'SELECT public.assert_enrollment_guard_invariants()','00000');
-- expect() rolls failed DDL/assertion attempts back in its exception subtransaction.
SELECT pg_temp.expect('cutover trigger ORIGIN drift',
 'ALTER TABLE public.tenants ENABLE TRIGGER a_enforce_tenant_cutover_date; SELECT public.assert_enrollment_guard_invariants()',
 '0LP01','trigger');
SELECT pg_temp.expect('cutover function configuration drift',
 'ALTER FUNCTION public.enforce_tenant_cutover_date() RESET search_path; SELECT public.assert_enrollment_guard_invariants()',
 '0LP01','function');
SELECT pg_temp.expect('invariant after rolled-back drift',
 'SELECT public.assert_enrollment_guard_invariants()','00000');
-- Pure timestamp-coordinate demonstration for the header note (not wall-clock simulation).
SELECT t AS instant,t AT TIME ZONE 'America/Chicago' AS central,
       (t AT TIME ZONE 'UTC')::date AS utc_day,
       DATE '2026-12-19' < (t AT TIME ZONE 'UTC')::date AS dec19_due_before_utc_day
 FROM (VALUES (TIMESTAMPTZ '2026-12-19 23:59:00+00'),
              (TIMESTAMPTZ '2026-12-20 00:00:00+00'),
              (TIMESTAMPTZ '2026-07-20 00:00:00+00')) v(t);
ROLLBACK;

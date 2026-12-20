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

-- Pure query fixture for the documented approximation. This is NOT strict apply.
-- Unlike the live closing trigger, apply-time backfill has no prior-day test
-- on the row which set the old value. A same-day correction therefore qualifies.
CREATE TEMP TABLE r4_history(label text,old_value jsonb,effective_from timestamptz,change_source text);
INSERT INTO r4_history VALUES
 ('passed date corrected today',to_jsonb(pg_temp.day()-1),now(),'trigger'),
 ('go-live day itself',to_jsonb(pg_temp.day()),now(),'trigger'),
 ('future date',to_jsonb(pg_temp.day()+1),now(),'trigger'),
 ('manual history',to_jsonb(pg_temp.day()-1),now(),'manual'),
 ('no previous date','null'::jsonb,now(),'trigger');
CREATE TEMP TABLE r4_selected AS
SELECT h.label FROM (
 SELECT * FROM r4_history WHERE change_source='trigger'
 AND jsonb_typeof(old_value)='string'
 AND (old_value #>> '{}') ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' OFFSET 0
) h WHERE (effective_from AT TIME ZONE 'UTC')::date > (old_value #>> '{}')::date;
SELECT * FROM r4_selected;
SELECT pg_temp.check_result('backfill approximation selects only past-date trigger correction',
 (SELECT count(*)=1 AND min(label)='passed date corrected today' FROM r4_selected));
ROLLBACK;

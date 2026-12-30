-- Owner, fresh disposable clone with frozen r6 already applied; TEMP revoked
-- from PUBLIC, tally_app and tally_core at clone preparation. No role changes.
-- Independent expression probe: no fixtures or production-row changes.
-- Verifies the installed expression before evaluating it, prints every caught
-- error in full, and does not use COPY or psql variable interpolation.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL client_min_messages = notice;
SET LOCAL timezone = 'UTC';
DO $probe$
DECLARE
  v_expr text := $expr$(SELECT max(((v_begun - make_interval(hours => h)) AT TIME ZONE 'UTC')::date - ((v_since - make_interval(hours => h)) AT TIME ZONE 'UTC')::date) FROM generate_series(4, 10) h)$expr$;
  r record;
  v_count integer;
  v_local integer;
  v_body text;
BEGIN
  v_body := pg_get_functiondef('public.enforce_disconnect_rules_cited()'::regprocedure);
  IF strpos(v_body, v_expr) = 0 THEN
    RAISE EXCEPTION 'Installed R2k expression does not match frozen r6';
  END IF;
  FOR r IN SELECT * FROM (VALUES
    ('spring forward, honest pair', '2026-03-07 04:30+00'::timestamptz, '2026-03-09 04:15+00'::timestamptz, 2, 3),
    ('spring forward, later sending', '2026-03-07 04:30+00'::timestamptz, '2026-03-09 05:15+00'::timestamptz, 3, 3),
    ('no transition, short pair', '2026-03-14 04:30+00'::timestamptz, '2026-03-16 04:15+00'::timestamptz, 2, 2),
    ('ordinary noon then evening', '2026-12-10 18:00+00'::timestamptz, '2026-12-13 01:00+00'::timestamptz, 2, 2)
  ) x(label, first_at, second_at, want_count, want_local) LOOP
    EXECUTE 'SELECT ' || replace(replace(v_expr, 'v_begun', '$1::timestamptz'), 'v_since', '$2::timestamptz')
      INTO v_count USING r.second_at, r.first_at;
    v_local := (r.second_at AT TIME ZONE 'America/New_York')::date
             - (r.first_at AT TIME ZONE 'America/New_York')::date;
    RAISE NOTICE '% SQLSTATE=00000 message=fixed-offset count %, New York count %, first local %, second local %',
      r.label, v_count, v_local, r.first_at AT TIME ZONE 'America/New_York', r.second_at AT TIME ZONE 'America/New_York';
    IF v_count IS DISTINCT FROM r.want_count OR v_local IS DISTINCT FROM r.want_local THEN
      RAISE EXCEPTION 'Unexpected result for %: fixed %, local %', r.label, v_count, v_local;
    END IF;
  END LOOP;
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'CALENDAR PROBE CAUGHT SQLSTATE=% message=%', SQLSTATE, SQLERRM;
  RAISE;
END $probe$;
ROLLBACK;

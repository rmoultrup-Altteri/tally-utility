-- Owner; fresh disposable clone with frozen r7 applied, TEMP revoked at setup.
-- Independent helper observations; does not exercise decision triggers.
-- No COPY, variable interpolation, role mutations, or permanent writes.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL client_min_messages = notice;
SET LOCAL timezone = 'UTC';
DO $probe$
DECLARE r record; v_count integer; v_fixed integer; v_local integer; v_zones text;
BEGIN
  SELECT string_agg(DISTINCT value #>> '{}', ', ') INTO v_zones
    FROM public.place_facts WHERE fact_code = 'time_zone';
  RAISE NOTICE 'ZONE INVENTORY SQLSTATE=00000 message=%', coalesce(v_zones, '(empty)');
  FOR r IN SELECT * FROM (VALUES
    ('SPRING_PLUS', '2026-03-07 05:30+00'::timestamptz, '2026-03-09 05:15+00'::timestamptz),
    ('SPRING_MINUS', '2026-03-07 05:30+00'::timestamptz, '2026-03-09 04:59+00'::timestamptz),
    ('ORDINARY_MINUS', '2026-03-14 05:30+00'::timestamptz, '2026-03-16 05:15+00'::timestamptz),
    ('AUTUMN_PLUS', '2026-10-30 18:00+00'::timestamptz, '2026-11-02 18:00+00'::timestamptz),
    ('AUTUMN_MINUS', '2026-10-31 18:00+00'::timestamptz, '2026-11-02 18:00+00'::timestamptz),
    ('AUTUMN_MAX', '2026-10-31 05:30+00'::timestamptz, '2026-11-02 06:15+00'::timestamptz),
    ('NY_BASELINE', '2026-03-07 04:30+00'::timestamptz, '2026-03-09 04:15+00'::timestamptz)
  ) x(label, first_at, second_at) LOOP
    BEGIN
      v_count := public.disconnect_notice_days(r.first_at, r.second_at);
      SELECT max(((r.second_at - make_interval(hours => h)) AT TIME ZONE 'UTC')::date
                 - ((r.first_at - make_interval(hours => h)) AT TIME ZONE 'UTC')::date)
        INTO v_fixed FROM generate_series(4, 10) h;
      v_local := (r.second_at AT TIME ZONE 'America/Chicago')::date
               - (r.first_at AT TIME ZONE 'America/Chicago')::date;
      RAISE NOTICE '% SQLSTATE=00000 message=r7 %, fixed offsets %, Chicago %, New York %',
        r.label, v_count, v_fixed, v_local,
        (r.second_at AT TIME ZONE 'America/New_York')::date
          - (r.first_at AT TIME ZONE 'America/New_York')::date;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE '% CAUGHT SQLSTATE=% message=%', r.label, SQLSTATE, SQLERRM;
    END;
  END LOOP;
  RAISE NOTICE 'NULL INPUT SQLSTATE=00000 message=from %, to %',
    public.disconnect_notice_days(NULL, now()), public.disconnect_notice_days(now(), NULL);
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'HELPER PROBE CAUGHT SQLSTATE=% message=%', SQLSTATE, SQLERRM;
END $probe$;
ROLLBACK;

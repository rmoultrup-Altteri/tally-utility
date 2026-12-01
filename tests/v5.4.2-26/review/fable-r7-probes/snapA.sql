\set c 'dd6619cd-b4ac-d335-2038-329762104ccc'
\echo A1: ONE statement, two rows; row 2 pauses 6 s and only then calls the two helpers (B commits a take-back of the recovery during the pause)
BEGIN;
SELECT i, CASE WHEN i = 2 THEN pg_sleep(6) END IS NOT NULL AS paused, public.collections_late_fee_net(:'c') AS net, public.collections_late_fee_written_off(:'c') AS written_off, clock_timestamp()::time(1) AS read_at
  FROM generate_series(1, 2) i;
\echo A2: the next statement of the same transaction
SELECT public.collections_late_fee_net(:'c') AS net, public.collections_late_fee_written_off(:'c') AS written_off, clock_timestamp()::time(1) AS read_at;
COMMIT;
\echo A3: round 6's form, the two figures in TWO statements with a pause between (B2 commits a fresh recovery during the pause)
BEGIN;
SELECT public.collections_late_fee_net(:'c') AS net, clock_timestamp()::time(1) AS read_at;
SELECT pg_sleep(6) IS NOT NULL AS paused;
SELECT public.collections_late_fee_written_off(:'c') AS written_off, clock_timestamp()::time(1) AS read_at;
COMMIT;

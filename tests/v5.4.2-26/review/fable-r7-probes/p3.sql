SELECT pg_temp.try('S0 CH1 posted (sp), written off (sw), recovered (sc)', concat_ws('; ', pg_temp.post('sp','CH1',5.00), pg_temp.undo('sw','sp',-5.00,'write_off'), pg_temp.undo('sc','sw',5.00,'write_off_recovery')), 'CH1');
\t on
\a
\o /tmp/fable-r7/snapB.sql
SELECT 'BEGIN; SELECT set_config(''app.user_id'', ' || quote_literal(pg_temp.u('b1')::text) || ', true); SET LOCAL ROLE tally_app; ' || pg_temp.undo('st','sc',-5.00) || '; COMMIT;';
\o /tmp/fable-r7/snapA.sql
SELECT format($q$\set c '%s'
\echo A1: both figures in ONE statement, a 6 s pause between the two calls (B commits a take-back of the recovery during the pause)
BEGIN;
SELECT public.collections_late_fee_net(:'c') AS net, (SELECT pg_sleep(6)) IS NOT NULL AS paused, public.collections_late_fee_written_off(:'c') AS written_off;
\echo A2: read again afterwards, in the same transaction
SELECT public.collections_late_fee_net(:'c') AS net, public.collections_late_fee_written_off(:'c') AS written_off;
COMMIT;$q$, pg_temp.id('CH1'));
\o /tmp/fable-r7/snapA2.sql
SELECT format($q$\set c '%s'
\echo A3: the two figures in TWO statements (round 6's form), a pause between; B2 commits a second take-back/restore pair between
BEGIN;
SELECT public.collections_late_fee_net(:'c') AS net;
SELECT pg_sleep(6) IS NOT NULL AS paused;
SELECT public.collections_late_fee_written_off(:'c') AS written_off;
COMMIT;$q$, pg_temp.id('CH1'));
\o /tmp/fable-r7/snapB2.sql
SELECT 'BEGIN; SELECT set_config(''app.user_id'', ' || quote_literal(pg_temp.u('b1')::text) || ', true); SET LOCAL ROLE tally_app; ' || pg_temp.undo('sc2','sw',5.00,'write_off_recovery') || '; COMMIT;';
\o
\a
\t off
RESET ROLE;
COMMIT;

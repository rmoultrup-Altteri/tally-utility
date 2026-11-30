-- Session B of 09: run while 09-A waits, supplying its printed timestamp.
-- Codex r6 SOURCE-ONLY probe; NOT EXECUTED by Codex.
-- AUTHOR: run as owner on a fresh disposable clone with frozen r6 strictly
-- applied; revoke TEMP from PUBLIC, tally_app and tally_core on the clone.
-- Setup failures are failures, not confirmations. No COPY is used.
-- Separate clones per numbered probe; A/B companions share ONE clone.
\set ON_ERROR_STOP on
\set VERBOSITY verbose

-- Run to completion while A waits. Execution must COMMIT so A can see it.
-- This is on A's disposable clone; author drops it after both files finish.
\prompt 'Paste A decision_transaction_start exactly: ' arrival
BEGIN;
SET LOCAL app.user_id='00000000-0000-4000-8000-0000000026b1';
SET LOCAL ROLE tally_app;
-- A caller cannot plant an executed future arrival to force false retries.
DO $$ BEGIN
 INSERT INTO public.service_order_field_visits
 (id,tenant_id,service_order_id,arrived_at,captured_meter_serial,captured_location_number,outcome,collections_decision_id,evidence_refs,later_blocks)
 VALUES(md5('b26/R4future')::uuid,'00000000-0000-4000-8000-0000000026a1',md5('b26/R4SO')::uuid,
 now()+interval '1 hour','SN-FD','R4D','executed',md5('b26/R4XD')::uuid,ARRAY['photo'],'spoof');
 RAISE NOTICE 'UNEXPECTED future arrival admitted SQLSTATE=00000';
 RAISE EXCEPTION 'discard unexpected future arrival' USING ERRCODE='P0098';
EXCEPTION WHEN OTHERS THEN
 RAISE NOTICE 'future arrival caught SQLSTATE=% message=%',SQLSTATE,SQLERRM;
END $$;
INSERT INTO public.service_order_field_visits
 (id,tenant_id,service_order_id,arrived_at,captured_meter_serial,captured_location_number,outcome,collections_decision_id,evidence_refs,later_blocks)
 VALUES(md5('b26/R4visit')::uuid,'00000000-0000-4000-8000-0000000026a1',md5('b26/R4SO')::uuid,
 :'arrival'::timestamptz,'SN-FD','R4D','executed',md5('b26/R4XD')::uuid,ARRAY['photo'],'spoof');
RESET ROLE;
SET CONSTRAINTS ALL IMMEDIATE;
COMMIT;
BEGIN;
SELECT id,arrived_at,later_blocks FROM public.service_order_field_visits WHERE id=md5('b26/R4visit')::uuid;
ROLLBACK;

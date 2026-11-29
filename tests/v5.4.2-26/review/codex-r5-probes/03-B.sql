-- Codex r5 SOURCE-ONLY probe; NOT EXECUTED by Codex.
-- AUTHOR: run as owner on a fresh disposable clone with frozen r5 strictly
-- applied; revoke TEMP from PUBLIC, tally_app and tally_core on the clone.
-- Setup failures are failures, not confirmations. No COPY is used.
-- Separate clones per numbered probe; A/B companions share ONE clone.
\set ON_ERROR_STOP on
\set VERBOSITY verbose

-- Start only after 03-A.sql reaches its prompt. B blocks; THEN resume A.
-- Owner connection, same clone. Expected: one session prints 40P01.
BEGIN;
SET LOCAL app.user_id='00000000-0000-4000-8000-0000000026b1';
SET LOCAL ROLE tally_app;
DO $$ BEGIN
 INSERT INTO public.account_ledger
 (id,tenant_id,customer_id,transaction_date,transaction_type,description,amount,reverses_ledger_entry_id,reversal_reason)
 VALUES (md5('b26/r4-lock-b')::uuid,'00000000-0000-4000-8000-0000000026a1',
 '00000000-0000-4000-8000-0000000026c1','2026-06-05','adjustment','r4 restoration',0.01,md5('b26/LU2a')::uuid,'correction');
 RAISE NOTICE 'B restoration admitted SQLSTATE=00000';
EXCEPTION WHEN OTHERS THEN
 RAISE NOTICE 'B caught SQLSTATE=% message=%',SQLSTATE,SQLERRM;
END $$;
ROLLBACK;

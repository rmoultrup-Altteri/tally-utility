-- Codex r6 SOURCE ONLY: NOT EXECUTED by Codex.
-- AUTHOR: owner connection on a fresh disposable clone with frozen r6 strictly
-- applied (search_path='', check_function_bodies=on). Revoke TEMP from PUBLIC,
-- tally_app and tally_core after cloning. No roles created/altered.
-- Separate clone per numbered probe; A/B companions share one clone.
-- Setup errors invalidate the probe. No COPY. Drop disposable clones afterward.
\set ON_ERROR_STOP on
\set VERBOSITY verbose

-- Start only when 10-A.sql is at its prompt. B waits; resume A to commit.
-- Confirm via another owner connection if needed: pg_blocking_pids(B pid).
BEGIN;
SET LOCAL app.user_id='00000000-0000-4000-8000-0000000026b1';
SET LOCAL ROLE tally_app;
SELECT pg_backend_pid() AS b_pid;
DO $$ BEGIN
 BEGIN
  INSERT INTO public.account_ledger(id,tenant_id,customer_id,transaction_date,transaction_type,description,amount,reverses_ledger_entry_id,reversal_reason)
  VALUES (md5('b26/R6racerestore')::uuid,'00000000-0000-4000-8000-0000000026a1','00000000-0000-4000-8000-0000000026c1',DATE '2026-06-05','adjustment','r6 CR19',5,md5('b26/R6raceundo')::uuid,'correction');
  RAISE EXCEPTION 'FAIL CR19: restoration admitted';
 EXCEPTION WHEN check_violation THEN
  RAISE NOTICE 'CR19 caught SQLSTATE=% message=%',SQLSTATE,SQLERRM;
  IF strpos(SQLERRM,'[A13]')=0 THEN RAISE; END IF;
 END;
 IF EXISTS(SELECT 1 FROM public.account_ledger WHERE id=md5('b26/R6racerestore')::uuid) THEN RAISE EXCEPTION 'FAIL CR19: row remains'; END IF;
 RAISE NOTICE 'PASS CR19 restoration absent after A13';
END $$;
ROLLBACK;

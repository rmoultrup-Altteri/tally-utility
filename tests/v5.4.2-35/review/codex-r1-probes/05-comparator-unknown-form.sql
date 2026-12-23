-- Codex r1, SOURCE-ONLY: NOT EXECUTED.
-- Run as owner on a fresh clone with frozen r1 strictly applied and TEMP revoked
-- from PUBLIC, tally_app and tally_core. No roles are created or altered.
-- Fixtures/helpers copied from the frozen battery; all changes roll back.
\set ON_ERROR_STOP on
BEGIN;


-- S2: existing tests supply unknown forms WITHOUT numeric values. Include them.
DO $$ DECLARE a text[]; BEGIN
 a:=public.late_fee_tariff_compare(
 '{"terms":{"charged":"yes","amount":{"kind":"new_form","percent":1},"base":{"kind":"current_bill"},"exempt_programs":{"codes":[]}}}',
 '[{"id":"x","terms":{"governs":"law","cap":{"kind":"one_time","percent":5},"once_per_balance":{"required":true},"exempt_programs":{"codes":[]}}}]');
 RAISE NOTICE 'S2 unknown fee form result=%',a;
 a:=public.payment_plan_tariff_compare('{"terms":{"one_time_penalty":{"kind":"new_form","percent":1}}}',
 '[{"id":"x","terms":{"governs":"law","one_time_penalty":{"kind":"percent","percent":5}}}]');
 RAISE NOTICE 'S2 unknown plan form result=%',a;
 a:=public.payment_due_tariff_compare('{"terms":{"due":{"kind":"new_form","days":15}}}',
 '[{"id":"x","terms":{"governs":"law","minimum_days":{"kind":"days","days":15}}}]');
 RAISE NOTICE 'S2 unknown due form result=%',a;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'S2 SQLSTATE=% message=%',SQLSTATE,SQLERRM;
END $$;

RESET ROLE;
ROLLBACK;

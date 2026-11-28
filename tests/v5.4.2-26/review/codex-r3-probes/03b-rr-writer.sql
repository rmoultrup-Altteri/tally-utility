-- Codex r3 SOURCE-ONLY probe, NOT EXECUTED. Run as owner on a fresh throwaway
-- clone with frozen r3 strictly applied and TEMP revoked from PUBLIC/tally_app/tally_core.
-- Setup errors are errors, never confirmations. No COPY is used.
\set ON_ERROR_STOP on

-- Companion to 03a, same fresh clone, run only while A waits at its prompt.
-- B's successful postings MUST commit to test A's older snapshot; this file
-- then verifies them in a new transaction and ends in ROLLBACK.
BEGIN;
SET LOCAL app.user_id='00000000-0000-4000-8000-0000000026b1';
SET LOCAL ROLE tally_app;
INSERT INTO public.account_ledger
(id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
VALUES (md5('b26/codex-rr-b')::uuid, '00000000-0000-4000-8000-0000000026a1',
'00000000-0000-4000-8000-0000000026c1', DATE '2026-06-05', 'late_fee', 'B commits first',
5, 'adhoc_charge', md5('b26/CC1')::uuid);
INSERT INTO public.invoice_line_items
(id, tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, regulatory_class, adhoc_charge_id)
VALUES (md5('b26/codex-line-b')::uuid, '00000000-0000-4000-8000-0000000026a1',
'00000000-0000-4000-8000-00000000260a', 92, 'gas', 'late_fee', 'B commits first', 5,
'regulated', md5('b26/CC1')::uuid);
RESET ROLE;
SET CONSTRAINTS ALL IMMEDIATE;
COMMIT;
BEGIN;
SELECT id, amount FROM public.account_ledger WHERE id=md5('b26/codex-rr-b')::uuid;
SELECT id, amount FROM public.invoice_line_items WHERE id=md5('b26/codex-line-b')::uuid;
ROLLBACK;

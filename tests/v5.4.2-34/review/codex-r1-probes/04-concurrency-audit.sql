-- Codex r1 source/catalog audit, NOT an executed race or a race reproducer.
-- Owner, fresh disposable clone with frozen r1 applied. All queries read only.
-- S4 lists missing race coverage; do not treat these queries as runtime proof.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path=public,pg_temp;
-- Inspect aggregate-before-invoice-update ordering and missing isolation pins.
SELECT proname,provolatile,prosrc FROM pg_proc WHERE oid IN (
 'public.project_bill_sending(uuid)'::regprocedure,
 'public.enforce_notice_template_version()'::regprocedure,
 'public.enforce_delivery_election()'::regprocedure,
 'public.enforce_communication_event()'::regprocedure);
-- Author follow-up race specifications (not run by this probe):
-- 1. Existing original bill communication, invoice attempts=1.
--    A inserts second sending, holds invoice lock before commit.
--    B inserts vendor-accepted event for original. It locks customer, computes
--    bill aggregates before waiting for A at UPDATE. Commit A; let B finish.
--    Compare delivery_attempts against COUNT(noncopy bill communications).
-- 2. Existing approved version, no communications. E starts REPEATABLE READ
--    and establishes snapshot. S sends using version and commits. E attempts
--    to end version yesterday. Check sending date versus effective_end.
--    Repeat with E waiting on S's version SHARE lock.
-- 3. Customer mail, preexisting email grant. E establishes REPEATABLE READ
--    snapshot; W withdraws grant and commits (mail already elected, so its
--    fallback need not rewrite customer). E elects email; inspect current
--    unwithdrawn grants and election. Also run old E/new W at READ COMMITTED.
-- 4. Exercise outcome->customer->invoice against -33 enrollment->customer,
--    and a transaction holding a bill before taking -26's subject lock against
--    dunning's subject->bill path. Demand 40P01 retry of the entire transaction.
-- These schedules need committed cross-session fixtures and are deliberately
-- not disguised as executable rollback-only concurrency proofs here.
ROLLBACK;

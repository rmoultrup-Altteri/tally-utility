-- ============================================================================
-- BATTERY v5.4.2-24 — unmatched cash and agency pledges (2026-11-07)
-- Run: psql -U tally -d <db-with-patch> -v ON_ERROR_STOP=1 -f battery-24.sql
-- One transaction, rolled back. Fixtures as the owner; every guard the
-- application meets is exercised as tally_app under app.user_id.
-- Requirements: application/wave2-build-2026-10-15/v5.4.2-24-design.md.
-- Ids: 00000000-0000-4000-8000-0000000a24xx (k()).
--
--   U  the receipt              C  candidates
--   P  a receipt becomes payments (reason, evidence, the cap)
--   X  dispositions (returned, bank-returned, escheated, undo; the cap)
--   A  agencies and agreements
--   L  pledges (pay-by, events, payments naming them, the reader)
--   G  where a refund of agency money goes (Ryan, 2026-11-07)
--   S  settings and the suspense readers
--   Y  the retired program type
--   D  the freeze               T  tenants          I  invariants
-- Two writers racing one receipt or one pledge are in races/suspense-24.sh.
-- ============================================================================
BEGIN;

CREATE FUNCTION pg_temp.refuses_at(p_label text, p_sql text, p_state text, p_guard text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_con text;
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_con = CONSTRAINT_NAME;
    IF SQLSTATE = p_state AND (v_con = p_guard OR strpos(SQLERRM, p_guard) > 0) THEN
      RAISE NOTICE 'PASS %: refused by % (%)', p_label, p_guard, left(SQLERRM, 120);
      RETURN;
    END IF;
    RAISE EXCEPTION 'FAIL %: refused with % [%] (%), expected % by %', p_label, SQLSTATE, v_con, SQLERRM, p_state, p_guard;
  END;
  RAISE EXCEPTION 'FAIL %: accepted', p_label;
END $$;
CREATE FUNCTION pg_temp.ok(p_label text, p_cond boolean) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_cond IS DISTINCT FROM true THEN RAISE EXCEPTION 'FAIL %', p_label; END IF;
  RAISE NOTICE 'PASS %', p_label;
END $$;
CREATE FUNCTION pg_temp.admits(p_label text, p_sql text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RAISE NOTICE 'PASS %', p_label;
EXCEPTION WHEN OTHERS THEN
  RAISE EXCEPTION 'FAIL %: refused with % (%)', p_label, SQLSTATE, SQLERRM;
END $$;
CREATE FUNCTION pg_temp.k(p text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('00000000-0000-4000-8000-0000000a24' || p)::uuid $$;
CREATE FUNCTION pg_temp.n(p text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('00000000-0000-4000-8000-0000000c25' || p)::uuid $$;
CREATE FUNCTION pg_temp.rev(p_id uuid, p_pay uuid, p_of uuid, p_type text, p_amount numeric, p_on date) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
  SELECT coalesce(p_id, gen_random_uuid()), p.tenant_id, p.customer_id, p_on, p_type, 'r10', p_amount, 'payment', p_pay, p_of, CASE WHEN p_type = 'nsf' THEN NULL ELSE 'r10' END
    FROM public.payments p WHERE p.id = p_pay $$;
-- The tenants, users and the clock the battery reads at.
CREATE FUNCTION pg_temp.t1() RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT '00000000-0000-4000-8000-0000000a24a1'::uuid $$;
CREATE FUNCTION pg_temp.t2() RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT '00000000-0000-4000-8000-0000000a24a2'::uuid $$;
CREATE FUNCTION pg_temp.op() RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT '00000000-0000-4000-8000-0000000a24b1'::uuid $$;
CREATE FUNCTION pg_temp.due(p_pay uuid, p_on date, p_at timestamp with time zone DEFAULT NULL) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce((SELECT x.owed || ' since ' || x.due_since FROM public.suspense_misposting_returns_due_as_of(pg_temp.t1(), p_on, coalesce(p_at, clock_timestamp())) x WHERE x.payment_id = p_pay), 'none') $$;
-- post(): a pending payment's posting entry, then the move to posted (-27).
CREATE FUNCTION pg_temp.post(p_pay uuid, p_entry uuid) RETURNS void LANGUAGE plpgsql AS $$
DECLARE p public.payments%ROWTYPE;
BEGIN
  SELECT * INTO p FROM public.payments WHERE id = p_pay;
  INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
  VALUES (p_entry, p.tenant_id, p.customer_id, p.payment_date,
          CASE WHEN p.refunds_payment_id IS NOT NULL OR p.refunds_customer_credit_id IS NOT NULL THEN 'refund' WHEN p.is_deposit THEN 'deposit' ELSE 'payment' END,
          p.payment_number || ' posted', -p.amount, 'payment', p.id);
  UPDATE public.payments SET status = 'posted', status_cause_id = p_entry,
         effective_date = coalesce(effective_date, payment_date), effective_date_method = coalesce(effective_date_method, 'other')
   WHERE id = p_pay;
END $$;
-- bounce(): an nsf row taking back the whole posting entry, then nsf.
-- unpost(): a reversal (not nsf) of the posting entry, then reversed: the
-- payment was posted to the wrong customer.
CREATE FUNCTION pg_temp.bounce(p_pay uuid, p_entry uuid, p_on date) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_row uuid := gen_random_uuid();
BEGIN
  INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id)
  SELECT v_row, l.tenant_id, l.customer_id, p_on, 'nsf', 'returned', -l.amount, 'payment', l.reference_id, l.id FROM public.account_ledger l WHERE l.id = p_entry;
  UPDATE public.payments SET status = 'nsf', nsf_date = p_on, status_cause_id = v_row WHERE id = p_pay;
END $$;
CREATE FUNCTION pg_temp.unpost(p_pay uuid, p_entry uuid, p_on date) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_row uuid := gen_random_uuid();
BEGIN
  INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
  SELECT v_row, l.tenant_id, l.customer_id, p_on, 'adjustment', 'posted to the wrong customer', -l.amount, 'payment', l.reference_id, l.id, 'posted to the wrong customer'
    FROM public.account_ledger l WHERE l.id = p_entry;
  UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'posted to the wrong customer', status_cause_id = v_row
   WHERE id = p_pay;
END $$;
-- r13: a fixture id names its rows by its last four hex digits; a random id
-- by twelve, so it cannot take a fixture's number (a 1-in-thousands P9 flake).
-- rcpt(): a receipt of T1 with a check number as its evidence.
CREATE FUNCTION pg_temp.rcpt(p_id uuid, p_amount numeric, p_on date, p_check text DEFAULT NULL, p_agency uuid DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO public.suspense_receipts (id, tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, payer_name, agency_id, recorded_by)
  VALUES (p_id, pg_temp.t1(), 'R24-' || right(p_id::text, CASE WHEN p_id::text LIKE '00000000-0000-4000-8000-0000000%' THEN 4 ELSE 12 END), p_amount, p_on, 'lockbox', 'bank_lockbox', coalesce(p_check, 'CHK-' || right(p_id::text, CASE WHEN p_id::text LIKE '00000000-0000-4000-8000-0000000%' THEN 4 ELSE 12 END)),
          'J. Smith', p_agency, pg_temp.op());
END $$;
-- fromr(): a pending payment of p_cust made from receipt p_r, carrying its
-- instrument, dated p_on (default the receipt's date) and effective the day
-- the money came; posted unless p_post is false; a deposit where p_deposit
-- (r12: its posting entry is typed deposit, by post()).
CREATE FUNCTION pg_temp.fromr(p_id uuid, p_entry uuid, p_r uuid, p_cust uuid, p_amount numeric, p_post boolean DEFAULT true,
                              p_agency uuid DEFAULT NULL, p_on date DEFAULT NULL, p_deposit boolean DEFAULT false) RETURNS void LANGUAGE plpgsql AS $$
DECLARE r public.suspense_receipts%ROWTYPE;
BEGIN
  SELECT * INTO r FROM public.suspense_receipts WHERE id = p_r;
  INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system,
                               reference_number, check_number, check_date, check_bank_name, payer_class, agency_id,
                               suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by, is_deposit)
  VALUES (p_id, pg_temp.t1(), 'P24-' || right(p_id::text, CASE WHEN p_id::text LIKE '00000000-0000-4000-8000-0000000%' THEN 4 ELSE 12 END), p_cust, coalesce(p_on, r.received_on), r.received_on, 'lockbox_receipt', p_amount, 'check', r.channel, r.source_system,
          r.reference_number, r.check_number, r.check_date, r.check_bank_name,
          CASE WHEN p_agency IS NULL THEN 'customer' ELSE 'agency' END, p_agency,
          p_r, 'the customer called with the check number', pg_temp.op(), p_deposit);
  IF p_post THEN PERFORM pg_temp.post(p_id, p_entry); END IF;
END $$;
-- disp(): a disposition of receipt p_r.
CREATE FUNCTION pg_temp.disp(p_id uuid, p_r uuid, p_kind text, p_amount numeric, p_on date, p_undoes uuid DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO public.suspense_receipt_dispositions (id, tenant_id, suspense_receipt_id, kind, amount, disposed_on, instrument_reference,
                                                    return_code, jurisdiction, report_reference, reason, recorded_by, undoes_disposition_id)
  VALUES (coalesce(p_id, gen_random_uuid()), pg_temp.t1(), p_r, p_kind, p_amount, p_on,
          CASE WHEN p_kind = 'returned_to_sender' THEN 'REFUND-CHK-9001' END,
          CASE WHEN p_kind = 'bank_returned' THEN 'R01' END,
          CASE WHEN p_kind = 'escheated' THEN 'TX' END,
          CASE WHEN p_kind = 'escheated' THEN 'TX-UP-2027-0001' END,
          'battery-24 ' || p_kind, pg_temp.op(), p_undoes);
END $$;
-- mret(): a misposting return of payment p_pay (amount p_amount) to receipt p_r.
CREATE FUNCTION pg_temp.mret(p_id uuid, p_r uuid, p_pay uuid, p_amount numeric, p_on date) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO public.suspense_receipt_dispositions (id, tenant_id, suspense_receipt_id, kind, amount, disposed_on, reason, recorded_by, returned_payment_id)
  VALUES (coalesce(p_id, gen_random_uuid()), pg_temp.t1(), p_r, 'misposting_returned', -p_amount, p_on, 'posted to the wrong customer', pg_temp.op(), p_pay);
END $$;
-- held(): what a receipt still holds, read now at 2026-12-31.
CREATE FUNCTION pg_temp.held(p_r uuid) RETURNS numeric LANGUAGE sql AS $$
  SELECT held FROM public.suspense_receipt_position_as_of(p_r, DATE '2026-12-31', clock_timestamp())
$$;
-- pledge(): a pledge of T1 (agency p_ag, customer p_cust).
CREATE FUNCTION pg_temp.pledge(p_id uuid, p_cust uuid, p_ag uuid, p_amount numeric, p_on date) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO public.agency_pledges (id, tenant_id, customer_id, agency_id, amount, pledged_on, received_on, form, agency_reference, recorded_by)
  VALUES (p_id, pg_temp.t1(), p_cust, p_ag, p_amount, p_on, p_on, 'written', 'PL-' || right(p_id::text, CASE WHEN p_id::text LIKE '00000000-0000-4000-8000-0000000%' THEN 4 ELSE 12 END), pg_temp.op());
END $$;
-- apay(): an agency payment of p_cust from p_ag, naming pledge p_pl; posted.
CREATE FUNCTION pg_temp.apay(p_id uuid, p_entry uuid, p_cust uuid, p_ag uuid, p_pl uuid, p_amount numeric, p_on date, p_post boolean DEFAULT true) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method, payer_class, agency_id, agency_pledge_id)
  VALUES (p_id, pg_temp.t1(), 'A24-' || right(p_id::text, CASE WHEN p_id::text LIKE '00000000-0000-4000-8000-0000000%' THEN 4 ELSE 12 END), p_cust, p_on, p_amount, 'check', 'agency', p_ag, p_pl);
  IF p_post THEN PERFORM pg_temp.post(p_id, p_entry); END IF;
END $$;
-- pst(): a pledge's state and paid, as text.
CREATE FUNCTION pg_temp.pst(p_pl uuid, p_on date DEFAULT DATE '2026-12-31') RETURNS text LANGUAGE sql AS $$
  SELECT format('%s/%s/%s', state, paid, outstanding) FROM public.agency_pledge_position_as_of(p_pl, p_on, clock_timestamp())
$$;
GRANT EXECUTE ON FUNCTION pg_temp.n(text), pg_temp.rev(uuid, uuid, uuid, text, numeric, date), pg_temp.due(uuid, date, timestamp with time zone), pg_temp.refuses_at(text, text, text, text), pg_temp.ok(text, boolean), pg_temp.admits(text, text), pg_temp.k(text),
  pg_temp.t1(), pg_temp.t2(), pg_temp.op(), pg_temp.post(uuid, uuid), pg_temp.bounce(uuid, uuid, date), pg_temp.unpost(uuid, uuid, date),
  pg_temp.rcpt(uuid, numeric, date, text, uuid), pg_temp.fromr(uuid, uuid, uuid, uuid, numeric, boolean, uuid, date, boolean),
  pg_temp.disp(uuid, uuid, text, numeric, date, uuid), pg_temp.held(uuid), pg_temp.mret(uuid, uuid, uuid, numeric, date),
  pg_temp.pledge(uuid, uuid, uuid, numeric, date), pg_temp.apay(uuid, uuid, uuid, uuid, uuid, numeric, date, boolean),
  pg_temp.pst(uuid, date) TO tally_app, tally_core;

-- ------------------------------------------------------------------ fixtures
-- T1 (…a24a1), T2 (…a24a2). Users b1 (T1), b2 (T2). Customers c1-c4 (T1), c9 (T2).
INSERT INTO public.tenants (id, name, slug) VALUES
  ('00000000-0000-4000-8000-0000000a24a1', 'T1 City Gas', 'bat24-t1'),
  ('00000000-0000-4000-8000-0000000a24a2', 'T2 Gasco', 'bat24-t2');
INSERT INTO public.users (id, tenant_id, display_name, email, role, is_active) VALUES
  ('00000000-0000-4000-8000-0000000a24b1', '00000000-0000-4000-8000-0000000a24a1', 'Op1', 'op1@bat24.test', 'operator', true),
  ('00000000-0000-4000-8000-0000000a24b2', '00000000-0000-4000-8000-0000000a24a2', 'Op2', 'op2@bat24.test', 'operator', true);
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES
  ('00000000-0000-4000-8000-0000000a24c1', '00000000-0000-4000-8000-0000000a24a1', 'B24-C1', 'residential'),
  ('00000000-0000-4000-8000-0000000a24c2', '00000000-0000-4000-8000-0000000a24a1', 'B24-C2', 'residential'),
  ('00000000-0000-4000-8000-0000000a24c3', '00000000-0000-4000-8000-0000000a24a1', 'B24-C3', 'residential'),
  ('00000000-0000-4000-8000-0000000a24c4', '00000000-0000-4000-8000-0000000a24a1', 'B24-C4', 'residential'),
  ('00000000-0000-4000-8000-0000000a24c9', '00000000-0000-4000-8000-0000000a24a2', 'B24-C9', 'residential');
\set c1 '''00000000-0000-4000-8000-0000000a24c1'''
\set c2 '''00000000-0000-4000-8000-0000000a24c2'''
\set c3 '''00000000-0000-4000-8000-0000000a24c3'''
\set c4 '''00000000-0000-4000-8000-0000000a24c4'''
\set c9 '''00000000-0000-4000-8000-0000000a24c9'''

-- ============================================================== U the receipt
SET ROLE tally_app;
SELECT set_config('app.user_id', '00000000-0000-4000-8000-0000000a24b1', true);
SELECT pg_temp.admits('U1 a check no one can match is recorded (CI-053: the money has a row)',
  $q$SELECT pg_temp.rcpt(pg_temp.k('01'), 100, DATE '2026-03-02')$q$);
SELECT pg_temp.ok('U1b it holds all 100 and is on no customer''s ledger (it is not receivable)',
  pg_temp.held(pg_temp.k('01')) = 100
  AND NOT EXISTS (SELECT 1 FROM public.account_ledger WHERE reference_id = pg_temp.k('01')));
SELECT pg_temp.ok('U1c the database stamps created_at (now), whatever the app sent',
  (SELECT created_at = now() FROM public.suspense_receipts WHERE id = pg_temp.k('01')));
SELECT pg_temp.refuses_at('U2 a receipt with no evidence at all (blank, a tab and a no-break space)',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, payer_name, check_number, recorded_by)
     VALUES (pg_temp.t1(), 'R24-U2', 5, DATE '2026-03-02', 'mail', 'internal', E'\t', E' ', pg_temp.op())$q$,
  '23514', 'suspense_receipts_evidence_check');
SELECT pg_temp.refuses_at('U3 a receipt of no money',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by)
     VALUES (pg_temp.t1(), 'R24-U3', 0, DATE '2026-03-02', 'mail', 'internal', '1', pg_temp.op())$q$,
  '23514', 'suspense_receipts_amount_check');
SELECT pg_temp.refuses_at('U3b nor of NaN (NaN exceeds every number: r3, Codex r2 probe 07)',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by)
     VALUES (pg_temp.t1(), 'R24-U3b', 'NaN', DATE '2026-03-02', 'mail', 'internal', '1', pg_temp.op())$q$,
  '23514', 'suspense_receipts_amount_check');
SELECT pg_temp.refuses_at('U4 a receipt dated after today (UTC+14)',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by)
     VALUES (pg_temp.t1(), 'R24-U4', 5, (now() AT TIME ZONE 'Etc/GMT-14')::date + 1, 'mail', 'internal', '1', pg_temp.op())$q$,
  '23514', 'no later than today');
SELECT pg_temp.refuses_at('U5 a receipt names who recorded it',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, check_number)
     VALUES (pg_temp.t1(), 'R24-U5', 5, DATE '2026-03-02', 'mail', 'internal', '1')$q$,
  '23502', 'recorded_by');
SELECT pg_temp.refuses_at('U6 a receipt is never edited',
  $q$UPDATE public.suspense_receipts SET amount = 90 WHERE id = pg_temp.k('01')$q$,
  '42501', 'suspense_receipts');
SELECT pg_temp.refuses_at('U6b nor deleted',
  $q$DELETE FROM public.suspense_receipts WHERE id = pg_temp.k('01')$q$,
  '42501', 'suspense_receipts');
SELECT pg_temp.refuses_at('U7 a receipt number is used once per tenant',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by)
     VALUES (pg_temp.t1(), 'R24-' || right(pg_temp.k('01')::text, 4), 5, DATE '2026-03-02', 'mail', 'internal', '1', pg_temp.op())$q$,
  '23505', 'suspense_receipts_tenant_number_key');
-- The provider's transaction id: once across receipts and payments (CI-055).
INSERT INTO public.suspense_receipts (id, tenant_id, receipt_number, amount, received_on, channel, source_system, provider_transaction_id, recorded_by)
VALUES (pg_temp.k('02'), pg_temp.t1(), 'R24-0002', 40, DATE '2026-03-02', 'api', 'stripe_webhook', 'pi_24_dup', pg_temp.op());
SELECT pg_temp.refuses_at('U8 a second receipt of the same provider transaction',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, provider_transaction_id, recorded_by)
     VALUES (pg_temp.t1(), 'R24-U8', 40, DATE '2026-03-02', 'api', 'stripe_webhook', 'pi_24_dup', pg_temp.op())$q$,
  '23505', 'provider transaction');
SELECT pg_temp.refuses_at('U8b a payment of a transaction already held as a receipt',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system, provider_transaction_id)
     VALUES (pg_temp.t1(), 'P24-U8b', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-03-02', 40, 'online', 'api', 'stripe_webhook', 'pi_24_dup')$q$,
  '23505', 'provider transaction');
INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system, provider_transaction_id)
VALUES (pg_temp.k('03'), pg_temp.t1(), 'P24-0003', :c1, DATE '2026-03-02', 15, 'online', 'api', 'stripe_webhook', 'pi_24_paid');
SELECT pg_temp.refuses_at('U8c a receipt of a transaction already a payment',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, provider_transaction_id, recorded_by)
     VALUES (pg_temp.t1(), 'R24-U8c', 15, DATE '2026-03-02', 'api', 'stripe_webhook', 'pi_24_paid', pg_temp.op())$q$,
  '23505', 'provider transaction');
SELECT pg_temp.admits('U8d the same id from another source system is another transaction',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, provider_transaction_id, recorded_by)
     VALUES (pg_temp.t1(), 'R24-U8d', 15, DATE '2026-03-02', 'api', 'paymentus_webhook', 'pi_24_paid', pg_temp.op())$q$);
SELECT pg_temp.refuses_at('U8f a payment sharing a receipt''s uuid is still a second recording of its transaction (Codex B2)',
  $q$INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system, provider_transaction_id)
     VALUES (pg_temp.k('02'), pg_temp.t1(), 'P24-U8f', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-03-02', 40, 'online', 'api', 'stripe_webhook', 'pi_24_dup')$q$,
  '23505', 'provider transaction');
SELECT pg_temp.refuses_at('U8g and a receipt sharing a payment''s uuid',
  $q$INSERT INTO public.suspense_receipts (id, tenant_id, receipt_number, amount, received_on, channel, source_system, provider_transaction_id, recorded_by)
     VALUES (pg_temp.k('03'), pg_temp.t1(), 'R24-U8g', 15, DATE '2026-03-02', 'api', 'stripe_webhook', 'pi_24_paid', pg_temp.op())$q$,
  '23505', 'provider transaction');
INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system)
VALUES (pg_temp.k('0a'), pg_temp.t1(), 'P24-000a', :c1, DATE '2026-03-02', 40, 'online', 'api', 'stripe_webhook');
SELECT pg_temp.refuses_at('U8h a payment given a receipt''s transaction id later (Codex B1, Fable B2)',
  $q$UPDATE public.payments SET provider_transaction_id = 'pi_24_dup' WHERE id = pg_temp.k('0a')$q$,
  '23505', 'provider transaction');
SELECT pg_temp.admits('U8e and a receipt of a transaction id another source system''s receipt holds',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, provider_transaction_id, recorded_by)
     VALUES (pg_temp.t1(), 'R24-U8e', 5, DATE '2026-03-02', 'api', 'other_webhook', 'pi_24_dup', pg_temp.op())$q$);
SELECT pg_temp.refuses_at('U9 the channel and source system are the payments'' vocabularies',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by)
     VALUES (pg_temp.t1(), 'R24-U9', 5, DATE '2026-03-02', 'carrier_pigeon', 'internal', '1', pg_temp.op())$q$,
  '23514', 'suspense_receipts_channel_check');

-- ============================================================== C candidates
SELECT pg_temp.admits('C1 intake thought it might be C1 (0.62) or C2 (0.58)',
  $q$INSERT INTO public.suspense_receipt_candidates (tenant_id, suspense_receipt_id, customer_id, basis, confidence)
     VALUES (pg_temp.t1(), pg_temp.k('01'), '00000000-0000-4000-8000-0000000a24c1', 'intake_match', 0.62),
            (pg_temp.t1(), pg_temp.k('01'), '00000000-0000-4000-8000-0000000a24c2', 'intake_match', 0.58)$q$);
SELECT pg_temp.ok('C1b a candidate moves no money: the receipt still holds 100, no payment exists for it',
  pg_temp.held(pg_temp.k('01')) = 100 AND NOT EXISTS (SELECT 1 FROM public.payments WHERE suspense_receipt_id = pg_temp.k('01')));
SELECT pg_temp.refuses_at('C2 a confidence is between 0 and 1',
  $q$INSERT INTO public.suspense_receipt_candidates (tenant_id, suspense_receipt_id, customer_id, basis, confidence)
     VALUES (pg_temp.t1(), pg_temp.k('01'), '00000000-0000-4000-8000-0000000a24c3', 'intake_match', 1.5)$q$,
  '23514', 'suspense_receipt_candidates_confidence_check');
SELECT pg_temp.refuses_at('C3 an operator''s candidate names the operator',
  $q$INSERT INTO public.suspense_receipt_candidates (tenant_id, suspense_receipt_id, customer_id, basis)
     VALUES (pg_temp.t1(), pg_temp.k('01'), '00000000-0000-4000-8000-0000000a24c3', 'operator')$q$,
  '23514', 'suspense_receipt_candidates_operator_check');
SELECT pg_temp.refuses_at('C4 a candidate of another tenant''s customer (T2''s C9)',
  $q$INSERT INTO public.suspense_receipt_candidates (tenant_id, suspense_receipt_id, customer_id, basis, confidence)
     VALUES (pg_temp.t1(), pg_temp.k('01'), '00000000-0000-4000-8000-0000000a24c9', 'intake_match', 0.5)$q$,
  '23503', 'suspense_receipt_candidates_customer_fkey');
SELECT pg_temp.refuses_at('C5 candidates are never edited',
  $q$UPDATE public.suspense_receipt_candidates SET confidence = 0.99 WHERE suspense_receipt_id = pg_temp.k('01')$q$,
  '42501', 'suspense_receipt_candidates');

-- ============================================================== P a receipt becomes payments
-- R1 (01), 100 on 03-02: 60 to C1 (P 11), 40 to C2 (P 12).
SELECT pg_temp.admits('P1 60 of R1 becomes C1''s payment, with the reason and the operator',
  $q$SELECT pg_temp.fromr(pg_temp.k('11'), pg_temp.k('81'), pg_temp.k('01'), '00000000-0000-4000-8000-0000000a24c1', 60)$q$);
SELECT pg_temp.ok('P1b R1 holds 40; C1''s payment reads 60 received',
  pg_temp.held(pg_temp.k('01')) = 40
  AND (SELECT received = 60 FROM public.payment_position_as_of(pg_temp.k('11'), DATE '2026-12-31', clock_timestamp())));
SELECT pg_temp.refuses_at('P2 41 more is past what R1 holds',
  $q$SELECT pg_temp.fromr(gen_random_uuid(), gen_random_uuid(), pg_temp.k('01'), '00000000-0000-4000-8000-0000000a24c2', 41)$q$,
  '23514', 'the receipt holds');
SELECT pg_temp.refuses_at('P2b a pending payment counts too (it may yet post)',
  $q$SELECT pg_temp.fromr(pg_temp.k('12'), NULL, pg_temp.k('01'), '00000000-0000-4000-8000-0000000a24c2', 40, false);
     SELECT pg_temp.fromr(gen_random_uuid(), NULL, pg_temp.k('01'), '00000000-0000-4000-8000-0000000a24c3', 0.01, false)$q$,
  '23514', 'the receipt holds');
SELECT pg_temp.refuses_at('P3 a resolution says why',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolved_by)
     SELECT pg_temp.t1(), 'P24-P3', '00000000-0000-4000-8000-0000000a24c2', r.received_on, 1, 'check', r.channel, r.source_system, r.check_number, r.id, pg_temp.op()
       FROM public.suspense_receipts r WHERE r.id = pg_temp.k('01')$q$,
  '23514', 'payments_suspense_resolution_check');
SELECT pg_temp.refuses_at('P3a and who',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason)
     SELECT pg_temp.t1(), 'P24-P3a', '00000000-0000-4000-8000-0000000a24c2', r.received_on, 1, 'check', r.channel, r.source_system, r.check_number, r.id, 'identified'
       FROM public.suspense_receipts r WHERE r.id = pg_temp.k('01')$q$,
  '23514', 'payments_suspense_resolution_check');
SELECT pg_temp.refuses_at('P3b a reason of blanks is no reason',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by)
     SELECT pg_temp.t1(), 'P24-P3b', '00000000-0000-4000-8000-0000000a24c2', r.received_on, 1, 'check', r.channel, r.source_system, r.check_number, r.id, E' \t', pg_temp.op()
       FROM public.suspense_receipts r WHERE r.id = pg_temp.k('01')$q$,
  '23514', 'payments_suspense_resolution_check');
SELECT pg_temp.refuses_at('P3c no reason without a receipt',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, suspense_resolution_reason, suspense_resolved_by)
     VALUES (pg_temp.t1(), 'P24-P3c', '00000000-0000-4000-8000-0000000a24c2', DATE '2026-03-02', 1, 'check', 'x', pg_temp.op())$q$,
  '23514', 'payments_suspense_resolution_check');
SELECT pg_temp.rcpt(pg_temp.k('04'), 50, DATE '2026-03-03', 'CHK-7777');
SELECT pg_temp.refuses_at('P4 a payment from a receipt is not dated before the money came (R4, 50 on 03-03)',
  $q$SELECT pg_temp.fromr(gen_random_uuid(), NULL, pg_temp.k('04'), '00000000-0000-4000-8000-0000000a24c3', 1, false, NULL, DATE '2026-03-02')$q$,
  '23514', 'on or after the receipt''s received_on');
SELECT pg_temp.refuses_at('P4b nor effective after it (the customer paid by then: CI-058)',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by)
     SELECT pg_temp.t1(), 'P24-P4b', '00000000-0000-4000-8000-0000000a24c3', r.received_on + 5, r.received_on + 1, 'lockbox_receipt', 1, 'check', r.channel, r.source_system, r.check_number, r.id, 'x', pg_temp.op()
       FROM public.suspense_receipts r WHERE r.id = pg_temp.k('04')$q$,
  '23514', 'effective no later than');
SELECT pg_temp.refuses_at('P4c nor effective after it when the effective date is written at posting (the helper writes the payment date, 03-08)',
  $q$INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by)
     SELECT pg_temp.k('1f'), pg_temp.t1(), 'P24-P4c', '00000000-0000-4000-8000-0000000a24c3', r.received_on + 5, 1, 'check', r.channel, r.source_system, r.check_number, r.id, 'x', pg_temp.op()
       FROM public.suspense_receipts r WHERE r.id = pg_temp.k('04');
     SELECT pg_temp.post(pg_temp.k('1f'), gen_random_uuid())$q$,
  '23514', 'effective no later than');
SELECT pg_temp.admits('P4d a postmark before the money came is fine (dated 03-08, effective 03-01 by postmark)',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by)
     SELECT pg_temp.t1(), 'P24-P4d', '00000000-0000-4000-8000-0000000a24c3', DATE '2026-03-08', DATE '2026-03-01', 'postmark', 0.01, 'check', r.channel, r.source_system, r.check_number, r.id, 'x', pg_temp.op()
       FROM public.suspense_receipts r WHERE r.id = pg_temp.k('04');
     UPDATE public.payments SET status = 'voided' WHERE payment_number = 'P24-P4d'$q$);
SELECT pg_temp.refuses_at('P5 the payment carries the receipt''s instrument (another check number)',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by)
     SELECT pg_temp.t1(), 'P24-P5', '00000000-0000-4000-8000-0000000a24c3', r.received_on, 1, 'check', r.channel, r.source_system, 'CHK-0000', r.id, 'x', pg_temp.op()
       FROM public.suspense_receipts r WHERE r.id = pg_temp.k('04')$q$,
  '23514', 'the receipt''s instrument');
SELECT pg_temp.refuses_at('P5b and its channel',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by)
     SELECT pg_temp.t1(), 'P24-P5b', '00000000-0000-4000-8000-0000000a24c3', r.received_on, 1, 'check', 'walk_in', r.source_system, r.check_number, r.id, 'x', pg_temp.op()
       FROM public.suspense_receipts r WHERE r.id = pg_temp.k('04')$q$,
  '23514', 'the receipt''s instrument');
SELECT pg_temp.refuses_at('P5c a payment from a receipt leaves the provider id on the receipt (it is the receipt''s, once)',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system, provider_transaction_id,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by)
     SELECT pg_temp.t1(), 'P24-P5c', '00000000-0000-4000-8000-0000000a24c3', r.received_on, 1, 'online', r.channel, r.source_system, 'pi_other', r.id, 'x', pg_temp.op()
       FROM public.suspense_receipts r WHERE r.id = pg_temp.k('02')$q$,
  '23514', 'payments_suspense_resolution_check');
SELECT pg_temp.admits('P5d R2 (a Stripe receipt) becomes C3''s payment with no provider id of its own',
  $q$SELECT pg_temp.fromr(pg_temp.k('13'), pg_temp.k('83'), pg_temp.k('02'), '00000000-0000-4000-8000-0000000a24c3', 40)$q$);
SELECT pg_temp.refuses_at('P6 a refund never names a receipt',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_payment_id,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by)
     VALUES (pg_temp.t1(), 'P24-P6', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-03-02', -1, 'refund', pg_temp.k('11'), pg_temp.k('04'), 'x', pg_temp.op())$q$,
  '23514', 'payments_suspense_resolution_check');
SELECT pg_temp.refuses_at('P7 a payment''s receipt is written once (here: named after insert)',
  $q$UPDATE public.payments SET suspense_receipt_id = pg_temp.k('04') WHERE id = pg_temp.k('03')$q$,
  '23001', 'written once');
SELECT pg_temp.refuses_at('P7b and its reason never changes',
  $q$UPDATE public.payments SET suspense_resolution_reason = 'another' WHERE id = pg_temp.k('11')$q$,
  '23001', 'written once');
-- P12 (pending, 40 to C2) is voided: it never posted, so R1 gets it back.
UPDATE public.payments SET status = 'voided', status_cause_id = NULL WHERE id = pg_temp.k('12');
SELECT pg_temp.ok('P8 a voided payment gives its share back: R1 holds 40',
  pg_temp.held(pg_temp.k('01')) = 40);
-- R4 (50): 50 to C3 (P 14), posted. It was C4's money: reversed, then 50 to C4 (P 15).
SELECT pg_temp.admits('P8b R4''s 50 to C3 (the voided 0.01 of P4d does not count)',
  $q$SELECT pg_temp.fromr(pg_temp.k('14'), pg_temp.k('84'), pg_temp.k('04'), '00000000-0000-4000-8000-0000000a24c3', 50)$q$);
SELECT pg_temp.refuses_at('P9 while C3''s payment stands, R4 has nothing for C4',
  $q$SELECT pg_temp.fromr(gen_random_uuid(), gen_random_uuid(), pg_temp.k('04'), '00000000-0000-4000-8000-0000000a24c4', 50)$q$,
  '23514', 'the receipt holds');
SELECT pg_temp.unpost(pg_temp.k('14'), pg_temp.k('84'), DATE '2026-03-05');
-- r2 (Codex B3, Opus B1, B2): a reversal alone gives nothing back; the
-- misposting return does, from its own date.
SELECT pg_temp.ok('P9b a reversal alone gives nothing back: R4 still holds 0',
  pg_temp.held(pg_temp.k('04')) = 0);
SELECT pg_temp.refuses_at('P9b2 a misposting return is dated on or after the reversal (03-05; r6: the tree-date rule, which covers it)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('04'), pg_temp.k('14'), 50, DATE '2026-03-04')$q$,
  '23514', 'the last row under its posting entry');
SELECT pg_temp.refuses_at('P9b3 it gives back no more than what was reversed as misposted (here the whole 50)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('04'), pg_temp.k('14'), 50.01, DATE '2026-03-05')$q$,
  '23514', 'exactly what payment');
SELECT pg_temp.refuses_at('P9b3b nor less: a short return could never be topped up, and the rest would be held nowhere (r7, Opus r6 S1)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('04'), pg_temp.k('14'), 49.99, DATE '2026-03-05')$q$,
  '23514', 'reversed as misposted (50.00 of its 50.00');
SELECT pg_temp.refuses_at('P9b4 it names a payment of the same receipt (C1''s P11 is R1''s)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('04'), pg_temp.k('11'), 1, DATE '2026-03-05')$q$,
  '23514', 'names a payment made from receipt');
SELECT pg_temp.refuses_at('P9b5 and a reversed one (P13 is posted)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('02'), pg_temp.k('13'), 1, DATE '2026-03-05')$q$,
  '23514', 'only what was reversed as posted to the wrong customer');
SELECT pg_temp.admits('P9b6 C3''s 50 goes back to R4 as misposted, on 03-05',
  $q$SELECT pg_temp.mret(pg_temp.k('25'), pg_temp.k('04'), pg_temp.k('14'), 50, DATE '2026-03-05')$q$);
SELECT pg_temp.ok('P9b7 R4 holds 50 from 03-05, and 0 on 03-04 (the money was on C3''s ledger then)',
  pg_temp.held(pg_temp.k('04')) = 50
  AND (SELECT held = 0 FROM public.suspense_receipt_position_as_of(pg_temp.k('04'), DATE '2026-03-04', clock_timestamp())));
SELECT pg_temp.refuses_at('P9b8 once per payment',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('04'), pg_temp.k('14'), 1, DATE '2026-03-06')$q$,
  '23505', 'suspense_receipt_dispositions_one_return_per_payment');
SELECT pg_temp.refuses_at('P9b9 and the payment takes no bank return code afterwards',
  $q$UPDATE public.payments SET return_code = 'R01' WHERE id = pg_temp.k('14')$q$,
  '23514', 'it takes none afterwards');
SELECT pg_temp.refuses_at('P9b10 a misposting return is never undone',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('04'), 'undo', -1, DATE '2026-03-06', pg_temp.k('25'))$q$,
  '23514', 'an undo names');
SELECT pg_temp.refuses_at('P9c2 the money is not re-posted on a date before it came back (03-04)',
  $q$SELECT pg_temp.fromr(gen_random_uuid(), gen_random_uuid(), pg_temp.k('04'), '00000000-0000-4000-8000-0000000a24c4', 50, true, NULL, DATE '2026-03-04')$q$,
  '23514', 'the receipt holds');
SELECT pg_temp.admits('P9c and the operator posts it to C4, on 03-05',
  $q$SELECT pg_temp.fromr(pg_temp.k('15'), pg_temp.k('85'), pg_temp.k('04'), '00000000-0000-4000-8000-0000000a24c4', 50, true, NULL, DATE '2026-03-05')$q$);
SELECT pg_temp.ok('P9d R4 holds 0; C4 received 50, C3 nothing',
  pg_temp.held(pg_temp.k('04')) = 0
  AND (SELECT received = 50 FROM public.payment_position_as_of(pg_temp.k('15'), DATE '2026-12-31', clock_timestamp()))
  AND (SELECT received = 0 FROM public.payment_position_as_of(pg_temp.k('14'), DATE '2026-12-31', clock_timestamp())));
-- P9e (the receipt as known before the misposting return) needs two transactions: races/suspense-24.sh SU6.
-- C4's payment bounces: the bank took the money back; R4 does not get it.
SELECT pg_temp.admits('P10a a payment the bank took back in full ends nsf (its share is 0)', $q$SELECT pg_temp.bounce(pg_temp.k('15'), pg_temp.k('85'), DATE '2026-03-09')$q$);
SELECT pg_temp.ok('P10 an NSF payment keeps its share counted: R4 still holds 0',
  pg_temp.held(pg_temp.k('04')) = 0);
SELECT pg_temp.refuses_at('P10b so nothing more can be made from it',
  $q$SELECT pg_temp.fromr(gen_random_uuid(), gen_random_uuid(), pg_temp.k('04'), '00000000-0000-4000-8000-0000000a24c4', 0.01)$q$,
  '23514', 'the receipt holds');
-- r2 (Codex B3, Opus B1): R9 (09), 100 on 03-10, all to C1 (P19); the bank
-- takes it back, recorded as reversed with R10. The money is gone.
SELECT pg_temp.rcpt(pg_temp.k('09'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.k('19'), pg_temp.k('89'), pg_temp.k('09'), :c1, 100);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('8a'), pg_temp.t1(), :c1, DATE '2026-03-12', 'adjustment', 'ACH return', 100, 'payment', pg_temp.k('19'), pg_temp.k('89'), 'ACH return R10');
SELECT pg_temp.admits('P12a a bank''s take-back of the whole may be recorded as reversed with its code (r10)',
  $q$UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'ACH return', return_code = 'R10', status_cause_id = pg_temp.k('8a')
 WHERE id = pg_temp.k('19')$q$);
SELECT pg_temp.ok('P12 a bank''s take-back recorded as reversed (R10) gives nothing back: R9 holds 0',
  pg_temp.held(pg_temp.k('09')) = 0);
SELECT pg_temp.refuses_at('P12b no misposting return for it',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('09'), pg_temp.k('19'), 100, DATE '2026-03-12')$q$,
  '23514', 'a bank''s take-back keeps it spent');
SELECT pg_temp.refuses_at('P12c so the 100 cannot go to another customer',
  $q$SELECT pg_temp.fromr(gen_random_uuid(), gen_random_uuid(), pg_temp.k('09'), '00000000-0000-4000-8000-0000000a24c2', 100, true, NULL, DATE '2026-03-13')$q$,
  '23514', 'the receipt holds');
SELECT pg_temp.refuses_at('P12d nor back to the sender',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('09'), 'returned_to_sender', 100, DATE '2026-03-13')$q$,
  '23514', 'the receipt holds');
-- r3 (Codex r2 probe 01): R11 (0c), 100 to C1 (P1a); the bank takes back 40
-- (nsf row), the other 60 is reversed as misposted. Only 60 comes back.
SELECT pg_temp.rcpt(pg_temp.k('0c'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.k('1a'), pg_temp.k('8b'), pg_temp.k('0c'), :c1, 100);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id)
VALUES (pg_temp.k('8c'), pg_temp.t1(), :c1, DATE '2026-03-11', 'nsf', 'bank took back 40', 40, 'payment', pg_temp.k('1a'), pg_temp.k('8b'));
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('8d'), pg_temp.t1(), :c1, DATE '2026-03-12', 'adjustment', 'remaining 60 misposted', 60, 'payment', pg_temp.k('1a'), pg_temp.k('8b'), 'remaining 60 misposted');
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'remaining 60 misposted', status_cause_id = pg_temp.k('8d')
 WHERE id = pg_temp.k('1a');
SELECT pg_temp.refuses_at('P13 a misposting return gives back only what was reversed as misposted (60 of 100; the bank took 40)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('0c'), pg_temp.k('1a'), 100, DATE '2026-03-12')$q$,
  '23514', 'reversed as misposted (60.00 of its 100.00');
SELECT pg_temp.admits('P13b the 60 comes back',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('0c'), pg_temp.k('1a'), 60, DATE '2026-03-12')$q$);
SELECT pg_temp.ok('P13c R11 holds 60', pg_temp.held(pg_temp.k('0c')) = 60);
-- r4 (Opus r3 B1, Fable r3 B1): the misposted share nets each reversal's own
-- tree. R16 (10): 100 to C1 (P1c); a reversal +100 (f0), its own reversal
-- -100 (f1), a second reversal +100 (f2): 100 reversed as misposted, not 200.
SELECT pg_temp.rcpt(pg_temp.k('10'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.k('1c'), pg_temp.k('f3'), pg_temp.k('10'), :c1, 100);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('f0'), pg_temp.t1(), :c1, DATE '2026-03-11', 'adjustment', 'misposted', 100, 'payment', pg_temp.k('1c'), pg_temp.k('f3'), 'misposted');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('f1'), pg_temp.t1(), :c1, DATE '2026-03-12', 'adjustment', 'reversal entered in error', -100, 'payment', pg_temp.k('1c'), pg_temp.k('f0'), 'reversal entered in error');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('f2'), pg_temp.t1(), :c1, DATE '2026-03-13', 'adjustment', 'misposted after all', 100, 'payment', pg_temp.k('1c'), pg_temp.k('f3'), 'misposted after all');
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'misposted', status_cause_id = pg_temp.k('f2') WHERE id = pg_temp.k('1c');
SELECT pg_temp.refuses_at('P14a a reversal entered, undone and entered again gives back 100, not 200 (Opus r3 B1, Fable r3 B1)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('10'), pg_temp.k('1c'), 100.01, DATE '2026-03-13')$q$,
  '23514', 'exactly what payment');
SELECT pg_temp.admits('P14a2 100 comes back',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('10'), pg_temp.k('1c'), 100, DATE '2026-03-13')$q$);
-- R17 (11): 100 to C1 (P1d); a reversal +100 (f4) undone (f5), then the
-- bank takes all 100 back (96, nsf): nothing was misposted.
SELECT pg_temp.rcpt(pg_temp.k('11'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.k('1d'), pg_temp.k('f7'), pg_temp.k('11'), :c1, 100);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('f4'), pg_temp.t1(), :c1, DATE '2026-03-11', 'adjustment', 'misposted', 100, 'payment', pg_temp.k('1d'), pg_temp.k('f7'), 'misposted');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('f5'), pg_temp.t1(), :c1, DATE '2026-03-12', 'adjustment', 'reversal entered in error', -100, 'payment', pg_temp.k('1d'), pg_temp.k('f4'), 'reversal entered in error');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id)
VALUES (pg_temp.k('f6'), pg_temp.t1(), :c1, DATE '2026-03-13', 'nsf', 'returned', 100, 'payment', pg_temp.k('1d'), pg_temp.k('f7'));
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'bank return entered as a reversal', status_cause_id = pg_temp.k('f4') WHERE id = pg_temp.k('1d');
SELECT pg_temp.refuses_at('P14b a reversal undone, then the bank''s take-back: nothing comes back, not 100 (Opus r3 B1; r8: the amount the old rule gave, as a return must now be exact)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('11'), pg_temp.k('1d'), 100, DATE '2026-03-13')$q$,
  '23514', 'reversed as misposted (0 of its 100.00');
-- r5 (Fable r4 B1): R18 (13), 100 to C1 (P1e); a reversal +100 (f8), its
-- undo -100 (f9), and the bank's take-back filed under the undo (fa, nsf).
SELECT pg_temp.rcpt(pg_temp.k('13'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.k('1e'), pg_temp.k('fb'), pg_temp.k('13'), :c1, 100);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('f8'), pg_temp.t1(), :c1, DATE '2026-03-11', 'adjustment', 'misposted', 100, 'payment', pg_temp.k('1e'), pg_temp.k('fb'), 'misposted');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('f9'), pg_temp.t1(), :c1, DATE '2026-03-12', 'adjustment', 'entered in error', -100, 'payment', pg_temp.k('1e'), pg_temp.k('f8'), 'entered in error');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id)
VALUES (pg_temp.k('fa'), pg_temp.t1(), :c1, DATE '2026-03-13', 'nsf', 'returned', 100, 'payment', pg_temp.k('1e'), pg_temp.k('f9'));
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'misposted', status_cause_id = pg_temp.k('f8') WHERE id = pg_temp.k('1e');
SELECT pg_temp.refuses_at('P14c the bank''s take-back filed under the undo of a reversal still stays spent: not 100 (Fable r4 B1; r8: the old rule''s amount)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('13'), pg_temp.k('1e'), 100, DATE '2026-03-13')$q$,
  '23514', 'reversed as misposted (0 of its 100.00');
-- R19 (14), 100 to C1 (P1f): the bank's take-back (fc, nsf) undone (fd),
-- then a reversal as misposted (fe): 100 comes back.
SELECT pg_temp.rcpt(pg_temp.k('14'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.k('1f'), pg_temp.k('ff'), pg_temp.k('14'), :c1, 100);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id)
VALUES (pg_temp.k('fc'), pg_temp.t1(), :c1, DATE '2026-03-11', 'nsf', 'returned', 100, 'payment', pg_temp.k('1f'), pg_temp.k('ff'));
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('fd'), pg_temp.t1(), :c1, DATE '2026-03-12', 'adjustment', 'the bank paid after all', -100, 'payment', pg_temp.k('1f'), pg_temp.k('fc'), 'the bank paid after all');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('fe'), pg_temp.t1(), :c1, DATE '2026-03-13', 'adjustment', 'misposted', 100, 'payment', pg_temp.k('1f'), pg_temp.k('ff'), 'misposted');
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'misposted', status_cause_id = pg_temp.k('fe') WHERE id = pg_temp.k('1f');
SELECT pg_temp.admits('P14d a bank''s take-back undone, then a reversal as misposted: the 100 comes back',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('14'), pg_temp.k('1f'), 100, DATE '2026-03-13')$q$);
-- r6 (Opus r5 B1): a row typed nsf that gives money back undoes a reversal and
-- is counted. R21 (16), 100 to C1 (P d1): the bank takes 50 (d3); a reversal
-- +50 (d4) undone by a row typed nsf -50 (d5), then entered again (d6).
SELECT pg_temp.rcpt(pg_temp.k('16'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.k('d1'), pg_temp.k('d2'), pg_temp.k('16'), :c1, 100);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('d3'), pg_temp.t1(), :c1, DATE '2026-03-11', 'nsf', 'bank took back 50', 50, 'payment', pg_temp.k('d1'), pg_temp.k('d2'), NULL);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('d4'), pg_temp.t1(), :c1, DATE '2026-03-12', 'adjustment', 'misposted', 50, 'payment', pg_temp.k('d1'), pg_temp.k('d2'), 'misposted');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('d5'), pg_temp.t1(), :c1, DATE '2026-03-13', 'nsf', 'reversal entered in error', -50, 'payment', pg_temp.k('d1'), pg_temp.k('d4'), NULL);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('d6'), pg_temp.t1(), :c1, DATE '2026-03-14', 'adjustment', 'misposted again', 50, 'payment', pg_temp.k('d1'), pg_temp.k('d2'), 'misposted again');
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'misposted', status_cause_id = pg_temp.k('d6') WHERE id = pg_temp.k('d1');
SELECT pg_temp.refuses_at('P14e an undo typed nsf is counted: 50 comes back, not 100 (Opus r5 B1)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('16'), pg_temp.k('d1'), 100, DATE '2026-03-14')$q$,
  '23514', 'reversed as misposted (50.00 of its 100.00');
SELECT pg_temp.admits('P14e2 the 50 comes back',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('16'), pg_temp.k('d1'), 50, DATE '2026-03-14')$q$);
-- R22 (17), 100 to C1 (P d7; Opus r4 Q4): nsf +40 (d9) and its undo -40 (da);
-- nsf +30 (db); a reversal +70 (dc) with a row typed nsf -20 under it (dd); a
-- reversal +20 (de). Misposted: 70 + 20 - 20 = 70.
SELECT pg_temp.rcpt(pg_temp.k('17'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.k('d7'), pg_temp.k('d8'), pg_temp.k('17'), :c1, 100);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('d9'), pg_temp.t1(), :c1, DATE '2026-03-11', 'nsf', 'bank took back 40', 40, 'payment', pg_temp.k('d7'), pg_temp.k('d8'), NULL);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('da'), pg_temp.t1(), :c1, DATE '2026-03-12', 'adjustment', 'the bank paid 40 after all', -40, 'payment', pg_temp.k('d7'), pg_temp.k('d9'), 'the bank paid 40 after all');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('db'), pg_temp.t1(), :c1, DATE '2026-03-13', 'nsf', 'bank took back 30', 30, 'payment', pg_temp.k('d7'), pg_temp.k('d8'), NULL);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('dc'), pg_temp.t1(), :c1, DATE '2026-03-14', 'adjustment', 'misposted', 70, 'payment', pg_temp.k('d7'), pg_temp.k('d8'), 'misposted');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('dd'), pg_temp.t1(), :c1, DATE '2026-03-15', 'nsf', 'part entered in error', -20, 'payment', pg_temp.k('d7'), pg_temp.k('dc'), NULL);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('de'), pg_temp.t1(), :c1, DATE '2026-03-16', 'adjustment', 'misposted', 20, 'payment', pg_temp.k('d7'), pg_temp.k('d8'), 'misposted');
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'misposted', status_cause_id = pg_temp.k('de') WHERE id = pg_temp.k('d7');
SELECT pg_temp.refuses_at('P14f a mixed tree: 70 comes back, not 90 (Opus r4 Q4)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('17'), pg_temp.k('d7'), 90, DATE '2026-03-16')$q$,
  '23514', 'reversed as misposted (70.00 of its 100.00');
SELECT pg_temp.admits('P14f2 the 70 comes back',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('17'), pg_temp.k('d7'), 70, DATE '2026-03-16')$q$);
-- r6 (Fable r5 S2, probe FA): R23 (18), 100 to C1 (P b3): a reversal +100
-- (b5), a row typed nsf -100 under it (b6), a second reversal +100 (b7). The
-- undo is counted, so 100 comes back, not 200.
SELECT pg_temp.rcpt(pg_temp.k('18'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.k('b3'), pg_temp.k('b4'), pg_temp.k('18'), :c1, 100);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('b5'), pg_temp.t1(), :c1, DATE '2026-03-11', 'adjustment', 'misposted', 100, 'payment', pg_temp.k('b3'), pg_temp.k('b4'), 'misposted');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('b6'), pg_temp.t1(), :c1, DATE '2026-03-12', 'nsf', 'reversal entered in error', -100, 'payment', pg_temp.k('b3'), pg_temp.k('b5'), NULL);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('b7'), pg_temp.t1(), :c1, DATE '2026-03-13', 'adjustment', 'misposted again', 100, 'payment', pg_temp.k('b3'), pg_temp.k('b4'), 'misposted again');
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'misposted', status_cause_id = pg_temp.k('b5') WHERE id = pg_temp.k('b3');
SELECT pg_temp.refuses_at('P14g a reversal, its undo typed nsf, and a second reversal: 100 comes back, not 200 (Fable r5 S2)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('18'), pg_temp.k('b3'), 100.01, DATE '2026-03-13')$q$,
  '23514', 'exactly what payment');
-- r5 (Opus r4 S1): R20 (15) on 03-10; its payment (P20) dated 03-15 but posted
-- on 03-10, reversed on 03-11. A return dated before the payment is refused.
SELECT pg_temp.rcpt(pg_temp.k('15'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.k('20'), NULL, pg_temp.k('15'), :c1, 100, false, NULL, DATE '2026-03-15');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
VALUES (pg_temp.k('e0'), pg_temp.t1(), :c1, DATE '2026-03-10', 'payment', 'posted', -100, 'payment', pg_temp.k('20'));
UPDATE public.payments SET status = 'posted', status_cause_id = pg_temp.k('e0') WHERE id = pg_temp.k('20');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('ef'), pg_temp.t1(), :c1, DATE '2026-03-11', 'adjustment', 'misposted', 100, 'payment', pg_temp.k('20'), pg_temp.k('e0'), 'misposted');
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'misposted', status_cause_id = pg_temp.k('ef') WHERE id = pg_temp.k('20');
SELECT pg_temp.refuses_at('P9b11 a misposting return is dated on or after the payment''s own date (Opus r4 S1)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('15'), pg_temp.k('20'), 100, DATE '2026-03-11')$q$,
  '23514', 'on or after the payment');
SELECT pg_temp.admits('P9b12 dated on the payment''s date, admitted',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('15'), pg_temp.k('20'), 100, DATE '2026-03-15')$q$);
-- r6 (Codex r5 B1, probe 01): R24 (7a) on 03-10, 100 to C1 (P 7b, posted 7c):
-- a reversal (7d) on 03-11, its undo (7e) on 03-12, a second reversal (7f)
-- on 03-13; the payment moves to reversed naming the first. A return dated
-- before 03-13 would leave the payment holding the 100 on 03-12 while the
-- receipt held it too.
SELECT pg_temp.rcpt(pg_temp.k('7a'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.k('7b'), pg_temp.k('7c'), pg_temp.k('7a'), :c1, 100);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('7d'), pg_temp.t1(), :c1, DATE '2026-03-11', 'adjustment', 'misposted', 100, 'payment', pg_temp.k('7b'), pg_temp.k('7c'), 'misposted');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('7e'), pg_temp.t1(), :c1, DATE '2026-03-12', 'adjustment', 'undo reversal', -100, 'payment', pg_temp.k('7b'), pg_temp.k('7d'), 'undo reversal');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.k('7f'), pg_temp.t1(), :c1, DATE '2026-03-13', 'adjustment', 'misposted after all', 100, 'payment', pg_temp.k('7b'), pg_temp.k('7c'), 'misposted after all');
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'misposted', status_cause_id = pg_temp.k('7d') WHERE id = pg_temp.k('7b');
SELECT pg_temp.refuses_at('P14h a misposting return dated before the last row under the posting entry (Codex r5 B1)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('7a'), pg_temp.k('7b'), 100, DATE '2026-03-11')$q$,
  '23514', 'the last row under its posting entry');
SELECT pg_temp.refuses_at('P14h2 … the day before it, too',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('7a'), pg_temp.k('7b'), 100, DATE '2026-03-12')$q$,
  '23514', 'the last row under its posting entry');
SELECT pg_temp.admits('P14h3 dated on the last row''s date, admitted',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('7a'), pg_temp.k('7b'), 100, DATE '2026-03-13')$q$);
SELECT pg_temp.ok('P14h4 so on 03-12 the receipt holds nothing and the payment its 100; on 03-13 the receipt holds 100',
  (SELECT held = 0 FROM public.suspense_receipt_position_as_of(pg_temp.k('7a'), DATE '2026-03-12', clock_timestamp()))
  AND (SELECT received = 100 FROM public.payment_position_as_of(pg_temp.k('7b'), DATE '2026-03-12', clock_timestamp()))
  AND (SELECT held = 100 FROM public.suspense_receipt_position_as_of(pg_temp.k('7a'), DATE '2026-03-13', clock_timestamp())));
-- r2 (Codex B1): a receipt's payment keeps the receipt's instrument after insert.
SELECT pg_temp.refuses_at('P5e a receipt''s payment takes no bank name of its own later (R1 has none)',
  $q$UPDATE public.payments SET check_bank_name = 'Different bank' WHERE id = pg_temp.k('11')$q$,
  '23514', 'at insert and after');
SELECT pg_temp.refuses_at('P11 a receipt of another tenant (T2''s operator naming T1''s R1)',
  $q$SELECT set_config('app.user_id', '00000000-0000-4000-8000-0000000a24b2', true);
     INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by)
     VALUES (pg_temp.t2(), 'P24-P11', '00000000-0000-4000-8000-0000000a24c9', DATE '2026-03-02', 1, 'check', 'CHK-a201', pg_temp.k('01'), 'x', '00000000-0000-4000-8000-0000000a24b2')$q$,
  '23503', 'payments_suspense_receipt_fkey');

-- ============================================================== X dispositions
-- R1 holds 40. 25 goes back to the sender on 04-01.
SELECT pg_temp.admits('X1 25 of R1 goes back to whoever sent it (CI-053)',
  $q$SELECT pg_temp.disp(pg_temp.k('21'), pg_temp.k('01'), 'returned_to_sender', 25, DATE '2026-04-01')$q$);
SELECT pg_temp.ok('X1b R1 holds 15', pg_temp.held(pg_temp.k('01')) = 15);
SELECT pg_temp.ok('X1c as of 03-31 R1 held 40 (a disposition counts from its date)',
  (SELECT held = 40 FROM public.suspense_receipt_position_as_of(pg_temp.k('01'), DATE '2026-03-31', clock_timestamp())));
SELECT pg_temp.refuses_at('X2 15.01 more is past what R1 holds',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('01'), 'escheated', 15.01, DATE '2026-09-01')$q$,
  '23514', 'the receipt holds');
SELECT pg_temp.refuses_at('X3 a return names its outgoing instrument',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('01'), 'returned_to_sender', 1, DATE '2026-04-02', 'x', pg_temp.op())$q$,
  '23514', 'suspense_receipt_dispositions_kind_check');
SELECT pg_temp.refuses_at('X3b an escheat names the state and the report',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, jurisdiction, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('01'), 'escheated', 1, DATE '2026-04-02', 'TX', 'x', pg_temp.op())$q$,
  '23514', 'suspense_receipt_dispositions_kind_check');
SELECT pg_temp.refuses_at('X3c a bank return''s code is an R-code',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, return_code, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('01'), 'bank_returned', 1, DATE '2026-04-02', 'NSF', 'x', pg_temp.op())$q$,
  '23514', 'suspense_receipt_dispositions_kind_check');
SELECT pg_temp.refuses_at('X3d every disposition says why',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, return_code, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('01'), 'bank_returned', 1, DATE '2026-04-02', 'R01', pg_temp.op())$q$,
  '23514', 'suspense_receipt_dispositions_reason_check');
SELECT pg_temp.refuses_at('X4 a disposition before the money came',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('01'), 'bank_returned', 1, DATE '2026-03-01')$q$,
  '23514', 'on or after the receipt');
SELECT pg_temp.refuses_at('X4b nor after today (UTC+14)',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('01'), 'bank_returned', 1, (now() AT TIME ZONE 'Etc/GMT-14')::date + 1)$q$,
  '23514', 'no later than today');
SELECT pg_temp.refuses_at('X5b a disposition of NaN',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('01'), 'bank_returned', 'NaN', DATE '2026-04-02')$q$,
  '23514', 'suspense_receipt_dispositions_undo_check');
SELECT pg_temp.refuses_at('X5 a non-undo moves money out (a positive amount)',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('01'), 'bank_returned', -1, DATE '2026-04-02')$q$,
  '23514', 'suspense_receipt_dispositions_undo_check');
-- The refund check comes back uncashed on 04-20: the return is undone.
SELECT pg_temp.refuses_at('X6 an undo is dated on or after what it undoes',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('01'), 'undo', -25, DATE '2026-03-31', pg_temp.k('21'))$q$,
  '23514', 'an undo is dated on or after');
SELECT pg_temp.refuses_at('X6b an undo takes back at most what it undoes',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('01'), 'undo', -25.01, DATE '2026-04-20', pg_temp.k('21'))$q$,
  '23514', 'undos would come to');
SELECT pg_temp.refuses_at('X6c an undo names a disposition of the same receipt',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('04'), 'undo', -1, DATE '2026-04-20', pg_temp.k('21'))$q$,
  '23503', 'suspense_receipt_dispositions_undoes_fkey');
SELECT pg_temp.refuses_at('X6d an undo names what it undoes',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('01'), 'undo', -1, DATE '2026-04-20', 'x', pg_temp.op())$q$,
  '23514', 'suspense_receipt_dispositions_undo_check');
SELECT pg_temp.admits('X6e the return is undone on 04-20',
  $q$SELECT pg_temp.disp(pg_temp.k('22'), pg_temp.k('01'), 'undo', -25, DATE '2026-04-20', pg_temp.k('21'))$q$);
SELECT pg_temp.ok('X6f R1 holds 40 again from 04-20; on 04-19 it held 15',
  pg_temp.held(pg_temp.k('01')) = 40
  AND (SELECT held = 15 FROM public.suspense_receipt_position_as_of(pg_temp.k('01'), DATE '2026-04-19', clock_timestamp())));
SELECT pg_temp.refuses_at('X6g an undo is never undone',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('01'), 'undo', -1, DATE '2026-04-21', pg_temp.k('22'))$q$,
  '23514', 'an undo names');
-- The cap reads the worst day: 40 went out from 04-01 to 04-20 as 25, and
-- the 40 now held may not be spent as if the 25 had never left.
SELECT pg_temp.refuses_at('X7 a payment of 40 counts from 03-02, when 25 was also out on 04-01 (40 + 25 > 50 held then)',
  $q$SELECT pg_temp.fromr(gen_random_uuid(), gen_random_uuid(), pg_temp.k('01'), '00000000-0000-4000-8000-0000000a24c2', 40)$q$,
  '23514', 'the receipt holds');
SELECT pg_temp.admits('X7b 15 is what R1 held on its worst day: 15 to C2',
  $q$SELECT pg_temp.fromr(pg_temp.k('16'), pg_temp.k('86'), pg_temp.k('01'), '00000000-0000-4000-8000-0000000a24c2', 15)$q$);
SELECT pg_temp.admits('X8 the 25 left is reported as unclaimed property (Texas, owner unknown)',
  $q$SELECT pg_temp.disp(pg_temp.k('23'), pg_temp.k('01'), 'escheated', 25, DATE '2026-09-01')$q$);
SELECT pg_temp.ok('X8b R1 holds 0: 60 + 15 to payments, 25 escheated',
  (SELECT held = 0 AND to_payments = 75 AND disposed = 25 FROM public.suspense_receipt_position_as_of(pg_temp.k('01'), DATE '2026-12-31', clock_timestamp())));
SELECT pg_temp.refuses_at('X9 dispositions are never edited',
  $q$UPDATE public.suspense_receipt_dispositions SET amount = 1 WHERE id = pg_temp.k('23')$q$,
  '42501', 'suspense_receipt_dispositions');
-- R5 (05), 30: the check bounces while still in suspense.
SELECT pg_temp.rcpt(pg_temp.k('05'), 30, DATE '2026-03-04');
SELECT pg_temp.admits('X10 the bank takes back R5''s 30',
  $q$SELECT pg_temp.disp(pg_temp.k('24'), pg_temp.k('05'), 'bank_returned', 30, DATE '2026-03-06')$q$);
SELECT pg_temp.ok('X10b R5 holds 0', pg_temp.held(pg_temp.k('05')) = 0);

-- ============================================================== A agencies and agreements
SELECT pg_temp.admits('A1 an agency (the local CEAP provider)',
  $q$INSERT INTO public.assistance_agencies (id, tenant_id, name, program_kind, recorded_by)
     VALUES (pg_temp.k('41'), pg_temp.t1(), 'Brazos Valley Community Action', 'liheap_ceap', pg_temp.op()),
            (pg_temp.k('42'), pg_temp.t1(), 'St. Vincent de Paul', 'charity', pg_temp.op())$q$);
SELECT pg_temp.refuses_at('A1b an agency''s name is used once per tenant',
  $q$INSERT INTO public.assistance_agencies (tenant_id, name, program_kind, recorded_by)
     VALUES (pg_temp.t1(), 'St. Vincent de Paul', 'charity', pg_temp.op())$q$,
  '23505', 'assistance_agencies_tenant_name_key');
SELECT pg_temp.refuses_at('A1c the program kinds are a fixed list',
  $q$INSERT INTO public.assistance_agencies (tenant_id, name, program_kind, recorded_by)
     VALUES (pg_temp.t1(), 'Uncle Bob', 'relative', pg_temp.op())$q$,
  '23514', 'assistance_agencies_program_kind_check');
SELECT pg_temp.admits('A2 the CEAP agreement from 2026-01-01: 45 days to pay a pledge, 5 business days of eligibility hold (VA-26)',
  $q$INSERT INTO public.assistance_agency_agreements (id, tenant_id, agency_id, effective_from, pledge_payment_days, eligibility_hold_business_days, source_reference, recorded_by)
     VALUES (pg_temp.k('43'), pg_temp.t1(), pg_temp.k('41'), DATE '2026-01-01', 45, 5, 'TDHCA CEAP vendor agreement, revised Aug 2025', pg_temp.op())$q$);
SELECT pg_temp.admits('A2b a new agreement from 2026-09-01: 30 days',
  $q$INSERT INTO public.assistance_agency_agreements (id, tenant_id, agency_id, effective_from, pledge_payment_days, eligibility_hold_business_days, source_reference, recorded_by)
     VALUES (pg_temp.k('44'), pg_temp.t1(), pg_temp.k('41'), DATE '2026-09-01', 30, 5, 'TDHCA CEAP vendor agreement, revised Aug 2026', pg_temp.op())$q$);
SELECT pg_temp.refuses_at('A3 two agreements from one date',
  $q$INSERT INTO public.assistance_agency_agreements (tenant_id, agency_id, effective_from, pledge_payment_days, eligibility_hold_business_days, source_reference, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('41'), DATE '2026-09-01', 60, 5, 'x', pg_temp.op())$q$,
  '23505', 'assistance_agency_agreements_one_per_date');
SELECT pg_temp.refuses_at('A3b a window of no days',
  $q$INSERT INTO public.assistance_agency_agreements (tenant_id, agency_id, effective_from, pledge_payment_days, eligibility_hold_business_days, source_reference, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('42'), DATE '2026-01-01', 0, 0, 'x', pg_temp.op())$q$,
  '23514', 'assistance_agency_agreements_days_check');
SELECT pg_temp.refuses_at('A3c an agreement names its source',
  $q$INSERT INTO public.assistance_agency_agreements (tenant_id, agency_id, effective_from, pledge_payment_days, eligibility_hold_business_days, source_reference, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('42'), DATE '2026-01-01', 30, 0, E'\t', pg_temp.op())$q$,
  '23514', 'assistance_agency_agreements_source_check');
SELECT pg_temp.refuses_at('A4 an agreement''s terms are never edited',
  $q$UPDATE public.assistance_agency_agreements SET pledge_payment_days = 60 WHERE id = pg_temp.k('43')$q$,
  '42501', 'assistance_agency_agreements');
SELECT pg_temp.admits('A4b an agreement entered in error is withdrawn (reason, user), not edited',
  $q$INSERT INTO public.assistance_agency_agreements (id, tenant_id, agency_id, effective_from, pledge_payment_days, eligibility_hold_business_days, source_reference, recorded_by)
     VALUES (pg_temp.k('45'), pg_temp.t1(), pg_temp.k('41'), DATE '2026-06-01', 99, 5, 'typo', pg_temp.op());
     UPDATE public.assistance_agency_agreements SET withdrawn_by = pg_temp.op(), withdrawn_reason = 'entered in error' WHERE id = pg_temp.k('45')$q$);
SELECT pg_temp.ok('A4c it is stamped withdrawn, and a pledge of 06-05 takes the 01-01 agreement (45 days) instead',
  (SELECT withdrawn_at = now() FROM public.assistance_agency_agreements WHERE id = pg_temp.k('45'))
  AND public.assistance_agreement_in_force(pg_temp.k('41'), DATE '2026-06-05') = pg_temp.k('43'));
SELECT pg_temp.refuses_at('A4d a withdrawal is not undone',
  $q$UPDATE public.assistance_agency_agreements SET withdrawn_by = NULL, withdrawn_reason = NULL WHERE id = pg_temp.k('45')$q$,
  '23001', 'only its withdrawal');
SELECT pg_temp.refuses_at('A5 an agency is never deleted',
  $q$DELETE FROM public.assistance_agencies WHERE id = pg_temp.k('42')$q$,
  '42501', 'assistance_agencies');
SELECT pg_temp.refuses_at('A5b an agency''s name is not edited (retire it and record a new one)',
  $q$UPDATE public.assistance_agencies SET name = 'SVdP' WHERE id = pg_temp.k('42')$q$,
  '42501', 'assistance_agencies');

-- R8 (08): CEAP's batch check, 45, came with no account it could be matched to.
SELECT pg_temp.rcpt(pg_temp.k('08'), 45, DATE '2026-03-21', 'CHK-CEAP-1', pg_temp.k('41'));
SELECT pg_temp.refuses_at('A6 a receipt from an agency becomes the agency''s payment, not the customer''s',
  $q$SELECT pg_temp.fromr(gen_random_uuid(), gen_random_uuid(), pg_temp.k('08'), '00000000-0000-4000-8000-0000000a24c4', 45)$q$,
  '23514', 'the receipt''s agency');
SELECT pg_temp.refuses_at('A6b nor another agency''s',
  $q$SELECT pg_temp.fromr(gen_random_uuid(), gen_random_uuid(), pg_temp.k('08'), '00000000-0000-4000-8000-0000000a24c4', 45, true, pg_temp.k('42'))$q$,
  '23514', 'the receipt''s agency');
SELECT pg_temp.admits('A6c CEAP''s 45 to C4, as CEAP''s payment',
  $q$SELECT pg_temp.fromr(pg_temp.k('18'), pg_temp.k('88'), pg_temp.k('08'), '00000000-0000-4000-8000-0000000a24c4', 45, true, pg_temp.k('41'))$q$);

-- ============================================================== L pledges
-- PL1 (51): CEAP pledges 200 for C1 on 2026-03-10 (agreement 43: pay by 04-24).
SELECT pg_temp.admits('L1 a written pledge of 200 for C1',
  $q$SELECT pg_temp.pledge(pg_temp.k('51'), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('41'), 200, DATE '2026-03-10')$q$);
SELECT pg_temp.ok('L1b the database chose the agreement in force on the pledge date, and pay_by = 03-10 + 45 = 04-24',
  (SELECT agreement_id = pg_temp.k('43') AND pay_by = DATE '2026-04-24' AND created_at = now() FROM public.agency_pledges WHERE id = pg_temp.k('51')));
SELECT pg_temp.ok('L1c on 04-01 it reads open, nothing paid, 200 outstanding', pg_temp.pst(pg_temp.k('51'), DATE '2026-04-01') = 'open/0.00/200.00');
SELECT pg_temp.ok('L1d on 04-24 it is open; on 04-25 overdue (fail loud: CI-056)',
  pg_temp.pst(pg_temp.k('51'), DATE '2026-04-24') = 'open/0.00/200.00'
  AND pg_temp.pst(pg_temp.k('51'), DATE '2026-04-25') = 'overdue/0.00/200.00');
SELECT pg_temp.admits('L2 a pledge on 2026-09-05 takes the new agreement: pay by 10-05',
  $q$SELECT pg_temp.pledge(pg_temp.k('52'), '00000000-0000-4000-8000-0000000a24c2', pg_temp.k('41'), 80, DATE '2026-09-05')$q$);
SELECT pg_temp.ok('L2b agreement 44, pay_by 2026-10-05',
  (SELECT agreement_id = pg_temp.k('44') AND pay_by = DATE '2026-10-05' FROM public.agency_pledges WHERE id = pg_temp.k('52')));
SELECT pg_temp.refuses_at('L3 the app does not choose the pay-by date',
  $q$INSERT INTO public.agency_pledges (tenant_id, customer_id, agency_id, amount, pledged_on, received_on, pay_by, form, recorded_by)
     VALUES (pg_temp.t1(), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('41'), 10, DATE '2026-03-10', DATE '2026-03-10', DATE '2027-01-01', 'written', pg_temp.op())$q$,
  '23514', 'written by the database');
SELECT pg_temp.refuses_at('L3b nor the agreement',
  $q$INSERT INTO public.agency_pledges (tenant_id, customer_id, agency_id, amount, pledged_on, received_on, agreement_id, form, recorded_by)
     VALUES (pg_temp.t1(), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('41'), 10, DATE '2026-03-10', DATE '2026-03-10', pg_temp.k('44'), 'written', pg_temp.op())$q$,
  '23514', 'written by the database');
-- PL3 (53): the charity (no agreement on file) pledges 50 for C1.
SELECT pg_temp.admits('L4 a pledge with no agreement on file is still recorded (fail toward protection)',
  $q$SELECT pg_temp.pledge(pg_temp.k('53'), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('42'), 50, DATE '2026-03-12')$q$);
SELECT pg_temp.ok('L4b it has no agreement and no pay-by, and reads no_agreement',
  (SELECT agreement_id IS NULL AND pay_by IS NULL FROM public.agency_pledges WHERE id = pg_temp.k('53'))
  AND pg_temp.pst(pg_temp.k('53')) = 'no_agreement/0.00/50.00');
SELECT pg_temp.ok('L5 two live pledges for C1 from two agencies coexist (CI-064)',
  (SELECT count(*) = 2 FROM public.agency_pledges WHERE customer_id = :c1));
SELECT pg_temp.refuses_at('L6 a pledge of no money',
  $q$SELECT pg_temp.pledge(gen_random_uuid(), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('41'), 0, DATE '2026-03-10')$q$,
  '23514', 'agency_pledges_amount_check');
SELECT pg_temp.refuses_at('L6e a pledge of NaN',
  $q$SELECT pg_temp.pledge(gen_random_uuid(), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('41'), 'NaN', DATE '2026-03-10')$q$,
  '23514', 'agency_pledges_amount_check');
SELECT pg_temp.refuses_at('L6b a pledge dated after today (UTC+14)',
  $q$SELECT pg_temp.pledge(gen_random_uuid(), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('41'), 10, (now() AT TIME ZONE 'Etc/GMT-14')::date + 1)$q$,
  '23514', 'no later than today');
SELECT pg_temp.refuses_at('L6c the form is written, verbal or portal',
  $q$INSERT INTO public.agency_pledges (tenant_id, customer_id, agency_id, amount, pledged_on, received_on, form, recorded_by)
     VALUES (pg_temp.t1(), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('41'), 10, DATE '2026-03-10', DATE '2026-03-10', 'telepathy', pg_temp.op())$q$,
  '23514', 'agency_pledges_form_check');
SELECT pg_temp.refuses_at('L6d a pledge is never edited',
  $q$UPDATE public.agency_pledges SET amount = 250 WHERE id = pg_temp.k('51')$q$,
  '42501', 'agency_pledges');
-- Agency payments.
SELECT pg_temp.refuses_at('L7 an agency payment names its agency',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, payer_class)
     VALUES (pg_temp.t1(), 'A24-L7', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-03-20', 1, 'check', 'agency')$q$,
  '23514', 'payments_agency_check');
SELECT pg_temp.refuses_at('L7b and a customer''s payment names none',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, payer_class, agency_id)
     VALUES (pg_temp.t1(), 'A24-L7b', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-03-20', 1, 'check', 'customer', pg_temp.k('41'))$q$,
  '23514', 'payments_agency_check');
SELECT pg_temp.refuses_at('L7c a pledge is paid by its own agency (the charity paying CEAP''s pledge)',
  $q$SELECT pg_temp.apay(gen_random_uuid(), gen_random_uuid(), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('42'), pg_temp.k('51'), 1, DATE '2026-03-20')$q$,
  '23514', 'the pledge''s agency and customer');
SELECT pg_temp.refuses_at('L7d for its own customer',
  $q$SELECT pg_temp.apay(gen_random_uuid(), gen_random_uuid(), '00000000-0000-4000-8000-0000000a24c2', pg_temp.k('41'), pg_temp.k('51'), 1, DATE '2026-03-20')$q$,
  '23514', 'the pledge''s agency and customer');
SELECT pg_temp.refuses_at('L7f a payment of NaN never names a pledge (Opus r3 S1)',
  $q$SELECT pg_temp.apay(gen_random_uuid(), gen_random_uuid(), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('41'), pg_temp.k('51'), 'NaN', DATE '2026-03-20', false)$q$,
  '23514', 'payments_agency_pledge_check');
SELECT pg_temp.refuses_at('L7e a deposit never names a pledge',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, payer_class, agency_id, agency_pledge_id, is_deposit)
     VALUES (pg_temp.t1(), 'A24-L7e', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-03-20', 1, 'check', 'agency', pg_temp.k('41'), pg_temp.k('51'), true)$q$,
  '23514', 'payments_agency_pledge_check');
-- CEAP pays 120 of PL1 on 03-25 (A 61); a pending 50 (A 62) does not count yet.
SELECT pg_temp.apay(pg_temp.k('61'), pg_temp.k('91'), :c1, pg_temp.k('41'), pg_temp.k('51'), 120, DATE '2026-03-25');
SELECT pg_temp.apay(pg_temp.k('62'), NULL, :c1, pg_temp.k('41'), pg_temp.k('51'), 50, DATE '2026-03-26', false);
SELECT pg_temp.ok('L8 PL1 reads 120 paid, 80 outstanding: a pending payment has not cleared',
  pg_temp.pst(pg_temp.k('51'), DATE '2026-04-01') = 'open/120.00/80.00');
SELECT pg_temp.ok('L8b on 03-24 nothing was paid (the payment''s date)',
  pg_temp.pst(pg_temp.k('51'), DATE '2026-03-24') = 'open/0.00/200.00');
SELECT pg_temp.refuses_at('L8c a payment''s agency and pledge are written once',
  $q$UPDATE public.payments SET agency_pledge_id = pg_temp.k('53') WHERE id = pg_temp.k('61')$q$,
  '23001', 'written once');
-- The 50 bounces before posting? A pending payment is voided instead.
UPDATE public.payments SET status = 'voided', status_cause_id = NULL WHERE id = pg_temp.k('62');
-- CEAP pays the 80 left on 04-10 (A 63), then bounces it on 04-15.
SELECT pg_temp.apay(pg_temp.k('63'), pg_temp.k('93'), :c1, pg_temp.k('41'), pg_temp.k('51'), 80, DATE '2026-04-10');
SELECT pg_temp.ok('L9 PL1 is paid in full on 04-10',
  pg_temp.pst(pg_temp.k('51'), DATE '2026-04-10') = 'paid/200.00/0.00');
SELECT pg_temp.bounce(pg_temp.k('63'), pg_temp.k('93'), DATE '2026-04-15');
SELECT pg_temp.ok('L9b after the bounce it is open again from 04-15 (the bank took the 80 back), overdue after 04-24',
  pg_temp.pst(pg_temp.k('51'), DATE '2026-04-16') = 'open/120.00/80.00'
  AND pg_temp.pst(pg_temp.k('51'), DATE '2026-04-25') = 'overdue/120.00/80.00');
-- PL6 (56): CEAP pledges 25 for C2 today (UTC): its pay-by is 30 days on.
INSERT INTO public.agency_pledges (id, tenant_id, customer_id, agency_id, amount, pledged_on, received_on, form, recorded_by)
VALUES (pg_temp.k('56'), pg_temp.t1(), :c2, pg_temp.k('41'), 25, (now() AT TIME ZONE 'UTC')::date, (now() AT TIME ZONE 'UTC')::date, 'portal', pg_temp.op());
-- PL7 (57): pledged 30 days before today at UTC-12, so its pay-by is that
-- day: dated after it at UTC+14, a lapse is still refused until the day has
-- ended everywhere.
INSERT INTO public.agency_pledges (id, tenant_id, customer_id, agency_id, amount, pledged_on, received_on, form, recorded_by)
VALUES (pg_temp.k('57'), pg_temp.t1(), :c4, pg_temp.k('41'), 15, public.suspense_today_earliest() - 30, public.suspense_today_earliest() - 30, 'written', pg_temp.op());
SELECT pg_temp.ok('L10 (PL7''s pay-by is today at UTC-12)',
  (SELECT pay_by = public.suspense_today_earliest() FROM public.agency_pledges WHERE id = pg_temp.k('57')));
SELECT pg_temp.refuses_at('L10a a lapse is recorded only once pay_by has passed everywhere',
  $q$INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, event_on, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('57'), 'lapsed', public.suspense_today_latest(), 'not paid', pg_temp.op())$q$,
  '23514', 'has not passed');
SELECT pg_temp.refuses_at('L10b a lapse is dated after pay_by (PL1 is due 04-24)',
  $q$INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, event_on, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('51'), 'lapsed', DATE '2026-04-24', 'not paid', pg_temp.op())$q$,
  '23514', 'after pay_by');
SELECT pg_temp.refuses_at('L10c a withdrawal or lapse has its date; an error has none',
  $q$INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('51'), 'lapsed', 'not paid', pg_temp.op())$q$,
  '23514', 'agency_pledge_events_event_on_check');
SELECT pg_temp.admits('L11 PL1 lapses with 120 of 200 paid (CEAP''s 45 days passed)',
  $q$INSERT INTO public.agency_pledge_events (id, tenant_id, agency_pledge_id, event, event_on, reason, recorded_by)
     VALUES (pg_temp.k('71'), pg_temp.t1(), pg_temp.k('51'), 'lapsed', DATE '2026-04-25', 'agency did not send the last 80', pg_temp.op())$q$);
SELECT pg_temp.ok('L11b from 04-25 PL1 reads lapsed, 120 paid, 80 outstanding; on 04-24 it was open',
  pg_temp.pst(pg_temp.k('51')) = 'lapsed/120.00/80.00'
  AND pg_temp.pst(pg_temp.k('51'), DATE '2026-04-24') = 'open/120.00/80.00');
SELECT pg_temp.refuses_at('L11c a pledge ends once',
  $q$INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, event_on, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('51'), 'withdrawn', DATE '2026-04-26', 'x', pg_temp.op())$q$,
  '23505', 'agency_pledge_events_one_per_pledge');
SELECT pg_temp.admits('L11d a late payment naming a lapsed pledge is still taken (the money is real)',
  $q$SELECT pg_temp.apay(pg_temp.k('64'), pg_temp.k('94'), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('41'), pg_temp.k('51'), 80, DATE '2026-05-02')$q$);
SELECT pg_temp.ok('L11e from 05-02 it reads paid in full; the lapse stays on record for the agency''s history',
  pg_temp.pst(pg_temp.k('51')) = 'paid/200.00/0.00'
  AND pg_temp.pst(pg_temp.k('51'), DATE '2026-05-01') = 'lapsed/120.00/80.00'
  AND EXISTS (SELECT 1 FROM public.agency_pledge_events WHERE agency_pledge_id = pg_temp.k('51') AND event = 'lapsed'));
-- PL4 (54): CEAP 60 for C3, paid 90 (the agency sent more than it pledged).
SELECT pg_temp.pledge(pg_temp.k('54'), :c3, pg_temp.k('41'), 60, DATE '2026-03-15');
SELECT pg_temp.admits('L12 an agency payment above its pledge is taken (CI-053: money is never refused)',
  $q$SELECT pg_temp.apay(pg_temp.k('65'), pg_temp.k('95'), '00000000-0000-4000-8000-0000000a24c3', pg_temp.k('41'), pg_temp.k('54'), 90, DATE '2026-03-20')$q$);
SELECT pg_temp.ok('L12b PL4 reads paid, 90 paid, nothing outstanding',
  pg_temp.pst(pg_temp.k('54')) = 'paid/90.00/0.00');
SELECT pg_temp.refuses_at('L12c a paid pledge cannot be withdrawn',
  $q$INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, event_on, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('54'), 'withdrawn', DATE '2026-04-01', 'x', pg_temp.op())$q$,
  '23514', 'paid in full');
SELECT pg_temp.refuses_at('L12d nor lapse',
  $q$INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, event_on, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('54'), 'lapsed', DATE '2026-05-01', 'x', pg_temp.op())$q$,
  '23514', 'paid in full');
SELECT pg_temp.refuses_at('L12e nor be recorded in error once a payment names it',
  $q$INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('54'), 'recorded_in_error', 'x', pg_temp.op())$q$,
  '23514', 'a payment names it');
SELECT pg_temp.admits('L13 PL2 is withdrawn by the agency',
  $q$INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, event_on, reason, agency_reference, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('52'), 'withdrawn', DATE '2026-09-20', 'customer moved out of county', 'BVCA-CANCEL-12', pg_temp.op())$q$);
SELECT pg_temp.ok('L13b PL2 reads withdrawn from 09-20, open on 09-19',
  pg_temp.pst(pg_temp.k('52')) = 'withdrawn/0.00/80.00' AND pg_temp.pst(pg_temp.k('52'), DATE '2026-09-19') = 'open/0.00/80.00');
SELECT pg_temp.refuses_at('L13d a withdrawal is not dated before the pledge',
  $q$INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, event_on, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('56'), 'withdrawn', DATE '2020-01-01', 'x', pg_temp.op())$q$,
  '23514', 'on or after the pledge');
SELECT pg_temp.refuses_at('L13c every event says why',
  $q$INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, event_on, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('53'), 'withdrawn', DATE '2026-04-01', E' \t', pg_temp.op())$q$,
  '23514', 'agency_pledge_events_reason_check');
-- PL5 (55): typed for the wrong customer.
SELECT pg_temp.pledge(pg_temp.k('55'), :c4, pg_temp.k('41'), 30, DATE '2026-03-15');
SELECT pg_temp.admits('L14 PL5 is recorded in error',
  $q$INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, reason, recorded_by)
     VALUES (pg_temp.t1(), pg_temp.k('55'), 'recorded_in_error', 'typed against the wrong account', pg_temp.op())$q$);
SELECT pg_temp.ok('L14b it reads void on every date', pg_temp.pst(pg_temp.k('55')) = 'void/0.00/0.00' AND pg_temp.pst(pg_temp.k('55'), DATE '2026-03-15') = 'void/0.00/0.00');
SELECT pg_temp.refuses_at('L14c and no payment ever names it',
  $q$SELECT pg_temp.apay(gen_random_uuid(), gen_random_uuid(), '00000000-0000-4000-8000-0000000a24c4', pg_temp.k('41'), pg_temp.k('55'), 30, DATE '2026-03-20')$q$,
  '23514', 'recorded in error');
SELECT pg_temp.ok('L15 on 04-01 the open pledges are PL1 (80 outstanding) and PL3 (no agreement); PL4 is paid, PL5 void',
  (SELECT array_agg(pledge_id ORDER BY pledge_id) = ARRAY[pg_temp.k('51'), pg_temp.k('53')]
     FROM public.agency_pledges_open_as_of(pg_temp.t1(), DATE '2026-04-01', clock_timestamp())));
SELECT pg_temp.refuses_at('L16 the pledge reader needs both coordinates',
  $q$SELECT * FROM public.agency_pledge_position_as_of(pg_temp.k('51'), NULL, clock_timestamp())$q$,
  '22004', 'both given');
-- Retiring an agency.
SELECT pg_temp.admits('L17 the charity is retired',
  $q$UPDATE public.assistance_agencies SET status = 'retired', retired_by = pg_temp.op(), retired_reason = 'program ended' WHERE id = pg_temp.k('42')$q$);
SELECT pg_temp.refuses_at('L17b a retired agency takes no new pledge',
  $q$SELECT pg_temp.pledge(gen_random_uuid(), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('42'), 5, DATE '2026-04-01')$q$,
  '23514', 'is retired');
SELECT pg_temp.admits('L17c but its money is still taken (a late check for PL3)',
  $q$SELECT pg_temp.apay(pg_temp.k('66'), pg_temp.k('96'), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('42'), pg_temp.k('53'), 50, DATE '2026-04-02')$q$);
SELECT pg_temp.ok('L15b today only PL6 and PL7 are open (PL1 and PL3 paid, PL2 withdrawn, PL4 paid, PL5 void)',
  (SELECT array_agg(pledge_id ORDER BY pledge_id) = ARRAY[pg_temp.k('56'), pg_temp.k('57')]
     FROM public.agency_pledges_open_as_of(pg_temp.t1(), (now() AT TIME ZONE 'UTC')::date, clock_timestamp())));
SELECT pg_temp.admits('L17e a retired agency''s name may be used again (Opus N1)',
  $q$INSERT INTO public.assistance_agencies (tenant_id, name, program_kind, recorded_by)
     VALUES (pg_temp.t1(), 'St. Vincent de Paul', 'charity', pg_temp.op())$q$);
-- r2 (Codex N2; inventory L1): a pledge toward a bill. B1 (bf): a draft bill of C2.
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip)
VALUES (pg_temp.k('df'), pg_temp.t1(), :c2, 'L24', '1 Main', 'Austin', 'TX', '78701');
INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
VALUES (pg_temp.k('bf'), pg_temp.t1(), 'B24-I1', :c2, pg_temp.k('df'), DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 90.00);
INSERT INTO public.agency_pledges (id, tenant_id, customer_id, agency_id, amount, pledged_on, received_on, form, recorded_by, toward_invoice_id)
VALUES (pg_temp.k('58'), pg_temp.t1(), :c2, pg_temp.k('41'), 40, DATE '2026-03-15', DATE '2026-03-15', 'written', pg_temp.op(), pg_temp.k('bf'));
SELECT pg_temp.refuses_at('L18 a pledge toward a bill is paid by a payment restricted to that bill (D7-1)',
  $q$SELECT pg_temp.apay(gen_random_uuid(), NULL, '00000000-0000-4000-8000-0000000a24c2', pg_temp.k('41'), pg_temp.k('58'), 40, DATE '2026-03-20', false)$q$,
  '23514', 'restricted to that bill');
SELECT pg_temp.admits('L18b restricted to it',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, payer_class, agency_id, agency_pledge_id, restricted_to_invoice_id)
     VALUES (pg_temp.t1(), 'A24-L18b', '00000000-0000-4000-8000-0000000a24c2', DATE '2026-03-20', 40, 'check', 'agency', pg_temp.k('41'), pg_temp.k('58'), pg_temp.k('bf'))$q$);
SELECT pg_temp.refuses_at('L19 an event of a pledge not visible says so (Fable N4)',
  $q$INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, event_on, reason, recorded_by)
     VALUES (pg_temp.t1(), gen_random_uuid(), 'withdrawn', DATE '2026-04-01', 'x', pg_temp.op())$q$,
  '23503', 'not visible in this tenant');
SELECT pg_temp.refuses_at('L17d a retirement is not undone',
  $q$UPDATE public.assistance_agencies SET status = 'active' WHERE id = pg_temp.k('42')$q$,
  '23001', 'only its retirement');

-- ============================================================== G where a refund of agency money goes
-- A 65 (CEAP's 90 for C3) has 90 unapplied. Refunded: to the agency.
SELECT pg_temp.refuses_at('G1 a refund of an agency''s payment paid to the customer (Ryan 2026-11-07; 10 TAC 6.312(f))',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_payment_id)
     VALUES (pg_temp.t1(), 'G24-1', '00000000-0000-4000-8000-0000000a24c3', DATE '2026-04-01', -30, 'refund', pg_temp.k('65'))$q$,
  '23514', 'goes back to the agency');
SELECT pg_temp.refuses_at('G1b nor to another agency',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_payment_id, agency_id)
     VALUES (pg_temp.t1(), 'G24-1b', '00000000-0000-4000-8000-0000000a24c3', DATE '2026-04-01', -30, 'refund', pg_temp.k('65'), pg_temp.k('42'))$q$,
  '23514', 'goes back to the agency');
SELECT pg_temp.admits('G2 30 refunded to CEAP',
  $q$INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_payment_id, agency_id)
     VALUES (pg_temp.k('67'), pg_temp.t1(), 'G24-2', '00000000-0000-4000-8000-0000000a24c3', DATE '2026-04-01', -30, 'refund', pg_temp.k('65'), pg_temp.k('41'))$q$);
SELECT pg_temp.refuses_at('G3 a refund of the customer''s own payment names no agency',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_payment_id, agency_id)
     VALUES (pg_temp.t1(), 'G24-3', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-04-01', -5, 'refund', pg_temp.k('11'), pg_temp.k('41'))$q$,
  '23514', 'goes to the customer');
SELECT pg_temp.admits('G3b a refund of the customer''s own payment, to the customer',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_payment_id)
     VALUES (pg_temp.t1(), 'G24-3b', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-04-01', -5, 'refund', pg_temp.k('11'))$q$);
-- Through a credit: A 65's leftover 60 is held as an approved overpayment
-- credit (CR 31), then refunded: still to the agency.
INSERT INTO public.customer_credit_approvals (id, tenant_id, customer_id, payment_id, amount, approved_by)
VALUES (pg_temp.k('30'), pg_temp.t1(), :c3, pg_temp.k('65'), 60, pg_temp.op());
INSERT INTO public.customer_credits (id, tenant_id, customer_id, origin_type, source_payment_id, approval_id, original_amount, issued_date)
VALUES (pg_temp.k('31'), pg_temp.t1(), :c3, 'overpayment', pg_temp.k('65'), pg_temp.k('30'), 60, DATE '2026-04-02');
SELECT pg_temp.refuses_at('G4 a refund of a credit that came from an agency''s payment, to the customer',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_customer_credit_id)
     VALUES (pg_temp.t1(), 'G24-4', '00000000-0000-4000-8000-0000000a24c3', DATE '2026-04-03', -10, 'refund', pg_temp.k('31'))$q$,
  '23514', 'goes back to the agency');
SELECT pg_temp.admits('G4b to the agency',
  $q$INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_customer_credit_id, agency_id)
     VALUES (pg_temp.k('68'), pg_temp.t1(), 'G24-4b', '00000000-0000-4000-8000-0000000a24c3', DATE '2026-04-03', -10, 'refund', pg_temp.k('31'), pg_temp.k('41'))$q$);
-- The agency's refund check (68, 10) comes back after the credit's other 50
-- was escheated (-23 V7's path): the 10 is reissued as a credit (CR 32), and
-- a refund of that is still the agency's money.
SELECT pg_temp.post(pg_temp.k('68'), pg_temp.k('98'));
INSERT INTO public.escheatment_events (id, tenant_id, customer_credit_id, customer_id, event_type, amount_related)
VALUES (pg_temp.k('34'), pg_temp.t1(), pg_temp.k('31'), :c3, 'escheated_to_state', 50);
UPDATE public.customer_credits SET status = 'escheated', status_cause_id = pg_temp.k('34') WHERE id = pg_temp.k('31');
SELECT pg_temp.bounce(pg_temp.k('68'), pg_temp.k('98'), DATE '2026-04-08');
INSERT INTO public.customer_credits (id, tenant_id, customer_id, origin_type, reissues_refund_id, original_amount, issued_date)
VALUES (pg_temp.k('32'), pg_temp.t1(), :c3, 'refund_reissue', pg_temp.k('68'), 10, DATE '2026-04-09');
SET CONSTRAINTS enforce_escheated_credit_settled IMMEDIATE;
SET CONSTRAINTS enforce_escheated_credit_settled DEFERRED;
SELECT pg_temp.ok('G5 (the reissue stands: 10 on CR 32, traced to CEAP)',
  public.cash_money_agency(NULL, pg_temp.k('32')) = pg_temp.k('41'));
SELECT pg_temp.refuses_at('G5a a refund of a reissue of an agency''s refund, to the customer',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_customer_credit_id)
     VALUES (pg_temp.t1(), 'G24-5', '00000000-0000-4000-8000-0000000a24c3', DATE '2026-04-10', -10, 'refund', pg_temp.k('32'))$q$,
  '23514', 'goes back to the agency');
SELECT pg_temp.admits('G5b to the agency',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_customer_credit_id, agency_id)
     VALUES (pg_temp.t1(), 'G24-5b', '00000000-0000-4000-8000-0000000a24c3', DATE '2026-04-10', -10, 'refund', pg_temp.k('32'), pg_temp.k('41'))$q$);
-- r2 (Opus S4, Codex N2): the shortfall reissue (-27's carry). C4's X (e1)
-- pays 50, is refunded 30 (e3) and bounces: 30 short. CEAP's AP (e5) pays 50,
-- held whole as credit CE (e8), which repays the 30 (e9); CE's other 20 is
-- escheated. X's refund check comes back: the repayment is undone (ec) and
-- the 30 carried into a new credit (ed). Its money is CEAP's.
INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method) VALUES
  (pg_temp.k('e1'), pg_temp.t1(), 'G24-X', :c4, DATE '2026-03-10', 50, 'check');
SELECT pg_temp.post(pg_temp.k('e1'), pg_temp.k('e2'));
INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_payment_id) VALUES
  (pg_temp.k('e3'), pg_temp.t1(), 'G24-XR', :c4, DATE '2026-03-11', -30, 'refund', pg_temp.k('e1'));
SELECT pg_temp.post(pg_temp.k('e3'), pg_temp.k('e4'));
SELECT pg_temp.bounce(pg_temp.k('e1'), pg_temp.k('e2'), DATE '2026-03-12');
SELECT pg_temp.apay(pg_temp.k('e5'), pg_temp.k('e6'), :c4, pg_temp.k('41'), NULL, 50, DATE '2026-03-10');
INSERT INTO public.customer_credit_approvals (id, tenant_id, customer_id, payment_id, amount, approved_by)
VALUES (pg_temp.k('e7'), pg_temp.t1(), :c4, pg_temp.k('e5'), 50, pg_temp.op());
INSERT INTO public.customer_credits (id, tenant_id, customer_id, origin_type, source_payment_id, approval_id, original_amount, issued_date)
VALUES (pg_temp.k('e8'), pg_temp.t1(), :c4, 'overpayment', pg_temp.k('e5'), pg_temp.k('e7'), 50, DATE '2026-03-10');
INSERT INTO public.shortfall_applications (id, tenant_id, customer_id, target_payment_id, customer_credit_id, amount, applied_on, basis)
VALUES (pg_temp.k('e9'), pg_temp.t1(), :c4, pg_temp.k('e1'), pg_temp.k('e8'), 30, DATE '2026-03-13', 'customer_pot');
INSERT INTO public.escheatment_events (id, tenant_id, customer_credit_id, customer_id, event_type, amount_related, event_date)
VALUES (pg_temp.k('ea'), pg_temp.t1(), pg_temp.k('e8'), :c4, 'escheated_to_state', 20, '2026-03-14 12:00+00');
UPDATE public.customer_credits SET status = 'escheated', status_cause_id = pg_temp.k('ea'), escheated_at = now() WHERE id = pg_temp.k('e8');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id)
VALUES (pg_temp.k('eb'), pg_temp.t1(), :c4, DATE '2026-03-15', 'nsf', 'refund check returned', -30, pg_temp.k('e4'));
INSERT INTO public.shortfall_applications (id, tenant_id, customer_id, target_payment_id, customer_credit_id, amount, applied_on, basis, applied_by, reason, undoes_shortfall_application_id)
VALUES (pg_temp.k('ec'), pg_temp.t1(), :c4, pg_temp.k('e1'), pg_temp.k('e8'), -30, DATE '2026-03-15', 'undo', pg_temp.op(), 'refund check returned', pg_temp.k('e9'));
UPDATE public.payments SET status = 'nsf', nsf_date = DATE '2026-03-15', status_cause_id = pg_temp.k('eb') WHERE id = pg_temp.k('e3');
INSERT INTO public.customer_credits (id, tenant_id, customer_id, origin_type, original_amount, issued_date, reissues_shortfall_application_id)
VALUES (pg_temp.k('ed'), pg_temp.t1(), :c4, 'shortfall_reissue', 30, DATE '2026-03-15', pg_temp.k('ec'));
SET CONSTRAINTS public.enforce_shortfall_undo_carried IMMEDIATE;
SET CONSTRAINTS public.enforce_shortfall_undo_carried DEFERRED;
SELECT pg_temp.ok('G6 the carry''s money traces to CEAP (shortfall reissue, its undo''s credit, the overpayment, the agency''s payment)',
  public.cash_money_agency(NULL, pg_temp.k('ed')) = pg_temp.k('41'));
SELECT pg_temp.refuses_at('G6a so a refund of the carry to the customer is refused',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_customer_credit_id)
     VALUES (pg_temp.t1(), 'G24-6a', '00000000-0000-4000-8000-0000000a24c4', DATE '2026-03-16', -30, 'refund', pg_temp.k('ed'))$q$,
  '23514', 'goes back to the agency');
SELECT pg_temp.admits('G6b and to CEAP admitted',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_customer_credit_id, agency_id)
     VALUES (pg_temp.t1(), 'G24-6b', '00000000-0000-4000-8000-0000000a24c4', DATE '2026-03-16', -30, 'refund', pg_temp.k('ed'), pg_temp.k('41'))$q$);
-- A goodwill credit is the customer's: no agency.
INSERT INTO public.customer_credits (id, tenant_id, customer_id, origin_type, original_amount, issued_date)
VALUES (pg_temp.k('33'), pg_temp.t1(), :c3, 'goodwill', 5, DATE '2026-04-02');
INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
VALUES (pg_temp.t1(), :c3, DATE '2026-04-02', 'credit_issued', 'goodwill', -5, 'customer_credit', pg_temp.k('33'));
SELECT pg_temp.refuses_at('G6g a refund of a goodwill credit names no agency',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, refunds_customer_credit_id, agency_id)
     VALUES (pg_temp.t1(), 'G24-6', '00000000-0000-4000-8000-0000000a24c3', DATE '2026-04-03', -5, 'refund', pg_temp.k('33'), pg_temp.k('41'))$q$,
  '23514', 'goes to the customer');
SELECT pg_temp.refuses_at('G7 a refund''s agency is written once',
  $q$UPDATE public.payments SET agency_id = NULL WHERE id = pg_temp.k('67')$q$,
  '23001', 'written once');
RESET ROLE;

-- r6 (Codex r6 B1, probe 01): an owner's history load. R25 (9a) on 03-10,
-- 100 to C1 (P 9b, posted 9c); its reversal (9d) recorded at
-- clock_timestamp(), after this transaction began; the payment's move to
-- reversed is stamped at the transaction's start, before it. A return
-- stamped at the transaction's start would be seen, by a read at that
-- instant, without the reversal that gives the money back.
SELECT set_config('app.user_id', '00000000-0000-4000-8000-0000000a24b1', true);
SELECT pg_temp.rcpt(pg_temp.k('9a'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.k('9b'), pg_temp.k('9c'), pg_temp.k('9a'), :c1, 100);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason, created_at)
VALUES (pg_temp.k('9d'), pg_temp.t1(), :c1, DATE '2026-03-11', 'adjustment', 'misposted', 100, 'payment', pg_temp.k('9b'), pg_temp.k('9c'), 'misposted', clock_timestamp());
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'misposted', status_cause_id = pg_temp.k('9d') WHERE id = pg_temp.k('9b');
SELECT pg_temp.ok('P14i0 the shape holds: the payment''s status is stamped before its reversal was recorded',
  (SELECT p.status_recorded_at = now() AND p.status_recorded_at < l.created_at
     FROM public.payments p JOIN public.account_ledger l ON l.id = p.status_cause_id WHERE p.id = pg_temp.k('9b')));
SELECT pg_temp.refuses_at('P14i a misposting return stamped before a row under the posting entry was recorded retries (Codex r6 B1)',
  $q$SELECT pg_temp.mret(NULL, pg_temp.k('9a'), pg_temp.k('9b'), 100, DATE '2026-03-11')$q$,
  '40001', 'a row under its posting entry was recorded at');
SELECT pg_temp.refuses_at('P14i4 … and a time the owner chooses between the payment''s status and the reversal is refused (r7, Opus r6 S2)',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, reason, recorded_by, returned_payment_id, created_at)
     SELECT pg_temp.t1(), pg_temp.k('9a'), 'misposting_returned', -100, DATE '2026-03-11', 'posted to the wrong customer', pg_temp.op(), pg_temp.k('9b'),
            now() + (l.created_at - now()) / 2
       FROM public.account_ledger l WHERE l.id = pg_temp.k('9d')$q$,
  '23514', 'before a row under its posting entry recorded at');
SELECT pg_temp.admits('P14i2 recorded after it, admitted',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, reason, recorded_by, returned_payment_id, created_at)
     VALUES (pg_temp.t1(), pg_temp.k('9a'), 'misposting_returned', -100, DATE '2026-03-11', 'posted to the wrong customer', pg_temp.op(), pg_temp.k('9b'), clock_timestamp())$q$);
SELECT pg_temp.ok('P14i3 so at the transaction''s start the receipt holds nothing; now it holds 100',
  (SELECT held = 0 FROM public.suspense_receipt_position_as_of(pg_temp.k('9a'), DATE '2026-03-11', now()))
  AND (SELECT held = 100 FROM public.suspense_receipt_position_as_of(pg_temp.k('9a'), DATE '2026-03-11', clock_timestamp())));

-- ============================================================== S settings and the suspense readers
SET ROLE tally_app;
SELECT set_config('app.user_id', '00000000-0000-4000-8000-0000000a24b1', true);
SELECT pg_temp.refuses_at('S1 with no service level set, the aged reader raises (unevaluable: -26 blocks)',
  $q$SELECT * FROM public.suspense_receipts_aged_as_of(pg_temp.t1(), DATE '2026-12-31', clock_timestamp())$q$,
  '55000', 'is not set');
RESET ROLE;
UPDATE public.tenants SET settings = settings || '{"suspense_service_level_days": 10, "suspense_retention_days": 180}'::jsonb WHERE id = pg_temp.t1();
SET ROLE tally_app;
SELECT set_config('app.user_id', '00000000-0000-4000-8000-0000000a24b1', true);
SELECT pg_temp.ok('S2 the settings are recorded in the configuration history (two changes)',
  (SELECT count(*) = 2 FROM public.tenant_configuration_history
    WHERE tenant_id = pg_temp.t1() AND config_key IN ('settings.suspense_service_level_days', 'settings.suspense_retention_days')));
SELECT pg_temp.ok('S2b and read as of an instant (before the change: unset)',
  public.suspense_service_level_days_as_of(pg_temp.t1(), clock_timestamp()) = 10
  AND public.suspense_retention_days_as_of(pg_temp.t1(), clock_timestamp()) = 180
  AND public.suspense_service_level_days_as_of(pg_temp.t1(), now() - interval '1 microsecond') IS NULL);
-- R6 (06), 70 on 03-20, a candidate of C2; nothing done with it.
SELECT pg_temp.rcpt(pg_temp.k('06'), 70, DATE '2026-03-20');
INSERT INTO public.suspense_receipt_candidates (tenant_id, suspense_receipt_id, customer_id, basis, recorded_by)
VALUES (pg_temp.t1(), pg_temp.k('06'), :c2, 'operator', pg_temp.op());
SELECT pg_temp.ok('S3 on 03-30 (10 days) R6 is not aged; on 03-31 (11 days) it is, with C2 as the account to protect',
  NOT EXISTS (SELECT 1 FROM public.suspense_receipts_aged_as_of(pg_temp.t1(), DATE '2026-03-30', clock_timestamp()) WHERE receipt_id = pg_temp.k('06'))
  AND (SELECT held = 70 AND age_days = 11 AND candidate_customer_ids = ARRAY[:c2::uuid] AND NOT past_retention
         FROM public.suspense_receipts_aged_as_of(pg_temp.t1(), DATE '2026-03-31', clock_timestamp()) WHERE receipt_id = pg_temp.k('06')));
SELECT pg_temp.ok('S3b a receipt that holds nothing is never aged (R1, R4, R5)',
  NOT EXISTS (SELECT 1 FROM public.suspense_receipts_aged_as_of(pg_temp.t1(), DATE '2026-12-31', clock_timestamp())
               WHERE receipt_id IN (pg_temp.k('01'), pg_temp.k('04'), pg_temp.k('05'))));
SELECT pg_temp.ok('S3c past retention: 180 days after 03-20 is 09-16; on 09-16 not yet, on 09-17 past',
  (SELECT NOT past_retention FROM public.suspense_receipts_aged_as_of(pg_temp.t1(), DATE '2026-09-16', clock_timestamp()) WHERE receipt_id = pg_temp.k('06'))
  AND (SELECT past_retention FROM public.suspense_receipts_aged_as_of(pg_temp.t1(), DATE '2026-09-17', clock_timestamp()) WHERE receipt_id = pg_temp.k('06')));
-- r10 (Opus r9 S2): what was misposted comes back also when the bank took the
-- rest. Receipts b0..b4 of a block of their own.
-- Rb1: 100 to C1; 60 reversed as misposted 03-11, the bank takes 40 03-12; ended nsf, with the bank's code.
SELECT pg_temp.rcpt(pg_temp.n('b1'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('11'), pg_temp.n('21'), pg_temp.n('b1'), :c1, 100);
SELECT pg_temp.rev(pg_temp.n('31'), pg_temp.n('11'), pg_temp.n('21'), 'adjustment', 60, DATE '2026-03-11');
SELECT pg_temp.refuses_at('P15 a payment partly reversed and still posted gives nothing back yet',
  $q$SELECT pg_temp.mret(NULL, pg_temp.n('b1'), pg_temp.n('11'), 60, DATE '2026-03-11')$q$, '23514', 'is posted: only what was reversed');
SELECT pg_temp.rev(pg_temp.n('41'), pg_temp.n('11'), pg_temp.n('21'), 'nsf', 40, DATE '2026-03-12');
UPDATE public.payments SET status = 'nsf', nsf_date = DATE '2026-03-12', return_code = 'R01', status_cause_id = pg_temp.n('41') WHERE id = pg_temp.n('11');
SELECT pg_temp.refuses_at('P15b a bounced payment gives back its misposted 60, not its 100',
  $q$SELECT pg_temp.mret(NULL, pg_temp.n('b1'), pg_temp.n('11'), 100, DATE '2026-03-12')$q$, '23514', 'reversed as misposted (60.00 of its 100.00');
SELECT pg_temp.refuses_at('P15c nor before the bank''s row',
  $q$SELECT pg_temp.mret(NULL, pg_temp.n('b1'), pg_temp.n('11'), 60, DATE '2026-03-11')$q$, '23514', 'the last row under its posting entry');
SELECT pg_temp.admits('P15d the 60 comes back, the bank''s code on the bounce notwithstanding',
  $q$SELECT pg_temp.mret(NULL, pg_temp.n('b1'), pg_temp.n('11'), 60, DATE '2026-03-12')$q$);
SELECT pg_temp.ok('P15e Rb1 holds 60', pg_temp.held(pg_temp.n('b1')) = 60);
SELECT pg_temp.refuses_at('P15f once', $q$SELECT pg_temp.mret(NULL, pg_temp.n('b1'), pg_temp.n('11'), 60, DATE '2026-03-12')$q$, '23505', 'one_return_per_payment');
-- Rb2: a payment the bank took back in full, ended nsf: nothing to give back.
SELECT pg_temp.rcpt(pg_temp.n('b2'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('12'), pg_temp.n('22'), pg_temp.n('b2'), :c1, 100);
SELECT pg_temp.bounce(pg_temp.n('12'), pg_temp.n('22'), DATE '2026-03-12');
SELECT pg_temp.refuses_at('P15g a payment the bank took back in full gives nothing back',
  $q$SELECT pg_temp.mret(NULL, pg_temp.n('b2'), pg_temp.n('12'), 100, DATE '2026-03-12')$q$, '23514', 'reversed as misposted (0 of its 100.00');
-- Rb3: the bank takes 40, 60 is reversed otherwise; reversed takes no code, either way round.
SELECT pg_temp.rcpt(pg_temp.n('b3'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('13'), pg_temp.n('23'), pg_temp.n('b3'), :c1, 100);
SELECT pg_temp.rev(pg_temp.n('33'), pg_temp.n('13'), pg_temp.n('23'), 'nsf', 40, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('43'), pg_temp.n('13'), pg_temp.n('23'), 'adjustment', 60, DATE '2026-03-12');
SELECT pg_temp.refuses_at('P16 part bounced and part reversed otherwise: reversed takes no return code (the 60 would never come back)',
  $q$UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', return_code = 'R01', status_cause_id = pg_temp.n('43') WHERE id = pg_temp.n('13')$q$,
  '23514', 'only where the row it names takes back the whole');
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', status_cause_id = pg_temp.n('43') WHERE id = pg_temp.n('13');
SELECT pg_temp.refuses_at('P16b nor a code written after it ended',
  $q$UPDATE public.payments SET return_code = 'R01' WHERE id = pg_temp.n('13')$q$, '23514', 'it takes none afterwards');
-- Rb6: a bounce's code arrives after its misposted part came back.
SELECT pg_temp.rcpt(pg_temp.n('b6'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('16'), pg_temp.n('26'), pg_temp.n('b6'), :c1, 100);
SELECT pg_temp.rev(pg_temp.n('36'), pg_temp.n('16'), pg_temp.n('26'), 'adjustment', 60, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('46'), pg_temp.n('16'), pg_temp.n('26'), 'nsf', 40, DATE '2026-03-12');
UPDATE public.payments SET status = 'nsf', nsf_date = DATE '2026-03-12', status_cause_id = pg_temp.n('46') WHERE id = pg_temp.n('16');
SELECT pg_temp.mret(NULL, pg_temp.n('b6'), pg_temp.n('16'), 60, DATE '2026-03-12');
SELECT pg_temp.admits('P15h the code of a bounce may arrive after its misposted part came back', $q$UPDATE public.payments SET return_code = 'R01' WHERE id = pg_temp.n('16')$q$);
-- r11 (Codex r10 01, Opus r10 S3). Rb8: 60 misposted and 40 the bank's, both plain: no code; the whole comes back, the bank's part goes as bank_returned.
SELECT pg_temp.rcpt(pg_temp.n('b8'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('18'), pg_temp.n('28'), pg_temp.n('b8'), :c1, 100);
SELECT pg_temp.rev(pg_temp.n('38'), pg_temp.n('18'), pg_temp.n('28'), 'adjustment', 60, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('48'), pg_temp.n('18'), pg_temp.n('28'), 'adjustment', 40, DATE '2026-03-12');
SELECT pg_temp.refuses_at('P17 two plain reversals end reversed with no code: it would say both are the bank''s',
  $q$UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', return_code = 'R01', status_cause_id = pg_temp.n('48') WHERE id = pg_temp.n('18')$q$,
  '23514', 'only where the row it names takes back the whole');
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', status_cause_id = pg_temp.n('48') WHERE id = pg_temp.n('18');
SELECT pg_temp.admits('P17b without it, the whole comes back to the receipt', $q$SELECT pg_temp.mret(NULL, pg_temp.n('b8'), pg_temp.n('18'), 100, DATE '2026-03-12')$q$);
SELECT pg_temp.admits('P17c and the bank''s 40 is recorded there, with its code',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, return_code, reason, recorded_by) VALUES (pg_temp.t1(), pg_temp.n('b8'), 'bank_returned', 40, DATE '2026-03-12', 'R01', 'bank', pg_temp.op())$q$);
SELECT pg_temp.ok('P17d Rb8 holds the misposted 60', pg_temp.held(pg_temp.n('b8')) = 60);
-- r11 (Codex r10 02, Opus r10 S1). Rb9: a bounce undone, then a plain 100: it did not bounce.
SELECT pg_temp.rcpt(pg_temp.n('b9'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('19'), pg_temp.n('29'), pg_temp.n('b9'), :c1, 100);
SELECT pg_temp.rev(pg_temp.n('39'), pg_temp.n('19'), pg_temp.n('29'), 'nsf', 100, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('49'), pg_temp.n('19'), pg_temp.n('39'), 'adjustment', -100, DATE '2026-03-12');
SELECT pg_temp.rev(pg_temp.n('59'), pg_temp.n('19'), pg_temp.n('29'), 'adjustment', 100, DATE '2026-03-13');
SELECT pg_temp.refuses_at('P18 nsf needs a bounce that stands',
  $q$UPDATE public.payments SET status = 'nsf', nsf_date = DATE '2026-03-11', return_code = 'R01', status_cause_id = pg_temp.n('39') WHERE id = pg_temp.n('19')$q$, '23514', 'it did not bounce');
SELECT pg_temp.admits('P18b it ends reversed, with the bank''s code where its row is the whole',
  $q$UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', return_code = 'R01', status_cause_id = pg_temp.n('59') WHERE id = pg_temp.n('19')$q$);
SELECT pg_temp.refuses_at('P18c and gives nothing back', $q$SELECT pg_temp.mret(NULL, pg_temp.n('b9'), pg_temp.n('19'), 100, DATE '2026-03-13')$q$, '23514', 'a bank''s take-back keeps it spent');
-- r11 (Codex r10 08). Rba: a misposting filed under a bounce's undo: not ended until it is filed again.
SELECT pg_temp.rcpt(pg_temp.n('ba'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('1a'), pg_temp.n('2a'), pg_temp.n('ba'), :c1, 100);
SELECT pg_temp.rev(pg_temp.n('3a'), pg_temp.n('1a'), pg_temp.n('2a'), 'nsf', 100, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('4a'), pg_temp.n('1a'), pg_temp.n('3a'), 'adjustment', -100, DATE '2026-03-12');
SELECT pg_temp.rev(pg_temp.n('5a'), pg_temp.n('1a'), pg_temp.n('4a'), 'adjustment', 100, DATE '2026-03-13');
SELECT pg_temp.refuses_at('P19 a row under a bounce that takes money and is not nsf: the payment does not end nsf',
  $q$UPDATE public.payments SET status = 'nsf', nsf_date = DATE '2026-03-11', status_cause_id = pg_temp.n('3a') WHERE id = pg_temp.n('1a')$q$, '23514', 'is not typed nsf');
SELECT pg_temp.rev(pg_temp.n('6a'), pg_temp.n('1a'), pg_temp.n('5a'), 'adjustment', -100, DATE '2026-03-13');
SELECT pg_temp.rev(pg_temp.n('7a'), pg_temp.n('1a'), pg_temp.n('2a'), 'adjustment', 100, DATE '2026-03-13');
SELECT pg_temp.admits('P19b undone and filed under the posting entry, it ends reversed',
  $q$UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', status_cause_id = pg_temp.n('7a') WHERE id = pg_temp.n('1a')$q$);
SELECT pg_temp.admits('P19c and its 100 comes back', $q$SELECT pg_temp.mret(NULL, pg_temp.n('ba'), pg_temp.n('1a'), 100, DATE '2026-03-13')$q$);
-- r11 (Opus r10 S4). Rbb: a posting entry undone before the move to posted.
SELECT pg_temp.rcpt(pg_temp.n('bb'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('1b'), NULL, pg_temp.n('bb'), :c1, 100, false);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
VALUES (pg_temp.n('2b'), pg_temp.t1(), :c1, DATE '2026-03-10', 'payment', 'posted', -100, 'payment', pg_temp.n('1b'));
SELECT pg_temp.refuses_at('P20 a receipt''s pending payment: its posting entry is not undone (nothing could end it)',
  $q$SELECT pg_temp.rev(NULL, pg_temp.n('1b'), pg_temp.n('2b'), 'adjustment', 100, DATE '2026-03-11')$q$, '23514', 'moved to posted before its posting entry is undone');
UPDATE public.payments SET status = 'posted', status_cause_id = pg_temp.n('2b') WHERE id = pg_temp.n('1b');
SELECT pg_temp.admits('P20b posted, it is', $q$SELECT pg_temp.rev(pg_temp.n('3b'), pg_temp.n('1b'), pg_temp.n('2b'), 'adjustment', 30, DATE '2026-03-11')$q$);
SELECT pg_temp.rev(pg_temp.n('4b'), pg_temp.n('1b'), pg_temp.n('2b'), 'adjustment', 20, DATE '2026-03-13');
-- r11 (Opus r10 S5). Rbc: the bank takes all as nsf, ended reversed with its code (share 0): admitted.
SELECT pg_temp.rcpt(pg_temp.n('bc'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('1c'), pg_temp.n('2c'), pg_temp.n('bc'), :c1, 100);
SELECT pg_temp.rev(pg_temp.n('3c'), pg_temp.n('1c'), pg_temp.n('2c'), 'adjustment', 100, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('4c'), pg_temp.n('1c'), pg_temp.n('3c'), 'adjustment', -100, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('5c'), pg_temp.n('1c'), pg_temp.n('2c'), 'nsf', 100, DATE '2026-03-12');
SELECT pg_temp.admits('P21 the bank took it all as nsf rows: reversed takes its code',
  $q$UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', return_code = 'R01', status_cause_id = pg_temp.n('3c') WHERE id = pg_temp.n('1c')$q$);
-- Rbd: a payment not from a receipt, part nsf and part reversed, coded: not this rule's.
INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system)
VALUES (pg_temp.n('1d'), pg_temp.t1(), 'P24-251d', :c1, DATE '2026-03-10', 100, 'check', 'mail', 'internal');
SELECT pg_temp.post(pg_temp.n('1d'), pg_temp.n('2d'));
SELECT pg_temp.rev(pg_temp.n('3d'), pg_temp.n('1d'), pg_temp.n('2d'), 'nsf', 40, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('4d'), pg_temp.n('1d'), pg_temp.n('2d'), 'adjustment', 60, DATE '2026-03-12');
SELECT pg_temp.admits('P22 a payment not from a receipt keeps -23''s rules',
  $q$UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', return_code = 'R01', status_cause_id = pg_temp.n('4d') WHERE id = pg_temp.n('1d')$q$);
-- Rbe: two payments of one receipt, one returned: the other stays listed.
SELECT pg_temp.rcpt(pg_temp.n('be'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('1e'), pg_temp.n('2e'), pg_temp.n('be'), :c1, 40);
SELECT pg_temp.fromr(pg_temp.n('1f'), pg_temp.n('2f'), pg_temp.n('be'), '00000000-0000-4000-8000-0000000a24c2', 60);
SELECT pg_temp.unpost(pg_temp.n('1e'), pg_temp.n('2e'), DATE '2026-03-10');
SELECT pg_temp.unpost(pg_temp.n('1f'), pg_temp.n('2f'), DATE '2026-03-11');
SELECT pg_temp.mret(NULL, pg_temp.n('be'), pg_temp.n('1e'), 40, DATE '2026-03-11');
-- Rbf: 60 reversed, 20 of it undone, 30 more: listed for 70 since the first (the share never left 0).
SELECT pg_temp.rcpt(pg_temp.n('bf'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('91'), pg_temp.n('92'), pg_temp.n('bf'), :c1, 100);
SELECT pg_temp.rev(pg_temp.n('93'), pg_temp.n('91'), pg_temp.n('92'), 'adjustment', 60, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('94'), pg_temp.n('91'), pg_temp.n('93'), 'adjustment', -20, DATE '2026-03-12');
SELECT pg_temp.rev(pg_temp.n('95'), pg_temp.n('91'), pg_temp.n('92'), 'adjustment', 30, DATE '2026-03-13');
-- Rb4: a partial misposting, still posted.
-- r12 (Fable r11 B1). Rbf3: a whole reversal undone, then 60 misposted and
-- 40 the bank's, both plain, filed under the undo: the named row's subtree
-- remains 100, but the row is not what stands.
SELECT pg_temp.rcpt(pg_temp.n('f3'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('f4'), pg_temp.n('f5'), pg_temp.n('f3'), :c1, 100);
SELECT pg_temp.rev(pg_temp.n('f6'), pg_temp.n('f4'), pg_temp.n('f5'), 'adjustment', 100, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('f7'), pg_temp.n('f4'), pg_temp.n('f6'), 'adjustment', -100, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('f8'), pg_temp.n('f4'), pg_temp.n('f7'), 'adjustment', 60, DATE '2026-03-12');
SELECT pg_temp.rev(pg_temp.n('f9'), pg_temp.n('f4'), pg_temp.n('f7'), 'adjustment', 40, DATE '2026-03-13');
SELECT pg_temp.refuses_at('P23 a code naming a whole reversal with rows filed beneath its undo (Fable r11 B1, F1)',
  $q$UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', return_code = 'R01', status_cause_id = pg_temp.n('f6') WHERE id = pg_temp.n('f4')$q$,
  '23514', 'nothing is filed beneath it');
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', status_cause_id = pg_temp.n('f6') WHERE id = pg_temp.n('f4');
SELECT pg_temp.admits('P23b without it, the whole comes back', $q$SELECT pg_temp.mret(NULL, pg_temp.n('f3'), pg_temp.n('f4'), 100, DATE '2026-03-13')$q$);
SELECT pg_temp.disp(NULL, pg_temp.n('f3'), 'bank_returned', 40, DATE '2026-03-13');
SELECT pg_temp.ok('P23c and the receipt holds the misposted 60', pg_temp.held(pg_temp.n('f3')) = 60);
-- Rbfa (F2): 100 reversed, 40 of it undone, the bank's 40 filed under the undo.
SELECT pg_temp.rcpt(pg_temp.n('fa'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('fb'), pg_temp.n('fc'), pg_temp.n('fa'), :c1, 100);
SELECT pg_temp.rev(pg_temp.n('fd'), pg_temp.n('fb'), pg_temp.n('fc'), 'adjustment', 100, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('fe'), pg_temp.n('fb'), pg_temp.n('fd'), 'adjustment', -40, DATE '2026-03-12');
SELECT pg_temp.rev(pg_temp.n('ff'), pg_temp.n('fb'), pg_temp.n('fe'), 'adjustment', 40, DATE '2026-03-13');
SELECT pg_temp.refuses_at('P23d nor naming a reversal part-undone and taken again beneath (F2)',
  $q$UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', return_code = 'R01', status_cause_id = pg_temp.n('fd') WHERE id = pg_temp.n('fb')$q$,
  '23514', 'nothing is filed beneath it');
UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', status_cause_id = pg_temp.n('fd') WHERE id = pg_temp.n('fb');
-- r12 (Fable r11 S2, Opus r11 S1, Codex r11 N3; labels DP, r13: D1-D4b name the
-- closed-period checks). Rd1: a receipt's payment that
-- is a deposit: 60 misposted, the bank takes 40 as nsf.
SELECT pg_temp.rcpt(pg_temp.n('d1'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('d2'), pg_temp.n('d3'), pg_temp.n('d1'), :c1, 100, p_deposit => true);
SELECT pg_temp.ok('DP1 a receipt''s deposit payment posts a deposit entry, and the receipt holds nothing',
  (SELECT transaction_type FROM public.account_ledger WHERE id = pg_temp.n('d3')) = 'deposit' AND pg_temp.held(pg_temp.n('d1')) = 0);
SELECT pg_temp.rev(pg_temp.n('d4'), pg_temp.n('d2'), pg_temp.n('d3'), 'adjustment', 60, DATE '2026-03-11');
SELECT pg_temp.ok('DP2 its misposted 60 is the share', public.suspense_misposted_share(pg_temp.n('d2')) = 60);
SELECT pg_temp.ok('DP2b listed from the day it was reversed', pg_temp.due(pg_temp.n('d2'), DATE '2026-03-11') = '60.00 since 2026-03-11');
SELECT pg_temp.ok('DP2c and not the day before (Fable r12 N3: D2 split)', pg_temp.due(pg_temp.n('d2'), DATE '2026-03-10') = 'none');
SELECT pg_temp.rev(pg_temp.n('d5'), pg_temp.n('d2'), pg_temp.n('d3'), 'nsf', 40, DATE '2026-03-12');
SELECT pg_temp.refuses_at('DP3 reversed with a code naming the 60 is refused for a deposit too',
  $q$UPDATE public.payments SET status = 'reversed', reversed_at = now(), reversed_by = pg_temp.op(), reversed_reason = 'm', return_code = 'R01', status_cause_id = pg_temp.n('d4') WHERE id = pg_temp.n('d2')$q$,
  '23514', 'only where the row it names');
UPDATE public.payments SET status = 'nsf', nsf_date = DATE '2026-03-12', status_cause_id = pg_temp.n('d5') WHERE id = pg_temp.n('d2');
SELECT pg_temp.refuses_at('DP4 a bounced deposit gives back its share, not the whole',
  $q$SELECT pg_temp.mret(NULL, pg_temp.n('d1'), pg_temp.n('d2'), 100, DATE '2026-03-12')$q$, '23514', '60.00');
SELECT pg_temp.refuses_at('DP4b nor dated before the last row under the deposit''s posting entry',
  $q$SELECT pg_temp.mret(NULL, pg_temp.n('d1'), pg_temp.n('d2'), 60, DATE '2026-03-11')$q$, '23514', 'dated on or after the last row under its posting entry');
SELECT pg_temp.admits('DP5 its 60 comes back', $q$SELECT pg_temp.mret(NULL, pg_temp.n('d1'), pg_temp.n('d2'), 60, DATE '2026-03-12')$q$);
SELECT pg_temp.ok('DP6 the receipt holds 60', pg_temp.held(pg_temp.n('d1')) = 60);
-- Rd6: a pending deposit payment's posting entry is not undone.
SELECT pg_temp.rcpt(pg_temp.n('d6'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('d7'), NULL, pg_temp.n('d6'), :c1, 100, false, p_deposit => true);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
VALUES (pg_temp.n('d8'), pg_temp.t1(), :c1, DATE '2026-03-10', 'deposit', 'posted', -100, 'payment', pg_temp.n('d7'));
SELECT pg_temp.refuses_at('DP7 a pending deposit''s posting entry is not undone',
  $q$SELECT pg_temp.rev(NULL, pg_temp.n('d7'), pg_temp.n('d8'), 'adjustment', 100, DATE '2026-03-11')$q$, '23514', 'moved to posted before its posting entry is undone');
UPDATE public.payments SET status = 'posted', status_cause_id = pg_temp.n('d8') WHERE id = pg_temp.n('d7');
-- Re1: a plain row under a deposit's bounce undo is untyped.
SELECT pg_temp.rcpt(pg_temp.n('e1'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('e2'), pg_temp.n('e3'), pg_temp.n('e1'), :c1, 100, p_deposit => true);
SELECT pg_temp.rev(pg_temp.n('e4'), pg_temp.n('e2'), pg_temp.n('e3'), 'nsf', 100, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('e5'), pg_temp.n('e2'), pg_temp.n('e4'), 'adjustment', -100, DATE '2026-03-12');
SELECT pg_temp.rev(pg_temp.n('e6'), pg_temp.n('e2'), pg_temp.n('e5'), 'adjustment', 100, DATE '2026-03-13');
SELECT pg_temp.refuses_at('DP8 a deposit does not end nsf over an untyped row under its bounce',
  $q$UPDATE public.payments SET status = 'nsf', nsf_date = DATE '2026-03-11', status_cause_id = pg_temp.n('e4') WHERE id = pg_temp.n('e2')$q$,
  '23514', 'is not typed nsf');
SELECT pg_temp.rev(pg_temp.n('f0'), pg_temp.n('e2'), pg_temp.n('e6'), 'adjustment', -100, DATE '2026-03-13');
SELECT pg_temp.rev(pg_temp.n('f1'), pg_temp.n('e2'), pg_temp.n('e5'), 'nsf', 100, DATE '2026-03-13');
UPDATE public.payments SET status = 'nsf', nsf_date = DATE '2026-03-11', status_cause_id = pg_temp.n('e4') WHERE id = pg_temp.n('e2');
-- r12 (Codex r11 S1, Fable r11 N1). Re7: a bounce undone and bounced again
-- beneath the undo: the bank took 100, once.
SELECT pg_temp.rcpt(pg_temp.n('e7'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('e8'), pg_temp.n('e9'), pg_temp.n('e7'), :c1, 100);
SELECT pg_temp.rev(pg_temp.n('ea'), pg_temp.n('e8'), pg_temp.n('e9'), 'nsf', 100, DATE '2026-03-11');
SELECT pg_temp.rev(pg_temp.n('eb'), pg_temp.n('e8'), pg_temp.n('ea'), 'adjustment', -100, DATE '2026-03-12');
SELECT pg_temp.rev(pg_temp.n('ec'), pg_temp.n('e8'), pg_temp.n('eb'), 'nsf', 100, DATE '2026-03-13');
UPDATE public.payments SET status = 'nsf', nsf_date = DATE '2026-03-13', status_cause_id = pg_temp.n('ea'), return_code = 'R01' WHERE id = pg_temp.n('e8');
SELECT pg_temp.ok('P24 a bounce re-recorded under its undo: nothing held, nothing due', pg_temp.held(pg_temp.n('e7')) = 0 AND pg_temp.due(pg_temp.n('e8'), DATE '2026-03-20') = 'none');
-- Red: a bounce linked to the posting entry by its reversal only, with no reference.
SELECT pg_temp.rcpt(pg_temp.n('ed'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('ee'), pg_temp.n('ef'), pg_temp.n('ed'), :c1, 100);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reverses_ledger_entry_id)
VALUES (pg_temp.n('f2'), pg_temp.t1(), :c1, DATE '2026-03-11', 'nsf', 'the bank takes the whole', 100, pg_temp.n('ef'));
UPDATE public.payments SET status = 'nsf', nsf_date = DATE '2026-03-11', status_cause_id = pg_temp.n('f2') WHERE id = pg_temp.n('ee');
SELECT pg_temp.ok('P24b a bounce with no reference: nothing held, nothing due', pg_temp.held(pg_temp.n('ed')) = 0 AND pg_temp.due(pg_temp.n('ee'), DATE '2026-03-20') = 'none');
-- r13 (Codex r12 S1, Opus r12 S1): the two shapes S4c read wrong. Rp0a: a
-- pending payment whose posting entry is written, left pending. Rp0d: a
-- posted payment whose posting entry is dated after its payment date.
SELECT pg_temp.rcpt(pg_temp.n('0a'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('0b'), NULL, pg_temp.n('0a'), :c1, 100, false);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
VALUES (pg_temp.n('0c'), pg_temp.t1(), :c1, DATE '2026-03-10', 'payment', 'posted', -100, 'payment', pg_temp.n('0b'));
SELECT pg_temp.ok('P25 a pending payment with its posting entry: the receipt holds nothing, the ledger has it',
  pg_temp.held(pg_temp.n('0a')) = 0 AND (SELECT received FROM public.payment_position_as_of(pg_temp.n('0b'), DATE '2026-03-10', clock_timestamp())) = 100);
SELECT pg_temp.rcpt(pg_temp.n('0d'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('0e'), NULL, pg_temp.n('0d'), :c1, 100, false);
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
VALUES (pg_temp.n('0f'), pg_temp.t1(), :c1, DATE '2026-03-12', 'payment', 'posted', -100, 'payment', pg_temp.n('0e'));
UPDATE public.payments SET status = 'posted', status_cause_id = pg_temp.n('0f') WHERE id = pg_temp.n('0e');
SELECT pg_temp.ok('P25b a posting entry dated after its payment: on the ledger from that date only',
  pg_temp.held(pg_temp.n('0d')) = 0
  AND (SELECT received FROM public.payment_position_as_of(pg_temp.n('0e'), DATE '2026-03-11', clock_timestamp())) = 0
  AND (SELECT received FROM public.payment_position_as_of(pg_temp.n('0e'), DATE '2026-03-12', clock_timestamp())) = 100);
SELECT pg_temp.rcpt(pg_temp.n('b4'), 100, DATE '2026-03-10');
SELECT pg_temp.fromr(pg_temp.n('14'), pg_temp.n('24'), pg_temp.n('b4'), :c1, 100);
SELECT pg_temp.rev(pg_temp.n('34'), pg_temp.n('14'), pg_temp.n('24'), 'adjustment', 60, DATE '2026-03-11');
SELECT pg_temp.ok('S8f a payment partly reversed and still posted is listed for what was reversed (Opus r9 Q3)', pg_temp.due(pg_temp.n('14'), DATE '2026-10-31') = '60.00 since 2026-03-11');
SELECT pg_temp.ok('S8g a bounced payment is listed for its misposted part from the reversal until its return (Opus r9 Q1)',
  pg_temp.due(pg_temp.n('11'), DATE '2026-03-10') = 'none' AND pg_temp.due(pg_temp.n('11'), DATE '2026-03-11') = '60.00 since 2026-03-11' AND pg_temp.due(pg_temp.n('11'), DATE '2026-03-12') = 'none');
SELECT pg_temp.ok('S8h nor one the bank took back in full (nsf)', pg_temp.due(pg_temp.n('12'), DATE '2026-10-31') = 'none');
SELECT pg_temp.ok('S8i nor one reversed with a bank''s return code (P19, R10)', pg_temp.due(pg_temp.k('19'), DATE '2026-10-31') = 'none');
SELECT pg_temp.ok('S8j not on the date its undo stands; listed before it and after the second reversal, and since when starts again (b3; Opus, Fable S1, Codex B1)',
  pg_temp.due(pg_temp.k('b3'), DATE '2026-03-11') = '100.00 since 2026-03-11' AND pg_temp.due(pg_temp.k('b3'), DATE '2026-03-12') = 'none' AND pg_temp.due(pg_temp.k('b3'), DATE '2026-03-13') = '100.00 since 2026-03-13');
SELECT pg_temp.ok('S8k not at an instant before a row of its tree was recorded (9b at its status instant; Fable, Codex)',
  pg_temp.due(pg_temp.k('9b'), DATE '2026-12-31', (SELECT status_recorded_at FROM public.payments WHERE id = pg_temp.k('9b'))) = 'none');
SELECT pg_temp.ok('S8l not before the payment''s own date (20, dated 03-15, reversed 03-11; returned later)',
  pg_temp.due(pg_temp.k('20'), DATE '2026-03-14') = 'none');
SELECT pg_temp.ok('S8m listed between a reversal and its undo, where the bank took it all later (1d on 03-11; Codex probe 09)',
  pg_temp.due(pg_temp.k('1d'), DATE '2026-03-11') = '100.00 since 2026-03-11' AND pg_temp.due(pg_temp.k('1d'), DATE '2026-03-12') = 'none');
SELECT pg_temp.ok('S8n on the service level it is not past it, the day after it is (level 10)',
  (SELECT age_days = 10 AND NOT past_service_level AND received_on = DATE '2026-03-10' FROM public.suspense_misposting_returns_due_as_of(pg_temp.t1(), DATE '2026-03-21', clock_timestamp()) x WHERE x.payment_id = pg_temp.n('14'))
  AND (SELECT age_days = 11 AND past_service_level FROM public.suspense_misposting_returns_due_as_of(pg_temp.t1(), DATE '2026-03-22', clock_timestamp()) x WHERE x.payment_id = pg_temp.n('14')));
SELECT pg_temp.ok('S8t one payment''s return leaves the receipt''s other payment listed, with its customer',
  pg_temp.due(pg_temp.n('1e'), DATE '2026-03-31') = 'none'
  AND (SELECT owed = 60 AND customer_id = '00000000-0000-4000-8000-0000000a24c2'::uuid AND receipt_id = pg_temp.n('be') FROM public.suspense_misposting_returns_due_as_of(pg_temp.t1(), DATE '2026-03-31', clock_timestamp()) x WHERE x.payment_id = pg_temp.n('1f')));
SELECT pg_temp.ok('S8u a payment reversed on its own day is listed that day', pg_temp.due(pg_temp.n('1e'), DATE '2026-03-10') = '40.00 since 2026-03-10');
SELECT pg_temp.ok('S8v since when is the first reversal of the run, not the latest (30 on 03-11, 20 on 03-13)', pg_temp.due(pg_temp.n('1b'), DATE '2026-03-31') = '50.00 since 2026-03-11');
SELECT pg_temp.ok('S8w an nsf row under an undo is the bank''s to the reader too (P14c''s tree)', pg_temp.due(pg_temp.k('1e'), DATE '2026-03-31') = 'none');
SELECT pg_temp.ok('S8x since when is never before the payment''s own date (20, dated 03-15, reversed 03-11)',
  (SELECT since FROM public.suspense_misposted_share_as_of(pg_temp.k('20'), DATE '2026-03-15', clock_timestamp())) = DATE '2026-03-15');
SELECT pg_temp.ok('S8z a partial undo does not start since when again; the sums run forwards',
  pg_temp.due(pg_temp.n('91'), DATE '2026-03-12') = '40.00 since 2026-03-11' AND pg_temp.due(pg_temp.n('91'), DATE '2026-03-31') = '70.00 since 2026-03-11');
SELECT pg_temp.ok('S8za at the very instant the payment was recorded it has a position', EXISTS (SELECT 1 FROM public.suspense_misposted_share_as_of(pg_temp.n('91'), DATE '2026-03-31', (SELECT created_at FROM public.payments WHERE id = pg_temp.n('91')))));
SELECT pg_temp.refuses_at('S8o the reader needs both coordinates', $q$SELECT * FROM public.suspense_misposting_returns_due_as_of(pg_temp.t1(), NULL, now())$q$, '22004', 'both given');
SELECT pg_temp.ok('S8p oldest first (rows numbered as they come: a sorted aggregate would sort both sides)',
  (SELECT count(DISTINCT x.due_since) > 1 AND NOT EXISTS (
     SELECT 1 FROM ROWS FROM (public.suspense_misposting_returns_due_as_of(pg_temp.t1(), DATE '2026-12-31', clock_timestamp())) WITH ORDINALITY a(p, r, c, o, due_since, rc, ag, sl, ps, n)
       JOIN ROWS FROM (public.suspense_misposting_returns_due_as_of(pg_temp.t1(), DATE '2026-12-31', clock_timestamp())) WITH ORDINALITY b(p, r, c, o, due_since, rc, ag, sl, ps, n)
         ON a.n < b.n AND a.due_since > b.due_since)
     FROM public.suspense_misposting_returns_due_as_of(pg_temp.t1(), DATE '2026-12-31', clock_timestamp()) x));
SELECT pg_temp.ok('S8q another tenant''s list has none of them',
  NOT EXISTS (SELECT 1 FROM public.suspense_misposting_returns_due_as_of(pg_temp.t2(), DATE '2026-12-31', clock_timestamp())));
SELECT pg_temp.ok('S4 the tenant''s total held on 12-31 (Rb1''s, Rb6''s and Rb8''s 60 + Rba''s 100 + Rbe''s 40 + R6 70 + R2''s nothing + U8d''s 15 + U8e''s 5 + R11''s 60 + R16''s 100 + R19''s 100 + R20''s 100 + R21''s 50 + R22''s 70 + R24''s 100 + R25''s 100 + r12: Rbf3''s and Rd1''s 60)',
  public.suspense_held_as_of(pg_temp.t1(), DATE '2026-12-31', clock_timestamp()) = 1210);
-- r8 (Opus r7 S1): a payment reversed as misposted whose share has not come
-- back to its receipt is listed, with what is owed: P b3 (R23, P14g) is
-- reversed on 03-11 with a share of 100 and was never returned.
SELECT pg_temp.ok('S8 a reversed payment whose misposted share has not come back is listed, with its share, its reversal''s date and past the service level',
  EXISTS (SELECT 1 FROM public.suspense_misposting_returns_due_as_of(pg_temp.t1(), DATE '2026-12-31', clock_timestamp()) x
           WHERE x.payment_id = pg_temp.k('b3') AND x.receipt_id = pg_temp.k('18') AND x.owed = 100 AND x.due_since = DATE '2026-03-13'
             AND x.service_level_days = 10 AND x.past_service_level));
SELECT pg_temp.ok('S8b a payment whose share has come back is not listed (P14''s C3 payment, returned at P9b6)',
  NOT EXISTS (SELECT 1 FROM public.suspense_misposting_returns_due_as_of(pg_temp.t1(), DATE '2026-12-31', clock_timestamp()) x WHERE x.payment_id = pg_temp.k('14')));
SELECT pg_temp.ok('S8c nor one with no share (P14b''s: the bank took it all)',
  NOT EXISTS (SELECT 1 FROM public.suspense_misposting_returns_due_as_of(pg_temp.t1(), DATE '2026-12-31', clock_timestamp()) x WHERE x.payment_id = pg_temp.k('1d')));
SELECT pg_temp.ok('S8d nor one read before its reversal''s date',
  NOT EXISTS (SELECT 1 FROM public.suspense_misposting_returns_due_as_of(pg_temp.t1(), DATE '2026-03-10', clock_timestamp()) x WHERE x.payment_id = pg_temp.k('b3')));
SELECT pg_temp.ok('S8e the shared share agrees with what came back (P14e: 50)',
  public.suspense_misposted_share(pg_temp.k('d1')) = 50);
-- r7 (Fable r6 S1, its probe FH, widened to recorded instants for Codex r6
-- B1): money is never in two places. For every receipt of T1, every date
-- anything of T1 is dated on and every instant anything of T1 was recorded
-- at (positions step only there), what the receipt holds, plus what its
-- payments still hold on the ledger, plus what left it to a sender, a bank or
-- a state, never exceeds the receipt.
SELECT pg_temp.ok('S4b conservation: no receipt''s money counts twice at any date and recorded instant (Fable r6 S1)',
  NOT EXISTS (
    WITH ds AS (
      SELECT received_on AS d FROM public.suspense_receipts WHERE tenant_id = pg_temp.t1()
      UNION SELECT payment_date FROM public.payments WHERE tenant_id = pg_temp.t1()
      UNION SELECT disposed_on FROM public.suspense_receipt_dispositions WHERE tenant_id = pg_temp.t1()
      UNION SELECT transaction_date FROM public.account_ledger WHERE tenant_id = pg_temp.t1()
    ), ats AS (
      SELECT created_at AS at FROM public.suspense_receipts WHERE tenant_id = pg_temp.t1()
      UNION SELECT created_at FROM public.payments WHERE tenant_id = pg_temp.t1()
      UNION SELECT status_recorded_at FROM public.payments WHERE tenant_id = pg_temp.t1() AND status_recorded_at IS NOT NULL
      UNION SELECT created_at FROM public.suspense_receipt_dispositions WHERE tenant_id = pg_temp.t1()
      UNION SELECT created_at FROM public.account_ledger WHERE tenant_id = pg_temp.t1()
      UNION SELECT clock_timestamp()
    )
    SELECT 1
      FROM public.suspense_receipts r CROSS JOIN ds CROSS JOIN ats
      CROSS JOIN LATERAL (SELECT coalesce((SELECT x.held FROM public.suspense_receipt_position_as_of(r.id, ds.d, ats.at) x), 0) AS held) h
      CROSS JOIN LATERAL (SELECT coalesce(sum(y.received), 0) AS on_ledger
                            FROM public.payments p CROSS JOIN LATERAL public.payment_position_as_of(p.id, ds.d, ats.at) y
                           WHERE p.suspense_receipt_id = r.id) l
      CROSS JOIN LATERAL (SELECT coalesce(sum(x.amount), 0) AS left_it
                            FROM public.suspense_receipt_dispositions x
                           WHERE x.suspense_receipt_id = r.id AND x.kind <> 'misposting_returned'
                             AND x.disposed_on <= ds.d AND x.created_at <= ats.at) o
      CROSS JOIN LATERAL (SELECT coalesce(sum(z.owed), 0) AS owed
                            FROM public.suspense_misposting_returns_due_as_of(pg_temp.t1(), ds.d, ats.at) z
                           WHERE z.receipt_id = r.id) w
     WHERE r.tenant_id = pg_temp.t1() AND r.received_on <= ds.d AND r.created_at <= ats.at
       AND h.held + l.on_ledger + o.left_it + w.owed > r.amount));
-- S4c (the other way) runs at the end, over every receipt (r12).
SELECT pg_temp.refuses_at('S5 the receipt reader needs both coordinates',
  $q$SELECT * FROM public.suspense_receipt_position_as_of(pg_temp.k('06'), DATE '2026-12-31', NULL)$q$,
  '22004', 'both given');
SELECT pg_temp.refuses_at('S5b a value written straight into the history is held to the same rule (Opus S2)',
  $q$INSERT INTO public.tenant_configuration_history (tenant_id, config_key, old_value, new_value, change_source)
     VALUES (pg_temp.t1(), 'settings.suspense_service_level_days', '10', '1000000', 'manual')$q$,
  '23514', 'tenant_configuration_history_suspense_days_check');
SELECT pg_temp.refuses_at('S5c nor 10.5',
  $q$INSERT INTO public.tenant_configuration_history (tenant_id, config_key, old_value, new_value, change_source)
     VALUES (pg_temp.t1(), 'settings.suspense_retention_days', '180', '10.5', 'manual')$q$,
  '23514', 'tenant_configuration_history_suspense_days_check');
RESET ROLE;
SELECT pg_temp.refuses_at('S6 a setting of no days',
  $q$UPDATE public.tenants SET settings = settings || '{"suspense_service_level_days": 0}'::jsonb WHERE id = pg_temp.t1()$q$,
  '23514', 'tenants_suspense_days_check');
SELECT pg_temp.refuses_at('S6b nor a fraction, nor text',
  $q$UPDATE public.tenants SET settings = settings || '{"suspense_retention_days": "180"}'::jsonb WHERE id = pg_temp.t1()$q$,
  '23514', 'tenants_suspense_days_check');
SELECT pg_temp.refuses_at('S6d nor 10000',
  $q$UPDATE public.tenants SET settings = settings || '{"suspense_retention_days": 10000}'::jsonb WHERE id = pg_temp.t1()$q$,
  '23514', 'tenants_suspense_days_check');
SELECT pg_temp.refuses_at('S6c nor 10.5',
  $q$UPDATE public.tenants SET settings = settings || '{"suspense_retention_days": 10.5}'::jsonb WHERE id = pg_temp.t1()$q$,
  '23514', 'tenants_suspense_days_check');

-- ============================================================== Y the retired program type
SELECT pg_temp.refuses_at('Y1 no new agency_pledge enrollment (a pledge is an agency_pledges row)',
  $q$INSERT INTO public.customer_program_enrollments (tenant_id, customer_id, program_type, effective_start_date, status)
     VALUES (pg_temp.t1(), '00000000-0000-4000-8000-0000000a24c1', 'agency_pledge', DATE '2026-03-01', 'pending_application')$q$,
  '23514', 'agency_pledge is retired');
SELECT pg_temp.ok('Y2 the type says so and is still not protective',
  (SELECT NOT is_disconnect_protective AND description LIKE '%v5.4.2-24%' FROM public.program_types WHERE code = 'agency_pledge'));

-- ============================================================== O history loads (the owner chooses its times)
-- r2 (Codex B4): R10 (0b), 100, recorded 03-02; returned 03-03; the return
-- undone, dated 03-04 but recorded 03-10. A payment recorded 03-05 would spend
-- the undone money before the undo was known.
INSERT INTO public.suspense_receipts (id, tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by, created_at)
VALUES (pg_temp.k('0b'), pg_temp.t1(), 'R24-000b', 100, DATE '2026-04-02', 'mail', 'internal', 'CHK-0b', pg_temp.op(), '2026-04-02 12:00+00');
INSERT INTO public.suspense_receipt_dispositions (id, tenant_id, suspense_receipt_id, kind, amount, disposed_on, instrument_reference, reason, recorded_by, created_at)
VALUES (pg_temp.k('26'), pg_temp.t1(), pg_temp.k('0b'), 'returned_to_sender', 100, DATE '2026-04-03', 'RCHK-26', 'returned', pg_temp.op(), '2026-04-03 12:00+00');
INSERT INTO public.suspense_receipt_dispositions (id, tenant_id, suspense_receipt_id, kind, amount, disposed_on, reason, recorded_by, undoes_disposition_id, created_at)
VALUES (pg_temp.k('27'), pg_temp.t1(), pg_temp.k('0b'), 'undo', -100, DATE '2026-04-04', 'check came back', pg_temp.op(), pg_temp.k('26'), '2026-04-10 12:00+00');
SELECT pg_temp.refuses_at('O1 a payment recorded before the release it spends (04-05, the undo known 04-10) is refused (Codex B4)',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by, created_at)
     VALUES (pg_temp.t1(), 'P24-O1', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-04-05', DATE '2026-04-02', 'lockbox_receipt', 100, 'check', 'mail', 'internal', 'CHK-0b',
             pg_temp.k('0b'), 'identified', pg_temp.op(), '2026-04-05 12:00+00')$q$,
  '23514', 'before a row of the receipt already recorded');
SELECT pg_temp.refuses_at('O1b nor a disposition',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, return_code, reason, recorded_by, created_at)
     VALUES (pg_temp.t1(), pg_temp.k('0b'), 'bank_returned', 100, DATE '2026-04-05', 'R01', 'x', pg_temp.op(), '2026-04-05 12:00+00')$q$,
  '23514', 'before a row of the receipt already recorded');
SELECT pg_temp.admits('O1c recorded after the undo, the payment is admitted',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by, created_at)
     VALUES (pg_temp.t1(), 'P24-O1c', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-04-05', DATE '2026-04-02', 'lockbox_receipt', 100, 'check', 'mail', 'internal', 'CHK-0b',
             pg_temp.k('0b'), 'identified', pg_temp.op(), '2026-04-11 12:00+00')$q$);
SELECT pg_temp.ok('O1d no recorded instant reads R10 below 0 (04-06 as known on 04-06: 0 held, nothing paid)',
  (SELECT held = 0 AND to_payments = 0 FROM public.suspense_receipt_position_as_of(pg_temp.k('0b'), DATE '2026-04-06', '2026-04-06 12:00+00')));
-- r3 (Codex r2 probe 02): R12 (0d): returned (28, recorded 04-03), the
-- return undone (29, dated 04-04, recorded 04-10). A payment recorded 04-05
-- whose uuid is the undo's is still ordered after the undo.
INSERT INTO public.suspense_receipts (id, tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by, created_at)
VALUES (pg_temp.k('0d'), pg_temp.t1(), 'R24-000d', 100, DATE '2026-04-02', 'mail', 'internal', 'CHK-0d', pg_temp.op(), '2026-04-02 12:00+00');
INSERT INTO public.suspense_receipt_dispositions (id, tenant_id, suspense_receipt_id, kind, amount, disposed_on, instrument_reference, reason, recorded_by, created_at)
VALUES (pg_temp.k('28'), pg_temp.t1(), pg_temp.k('0d'), 'returned_to_sender', 100, DATE '2026-04-03', 'RCHK-28', 'returned', pg_temp.op(), '2026-04-03 12:00+00');
INSERT INTO public.suspense_receipt_dispositions (id, tenant_id, suspense_receipt_id, kind, amount, disposed_on, reason, recorded_by, undoes_disposition_id, created_at)
VALUES (pg_temp.k('29'), pg_temp.t1(), pg_temp.k('0d'), 'undo', -100, DATE '2026-04-04', 'check came back', pg_temp.op(), pg_temp.k('28'), '2026-04-10 12:00+00');
SELECT pg_temp.refuses_at('O1e a payment sharing the undo''s uuid is still ordered after it (Codex r2 probe 02)',
  $q$INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by, created_at)
     VALUES (pg_temp.k('29'), pg_temp.t1(), 'P24-O1e', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-04-05', DATE '2026-04-02', 'lockbox_receipt', 100, 'check', 'mail', 'internal', 'CHK-0d',
             pg_temp.k('0d'), 'identified', pg_temp.op(), '2026-04-05 12:00+00')$q$,
  '23514', 'before a row of the receipt already recorded');
-- r3 (Opus B1, Fable B1, Codex r2 probe 03): a release is ordered too.
INSERT INTO public.suspense_receipts (id, tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by, created_at)
VALUES (pg_temp.k('0e'), pg_temp.t1(), 'R24-000e', 100, DATE '2026-04-02', 'mail', 'internal', 'CHK-0e', pg_temp.op(), '2026-04-02 12:00+00');
INSERT INTO public.suspense_receipt_dispositions (id, tenant_id, suspense_receipt_id, kind, amount, disposed_on, instrument_reference, reason, recorded_by, created_at)
VALUES (pg_temp.k('2a'), pg_temp.t1(), pg_temp.k('0e'), 'returned_to_sender', 100, DATE '2026-04-03', 'RCHK-2a', 'returned', pg_temp.op(), '2026-04-10 12:00+00');
SELECT pg_temp.refuses_at('O1f an undo recorded before what it undoes (04-05, the return recorded 04-10)',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, reason, recorded_by, undoes_disposition_id, created_at)
     VALUES (pg_temp.t1(), pg_temp.k('0e'), 'undo', -100, DATE '2026-04-04', 'x', pg_temp.op(), pg_temp.k('2a'), '2026-04-05 12:00+00')$q$,
  '23514', 'before a row of the receipt already recorded');
-- R15 (0f): a payment from it posted, then reversed as misposted, recorded 04-10.
INSERT INTO public.suspense_receipts (id, tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by, created_at)
VALUES (pg_temp.k('0f'), pg_temp.t1(), 'R24-000f', 100, DATE '2026-04-02', 'mail', 'internal', 'CHK-0f', pg_temp.op(), '2026-04-02 12:00+00');
INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system, check_number,
                             suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by, created_at)
VALUES (pg_temp.k('1b'), pg_temp.t1(), 'P24-001b', :c1, DATE '2026-04-02', DATE '2026-04-02', 'lockbox_receipt', 100, 'check', 'mail', 'internal', 'CHK-0f',
        pg_temp.k('0f'), 'identified', pg_temp.op(), '2026-04-03 12:00+00');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, created_at)
VALUES (pg_temp.k('8e'), pg_temp.t1(), :c1, DATE '2026-04-02', 'payment', 'posted', -100, 'payment', pg_temp.k('1b'), '2026-04-03 12:00+00');
UPDATE public.payments SET status = 'posted', status_cause_id = pg_temp.k('8e'), status_recorded_at = '2026-04-03 12:00+00' WHERE id = pg_temp.k('1b');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason, created_at)
VALUES (pg_temp.k('8f'), pg_temp.t1(), :c1, DATE '2026-04-04', 'adjustment', 'misposted', 100, 'payment', pg_temp.k('1b'), pg_temp.k('8e'), 'misposted', '2026-04-10 12:00+00');
UPDATE public.payments SET status = 'reversed', reversed_at = '2026-04-10 12:00+00', reversed_by = pg_temp.op(), reversed_reason = 'misposted', status_cause_id = pg_temp.k('8f'),
       status_recorded_at = '2026-04-10 12:00+00' WHERE id = pg_temp.k('1b');
SELECT pg_temp.refuses_at('O1g a misposting return recorded before the reversal (04-05, the reversal recorded 04-10; Opus B1, Fable B1)',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, reason, recorded_by, returned_payment_id, created_at)
     VALUES (pg_temp.t1(), pg_temp.k('0f'), 'misposting_returned', -100, DATE '2026-04-04', 'misposted', pg_temp.op(), pg_temp.k('1b'), '2026-04-05 12:00+00')$q$,
  '23514', 'before a row of the receipt already recorded');
SELECT pg_temp.admits('O1h recorded after it, admitted',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, reason, recorded_by, returned_payment_id, created_at)
     VALUES (pg_temp.t1(), pg_temp.k('0f'), 'misposting_returned', -100, DATE '2026-04-04', 'misposted', pg_temp.op(), pg_temp.k('1b'), '2026-04-11 12:00+00')$q$);
-- r10: the returns-due reader at recorded instants (R0f: reversal recorded
-- 04-10, return 04-11; the service level was set later, so unknown then).
SELECT pg_temp.ok('S8r the reader at recorded instants: not before the reversal is recorded, due until the return is, and an unset level is NULL, not an error',
  pg_temp.due(pg_temp.k('1b'), DATE '2026-04-30', '2026-04-05 12:00+00') = 'none'
  AND (SELECT owed = 100 AND due_since = DATE '2026-04-04' AND service_level_days IS NULL AND past_service_level IS NULL
         FROM public.suspense_misposting_returns_due_as_of(pg_temp.t1(), DATE '2026-04-30', '2026-04-10 13:00+00') x WHERE x.payment_id = pg_temp.k('1b'))
  AND pg_temp.due(pg_temp.k('1b'), DATE '2026-04-30', '2026-04-11 13:00+00') = 'none');
SELECT pg_temp.ok('S8s and by date: not before the reversal''s, not from the return''s (both 04-04), and no row for a payment not yet recorded',
  pg_temp.due(pg_temp.k('1b'), DATE '2026-04-03', '2026-04-10 13:00+00') = 'none' AND pg_temp.due(pg_temp.k('1b'), DATE '2026-04-04', '2026-04-10 13:00+00') LIKE '100%'
  AND NOT EXISTS (SELECT 1 FROM public.suspense_misposted_share_as_of(pg_temp.k('1b'), DATE '2026-04-30', '2026-04-02 13:00+00')));
-- r10 (Opus r9 S2): a bounce's recorded time is among the rows a release follows.
INSERT INTO public.suspense_receipts (id, tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by, created_at)
VALUES (pg_temp.n('b7'), pg_temp.t1(), 'R24-25b7', 100, DATE '2026-04-02', 'mail', 'internal', 'CHK-25b7', pg_temp.op(), '2026-04-02 12:00+00');
INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system, check_number,
                             suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by, created_at)
VALUES (pg_temp.n('17'), pg_temp.t1(), 'P24-2517', :c1, DATE '2026-04-02', DATE '2026-04-02', 'lockbox_receipt', 100, 'check', 'mail', 'internal', 'CHK-25b7',
        pg_temp.n('b7'), 'identified', pg_temp.op(), '2026-04-03 12:00+00');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, created_at)
VALUES (pg_temp.n('27'), pg_temp.t1(), :c1, DATE '2026-04-02', 'payment', 'posted', -100, 'payment', pg_temp.n('17'), '2026-04-03 12:00+00');
UPDATE public.payments SET status = 'posted', status_cause_id = pg_temp.n('27'), status_recorded_at = '2026-04-03 12:00+00' WHERE id = pg_temp.n('17');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason, created_at)
VALUES (pg_temp.n('37'), pg_temp.t1(), :c1, DATE '2026-04-03', 'adjustment', 'misposted', 60, 'payment', pg_temp.n('17'), pg_temp.n('27'), 'misposted', '2026-04-04 12:00+00'),
       (pg_temp.n('47'), pg_temp.t1(), :c1, DATE '2026-04-03', 'nsf', 'bank', 40, 'payment', pg_temp.n('17'), pg_temp.n('27'), NULL, '2026-04-04 12:00+00');
UPDATE public.payments SET status = 'nsf', nsf_date = DATE '2026-04-03', status_cause_id = pg_temp.n('47'), status_recorded_at = '2026-04-10 12:00+00' WHERE id = pg_temp.n('17');
SELECT pg_temp.refuses_at('O1i a misposting return recorded before the bounce (04-05, the bounce recorded 04-10)',
  $q$INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, reason, recorded_by, returned_payment_id, created_at)
     VALUES (pg_temp.t1(), pg_temp.n('b7'), 'misposting_returned', -60, DATE '2026-04-04', 'misposted', pg_temp.op(), pg_temp.n('17'), '2026-04-05 12:00+00')$q$,
  '23514', 'before a row of the receipt already recorded');
-- r11 (Fable r10 S2): a receipt's payment is not born ended.
INSERT INTO public.suspense_receipts (id, tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by, created_at)
VALUES (pg_temp.n('c7'), pg_temp.t1(), 'R24-25c7', 100, DATE '2026-04-02', 'mail', 'internal', 'CHK-25c7', pg_temp.op(), '2026-04-02 12:00+00');
SELECT pg_temp.refuses_at('O7 a load of a receipt''s payment born reversed',
  $q$INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by, created_at, status, status_recorded_at, reversed_at, reversed_by, reversed_reason)
     VALUES (gen_random_uuid(), pg_temp.t1(), 'P24-O7 ', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-04-02', DATE '2026-04-02', 'lockbox_receipt', 100, 'check', 'mail', 'internal', 'CHK-25c7',
             pg_temp.n('c7'), 'identified', pg_temp.op(), '2026-04-03 12:00+00', 'reversed', '2026-04-04 12:00+00', '2026-04-04 12:00+00', pg_temp.op(), 'load')$q$,
  '23514', 'load it pending and move it');
SELECT pg_temp.refuses_at('O7b nor born nsf',
  $q$INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by, created_at, status, status_recorded_at, nsf_date)
     VALUES (gen_random_uuid(), pg_temp.t1(), 'P24-O7b', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-04-02', DATE '2026-04-02', 'lockbox_receipt', 100, 'check', 'mail', 'internal', 'CHK-25c7',
             pg_temp.n('c7'), 'identified', pg_temp.op(), '2026-04-03 12:00+00', 'nsf', '2026-04-04 12:00+00', DATE '2026-04-04')$q$,
  '23514', 'load it pending and move it');
SELECT pg_temp.refuses_at('O7c nor born posted (Fable r11 S1: no posting entry could follow)',
  $q$INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by, created_at, status, status_recorded_at)
     VALUES (gen_random_uuid(), pg_temp.t1(), 'P24-O7c', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-04-02', DATE '2026-04-02', 'lockbox_receipt', 100, 'check', 'mail', 'internal', 'CHK-25c7',
             pg_temp.n('c7'), 'identified', pg_temp.op(), '2026-04-03 12:00+00', 'posted', '2026-04-04 12:00+00')$q$,
  '23514', 'load it pending and move it');
-- r11 (Opus r10 S2): a code counts from its move's recorded time.
INSERT INTO public.suspense_receipts (id, tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by, created_at)
VALUES (pg_temp.n('c8'), pg_temp.t1(), 'R24-25c8', 100, DATE '2026-04-02', 'mail', 'internal', 'CHK-25c8', pg_temp.op(), '2026-04-02 12:00+00');
INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system, check_number,
                             suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by, created_at)
VALUES (pg_temp.n('61'), pg_temp.t1(), 'P24-2561', :c1, DATE '2026-04-02', DATE '2026-04-02', 'lockbox_receipt', 100, 'check', 'mail', 'internal', 'CHK-25c8',
        pg_temp.n('c8'), 'identified', pg_temp.op(), '2026-04-03 12:00+00');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, created_at)
VALUES (pg_temp.n('62'), pg_temp.t1(), :c1, DATE '2026-04-02', 'payment', 'posted', -100, 'payment', pg_temp.n('61'), '2026-04-03 12:00+00');
UPDATE public.payments SET status = 'posted', status_cause_id = pg_temp.n('62'), status_recorded_at = '2026-04-03 12:00+00' WHERE id = pg_temp.n('61');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason, created_at)
VALUES (pg_temp.n('63'), pg_temp.t1(), :c1, DATE '2026-04-03', 'adjustment', 'm', 100, 'payment', pg_temp.n('61'), pg_temp.n('62'), 'm', '2026-04-04 12:00+00');
UPDATE public.payments SET status = 'reversed', reversed_at = '2026-04-10 12:00+00', reversed_by = pg_temp.op(), reversed_reason = 'm', return_code = 'R10', status_cause_id = pg_temp.n('63'),
       status_recorded_at = '2026-04-10 12:00+00' WHERE id = pg_temp.n('61');
INSERT INTO public.suspense_receipts (id, tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by, created_at)
VALUES (pg_temp.n('c9'), pg_temp.t1(), 'R24-25c9', 100, DATE '2026-04-02', 'mail', 'internal', 'CHK-25c9', pg_temp.op(), '2026-04-02 12:00+00');
INSERT INTO public.payments (id, tenant_id, payment_number, customer_id, payment_date, effective_date, effective_date_method, amount, payment_method, channel, source_system, check_number,
                             suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by, created_at)
VALUES (pg_temp.n('64'), pg_temp.t1(), 'P24-2564', :c1, DATE '2026-04-02', DATE '2026-04-02', 'lockbox_receipt', 100, 'check', 'mail', 'internal', 'CHK-25c9',
        pg_temp.n('c9'), 'identified', pg_temp.op(), '2026-04-03 12:00+00');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, created_at)
VALUES (pg_temp.n('65'), pg_temp.t1(), :c1, DATE '2026-04-02', 'payment', 'posted', -100, 'payment', pg_temp.n('64'), '2026-04-03 12:00+00');
UPDATE public.payments SET status = 'posted', status_cause_id = pg_temp.n('65'), status_recorded_at = '2026-04-03 12:00+00' WHERE id = pg_temp.n('64');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason, created_at)
VALUES (pg_temp.n('66'), pg_temp.t1(), :c1, DATE '2026-04-03', 'adjustment', 'm', 100, 'payment', pg_temp.n('64'), pg_temp.n('65'), 'm', '2026-04-04 12:00+00');
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason, created_at)
VALUES (pg_temp.n('67'), pg_temp.t1(), :c1, DATE '2026-04-03', 'adjustment', 'm', -100, 'payment', pg_temp.n('64'), pg_temp.n('66'), 'm', '2026-04-08 12:00+00');
SELECT pg_temp.ok('S8yb an undo counts from when it was recorded (dated with its reversal, recorded four days later)',
  pg_temp.due(pg_temp.n('64'), DATE '2026-04-30', '2026-04-05 12:00+00') = '100.00 since 2026-04-03' AND pg_temp.due(pg_temp.n('64'), DATE '2026-04-30', '2026-04-08 13:00+00') = 'none');
SELECT pg_temp.ok('S8y a code written with the move counts from the move''s recorded time: listed before it, not after (Opus r10 S2)',
  pg_temp.due(pg_temp.n('61'), DATE '2026-04-30', '2026-04-05 12:00+00') = '100.00 since 2026-04-03' AND pg_temp.due(pg_temp.n('61'), DATE '2026-04-30', '2026-04-10 13:00+00') = 'none');
-- r4 (Fable r3 S1): a history load's payment born voided, its void after
-- its insert, is not ordered after its own void.
INSERT INTO public.suspense_receipts (id, tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by, created_at)
VALUES (pg_temp.k('12'), pg_temp.t1(), 'R24-0012', 100, DATE '2026-04-02', 'mail', 'internal', 'CHK-12', pg_temp.op(), '2026-04-02 12:00+00');
SELECT pg_temp.admits('O4 a payment loaded already voided (voided 04-04, recorded 04-03)',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, channel, source_system, check_number,
                                  suspense_receipt_id, suspense_resolution_reason, suspense_resolved_by, created_at, status, status_recorded_at)
     VALUES (pg_temp.t1(), 'P24-O4', '00000000-0000-4000-8000-0000000a24c1', DATE '2026-04-02', 100, 'check', 'mail', 'internal', 'CHK-12',
             pg_temp.k('12'), 'identified', pg_temp.op(), '2026-04-03 12:00+00', 'voided', '2026-04-04 12:00+00')$q$);
-- r2 (Codex B6): clocks.
SELECT pg_temp.refuses_at('O2 a receipt recorded at infinity',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by, created_at)
     VALUES (pg_temp.t1(), 'R24-O2', 5, DATE '2026-04-02', 'mail', 'internal', '1', pg_temp.op(), 'infinity')$q$,
  '23514', 'a finite time already reached');
SELECT pg_temp.refuses_at('O2e or at -infinity (it would read as known before every other row)',
  $q$INSERT INTO public.suspense_receipt_candidates (tenant_id, suspense_receipt_id, customer_id, basis, recorded_by, created_at)
     VALUES (pg_temp.t1(), pg_temp.k('0b'), '00000000-0000-4000-8000-0000000a24c1', 'operator', pg_temp.op(), '-infinity')$q$,
  '23514', 'a finite time already reached');
SELECT pg_temp.refuses_at('O2b or in the future',
  $q$INSERT INTO public.agency_pledges (tenant_id, customer_id, agency_id, amount, pledged_on, received_on, form, recorded_by, created_at)
     VALUES (pg_temp.t1(), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('41'), 5, DATE '2026-04-02', DATE '2026-04-02', 'written', pg_temp.op(), clock_timestamp() + interval '1 day')$q$,
  '23514', 'a finite time already reached');
SELECT pg_temp.refuses_at('O2c a receipt dated -infinity (tally_app could reach it with no closed period)',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by)
     VALUES (pg_temp.t2(), 'R24-O2c', 5, '-infinity', 'mail', 'internal', '1', '00000000-0000-4000-8000-0000000a24b2')$q$,
  '23514', 'suspense_receipts_dates_check');
SELECT pg_temp.refuses_at('O2d a pledge dated -infinity',
  $q$INSERT INTO public.agency_pledges (tenant_id, customer_id, agency_id, amount, pledged_on, received_on, form, recorded_by)
     VALUES (pg_temp.t1(), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('41'), 5, '-infinity', '-infinity', 'written', pg_temp.op())$q$,
  '22004', 'a finite date');
SELECT pg_temp.refuses_at('O3 a superuser''s pledge for another tenant''s customer (Opus N2)',
  $q$SET LOCAL session_replication_role = replica;
     INSERT INTO public.agency_pledges (tenant_id, customer_id, agency_id, amount, pledged_on, received_on, form, recorded_by)
     VALUES (pg_temp.t1(), '00000000-0000-4000-8000-0000000a24c9', pg_temp.k('41'), 5, DATE '2026-04-02', DATE '2026-04-02', 'written', pg_temp.op())$q$,
  '23503', 'not visible in this tenant');

SELECT pg_temp.refuses_at('O3b a superuser''s disposition of another tenant''s receipt, foreign keys off (Opus r2 N)',
  $q$SET LOCAL session_replication_role = replica;
     INSERT INTO public.suspense_receipt_dispositions (tenant_id, suspense_receipt_id, kind, amount, disposed_on, return_code, reason, recorded_by)
     VALUES (pg_temp.t2(), pg_temp.k('06'), 'bank_returned', 1, DATE '2026-04-02', 'R01', 'x', '00000000-0000-4000-8000-0000000a24b2')$q$,
  '23503', 'not visible in this tenant');
SELECT pg_temp.refuses_at('O3c and a pledge event of another tenant''s pledge',
  $q$SET LOCAL session_replication_role = replica;
     INSERT INTO public.agency_pledge_events (tenant_id, agency_pledge_id, event, event_on, reason, recorded_by)
     VALUES (pg_temp.t2(), pg_temp.k('56'), 'withdrawn', (now() AT TIME ZONE 'UTC')::date, 'x', '00000000-0000-4000-8000-0000000a24b2')$q$,
  '23503', 'not visible in this tenant');

-- ============================================================== D the freeze
SET ROLE tally_close;
UPDATE public.accounting_close_heads SET closed_through = DATE '2026-03-31' WHERE tenant_id = '00000000-0000-4000-8000-0000000a24a1';
RESET ROLE;
SET ROLE tally_app;
SELECT set_config('app.user_id', '00000000-0000-4000-8000-0000000a24b1', true);
SELECT pg_temp.refuses_at('D1 a receipt dated in a closed period (-22 P2)',
  $q$SELECT pg_temp.rcpt(gen_random_uuid(), 5, DATE '2026-03-31')$q$,
  '23514', 'a closed period is frozen');
SELECT pg_temp.refuses_at('D2 a disposition dated in a closed period',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('06'), 'returned_to_sender', 5, DATE '2026-03-31')$q$,
  '23514', 'a closed period is frozen');
SELECT pg_temp.admits('D3 one dated after it',
  $q$SELECT pg_temp.disp(NULL, pg_temp.k('06'), 'returned_to_sender', 5, DATE '2026-04-01')$q$);
SELECT pg_temp.refuses_at('D4 a payment from a receipt dated in the closed period is refused',
  $q$SELECT pg_temp.fromr(gen_random_uuid(), gen_random_uuid(), pg_temp.k('06'), '00000000-0000-4000-8000-0000000a24c2', 5)$q$,
  '23514', 'a closed period is frozen');
SELECT pg_temp.admits('D4b money identified after the close is posted in the open period, effective the day it came (03-20)',
  $q$SELECT pg_temp.fromr(pg_temp.k('17'), pg_temp.k('87'), pg_temp.k('06'), '00000000-0000-4000-8000-0000000a24c2', 65, true, NULL, DATE '2026-04-02')$q$);
SELECT pg_temp.ok('D4c R6 holds 0 (65 to C2, 5 returned); the payment is effective 03-20',
  pg_temp.held(pg_temp.k('06')) = 0
  AND (SELECT effective_date = DATE '2026-03-20' FROM public.payments WHERE id = pg_temp.k('17')));
RESET ROLE;

-- ============================================================== T tenants
SET ROLE tally_app;
SELECT set_config('app.user_id', '00000000-0000-4000-8000-0000000a24b2', true);
SELECT pg_temp.ok('T1 T2''s operator sees none of T1''s receipts, candidates, dispositions, agencies, agreements, pledges or events',
  NOT EXISTS (SELECT 1 FROM public.suspense_receipts) AND NOT EXISTS (SELECT 1 FROM public.suspense_receipt_candidates)
  AND NOT EXISTS (SELECT 1 FROM public.suspense_receipt_dispositions) AND NOT EXISTS (SELECT 1 FROM public.assistance_agencies)
  AND NOT EXISTS (SELECT 1 FROM public.assistance_agency_agreements) AND NOT EXISTS (SELECT 1 FROM public.agency_pledges)
  AND NOT EXISTS (SELECT 1 FROM public.agency_pledge_events));
SELECT pg_temp.refuses_at('T2 nor writes one under T1',
  $q$INSERT INTO public.assistance_agencies (tenant_id, name, program_kind, recorded_by)
     VALUES (pg_temp.t1(), 'Sneaky', 'charity', '00000000-0000-4000-8000-0000000a24b2')$q$,
  '42501', 'row-level security');
INSERT INTO public.assistance_agencies (id, tenant_id, name, program_kind, recorded_by)
VALUES (pg_temp.k('49'), pg_temp.t2(), 'T2 Agency', 'charity', '00000000-0000-4000-8000-0000000a24b2');
SELECT pg_temp.refuses_at('T3 a T2 pledge naming T1''s customer',
  $q$INSERT INTO public.agency_pledges (tenant_id, customer_id, agency_id, amount, pledged_on, received_on, form, recorded_by)
     VALUES (pg_temp.t2(), '00000000-0000-4000-8000-0000000a24c1', pg_temp.k('49'), 10, DATE '2026-04-01', DATE '2026-04-01', 'written', '00000000-0000-4000-8000-0000000a24b2')$q$,
  '23503', 'agency_pledges_customer_fkey');
SELECT pg_temp.refuses_at('T4 a T2 payment naming T1''s agency',
  $q$INSERT INTO public.payments (tenant_id, payment_number, customer_id, payment_date, amount, payment_method, payer_class, agency_id)
     VALUES (pg_temp.t2(), 'T24-4', '00000000-0000-4000-8000-0000000a24c9', DATE '2026-04-01', 1, 'check', 'agency', pg_temp.k('41'))$q$,
  '23503', 'payments_agency_fkey');
SELECT pg_temp.refuses_at('T5 a T2 pledge naming T1''s agency',
  $q$INSERT INTO public.agency_pledges (tenant_id, customer_id, agency_id, amount, pledged_on, received_on, form, recorded_by)
     VALUES (pg_temp.t2(), '00000000-0000-4000-8000-0000000a24c9', pg_temp.k('41'), 10, DATE '2026-04-01', DATE '2026-04-01', 'written', '00000000-0000-4000-8000-0000000a24b2')$q$,
  '23503', 'agency_pledges_agency_fkey');
SELECT pg_temp.refuses_at('T6 a receipt recorded by another tenant''s user',
  $q$INSERT INTO public.suspense_receipts (tenant_id, receipt_number, amount, received_on, channel, source_system, check_number, recorded_by)
     VALUES (pg_temp.t2(), 'R24-T6', 5, DATE '2026-04-01', 'mail', 'internal', '1', '00000000-0000-4000-8000-0000000a24b1')$q$,
  '23503', 'suspense_receipts_recorded_by_fkey');
RESET ROLE;

-- ============================================================== I invariants
SELECT pg_temp.admits('I1 the invariants hold as applied',
  $q$SELECT public.assert_suspense_pledge_guard_invariants()$q$);
SELECT pg_temp.refuses_at('I2 a guard switched off',
  $q$ALTER TABLE public.suspense_receipt_dispositions DISABLE TRIGGER enforce_suspense_disposition;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'enforce_suspense_disposition');
SELECT pg_temp.refuses_at('I3 a grant widened',
  $q$GRANT UPDATE (amount) ON public.suspense_receipts TO tally_app;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'suspense_receipts');
SELECT pg_temp.refuses_at('I4 a second policy',
  $q$CREATE POLICY wide ON public.agency_pledges USING (true);
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'another policy beside it');
SELECT pg_temp.refuses_at('I5 RLS forced off',
  $q$ALTER TABLE public.agency_pledges NO FORCE ROW LEVEL SECURITY;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'agency_pledges');
SELECT pg_temp.refuses_at('I6 a single-column key between tenant tables (R-12)',
  $q$ALTER TABLE public.agency_pledges ADD CONSTRAINT stray_fk FOREIGN KEY (agency_id) REFERENCES public.assistance_agencies(id);
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'stray_fk');
-- r2 (Codex S1, Opus S1, Fable S1): what the invariant now pins.
SELECT pg_temp.refuses_at('I8 a CHECK dropped (payments_agency_check)',
  $q$ALTER TABLE public.payments DROP CONSTRAINT payments_agency_check;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'payments_agency_check');
SELECT pg_temp.refuses_at('I8b a key dropped (payments_suspense_receipt_fkey)',
  $q$ALTER TABLE public.payments DROP CONSTRAINT payments_suspense_receipt_fkey;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'payments_suspense_receipt_fkey');
SELECT pg_temp.refuses_at('I8c the settings CHECK on the history dropped',
  $q$ALTER TABLE public.tenant_configuration_history DROP CONSTRAINT tenant_configuration_history_suspense_days_check;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'tenant_configuration_history_suspense_days_check');
SELECT pg_temp.refuses_at('I8d a unique index dropped',
  $q$DROP INDEX public.suspense_receipts_provider_transaction_once;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'suspense_receipts_provider_transaction_once');
SELECT pg_temp.refuses_at('I8e a stamp grant revoked',
  $q$REVOKE UPDATE (status) ON public.assistance_agencies FROM tally_app;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'lost an UPDATE grant');
SELECT pg_temp.refuses_at('I8f the cap''s body replaced',
  $q$CREATE OR REPLACE FUNCTION public.check_suspense_receipt_cap(p_receipt_id uuid) RETURNS void LANGUAGE plpgsql STABLE SET search_path = public, pg_temp AS $b$ BEGIN RETURN; END; $b$;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'check_suspense_receipt_cap');
SELECT pg_temp.refuses_at('I8g the recorded-at guard switched off on one table',
  $q$ALTER TABLE public.agency_pledges DISABLE TRIGGER b_enforce_recorded_at;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'b_enforce_recorded_at');
-- r3 (Opus S1, Fable S1, Codex r2 probe 06).
SELECT pg_temp.refuses_at('I9 the READ COMMITTED pin''s body replaced',
  $q$CREATE OR REPLACE FUNCTION public.suspense_require_read_committed(p_what text) RETURNS void LANGUAGE plpgsql STABLE SET search_path = public, pg_temp AS $b$ BEGIN RETURN; END; $b$;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'suspense_require_read_committed');
SELECT pg_temp.refuses_at('I9b a guard''s volatility changed',
  $q$ALTER FUNCTION public.check_provider_transaction_once(uuid, text, text, numeric, uuid, boolean) STABLE;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'volatility, security or settings');
SELECT pg_temp.refuses_at('I9c a function''s search_path pin removed',
  $q$ALTER FUNCTION public.cash_money_agency(uuid, uuid) RESET search_path;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'volatility, security or settings');
SELECT pg_temp.refuses_at('I9d tally_app''s EXECUTE on a helper revoked',
  $q$REVOKE EXECUTE ON FUNCTION public.suspense_today_latest() FROM tally_app;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'lost EXECUTE');
SELECT pg_temp.refuses_at('I9d2 a helper its guards call dropped (r6, Codex r6 S2: -23''s lock key, not body-pinned here)',
  $q$DROP FUNCTION public.cash_source_lock_key(text, uuid);
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'cash_source_lock_key');
SELECT pg_temp.refuses_at('I9e a NOT NULL dropped',
  $q$ALTER TABLE public.agency_pledges ALTER COLUMN amount DROP NOT NULL;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'lost NOT NULL');
SELECT pg_temp.refuses_at('I7 the payments write-once guard switched off',
  $q$ALTER TABLE public.payments DISABLE TRIGGER enforce_payment_suspense_pledge;
     SELECT public.assert_suspense_pledge_guard_invariants()$q$,
  '0LP01', 'enforce_payment_suspense_pledge');

-- r10 (Codex r9 S1), r12 (Codex r11 S1, Opus r11 N2, Fable r11 N1): money is
-- never in no place. For every receipt of T1, at every date anything of T1 is
-- dated on (positions step only there), read now: what it holds, what its
-- payments hold on the ledger or before their posting entry's date (r13:
-- whatever their status; Codex r12 S1, Opus r12 S1), what left it to a sender, a bank or
-- a state, what is owed back to it, and what the bank took equal the receipt.
-- The bank's part walks each payment's posting tree once, by link: every row
-- in or under the first nsf row that takes money, once; and a payment ended
-- reversed with a code is the bank's whole share.
SELECT pg_temp.ok('S4c conservation, the other way: no receipt''s money is in no place (every receipt of T1, every date anything is dated, read now)',
  NOT EXISTS (
    WITH RECURSIVE tree AS (
        SELECT l.id, p.suspense_receipt_id AS rid, l.transaction_date, l.amount, false AS under_nsf
          FROM public.payments p JOIN public.account_ledger l
            ON l.reference_type = 'payment' AND l.reference_id = p.id AND l.reverses_ledger_entry_id IS NULL AND l.transaction_type IN ('payment', 'deposit')
         WHERE p.suspense_receipt_id IS NOT NULL AND p.tenant_id = pg_temp.t1()
        UNION ALL
        SELECT c.id, t.rid, c.transaction_date, c.amount, t.under_nsf OR (c.transaction_type = 'nsf' AND c.amount > 0)
          FROM tree t JOIN public.account_ledger c ON c.reverses_ledger_entry_id = t.id
    ), ds AS (
      SELECT received_on AS d FROM public.suspense_receipts WHERE tenant_id = pg_temp.t1()
      UNION SELECT payment_date FROM public.payments WHERE tenant_id = pg_temp.t1()
      UNION SELECT disposed_on FROM public.suspense_receipt_dispositions WHERE tenant_id = pg_temp.t1()
      UNION SELECT transaction_date FROM public.account_ledger WHERE tenant_id = pg_temp.t1()
    ), due AS (
      SELECT ds.d, z.receipt_id, sum(z.owed) AS owed
        FROM ds CROSS JOIN LATERAL public.suspense_misposting_returns_due_as_of(pg_temp.t1(), ds.d, clock_timestamp()) z
       GROUP BY ds.d, z.receipt_id
    )
    SELECT 1 FROM public.suspense_receipts r CROSS JOIN ds
      CROSS JOIN LATERAL (SELECT coalesce((SELECT x.held FROM public.suspense_receipt_position_as_of(r.id, ds.d, clock_timestamp()) x), 0)
             + coalesce((SELECT sum(y.received) FROM public.payments p CROSS JOIN LATERAL public.payment_position_as_of(p.id, ds.d, clock_timestamp()) y WHERE p.suspense_receipt_id = r.id), 0)
             + coalesce((SELECT sum(p.amount) FROM public.payments p
                           WHERE p.suspense_receipt_id = r.id AND p.status <> 'voided' AND p.payment_date <= ds.d
                             AND NOT EXISTS (SELECT 1 FROM public.account_ledger e
                                              WHERE e.reference_type = 'payment' AND e.reference_id = p.id AND e.reverses_ledger_entry_id IS NULL
                                                AND e.transaction_type IN ('payment', 'deposit') AND e.transaction_date <= ds.d)), 0)
             + coalesce((SELECT sum(x.amount) FROM public.suspense_receipt_dispositions x WHERE x.suspense_receipt_id = r.id AND x.kind <> 'misposting_returned' AND x.disposed_on <= ds.d), 0)
             + coalesce((SELECT w.owed FROM due w WHERE w.d = ds.d AND w.receipt_id = r.id), 0)
             + coalesce((SELECT sum(t.amount) FROM tree t WHERE t.rid = r.id AND t.under_nsf AND t.transaction_date <= ds.d), 0)
             + coalesce((SELECT sum(y.share) FROM public.payments p CROSS JOIN LATERAL public.suspense_misposted_share_as_of(p.id, ds.d, clock_timestamp()) y
                           WHERE p.suspense_receipt_id = r.id AND p.status = 'reversed' AND p.return_code IS NOT NULL), 0) AS total) t
     WHERE r.tenant_id = pg_temp.t1() AND r.received_on <= ds.d AND t.total <> r.amount));
ROLLBACK;

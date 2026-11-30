BEGIN;
SET LOCAL search_path = '';
CREATE OR REPLACE FUNCTION public.enforce_late_fee_line() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
DECLARE
    c public.adhoc_charges%ROWTYPE;
BEGIN
    IF NEW.charge_type NOT IN ('late_fee', 'penalty') THEN
        IF NEW.adhoc_charge_id IS NOT NULL AND public.collections_is_late_fee_charge(NEW.adhoc_charge_id) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('bill line on bill %s: charge %s is a late fee; it is billed only as a late_fee or penalty line, not %s [A15] (v5.4.2-26)',
                                 NEW.invoice_id, NEW.adhoc_charge_id, NEW.charge_type),
                ERRCODE = 'check_violation';
        END IF;
        RETURN NEW;
    END IF;
    IF NEW.adhoc_charge_id IS NOT NULL THEN
        PERFORM public.collections_late_fee_lock(NEW.adhoc_charge_id, 'a late-fee bill line');
    END IF;
    SELECT x.* INTO c FROM public.adhoc_charges x JOIN public.invoices i ON i.id = NEW.invoice_id
     WHERE x.id = NEW.adhoc_charge_id AND x.collections_decision_id IS NOT NULL
       AND x.tenant_id = NEW.tenant_id AND x.customer_id = i.customer_id
       FOR SHARE OF x;
    IF NOT FOUND THEN
        RAISE EXCEPTION USING
            MESSAGE = format('bill line on bill %s: a %s line bills its late-fee charge (adhoc_charge_id), which cites its late_fee decision; %s does not [A1] (v5.4.2-26)',
                             NEW.invoice_id, NEW.charge_type, coalesce(NEW.adhoc_charge_id::text, 'no charge')),
            ERRCODE = 'check_violation';
    END IF;
    IF c.status IN ('void', 'waived', 'void_pending_rebill') OR NEW.amount IS DISTINCT FROM c.amount THEN
        RAISE EXCEPTION USING
            MESSAGE = format('bill line on bill %s: late-fee charge %s is %s for %s — a line bills a standing charge at its amount, not %s [A12] (v5.4.2-26)',
                             NEW.invoice_id, c.charge_number, c.status, c.amount, NEW.amount),
            ERRCODE = 'check_violation';
    END IF;
    IF EXISTS (SELECT 1 FROM public.invoice_line_items l JOIN public.invoices i ON i.id = l.invoice_id
                WHERE l.adhoc_charge_id = c.id AND l.id IS DISTINCT FROM NEW.id AND i.status <> 'void')
       OR (c.status = 'billed' AND c.billed_on_invoice_id IS DISTINCT FROM NEW.invoice_id
           AND EXISTS (SELECT 1 FROM public.invoices i WHERE i.id = c.billed_on_invoice_id AND i.status <> 'void')) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('bill line on bill %s: late-fee charge %s is already billed on a bill that is not void — a charge is billed once [A12] (v5.4.2-26)',
                             NEW.invoice_id, c.charge_number),
            ERRCODE = 'check_violation';
    END IF;
    IF public.collections_late_fee_net(c.id) <> 0 THEN
        RAISE EXCEPTION USING
            MESSAGE = format('bill line on bill %s: late-fee charge %s already stands on the ledger as its own late fee, or is written off there — a charge reaches the account by one route, its posting or a bill line [A14] (v5.4.2-26)',
                             NEW.invoice_id, c.charge_number),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.enforce_late_fee_ledger() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
DECLARE
    c        public.adhoc_charges%ROWTYPE;
    r        public.account_ledger%ROWTYPE;
    v_charge uuid;
    v_net    numeric;
    v_off    numeric;
    v_add    numeric;
    v_what   text;
BEGIN
    IF NEW.transaction_type = 'late_fee' AND NEW.reverses_ledger_entry_id IS NULL THEN
        -- A posting: it must name its gated charge.
        IF NEW.reference_type = 'adhoc_charge' AND NEW.reference_id IS NOT NULL THEN
            PERFORM public.collections_late_fee_lock(NEW.reference_id, 'a late-fee ledger posting');
        END IF;
        SELECT x.* INTO c FROM public.adhoc_charges x
         WHERE NEW.reference_type = 'adhoc_charge' AND x.id = NEW.reference_id AND x.collections_decision_id IS NOT NULL
           AND x.tenant_id = NEW.tenant_id AND x.customer_id = NEW.customer_id
           FOR SHARE;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING
                MESSAGE = format('ledger row %s: a late fee posts its late-fee charge (reference_type adhoc_charge), which cites its late_fee decision; %s %s does not [A13] (v5.4.2-26)',
                                 NEW.id, coalesce(NEW.reference_type, 'no reference'), coalesce(NEW.reference_id::text, '')),
                ERRCODE = 'check_violation';
        END IF;
        IF NEW.amount IS DISTINCT FROM c.amount THEN
            RAISE EXCEPTION USING
                MESSAGE = format('ledger row %s: late-fee charge %s is for %s — a late fee posts its charge at its amount, not %s [A13] (v5.4.2-26)',
                                 NEW.id, c.charge_number, c.amount, NEW.amount),
                ERRCODE = 'check_violation';
        END IF;
        v_add  := NEW.amount;
        v_what := 'posting';
    ELSIF NEW.reverses_ledger_entry_id IS NOT NULL AND NEW.amount > 0 THEN
        -- A row adding to an entry's tree: a late-fee posting's tree only.
        SELECT x.* INTO r FROM public.account_ledger x WHERE x.id = public.ledger_tree_root(NEW.reverses_ledger_entry_id);
        IF NOT FOUND OR r.transaction_type <> 'late_fee' OR r.reference_type IS DISTINCT FROM 'adhoc_charge' THEN
            -- Nested, so a writer that names no charge (tally_void's
            -- invoice_void rows) never calls the helper.
            IF NEW.reference_type = 'adhoc_charge' AND NEW.reference_id IS NOT NULL THEN
                IF public.collections_is_late_fee_charge(NEW.reference_id) THEN
                    RAISE EXCEPTION USING
                        MESSAGE = format('ledger row %s: charge %s is a late fee; a ledger row names it only as its late_fee posting or within that posting''s reversal tree [A15] (v5.4.2-26)',
                                         NEW.id, NEW.reference_id),
                        ERRCODE = 'check_violation';
                END IF;
            END IF;
            RETURN NEW;
        END IF;
        -- r6 (Codex S1, Opus S1, Fable S2): a row in this tree that names a
        -- charge names the tree's own [A15].
        IF NEW.reference_type = 'adhoc_charge' AND NEW.reference_id IS DISTINCT FROM r.reference_id THEN
            RAISE EXCEPTION USING
                MESSAGE = format('ledger row %s: it is filed in late-fee posting %s''s tree, of charge %s, and names charge %s — a row in a late-fee posting''s tree names that charge or none [A15] (v5.4.2-26)',
                                 NEW.id, r.id, r.reference_id, coalesce(NEW.reference_id::text, 'no charge')),
                ERRCODE = 'check_violation';
        END IF;
        PERFORM public.collections_late_fee_lock(r.reference_id, 'a row restoring a late-fee posting');
        SELECT x.* INTO c FROM public.adhoc_charges x WHERE x.id = r.reference_id FOR SHARE;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING
                MESSAGE = format('ledger row %s: late-fee posting %s names charge %s, which is not found — refused [A13] (v5.4.2-26)', NEW.id, r.id, r.reference_id),
                ERRCODE = 'check_violation';
        END IF;
        -- r6 (by position, not by type): a row filed beneath a negative
        -- write-off (its recovery, or a row restoring a recovery taken back)
        -- moves written-off money back onto the ledger: what the charge holds
        -- does not change. How much may come back is -23's cap on the
        -- write-off's whole tree (between 0 and minus the write-off), which
        -- refuses a recovery beyond it. Any other positive row adds its
        -- amount.
        v_add  := NEW.amount;
        v_what := 'restoration';
    ELSE
        -- Anything else adds nothing to a late fee; it may not name one.
        -- Nested, so a writer that names no charge never calls the helper.
        IF NEW.reference_type = 'adhoc_charge' AND NEW.reference_id IS NOT NULL THEN
            IF public.collections_is_late_fee_charge(NEW.reference_id)
               AND (NEW.reverses_ledger_entry_id IS NULL
                    OR NOT EXISTS (SELECT 1 FROM public.account_ledger x
                                    WHERE x.id = public.ledger_tree_root(NEW.reverses_ledger_entry_id)
                                      AND x.transaction_type = 'late_fee' AND x.reference_type = 'adhoc_charge' AND x.reference_id = NEW.reference_id)) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('ledger row %s: charge %s is a late fee; a ledger row names it only as its late_fee posting or within that posting''s reversal tree [A15] (v5.4.2-26)',
                                     NEW.id, NEW.reference_id),
                    ERRCODE = 'check_violation';
            END IF;
        END IF;
        RETURN NEW;
    END IF;
    -- A posting or a restoration of charge c, under its lock.
    v_net := public.collections_late_fee_net(c.id);
    v_off := public.collections_late_fee_written_off(c.id);
    IF c.status IN ('void', 'waived', 'void_pending_rebill') OR v_net + v_add > c.amount THEN
        RAISE EXCEPTION USING
            MESSAGE = format('ledger row %s (a %s): late-fee charge %s is %s for %s, of which %s stands on the ledger and %s is written off — a late fee stands only for a standing charge, and never more of it than its amount [A13] (v5.4.2-26)',
                             NEW.id, v_what, c.charge_number, c.status, c.amount, v_net, v_off),
            ERRCODE = 'check_violation';
    END IF;
    IF c.status = 'billed'
       OR EXISTS (SELECT 1 FROM public.invoice_line_items l JOIN public.invoices i ON i.id = l.invoice_id
                   WHERE l.adhoc_charge_id = c.id AND i.status <> 'void') THEN
        RAISE EXCEPTION USING
            MESSAGE = format('ledger row %s (a %s): late-fee charge %s is billed, or is a line on a bill that is not void — a charge reaches the account by one route, its posting or a bill line [A14] (v5.4.2-26)',
                             NEW.id, v_what, c.charge_number),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;

INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due) VALUES ('00000000-0000-4000-8000-0077000003f0', '00000000-0000-4000-8000-0000000026f0', 'OP6-I8', '00000000-0000-4000-8000-0000000026f2', '00000000-0000-4000-8000-0000000026f3', DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00);
INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class) VALUES ('00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0077000003f0', 0, 'gas', 'base_charge', 'Gas service', 60.00, 60.00, 'regulated');
INSERT INTO public.invoice_calculation_snapshots (tenant_id, invoice_id, valid_at, recorded_at, snapshot_schema_version, formula_version, rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items) VALUES ('00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0077000003f0', DATE '2026-02-28', now(), 'v1', 'op6', '{"rate_schedule_id":null,"rate_schedule_version_id":null,"rate_schedule_code":null,"customer_type":null,"partial_period_policy":null,"items":[]}', '{"pga_factor":null,"btu_factor":null,"pressure_factor":null,"temperature_factor":null,"meter_multiplier":null,"factor_stack_intermediates":{}}', '{"applied":false}', '{"jurisdictions":[],"exemptions":[],"franchise_fees":[]}', '{"reads":[]}', jsonb_build_object('customer_id', '00000000-0000-4000-8000-0000000026f2'::uuid, 'customer_class', null, 'location_id', '00000000-0000-4000-8000-0000000026f3'::uuid, 'premise_zones', '{}'::jsonb), jsonb_build_object('period_start', DATE '2026-02-01', 'period_end', DATE '2026-02-28', 'days_in_period', 28, 'proration_policy', null), (SELECT jsonb_agg(jsonb_build_object('invoice_line_item_id', l.id, 'charge_type', l.charge_type, 'amount', l.amount)) FROM public.invoice_line_items l WHERE l.invoice_id = '00000000-0000-4000-8000-0077000003f0'));
UPDATE public.invoices SET status = 'pending' WHERE id = '00000000-0000-4000-8000-0077000003f0';
INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due) VALUES ('00000000-0000-4000-8000-0077000003f1', '00000000-0000-4000-8000-0000000026f0', 'OP6-I9', '00000000-0000-4000-8000-0000000026f2', '00000000-0000-4000-8000-0000000026f3', DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00);
INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class) VALUES ('00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0077000003f1', 0, 'gas', 'base_charge', 'Gas service', 60.00, 60.00, 'regulated');
INSERT INTO public.invoice_calculation_snapshots (tenant_id, invoice_id, valid_at, recorded_at, snapshot_schema_version, formula_version, rate_inputs, gas_factors, wna_inputs, tax_inputs, read_inputs, customer_inputs, period_inputs, line_items) VALUES ('00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0077000003f1', DATE '2026-02-28', now(), 'v1', 'op6', '{"rate_schedule_id":null,"rate_schedule_version_id":null,"rate_schedule_code":null,"customer_type":null,"partial_period_policy":null,"items":[]}', '{"pga_factor":null,"btu_factor":null,"pressure_factor":null,"temperature_factor":null,"meter_multiplier":null,"factor_stack_intermediates":{}}', '{"applied":false}', '{"jurisdictions":[],"exemptions":[],"franchise_fees":[]}', '{"reads":[]}', jsonb_build_object('customer_id', '00000000-0000-4000-8000-0000000026f2'::uuid, 'customer_class', null, 'location_id', '00000000-0000-4000-8000-0000000026f3'::uuid, 'premise_zones', '{}'::jsonb), jsonb_build_object('period_start', DATE '2026-02-01', 'period_end', DATE '2026-02-28', 'days_in_period', 28, 'proration_policy', null), (SELECT jsonb_agg(jsonb_build_object('invoice_line_item_id', l.id, 'charge_type', l.charge_type, 'amount', l.amount)) FROM public.invoice_line_items l WHERE l.invoice_id = '00000000-0000-4000-8000-0077000003f1'));
UPDATE public.invoices SET status = 'pending' WHERE id = '00000000-0000-4000-8000-0077000003f1';
INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due) VALUES ('00000000-0000-4000-8000-0077000003e7', '00000000-0000-4000-8000-0000000026f0', 'OP6-DRAFT', '00000000-0000-4000-8000-0000000026f2', '00000000-0000-4000-8000-0000000026f3', DATE '2026-03-01', '2026-02', DATE '2026-02-01', DATE '2026-02-28', DATE '2026-03-20', 60.00);
SET LOCAL app.user_id = '00000000-0000-4000-8000-0000000026f1';
SET LOCAL ROLE tally_app;
INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, location_id, evaluation_date, outcome, valid_until, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('00000000-0000-4000-8000-0077000007d8', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', 'late_fee', '00000000-0000-4000-8000-0077000003f0', NULL, DATE '2026-04-05', 'eligible', DATE '2026-04-10', NULL, '{}', 'op6-8', 'opus-r6');
INSERT INTO public.adhoc_charges (id, tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date, triggered_by_invoice_id, collections_decision_id) VALUES ('00000000-0000-4000-8000-007700000bc0', '00000000-0000-4000-8000-0000000026f0', 'OP6-K8', '00000000-0000-4000-8000-0000000026f2', 'late_fee', 'late fee', 5.00, 'regulated', DATE '2026-04-06', '00000000-0000-4000-8000-0077000003f0', '00000000-0000-4000-8000-0077000007d8');
INSERT INTO public.collections_decisions (id, tenant_id, customer_id, act, invoice_id, location_id, evaluation_date, outcome, valid_until, supersedes_id, inputs, inputs_fingerprint, calculated_by) VALUES ('00000000-0000-4000-8000-0077000007d9', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', 'late_fee', '00000000-0000-4000-8000-0077000003f1', NULL, DATE '2026-04-05', 'eligible', DATE '2026-04-10', NULL, '{}', 'op6-9', 'opus-r6');
INSERT INTO public.adhoc_charges (id, tenant_id, charge_number, customer_id, charge_type, description, amount, regulatory_class, effective_date, triggered_by_invoice_id, collections_decision_id) VALUES ('00000000-0000-4000-8000-007700000bc1', '00000000-0000-4000-8000-0000000026f0', 'OP6-K9', '00000000-0000-4000-8000-0000000026f2', 'late_fee', 'late fee', 5.00, 'regulated', DATE '2026-04-06', '00000000-0000-4000-8000-0077000003f1', '00000000-0000-4000-8000-0077000007d9');
DO $$ BEGIN EXECUTE $q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-00770000012d', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', DATE '2026-06-05', 'late_fee', 'op6', 5.00, 'adhoc_charge', '00000000-0000-4000-8000-007700000bc0', NULL, NULL); INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-00770000012e', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', DATE '2026-06-05', 'write_off', 'op6', -5.00, NULL, NULL, '00000000-0000-4000-8000-00770000012d', 'correction')$q$; RAISE NOTICE 'ADMITTED  %', 'R9a K8 post, write off'; EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'REFUSED   % -> % %', 'R9a K8 post, write off', SQLSTATE, left(SQLERRM, 230); END $$;
DO $$ BEGIN EXECUTE $q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-00770000012f', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', DATE '2026-06-05', 'late_fee', 'op6', 5.00, 'adhoc_charge', '00000000-0000-4000-8000-007700000bc0', NULL, NULL)$q$; RAISE NOTICE 'ADMITTED  %', 'R9b repost (alternative: admitted)'; EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'REFUSED   % -> % %', 'R9b repost (alternative: admitted)', SQLSTATE, left(SQLERRM, 230); END $$;
DO $$ BEGIN EXECUTE $q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-007700000130', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', DATE '2026-06-05', 'write_off_recovery', 'op6', 5.00, NULL, NULL, '00000000-0000-4000-8000-00770000012e', 'correction')$q$; RAISE NOTICE 'ADMITTED  %', 'R9c recover the old write-off (alternative: refused by the bound)'; EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'REFUSED   % -> % %', 'R9c recover the old write-off (alternative: refused by the bound)', SQLSTATE, left(SQLERRM, 230); END $$;
DO $$ BEGIN EXECUTE $q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-007700000131', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', DATE '2026-06-05', 'adjustment', 'op6', -5.00, NULL, NULL, '00000000-0000-4000-8000-00770000012f', 'correction'); INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-007700000132', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', DATE '2026-06-05', 'write_off_recovery', 'op6', 5.00, NULL, NULL, '00000000-0000-4000-8000-00770000012e', 'correction')$q$; RAISE NOTICE 'ADMITTED  %', 'R9d take back the repost, then recover'; EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'REFUSED   % -> % %', 'R9d take back the repost, then recover', SQLSTATE, left(SQLERRM, 230); END $$;
SELECT 'HELD R9d (expect 5/0 net): net=' || public.collections_late_fee_net('00000000-0000-4000-8000-007700000bc0') || ' written_off=' || public.collections_late_fee_written_off('00000000-0000-4000-8000-007700000bc0');
DO $$ BEGIN EXECUTE $q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-007700000133', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', DATE '2026-06-05', 'adjustment', 'op6', -5.00, NULL, NULL, '00000000-0000-4000-8000-007700000132', 'correction'); INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-007700000134', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', DATE '2026-06-05', 'write_off_recovery', 'op6', 5.00, NULL, NULL, '00000000-0000-4000-8000-00770000012e', 'correction'); INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-007700000135', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', DATE '2026-06-05', 'adjustment', 'op6', 5.00, NULL, NULL, '00000000-0000-4000-8000-007700000133', 'correction')$q$; RAISE NOTICE 'ADMITTED  %', 'R9e recovery taken back, a second recovery, restore the take-back'; EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'REFUSED   % -> % %', 'R9e recovery taken back, a second recovery, restore the take-back', SQLSTATE, left(SQLERRM, 230); END $$;
SELECT 'HELD R9e: net=' || public.collections_late_fee_net('00000000-0000-4000-8000-007700000bc0') || ' written_off=' || public.collections_late_fee_written_off('00000000-0000-4000-8000-007700000bc0');
DO $$ BEGIN EXECUTE $q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-007700000137', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', DATE '2026-06-05', 'late_fee', 'op6', 5.00, 'adhoc_charge', '00000000-0000-4000-8000-007700000bc1', NULL, NULL); INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-007700000138', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', DATE '2026-06-05', 'write_off', 'op6', -5.00, NULL, NULL, '00000000-0000-4000-8000-007700000137', 'correction'); INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, regulatory_class, adhoc_charge_id) VALUES ('00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0077000003e7', 60, 'gas', 'late_fee', 'Late fee', 5.00, 'regulated', '00000000-0000-4000-8000-007700000bc1')$q$; RAISE NOTICE 'ADMITTED  %', 'R9f K9 post, write off, then billed on a line (alternative: admitted)'; EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'REFUSED   % -> % %', 'R9f K9 post, write off, then billed on a line (alternative: admitted)', SQLSTATE, left(SQLERRM, 230); END $$;
DO $$ BEGIN EXECUTE $q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason) VALUES ('00000000-0000-4000-8000-007700000139', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', DATE '2026-06-05', 'write_off_recovery', 'op6', 5.00, NULL, NULL, '00000000-0000-4000-8000-007700000138', 'correction')$q$; RAISE NOTICE 'ADMITTED  %', 'R9g recover the K9 write-off while its line is live'; EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'REFUSED   % -> % %', 'R9g recover the K9 write-off while its line is live', SQLSTATE, left(SQLERRM, 230); END $$;
SELECT 'HELD R9g: net=' || public.collections_late_fee_net('00000000-0000-4000-8000-007700000bc1') || ' written_off=' || public.collections_late_fee_written_off('00000000-0000-4000-8000-007700000bc1');
ROLLBACK;

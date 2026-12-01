CREATE OR REPLACE FUNCTION public.enforce_late_fee_ledger()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public', 'pg_temp'
AS $function$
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
        -- Not found: the entry it names is written later in the same
        -- statement (a BEFORE ROW trigger sees only the earlier rows); it is
        -- judged only by -23's caps (residual R10, a contract).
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
        v_add  := CASE WHEN public.collections_ledger_beneath_write_off(NEW.reverses_ledger_entry_id) THEN 0 ELSE NEW.amount END;
        v_what := 'restoration';
    ELSE
        -- Anything else adds nothing to a late fee; it may not name one.
        -- Nested, so a writer that names no charge never calls the helper.
        -- r7 (Codex S1, Opus N2): a row in a late-fee posting's tree that
        -- names a charge names the tree's own, whatever its sign or the
        -- charge it names [A15].
        IF NEW.reference_type = 'adhoc_charge' AND NEW.reference_id IS NOT NULL THEN
            IF NEW.reverses_ledger_entry_id IS NOT NULL THEN
                SELECT x.* INTO r FROM public.account_ledger x WHERE x.id = public.ledger_tree_root(NEW.reverses_ledger_entry_id);
                IF FOUND AND r.transaction_type = 'late_fee' AND r.reference_type = 'adhoc_charge' THEN
                    IF NEW.reference_id IS DISTINCT FROM r.reference_id AND public.collections_is_late_fee_charge(NEW.reference_id) THEN
                        RAISE EXCEPTION USING
                            MESSAGE = format('ledger row %s: it is filed in late-fee posting %s''s tree, of charge %s, and names charge %s — a row in a late-fee posting''s tree names that charge or none [A15] (v5.4.2-26)',
                                             NEW.id, r.id, r.reference_id, NEW.reference_id),
                            ERRCODE = 'check_violation';
                    END IF;
                    RETURN NEW;
                END IF;
            END IF;
            -- Not in a late-fee posting's tree: it may not name a late fee.
            IF public.collections_is_late_fee_charge(NEW.reference_id) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('ledger row %s: charge %s is a late fee; a ledger row names it only as its late_fee posting or within that posting''s reversal tree [A15] (v5.4.2-26)',
                                     NEW.id, NEW.reference_id),
                    ERRCODE = 'check_violation';
            END IF;
        END IF;
        RETURN NEW;
    END IF;
    -- A posting or a restoration of charge c, under its lock. r7 (Fable N5):
    -- both figures in one statement, so they read one snapshot (a take-back
    -- of a recovery takes no charge lock, and one committed between two
    -- reads would be counted twice).
    SELECT public.collections_late_fee_net(c.id), public.collections_late_fee_written_off(c.id) INTO v_net, v_off;
    IF c.status IN ('void', 'waived', 'void_pending_rebill') OR v_net + v_off + v_add > c.amount THEN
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
$function$

;

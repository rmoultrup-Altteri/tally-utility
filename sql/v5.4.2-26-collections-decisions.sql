-- ============================================================================
-- PATCH v5.4.2-26 — wave 3, part 2: collections decisions and field
--                    verification
-- ============================================================================
-- Authority:   Ryan, 2026-10-19: "go ahead with -26". Rulings K-CCK (fail
--              toward protection; CCK-7 grain), D9-1 (a no-photo disconnect
--              needs a supervisor's approval with a reason code), D3A-1 (the
--              field tool is external), R-38 attachment 2 (lifting a
--              protection needs a supervisor and an evidence reference), K-07
--              (no assumed defaults). Invariants CI-067, CI-069, CI-071,
--              CI-075, and CI-070's link to the decision.
-- Spec:        application/wave3-build-2026-10-18/v5.4.2-26-design.md (C, E,
--              F; lock order; "Tests as written") and source-inventory-
--              wave3.md (E, F). r2: v5.4.2-26-r2-plan.md (round 1's findings,
--              Opus, Fable and Codex; Ryan 2026-11-22: a penalty every month
--              a bill stays unpaid; 2026-11-05 R-12; 2026-11-07 the Tally
--              User).
-- Builds on:   v5.4.2-25 (pending_dispute no longer protective), v5.4.2-23
--              (invoices' (id, tenant_id, customer_id) key; account_ledger),
--              meter_deployments. Mirrors only after -23 and -25. (r2: the
--              approver is checked here, not by -13's session_is_supervisor.)
-- Migration:   additive, plus four tightenings (dunning_events, service_orders,
--              the invoices projections, customers.do_not_disconnect) on rows
--              that are empty everywhere; a database holding collections
--              history stops at the precondition, naming the row, before
--              anything is written.
--
-- ----------------------------------------------------------------------------
-- What changes
-- ----------------------------------------------------------------------------
--   The decision record (C1-C6)
--   * collections_conditions: the conditions a decision can name — the
--     protections, the bars on an act, and the missing rule (no_rule_in_force).
--     Which count for which act where is wave 7's rule data.
--   * collections_decisions (add-only): the core's decision on one act
--     (notice, late_fee, disconnect_order, disconnect_execute,
--     collections_referral) for one subject (CCK-7: a notice names its bill
--     and the service it threatens; a late fee and a referral, the bill; a
--     disconnect, the location and optionally the meter), on an evaluation
--     date: eligible, blocked or unevaluable, every active and unevaluable
--     condition and the one credited, the last day an eligible decision
--     holds, the inputs, their fingerprint and the core version. Written by
--     tally_app with calculated_by. The database checks the record, never the
--     evaluation: the subject's shape [C3a]; the bill issued [C3b] and the
--     customer's (FK); the location the customer's [C3c] and, for a notice,
--     the bill's own [C3d]; a meter deployed there on the date [C3e]; the
--     outcome's shape [C3f]; conditions from the vocabulary, no repeats
--     [C3g]; an execute decision for its own day only [C3h]; no future date
--     [C3j]; one live decision per act and subject, a successor naming it
--     [C4a], no earlier [C4b]; a re-run on the live decision's date and facts
--     refused [C5].
--
--   Acts cite their decision (C7)
--   * dunning_events, adhoc_charges and service_orders gain
--     collections_decision_id; service_order_field_visits carries one. An
--     act needs one exactly when it is gated [A1]: an eligible [A3] decision
--     for its act [A2] and subject [A5] whose window covers the act's date
--     [A6]; the act is the live decision's [A4] — except a dunning line that
--     logs an act with its own record (late_fee_applied, shutoff_scheduled,
--     disconnected), which needs that record instead [A8]. One act per
--     decision (unique indexes). A late fee's decision and bill are written
--     once [A9].
--
--   Hardening (E1-E4)
--   * dunning_events: the bill, tenant and customer by one composite key;
--     the decision by another. The database fills previous_stage and
--     new_stage from a fixed mapping (a caller's that disagree are refused
--     [E2b]) and moves invoices.dunning_stage; a direct write of the stage is
--     refused [E2a].
--   * invoices.late_fee_assessed and late_fee_amount go: a bill's late fees
--     are its late_fee charges.
--   * customers.do_not_disconnect is written only by the enrollment trigger
--     (recompute_do_not_disconnect) [E4].
--
--   Field verification (F1-F4)
--   * service_order_field_visits (add-only): a visit to a disconnect order
--     [F1a] that is open [F1b]: arrival, the captured serial and service
--     point, what the database expected (the order's meter, or the one meter
--     deployed at the location that day) and whether they match; executed or
--     aborted with a reason; evidence references, none blank [F1e]. An
--     execution captures both values [F2e], cites its execute decision, and
--     needs a match or a supervisor's mismatch approval [F2b], evidence or a
--     supervisor's no-evidence approval [F2c], each of its own order and
--     kind [F3d]; under a mismatch approval it captures what the approved
--     visit saw [F3c]. One execution per order.
--   * service_order_field_approvals (add-only): by a tenant_admin of the
--     order's own utility [F3a] (r2: never a platform administrator as
--     themselves), stamped approved_by; for a disconnect order, a mismatch approval
--     naming its aborted unmatched visit with an evidence reference, a
--     no-evidence approval naming none [F3b].
--   * A disconnect order: born citing its order decision, never completed
--     [F4e]; type, customer, location, meter and decision written once [F4a];
--     completed only with an executed visit [F4b], and then for good [F4c];
--     once executed, only completed [F4d].
--
--   r2 (round 1's findings; plan items 1-15)
--   * An act is refused while any live decision for the same act at its
--     location that covers it — the location-wide one, or its meter's — is
--     blocked or unevaluable [A10]; a bill act's bill is not void [A11], nor a
--     decision's [C3b].
--   * An execution cites a decision for its order's customer [A5]; is dated
--     no earlier than its order and decision were recorded, nor in the future
--     [F2f]; captures values with an alphanumeric character [F2e]; names no
--     approval it does not need [F3e].
--   * A disconnect order's status changes only under READ COMMITTED [F4f].
--   * The stage a step moves from is the bill's latest stage-moving event's
--     (record_seq), not the projection, so one statement may record several;
--     escalation steps move a bill only forward (a repeat late fee or a
--     reminder leaves a bill further along where it is; settled by rule).
--   * A late fee is gated under either charge type (late_fee, penalty), and
--     reaches a bill only as the line of its gated charge; a log line needs
--     a standing charge.
--   * One dunning step per decision and bill (a disconnection is logged on
--     each bill of its customer).
--   * The approver is an active tenant_admin of the order's own utility —
--     Tally staff through its Tally User, never as themselves; created_by and
--     approved_by are keyed with tenant_id.
--   * enrollment_recompute_dnd runs ALWAYS (a replica-mode load recomputes).
--   * assert_collections_guard_invariants(), and every earlier patch's.
--
--   r3 (round 2's findings; r3 plan items 1-11)
--   * An execution is judged as of its arrival: A4 and A10 read the decisions
--     recorded at or before it, so a late sync is recorded (R8).
--   * An execution's premises are still its order's customer's [F2g]; its
--     order's decisions are still eligible [F2h].
--   * A10 counts a meter's decision only for a meter deployed there on the
--     act's date (collections_cover_blocks).
--   * A late-fee line bills a standing charge at its amount, once [A12]; a
--     late fee on the ledger posts one at its amount [A13].
--   * A resolved or written-off bill reopens only on a gated step; no step is
--     recorded on a void bill [E2c].
--   * A disconnect order's created_at is the database's and written once.
--   * The invariant also pins policies, NOT NULL columns, column grants,
--     function volatility and strictness, and dunning_events.
--
--   r4 (round 3's findings; r4 plan items 1-9)
--   * A late fee's line and posting run only under READ COMMITTED, under the
--     charge's lock, the charge read FOR SHARE (collections_late_fee_lock).
--   * What of a charge stands on the ledger — each posting plus its reversal
--     tree (collections_late_fee_net) — never exceeds its amount: a partial
--     reversal leaves the rest standing, and restoring one is bounded too
--     [A13]. A charge reaches the account by one route, a posting or a bill
--     line [A14] (settled by rule). A late_fee row naming an entry is the
--     ledger's CHECK's to refuse (r3's undo branch is gone).
--   * A closed (resolved, written-off) bill reopens only on a step whose
--     decision is about it (settled by rule); keyed on the step being
--     ungated, not on its name.
--   * A disconnect decision whose transaction began before an already
--     recorded execution at its location arrived is refused 40001 (retry).
--   * An execution records in later_blocks the covering decisions recorded
--     after its arrival that are not eligible (R8; settled by rule).
--   * The invariant pins the earlier helpers the guards rest on and
--     meter_deployments' history guard, refuses an added trigger on the new
--     tables and dunning_events, and keeps service_orders.created_at NOT
--     NULL.
--
--   r5 (round 4's findings; r5 plan items 1-8)
--   * A row restoring part of a late-fee posting's reversal, or recovering
--     its write-off, is held to every condition of a fresh posting: the
--     charge stands, one route, the bound [A13, A14].
--   * A written-off late fee still holds its route: it is not billed or
--     posted again, and returns only by its recovery
--     (collections_late_fee_written_off; K-22 asked, default by rule).
--   * A line or ledger row of another type never names a late-fee charge
--     [A15] (the charge, not the label); a charge marked billed is not
--     posted, nor billed on another bill [A12, A14].
--   * A late fee is an amount above zero [A1].
--   * The lock order names the charge's other writers; an index on the
--     lines' charge; a decision at an execution's very instant retries.
--
--   r6 (round 5's findings; r6 plan items 1-5)
--   * What of a late fee is written off and not recovered is counted by
--     position, not by the rows' labels and signs: minus what is left of
--     each negative write-off not beneath another
--     (collections_late_fee_written_off). A recovery taken back counts as
--     written off again; a write-off beneath another counts once; a positive
--     write-off (a credit written off) is not a write-off. A row filed
--     beneath a negative write-off adds nothing to what the charge holds
--     (collections_ledger_beneath_write_off); any other positive row adds
--     its amount [A13, A14].
--   * A row in a late-fee posting's tree that names a charge names the
--     tree's own [A15].
--   * A late fee of NaN is refused with the sign [A1].
--   * K-22's alternative (a written-off late fee may be charged again) is
--     not built; residual R9 says what it would change.
--
--   r7 (round 6's findings; r7 plan items 1-3 and notes)
--   * A row in a late-fee posting's tree that names a charge names the
--     tree's own, negative rows too, whatever the charge [A15].
--   * What stands and what is written off are read in one statement.
--   * Tests for the walks' sign and depth (a row beneath a positive
--     write-off, a write-off beneath one, a write-off four levels down, a
--     row five levels beneath a write-off).
--   * A row naming an entry written later in its own statement: residual
--     R10 (Ryan 2026-12-01: a written rule, not a refusal).
--
--   r8 (round 7's findings; r8 plan items 1-2; no guard change)
--   * A test that a negative row naming an ordinary charge, under an
--     entry outside any late-fee tree, is admitted (Fable r7 S1).
--   * R10 says what such a row skips and what it can leave (Opus r7 S1,
--     Fable r7 N1, Codex r7 N3): wording only.
--
--   r9 (round 8's findings; r9 plan; words only)
--   * R10: a root that cannot be found (not only one not yet written); a
--     stuck fee's refusals stated exactly; a write-off on a void charge
--     too (Codex r8 S1, Fable r8 N1, Opus r8 N1). The comments before and
--     in enforce_late_fee_ledger and its COMMENT agree (Opus r8 N2).
--
-- ----------------------------------------------------------------------------
-- Lock order and isolation (a rule)
-- ----------------------------------------------------------------------------
--   A write takes, in this order:
--     1. the subject's advisory lock (collections_subject_lock), keyed by
--        (tenant, act, customer, bill, location) — not the meter: a
--        location's subjects share one lock (r2) — a decision takes its
--        own; an act citing a decision takes that decision's (read from the
--        decision, which is written once);
--        an execution (r3) first takes its order's subject (act
--        disconnect_order), then the execute decision's;
--     2. a dunning event, its bill's row (FOR NO KEY UPDATE); a visit, its
--        order's row (FOR SHARE: an order's status update waits for it),
--        then, for an execution, the location's row (FOR SHARE: a transfer
--        waits for it; r3);
--     3. a late-fee line or ledger posting (or a row restoring part of a
--        posting's reversal or recovering its write-off), its charge's
--        advisory lock (r3), then the charge's row FOR SHARE (r4); a ledger
--        row has taken the tenant's close head first (an earlier patch's
--        freeze trigger sorts before),
--        and a row under a reversal takes -23's tree lock after both (an
--        AFTER trigger).
--   An order's status update takes only its own row, and runs at READ
--   COMMITTED (r2). Every write that takes a subject's or a charge's lock
--   runs at READ COMMITTED (25000 otherwise). Writers retry 40P01 and 40001.
--   Writers outside the guards (r4, Opus N1, Fable N3): a transaction writing
--   several decisions at one location writes disconnect_order's before
--   disconnect_execute's; one that transfers premises and cancels their
--   orders cancels the orders first. Either order the other way can
--   deadlock against an execution (40P01; the retry gives the right
--   outcome). (r5, Codex S2, Opus S1, Fable N3; r6, Opus N2, Fable N3) A
--   transaction that edits a late-fee charge's row, marks it billed, or
--   takes back or writes off one of its postings and then writes or bills
--   another row of it, takes those locks in the other order from a line,
--   posting or restoration of the same charge (the charge's row or -23's
--   tree lock before the fee lock); it writes the line before marking the
--   charge billed; void_invoice holds a bill and then its charges, a
--   late-fee line its charge and then its bill's key. Each order the other
--   way can deadlock (40P01): the writer retries the whole transaction, and
--   the retry gives the right outcome. It does not take the fee lock ahead
--   (collections_late_fee_lock before its first ledger row would take it
--   before the close head, a three-party deadlock with a period close).
--   Inside the guards the fee lock stays after the close head (an earlier
--   patch's ledger order).
--
-- ----------------------------------------------------------------------------
-- Residuals (left on purpose)
-- ----------------------------------------------------------------------------
--   R1. Act dates are UTC dates (as -23 reads escheatment_events.event_date):
--       an act late on a Texas evening falls on the next day's date, and
--       (r2, Fable S7) an execute decision written on a Texas evening is for
--       the next UTC day, so it covers the next working day's visits on the
--       evening's facts. No utility time zone is held for every tenant; the
--       core writes an execute decision on the utility's local day of the
--       visit, after that day's weather check (a contract at the mirror).
--       adhoc_charges.effective_date defaults to the session's day.
--   R2. Rule citations wait for wave 7's collections rule tables; until then
--       a decision records the rule versions it read in its inputs, under
--       its fingerprint and calculated_by.
--   R3. reconnected and payment_plan_broken move no dunning stage.
--   R4. What the core decides: which conditions are active, whether a city
--       owes Craft due process, the window an eligible decision holds.
--   R5. The do_not_disconnect and dunning_stage fences are trigger-depth
--       fences: they hold while tally_app can define no code (TEMP revoked).
--   R6. (r2) A bill's stage follows the order steps are recorded in, not
--       their event dates; and ungated steps (payment plan, written off,
--       resolved) move it on the core's word, with no record behind them, so
--       ungated steps (resolved, then a payment plan, then a reminder) can
--       take a bill back into collections (Fable r2 N2, r3 N4).
--   R7. (r2, Opus N2-N5) What the database does not judge: an eligible
--       disconnect for a customer whose do_not_disconnect is set (not every
--       protective program is absolute: the core's); the length of an
--       eligible window (only an execute decision is bounded, to its day);
--       ending an enrollment, which lifts the protection, is an operator's
--       act on the enrollment table (R-38's supervisor rule there is a later
--       patch's); credit reporting has no table yet, so no gate; (r3) an
--       ungated step on a draft bill (gated ones need an issued bill); (r4)
--       an app-written meter removal frees a location from that meter's
--       block (the execution then expects another meter, so a true capture
--       is a mismatch needing a supervisor: it fails closed); a bill voided
--       while in collections keeps its stage (no step is recorded on it);
--       a late fee written under a type the database cannot tie to a gated
--       charge (one naming no charge; r5: a row naming one is the guard's,
--       whatever its type); (r5) a charge waived or voided after its
--       posting commits keeps the posting (the core takes it back, a
--       contract), and a written-off fee whose charge was then waived is not
--       recovered (fails closed); (r6, Fable r5 N4) marking a late-fee charge
--       billed is not itself guarded: a charge whose posting stands can be
--       marked billed with no line (no money doubles: its line is refused
--       [A14]; a take-back of the posting then cannot be restored). The core
--       marks a late-fee charge billed only with its line (a contract);
--       (r7, Opus r6 N4) a write-off at depth 1000 of -22's lineage bound
--       can never be recovered (the recovery would be row 1001: it fails
--       closed).
--   R8. (r3) An execution is judged as of its arrival, which is the caller's
--       fact, bounded below by its order's and decision's recorded times and
--       above by now: a block recorded after the arrival does not undo the
--       act. A crew that arrives before the day's execute decision is
--       recorded cannot record the execution (the core's contract: the
--       decision is written first). (r4) The arrival is the field tool's
--       word: an arrival given before a block passes it, and the database
--       cannot know when a crew stood at a meter; the execution records the
--       blocks recorded after its arrival (later_blocks), so a supervisor's
--       report finds them. A decision is recorded at its transaction's start:
--       one written while a crew arrives, in a transaction that began before,
--       can refuse their sync (no stamp fixes it: the core writes decisions in
--       short transactions, one subject at a time, never one long batch); the
--       other way round it is refused 40001. A late sync after the premises
--       changed hands is refused [F2g]: the location keeps no history of
--       whose it was. (r6, Fable r5 N2) The tie left: a decision whose
--       transaction began in the same microsecond as another transaction
--       that records an execution arriving at that instant reads as
--       recorded at the arrival (created_at is the database's; no caller
--       can aim for it). record_seq, not created_at, gives the true order of a
--       decision and a sync. History loads: program types, customers
--       (do_not_disconnect false), then enrollments; an approval loads only
--       under an active tenant_admin of its utility; a late_fee ledger row
--       only with its gated, standing charge at the same amount
--       (DEPLOY-VERIFICATION).
--   R9. (r6; K-22 asked) A written-off late fee is not billed or posted
--       again and returns only by its recovery (default by rule). If Kyle
--       answers that it may be charged again, three terms change: the
--       line's check and the posting's bound stop counting what is written
--       off (collections_late_fee_written_off), and a row filed beneath a
--       write-off counts its amount like any other positive row; a recovery
--       after a fresh posting is then refused by the bound. It needs its own
--       tests (with two terms only, write off, repost and recover stands $10
--       from $5: Codex r5 probe 08), among them (r7, Opus r6 N3): a
--       written-off fee then billed on a line cannot have its write-off
--       recovered while the line stands.
--   R10. (r7, Opus r6 S1, Fable r6 N4; Ryan 2026-12-01; r8, Opus r7 S1,
--       Fable r7 N1, Codex r7 N3; r9, Codex r8 S1) Rows of one statement
--       are judged in the order written: a BEFORE ROW trigger sees only the
--       earlier ones. A row whose tree's root cannot yet be found (an entry
--       on its path to the root, the one it names or one above that, is
--       written later in the same statement) finds no tree. -26 then applies neither the posting's bound nor the
--       rule that a row in a late-fee tree names that tree's charge [A15]:
--       such a row may name an ordinary charge, either sign. It applies
--       only the rule for rows outside any tree: one naming a late-fee
--       charge, even the tree's own, is refused [A15] (with that rule's
--       message). -23's caps still hold the money: no fee stands above its
--       amount or reaches the account by two routes. What such a statement
--       can leave, all failing closed (the customer is not charged the fee
--       again): what stands plus what is written off above the amount
--       ($5 standing with $5 written off; a written-off figure with no
--       ceiling, $15 from $5); a write-off recorded on a void or waived
--       charge (on a waived one it is reachable in order too, R7), or on a
--       fee billed on a line; and a fee then stuck for good: every later
--       restoration written in order (its recovery among them), a fresh
--       posting and its bill line are refused. (A later statement can
--       still add a pair netting to zero, listed out of order, beneath one
--       of its rows; it changes neither figure.) Refusing such rows would also refuse shapes -22
--       admits for every ledger (a recovery listed before its write-off).
--       Nothing in the schema writes so (void_invoice writes one row a
--       statement). The core and the history loader write an entry before
--       any row naming it or anything beneath it, and load history oldest
--       first (a contract).
--
-- Tests. battery-26 (424 checks), races/collections-26.sh (CR1-CR19, 35
--   results; --selftest drives its verdicts with literal psql outputs, 28
--   cases), migration-26.py (P0-P7b), mutations-26.py (222 mutations, its
--   classifier and the race script's verdicts self-tested), fill-manifest.py
--   (the invariant's lists).
--   battery-21's late-fee line and battery-22's late-fee ledger row bill
--   and post a gated charge, so both need -26.
--
-- PRECONDITION. v5.4.2-25 applied. No dunning event, no bill past stage
--   current or with a late fee recorded on it, no late-fee or penalty charge
--   or bill line, no disconnect order, and no customer whose do_not_disconnect disagrees with
--   their enrollments. Applied by a superuser, under READ COMMITTED. A second
--   run finds collections_decisions and skips the whole patch (psql's \if).
-- ============================================================================

SELECT to_regclass('public.collections_decisions') IS NOT NULL AS already \gset
\if :already
DO $$ BEGIN RAISE NOTICE 'v5.4.2-26: already applied (collections_decisions exists); nothing to do'; END $$;
\else
BEGIN;

-- Collections history is not reinterpreted (Ryan 2026-09-28: nothing is
-- live): a database holding it stops here, naming the row.
DO $$
DECLARE
    v_id uuid;
BEGIN
    SELECT e.id INTO v_id FROM public.dunning_events e ORDER BY e.id LIMIT 1;
    IF v_id IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('v5.4.2-26: dunning event %s predates the decision record — its stage and, for a gated act, its decision would have to be invented. Settle it first (DEPLOY-VERIFICATION -26)', v_id),
            ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
    SELECT i.id INTO v_id FROM public.invoices i WHERE i.dunning_stage <> 'current' ORDER BY i.id LIMIT 1;
    IF v_id IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('v5.4.2-26: bill %s is past dunning stage current with no event the database could move it from. Settle it first (DEPLOY-VERIFICATION -26)', v_id),
            ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
    SELECT i.id INTO v_id FROM public.invoices i WHERE i.late_fee_assessed OR coalesce(i.late_fee_amount, 0) <> 0 ORDER BY i.id LIMIT 1;
    IF v_id IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('v5.4.2-26 drops invoices.late_fee_assessed and late_fee_amount (a bill''s late fees are its late_fee charges): bill %s records a late fee. Record it as a charge first (DEPLOY-VERIFICATION -26)', v_id),
            ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
    SELECT c.id INTO v_id FROM public.adhoc_charges c WHERE c.charge_type IN ('late_fee', 'penalty') ORDER BY c.id LIMIT 1;
    IF v_id IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('v5.4.2-26: late-fee or penalty charge %s cites no collections decision. Settle it first (DEPLOY-VERIFICATION -26)', v_id),
            ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
    SELECT l.id INTO v_id FROM public.invoice_line_items l WHERE l.charge_type IN ('late_fee', 'penalty') ORDER BY l.id LIMIT 1;
    IF v_id IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('v5.4.2-26: bill line %s is a late fee or penalty that bills no gated charge. Settle it first (DEPLOY-VERIFICATION -26)', v_id),
            ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
    SELECT o.id INTO v_id FROM public.service_orders o WHERE o.order_type = 'disconnect' ORDER BY o.id LIMIT 1;
    IF v_id IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('v5.4.2-26: disconnect order %s cites no collections decision. Settle it first (DEPLOY-VERIFICATION -26)', v_id),
            ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
    SELECT c.id INTO v_id FROM public.customers c
     WHERE c.do_not_disconnect IS DISTINCT FROM EXISTS (
               SELECT 1 FROM public.customer_program_enrollments e JOIN public.program_types pt ON pt.code = e.program_type
                WHERE e.customer_id = c.id AND e.status = 'active' AND pt.is_disconnect_protective)
     ORDER BY c.id LIMIT 1;
    IF v_id IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = format('v5.4.2-26 makes do_not_disconnect the enrollments'' alone: customer %s disagrees with their enrollments. Enroll them or clear it first (DEPLOY-VERIFICATION -26)', v_id),
            ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
END $$;


-- ----------------------------------------------------------------------------
-- 1. The conditions (C1)
-- ----------------------------------------------------------------------------
CREATE TABLE public.collections_conditions (
    condition_code  text NOT NULL,
    kind            text NOT NULL,
    description     text NOT NULL,
    created_at      timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT collections_conditions_pkey PRIMARY KEY (condition_code),
    CONSTRAINT collections_conditions_code_check CHECK (condition_code ~ '^[a-z][a-z0-9_]*$'),
    CONSTRAINT collections_conditions_kind_check CHECK (kind = ANY (ARRAY['protection', 'bar', 'rule'])),
    CONSTRAINT collections_conditions_description_check CHECK (description ~ '[[:alnum:]]')
);
INSERT INTO public.collections_conditions (condition_code, kind, description) VALUES
    ('dispute',                    'protection', 'A dispute shelters the amount the act would rest on (CI-074; dispute_shelter_as_of)'),
    ('payment_arrangement',        'protection', 'A deferred payment arrangement in good standing'),
    ('agency_pledge',              'protection', 'An energy-assistance agency''s pledge in its commitment window'),
    ('medical_hold',               'protection', 'A medical (seriously ill) hold'),
    ('military_scra',              'protection', 'Servicemembers Civil Relief Act protection'),
    ('weather_moratorium',         'protection', 'An extreme-weather emergency or weather moratorium'),
    ('regulatory_moratorium',      'protection', 'A moratorium ordered by a regulator or governing body'),
    ('bankruptcy_stay',            'protection', 'A bankruptcy automatic stay'),
    ('deceased_hold',              'protection', 'The hold on a deceased customer''s account'),
    ('protected_status',           'protection', 'A protected-status flag (senior, disabled) where the rule counts it'),
    ('tariff_protection',          'protection', 'A protection the utility''s own tariff adds'),
    ('payment_pending',            'bar',        'A payment pending clearance, or unapplied, that would cure'),
    ('aged_suspense',              'bar',        'Money in suspense past its service level'),
    ('third_party_notice_pending', 'bar',        'A required third-party notice not yet delivered'),
    ('notice_sequence_incomplete', 'bar',        'The required notices and their waiting periods are not complete'),
    ('arrears_below_floor',        'bar',        'The arrears are below the floor the rule sets'),
    ('closed_day',                 'bar',        'The day is one the utility may not act on (its closed days)'),
    ('elderly_due_date_delay',     'bar',        'An elderly customer''s delayed due date has not passed'),
    ('non_disconnectable_debt',    'bar',        'The debt the act rests on cannot drive it (unregulated, a meter-error correction, a carve-out)'),
    ('no_rule_in_force',           'rule',       'No rule is entered for the act where the customer is served (K-07: no assumed default)');
COMMENT ON TABLE public.collections_conditions IS
    'v5.4.2-26 (C1; CI-069). The conditions a collections decision can name: protections, bars on an act, and the missing rule. A decision lists every condition active (active_conditions), the one credited (governing_condition, for attribution only), and every condition the core could not evaluate (unevaluable_conditions). Which count for which act where is wave 7''s rule data. A design rule, not law: an unevaluable condition blocks — only an eligible decision authorizes an act (fail toward protection; K-CCK, R-26, R-30). Platform-held; never edited or deleted.';
CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_conditions FOR EACH ROW EXECUTE FUNCTION public.enforce_append_only();
ALTER TABLE public.collections_conditions ENABLE ALWAYS TRIGGER append_only;
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_conditions FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
ALTER TABLE public.collections_conditions ENABLE ALWAYS TRIGGER no_truncate;
REVOKE ALL ON public.collections_conditions FROM PUBLIC, tally_app, tally_core;
GRANT SELECT ON public.collections_conditions TO tally_app, tally_core;


-- ----------------------------------------------------------------------------
-- 2. The decision record (C2)
-- ----------------------------------------------------------------------------
-- One sequence orders the decisions and visits in recording order.
CREATE SEQUENCE public.collections_record_seq;

CREATE TABLE public.collections_decisions (
    id                      uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id               uuid NOT NULL,
    customer_id             uuid NOT NULL,
    act                     text NOT NULL,
    invoice_id              uuid,
    location_id             uuid,
    meter_id                uuid,
    evaluation_date         date NOT NULL,
    outcome                 text NOT NULL,
    active_conditions       text[] DEFAULT '{}' NOT NULL,
    unevaluable_conditions  text[] DEFAULT '{}' NOT NULL,
    governing_condition     text,
    valid_until             date,
    supersedes_id           uuid,
    inputs                  jsonb NOT NULL,
    inputs_fingerprint      text NOT NULL,
    calculated_by           text NOT NULL,
    record_seq              bigint,
    recorded_txid           bigint,
    created_at              timestamp with time zone DEFAULT now() NOT NULL,
    created_by              uuid,
    CONSTRAINT collections_decisions_pkey PRIMARY KEY (id),
    CONSTRAINT collections_decisions_id_tenant_id_key UNIQUE (id, tenant_id),
    CONSTRAINT collections_decisions_id_tenant_customer_key UNIQUE (id, tenant_id, customer_id),
    CONSTRAINT collections_decisions_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES public.customers (id, tenant_id),
    CONSTRAINT collections_decisions_invoice_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES public.invoices (id, tenant_id, customer_id),
    CONSTRAINT collections_decisions_location_fkey FOREIGN KEY (location_id, tenant_id) REFERENCES public.service_locations (id, tenant_id),
    CONSTRAINT collections_decisions_meter_fkey FOREIGN KEY (meter_id, tenant_id) REFERENCES public.meters (id, tenant_id),
    CONSTRAINT collections_decisions_supersedes_fkey FOREIGN KEY (supersedes_id, tenant_id, customer_id)
        REFERENCES public.collections_decisions (id, tenant_id, customer_id),
    CONSTRAINT collections_decisions_created_by_fkey FOREIGN KEY (created_by, tenant_id) REFERENCES public.users (id, tenant_id),
    CONSTRAINT collections_decisions_act_check
        CHECK (act = ANY (ARRAY['notice', 'late_fee', 'disconnect_order', 'disconnect_execute', 'collections_referral'])),
    CONSTRAINT collections_decisions_outcome_check CHECK (outcome = ANY (ARRAY['eligible', 'blocked', 'unevaluable'])),
    CONSTRAINT collections_decisions_inputs_check CHECK (jsonb_typeof(inputs) = 'object' AND inputs_fingerprint ~ '[[:alnum:]]'),
    CONSTRAINT collections_decisions_calculated_by_check CHECK (calculated_by ~ '[[:alnum:]]')
);
CREATE INDEX idx_collections_decisions_subject ON public.collections_decisions (tenant_id, act, customer_id, record_seq);
CREATE INDEX idx_collections_decisions_supersedes ON public.collections_decisions (supersedes_id) WHERE supersedes_id IS NOT NULL;
CREATE INDEX idx_collections_decisions_invoice ON public.collections_decisions (invoice_id) WHERE invoice_id IS NOT NULL;
CREATE INDEX idx_collections_decisions_location ON public.collections_decisions (location_id) WHERE location_id IS NOT NULL;
COMMENT ON TABLE public.collections_decisions IS
    'v5.4.2-26 (C2-C6; CI-067, CI-069, CI-075). The core''s decision whether one collections act may happen: the act (notice, late_fee, disconnect_order, disconnect_execute, collections_referral), its subject at Kyle''s grain (CCK-7: a notice names its bill and the service location it threatens; a late fee and a referral, the bill; a disconnect, the location and optionally the meter), the evaluation date (the caller''s, never the database''s clock), the outcome (eligible, blocked, or unevaluable — which blocks: fail toward protection), every active condition and the one credited, every condition the core could not evaluate, the last day an eligible decision authorizes an act (valid_until, inclusive; an execute decision holds for its own day only), and its record: inputs, their fingerprint, the core version (calculated_by). Written by tally_app when the answer changes: one live decision per act and subject, a later one naming the one it supersedes; a re-run on the live decision''s date and facts is refused (idempotent, CI-075). The core evaluates; the database checks the record, never the rule (enforce_collections_decision). A blocked decision is the trace of the bypass that stopped an act. Add-only.';

DO $$ BEGIN
    ALTER TABLE public.collections_decisions ENABLE ROW LEVEL SECURITY;
    ALTER TABLE public.collections_decisions FORCE ROW LEVEL SECURITY;
    CREATE POLICY tenant_isolation ON public.collections_decisions USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())));
    CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION public.stamp_log_created_at();
    ALTER TABLE public.collections_decisions ENABLE ALWAYS TRIGGER a_stamp_created_at;
    CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION public.enforce_append_only();
    ALTER TABLE public.collections_decisions ENABLE ALWAYS TRIGGER append_only;
    CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_decisions FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete();
    ALTER TABLE public.collections_decisions ENABLE ALWAYS TRIGGER no_truncate;
    REVOKE ALL ON public.collections_decisions FROM PUBLIC, tally_app, tally_core;
    GRANT SELECT, INSERT ON public.collections_decisions TO tally_app;
    GRANT SELECT ON public.collections_decisions TO tally_core;
END $$;
REVOKE ALL ON SEQUENCE public.collections_record_seq FROM PUBLIC, tally_app, tally_core;
GRANT USAGE ON SEQUENCE public.collections_record_seq TO tally_app;


-- ----------------------------------------------------------------------------
-- 3. The helpers: tenancy, the subject's lock, the live decision, the act check
-- ----------------------------------------------------------------------------
-- The policy's own check comes after BEFORE triggers; a guard that reads
-- first would answer for a row the policy refuses. Another tenant's write is
-- refused as row security, before a guard reads anything for it.
CREATE OR REPLACE FUNCTION public.collections_tenant_check(p_table text, p_tenant_id uuid) RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path = public, pg_temp
    AS $$
BEGIN
    IF p_tenant_id IS NOT NULL AND NOT public.is_platform_admin() AND p_tenant_id IS DISTINCT FROM public.get_user_tenant_id()
       AND NOT coalesce((SELECT r.rolsuper OR r.rolbypassrls FROM pg_roles r WHERE r.rolname = current_user), false) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('new row violates row-level security policy for table "%s": a utility writes its own collections records only (v5.4.2-26)', p_table),
            ERRCODE = 'insufficient_privilege';
    END IF;
END;
$$;
COMMENT ON FUNCTION public.collections_tenant_check(text, uuid) IS
    'v5.4.2-26. Refuses (42501, as row security would) a field visit of another tenant than the session''s, before its guard reads the order (which the session could not see: the guard would answer "not found"). Decisions and approvals need none: nothing in their guards answers before the policy does. A platform admin, a superuser and a BYPASSRLS role pass.';
REVOKE ALL ON FUNCTION public.collections_tenant_check(text, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.collections_tenant_check(text, uuid) TO tally_app;

CREATE OR REPLACE FUNCTION public.collections_subject_lock(p_tenant_id uuid, p_act text, p_customer_id uuid, p_invoice_id uuid,
                                                           p_location_id uuid, p_meter_id uuid, p_what text) RETURNS void
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
BEGIN
    IF current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s runs only under READ COMMITTED: the subject''s lock serializes its decisions and acts, and only READ COMMITTED reads what a writer it waited for committed (v5.4.2-26)', p_what),
            ERRCODE = 'invalid_transaction_state';
    END IF;
    -- r2 (Opus B2): the meter is not in the key. Every subject at one
    -- location (the location-wide one and each meter's) shares one lock, so an
    -- act reads all their live decisions with none in flight.
    PERFORM pg_advisory_xact_lock(hashtextextended(concat_ws('/', 'collections', p_tenant_id, p_act, p_customer_id,
                                                             coalesce(p_invoice_id::text, '-'), coalesce(p_location_id::text, '-')), 0));
END;
$$;
COMMENT ON FUNCTION public.collections_subject_lock(uuid, text, uuid, uuid, uuid, uuid, text) IS
    'v5.4.2-26. Refuses outside READ COMMITTED (25000); takes the advisory lock of a collections subject (tenant, act, customer, bill, location), held to commit: the mutex its decisions and the acts citing them share. The meter is not in the key: a location''s subjects, with and without a meter, share one lock (p_meter_id is accepted and ignored).';
REVOKE ALL ON FUNCTION public.collections_subject_lock(uuid, text, uuid, uuid, uuid, uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.collections_subject_lock(uuid, text, uuid, uuid, uuid, uuid, text) TO tally_app;

-- The live decision of a subject: the one no other supersedes.
CREATE OR REPLACE FUNCTION public.collections_live_decision(p_tenant_id uuid, p_act text, p_customer_id uuid, p_invoice_id uuid,
                                                            p_location_id uuid, p_meter_id uuid) RETURNS public.collections_decisions
    LANGUAGE sql STABLE
    SET search_path = public, pg_temp
    AS $$
    SELECT d.* FROM public.collections_decisions d
     WHERE d.tenant_id = p_tenant_id AND d.act = p_act AND d.customer_id = p_customer_id
       AND d.invoice_id IS NOT DISTINCT FROM p_invoice_id AND d.location_id IS NOT DISTINCT FROM p_location_id
       AND d.meter_id IS NOT DISTINCT FROM p_meter_id
     ORDER BY d.record_seq DESC LIMIT 1
$$;
COMMENT ON FUNCTION public.collections_live_decision(uuid, text, uuid, uuid, uuid, uuid) IS
    'v5.4.2-26. The live decision of a collections subject (act, customer, bill, location, meter), or NULL: the latest recorded, since each decision after the first supersedes the live one under the subject''s lock (C4). Invoker rights.';
REVOKE ALL ON FUNCTION public.collections_live_decision(uuid, text, uuid, uuid, uuid, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.collections_live_decision(uuid, text, uuid, uuid, uuid, uuid) TO tally_app, tally_core;

-- A10. The decisions at a location that bind an act there and are not
-- eligible: for one act, customer and bill, the live decision of the whole
-- location and of each meter the act covers (its own, or every meter when it
-- names none) — r3 (Opus S3, Fable S2): only a meter deployed there on the
-- act's date. Live as of p_at when given (r3, Opus B1: an execution is judged
-- as of its arrival: a decision recorded after it does not count), else now.
-- The caller holds the location's subject lock for the act.
CREATE OR REPLACE FUNCTION public.collections_cover_blocks(p_tenant_id uuid, p_act text, p_customer_id uuid, p_invoice_id uuid,
                                                           p_location_id uuid, p_meter_id uuid, p_on date, p_at timestamp with time zone)
    RETURNS text
    LANGUAGE sql STABLE
    SET search_path = public, pg_temp
    AS $$
    SELECT string_agg(format('%s (%s%s)', l.id, l.outcome, coalesce(', meter ' || l.meter_id, ', the whole location')), '; ' ORDER BY l.id)
      FROM (SELECT DISTINCT ON (x.meter_id) x.* FROM public.collections_decisions x
             WHERE x.tenant_id = p_tenant_id AND x.act = p_act AND x.customer_id = p_customer_id
               AND x.invoice_id IS NOT DISTINCT FROM p_invoice_id AND x.location_id = p_location_id
               AND (p_at IS NULL OR x.created_at <= p_at)
             ORDER BY x.meter_id, x.record_seq DESC) l
     WHERE l.outcome <> 'eligible'
       AND (l.meter_id IS NULL
            OR ((p_meter_id IS NULL OR l.meter_id = p_meter_id)
                AND EXISTS (SELECT 1 FROM public.meter_deployments m
                             WHERE m.meter_id = l.meter_id AND m.location_id = p_location_id
                               AND daterange(m.install_date, m.removal_date, '[)') @> p_on)))
$$;
COMMENT ON FUNCTION public.collections_cover_blocks(uuid, text, uuid, uuid, uuid, uuid, date, timestamp with time zone) IS
    'v5.4.2-26 (A10, r2-r3). The live decisions for one act, customer and bill at a location that cover an act there and are not eligible, listed, or NULL: the location-wide one, and each meter''s (its own meter, or every meter when the act names none) for a meter deployed there on p_on. Live as of p_at (decisions recorded at or before it) when given, else as recorded now. Invoker rights; the caller holds the location''s subject lock.';
REVOKE ALL ON FUNCTION public.collections_cover_blocks(uuid, text, uuid, uuid, uuid, uuid, date, timestamp with time zone) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.collections_cover_blocks(uuid, text, uuid, uuid, uuid, uuid, date, timestamp with time zone) TO tally_app, tally_core;

-- C7. An act citing a decision: under the decision's subject lock, the
-- decision is for this act [A2], eligible [A3], live when the act is the
-- record itself [A4], for this subject [A5], and covers the act's date [A6];
-- no covering decision is blocked [A10]; a bill act's bill is not void [A11].
-- p_at (r3): an execution is judged as of its arrival — A4 and A10 read the
-- decisions recorded at or before it — so a block or a re-evaluation recorded
-- after the crew acted does not erase what they did. NULL: as recorded now.
CREATE OR REPLACE FUNCTION public.collections_act_check(p_decision_id uuid, p_act text, p_invoice_id uuid, p_location_id uuid,
                                                        p_meter_id uuid, p_on date, p_live boolean, p_what text,
                                                        p_at timestamp with time zone)
    RETURNS public.collections_decisions
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
DECLARE
    d       public.collections_decisions%ROWTYPE;
    v_bad   text;
BEGIN
    SELECT * INTO d FROM public.collections_decisions x WHERE x.id = p_decision_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: collections decision %s not found (or not visible) (v5.4.2-26)', p_what, p_decision_id),
            ERRCODE = 'foreign_key_violation';
    END IF;
    PERFORM public.collections_subject_lock(d.tenant_id, d.act, d.customer_id, d.invoice_id, d.location_id, d.meter_id, p_what);
    IF d.act <> p_act THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: decision %s decides %s, not %s [A2] (v5.4.2-26)', p_what, d.id, d.act, p_act),
            ERRCODE = 'check_violation';
    END IF;
    IF d.outcome <> 'eligible' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: decision %s is %s — only an eligible decision authorizes an act (an unevaluable one blocks) [A3] (v5.4.2-26)', p_what, d.id, d.outcome),
            ERRCODE = 'check_violation';
    END IF;
    IF p_live AND EXISTS (SELECT 1 FROM public.collections_decisions s WHERE s.supersedes_id = d.id AND (p_at IS NULL OR s.created_at <= p_at)) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: decision %s is superseded%s — the act cites the live decision for its subject [A4] (v5.4.2-26)', p_what, d.id,
                             CASE WHEN p_at IS NULL THEN '' ELSE ' by one recorded by ' || p_at END),
            ERRCODE = 'check_violation';
    END IF;
    IF d.act IN ('notice', 'late_fee', 'collections_referral') THEN
        IF p_invoice_id IS DISTINCT FROM d.invoice_id THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: decision %s is about bill %s, not %s [A5] (v5.4.2-26)', p_what, d.id, d.invoice_id, coalesce(p_invoice_id::text, 'no bill')),
                ERRCODE = 'check_violation';
        END IF;
    ELSIF p_location_id IS NOT NULL THEN
        IF p_location_id IS DISTINCT FROM d.location_id OR (d.meter_id IS NOT NULL AND p_meter_id IS DISTINCT FROM d.meter_id) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: decision %s is about location %s%s, not location %s%s [A5] (v5.4.2-26)', p_what, d.id, d.location_id,
                                 coalesce(' meter ' || d.meter_id, ''), p_location_id, coalesce(' meter ' || p_meter_id, '')),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    IF p_on < d.evaluation_date OR p_on > d.valid_until THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s: dated %s, outside decision %s''s window %s to %s [A6] (v5.4.2-26)', p_what, p_on, d.id, d.evaluation_date, d.valid_until),
            ERRCODE = 'check_violation';
    END IF;
    IF p_live THEN
        -- A10 (r2, Opus B2; fail toward protection): a block at the location
        -- binds every meter there.
        IF d.location_id IS NOT NULL THEN
            v_bad := public.collections_cover_blocks(d.tenant_id, d.act, d.customer_id, d.invoice_id, d.location_id,
                                                     coalesce(p_meter_id, d.meter_id), p_on, p_at);
            IF v_bad IS NOT NULL THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('%s: decision %s is eligible, but the live decision for the same act at location %s covering it is not: %s — a block at the location binds every meter there [A10] (v5.4.2-26)',
                                     p_what, d.id, d.location_id, v_bad),
                    ERRCODE = 'check_violation';
            END IF;
        END IF;
        -- A11 (r2, Opus S6): a bill act's bill is not void.
        IF d.invoice_id IS NOT NULL AND EXISTS (SELECT 1 FROM public.invoices i WHERE i.id = d.invoice_id AND i.status = 'void') THEN
            RAISE EXCEPTION USING
                MESSAGE = format('%s: bill %s is void — no collections act rests on it [A11] (v5.4.2-26)', p_what, d.invoice_id),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    RETURN d;
END;
$$;
COMMENT ON FUNCTION public.collections_act_check(uuid, text, uuid, uuid, uuid, date, boolean, text, timestamp with time zone) IS
    'v5.4.2-26 (C7). For an act citing a decision: reads the decision, takes its subject''s lock (READ COMMITTED; one lock per location, every meter''s subject included), then refuses unless it decides this act [A2], is eligible [A3], is live when p_live [A4], is about this bill (a bill act) or this location and meter (a disconnect act, when given) [A5], and its window covers p_on [A6]; when p_live (the act itself, not a log line), also unless no decision covering the act at its location is blocked or unevaluable (collections_cover_blocks) [A10], and a bill act''s bill is not void [A11]. p_at (an execution''s arrival): A4 and A10 read the decisions recorded at or before it; NULL, as recorded now. Returns the decision. The customer is the caller''s to compare where its row''s keys do not bind it (a field visit).';
REVOKE ALL ON FUNCTION public.collections_act_check(uuid, text, uuid, uuid, uuid, date, boolean, text, timestamp with time zone) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.collections_act_check(uuid, text, uuid, uuid, uuid, date, boolean, text, timestamp with time zone) TO tally_app;


-- ----------------------------------------------------------------------------
-- 4. The decision's guard (C3-C5)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_collections_decision() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
DECLARE
    v_bill_act  boolean := NEW.act IN ('notice', 'late_fee', 'collections_referral');
    v_status    text;
    v_bill_loc  uuid;
    v_loc_cust  uuid;
    v_found     boolean;
    v_all       text[] := NEW.active_conditions || NEW.unevaluable_conditions;
    v_bad       text;
    live        public.collections_decisions%ROWTYPE;
BEGIN
    -- Another tenant's decision is row security's to refuse: nothing below
    -- answers for a row the session cannot see before the policy does.
    -- C3a the subject's shape (CCK-7).
    IF (v_bill_act AND NEW.invoice_id IS NULL)
       OR (NOT v_bill_act AND NEW.invoice_id IS NOT NULL)
       OR (NEW.act = 'notice' AND NEW.location_id IS NULL)
       OR (NEW.act IN ('late_fee', 'collections_referral') AND (NEW.location_id IS NOT NULL OR NEW.meter_id IS NOT NULL))
       OR (NOT v_bill_act AND NEW.location_id IS NULL) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision: a %s names %s [C3a] (v5.4.2-26)', NEW.act,
                             CASE NEW.act WHEN 'notice' THEN 'its bill and the service location it threatens (a meter optional)'
                                          WHEN 'late_fee' THEN 'its bill only' WHEN 'collections_referral' THEN 'its bill only'
                                          ELSE 'its service location (a meter optional) and no bill' END),
            ERRCODE = 'check_violation';
    END IF;
    PERFORM public.collections_subject_lock(NEW.tenant_id, NEW.act, NEW.customer_id, NEW.invoice_id, NEW.location_id, NEW.meter_id, 'a collections decision');
    -- r4 (Opus S1, history-stamped-at-xact-start): a decision is recorded at
    -- its transaction's start, and an execution is judged by the decisions
    -- recorded by its arrival. A disconnect decision written in a
    -- transaction that began before an execution's arrival, after that
    -- execution was recorded, would read as recorded before the arrival
    -- though the execution never saw it: retry (40001), so it is recorded at
    -- a later instant. Both writers hold the location's subject lock. r5
    -- (Fable N2): an arrival at this transaction's very instant counts too,
    -- unless the execution is this transaction's own (recorded at its start).
    IF NEW.act IN ('disconnect_order', 'disconnect_execute') AND EXISTS (
           SELECT 1 FROM public.service_order_field_visits v JOIN public.service_orders o ON o.id = v.service_order_id
            WHERE v.outcome = 'executed' AND o.customer_id = NEW.customer_id AND o.location_id = NEW.location_id
              AND (v.arrived_at > pg_catalog.now() OR (v.arrived_at = pg_catalog.now() AND v.created_at <> pg_catalog.now()))) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision: an execution at location %s arrived after this transaction began (%s) and is already recorded — retry, so the decision is recorded after it (v5.4.2-26)',
                             NEW.location_id, pg_catalog.now()),
            ERRCODE = 'serialization_failure';
    END IF;

    -- C3b-C3e the subject's facts. Rows another tenant's or another
    -- customer's are the composite keys' to refuse.
    IF NEW.invoice_id IS NOT NULL THEN
        SELECT i.status, i.location_id INTO v_status, v_bill_loc FROM public.invoices i WHERE i.id = NEW.invoice_id;
        IF FOUND AND (NOT public.is_invoice_issued(v_status) OR v_status = 'void') THEN
            RAISE EXCEPTION USING
                MESSAGE = format('collections decision: bill %s is %s — collections decides on issued bills only, never a void one [C3b] (v5.4.2-26)', NEW.invoice_id, v_status),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    IF NEW.location_id IS NOT NULL THEN
        SELECT l.customer_id INTO v_loc_cust FROM public.service_locations l WHERE l.id = NEW.location_id;
        v_found := FOUND;
        IF v_found AND v_loc_cust IS DISTINCT FROM NEW.customer_id THEN
            RAISE EXCEPTION USING
                MESSAGE = format('collections decision: location %s is not customer %s''s [C3c] (v5.4.2-26)', NEW.location_id, NEW.customer_id),
                ERRCODE = 'check_violation';
        END IF;
        IF NEW.act = 'notice' AND v_bill_loc <> NEW.location_id THEN
            RAISE EXCEPTION USING
                MESSAGE = format('collections decision: a notice for bill %s threatens its own location %s, not %s [C3d] (v5.4.2-26)', NEW.invoice_id, v_bill_loc, NEW.location_id),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    IF NEW.meter_id IS NOT NULL AND NOT EXISTS (
           SELECT 1 FROM public.meter_deployments m
            WHERE m.meter_id = NEW.meter_id AND m.location_id = NEW.location_id
              AND daterange(m.install_date, m.removal_date, '[)') @> NEW.evaluation_date) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision: meter %s is not deployed at location %s on %s [C3e] (v5.4.2-26)', NEW.meter_id, NEW.location_id, NEW.evaluation_date),
            ERRCODE = 'check_violation';
    END IF;

    -- C3f the outcome's shape.
    IF (NEW.outcome = 'eligible' AND (cardinality(v_all) > 0 OR NEW.governing_condition IS NOT NULL
                                      OR NEW.valid_until IS NULL OR NEW.valid_until < NEW.evaluation_date))
       OR (NEW.outcome = 'blocked' AND (NEW.valid_until IS NOT NULL
                                        OR NOT coalesce(NEW.governing_condition = ANY (NEW.active_conditions), false)))
       OR (NEW.outcome = 'unevaluable' AND (cardinality(NEW.active_conditions) > 0 OR cardinality(NEW.unevaluable_conditions) = 0
                                            OR NEW.governing_condition IS NOT NULL OR NEW.valid_until IS NOT NULL)) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision: %s with active %s, unevaluable %s, credited %s, until %s — eligible names no condition and a last day from its evaluation date; blocked names an active condition and credits one of them; unevaluable names only what it could not evaluate; a non-eligible decision holds until the next [C3f] (v5.4.2-26)',
                             NEW.outcome, NEW.active_conditions, NEW.unevaluable_conditions, coalesce(NEW.governing_condition, 'none'), coalesce(NEW.valid_until::text, 'none')),
            ERRCODE = 'check_violation';
    END IF;
    -- C3g the vocabulary, no repeats (within either list).
    SELECT string_agg(c, ', ') INTO v_bad FROM unnest(v_all) c
     WHERE NOT EXISTS (SELECT 1 FROM public.collections_conditions k WHERE k.condition_code = c);
    IF v_bad IS NOT NULL
       OR cardinality(NEW.active_conditions) <> (SELECT count(DISTINCT c) FROM unnest(NEW.active_conditions) c)
       OR cardinality(NEW.unevaluable_conditions) <> (SELECT count(DISTINCT c) FROM unnest(NEW.unevaluable_conditions) c) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision: conditions come from collections_conditions, each once (%s) [C3g] (v5.4.2-26)', coalesce('unknown: ' || v_bad, 'one named twice')),
            ERRCODE = 'check_violation';
    END IF;
    -- C3h an execute decision holds for its own day (EWE is daily; no relying
    -- on an older evaluation at execution).
    IF NEW.act = 'disconnect_execute' AND NEW.outcome = 'eligible' AND NEW.valid_until <> NEW.evaluation_date THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision: an execute decision holds for its own day only (%s, not until %s) [C3h] (v5.4.2-26)', NEW.evaluation_date, NEW.valid_until),
            ERRCODE = 'check_violation';
    END IF;
    -- C3j no evaluation for a day that has not come.
    IF NEW.evaluation_date > (pg_catalog.now() AT TIME ZONE 'UTC')::date THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision: evaluated for %s, a day that has not come [C3j] (v5.4.2-26)', NEW.evaluation_date),
            ERRCODE = 'check_violation';
    END IF;

    -- C4, C5 one live decision per act and subject; idempotent against it.
    live := public.collections_live_decision(NEW.tenant_id, NEW.act, NEW.customer_id, NEW.invoice_id, NEW.location_id, NEW.meter_id);
    IF (NEW.supersedes_id IS NULL AND live.id IS NOT NULL)
       OR (NEW.supersedes_id IS NOT NULL AND live.id IS DISTINCT FROM NEW.supersedes_id) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision: the live decision for this %s is %s; a new decision names it as the one it supersedes [C4a] (v5.4.2-26)',
                             NEW.act, coalesce(live.id::text, 'none')),
            ERRCODE = 'check_violation';
    END IF;
    IF live.id IS NOT NULL AND NEW.evaluation_date < live.evaluation_date THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision: evaluated %s, before the live decision''s %s [C4b] (v5.4.2-26)', NEW.evaluation_date, live.evaluation_date),
            ERRCODE = 'check_violation';
    END IF;
    IF live.id IS NOT NULL AND NEW.evaluation_date = live.evaluation_date AND NEW.inputs_fingerprint = live.inputs_fingerprint THEN
        RAISE EXCEPTION USING
            MESSAGE = format('collections decision: decision %s already decided this on %s from the same facts (%s) — a re-run changes nothing [C5] (v5.4.2-26)',
                             live.id, live.evaluation_date, live.inputs_fingerprint),
            ERRCODE = 'check_violation';
    END IF;

    NEW.recorded_txid := txid_current();
    NEW.record_seq    := nextval('public.collections_record_seq');
    BEGIN
        NEW.created_by := NULLIF(current_setting('app.user_id', true), '')::uuid;
    EXCEPTION WHEN OTHERS THEN
        NEW.created_by := NULL;
    END;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION public.enforce_collections_decision() IS
    'v5.4.2-26 (C3-C5). BEFORE INSERT on collections_decisions — record integrity, not evaluation (the core''s): the subject''s shape [C3a]; under the subject''s lock (READ COMMITTED): the bill issued [C3b], the location the customer''s [C3c] and a notice''s the bill''s own [C3d], a meter deployed there on the evaluation date [C3e]; the outcome''s shape [C3f]; conditions from the vocabulary, each once [C3g]; an eligible execute decision for its own day [C3h]; no future evaluation date (UTC) [C3j]; (r4) a disconnect decision whose transaction began before an already recorded execution at its location arrived is refused 40001, to be retried; one live decision per subject — a first names nothing, a successor names the live one [C4a] and is evaluated no earlier [C4b]; the live decision''s date and fingerprint again is refused [C5]. Stamps created_by, recorded_txid and record_seq.';
REVOKE ALL ON FUNCTION public.enforce_collections_decision() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER b_enforce_collections_decision BEFORE INSERT ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION public.enforce_collections_decision();
ALTER TABLE public.collections_decisions ENABLE ALWAYS TRIGGER b_enforce_collections_decision;


-- ----------------------------------------------------------------------------
-- 5. Field visits and approvals: tables (F1, F3)
-- ----------------------------------------------------------------------------
CREATE TABLE public.service_order_field_visits (
    id                          uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id                   uuid NOT NULL,
    service_order_id            uuid NOT NULL,
    arrived_at                  timestamp with time zone NOT NULL,
    captured_meter_serial       text,
    captured_location_number    text,
    expected_location_id        uuid,
    expected_location_number    text,
    expected_meter_id           uuid,
    expected_meter_serial       text,
    matched                     boolean DEFAULT false NOT NULL,
    outcome                     text NOT NULL,
    abort_reason                text,
    collections_decision_id     uuid,
    mismatch_approval_id        uuid,
    no_evidence_approval_id     uuid,
    evidence_refs               text[] DEFAULT '{}' NOT NULL,
    later_blocks                text,
    notes                       text,
    record_seq                  bigint,
    created_at                  timestamp with time zone DEFAULT now() NOT NULL,
    created_by                  uuid,
    CONSTRAINT service_order_field_visits_pkey PRIMARY KEY (id),
    CONSTRAINT service_order_field_visits_id_tenant_id_key UNIQUE (id, tenant_id),
    CONSTRAINT service_order_field_visits_order_fkey FOREIGN KEY (service_order_id, tenant_id) REFERENCES public.service_orders (id, tenant_id),
    CONSTRAINT service_order_field_visits_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id) REFERENCES public.collections_decisions (id, tenant_id),
    CONSTRAINT service_order_field_visits_created_by_fkey FOREIGN KEY (created_by, tenant_id) REFERENCES public.users (id, tenant_id),
    CONSTRAINT service_order_field_visits_outcome_check
        CHECK (outcome = ANY (ARRAY['executed', 'aborted'])
               AND (outcome = 'aborted') = (abort_reason IS NOT NULL)
               AND (abort_reason IS NULL OR abort_reason = ANY (ARRAY['meter_mismatch', 'payment_shown', 'medical_evidence', 'dispute_pending',
                                                                       'no_access', 'safety', 'other']))
               AND (outcome = 'executed' OR (collections_decision_id IS NULL AND mismatch_approval_id IS NULL AND no_evidence_approval_id IS NULL)))
);
CREATE UNIQUE INDEX service_order_field_visits_one_executed ON public.service_order_field_visits (service_order_id) WHERE outcome = 'executed';
CREATE UNIQUE INDEX service_order_field_visits_one_per_decision ON public.service_order_field_visits (collections_decision_id) WHERE collections_decision_id IS NOT NULL;
CREATE INDEX idx_field_visits_order ON public.service_order_field_visits (service_order_id, record_seq);
CREATE INDEX idx_field_visits_tenant ON public.service_order_field_visits (tenant_id);
COMMENT ON TABLE public.service_order_field_visits IS
    'v5.4.2-26 (F1, F2; CI-071, D9-1, D3A-1). A visit to a disconnect order, add-only, written by the field tool through the same API as any third-party tool: when the tech arrived (the caller''s fact), the meter serial and service point captured on site (as observed), what the database expected — the order''s location and its number, the order''s meter or else the one meter deployed at the location on the arrival date — and whether they match (case and surrounding blanks aside, and the expected meter deployed there that day: the address matching while the meter drifted is a mismatch). Outcome executed, or aborted with a reason (PA 56.94''s reasons; tariff options for a Texas city). An execution captures both values, cites its execute decision (eligible, live, the order''s location, that day), and needs a match or a supervisor''s mismatch approval, and evidence or a supervisor''s no-evidence approval — each of its own order and kind; under a mismatch approval it captures what the approved visit saw. One execution per order and per decision. later_blocks (r4): the database''s note, at the sync, of the decisions recorded after the arrival that would refuse the execution now — a supervisor''s report of executions recorded against a later block reads it.';
COMMENT ON COLUMN public.service_order_field_visits.later_blocks IS
    'v5.4.2-26 (r4, residual R8). Filled by the database on an execution: the execute and order decisions covering it that, as recorded at the sync, are not eligible — each recorded after the arrival, since one recorded by then refuses the execution. NULL when none. The arrival is the field tool''s fact; this records that the execution was admitted against a later block.';

CREATE TABLE public.service_order_field_approvals (
    id                  uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    tenant_id           uuid NOT NULL,
    service_order_id    uuid NOT NULL,
    kind                text NOT NULL,
    visit_id            uuid,
    reason_code         text NOT NULL,
    evidence_ref        text,
    approved_by         uuid NOT NULL,
    created_at          timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT service_order_field_approvals_pkey PRIMARY KEY (id),
    CONSTRAINT service_order_field_approvals_id_tenant_id_key UNIQUE (id, tenant_id),
    CONSTRAINT service_order_field_approvals_order_fkey FOREIGN KEY (service_order_id, tenant_id) REFERENCES public.service_orders (id, tenant_id),
    CONSTRAINT service_order_field_approvals_visit_fkey FOREIGN KEY (visit_id, tenant_id) REFERENCES public.service_order_field_visits (id, tenant_id),
    CONSTRAINT service_order_field_approvals_approved_by_fkey FOREIGN KEY (approved_by, tenant_id) REFERENCES public.users (id, tenant_id),
    CONSTRAINT service_order_field_approvals_kind_check CHECK (kind = ANY (ARRAY['meter_mismatch', 'no_evidence'])),
    CONSTRAINT service_order_field_approvals_reason_code_check CHECK (reason_code ~ '^[a-z][a-z0-9_]*$')
);
CREATE INDEX idx_field_approvals_order ON public.service_order_field_approvals (service_order_id);
CREATE INDEX idx_field_approvals_tenant ON public.service_order_field_approvals (tenant_id);
COMMENT ON TABLE public.service_order_field_approvals IS
    'v5.4.2-26 (F3; D9-1, CI-071, R-38 attachment 2). A supervisor''s approval to execute a disconnect order despite a meter mismatch or without photo evidence, add-only: the order (a disconnect), the kind, a reason code, and the approver — stamped by the database from the session''s user (app.user_id), who must be an active tenant_admin of the order''s own utility — Tally staff act through that utility''s Tally User, never as a platform administrator themselves (r2). A mismatch approval names the aborted, unmatched visit whose mismatch it approves and an evidence reference (lifting a protection needs evidence); a no-evidence approval names no visit. Each belongs to one order, and an order has one execution, so an approval is used once.';

ALTER TABLE public.service_order_field_visits
    ADD CONSTRAINT service_order_field_visits_mismatch_approval_fkey
        FOREIGN KEY (mismatch_approval_id, tenant_id) REFERENCES public.service_order_field_approvals (id, tenant_id),
    ADD CONSTRAINT service_order_field_visits_no_evidence_approval_fkey
        FOREIGN KEY (no_evidence_approval_id, tenant_id) REFERENCES public.service_order_field_approvals (id, tenant_id);

DO $$
DECLARE
    t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['service_order_field_visits', 'service_order_field_approvals'] LOOP
        EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
        EXECUTE format('ALTER TABLE public.%I FORCE ROW LEVEL SECURITY', t);
        EXECUTE format('CREATE POLICY tenant_isolation ON public.%I USING ((public.is_platform_admin() OR (tenant_id = public.get_user_tenant_id())))', t);
        EXECUTE format('CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.%I FOR EACH ROW EXECUTE FUNCTION public.stamp_log_created_at()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER a_stamp_created_at', t);
        EXECUTE format('CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.enforce_append_only()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER append_only', t);
        EXECUTE format('CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.%I FOR EACH STATEMENT EXECUTE FUNCTION public.enforce_no_hard_delete()', t);
        EXECUTE format('ALTER TABLE public.%I ENABLE ALWAYS TRIGGER no_truncate', t);
        EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC, tally_app, tally_core', t);
        EXECUTE format('GRANT SELECT, INSERT ON public.%I TO tally_app', t);
        EXECUTE format('GRANT SELECT ON public.%I TO tally_core', t);
    END LOOP;
END $$;


-- ----------------------------------------------------------------------------
-- 6. The acts' columns and keys (C7, E1)
-- ----------------------------------------------------------------------------
ALTER TABLE public.dunning_events ADD COLUMN collections_decision_id uuid;
-- r2 (Codex B2): the recording order of a bill's events, by the database.
ALTER TABLE public.dunning_events ADD COLUMN record_seq bigint;
-- One composite key binds the bill, its tenant and its customer (E1); the
-- name is kept (-19's check reads it: no cascade).
ALTER TABLE public.dunning_events DROP CONSTRAINT dunning_events_invoice_id_fkey;
ALTER TABLE public.dunning_events
    ADD CONSTRAINT dunning_events_invoice_id_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES public.invoices (id, tenant_id, customer_id),
    ADD CONSTRAINT dunning_events_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id)
        REFERENCES public.collections_decisions (id, tenant_id, customer_id);
-- r2 (Fable S2): one step per decision and bill — a disconnection reaches
-- every bill of its customer that it rests on; a notice, a late fee and a
-- referral have one bill each.
CREATE UNIQUE INDEX dunning_events_one_per_decision ON public.dunning_events (collections_decision_id, invoice_id) WHERE collections_decision_id IS NOT NULL;
CREATE INDEX idx_dunning_events_bill_seq ON public.dunning_events (invoice_id, record_seq);
COMMENT ON COLUMN public.dunning_events.collections_decision_id IS
    'v5.4.2-26 (C7). The decision a gated step cites — shutoff_notice_sent (notice), late_fee_applied (late_fee), shutoff_scheduled (disconnect_order), disconnected (disconnect_execute), sent_to_collections (collections_referral) — and only those. A notice or a referral is the act: the live decision. A late fee, a scheduled shutoff and a disconnection are logged here after their own record (the charge, the order, the executed visit) cites the decision. One step per decision and bill (a disconnection is logged on each bill of its customer it rests on).';

ALTER TABLE public.adhoc_charges ADD COLUMN collections_decision_id uuid;
ALTER TABLE public.adhoc_charges
    ADD CONSTRAINT adhoc_charges_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id)
        REFERENCES public.collections_decisions (id, tenant_id, customer_id);
CREATE UNIQUE INDEX adhoc_charges_one_per_decision ON public.adhoc_charges (collections_decision_id) WHERE collections_decision_id IS NOT NULL;
COMMENT ON COLUMN public.adhoc_charges.collections_decision_id IS
    'v5.4.2-26 (C7). A late fee''s decision: the live, eligible late_fee decision for the bill it names (triggered_by_invoice_id), whose window covers its effective date. Required for a late fee or penalty (charge_type late_fee or penalty: since -26 a penalty charge is a late penalty; any other penalty takes another type), absent otherwise; written once, as is the late fee''s bill. One charge per decision; its amount is above zero (r5). It reaches the account by one route (r4-r5): one line at its amount on a bill that is not void, or its late_fee postings and their reversal trees on the ledger, never more than its amount standing; a line or ledger row of another type never names it.';

ALTER TABLE public.service_orders ADD COLUMN collections_decision_id uuid;
ALTER TABLE public.service_orders
    ADD CONSTRAINT service_orders_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id)
        REFERENCES public.collections_decisions (id, tenant_id, customer_id);
CREATE UNIQUE INDEX service_orders_one_per_decision ON public.service_orders (collections_decision_id) WHERE collections_decision_id IS NOT NULL;
COMMENT ON COLUMN public.service_orders.collections_decision_id IS
    'v5.4.2-26 (C7, F4). A disconnect order''s decision: the live, eligible disconnect_order decision for its location (and meter, when the decision names one) whose window covers the day the order is recorded. Required for a disconnect, absent otherwise; written once. One order per decision.';


-- ----------------------------------------------------------------------------
-- 7. The dunning guard and the stage (C7, E2)
-- ----------------------------------------------------------------------------
-- The act a dunning step is, when it is gated.
CREATE OR REPLACE FUNCTION public.collections_dunning_act(p_event_type text) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path = public, pg_temp
    AS $$
    SELECT CASE p_event_type WHEN 'shutoff_notice_sent' THEN 'notice' WHEN 'late_fee_applied' THEN 'late_fee'
                             WHEN 'shutoff_scheduled' THEN 'disconnect_order' WHEN 'disconnected' THEN 'disconnect_execute'
                             WHEN 'sent_to_collections' THEN 'collections_referral' END
$$;
COMMENT ON FUNCTION public.collections_dunning_act(text) IS
    'v5.4.2-26 (C7). The collections act a dunning step is, or NULL when the step is not gated (reminder_sent, reconnected, payment_plan_created, payment_plan_broken, written_off, resolved).';
REVOKE ALL ON FUNCTION public.collections_dunning_act(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.collections_dunning_act(text) TO tally_app, tally_core;

-- The stage a dunning step moves its bill to from the stage it is at (E2);
-- NULL moves nothing. r2 (Opus S1, Fable S1, Codex N2; settled by rule, plan
-- r2 item 6): the escalation steps move a bill only forward along the
-- ladder current -> reminder_sent -> late_fee_assessed -> shutoff_warning ->
-- shutoff_scheduled -> disconnected -> collections, so a repeat late fee
-- (a monthly penalty, Ryan 2026-11-22) or a later reminder leaves a bill
-- further along where it is. From payment_plan an escalation step moves it to
-- the step's stage (collections resume after a broken plan, which itself
-- moves nothing, R3). r3 (Opus S4, Fable N2; settled by rule): a resolved or
-- written-off bill reopens only on a gated step — a decision stands behind
-- it — so an ungated escalation step (today, a reminder) leaves it where it
-- is; r4 (Opus N6) keys this on the step being ungated, not on its name. A
-- gated step whose decision is not about this bill leaves it too (r4, Opus
-- S2): enforce_dunning_event's, since only the event knows the decision. A
-- plan, a write-off and a resolution move as named.
CREATE OR REPLACE FUNCTION public.collections_dunning_stage(p_event_type text, p_from text) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path = public, pg_temp
    AS $$
    WITH t AS (
        SELECT CASE p_event_type WHEN 'reminder_sent' THEN 'reminder_sent' WHEN 'late_fee_applied' THEN 'late_fee_assessed'
                                 WHEN 'shutoff_notice_sent' THEN 'shutoff_warning' WHEN 'shutoff_scheduled' THEN 'shutoff_scheduled'
                                 WHEN 'disconnected' THEN 'disconnected' WHEN 'payment_plan_created' THEN 'payment_plan'
                                 WHEN 'sent_to_collections' THEN 'collections' WHEN 'written_off' THEN 'written_off'
                                 WHEN 'resolved' THEN 'resolved' END AS target,
               p_event_type IN ('reminder_sent', 'late_fee_applied', 'shutoff_notice_sent', 'shutoff_scheduled', 'disconnected', 'sent_to_collections') AS escalation,
               ARRAY['current', 'reminder_sent', 'late_fee_assessed', 'shutoff_warning', 'shutoff_scheduled', 'disconnected', 'collections'] AS ladder)
    SELECT CASE WHEN t.target IS NULL THEN NULL
                WHEN t.escalation AND array_position(t.ladder, p_from) >= array_position(t.ladder, t.target) THEN p_from
                WHEN t.escalation AND p_from IN ('resolved', 'written_off') AND public.collections_dunning_act(p_event_type) IS NULL THEN p_from
                ELSE t.target END
      FROM t
$$;
COMMENT ON FUNCTION public.collections_dunning_stage(text, text) IS
    'v5.4.2-26 (E2). The dunning stage a step moves its bill to from p_from: an escalation step (reminder, late fee, shutoff notice, shutoff scheduled, disconnected, referral) moves only forward along current -> reminder_sent -> late_fee_assessed -> shutoff_warning -> shutoff_scheduled -> disconnected -> collections (a repeat step on a bill further along leaves it there); from payment_plan it moves to the step''s stage; from resolved or written_off only a gated step does (an ungated one, a reminder, leaves it; enforce_dunning_event also leaves it for a gated step whose decision is not about this bill); payment_plan_created, written_off and resolved move as named; reconnected and payment_plan_broken move none (no source says which stage follows them; residual R3).';
REVOKE ALL ON FUNCTION public.collections_dunning_stage(text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.collections_dunning_stage(text, text) TO tally_app, tally_core;

CREATE OR REPLACE FUNCTION public.enforce_dunning_event() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
DECLARE
    v_act   text := public.collections_dunning_act(NEW.event_type);
    v_new   text;
    v_prev  text;
    v_log   boolean := NEW.event_type IN ('late_fee_applied', 'shutoff_scheduled', 'disconnected');
    v_status text;
    d       public.collections_decisions%ROWTYPE;
BEGIN
    IF (v_act IS NULL) <> (NEW.collections_decision_id IS NULL) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('dunning event: %s %s [A1] (v5.4.2-26)', NEW.event_type,
                             CASE WHEN v_act IS NULL THEN 'is not a gated act and cites no decision' ELSE 'is a collections act and cites its decision (act ' || v_act || ')' END),
            ERRCODE = 'check_violation';
    END IF;
    IF v_act IS NOT NULL THEN
        d := public.collections_act_check(NEW.collections_decision_id, v_act, NEW.invoice_id, NULL, NULL,
                                          (NEW.event_date AT TIME ZONE 'UTC')::date, NOT v_log, 'dunning event ' || NEW.event_type, NULL);
        -- A8 a log line needs the act's own record.
        IF (NEW.event_type = 'late_fee_applied'
              AND NOT EXISTS (SELECT 1 FROM public.adhoc_charges c WHERE c.collections_decision_id = d.id AND c.status NOT IN ('void', 'waived', 'void_pending_rebill')))
           OR (NEW.event_type = 'shutoff_scheduled'
              AND NOT EXISTS (SELECT 1 FROM public.service_orders o WHERE o.collections_decision_id = d.id))
           OR (NEW.event_type = 'disconnected'
              AND NOT EXISTS (SELECT 1 FROM public.service_order_field_visits v WHERE v.collections_decision_id = d.id)) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('dunning event: %s logs an act, and no %s cites decision %s [A8] (v5.4.2-26)', NEW.event_type,
                                 CASE NEW.event_type WHEN 'late_fee_applied' THEN 'standing (not void or waived) late-fee charge' WHEN 'shutoff_scheduled' THEN 'disconnect order'
                                                     ELSE 'executed field visit' END, d.id),
                ERRCODE = 'check_violation';
        END IF;
    END IF;

    -- E2 the stage: the bill's row is the stage's lock. The stage it is at is
    -- the latest stage-moving event's, read from the events (r2, Codex B2):
    -- the projection on the bill moves in an AFTER trigger, which an earlier
    -- row of the same statement has not yet run; the events it has inserted
    -- are visible here.
    SELECT i.status INTO v_status FROM public.invoices i WHERE i.id = NEW.invoice_id FOR NO KEY UPDATE;
    -- r3 (Opus N3, Fable N6): no step on a void bill. (A step on a draft
    -- bill is the core's to avoid, R7: earlier patches' tests log steps on
    -- draft bills.)
    IF v_status = 'void' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('dunning event: bill %s is void — no collections step is recorded on it [E2c] (v5.4.2-26)', NEW.invoice_id),
            ERRCODE = 'check_violation';
    END IF;
    SELECT e.new_stage INTO v_prev FROM public.dunning_events e
     WHERE e.invoice_id = NEW.invoice_id AND e.new_stage IS NOT NULL
     ORDER BY e.record_seq DESC LIMIT 1;
    v_prev := coalesce(v_prev, 'current');
    v_new  := public.collections_dunning_stage(NEW.event_type, v_prev);
    -- r4 (Opus S2, Fable N4; settled by rule): a closed bill reopens only on
    -- a step whose decision is about this bill (a notice, a late fee, a
    -- referral). A disconnection's or an order's decision names a location,
    -- not a bill: logged on a resolved or written-off bill, it leaves it.
    IF v_prev IN ('resolved', 'written_off') AND v_new IS NOT NULL AND v_act IS NOT NULL
       AND d.invoice_id IS DISTINCT FROM NEW.invoice_id THEN
        v_new := v_prev;
    END IF;
    NEW.record_seq := nextval('public.collections_record_seq');
    IF v_new IS NULL THEN
        IF NEW.new_stage IS NOT NULL OR NEW.previous_stage IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('dunning event: %s moves no stage and names none [E2b] (v5.4.2-26)', NEW.event_type),
                ERRCODE = 'check_violation';
        END IF;
    ELSE
        IF NEW.new_stage IS DISTINCT FROM v_new AND NEW.new_stage IS NOT NULL
           OR NEW.previous_stage IS DISTINCT FROM v_prev AND NEW.previous_stage IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('dunning event: %s moves the bill from %s to %s, not from %s to %s [E2b] (v5.4.2-26)', NEW.event_type, v_prev, v_new,
                                 coalesce(NEW.previous_stage, '(any)'), coalesce(NEW.new_stage, '(any)')),
                ERRCODE = 'check_violation';
        END IF;
        NEW.previous_stage := v_prev;
        NEW.new_stage      := v_new;
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION public.enforce_dunning_event() IS
    'v5.4.2-26 (C7, E2). BEFORE INSERT on dunning_events: a gated step cites a decision and no other does [A1]; the decision is checked by collections_act_check on the event''s UTC date — live for a notice or a referral, which are the act; for late_fee_applied, shutoff_scheduled and disconnected, which log an act with its own record, that record (the late-fee charge, the disconnect order, the executed visit) cites the decision [A8]. Then, under the bill''s row lock: no step on a void bill [E2c] (r3); fills previous_stage (the latest stage-moving event''s, by record_seq) and new_stage from collections_dunning_stage — a resolved or written-off bill stays where it is unless the step''s decision is about this bill (r4) — refusing a caller''s that disagree [E2b]; stamps record_seq; z_dunning_move_stage moves the bill.';
REVOKE ALL ON FUNCTION public.enforce_dunning_event() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER b_enforce_dunning_event BEFORE INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION public.enforce_dunning_event();
ALTER TABLE public.dunning_events ENABLE ALWAYS TRIGGER b_enforce_dunning_event;

CREATE OR REPLACE FUNCTION public.dunning_move_stage() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
BEGIN
    -- The bill's row is rewritten even when the stage is unchanged (a repeat
    -- step): a REPEATABLE READ writer of a step on the same bill then fails
    -- with 40001 rather than chain from a snapshot that missed this step
    -- (Fable r2 N1). Do not skip the no-op update.
    IF NEW.new_stage IS NOT NULL THEN
        UPDATE public.invoices SET dunning_stage = NEW.new_stage WHERE id = NEW.invoice_id;
    END IF;
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION public.dunning_move_stage() IS
    'v5.4.2-26 (E2). AFTER INSERT on dunning_events: moves the bill''s dunning_stage to the event''s new_stage (the guard filled it). The only writer of invoices.dunning_stage (enforce_dunning_stage_projection fences every other).';
REVOKE ALL ON FUNCTION public.dunning_move_stage() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER z_dunning_move_stage AFTER INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION public.dunning_move_stage();
ALTER TABLE public.dunning_events ENABLE ALWAYS TRIGGER z_dunning_move_stage;

-- E2 the stage is written only by the move (a trigger at depth 1 updating
-- the bill: depth 2 here; memory trigger-depth-fence-inside-guard).
CREATE OR REPLACE FUNCTION public.enforce_dunning_stage_projection() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
BEGIN
    IF pg_trigger_depth() < 2
       AND ((TG_OP = 'INSERT' AND NEW.dunning_stage IS DISTINCT FROM 'current')
            OR (TG_OP = 'UPDATE' AND NEW.dunning_stage IS DISTINCT FROM OLD.dunning_stage)) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('bill %s: dunning_stage is the database''s — it moves when a dunning event is recorded; a bill is born at current [E2a] (v5.4.2-26)', NEW.id),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION public.enforce_dunning_stage_projection() IS
    'v5.4.2-26 (E2). BEFORE INSERT OR UPDATE OF dunning_stage on invoices, for every role: a bill is born at current, and its stage changes only from dunning_move_stage (trigger depth 2) [E2a]. A trigger-depth fence: it holds while tally_app can define no code (residual R5).';
REVOKE ALL ON FUNCTION public.enforce_dunning_stage_projection() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER a_enforce_dunning_stage_projection BEFORE INSERT OR UPDATE OF dunning_stage ON public.invoices
    FOR EACH ROW EXECUTE FUNCTION public.enforce_dunning_stage_projection();
ALTER TABLE public.invoices ENABLE ALWAYS TRIGGER a_enforce_dunning_stage_projection;
COMMENT ON COLUMN public.invoices.dunning_stage IS
    'Collections stage. v5.4.2-26: the database''s — the stage of the latest stage-moving dunning event (collections_dunning_stage), moved by dunning_move_stage; a bill is born at current and no one writes it directly.';

-- E3 the late-fee counters go: a bill''s late fees are its late_fee charges.
ALTER TABLE public.invoices DROP COLUMN late_fee_assessed, DROP COLUMN late_fee_amount;


-- ----------------------------------------------------------------------------
-- 8. Late-fee charges (C7)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_adhoc_charge_decision() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF NEW.collections_decision_id IS DISTINCT FROM OLD.collections_decision_id
           OR (OLD.collections_decision_id IS NOT NULL AND NEW.triggered_by_invoice_id IS DISTINCT FROM OLD.triggered_by_invoice_id)
           OR (NEW.charge_type IN ('late_fee', 'penalty')) <> (OLD.charge_type IN ('late_fee', 'penalty')) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('charge %s: a late fee''s decision and bill are written once, and no charge becomes or stops being a late fee [A9] (v5.4.2-26)', NEW.id),
                ERRCODE = 'check_violation';
        END IF;
        RETURN NEW;
    END IF;
    -- r2 (Opus S2, guard-the-act-not-the-label): a late fee is gated under
    -- either name a charge can carry for it.
    IF (NEW.charge_type IN ('late_fee', 'penalty')) <> (NEW.collections_decision_id IS NOT NULL) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('charge %s: %s [A1] (v5.4.2-26)', NEW.charge_number,
                             CASE WHEN NEW.charge_type IN ('late_fee', 'penalty') THEN 'a late fee or penalty cites its late_fee decision' ELSE 'only a late fee or penalty cites a collections decision' END),
            ERRCODE = 'check_violation';
    END IF;
    -- r5 (Fable S1): a late fee is a positive amount; the ledger's bound on
    -- it (A13) reads upward only. r6 (Fable r5 S1, check-passes-null): NaN
    -- is above every number in PostgreSQL's numeric order, so it is named.
    IF NEW.collections_decision_id IS NOT NULL AND NOT (NEW.amount > 0 AND NEW.amount <> 'NaN'::numeric) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('charge %s: a late fee or penalty is an amount above zero, and a number, not %s [A1] (v5.4.2-26)', NEW.charge_number, NEW.amount),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.collections_decision_id IS NOT NULL THEN
        PERFORM public.collections_act_check(NEW.collections_decision_id, 'late_fee', NEW.triggered_by_invoice_id, NULL, NULL,
                                             NEW.effective_date, true, 'late-fee charge ' || NEW.charge_number, NULL);
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION public.enforce_adhoc_charge_decision() IS
    'v5.4.2-26 (C7). BEFORE INSERT OR UPDATE OF collections_decision_id, triggered_by_invoice_id, charge_type on adhoc_charges: a late fee or penalty (charge_type late_fee or penalty) cites its decision and no other charge does, and its amount is above zero and not NaN (r5, r6) [A1]; the decision is the live, eligible late_fee decision for the bill the charge names, covering its effective date (collections_act_check); once cited, the decision and the bill are written once [A9].';
REVOKE ALL ON FUNCTION public.enforce_adhoc_charge_decision() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER a_enforce_adhoc_charge_decision BEFORE INSERT OR UPDATE OF collections_decision_id, triggered_by_invoice_id, charge_type ON public.adhoc_charges
    FOR EACH ROW EXECUTE FUNCTION public.enforce_adhoc_charge_decision();
ALTER TABLE public.adhoc_charges ENABLE ALWAYS TRIGGER a_enforce_adhoc_charge_decision;

-- r4 (Opus B1, Fable B1, Codex B2): a late fee's guards read other rows
-- (the charge's lines and postings) under the charge's advisory lock, so they
-- run only under READ COMMITTED, which reads what a writer they waited for
-- committed (every-guard-reading-other-rows-pins-isolation); the charge is
-- read after the lock, FOR SHARE, so a status change waits or is seen.
CREATE OR REPLACE FUNCTION public.collections_late_fee_lock(p_charge_id uuid, p_what text) RETURNS void
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
BEGIN
    IF current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('%s runs only under READ COMMITTED: the late-fee charge''s lock orders its lines and postings, and only READ COMMITTED reads what a writer it waited for committed (v5.4.2-26)', p_what),
            ERRCODE = 'invalid_transaction_state';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('collections/late-fee-charge/' || p_charge_id::text, 0));
END;
$$;
COMMENT ON FUNCTION public.collections_late_fee_lock(uuid, text) IS
    'v5.4.2-26 (r3-r4). Refuses outside READ COMMITTED (25000); takes a late-fee charge''s advisory lock, held to commit: the mutex its bill lines and ledger postings share.';
REVOKE ALL ON FUNCTION public.collections_late_fee_lock(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.collections_late_fee_lock(uuid, text) TO tally_app;

-- r4 (Codex B1, Opus B1c, Fable S1): what of a late-fee charge stands on the
-- ledger — each late_fee posting of it plus everything filed under it
-- (ledger_entry_remaining, -23: the posting and its whole reversal tree), so
-- a partial reversal leaves the rest standing, and a restored one counts.
CREATE OR REPLACE FUNCTION public.collections_late_fee_net(p_charge_id uuid) RETURNS numeric
    LANGUAGE sql STABLE
    SET search_path = public, pg_temp
    AS $$
    SELECT coalesce(sum(public.ledger_entry_remaining(l.id)), 0)
      FROM public.account_ledger l
     WHERE l.transaction_type = 'late_fee' AND l.reference_type = 'adhoc_charge' AND l.reference_id = p_charge_id
       AND l.reverses_ledger_entry_id IS NULL
$$;
COMMENT ON FUNCTION public.collections_late_fee_net(uuid) IS
    'v5.4.2-26 (r4). What of a late-fee charge stands on the ledger: the sum over its late_fee postings of each posting''s remaining amount (ledger_entry_remaining: the posting plus its reversal tree). Live; the caller holds the charge''s lock.';
REVOKE ALL ON FUNCTION public.collections_late_fee_net(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.collections_late_fee_net(uuid) TO tally_app, tally_core;

-- r5 (Fable B1(b), Opus N4; K-22 asked, default by rule): a write-off gives
-- up collecting a late fee, it does not take it back. What of a charge is
-- written off and not yet recovered still holds the charge's route: the
-- charge is not billed or posted again while it stands, and it returns only
-- by its recovery.
-- r6 (Codex B1, Fable B1, Opus B1; a-row-is-not-its-subtree): counted by
-- position, not by the rows' labels and signs. A negative write_off not
-- beneath another is one write-off; what of it is not recovered is minus
-- what is left of it (ledger_entry_remaining: the row and everything filed
-- beneath it — recoveries, a recovery taken back, a write-off within it), so
-- a recovery taken back counts as written off again, and a write-off beneath
-- another counts within it, never twice. A positive write_off (a credit
-- written off under a take-back, which -23 admits) is not one: it adds to
-- what stands (collections_late_fee_net). The walk goes down each posting's
-- tree by link alone and stops at a negative write-off.
CREATE OR REPLACE FUNCTION public.collections_late_fee_written_off(p_charge_id uuid) RETURNS numeric
    LANGUAGE sql STABLE
    SET search_path = public, pg_temp
    SET enable_seqscan = off
    SET enable_hashjoin = off
    SET enable_mergejoin = off
    AS $$
    WITH RECURSIVE t(id, transaction_type, amount, depth) AS (
        SELECT l.id, l.transaction_type, l.amount, 1
          FROM public.account_ledger l
         WHERE l.transaction_type = 'late_fee' AND l.reference_type = 'adhoc_charge' AND l.reference_id = p_charge_id
           AND l.reverses_ledger_entry_id IS NULL
        UNION ALL
        SELECT x.id, x.transaction_type, x.amount, t.depth + 1
          FROM t JOIN public.account_ledger x ON x.reverses_ledger_entry_id = t.id
         WHERE t.depth < 1000 AND NOT (t.transaction_type = 'write_off' AND t.amount < 0)
    )
    SELECT coalesce(-sum(public.ledger_entry_remaining(t.id)), 0)
      FROM t WHERE t.transaction_type = 'write_off' AND t.amount < 0
$$;
COMMENT ON FUNCTION public.collections_late_fee_written_off(uuid) IS
    'v5.4.2-26 (r5, r6). What of a late-fee charge is written off and not yet recovered, by position (r6): over its late_fee postings'' trees, minus what is left (ledger_entry_remaining) of each negative write_off not beneath another negative write_off. A recovery taken back counts as written off again; a write-off beneath another counts within it; a positive write_off is not a write-off. With collections_late_fee_net, what the charge holds on the ledger (a written-off fee keeps its route; K-22 asked, default by rule). Walks by link alone, bounded at 1000 (the lineage walk''s bound), plan pinned. Live; the caller holds the charge''s lock.';
REVOKE ALL ON FUNCTION public.collections_late_fee_written_off(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.collections_late_fee_written_off(uuid) TO tally_app, tally_core;

-- r6 (plan item 1): whether an entry is, or sits beneath, a negative
-- write_off. A row filed beneath one moves money between the ledger and the
-- write-off, so it adds nothing to what its charge holds.
CREATE OR REPLACE FUNCTION public.collections_ledger_beneath_write_off(p_entry uuid) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path = public, pg_temp
    SET enable_seqscan = off
    SET enable_hashjoin = off
    SET enable_mergejoin = off
    AS $$
    WITH RECURSIVE up(id, next_id, transaction_type, amount, depth) AS (
        SELECT l.id, l.reverses_ledger_entry_id, l.transaction_type, l.amount, 1 FROM public.account_ledger l WHERE l.id = p_entry
        UNION ALL
        SELECT l.id, l.reverses_ledger_entry_id, l.transaction_type, l.amount, u.depth + 1
          FROM up u JOIN public.account_ledger l ON l.id = u.next_id
         WHERE u.depth < 1000
    )
    SELECT EXISTS (SELECT 1 FROM up u WHERE u.transaction_type = 'write_off' AND u.amount < 0)
$$;
COMMENT ON FUNCTION public.collections_ledger_beneath_write_off(uuid) IS
    'v5.4.2-26 (r6). True when the entry, or an entry above it on its reversal chain, is a negative write_off. Walks up by link alone, bounded at 1000 as ledger_tree_root is, plan pinned. A row filed beneath a negative write-off adds nothing to what its late-fee charge holds (enforce_late_fee_ledger).';
REVOKE ALL ON FUNCTION public.collections_ledger_beneath_write_off(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.collections_ledger_beneath_write_off(uuid) TO tally_app, tally_core;

-- r5 (Opus B1, guard-the-act-not-the-label): whether a charge is a gated late
-- fee, read from the charge, not from the line or ledger row's own type.
CREATE OR REPLACE FUNCTION public.collections_is_late_fee_charge(p_charge_id uuid) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path = public, pg_temp
    AS $$
    SELECT EXISTS (SELECT 1 FROM public.adhoc_charges x WHERE x.id = p_charge_id AND x.collections_decision_id IS NOT NULL)
$$;
COMMENT ON FUNCTION public.collections_is_late_fee_charge(uuid) IS
    'v5.4.2-26 (r5). True when the charge cites a late_fee decision (a gated late fee or penalty). The decision is written once and no charge becomes or stops being a late fee [A9], so no lock is needed to read it.';
REVOKE ALL ON FUNCTION public.collections_is_late_fee_charge(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.collections_is_late_fee_charge(uuid) TO tally_app, tally_core;

-- r2 (Opus S2, Fable note): a late fee reaches a bill only as the line of
-- its late-fee charge, never as a bare line. r3 (Fable B1, Opus S1): the
-- charge stands (not void, waived or void pending a rebill), the line bills
-- its amount, and a charge has one such line on a bill that is not void.
-- r4: under the charge's lock at READ COMMITTED (Opus B1, Fable B1, Codex
-- B2); and a charge reaches the account by one route (Fable S2; settled by
-- rule): no line while a posting of it stands on the ledger [A14].
-- r5: a line of another type never names a late-fee charge [A15] (Opus B1);
-- a charge marked billed on another bill that is not void is not billed
-- here [A12]; a written-off charge still holds the ledger route [A14].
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
    IF public.collections_late_fee_net(c.id) + public.collections_late_fee_written_off(c.id) <> 0 THEN
        RAISE EXCEPTION USING
            MESSAGE = format('bill line on bill %s: late-fee charge %s already stands on the ledger as its own late fee, or is written off there — a charge reaches the account by one route, its posting or a bill line [A14] (v5.4.2-26)',
                             NEW.invoice_id, c.charge_number),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION public.enforce_late_fee_line() IS
    'v5.4.2-26 (C7, r2-r5). BEFORE INSERT OR UPDATE OF charge_type, adhoc_charge_id, invoice_id, amount on invoice_line_items. A line of another type naming a late-fee charge is refused [A15] (r5: the charge, not the line''s label, says what it is). A late_fee or penalty line names its late-fee charge (adhoc_charge_id), one of the bill''s customer that cites a late_fee decision [A1]; under the charge''s lock (READ COMMITTED, collections_late_fee_lock) and the charge read FOR SHARE: the charge stands (not void, waived or void pending a rebill), the line bills its amount, no other line bills it on a bill that is not void, and it is not marked billed on another bill that is not void [A12]; and nothing of the charge stands on the ledger as its own late fee or is written off there (collections_late_fee_net, collections_late_fee_written_off) [A14]. A late fee reaches a bill only through its gated charge, once, by one route.';
REVOKE ALL ON FUNCTION public.enforce_late_fee_line() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER a_enforce_late_fee_line BEFORE INSERT OR UPDATE OF charge_type, adhoc_charge_id, invoice_id, amount ON public.invoice_line_items
    FOR EACH ROW EXECUTE FUNCTION public.enforce_late_fee_line();
ALTER TABLE public.invoice_line_items ENABLE ALWAYS TRIGGER a_enforce_late_fee_line;

-- r3 (Opus S1): a late fee on the ledger posts a standing gated charge at
-- its amount. r4: what of the charge stands on the ledger never exceeds its
-- amount (Codex B1, Opus B1c, Fable S1), under the charge's lock at READ
-- COMMITTED (Opus B1, Fable B1, Codex B2); no posting while a bill that is
-- not void carries the charge's line [A14]. A late_fee row naming an entry
-- is the ledger's own CHECK's to refuse (account_ledger_reversal_types_only_
-- check), so r3's "undoes a late fee" branch is gone (Codex S2).
-- r5 (Codex B1, Fable B1, Opus B2): a row that adds to a late-fee posting's
-- tree (restoring part of a reversal, a write-off's recovery) is held to
-- every condition of a fresh posting: the charge stands, one route, the
-- bound. What the charge holds counts what is written off and not yet
-- recovered (collections_late_fee_written_off; K-22 asked, default by rule),
-- so a written-off fee is not posted again and returns by its recovery. A
-- ledger row of another type naming a late-fee charge is refused unless it
-- sits in one of that charge's postings' trees [A15] (Opus B1); a charge
-- marked billed is not posted [A14].
-- r6 (Codex B1, Fable B1, Opus B1): what is written off is counted by
-- position (collections_late_fee_written_off), and a row adds nothing when
-- it is filed beneath a negative write-off, whatever its type
-- (collections_ledger_beneath_write_off); a positive row in a late-fee
-- tree that names a charge names the tree's own [A15] (Codex S1).
-- r7: a negative row in a late-fee tree that names a charge names the
-- tree's own too [A15] (Codex S1); the two figures are read in one
-- statement (Fable N5). r8, r9: a row whose tree's root cannot yet be
-- found (an entry on its path is written later in its own statement)
-- skips the bound and the tree's-own-charge rule, -23's caps holding the
-- money; one naming a late-fee charge is still refused [A15] (residual
-- R10; Ryan 2026-12-01).
-- tally_app and tally_void write account_ledger; the row's own type, link
-- and reference are read first, so a void's reversal (negative, naming its
-- invoice_void) and every row that adds nothing to a late-fee tree return
-- before a charge is read.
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
        -- Not found: an entry on the path to the root is written later
        -- in the same statement (a BEFORE ROW trigger sees only the
        -- earlier rows). The
        -- bound and the tree's-own-charge rule are not applied; a row
        -- naming a late-fee charge is refused below (residual R10, a
        -- contract).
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
                    IF NEW.reference_id IS DISTINCT FROM r.reference_id THEN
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
$$;
COMMENT ON FUNCTION public.enforce_late_fee_ledger() IS
    'v5.4.2-26 (C7, r3-r9). BEFORE INSERT on account_ledger, for every writer. A late_fee posting (no reversal link) posts its late-fee charge (reference_type adhoc_charge), one of its customer that cites a late_fee decision, at the charge''s amount [A13]. A row with a positive amount filed under an entry whose tree''s root is a late-fee posting (restoring part of a reversal, a write-off''s recovery) is held to the same conditions as a posting (r5), and if it names a charge (reference_type adhoc_charge) names the tree''s own (r6) [A15]. For a posting or a restoration, under the charge''s lock (READ COMMITTED) with the charge read FOR SHARE: the charge stands (not void, waived or void pending a rebill), and what of it stands on the ledger (collections_late_fee_net) plus what is written off and not recovered (collections_late_fee_written_off) plus the row (a row beneath a negative write-off adds nothing, r6: collections_ledger_beneath_write_off) is no more than its amount [A13]; the charge is not marked billed and no bill that is not void carries its line [A14]. A row whose tree''s root cannot yet be found (an entry on its path is written later in its own statement) finds no tree: neither the bound nor the tree''s-own-charge rule is applied, -23''s caps hold the money, and only a row naming a late-fee charge is refused [A15] (R10, r8-r9). Any other row naming a charge (reference_type adhoc_charge) and filed in a late-fee posting''s tree names that tree''s charge (r7); one outside such a tree may not name a late-fee charge [A15]. A late_fee row naming an entry is the ledger''s CHECK''s to refuse. Rows naming no late-fee charge and adding nothing to a late-fee tree return before a charge is read.';
REVOKE ALL ON FUNCTION public.enforce_late_fee_ledger() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER a_enforce_late_fee_ledger BEFORE INSERT ON public.account_ledger
    FOR EACH ROW EXECUTE FUNCTION public.enforce_late_fee_ledger();
ALTER TABLE public.account_ledger ENABLE ALWAYS TRIGGER a_enforce_late_fee_ledger;

-- r5 (Opus S3): A12 and A14 look a charge's lines up by charge on every
-- late-fee line and posting; without an index that is a scan of every line.
CREATE INDEX invoice_line_items_adhoc_charge_idx ON public.invoice_line_items (adhoc_charge_id) WHERE adhoc_charge_id IS NOT NULL;


-- ----------------------------------------------------------------------------
-- 9. Disconnect orders (C7, F4)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_disconnect_order() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
DECLARE
    v_executed boolean;
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF (NEW.order_type = 'disconnect') <> (NEW.collections_decision_id IS NOT NULL) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('service order %s: %s [A1] (v5.4.2-26)', NEW.order_number,
                                 CASE WHEN NEW.order_type = 'disconnect' THEN 'a disconnect order cites its disconnect_order decision' ELSE 'only a disconnect order cites a collections decision' END),
                ERRCODE = 'check_violation';
        END IF;
        IF NEW.order_type = 'disconnect' THEN
            -- r3 (Codex S1, Opus S5, Fable S1): a disconnect order's recorded
            -- time is the database's (an execution is not dated before it),
            -- except in a superuser history load.
            IF NOT coalesce((SELECT r.rolsuper FROM pg_roles r WHERE r.rolname = current_user), false) THEN
                NEW.created_at := pg_catalog.now();
            END IF;
            IF NEW.status = 'completed' THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('service order %s: a disconnect order is completed only by an executed field visit, never born completed [F4e] (v5.4.2-26)', NEW.order_number),
                    ERRCODE = 'check_violation';
            END IF;
            PERFORM public.collections_act_check(NEW.collections_decision_id, 'disconnect_order', NULL, NEW.location_id, NEW.meter_id,
                                                 (pg_catalog.now() AT TIME ZONE 'UTC')::date, true, 'disconnect order ' || NEW.order_number, NULL);
        END IF;
        RETURN NEW;
    END IF;

    -- UPDATE
    IF NEW.collections_decision_id IS DISTINCT FROM OLD.collections_decision_id
       OR ((OLD.order_type = 'disconnect' OR NEW.order_type = 'disconnect')
           AND (NEW.order_type, NEW.customer_id, NEW.location_id, NEW.meter_id, NEW.tenant_id, NEW.created_at)
               IS DISTINCT FROM (OLD.order_type, OLD.customer_id, OLD.location_id, OLD.meter_id, OLD.tenant_id, OLD.created_at)) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('service order %s: a disconnect order''s type, customer, location, meter, recorded time and decision are written once, and no order becomes or stops being one [F4a] (v5.4.2-26)', NEW.order_number),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.order_type = 'disconnect' AND NEW.status IS DISTINCT FROM OLD.status THEN
        -- r2 (Fable B1, Opus B3, Codex B3): the check for an executed visit
        -- below must read what a visit it waited for committed — only READ
        -- COMMITTED does. A visit holds the order FOR SHARE until it commits.
        IF current_setting('transaction_isolation') <> 'read committed' THEN
            RAISE EXCEPTION USING
                MESSAGE = format('service order %s: a disconnect order''s status changes only under READ COMMITTED, so it reads a field visit that just executed it [F4f] (v5.4.2-26)', NEW.order_number),
                ERRCODE = 'invalid_transaction_state';
        END IF;
        IF OLD.status = 'completed' THEN
            RAISE EXCEPTION USING
                MESSAGE = format('service order %s: a completed disconnect order stays completed [F4c] (v5.4.2-26)', NEW.order_number),
                ERRCODE = 'check_violation';
        END IF;
        v_executed := EXISTS (SELECT 1 FROM public.service_order_field_visits v WHERE v.service_order_id = NEW.id AND v.outcome = 'executed');
        IF v_executed AND NEW.status <> 'completed' THEN
            RAISE EXCEPTION USING
                MESSAGE = format('service order %s: a field visit executed it — it can only be completed, not %s [F4d] (v5.4.2-26)', NEW.order_number, NEW.status),
                ERRCODE = 'check_violation';
        END IF;
        IF NOT v_executed AND NEW.status = 'completed' THEN
            RAISE EXCEPTION USING
                MESSAGE = format('service order %s: a disconnect order is completed only by an executed field visit [F4b] (v5.4.2-26)', NEW.order_number),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION public.enforce_disconnect_order() IS
    'v5.4.2-26 (C7, F4). BEFORE INSERT OR UPDATE on service_orders. Insert: a disconnect order cites its decision and no other order does [A1]; its created_at is the database''s (a superuser history load excepted); it is never born completed [F4e]; the decision is the live, eligible disconnect_order decision for its location (and meter, when the decision names one), covering the day it is recorded (collections_act_check). Update: the decision is written once, and a disconnect order''s type, customer, location, meter and created_at too — no order becomes or stops being one [F4a]; a completed disconnect order stays completed [F4c]; once a field visit executed it, it can only be completed [F4d]; it is completed only with an executed visit [F4b]; a status change runs under READ COMMITTED (25000) [F4f]. Dispatch moves before execution are free.';
REVOKE ALL ON FUNCTION public.enforce_disconnect_order() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER a_enforce_disconnect_order BEFORE INSERT OR UPDATE ON public.service_orders
    FOR EACH ROW EXECUTE FUNCTION public.enforce_disconnect_order();
ALTER TABLE public.service_orders ENABLE ALWAYS TRIGGER a_enforce_disconnect_order;


-- ----------------------------------------------------------------------------
-- 10. Field visits and approvals: guards (F1-F3)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_field_visit() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
DECLARE
    o           public.service_orders%ROWTYPE;
    d           public.collections_decisions%ROWTYPE;
    a           public.service_order_field_approvals%ROWTYPE;
    av          public.service_order_field_visits%ROWTYPE;
    v_on        date := (NEW.arrived_at AT TIME ZONE 'UTC')::date;
    v_meter     uuid;
    v_bad       text;
    v_loc_cust  uuid;
    v_ids       uuid[];
BEGIN
    PERFORM public.collections_tenant_check('service_order_field_visits', NEW.tenant_id);
    SELECT * INTO o FROM public.service_orders x WHERE x.id = NEW.service_order_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION USING
            MESSAGE = format('field visit: service order %s not found (or not visible) (v5.4.2-26)', NEW.service_order_id),
            ERRCODE = 'foreign_key_violation';
    END IF;
    IF o.order_type <> 'disconnect' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('field visit: order %s is a %s — field verification records visits to disconnect orders [F1a] (v5.4.2-26)', o.order_number, o.order_type),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.outcome = 'executed' THEN
        IF NEW.collections_decision_id IS NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('field visit: an execution of order %s cites its disconnect_execute decision [A1] (v5.4.2-26)', o.order_number),
                ERRCODE = 'check_violation';
        END IF;
        -- r3 (Opus S2): the order's own subject (act disconnect_order) is
        -- locked first, then the execute decision's (lock order step 1).
        PERFORM public.collections_subject_lock(o.tenant_id, 'disconnect_order', o.customer_id, NULL, o.location_id, NULL, 'execution of order ' || o.order_number);
        d := public.collections_act_check(NEW.collections_decision_id, 'disconnect_execute', NULL, o.location_id, o.meter_id,
                                          v_on, true, 'execution of order ' || o.order_number, NEW.arrived_at);
        -- r2 (Opus B1, Codex B1): the decision is for the order's customer.
        -- The visit's keys bind the order and the decision to the tenant
        -- only, and a location can change customer.
        IF d.customer_id IS DISTINCT FROM o.customer_id THEN
            RAISE EXCEPTION USING
                MESSAGE = format('execution of order %s: decision %s is customer %s''s, the order customer %s''s [A5] (v5.4.2-26)', o.order_number, d.id, d.customer_id, o.customer_id),
                ERRCODE = 'check_violation';
        END IF;
        -- r2 (Opus S3): an execution is not dated before its order or its
        -- decision was recorded, nor in the future.
        IF NEW.arrived_at < o.created_at OR NEW.arrived_at < d.created_at OR NEW.arrived_at > pg_catalog.now() THEN
            RAISE EXCEPTION USING
                MESSAGE = format('execution of order %s: arrived %s, before the order (%s) or its decision (%s) was recorded, or in the future [F2f] (v5.4.2-26)',
                                 o.order_number, NEW.arrived_at, o.created_at, d.created_at),
                ERRCODE = 'check_violation';
        END IF;
        -- r3 (Opus S2): the order rests on a disconnect_order decision; when
        -- the crew arrived, no live one covering the order was blocked.
        v_bad := public.collections_cover_blocks(o.tenant_id, 'disconnect_order', o.customer_id, NULL, o.location_id, o.meter_id, v_on, NEW.arrived_at);
        IF v_bad IS NOT NULL THEN
            RAISE EXCEPTION USING
                MESSAGE = format('execution of order %s: the order''s decision has since turned: %s — an order is carried out only while its location''s order decisions are eligible [F2h] (v5.4.2-26)',
                                 o.order_number, v_bad),
                ERRCODE = 'check_violation';
        END IF;
    END IF;
    -- r4 (Fable N1, R8): record the decisions recorded after the arrival that
    -- would refuse the execution now; the caller's value is overwritten.
    NEW.later_blocks := NULL;
    IF NEW.outcome = 'executed' THEN
        NEW.later_blocks := NULLIF(concat_ws('; ',
            public.collections_cover_blocks(d.tenant_id, 'disconnect_execute', d.customer_id, NULL, d.location_id, coalesce(o.meter_id, d.meter_id), v_on, NULL),
            public.collections_cover_blocks(o.tenant_id, 'disconnect_order', o.customer_id, NULL, o.location_id, o.meter_id, v_on, NULL)), '');
    END IF;
    -- The order's row (FOR SHARE: a status update of the order waits for this
    -- visit, and this visit for it), then its status.
    SELECT * INTO o FROM public.service_orders x WHERE x.id = NEW.service_order_id FOR SHARE;
    IF o.status IN ('completed', 'cancelled', 'superseded') THEN
        RAISE EXCEPTION USING
            MESSAGE = format('field visit: order %s is %s [F1b] (v5.4.2-26)', o.order_number, o.status),
            ERRCODE = 'check_violation';
    END IF;
    -- r3 (Opus B2): an execution is of premises still the order's
    -- customer's; the location's row is read FOR SHARE after the order's
    -- (lock order step 2), so a transfer waits for the visit or is seen.
    IF NEW.outcome = 'executed' THEN
        SELECT l.customer_id INTO v_loc_cust FROM public.service_locations l WHERE l.id = o.location_id FOR SHARE;
        IF v_loc_cust IS DISTINCT FROM o.customer_id THEN
            RAISE EXCEPTION USING
                MESSAGE = format('execution of order %s: location %s is now customer %s''s, not the order''s customer %s — a disconnection reaches only the premises of the customer it was decided for [F2g] (v5.4.2-26)',
                                 o.order_number, o.location_id, v_loc_cust, o.customer_id),
                ERRCODE = 'check_violation';
        END IF;
    END IF;

    -- F1 what was expected, and whether it matches: the database's.
    IF o.meter_id IS NOT NULL THEN
        v_meter := o.meter_id;
    ELSE
        SELECT array_agg(m.meter_id) INTO v_ids FROM public.meter_deployments m
         WHERE m.location_id = o.location_id AND daterange(m.install_date, m.removal_date, '[)') @> v_on;
        v_meter := CASE WHEN cardinality(v_ids) = 1 THEN v_ids[1] END;
    END IF;
    NEW.expected_location_id     := o.location_id;
    NEW.expected_location_number := (SELECT l.location_number FROM public.service_locations l WHERE l.id = o.location_id);
    NEW.expected_meter_id        := v_meter;
    NEW.expected_meter_serial    := (SELECT m.serial_number FROM public.meters m WHERE m.id = v_meter);
    NEW.matched := coalesce(v_meter IS NOT NULL
                            AND EXISTS (SELECT 1 FROM public.meter_deployments m
                                         WHERE m.meter_id = v_meter AND m.location_id = o.location_id
                                           AND daterange(m.install_date, m.removal_date, '[)') @> v_on)
                            AND upper(btrim(NEW.captured_meter_serial)) = upper(btrim(NEW.expected_meter_serial))
                            AND upper(btrim(NEW.captured_location_number)) = upper(btrim(NEW.expected_location_number)), false);
    IF EXISTS (SELECT 1 FROM unnest(NEW.evidence_refs) r WHERE r IS NULL OR r !~ '[[:alnum:]]') THEN
        RAISE EXCEPTION USING
            MESSAGE = 'field visit: an evidence reference is blank [F1e] (v5.4.2-26)',
            ERRCODE = 'check_violation';
    END IF;

    -- F2, F3 an execution's needs.
    IF NEW.outcome = 'executed' THEN
        -- r2 (Fable S3): a captured value has an alphanumeric character.
        IF NOT coalesce(NEW.captured_meter_serial ~ '[[:alnum:]]' AND NEW.captured_location_number ~ '[[:alnum:]]', false) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('field visit: an execution of order %s records the serial and service point captured on site (CI-071) [F2e] (v5.4.2-26)', o.order_number),
                ERRCODE = 'check_violation';
        END IF;
        -- r2 (Codex S1, Fable S6): an approval is named only where needed.
        IF (NEW.matched AND NEW.mismatch_approval_id IS NOT NULL)
           OR (cardinality(NEW.evidence_refs) > 0 AND NEW.no_evidence_approval_id IS NOT NULL) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('field visit: an execution of order %s names an approval it does not need (a mismatch approval on a match, or a no-evidence approval with evidence) [F3e] (v5.4.2-26)', o.order_number),
                ERRCODE = 'check_violation';
        END IF;
        IF NOT NEW.matched THEN
            IF NEW.mismatch_approval_id IS NULL THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('field visit: %s / %s captured, %s / %s expected — a mismatch halts the disconnect unless a supervisor approves it [F2b] (v5.4.2-26)',
                                     NEW.captured_meter_serial, NEW.captured_location_number, coalesce(NEW.expected_meter_serial, 'no single meter'), NEW.expected_location_number),
                    ERRCODE = 'check_violation';
            END IF;
            SELECT * INTO a FROM public.service_order_field_approvals x WHERE x.id = NEW.mismatch_approval_id;
            IF NOT FOUND OR a.service_order_id <> o.id OR a.kind <> 'meter_mismatch' THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('field visit: approval %s is not a mismatch approval of order %s [F3d] (v5.4.2-26)', NEW.mismatch_approval_id, o.order_number),
                    ERRCODE = 'check_violation';
            END IF;
            SELECT * INTO av FROM public.service_order_field_visits x WHERE x.id = a.visit_id;
            IF upper(btrim(av.captured_meter_serial)) IS DISTINCT FROM upper(btrim(NEW.captured_meter_serial))
               OR upper(btrim(av.captured_location_number)) IS DISTINCT FROM upper(btrim(NEW.captured_location_number)) THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('field visit: approval %s approved executing against %s / %s, not %s / %s [F3c] (v5.4.2-26)', a.id,
                                     av.captured_meter_serial, av.captured_location_number, NEW.captured_meter_serial, NEW.captured_location_number),
                    ERRCODE = 'check_violation';
            END IF;
        END IF;
        IF cardinality(NEW.evidence_refs) = 0 THEN
            IF NEW.no_evidence_approval_id IS NULL THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('field visit: an execution of order %s with no evidence needs a supervisor''s approval (D9-1) [F2c] (v5.4.2-26)', o.order_number),
                    ERRCODE = 'check_violation';
            END IF;
            SELECT * INTO a FROM public.service_order_field_approvals x WHERE x.id = NEW.no_evidence_approval_id;
            IF NOT FOUND OR a.service_order_id <> o.id OR a.kind <> 'no_evidence' THEN
                RAISE EXCEPTION USING
                    MESSAGE = format('field visit: approval %s is not a no-evidence approval of order %s [F3d] (v5.4.2-26)', NEW.no_evidence_approval_id, o.order_number),
                    ERRCODE = 'check_violation';
            END IF;
        END IF;
    END IF;

    NEW.record_seq := nextval('public.collections_record_seq');
    BEGIN
        NEW.created_by := NULLIF(current_setting('app.user_id', true), '')::uuid;
    EXCEPTION WHEN OTHERS THEN
        NEW.created_by := NULL;
    END;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION public.enforce_field_visit() IS
    'v5.4.2-26 (F1-F3; C7). BEFORE INSERT on service_order_field_visits: the writer''s own tenant; a disconnect order [F1a]; an execution cites its decision [A1], checked by collections_act_check against the order''s location and meter on the arrival''s UTC date (live, eligible, that day); then under the order''s row (FOR SHARE) the order is open [F1b]. Fills the expectation (the order''s location and number; its meter, or the one meter deployed there that day) and the match (both captured values, case and blanks aside, and the expected meter deployed there that day), overwriting any the caller gave; no blank evidence reference [F1e]. An execution captures both values, each with an alphanumeric character [F2e], cites a decision for the order''s customer [A5], and is dated no earlier than its order and its decision were recorded and not in the future [F2f]; on a mismatch it names a mismatch approval [F2b] of its order [F3d] and captures what the approved visit saw [F3c]; with no evidence, a no-evidence approval [F2c] of its order [F3d]; it names no approval it does not need [F3e]. (r3) An execution is judged as of its arrival: it locks its order''s subject, then the execute decision''s; A4 and A10 read the decisions recorded by the arrival; the order''s own decisions covering it were still eligible then [F2h]; and, after the order''s row, the location''s row (FOR SHARE) shows the premises still the order''s customer''s [F2g]. (r4) It records in later_blocks the covering decisions recorded after the arrival that are not eligible. Stamps created_by and record_seq.';
REVOKE ALL ON FUNCTION public.enforce_field_visit() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER b_enforce_field_visit BEFORE INSERT ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION public.enforce_field_visit();
ALTER TABLE public.service_order_field_visits ENABLE ALWAYS TRIGGER b_enforce_field_visit;

CREATE OR REPLACE FUNCTION public.enforce_field_approval() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
DECLARE
    o       public.service_orders%ROWTYPE;
    v       public.service_order_field_visits%ROWTYPE;
    v_user  uuid;
BEGIN
    -- Another tenant's approval is row security's to refuse.
    -- r2 (Opus B4, Fable S4, Codex S2; R-12, the Tally User ruling of
    -- 2026-11-07): the approver is a tenant_admin of the order's own utility —
    -- Tally staff act through that utility's Tally User, never as themselves.
    BEGIN
        v_user := NULLIF(current_setting('app.user_id', true), '')::uuid;
    EXCEPTION WHEN OTHERS THEN
        v_user := NULL;
    END;
    IF NOT EXISTS (SELECT 1 FROM public.users u WHERE u.id = v_user AND u.tenant_id = NEW.tenant_id AND u.role = 'tenant_admin' AND u.is_active) THEN
        RAISE EXCEPTION USING
            MESSAGE = 'field approval: only a supervisor of the order''s own utility (its tenant_admin, Tally staff through its Tally User) approves a disconnect on a mismatch or without evidence (D9-1) [F3a] (v5.4.2-26)',
            ERRCODE = 'insufficient_privilege';
    END IF;
    SELECT * INTO o FROM public.service_orders x WHERE x.id = NEW.service_order_id;
    IF FOUND AND o.order_type <> 'disconnect' THEN
        RAISE EXCEPTION USING
            MESSAGE = format('field approval: order %s is a %s, not a disconnect [F3b] (v5.4.2-26)', o.order_number, o.order_type),
            ERRCODE = 'check_violation';
    END IF;
    IF NEW.kind = 'meter_mismatch' THEN
        SELECT * INTO v FROM public.service_order_field_visits x WHERE x.id = NEW.visit_id;
        IF NOT FOUND OR v.service_order_id IS DISTINCT FROM NEW.service_order_id OR v.outcome <> 'aborted' OR v.matched
           OR NOT coalesce(NEW.evidence_ref ~ '[[:alnum:]]', false) THEN
            RAISE EXCEPTION USING
                MESSAGE = format('field approval: a mismatch approval names the aborted, unmatched visit of order %s whose mismatch it approves, and an evidence reference (R-38) [F3b] (v5.4.2-26)', o.order_number),
                ERRCODE = 'check_violation';
        END IF;
    ELSIF NEW.visit_id IS NOT NULL THEN
        RAISE EXCEPTION USING
            MESSAGE = 'field approval: a no-evidence approval names no visit [F3b] (v5.4.2-26)',
            ERRCODE = 'check_violation';
    END IF;
    NEW.approved_by := v_user;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION public.enforce_field_approval() IS
    'v5.4.2-26 (F3). BEFORE INSERT on service_order_field_approvals: the session''s user (app.user_id) is an active tenant_admin of the order''s own utility [F3a] — a platform administrator acts through the utility''s Tally User (Ryan 2026-11-07), never as themselves; the order is a disconnect; a mismatch approval names the aborted, unmatched visit of its order and an evidence reference; a no-evidence approval names no visit [F3b]. Stamps approved_by from the session (the caller''s value is overwritten).';
REVOKE ALL ON FUNCTION public.enforce_field_approval() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER b_enforce_field_approval BEFORE INSERT ON public.service_order_field_approvals FOR EACH ROW EXECUTE FUNCTION public.enforce_field_approval();
ALTER TABLE public.service_order_field_approvals ENABLE ALWAYS TRIGGER b_enforce_field_approval;


-- ----------------------------------------------------------------------------
-- 11. do_not_disconnect follows the enrollments (E4)
-- ----------------------------------------------------------------------------
-- recompute_do_not_disconnect (AFTER on enrollments, depth 1) updates the
-- customer: depth 2 here. Anything at depth 1 is a direct write.
CREATE OR REPLACE FUNCTION public.enforce_do_not_disconnect_projection() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path = public, pg_temp
    AS $$
BEGIN
    IF pg_trigger_depth() < 2
       AND ((TG_OP = 'INSERT' AND NEW.do_not_disconnect)
            OR (TG_OP = 'UPDATE' AND NEW.do_not_disconnect IS DISTINCT FROM OLD.do_not_disconnect)) THEN
        RAISE EXCEPTION USING
            MESSAGE = format('customer %s: do_not_disconnect follows the customer''s protective program enrollments — enroll or end one; it is never written directly [E4] (v5.4.2-26)', NEW.id),
            ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION public.enforce_do_not_disconnect_projection() IS
    'v5.4.2-26 (E4). BEFORE INSERT OR UPDATE OF do_not_disconnect on customers, for every role: a customer is born unprotected, and the flag changes only from recompute_do_not_disconnect (trigger depth 2) [E4]. A trigger-depth fence: it holds while tally_app can define no code (residual R5).';
REVOKE ALL ON FUNCTION public.enforce_do_not_disconnect_projection() FROM PUBLIC, tally_app, tally_core;
CREATE TRIGGER a_enforce_do_not_disconnect_projection BEFORE INSERT OR UPDATE OF do_not_disconnect ON public.customers
    FOR EACH ROW EXECUTE FUNCTION public.enforce_do_not_disconnect_projection();
ALTER TABLE public.customers ENABLE ALWAYS TRIGGER a_enforce_do_not_disconnect_projection;
-- r2 (Opus S4, Fable S5, Codex S4): the recompute runs on every load path,
-- a replica-mode history load included, as the fence does; otherwise a load
-- leaves the flag behind its enrollments and nothing may repair it.
ALTER TABLE public.customer_program_enrollments ENABLE ALWAYS TRIGGER enrollment_recompute_dnd;
COMMENT ON COLUMN public.customers.do_not_disconnect IS
    'Whether an active protective program enrollment covers the customer. v5.4.2-26: written only by recompute_do_not_disconnect from customer_program_enrollments; a direct write is refused. A collections decision cites it among its inputs; it is not itself an authorization.';


-- ----------------------------------------------------------------------------
-- 12. The invariants
-- ----------------------------------------------------------------------------
-- r2 (Opus S5): -26's own. Each list is the catalogue's own text of what
-- -26 built (tests/v5.4.2-26/fill-manifest.py writes it); a later patch that
-- drops, disables, loosens or regrants any of it fails here at apply.
CREATE OR REPLACE FUNCTION public.assert_collections_guard_invariants() RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path = public, pg_temp
    AS $fn$
DECLARE
    v_bad text;
    c_triggers CONSTANT text[] := ARRAY[
        -- @@TRIGGERS@@
        'CREATE TRIGGER a_enforce_adhoc_charge_decision BEFORE INSERT OR UPDATE OF collections_decision_id, triggered_by_invoice_id, charge_type ON public.adhoc_charges FOR EACH ROW EXECUTE FUNCTION enforce_adhoc_charge_decision() | A',
        'CREATE TRIGGER a_enforce_disconnect_order BEFORE INSERT OR UPDATE ON public.service_orders FOR EACH ROW EXECUTE FUNCTION enforce_disconnect_order() | A',
        'CREATE TRIGGER a_enforce_do_not_disconnect_projection BEFORE INSERT OR UPDATE OF do_not_disconnect ON public.customers FOR EACH ROW EXECUTE FUNCTION enforce_do_not_disconnect_projection() | A',
        'CREATE TRIGGER a_enforce_dunning_stage_projection BEFORE INSERT OR UPDATE OF dunning_stage ON public.invoices FOR EACH ROW EXECUTE FUNCTION enforce_dunning_stage_projection() | A',
        'CREATE TRIGGER a_enforce_late_fee_ledger BEFORE INSERT ON public.account_ledger FOR EACH ROW EXECUTE FUNCTION enforce_late_fee_ledger() | A',
        'CREATE TRIGGER a_enforce_late_fee_line BEFORE INSERT OR UPDATE OF charge_type, adhoc_charge_id, invoice_id, amount ON public.invoice_line_items FOR EACH ROW EXECUTE FUNCTION enforce_late_fee_line() | A',
        'CREATE TRIGGER a_enforce_meter_deployment_history BEFORE INSERT OR UPDATE ON public.meter_deployments FOR EACH ROW EXECUTE FUNCTION enforce_meter_deployment_history() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_conditions FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.service_order_field_approvals FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER append_only BEFORE DELETE OR UPDATE ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION enforce_append_only() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.service_order_field_approvals FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER a_stamp_created_at BEFORE INSERT ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION stamp_log_created_at() | A',
        'CREATE TRIGGER b_enforce_collections_decision BEFORE INSERT ON public.collections_decisions FOR EACH ROW EXECUTE FUNCTION enforce_collections_decision() | A',
        'CREATE TRIGGER b_enforce_dunning_event BEFORE INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_dunning_event() | A',
        'CREATE TRIGGER b_enforce_field_approval BEFORE INSERT ON public.service_order_field_approvals FOR EACH ROW EXECUTE FUNCTION enforce_field_approval() | A',
        'CREATE TRIGGER b_enforce_field_visit BEFORE INSERT ON public.service_order_field_visits FOR EACH ROW EXECUTE FUNCTION enforce_field_visit() | A',
        'CREATE TRIGGER enrollment_recompute_dnd AFTER INSERT OR DELETE OR UPDATE ON public.customer_program_enrollments FOR EACH ROW EXECUTE FUNCTION recompute_do_not_disconnect() | A',
        'CREATE TRIGGER no_hard_delete BEFORE DELETE ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_conditions FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.collections_decisions FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.dunning_events FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.service_order_field_approvals FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER no_truncate BEFORE TRUNCATE ON public.service_order_field_visits FOR EACH STATEMENT EXECUTE FUNCTION enforce_no_hard_delete() | A',
        'CREATE TRIGGER z_dunning_move_stage AFTER INSERT ON public.dunning_events FOR EACH ROW EXECUTE FUNCTION dunning_move_stage() | A'
    ]::text[];
    c_constraints CONSTANT text[] := ARRAY[
        -- @@CONSTRAINTS@@
        'adhoc_charges adhoc_charges_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)',
        'collections_conditions collections_conditions_code_check CHECK ((condition_code ~ ''^[a-z][a-z0-9_]*$''::text))',
        'collections_conditions collections_conditions_description_check CHECK ((description ~ ''[[:alnum:]]''::text))',
        'collections_conditions collections_conditions_kind_check CHECK ((kind = ANY (ARRAY[''protection''::text, ''bar''::text, ''rule''::text])))',
        'collections_conditions collections_conditions_pkey PRIMARY KEY (condition_code)',
        'collections_decisions collections_decisions_act_check CHECK ((act = ANY (ARRAY[''notice''::text, ''late_fee''::text, ''disconnect_order''::text, ''disconnect_execute''::text, ''collections_referral''::text])))',
        'collections_decisions collections_decisions_calculated_by_check CHECK ((calculated_by ~ ''[[:alnum:]]''::text))',
        'collections_decisions collections_decisions_created_by_fkey FOREIGN KEY (created_by, tenant_id) REFERENCES users(id, tenant_id)',
        'collections_decisions collections_decisions_customer_fkey FOREIGN KEY (customer_id, tenant_id) REFERENCES customers(id, tenant_id)',
        'collections_decisions collections_decisions_id_tenant_customer_key UNIQUE (id, tenant_id, customer_id)',
        'collections_decisions collections_decisions_id_tenant_id_key UNIQUE (id, tenant_id)',
        'collections_decisions collections_decisions_inputs_check CHECK (((jsonb_typeof(inputs) = ''object''::text) AND (inputs_fingerprint ~ ''[[:alnum:]]''::text)))',
        'collections_decisions collections_decisions_invoice_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES invoices(id, tenant_id, customer_id)',
        'collections_decisions collections_decisions_location_fkey FOREIGN KEY (location_id, tenant_id) REFERENCES service_locations(id, tenant_id)',
        'collections_decisions collections_decisions_meter_fkey FOREIGN KEY (meter_id, tenant_id) REFERENCES meters(id, tenant_id)',
        'collections_decisions collections_decisions_outcome_check CHECK ((outcome = ANY (ARRAY[''eligible''::text, ''blocked''::text, ''unevaluable''::text])))',
        'collections_decisions collections_decisions_pkey PRIMARY KEY (id)',
        'collections_decisions collections_decisions_supersedes_fkey FOREIGN KEY (supersedes_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)',
        'dunning_events dunning_events_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)',
        'dunning_events dunning_events_invoice_id_fkey FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES invoices(id, tenant_id, customer_id)',
        'service_order_field_approvals service_order_field_approvals_approved_by_fkey FOREIGN KEY (approved_by, tenant_id) REFERENCES users(id, tenant_id)',
        'service_order_field_approvals service_order_field_approvals_id_tenant_id_key UNIQUE (id, tenant_id)',
        'service_order_field_approvals service_order_field_approvals_kind_check CHECK ((kind = ANY (ARRAY[''meter_mismatch''::text, ''no_evidence''::text])))',
        'service_order_field_approvals service_order_field_approvals_order_fkey FOREIGN KEY (service_order_id, tenant_id) REFERENCES service_orders(id, tenant_id)',
        'service_order_field_approvals service_order_field_approvals_pkey PRIMARY KEY (id)',
        'service_order_field_approvals service_order_field_approvals_reason_code_check CHECK ((reason_code ~ ''^[a-z][a-z0-9_]*$''::text))',
        'service_order_field_approvals service_order_field_approvals_visit_fkey FOREIGN KEY (visit_id, tenant_id) REFERENCES service_order_field_visits(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_created_by_fkey FOREIGN KEY (created_by, tenant_id) REFERENCES users(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id) REFERENCES collections_decisions(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_id_tenant_id_key UNIQUE (id, tenant_id)',
        'service_order_field_visits service_order_field_visits_mismatch_approval_fkey FOREIGN KEY (mismatch_approval_id, tenant_id) REFERENCES service_order_field_approvals(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_no_evidence_approval_fkey FOREIGN KEY (no_evidence_approval_id, tenant_id) REFERENCES service_order_field_approvals(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_order_fkey FOREIGN KEY (service_order_id, tenant_id) REFERENCES service_orders(id, tenant_id)',
        'service_order_field_visits service_order_field_visits_outcome_check CHECK (((outcome = ANY (ARRAY[''executed''::text, ''aborted''::text])) AND ((outcome = ''aborted''::text) = (abort_reason IS NOT NULL)) AND ((abort_reason IS NULL) OR (abort_reason = ANY (ARRAY[''meter_mismatch''::text, ''payment_shown''::text, ''medical_evidence''::text, ''dispute_pending''::text, ''no_access''::text, ''safety''::text, ''other''::text]))) AND ((outcome = ''executed''::text) OR ((collections_decision_id IS NULL) AND (mismatch_approval_id IS NULL) AND (no_evidence_approval_id IS NULL)))))',
        'service_order_field_visits service_order_field_visits_pkey PRIMARY KEY (id)',
        'service_orders service_orders_decision_fkey FOREIGN KEY (collections_decision_id, tenant_id, customer_id) REFERENCES collections_decisions(id, tenant_id, customer_id)'
    ]::text[];
    c_indexes CONSTANT text[] := ARRAY[
        -- @@INDEXES@@
        'CREATE INDEX invoice_line_items_adhoc_charge_idx ON public.invoice_line_items USING btree (adhoc_charge_id) WHERE (adhoc_charge_id IS NOT NULL)',
        'CREATE UNIQUE INDEX adhoc_charges_one_per_decision ON public.adhoc_charges USING btree (collections_decision_id) WHERE (collections_decision_id IS NOT NULL)',
        'CREATE UNIQUE INDEX dunning_events_one_per_decision ON public.dunning_events USING btree (collections_decision_id, invoice_id) WHERE (collections_decision_id IS NOT NULL)',
        'CREATE UNIQUE INDEX service_order_field_visits_one_executed ON public.service_order_field_visits USING btree (service_order_id) WHERE (outcome = ''executed''::text)',
        'CREATE UNIQUE INDEX service_order_field_visits_one_per_decision ON public.service_order_field_visits USING btree (collections_decision_id) WHERE (collections_decision_id IS NOT NULL)',
        'CREATE UNIQUE INDEX service_orders_one_per_decision ON public.service_orders USING btree (collections_decision_id) WHERE (collections_decision_id IS NOT NULL)'
    ]::text[];
    c_tables CONSTANT text[] := ARRAY[
        -- @@TABLES@@
        'collections_conditions | {tally=arwdDxt/tally,tally_app=r/tally,tally_core=r/tally} | false | false',
        'collections_decisions | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'collections_record_seq | {tally=rwU/tally,tally_app=U/tally} | false | false',
        'dunning_events | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'service_order_field_approvals | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true',
        'service_order_field_visits | {tally=arwdDxt/tally,tally_app=ar/tally,tally_core=r/tally} | true | true'
    ]::text[];
    c_funcs CONSTANT text[] := ARRAY[
        -- @@FUNCS@@
        'collections_act_check(uuid,text,uuid,uuid,uuid,date,boolean,text,timestamp with time zone) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | d5419967809482361f181503a96af31b',
        'collections_cover_blocks(uuid,text,uuid,uuid,uuid,uuid,date,timestamp with time zone) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | a9e558630568708d0ad2c39d7cdc1e57',
        'collections_dunning_act(text) | false | i | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | d0b1c60d4468467c60f3e1267a768cb5',
        'collections_dunning_stage(text,text) | false | i | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | c81411c23e59e0300dc393ab1421fb3b',
        'collections_is_late_fee_charge(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 83e4d2eed15378e7c151787b95ac3d42',
        'collections_late_fee_lock(uuid,text) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | c26f3b5f2061796fb3832144b299b1b1',
        'collections_late_fee_net(uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 22a86bbb89007ab19a4234072a8eb0f3',
        'collections_late_fee_written_off(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 1008feb38ceec1e54001cb2fee8a9058',
        'collections_ledger_beneath_write_off(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 0d2ffafdec333b5f4afe5c88a5f3ffb5',
        'collections_live_decision(uuid,text,uuid,uuid,uuid,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 5664aca156e9333ca55bc3f1b7687092',
        'collections_subject_lock(uuid,text,uuid,uuid,uuid,uuid,text) | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 989726561d9a07397fcd5366645c3762',
        'collections_tenant_check(text,uuid) | false | s | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 34b48e32230558f03f17bc0e9c0dd94b',
        'dunning_move_stage() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 10f3561dd34ee3cbce9cd28ea3a5372c',
        'enforce_adhoc_charge_decision() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 0a3389337298bece0d426d406e25bff4',
        'enforce_append_only() | false | v | false | search_path=public, pg_temp | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 70eaae82893a6a4a07b3801d57467534',
        'enforce_collections_decision() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | efbcf1af725d232c5880344d5e529360',
        'enforce_disconnect_order() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 989a3f28e2be4d6b1faec6fa1751f60f',
        'enforce_do_not_disconnect_projection() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | a24841f9cbd29ed54831ad5d322a73b8',
        'enforce_dunning_event() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 4610b8973fd23c7e55e6c17f9b68d33a',
        'enforce_dunning_stage_projection() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | aa535ee6ca418d9d92d23e83ea207a13',
        'enforce_field_approval() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 84da1f4fb9c30a4c995bd941b7641d58',
        'enforce_field_visit() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 03006f8bda3335ed3d492ef9839195c7',
        'enforce_late_fee_ledger() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | e53776f7d63feb6b9256592933abb117',
        'enforce_late_fee_line() | false | v | false | search_path=public, pg_temp | {tally=X/tally} | 792786c9b663d7a8375c22ef519e5101',
        'enforce_meter_deployment_history() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally,tally_core=X/tally} | 34a44840ded78b0d8414d725d4194a64',
        'enforce_no_hard_delete() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | fc1ecc8886fea2127daec177a2142b24',
        'is_invoice_issued(text) | false | i | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ae7902d156c2325132cef9149cae622f',
        'ledger_entry_remaining(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally,tally_void=X/tally} | 4bd52ff6c58d57ed77ffab4dd4e3c982',
        'ledger_tree_ids(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally,tally_void=X/tally} | 4134bdab5a0142f442fa6e358d5d0e94',
        'ledger_tree_root(uuid) | false | s | false | search_path=public, pg_temp;enable_seqscan=off;enable_hashjoin=off;enable_mergejoin=off | {tally=X/tally,tally_app=X/tally,tally_core=X/tally,tally_void=X/tally} | acbde38a331aa6e2311194dd657707c3',
        'recompute_do_not_disconnect() | false | v | false | - | {=X/tally,tally=X/tally,tally_app=X/tally,tally_core=X/tally} | ca1d56c5057c24aca744cb8229d03777',
        'stamp_log_created_at() | false | v | false | search_path=public, pg_temp | {tally=X/tally,tally_app=X/tally} | 557d1880e43c1e30af14dbb05b16ece3'
    ]::text[];
    c_policies CONSTANT text[] := ARRAY[
        -- @@POLICIES@@
        'collections_decisions | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'dunning_events | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'service_order_field_approvals | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -',
        'service_order_field_visits | tenant_isolation | ALL | PERMISSIVE | {public} | (is_platform_admin() OR (tenant_id = get_user_tenant_id())) | -'
    ]::text[];
    c_notnull CONSTANT text[] := ARRAY[
        -- @@NOTNULL@@
        'collections_conditions.condition_code',
        'collections_conditions.created_at',
        'collections_conditions.description',
        'collections_conditions.kind',
        'collections_decisions.act',
        'collections_decisions.active_conditions',
        'collections_decisions.calculated_by',
        'collections_decisions.created_at',
        'collections_decisions.customer_id',
        'collections_decisions.evaluation_date',
        'collections_decisions.id',
        'collections_decisions.inputs',
        'collections_decisions.inputs_fingerprint',
        'collections_decisions.outcome',
        'collections_decisions.tenant_id',
        'collections_decisions.unevaluable_conditions',
        'dunning_events.created_at',
        'dunning_events.customer_id',
        'dunning_events.event_date',
        'dunning_events.event_type',
        'dunning_events.id',
        'dunning_events.invoice_id',
        'dunning_events.metadata',
        'dunning_events.tenant_id',
        'dunning_events.triggered_automatically',
        'service_order_field_approvals.approved_by',
        'service_order_field_approvals.created_at',
        'service_order_field_approvals.id',
        'service_order_field_approvals.kind',
        'service_order_field_approvals.reason_code',
        'service_order_field_approvals.service_order_id',
        'service_order_field_approvals.tenant_id',
        'service_order_field_visits.arrived_at',
        'service_order_field_visits.created_at',
        'service_order_field_visits.evidence_refs',
        'service_order_field_visits.id',
        'service_order_field_visits.matched',
        'service_order_field_visits.outcome',
        'service_order_field_visits.service_order_id',
        'service_order_field_visits.tenant_id',
        'service_orders.created_at'
    ]::text[];
    c_col_acls CONSTANT text[] := ARRAY[
        -- @@COLACLS@@

    ]::text[];
    c_tabset CONSTANT text[] := ARRAY['collections_conditions', 'collections_decisions', 'service_order_field_visits', 'service_order_field_approvals', 'dunning_events'];
BEGIN
    -- Triggers: each as built, with its enabled mode (A for -26's own).
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_triggers) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                        WHERE NOT t.tgisinternal AND pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 trigger is missing, changed, or not ENABLE ALWAYS:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- r4 (Opus S3): on the new tables and dunning_events, no other trigger.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        SELECT pg_catalog.pg_get_triggerdef(t.oid) || ' | ' || t.tgenabled::text AS x
          FROM pg_catalog.pg_trigger t JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
         WHERE NOT t.tgisinternal AND c.relnamespace = 'public'::regnamespace AND c.relname = ANY (c_tabset)
        EXCEPT SELECT unnest(c_triggers)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a trigger was added to a v5.4.2-26 table:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_constraints) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint k
                        WHERE k.convalidated AND k.conrelid::regclass::text || ' ' || k.conname || ' ' || pg_catalog.pg_get_constraintdef(k.oid) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 constraint is missing, changed or not validated:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_indexes) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_indexes x
                         JOIN pg_catalog.pg_class i ON i.relname = x.indexname AND i.relnamespace = 'public'::regnamespace
                         JOIN pg_catalog.pg_index n ON n.indexrelid = i.oid
                        WHERE x.schemaname = 'public' AND n.indisvalid AND x.indexdef = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 index is missing, changed or not valid:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_tables) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                        WHERE c.oid = pg_catalog.to_regclass('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || coalesce(c.relacl::text, '-') || ' | ' || c.relrowsecurity::text || ' | ' || c.relforcerowsecurity::text = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 table''s grants or row security have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_funcs) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc f
                        WHERE f.oid = pg_catalog.to_regprocedure('public.' || split_part(d, ' | ', 1))
                          AND split_part(d, ' | ', 1) || ' | ' || f.prosecdef::text || ' | ' || f.provolatile::text || ' | ' || f.proisstrict::text
                              || ' | ' || coalesce(array_to_string(f.proconfig, ';'), '-')
                              || ' | ' || coalesce(f.proacl::text, '-') || ' | ' || pg_catalog.md5(f.prosrc) = d);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 function is missing, or its body, security, volatility, strictness, settings or grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- r3 (Codex S3): the new tables' policies, exactly, and no other.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-') AS x
           FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public' AND p.tablename = ANY (c_tabset)
         EXCEPT SELECT unnest(c_policies))
        UNION ALL
        (SELECT unnest(c_policies)
         EXCEPT SELECT p.tablename || ' | ' || p.policyname || ' | ' || p.cmd || ' | ' || p.permissive || ' | ' || p.roles::text
                       || ' | ' || coalesce(p.qual, '-') || ' | ' || coalesce(p.with_check, '-')
                  FROM pg_catalog.pg_policies p WHERE p.schemaname = 'public')) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 table''s row-security policies have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Every NOT NULL column of the new tables and dunning_events, and
    -- service_orders.created_at (r4), still NOT NULL (one way: a column made
    -- NOT NULL later is not refused).
    SELECT string_agg(d, E'\n  ' ORDER BY d) INTO v_bad FROM unnest(c_notnull) d
     WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                        WHERE a.attrelid = pg_catalog.to_regclass('public.' || split_part(d, '.', 1)) AND a.attname = split_part(d, '.', 2)
                          AND a.attnotnull AND NOT a.attisdropped);
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 column has lost NOT NULL:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
    -- Column grants on the new tables and dunning_events, exactly, and no other.
    SELECT string_agg(x, E'\n  ' ORDER BY x) INTO v_bad FROM (
        (SELECT c.relname || '.' || a.attname || ' | ' || a.attacl::text AS x
           FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
          WHERE c.relnamespace = 'public'::regnamespace AND c.relname = ANY (c_tabset)
            AND a.attnum > 0 AND NOT a.attisdropped AND a.attacl IS NOT NULL
         EXCEPT SELECT unnest(c_col_acls))
        UNION ALL
        (SELECT unnest(c_col_acls)
         EXCEPT SELECT c.relname || '.' || a.attname || ' | ' || a.attacl::text
                  FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
                 WHERE c.relnamespace = 'public'::regnamespace AND a.attnum > 0 AND NOT a.attisdropped AND a.attacl IS NOT NULL)) w;
    IF v_bad IS NOT NULL THEN
        RAISE EXCEPTION USING MESSAGE = format(E'a v5.4.2-26 table''s column grants have changed:\n  %s', v_bad), ERRCODE = 'invalid_grant_operation';
    END IF;
END;
$fn$;
COMMENT ON FUNCTION public.assert_collections_guard_invariants() IS
    'v5.4.2-26 (r2-r4). Raises invalid_grant_operation (0LP01) unless, as built: every -26 trigger, dunning_events'' (on which the stage rests) and meter_deployments'' history guard (on which a removed meter''s rule rests), with its enabled mode — and on the new tables and dunning_events no other trigger; every -26 constraint and unique index, valid; the grants and row security of the four new tables, the record sequence and dunning_events; the body, security, volatility, strictness, settings and grants of every -26 function and of the earlier helpers its guards rest on (stamp_log_created_at, enforce_append_only, enforce_no_hard_delete, is_invoice_issued, recompute_do_not_disconnect, enforce_meter_deployment_history, ledger_entry_remaining, ledger_tree_ids, ledger_tree_root; r4: no other patch''s invariant pins them); exactly, the policies and column grants of the new tables and dunning_events; and their NOT NULL columns and service_orders.created_at still NOT NULL (one way). It reads catalogue state only. The lists are the catalogue''s own text (tests/v5.4.2-26/fill-manifest.py).';
REVOKE ALL ON FUNCTION public.assert_collections_guard_invariants() FROM PUBLIC;

DO $$ BEGIN
    PERFORM public.assert_collections_guard_invariants();
    PERFORM public.assert_dispute_guard_invariants();
    PERFORM public.assert_shortfall_guard_invariants();
    PERFORM public.assert_suspense_pledge_guard_invariants();
    PERFORM public.assert_cash_guard_invariants();
    PERFORM public.assert_periods_guard_invariants();
    PERFORM public.assert_seal_role_invariants();
    PERFORM public.assert_core_role_invariants();
    PERFORM public.assert_tenant_isolation_invariants();
    PERFORM public.assert_rule_table_invariants();
    PERFORM public.assert_no_hard_delete_invariants();
    PERFORM public.assert_wave1_guard_invariants();
END $$;

-- ============================================================================
-- END PATCH v5.4.2-26
-- ============================================================================

COMMIT;
\endif

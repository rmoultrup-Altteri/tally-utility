# Opus review: v5.4.2-35 r2 (what lateness costs)

**Date:** 2026-12-23 (the database's UTC day was already December 24). **Verdict: not yet.** No blocking item. Three should-fix items (S1–S3) and nine notes.

S1 and S2 were both opened by r2's own fixes, and both are small. S1 needs one changed condition, which I tried. S2 needs a decision or a sentence in the contract. S3 needs a sentence in the contract. If those three are settled, I know of nothing else that holds the patch.

## What I ran

- The brief's md5 and all 45 file md5s match.
- Strict apply on `rv35opus`: clean; the second run is skipped by its marker. Strict apply on `rv35opusr`: clean.
- `battery-35`: all checks passed. Ported batteries 21, 26 and 33: pass.
- `lateness-35.sh`: 15 legs pass, and `--selftest` passes. For the ported -33 and -26 races I read only the last three lines of each: all PASS.
- `terms-35.py` against `rv35opus`: 0 failures.
- Not run: `mutations-35.py` and `ci.sh` (forbidden by the brief).
- My probes put the battery's own fixtures and helpers (everything before section P) ahead of my statements, in one rolled-back transaction. The one race committed on `rv35opusr`. Scripts: `/private/tmp/claude-501/s/955566237746/scratchpad/rv35opus-r2/` (`p1.sql` to `p5.sql`, `race.sh`).
- Both databases are dropped.
- **Independence:** a closing `git status` showed me the names of Codex's r2 files. I opened none of them, and every finding below had been executed or drafted by then.

Line numbers are those of `patch-35-frozen-r2.sql`.

---

## My r1 findings: is each closed?

| r1 | What it was | Closed? |
|---|---|---|
| B1 | A cancelled plan dated 2099, or a void bill, froze a state's law row | **Yes.** I re-ran the 2099 activation: refused [R5c]. P5g and S10d cover the cancelled plan and the void bill. The fix opened S1 and S2 below. |
| S1 | A fee typed today and dated back reached a bill already sent | **Yes.** I closed the 10% tariff back to December 5 and entered 50% from that day: refused [R4j] for a bill sent December 12. |
| S2 | The investor-owned rows were silent where 7.45(4) speaks | **Yes.** An investor-owned residential fee is refused (P0002), and the notes now carry "or such other period". See N7. |
| S3 | A back-dated end took a delay away | **Yes.** An end dated December 21 leaves bill 42 (issued December 20) at January 14. |
| S4 | A correction at another premise lost its delay | **Yes** (S3g). |
| S5 | A request was accepted for a bill the reader could not read | **Yes** (S8g). |
| S6 | Proof locked the wrong law row | **Yes** (LR9). The opposite order has a rough edge: N3. |
| S7 | "The answer can be repeated" was untrue | **Yes.** L8 and AC-70 now say to store the date. |
| S8 | A draft child blocked its parent's fee | **Yes** (D7b10, D7b11). |
| S9 | Missing tests | **Yes** for the cases I listed. S1 below has no test. |
| N1 | A child issued after the decision is not looked at | Now stated in L7. |

---

## S — should fix

### S1. A plan loaded from the old system can be activated on a tariff that is not in force on its first day, or that its own law forbids (executed)

**What goes wrong.** r2 stopped counting pending plans in the close floors, on the ground that "its rows are judged again at activation". That is not true of a history load: `require_payment_plan_rules` returns for `is_load` before it judges anything but the first day. So a tariff can be closed under a pending plan, and the plan then loaded as active on it. In r1 the floor refused that close, so this path is new.

The load path also takes no lock on the rows, and skips [R5d].

**Steps** (utility a5, still in setup; L and M entirely as `tally_app`):

```sql
tar('PL1','payment_plan_tariffs','a5',..., '2026-12-10')           -- tariff from Dec 10
enr('Z1','c7','2026-12-20'); terms('Z1', <city plan law>, PL1); inst(...)
close('payment_plan_tariffs', PL1, '2026-12-13')
act('Z1')          -- ordinary
act('Z1', true)    -- as a load
```

**Output:**

```
L3 close the tariff on Dec 13 (nothing holds it): ACCEPTED
L4 ordinary activation: 23514 payment_plan_tariffs row … is not in force on 2026-12-20
L5 activation as a load: ACCEPTED

 status | first day  | tariff from | tariff to  | close floor
 active | 2026-12-20 | 2026-12-10  | 2026-12-13 | 2026-12-20
```

The row ends closed a week before the day its own floor says it is needed. Two more ways to the same place:

```
M  plan cites a tariff from Dec 15; its first day is then moved to Dec 11
   ordinary: 23514 … not in force on 2026-12-11        load: ACCEPTED
N  5% penalty tariff; the law then bars any penalty; plan cites both
   ordinary: 23514 … [R5d]                             load: ACCEPTED
```

**Where.** Lines 2616–2618 (the early return). The comments on `plan_rule_id`, `plan_tariff_id` and both plan floors promise what this path does not do.

**Suggested fix (tried).** A load need not cite rows, but what it cites should be judged:

```sql
IF NEW.is_load AND num_nonnulls(t.plan_rule_id, t.plan_tariff_id) = 0 THEN RETURN NEW; END IF;
IF NOT NEW.is_load AND num_nonnulls(t.plan_rule_id, t.plan_tariff_id) < 2 THEN … [R5b]
```

With this in place, all three loads above are refused, with the same messages as the ordinary path. `battery-35` then runs clean up to H9, which refuses only because the function's fingerprint changed; nothing after H9 ran. Add a check for each of L, M and N.

If a loaded plan must be allowed to keep a term its law later barred, exempt loads from [R5d] only, and say so.

### S2. A customer who signs a plan today that starts later is not protected from cut-off until someone activates it on that day (executed)

**What goes wrong.** [R5c] refuses to activate a plan before its first day. The no-disconnect flag comes from `status = 'active'` alone, whatever the start date (`recompute_do_not_disconnect`). Before this patch, a plan signed today with a first day next week could be activated today, and it protected the customer at once. Now it stays pending, the customer is unprotected, and nothing activates it when the day comes.

**Output** (plan signed today, first day in nine days):

```
payment_arrangement: is_disconnect_protective = t
activate today: 23514 … activated no earlier than its first day, 2027-01-02 [R5c]
with -35:        do_not_disconnect = f
the same, with this patch's trigger off: ACCEPTED, do_not_disconnect = t
```

16 TAC 7.45(2)(D)(i) says a plan must provide that service will not be discontinued while the customer keeps to it.

There is a way round: make the first day the day of signing and let the first installment fall later. Nothing tells the core or the clerk to do that. AC-70 says only that activation is refused.

**Where.** Lines 2609–2615.

**Suggested fix.** Either:

1. Keep [R5c] and say in AC-70 and the refusal's own message that a plan's first day is the day it is signed, that installments may start later, and that a pending plan protects nobody; or
2. Allow activation some bounded time ahead (say 60 days). That still stops a 2099 typo from freezing a law row.

I recommend the first: it changes no rule, and an effective date equal to the signing day is the truth about the protection.

### S3. A gas-and-water fee is accepted though the water tariff breaks the water law it cites, and nothing tells the core to leave water out (executed)

**What goes wrong.** [R4f] refuses only if no service on the bill can carry the fee. When gas can and water cannot, the decision commits as `eligible`, citing a 5% water tariff beside a 3% water cap. The database works out which service is barred, then drops the answer. The core sees a plain acceptance with two pairs of citations.

**Output** (bill 41, gas and water, December 12; water law capped at 3% from December 1; water tariff 5%):

```
eligible fee citing the 5% water tariff beside the 3% cap: ACCEPTED
```

L4 says which lines the fee is taken on is the core's. AC-70 does not say a cited tariff may be barred. The patch header says the cited tariff "is no looser than the law cited", which is not true here.

Only Texas gas has law rows today, so this waits for the first water rows. It is cheap to state now.

**Where.** Lines 2524–2540; header lines 32–35; AC-70.

**Suggested fix.** Correct the header, and add a SILENT line to AC-70: for a bill of several services, run `late_fee_tariff_compare` for each cited pair and charge nothing on a service it bars. Refusing the whole decision would be wrong: the gas fee would then be impossible.

---

## N — notes

- **N1 (executed). A go-live that slips past its date ends the setup for good.** Planned go-live December 4, passed, then moved a month ahead: the closure record keeps December 4. A fee entered afterwards, in what is really still setup, is refused [R4j] for a bill already brought over, and the closure can never be changed. The r2 plan intends this ("reopens nothing"). AC-70 should tell the platform to move a slipping go-live before it passes, and to enter fees before loading bills.
- **N2 (read). A utility with no go-live date is in setup for ever.** [R4j] and the "day the rules were cited" test then never apply to it. D9d tests this as intended. Nothing I found in this patch makes a billing utility have a date. It belongs in the go-live checklist beside the calendar and the rule rows.
- **N3 (executed, two sessions). Proof that meets a close in flight is refused with a misleading message.** The close commits first; the waiting proof fails with `23514 payment_due_rules row … is not in force on 2026-08-25`. The retry succeeds and both bills read correctly (August 9 and September 19). Raise 40001 here, or say in AC-70 that this refusal is a retry. No race leg runs this order.
- **N4 (executed). A standing request that names a correction reaches bills issued before that correction.** It counts from the original's day. Request on bill 42 (issued December 20, correcting October 1): bill 13, issued December 16, moves from December 31 to January 10. It errs toward the customer and I would leave it, but the comments say "every later bill".
- **N5 (executed). Column-level grants on the six rule tables are not pinned.** `GRANT UPDATE (created_at) ON late_fee_tariffs TO tally_app` passes every invariant function, though [R4j] now rests on that column. The history trigger still refuses any edit but a close, so nothing gets through. Changing `rules_cited_on` to text also passes unnoticed.
- **N6 (executed, G3). A plan's rules cited during setup are never judged by "today" afterwards.** A plan left pending from setup and activated after go-live still takes a tariff withdrawn before go-live. A pending plan's first day can also still be moved then (predicted). The comment on `rules_cited_on` says the first day alone counts, so this is stated; it is a narrow window.
- **N7 (executed). An investor-owned system cannot record even "we charge no late fee"** for residential customers: `charged: none` is refused with P0002, like any other tariff. L9 says "can set no late fee", which reads as if that were allowed.
- **N8 (read). The later-of-two-days rule can also work against the customer.** A plan signed on paper on November 1 and typed today is held to today's tariff, even if that is the harsher one. The database cannot tell this from a back-dated plan. The clerk needs to know that typing late changes the terms; one sentence in AC-70 would do.
- **N9 (read). One service whose tariff was recorded late blocks the whole bill's fee** [R4j], while one whose tariff is too loose does not [R4f]. Both are defensible. L4 ("a fee needs at least one service…") describes only the second.

---

## The brief's questions on the new logic

- **`lateness_tariff_on_record()`.** I found no way round it for a utility with a go-live date:
  - `created_at` is overwritten on every insert, the owner's included (read);
  - `first_issued_at` can be written only by a superuser (read);
  - a missing `first_issued_at` counts as "not on record" (read);
  - a correction chain goes back to the original (D9a2);
  - clearing or moving a passed go-live leaves the closure record (J, D9b). A go-live typed and changed on the same day leaves none, which is -33's rule.
- **`due_date_delay_bill_day()`.** The reader, the floor and the proof's locks all call it, and agree on which bills are reached. They differ only on void bills (L5) and on a bill issued after an end but read as of an instant before it. The reader answers that second case with a delay; the floor does not hold its row. Only a deliberate look back meets it (read).
- **Ends.** `occurred_on` decides nothing. An end recorded on an American evening counts from the next UTC day, in the customer's favour (L1).
- **Plans.** There is no paused state: active leads only to final states, so nothing is activated twice. The first day is fixed once a plan leaves pending.
- **The comparison at use.** I found no wrong refusal. It compares the two rows cited, both in force on the governing day, not today's law.
- **Deadlocks.** I found none by reading. Proofs take shared locks in day order. A closer that replaces a row locks the older one first, so the orders agree. This was not stress-tested.
- **Investor-owned rows out.** Confirmed for residential. "Other" customers still work.

## The standing questions

1. **Design and rulings.** Implemented, except for S1. Ryan's r2 ruling holds as written.
2. **Paths around the rules.** S1 is the one I found. My r1 attempts on the commit-time citation check (replica mode, savepoints, isolation levels) were not repeated; that part of the mechanism has not changed.
3. **Earlier patches.** Their invariants hold. S2 is a path -33 allowed and this patch refuses. The five ports add citations and weaken nothing I could see; I read three of the five diffs this round.
4. **Concurrency.** N3 only, plus the missing lock in S1.
5. **Tests.** Missing: a load citing a row not in force, or one looser than its law (S1); a two-service bill with one barred tariff (S3); proof waiting on a close (N3).
6. **Limits.** None blocks the patch. L4 and L9 need the wording in S3, N7 and N9.

**Invariants (executed).** Thirteen single changes: grants, function bodies, SECURITY DEFINER, EXECUTE to PUBLIC, disabled triggers, a dropped policy and row security. Eleven were caught. The two missed are in N5.

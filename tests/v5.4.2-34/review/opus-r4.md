# v5.4.2-34 r4 — Opus review

**Date:** 2026-12-22. **Verdict: ready** (0 B, 2 S, 8 N). Neither should-fix item is blocking: both can be fixed with text and tests, and no schema behaviour needs to change.

Round 3's blocking items are closed:
- Retirement can no longer move an end date later, and a version already in effect can no longer give up its start day.
- The retry now covers every decision that can change a notice's live-decision or covering-block answer, not only its decision's direct successor.

The setting loads, loaded notices and the backfill are fixed as planned, and each fix has a check and a mutation. I found no new path around a rule, no lock inversion and no regression in an earlier patch. All four ports and all fourteen invariants pass on my clone.

There are two should-fix items, both about what the text and tests promise:
- **S1.** R16 and the text added to AC-66 say a notice mailed inside an open superseding decision's transaction "is refused under both decisions". That holds only when the successor is blocked or unevaluable. When the successor is eligible, the same mailing is **admitted under the successor**, a decision that was not committed when the notice went out (executed, two sessions). The contract tells the operator never to restate the instant, but it does not tell them not to cite the successor.
- **S2.** One leg of the retry's coverage has no check and no mutation: a notice under a location-wide decision, followed by a meter decision at that location. I planted the mutation that drops it. The battery then fails only at V5, the manifest check, and a probe of the case is admitted (executed).

## How this was checked

- **Hashes.** The brief's md5 (`73bd8471dfe80002252be6c47a076c63`) and all nine frozen md5s match the brief's table.
- **Docker.** Two `crystaldba/postgres-mcp` containers were running before I started. They are not mine, and I left them alone. Fable's clones (`rv34fable`, `rv34fabler`) were present and untouched.
- **Clones.** I made `rv34opus` and `rv34opusr`, each `TEMPLATE tally`, and revoked TEMP from PUBLIC, tally_app and tally_core right after creating each. Frozen r4 was applied strictly (`search_path=`, `check_function_bodies=on`, `ON_ERROR_STOP`). `rv34opusr` was dropped and re-created once, for the -26 race. Both clones and my patch copy in the container are dropped. The frozen patch's md5 is unchanged.
- **Restrictions kept.** No role was touched. `ci.sh` and the mutation runner were not run. No repo file was changed except this report.
- **Reproduced (executed):**
  - Strict apply, twice. The first run is clean. The second prints `already applied (communications exists); nothing to do`.
  - battery-34: 270 PASS, then `battery-34: all checks passed`. V5, H4 and H5 pass.
  - Races on `rv34opusr`: 36 PASS, `races rc=0`. CM20 passes. `--selftest` prints `selftest: all cases pass`.
  - Ports on `rv34opus`: battery-13 94 PASS, battery-26 428 PASS, battery-33 249 PASS, each rc 0. Race -26 on a fresh `rv34opusr`: 35 PASS, rc 0.
  - All fourteen zero-argument `assert_*_invariants()` pass on the patched clone.
- **How the probes ran.**
  - Single-session probes ran inside the battery's own transaction, as tally_app under `app.user_id`. They were inserted either right after R4-7a, while bill 03 is still issued (probe A2), or at the battery's end state (probes A1 and B5), and every probe ended in ROLLBACK.
  - Two-session probes committed rows on `rv34opusr` after the races, using the race fixtures: tenant `…34f0`, operator `…34f1`, bill I5 at location `…34d1`, live location-wide decision `…34da`, and meter decision `…346b` from CM20.
  - The one hand mutation (S2) was a `CREATE OR REPLACE` inside the battery's transaction, so it was rolled back with it.

---

## S — should fix

### S1. R16 and AC-66's new text are wrong for an eligible successor: the mailing is admitted under a decision nobody could see when it went out (executed, two sessions)

R16 says a notice mailed while a superseding or covering decision's transaction is open, and recorded after it commits, "is placed after it by the stamps … and refused under both decisions". AC-66's second reason repeats this: "is refused under both decisions". Plan item 6 used the same words.

That is true only when the successor is blocked or unevaluable, the case my r3 S2 executed. When the successor is **eligible**, citing the successor is admitted. On `rv34opusr`:

```
R16a  A begins (successor a001 of …34da, eligible)           A start  22:43:53.018
      mailing T1 = 22:43:54.540; successors visible at T1: 0
      A inserts and commits                                   22:43:56.055
      record the mailing citing …34da (the decision it went out under):
        ERROR … decision …34da is superseded by one recorded by 2026-12-22 22:43:54.53987+00 … [A4]
      the same mailing citing a001:
        INSERT 0 1 — notice a012 sent 22:43:54.540 under a001; a001 created_at 22:43:53.018
```

The record now says the notice went out under a decision that was not committed when it was mailed. That is a false citation, and it is the easy way out for a clerk faced with the refusal. AC-66 forbids restating the instant ("never restate a mailing's instant to record it"), but it says nothing about citing the successor. Nothing in the database can refuse it, because the stamps cannot tell this case apart from a successor that truly preceded the mailing.

Two smaller inaccuracies in the same text:

- **An eligible covering decision refuses nothing** (R16b, executed). A location-wide successor that is eligible and open at a mailing under meter decision `…346b`: the notice recorded after its commit is `INSERT 0 1`. A10 counts only decisions that are not eligible. That outcome is harmless, but "refused under both decisions" does not describe it.
- **The same-transaction rule.** "Never write a disconnection notice and a decision covering it in one transaction: the decision is always refused 40001." This holds for notice-then-decision with `sent_at` equal to the transaction's start. In the other order (decision, then a notice "now"), the *notice* is refused, 23514 [A4] or [A10], or admitted when the decision is an eligible cover. With an earlier `sent_at`, nothing is refused. The instruction ("never") is right; the stated consequence is only one of several.

**Fix (text only):**
- In R16 and AC-66, name the outcome by successor type:
  - **blocked or unevaluable:** the notice cannot be recorded under either decision;
  - **eligible:** it is refused under its own decision and could be recorded under the successor, which the core must never do.
- Make the operator's instruction cover both forms of misstatement: "never restate a mailing's instant **or cite a decision that was not committed when it was mailed**".
- Soften "the decision is always refused 40001" to "is refused (the decision 40001, or the notice under A4/A10)", or drop it and keep the "never".

### S2. The retry's "the notice's decision is location-wide" leg has no check and no mutation (executed)

The retry's coverage clause is `(x.meter_id IS NULL OR NEW.meter_id IS NULL OR x.meter_id = NEW.meter_id)`, where `x` is the notice's decision. R4-2a and CM20 both take the `NEW.meter_id IS NULL` leg: a meter notice, then a location-wide decision. M114 mutates that leg. The `x.meter_id IS NULL` leg is the reverse case:
- a notice under a **location-wide** decision;
- then a **meter** decision at that location.

A10 counts every deployed meter's live decision for a location-wide act (`collections_cover_blocks` with `p_meter_id` NULL), so a meter block begun before such a mailing contradicts the notice. That is the same family as Codex's r3 B2.

The guard holds:

```
A2a  notice N20 "now" under location-wide DN3, then a first meter decision DM2 for e2 (one transaction)
     REFUSED 40001 … under a decision this one would supersede or cover was mailed after this transaction began … retry
```

With that leg removed, as `(NEW.meter_id IS NULL OR x.meter_id = NEW.meter_id)` planted in the battery's transaction:

```
battery-34   first failure: FAIL V5 the invariant holds as built (0LP01 …)   — no behavioural check fails before it
A2a          ADMITTED
```

So only the manifest notices the change. CM20 and R4-2a cannot catch it: in both, the new decision is location-wide.

**Fix:** add A2a as a battery check (R4-2b, `40001` / `retry`) and a mutation of that leg named at it. A race is not needed: the boundary is the same as R4-2a's.

---

## N — notes

- **N1. Retirement can still give up past days down to the last sending, and a version approved today can claim them (executed; by design, but the comment overstates).**
  - On the battery's end state, as operator b1:

    ```
    A1a  retire VZQ1 (in effect since today-60, no sendings) with end today-5   ADMITTED
    A1b  VZQ2 from today-4, approved today                                      ADMITTED
    A1c  a reminder dated today-3 citing VZQ2 (not a load)                      REFUSED 23514 … before its wording was approved … [L2d]
    A1d  approved VS1 (in effect since today-60) given its one end date today-10 ADMITTED   (no retirement)
    ```

  - This is plan item 1's rule as written: end ≥ start, with T2e's sendings floor. Only the wording record for unused days moves, and only a load could cite the new version for them (L2d refuses everything else).
  - The r4 comment's claim ("retirement never rewrites which wording answered for a past day") is too strong, and the setting of the one end date (A1d) does the same. Suggested wording: "never moves an end later, and never gives up a day a sending used".
  - Two edges, both by design:
    - A version that starts today cannot be withdrawn without claiming today (A1e: the empty bracket is refused [T2f]; end today is admitted).
    - A version in effect with a future end set must retire with end ≤ today (A1g refused, A1h admitted).
- **N2. The backfill with the projection on (executed).**
  - A legacy **pending** bill with `sent_at` set and an open delivery-blocking exception aborts the backfill, and so the patch, with -05's gate message: `invoice B34-I4 cannot enter sent: open delivery-blocking exception(s) high_bill …` (B5a). The projection's pending → sent trips the gate. That is a refusal naming the bill, so it is consistent with "refuse, not approximate", but it is not in the backfill's own list. r3, with the projection off, would have admitted that bill and left it pending.
  - A legacy **void** bill with `sent_at` and zero attempts ends `void | attempts 0 | sendings 1` (B5b). This is the projection's void rule ("left as it was at the void"). The function's comment "(its attempts become 1)" and the header's "exactly" should say "except a void bill".
  - The pending → sent move for a pending legacy bill with `sent_at` set is right: it was sent.
  - Nothing is live; `tally` has no bills.
- **N3. Stale comments (read).** These are catalogue text readers will see:
  - The `COMMENT ON FUNCTION enforce_decision_after_notices` still says "a successor … under the decision it supersedes … so a notice is always checked against the decision live at its mailing". It should say "a decision that supersedes or covers", and the last clause should be dropped, since it contradicts R16. The r3 block comment above the function, and `enforce_communication`'s r3 comment ("A successor whose transaction began before a mailing it did not see is retried"), need the same change.
  - The block comment and `COMMENT ON FUNCTION enforce_notice_left_setting_forward` still say "before go-live, history may be loaded with its own dates". It now records the past only.
  - The `COMMENT ON FUNCTION enforce_notice_template_version` still says only "retirement closes the bracket at today or earlier".
- **N4. A transaction held across the go-live day can still write a backdated setting row (predicted; Fable r3 S2's related point, unanswered).**
  - `tenant_load_window_open` compares the go-live day with `now()`, which is the transaction's start. Take a transaction that begins on the go-live day and is held past UTC midnight. It is still inside the load window, so a hand-written row dated after go-live but before the clock is admitted: r4's new branch refuses only future dates.
  - This is -33's rule for every load. Nothing closes the window at midnight; closures are written only on a cutover change, so I cannot reproduce it without moving the clock.
  - R15 could name it, or the branch could compare against the clock's day.
- **N5. Call 6, equivalence accounts: right (read).**
  - **N1b's tenant and customer conjuncts.** `dunning_events.invoice_id` is NOT NULL, and N1b requires `v_c.invoice_id` to equal it. Both rows carry a composite foreign key `(invoice_id, tenant_id, customer_id)` to `invoices` (`communications_invoice_fkey`; -26's `dunning_events_invoice_id_fkey`), neither deferrable. So a mismatch the conjuncts would catch is refused anyway, by the foreign key (23503 instead of 23514).
  - **The retry's `kind` filter.** Every communication citing a decision is a disconnection notice: `enforce_communication`'s ELSIF refuses any other kind, loads included. The backfill (the one writer with that guard off) writes no decision.
  - Also, the `x.id = NEW.supersedes_id` disjunct is now implied by the coverage branch. -26's C4a makes a successor name its own subject's live decision, so it has the same meter or none. It is harmless; M84 now disables the whole WHERE clause.
- **N6. Call 2, the retry's reach and cost (read and executed).**
  - **Complete for A4 and A10.** The notice's A4 reads successors of `x`. Its A10 reads, for the same tenant, act, customer and bill at `x`'s location, the live location-wide decision and every meter's when `x` is location-wide, or only `x`'s meter. The predicate matches exactly that set, without the deployment test. A3, A5 and A6 read only `x`, which is immutable, and A11 reads the bill.
  - **A retry is futile only inside its own transaction.** A notice from another transaction that the decision can see has committed. Its `sent_at` ≤ its `recorded_at` (its transaction's start) < its commit < the retry's new start, so the retry passes. The only permanent 40001 is the same transaction's own notice with `sent_at` equal to `now()` (R16's last sentence; L1a refuses any later `sent_at`).
  - **No legitimate writer hits it.** -26's paths write no notices, loads carry history dates, and the ports and race -26 pass.
- **N7. Calls 3 and 4 (read, with R4-3a/b and R4-4a reproduced).**
  - **Setting loads.** The only writers of this key are a direct insert at depth 1, now refused when future-dated, and the tenants trigger at depth 2, whose row defaults to `now()`. History is append-only (`enforce_tenant_configuration_history_immutable`), so a future-dated row has no other route than N4's held transaction.
  - **Loaded notices.** In the load window, a step citing a loaded notice is now treated exactly like a step citing nothing: `communication_id` NULL was already checked live under -26. So no history that would load without the citation is refused with it. Oldest first (AC-68), the step precedes its decision's successor, and A4 passes.
  - **The cost.** After go-live, a step for a loaded notice whose decision has been superseded since is refused [A4]. The loader logs such steps in the window.
- **N8. Locks and regressions (read).**
  - The retry and the setting branch read only. The decision already holds -26's location subject lock, the same key the notice takes, so no new lock edge appears. The backfill runs once, as the owner, inside the patch.
  - The carried `enforce_dunning_event` differs from r3 only in the `NOT c.is_load` conjunct. Its pin appears in both -34's and -26's manifests, and H4 passes.
  - The four ports and race -26 pass, and all fourteen invariants hold.

---

## Round 3's findings (r4 plan items 1–9)

| Item | State | Evidence |
|---|---|---|
| 1 retirement extends an end / in-effect empty bracket | **closed** | R4-1a–e reproduce. M111 and M112 are each named at the check their shape reaches (R4-1b, R4-1d). My r3 P1d and P2b shapes are refused. A true retirement is admitted: R4-1e keeps an ended version's end, A1e2 and A1h bring an end to today, A1f gives a future version the empty bracket. The past-day move down to the last sending remains, by design (N1). |
| 2 retry covers only a direct successor | **closed; one leg untested** | The predicate equals A10's coverage (N6). R4-2a and CM20 pass. A2a shows the location-wide-notice leg works, but it has no check or mutation (S2). |
| 3 setting row loaded with a future date | **closed** | R4-3a refused, R4-3b admitted, M115. No other route except a held transaction across go-live (N4). |
| 4 step citing a loaded notice unchecked | **closed** | R4-4a, M116. It refuses nothing a citation-free step would load (N7). |
| 5 backfill doubles / zero attempts | **closed** | R4-5a–e. A second call inserts 0, and a zero-attempt bill ends 1/1. M117–M120. Edges in N2. |
| 6 mailing inside an open superseding decision's transaction | **closed as a residual; text inaccurate** | Settled by AC-66, so no schema change. R16 and AC-66 say "refused under both"; with an eligible successor it is admitted under the successor (S1, executed). |
| 7 missing checks and mutations | **closed, one new gap** | B3v/M121, R4-7a/M122, labels B3w–B3z unique. The unmutated conjuncts' accounts are right (N5). The new coverage leg has none (S2). |
| 8 header and brief | **closed; stale catalogue comments** | r4 paragraph, lock order, R15 extended, R16, R17. Function comments not updated (N3). |
| 9 residuals | **none blocking** | R16's wording (S1). |

## The brief's seven calls

1. **Retirement.** Every path that moves an end later or gives up a start day is closed. T2b freezes every other field and refuses a second end change, and the bracket check admits the empty bracket only for retired versions. I found no true retirement refused (N1's edges are by design). The remaining past-day move (down to the last sending) is the plan's own rule. Its comment overstates it.
2. **The retry's coverage.** It reaches every decision that can change A4 or A10. It never retries what cannot succeed, except the same transaction's own "now" notice. No inversion. One leg is untested (S2).
3. **Setting loads.** No other route to a future-dated row, except a transaction held across the go-live day (N4, predicted).
4. **Loaded notices.** Nothing that would load is refused, given oldest-first loading (N7).
5. **The backfill.** For a pending bill, pending → sent with attempts 1 is right. A void bill is left as at the void (attempts 0 with one sending). A pending legacy bill with an open blocking exception aborts the patch through -05's gate (N2).
6. **Equivalence accounts.** Right. The tenant and customer mismatch is refused by the composite foreign keys, and the `kind` filter cannot change an answer (N5).
7. **R16 and AC-66.** Sufficient as a rule (short transactions, one subject), but inaccurate: an eligible successor admits the mailing under itself, and the contract does not forbid that citation (S1).

## The four questions

1. **Round-3 findings:** all closed; see the table.
2. **Newly opened by r4:**
   - No path around a rule.
   - One refusal moved: a pending legacy bill with an open blocking exception is now refused by -05's gate during the backfill (N2). It fails toward refusal.
   - No lock inversion.
   - No regression: the ports, race -26 and all invariants pass.
3. **Tests and mutations:**
   - The retry's location-wide-notice leg has no check and no mutation (S2).
   - M111–M122 are each named at a check their shape reaches, and the renamed B3 labels are unique.
   - No new check is weaker than its label.
4. **Residuals R1–R17:** none blocking. R16's text needs the eligible case (S1). N4 could join R15.

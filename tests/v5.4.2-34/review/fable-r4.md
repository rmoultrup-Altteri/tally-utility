# Fable review: v5.4.2-34 r4 (one record of everything sent)

**Date:** 2026-12-22. **Verdict: ready.** No blocking item. Two should-fix items (a missing check with its mutation, and wording in R16 / AC-66), and notes.

Worked alone; did not read `opus-r4.md` or `codex-r4.md`.

Round 4 closes every round-3 finding under the probes below. The five code changes each do what the plan says, none of them adds a lock, and I found no path around a rule, no wrong admission and no regression in -26 or -33. What is left does not change what the schema admits:

- **S1.** Half of the widened retry has no check and no mutation. The retry now covers two directions: a new whole-location decision over a meter's notice (tested: R4-2a, CM20), and a new meter decision under a whole-location notice (untested). The second works (executed, one session and two), but removing it from the patch passes the whole battery except the md5 pin.
- **S2.** R16 and AC-66's added text say two things that are not what the database does: a notice caught in the open-decision window is not always "refused under both decisions" (when the later decision is eligible it is admitted under that decision, which nobody could see at the mailing), and a notice and a covering decision in one transaction are not "always refused 40001" (only when the notice is stamped at the transaction's own instant, and only in that order).

## What I checked first

- The brief's md5 (`73bd8471dfe80002252be6c47a076c63`) and all nine frozen md5s match.
- Strict apply (`search_path = ''`, `check_function_bodies = on`) on fresh clones of `tally` (`rv34fable`, `rv34fabler`), TEMP revoked right after creating each: clean; a second apply prints "already applied (communications exists); nothing to do".
- `battery-34-frozen-r4.sql`: 270 PASS, "battery-34: all checks passed".
- `communications-34-frozen-r4.sh` on `rv34fabler`: 36 PASS (CM20 included), exit 0; `--selftest`: "all cases pass".
- Ported: battery-13 94, battery-26 428, battery-33 249, race -26 35 of 35.
- All fourteen zero-argument `assert_*_invariants()` pass on the patched clone.
- Carried functions against `tally` (`prosrc` diff): `enforce_dunning_event` differs by eight comment lines and the live-flag argument (now with the "not a load" conjunct); `assert_collections_guard_invariants` by three triggers, two foreign keys and the dunning guard's md5; `assert_enrollment_guard_invariants` by three triggers, one foreign key, one column, one index. Nothing else.
- **Not run:** `ci.sh`, the mutation runner (read only). I planted seven mutations by hand on my own clone (S1, N7) and restored the functions; the battery and the invariant passed again afterwards.
- Both clones and my patch copy in the container are dropped. No role changed; `tally` only read; the frozen patch's md5 is unchanged after my work. Two `crystaldba/postgres-mcp` containers were running before I started; not mine, left alone.

"Executed" means I ran it and quote what came back. Single-session probes ran appended to battery-34's own end state inside its transaction (the battery without its last two lines, my statements, ROLLBACK), as `tally_app` under `app.user_id` unless stated, on fixtures of my own (customer c9, location d9 with meters e8 and e9, bills 0c to 0e and P10 to P1F). Two-session probes ran on `rv34fabler` after the races, on the race fixtures, and committed there.

---

## B: blocking

None.

---

## S: should fix

### S1. The retry's second direction (a notice under the whole location, a new decision for one meter) has no check and no mutation. Executed.

`c_enforce_decision_after_notices` now matches `x.meter_id IS NULL OR NEW.meter_id IS NULL OR x.meter_id = NEW.meter_id`. R4-2a, CM20, M113 and M114 all exercise one shape: the notice is under a meter's decision and the new decision is for the whole location. The other shape matters as much, because a notice under a whole-location decision is refused [A10] by any one meter's block there.

The rule works (executed):

```
one transaction (every stamp is the same instant), bill 0c at d9:
2a0 whole-location eligible decision LW                         ADMITTED
2a1 notice under LW, sent now                                   ADMITTED
2a2 first decision for meter e8 (blocked)                       REFUSED 40001 … this decision would be stamped before it: retry …
2a3 first decision for meter e8 (eligible)                      REFUSED 40001

two sessions (rv34fabler), bill I5 at L:
A (successor of the meter's decision …346b, blocked) txn start  22:44:47.752
B notice now under the whole-location decision …3471, committed 22:44:48.777
A's insert                                                      ERROR … mailed after this transaction began (22:44:47.752) … retry [N1a]
```

But nothing in the tests depends on it. Planted by hand on my clone, then the frozen battery run:

| Planted | First failure |
|---|---|
| MA: drop `x.meter_id IS NULL OR` (the notice is under the whole location) | only V5 (the md5 pin) |
| MB: drop `OR x.meter_id = NEW.meter_id` (same meter, not a direct successor) | only V5 |
| MC: drop `x.id = NEW.supersedes_id` | only V5 (equivalent: -26's C4a makes a successor the same subject, so the second disjunct always covers it) |
| MD: drop the location conjunct; ME: drop the bill conjunct (a wider net) | only V5 |

MA is the gap: one battery check (2a2 above) and one mutation named at it. MB is reachable only by a second successor begun before a mailing under the first decision (three transactions); a race leg would cover it, or an equivalence note if the author prefers. MC deserves an equivalence line beside the other three accounts. MD and ME show that no check asserts a decision the retry should *not* catch is admitted; executed, the rule is right there too:

```
2b0 decision for meter e8 (bill 0d); 2b1 its notice, sent now                 ADMITTED
2b2 first decision for the other meter e9 (bill 0d), same instant, blocked    ADMITTED
2c  whole-location decision for another bill (0d) at d9, same instant         ADMITTED
2c2 a disconnect_order decision at d9, same instant                           ADMITTED
2b3 whole-location successor (blocked) over the meter's notice                REFUSED 40001
2b4 successor of the notice's own decision                                    REFUSED 40001
```

One positive check (2b2) would make "a wider retry costs only a retry" something the battery measures; optional.

M114's description ("the retry ignores a meter decision under a location-wide one") reads as the untested direction; what it removes is the tested one (a whole-location decision over a meter's notice). Reword it when MA's mutation is added.

### S2. R16 and AC-66's added text: two statements differ from what the database does. Executed.

**(a) "…is placed after it by the stamps and refused under both decisions."** True only when the later decision is not eligible. When it is eligible the mailing is admitted under the later decision, which no reader could see when the notice went out:

```
A (eligible successor …3471 of …34da) txn start   22:44:44.472
mailing instant S                                 22:44:45.984   (live decision to every reader: …34da)
A inserted and committed                          22:44:47.492
notice at S citing …34da:   ERROR … is superseded by one recorded by 22:44:45.984 … [A4]
notice at S citing …3471:   admitted
```

And for a covering (not superseding) block the notice has only one decision to cite, and it is refused [A10] (executed: a whole-location block begun 22:44:50.871, mailing 22:44:52.391 under the meter's decision, block committed 22:44:53.891; the notice at that instant: `… the live decision … covering it is not: …3473 (blocked, the whole location) … [A10]`). So the accurate sentence is: refused under the decision it went out under; recordable only under the later decision, and only if that one is eligible (the record then names a decision that was not yet visible at the mailing).

**(b) "A notice 'now' and a decision covering it in one transaction are always retried" (R16); "Never write a disconnection notice and a decision covering it in one transaction: the decision is always refused 40001" (AC-66).** The decision is refused 40001 only when the notice's `sent_at` is the transaction's own instant and the notice is written first. The other shapes, from the code and the battery:
- decision first, then its notice "now": admitted (the ordinary decide-then-notify; R3-2d's inverse);
- a notice recorded late (its true earlier instant), then a covering decision in the same transaction: admitted, correctly (the mailing precedes the stamp);
- a covering decision first, then a notice "now" citing the old decision: refused 23514 [A4] or [A10], not 40001.

The contract is safe as an instruction ("never compose them") but wrong as a description, and "never" forbids the second shape, which is legitimate. Suggested: "Never write a disconnection notice stamped at the transaction's own instant and then a decision covering it in that transaction: the decision is refused 40001 on every retry. Decide first, then notify."

**(c) The function comment is r3's.** `COMMENT ON FUNCTION enforce_decision_after_notices()` still says "a successor … under the decision it supersedes". The header and the body say r4's rule.

With (a) and (b) corrected, R16 and AC-66 are sufficient: the window is the one I measured in round 3, AC-66 already binds the core to keep it to one subject's write, and I agree that a second clock stamp buys nothing more.

---

## N: notes

- **N1. Retirement (call 1): closed as planned; two consequences worth stating. Executed.** R4-1a to R4-1e reproduce. Further: an end already set cannot move later while approved ([T2b]) or at retirement ([T2f]); retirement with a NULL end, a second retirement, and an end before a sending's day ([T2e]) are refused; a version not yet in effect with a future end still takes the empty bracket; retiring with the end already set is admitted.
  - *An in-effect version can still give up every past day but its first.* A wording in effect 100 days, never cited: retired with end = its start day, admitted (`retired 2026-09-13..2026-09-13`); version 2 from the next day, approved today, admitted. The same through the one end date while approved (end = start, admitted). So the header's "retirement never rewrites which wording answered for a past day" is stronger than the rule: 99 past days changed hands. No sending can be hung on the claim after go-live (a reminder dated 50 days ago citing version 2: `REFUSED … before its wording was approved [L2d]`), and T2e floors the end at recorded sendings, so what is lost is only a faithful late record of a mailing in the old wording on a given-up day (`REFUSED [L2b]`). That is the utility stating when it stopped using a wording; I would say so in the header rather than change the rule.
  - *A true retirement that is now refused:* a wording approved today, starting today, never sent, cannot be withdrawn for today (`REFUSED [T2f]`); it retires with end today, and its correction starts tomorrow at the earliest (from today: `23P01`; from tomorrow: admitted). A notice mailed today in the corrected wording cannot be recorded as such. This follows from the rule all three of us asked for in round 3 ("only a version not yet in effect takes the empty bracket"); today is not a past day, so `<` in place of `<=` in the in-effect test would allow it without rewriting any past day. Narrow; state it or take it at the next touch.
- **N2. The retry (call 2): complete for every writer but the owner. Executed.** A10's answer for a notice depends only on decisions of the same utility, act, customer, bill and location, per meter (`collections_cover_blocks`); A4's on a direct successor; A3 and A6 on the notice's own decision, which never changes. The predicate matches that set. Every non-load notice and every decision of that set take the same advisory lock (-26's key leaves the meter out), so under READ COMMITTED the trigger sees every committed notice it must. The retry always succeeds on a later transaction (a notice's `sent_at` is never after its own transaction's start). -26's ported battery and races pass.
  - *The owner can still stamp a decision before a notice on record.* `stamp_log_created_at` lets a superuser supply `created_at`, and the retry compares with `now()`, not with the stamp. As the owner: a whole-location block inserted with `created_at` one hour ago, after a notice mailed 30 minutes ago under a meter's decision: admitted; that notice rechecked at its mailing: `REFUSED … [A10]`. A `tally_app` insert naming the same `created_at` is overwritten to `now()` (executed). Owner-only, so a note; comparing `c.sent_at >= NEW.created_at` (the stamp trigger runs first, by name) would make the rule hold for every writer.
  - *Loaded notices take no subject lock* (they skip N1a), so the retry can miss one in flight. Nothing reads a loaded notice as of its mailing, and r4 checks its step live, so nothing follows from it.
  - *The query has no utility conjunct on `communications`.* Under `tally_app` row security supplies it, so `communications_tenant_kind_idx (tenant_id, kind, sent_at)` can serve `sent_at >= now()`; adding `c.tenant_id = NEW.tenant_id` would make that explicit for every role. Predicted, not measured.
- **N3. Setting loads (call 3): closed. Executed.** In a2's load window: a row dated `infinity`, the clock + 2 s, and (as the owner) +30 days are each refused [N2c]; NULL is refused by the column; a row dated the clock is admitted; a change through `tenants.settings` in the window is stamped `now()`. After go-live R3-3a to R3-3e still hold. I found no other route to a future-dated row. Carried from round 3, predicted: `tenant_load_window_open` reads `now()`, so a transaction begun on or before the go-live day and held open still counts as inside the window; and the window is open through the go-live day itself. Both are -33's rule (R15).
- **N4. Loaded notices (call 4): closed, and it refuses no history that -26 alone would load. Executed.** In a2's load window: decision, loaded notice, its step (decision still live): admitted; then the successor. A step for a second loaded notice under the first decision, loaded after the successor (table by table): `REFUSED … is superseded [A4]`, and so is the same step citing no communication, which is -26's own behaviour before -34. So r4 restores -26's rule for these steps rather than adding one: collections history loads oldest first, each step before its decision's successor. AC-68 says "in order" for programs, approvals and late fees but does not name steps against decisions; one clause there would help the loader.
- **N5. The backfill (call 5): closed. Executed, as the owner.**

  ```
  before: P11 paid att 0 | P12 draft att 0 | P13 held att 0 | P14 sent att 1 | P15 overdue att 0 | P1F pending att 0   (each with sent_at)
  backfill returned 6
  after:  P11 paid att 1 rec 1 | P12 draft att 1 rec 1 | P13 held att 1 rec 1 | P14 sent att 1 rec 1 | P15 overdue att 1 rec 1 | P1F sent att 1 rec 1
  second call returned 0
  P11 sent again through the record: paid att 2 rec 2
  a void bill sent before -34 with zero attempts: backfill returned 1; void att 0 rec 1
  ```

  The projection under the owner does nothing unwanted: a pending bill carrying `sent_at` becomes sent (what the record now says); other statuses keep theirs; a void bill is left as it was, so its count stays below its record (the sealed-void rule, already R2-2c's). The triggers on `communications` are all ALWAYS again afterwards and the invariant passes. A pending bill with `sent_at` and an open delivery-blocking exception cannot exist to trip -05's gate inside the projection: -05 refuses both ways of making one (executed). One thing the refusals do not name: a draft or held bill that carries `sent_at` gets a loaded sending, though B1 says only an issued bill is sent. That is the old data's contradiction recorded as found; nothing is live.
- **N6. Equivalence accounts (call 6): right.** Both `dunning_events` and `communications` carry `FOREIGN KEY (invoice_id, tenant_id, customer_id) REFERENCES invoices` (catalogue), `dunning_events.invoice_id` is NOT NULL, and N1b requires the same bill, so the utility and customer always match. `enforce_communication`'s ELSIF refuses a decision on any kind but a disconnection notice whatever `is_load` is, and the backfill (the one insert with that guard off) names no decision, so the retry's `kind` filter cannot change an answer. The accounts live only in the plan's "As built"; a comment beside the mutation list would keep them with the mutations. Add MC (S1).
- **N7. Other tests and mutations.** The new checks do what their labels say (R4-1b to R4-1e, R4-2a, R4-3a/b, R4-4a, R4-5a to R4-5e, R4-7a, B3v; the renamed B3w to B3z are unique). Planted by hand: dropping the "no sending on record" exemption from the backfill's second refusal is caught at R4-5c (it names bill B34-I1); dropping it from the first refusal reaches only V5, because no fixture holds a bill with a sending on record and half an image pair. Minor.
- **N8. Locks.** r4 takes no new lock. A decision holds -26's subject lock and then only reads; a notice takes its version (share), the subject lock, the bill (share). CM20 and my three two-session schedules ran without a deadlock. No inversion against -26's or -33's orders.
- **N9. Residuals R1 to R17:** none blocking. R16 with S2's corrections; R17 accurate.

---

## Round 3's findings, one by one (r4 plan items)

| Item | State | Evidence |
|---|---|---|
| 1. Retirement can extend an end already set; an in-effect version takes the empty bracket | closed | R4-1a to R4-1e; probes 1b, 1i to 1m, 1t, 1v/1w; M111, M112. N1 for what the rule still allows |
| 2. The retry covers only a direct successor | closed | R4-2a, CM20; both directions and the non-covering shapes executed (S1), two sessions included; the untested direction is S1 |
| 3. A setting row loaded before go-live dated after it | closed | R4-3a/b; probes 3a to 3f; M115 |
| 4. A step citing a loaded notice never checked | closed | R4-4a; probes 4a to 4g; M116 |
| 5. The backfill doubles on a second call; zero attempts kept | closed | R4-5a to R4-5e; probe 5; M117 to M120 |
| 6. A mailing inside an open superseding decision's transaction | closed as a residual | R16, AC-66; reproduced for an eligible successor and a covering block; wording S2 |
| 7. Missing checks and mutations | closed, with S1 | B3v/M121, R4-7a/M122, labels renamed; three accounts right (N6) |
| 8. Header and brief | closed, with S2 | r4 paragraph, lock order, R15 to R17 present; one stale function comment |
| 9. Residuals | closed | none blocking |

## The brief's seven calls

1. **Retirement:** every path that moves an end later is closed; an in-effect version can still give up past days down to its start day (by retirement or by its one end date), which is the utility's statement and is floored by recorded sendings. One true retirement is refused: a version that starts today (N1).
2. **The retry's coverage:** it is every decision that can change a notice's A4 or A10 answer, for every writer but an owner supplying `created_at` (N2). The wider net retries nothing that cannot succeed on a later transaction; a notice stamped at the transaction's instant followed by a covering decision in that transaction always fails, which no legitimate writer needs (decide first, then notify, is admitted). No lock inversion.
3. **Setting loads:** no other route found (N3).
4. **Loaded notices:** refuses only what -26 already refuses for a step loaded after its decision's successor (N4).
5. **The backfill:** the projection does nothing unwanted (N5).
6. **Equivalence accounts:** right (N6).
7. **R16 and AC-66:** sufficient once the two inaccurate statements are corrected (S2).

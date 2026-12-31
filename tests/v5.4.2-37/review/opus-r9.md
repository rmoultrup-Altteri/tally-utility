# v5.4.2-37 r9: review by Opus

**Verdict: ready**, by the brief's rule that only the two 7.45 rows with their notes, and the new table's key and columns, can block. Nothing there is wrong. **S1 is a real regression from r8 and should be fixed before the mirror**; it is in a function, so it can also be fixed after. S2 is one word in each permanent note, which cannot be changed after.

The brief's md5 and all 37 in its two tables match. I read no r9 file of another reviewer.

## B: blocking

None. The two rows, read back against `tac7-45.txt` and Kyle's answers:

- **Small commercial, payment plan taken out: right.** (2)(D) offers a plan for "delinquent residential accounts", and (4)(C)'s plan is one "pursuant to paragraph (2)(D)". The note says so and leaves a plan's effect to the utility's own rule. Executed: the applied row lists only the bankruptcy as stopping a notice, and no plan in any of its three lists.
- **The worked dates: right.** Executed, in a calendar script using the table comment's definitions: due Monday January 25, 2027; delinquent January 26; the fifth working day is February 2; first cut-off February 3. January 25, 2027 is a Monday, and no holiday falls in the span.
- **"Delinquent the day after it is due"** agrees with (4)(A) and Kyle's answer 1.
- The residential terms are unchanged from r8.

## S: should fix

### S1. A customer with a bankruptcy on file can no longer be cut off at all until the court closes the case, even on a new notice (executed)

r9 makes a bankruptcy stay spend a notice, as a payment plan does. The test asks whether the enrollment stood at any time since the notice went out, so it also catches a stay that **began before the notice and is still open**. A bankruptcy enrollment stays open until the court's discharge or dismissal (Kyle's D8-2, and the `program_types` description), which can be years. Every notice sent in that time is spent when it is sent. The refusal says "a later cut-off needs a new notice", and no new notice mends it.

That contradicts what is already recorded: "disconnect permitted after window if assurance not furnished" (GBM `application/wu5-wu6-kyle-decisions-2026-07-10.md`, Family 10, 11 U.S.C. 366: 20 or 30 days). GBM `knowledge/09-credit-collections-disconnects.md` also says bills after the filing are new debts. Whether the stay still protects this debt is a judgement for the core, and the core can no longer act on it. It reaches every customer class: all nine Texas rows list `bankruptcy_stay` as stopping a notice, so every tariff under them must too.

| Case, notice sent 12 days ago | r8's function | r9 | with the fix below |
|---|---|---|---|
| Stay recorded 60 days ago, still open | accepted | **refused [R2p]** | accepted |
| Stay recorded since the notice went out | accepted (Fable r8, P8) | refused | refused |

**Fix (tried on my clone):** for a bankruptcy, count only a stay recorded after the notice went out. In the R2p query, add:

```
AND NOT (e.program_type = 'bankruptcy_automatic_stay' AND v.recorded_at <= n.sent_at)
```

Add the first row of the table to the battery, and say in the header that a stay already open when the notice went out is the core's. D2r12 still passes: its stay is recorded after the notice.

**Reproduce:** the battery's fixture up to D2r1, then `pg_temp.undone('x', concat_ws('; ', pg_temp.planned('bankruptcy_automatic_stay'), pg_temp.past('60 days'), pg_temp.stopped('["bankruptcy_stay"]')))`. It fails with [R2p].

### S2. Both permanent notes say the notice allows the cut-off "on the fifth day after mailing"; it is the fifth *working* day (by reading)

The terms say `working_days`, and "the notice's five" points back to "5 working days", so the note is not wrong in context. But this sentence was added to remove doubt about counting, and read alone it gives the wrong date: a notice mailed Wednesday January 27 would allow Monday February 1, where Kyle says February 3. **Fix:** "on the fifth working day after mailing", in both notes. The notes cannot be edited after the mirror.

## N: notes

- **N1. The comparison is now exact within a unit (executed).** Every due date from January 1 to December 1, 2027, with holidays, law counts 0 to 8 against tariff counts 0 to 10, both units, both starting points. Earliest day: 1,428 pairs, 449 pass. Medical window: 1,584 pairs, 494 pass. In neither does a looser tariff pass, and in neither is a tariff in the same unit refused though it is always at least as late. This closes Codex S1. Days of different units are still never ranked.
- **N2. The definitions agree with the code and the refusals.** R2g and R3f allow the cut-off on the last day of a notice's wait; the comparison's message says "the day after". `after_due` 0 in the Brenham, Brady and CPS examples means the day after the due date. The saved Brenham and CPS texts bear that out; I did not check Brady's.
- **N3. Three counts are still undefined in the comment (by reading):** `file_within` counted from `cutoff_date` (it runs backwards; 0 means until the gas is cut off, in the standard setup, CPS and the Pennsylvania fixture), `day_of_month` (Stinnett's 10 means *on* the 10th), and `good_for` days. The plan says every count is defined. A comment can be completed later.
- **N4. The evening allowance works at its edges (executed).** With a hold whose last day was the day before in UTC, a notice sent at 09:59 UTC is refused and one at 10:00 accepted. A hold that ended two days before does not spend a notice sent at 03:00 UTC.
- **N5. The other added holds (executed).** A deployment or a moratorium spends a notice only where the rule lists it. A deployment past its last day with no end recorded still spends one. A stay ended before the notice does not; one ended after it does. S1's fix would change that last case for a stay that began before the notice.
- **N6. A dispute listed as stopping a notice does not spend one (executed: accepted).** The header now leaves this to the core, which answers my r8 S2.
- **N7. The standard setup is now pinned** by battery F1a2 and terms-37 T4 (both pass).
- **N8. Nothing else changed.** The diff touches two function bodies (the comparison and the commit-time check), the minimum of `after_due` in both schemas, the two 7.45 rows, comments, and the two function hashes. The seed and both schemas are embedded verbatim, and the law file's sha256 is the one the patch names (executed).

## What was run

| Check | Result |
|---|---|
| Patch applied strictly to `rv37opus` and `rv37opusr` | clean |
| `battery-37-frozen-r9.sql` | all checks passed |
| `disconnect-37-frozen-r9.sh rv37opusr` | all legs pass |
| `terms-37.py` (live copy, identical to the frozen one) | 0 failures |
| Comparison against the 2027 calendar | as in N1 |
| 13 probes of R2p after the battery's fixture, rolled back | as in S1, N4 to N6 |

Not run: `mutations-37.py`, `ci.sh`, the ported batteries. The probes write plans and stays as the battery does, past the enrollment guards. Both clones are dropped. Probe files: `/private/tmp/claude-501/s/442918085372/scratchpad/opus-r9/` (`cal.sql`, `r2p.sql`, `stay.sql`, `stay8.sql`).

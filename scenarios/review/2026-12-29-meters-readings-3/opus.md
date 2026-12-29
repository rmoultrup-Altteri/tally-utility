# Review: "A reading's and a meter's life" (SCN-0199 – 0205), round 20 (narrow) — Opus

Scope: commit 94f027a: `scenarios/meters-and-readings.md`, `disputes.md` SCN-0172 (a), `gas-cost-zones-and-reads.md` SCN-0139 (a). Checked against `sql/tu.sql` (last definitions: `sync_meter_deployments` 841 – 936, the only definition; `populate_reading_location` 12901; `populate_reading_calculations` 36724; `enforce_read_exception_gate` 17205; `raise_consecutive_estimate_exception` 17334; the review matrix 55290 – 55315; `enforce_reading_dispute_status` 55431) and `application/a2-rules-for-the-core.md` §4.3 and §7.1. Read-only; nothing run.

**Verdict: ready.** No blocking finding. Every round-19 blocking finding from all three reviewers is fixed correctly. Three should-fix items remain, each one sentence: an unconsumed *released* reading has no move to *excluded*; *proceed with a warning* contradicts SCN-0201 (c) on who may approve; the correction-window line credits the corroboration test to a Kyle ruling, when it is the core's own reading and still open with him (OQ-1). Plus nits, mostly carried from round 19.

---

## 1. Round-19 findings: right, partial or missing

### Opus (round 19)

| # | Finding | Now |
|---|---|---|
| 1 | voided label does not pass the estimate cap | **Right** (line 25 parenthesis; SCN-0202 status, (e)). Verified below |
| 2 | invented correction-window rule | **Right**: removed from the table, the SCN-0203 rule, (c) and item 6; §4.3 pointed to. One attribution slip in line 38 (S3) |
| 3 | *disputed* vs database-set *replaced* | **Right**, by reading *replaced* instead: "a reading may read *replaced* while stored *disputed*" (line 47); SCN-0172 (a) re-worded to match |
| 4 | consumed replaced reading cannot be *excluded* | **Right** (line 46, item 3). But the unconsumed *released* case is impossible as built (S1) |
| 5 | the unreviewed-reads setting | **Right**: three values defined, Bluebonnet's named, kept as a utility's choice. The new *proceed* meaning clashes with SCN-0201 (c) (S2) |
| 6 | the readers and *excluded* | **Right** (line 51, item 5): only the previous-reading lookup is new; the streak rule stated |
| 7 | SCN-0203 (e) "misses" the window | **Missing**: line 140 unchanged (N1) |
| 8 | premise lookup | **Right** (line 36; SCN-0204 (a)) |
| 9 | SCN-0205 (d) marker | **Partial**: the condition is now defined, but (d) is still not marked proposed and the status line does not list it (N2) |
| 10 | `bills.md` SCN-0196 (b) "13.1 Mcf" as a reading | **Missing** (not touched; may be the money stream's file) (N3) |
| 11 | SCN-0204 (a): the second house's bill | **Missing** (N4) |

### Fable (round 19)

| # | Finding | Now |
|---|---|---|
| B1 | cap bypass | **Right** |
| B2 | correction-window rule | **Right** (S3 slip) |
| B3 | *void released* → *released* only by a correction run contradicts SCN-0003 | **Right**: the restriction dropped from SCN-0199's status, the table and item 3 |
| S1 | *replaced* stored contradicts the bills decision | **Right**: now read, as bills |
| S2 | consumed readings; voided never leaves *excluded* | **Right** (line 46) |
| S3 | disputed and replaced at once | **Right** |
| S4 | Bluebonnet's *skip* | **Right** (line 23, item 8) |
| S5 | *proceed with a warning* | **Right** in that it is defined and kept (not dropped, as Fable recommended; keeping it is the go-live rule's answer, a defensible choice). Conflict in S2 below |
| S6 | a disputed reading drops out of the readers | **Right** (line 25 today gap; line 51 and item 5 proposal) |
| N1 | cite 13280 beside -21 | **Missing** (N5) |
| N2 | migration cost: cycle counts, the *under review* index, the pointer | **Partial**: *replaced* and *under review* now listed; the index (7727) and the cycle's counts not (N5) |
| N3 | SCN-0200 (d) "approved again" | **Missing** (N6) |
| N4 | "usage averages behind the checks": the view is revoked from the application (21569) | **Missing** (N7) |
| N5 | lookup only when the caller leaves the start empty | **Missing** (N7) |
| N6 | SCN-0199 (d) cite SCN-0196 (b) | **Missing** (nit only) |
| r18-27 | DECISION-LOG entry for the "settled by rule" items | **Missing** (N8) |

### Codex (round 19)

| # | Finding | Now |
|---|---|---|
| 1 | cap bypass | **Right** |
| 2 | correction window | **Right** |
| 3 | consumed replaced reading | **Right** (S1 for *released*) |
| 4 | replacement chains | **Right**: "a chain counts"; "a voided replacement replaces nothing, and its original returns to review only by a person". One clause missing for a consumed original (N9) |
| 5 | disputed precedence | **Right** |
| 6 | setting meanings "with Ryan" | **Right** to settle by rule (see §3) |
| 7 | premise attribution | **Right** |
| 8 | deterministic facts | **Partial**: GP-26's estimate figure is now explicitly "not asserted here" (acceptable: the arithmetic is `gas-cost-zones-and-reads.md`'s); partial cycle billing defined (line 49, SCN-0205 (d)); but the proposed refusal of an exception on a reading released again after a void still has no scenario (S4) |
| 9 | *removed* → *inactive* → *active* bypass | **Right** (line 33, SCN-0203 (g), item 6) |

---

## 2. New claims about today's schema

All true:

- **Estimate count at entry vs the approval check** (line 25, SCN-0202 (e)). `raise_consecutive_estimate_exception` (AFTER INSERT, 17378 – 17380) counts the stored streak + other unvalidated waiting estimates (`p.id <> NEW.id`, not *excluded*, second status not *voided* / *replaced*, 17349 – 17355) + this one; GP-27: 2 + 0 + 1 = 3 ≥ 3, so the exception is raised at entry, before the label. The approval is refused by the open exception (17251 – 17259) and independently by the stored-streak check, which passes only with an over-cap exception resolved by override or field order (17291 – 17301). The second status plays no part in either.
- **"An estimate excluded after its first approval stays in the run of estimates"** (line 51): the stored counter moves once, at first validation (17263 – 17264, 17289 – 17306), and nothing decrements it on exclusion; `consecutive_estimate_state`'s comment says the same (16895 – 16896).
- **Premise lookup** (line 36): caller's value kept (12904 – 12906); removal / final read from the deployment closed that day, falling through if none (12912 – 12924); else the covering deployment (12929 – 12933); else the meter's premise (12938 – 12942).
- **"*removed* → *inactive* → *active*" under "a new record"** (line 33, SCN-0203 (g)): only the direct *removed* → *active* is refused (884 – 888); *removed* → *inactive* touches nothing (the close is only from *active*, 891); *inactive* → *active* opens a deployment dated the start date (908 – 921). With deployment no. 1 closed May 17 and the start date May 17, the half-open ranges do not overlap (12872 – 12876), so it is accepted. Mon May 17, 2027: correct.
- **Readers** (line 25): previous reading = latest earlier reading with second status *active*, any review status, and only when the caller leaves the start empty (36732 – 36743); usage averages = *active* and approved / released / locked (4826). A *disputed* reading is in neither: the new today-gap sentence is right.
- **Setting descriptions quoted** (line 23): match 4775 verbatim in substance.

One claim is not wrong but misattributed: line 38 (S3).

---

## 3. The design now: coherence

Coherent, with S1 and S2 below. In detail:

- ***replaced* and *under review* read; *disputed* and *voided* stored.** Consistent with the bills decision (2026-12-17) and with Ryan 2026-10-21. *Disputed* stays stored on its own built, two-way guard; *voided* is a final act. SCN-0172 (a) now has the core move the reading *disputed* → *active* at close, the built move, while it reads *replaced* from the re-read: one writer, no ordering question. SCN-0139 (a) matches.
- **Chains.** B replaces A, C replaces B: A still reads replaced (B is not voided), B reads replaced. Excluding B (not voiding it) leaves A replaced and the period with no billable reading until a further replacement: coherent (undo is by voiding).
- **Consumed replaced reading** stays *locked* / *void released*, never released again: consistent with SCN-0199 (d), SCN-0196 (b), SCN-0172 (a). Dropping the "only a correction run" restriction leaves SCN-0003's held-bill case working.
- **Unreviewed-reads setting.** *Skip* = the bill waits: settled by fail toward protection, rightly (an estimate where an actual reading is in hand has no fitting reason, counts toward the cap, and is weaker evidence). *Proceed with a warning* defined and kept as a utility choice under the go-live rule: right. But see S2.
- **Correction window left to §4.3.** Right; SCN-0203 (c)'s "no. 1, whenever the window reaches back before May 3" is what §4.3 gives. Edge case checked: a window starting inside the test gap (May 3 – 5) takes no. 2 as the candidate, bound May 5, and for a refund the spare's May 3 – 5 deployment at the same premise corroborates it (conditions 2, 3, 5): correct under R-37 (a), since the spare's readings were never M-5101's.
- **Ryan's or Kyle's?** Nothing new. The *skip* and *proceed* meanings are bookkeeping plus a utility setting; the window is the existing core rule. The only open Kyle item touched is OQ-1 (corroboration), already in his queue, and the file need only stop attributing it to him (S3).

---

## 4. Findings

### Blocking

None.

### Should-fix

**S1. An unconsumed *released* reading that is replaced or voided has no way to *excluded* (line 46; item 3; line 47 *voided*; item 5).**
- **What the file says.** "a reading *replaced* or *voided* … one no run has consumed is *excluded* in the same transaction"; *voided* is allowed "only before a run consumed it", "taking the reading to *excluded*".
- **The schema.** *released to billing* may move only to *locked* (55309 – 55310). The table keeps "the eight values and their moves as built" and adds only *released* → *pending review*, made only by an exception (line 46). So a released, not-yet-locked reading (SCN-0200 (e)'s timing: released Fri Apr 16, before the run computes) cannot be replaced-and-excluded or voided as the proposal says.
- **Fix.** Add one move: "*released* → *excluded*, made only by a replacement naming the reading or by its voiding (a **new move**)", or route it: "a replacement or a voiding of a *released* reading first returns it to *pending review* in the same transaction". Add it to the migration cost's "added" list beside *released* → *pending review*.

**S2. *Proceed with a warning* lets the run approve a reading, which SCN-0201 (c) and item 1 forbid (line 23, item 8 vs SCN-0201 (c), item 1).**
- Line 23 and item 8: the run "itself approves a clean unreviewed reading, recorded with a warning". SCN-0201 (c) Proposed: "only the setting's step (on) or a person (off) approves it"; item 1: the "approved automatically" flag is set only by the setting's step.
- At a utility with automatic approval off and *proceed* chosen (the only combination where *proceed* differs from *skip*: with automatic approval on, a clean reading never waits), the run is a third approver, and the proposal says neither whether its approval sets the flag nor where the warning is recorded.
- **Fix.** In SCN-0201 (c) and item 1: "only the setting's step (on), the run under *proceed with a warning*, or a person approves it"; say the run's approval is recorded as the run's (e.g. the flag, or naming the run) with the warning. One clause each.

**S3. Line 38 credits the corroboration test to Kyle's ruling; it is the core's own reading, and open with him.**
- Line 38: "for a refund it applies only when corroborated by another meter's removal at the premise, **since Kyle ruled that no operator input may shorten a refund**".
- §4.3: the reason for corroboration is the onboarding-date start (residual R6); "the corroboration test is an **engineering reading** put to Kyle in the OQ-1 brief … and it is unanswered". Kyle's "no operator input may shorten that window" is the reason for the deployment history guard (tu.sql 23746 – 23748), not for corroboration.
- **Fix.** "for a refund it applies only when corroborated by another meter's earlier deployment at the premise (the core's reading, OQ-1, open with Kyle); Kyle's ruling that no operator input may shorten a refund is why the deployment history is guarded." Also "another meter's removal": §4.3 needs the other meter's deployment, removed on or before the candidate's install and inside the window; "another meter's earlier deployment, removed into the window" is closer.

**S4. The proposed refusal of an exception on a reading released again after a void has no scenario (item 4; Codex round 19, 8, third part).**
- Today the exception guard refuses only *locked* / *void released* (17149 – 17152), so after SCN-0199 (d)'s void and the correction run's release, an exception is accepted. Item 4 proposes refusing it; nothing exercises it.
- **Fix.** Add SCN-0199 (f): "between the correction run's release and its lock, the core raises a tamper exception on the reading: **Today** accepted, the reading stuck at *released*; **Proposed** refused: a correction is a replacement." Or list it under "Not yet written".

### Nits

- **N1. SCN-0203 (e), line 140** (Opus 7, Fable B2 last part; carried): "anything that reads installations (a correction window, SCN-0145 (b)) misses its service from then on". Under §4.3 a window that no deployment overlaps has no bound and falls back to the months term, and one that reaches before May 17 takes no. 1. The window loses nothing; what is lost is the premise's installation history (SCN-0145 (b)). Drop "a correction window".
- **N2. SCN-0205 (d)** is still unmarked: today nothing moves a cycle to *billed* (line 40). Mark it "(proposed; today a person may set it, or nothing does)" and add it to the status line.
- **N3. `bills.md` SCN-0196 (b)**: "a replacement reading of 13.1 Mcf for Mar 15": 13.1 is usage, not an index; also, the re-read is taken Mar 17 and closes the period to Mar 15. If the file is the money stream's, leave a board note.
- **N4. SCN-0204 (a)**: which house's bill picks up the readings recorded at the first house (does the run gather by the meter's premise or the reading's)? One clause, or "Not yet written".
- **N5. Line 40 / line 51**: cite the cycle's never-deleted rule (13280) beside -21 for the meters; add the *under review* index (7727) and the cycle's stored counts to the meaning-changing list.
- **N6. SCN-0200 (d)**: "the reading is approved again": today it never left *approved*; and say who approves it (a person: it is not "clean" for the setting's step, having a resolved exception, unless the author means it is).
- **N7. Line 25**: "the usage averages behind the high and low checks": the materialised view is revoked from the application (21569) and no check reads it; say "the stored usage averages". And the previous-reading lookup runs only when the caller leaves the start empty (36732).
- **N8. DECISION-LOG**: the family now settles by rule: *replaced* / *under review* read, the setting's *skip* and *proceed* meanings (which change built column descriptions, 4775). The bills family logged its equivalent (2026-12-17); this one has no entry yet.
- **N9. Line 47, chains**: when a voided replacement's original was consumed (*void released*), it no longer reads replaced, so it may be released again by the run that replaces its voided bill. True by the rule as written; one clause saves a reader the deduction.
- **N10. SCN-0202 (e) Proposed**: the over-cap exception on the voided estimate "stays open" and can never be resolved "excluded" (only override or field order, 17113, 17130). Say what takes it out of the working queue: the field order the streak needs anyway resolves it, or the queue lists only exceptions on readings in play (the same test as *under review*).
- **N11. Line 48, meter row**: "under 'a new record' refused by any route" needs the status history to know a meter was once removed. Simpler and equivalent: "under 'a new record', *removed* is final".
- **N12. "Not yet written"** still lists "a cycle billed while one meter's bill waits (SCN-0200 (d))", which line 49 and SCN-0205 (d) now settle. Drop it.

---

## 5. Still blocking a C# test

Nothing in SCN-0199 – 0205, SCN-0172 (a) or SCN-0139 (a) as written. SCN-0202 (e) Today now matches the database; SCN-0172 (a) has one writer; SCN-0200 (d), (e) rest on a defined *skip*. S1 would block a test of replacing or voiding a released reading, but no scenario asserts one yet; S4 is a proposed refusal with no test.

## Verdict

**Ready.** All round-19 blocking findings fixed and every new schema claim checked true. Apply S1 – S4 (one sentence each) before the board note goes to the rates stream; none needs Ryan or Kyle.

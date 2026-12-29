# Review (Fable): "a reading's and a meter's life", SCN-0199 – 0205, round 19

Reviewed: `scenarios/meters-and-readings.md` at e63cc4c (192 lines), the re-worded sentences in `disputes.md` SCN-0172 (a), `gas-cost-zones-and-reads.md` SCN-0139 (a), `bills.md` SCN-0196 (b), the `cast.md` additions, against `sql/tu.sql` (65,384 lines, last definitions), `application/a2-rules-for-the-core.md` §4.3 and §7, `backbilling.md`, `cancel-rebill.md` SCN-0003, DECISION-LOG 2026-12-17. Read-only; nothing run against a database: every "built" verdict is from reading the guard's last definition.

**Verdict: not ready.** Three blocking findings, all new text from this round, all with small fixes. Round 18's five blocking findings are all fixed correctly. Of my 27 round-18 findings: 21 right, 5 partial (9, 10, 11, 13, 16), 1 missing (27).

One of the three blocking findings (B1) grew from my own round-18 finding 10, which was worded more strongly than the schema supports. I correct it below.

Dates and weekdays: all correct (Jan 1, 2027 Fri; Thu Apr 1; Thu Apr 15; Fri Apr 16; Mon Apr 19; Tue Apr 20; Mon Apr 26; Fri Apr 30; Sat May 1; Mon May 3; Wed May 5; Mon May 17; Mon Nov 15, 2027; `bills.md` Wed Mar 17; `disputes.md` Mon Mar 8). Arithmetic: 2,317.6 − 2,310.0 = 7.6; 1,210.8 − 1,204.0 = 6.8; 1,409.1 − 1,402.0 = 7.1: right.

---

## Part 1: round-18 findings

| # | Round-18 finding | Fix |
|---|---|---|
| 1 | a cycle's meters cannot be deleted (built) | **right** (line 40, SCN-0205 status and (e)). Nit N1 on the patch cited |
| 2 | readings after a premise edit go to the first house | **right** (SCN-0204 (a)) |
| 3 | a re-activated meter with no deployment still places readings at the house | **right** in substance (SCN-0203 (e)); its "a correction window misses its service" clause is now doubtful, see B2 |
| 4 | no entry as *reviewed with exception* | **right** (insert row) |
| 5 | the reading-level high check made `bills.md` SCN-0196 impossible | **right** (dropped; SCN-0200 uses "a reading lower than the last" and a tamper sign, both in the built rule list, 17091 – 17094; `cast.md` 153) |
| 6 | reactivation needs the start date moved | **right** (line 32; SCN-0203 (b), (c)) |
| 7 | a failed test is recorded today | **right** (SCN-0203 (d); `backbilling.md` named) |
| 8 | which disposition carries the reading to *excluded* | **right** (three dispositions named in the table and For the schema 2) |
| 9 | nothing stops a misread billed beside its re-read | **partial**: gap stated, line added; "and is *excluded*" cannot hold for a consumed reading (S2) |
| 10 | one built guard reads *voided* and *replaced* | **partial, and my wording misled**: three readers now named correctly, but the consequence drawn is wrong (B1) |
| 11 | migration cost understated | **partial**: most listed; still unlisted: the cycle's four stored counts, the index that reads *under review* (7727), the editable pointer on a billed reading (55381) (N2) |
| 12 | the rule applied unevenly | **right** as explained; but see S1 (the choice for *replaced* is the one the bills decision rejected) |
| 13 | edges of *replaced* and *under review* | **partial**: both edges defined; what a reading is while both disputed and replaced is not (S3) |
| 14 | earlier scenarios storing *replaced* | **right** (both re-worded; S3 touches the `disputes.md` sentence) |
| 15 | `bills.md` SCN-0196 (b) corrected a consumed reading in place | **right** |
| 16 | a deployment's start bounds a refund | **partial**: now asserted as settled with a new rule that contradicts the settled core rule and the scenario's own facts (B2) |
| 17 | SCN-0145's open question dropped | **right** (carried in SCN-0204's status, the table, For the schema 7) |
| 18 | SCN-0205: no cycle of its own; more is built | **right** (all four points) |
| 19 | the unreviewed-reads setting | **right** that it is stated; its *skip* is defined against the schema's own description (S4) |
| 20 | testability gaps | **right** (all seven); one residue (N3) |
| 21 – 26 | nits | **right** |
| 27 | no DECISION-LOG entry for "settled by rule (2026-12-29)" | **missing** (the newest 2026-12-29 entry is the franchise-fee one); now needed more, see S1 |

---

## Blocking

### B1. SCN-0202 (e) and line 25: marking an estimate *voided* does not get a third estimate billed
- **Where:** common section line 25 ("a person who marks a waiting estimate *voided* hides it from the cap while it can still be approved"); SCN-0202 (e), line 120 ("**Today** both accepted: … no over-cap exception is raised, and the approval goes through: a third estimate in a row is billed without the supervisor's step"); its status line 108; `cast.md` GP-27.
- **Evidence, two independent refusals:**
  1. The database raises the over-cap exception **when the estimate is entered** (after insert, 17378 – 17380), counting the stored streak plus *other* waiting estimates plus this one (17349 – 17363; the *voided* / *replaced* filter at 17353 is on the other readings, `p.id <> NEW.id`). GP-27 has two approved and billed, so the third gets its exception at entry (2 + 0 + 1 ≥ 3), before the operator touches it. Marking it *voided* afterwards changes nothing; the approval is refused for the open exception (17257 – 17265). `gas-cost-zones-and-reads.md` SCN-0142 (c) says the same.
  2. Separately, the approval gate itself refuses any estimate whose approval brings the stored streak to the cap unless that reading has an over-cap exception resolved by an override or a field order (17293 – 17301). It reads the stored streak, never the second status.
- **What the label really does today:** a waiting estimate marked *voided* or *replaced* is left out of the count when a *later* estimate is entered, so the early exception on that later one can be raised one estimate late. The cap still holds at approval. No money gap; a queue entry is late. My round-18 finding 10 said "hides it from the cap's exception while it can still be approved", which invited the stronger reading: the first half is true only for a later estimate, and the second half does not get past the cap.
- **Fix:** line 25: "…so a waiting estimate marked *voided* is not counted when the next estimate is entered, and that one's early exception may come late; the approval gate still refuses the estimate that reaches the cap." SCN-0202 (e): either drop it, or recast: GP-27 has **one** estimate billed and a second waiting; the operator marks the second *voided*; the third is entered with no exception (1 + 0 + 1 < 3); approving the second is accepted (streak 2); approving the third is **refused (built)** until an over-cap exception is raised and resolved. Update the status line, the Rule's CI-113 citation and GP-27's cast row. The other two readers' consequences (the previous-reading lookup, the usage averages) stand.

### B2. The correction-window sentence is a new rule that contradicts the settled core rule, and SCN-0203's own facts
- **Where:** proposed table, line 48 ("**The correction window** is read from the meter's first installation at the premise in a run of installations there with no other meter between; a re-set of the same meter at the same premise does not restart it"); SCN-0203 Rule, (c) line 138, (e) line 140; For the schema 6.
- **Internal contradiction:** in SCN-0203 (a) "a spare [is] set in its place" from May 3 to May 5. So there *is* another meter between M-5101's two installations, and by line 48's own condition the run is broken and the window would restart on May 5. (c) asserts the opposite ("still runs from Jun 1, 2024").
- **It is not the rule already settled.** The core's rule for the deployment bound (`a2-rules-for-the-core.md` §4.3, lines 270 – 284; `backbilling.md` line 308 ff.; from Kyle's R-37 (a) and (b)): among **the meter's** deployments that overlap the window and were on record before the fault, the one with the **earliest install date** is the bound; for a refund it counts only if another meter's deployment at the premise corroborates it. A case follows the meter "across every deployment and occupant" (a2-rules line 98). That rule has no "same premise" and no "no other meter between". It already gives the outcome the file wants: after a re-set, either the earlier deployment still overlaps the window and is the earliest (so the bound is Jun 1, 2024 and does not bind), or the fault is found so much later that the window opens after the re-set anyway. A re-set of the same meter never shortens the window under the built rule.
- **Is it faithful to Kyle's ruling?** The ruling quoted at 23738 – 23750 is narrower than the sentence: a later install date is a shorter refund, and no *operator input* may shorten it. It fits (e) well (an operator's same-day pull and re-activation is operator input). It does not say how several deployments of one meter are read; R-37 (b) and §4.3 do. Line 48 as written changes that reading (premise-bound, broken by a spare), which **would** be money, and Kyle's. Pointing at the existing rule instead is not a new money rule and needs no question to him.
- **Fix:** replace the sentence in line 48, the SCN-0203 Rule, (c), (e) and For the schema 6 with a pointer: "a correction window's bound is the earliest of the meter's deployments that overlap the window (`backbilling.md`, a2-rules §4.3; Kyle R-37 (a), (b)), so opening a new deployment on a re-set does not shorten it; nothing new is proposed here." In (c) give a checkable case or leave the window to `backbilling.md`. Also re-check (e)'s "anything that reads installations (a correction window, SCN-0145 (b)) misses its service from then on": under §4.3 a meter with no deployment overlapping the window has *no bound*, so the window is not shortened; what is lost is the premise's installation history (SCN-0145 (b)) and whether the unbilled days read as a gap in service (a2-rules §7.2). Say only what the rates stream confirms.

### B3. "*Void released* → *released* only by a correction run" contradicts `cancel-rebill.md` SCN-0003
- **Where:** SCN-0199 status line 61 and (d); proposed table line 46; For the schema 3. (Present in round 18; I did not raise it then.)
- **Evidence:** a bill held and never issued, then voided, releases its reading (`bills.md` SCN-0196 (b), SCN-0073 (e)), and "its replacement is an ordinary bill, not a correction: a correction may only replace a bill that was issued and then voided" (`cancel-rebill.md` SCN-0003, lines 61 – 62; built, v5.4.2-10). When the reading was right (a bill held for a wrong rate class, or held for high usage and the re-read confirms it), the ordinary bill must lock the *void released* reading again. Under the proposal nothing could.
- **Fix:** "*void released* → *released* only by the run that replaces the voided bill: a correction run when the bill had been issued, an ordinary run when it was held and never issued (SCN-0003)."

---

## Should-fix

### S1. Keeping *replaced* stored and database-maintained is the option the bills decision rejected: record the decision, or read it
- **Where:** line 42 ("A stored value may also stay where the database itself keeps it equal to its records… *replaced* is proposed so, because three built readers act on it").
- **Evidence:** DECISION-LOG 2026-12-17 (bills), *Not chosen*: "guarding the four labels against the positions (keeps a stored copy of a reading, the 'counter in disguise' dropped twice before)". The bills labels also had three built readers and an index; that decision changed the readers. The reason given here would have decided bills the other way.
- **And the readers barely need it:** under this proposal an unconsumed replaced reading is *excluded*, which the estimate count (17353) and the usage averages (4826, approved / released / locked only) already skip. Only a **consumed** replaced reading (still *locked* or *void released*) needs the test, in the previous-reading lookup and the averages; both can ask "no live reading names it" directly. *Disputed* is a weaker precedent than it looks: it is a person's act with an open record, guarded, not a value the database computes.
- **Whose call:** bookkeeping, so the rule can settle it either way, but it departs from a recorded decision, so it needs its own DECISION-LOG entry with the reason (round-18 finding 27, still missing). My recommendation: read it, as bills did; one fewer cross-row trigger and no precedence problem (S3). If it stays stored, Ryan should see the entry.

### S2. "A reading *replaced* or *voided* … is *excluded*" cannot hold for a reading a run consumed
- **Where:** table line 46; For the schema 3.
- A billed reading replaced by a dispute recheck or a correction (`disputes.md` SCN-0172 (a), `bills.md` SCN-0196 (b), SCN-0199 (d)'s parenthetical) is *locked*, then *void released*, and those move nowhere else (built, lines 17 – 18). **Fix:** "an unconsumed reading that is replaced or voided is *excluded*; a consumed one stays *locked* or *void released* and is never released again." Also say that *excluded* → *pending review* (built) is refused for a voided reading (SCN-0201 (b) asserts "never leaves *excluded*"; the table does not) and allowed for a once-replaced one whose replacement was itself voided (that is how a replacement is undone).

### S3. One field, two truths: a reading both disputed and replaced
- **Where:** table line 47 ("*replaced*: set and cleared by the database alone, **exactly while** a reading … names it"); `disputes.md` SCN-0172 (a) as re-worded ("the database marks it replaced … and the core moves it out of 'disputed'").
- In SCN-0172 the re-read is entered on Mar 8 while both disputes are open, so the reading is named by a live reading and still *disputed*: "exactly while" is false for those days. At the close, the built rule requires the closing transaction to move the reading out of *disputed* (55431 – 55507), but under the proposal the core may not write *replaced*. Who writes it?
- **Fix:** state the precedence (*disputed* while a dispute is open; otherwise *replaced* while named; otherwise *voided* or *active*) and that on the close the core writes *active* and the database turns it to *replaced* in the same transaction, or that the database does the whole move. A test of SCN-0172 (a) needs this. (Reading *replaced* instead, S1, removes the question.)

### S4. Bluebonnet's "skip" is not the schema's "skip"
- **Where:** line 23 ("*skip them*, the run going on with estimates") against line 53, SCN-0200 (d), (e) and `cast.md` 153 ("skipped by the run, their bills waiting for them").
- **Evidence:** the setting's description (4775): "skip_unreviewed lets billing proceed with estimates". The scenarios make the bill wait instead. Waiting is the better reading (an estimate when an actual read is in hand has no fitting reason in the built list, 3578, would count toward the cap, and where §7.45 binds needs "good reason": fail toward protection), but it is a redefinition and For the schema 8 redefines only *proceed with a warning*.
- **Fix:** add to For the schema 8: "*skip* means the account's bill waits for its reading; the run never estimates in place of a reading it holds unreviewed." Settled by rule; not a question for Kyle unless an estimate were wanted.

### S5. *Proceed with a warning*: pick one, and give the full reason
- **Where:** line 23; For the schema 8 ("redefine it as *skip* with a warning, or drop it … no utility loses a choice it can have").
- "Cannot bill an unreviewed reading as built" is not quite the whole case: a run could approve a clean unreviewed reading itself and bill it, which is what "posts anyway" would mean. The reason no choice is lost is the other setting: with automatic approval on, a clean reading never waits; a reading still unreviewed at the run is then either one with an open exception (never billable, CI-112, built) or a clean one at a utility that chose review by hand, which "post anyway" would contradict. **Fix:** say that, and choose **drop** (two values with one behaviour is not a choice; a warning is display). With that reasoning it is settled by rule, not Ryan's.

### S6. A disputed reading falls out of two of the three readers
- **Where:** line 25 lists the readers but not this consequence; migration cost line 51.
- **Evidence:** the previous-reading lookup takes only *active* readings (36740); the usage averages too (4826). A billed reading under an open dispute is neither, so the next month's reading, entered while the dispute is open, starts from the month before (two months' usage on one bill unless the caller supplies the start), and the disputed month leaves the averages. `disputes.md` does not cover it.
- **Fix:** name it as a today gap; the proposed readers should test "not replaced, not voided, not *excluded*" rather than "is *active*", so a disputed billed reading still counts. Also correct line 51's "each also skipping *excluded* readings": the estimate count and the averages already do; only the previous-reading lookup does not (line 25 has it right).

---

## Nits

- **N1.** Line 40, SCN-0205 Sources: "a cycle and its meters are never deleted (v5.4.2-21)". The cycle's meters are -21 (39361 – 39376); the cycle itself is in the earlier never-deleted list (13280). Cite both.
- **N2.** Migration cost (line 51): add the cycle's four stored counts (now read), the index on *under review* (7727), and the editable pointer on a billed reading (55381) if that is one of the two that go. Say which pointer is "the one" (the replacing reading names the replaced).
- **N3.** SCN-0200 (d): "In both, … the reading is approved again": today it never left *approved*; "again" is true only of the proposal. Say who approves it then (a person: it has a resolved exception, so it is not the setting's clean step).
- **N4.** Line 25: "the usage averages behind the high and low checks": the view is a rollup the application cannot read since v5.4.2-11 (21569 – 21578), and nothing in the schema ties it to a check. Say "the stored usage averages".
- **N5.** Line 25: the previous-reading lookup runs only when the caller leaves the start empty (36732). One clause.
- **N6.** SCN-0199 (d) parenthetical cites `cancel-rebill.md` SCN-0002 for a wrong reading replaced; `bills.md` SCN-0196 (b) is now the closer example.

---

## Part 2: new claims about today's schema, checked and correct

- Insert row: *locked* and *void released* refused for the application, a superuser's history load exempt (36930 – 36946); *reviewed with exception* impossible at entry (17249 – 17253 with 17145 – 17149).
- Previous-reading lookup on *active* only, not skipping *excluded* (36724 – 36759); estimate count leaves out *voided* and *replaced* among other waiting estimates (17353); usage averages on *active* and approved / released / locked (4826).
- The two settings, their defaults and three values (4612 – 4613, 4630, 4768, 4775); no guard reads either.
- The exception guard refuses a reading *locked* or *void released* only (17150 – 17152), so one released again after a void is accepted.
- Meter moves: reactivation dated the start date (911 – 923), overlap refused per meter (12872 – 12876), AC-1; *removed* → *active* opens nothing; "reuse the record" refuses a new meter naming another (857 – 859); removal read from the stored last read value (895; nothing else writes it).
- Reading premise: caller's value, else the deployment covering the date, else the meter's premise (12901 – 12945); AC-7.
- Deployment history guard and Kyle's ruling as quoted (23736 – 23750, 23787 – 23837).
- Read cycle: one per billing cycle and period (5615 – 5616), a meter once per cycle (5631 – 5632), the eight skip reasons, "other" with a note (11493 – 11498), no deletion (N1).
- Meter test history (22367; -12).
- Three pointers on a reading (3530 – 3531, 3574), a fourth on an exception (17081).

## Part 3: the design choices marked settled by rule

| Choice | Verdict |
|---|---|
| *replaced* stored, set and cleared by the database | bookkeeping, but departs from the bills decision: needs a DECISION-LOG entry; I recommend reading it (S1, S3) |
| *under review* read | right; consistent with the rule |
| a replaced or voided reading never billed | right; wording for consumed readings (S2) |
| *released* → *pending review*, made only by an exception | right; fail toward protection; a default "block the run" utility then has its run blocked by one late exception, which is that utility's stated setting |
| *proceed with a warning* | settled by rule with the fuller reason; choose "drop" (S5); *skip* needs its own line (S4) |
| the correction window "from the first installation at the premise in a run with no other meter between" | **not** settled by rule as written: a new money rule, different from R-37 (b) and a2-rules §4.3, and contradicted by SCN-0203 (a). Point to the existing rule; then nothing is Kyle's (B2) |

None is a utility's own policy needing a new setting. Nothing new for Kyle if B2 is fixed by pointing at the existing rule.

## Part 5: still blocking a C# test

- SCN-0202 (e): asserts an outcome the database refuses (B1).
- SCN-0203 (c), (e): the window assertion has no checkable value and contradicts (a) (B2).
- SCN-0199 (d) with a held, never-issued bill: no run may re-lock the reading (B3).
- `disputes.md` SCN-0172 (a): the reading's second status between the re-read and the close, and who writes it at the close (S3).
- SCN-0200 (d), (e) "BB-45's bill waits": testable only once *skip* is defined as waiting (S4).

# Review (Fable): "a reading's and a meter's life", SCN-0199 – 0205, round 20 (narrow)

Reviewed: `scenarios/meters-and-readings.md` at 94f027a (193 lines), the re-worded `disputes.md` SCN-0172 (a) and `gas-cost-zones-and-reads.md` SCN-0139 (a), `cast.md` (line 153, GP-27), against `sql/tu.sql` (65,384 lines, last definitions), `application/a2-rules-for-the-core.md` §4.3, and the three round-19 reports. Read-only; nothing run against a database: every "built" verdict is from reading the guard's last definition.

**Verdict: ready**, on condition that the four one-clause should-fixes (S1 – S4) are applied. No blocking finding. Every round-19 blocking finding (all three reports) is fixed correctly, every claim the commit adds about today's schema is true, and no scenario's Then asserts an outcome the database refuses. S1 – S4 are holes in the proposed table at its edges, not in any scenario; none needs another review round, and nothing is new for Kyle. One item should be put in front of Ryan as a record, not as a question (S5: the DECISION-LOG entry).

---

## Part 1: round-19 findings, all three reports

### Fable (round 19)

| # | Finding | Fix |
|---|---|---|
| B1 | marking an estimate *voided* does not get a third estimate billed | **right** (line 25; SCN-0202 status, (e)). (e) is now a built refusal and says exactly what the label changes |
| B2 | the invented correction-window rule | **right**: removed everywhere (line 38, table, SCN-0203 Rule, (c), For the schema 6); the core's rule pointed to. Two wording residues: N1, N2 |
| B3 | "*void released* → *released* only by a correction run" against `cancel-rebill.md` SCN-0003 | **right**: the proposal is withdrawn (table, SCN-0199 status, For the schema 3); the built move stands |
| S1 | *replaced* stored and database-kept was the option the bills decision rejected | **right** as to design (*replaced* is read; line 42 names the bills decision's "not chosen"). The DECISION-LOG entry is **still missing** (S5) |
| S2 | "is *excluded*" cannot hold for a consumed reading | **partial**: consumed readings right (line 46, For the schema 3). Two edges left: a *released* reading not yet locked (S1 below), and *excluded* → *pending review* while still replaced (S2 below) |
| S3 | a reading both disputed and replaced | **right**: with *replaced* read there is one writer; "may read *replaced* while stored *disputed*" (line 47); `disputes.md` SCN-0172 (a) says the core writes *active* at the close |
| S4 | Bluebonnet's "skip" is not the schema's | **right** (line 23, For the schema 8) |
| S5 | *proceed with a warning*: pick one, give the reason | **right**, by the other choice (kept and defined, as Opus proposed). Coherent; one clash with SCN-0201 (c) (S3 below) |
| S6 | a disputed reading falls out of two readers | **right** (lines 25, 51; For the schema 5) |
| N1 | the cycle itself is not -21's | **missing** (line 40, SCN-0205 Sources) |
| N2 | migration cost: cycle counts, the index on *under review*, the editable pointer | **missing** |
| N3 | SCN-0200 (d) "approved again"; who approves | **missing** (N4 below) |
| N4, N5 | "behind the high and low checks"; the lookup runs only when the start is left empty | **missing** |
| N6 | SCN-0199 (d) cites SCN-0002, `bills.md` SCN-0196 (b) is closer | **missing** |

### Opus (round 19)

| # | Finding | Fix |
|---|---|---|
| 1 | the cap is not bypassed | **right** |
| 2 | the correction-window rule | **right** (its own suggested "(c): the passed test of May 5 bounds a later window" was not taken; the pointer is enough) |
| 3 | *replaced* collides with *disputed* | **right** (removed by reading *replaced*) |
| 4 | consumed readings; who moves an already-approved one | **partial**: as my S2 (S1 below) |
| 5 | the unreviewed-reads setting | **right**: three values defined, all kept, Bluebonnet's named |
| 6 | "also skipping *excluded*" overstated; the excluded-after-approval estimate | **right** (line 51: "stays in the run of estimates, as built"; true, 16895 – 16896) |
| 7 | SCN-0203 (e) "misses its service" | **missing** (N2 below) |
| 8 | premise lookup | **right** (line 36) |
| 9 | SCN-0205 (d) unmarked | **missing**: (d)'s *billed* is proposed (line 40: nothing moves a cycle to *billed* today) and still carries no marker (N5) |
| 10 | `bills.md` SCN-0196 (b): 13.1 is usage, not an index | **missing** (not in this commit; nit stands) |
| 11 | SCN-0204 (a): the second house's bill | **missing** (nit stands) |

### Codex (round 19)

| # | Finding | Fix |
|---|---|---|
| 1 | the cap | **right** |
| 2 | the correction window | **right** |
| 3 | blanket exclusion against consumed readings | **right** for consumed; "the required path for already released ones" **missing** (S1 below) |
| 4 | replacement chains | **partial**: a chain counts, and a voided replacement replaces nothing; one chain case still breaks (S4 below) |
| 5 | the *disputed* precedent and precedence | **right** |
| 6 | the setting "is Ryan's" | **right** as settled by rule (Part 3); record it (S5) |
| 7 | premise attribution | **right** (line 36; SCN-0204 (a) "entered … without a premise of its own") |
| 8 | GP-26's estimate; partial cycle billing; an exception on a re-released reading | **partial**: the estimate is now expressly not asserted (fine); partial billing defined (table, SCN-0205 (d)); the re-released exception still has no scenario, only the table's rule (nit) |
| 9 | the indirect redeployment bypass | **right** (line 33; SCN-0203 (g)) |

---

## Part 2: the commit's claims about today's schema

All true.

- **The estimate count at entry against the approval check.** At entry (after insert, 17334 – 17380) the database adds the meter's stored run, the *other* waiting estimates (leaving out *excluded*, *voided*, *replaced*: 17353, `p.id <> NEW.id`) and this one, and opens the over-cap exception at the cap. GP-27: 2 + 0 + 1 ≥ 3, raised at entry. The approval is refused twice over: for the open exception (the billable-step check in the gate), and because the stored run plus one reaches the cap with no over-cap exception resolved by an override or a field order (17293 – 17301). Neither reads the second status. Line 25's parenthesis and SCN-0202 (e) are exact. "An estimate excluded after its first approval stays in the run" (line 51): true, the run is the set of validated estimates (16895 – 16896).
- **The reading premise lookup** (12901 – 12946): supplied premise kept; a removal or final reading first takes the deployment closed that day; then the deployment covering the date (half-open); then the meter's premise. Line 36 and SCN-0204 (a) match. SCN-0203 (e): deployment no. 1 is closed May 17, so a reading of May 17 or later is covered by none and takes the meter's premise: true.
- ***Removed* → *inactive* → *active* under "a new record"** (878 – 925): the refusal tests only *removed* → *active* directly (884 – 888); the re-opening branch fires from *inactive*, *testing* or *failed* (909), dated the start date. With the start date moved to May 17 the two deployments do not overlap (half-open ranges, 12872 – 12876). SCN-0203 (g) Today is right.
- **The readers** at 36741 (latest earlier reading marked *active*, only when the caller leaves the start or its date empty) and 4826 (*active* and approved / released / locked). So a billed reading under an open dispute drops out of both, and a *voided* or *replaced* label on a billed reading takes it out of the next reading's start (SCN-0202 (a), (b)): true.
- **The setting's descriptions** as quoted in line 23 (4775): true.
- *Released to billing* may move only to *locked* (55296 – 55316): true, and it is the basis of S1.

---

## Part 3: the design now

Coherent in the main: *replaced* and *under review* read, *disputed* and *voided* stored, one writer per stored value, consumed readings never re-labelled, the three readers asking "not replaced, not *voided*, not *excluded*". SCN-0172 (a) and SCN-0139 (a) agree with it. SCN-0199 – 0205 all hold under it. Four edges are open:

### S1 (should-fix). A *released* reading that is voided or replaced has no move to *excluded*
- **Where:** table line 46 ("one no run has consumed is *excluded* in the same transaction"); SCN-0201 (b) Proposed ("allowed only before a run consumed the reading, moves it to *excluded*"); migration cost line 51 (lists only *released* → *pending review* as added).
- **Evidence:** a *released* reading may move only to *locked* (55309 – 55310), and the table keeps "the moves as built" plus one new move, *released* → *pending review*, "made only so" (by an exception). A reading released and not yet locked is unconsumed, so the rule requires a move the table does not have. (Opus 4 and Codex 3 asked for this.)
- **Fix:** add "*released* → *excluded* a second new move, made only by a voiding or a replacement", and list it in the migration cost and For the schema 3. Bookkeeping; settled by rule.

### S2 (should-fix). A reading still read as *replaced* can be put back into review
- **Where:** table line 46 – 47: "a voided one never leaves *excluded*"; a replaced one is refused only *approved*, *released* and *locked*.
- **Problem:** *excluded* → *pending review* stays open to a reading a live reading still names. It can never be approved, so it sits in *pending review* for good; at a utility whose setting is *block the run* it blocks every run.
- **Fix:** "*excluded* → *pending review* is refused while the reading reads *replaced*" (it opens again when the replacement is voided, which line 47 already describes).

### S3 (should-fix). *Proceed with a warning* against "only the setting's step or a person approves"
- **Where:** line 23 and For the schema 8 (the run itself approves a clean unreviewed reading) against SCN-0201 (c) Proposed ("only the setting's step (on) or a person (off) approves it") and table line 46 ("the setting's automatic approval the only step that sets the 'approved automatically' flag").
- **Problem:** the run is now a third approver, exactly at a utility like Pecan Flat (automatic approval off). The two sentences contradict unless qualified, and nothing says how the run's approval is marked or where "recorded with a warning" is recorded.
- **Fix:** SCN-0201 (c): "…or the run, where the utility chose *proceed with a warning* (Pecan Flat did not: its setting is *block the run*, the default)". Table: say whether the run's approval sets the "approved automatically" flag or its own mark, and that the warning is on the run. Also say whether "clean unreviewed" covers a reading whose exceptions are all resolved but which no one approved (I would say no: a person approves it; see N4).

### S4 (should-fix). A chain with a voided link in the middle
- **Where:** table line 47 ("a chain counts … a voided replacement replaces nothing").
- **Problem:** A is replaced by B, B by C. B is unconsumed, so *excluded*, and nothing refuses voiding it afterwards. Then A is named only by a voided reading and stops reading as replaced, while C, the live correction, names B, not A: A can return to review and be billed beside C.
- **Fix:** "a reading that reads *replaced* is not voided (it is already out of billing)". One clause; it also keeps "a voided replacement replaces nothing" true only for the end of a chain, which is the case it was written for.

### S5 (should-fix, record). No DECISION-LOG entry for "settled by rule (2026-12-29)"
- Third round running (round 18 finding 27; round 19 S1). The newest 2026-12-29 entry is the franchise-fee one. The file now settles by rule: *replaced* and *under review* read; *voided* final and only before billing; entry only as *pending review*; *released* → *pending review*; the unreviewed-reads setting's three meanings, two of which **change the schema's own description** of a utility setting (*skip* from "proceeds with estimates" to "the bill waits"). Ryan's rule is that a settled choice and its why are recorded; earlier settled-by-rule items have entries (2026-12-22, AC-66). Write it at wrap-up with the reason for each, and the two re-described values named plainly, since a utility chooses among them before go-live.

### Whose call

| Choice | Verdict |
|---|---|
| *replaced*, *under review* read; *disputed*, *voided* stored | settled by rule (Ryan 2026-10-21; bills 2026-12-17). Not Ryan's again |
| a chain counts; a voided replacement replaces nothing; a consumed replaced reading stays where it is | bookkeeping; settled by rule, with S1, S2, S4 |
| *skip* = the bill waits | settled by fail toward protection: the bill is the same, later; an estimate when a reading is in hand would cost the customer and count toward the cap. No money ends up elsewhere, no law question. Not Kyle's; Ryan sees it in the log (S5) |
| *proceed with a warning* = the run approves clean readings | a utility's own policy as a setting, stated before go-live; no choice lost. Settled by rule, with S3 |
| the correction window | left to the core's rule; nothing new. The corroboration test is already with Kyle as an unanswered question (a2-rules §4.3 Source); this family adds nothing to it (N1) |

Nothing here is newly Kyle's. Nothing needs Ryan's decision; S5 is a record he should see.

---

## Part 4: still blocking a C# test

Nothing blocks. Each Then in SCN-0199 – 0205 is a state, a refusal or a record that today's guards or the proposed table decide. Three things a test writer will ask, none blocking:

- **The database's own date.** A meter leaving service closes its deployment on "the meter's removal date or today" (895), and today is the database's clock, which a C# test's controlled clock does not move. SCN-0203 (a), (d), (e), (g) and SCN-0204 (b) should say the removal date is supplied (May 3, May 17, Apr 19).
- SCN-0200 (d): who approves the reading after the exception is resolved (N4).
- The proposed rules with no scenario: an exception on a reading released again after a void (refused); a voided replacement and its original's return; S1's and S2's cases. The table is enough to write them from once S1 – S4 are in; "Not yet written" could list them.

---

## Nits

- **N1.** Line 38: "for a refund it applies only when corroborated …, **since Kyle ruled** that no operator input may shorten a refund". Kyle's ruling is the reason for the history guard (23748 – 23750); the corroboration test is the core's engineering reading, put to Kyle and unanswered (a2-rules §4.3, Source). Say "(the core's reading, put to Kyle and unanswered)". Also "another meter's removal at the premise" is short for five conditions; "as §4.3 states them" covers it.
- **N2.** SCN-0203 (e), line 140: "anything that reads installations (a correction window, SCN-0145 (b)) misses its service from then on". Under §4.3 a window that no deployment overlaps has no deployment bound, so it is not shortened. Keep "the premise's installation history (SCN-0145 (b))" and drop "a correction window", or say "a correction window finds no deployment to bound it".
- **N3.** Table line 46: "*excluded* only with a reason, by a person or by an exception's resolution" leaves out the two other ways the same row sends a reading there (a voiding, a replacement). Add them; the reason is the voiding's or the replacement's.
- **N4.** SCN-0200 (d): "In both, … the reading is approved again": today it never left *approved*. Under the proposal say who approves it (a person: it has a resolved exception, so it is not a clean reading for the setting's step or for the run under S3).
- **N5.** SCN-0205 (d): mark *billed* "(proposed; today nothing moves it)", as (a) is marked.
- **N6.** "Not yet written", line 193: "a reading voided after it was approved but before release" is SCN-0201 (b) (the duplicate is *approved* when voided); the missing case is "after release, before the run" (S1). "A cycle billed while one meter's bill waits" is now settled in the table and SCN-0205 (d); drop it or keep it as a scenario to write.
- **N7.** Two readings naming the same reading as the one they replace: nothing in the proposal refuses it, and both could go to billing. One clause ("at most one reading not *voided* names a given reading"), or leave it to the rates patch and say so.
- **N8.** Carried, unfixed, from round 19: Fable N1 (cite the cycle's own never-deleted guard beside -21), N2 (migration cost: the cycle's four stored counts, the index on *under review*, the editable pointer on a billed reading), N4 ("the stored usage averages"; the application cannot read them and no check is tied to them), N5 (the previous-reading lookup runs only when the start is left empty), N6 (SCN-0199 (d): cite `bills.md` SCN-0196 (b)); Opus 10 (`bills.md` SCN-0196 (b): 13.1 is usage) and 11 (SCN-0204 (a): the second house's bill).

Dates and weekdays: unchanged from round 19 and correct; SCN-0203 (g)'s May 17, 2027 is a Monday.

# Review: "A reading's and a meter's life" (SCN-0199 – 0205), round 19 — Opus

Scope: `scenarios/meters-and-readings.md` as of e63cc4c, plus the re-worded `disputes.md` SCN-0172 (a), `gas-cost-zones-and-reads.md` SCN-0139 (a), `bills.md` SCN-0196 (b), and the `cast.md` additions. I checked each claim against `sql/tu.sql`, using the last definition of each function. I also read `application/a2-rules-for-the-core.md` §4 for the correction window.

## 1. My round-18 findings: fixed or not

| # | Round-18 finding | Now |
|---|---|---|
| 1 | a cycle's meters can't be deleted | **Right** (line 40, SCN-0205 (e), item 9) |
| 2 | readings after a premise edit go to the first house | **Right** (line 153). The billing effect is still unstated (nit 11) |
| 3 | reactivation needs the start date moved (AC-1) | **Right** (line 32, SCN-0203 (b)/(c)) |
| 4 | earlier scenarios rely on a stored *replaced* | **Partial**: both re-worded, but SCN-0172 (a) now raises a conflict between *disputed* and *replaced* (finding 3) |
| 5 | three built readers act on the second status | **Right** as a design change (*replaced* kept stored, the database keeping it equal to its pointer). But the cap claim built on it is wrong (finding 1) |
| 6 | the misread isn't carried out of billing | **Right** (table line 46, items 2 – 3) |
| 7 | inserting *reviewed with exception* | **Right** (line 11) |
| 8 | *released* → *pending review* is a new move | **Right** (line 46, item 4) |
| 9 | the unreviewed-reads setting | **Partial** (finding 5) |
| 10 | *voided* and *replaced* not tied to the review status | **Right** in principle, but it doesn't fit a consumed reading (finding 4) |
| 11 | the rule applied unevenly | **Right** (line 42) |
| 12 | the stored last read value | **Right** (lines 148, 154) |
| 13 | SCN-0145's Open | **Right** (lines 145, 186) |
| 14 | the reading-level high check against SCN-0196 | **Right**: the check is dropped and SCN-0196 (b) uses a replacement (one nit, 10) |
| 15 | SCN-0203 harm wording | **Right**. The new correction-window text is wrong (finding 2) |
| 16 | "either" in the meter row | **Right** |
| 17 | "service off" skip reason | **Right** |
| 18 – 25 | nits | **All fixed**: correction-run note, history load, the 2027 year, the pointer pairs, the approval freeze, the auto-approved flag, the re-read timing, reuse-the-record insert |

## 2. Findings

### Blocking

**1. The estimate cap is not bypassed by marking a waiting estimate *voided*. The common section (line 25) and SCN-0202 (e) (lines 111, 120) are wrong.**
- **What the file says.** Line 25: "a person who marks a waiting estimate *voided* hides it from the cap while it can still be approved". SCN-0202 (e) Today: "no over-cap exception is raised, and the approval goes through: a third estimate in a row is billed without the supervisor's step".
- **What the database does.** Two guards stand in the way:
  - The over-cap exception is raised **at insert**. `raise_consecutive_estimate_exception` (tu.sql 17334 – 17373, AFTER INSERT trigger at 17379) adds the stored streak (2) to the other waiting estimates (0) and this one. That reaches 3, which meets the cap of 3, so the exception is raised on GP-27's third estimate when it is entered. At that moment it is not yet *voided*. The `status NOT IN ('voided','replaced')` filter (17353) applies only to the *other* waiting estimates (`p.id <> NEW.id`). Marking the reading *voided* afterwards leaves its own exception open.
  - **Approval is gated by the stored streak in any case.** `enforce_read_exception_gate` (17286 – 17301) refuses the approval of an estimate once the stored streak plus one reaches the cap, unless an over-cap exception on that reading was resolved by an override or a field order. The second status plays no part.
- **What the label really does.** A *voided* label only delays the *advance* exception on a *later* estimate's insert. Nothing over the cap can be approved. `cast.md` line 147 says the same: "the third estimate in a row raises an exception and is approved only after a supervisor resolves it".
- **Fix.**
  - SCN-0202 (e) Today: "voiding is accepted, but the over-cap exception was raised when the estimate was entered and stays open, so the approval is refused (built). Even with the exception resolved, the gate refuses an approval past the cap unless the resolution was an override or a field order."
  - Drop the cap clause from line 25, or narrow it: "a waiting estimate marked *voided* is left out when a later estimate is checked against the cap, so the early warning is late; the cap is still enforced at approval."
  - (e) may no longer belong under "Gap". Keep it as a built refusal, or drop it.

**2. SCN-0203 (c) and the proposed correction-window rule (line 48, item 6): the rule contradicts the scenario's own facts and the core's existing rule, and it is a money question that is already with Kyle.**
- **It contradicts the scenario's facts.** The rule: "read from the meter's first installation at the premise in a run of installations there with no other meter between". SCN-0203 (a) sets a spare in M-5101's place from May 3 to May 5. That is another meter between deployment no. 1 and no. 2. By the file's own rule, (c)'s window restarts on May 5. Yet (c) says it "still runs from Jun 1, 2024".
- **It contradicts the core's written rule.** `a2-rules-for-the-core.md` §4.3 already settles how a deployment bounds the window:
  - the bound is the meter's **earliest** deployment that overlaps the window, at any premise;
  - for a **refund**, that bound counts only if corroborated by **another** meter's earlier deployment at the same premise (§4.3 conditions 1 – 5).
  - So a re-set of the same meter can never shorten a refund window: a later deployment never displaces an earlier overlapping one, and a same-meter re-set has no predecessor to corroborate it. The protection the file wants is already in the core's rule, in a different form.
- **The window doesn't start where (c) says.** In (c) the window cannot run from Jun 1, 2024 in any case:
  - the months term (anchor − 6 months in Texas) is the ceiling (§4.1);
  - the **passed test of May 5** is the governing prior test (§4.2), so a fault found later starts its window no earlier than May 5.
- **Why it can't be "settled by rule".** The corroboration reading is the open question OQ-1, put to Kyle and unanswered (a2-rules line 285). Where a refund window starts is where money ends up, so it is Kyle's.
- **Fix.**
  - Drop the proposed rule from the table's "Read, not stored" column and from item 6.
  - Write instead: "The correction window is the core's (`a2-rules-for-the-core.md` §4). A re-set adds a later deployment and never moves the earliest, so it cannot shorten a refund window."
  - (c) Then: "deployment no. 2 opens from May 5; deployment no. 1 keeps Jun 1, 2024. For a fault found later, the passed test of May 5 is the last test, and the window starts no earlier than it."
  - Drop "Kyle's ruling: no operator input may shorten" as a *source for a new rule*. It is the reason behind §4.3, not a separate rule.

### Should-fix

**3. A database-set *replaced* collides with *disputed* (table line 47, item 5; `disputes.md` SCN-0172 (a)).**
- **The conflict.** The second status is one value. -25 refuses moving a reading out of *disputed* while an open dispute names it (`enforce_reading_dispute_status`, tu.sql 55463 – 55467). A rule of "*replaced*, set by the database exactly while a live reading names it" would be refused, or would have to wait, whenever a replacement is entered while a dispute is still open.
- **SCN-0172 (a).** It now says "the database marks it replaced … and the core moves it out of disputed". That is two writers on one field in one transaction, with no stated order.
- **The reverse case.** A dispute opened on a reading already *replaced* would need *disputed*, but the database holds it at *replaced*.
- **Fix:** state the precedence in the table and item 5. For example: "*disputed* wins while an open dispute names the reading. When its last dispute closes, the database sets *replaced* if a live reading names it, otherwise the core sets *active*." Then re-word SCN-0172 (a) to match.

**4. "A reading *replaced* or *voided* … is *excluded*" can't hold for a reading a run has consumed, and nobody is named to move an already-approved one (table line 46; item 3).**
- **Consumed readings.** A *void released* reading may move only to *released to billing* (tu.sql 55312 – 55313). The SCN-0002, SCN-0172 and SCN-0196 (b) misreads are all *void released* and replaced, so "is *excluded*" is impossible for them. They stay *void released*, never released again.
- **Readings not yet consumed.** When a replacement names a reading that is already *approved* or *released*, the rule doesn't say who moves it to *excluded*: the database, when it sets *replaced*, or the core, before it may enter the replacement.
- **Fix:** "a reading *replaced* or *voided* never enters *approved*, *released* or *locked*. If no run has consumed it, it moves to *excluded* in the same transaction (by the database, with *replaced*). If one has, it stays *void released*."

**5. The unreviewed-reads setting: "*proceed with a warning* cannot bill an unreviewed reading as built" is not right, and item 8 rests on it (line 23; item 8).**
- **Why the claim fails.** A run locks only *released* readings, true. But nothing stops the core, in the run, from moving a *pending review* reading with no open exception through *approved* → *released* → *locked*. The matrix allows each step, and the gate checks only for open exceptions. So "posts anyway" has a buildable meaning: the run approves unreviewed **clean** readings, with a warning. That differs from automatic approval exactly where a utility turned automatic approval off, as at Pecan Flat. A reading with an open exception can never be billed this way.
- **Item 8 is not settled by built behaviour.** Dropping the value removes a utility's choice. Keeping it is "a utility's own policy becomes a setting" (the go-live rule).
- **Bluebonnet's chosen value is not one of the three as described.** Its setting is "skipped by the run, their bills waiting" (line 53, `cast.md`). The built description of *skip_unreviewed* is "lets billing proceed with estimates" (tu.sql 4775).
- **Fix.**
  - Define the three values: block the run; skip the reading and either estimate or hold the bill (say which); approve clean readings in the run, recorded and warned, never past an open exception.
  - Name Bluebonnet's value. If "the bill waits" is the meaning, say the description changes with it.
  - Item 8: settle by the go-live rule. Mark it for Ryan only if the proposal is to drop the third value.

**6. "Each also skipping *excluded* readings" overstates the change, and misses a built rule that runs the other way (line 51; item 5).**
- **Already built.** The usage averages already count only *approved*, *released* or *locked* readings (tu.sql 4826). The waiting-estimate count already skips *excluded* (17353). Only the previous-reading lookup (36741) needs the change.
- **The built rule the other way.** An estimate excluded **after** its first validation stays in the streak by design (`consecutive_estimate_state`, comment at 16895 – 16896: "a read excluded after validation stays counted").
- **The consequence.** Under the proposal, voiding an approved duplicate estimate takes it to *excluded*, so it stays counted. A duplicate estimate would count twice toward the cap, which errs toward protection.
- **Fix:** narrow the clause to the previous-reading lookup. Add one sentence on the streak: either "an estimate voided after approval stays counted, as built" or "a *voided* estimate leaves the streak", whichever the author intends. This is bookkeeping, settled by rule.

### Nits

7. **SCN-0203 (e), line 140.** "anything that reads installations (a correction window) misses its service". Under §4.3, a finding with no deployment overlapping its window gets no deployment bound, so the window falls back to the months term. Say that. "Misses" reads as if a refund were lost.
8. **Common line 36.** "A reading's premise is taken from the deployment covering its date". Add: "unless the application supplies one (it passes through untouched, 12904 – 12906); a removal or final read prefers the deployment closed that day (12911 – 12922)."
9. **SCN-0205 (d).** "billed, by the run that billed it, which names the cycle" has no marker. Today nothing moves a cycle to *billed* (line 40). Mark it "(proposed)", as (a) is.
10. **`bills.md` SCN-0196 (b).** "a replacement reading of 13.1 Mcf for Mar 15": 13.1 is usage, not a meter index. Also say the re-read is taken Mar 17 and closes the period to Mar 15, as SCN-0139 (a) does with Dec 16.
11. **SCN-0204 (a).** The effect on the second house's bill is still unstated: does the run pick meters by the meter's premise or by deployment? Add one clause, or put it in "Not yet written".

## 3. New schema claims checked (no finding)

- the matrix and its insert row (55298 – 55315; gate 17246 – 17262; no-exception-before-the-reading via 17142 – 17146);
- the first-validation stamp and the freeze (17221 – 17236);
- the consumed-read whitelist (55369 – 55384);
- exceptions refused only on *locked* / *void released* (17149);
- the three readers at 36741, 17353 and 4826;
- the `under_review` index (7727) and no other reader;
- the two settings and their history keys (4612 – 4613, 4630, 13025);
- the `auto_approved` flag set by nothing (3550);
- deployment effects (841 – 930): reasons, removal date or today, removed → active opening nothing, the "a new record" refusal, the reuse-the-record insert refusal;
- reactivation dated by `start_date`, NOT NULL (3696), refused by the overlap rule (12872);
- the deployment history guard (23787 – 23845);
- test history the only source of the last test (23036 – 23047);
- the read premise lookup (12901 – 12946);
- read cycles: no delete (-21, 39361 – 39375), one cycle per billing cycle and period (5615), a meter once per cycle (5632), the skip list and "other" with a note (11493 – 11497), status lists (4324, 4371).

## 4. New design choices

- **Correct and settled by rule:** *replaced* stored but kept by the database, on the *disputed* precedent; *under review* read; *released* → *pending review* as a new move; a replaced or voided reading never billed. Each needs the precedence and scope fixes in findings 3 and 4.
- **Not settled by rule:** the correction-window rule is Kyle's (finding 2), and the core already covers it.
- **Wrong basis:** *proceed with a warning* is not settled by built behaviour (finding 5). It is a utility setting, and Ryan's only if dropping the value is proposed.

## 5. Dates

Every weekday checked is correct: Thu Apr 15, Fri Apr 16, Mon Apr 19, Tue Apr 20, Mon Apr 26, Fri Apr 30, Sat May 1, Mon May 3, Wed May 5, Mon May 17, Thu Apr 1 and Mon Nov 15, all 2027.

## 6. What still blocks a C# test

- SCN-0202 (e): a test written from the Then would fail against the database (finding 1).
- SCN-0203 (c)'s window "from Jun 1, 2024" cannot be computed by the core's rule (finding 2).
- SCN-0172 (a) under the proposal: two writers on one field, with no order (finding 3).
- SCN-0200 (d): it depends on a setting value whose meaning is not defined (finding 5).

## Verdict

**Not ready.** Two blocking findings:
1. Marking a waiting estimate *voided* does not let a third estimate past the cap: the exception is raised at entry and the approval gate checks the stored streak.
2. The correction-window rule contradicts SCN-0203's own spare meter and the core's written deployment-bound rule, and is Kyle's money question.

Each has a short fix that doesn't change the family's shape. The four should-fix items (*disputed* versus *replaced*; consumed replaced readings; the unreviewed-reads setting; the readers' handling of *excluded*) are one sentence each.

# Review (Fable): "a reading's and a meter's life", SCN-0199 – 0205, round 18

Reviewed: `scenarios/meters-and-readings.md` (182 lines), the new cast rows, the README row, against `sql/tu.sql` (65,384 lines, last definitions), `application/APPLICATION-CONTRACTS.md` (AC-1, AC-7), DECISION-LOG (2026-10-21, 2026-12-17) and the earlier families named in the brief. Read-only; nothing run against a database: every "built" verdict below is from reading the guard's last definition.

**Verdict: not ready.** Five blocking findings (four wrong claims about today's schema, one contradiction with `bills.md`), all with small fixes. The review-status matrix, the lock/void path, the dispute status, the exception rules and the deployment guard are otherwise right.

Weekdays and dates: all correct (Thu Apr 15, Fri Apr 16, Mon Apr 19, Tue Apr 20, Sat May 1, Mon May 3, Wed May 5, Mon May 17, 2027). 1,409.1 − 1,402.0 = 7.1 is right.

---

## Blocking

### 1. A meter cannot be deleted from a read cycle today: that guard is built (v5.4.2-21)
- **Where:** common section, line 36 ("a meter can be deleted from an issued cycle"); SCN-0205 status line 154 and (e)(iv), line 166 ("Today all six are accepted"); For the schema 7, line 178 ("the cycle's meters never deleted" listed as a proposal).
- **Evidence:** `tu.sql` 39361 – 39376 (the -21 mirror, "sixteen tables never hard-deleted"): the list includes `read_cycle_meters`; each gets the delete and truncate refusal, enabled always, and the application's delete right is revoked. The refusal function raises unconditionally (13250 – 13258). Nothing later drops it. The 2026-12-01 status inventory (§1, line 8) says the cycle's meters "can be deleted": it missed the -21 list, and this file inherited the error.
- **Fix:** (e)(iv) is **refused today (built)**; five moves are accepted, not six. Move "never deleted" from proposed to built in line 36, the SCN-0205 status line and For the schema 7. The proposed alternative (mark it *skipped*, reason "other", with a note) already fits the built rule that "other" needs a note (11497 – 11498).

### 2. SCN-0204 (a): the readings after a premise edit go to the FIRST house, not the second
- **Where:** line 145: "readings taken after the edit are attributed to the second house by the meter's premise while its installation record says the first."
- **Evidence:** a reading's premise is stamped at insert from the deployment covering its date, and only when no deployment covers it from the meter's own premise (`populate_reading_location`, 12901 – 12945; the column comment 12967). Deployment no. 1 is still open at the first house, so every later reading is stamped with the first house. AC-7 says the same in words: "leaves the open deployment pointing at A, and every subsequent read snapshots A" (APPLICATION-CONTRACTS 69 – 76).
- **Fix:** "**Today** allowed: deployment no. 1 stays open at the first house, so every reading taken afterwards is still recorded at the first house, while the meter itself says the second; the second house's history never shows them." (Only a reading whose premise the caller supplies escapes this.)

### 3. SCN-0203 (c): a re-activated meter with no deployment still places its readings at the house
- **Where:** line 132: "M-5102 is active with no open deployment, so nothing places it at BB-46's house for the readings that follow."
- **Evidence:** same function: with no deployment covering the date, the reading takes the meter's current premise (12936 – 12942), which is still BB-46's house. What is missing is the installation record, not the reading's premise.
- **Fix:** "…M-5102 is active with no open deployment: its installation record says it left the house on May 17 and never came back. Readings after May 17 are still recorded at the house (from the meter's own premise), but the house's installation history shows no meter, and anything that reads the installation history (a correction window, SCN-0145 (b)) misses them."

### 4. A reading can never be inserted *reviewed with exception*
- **Where:** matrix insert row, line 11 (lists *reviewed with exception* as an insertable value that "needs an exception row"; also says "the three billable values").
- **Evidence:** the gate checks at insert that an exception already names the new reading (17249 – 17253), but an exception cannot exist before its reading: its guard looks the reading up and refuses when it is not found (17145 – 17149), and its link to the reading is checked immediately (17085). So the insert is always refused. Only two billable values can be inserted (*approved*, *released to billing*); *locked* is refused by the born-unconsumed guard (36930 – 36946).
- **Fix:** insert row: "*pending review*, *reviewed clean*, *approved*, *released to billing*, *excluded*; never *reviewed with exception* (it needs an exception, and none can exist before the reading does), *locked* or *void released*". Drop the "no open exception" condition at insert (none can exist) or mark it vacuous.

### 5. Bluebonnet's new reading-level high check makes `bills.md` SCN-0196 impossible
- **Where:** common section line 49 ("a read more than twice the customer's average of its last three months raises an exception on the reading (**invented**; the bill-level check of `bills.md` is a separate one on the bill)"); SCN-0200.
- **Evidence:** `bills.md` SCN-0196 (line 123 – 129): BB-42's Mar 15 read of 31.0 Mcf against an average of 8.0 is "over the threshold (16.0), and the core raises a high-usage exception on the March **draft**"; the draft exists, so the reading was approved, released and locked by it ("its reading released", SCN-0073 (e)). `cast.md` §6 line 151 records only the bill-level check. With the same threshold now on the reading, the 31.0 read is held at review (built: an open exception refuses approval, release and the run's billed outcome), no March draft is ever computed, and SCN-0196 (a) – (b) cannot happen. The two checks are not "separate": the first always pre-empts the second.
- **Fix (pick one):** (i) keep one check at Bluebonnet: use a different rule for SCN-0200 (a zero read at an occupied house, a reading lower than the last, both in the built rule list), and say the high-usage check is the bill's; or (ii) say the reading-level check replaces the bill-level one and re-word `bills.md` SCN-0195/0196 to another delivery-blocking cause. Either way record the setting in `cast.md` §6 (finding 22).

---

## Should-fix

### 6. Putting a meter back in service opens a deployment only if its start date is moved in the same write
- **Where:** common section line 30 ("*inactive*, *testing* or *failed* → *active* opens a new deployment at the meter's current premise"); SCN-0203 (c) line 132 ("from May 17, as *testing* → *active* does").
- **Evidence:** the new deployment's install day is the meter's start date (`sync_meter_deployments`, 911 – 923), which is never empty (3696: required, default today at creation). Left at its original value it overlaps the deployment just closed and the whole move is refused by the no-overlap rule (12872 – 12876). AC-1 (APPLICATION-CONTRACTS 17 – 38) states exactly this.
- **Fix:** add to line 30: "dated the meter's start date, which the application must move to the day it went back in (left unchanged, the move is refused: the new deployment would overlap the old one)". The proposal for (c) should say where deployment no. 2's date comes from.

### 7. SCN-0203 (b): a failed test IS recorded today; only the status move is not
- **Where:** line 131: "**Today** neither move is recorded anywhere: that it failed on May 5 survives only in the status."
- **Evidence:** the meter test history is built (v5.4.2-12: `meter_tests`, 22367; the meter's last test date and result are maintained from it and cannot be written directly, 23027 – 23060). `gas-cost-zones-and-reads.md` SCN-0145 (a) relies on it ("Both tests are in its history").
- **Fix:** "The failed test of May 5 is in the meter's test history (built). The status moves themselves are recorded nowhere, and nothing ties *testing* or *failed* to a test record." Consider proposing that tie. Also cross-reference `backbilling.md`: a failed accuracy test on BB-43's meter opens a correction, which the scenario is silent on.

### 8. SCN-0200 (c): the disposition that carries the reading to *excluded* is not the one the table names
- **Where:** proposed table line 42 ("only by a person or by an exception resolved "excluded""); SCN-0200 (c) line 83 ("the exception's disposition carries the reading to *excluded*"), where the disposition is "manual read entered".
- **Fix:** either the table says the dispositions "excluded", "manual read entered" and "read corrected" all carry the original out of billing, or (c) is a person's move with a reason. For the schema 2 has the same wording.

### 9. Today nothing stops the misread reading in SCN-0200 (c) from being approved and billed beside its re-read
- **Evidence:** once its exception is resolved, no open exception remains, and *reviewed with exception* → *approved* is allowed (55306 – 55307; gate 17257 – 17265). Nothing reads the replacement pointers or the second status on the way to billing.
- **Fix:** state it as a **Gap (today)** in (c), and add to the proposed table: a reading that is replaced (read) or *voided* may not be approved, released or locked. Without that line the proposed *voided* and *replaced* still have no effect on billing, and a *voided* reading's review status is undefined (SCN-0201 (a) voids the duplicate but does not say what its review status becomes).

### 10. *Replaced* and *voided* are not only free labels: one built guard reads them
- **Where:** common section line 23 ("nothing in the schema sets…", true, but incomplete); migration-cost line 47.
- **Evidence:** the database's count of estimates waiting toward the cap leaves out readings marked *voided* or *replaced* (`raise_consecutive_estimate_exception`, 17353). So today a clerk who marks a waiting estimate "voided" hides it from the cap's exception while it can still be approved. An index also reads *under review* (7727; comment 55509).
- **Fix:** say so in line 23 (a today gap worth a (e) in SCN-0202), and in the migration cost.

### 11. The migration-cost line is understated
- **Where:** line 47: "additive for the guards and histories; meaning-changing for the second status".
- **Also meaning-changing or removing:** two of three replacement pointers go (one of them, the pointer to the replacing reading, is on the billed reading's editable list, 55381, and in the guard's hint); the cap trigger and the index of finding 10 must be rewritten; the cycle's four stored counts go (4313 – 4316); an exception raised must now write the reading (a cross-record write the exception guard does not do today), and *released to billing* → *pending review* is a **new move** not in the built matrix (released moves only to locked, 55310 – 55311) though line 42 says "the moves as built, plus"; "inserted only *pending review*" removes a path the gate deliberately supports ("or born there", 17327).
- **Fix:** list these; say what a run in flight does when a reading it gathered goes back to *pending review*.

### 12. The rule is applied unevenly: three stored values are copies of other records
- *Disputed* has exactly the shape of *under review* (true while an open record names the reading) yet stays stored. It is defensible (built by -25, guarded both ways, 55431 – 55507, so it cannot drift), but the file should say why one is stored and the other read; the bills decision rejected "guarding a label against the positions" as a stored copy.
- A cycle meter's *validated* and *approved* repeat the reading's review status, which can go back (*approved* → *pending review*). By the rule they are read from the reading; the proposed table (line 45) keeps all seven values without comment.
- A meter's *active* repeats "has an open deployment". If it stays stored, the proposal must close the direct paths too: the application can close a deployment directly (the removal day is written once, 23823 – 23831) while the meter stays *active*, and can insert an open one for a meter that is not. Line 34 names the two mismatched states; the proposed table does not refuse them.

### 13. *Replaced* and *under review* as read need their edges defined
- *Replaced*: "a later reading names it" must exclude a replacing reading that is itself *voided* or *excluded* (a replacement entered in error is how a replacement is undone; that is the reason it is read, so say it).
- *Under review*: an excluded or voided reading can keep an open exception for ever; the over-cap exception cannot be resolved "excluded" (only an override or a field order, 17112 – 17114). Either exclusion closes the reading's open exceptions, or *under review* is read only on a reading still in play.
- After a dispute closes on a billed, replaced reading, the reading must leave *disputed* for a stored value: under the proposal that can only be *active*. Say so.

### 14. Earlier scenarios that store *replaced* need re-wording
- `disputes.md` SCN-0172 (a), line 90: "The core marks the reading replaced… it does not choose "replaced"": a stored write the proposal abolishes.
- `gas-cost-zones-and-reads.md` SCN-0139 (a), line 243: "held and marked replaced".
- No earlier scenario relies on a stored *under review*. No outcome changes; the two sentences should read "is replaced by the re-read (read from its pointer)".
- Also SCN-0200 (c) says "the pointer and reason are not yet built" while line 23 says three pointers exist: what is not built is the single pointer and the reason.

### 15. `bills.md` SCN-0196 (b) corrects in place a reading a run consumed
- It voids the held draft ("its reading released") and then has "the Mar 15 reading corrected to 13.1 Mcf". A released reading keeps every value (built, 55355 – 55371; this file's line 21 and SCN-0199 (c)). Under this family the fix is a replacement reading. Not this file's defect, but the two families now disagree; note it for the bills family.

### 16. A deployment's start bounds a meter-correction refund: three proposals here move it
- **Evidence:** `tu.sql` 23738 – 23750: "a later install date is a shorter REFUND. Kyle ruled that no operator input may shorten that window."
- The proposal opens a new deployment on *removed* → *active* the same day at the same house (SCN-0203 (c): deployment no. 2 from May 17, 2027 instead of Jun 1, 2024), and "each move into or out of *active*" would do the same for a meter set *inactive* in place for a summer shut-off (`account-lifecycle.md` SCN-0190) or tested in place.
- This is where money ends up, not only bookkeeping. **Fix:** either state that a re-set of the same meter at the same premise does not restart the window (the rates stream to confirm how the window reads several deployments of one meter), or carry an **Open (Ryan; Kyle if the window rule is his)**. Until then the table should not commit *inactive* to closing a deployment while the file defers *inactive* to "not yet written".

### 17. SCN-0145's open question is dropped
- `gas-cost-zones-and-reads.md` line 350 (Open, Ryan) and AC-7 (open product question): a meter recorded at the wrong premise from the start is a correction, not a move. The proposal refuses every premise edit, and a deployment's premise is frozen for the application (23812 – 23821), so a utility could not fix its own keying error at all. Carry the Open, or state the answer (a platform data repair, as the built guard's hint says).

### 18. SCN-0205: a late meter cannot have "a cycle of its own"; and more is built than "nothing"
- (e)(i), line 166: one cycle per billing cycle and period is a built uniqueness (5615 – 5616). Say "read outside the cycle, as a special read", or in next month's.
- Line 36 "(built: nothing)": built are the fixed list of skip reasons, "other" needs a note (11493 – 11498), one row per meter per cycle (5631 – 5632), one cycle per billing cycle and period, and no deletion of either (finding 1).
- The proposed table lacks the guard (c) asserts: *reads complete* only when no meter is still *pending* or *reading*.
- The skip reason would live in two places: on the cycle's meter and on the estimated reading. SCN-0142 (e) has the cut-off check read the reading's. Say which is the record.

### 19. A second utility setting is unmentioned: what a run does with unreviewed readings
- **Evidence:** 4613, 4630, 4775: block the run (default), skip unreviewed, or proceed with a warning; like automatic approval, no guard reads it.
- SCN-0200 (d) says "BB-45's bill waits", which is the "skip" behaviour; under the default the whole April run would be blocked. State Bluebonnet's choice (a setting stated before go-live, Ryan 2026-11-25) and add it to the common section beside automatic approval.

### 20. Testability gaps
- SCN-0203 (a), line 130: the removal read is "M-5101's last read value" but no value is given; SCN-0204 Given says "its last reading in the system is the Mar 15 read", which is not the same fact as the meter's stored last read value (nothing keeps it; it is whatever the application last wrote, possibly empty). State the stored value in both Givens. SCN-0203 (a) is also marked "Built" with no "Proposed", though For the schema 6 changes its removal read.
- SCN-0200 (d): "it goes on only when the exception is resolved" names no end state. Say: resolved, approved again (by the setting's step or a person; the first-validation stamp unchanged, built), released, locked by which run.
- SCN-0201 (a): with automatic approval on, both duplicates are *approved* before the operator acts; state the duplicate's status before the move, and that nothing refuses two approved readings of one meter and day.
- SCN-0201 (c): "PF-19's Nov 15 reading" has no year.
- SCN-0205 (b): "its reading is the estimate's" does not say whether the *can't read* row names the estimated reading (the proposal says only *captured* names one).
- SCN-0202: the status line says (a) is "refused" but the table makes *replaced* not a stored value at all; pick one assertion.
- SCN-0204 (b): "keyed before it, in date order" reads as a rule that readings are entered in date order, which SCN-0160 contradicts (a reading dated before a billed estimate, entered later). Say only that the removal reading is the one taken at the removal.

---

## Nits

21. SCN-0203's title says "put back", but M-5101 never returns to *active*: the built *testing* → *active* path (and finding 6) is not exercised. Add a passed-test case or re-title.
22. `cast.md` §2/§6 do not record the new invented settings (Bluebonnet: automatic approval on, redeployment "either", the reading-level check; Pecan Flat: automatic approval off; meters M-5101 – M-5103's dates). §6 line 151 still describes only the bill-level check.
23. SCN-0203 (c) "no reason recorded today": true of the meter's move, but the reason can be written once directly on the deployment, before or after (the trigger keeps a reason already there, 896 – 901; written once, 23823 – 23827).
24. Line 21's list of what stays editable on a billed reading omits the "starts a correction" flag (55381).
25. Line 31: under "reuse the record" a new meter naming the one it replaces is refused at insert (857 – 859); worth one clause for symmetry with "a new record".
26. SCN-0199 (b): the lock comes when the run computes the draft, not when it posts (SCN-0073: a draft holds its read); "naming the run and the bill" is right, "the run posts" is loose.
27. No DECISION-LOG entry yet for "settled by rule (2026-12-29)"; the bills family has one (2026-12-17).
28. Plain language: no table or column names found in scenario text. Clean.

---

## Checked and correct (no finding)

- The review-status matrix, rows 2 – 9, against the last definition (55289 – 55320); the lock's requirements and the database's lock time (55324 – 55336); the dry-run refusal (12028 – 12039); the void as the only way out of *locked* (55279 – 55283, 55290 – 55299); the re-lock by a correction run (55397 – 55412); a consumed reading's frozen values and editable second status (55374 – 55386).
- Insert *approved* or *released to billing* is accepted whatever the setting (17221 – 17222, 17257); no guard reads the automatic-approval setting (4612, 4768 only).
- An exception raised on an *approved* or *released* reading is accepted and only the next step refused; refused on a consumed reading (17150 – 17152); one open per reading and rule (17117 – 17118); resolved once and frozen; the disposition links (17107 – 17111, 17170 – 17185).
- *Disputed* in and out (55431 – 55507); every other second-status move free; nothing writes *replaced*, *voided* or *under review*.
- Deployment effects of each meter move, the three policies, *removed* → *active* opening nothing (848 – 928); the meter's last read value written by nothing (two occurrences in the file: 895, 3698); deployments never deleted (13279), never overlapping (12872), the application's history guard (23787 – 23837).
- Read-cycle statuses unguarded; a skip needs no reason; a capture need not name its reading; nothing sets *billed*.
- SCN-0199's void and rebill agrees with `cancel-rebill.md` SCN-0002/0027/0033 and SCN-0073 (e), SCN-0079.

## Gaps worth a scenario (beyond "Not yet written")

- A void that releases a reading which is itself wrong (SCN-0002's misread): the released reading stays *void released* for ever, a replacement is locked by the correction. SCN-0199 covers only the right reading re-locked.
- A cycle billed while one meter's bill waits (SCN-0200 (d), SCN-0205 GP-26 held): is the cycle *billed*?
- A meter passing its test and returning (finding 21).
- A waiting estimate marked *voided* or *replaced* and the cap (finding 10).
- A deployment closed or opened directly, not through the meter's status (finding 12).

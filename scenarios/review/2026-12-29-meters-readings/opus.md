# Review: "A reading's and a meter's life" (SCN-0199 – 0205), round 18 — Opus

Scope: `scenarios/meters-and-readings.md` (whole file), the new cast rows (`cast.md` lines 236 – 241), the README row (line 50). Every schema claim was checked against `sql/tu.sql` (last definition wins). Dates checked: Thu Apr 15, Fri Apr 16, Mon Apr 19, Tue Apr 20, Mon Apr 26, Sat May 1, Mon May 3, Wed May 5, Mon May 17, 2027 are all right.

What checks out (no finding): the review-status matrix rows for UPDATE (tu.sql 55298 – 55315); the move to *locked* needing the run and the lock flag, the database's lock time (55320 – 55333), and dry runs refused (12028 – 12042); *locked* → *void released* only as `tally_void` and only for a read that names the bill (55281 – 55285, void_invoice 43571 – 43576); the consumed-read freeze and its follow-up whitelist (55369 – 55384); the born-unconsumed rule with the superuser carve-out (36930 – 36952); the exception table, its one-open-row-per-rule index, its disposition links and over-cap path (17063 – 17118, 17135 – 17193); a new exception accepted on an *approved* or *released* reading and refused on *locked* / *void released* (17147 – 17149); the gate on every step into *approved* / *released* / *locked*, at insert too (17253 – 17262); *disputed* tied to open disputes both ways (55431 – 55507); the five second-status values free otherwise, nothing setting *under review*, *replaced* or *voided*; three replacement pointers (3530, 3531, 3574); `auto_approve_clean_reads` read by nothing (4612, 4768); `last_read_value` written by nothing, read only by `sync_meter_deployments` (895, 3698); the deployment close (dates, reasons), *removed* → *active* refused only under "a new record" (881 – 903); deployments never deleted (13279 – 13293), no overlap (12872), history guard (23787 – 23845); read cycles with no status guard (only `set_updated_at`, 8441/8448); weekdays.

---

## Blocking

### 1. A cycle's meters cannot be deleted today (common section line 36; SCN-0205 status line and (e)(iv))
The file says "a meter can be deleted from an issued cycle" and, in (e), "Today all six are accepted", (iv) included. Wrong: v5.4.2-21 made `read_cycle_meters` one of the sixteen tables never hard-deleted — `no_hard_delete` and `no_truncate` triggers, ENABLE ALWAYS, and DELETE revoked from the app (tu.sql 39361 – 39375; asserted again at 40545). The cycle itself is also protected (13280).
**Fix:** line 36: drop "a meter can be deleted from an issued cycle"; SCN-0205 status: "Built: a cycle and its meters are never deleted"; (e): "Today (i), (ii), (iii), (v), (vi) are accepted; (iv) is refused (built)". Drop (iv) from For-the-schema item 7 ("the cycle's meters never deleted" is already built).

### 2. SCN-0204 (a): readings after a premise edit go to the FIRST house, not the second (line 145)
The Then says readings taken after the edit "are attributed to the second house by the meter's premise while its installation record says the first". The reverse is true. `populate_reading_location` (12901 – 12946) stamps a new reading with the premise of the deployment covering its date first, and falls back to the meter's own premise only when no deployment covers it. Deployment no. 1 is still open at the first house, so every later reading is stamped with the first house, while the meter row says the second. AC-7 (APPLICATION-CONTRACTS line 69 – 76) says the same: "every subsequent read snapshots A".
**Fix:** "Today allowed: deployment no. 1 stays open at the first house, and every reading taken after the edit is recorded at the first house, though the meter now says the second; the second house's account gets no reading of its own meter." Then add what that does to billing, if the run picks meters by the meter's premise. That needs checking in the run's candidate query before it is stated.

### 3. Putting a meter back in service opens a deployment dated from its ORIGINAL start date, so the overlap rule refuses it (common line 30; SCN-0203 (c) proposed)
Line 30: "*inactive*, *testing* or *failed* → *active* opens a new deployment at the meter's current premise." The new deployment's install day is `COALESCE(NEW.start_date, CURRENT_DATE)` (tu.sql 910 – 918). `meters.start_date` is NOT NULL, default today at insert (meters table, ~3696), so the fallback never fires. A meter put back without its start date moved gets a deployment from (say) Jun 1, 2024, which overlaps the closed deployment no. 1. The no-overlap constraint (12872) then refuses the whole update. AC-1 (APPLICATION-CONTRACTS line 17 – 30) records this: "REJECTS".
SCN-0203 (c) proposed says the new deployment opens "from May 17, as *testing* → *active* does". *Testing* → *active* does not do that unless the operator also moves the start date to May 17.
**Fix:** line 30: "...opens a new deployment at the meter's current premise, from the meter's start date: the operator must move that date to the reinstall day (on or after the last removal) in the same edit, or the move is refused (AC-1)." In SCN-0203 (c), give the proposed deployment's start explicitly ("from the day it goes back in, which the core sets"), not "as testing → active does". Consider a scenario move: M-5101 put back after a passed test without its start date moved, refused today.

### 4. Earlier scenarios rely on a stored *replaced* (brief item 2)
- `disputes.md` SCN-0172 (a) (line 90): "The core marks the reading replaced." Under the proposal *replaced* is no longer a value anyone sets, so this move is impossible. On closing the last dispute the core must move the reading out of *disputed* to *active* (or *voided*), and *replaced* is read from the re-read's pointer.
- `gas-cost-zones-and-reads.md` SCN-0139 (a) (line 243): "held and marked replaced". This one is fine if it is read as "shown as replaced". It should say so, or carry a one-line forward note.
**Fix:** add both to this file's "For the schema" item 4, or to a cross-family note, so the disputes and reads families change with it. SCN-0172 (a) needs its Then rewritten.

### 5. Built code reads the stored second status. The migration-cost line (line 47) and item 4 miss it, and dropping *replaced* changes billing inputs.
Three places in tu.sql filter on the stored value:
- `populate_reading_calculations` (last definition 36724, line 36741): a new reading's *previous reading* is the latest one with `status = 'active'`. A *replaced* misread is skipped today only because it is labelled *replaced*. Once *replaced* is read from the pointer and no longer stored, the misread is *active* and can become next month's starting reading. That changes the usage billed. The same lookup does not filter *excluded*, so an excluded misread dated on or after the re-read is a candidate even today (SCN-0200 (c): if the re-read is dated Apr 15, the choice between them is arbitrary).
- `raise_consecutive_estimate_exception` (17353): pending estimates are counted unless `status NOT IN ('voided','replaced')`.
- `usage_statistics` (4826): the averages behind the high and low checks, and Bluebonnet's "average of its last three months", count only `status = 'active'` readings.
The idx_readings_disputed partial index (7727) also names *under_review*.
**Fix:** line 47 and item 4: "meaning-changing: *replaced* and *under review* stop being stored, and three built readers change with them (the previous-reading lookup, the over-cap count, the usage averages), each reading the replacement pointer and the open exceptions instead. The previous-reading lookup must also skip an *excluded* reading." That is still settled now while no reading is live, but the patch's scope is larger than the CHECK.

### 6. SCN-0200 (c) does not follow from the proposal, and nothing stops the misread being billed beside the re-read (line 83; proposed table line 42)
(c) resolves the exception as "manual read entered", naming the re-read. Then: "proposed: the exception's disposition carries the reading to *excluded* in the same transaction". But the proposed table (line 42) and item 2 carry a reading to *excluded* only on the disposition "excluded". With "manual read entered", nothing moves the misread. Once its only exception is resolved it has no open exception, so today (and under the proposal as written) it may be approved, released and locked by the same run as the re-read. Both would then be billed for one period.
**Fix:** proposal: a resolution "manual read entered" or "read corrected" (the reading is replaced) carries the reading to *excluded* in the same transaction, as "excluded" does. Or, more generally: a reading that a later reading names as replaced may never enter *approved*, *released* or *locked*. Put that rule in the proposed table's review row and in item 2 or 4, and make (c)'s wording cite it.

---

## Should-fix

### 7. An insert as *reviewed with exception* is always refused (matrix insert row, line 11)
The row says "*reviewed with exception* needs an exception row". At insert none can exist. An exception references the reading through a foreign key that is not deferrable (17085), and its own guard refuses a reading it cannot find (17142 – 17146). So the gate's insert check (17246 – 17250) always fails.
**Fix:** "inserted *reviewed with exception*: always refused (the exception is raised on a reading that already exists)." The point is testable as written.

### 8. The proposal adds a move the built matrix lacks: *released to billing* → *pending review* (line 42; item 3; SCN-0200 (d))
Built, *released to billing* goes only to *locked* (55309 – 55310). Today a released reading that gets an exception is stuck: it can be neither excluded nor returned, only left until the exception is resolved. The table's "the eight values and their moves as built, plus..." hides that this is a new move.
**Fix:** name it in the table and item 3 ("a new move, *released* → *pending review*, made only by an exception's arrival"), and state today's stuck state in the common section's "Today" sentence.

### 9. A built setting on this exact subject is missing: what a run does with readings not yet approved
`tenants.unreviewed_read_billing_policy` (4613, comment 4775): *block the run* (default), *skip the unreviewed* ("lets billing proceed with estimates"), *proceed with a warning* ("posts anyway"). It is a key in the settings history (13025), and nothing reads it. The family never mentions it. It decides SCN-0200 (c) and (d) on Apr 16: does BB-44's pending reading hold Bluebonnet's whole run, get estimated, or wait? *Proceed with warning* also contradicts the family's own rule ("a reading reaches a bill only through review").
**Fix:** add it to the common section as built-but-unread. Settle by rule: *block* and *skip and estimate* are a utility's own policy (a setting stated before go-live; give Bluebonnet one, **invented**). *Post anyway* goes, by "fail toward protection" (CI-112). Say in SCN-0200 which one applies on Apr 16. Add it to "For the schema".

### 10. The proposed *voided* and a read *replaced* are not tied to the review status (line 43; SCN-0201 (a); SCN-0202)
The proposal makes *voided* final, but the review status is separate. A voided reading left *pending review* or *excluded* can still go *excluded* → *pending review* → *approved* → *released* and be billed. Likewise, a *void released* reading that a replacement now names (the SCN-0002 path) can still be moved to *released* and re-locked by a correction run. No exception can be raised on it (17147 – 17149), and nothing checks that the run is a correction run.
**Fix:** proposal: voiding a reading moves it to *excluded* in the same transaction, and a voided reading never leaves *excluded*. A *void released* reading that a later reading replaces is never released again. Add one When to SCN-0199 or SCN-0202 for the second.

### 11. The rule is applied unevenly: *disputed* stays stored, *under review* is dropped (line 43; line 38)
Both labels summarise open records (open disputes, open exceptions), and both are undone by a later event. Under Ryan's 2026-10-21 rule, read literally, both would be read. *Disputed* stays because -25 guards it both ways, so it cannot disagree with the records. *Under review* is free today, so the other choice for it is the same guard rather than dropping it. The review status itself (*approved*, *excluded*) can also be undone yet is stored: it records a person's decision, not a fact derivable from other rows.
**Fix:** one sentence after the table: "*disputed* stays stored because the database already holds it equal to its records (-25); the review status is a person's recorded decision; *under review* and *replaced* are free labels with nothing behind them, so they are read." This is bookkeeping, not Kyle's or a utility's policy, so "settled by rule" stands. *Voided* is a person's act, final, so stored: right.

### 12. SCN-0204 (b): the meter's stored last read value has to be in the Given (lines 140, 146)
The Then's 1,402.0 assumes the meter's stored last read value equals the Mar 15 reading. Nothing in the schema writes that field (finding list above), so it holds whatever the app or an onboarding load last wrote, possibly nothing. In that case today's removal has no removal read at all. As written, a test cannot be built from it.
**Fix:** Given: "the meter's stored last read value is 1,402.0, keyed by the app after the Mar 15 read (nothing in the schema keeps it)". Add: "had nothing been keyed there, the removal would carry no read".

### 13. SCN-0204 (a) proposed "refused" skips SCN-0145's open question (line 145; item 6)
`gas-cost-zones-and-reads.md` SCN-0145 has an Open for Ryan: a meter recorded at the wrong premise from the start is a correction, not a move. How is it told apart, and what happens to its readings? AC-7 also lists it as a question for Kyle. Refusing the edit outright needs that correction path to exist.
**Fix:** in (a) and item 6, add "a premise recorded wrong from the start is corrected by its own path (SCN-0145's Open, not settled here)".

### 14. Bluebonnet's new reading-level high-read check collides with `bills.md` SCN-0196 (line 49)
SCN-0196: BB-42's March read keyed at 31.0 Mcf against an 8.0 average reaches a draft bill and is caught there. With this family's reading-level check (same threshold, twice the average) in place, the reading would get an exception and never reach the draft. `cast.md` §6 has only the bill-level check (line 151), so the new setting is not recorded where the cast is. Separately, SCN-0196 (b) "corrects" the Mar 15 reading to 13.1 after the draft's void. That reading is *void released*, and its value is frozen (55369 – 55384), which this family's SCN-0199 (c) and (d) restate.
**Fix:** record the reading-level check in `cast.md` §6 with the day it starts (April 2027, so SCN-0196's March stands). Send the bills family a note that SCN-0196 (b) must use a replacement reading.

### 15. SCN-0203 (c): what today's harm actually is (line 132)
"nothing places it at BB-46's house for the readings that follow" is not right. With no deployment covering the date, readings fall back to the meter's own premise (12940 – 12944), which is BB-46's house. The real harm is the gap in the installation record: a correction window that runs from a deployment's start (R-37, the history guard's comment) sees no installation. Also, "no reason recorded today: *removed* carries none" holds only at the close. The history guard writes the reason once from empty (23826 – 23831), so a person can add "customer request" afterwards today.
**Fix:** reword both.

### 16. The proposed table's meter row names only "reuse the record" (line 44) while SCN-0203 (c) is under "either"
**Fix:** "*removed* → *active* under 'reuse the record' or 'either'".

### 17. A read cycle can't record a meter whose gas is off for the season (SCN-0205; line 45; item 7)
`account-lifecycle.md` SCN-0190 and its For-the-schema item 10: a route can't record a meter as off. The proposal makes a skip need a reason from the built list (tu.sql 11493: no access, locked gate, dog, hazard, meter damaged, customer refused, weather, other), which has no "service off". BB-37's June meter would be skipped as "other".
**Fix:** add "service off at the customer's request" to the proposed reasons, citing SCN-0190's item 10.

---

## Nits

18. Line 18 "the correction run then locks it again": nothing checks the run is a correction run. Any run may move *void released* → *released* → *locked*.
19. SCN-0201 (d): the built guard is by role (only a superuser load may insert a consumed reading), not by date. "Before go-live / after go-live" reads as a date rule. Say "a reviewed history load (the platform's) ... the application's".
20. SCN-0201 (c): PF-19's "Nov 15" reading has no year. Pecan Flat reads "around the 15th" (`cast.md` §6).
21. Pointers: besides the three reading pointers, the exception's own replacement reading (17081) names the re-read. A cycle and its run name each other (`read_cycle_instances.billing_run_id`, `billing_runs.read_cycle_instance_id`, 2360), and a cycle meter and its reading do too (captured reading, 4365; the reading's cycle meter, 3572). Nothing ties either pair. The proposal should pick one direction each, as D-6 does for readings.
22. Common section: once a reading is first approved, its date, meter, register, estimated flag and utility are frozen even before billing (17229 – 17236). That matters to the proposed *voided* ("the wrong meter"): such a reading can't be moved to the right meter, only voided or replaced.
23. The reading already has an "auto-approved" flag (3550), set and guarded by nothing. The proposal's "the setting's recorded step" can use it: it should be set only by that step.
24. SCN-0200 (c): the re-read is Fri Apr 16, the day the run posts. Say BB-44's bill waits (see finding 9) or the re-read precedes the run.
25. Common line 28: under "reuse the record" a new meter row naming a predecessor is refused at insert (857 – 860). One clause.

---

## Testability (brief item 4)
Every Then can become a C# test with a controlled clock, except:
- SCN-0204 (b) as written (finding 12);
- SCN-0205 (c) "every meter in the set has an outcome": define an outcome (any of captured, validated, approved, skipped, can't read);
- SCN-0199 (a) "the setting's step": a test of the core, not the database. Fine, but label it "core".
Refusals are database errors today; the proposed ones (excluded without a reason, insert as approved) need the For-the-schema patch first, as the status lines say.

## Gaps (brief item 5, beyond "Not yet written")
- An excluded or replaced reading chosen as the next reading's starting point (finding 5): worth its own scenario, since it moves money.
- A correction run re-releasing a *void released* reading that a replacement has superseded (finding 10).
- A meter put back after a passed test without its start date moved: refused today (finding 3).
- The run meeting a reading not yet approved, under each value of the unreviewed-reads setting (finding 9).
- The same meter in two cycles of one period: uniqueness is per cycle only (5632).
- A reading keyed against the wrong meter and caught after approval (finding 22).

## Plain language
Clean: no table or column names in scenario text; status values are in italics.

## Verdict
**Not ready.** Six blocking findings:
1. Deleting a cycle's meters is refused today.
2. Readings after a premise edit go to the first house, not the second.
3. Putting a meter back is refused unless its start date moves.
4. Two earlier scenarios rely on a stored *replaced*.
5. Three built readers depend on the stored second status.
6. SCN-0200 (c)'s misread is not carried out of billing by the proposal.

Each has a one-paragraph fix; none changes the family's shape.

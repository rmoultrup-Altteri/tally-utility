# Review, round 41: collections SCN-0231 – 0234 (Opus, 2026-12-29)

Reviewed at commit 8cc135b (fixes in 7899389, diffed against its parent c4dc768): `scenarios/collections.md` (all 113 lines), `scenarios/cast.md` §7 (`:163–180`) and row BB-63 (`:282`), `scenarios/account-lifecycle.md:306`. Checked against round 40's three reports (`scenarios/review/2026-12-29-collections-3/`), the -37 design (`application/collections-rules-build-2026-12-23/v5.4.2-37-design.md`), the -37 term schemas and seeded rows (`tests/v5.4.2-37/make-schemas.py`, `terms-37.py`, `battery-37.sql`), the last definitions in `sql/tu.sql` (`enforce_field_visit` `:57652`, `enforce_field_approval`, `enforce_visit_notice_and_read` `:60270–60290`, the condition list `:56400`), `tac7-45.txt` (§7.45(4)(C), (H)) and `billing-pipeline-and-charge-composition.md:46` (chapter 182).

**Dates checked:** Mon Jul 12, 2027 + 10 calendar days = **Thu Jul 22**; Fri Jul 23 is a workday, so Jul 22 is allowed under Bluebonnet's closed-day rule; inside the new notice's 30 days. Jul 6 (Tue) + 10 = Fri Jul 16, barred, Mon Jul 19. Feb 3 (Wed) is the fifth working day before Wed Feb 10 (Feb 9, 8, 5, 4, 3). The Texas row's `after_due` count 5 from Mon Jan 25 gives Jan 26 – Feb 1, first day Tue Feb 2; a count of 6 gives Jan 26 – Feb 2, first day Wed Feb 3, matching the provisional reading; the medical `file_within` count 6 from the due date covers Feb 2. A 6-day filing window is admitted as stricter than the law (`battery-37.sql:642` seeds one). All right.

---

## 1. Round 40's findings: how each was handled

**Codex.** S1 (the no-reading visit's identifiers): fixed (`:94`; matches F2e/F2b, `tu.sql:57772–57790`, and the no-evidence approval names no visit, F3b). S2 (a notice short when mailed): fixed, protective outcome taken, finding 10 added (`:57`, `:111`), subject to should-fix S5. S3 (which 24 hours): handled by 48-hour forecasts that cover either reading (`:13`), a sound way to keep the question out of every outcome, but SCN-0233 still says 24 hours (should-fix S1). N4 (BB-63 in the cast): fixed (`cast.md:282`). N5 (mailing day vs sending/delivery): fixed, stated and settled separately (`:12`), see nit N4. N6 (`:10`): fixed. N7 (`account-lifecycle.md:306`): fixed.

**Fable.** S1 (penalty alone): (e) now records a blocked decision naming the debt condition, the cities' stops carry "a debt that cannot ground it", finding 9 added; but see should-fix S4. S2 (Gulf Plains' terms): fixed (count 6 for the earliest day and filing window; no-overlap applied by the core with no term; finding 6). S3 (no notice on Feb 3): fixed (blocked, naming the plan; Gulf Plains' row adds the stop; finding 6), but it broke the broken-plan sentence (should-fix S2). S4, S5, S6: fixed. N1, N2, N4, N5, N9: fixed. **N3 not done** (nit N1). **N6 not done** (folded into should-fix S2). **N7 not done** (nit N5). N8: correctly left (Bluebonnet bills the day after reading, weekends included, `cast.md:139`).

**Opus.** S1 – S6 fixed (S3's added stops brought a new problem, should-fix S3). N1 – N7 fixed.

---

## Blocking

None.

---

## Should-fix

### S1. SCN-0233 still says its forecasts cover 24 hours from 6:00 a.m., against the common section's new 48 hours
- `:13` now says "**Every** forecast here is issued at 5:00 a.m. and covers the 48 hours from 6:00 a.m. … so it covers the 24 hours after any hour a crew acts that day."
- `:64` (SCN-0233's Given) still says "forecasts are issued at 5:00 a.m. for the 24 hours from 6:00 a.m. (**invented**)", and `:66` (When (b)) "the forecast issued at 5:00 a.m. on Wed Feb 10 for the next 24 hours".
- The scenario's Given overrides the common section, so the very question round 40 (Codex S3) raised comes back for SCN-0233: a cut-off at, say, 2:00 p.m. on Feb 10 or Feb 16 rests on a forecast that runs only 16 hours past it, and the Texas row's term is `forecast_hours: 24` (`battery-37.sql:488`).
- Fix: in `:64` say "forecasts as the common section" (or "for the 48 hours from 6:00 a.m."), and in `:66` drop "for the next 24 hours" or make it 48.

### S2. SCN-0233 (d): a broken plan's new notice cannot be "mailed then" while the hold runs, because Gulf Plains' row now has the hold stop the notice
- New this round: Gulf Plains' row has "a deferred payment plan and a medical hold stop the notice as well as the order and the cut-off" (`:64`; `cast.md:165`, `:177`).
- `:75` still says: if the plan is broken, the cut-off "needs a notice of its own, **mailed then**; nothing is cut off inside the hold." If the plan breaks before Feb 22, a notice decision then is blocked by the hold (Feb 3 – 22) under Gulf Plains' own row, so nothing can be mailed until **Tue Feb 23**, and the earliest cut-off on that notice is **Tue Mar 2** (Feb 23, 24, 25, 26, Mar 1 counted). The outcome is more protective than the text says, but a test would assert a mailing the row refuses.
- Round 40's Fable N6 (no installment date) is still open and is what would make this testable: one example (an installment due, say, Fri Feb 5, unpaid when its 10 days' grace end on Mon Feb 15) would show the break inside the hold, the notice blocked until Feb 23, and the cut-off no earlier than Mar 2.
- Fix: "needs a notice of its own, mailed once nothing in the row stops it (not inside the hold, which stops the notice in Gulf Plains' row)", plus the one worked date.

### S3. `cast.md:177`: "a senior's later due date … binds" a city's notice, but the -37 city law row carries no such stop, and the Texas row does not stop a notice for it
- New this round: the cities' stops begin "a notice: a bankruptcy; a senior's later due date not yet passed (Util. Code ch. 182)", and "A bankruptcy and the senior's date bind; the rest are the city's own."
- The -37 municipal law row stops only a bankruptcy, for every act: `"notice": ["bankruptcy_stay"], "disconnect_order": ["bankruptcy_stay"], "disconnect_execute": ["bankruptcy_stay"]` (`battery-37.sql:505`). Kyle answered 2026-11-05 (answers 18, 19) that chapter 182 binds city gas systems (`billing-pipeline-and-charge-composition.md:46`). So if the cast is right that it binds, the design's city law row is missing a binding stop and a city's row that leaves it out would not be refused as looser than law; that is a finding for money, and it is not in "What this family found".
- And the Texas row lists `elderly_due_date_delay` for the order and the cut-off only, not the notice (`battery-37.sql:492`). The cities stop the notice too; Gulf Plains (the Texas row's list, `cast.md:177`) does not. One of the two needs its reason (a senior's bill is not delinquent until the later date, `bills.md:35`, so the core may never reach a notice either way; then say that, and the stop is harmless).
- Fix: add a finding (the city law row omits the binding senior's-date stop, additive), and either put the stop at the order and the cut-off as the Texas row does, or say why the cities stop the notice and the Texas row does not.

### S4. SCN-0231 (e): the blocked decision is asserted against records that cannot hold the rule it rests on
- `:38` says the Jun 10 cut-off decision is **blocked**, naming the debt condition "(built)", and in the next sentence that "Pecan Flat's statement has no place in its row today (finding 9)". The database part is right: `non_disconnectable_debt` is in the fixed list (`tu.sql:56400`, "a carve-out"), and a blocked decision needs no rule citation (design R1).
- But the core decides from the rows it cites, and the design's point is that a decision can be replayed (R5, and "the debts that cannot ground it" as a row term). With no place for "a late penalty alone", a core reading Pecan Flat's row as -37 defines it finds the $6.43 a groundable debt and records the decision **eligible**. A test written against -37 cannot produce (e)'s outcome; the scenario does not say that the outcome waits on finding 9, or where the core reads the setting meanwhile.
- `cast.md:176` still lists "a late penalty alone, its bill paid" in the Debts row for Pecan Flat (and "the same" for Bluebonnet) with no word that it has no code.
- Fix: in (e), say the outcome holds once finding 9 is answered (until then the core has no record to read it from, so the test waits), and add "(no code in the -37 list; finding 9)" to `cast.md:176`.

### S5. SCN-0232 (e) does not say the Jul 2 notice was never sent, so "a new notice is needed" can be wrong
- (b) – (d) are variations of the common Then, which mails the notice on Fri Jul 2 naming Jul 12 (`:52`). (e)'s When is "a clerk keys a notice by hand, mailed Tue Jul 6 and naming Mon Jul 12" (`:49`), not "instead of Jul 2's".
- If the Jul 2 notice also went out, an order and cut-off decision on Jul 12 cite it and the cut-off proceeds on Jul 12; the Jul 6 notice is merely surplus, and "a new notice is needed" (`:57`) is false.
- It also does not say which notice decision the hand-keyed sending cites (built: a sending cites its decision, `:8`).
- Fix: "(e) instead of the Jul 2 mailing, a clerk keys the notice by hand, citing Jul 2's notice decision, mailed Tue Jul 6 and naming Mon Jul 12."

---

## Nits

- **N1.** `cast.md:169`: Bluebonnet's notice cell still says "at least 10 calendar days before the day it names", without "mailed"; `:12` says "the two cities' rows state their days from the mailing". Round 40's Fable N3, not done.
- **N2.** `:75`: on Feb 3 both the plan and the medical hold (Feb 3 – 22) are present, and both stop the notice in Gulf Plains' row. The decision records every condition found and names one as governing (`:8`); say both are recorded and which governs.
- **N3.** `:57`: "The -37 design would let the Jul 6 notice serve from Jul 16 on": by its count of days passed; Fri Jul 16 is still barred by the closed-day rule, so in practice Mon Jul 19 (as the previous text said). Add "(Jul 19, Jul 16 being barred)".
- **N4.** `:12`: "the mailing day is one of the days counted and the named day is not" gives the same count as the usual rule for computing a period (first day excluded, last included: Gov't Code §311.014, which applies to rules adopted under a code) only when both days are working days. They differ for a notice mailed on a non-working day: mailed Sat Feb 6 with 5 working days, this convention gives Mon Feb 15, the usual rule Fri Feb 12. This convention is the later, more protective one, and no scenario mails on a non-working day, so nothing changes now; but "the ordinary reading" overstates it. Say the convention is chosen as the protective one where the two differ.
- **N5.** `:94`, `:113`: a disconnect visit with a photograph but no reading is listed as "not yet written", but as built it cannot be recorded at all: the no-evidence approval is refused where evidence exists (F3e, `tu.sql:57779–57783`), and without that approval the missing reading refuses it (N2b, `tu.sql:60283–60287`). That is a built gap for money, not only a later scenario (round 40's Fable N7, not done). Add a finding.
- **N6.** `cast.md:165`: "The core also mails no notice until the earliest day's **five** working days have run". The row's term is now 6 from the due date (`cast.md:170`); say "until the earliest day's working days (6 from the due date, 5 after delinquency) have run" so the core is not read as counting 5 from the due date.

---

## Checks that passed

- SCN-0234 (g)'s new outcome matches the built guards: an executed visit captures serial and service point [F2e], a match needs no mismatch approval [F2b, F3e], no evidence needs a no-evidence approval of its order naming no visit [F2c, F3b, F3d], the reading is excused by that approval [N2b], the door hanger is still required [N2a].
- SCN-0234 (f) and finding 4: the order must be open when the visit is written, under the order's row lock [F1b] (`tu.sql:57830` comment); a visit is judged by decisions recorded by the arrival [F2h]. "This case's fact; nothing makes it so" and "this stream's reading takes the hour" are now labelled.
- SCN-0233 (d)'s blocked notice on Feb 3 and finding 6's last sentence agree with §7.45(4)(C) ("a deferred payment plan … has not been entered into within five working days after the bill has become delinquent", `tac7-45.txt:259–261`); adding the plan and hold as notice stops is stricter than the Texas row and so allowed.
- The common section's counting paragraph (`:12`) now states the convention, its reasons, and separates the sending-or-delivery question; Ryan's example (June 8 + 10 = June 18) fits it.
- `account-lifecycle.md:306`'s pointer is right: SCN-0232 – 0234 show the Bluebonnet path; Mon Jun 14, 2027 is a workday before a workday.

---

## Verdict: **not ready**

No blocking findings. Five should-fix items, each a sentence or two: S1 and S2 are inconsistencies the round-40 fixes introduced (the forecast hours in SCN-0233; the new notice stop against "mailed then"); S3 is a new claim about binding law that the -37 city row does not carry, with no finding for money; S4 asserts an outcome the -37 records cannot produce without saying it waits on finding 9; S5 leaves (e)'s premise ambiguous. A check of the edits should suffice.

Counts: blocking 0, should-fix 5, nits 6.

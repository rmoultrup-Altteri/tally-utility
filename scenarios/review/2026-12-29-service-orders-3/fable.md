# Review: service orders family, round 24 (narrow confirmation) — Fable (2026-12-29)

Under review: `scenarios/service-orders.md` at 4a82f13 (187 lines), with that commit's edits to `scenarios/cast.md` (l.72), `scenarios/account-lifecycle.md` SCN-0182 (l.68) and the DECISION-LOG entry "2026-12-29 (scenarios, service orders)" (its "Round 23" bullet). Read-only; this file is the only one written. Line numbers are the current file's.

**Verdict: not ready, by one clause.** 1 blocking, 2 should-fix, 8 nits. Every round-23 finding of all three reviewers is fixed or, for a few nits, partly fixed. What remains is new and comes from one fix: the rule "a shut-off always finds more work" was written for a safety shut-off but as worded catches the family's own move-out turn-offs. The two should-fixes are one sentence each.

---

## 1. Round 23's findings: fixed / partial / missing

### Fable (round 23)

| Finding | Status | Evidence (service-orders.md) |
|---|---|---|
| B1 all-or-nothing application contradicted SCN-0207 (b) and SCN-0182 | **fixed** | l.25: consequences "entered as they arise while the order is *awaiting billing action*"; "at most one consequence of each required kind"; "**Completing** is the one checked step". l.21 and item 2 (l.175) agree. SCN-0206 (f) l.55: "the reading stands"; the second $50.00 refused. SCN-0207 (b) l.69: "the final reading and the $50.00 are on the account"; the final bill "issued from the final reading". This now agrees with `account-lifecycle.md` SCN-0182 (b) (l.74 there). DECISION-LOG round-23 bullet records why |
| S1 Bluebonnet's setting contradicted SCN-0182; not in cast | **fixed** | `account-lifecycle.md` l.68: BB-32 "asks for the gas off that evening, after it has moved its things out"; `cast.md` l.72 carries the setting, marked invented. No other scenario file bills Bluebonnet's $25.00 (grep of `scenarios/*.md`) |
| S2 the customer's requested time not a recorded value | **fixed** | l.26 (entered with the order, corrected only with a reason; "Built: the request is a date only", true: `requested_date date`, tu.sql l.4498); SCN-0207 (b) refuses the edit to "any time Jun 4" (l.65, l.69); item 5 (l.178) has the request and the setting's go-live check |
| S3 ownership undefined for orders naming no meter or customer | **fixed** | l.25: an order that brings a reading names its meter, one that brings a charge its customer, "added at the finish where its type did not need them". SCN-0206 Given l.47 names M-5105; SCN-0211 (a) l.128 names GP-28 and the meter; item 3. Compatible with the built checks, which require referents and forbid none (tu.sql l.4520 – 4522). Residue: N3 |
| S4 "takes the link over" on a frozen row; no exit for an order an exception names | **fixed** | l.29: "The resolution stays frozen (built) and keeps naming it; readers follow the replacement link"; a supervisor's cancel with a reason; SCN-0212 (d), (e); items 4, 6. Two residues: S1, S2 below |
| S5 SCN-0213 settled who pays the $5.00 | **fixed** | SCN-0213 rebuilt (l.157 – 168): the fee rule is SCN-0140's, cited with its status (settled by rule 2026-11-25, with Kyle, K-20); the re-read is two days after the reading, so (a) 4,486 proves the read wrong and (b) 4,514 confirms it; the inconclusive case is gone. "Does not use up a free one" is SCN-0140's settled point (`gas-cost-zones-and-reads.md` l.263). Arithmetic: 4,486 − 4,431 = 55 Ccf; a rollover would be 10,000 − 4,512 + 4,486 = 9,974 Ccf; Mon May 17, Tue May 18, Wed May 19, 2027 are right, and Pecan Flat bills on the 20th (`cast.md` l.135). Residue: N4, N5 |
| S6 a follow-up no longer needed could not close | **fixed** | l.24 "A supervisor may close the need with a reason"; SCN-0211 (e) l.135; item 7. The read is now "a finding of more work, no child completed, and the need not closed" |
| N1 "asks for, and gets" | **fixed** | l.35; `cast.md` l.72 |
| N2 hold from *in progress* then cancelled or superseded | **fixed** | l.20, last sentence |
| N3, N4 SCN-0213's void path and the June cycle reading | **fixed** (moot) | the re-read is now before the bill and before the next cycle reading |
| N5 item 9 and the hold's interrupted status | **fixed** | l.182; l.20, item 5 |
| N6 the finish record states the shut-off | **fixed** | l.24, SCN-0211 (a) l.128, item 7 |
| N7 an existing order named as the follow-up | **fixed** | l.24 "(or an open order already entered is named as the follow-up)". Residue: N8 |
| N8 a charge found after completion | **fixed** | l.25 last sentence; item 2 |

### Opus (round 23)

| Finding | Status | Evidence |
|---|---|---|
| S1 one step held back the final reading | **fixed** | as Fable B1. SCN-0213 (b) l.168 "keyed naming the order …; then completed" now matches the rule |
| S2.1 no way to end a finding | **fixed** | as Fable S6 |
| S2.2 the finding not tied to the shut-off | **fixed, too widely** | l.24 "Work that shut off an active account's service always finds more work (its restore)"; l.132; item 7. The wording catches turn-offs the customer asked for: **B1 below** |
| S2.3 several children ("any child completed" clears the need) | **missing** | l.24 still "no child of the order completed". Opus called it smaller; N7 |
| S3 "a disconnect's charges cite the collections decision" (false) | **fixed** | l.10: the clause is gone; what remains ("it cites its collections decision, and no other order cites one") is the order's own citation, which is built (tu.sql l.57642 comment, [A1]) |
| S4 SCN-0213 ignored SCN-0140; one purpose for a customer's re-read | **fixed / partial** | SCN-0140 cited (l.157, l.159, l.160) and its rule used. Purposes still differ: SCN-0213 "dispute recheck" (as SCN-0140), SCN-0209 l.103 "special request": N5 |
| N1 "the same visit" has no record | **partial** | l.20 now "only the same day, the technician's word recorded"; SCN-0209 (e) l.105 still says "resumes only on that visit": N6 |
| N2 "no work done" is a person's word | **fixed** | l.19 "(turned away at the door), with a reason"; l.20 for a hold |
| N3 a requested evening visit worked in office hours | **fixed** | l.35 "asks for, and gets" |
| N4 rollover; two mechanisms for "wrong" | **fixed** | l.167: rollover ruled out by the figure; "The order records 'city's read wrong'" from the record |
| N5 a follow-up at its parent's premise | **fixed** | l.24; item 7 |
| N6 a change-out's reading; a charge on a premise-only order | **fixed** | l.25 (change-out "not yet written"; the leak check names the customer it served) |

### Codex (round 23)

| Finding | Status | Evidence |
|---|---|---|
| B1 a replacement neither kept the resolution's conditions nor explained the frozen row | **fixed** | l.29: superseded "only by an order that itself meets the resolution's conditions (the same meter, a kind that reads or works the meter, already sent out)"; the row stays frozen and is read through the replacement link; SCN-0212 (e) l.155 is the refusing case; item 6. One gap in the chain: S1 below |
| S1 the inconclusive re-read's fee | **fixed** | as Fable S5 ((b) now shows the reading right; the inconclusive branch is dropped, not listed as deferred: N4) |
| S2 the supervisor's exit could forgive a charge | **fixed** | l.21: only "a **reading** that cannot be brought"; "An owed charge is never left out this way"; item 2 |
| S3 SCN-0182 | **fixed** | as Fable S1 |
| S4 SCN-0207 (b) under the atomic rule | **fixed** | as Fable B1 |
| S5 a replacing reading asked to name two orders | **fixed** | l.25: "A reading that later replaces it is brought by its own order and names that one; the first order's reading is followed to its replacement by the reading's own replacement pointer"; item 3. SCN-0213 (a) is an instance (the re-read names its order and replaces the cycle reading). Residue: N2 |

---

## 2. Blocking

### B1. "A shut-off always finds more work (its restore)" catches the turn-offs a customer asks for, so SCN-0207, SCN-0208 (c) and SCN-0182 could not finish as written

*Where:* l.24 ("Work that shut off an active account's service always finds more work (its restore)"), l.25 ("work that shut the service off, its turn-off reading"), item 7 l.180 ("a shut-off always finds more work", with no qualifier at all); against SCN-0207 (a) l.68, SCN-0208 (c) l.89, `account-lifecycle.md` SCN-0182 and SCN-0190.

The rule was added for Opus's point that a leak check could record a turn-off reading with the finding "no more work". As worded it is not limited to a safety shut-off:

- **SCN-0207 (a).** The technician "turns the gas off at 5:40 p.m." on BB-48's move-out. BB-48's account is active at that moment (it goes *final billed* only when the final bill is issued; `account-lifecycle.md` l.73 has BB-32 final billed the day after the turn-off, and l.6 there: "A shut-off alone never ends a holding"). So under l.24 the final-reading order must find more work, enter a restore order in the same step, and then read "needs follow-up" until a supervisor closes the need. The scenario has none of that, and none is wanted: nobody is owed a restore.
- **SCN-0208 (c)** (the gas turned off again at BB-49's request) and **SCN-0182** (BB-32's evening turn-off) are the same case.
- **A seasonal turn-off** (a built order type; `account-lifecycle.md` SCN-0190) would have to enter October's turn-on order in May.
- **Two readings.** l.25's list requires "a final reading, its reading" and "work that shut the service off, its turn-off reading". A final-reading order that also turns the gas off (SCN-0207) would, read literally, need two readings of the same dial, and "at most one of each required kind" does not say they are one.

Item 7 goes to the money stream as written; a guard built from it refuses the family's own ordinary path.

*Fix (bookkeeping, settled by rule; one clause in l.24 and in item 7):* the rule is for a shut-off the customer did not ask for and that is not a disconnection for non-payment: "work that shut the service off other than at the customer's request (a safety shut-off) always finds more work". And in l.25: the turn-off reading is required where the order brings no other reading; a final reading taken at the turn-off is that reading.

---

## 3. Should-fix

### S1. The protection of an exception's order stops at the first replacement

*Where:* l.29, SCN-0212 (e) l.155, items 4 and 6.

l.29 protects "an order named by an exception's resolution": it is superseded only by a qualifying order and cancelled only by a supervisor. Once it is superseded, the frozen resolution still names the old order, and the replacement is reached only "by following the link". Nothing says the replacement then carries the same two protections. So in SCN-0212 (e), after the test supersedes the re-read on Apr 22, a clerk may cancel the test with an ordinary reason (the table allows *dispatched* → *cancelled*), or supersede it with any order for the same premise. That is the hole Codex's blocking finding described, one step further on.

*Fix:* one sentence: the rules hold for whichever order currently carries the resolution, the one named or the last in its chain of replacements. Add the cancel of the test to SCN-0212 (e) as a refusal.

### S2. "Raises a new exception on the reading" is refused by the built guard once that reading has been billed

*Where:* l.29, SCN-0212 (d) l.154, item 4 l.177.

The whole point of the resolution is to free the reading to be approved and billed (SCN-0212 (a) l.151). The built guard refuses a new exception on a reading that is locked by its bill: tu.sql l.17149 – 17151, "a problem found now is corrected with a replacement reading, not an exception on the billed one (CI-012)". In SCN-0212 (d) the cancel comes half an hour after the resolution, so the reading may not yet be billed and the scenario can stand; but the rule and item 4 are general, and in the usual case (the visit found impossible days later) the bill has gone out.

*Fix:* say both halves: a new exception while the reading is not yet billed; once billed, the question is recorded against the bill (a supervisor's note that it went out unchecked, or `meters-and-readings.md`'s path for a billed reading found doubtful), not as an exception the database refuses. Item 4 goes to rates as well as money for this (the heading sends only items 3 and 8 there).

---

## 4. Nits

- **N1.** l.25 "At most one consequence of each required kind names an order": say "not counting a voided charge or a replaced reading". A $50.00 keyed as $55.00, voided and keyed again would otherwise be refused (built charge statuses include *void*, tu.sql l.1478).
- **N2.** l.25 "A reading that later replaces it is brought by its own order and names that one": a correction with no visit (a typo fixed by a clerk, `meters-and-readings.md` SCN-0200 (f)) has no order of its own. Say it names none, and is still reached by the replacement pointer.
- **N3.** SCN-0213 (b) l.168: the $5.00 names a re-read order, which by its type names only a meter. By l.25 it must name its customer; say the order names PF-20.
- **N4.** SCN-0213: the March re-read is "its first request of the year: free", but (b)'s "second request" needs March's read to have been confirmed right (a request that finds the city wrong does not use up the free one). Say so. And list the inconclusive re-read (one taken too late to show the old read right or wrong) under "Not yet written", since it was dropped, not settled.
- **N5.** The purpose of a customer's re-read still differs: *dispute recheck* in SCN-0213 and SCN-0140, *special request* in SCN-0209 l.103. If the difference is meant (Bluebonnet's is not a dispute), say so in SCN-0209. Also SCN-0213 (a) cites "SCN-0199's replacement path"; the replacement before billing is `meters-and-readings.md` SCN-0200 (c).
- **N6.** SCN-0209 (e) l.105 "resumes only on that visit" should match l.20's "only the same day".
- **N7.** l.24 "no child of the order completed": where a finding needs two pieces of work, one completed child clears the need (Opus round 23, S2.3, not taken). "Every child the finding needs is completed, replaced or closed."
- **N8.** l.24 "an open order already entered": "open" reads as the status *open*, and SCN-0210 (c)'s test order is *scheduled*. Say "an order not yet worked". Also `cast.md` l.74 (the relight's "$30 after hours") does not say that the same setting governs it; l.35 implies it does.

---

## 5. Checked, with no finding

- The built claims the fixes added or kept: the request is a date only (tu.sql l.4498); the three referent checks require and do not forbid (l.4520 – 4522), so a turn-on may name a meter and a leak check a customer today; *dispute recheck*, *special request*, *audit*, *turn on*, *turn off* are built purposes (l.3582); a resolved exception is frozen and the last definition of `enforce_read_validation_exception` is the one at l.17135; `enforce_adhoc_charge_decision` (l.57158) is no longer contradicted by l.10.
- The table against the changed scenarios: SCN-0206 (f), 0207 (b), 0211 (e), 0212 (d), (e) and 0213 make only moves the table and the rules under it allow, apart from B1.
- SCN-0182's one-clause edit changes none of its figures or dates, and its (b) and (c) agree with SCN-0207 (b)'s "otherwise as SCN-0182 (b) – (c)".
- No new money or law rule is asserted: the fee rule in SCN-0213 is SCN-0140's, cited with its status; forgiving a fee stays open with Kyle; the settings are marked invented.
- The DECISION-LOG "Round 23" bullet matches the file (its first paragraph's "applied in one step" is corrected by the bullet beneath it).

**Verdict: not ready** — B1 is a one-clause fix in l.24, l.25 and item 7; S1 and S2 are a sentence each. No further full round is needed: a check of those three edits is enough.

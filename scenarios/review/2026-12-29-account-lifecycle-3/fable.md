# Fable review, round 28 (narrow confirmation): account's life, SCN-0214 – 0219 (2026-12-29)

**Verdict: ready**, on condition that the one should-fix below (a two-clause edit in SCN-0215) is applied; it needs no further round. No blocking finding. One should-fix, eight nits.

Checked: commit `954255b` (`scenarios/account-lifecycle.md` lines 252 – 371, `scenarios/cast.md`) against the three round-27 reports, the last definitions in `sql/tu.sql`, and the scenarios it cites. `AL` = `scenarios/account-lifecycle.md`; `tu` = `sql/tu.sql`.

## The disputed finding (Opus round 27, S2: "a disconnection's turn-off reading is not built")

**Rightly declined; the author is correct.** v5.4.2-34 added `service_order_field_visits.final_reading_id` (tu 60144; its comment, tu 60147 – 60148: "The final read at an executed disconnect, of the order's meter; required unless the visit has the supervisor's no-evidence approval"). `enforce_visit_notice_and_read` (the only definition, tu 60220 – 60291) requires an executed disconnect visit to cite either that reading (purpose `final_read` or `turn_off`, active, of the order's meter, on the visit's UTC day: tu 60269 – 60283) or the supervisor's no-evidence approval (tu 60284 – 60288). The door hanger is required unless the utility's setting says otherwise (tu 60262 – 60267). Opus read the -26 table definition and missed the -34 column. The preamble's new wording (AL 254: "an executed field visit citing its final reading (or a supervisor's no-evidence approval) and, where the utility's setting requires one, the door hanger") matches the built function exactly, and also answers Codex's nit 12.

## Round-27 findings: status

| Finding | Status | Evidence |
|---|---|---|
| **Blocking: SCN-0218 gave Bluebonnet a shelter it does not have** (Opus B1, Fable B1, Codex 1) | **Fixed** | The scenario now follows Bluebonnet's rule: the penalty posts Jun 2, the deposit pays the disputed bill, its penalty and the final bill, a credit is refunded if the customer wins ((c)); no Kyle question. The preamble's shelter sentence is corrected (AL 254), item 16 is restated as "nothing stops an account closing with a dispute open", and a closing bullet leaves the sheltering regimes unwritten. The May bill now has a taxable breakdown. Arithmetic below. |
| **Blocking (Codex 2): SCN-0217's provisional kept the deposit at the cut-off, against SCN-0190** | **Fixed** | The provisional now applies the deposit at the cut-off by the tariff's words, as SCN-0190 (AL 216); the other reading is worked ($202.73, $47.27); the question carries its evidence. |
| SCN-0214 (b) "unapplied by the void" (Opus S1, Fable S2, Codex 3) | **Fixed** | Status line, rule and (b) now say the void leaves the payment on the voided bill and the core moves it; matches `bills.md` line 12 and `cash.md` SCN-0089. |
| SCN-0214: the buyer, the reading's mark, the order (Fable S3, Opus N9) | **Fixed** | The buyer "has not yet applied"; the reading is released by the void, its move-out mark withdrawn with a reason, the order stays completed. |
| SCN-0214: no deposit variant (Opus S8, Fable S3, Codex 8) | **Rightly deferred** | Listed under "Not yet written", with the money question named. Opus offered this as an acceptable fix. |
| SCN-0215: penalty, cut-off charge, collections amount (Fable S8) | **Fixed** | $88.20 is marked provisional, $93.82 given for the other answer, the $20 cut-off charge not charged (SCN-0183's reading), the whole $88.20 sent on Jul 31, the Aug 1 penalty tied to SCN-0183 (c). |
| SCN-0215: both of SCN-0084's open questions (Opus S3) | **Partial** | See S1 below. |
| SCN-0216: the rule fails the family's normal next-day final bill (Fable S1) | **Fixed** | Case (d) added; the proposal rests the evidence on the holding's end; item 14 carries the common case. One wording point, N1. |
| SCN-0216: the "proposed refusal" did not follow from the date check (Codex 4) | **Fixed** | Now "the core's error, which a test catches; the database's check is only that the evidence falls between the deposit's posting and the due date", which is the built predicate (tu 36141 – 36145). |
| SCN-0217: the holding ended on the customer's word (Opus S4, Fable S6, Codex 7) | **Fixed** | The general rule is gone; the rule is "the holding ends at the move-out", and here the notice, the move-out and the period's end are the same day, Jun 15, so nothing is dated back. |
| SCN-0217: the Kyle question's evidence, the reconnection consequence, the other figures (Fable S7, Opus N5) | **Fixed** | All three are in the Open (Kyle) and "The other reading" bullets. The return reason exists (tu 31560). |
| SCN-0218 (b): Bluebonnet's collections day missing from the cast (Opus S5, Fable N6) | **Fixed** | `cast.md` §2: 45 days after the final bill's due date, invented. Used in SCN-0217 (b). |
| SCN-0218: the penalty on the disputed May bill (Opus S6, Fable B1, Codex 1) | **Fixed** | $9.62, posted Wed Jun 2, carried through (a). |
| SCN-0218: a customer-winning dispute (Codex 8) | **Fixed** | Case (c). See N3 for a missing cross-reference. |
| SCN-0219 (c) contradicted the load-before-go-live proposal (Opus S7, Fable S4, Codex 5) | **Fixed** | GP-31 is created active and closed the same day with a reason; the rule cites -33's closing of loads after go-live (built for program enrollments, tu 58632 – 58640, cited as precedent, which is fair). See N4. |
| SCN-0219 (b): "nothing will ever move it"; "must arrive settled" (Fable S5, Codex 6, Opus N2, N3) | **Fixed** | Now "can still be refunded by its own events, but nothing will ever check it again"; the proposal is an end-of-load check, or the account loaded final billed. Item 15 matches. |
| Nits: Aug 2 a Sunday; "at or after" 7:00 p.m.; the §7.45 quote cut short; "SCN-0184's pattern"; "a move-out is a disconnection" unmarked; GP-30's $150; "holds the house" to Jun 16; item 15 and the old dates; cast rows' deposit dates | **Fixed** | Mon Aug 3, 2026 is right. The quote now matches the law text (`tac7-45.txt` 418 – 421). The reading is marked as this stream's. GP-30's deposit is $200. |

## Arithmetic and dates of the new figures (all correct)

- **SCN-0218.** May bill: $95.00; city 1% $0.95; district 0.25% 0.2375, $0.24: **$96.19** ✓. Issued Sun May 16 + 15 days = Mon May 31, Memorial Day, so due Tue Jun 1 ✓; penalty Wed Jun 2 ✓. Penalty: 10% × $95.00 = $9.50 (on the tariff-priced lines, not the tax, as the cast says); city 0.0950, $0.10 (half-up); district 0.02375, $0.02: **$9.62** ✓. 96.19 + 9.62 + 46.15 = **$151.96** ✓; 250.00 − 151.96 = **$98.04** ✓. Mon Jul 12 ✓.
- **SCN-0217.** 88.40 + 73.15 = $161.55 ✓; 250.00 − 161.55 = **$88.45** ✓. Final bill $41.18 unchanged ✓. Other reading: 161.55 + 41.18 = $202.73, refund $47.27 ✓. Due Thu Jul 1 + 45 days = **Sun Aug 15** ✓ (a Sunday sending has the family's precedent: SCN-0183, Sun Jan 31).
- **SCN-0215.** 10% × $56.20 = $5.62; 88.20 + 5.62 = **$93.82** ✓. Jul 1 + 30 = Sat Jul 31 ✓.
- **SCN-0216.** Mon Aug 3, 2026 ✓; Sat Jun 12, 2027 ✓; 7:00 p.m. CDT = 00:00 UTC ✓.

## New contradictions introduced by the edits

None that blocks. Checked and consistent: SCN-0217's provisional with SCN-0190 (a) (same words, same reading, the unbilled gas billed afterwards); SCN-0218 with `disputes.md` SCN-0178, `cast.md` §2 ("Bill disputes", "Late penalty": the penalty carries every tax the gas carries), `deposits.md` SCN-0009 (net position) and the status table (closed only with no open dispute); SCN-0219 (c) with the proposal at AL 21; SCN-0216's proposal with the built date check.

---

## Blocking

None.

## Should-fix

### S1. SCN-0215 still names only one of the two open questions its total depends on (AL 273, 281 – 282)

`cash.md` SCN-0084 (line 100) leaves open what Pecan Flat's "insufficient-funds late fee $20 if after the 10th" means: charged when the check comes back after the 10th (this stream's reading), or charged whenever the check is not made good by the 10th. SCN-0215 (a) uses the first reading ("before the 10th, so no $20.00 late fee") without marking it, and in (b) the customer pays nothing, so the 10th passes with the check not made good. Under the second reading $20.00 more is owed from Jul 10 and the amount sent to collections on Jul 31 is **$108.20**, not $88.20 ($113.82 with the penalty). The new text in (b) deals with a different $20, the cut-off service charge of SCN-0183, which may make a reader think this one is covered. Opus's round-27 S3 asked for exactly this; it is half done.

**Fix:** in the status line add the second question ("and whether the $20 insufficient-funds fee is owed when a check is not made good by the 10th"); in (b) add one clause: "under SCN-0084's other reading of the insufficient-funds fee, $20.00 more from Jul 10: $108.20 sent".

## Nits

- **N1.** SCN-0216, the proposal's interim (AL 300): "a business date recorded with the status change, naming the move-out day". In (d) that would give the move to final billed a business date of Jun 11, a day before its final bill exists, against the status's own meaning (AL 18: "its last premise's final bill has been issued") and SCN-0181 (d) ("end of Feb 12 … final billed"). Say that the recorded day is the day service ended, kept beside the change, not the day the status took effect; or drop the interim and leave only the holding's end.
- **N2.** SCN-0218, penalty bullet (AL 327): "taxed as SCN-0033" shows only the city tax (the reference bill predates the district). The district's share rests on the cast's "carries every tax the gas on that bill carries" (`tax.md` SCN-0104 (b)); cite that too.
- **N3.** SCN-0218 (c) (AL 330): a bill paid from a deposit and later voided already has a worked scenario, `deposits.md` SCN-0029 ("A final bill paid from the deposit is later voided: the customer is owed the difference"). Cite it for how the deposit's application leaves the voided bill; the "Not yet written" entry on a cancelled move-out with a deposit applied could point to it as well.
- **N4.** SCN-0219 (c) (AL 345): "created active and closed the same day". Say which allowed move this is: the table's active → closed is for "an account that never held a premise" (AL 16), which GP-31 fits only as "never held one on the platform". One clause removes the doubt (the alternative is active → final billed → closed).
- **N5.** `cast.md` §2, the new collections row cites "SCN-0217, 0218"; SCN-0218 no longer uses the day (its (b) now closes on Jul 12). Cite SCN-0217 only.
- **N6.** SCN-0217 (a) (AL 311): add SCN-0190's clause that the gas used May 16 – Jun 14 is not yet billed on Jun 14 and so is not "owed" that day; (b) shows it, but (a) is where a reader asks.
- **N7.** Cast row BB-52 still lacks its start of service and the deposit returned after twelve good months (Opus round-27 N6, the one part not done).
- **N8.** Outside this round's object, unchanged: SCN-0183's status line (AL 80) still says the collections patch is "in review" and "no late-fee rule is built"; the common section (AL 11) still says "after" 6 p.m. / 7 p.m. where the new text correctly says "at or after".

## Counts

- Blocking: **0**
- Should-fix: **1**
- Nit: **8**

**Verdict: ready**, with S1 applied (no further round needed for it).

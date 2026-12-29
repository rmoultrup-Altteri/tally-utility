# Review: account's life, SCN-0214 – 0219, round 28 (narrow confirmation) — Opus (2026-12-29)

Object: commit `954255b` (`scenarios/account-lifecycle.md`, `scenarios/cast.md`). Line numbers below are the file as committed at `954255b` (`AL` = account-lifecycle.md; `tu` = sql/tu.sql, last definitions).

## The disputed finding: a disconnection's turn-off reading (Opus round 27 S2)

**The author is right; my round-27 S2 was wrong.** v5.4.2-34 added `service_order_field_visits.final_reading_id` (tu 60144; COMMENT 60147: "The final read at an executed disconnect, of the order's meter; required unless the visit has the supervisor's no-evidence approval"). `enforce_visit_notice_and_read` (tu 60220 – 60295) requires it on an executed disconnect visit: it must be a `final_read` or `turn_off` reading of the order's meter, active, dated the visit's UTC day (60269 – 60282), or else the visit must carry `no_evidence_approval_id` (60283 – 60287). It is written once (60230). I looked only at the base table definition (56827 – 56849) in round 27 and missed the later `ALTER TABLE`. Rightly declined. The new preamble wording (AL 254: "an executed field visit citing its final reading (or a supervisor's no-evidence approval) and, where the utility's setting requires one, the door hanger") matches the trigger exactly, and also settles Codex nit 12.

## Round-27 findings, one by one

### Blocking

| Finding | Status | Evidence |
|---|---|---|
| Opus B1 / Fable B1 / Codex 1: SCN-0218 gave Bluebonnet a shelter its rule does not have | **Fixed** | Preamble (AL 254) now: a determination shelters "from the acts its rule lists, and only those … Bluebonnet's rule stops disconnection and credit reporting only". SCN-0218's Status and Rule (AL 319 – 320) follow the tariff ("should still be paid", penalty posts, "credits anything shown to have been paid in error"); the deposit pays the disputed bill and its penalty (a); a win for the customer is now (c), refunded as a credit. The Kyle question is withdrawn (settled by the tariff, as Ryan's 2026-11-22 rule). Item 16 is now just "nothing stops a close with a dispute open". The sheltered case at other regimes is parked (AL 332). Matches `disputes.md` SCN-0178 and `dispute_tariff.brenham.yaml`. |
| Codex 2: SCN-0217's provisional kept the whole deposit at the cut-off, against SCN-0190 | **Fixed** | (a) now applies the deposit at the cut-off "by the tariff's words, as SCN-0190" (AL 304), $161.55 paid and $88.45 refunded; the other reading is worked ($202.73 / $47.27). Consistent with SCN-0190 (a)'s provisional. |

### Should-fix

| Finding | Status | Evidence |
|---|---|---|
| Opus S1 / Fable S2 / Codex 3: "unapplied by the void" | **Fixed** | SCN-0214 Status (AL 258) and (b) (AL 268): the void leaves the $46.15 on the voided bill; the core undoes the application and applies it to the regular bill; "moving the payment" is in the Core list. |
| Opus S2: turn-off reading not built | **Rightly declined** | See above. |
| Opus S3: the $20 returned-check late fee and the 10% penalty both open in SCN-0084 | **Partial** | The 10% penalty is now provisional both ways ($88.20 / $93.82). The $20 returned-check **late fee** is not: (a) still says "before the 10th, so no $20.00 late fee" as settled, and the Status line names only the penalty. See new should-fix S1 below. (Note: (b)'s new sentence about "the $20 service charge of the 10th" is the separate cut-off charge, Fable S8; it does not answer this.) |
| Opus S4 / Fable S6 / Codex 7: the holding ends on the customer's word | **Fixed** | The Given now has BB-53 phone on Tue Jun 15, moving out that day (AL 306); the holding ends Jun 15 "(the move-out notice that day; the meter is off)" (AL 312). No date is backdated on anyone's say-so; the general rule is gone from the Rule line (AL 304: "the holding ends at the move-out"). |
| Opus S5 / Fable N6: Bluebonnet's collections day missing | **Fixed** | `cast.md` §2 adds "sent to collections 45 days after the final bill's due date (invented)", citing Ryan 2026-12-17. Used in SCN-0217 (b). |
| Opus S6: the penalty on the disputed May bill | **Fixed** | SCN-0218 now states the bill's lines ($95.00 before tax; $96.19) and posts the penalty on Wed Jun 2 ($9.62), carried into (a). Arithmetic below. Also meets Codex 1's "lacks the taxable line breakdown". |
| Opus S7 / Fable S4 / Codex 5: GP-31 through a history load after go-live | **Fixed, with one new mismatch** | SCN-0219 Rule and (c) (AL 337, 346): GP-31 is created active and closed the same day, with a reason naming its old dates; the load window is not reopened (cites -33). But see new should-fix S2: the status table does not allow active → closed for this account. |
| Opus S8 / Fable S3 / Codex 8: the cancelled move-out tested only without a deposit or a buyer | **Fixed (deferred as allowed)** | The buyer "has not yet applied" (AL 261). The deposit and buyer variants are listed under "Not yet written here" (AL 371), with the money question named. Codex's "dispute decided for the customer" is now SCN-0218 (c). |
| Fable S1 / Codex 4: SCN-0216's rule fails the family's next-day final bill; a business date alone does not refuse Jun 12 | **Fixed** | (d) added, the common case (AL 292, 298); item 14 carries it. The Proposed (AL 299) rests the evidence on the holding's end or a business date, and makes a Jun 12 due date (c) "the core's error, which a test catches; the database's check is only that the evidence falls between the deposit's posting and the due date", which answers Codex 4. |
| Fable S5 / Codex 6 / Opus N2, N3: "nothing will ever move it"; "must arrive settled" | **Fixed** | SCN-0219 (b) (AL 345): can still be refunded by its own events; nothing checks it again. Proposed: a check at the end of the load, a deposit born held and refunded in the same load, or the account loaded final billed. Item 15 reworded. |
| Fable S7: SCN-0217's Kyle question lacked its evidence; other outcome unworked | **Fixed** | AL 314: the tariff's own words, Pecan Flat's top-up "after a second disconnection for nonpayment" (checked: `cast.md` §1), the built return reason `days_after_disconnection` (tu 31560), the reconnection consequence, and §7.45. Other reading worked (AL 313). |
| Fable S8: SCN-0215 penalty, cut-off charge, collections amount silently left out | **Fixed** | (a) $88.20 provisional / $93.82; (b) the $20 cut-off charge not charged (SCN-0183's provisional reading), **$88.20** to collections Sat Jul 31, the penalty base tied to SCN-0084's open question. |

### Nits (round 27)

All three reviewers' nits are applied: Aug 3, 2026 (a Monday ✓); "at or after 7:00 p.m." (AL 297, item 14); "as SCN-0190 (b)" for the Gulf Plains deposit figures (checked: SCN-0190 (b) is GP-21's refund with interest); the move-out as a disconnection marked "this stream's reading"; GP-30's deposit $200; the whole §7.45(5)(F)(i) sentence quoted; cast rows carry deposits and posting dates in Notes; item 15 carries the lost old dates; the status table's "-26, mirrored"; the final reading's mark withdrawn, the order left completed (SCN-0214 Rule); "holds the house" / vacant from Jun 16 now consistent; the door hanger qualified by the setting.

## Arithmetic and dates of the new figures

- **SCN-0218 May bill:** $95.00 + city 1% $0.95 + district 0.25% 0.2375 → $0.24 = **$96.19** ✓. Issued Sun May 16, 2027 ✓; due May 31, which is Memorial Day (last Monday of May 2027) → Tue Jun 1 ✓; penalty Wed Jun 2 ✓.
- **Penalty:** Bluebonnet's rule (`cast.md` §2): 10% on the tariff-priced lines, taxed with every tax the gas on that bill carries. 10% × $95.00 = **$9.50**; city 0.0950 → $0.10; district 0.02375 → 0.0238 → $0.02: **$9.62** ✓ (assumes all $95.00 is tariff-priced lines, which the Given implies; no fee on the May bill).
- **(a):** 96.19 + 9.62 + 46.15 = **$151.96** ✓; 250.00 − 151.96 = **$98.04** ✓. Mon Jun 14 ✓; Mon Jul 12, 2027 ✓.
- **SCN-0217:** 250.00 − 161.55 = **$88.45** ✓; $41.18, $202.73, $47.27 unchanged ✓. Final bill due Thu Jul 1 + 45 days = **Sun Aug 15** ✓.
- **SCN-0215:** 88.20 + 5.62 = **$93.82** ✓; Jul 1 + 30 = **Sat Jul 31** ✓ (Pecan Flat's holiday-does-not-move rule).

## New findings

### Blocking

None.

### Should-fix

**S1. SCN-0215 (a) still settles the $20 returned-check late fee on one reading of an open question (carried from round 27 S3, part not applied).**
- **Where:** AL 281 ("before the 10th, so no $20.00 late fee: **$88.20** owed, provisionally"); Status line AL 273 names only the 10% question.
- **Evidence:** `cash.md` SCN-0084 leaves open with Kyle whether Pecan Flat's "$20 late fee if after the 10th" (`cast.md` §1, returned check) means "the check comes back after the 10th" (this stream's reading) or "not made good by the 10th". Under the second, PF-21, which pays nothing more in (b), owes it from Sat Jul 10. This is a different charge from the cut-off's $20 service charge that (b) now addresses.
- **Fix:** name the question in the Status line ("Open (Kyle, as SCN-0084): … and whether the $20 late fee is owed once the check is not made good by the 10th; provisionally not"), and in (b): "if it is, $20.00 more from Jul 10: **$108.20** sent to collections (**$113.82** with the penalty)".

**S2. SCN-0219 (c)'s new path, active → closed, is not a move the status table allows for this account.**
- **Where:** AL 337 (Rule: "created active and closed the ordinary way") and AL 346 ((c): "created active and closed the same day"), against the status table (AL 15: active leaves to "closed, for an account that never held a premise, once any deposit is settled (an applicant who withdraws or is refused)"; AL 19: closed enters from "active (never held a premise)").
- **Why it matters:** GP-31 held a premise (it "left in 2024"); on the platform it never did. Read literally the table's exception covers it, but its stated meaning (an applicant who withdraws or is refused) does not, and the ordinary path for a past customer is active → final billed → closed. A test written from the table and one written from (c) would disagree on whether the core may make this move.
- **Fix:** extend the active → closed exception in the table to "or a past customer found after go-live, entered only to record it (SCN-0219 (c))", or route (c) through final billed. One sentence either way.

### Nits

- **N1.** SCN-0218 (c) (AL 330): the May bill is voided and rebilled lower, but the deposit's application on it stays on the voided bill until the core moves it (`bills.md` 12; SCN-0198 (c) for a deposit's application), the same point fixed in SCN-0214 (b). Say: the core moves the deposit's application to the rebill, and what it no longer covers is the credit refunded.
- **N2.** SCN-0218's last bullet (AL 332): "a rule that stops the deposit's use". The built vocabulary of what a shelter stops (`dispute_blocks`, tu 52054 – 52059) has no such act: notice, disconnection order and execution, late fee, collections referral, credit reporting. Say instead "a rule that shelters the amount from payment (its must-pay amount less than the bill, as §7.45's)", so it does not imply a block code that does not exist.
- **N3.** The common section (AL 10) still says a change "keyed **after** 6 p.m. Central (7 p.m. in summer) counts as the next day"; the new text (AL 297, item 14) says "at or after". Bring AL 10 in line.
- **N4.** `cast.md` §2's new row: Bluebonnet's collections day can fall on a weekend (SCN-0217's is Sun Aug 15). Pecan Flat's row says a holiday does not move it; Bluebonnet's says nothing, while Bluebonnet does move weekend due dates. Say whether it moves (invented either way).
- **N5.** SCN-0214 Rule (AL 259): "its mark as a move-out reading is withdrawn". The reading may carry two marks: `reading_purpose = 'final_read'` from the final-reading order, and `is_service_transition` only if a next holder was named (none here, since the buyer had not applied). Name which is withdrawn.

## Counts and verdict

- Blocking: **0**
- Should-fix: **2** (S1 the open $20 late fee; S2 active → closed for GP-31 against the table)
- Nit: **5**

Every round-27 blocking finding of all three reviewers is fixed; every should-fix is fixed or rightly declined except the late-fee half of Opus S3. The two should-fix items are one-sentence edits that need no further round.

**Verdict: ready** once S1 and S2 are applied (no re-review needed for them).

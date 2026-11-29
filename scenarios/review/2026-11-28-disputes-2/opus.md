# Review: SCN-0180 (a payment on a disputed bill), round 12 — Opus

Scope: `scenarios/disputes.md` lines 224–246 (SCN-0180), the pointer edits in the disputes intro (line 3), `scenarios/cash.md` line 3, `scenarios/README.md` (commit fb72d25). Read against SCN-0174/0176/0178/0169, `backbilling.md` SCN-0058, `cash.md` SCN-0081/0089/0091/0092, `cast.md` §1–2, -23, -25 (header and readers), -26 (grep only), AC-56, GBM `application/kyle-decisions-2026-11-05-scenario-batch-2.md` row 16, 16 TAC §7.45(6)(D), DECISION-LOG 2026-11-28 entries, the board's notes to money.

## Arithmetic and dates (check 1): all correct

- Weekdays: Fri Nov 20, Wed Nov 25, Mon Nov 30, Tue Dec 1, Wed Dec 2, Thu Dec 10, Sun Dec 20, Tue Dec 22, Mon Dec 28, Fri Jan 1, Sat Jan 2, Sun Jan 10, Mon Jan 18 (Nov 20 + 59 days, day 60 counting the issue day), Wed Jan 20, Mon Feb 1. All as written.
- (a) 151.00 − 50.00 = 101.00 (usage 40.00, gas cost 61.00); 101.00 − 60.40 = 40.60; 10% × 40.60 = 4.0600, $4.06. The other order: 60.40 − 50.00 = 10.40 protected, 101.00 − 10.40 = 90.60 unprotected, $9.06. Correct.
- (b) 120.00 = 90.00 + 30.00; open 31.00 < 60.40. Corrected to 90.60: 120.00 − 90.60 = 29.40. Correct.
- (c) Nov 30's 90.60 = 90.00 + 0.60; open 60.40. December: 12.0 × 9.00 = 108.00, 12.0 × 6.85 = 82.20 (cast.md:133 gives $6.85), 190.20. Oldest first alone: 190.20 − 60.40 = 129.80 to December, 60.40 left, 10% = $6.04. Correct.
- (d) 129.80 = 108.00 + 21.80; 82.20 − 21.80 = 60.40; $6.04. November paid 90.60 + 60.40 = 151.00; corrected 90.60 leaves 60.40. Correct.

## Findings

### 1. Blocking — "A dispute records an amount, not lines" is wrong; the built per-line reader contradicts the within-bill order
**Line:** disputes.md:229 ("A dispute records an amount, not lines, so the lines still open are those last in the utility's order"), and the line figures in (b), (c), (d).
**Evidence:** -25 builds optional disputed-amount lines (`sql/v5.4.2-25-disputes.sql:63`, table at 2239–2256: each line positive, at most its charge, summing to the amount) and a per-line reader (`dispute_line_shelter_as_of`, 3411–3456) that spreads the protected amount over the named lines, or, when none are named, **pro rata over the bill's positive lines by their charges**, regardless of what has been paid. AC-56 (APPLICATION-CONTRACTS.md:481) tells the core to read the shelter with both readers, and the board (HANDOFF.md:46) tells the streams a late fee or collection step reads them.
**What goes wrong:** for PF-11's bill the pro-rata shares are usage 60.40 × 90/151 = 36.0000, **$36.00**, and gas cost **$24.40**. Under SCN-0180's order the Nov 30 payment of SCN-0174 / (c) pays the usage line whole and leaves $60.40 on the gas cost line. A core that reads the line reader and caps each share at the line's open balance finds only $24.40 protected on the gas cost line and **$36.00 unprotected**: a $3.60 penalty on Dec 2 and a cut-off resting on $36.00, where SCN-0174 and SCN-0180 say none. In (b) it finds $24.40 of the $31.00 protected: $6.60 unprotected, a $0.66 penalty. So the scenario's order and the built reader give different answers on the same facts, and a test cannot know which to assert. It also matters when the customer names lines (PF-11's 4.0 Mcf really is $36.00 of usage and $24.40 of gas cost): the scenario's order would then protect lines the customer did not dispute.
**Fix (two options; I recommend the first):**
- (i) Within one bill, pay each line's unprotected part first, in the utility's order, then the protected parts, in the same order. The totals are the scenario's own (protected open always = the smaller of the protected amount and the bill's open balance), so no figure of penalty or cut-off changes, and the built reader then tells the truth. It is settled by rule (the built record plus fail toward protection). The line figures change: (a) the $50.00 pays $50.00 of the usage line's $54.00 unprotected part (unchanged in effect: open usage $40.00, gas cost $61.00); (b) $120.00 pays usage $54.00 + gas cost $36.60 + usage $29.40 (its protected part): open usage **$6.60**, gas cost **$24.40**; (c) Nov 30 pays usage $54.00 and gas cost $36.60, leaving usage **$36.00** and gas cost **$24.40**, all protected; (d) the directed $60.40 pays usage $36.00 and gas cost $24.40. The recorded basis then also needs to say "unprotected part first", which joins the basis gap of finding 5.
- (ii) Keep the scenario's order and add a board note to money: the per-line reader ignores applications, so read as-is it under-protects after any payment that is not spread pro rata; it must not gate an act until it nets payments (or the core must use only the bill-level reader). Either way, strike "records an amount, not lines" and say the lines are optional.

### 2. Should-fix — the first-group test is not Kyle's, and it contradicts the Bluebonnet bullet
**Line:** disputes.md:229 ("First every charge that can take a late penalty **or** ground a disconnection … (Kyle 11-05, answer 16 …)"), against 244.
**Evidence:** answer 16 (GBM `kyle-decisions-2026-11-05-scenario-batch-2.md:39`) sorts by one test only: "charges that can lead to disconnection first … then non-disconnectable charges (backbills)". SCN-0058 (backbilling.md:343) states the same. Under the scenario's "or", Bluebonnet's disputed bill, which still takes its penalty (SCN-0178; cast.md §2), would be in the **first** group, yet line 244 puts it in the second. A backbill that can take a late penalty would also move to the first group, against SCN-0058.
**On the brief's question (does the analogy settle it?):** yes, and more directly than by analogy. A protected amount cannot ground a disconnection while it is protected at all three cast utilities, so Kyle's own test puts it in his second tier; that is answer 16 applied, not extended. At Pecan Flat and Gulf Plains the dispute also withholds the penalty, which points the same way, so there is no conflict. At Bluebonnet the order costs the city the gross-rate penalty on the newer bill that oldest first would have earned (on Dec 28 facts, December's bill), even though Bluebonnet's rule says the disputed bill "should still be paid" and does not withhold the penalty; but answer 16 already accepted that cost for backbills, and the rule does not speak to which bill a payment pays, so it is not a rule conflict. I do not think it needs Kyle. The one case the cast does not reach, a rule that withholds the penalty but not disconnection, is settled by "protected last" too: leaving the protected amount open exposes it only to acts not withheld, while leaving any other charge open exposes it to all of them, so paying protected money last is never less protective.
**Fix:** restate the groups as: first, every charge that can ground a disconnection and is not protected; second, every protected amount (whatever acts its protection stops) and every charge that cannot ground a disconnection (backbills), oldest first (answer 16). Say how backbills and protected amounts rank against each other within the second group (oldest first across both is the natural reading). Cite answer 16 for the test and fail toward protection for the "whatever acts" extension.

### 3. Should-fix — "until the date it falls due": inclusive or not, and SCN-0176 (a) depends on it
**Line:** disputes.md:229 ("stays in the second group until the date it falls due … and is ordinary debt after it").
**Evidence:** SCN-0176 (a) (disputes.md:159) has PF-11 pay "January's own charges but not the $60.40". January's bill and the carried $60.40 are both due Mon Feb 1, and the $60.40 keeps its November age (156). If PF-11 pays on Feb 1 (in time, "by its due date", 154), and Feb 1 counts as "after", oldest first pays the $60.40 first and leaves January's charges open to the Feb 2 penalty, against SCN-0176 (a). A test cannot tell which.
**Fix:** say "through its due date" (or "before"), and give SCN-0176 (a) a payment date for January's charges (or a direction). From the day after, the carried amount is the oldest debt and is paid first: worth one sentence.

### 4. Should-fix — (d)'s record: the build refuses an override with no user
**Line:** disputes.md:242 ("an override whose reason is the direction (an online payment has no operator to name)"); (d) at 237 gives no channel.
**Evidence:** -23 `invoice_applications_operator_check` (`sql/v5.4.2-23-cash-reversals-positions-application.sql:1445–1447`) requires a user and a reason for an override. SCN-0091's status says so itself (cash.md:231: "it can only be stored as an operator's override, with a user and a reason"); its (d) reading "an online payment has no operator to name" is therefore not recordable today. SCN-0180 matches SCN-0091's reading, but inherits the problem.
**Fix:** give (d) a channel. At the office, the clerk is the user and the override records (testable). If online, say plainly that today it cannot be recorded without a user (the board's 2026-11-22 note, item 3, HANDOFF.md:107, already says a direction has no basis of its own; cite it). Also say how the remaining $129.80 is recorded: by rule on December (oldest first, the only bill open), or as part of the override.

### 5. Should-fix — the basis gap is real, but the board note's hedge is not needed
**Line:** disputes.md:242; HANDOFF.md:118 item (11) ("the same gap as SCN-0058's backbill group, if not already covered").
**Evidence:** the five values (`-23:1437`): oldest first ("the bill came by K-05's order", 1464) misstates (c); restriction and floor-over-restriction are an agency-restricted payment's only (3533–3542: "an unrestricted source never says either"); override needs a user (finding 4) and is not the core's rule; undo is a take-back. No value fits (c). Nothing on the board covers SCN-0058's backbill group (the 11-05 note, HANDOFF.md:89 item 1, gives the rule, not a basis). The database would accept a misstated "oldest first" without complaint; the refusal in (c) ("That order is refused by the core", 240) is the core's test, as cash.md's common section says.
**Fix:** drop "if not already covered" (it is not); say the gap covers both the backbill group and the protected group (and, if finding 1 (i) is taken, the unprotected-part-first order within a bill).

### 6. Should-fix — (b)'s credit: wrong pointer and an unclear destination
**Line:** disputes.md:238 ("handled as on any paid bill corrected down (SCN-0002, credit and rebill); a refund is never held back"), echoed in (d).
**Evidence:** SCN-0002 (cancel-rebill.md:26) has no payment. The scenario that moves a payment from a voided bill to its correction is `cash.md` SCN-0089 (a) (cash.md:183–200; the void does not move the payment, the core does, -23 residual R4). "A refund is never held back" (this stream's extension of Kyle 11-03 answer 8, gas-cost-zones-and-reads.md:753) does not say whether the $29.40 is refunded or pays December's bill when it is issued on Dec 20.
**Fix:** cite SCN-0089 (a); say what happens to the $29.40: the Nov 30 applications to the voided bill are undone, $90.60 is applied to the correction, and $29.40 stays on the payment as a credit that pays the December bill when issued (or is refunded on request), whichever the stream reads SCN-0089 to mean.

### 7. Should-fix — (a)'s cut-off rests on the penalty too, and paying it hits SCN-0092
**Line:** disputes.md:235 ("The Dec 10 cut-off may rest on the $40.60").
**Evidence:** SCN-0175 (c) (disputes.md:146): the cut-off "may rest on the $65.70 and the penalty", and avoiding it takes $72.27.
**Fix:** "may rest on the $40.60 and the $4.06 penalty; paying **$44.66** before 1:00 p.m. on Dec 10 avoids it". Note that the $4.06 has no bill line until December's bill, so a payment of it before Dec 20 is SCN-0092's open question.

### 8. Should-fix — gaps a C# test cannot be built from
- **Which later payments (a) and (b) inherit.** The Given says "SCN-0174", whose Then has December's bill paid on Dec 28 (disputes.md:124). Say whether (a) and (b) include it.
- **The case listed as "not written" is nearly free in (b).** (b) sustained on Dec 22, with SCN-0174's Dec 28 payment of $190.20: the protection has ended, the $31.00 is not due until Feb 1, so it stays in the second group and the $190.20 pays December whole (oldest first would have paid the $31.00 and left $31.00 of December open: a $3.10 penalty on Sat Jan 2). Then: the $31.00 is shown on the Jan 20 bill, due Feb 1; if unpaid, Tue Feb 2's penalty is 10% × $31.00 = **$3.10**; no cut-off may rest on it before Wed Feb 10. Adding this closes the stated omission with figures.
- **Gulf Plains has no figures.** SCN-0169 (a) gives them: GP-14's $240.00 bill, $112.50 protected. If GP-14 pays **$100.00** at the office on Fri Feb 19: open $140.00, protected $112.50 (whole), unprotected **$27.50**; Fri Feb 26's penalty 5% × $27.50 = 1.3750, **$1.38**; a disconnection after the §7.45(4)(C) notice may rest on $27.50 (plus the penalty), never on the $112.50. Under oldest first into the disputed part it would be $100.00 → 12.50 protected, $127.50 unprotected, $6.38.
- **The credit line** ("the same order as a payment, this stream's reading") has no figures; acceptable as a pointer, but say so as "not written".

### 9. Nit — the sources line cites a ruling that is not about the order
**Line:** disputes.md:229 ("Ryan 2026-11-28 (DECISION-LOG)").
**Evidence:** the 2026-11-28 entries (DECISION-LOG.md:9, 13) are the rule in force on the received day and the falls-due setting. Neither is about payment order.
**Fix:** "Ryan 2026-11-28 (DECISION-LOG: when the amount falls due)". The order itself is settled by rule, as the heading says.

### 10. Nit — status line omits the gates
**Line:** disputes.md:228.
**Evidence:** every penalty and cut-off outcome in (a) to (d) rests on -26 (in review); SCN-0174/0178/0179 say "In review: the gates (-26)".
**Fix:** add it.

### 11. Nit — pointer edits
- `cash.md:3`: "…(v5.4.2-24, mirrored 2026-11-24), Payments on a disputed bill are `disputes.md` SCN-0180 (-25)." There is a comma splice and a capital P. The applications are -23 and the protected amount -25, so "(-23, -25)" or no patch label. Suggest: "…mirrored 2026-11-24); payments on a disputed bill are `disputes.md` SCN-0180."
- `cast.md:200`: PF-11's row lists SCN-0174 and 0176, not 0180.
- disputes intro (line 3) and README are fine.

### 12. Nit — Sun Jan 10, 2027
(c) and (d) put a possible cut-off on Jan 10, a Sunday. That is consistent with SCN-0174 (d), and Pecan Flat's tariff has no weekend rule (only Bluebonnet's due date moves, cast.md:63). It needs no change, but a reader may wonder.

## Check 2 — the within-bill rule
Treating the protected amount as the last money owed is a fair reading of all three rules, and it is the most protective one available. Pecan Flat's default says the undisputed charges must still be paid. Bluebonnet's rule protects the whole bill from disconnection, so within a bill the question does not arise. §7.45(6)(D)(ii) says the customer "shall not be required to pay the disputed portion", so a payment below what must be paid is a payment of what must be paid. Every other spread (pro rata, or the disputed part first) leaves less protected. The issue is not the total but how it sits on the lines against the built reader (finding 1). Option (i) keeps the total and agrees with the build.

## Check 3 — built / not built
"Built: the protected amount on the determination (-25); each application, its line and its recorded basis (-23)" is correct. "Core: … what of a bill is still protected after a payment" is correct at bill level. Note that the bill-level reader (`dispute_shelter_as_of`, -25:3380) returns the determination's amount un-netted, and the line reader is finding 1. The basis gap is real (finding 5). The reading of (d) matches SCN-0091 but is not recordable for an online payment (finding 4).

## Check 4 — consistency
SCN-0174: consistent (its no-penalty Dec 2 and its Dec 28 payment of December both need this rule; SCN-0180 (c) is what makes SCN-0174's Jan 2 penalty-free). SCN-0058/0081: consistent once finding 2's test is fixed. SCN-0178: consistent with the second group, but finding 2's wording contradicts it. SCN-0169: the claim is right but has no figures (finding 8). SCN-0176: finding 3. Cast: rates, the gas cost figures, penalty and cut-off all match.

## Check 6 — plain language
No table or column names in the scenario text. "Basis", "override" and "oldest first" are used as plain words. OK.

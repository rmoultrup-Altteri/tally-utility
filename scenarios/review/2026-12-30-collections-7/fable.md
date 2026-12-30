# Fable review: collections SCN-0235 – 0239, round 44 (2026-12-30)

Reviewed commit abab52f independently (the other reports in this folder were not read). Nothing was run: no database, no Docker. Sources read: `scenarios/collections.md`, `cast.md`, `README.md`; `sql/tu.sql` (-33 at 58226 – 59135, -34, -35, the last definition of each guard); `sql/v5.4.2-37-cutoffs.sql` and its r2 plan; `tac7-45.txt`, `cps-tc.txt`; Kyle's D8-1, D8-3, D9-2; CI-060; AC-69, AC-70; the DECISION-LOG entries of 2026-12-16, -17, -19, -23, -29; `account-lifecycle.md` SCN-0223, `disputes.md` SCN-0169, 0170, 0180, `collections.md` SCN-0233, 0234, SCN-0053, `cash.md` SCN-0098.

**Verdict: not ready.** One blocking finding, seven should-fix, nits. The arithmetic, the 2027 weekdays, the grace windows and the working-day counts are all right.

---

## Blocking

### B1. SCN-0238 (b): "the core cannot break the plan" for a bounced down payment is not what is built, nor what Ryan decided, and it settles a money question unmarked

`collections.md:163` says the plan "goes on, protecting, with $204.75 unpaid; the next that can break it is the Apr 1 installment, whose grace ends Apr 11", because naming the Mar 12 installment as missed is refused.

- The refusal itself is right: a missed installment must have fallen due on or after the day the plan was recorded active (`sql/tu.sql:58608-58622`, [P4b]; Mar 12 < Mar 16).
- But that is the end of only one path. A break for **new arrears** (or late payments) names no installment and needs only a line of evidence text (`sql/tu.sql:58623-58629`, [P4c]); any user may record it. And a supervisor may **cancel** the plan with evidence (`sql/tu.sql:58652-58663`, [S4a], [S4b]). Both are admitted on Mar 23.
- Ryan's ruling of 2026-12-19 names the first route in its own "cost accepted": "the utility waits for the next missed installment, **or records a breach for new arrears with its evidence**" (`application/DECISION-LOG.md:191`). The scenario cites that ruling for the opposite conclusion.
- Which route applies is a money and law question, not bookkeeping. §7.45(2)(D)(i) conditions the protection on the customer paying "a reasonable amount of the outstanding bill" (`tac7-45.txt:129-134`), and (v) gives the right to disconnect when the terms are not fulfilled (`:151-156`); here nothing was ever paid. Gulf Plains' own tariff words define new arrears as "a current bill unpaid after its due date" (`cast.md:94`), which a returned check is not. CPS's terms treat a returned payment as disqualifying ("Customer must pay in full any payments returned for nonpayment before becoming eligible", `cps-tc.txt`, just above "d. Payment Extensions").
- As written, a test would assert about three more weeks of protection (Mar 23 to Apr 12) as a built fact, when it is an artefact of late keying and an undecided policy.

**Fix:** state the three built paths (missed installment refused; new-arrears break with evidence admitted; supervisor's cancel admitted). Then either mark it **Open (Kyle)** with the protective outcome as provisional (the plan stands until Apr 12), or make it Gulf Plains' stated setting (**invented**): whether a down payment returned unpaid counts as new arrears. Correct "the cost Ryan accepted" to quote both halves.

---

## Should-fix

### S1. SCN-0236 (d): "any notice … resting on the break is withdrawn" has no record, and the cut-off design would still admit that notice

`collections.md:132`. An order can be cancelled; a sending cannot be withdrawn: `communications` is add-only (`sql/tu.sql:59559`) and the -37 file has no withdrawn or retracted state (grep: none). The termination notice mailed Apr 12 stays good by every -37 test: its bill is unpaid ([R2l]), no cut-off has rested on it ([R2m]), it named a lawful day ([R3f]), and it is within its 30 days until May 12 ([R2i], `sql/v5.4.2-37-cutoffs.sql:3462-3490`). If the replacement plan later breaks (May 1 missed, grace to May 11, break May 12, day 30 exactly), a cut-off citing the Apr 12 notice is admitted on the day of the break: a notice that rested on a break made in error. Finding 14 covers the break but not the notice.

Also in (d): "received on Apr 9" is the whole question and is asserted. A box emptied on Tue Apr 13 does not show which day the envelope went in (Apr 12 would be outside the grace). Say how the day is known (**invented**: e.g. the box is emptied and stamped daily and this envelope was overlooked), and that a drop-box payment counts on the day left is Gulf Plains' own rule (`cast.md` §3 says only "the day the office received it", `cash.md:367-378`).

**Fix:** say the notice cannot be marked withdrawn and the core must not rest on it; extend finding 14 to it; mark the drop-box facts invented.

### S2. A plan's end date: SCN-0235 (c) and SCN-0239 (d) rest on opposite assumptions

- SCN-0239 (d) (`collections.md:181`) needs every plan to carry a calendar end date (its last installment's day), or the shorter-renewal gate never fires: [S6d] applies only where the new plan has `expiry_type = 'calendar'` and an end date (`sql/tu.sql:58690-58692`). The scenario says so.
- But a calendar end date opens a third way out of "active" that SCN-0235 (c) denies. `collections.md:117` says the paid-off plan stays active "until a supervisor acts". As built, the day after its end date it is on the past-end list "for the core's notice and lapse run" (`sql/tu.sql:58865-58877`), and a **lapse** needs no supervisor: any user, after the end date, citing a lapse notice ([S4d], [S4e], `sql/tu.sql:58664-58677`; `:60364`). Ryan's 2026-12-16 ruling is "until the lapse is recorded after its notice", not "until a supervisor acts".
- The same path reaches a plan whose last installment is unpaid and in its grace (due Jun 1, grace to Jun 11): a lapse recorded Jun 2 ends it as expired, not broken, so nothing accelerates and no break is on the record.

**Fix:** state once, in the family's opening, how the core sets a plan's end date and expiry type, and that the core never lapses a plan (it ends completed, broken, superseded or cancelled) or, if it may, what a lapse means for one. Reword (c). If nothing in the database keeps a plan from lapsing, that is a finding for the board.

### S3. SCN-0235 (c): the outcome for the later unpaid bill is left unsaid, and the "settled by rule" carries a policy effect

`collections.md:117`: the core does not break a paid-off plan "though a later bill goes unpaid", and the plan "goes on stopping cut-offs". Put together: a customer whose plan is paid off but not yet recorded completed, and who stops paying, cannot be cut off, cannot be broken, and waits on a supervisor. A test of (c) needs that outcome stated (the notice decision for the later bill is blocked naming the plan, on which day, until when). The no-break half is defensible from the text (the plan runs "until the bill is paid", `tac7-45.txt:133-134`), but by the same words the protection is over too; choosing "still protected, never broken" is more than bookkeeping. Either state it as the consequence of Ryan's 2026-12-16 ruling with its cost (the utility waits on its own supervisor), or mark it for Ryan.

### S4. Missing finding: a plan names an amount, not the bills it covers, and no payment names the installment it pays

`payment_plan_terms` holds `covered_amount` and `current_bills_required` only (`sql/tu.sql:58260-58267`; -35 adds the rule citations, `:63864`); `payment_plan_installments` holds a number, a date and an amount (`:58271-58282`). Nothing links a plan to a bill, or a payment application to an installment (applications go to a bill line with one of five bases, `sql/tu.sql:43814`). Yet the five scenarios rest on both throughout: "no notice, order or cut-off rests on the $150.00" (`:113`), "the $140.00 pays it" (`:114`), "the May 1 installment paid", what is a "current bill" as against a covered one (SCN-0237), the penalty "on what the plan covers" (SCN-0239, finding 17). So whether an installment is paid, and which debt a plan shelters, is derived by the core and cannot be checked or reproduced from the record, which CI-060 asks for ("reproducible from the customer's payment history and DPA terms"). Finding 17 sees this for the late fee only. Add it to the findings for the board, and say in the opening paragraph how the core derives "installment paid" meanwhile.

### S5. SCN-0237 (b): one termination notice for two bills does not fit the cut-off design

`collections.md:148`: "A termination notice mailed that day names Mon Apr 12", for $241.75 made of January's bill (the plan's $100.00) and February's ($135.00 + $6.75). In -37 a notice is about one bill (`n.invoice_id`), and "a notice is bound to its bill, not to the debt a cut-off is for" (r2 plan, limit L9); a paid bill takes its notice with it ([R2l], `sql/v5.4.2-37-cutoffs.sql:3438-3442`). So the outcome depends on which bill the notice names: if February's, and GP-38 pays $141.75 before Apr 12, no cut-off may rest on the $100.00 without a new notice; if January's, paying February changes nothing. Say which bill the notice is about, or that two go out, and what a part payment before Apr 12 does. The same holds, more mildly, for SCN-0236 (b) (one bill there, so it is fine as written).

### S6. SCN-0237's Texas citation is the wrong clause

`collections.md:139`: "§7.45(6)(D)(i) does not require it to be paid". Clause (i) is the duty to investigate and the notice-before-delinquency condition; "the customer shall not be required to pay the disputed portion…" is **(ii)** (`tac7-45.txt:485-503`). `disputes.md` SCN-0169 cites "(i), (ii)". Also in (c) (`:149`): the protection ends at the earlier of the resolution and day 60 from issue (Mar 5 is day 1, so Mon May 3); the scenario gives only "decided against GP-38". Add the 60-day end, as SCN-0170 has it.

### S7. SCN-0235's payment order is a money reading and should be on Kyle's list

`collections.md:106`, `:114`. Kyle's answer 16 put backbills in the second tier; SCN-0180 extended it to a dispute's protected amount; this extends it again, to installments not yet due, and puts an installment in its grace in the first tier beside a bill not yet due. The outcome differs by a $4.50 penalty and a broken plan, so it is where money ends up. The reading is coherent with SCN-0180 (c), where a December bill not yet due is first tier, and it is the protective one; keep it, but label it this stream's reading to confirm with Kyle and add it to finding 18, as SCN-0180 did for Bluebonnet. Two cases a test would need are missing: a payment larger than the first tier (does the rest prepay the next installment, earliest first?), and one smaller than it when both an installment and a current bill are overdue (which is short).

---

## Nits

1. **SCN-0235, "Tue Mar 2"** (`:113`). The core mails no notice before Mon Mar 8 (five working days after delinquency, Mar 1 – 5; `cast.md` §7), so a notice decision on Mar 2 is blocked twice over and its governing condition is not determinate. Use Mar 8, the first day the plan alone decides.
2. **SCN-0239, "On Thu Jun 10"** (`:176`). The first 10th after the plan is **Mon May 10** (April's bill, due May 1, signed May 4; SCN-0231 cuts off on the 10th of the due month). Say May 10, or "May 10 and every 10th after".
3. **Payments "at the office … on its day" on closed days.** Gulf Plains is staffed Monday to Friday (`cast.md` §7) and the common paragraph has every payment made at the office (`:101`), but GP-36 "pays everything else on its day": the May 1 installment falls on a Saturday and March's bill is due Sun Apr 25. Likewise the grace windows end on Sundays (Apr 11, Apr 4). Either give weekday payment dates or say the weekend ones come by another channel; and say once that a grace ending on a closed day does not move (it follows `cast.md` §3's "a due date on a weekend does not move", **invented**).
4. **"A plan moves no due date"** (`:99`) carries real weight (the same-day notice in SCN-0236 (b), Pecan Flat's monthly penalty in SCN-0239 (b)) and has no source or "settled by rule" tag.
5. **`cast.md:166`** still says the cut-off rule's design is "not yet built"; `collections.md:9` now says built, in its second round, not mirrored.
6. **SCN-0239 (e), Aug 4** (`:182`): "a renewal as in (c), its first installment on a day still to come" gives no dates or amounts ((c)'s own first installment was Aug 1). Give them. Say also that renewing inside the grace is Pecan Flat's choice, as the Aug 9 case says.
7. **SCN-0239 (a): the penalty run inside the grace.** On Mon Aug 2 in (e) the installment is missed but the plan is still active: is it "kept" for the exemption, and if it breaks on Aug 7 is the Aug 2 penalty charged after all? CI-060 names the grace window as an exemption period. A test of (a) with (e) needs it.
8. **SCN-0238 (c)** should name AC-70's sentence too ("A plan typed late is held to the terms in force the day it is typed", `APPLICATION-CONTRACTS.md`, AC-70, "REJECTS: a payment plan"): the reading for Ryan narrows a written contract, not only the DECISION-LOG entry.
9. **A down payment outside the plan that bounces** (the common paragraph's $54.75 paid before a $150.00 plan) is the commoner shape and is not written; SCN-0238 (b) covers only the down payment as installment 1.

---

## What was checked and holds

**Built claims (check 1).**
- Terms and installments fixed from activation: `enforce_payment_plan_row` [P3c], `sql/tu.sql:58476-58480`. Installments sum to the covered amount, numbered and in date order: [P3a – P3e], `:58705-58728`.
- Completion takes a supervisor and evidence: [S4a], [S4b], `:58652-58663` (`payment_arrangement` is protective, `:11737`).
- One active plan a customer unless a renewal replaces it: the exclusion constraint `:58252-58254` and [S6f] `:58745-58751`. Supersession in the same act: `:58733-58742`.
- A break names a missed installment, is dated the day recorded, is final, by any user: [P4b] `:58608-58622`, [S5a] `:58580-58586`, [S3] `:58568-58573`; no role gate on a breach.
- A break for new arrears cites free-text evidence: [P4c] `:58623-58629`.
- A plan may start on a past day ([S3b] `:58574-58578` sets no floor); judged by the tariff in force on the later of its first day and the day its rules were cited: `enforce_payment_plan_rules`, `greatest(v_on, rules_cited_on)`, `:64240-64242`, and again at activation `:64306`.
- A shorter renewal takes a supervisor and evidence, where both carry end dates: [S6d], [S6e], `:58689-58703`.
- A late-fee tariff names exempt programs by program code: `:62239-62257`, `:62959-62961`. A blocked decision can name the plan: condition `payment_arrangement`, `:56383`. A break notice is a kind of sending: `plan_breach_notice`, `:59542`.
- The plan tariff has no term for a part-paid installment or a break notice (finding 13): schema `:62737-62800`, confirmed.

**(-37) claims.** The plan among the stops of the order and the cut-off, the notice stopped only by a bankruptcy in the Texas row: the seeded row, `sql/v5.4.2-37-cutoffs.sql:2828`. SCN-0236 (e)'s Mar 8 notice would be admitted on Mar 30 (22 days of 30, day named and past, bill unpaid, unused): [R2g], [R2i], [R2l], [R2m], [R3d], [R3f], `:3438-3490`. Findings 9, 10 and 11 as edited match the r2 plan (items 1, 2; `late_charge_alone`) and the seeded city and district rows. SCN-0231 (e) and SCN-0232 (e) as edited match.

**Texas and Kyle (check 2).** (2)(D)(i), (iv), (v), (vi) are quoted or paraphrased correctly (`tac7-45.txt:126-161`); (4)(C) as used (`:258-271`); D8-1, D8-3 as cited (`wu5-wu6-kyle-decisions-2026-07-10.md:81-83`); CI-060's contested-charge failure mode is there (`canonical-invariants.md:1078`). CPS's "such Notice of disconnection shall suffice" is quoted correctly and is about payment extensions (`cps-tc.txt:1430-1435`). §7.45 has no rule moving a weekend due date, so Sun Apr 25 stands. The one error is S6.

**Figures and dates (check 3).** All recomputed: $195.00, $9.75, $204.75, $135.00, $90.00, $4.50, $6.75, $241.75, $75.00 and $60.00, $120.00 after a $30.00 part payment, Pecan Flat's $12.00 and $9.00 + $6.00 + $3.00 = $18.00, four of $15.00. Every weekday named in 2027 is right (48 dates checked). Grace windows: Apr 2 – 11, Mar 20 – 29, Mar 26 – Apr 4, Mar 13 – 22, Aug 2 – 6, each the stated count, the break the day after. Working days: Mar 8 → Mar 15, Apr 12 → Apr 19, Mar 30 → Apr 6, Apr 5 → Apr 12; "22 days old" is right. Five working days after delinquency, Mar 1 – 5, right.

**Consistency (check 4).** With SCN-0223 (the same tariff words, a break the day after the grace, completion by a supervisor), SCN-0169 (the average-bill method gives $75.00 and $60.00), SCN-0180 (see S7), SCN-0233 (d) (a break needs a notice of its own), SCN-0053 (the monthly penalty reaches a balance held under a plan), `cash.md` SCN-0098 (Gulf Plains counts the day received), and the cast rows GP-36 – 39, PF-27: no contradiction found beyond the items above. `README.md`'s range and next free ID are right.

**Settled by rule (check 5).** Really bookkeeping or already-ruled: the restored plan in SCN-0236 (d) (D8-1), a protected amount not being arrears (SCN-0237). Not bookkeeping: B1, S3, S7. Rightly Open or flagged: SCN-0236 (e), SCN-0238 (a), SCN-0238 (c) for Ryan, SCN-0239 (a)/(b) as a setting.

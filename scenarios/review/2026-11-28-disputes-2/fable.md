# Review: SCN-0180 (a payment on a disputed bill), round 12 — Fable

Read-only review of `scenarios/disputes.md` SCN-0180 (lines 224–246) and its pointer edits, at commit fb72d25. Nothing in the repo was edited.

## Verdict

Every dollar figure and every weekday in (a) – (d) checks. The scenario is not ready as written for three reasons: one claim about the built record is wrong (a dispute can name lines, and the built per-line reader spreads the protection differently from the scenario's rule); the rule's own wording ("can take a late penalty **or** ground a disconnection") contradicts its Bluebonnet bullet; and SCN-0174 (d) no longer agrees with the rule SCN-0180 states for an amount that has become ordinary debt.

**Is it settled by rule?** Mostly yes, and more firmly than "by analogy" suggests:

- The disconnection limb is Kyle's answer 16 applied literally, not by analogy. His words are "Charges that can lead to disconnection first, oldest first; then non-disconnectable charges (backbills), oldest first" (GBM `application/kyle-decisions-2026-11-05-scenario-batch-2.md:39`). Backbills are his example of the second tier, not its definition. A protected amount is non-disconnectable while it is protected at all three utilities.
- The within-bill reading at Pecan Flat follows from Ryan's rulings without Kyle: "the undisputed rest takes the penalty if unpaid" and the protected amount is left out of the base (DECISION-LOG 2026-11-07, 2026-11-22; SCN-0174's Rule). A payment that counted against the disputed part first would penalize a customer who is paying the undisputed part, which is the opposite of the ruling.
- **Not settled by answer 16:** the words "can take a late penalty or". Kyle ranked by disconnection only. The two tests agree at Pecan Flat and Gulf Plains (both blocks apply together) and diverge in three places, each of which moves a penalty: findings 2, 3 and 4. These are small where-money-ends-up questions. My recommendation is to restate the rule on Kyle's own test (disconnection), keep (a) – (d) as they are, mark the three divergent cases as this stream's reading, and add one confirmation line to the next Kyle batch rather than hold the scenario.

## Findings

### 1. Blocking (wrong claim about the built record) — "A dispute records an amount, not lines"

*Line:* 229 (Rule), and by consequence (a), (b) and the Status line's "Core: … what of a bill is still protected after a payment".

*Evidence:*
- A disputed amount may name the bill lines it falls on: `sql/v5.4.2-25-disputes.sql:62-65` (header), `:2239-2257` (the lines table and its comment), and DECISION-LOG 2026-11-07 ("the disputed amount is already recorded … optionally per bill line").
- A built reader gives the protected amount **per line**: `sql/v5.4.2-25-disputes.sql:3411-3457`. It spreads the protected amount over the amount's own lines in proportion, or, where none are named, over the bill's positive lines in proportion to their charges. It takes no account of payments. The core is told to read it: `application/APPLICATION-CONTRACTS.md:481` (AC-56).
- PF-11 disputes 4.0 Mcf, which is naturally $36.00 of usage and $24.40 of gas cost. The pro-rata spread of $60.40 over $90.00 / $61.00 gives the same $36.00 / $24.40.

*Why it matters:* in (b) the open $31.00 is all on the gas cost line. The built per-line reading puts only $24.40 of the protection on that line (the other $36.00 sits on the usage line, which is paid). A core that used the per-line reader would treat $6.60 as unprotected and post a $0.66 penalty on Dec 2, where the scenario says none. In (a) the totals happen to agree ($40.60) but the lines do not (scenario: $40.00 usage + $0.60 gas cost unprotected; reader: $4.00 usage + $36.60 gas cost). The line split matters wherever lines differ in whether they enter the penalty base (a Pecan Flat business bill with sales tax; the per-charge penalty base of v5.4.2-30).

*Fix:* replace the sentence. Say that a dispute may name lines, that SCN-0174's does or does not (state which in the Given), and that after a payment the protection is read at the bill level: the smaller of the protected amount and the bill's open balance, resting on whatever lines are still open. Add a Gap line and a board note to money: the per-line reader ignores payments, so its answer and this rule differ once a bill is part-paid; either the reader's contract (AC-56) says it is not used after a payment, or the reader changes. Without this a C# test of (b) cannot tell which of $0.00 and $0.66 is expected from the built record.

### 2. Should-fix (the rule contradicts its own Bluebonnet bullet) — "can take a late penalty or ground a disconnection"

*Line:* 229 (Rule: "First every charge that can take a late penalty or ground a disconnection") against line 244 (Bluebonnet: "an older bill under dispute is still in the second group").

*Evidence:* at Bluebonnet the dispute does not stop the penalty (SCN-0178, line 197; `cast.md` §2 "Bill disputes"). A disputed Bluebonnet bill can therefore take a late penalty, so by the Rule's "or" it belongs in the first group; the bullet puts it in the second. Kyle's answer 16 ranks by disconnection only (GBM file above, line 39; SCN-0058's Rule, `backbilling.md:343`).

*Fix:* state the test as Kyle's: what can ground a disconnection first. Then say, as a consequence and not as the test, that at Pecan Flat and Gulf Plains the protected amount also takes no penalty. Rename the title to match ("pays what can be cut off first"), or keep the title and add "at Pecan Flat". Use SCN-0058's word "tier", not "group", so the two scenarios read as one rule.

### 3. Should-fix (not settled: Bluebonnet's bullet claims more than it shows)

*Line:* 244, "The older bill's penalty, posted once the day after its due date, is unaffected by the order."

*Evidence:* true only once the disputed bill's penalty has posted (Bluebonnet's penalty is on the current bill, once: `cast.md` §2, late penalty row). Before its due date the bill is still penalizable, and the tariff says "the disputed bill should still be paid". If any newer disconnectable charge is open then (a returned-check fee, a service charge), the tier order pays that first and leaves the disputed bill short on its due date, so the bill takes a penalty that oldest-first would have avoided. Rare, but it is the one place the rule costs the customer money against the city's own words.

*Fix:* narrow the bullet to the case it shows (an older disputed bill past its due date and a newer bill) and give it figures (finding 11). Mark the before-due-date case as this stream's reading, and put it in the confirmation line to Kyle with finding 4.

### 4. Should-fix (not settled: the order inside the second tier, and against unregulated charges)

*Line:* 229, "then the protected amounts, oldest first".

*Evidence and gap:*
- SCN-0058's second tier is backbills, oldest first (`backbilling.md:343`). SCN-0180 does not say whether backbills and protected amounts are one tier ordered by age or two. Nothing in `backbilling.md` says whether a backbilled charge takes Pecan Flat's monthly 10% (no penalty wording in that file). If it does, a payment that reaches the second tier should pay the backbill (penalized every month) before an older protected amount (not penalized). "Oldest first" across both would cost the customer a penalty.
- SCN-0093 (`cash.md:262`) pays regulated charges before unregulated ones, even on an older bill. An unregulated charge cannot ground a disconnection either. SCN-0180 says the protected amount is paid "last"; under the regulated-first floor a protected gas charge would still come before an appliance plan. Which ranks is not stated.

*Fix:* state the full order (this stream's reading is fine, marked as such): disconnectable regulated charges; then non-disconnectable regulated charges (backbills and protected amounts, with the stated order between them); then unregulated. Ask Kyle only the backbill-versus-protected order, and only if a backbill is penalized.

### 5. Should-fix (consistency) — SCN-0174 (d) disagrees with SCN-0180's "ordinary debt after it"

*Line:* 229 ("is ordinary debt after it") against `disputes.md:131` (SCN-0174 (d)) and line 127 (December's bill "is paid on Mon Dec 28").

*Evidence:* under SCN-0174 (d) the city chose "the original due date", so from Tue Dec 22 November's $60.40 is ordinary debt and the oldest. By SCN-0180's rule the undirected $190.20 of Dec 28 pays November's $60.40 first and $129.80 of December, leaving **$60.40 of December** open. SCN-0174 (d) says PF-11 pays "it" (November's $60.40) on Jan 15 and the Jan 2 penalty was charged "on it". The $6.04 is right either way; the bill it names, and the bill the Jan 15 payment pays, are December's, not November's.

*Fix:* in SCN-0174 (d), say the Dec 28 payment pays November's $60.40 first, the Jan 2 penalty of $6.04 names the December bill, and the Jan 15 payment pays December's remaining $60.40. Or say in (d) that the Dec 28 payment was directed to December. Point SCN-0174 (b) – (d) at SCN-0180.

### 6. Should-fix (omission that is already relied on) — a payment after the protection ends and before the amount falls due

*Line:* 246, "Not written here: a payment that arrives after the protection ends but before the amount falls due (… no figures)".

*Evidence:* SCN-0174 (b) and (c) are exactly this case and already depend on it: the dispute ends Tue Dec 22, the $190.20 arrives Mon Dec 28, and the $60.40 is still unpaid for the Wed Jan 20 bill (`disputes.md:127-130`). The figures exist.

*Fix:* add case (e): dispute sustained Dec 22, undirected $190.20 on Dec 28 pays December whole; November's $60.40 waits, shown on the Jan 20 bill, due Mon Feb 1; no penalty on Sat Jan 2. Beside it, the "original due date" contrast from finding 5 ($60.40 to November, $129.80 to December, $60.40 of December open, $6.04 on Jan 2 naming December). That pair is the test of "second tier until it falls due". Also note that the tier of a protected amount after the protection ends rests, at Gulf Plains, on a question still open with Kyle (SCN-0170, `disputes.md:60`): under the other reading it is delinquent the day after day 60 and is first tier at once. Line 245 ("in the same way") should carry that caveat.

### 7. Should-fix (ambiguous Then) — what the determination says after a payment

*Line:* 227 (Status, "Core: … what of a bill is still protected after a payment"), (b) "Open: $31.00, all of it protected".

*Evidence:* the core "writes a determination when the answer changes" (AC-56, `APPLICATION-CONTRACTS.md:477`); the bill reader returns the recorded protected amount unreduced by payments (`sql/v5.4.2-25-disputes.sql:3380-3407`). After (b) the recorded protected amount is $60.40 and the bill owes $31.00. The scenario does not say whether a new determination is written ($31.00 protected) or the $60.40 stands and the core caps it at the open balance each time it reads.

*Fix:* state one. The cheaper reading: the determination is the rule's answer at the dispute and does not change with payments; the protection in effect is the smaller of it and the open balance, computed by the core. A test needs this to assert the record after (b) and (d) (in (d) nothing is open on November, and the determination still says $60.40).

### 8. Should-fix (a where-money-ends-up point stated without its reason) — (b)'s $29.40

*Line:* 237, "The $120.00 pays the usage line ($90.00) and $30.00 of the gas cost line."

*Evidence:* $29.40 of the payment goes onto money the customer disputes and need not pay yet. SCN-0082 (`cash.md:41`) says money beyond what is owed is not taken, or is held with the customer's approval. The scenario's implied answer is that the protected amount is charged and owed, only not yet collectable, so the money is applied and no credit is offered. That is reasonable and matches answer 16 (the second tier is paid, last), but it decides whether PF-11 has a $29.40 credit toward December or not.

*Fix:* say it in one sentence in (b): the protected amount is a charge on the bill, so a payment beyond the undisputed part pays it and is not an overpayment (SCN-0082 does not apply); it comes back as a credit only if the dispute is decided for the customer.

### 9. Should-fix (built claim, incomplete) — (d)'s recorded basis

*Line:* 242.

*Evidence:* the gap in (c) is real. The basis values are oldest first, operator override, restriction, floor over restriction and undo (`sql/v5.4.2-23-cash-reversals-positions-application.sql:1436-1437`). "Restriction" and "floor over restriction" are refused for a payment that carries no agency restriction (`:3533-3542`); an override needs a named user and a reason (`:1446`, and the operator check at `:4736`); so nothing fits (c) truthfully. Two things to add:
- The database does not test that an "oldest first" row really is the oldest (the trigger checks only the restriction side, `:3533-3536`). So in (c) "oldest first" would be **accepted**, and wrong. The scenario should say "accepted by the database, and it would misstate the reason", so nobody builds a test expecting a refusal.
- (d) matches SCN-0091 (d) (`cash.md:241`). But an override without a user is refused by the database, so "an online payment has no operator to name" is a refusal, not only a gap; (d) does not say how PF-11 paid. Say the payment is taken at the office (a clerk is named), or state the online case as not recordable today. Also say the basis of the $129.80 that follows the rule in (d) (oldest first, truthfully: November has nothing else open).

The board note exists (`HANDOFF.md:118`, item 11) and says what the scenario says.

### 10. Should-fix (gap) — (d) after an "adjusted" resolution

*Line:* 241, last sentence.

*Evidence:* if the dispute is resolved "adjusted" after Jan 2, the $60.40 PF-11 paid on November becomes a credit while $60.40 of December is open with a $6.04 penalty on it. The scenario stops at "becomes a credit, as in (b)". A test needs to know whether the credit pays December's $60.40 (SCN-0089 moves a payment to the corrected bill; SCN-0002) and whether the $6.04 stands. It was charged on an undisputed bill at the customer's own direction, after a warning, so by rule it stands; but the customer was right about November. Worth one line, marked as this stream's reading.

### 11. Should-fix (omission) — figures for the other two utilities

*Lines:* 243–245 give rules without figures; a C# test cannot be built from them. Suggested, from the scenarios' own facts:
- Gulf Plains, SCN-0169 (a): bill $240.00, protected $112.50. GP-14 pays **$100.00** on Fri Feb 19. Open $140.00; unprotected $140.00 − $112.50 = **$27.50**; Fri Feb 26 penalty 5% × $27.50 = 1.3750, **$1.38**. Counted against the protected part first it would be 5% × $127.50 = $6.38.
- Bluebonnet: an older disputed bill (SCN-0178's $65.83, penalty already posted Dec 2) and a newer bill; a payment equal to the newer bill pays it whole, and no second penalty posts. State the newer bill's amount in the cast's terms.

### 12. Nit — (a) leaves the penalty out of what the cut-off may rest on

*Line:* 236, "The Dec 10 cut-off may rest on the $40.60". SCN-0175 (c) (`disputes.md:146`) says the cut-off may rest on the unprotected amount **and the penalty** ($65.70 and $6.57). Here: the $40.60 and the $4.06, **$44.66** to avoid it.

### 13. Nit — Jan 10, 2027 is a Sunday; Jan 1 is New Year's Day

*Lines:* 240 ("a possible cut-off on Jan 10"), 233 ("due Fri Jan 1"). Pecan Flat's cast has no weekend or holiday rule (Bluebonnet's does, `cast.md:63`). SCN-0174 has the same dates, so this is not SCN-0180's alone; say "the 10th" as the tariff's date, or note that the cast is silent.

### 14. Nit — pointer edits

- `scenarios/cash.md` intro: "(v5.4.2-24, mirrored 2026-11-24), Payments on a disputed bill are `disputes.md` SCN-0180 (-25)." A comma where a full stop belongs, and "(-25)" reads as "built by -25": the order is the core's, and only the protected amount is -25's.
- `scenarios/README.md` and the disputes intro: correct (SCN-0169 – 0180; next free SCN-0181).
- SCN-0180's Status has no "not yet sent to Kyle" or "settled by rule" marker; the Rule line carries it. Fine, but the README's shape puts it in Status.

### 15. Nit — (a) stops on Dec 2

After the $4.06 penalty, nothing says where the next payment goes among November's unprotected $40.60, the penalty (which has no bill line until December's bill shows it, SCN-0092), December's bill and the protected $60.40. Not needed for this scenario; a "not written here" entry would do.

## Checks that passed

1. **Arithmetic** (four-decimal working, half-up):
   - Given: 10.0 × 9.00 = 90.0000; 10.0 × 6.10 = 61.0000; $151.00. Disputed 4.0 × 15.10 = 60.4000. December: 12.0 × 9.00 = 108.0000; 12.0 × 6.85 = 82.2000; $190.20 (gas cost figures: `cast.md:133`).
   - (a) 151.00 − 50.00 = 101.00 (40.00 + 61.00); 101.00 − 60.40 = 40.60; 10% = 4.0600, $4.06. Contrast: 101.00 − 10.40 = 90.60; $9.06.
   - (b) 120.00 = 90.00 + 30.00; open 31.00 < 60.40. Adjusted: 120.00 − 90.60 = $29.40. Sustained: $31.00 on the Jan 20 bill, due Feb 1.
   - (c) Nov 30: 90.00 + 0.60; open 60.40. Dec 28: 108.00 + 82.20 = 190.20. Contrast: 190.20 − 60.40 = 129.80; December open 60.40; $6.04.
   - (d) 60.40 + 108.00 + 21.80 = 190.20; December open 82.20 − 21.80 = 60.40; 6.0400, $6.04. Credit on "adjusted": 151.00 − 90.60 = $60.40.
2. **Dates:** Fri Nov 20, Wed Nov 25, Mon Nov 30, Tue Dec 1, Wed Dec 2, Thu Dec 10, Sun Dec 20, Tue Dec 22, Mon Dec 28 (2026); Fri Jan 1, Sat Jan 2, Mon Jan 18, Wed Jan 20, Mon Feb 1 (2027): all correct. Day 60 from Nov 20 (day 1) is Jan 18.
3. **The rule under §7.45:** "shall not be required to pay the disputed portion … which exceeds … average usage" (`tac7-45.txt:494-499`). Counting a payment toward what must be paid first is the faithful reading, and no reading is more protective: any other split leaves more open to a penalty or a cut-off for the same money paid. Same under Ryan's default. At Bluebonnet the within-bill rule changes nothing (the penalty is not stopped).
4. **Consistency:** SCN-0174's Given, determination, Nov 30 payment and (a) – (c) agree with SCN-0180 (c); the within-bill order (usage, then the gas cost) agrees with `cash.md:13`; (d) agrees with SCN-0091 (d) and SCN-0058 (b); the cast's Pecan Flat penalty and dates agree. The exception is SCN-0174 (d), finding 5.
5. **Plain language:** no table or column names in the scenario text.

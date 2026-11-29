SCN-0180 is not ready to treat as settled. The Pecan Flat arithmetic and stated weekdays are correct, and the automatic application-basis gap is real. Blocking issues are the contradictory Bluebonnet ordering, the claim that disputes cannot name lines, and presenting new payment-allocation choices as already ruled. The remaining findings concern testable coverage, recording customer directions, and the pointer’s built-status wording. No files were changed. The decision log contains two dated 2026-11-28 headings, rather than the three described in the brief; both were reviewed.

1. **Blocking — The first-tier rule contradicts the Bluebonnet outcome.**

   **Line:** `scenarios/disputes.md:229`, also `:244`.

   **Evidence:** Line 229 puts every charge that “can take a late penalty **or** ground a disconnection” first. Bluebonnet’s disputed bill can take a penalty, yet line 244 puts it second. Kyle’s actual answer specifies disconnection eligibility only, not penalty eligibility: GBM `application/kyle-decisions-2026-11-05-scenario-batch-2.md:39`; likewise `scenarios/backbilling.md:343`. Bluebonnet expressly preserves the payment obligation and penalty (`scenarios/disputes.md:189`, `:196–197`).

   The additional claim that the older bill’s penalty is “unaffected by the order” needs a timing condition. Before that penalty posts, paying the older bill can change the unpaid amount attracting it. A penalty already posted is a different case.

   **Fix:** State one consistent ordering criterion. If following answer 16, use disconnection eligibility, and identify the extension to disputes as provisional pending finding 3. Give Bluebonnet dated payment examples before and after its penalty posts, with the resulting penalty amounts. Do not claim timing-independent penalty neutrality.

2. **Blocking — “A dispute records an amount, not lines” is false, and the built line-level protection differs from the proposed residual-balance rule.**

   **Line:** `scenarios/disputes.md:229`, affecting `:236–240`.

   **Evidence:** The mirrored patch explicitly supports optional allocations of the disputed amount to bill lines (`sql/v5.4.2-25-disputes.sql:62–65`). Its line-level protection reader distributes protection over those named lines, or proportionally over positive bill lines when none are named (`:3427–3457`).

   With no named lines, this example’s $60.40 protection is distributed as:

   - Usage: $60.40 × $90.00 ÷ $151.00 = **$36.0000 → $36.00**.
   - Gas cost: $60.40 × $61.00 ÷ $151.00 = **$24.4000 → $24.40**.

   After the $90.60 payment, SCN-0180 instead treats the entire remaining $60.40 gas-cost balance as protected. That may be the desired core behavior, but it is not the built reader’s allocation. The bill-level reader also returns the determination’s recorded amount without deducting payments (`:3389–3402`).

   **Fix:** Say that **this example records no disputed-line breakdown**, rather than claiming the capability does not exist. Specify how the core converts the recorded protection into remaining protection after payment, including how that calculation relates to the built line-level reader. Add an explicit named-line variant or state that its treatment remains open. Keep the recorded determination and the effective unpaid protection distinct in assertions.

3. **Blocking — “Settled by rule” overstates the cited authority for choices that change where money goes.**

   **Line:** `scenarios/disputes.md:229`, `:243–245`.

   **Evidence:** Answer 16 settles the two tiers for disconnectable charges versus non-disconnectable backbills (GBM `application/kyle-decisions-2026-11-05-scenario-batch-2.md:39`). It does not expressly settle how a partially protected bill consumes payments, how penalty-only exposure ranks, or how temporarily deferred debt ranks after a dispute closes.

   Ryan’s November 28 ruling settles when the unpaid disputed amount falls due, not which debt receives a payment (`application/DECISION-LOG.md:15`). The supplied §7.45 text grants a temporary right to withhold an amount; it does not prescribe payment allocation (`application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt:494–504`).

   Preserving `min(original protection, remaining bill balance)` is a reasonable protective proposal for Pecan Flat: it minimizes the unprotected balance. Proportional consumption or disputed-first consumption exposes more money to collections. That supports the proposal but does not establish the universal rule, particularly at Bluebonnet, where reducing penalty exposure and reducing disconnection exposure can favor different bills.

   **Fix:** Mark the extension as a proposed reading and route the money-allocation conflict to Kyle, with Ryan owning the platform-policy choice. Present the concrete alternatives and their penalty/disconnection consequences. Preserve the Pecan Flat examples as provisional expected results rather than claiming existing rulings conclusively settle them.

4. **Should-fix — The period after protection ends has no executable allocation example.**

   **Line:** `scenarios/disputes.md:229`, `:246`.

   **Evidence:** The scenario declares that an amount remains second-tier until its new due date, but expressly omits figures. SCN-0174 distinguishes the next-bill default from the original-due-date setting (`scenarios/disputes.md:129–132`); Ryan’s ruling likewise distinguishes them (`application/DECISION-LOG.md:15`). An ordinary newer bill is also not yet disconnectable before its due date, so “can ground a disconnection” needs to distinguish ordinary charges from specially deferred amounts.

   **Fix:** Add a payment with both November’s carried balance and another open bill present, after resolution or expiry but before February 1. Specify the competing bill, payment date, payment amount, allocation, remaining balances and penalty base. Repeat under the original-due-date setting, and specify behavior on the new due date itself. Mark allocation outcomes provisional until finding 3 is resolved.

5. **Should-fix — Credits and Gulf Plains are asserted without enough facts or outcomes to build tests.**

   **Line:** `scenarios/disputes.md:245–246`.

   **Evidence:** Gulf Plains receives only a general assertion despite its average-usage limitation. SCN-0169 supplies the needed figures: bill **$240.00**, protected **$112.50**, initially payable **$127.50** (`scenarios/disputes.md:24–41`). The credit sentence does not distinguish applying an existing customer credit from correcting the disputed charge. Those are materially different events; the application record supports a customer-credit source (`sql/v5.4.2-23-cash-reversals-positions-application.sql:1434–1435`, `:1462`).

   **Fix:** Add a dated Gulf Plains partial-payment example. Under the proposed residual-protection rule, a $50.00 payment would leave $190.00 open, $112.50 protected and $77.50 unprotected; its penalty would be **5% × $77.50 = $3.8750 → $3.88**. Show the component applications too.

   Separately add an existing-credit application with its amount, availability date, target selection and remaining protection. Distinguish it from a correction that reduces the disputed charge. Keep SCN-0169’s unresolved interpretation questions visible.

6. **Should-fix — Case (d) needs separate treatment of direction, excess money and recording.**

   **Line:** `scenarios/disputes.md:241–242`.

   **Evidence:** SCN-0091 supports honoring a bill direction, but its example pays exactly the directed bill’s balance; it does not establish where excess directed money goes (`scenarios/cash.md:236`, `:242`). Here $190.20 is directed to a bill owing only $60.40, and the remaining $129.80 automatically pays December.

   SCN-0091 also explicitly calls customer-direction recording unbuilt (`scenarios/cash.md:231`). The existing override requires both a user and a reason (`sql/v5.4.2-23-cash-reversals-positions-application.sql:1445–1447`). Saying an online payment has no operator does not supply a valid record.

   **Fix:** State the spillover rule explicitly, with its authority or provisional status. Specify the payment channel. For an operator-entered direction, identify that the operator and reason are recorded; for an online direction, retain an explicit unbuilt-recording gap. State separately which applications record the direction and which record ordinary allocation of the remainder.

   The gap in **automatic** recording for (c) is genuine: restriction and floor-over-restriction apply to agency restrictions, undo is negative, and an operator override requires an actual operator choice (`:1439–1447`, `:1464`, `:3525–3542`). Narrow “no recorded basis fits” to automatic protected-debt ordering; a genuine manual override remains representable.

7. **Should-fix — The cash pointer suggests that -25 builds disputed-payment allocation.**

   **Line:** `scenarios/cash.md:3`.

   **Evidence:** The pointer labels SCN-0180 simply “(-25)” immediately after statements about mirrored cash functionality. SCN-0180 itself correctly distinguishes the determination in -25, applications in -23, core allocation and the basis gap (`scenarios/disputes.md:228`). The -25 header describes dispute records and readers, not a payment-allocation implementation (`sql/v5.4.2-25-disputes.sql:55–97`).

   **Fix:** Change the pointer to identify “dispute records -25; payment applications -23; allocation is the core’s, with a recording gap.” The disputes intro’s qualification of -26 and the README’s scenario-range update are consistent with the reviewed scope.

8. **Nit — Show four-decimal working consistently.**

   **Line:** `scenarios/disputes.md:231`, `:233`, `:238`, `:241`.

   **Evidence:** The convention requires four-decimal working and half-up rounding per line (`scenarios/README.md:28`). Several products show only the cent result.

   **Fix:** Show, for example, `12.0 × $6.85 = 82.2000 → $82.20`, and split the correction into `6.0 × $9.00 = 54.0000` and `6.0 × $6.10 = 36.6000`.

   No numerical correction is needed: (a)’s $101.00/$40.60/$4.06, (b)’s $31.00/$29.40, (c)’s $190.20/$60.40 and (d)’s $129.80/$21.80/$60.40/$6.04 reconcile. All stated weekdays checked correctly; November 20 counted as day 1 makes January 18 day 60. The reviewed new text contains no literal table or column names.
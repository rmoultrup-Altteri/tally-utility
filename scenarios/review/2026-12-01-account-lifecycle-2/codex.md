**Verdict: not ready.** The requested arithmetic and all 89 weekday occurrences in `account-lifecycle.md` check out. Most round-13 findings are fixed, but legal wording, policy ownership, incomplete fixtures, and several lifecycle paths still need correction.

This was a read-only review; no files were edited. I checked the revised scenarios, commit `1948f15`, all three previous reports, the cast, related scenarios, GBM rulings and invariants, and relevant final definitions in `sql/tu.sql`. Verification was source inspection and independent arithmetic/date calculation, not database execution.

Below, **A** means `scenarios/account-lifecycle.md`; **GBM** means `/Users/ryanscomputer/code/gas-billing-memory`.

**Numbered findings**

1. **Blocking — SCN-0191: the rule extends an application-refusal exception to disconnection.**  
   **Location:** [A:221](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:221), also `A:225–230`.

   The sentence makes evasion an exception both to refusing an application and to disconnecting service. The cited §7.45(3)(C)(vi) supplies that exception for refusal; §7.45(4)(E)(i) separately prohibits disconnection for a previous occupant’s delinquency and contains no such exception. The supplied text is at `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt:245–247` and `:290–293`; the distinction also appears in the [RRC’s published rule](https://www.rrc.texas.gov/media/tkfkdxtk/chapter7-all-effective-march-16-2026.pdf).

   Branch (c) also supplies shared residence and a relationship, but no finding that the application actually seeks to evade payment. Supervisor review is reasonable; those facts alone should not become the expected refusal.

   **Fix:** Separate application refusal from disconnection. In (c), distinguish a referral for review from a documented evasion determination. Include a legitimate household-change branch that must be served. Put any proposed disconnection exception to Kyle/counsel with its authority.

2. **Should-fix — SCN-0183, 0187, 0188 and 0191: policy choices need Ryan’s ruling.**  
   **Locations:** [A:158](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:158), `A:18`, `:179`, `:231`; `scenarios/cast.md:26`.

   The file establishes a reminder-recurrence rule, a returning-debtor setting defaulting to “no,” and a new city-system default for predecessor debt. Pecan Flat’s referral timing is an invented utility setting. None is presented as awaiting Ryan’s ruling. The review brief expressly says utility settings and their defaults are Ryan’s decisions; `application/DECISION-LOG.md:53` distinguishes bookkeeping from policy/defaults affecting money.

   Deduplicating an exception is bookkeeping. Choosing when it recurs is an operational policy. Likewise, “fail toward protection” supports a proposed default but does not establish that Ryan approved it.

   **Fix:** Keep the protective behavior as explicitly provisional. Add an **Open for Ryan** covering these settings/defaults, distinguishing invented test values from approved platform defaults. Keep statutory limits and tariff interpretation with Kyle/counsel.

3. **Should-fix — SCN-0192: the referenced Kyle question does not decide this deposit outcome.**  
   **Location:** [A:246](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:246), also `A:235–236`.

   SCN-0184(2), at `A:110`, asks whether moving service to another house is a disconnection. SCN-0192 ends an existing workshop service without transferring it anywhere. A ruling that preserves a deposit during a transfer need not preserve it when one of two services terminates. The one-deposit-balance ruling determines representation, not refund entitlement.

   **Evidence:** `scenarios/cast.md:70` refunds at disconnection; GBM `application/kyle-decisions-2026-11-03-scenario-batch-1.md:29` establishes one balance/top-ups.

   **Fix:** Add an explicit question about ending one of several premises: whether any deposit becomes refundable, whether the retained amount is recalculated, and whether the workshop bill may use the deposit. Do not say the transfer answer necessarily decides it.

4. **Should-fix — SCN-0192: the mixed residential/commercial deposit fixture is incomplete.**  
   **Location:** [A:238](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:238); `scenarios/cast.md:225`.

   BB-38 has a $150 homeowner deposit while also receiving commercial workshop service. Bluebonnet’s commercial rule is twice the highest monthly bill, at least $300 (`scenarios/cast.md:69`). Neither the scenario nor the cited one-balance ruling explains which requirement controls a mixed account. There is also no posting date supporting the common assertion that no twelve-month refund has fallen due (`A:26`).

   **Fix:** Supply the deposit date and an explicit, sourced or provisional mixed-account deposit treatment. If the amount depends on an unresolved policy, identify the owner of that question. The workshop’s **$42.76 bill is correct**; this finding concerns its deposit fixture.

5. **Should-fix — SCN-0182(b): the new “technician has not been out” branch removes the final-reading input.**  
   **Location:** [A:73](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:73), with `A:67–69`.

   The given’s 6.3 Mcf comes from the technician’s February 5 visit. The alternative says the technician has not yet been out, but still issues the final bill on the usual day. It supplies no replacement reading, estimate, or calculation.

   This is a new gap introduced while fixing the indefinite wait for an open order. Distinguishing known charges from possible future charges is sound, but it does not provide a final reading.

   **Fix:** Either preserve a separately completed reading and delay only the shut-off visit, or supply an estimated-final-reading fixture following SCN-0155. State the resulting bill and deposit settlement for that branch.

6. **Should-fix — SCN-0190: the new refund outcomes need complete financial givens.**  
   **Location:** [A:212](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:212), also `A:202`, `:213`.

   BB-37’s full $150 refund assumes no earlier bills remain unpaid. The given does not say that, and “the June bill is not yet issued” does not establish payment of the May-issued bill. GP-21’s $200-plus-interest refund likewise lacks prior-balance facts, a refund date, and a worked interest amount.

   **Evidence:** `scenarios/cast.md:70` requires application to amounts owed; the supplied law at `tac7-45.txt:418–421` makes the regulated refund net of unpaid service bills. This is the same missing-fixture problem repaired in SCN-0186 at `A:136`.

   **Fix:** State that earlier bills are paid, date the refunds, and calculate GP-21’s interest through the preceding day. For example, a May 17 refund with no earlier interest credits would accrue **$1.51 for October–December 2026 plus $1.86 for January 1–May 16, 2027: $3.37**.

7. **Should-fix — The status table leaves estimated-final closure and existing inactive accounts ambiguous.**  
   **Location:** [A:16](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:16), `A:17–21`; SCN-0155 at `scenarios/gas-cost-zones-and-reads.md:544`.

   “Final billed” includes an estimated-final correction still to come; “closed” means nothing remains to act on. Yet SCN-0155 expressly permits closing before that correction arrives. Both paths may be intended, but the proposal does not state what chooses between them.

   Separately, “inactive is not used” prevents new core use but gives an already-inactive account no exit. Inactive remains a valid existing database state (`sql/tu.sql:17758`), and the proposal’s migration exception does not address it.

   **Fix:** Define whether an expected correction prevents closure or whether closure depends only on presently recorded obligations. Give an existing inactive account a migration/reclassification path that preserves its history.

8. **Should-fix — SCN-0187: the common death rule describes a permanent block, while the scenario describes a releasable hold.**  
   **Location:** [A:21](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:21), compared with `A:150`, `:158–162`.

   The common section says the dated death fact, “while it stands,” blocks collections. Death remains a historical fact after estate/survivor resolution. R-08 instead specifies a hold until changeover; CI-085 requires resolution before subsequent collections activity.

   **Evidence:** GBM `application/kyle-decisions-2026-10-15-waves-1-to-7-and-texas-first.md:35`; GBM `application/canonical-invariants.md:1490`.

   **Fix:** Make the blocking condition the **unresolved death hold**, not the continued existence of the death record. Preserve the current protective provisional outcome for GP-19 while its disposition remains unanswered.

9. **Should-fix — The new shut-off exception is broader than the fire scenario it fixes.**  
   **Location:** [A:7](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:7), compared with SCN-0190 at `A:200–211`.

   The common rule says that, where gas was shut off before the reading, the shut-off day ends the holding. That wording also reaches seasonal shut-offs followed by a later reading, although SCN-0190 explicitly preserves the holding throughout. A nonpayment shut-off likewise need not establish a move-out.

   **Fix:** Limit the exception to an independently established end of responsibility, with a later reading measuring usage through that end. Physical shut-off alone must not end a holding.

10. **Should-fix — Some round-13 transition tests remain unwritten.**  
    **Location:** [A:264](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:264), with the proposed moves at `A:17–19`.

    SCN-0191 and 0192 cover two important missing cases, and SCN-0188(f) adds collections → active. There is still no worked cancelled-move-out path exercising final billed → active, no returned-final-payment path after closure, and no concrete evening-keying test. The latter matters because the database records server time and deposit evidence uses its UTC date (`sql/tu.sql:17817–17821`, `:36141–36146`).

    The explicit deferral of nonpayment-disconnection → move-out until the collections patch is reasonable sequencing, but it is not completion. The landlord-deposit, migration, and dispute/protection cases remain deferred too.

    **Fix:** Add the three short transition/date tests above and retain the other cases as explicit outstanding coverage, rather than treating round-13 coverage findings as fully resolved.

11. **Nit — SCN-0184: B’s first bill still has no due date.**  
    **Location:** [A:106](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:106).

    The bill issues April 5. Gulf Plains allows twenty days and now explicitly does not shift weekend due dates (`scenarios/cast.md:85–87`).

    **Fix:** Add **due Sunday, April 25, 2027**. This is the remaining half of Fable finding 14; SCN-0186’s missing refund date was fixed.

**Round-13 reconciliation**

The following accounts for every blocking and should-fix item in all three reports. “Fixed” means the original defect is resolved; new defects introduced by the replacement text are identified above.

| Previous report/items | Disposition | Current evidence or remaining issue |
|---|---|---|
| Opus B1; Fable 4; Codex 15 — wrong Kyle answer | **Fixed** | Answer 15 at `A:99`, `:110`. |
| Opus B2; Fable 2; Codex 1 — dropped refund-due mechanism | **Fixed** | `A:109`, `:257` describe accepted evidence, not an automatic listing; matches `sql/tu.sql:36141`, `:36602`. |
| Opus B3; Fable 5 transfer/inactive portions; Codex 9 | **Fixed for the transfer** | Gap remains active at `A:109`; existing inactive accounts remain finding 7. |
| Opus B4; Codex 8 — unpaid March bill | **Fixed** | Paid March 18, nothing else owed, at `A:136`. |
| Opus B5; Fable 1 — deposits already due back | **Fixed for the original customers** | New dates at `A:38`, `:101`, `:152`, `:202` and cast rows. New BB-38 fixture is finding 4. |
| Opus B6; Fable 3; Codex 4 — forwarding address impossible | **Fixed** | `A:24`, `:74`, `:136`, `:260` distinguish current address from history. |
| Opus B7; Fable 6 interest portion; Codex 14 | **Fixed** | Separate accrual and credit, $36.74 residual, at `A:159`. |
| Opus S1; Fable 11 zero-refund portion; Codex 2 | **Fixed** | Zero refund recorded December 10 at `A:87`; common paid-status requirement at `A:9`. |
| Opus S2 — initiated versus paid refund | **Fixed** | Explicit at `A:9`, `:40`, `:55`, `:138`. |
| Opus S3; Fable 12 — recording time versus business date | **Partly fixed** | Correct explanation at `A:10`; concrete evening test still absent, finding 10. |
| Opus S4/S15; Fable 5/6 death-status portions; Codex 16 | **Partly fixed** | Lifecycle walk and protective residual-debt hold added at `A:157–162`; hold/fact distinction remains finding 8. |
| Opus S5 — collections means referral | **Fixed in meaning** | `A:18`, `:88`; policy approval is finding 2. |
| Opus S6; Fable 5 closed-reopening refusal | **Fixed** | Today/proposal distinction at `A:175`. |
| Opus S7; Fable 5 corrections/returned-money portions | **Partly fixed** | Reopening reasons widened at `A:17`; SCN-0155 pointer added. Closure timing remains finding 7. |
| Opus S8; Fable 7; Codex 7 — open order delays refund | **Fixed as to the original rule conflict** | Known charge versus possible later charge at `A:65`, `:73`; new missing-reading input is finding 5. |
| Opus S9 — omitted fee and billing a closed account | **Fixed** | `A:65`, `:74` cite answer 7 and correctly distinguish bill acceptance from status refusal. |
| Opus S10; Codex 12 — allocation without a reading | **Partly fixed** | No-reading allocation is provisional at `A:127`. The landlord-agreement treatment at `A:115` should also explicitly identify its relationship to the still-open SCN-0167 batch-9 question, rather than suggesting that entire choice has been ruled. |
| Opus S11; Fable 6/16 — deceased notices and new account | **Fixed** | Estate-addressed bills and explicit ruling conflict at `A:157`, `:159`, `:162`. |
| Opus S12; Fable 6 recurrence portion; Codex 17 | **Partly fixed** | Removed from Kyle, correctly; recurrence was then settled without Ryan, finding 2. |
| Opus S13; Fable 8; Codex 6 — seasonal deposits and off record | **Fixed as to the original defects** | Protective provisional refunds, both utilities, relevant clauses, and unbuilt off record at `A:199–214`. Financial completeness remains finding 6. |
| Opus S14; Fable 13; Codex 11 fire portion/18 | **Fixed for SCN-0189** | Full calculation and dated vacancy/demolition at `A:186–194`; overbroad common exception is finding 9. |
| Opus S16; Fable 5 return-from-collections portion; Codex 19 | **Partly fixed** | Collections → active added; cancelled move-out and other coverage remain finding 10. |
| Opus S17 — missing cast facts | **Fixed** | Hours/fees and Gulf Plains penalty at `cast.md:72–73`, `:87`. |
| Fable 10 — landlord holding, records and dates | **Fixed** | Own-home holding, agreement dates, tenant refund/status dates at `A:114–126`. |
| Fable 11 remaining portions — $20 charge and recurring penalties | **Fixed** | Explicit provisional reading/Open and monthly penalties at `A:89–92`; no-write-off-age fixture in cast. |
| Codex 3 — minimum setting called built | **Fixed** | Marked not built at `A:25`, `:114`. |
| Fable 9; Codex 5 — unavailable draft deletion route | **Fixed** | `date-tracking-and-immutability.md:104`; matches final void and locked-read guards. |
| Codex 10 — state before final bill | **Fixed** | Active includes finalization at `A:15`. |
| Codex 11 no-move switch portion | **Fixed** | January 13 reading/January 14 start at `A:127`. |
| Codex 13 — June bill both has and lacks usage | **Fixed** | Explicit periods at `A:208–210`. |

For the previous **nits**: Opus N1–N6 and N8–N10 are addressed; N7 is only partly addressed because the proposed returning-debtor setting still needs Ryan. Fable 14 is partly addressed, as finding 11 explains; Fable 15–16 and Codex 20 are fixed.

Two alternatives deliberately not taken are defensible:

- Keeping transfer gaps **active**, instead of redefining inactive, removes the original overlap and fits R-10.
- Crediting GP-19’s separately calculated interest against its debt, instead of paying it out while money remains owed, fits Kyle’s one-pot ruling. GBM’s October 30 decision explicitly says a credit is not refundable while the customer’s net position is owed. The new $3.02 treatment is coherent.

**Figures and dates**

| Check | Independently recomputed result |
|---|---|
| SCN-0187, September–December 2026 | 122 days; $200 × 3% × 122/365 = 2.0055 → **$2.01** |
| SCN-0187, January–March 15, 2027 | 74 days; $200 × 2.5% × 74/365 = 1.0137 → **$1.01** |
| SCN-0187 residual | $239.76 − $200 − $3.02 = **$36.74** |
| SCN-0189 bill/refund | Rounded taxable lines $30.27; taxes $0.30 + $0.08 → **$30.65**; refund **$119.35** |
| SCN-0190 June-issued bill | $14.75 + $1.36 + $2.14 + $0.16 + $50 = **$68.41** |
| SCN-0190 fully off periods | **$14.75** each |
| SCN-0190 October-issued bill | $14.75 + $50 = **$64.75** |
| SCN-0192 workshop bill | Rounded taxable lines $40.06; state $2.50 + county $0.20 → **$42.76** |
| SCN-0183 referral | January 1 + 30 days = **Sunday, January 31, 2027** |
| Named weekdays | **All 89 occurrences in A match** |

The unchanged worked bills and refunds also reconcile. The February 12 Bluebonnet bills fall due February 27 and shift to March 1. SCN-0189’s June 15 bill is due June 30.

SCN-0192 correctly uses **SC-R**, including $3.41 distribution, and taxes commercial rather than residential service. Its state/county treatment matches `cast.md:54`, `:77` and the outside-city commercial example in `tax.md:84–95`.

**Status-table walk**

| Scenario | Result against the proposal |
|---|---|
| 0181 | Active → final billed → closed fits; pre-refund close refused. |
| 0182 | Finalization remains active; final billed → closed → final billed fits. Branch (b) needs its reading fixture. |
| 0183 | Final billed → collections on referral → closed fits; recovery credit reopens to final billed. |
| 0184 | Active throughout both transfer variants fits. |
| 0185 | Departing tenant final billed → closed; landlord remains active; incoming tenant active fits. |
| 0186 | Applicant active before holding; departing account final billed → closed; returned refund reopens under the proposal. |
| 0187 | Active → final billed with unresolved hold fits, subject to finding 8. |
| 0188 | Closed → active and collections → active fit; unsupported closed → final billed is refused. |
| 0189 | Active during finalization → final billed → closed fits. |
| 0190 | Active throughout fits; common shut-off wording needs narrowing. |
| 0191 | New account active fits; explicitly add the predecessor’s final billed → collections assertion. |
| 0192 | Account stays active while the workshop receives its final bill; deposit decision remains provisional. |
| 0155, 0167, 0168 | Widened reopening reasons accommodate corrections; early-close policy remains ambiguous. |
| Cash 0088 | Branch (a) already retains $4.17 credit, so it should remain final billed, not be assumed closed. Branch (c) can reopen if previously closed after disposal of that credit. |
| Periods/aging 0026(c) | The restored $50 credit requires reopening a previously closed account to final billed; the widened table covers it. |

**“Settled by rule” and Open-question triage**

- **A:22, status meanings/moves:** Mostly bookkeeping, but “all settled except two” overstates the position while closure behavior remains ambiguous. The December 1 decision-log entry also says the proposed matrix goes to Kyle.
- **A:73, unworked order:** The known/potential-charge distinction is defensible; repair the reading fixture.
- **A:158, recurring death review:** Deduplication is bookkeeping; recurrence needs Ryan.
- **A:177, customer search:** Properly settled as operational behavior; duplicate names must not force identity matching.
- **A:179, returning debtor:** A utility setting with a proposed default; Ryan must rule it.
- **A:195, replacement structure:** Acceptable as a clearly identified record-model proposal. R-10 alone does not expressly define demolition/reconstruction identity.
- **A:214, paid seasonal months counting:** Consistent with the stated paid-bill qualification; no additional Kyle question is necessary merely because usage is zero.
- **A:231, city predecessor-debt default:** Protective, but a newly selected platform policy; submit it to Ryan.

The existing Kyle questions about Pecan Flat’s $20 charge, transfer gaps, city disconnection wording, no-notice allocation, estate liability, late penalties during the death hold, survivor account identity, and seasonal refunds are genuinely money/law/rule-conflict questions. Their current scenarios give enough context for a ruling or referral to counsel. SCN-0192 needs its own explicit question rather than relying solely on SCN-0184. The gas-off-fee tax question remains appropriately assigned to the tax advisor.

No table or column names were found in the scenario prose.
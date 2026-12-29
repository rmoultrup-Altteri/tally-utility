**Verdict: not ready.** Most round-34 findings are fixed. Four should-fix issues remain, including two contradictions introduced by the edits. No remaining blocking finding is established.

References below use the current checkout’s line numbers. Review scope was commit `d3d0cff`, its affected scenarios and findings, and the dependencies needed to check those changes.

**Should-fix**

1. **SCN-0229(a) gives a downward correction a new due date, contrary to the settled correction rule.**

   The replacement bill is now explicitly issued February 25 and due March 12. The arithmetic for that interval is correct, but a downward correction keeps the original due date: **Monday, February 22**. SCN-0033 states that rule, and the reading-dispute example follows it.

   In (d), March 12 correctly applies to the **$9.04 hidden undercharge**. Describe that distinction explicitly rather than giving the entire replacement bill a new age.

   Evidence: [account-lifecycle.md:507](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:507), [account-lifecycle.md:510](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:510), [cancel-rebill.md:264](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cancel-rebill.md:264), [cancel-rebill.md:344](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cancel-rebill.md:344), [disputes.md:90](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/disputes.md:90).

2. **SCN-0226(d)’s revised “Today” sentence assigns a future effective date to an undated record.**

   The move-in is now explicitly keyed **June 9 for June 11**, but the outcome says that this “re-pointed the premise to BB-58 from Jun 11.” Today’s record has one current customer and no dated holding. Changing that pointer on June 9 changes it then; it cannot schedule the change for June 11.

   Separate the proposed holding’s June 11 start from today’s immediate June 9 overwrite. The existing wording understates the exposure before June 11 and contradicts the common section.

   Evidence: [account-lifecycle.md:456](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:456), [account-lifecycle.md:462](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:462), [account-lifecycle.md:6](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:6), [tu.sql:4440](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:4440).

3. **The landlord’s provisional retention answer still relies on an unanswered requirement to collect another $300.**

   SCN-0230 now correctly makes spell-end refunds and calendar-month qualification Open. However, its reason for retaining the deposit provisionally is that returning it would require another **$300 at every subsequent spell**. That consequence is asserted rather than included in Kyle’s question. Whether an ongoing agreement permits or requires a fresh deposit after a spell-end refund is part of the money question; the account’s continued existence alone does not answer it either way.

   Add that question explicitly and identify the customer-protective provisional treatment of both the refund and any subsequent deposit demand. Merely marking the refund interpretation Open does not fully address the round-34 objection to retaining the money.

   Evidence: [account-lifecycle.md:516](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:516), [account-lifecycle.md:526](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:526). Compare the explicitly unanswered repeat-deposit question at [account-lifecycle.md:216](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:216).

4. **Fable S8’s same-day refund-start/returned-check case remains missing.**

   SCN-0228 now starts the refund June 10 and returns the check June 11. Its additional sentence covers a return before initiation, but there is still no case where **both acts occur on the same day**, with their order specified. That matters because the built application guard checks whether initiation has already been recorded, rather than deciding solely from the events’ calendar dates.

   Add the two ordered variants, or explicitly defer this case in “Not yet written.” The late-stop case can reasonably remain covered by the paid-refund convention and SCN-0225.

   Evidence: [account-lifecycle.md:486](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:486), [account-lifecycle.md:494](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:494), [account-lifecycle.md:559](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:559), [tu.sql:36415](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:36415).

**Round-34 disposition**

Every blocking and should-fix finding is accounted for below. “Fixed” means the requested scenario correction is present, not that the proposed core behavior is built.

| Previous finding | Disposition and current evidence |
|---|---|
| Opus 1; Fable B3 — meaning of “recorded paid” | **Fixed.** Approval starts the refund; check issuance or transfer sending records payment. Common section and preamble agree: `account-lifecycle.md:9,447,456,486`. |
| Opus 2; Fable S2; Codex 1 — stopping a started refund | **Fixed.** Open with Kyle, refund proceeds provisionally, conflicting rules identified; utility-setting rows removed: `account-lifecycle.md:484,495,553`; `cast.md:28–30,70–72`. |
| Opus 3; Fable S1 — September 15 weekday | **Fixed.** Tuesday: `account-lifecycle.md:454`. |
| Opus 4; Fable B2 — cancelled move-out refund and repeat deposit | **Fixed.** Both are provisional and explicitly asked; alternative amounts are stated; §7.45 is identified as analogy: `account-lifecycle.md:452,459–463`. |
| Opus 5; Fable B1 — city return-due record | **Fixed.** City due-record limitation and optional refund evidence are distinguished; finding 24 records the gap: `account-lifecycle.md:446,515,523,525,557`. |
| Opus 6 — deposit paying fees not yet due | **Fixed.** Expressly provisional under the existing Kyle question: `account-lifecycle.md:484,492`. |
| Opus 7; Fable S7 — fee bill, collections date and penalty explanation | **Fixed.** Separate fee bills and July 1 due dates are named. No July penalty is attributed to the fee-only base, not an absence of unpaid bills: `account-lifecycle.md:492–494`. |
| Opus 8 — utility-wide Friday mailing practice | **Fixed.** Replaced with case-specific issuance dates: `account-lifecycle.md:456,486`. |
| Opus 9 — landlord enters final billed without a final bill | **Fixed.** Revised (b) issues a December 1 final bill for the last holding: `account-lifecycle.md:524`. |
| Opus 10; Codex 7 — zero-balance dispute reopening | **Fixed.** Receipt of a final-bill dispute is expressly listed in the status table; scenario specifies remaining open during it: `account-lifecycle.md:17,500,509`. |
| Opus 11 — agreement ending during a holding | **Fixed.** Notice, November 30 boundary reading, December 1 vacancy and final bill, deposit application and refund are specified: `account-lifecycle.md:520,524`. |
| Fable S3; Codex 2 — landlord spell-end and twelve-month readings | **Partial.** Both interpretations are Open and the calendar-month outcome is provisional. The customer-protection rationale still assumes a mandatory repeat deposit: finding 3 above. `account-lifecycle.md:516,523,526`. |
| Fable S4 — deciding between applicants on the owner’s word | **Fixed.** Law question is Open; first documented applicant receives service provisionally, and the later owner’s letter does not terminate that holding: `account-lifecycle.md:468,475–478`; `cast.md:72`. |
| Fable S5; Codex 4 — acceptance gate and unexplained supervisor | **Fixed.** Acceptance precedes a holding; overlap protection is a separate database backstop; supervisor selection is removed: `account-lifecycle.md:477,479`. |
| Fable S6 — never-served applicant’s return reason and finding 21 | **Fixed.** City due-record limitation replaces the inconsistent reason claims; finding 21 is scoped to the missing holding record: `account-lifecycle.md:462–463,554,557`. |
| Codex 3 — unserved applicant’s refund entitlement | **Fixed.** Explicitly Open with a provisional full refund, carried into SCN-0227 by reference: `account-lifecycle.md:452,462–463,468`. |
| Fable S8 — partly applied deposit | **Fixed.** New (c) states $103.85 retained, $11.79 owed and no provisional top-up: `account-lifecycle.md:461,463`. |
| Fable S8 — landlord’s unbilled/mid-spell ending | **Fixed.** New (b) supplies the final-bill and refund sequence: `account-lifecycle.md:524`. |
| Fable S8 — upward correction | **Fixed as coverage.** New (d) supplies $124.79 corrected total and $9.04 owed. Its due-date description needs the distinction in finding 1: `account-lifecycle.md:510`. |
| Fable S8 — competing applicant after service begins; owner never answers | **Fixed by revised rule / rightly displaced.** A begun holding survives the owner’s letter, and owner silence no longer suspends both applications: `account-lifecycle.md:468,476`. |
| Fable S8 — same-day ordering; stop attempted after payment | **Partial.** Same-day ordering remains missing. A separate after-payment branch is reasonably covered by the issuance convention and SCN-0225: `account-lifecycle.md:447,486–494`. |
| Fable S9 — refusal/refund dates | **Fixed.** BB-58’s June 15 refund and BB-60’s June 21 refusal/June 22 card refund are specified: `account-lifecycle.md:462,475–476`. |
| Codex 5 — unexplained extra day without service | **Fixed.** The delayed June 25 start is removed; BB-59 receives service June 22: `account-lifecycle.md:475–476`. |
| Codex 6 — pre-bill dispute path | **Fixed.** Reading dispute February 5, separate bill dispute February 6, both resolved together: `account-lifecycle.md:509`. This matches the immutable dispute identity guards at `sql/tu.sql:54207,54316`. |
| Codex 8 — imported re-read fee rule | **Fixed.** No charge either way because Bluebonnet names no re-read fee: `account-lifecycle.md:500`; `service-orders.md:35`. |

**Verification of changed figures and built claims**

All **68 weekday labels** in SCN-0226–0230 are correct. The changed monetary calculations also check out:

| Calculation | Verified result |
|---|---:|
| $150 − $46.15; $57.94 − $46.15 | $103.85 held/refunded; $11.79 owed |
| $68.60 − $64.30; remaining returned-check and mail fees | $4.30 applied; $27.70 owed |
| $64.30 + $25 + $7 + $20; plus $6.43 penalty | $116.30; $122.73 |
| Conditional stopped-refund balance | $47.70 |
| 5.3 Mcf correction, including separately rounded taxes and gas-off fee | $106.71; $9.04 credit |
| 7.3 Mcf correction, including separately rounded taxes and gas-off fee | $124.79; $9.04 owed |
| Landlord’s $9.70 plus city/district tax; taxed penalty | $9.82; $0.98 |
| $300 − $14.60 | $285.40 refunded |

The weekend adjustments to February 22, June 28 and August 2 are correct. December 1 → December 16 and December 16 → December 31 are correct; July 1 + 30 days is Saturday, July 31. March 12 is arithmetically correct for a new 15-day period, but inappropriate for the downward correction as explained above. The landlord’s $14.60 remains an explicitly invented given, not a derived tariff calculation.

The last SQL definitions support the revised claims concerning pending refunds, prohibited deposit top-ups after full receipt, terminal refunded deposits, city return-due records, account-close restrictions, and separate reading/bill disputes. The new fee-bill sequence also satisfies the issued-bill requirement for applications. The remaining false “Today” claim is the future-dated premise overwrite in finding 2.

**Nits:** none additional worth holding this round for.

**Verdict: not ready** until the four should-fix items above are resolved or explicitly deferred where appropriate.
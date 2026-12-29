**Verdict: ready.** Commit `7532171` resolves all six round-28 should-fix findings across the three reports. No new contradiction or arithmetic error found.

Reviewed the commit against `codex.md`, `opus.md`, and `fable.md` in `scenarios/review/2026-12-29-account-lifecycle-3`. References below are to [account-lifecycle.md](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md).

| Report / should-fix | Disposition | Confirmation |
|---|---|---|
| **Codex 1:** SCN-0217 omits the final bill’s late penalty | **Fixed** | [Line 312](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:312) adds the once-only **$4.12** taxed penalty on July 2 and sends **$45.30** to collections on August 15. |
| **Codex 2:** SCN-0215 omits the separate returned-check $20 fee question | **Fixed** | Lines 273 and 281–282 name both Kyle questions, provide all four possible totals, and carry those alternatives into the July 31 referral. The cut-off service charge remains separately addressed. |
| **Codex 3:** SCN-0216 presents same-day dating as settled | **Fixed** | [Line 288](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:288) explicitly labels it the stream’s proposed, customer-protective recording convention and distinguishes that convention from the quoted “promptly and automatically” language. |
| **Opus S1:** SCN-0215 settles the returned-check fee prematurely | **Fixed** | The status now says “Provisionally neither”; the outcome includes **$108.20** with the fee and **$113.82** with both fee and penalty. |
| **Opus S2:** GP-31’s active → closed path conflicts with the status table | **Fixed by withdrawing that path and explicitly deferring entry** | [Lines 337 and 346](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:346) no longer claim an ordinary transition exists. A separate supervised-history mechanism is proposed for the board; until it exists, GP-31 is not keyed. Board item 15 carries the gap. |
| **Fable S1:** SCN-0215 names only one of its two open questions | **Fixed** | Both questions and their financial consequences are explicit, including the alternative collections totals. |

The new supervised-history wording does **not** authorize an immediate exception to the existing creation restriction: it identifies a future proposal and explicitly blocks entry meanwhile. On that reading, the retained pre-go-live-only restriction and revised SCN-0219 are consistent. The mechanism remains deferred, not implemented.

Arithmetic and dates check:

- **SCN-0215:** $56.20 + $25 + $7 = **$88.20**; adding $5.62, $20, or both gives **$93.82**, **$108.20**, and **$113.82**.
- **SCN-0217:** $4.07 + $0.04 + $0.01 = **$4.12**; $41.18 + $4.12 = **$45.30**.
- The alternative deposit-settlement branch correctly remains **$202.73 applied / $47.27 refunded**: that branch pays the final bill before its penalty date.
- July 1 + 30 days is **Saturday, July 31, 2027**; +45 days is **Sunday, August 15**. July 2 is Friday, and August 2 is Monday.
- Codex’s round-28 posting-date nit is also fixed: the monthly penalty now starts explicitly on **August 2**, following nonpayment on the 1st.

No new blocking or should-fix findings. Earlier unchanged nits are outside this narrow confirmation. No files changed.
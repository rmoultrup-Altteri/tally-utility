Reviewed commit `39310a0` against round 35’s specified findings. Settled parts were not re-reviewed.

**Blocking:** none.

**Should-fix — SCN-0230’s fresh-deposit question is added, but its rationale still assumes the answer.**

[SCN-0230’s Open paragraph](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:527) now explicitly asks whether another $300 may be required and provisionally says none would be asked. However, the same paragraph still says each subsequent spell “would be new service, with a new $300 asked,” and ends by asserting a new deposit follows “unless Kyle says none may be asked.”

Those statements leave two competing defaults: no fresh deposit pending Kyle’s answer, and a fresh deposit unless Kyle prohibits it. This is the unresolved part of Codex finding 3; the added provisional answer makes the inconsistency explicit.

Remove the asserted repeat-deposit consequence or describe it conditionally: **if Kyle says each new spell requires another deposit**, spell-end refunds would create repeated demands. Retain the explicit provisional outcome that, if refunded, no fresh deposit is requested pending his answer.

**Nits:** none additional.

Round-35 dispositions:

| Finding | Status | Evidence |
|---|---|---|
| Codex 1 — correction due dates | **Fixed** | [(a)](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:508) retains Monday, February 22 for the downward correction. [(d)](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:511) assigns March 12 only to the hidden $9.04 and preserves February 22 for $115.75, matching SCN-0033. |
| Codex 2 — future-dated premise overwrite | **Fixed** | [(d)](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:462) now says the June 9 entry re-points the premise “that day,” before the final reading. |
| Codex 3 — assumed fresh $300 requirement | **Partial** | The question and provisional no-demand answer are present, but the surrounding rationale still asserts the opposite default; see should-fix above. |
| Codex 4 — same-day return/refund ordering | **Fixed** | [“The same day”](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:495) supplies both recording orders, their balances, and the core’s return-before-refund rule. The built pending-refund guard supports the distinction. |
| Opus S1 / Fable should-fix 1 — landlord spell billing | **Fixed** | [The rule](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:517) now explicitly bills tenant handoffs on the regular cycle and issues a next-day final bill only when the agreement ends. This reconciles the existing bill dates without changing figures. |

All figures and dates singled out by the brief check out:

| Check | Verified result |
|---|---|
| Return recorded first | $68.60 − $64.30 = $4.30 available for fees; $25.00 + $7.00 − $4.30 = **$27.70 owed** |
| Refund started first | $64.30 + $25.00 + $7.00 = **$96.30 owed** |
| July penalty and collections balance | 10% × $64.30 = **$6.43**; $96.30 + $6.43 = **$102.73** |
| Same-day and subsequent dates, 2027 | June 10 is **Thursday**; July 2 is **Friday**; July 31 is **Saturday**, 30 days after July 1 |
| Hidden-undercharge due date | February 25 + 15 days = **Friday, March 12, 2027** |
| Collections date | March 12 + 45 days = **Monday, April 26, 2027** |
| Preserved original due date | February 22, 2027 is **Monday** |

No other new contradiction was identified in the edits.

**Verdict: not ready.** Codex finding 3 remains partially resolved; the remaining correction is confined to SCN-0230’s Open paragraph.
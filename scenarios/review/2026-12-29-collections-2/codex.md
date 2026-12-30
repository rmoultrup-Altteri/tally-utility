Reviewed round 39 against all three round-38 reports, the supplied rule texts, the -37 design and test fixtures, and the last applicable definitions in `sql/tu.sql`.

**Blocking**

None. Both previous blocking issues are resolved: BB-63 now holds no deposit, and Pecan Flat’s $20 charge no longer cites an unsupported cut-off decision.

**Should-fix**

1. **The municipal mailing-versus-delivery question is acknowledged but still treated as settled in the outcomes.**  
   [collections.md:12](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:12) calls counting from mailing “Settled by rule,” then acknowledges that mailing versus delivery remains with Kyle. The municipal outcomes nevertheless use mailing unconditionally: Pecan Flat’s June 8 order and Bluebonnet’s July 12 cut-off ([collections.md:33](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:33), [collections.md:53](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:53)). The design’s minimum elapsed-day check does not resolve that open question.

   State the provisional treatment explicitly and supply delivery facts, or use the protective delivery-based outcome pending Kyle. **Opus S6 remains incompletely handled.**

2. **The added “What stops each act” row still does not specify the cities’ choices by act.**  
   [cast.md:177](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:177) lists pledges, medical holds, plans, weather and closed days together, without saying which stop notices, orders or executions. The referenced rows describe protections but do not provide that mapping. This matters: the design requires conditions **for each act**, and weather applies to execution rather than ordering ([design:34](/Users/ryanscomputer/code/tally-utility-scenarios/application/collections-rules-build-2026-12-23/v5.4.2-37-design.md:34), [design:70](/Users/ryanscomputer/code/tally-utility-scenarios/application/collections-rules-build-2026-12-23/v5.4.2-37-design.md:70)).

   State the municipal lists separately, or explicitly adopt a named mapping with stated exceptions. A tester otherwise still invents policy. **Opus S7 and Codex finding 5 are only partially resolved.**

3. **The late medical filing also includes a signed installment agreement, so its actual cut-off outcome needs stating.**  
   Case (e) receives the request, physician’s statement **and signed installment agreement** on February 3 ([collections.md:65](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:65)). Its outcome says the filing is late and the cut-off “may go ahead under the rest of the rule” ([collections.md:75](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:75)). But case (d) explicitly recognizes the agreement’s independent protection, and the designed Texas row stops both ordering and execution for a payment arrangement ([collections.md:74](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:74), [battery-37.sql:492](/Users/ryanscomputer/code/tally-utility-scenarios/tests/v5.4.2-37/battery-37.sql:492)).

   Specify whether the agreement is effective and kept. If so, deny the statutory medical hold but keep disconnection blocked by the plan. If the intended outcome is an eligible cut-off, supply facts establishing why no plan protection applies.

4. **The new no-reading approval branch overstates what the built guards admit.**  
   [collections.md:93](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:93) says that with supervisor approval the visit is admitted. The reading guard accepts `no_evidence_approval_id`, but the field-visit guard separately **rejects that approval when evidence references are present** ([tu.sql:60284](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:60284), [tu.sql:57778](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57778)). A photograph identifying the meter, without a usable reading, therefore changes the result.

   Give the accepted branch explicit no-evidence facts and valid captured identifiers. Add or flag the evidence-present/no-reading case rather than claiming approval alone suffices. **Codex finding 7’s added test needs this qualification.**

**Nit**

5. **The late-keyed-payment branch still mentions a later decision that the revised common rule forbids.**  
   [collections.md:92](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:92) says “a later decision is kept beside it.” The common rule now says a clearing payment produces **no new decision**, because no condition means paid ([collections.md:14](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:14)). State that the visit remains recorded and the payment/error remedy is recorded afterward; reserve the later-decision explanation for an actual supported blocking condition.

6. **The previously requested too-short-notice boundary is still missing.**  
   The rewritten notice example supplies the valid February 3 → February 10 boundary ([collections.md:70](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:70)), but no case names February 9 and expects refusal. Add that compact negative case to pin the working-day calculation. **Fable S8.3 is only partially addressed; its medical-filing boundary is now covered.**

**Round-38 disposition**

- **Opus:** B1–B2 resolved; S1–S5 and S8–S11 resolved or soundly handled; S6–S7 remain as findings 1–2 above. N1–N11 are adequately addressed.
- **Fable:** B1 and S1–S7 are adequately handled, subject to the remaining municipal-clock issue above. S8’s partial payment, late-keyed payment, medical boundary and Texas closed-day cases are added. Signing is now explicit; never signing is expressly deferred. The short-notice boundary remains missing. N1–N9 are addressed.
- **Codex:** Findings 1–4, 6, 8 and 9 are adequately handled. Finding 5 remains incomplete; finding 7’s new branch needs the qualification above.

**Checks that passed**

All explicit 2027 weekdays and monetary calculations check out, including Bluebonnet’s separately rounded tax lines.

For SCN-0233, the four clock combinations yield:

| Five-day starting point | Overlapping notice | Sequential notice |
|---|---:|---:|
| After January 25 due date | February 2 | February 9 |
| After January 26 delinquency date | February 3 | February 10 |

The chosen provisional February 10 outcome is consistent. February 12 is barred before Saturday; February 15 is closed; February 16 is the next available day, weather permitting. The notice is then 13 days old.

The forecast’s issue time and coverage are now stated; the high/low alternatives and next-day recovery are consistent. February 2 filing distinguishes the two medical deadlines correctly. February 3–22 comprises 20 days, making February 23 the first day after the hold; the notice is then 20 days old. The independent plan protection needs the clarification in finding 3.

The remaining checked built/design claims, BB-63 and GP-35 cast changes, and README row are consistent.

**Verdict: not ready.**
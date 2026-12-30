Reviewed commit `7f0d6e4` against its parent, all three round-39 reports, the supplied rule texts, the -37 design, and the applicable last definitions in `sql/tu.sql`.

**Blocking**

None.

**Should-fix**

1. **SCN-0234 (g) still claims admission without facts the built guard requires.**  
   [collections.md:94](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:94) says a visit with approval and “nothing captured” is admitted. An executed visit must nevertheless capture a meter serial and service-point number; the no-evidence approval does not waive those requirements ([tu.sql:57772](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57772)). The identifiers must match, or the visit also needs the applicable mismatch approval ([tu.sql:57784](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57784)).

   Replace “nothing captured” with explicit facts: no reading or evidence attachments, but valid captured identifiers matching the expected meter and premise, plus the required door hanger. **Round-39 Codex finding 4 remains partially unresolved.**

2. **The new short-notice case treats an originally defective notice as usable merely by waiting longer.**  
   SCN-0232 (e) mails July 6 naming July 12, then permits that notice to support a July 19 cut-off ([collections.md:49](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:49), [collections.md:57](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:57)). Bluebonnet’s stated policy requires notice at least ten calendar days **before the day it names** ([cast.md:169](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:169)). This notice supplies six.

   The database’s elapsed-wait check supports refusing July 12; passing that check later does not establish compliance with the stated policy. Ryan’s accepted stale-date case concerns a period **changed after mailing**, not a notice defective when issued ([DECISION-LOG.md:22](/Users/ryanscomputer/code/tally-utility-scenarios/application/DECISION-LOG.md:22)).

   Specify a corrected notice and count from its actual mailing, or explicitly establish the policy for correcting an initially short notice. The requested negative case is now present, but its recovery outcome needs correction.

3. **The forecast’s fixed 6:00 a.m. start is a substantive interpretation, not settled bookkeeping.**  
   [collections.md:13](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:13) declares the interpretation settled because the forecast covers the crew’s working day. The supplied rule instead specifies the “next 24 hours” ([tac7-460.txt:28](/Users/ryanscomputer/code/tally-utility-scenarios/application/wave3-build-2026-10-18/sources/law-text/tac7-460.txt:28)); the design requires coverage of the rule’s hours ([design:70](/Users/ryanscomputer/code/tally-utility-scenarios/application/collections-rules-build-2026-12-23/v5.4.2-37-design.md:70)).

   For a 2:00 p.m. execution, the stated forecast extends only sixteen hours forward. Covering the working day does not resolve which twenty-four-hour interval governs. Mark this interpretation Open for Kyle and supply sufficient forecast coverage for the protective provisional outcome. **Opus N5 is not soundly resolved by the new “settled by rule” label.**

**Nit**

4. **BB-63’s deposit-date correction was not propagated to the cast.**  
   [collections.md:47](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:47) now credits the deposit starting January 16 and says the credit is exhausted by March. [cast.md:282](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:282) still says it was credited in February. Align the cast with the corrected scenario. **Fable N2 remains partially unresolved.**

5. **Separate the working-day endpoint question from mailing versus delivery.**  
   [collections.md:12](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:12) correctly stops claiming that the database validates working-day arithmetic, but then calls inclusion of the mailing day part of the sending-versus-delivery question. Those are separate choices. The Open lists omit the endpoint question ([collections.md:61](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:61), [collections.md:109](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:109)).

   State the convention explicitly—for example, count the mailing day and exclude the named cut-off day—and list its interpretation separately for Kyle. February 3 → February 10 and rejection of February 9 are internally consistent under that convention. **Fable S4 is substantially, but not completely, addressed.**

6. **The common section still describes Gulf Plains’ row as simply restating Texas’s row.**  
   [collections.md:10](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:10) omits the stricter provisional terms now correctly stated in [cast.md:165](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:165) and SCN-0233’s Given. Add the same qualification. **Opus S3’s substantive fix is complete; this summary remains stale.**

7. **The earlier family still calls this collections path unwritten.**  
   [account-lifecycle.md:306](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:306) retains “the collections family’s, not yet written.” Replace it with the applicable scenario reference when updating that file. **Fable N9 remains outstanding; it is outside the principal edited files.**

**Round-39 disposition**

- **Codex:** Findings 1–3 and 5 are addressed: explicit municipal mailing settings, act-specific municipal stops, removal of the late filing’s agreement, and corrected payment/visit sequencing. Finding 4 remains partial (should-fix 1). Finding 6’s February 9 negative boundary is now present.
- **Fable:** S1–S3 and S5–S6 are addressed; S4 remains partial (nit 5). N1, N3–N4 and N6–N8 are addressed. N2 remains partial (nit 4). N5’s midweek-holiday coverage is explicitly deferred at [collections.md:111](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:111), which is reasonable for this scope. N9 remains outstanding.
- **Opus:** S1–S5 are substantively addressed, including the medical-window trade-off, no notice while the plan is kept, stricter Gulf Plains settings, municipal penalty-only policies, and both visit-recording orders. N1–N2, N4 and N6–N8 are addressed; N3 is explicitly deferred. N5 remains unresolved (should-fix 3). N9’s requested short-notice case is added, with the new recovery problem in should-fix 2.

The calendar and arithmetic checks passed: all stated weekdays, all four start/overlap combinations, July 6 + 10 → July 16 → July 19, the February 9 negative boundary, thirteen-day notice age on February 16, and the twenty-day February 3–22 hold. Bluebonnet’s separate tax rounding and all bill and penalty totals also check out. The revised medical-plan outcomes and payment/visit ordering match their stated assumptions.

**Verdict: not ready.**
Reviewed commit `7938ab0` against its parent, all three round-41 reports, the applicable last SQL definitions, and the -37 design and tests. Database tests were inspected, not executed.

**Blocking**

None.

**Should-fix**

1. **SCN-0232 (e) still lacks the decision its hand-keyed notice must cite.**  
   [collections.md:49](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:49) now explicitly removes both the July 2 mailing and its notice decision, but supplies no replacement decision for July 6. The expected outcome nevertheless assumes a recorded notice that later order and execution decisions can cite ([collections.md:57](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:57)).

   A manually entered disconnection notice still requires a collections decision, and that decision must have been recorded before mailing ([tu.sql:59693](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:59693), [tu.sql:59704](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:59704)). Without it, the test fails while recording the notice, before reaching the intended insufficient-wait check.

   Retain July 2’s eligible decision while cancelling only its mailing, or explicitly provide an eligible July 6 decision before the hand-keyed sending. This completes the outstanding citation portion of Fable S2 and Opus S5.

**Nit**

2. **The worked breach date conflicts with “the plan broke before Feb 22.”**  
   [collections.md:75](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:75) records the breach on February 22, then says it occurred before February 22. The built enrollment guard makes a transition out of active effective on its recording day; it cannot retrospectively take effect when grace expired ([tu.sql:58582](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58582)).

   Change the final sentence to “Although the breach is recorded on Feb 22, provisionally the hold continues through that day.” The February 23 notice and March 2 earliest cut-off remain correct.

3. **The cast still calls every remaining city stop discretionary, including the previous occupant’s debt.**  
   [cast.md:177](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:177) says bankruptcy and the senior’s date bind, while “the rest are the city’s own.” The preceding row explicitly identifies the previous occupant’s debt as binding ([cast.md:176](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:176)); the -37 municipal law fixture also requires that exclusion ([battery-37.sql:504](/Users/ryanscomputer/code/tally-utility-scenarios/tests/v5.4.2-37/battery-37.sql:504)).

   Except that debt protection from “the rest.” This subsidiary part of Fable S3 remains unaddressed.

**Confirmation of the other round-41 findings**

- **Codex:** both findings are fixed: SCN-0233 now uses the common 48-hour forecasts, and finding 12 reports the evidence-without-reading limitation.
- **Fable:** S1 and S3’s principal design-gap concern are handled; S2’s replacement-mailing ambiguity is fixed, with its decision citation still outstanding above. N1–N8 are fixed or soundly handled.
- **Opus:** S1–S3 and N1–N6 are fixed or soundly handled. S5 remains partial as above. S4 does not require another finding: the scenarios explicitly distinguish the unbuilt core from built record validation and identify the missing penalty-only rule representation at [collections.md:38](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:38) and finding 9. The cast now identifies that missing code too.

The new weekdays and intervals check out: Wednesday February 10; ten calendar days February 11–20; Monday February 22; Tuesday February 23; Tuesday March 2. The five counted working days before March 2 are February 23–26 and March 1.

Findings **10–12** accurately describe the inspected limitations: the notice checks measure elapsed time rather than permanently invalidating a short original notice; the municipal law fixture omits the senior’s stop; and the executed-visit guards reject evidence without a reading under either approval choice. Finding 10 now clearly distinguishes its proposed additional check from Ryan’s cut-off-day ruling.

**Verdict: not ready.** Complete the hand-keyed notice’s decision setup; the remaining corrections are wording fixes.
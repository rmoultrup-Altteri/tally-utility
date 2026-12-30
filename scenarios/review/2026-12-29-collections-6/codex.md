Reviewed `62b11e8` against its parent and all three round-42 reports, limited to the confirmation scope. SQL and design checks were inspected; no database tests were run.

**Blocking:** none.

**Should-fix:** none.

**Nit:** none remaining that warrants a finding.

Round-42 findings are fixed or soundly handled:

- **SCN-0232 (e), missing notice decision:** [collections.md:49](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:49) now retains July 2’s eligible decision, valid through July, explicitly omits that day’s mailing, and makes July 6’s sending cite it. This satisfies the relevant built decision and chronology requirements at [tu.sql:59704](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:59704). The scenario can reach its intended insufficient-wait check.
- **SCN-0233 (d), breach timing and alternative outcome:** [collections.md:75](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:75) explains why the breach is recorded February 22 and correctly makes its effect follow the recording date, matching [tu.sql:58582](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58582). Both outcomes are now explicit: February 23 mailing/March 2 named day provisionally; February 22 mailing/March 1 under the alternative reading. The working-day counts check out.
- **Overlapping forecasts:** [collections.md:13](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:13) explicitly selects that morning’s latest forecast. This resolves the selection ambiguity and preserves SCN-0233 (b)’s February 11 outcome at [collections.md:73](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:73), consistently with the design’s permitted forecast dates.
- **Binding city protections:** [cast.md:177](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:177) now includes the previous occupant’s debt among binding protections and points to finding 11 for the missing senior-date protection. Its distinction matches the municipal fixture’s debt and stop provisions at [battery-37.sql:504](/Users/ryanscomputer/code/tally-utility-scenarios/tests/v5.4.2-37/battery-37.sql:504).
- **Remaining wording findings:** the penalty-only test explicitly waits on finding 9 at [collections.md:38](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:38); the notice-stop question appears in the Open list at [collections.md:61](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:61); and finding 10’s worked reference clarifies the two rule-time checks at [collections.md:111](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:111). The unchanged counting paragraph at [collections.md:12](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:12) already distinguishes calendar and working-day examples sufficiently; the suggested extra clause is optional.

No regression found in the touched passages.

**Verdict: ready.**
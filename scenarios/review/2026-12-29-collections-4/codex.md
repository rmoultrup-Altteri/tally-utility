Reviewed commit `7899389` against its parent, all three round-40 reports, the applicable last SQL definitions, the -37 design and tests, and the supplied Texas text.

**Blocking**

None.

**Should-fix**

1. **The forecast fix was not propagated into SCN-0233.**  
   [collections.md:13](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:13) now supplies 48-hour forecasts, but explicitly allows scenario-specific overrides. SCN-0233 still specifies forecasts covering **24 hours from 6:00 a.m.** in [collections.md:64](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:64), and repeats “the next 24 hours” at line 66.

   Consequently, an afternoon execution still lacks forecast coverage for the following full 24 hours—the problem raised by round-40 Codex finding 3. The supplied rule says “next 24 hours” ([tac7-460.txt:30](/Users/ryanscomputer/code/tally-utility-scenarios/application/wave3-build-2026-10-18/sources/law-text/tac7-460.txt:30)); the design requires coverage of the rule’s hours ([design:70](/Users/ryanscomputer/code/tally-utility-scenarios/application/collections-rules-build-2026-12-23/v5.4.2-37-design.md:70)), and the tests expressly admit a 48-hour forecast ([battery-37.sql:837](/Users/ryanscomputer/code/tally-utility-scenarios/tests/v5.4.2-37/battery-37.sql:837)).

   Remove the local 24-hour overrides or update them consistently. Also qualify the common section’s claim that coverage beginning at 6:00 a.m. covers “any hour” that day: it does not cover earlier hours or an interval beginning at midnight.

**Nit**

2. **The evidence-without-reading limitation remains absent from the findings for money.**  
   [collections.md:94](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:94) correctly describes the refusal, and line 113 defers the scenario. However, round-40 Fable N7 also requested that the recording limitation be reported to money.

   An executed visit with evidence cannot use the no-evidence approval ([tu.sql:57779](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57779)); without that approval, a missing reading is refused ([tu.sql:60284](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:60284)). Thus this combination cannot be recorded as an executed visit under the existing guards. Add that limitation to “What this family found”; the full scenario can remain deferred.

**Round-40 disposition**

- **Codex:** Findings 1, 2, and 4–7 are fixed or soundly handled. Finding 3 remains partial, as described above. The mailing-day convention is now explicitly settled and separated from sending versus delivery.
- **Fable:** S1–S6 are fixed. N1–N5, N8 and N9 are fixed or soundly handled; Bluebonnet’s “by mail” wording and the explicit common mailing convention adequately establish its basis. N6’s concrete broken-plan dates remain unwritten, reasonably deferred with the plan-life scenarios at line 113. N7 remains partial.
- **Opus:** S1–S6 and N1–N7 are fixed or soundly handled. In particular, the six-working-day terms are representable, the no-overlap interpretation is explicitly outside the row, and Gulf Plains now adds notice stops for plans and medical holds.

The changed penalty-only outcome, visit identifiers and payment-sync ordering agree with the built guards. Findings 9 and 10 correctly distinguish desired behavior from limitations of the -37 design. The malformed notice now has an explicit manual origin and requires replacement.

The new date is correct: **Monday July 12, 2027 + 10 calendar days = Thursday July 22**, followed by a staffed Friday. The other affected date counts and monetary totals check out. This was a source review; the database batteries were inspected, not executed.

**Verdict: not ready.**
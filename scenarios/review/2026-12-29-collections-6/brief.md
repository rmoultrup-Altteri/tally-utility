# Review brief: collections SCN-0231 – 0234, round 43, confirmation (2026-12-29)

Same scope and standing rules as round 38 (`scenarios/review/2026-12-29-collections-1/brief.md`). Round 42's three reports are in `scenarios/review/2026-12-29-collections-5/`. The fixes are commit 62b11e8 (diff it against its parent).

**Check only:** each round-42 finding is fixed or soundly handled, and nothing the fixes touched is broken (SCN-0232 (e) against the built notice guard in `sql/tu.sql`; SCN-0233 (b) and (d); the common section's weather bullet; `cast.md` §7's stops cell). Do not re-review settled parts.

**Output:** findings ranked blocking / should-fix / nit, each with file:line evidence, then verdict ready / not ready.

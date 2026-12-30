# Review brief: collections SCN-0231 – 0234, round 39 (2026-12-29)

Same scope and checks as round 38 (`scenarios/review/2026-12-29-collections-1/brief.md`; read it first). Round 38's three reports are beside it (opus.md, fable.md, codex.md). The fixes are in the commit after the round-38 brief (`git log -3`; `git diff bae0eb8 -- scenarios/`).

**Check:** (1) each round-38 finding is fixed or its handling is sound (say which are not); (2) the rewritten SCN-0233 (Gulf Plains moved to a January bill, due Mon Jan 25, 2027) from scratch: every date, weekday and working-day count, each reading of when the five days start and whether the notice may overlap, the closed-day case around Presidents' Day, the forecast, the medical hold; (3) anything the fixes broke elsewhere in the file or in `cast.md` §7 and rows BB-63, GP-35; (4) the same standing rules as before.

**Output:** findings ranked blocking / should-fix / nit, each with file:line evidence, then verdict ready / not ready.

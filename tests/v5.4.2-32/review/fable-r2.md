# Review of v5.4.2-32 r2 (Texas places and combined tax areas): Fable

**Date:** 2026-12-30. **Brief:** `review-brief-32-r2.md` (md5 `874a1d33…`, checked). **Frozen files:** all seven md5s match the brief.
**Method:** scratch clone `rv32fable2` of `tally` (TEMP revoked), frozen r2 applied strictly; every probe in a transaction rolled back. The clone is dropped and the two files I copied into the container are removed. I did not read `opus-r2.md` or `codex-r2.md`. No repo file but this one was written.

## Verdict: not yet

One blocking item (B1). It is not something round two introduced: it was there in round one and I missed it. The brief's question about an alarm nobody can clear led to it. Every round-one finding of mine is answered, and I could not break the answers.

## Reproduced

| Claim | Result |
|---|---|
| Strict apply | clean, "1861 places and 6844 facts loaded" (**executed**) |
| The load run a second time | "0 places and 0 facts loaded" (**executed**, the load block alone inside a transaction) |
| Battery | 146 PASS on my clone (**executed**) |
| 125 county codes | every code, name and rate equals the rate file's county columns; the file's other two county codes are "Error Tax" and "Unspecified"; the saved county page has the same 125 (**executed**, my own script) |
| L9, the ten areas | my comparison of each area's list with its row in the rate file gives exactly the ten codes named; without the page's place each row adds to 0.875–1.75%, none to 2% (**executed**) |
| Itasca | no known-list fact, no also-charged fact; the rate file's row names no county, district or authority (**executed**) |
| L8 Shoreacres | rate file: no code, rate 0; city page: `2101259`, 2%; residential list names it; loaded with a Census code only, no rate and no residential fact (**executed**) |
| L10 Forney | the name is on the saved city page; the 2025-07-01 start cannot be checked from the saved files, as the header says |
| Grants | the four new functions and the re-issued report: owner, `tally_app`, `tally_core`; nothing to PUBLIC; `sales_tax_over_limit` is gone (**executed**) |
| `load-rules`, `mutations`, `digests`, `ci.sh`, timing of 20,000 premises | not run (forbidden) |

## Blocking

### B1. A premise in San Antonio cannot be recorded in both transit taxes the Comptroller charges there; one is silently left off, and in the San Antonio/Medina County area the report raises an alarm nobody can clear (**executed**)

The load adds two transit authorities that cover the same ground: San Antonio MTA `3015995` (0.5%) and San Antonio ATD `3015664` (0.375%). The saved city page lists both under San Antonio (1.125% + 0.5% + 0.375% = 2%, total 8.25%), and the combined-area page lists both as still charging in area `6163637`; the load records both as that area's list and its closing check certifies the area "adds to exactly the limit" with them.

But the kind `transit_authority` (from -16) has an exclusive group of its own: a premise is within one transit authority at a time. So:

```
premise in area 6163637, within MTA 3015995     accepted
  then within ATD 3015664                        23P01 premise_place_memberships_exclusive
sales_tax_places_as_of                           {3015995, 6163637, TX}      -- 1.625% local for 2%
sales_tax_premise_gaps                           area_place_not_recorded {"San Antonio ATD"}   -- for ever

premise in the city of San Antonio 02411774, within the MTA      accepted
  then within the ATD                            23P01
sales_tax_places_as_of                           {02411774, 3015995, TX}     -- 0.375% left off
sales_tax_premise_gaps, tax_levy_reference_gaps  nothing about it
```

Why it blocks:
- In the city proper it is a silent undercharge with no report that can see it, at every premise there. (Whichever of the two the clerk records, the other is lost.)
- In the area, the contract's own instruction ("recorded in every place the area's facts name") cannot be followed, and its gate ("before billing the report returns no row") can never be met by a utility with a premise there.
- This patch is where it becomes real: before it there was no transit authority loaded at all (`tally` has none, and no membership of that kind).

It is the only such case in the load: of 2,605 blocks on the city page, only San Antonio and its area carry two codes of the transit series; the only other area with two places of one kind is Dripping Springs `6105040` (two districts), and districts have no exclusive group (lookup returns both, **executed**). Counties are exclusive, and no area names two.

Direction (to be measured): take the exclusive group off `transit_authority` in the vocabulary (the same guard-lifted repair this patch already does for `sales_tax_rate`; nothing has copied the group into a membership yet). Loading the ATD as a district instead would contradict the Comptroller's own code series and page. Then add to the load's closing check: no area's known list names two places of one exclusive group; and a battery check with a premise in `6163637` recorded in both, charged four places, absent from the report.

## Should fix

### S1. The published-rate report now depends on the order the planner tests two conditions (**executed**)

`combined_area_list_known()` raises 22023 for a place that is no area (round two's answer to my S2). In `tax_levy_reference_gaps` it sits beside `a.place_kind = 'combined_tax_area'` in one WHERE, and only the planner's habit of testing the cheaper condition first keeps it from being called on a county or a district. With the two functions' COST lowered inside a transaction, the report raised "place … is no combined tax area" for a utility with one premise in an area and a county. Nothing reaches that today (the default cost holds, and the battery passes with generic plans), but this is the report that is "never a refusal", and one row ends it for the whole utility. Put the kind inside the CASE (`CASE WHEN a.place_kind = 'combined_tax_area' AND …`), and the same in the lookup's `NOT EXISTS` (which did not raise in my run, but is the same shape).

### S2. The contract should say what a utility in San Antonio does until B1 is fixed, or B1 is fixed first

If B1 is fixed in this patch, nothing more. If Ryan defers it, the header needs a limit for it and the contract a line: no report sees the missing transit tax in the city.

## Notes

- **N1. My round-one findings.** B1 (before 2026-10-01 the lookup dropped what an area still charges): answered. Abbott's first area with Hill County from 2023: `{48217, 6109607, TX}` on 2026-11-15 and 2026-10-01; P0002 on 2026-09-30 and 2024-06-01; the premise report lists it as `area_list_not_known` on both; the published-rate report asks for the county (**executed**). S1 (area alone): `area_place_not_recorded` with both missing places (**executed**). S2 (NULLs): each of the five arguments NULL raises 22004; a city's id raises 22023; `-infinity` raises P0002 (**executed**). S3 (county codes): loaded and right. S4 (reads as committed): X18, R9 and K14b exist and the mutations point at them; I did not re-run my mutants. S5: the header's sentence is narrowed. S6 (Itasca): decided by Ryan; the lookup refuses, both reports behave.
- **N2. Is any answer still given where the truth is not known?** Not that I could find. Tried: a date before the lists; an instant before the premise or the fact was recorded; Itasca; a list whose word I ended on 2026-12-01 (answers on 11-30, P0002 from 12-01, both reports follow); the state and the area itself asked of an unknown area (P0002); a premise in an area and nowhere else (an answer, by design, and reported). Before 2026-10-01 a city-and-district premise with levies in force is `limit_not_known`, per service (**executed**).
- **N3. Can one premise end the premise report, or drop out?** No path found. A state change under memberships is refused by -16 (23001); a state typed `tx` is still judged; `customer_id` and `customer_type` are NOT NULL, so the inner join to customers drops nobody. As `tally_app` and `tally_core` the lookup and both reports run; with another user's tenant the lookup refuses and the report is empty (**executed**).
- **N4. The closing check.** Planted on Itasca, then the load run again: a known-list fact of false, an also-charged fact, both together, each refused by name; an extra county code on a county that levies nothing: refused. A known-list fact from 2026-10-02: allowed, as the header says. So when the Comptroller answers, a fact dated 2026-10-01 makes a re-apply of -32 refuse (harmless: `tu.sql` applies once, in order), and the settled list then reads from that date (**executed**: with the two facts added, the lookup answers `{48217, 6109616, TX}`).
- **N5. A fact's start is not compared, only a place's** (**predicted** from the code). A fact of a loaded kind already in force on 2026-10-01 with the same value and an earlier start passes both directions. For a known-list fact that would make the lookup answer before 2026-10-01, against L3. It needs a hand-written earlier migration; say "value" in the header's rule or compare the start.
- **N6. The races in `ci.sh`.** I may not run it. What the brief describes (session B not seen waiting, the outcome right, a failure also without -32) reads as timing to me too. But three failures in two runs of a gate is worth one line on the board for the streams that own those tests: a gate that fails on a busy machine will also be waved through when it is right.
- **N7. Cost of the lookup:** about 0.2 ms a call for a premise in an area with three named places (200 calls, 43 ms) (**executed**).

## The brief's six questions

1. Every round-one finding of mine is answered (N1); the answers open nothing new except S1.
2. No path around the rules through roles, row-level security, the instants, NULLs or a re-apply. B1 is not a path around a rule; it is a rule (-16's one transit authority per premise) that the loaded facts contradict.
3. Nothing earlier patches had right is broken.
4. Tests: no claim found wider than its check. Missing: a premise recorded in every place of an area that names two transit authorities (B1).
5. Contract: "recorded in every place the area's facts name" cannot be done for `6163637`, and the silent loss in San Antonio proper is unsaid (B1, S2).
6. L1–L10 do not block. L8, L9 and L10 are stated as the sources have them; Itasca (L4) too.

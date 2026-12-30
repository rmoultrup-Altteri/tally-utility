# Review of v5.4.2-32 r1 (Texas places and combined tax areas): Fable

**Date:** 2026-12-30. **Brief:** `review-brief-32-r1.md` (md5 `64c7e6d4…`, checked). **Frozen files:** all six md5s match the brief.
**Method:** scratch clone `rv32fable` of `tally` (TEMP revoked), frozen patch applied strictly; every probe in a transaction rolled back, except the re-apply and mutant runs, which were followed by a fresh clone. The clone is dropped. I did not read the other reviewers' files or `expected.py`. Lessons read: strict-apply, template-clone-drops-acl, strict-pin-vs-rls-helpers, empty-set-means-two-things, temporal-helper-no-live-fallback, date-from-snapshot, checks-narrower-than-their-claim, rule-table-keys, succession-checks-at-commit, as-of-readers, as-of-now-is-not-committed, permission-depends-on-the-plan, commit-checks-block-alter, reissue-from-tu-sql.

## Verdict: not yet

One blocking item (B1). The reading of the published files is right as far as I could check it by my own route; the load's rules hold; nothing earlier patches had right is broken. The rest are should-fix.

## Reproduced

| Claim | Result |
|---|---|
| Strict apply | clean: "1861 places and 6609 facts loaded" (**executed**) |
| Second apply | "0 places and 0 facts loaded"; fingerprint of `places` and `place_facts` unchanged (8,982 rows) (**executed**) |
| Battery | 98 PASS on my clone (**executed**) |
| Vocabulary guard | `a_enforce_place_vocabulary_immutable` on `place_fact_kinds` is `A` after the patch (**executed**) |
| Re-issued `tax_levy_reference_gaps` | diffed against the definition live in `tally`: the only change is the seven lines the patch says; grants unchanged (**executed**) |
| The app and the core can run the new functions, not only hold EXECUTE | `tally_app` and `tally_core` each ran the lookup, both reports and `combined_area_admits` under row-level security (**executed**) |
| `load-rules`, `mutations`, `digests`, `ci.sh`, timing | not run (the brief forbids them) |

## Blocking

### B1. Before 2026-10-01 the lookup silently drops the taxes a combined area still charges (**executed**)

The area places are dated from their published start (2001 … 2026), so a premise may be recorded in one from any of those dates. What still charges in each area (`sales_tax_also_charged`) is dated 2026-10-01. `combined_area_admits` reads "no fact in force on the date" as "this place does not charge here". So for any date before 2026-10-01 an area silences every county, district and authority, including the ones its own list names.

Repro: premise recorded in Abbott's first area `6109607` (in force since 2022-10-01; its list names Hill County) and in Hill County `48217`, both from 2023-01-01.

```
sales_tax_places_as_of(premise, d, now())
2026-11-15  {48217, 6109607, TX}
2026-10-01  {48217, 6109607, TX}
2026-09-30  {6109607, TX}          <- Hill County's 0.5% gone, no error
2024-06-01  {6109607, TX}
```

`tax_levy_reference_gaps` goes silent with it: with no county levy it reports `county:48217` on 2026-11-15 and nothing on 2026-09-30, also after I gave the county a published rate back to 2023. `sales_tax_over_limit` is silent before 2026-10-01 for a second reason: the 2% limit fact also starts that day (city 2% + district 0.5%, rows and memberships from 2026-01-01: one row on 2026-10-01, none on 2026-09-30).

Why it blocks: the header says "nothing earlier than 2026-10-01 is claimed" (L3) and battery L14 passes on that, but the lookup does claim something earlier: it answers, and the answer is an undercharge. An area whose list is empty by the source (Somerset `6015619`, no facts at all) and an area whose list is merely not in force yet look the same to the function; that is the `empty-set-means-two-things` and `temporal-helper-no-live-fallback` shape (nothing visible at the coordinate must refuse, not read as the benign class). A bill reaches such a date through a backbill or a correction priced at an earlier date: a utility going live in early 2027 that backbills six months is in September 2026. The same gap opens again in any later load that dates a new area's place before its facts.

Direction of a fix (to be measured, not prescribed): make "the area's list is not known on this date" distinguishable and refused. Every area has a `sales_tax_rate` fact from 2026-10-01; the lookup could refuse (as `premise_places_as_of` refuses an unknown state) when the premise is within an area that has no such fact in force on the date as known at the instant. The two reports then need a stated behaviour for such a premise (list it, not raise for the whole utility). Dating the lists back to each area's start would claim history the page does not give. Add a battery check with an area that names a place, read the day before the facts start.

## Should fix

### S1. A premise recorded in the area but not in the places the area says still charge is undercharged, and no report sees it (**executed**)

Premise recorded only in Abbott's second area `6109625` (area 1%; its list says Hill County 0.5% and Hill County ESD No. 1 0.5% still charge there). The utility has rows for all three and the state. The lookup returns `{6109625, TX}`: 1% local where 2% is owed. `tax_levy_reference_gaps` returns nothing (also when the utility has no county or district row at all), `sales_tax_over_limit` returns nothing. Battery P4 asserts this as intended ("not made up"), which is a fair design choice for the lookup, but it is the most natural recording error with an area: the rule itself says to use the area's code "rather than" the codes of the places that make it up, so a clerk records the area and stops. The patch holds everything needed to report it: every area and the rates still charged there add to exactly the limit (the load's own postcondition), so "a premise within an area and not within a place its list names" (or: charged published rates in an area that do not add to the limit) is a complete check. Put it in one of the reports and in the contract.

### S2. `combined_area_admits` answers "does not charge" on a missing date, instant or area, and is granted to the app and the core (**executed**)

For area `6109607` and `county:48217`: a good call returns true; a NULL date returns false; a NULL instant returns false; a NULL area returns false; a city's id in place of an area returns false; a NULL kind returns NULL, which the two callers' `NOT` would read as "not silenced". The standing rule for as-of helpers is that a NULL coordinate raises. Either make it raise on any NULL (and on an id that is not an area), or keep it internal (no grant to `tally_app` and `tally_core`; the lookup and reports are invoker-rights, so that needs a look at how they would then call it).

### S3. The contract's "report code" has no code for a county (**executed** for the schema, **predicted** for the consequence)

The draft says the tax is remitted under the code of the place that charged it: the area's own, or a city's `tax_authority_code`. Districts, authorities and areas are keyed by the Comptroller's code. A county's place code is its FIPS code (`48217`), and `tax_authority_code` is a fact of cities only, so the Comptroller's county code (`4109000`) is nowhere in the schema, though 125 counties levy and the rate file carries all 125 codes. The core cannot file the county's share from what the schema holds. Widen `tax_authority_code` to counties and load the 125 codes (the Comptroller's county number is not derivable from FIPS by formula for every county; match by name as I did, 125 of 125), or say in the contract where the code comes from.

### S4. The reports' reads "as committed" are not tested: `now()` in place of `infinity` passes all 98 checks (**executed**)

Three mutants of mine, each applied alone, battery re-run:
- `sales_tax_over_limit` reads the lookup at `now()` instead of `'infinity'`: 98 PASS.
- `tax_levy_reference_gaps` reads the area's facts at `now()` instead of `'infinity'`: 98 PASS.
- The frozen run's own mutation of this line (`now() - interval '1 day'`) is caught at X1 for the wrong reason: the read raises P0002 "premise … was not yet recorded", it does not return a wrong answer. Any raise would be caught there.

This is the `as-of-now-is-not-committed` fault, and nothing would notice it coming back. Add a check with a membership (and an area fact) stamped after the transaction's start, as P12 and P17 do for the lookup, and point the mutation at it.

Other mutants that survive, lower value because nothing can tell them apart today: the levy's state not compared with the place's (`t.state_code = w.state_code` dropped); any tax kind counted (only `sales_tax` exists); the limit read from a place of any kind; the state place of another day.

### S5. "Re-applying changes nothing, also after a later migration … adds places" is wider than what holds (**executed**)

After a later migration adds a district with a start before 2026-10-01 (a district the lists missed, with its published date, as Forney and the two Melissa districts were found here), re-applying -32 is refused: "postcondition: special_purpose_district 5999111 … is not on the published lists". Load-rule P7 only adds places dated 2027-01-01. The same follows for a later migration that closes a listed place as of a date on or before 2026-10-01. Since `tu.sql` applies each patch once and in order this harms nothing today; narrow the header's sentence to what P7 tests, or say the lists are exact "as first loaded".

### S6. Itasca (L4): the unconfirmed county fact decides bills, the utility cannot overrule it, and it cannot be fully withdrawn (**executed** for the mechanics)

The rate file is no second witness for what still charges in an area. I compared each area's own row in the rate file with the patch's list: besides the four areas with two districts or authorities (the file has one column for each), six areas' rows leave out a county or district the page names (Elgin, Lindale, Briarcliff, Lakeway, Liberty Hill twice), and Itasca's row leaves out Hill County as the page does. So the page is the only source and for Itasca it says nothing; the load adds Hill County because the sum must be 2%. That may well be right. But note what kind of fact this is: unlike a published rate (reference only, the utility's row bills), an area's list switches a tax on or off at the premise with no row of the utility's to overrule it. And `place_facts` cannot end a fact on its first day (`effective_to > effective_from`; my attempt to close Itasca's fact at 2026-10-01 was refused by `place_facts_range_check`), so if the Comptroller says Hill County does not charge there, the fact can be ended from 2026-10-02 at the earliest without a guard-lifting repair. Not blocking: one area, 0.5%, flagged in the header. Worth Ryan knowing before the mirror, and worth getting the Comptroller's answer before a utility in Itasca is onboarded.

## Notes

- **N1. The reading of the files (question 1).** My own script (`derive.py`, written before I looked at anything but the patch lists and the sources) found no difference that is not already declared. Counts: rate file 3,706 rows; 1,177 city codes (1,175 + "Error Tax" + "Unspecified"), 127 county codes (125 + 2), 12 transit (10 + 2), 514 district (512 + 2), 111 area; no code carries two rates. Cities: the 1,224 active city, town and village rows of the 2025 Gazetteer are exactly the loaded set less Brock, Bloomington and Mustang; USGS number, Census code and name match for all; 1900-01-01 exactly for those on the 2020 list. Each loaded Comptroller city code has the rate file's rate, is used once, and every city code in the file is loaded; 23 names differ from the file's only in spelling (De Soto/DeSoto, Saint/St., Pecos/Town of Pecos and the like), checked by eye. Counties: 125 of 125 rates, matched by name. Transit: 10 of 10 names, dates and rates. Districts: 509 on the page, name, date and rate equal for all (three codes appear twice on the page under two spellings; the patch took one), 3 from elsewhere as declared, all 512 rates equal the file's. Residential: 785 names on the city list, 782 loaded true, the other three Briar, Westminster and Shoreacres as the design says; the 26 districts on the levy list map one to one onto the 26 loaded true (11 by a shortened name, checked by eye). Areas: 112 blocks on the page; code, name, date, rate and list equal for 111, Itasca differs as declared (L4); `6016627` is absent from the rate file as declared; every still-charged place's rate on the page equals the rate file's; every area's city is the city named before the "/" in the area's name. District type (read from the name) I only sampled.
- **N2. The dates (beyond B1).** Six cities not on the 2020 list (Peaster, Ellinger, Double Horn, Poetry, Dennis, Bloomington) and Brock are dated 2025-01-01, later than some were incorporated or began to levy; a membership or a franchise-fee row for 2021–2024 there is refused, loudly, not silently. Acceptable while nothing is live; L2 says it.
- **N3. A city recorded on the regulatory axis only (executed).** Lookup `{TX}`, both reports empty: no local tax and nobody told. This is -16's two-axis design, not new, but combined areas make a blank tax axis more likely (the clerk now records the two axes differently). A report of premises with a city on the regulatory axis and nothing from the city's exclusive group on the tax axis would catch it; the design's open item 6 is the same family.
- **N4. Two areas, city and area, outside.** The exclusion constraint refuses two areas, or a city and an area, at once (battery M1–M3, reproduced). At an as-known instant between two overlapping corrections `premise_places_as_of` refuses two places of one exclusive group, and the area is in the city's group (**predicted** from the code; not run). A premise known to be outside an area is not silenced (P6, R4c reproduced).
- **N5. What -30's report loses (question on `tax_levy_reference_gaps`).** Only what the patch says: a place the premise is known to be outside (a false alarm before), and a place silenced at every premise in it. Plus B1's dates.
- **N6. Over-limit beyond L7.** Besides B1's dates and S1 I found no silent path: service, system, tenant, state, customer type and the residential rule behave as the contract says. It adds percents and ignores `computed_on` (tax on tax), which the contract also does. One premise that cannot be read would raise for the whole utility; I found no way to produce one at `infinity`.
- **N7. Earlier patches.** The readers that touch the tax axis or the city's exclusive group are unharmed: the time-zone lookup reads both axes and an area carries no zone; `franchise_fee_setup_gaps` reads the regulatory axis; GL mappings key a tax place by id. The battery -30 change (Texas's planted rate ends 2026-10-01) is what the load needs and no more.
- **N8. A typed `sales_tax_also_charged` key is not checked against a real place** by anything but this load's sum; a later hand-written fact with a wrong code silences silently. For the next load's rules.
- **N9. A slip of mine.** My first probe file ran without its `BEGIN` and committed fixtures into my own clone; I dropped and re-made the clone before any result reported here. No other database was touched.

## The brief's six questions

1. Loaded rows are what the files say (N1), Itasca as declared.
2. The rules hold except B1 (dates) and S2 (NULLs on the helper); no path found through roles, row-level security or a re-apply.
3. Nothing earlier is broken (N7).
4. Tests: L14's claim is narrower than what the lookup does (B1); P4 certifies S1's gap as intended; the "as committed" reads are untested and one mutation is caught by a raise (S4).
5. Contract: no county report code (S3); it should also say what the core does on a date with no limit in force or before an area's list begins (B1), and carry S1's check.
6. L1–L3, L5–L7 do not block. L3 as worded is untrue of the lookup (B1). L4 does not block (S6).

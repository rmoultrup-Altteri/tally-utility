# Review of v5.4.2-32 r1 — Opus

**Verdict: not yet.** One blocking item, small to fix. The loaded rows match the published files; the load, the axis rule, the grants and the older batteries hold. The brief's and all six frozen files' md5s matched.

Marks: **executed** = run on my clone (`rv32opus`: strict apply twice, TEMP revoked; dropped afterwards) or by my own script over the source files. **predicted** = from reading.

## Blocking

### B1. Before 2026-10-01 the lookup says that a county which charges in a combined area does not (executed)

The areas are in force from their published start (2001 to 2026). What still charges in them (`sales_tax_also_charged`) starts on 2026-10-01 for all of them. `combined_area_admits()` reads "no fact on this date" as "does not charge there". So for any earlier date, every county, district and transit authority that still charges in an area is silenced.

Repro: a business recorded from 2024-01-01 in "Abbott/Hill County Emergency Services District 2-A" (6109607, in force since 2022-10-01, 1.5%) and in Hill County (0.5%):

| date | `sales_tax_places_as_of` |
|---|---|
| 2026-09-30 | 6109607, TX |
| 2026-10-01 | 48217, 6109607, TX |

On $100 of gas the September answer drops $0.50 of county tax. Nothing raises or reports it. It affects 59 of the 112 areas (72 facts). The schema accepts the backdated membership, and accepts levies backdated the same way, so a rebill or a loaded history reaches this.

Limit L3 says nothing earlier than 2026-10-01 is claimed. The function does claim something: that the county does not charge. Its comment and the contract tell the core to rely on that answer. The standing rule for as-of lookups is that "unknown" is never returned as an answer (PATCH-LESSONS `temporal-helper-no-live-fallback`, `empty-set-means-two-things`).

Suggested fix (predicted, please measure): refuse when the premise is in an area that has no `sales_tax_rate` fact on the date, as known at the instant. All 112 areas have one from 2026-10-01, including the 40 with no other charging place, so it separates "nobody else charges" from "not known". Two consequences to settle:
- `sales_tax_over_limit()` calls the lookup per premise, so one such premise would abort the whole report. It should list the premise or raise a clear message.
- `tax_levy_reference_gaps()` calls `combined_area_admits()` directly and needs the same reading.

Dating the facts back to the area's start would also remove the symptom, but claims more than the page says. The battery has no check on a date before 2026-10-01 for a premise in an area; add one on each side of the boundary.

## Should fix

**S1. The over-limit report is silent, not "unchecked", before 2026-10-01 (executed).** The limit fact starts that day too, and the report joins to it, so earlier dates return no row. A premise in Amarillo and the county district with levies from 2024 (2% + 0.5%): 2026-09-30 returns nothing, 2026-10-01 returns 2.5. The contract makes "no row" the go-ahead before billing. L7 mentions a state with no limit, not Texas on an earlier date. Either raise when a premise with local levies has no limit on the date, or date the limit from a source that supports an earlier start. The contract's stop needs the same rule: with no limit on record, "more than the limit" is NULL and does not stop the bill.

**S2. A premise in an area but not in the places that still charge there is undercharged, and no report says so (executed).** Battery premise d5: Abbott's second area only, with Hill County and the district not recorded. All levies present. The lookup returns the area and Texas: 1% local instead of 2%. `tax_levy_reference_gaps` returns 0 rows and `sales_tax_over_limit` 0. Check P4 pins the lookup's answer, which is right as a lookup. But the area's facts name exactly what is missing, so this is a detectable error in the data this patch loads. Add a report, or at least a known limit and a contract line: "a premise in an area is also recorded in every place the area's facts name".

**S3. Shoreacres: the published sources disagree, and the patch presents it as settled (executed).** The rate file has Shoreacres with no city code and rate 0. The Comptroller's city page, saved the same day, has it at 2% under code 2101259, total 8.25%. The residential list also has it. The patch loads it with no code, rate or residential fact, and battery L17 calls it "a city with no sales tax". The inventory says it "left the file this quarter" but not that the city page still shows the tax. If the page is right, a utility there gets no warning of a missing 2% tax. Following the rate file is defensible. Record the conflict as a known limit beside Itasca's, to confirm with the Comptroller, and reword L17.

**S4. The load promises more than its closing check tests (executed).** The header says that after the load every area's rate with the rates still charged there adds to exactly the limit. The check adds up the patch's own lists, not the database, and does not look for extra facts. I added a second charging place (Randall County) to Amarillo's area and a 2% rate to Shoreacres, both from 2026-10-01, and re-applied: "0 places and 0 facts loaded", accepted. Sum over `place_facts`, and refuse facts of the loaded kinds that are not on the lists on 2026-10-01; or narrow the header.
Also, "re-applying changes nothing, also after a later migration adds places" holds only for places dated after 2026-10-01. A city added later but dated 2026-07-01 made the re-apply refuse ("not on the published lists"). Refusing is reasonable; the sentence should say so.
Also (predicted): a place already present with a different start date is accepted without a word, since only name and parent are compared.

**S5. Ten more areas where the two Comptroller lists disagree are not disclosed (executed).** L4 names Itasca only. For these the rate file leaves out a place that the combined-area page says still charges: 6011604 (Bastrop County), 6212610 (Smith County), 6089601, 6105040, 6109625, 6163637, 6227070, 6227677, 6246656, 6246674 (a district or authority each). The patch takes the page, and with it each adds to 2%, so I think the rows are right. The header and inventory should say that the page was preferred and why.

**S6. The contract draft needs three lines,** following from the above: what the core does for a date before 2026-10-01 (B1, S1); that a missing limit stops the bill rather than passing it (S1); that a premise in an area is recorded in every place the area names (S2). I found nothing else in it that the schema contradicts.

## Notes

- **N1. An unconfirmed fact cannot be withdrawn from its first day (executed).** `place_facts` has no void: closing Itasca's Hill County fact at 2026-10-01 fails `place_facts_range_check`, and a delete is refused. If the Comptroller says no, it can end on 2026-10-02 at the earliest. This is -16's design; harmless while nothing is live, but worth knowing before loading a value still to be confirmed.
- **N2. The key of `sales_tax_also_charged` is free text (executed).** `county:4191005` (the Comptroller's county code instead of the FIPS code) is accepted, and would silence the county. The load's own rows are safe, because the sum check needs every key to match. A later load has no such protection.
- **N3. An area of one city on the tax axis and another city on the regulatory axis is accepted (executed: Abbott's area with Amarillo).** The axes are independent by -16's decision D1. A report could compare them now that an area has a parent city.
- **N4. Three districts are on the district page twice under different names** (Corpus Christi, Crowley and Flower Mound crime control). The patch keeps the first name; code, date and rate agree.
- **N5. The city page lists code 2108564 for the Sullivan City district.** It looks like a misprint for a 5-series code; the patch follows the rate file.
- **N6. "Town of Pecos" is loaded under that name;** the Comptroller and its combined area say "Pecos". A clerk searching by name may miss it.

## The brief's questions

**1. Are the loaded rows what the files say? Yes, apart from the choices in S3 and S5 (executed).** I wrote my own script before opening `expected.py` (I had already seen the inventory's `counts.py`).

| Group | Mine | Patch | Differences |
|---|---|---|---|
| Cities, Census 2025 active: number, Census code, name, start | 1,224 | 1,227 | the 3 declared extras |
| Cities' Comptroller codes and rates | 1,175 | 1,175 | none; 6 names differ in wording, county agrees |
| Counties with a rate | 125 | 125 | none, matched by name through the county page |
| Transit: name, start, rate | 10 | 10 | none |
| Districts: name, start, rate (page) | 509 | 512 | the 3 declared extras; N4's names |
| District rates (file) | 512 | 512 | none |
| Combined areas: name, start, rate, what still charges (page) | 112 | 112 | Itasca's county (L4) |
| Combined areas (file) | 111 | 112 | rates all equal; Johnson City is page only; Itasca and S5's ten differ in what still charges |
| Cities taxing residential gas | 785 listed | 782 true | Briar, Shoreacres, Westminster |
| Districts taxing residential gas | 26 | 26 | none |

Both Renos, Lakesides and Oak Ridges carry the right codes by county. Every area sits under the city its name gives. No city, county, district or transit rate on the city page differs from the file, among codes both hold.

**2. The rules.** Clean strict apply twice; the second loaded nothing. The vocabulary guard is back on as ALWAYS. `tally_app` and `tally_core`, each with a session user, run the lookup and the over-limit report; `tally_core` without one is told the premise is not found. An instant before the facts were recorded is not a path: no area membership can predate its area, and the lookup refused a premise not yet recorded. Two areas at once are refused by the constraint (battery M3).

**3. Earlier patches (executed).** On `tally` + -32, batteries -16, -25, -29, -30 (as changed) and -31 pass: 97, 351, 22, 127 and 151. The time-zone lookup and the franchise-fee report do not read the new kind. I found nothing -30 reported rightly that is now lost, for dates from 2026-10-01.

**4. The tests.** Battery -32: 98 PASS, and 98 with generic plans forced (executed). The ten digests from `expected.py` equal the battery's (executed). Gaps: no check before 2026-10-01 (B1, S1); L13 is right on a fresh load, but the patch's own sum check does not read the database (S4); L17's wording (S3). **Not run:** the mutation run, `load-rules-32.sh` and `ci.sh` (the brief forbids them), and the 20,000-premise timing.

**5. The contract:** S6.

**6. Do L1–L7 block?** L1, L2 and L4–L7 do not. L3 does as built, because the lookup answers for dates that L3 says are not claimed (B1).

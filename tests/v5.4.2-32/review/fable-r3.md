# Review of v5.4.2-32 r3 (Texas places and combined tax areas): Fable

**Date:** 2026-12-30. **Brief:** `review-brief-32-r3.md`. **Frozen files:** all seven md5s match the brief.
**Method:** scratch clone `rv32fable3` of `tally` (TEMP revoked), frozen r3 applied strictly. Probes ran in transactions rolled back, except one run that committed rows a few hundred milliseconds apart so the lookup could be asked at real instants; the clone was then dropped, made again and the patch applied three more times for the re-apply checks. The clone is dropped and my files in the container are removed. I did not read `opus-r3.md` or `codex-r3.md`. No repo file but this one was written. I did not run `ci.sh`, the mutation script, the load rules or the try script.

## Verdict: ready

No blocking item. My round-two blocking item (San Antonio's two transit taxes) is answered and I could not break the answer. The refusal of a short answer held at every instant I tried, and I found no way to make the report and the lookup disagree. Three should-fix items, all wording in the header and the contract draft; none changes code.

## Reproduced

| Claim | Result |
|---|---|
| Strict apply | clean, "1861 places and 6844 facts loaded" (**executed**) |
| Battery | 181 PASS on my clone (**executed**) |
| Re-apply, whole patch | "0 places and 0 facts loaded", also after a later change of the kind the header allows: next quarter's word added to two areas, one list fact closed at 2027-01-01, a premise recorded in both San Antonio authorities. The vocabulary rows are byte-identical before and after (the sentence added to the transit authority's description is not added twice); both vocabulary triggers are back to "always" (**executed**) |
| Re-apply after a list fact in force on 2026-10-01 was added | refused by name ("…is not on the published lists; combined area 6109625 adds to 3.0, not the limit"), as the header says (**executed**) |
| The guard on lifting the group | with one transit membership put back under the old group, the patch refuses at line 166, "already recorded for a transit authority" (**executed**) |
| My own mutants of the round-three code | 12 of 12 caught by the battery, each at a check that names the behaviour changed (list below) (**executed**) |
| Cost of the lookup | 0.34 ms a call for a premise in an area with two named places (300 calls, 103 ms); 0.2 ms in round two (**executed**) |
| `load-rules`, `mutations`, `digests`, `ci.sh`, the 5,000-premise timing | not run (forbidden) |

## Blocking

None.

## Should fix

### S1. The header's last limit (L15) understates what "born with its end" locks (**executed**)

L15 says the word "this list is known" cannot be ended sooner, and that a list found wrong inside the quarter is corrected in its own facts. Three things follow that it does not say:

- **"Not known after all" cannot be said inside a quarter.** Ending the word sooner is refused (23001, "never edited"), and a second word of `false` over the same days is refused by the no-overlap constraint (23P01). So if one of the ten areas where the two published sources disagree (L9) turns out to be an Itasca, the lookup goes on answering there until the quarter ends. That is the one case Ryan's Itasca ruling says must stop a bill.
- **A list fact that was wrong from its first day cannot be withdrawn for that day.** A fact's end must be later than its start, so the earliest end is the next day. I added a fact naming a district from 2026-10-01, then closed it at 2026-10-02: the lookup answers from 10-02 and refuses on 10-01 for ever, for a premise rightly not in that district. For the loaded lists the stuck day would be 2026-10-01.
- **An area cannot be closed inside a quarter.** A place closes only after its facts; the word cannot be closed, so closing Amarillo's area at 2026-12-01 is refused even with every other fact closed first. At 2027-01-01 it closes cleanly, which is what the next load needs.

None of these is reachable by a utility, and a migration by the platform can repair each. Say all three in L15, and name the migration as the way out.

### S2. What the published-rate report does from 2027-01-01 is said in the header only, and half of it is softer than the truth

L3 says two things about the days after the quarter: the report "may also ask for a tax an area silences: a false alarm, never a missed one" (true, **executed**: on 2027-01-01 the report asks for Randall County's district at a premise in Amarillo's area; on 2026-11-15 it does not), and outside the areas "the published rates stay open and may be out of date". The second can miss: where a city's rate changes on 2027-01-01, a utility still on the old rate is not reported, and one that changed its row is reported wrongly (**predicted** from the code: the rate facts have no end). The words "never a missed one" sit right beside it and read as if they covered both.

The contract draft says nothing about either. Add one line there: from a quarter's end until the next file is loaded, `tax_levy_reference_gaps` compares with last quarter's rates and asks for taxes the areas silence; its rows for such a date prove nothing either way.

### S3. Tell whoever writes the next load to record the word with its list (**predicted**)

The lookup trusts the word "known" at an instant and reads the list as it stood at that instant. In this patch both are written in one transaction, so no instant sees the word without the list. Nothing makes the next quarter's load, or the fix for Itasca, do the same: if the word is committed before a list fact, every bill read between the two gets an answer without that place, and nothing reports it afterwards. One sentence in the header's rules of the load: the word is recorded in the same transaction as its list, or after it.

## Notes

- **N1. San Antonio, my round-two blocking item (answered).** In the area `6163637` a premise recorded in both authorities is charged `{3015664, 3015995, 6163637, TX}`; in the city `{02411774, 3015664, 3015995, TX}`; neither is on the report. With one authority only, the area premise is refused (P0002, names the missing one) and listed as `area_place_not_recorded`. The same authority recorded twice for one premise is still refused (`premise_place_memberships_no_repeat`). As `tally_app` and as `tally_core` the same (**executed**).
- **N2. Lifting the group: who else reads it.** In the database three functions mention the group: the membership trigger (copies it when a membership is recorded), `premise_places_as_of` (reads the copy on each membership) and the franchise-fee report (the city group only). None reads a transit authority's group from the vocabulary after the fact. No older battery relies on one transit authority per premise (-16 uses the kind for other checks, -30 only lists it). Against `tu.sql` built from nothing the trigger it switches off exists on that table from -16 (**executed** for the functions and the re-apply; **predicted** for the build from nothing).
- **N3. Can the report and the lookup disagree?** I could not make them. The report reads memberships as they stand; the lookup also requires the place to be in force on the date and of the premise's state. Those could differ only if a place closed under a live membership, and -16 refuses that: closing a named district is refused while a membership (23001) or a fact of its own is in force after the day. With the membership ended first, both agree: the premise is refused and listed. A list naming a county that does not exist, a word that is no place, or a city (which a premise in an area cannot be in) is accepted by the fact table; lookup and report then both name it, and the report still runs (**executed**). The three kinds of place that carry no sales tax are all in the city's exclusive group, so a premise in an area cannot be in one: the lookup's filter by kind cannot drop a place the report counts.
- **N4. A short answer at an instant.** Committed in order: the area alone; then the county and the district; then one more place added to the list; then the county's record voided. Asked at the instant after each: refused (two places missing); the whole answer; refused (the new place); and at the second instant again after the void, still the whole answer, at the last refused. A bill read before a correction to the list was recorded gets the list as it was then known; that is what "as known" means, and the report lists the premise once the correction is in (**executed**).
- **N5. The quarter's end.** 2026-12-31 answers, 2027-01-01 is refused in every area I tried and the report lists each premise there as `area_list_not_known`; a premise in a city is not held up. A successor word from 2027-01-01 goes in with nothing to close and the area answers again (**executed**). If the mirror lands after 2027-01-01, every premise in a combined area is refused from the first day: the first-quarter file is then the next piece of work, not a later one.
- **N6. "No limit" as 100.** 100 is accepted; so is 100.5, and anything under 101. Harmless, since any total is under it, but the vocabulary's sentence says "recorded with 100" (**executed** on a throwaway state row).
- **N7. My round-two S1** (the published-rate report depending on the planner's order): with both area functions' cost lowered, and with generic plans forced, the report runs and returns the right rows (**executed**).
- **N8. My mutants.** In the lookup's missing-place test: the fact's recorded-at dropped; its end read raw; its value not tested; its dates not tested; matched by code alone; the area never found; "outside" counted as recorded. In the report: the "list is known" condition dropped; the fact's dates dropped; its value not tested; "outside" counted; voided rows counted. First failing checks: P12b, P13c, P14b, P11c, P16b, P2, P4c, E4, X16c, X16b, X15c, X15f. Only E4 notices the dropped "list is known" condition (the days after the quarter are the only ones where a list exists without its word); one check is enough, but it is the only one.
- **N9. San Antonio itself (L11).** Disclosure is enough for this patch. It is not special to San Antonio: outside a combined area nothing says which county, authority or district a premise must be recorded in, anywhere. The contract's line could say that in general terms and keep San Antonio as the example.

## The brief's six questions

1. Every round-two finding is answered (N1, N7; the 100 limit, the fixed-instant case and the quarter's end reproduced). The answers open nothing new in code; the born-with-its-end word has three consequences the header should state (S1).
2. No path around the rules through roles, row-level security, the instants, NULLs or a re-apply.
3. Nothing earlier patches had right is broken (N2).
4. Tests: no claim found wider than its check; twelve mutants of my own caught for the right reason (N8).
5. Contract: nothing the schema contradicts. Unsaid: the published-rate report after a quarter ends (S2).
6. L1–L15 do not block. L15 needs the three additions in S1; L3's "never a missed one" needs fencing off from the stale rates (S2).

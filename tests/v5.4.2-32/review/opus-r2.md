# Review of v5.4.2-32 r2 — Opus

**Verdict: not yet.** One blocking item: a one-number fix, a battery line and a check. Everything round one asked for is answered, and I found no path to a wrong local tax between 2026-10-01 and 2026-12-31 that the patch does not refuse, report or disclose.

Marks: **executed** = run on my clone (`rv32opus2`: strict apply twice, TEMP revoked, dropped afterwards) or by my own script over the source files. **predicted** = from reading. The brief's and all seven frozen files' md5s matched.

## Blocking

### B1. A state with no limit cannot be recorded the way the patch says: 100 is refused (executed)

The new vocabulary row says "A state that sets no limit is recorded with 100: none recorded means not known", and the design says the same. The row's range is 0 to 100, and -16's guard reads the upper end as excluded (`value < value_max`):

```
INSERT ... 'local_sales_tax_limit', '100' ... (state OK)
23514: place fact rejected: local_sales_tax_limit takes a number; 100 is not one (v5.4.2-16)
```

`99.999` is accepted.

Why it blocks:
- The instruction is the only stated way out of `limit_not_known`. Without it, every premise with a local levy in such a state stays on the report, and the contract draft tells the core to stop its bills ("With no `local_sales_tax_limit` in force that day, stop too").
- Texas is not affected, but the row is platform vocabulary for every state, and it is immutable once mirrored: correcting it later means lifting its guard again.
- The tests hold the fault in place: battery V4 requires `value_max = 100`, and the mutation "a limit over 100" treats a higher bound as a defect. No check records a limit of 100.

Fix (predicted): `value_max` 101, or another bound above 100, for this fact; V4 to match; and a check that records 100 for a second state and finds a premise there not reported. Do not change `<` in -16's guard. `sales_tax_rate` has the same open end, harmlessly.

## Should fix

**S1. From 2027-01-01 the lookup answers from the fourth quarter's lists, and neither the header nor the contract says that this is silent (executed).** All 111 "list is known" facts are open-ended. For the premise in Abbott's second area the lookup gives the same answer on 2027-01-01 and on 2035-01-01. The inventory (section 3, item 9) already records published changes for 2027-01-01: three new combined areas, one ended, and rates in Ponder and Rosenberg. That is two days after this review. L3 says only that those changes "are the next load". The new fact is a statement that the list is complete, so after the quarter it claims something nobody has checked. This is the forward side of round one's blocking item.
Either say it, in L3 and as a SILENT line in the contract ("no bill dated in a quarter whose file is not loaded"), or end the "known" facts on 2027-01-01 so that the lookup refuses until the next load states them again. The second is stricter, but makes every area wait for each quarter's load. I would accept the first for this patch, because nothing is live.

**S2. The report's tax-axis filter is not tested (executed).** I removed `m.axis = 'tax'` from the first step of `sales_tax_premise_gaps()` and the battery still passed. The shipped code is right: with Hill County recorded for premise d5 on the regulatory axis only, the report still lists the county as not recorded. Without the filter that undercharge would go unseen. Add that case and its mutation.

## Notes

- **N1. A fact's start date is not compared, only a place's (executed).** With Abbott's "list is known" fact dated 2025-01-01 instead of 2026-10-01, the load accepts it (0 and 0). The lookup would then answer for 2025 with no list behind it. Only a planted or earlier-loaded row can do this, and load rule P8 allows it on purpose for the state's rate. The header's "must match" could say "value; a fact's own start is kept".
- **N2. Asked with no user set, the report returns no rows (executed, as `tally_core`), which reads as "clean".** Another utility's id does the same. Row-level security works this way in the existing reports too. The contract's "returns no row" could add "asked as a user of that utility".
- **N3. Closing a district does not look at the areas that name it (predicted from `enforce_place()`).** The lookup would then leave its tax off. The premise report shows the raw key (battery X16 covers the same path), so it is not silent, but only a platform correction of the area's fact clears it.
- **N4. Two more of my mutations survive.** They look up the named place in any state, or on any date. They change only the names shown, and need a second state or a succeeded place to matter.

## The brief's questions

**1. Round one's findings.** All answered.

| Round one (mine) | Now |
|---|---|
| Dates before 2026-10-01 answered | refused, P0002; listed by the report (battery K2, K10) |
| Limit silent before that day | `limit_not_known` (X17b) |
| Premise in an area, a named place not recorded | `area_place_not_recorded` (X15) |
| Shoreacres, the ten areas | L8, L9, inventory |
| Closing check read the patch's lists | reads the tables, both ways |
| Contract | the three lines are there |

What the answers open: B1 (the "100" convention is new in this round) and S1.

**The drafting calls:**
- *Does any plan skip the area's own question?* No (executed). For Itasca's area the lookup raised P0002 with default settings, without nested loops, without hash joins, with nested loops only, and with a generic plan. `EXISTS (SELECT 1 FROM ...)` raises too.
- *Can a premise end the report, or drop out unseen?* I found none. State, place and membership guards keep the lookup's other refusals out of reach, and `customer_id` is NOT NULL.
- *Is `area_place_not_recorded` ever an alarm nobody can clear?* Not by a clerk in N3's case; otherwise a clerk can correct one of the two records.
- *The closing check.* Refused, correctly: a "false" fact for an unlisted place, a "false" word on Itasca's list, a Comptroller code on a county with no rate. Accepted, correctly: Itasca's answer dated 2026-10-02, a list that ends the next day, a rate in another state. Past it unseen: only N1. (All executed.)

**2. Paths around a rule.** None found. As `tally_app` and `tally_core`, another utility's report is empty. All functions have invoker rights, and PUBLIC has no execute. A second apply loads 0 and 0.

**3. Earlier patches (executed).** On `tally` + -32, batteries -16, -25, -29, -30 and -31 pass: 97, 351, 22, 127 and 151.

**4. The tests.** Battery -32: 146 PASS, and 146 with generic plans forced (executed). Of eight mutations of my own, two were caught and six survived: S2's, N4's two, and three that change nothing today (the levy's tax kind, as only one kind exists; the axis of an area; the state row's own dates). V4 fixes B1's fault in place. **Not run,** as the brief forbids: `mutations-32.py`, `load-rules-32.sh`, `ci.sh`. So I have no view of my own on the two-session failures of races -23, -26 and -34.
Timing: 5,000 premises in an area, as `tally_app`: premise report 2.9 s, published-rate report 0.06 s. That is roughly in line with the author's 8.2 s for 20,000.

**County codes (executed, own script, not `expected.py`).** The rate file has 127 codes in its county column. Two are the "Error"/"Unspecified" kind (4999968, 4999977); the other 125 are exactly the patch's. For each, the county name in the file matches the Census name of the FIPS code the patch pairs it with, and the rate is equal. The county page has the same 125 codes. The clone's facts equal the patch's list. As a second route, the three digits after the 4 are the county's alphabetical number, which gives the FIPS code by arithmetic for 120. The other five (Madison, Marion, Maverick, McCulloch, McLennan) differ only because the two lists sort "Mc" differently.

**Itasca, L8, L9, L10 (executed, from the saved files).**
- Itasca: 1.5% in both lists, no other place named in either.
- L8: as stated. The file has no code and rate 0, the city page has 2101259 at 2%, and the residential list names it.
- L9: exactly those ten areas. Each adds to 2% with the page's place and to less without it. What charges in every area equals the page.
- L10: the name is on the city page. The 2025-07-01 start cannot be checked from the saved files, and the header says so.

**5. The contract.** It contradicts the schema nowhere except through B1: it stops bills where no limit is recorded, and "no limit" cannot be recorded as documented. The silent error left unsaid is S1.

**6. Do L1–L10 block?** No. L3 needs S1's sentence.

# -32, Texas cities, transit authorities and districts as places: source inventory (2026-12-29)

What is published, what the schema already holds, and what does not line up. Nothing is drafted. Every count comes from `sources/counts.py`, run on the files beside it, unless marked.

## 1. What is published

| Source | Holds | Dates | Saved as |
|---|---|---|---|
| Comptroller rate file, `comptroller.texas.gov/data/edi/sales-tax/taxrates.txt` (4th quarter 2026; md5 f150543e) | 3,706 rows: place name, city, county, district, transit; a 7-digit code and a rate (a fraction) for each. 1,175 cities, 125 counties, 10 transit authorities, 512 districts, 111 combined areas | the quarter only, none per row. Files for 2022 Q4 – 2026 Q3 are at the same address (`taxrates224.txt` … `taxrates263.txt`) | `sources/comptroller-taxrates-2026q4.txt` |
| District page, `/taxes/sales/spd.php` | 509 districts: full legal name, county, rate, boundary (Countywide 24 rows, Citywide 128, Other 397) | effective date per district | `…-spd-….tsv` |
| County page, `county.php` | 125 counties | effective date | `…-county-….tsv` |
| Transit page, `mta.php` | 10 authorities, their cities | effective date | `…-mta-….tsv` |
| Combined-area page, `combined-area.php` | each area's rate and which other taxes still apply in it | effective date | `…-combined-area-….tsv` |
| Residential gas, `/taxes/sales/utility/cities.php`, `spd-levy.php`, `spd-eligible.php`, `spd-ineligible.php` | 785 cities and 26 districts that tax residential gas; districts that may, and may not | reimposition date for 72 cities; blank = kept since before 1979-05-01 | `…-util-….tsv` |
| Quarterly changes, `/quarterly-updates/` | rate changes and annexations by quarter | quarter | read, not saved |
| Rate history, `mycpa.cpa.state.tx.us/taxrates/RateHist.do` | the page says: every past rate of a jurisdiction, with start and end | yes | a web form; one scripted lookup was redirected, no result read |
| Census 2025 Gazetteer, Texas places (md5 ff029167) | 1,224 active incorporated cities: Census code, permanent USGS name number (`ANSICODE`), status | yearly | `sources/census-2025_gaz_place_48.txt` |
| Census 2020 place codes | the same with counties | 2020 | `sources/census-st48_tx_place2020.txt` |

**Not found:** a downloadable address-to-jurisdiction file (Kyle 2026-10-14 answer 1 expects one). The rate locator (`gis.cpa.texas.gov/search`) answers address by address. Matching addresses is the application's work, so this does not hold up -32.

## 2. What the schema has

- Texas and its 254 counties are places (-16, -29). No city, transit authority or district is, and no published rate is loaded for any place, the state and the counties included.
- The kinds of place, and the facts for rate, residential reach and district type, exist (-16; rates in percent since -30). A levy and a franchise fee name a place by kind and code (-30, -31). `tax_levy_reference_gaps` compares a utility's rate with the published one: it has nothing to compare until rates are loaded.
- There is no kind for a combined area.

## 3. What does not line up

1. **The rate file is not a list of cities.** 2,117 names in it carry no city code. Most are unincorporated communities; a few are real cities without a sales tax. The file does not tell them apart; the Census file does.
2. **52 incorporated cities have no Comptroller code** because they levy no sales tax (Shoreacres left the file this quarter). A franchise fee can still be owed to them, so the load must include them.
   Shoreacres is a disagreement, not only a departure: the city page saved the same day still has it at 2% (code 2101259) and the residential list names it. The rate file is taken; to confirm with the Comptroller (the patch's L8).
3. **Three Comptroller cities are not active incorporated cities in the Census file:** Bloomington (the USGS has it as a city since July 2025), Mustang (an inactive city that still levies), Brock (the USGS has only a community). They levy a city sales tax, so they are loaded as cities (`sources/usgs-federal-codes-extract.txt`).
4. **No published city code is both complete and lasting.** The Comptroller's stayed put when Draper became Corral City, but 52 cities have none. The Census code covers every city and changed for four of them on a rename or reclassification (Pecos, Corral City, Hillcrest Village, Post Oak Bend). The USGS number covers every city and kept its value for all four.
5. **Combined areas change what is owed.** Local tax may not pass 2% in total. Where a city overlaps a district (or another taxing place) and the sum would, the Comptroller names the overlap as an area of its own with its own code and rate, used *instead of* the city's. Adding up the memberships overcharges there; reporting under the city's code is wrong there. The rate in the area can also be lower than the city's (Abbott 1.5%; one Abbott area 1%), which one rate per city cannot express. 16 of the 111 rows still carry a separate district as well. In ten areas the page names a place the rate file's row leaves out (6011604, 6089601, 6105040, 6109625, 6163637, 6212610, 6227070, 6227677, 6246656, 6246674); the page is taken, because with it each adds to exactly 2% and without it none does. For Itasca (6109616) neither names one and the rate is 1.5%: not known (Ryan 2026-12-30). Residential gas: whether the area's rate applies as the city's is not stated on the pages read.
6. **Names differ between lists.** District names are shortened in the rate file, so join on the code. The residential lists carry no code and must be matched by name: 9 of the 785 cities do not match by plain name (two are misspelled, four are qualified by county; Shoreacres, Westminster and Briar have no city code in this quarter's file). Reno, Lakeside and Oak Ridge are each two cities.
7. **The rate file has rows that are not places** ("Error Tax", "Unspecified", in every column), and three rows whose rates add to more than 2% (Easton in Rusk County; Fort Worth in Parker and Wise counties). The two "Combined" and "Error" kinds are not loaded. (Fort Worth's overlap has an area of its own; Easton has none, so a premise there in the district would be over the limit and stop.)
8. **Three districts are in the rate file only:** Forney Crime Control (first in the 2025 third-quarter file, read 2026-12-29 and not saved: the site refused it on 2026-12-30; its full name is on the saved city page), Melissa Crime Control and Melissa Fire Control (dated 2025-04-01 on the residential list).
9. **January 1, 2027 changes are already published** (`quarterly-updates/jan-2027.php`): Ponder up to 2%; Rosenberg down to 1.75% with a new 0.25% crime-control district; a new Little River Academy district; three new combined areas, one ended. The load should start from a stated quarter and include these.
10. **Dates.** City rates have no start date in the files; they can only be dated from a quarter whose file we hold, or from the history form.

## 4. Settled by rule (say if any is wrong)

- **Load from the Census list, not the rate file,** so every incorporated city is there, taxed or not.
- **A city's own code is the USGS number,** the only one that is complete and survived every rename; the Comptroller's and Census codes are kept beside it as facts of the city. -16 described a city's code as the tax authority's; that wording changes. Districts and transit authorities have only the Comptroller's code and keep it.
- **Rates in percent,** as published, reference only: the utility's own row still bills (Ryan 2026-09-30).

## 5. Open

- **Combined areas:** in this patch as a kind of place (Ryan, 2026-12-29).
- The scenarios notes of 2026-11-24 on the board: a district's residential reach against its city's; which cities may tax residential gas. The lists above answer both as data.

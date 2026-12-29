# Franchise fees (v5.4.2-31): source inventory and triage

2026-12-29, rates stream. Read against `tu.sql` as mirrored through v5.4.2-35, the live `tally` build, GBM `origin/main` (nothing newer than 2026-11-06 on this subject). It extends `application/rates-build-2026-11-05/tax-inventory.md` and `tax-triage.md`, which stay the record for the tax side.

## 1. What rules govern

| Rule | Source |
|---|---|
| The base is "gas sales" (customer charge, usage, gas cost, riders; not late fees, penalties, deposits or other service fees) or "all billed lines" (never taxes or the fee itself). No default. | Kyle 2026-11-06, answer 1 |
| A city may have several rules, each covering named customer classes, with its own base and rider exclusions. No per-charge franchise flag. No two rules cover one class over overlapping dates. Classes required, no default. | Kyle 2026-11-06, answer 2 |
| The pipeline safety fee is outside every base. | 16 TAC §8.201; Kyle 2026-10-14, answer 2 |
| The fee is not in the sales-tax base. Each fee line carries its source and citation. | Kyle 2026-10-14, answer 2 |
| A rate change inside a billing period resolves at one reference date, period end unless the utility chooses otherwise for that city. No proration. | Kyle D6-1, 2026-07-10 |
| We hold the liability only: billed and collected by jurisdiction and period, with an optional filing reference. | Kyle 2026-10-14, answer 4 |
| No 2% cap check that assumes Tax Code §182.025 governs a city-owned system. | Kyle's note 2026-11-06; §182.026(a) |
| Every percentage is stored in percent, four decimals. | Ryan 2026-11-02 (AC-45) |
| The fee traces to the premise's own city in force for the period. | CI-044 |
| A program enrollment's billing exclusions are honoured ("LIHEAP customers excluded from some franchise fees"). | GBM canonical invariants line 1834; `knowledge/02-tariffs-rates-riders.md` line 114 |

## 2. What exists

- **`franchise_fee_rules`**: 0 rows on `tally`. Keyed on `city_name` text; `fee_percentage numeric(8,6)` with no unit; `applies_to` (four old values, default `total_bill`); `applies_to_customer_types` with a default that omits small and large commercial and no check on its values; one open row per city name per day (exclusion). Dated on both axes in the older style (`recorded_at` / `recorded_until`).
- **Read by:** `franchise_fee_as_of(tenant, city_name, valid, recorded)`. No database function or view calls it. Zero rows returns nothing, so a misspelt city silently finds no fee.
- **May be cited by** a bill's snapshot: `invoice_snapshot_references.source_table` lists it, and `validate_snapshot_reference()` reads `recorded_at` / `recorded_until` on whatever table is cited.
- **Snapshot content:** `tax_inputs.franchise_fees` must be present as an array (`validate_calculation_snapshot`). Its content is not checked.
- **Triggers:** the shared date-history guards, no delete, no truncate. No invariant function pins the table's own triggers.
- **Typed city text elsewhere:** `service_locations.franchise_city`, `service_locations.inside_city_limits` (default true), `rate_schedule_versions.franchise_city`. Nothing reads them for the fee.
- **Tests:** no battery or race writes a franchise rule. They only carry the empty `franchise_fees` array in snapshots.
- **Built by -30 and reusable:** `tax_levies` (a tariff table on the rule template, keyed to a place by kind and code, refused when no such place covers its dates), `premise_places_as_of` (a premise's city on the regulatory axis, as known at an instant), the customer-type list check on `rate_item_versions`.
- **Built by -35 and reusable:** `late_fee_tariffs` has `customer_class` in its key, so the template's own exclusion refuses overlap per class, and an `exempt_program_codes` list.
- **Places on hand:** counties, the state and the unincorporated area only. No city place is loaded until -32, so tests plant their own.

## 3. Settled by rule

1. **The premise's city decides, dated by the boundary** (regulatory axis), not the schedule's city text and not the sales-tax quarter. [CI-044; tax-triage 3, 4]
2. **The rule is rebuilt on the rule template**, keyed to the city by kind and code like `tax_levies`. No rows exist, so it is a replacement. [rule-terms convention, 2026-10-06]
3. **One row per city and customer class.** A rule covering several classes is entered once and stored as a row for each, sharing its ordinance reference. The template's exclusion then enforces Kyle's no-overlap rule directly; an array column cannot be compared for overlap in an exclusion. [Kyle answer 2; -35's precedent]
4. **A class the ordinance spares is stated**, as a row saying it is exempt. A class with no row is a missing setup, reported, never a silent zero: silence is the defect Kyle asked to close. [Kyle 2026-09-02 section 3; decision table #26, rows 3 and 4]
5. **Excluded riders are listed on the row**, required, empty meaning none, each naming one of the utility's rate items. The pipeline safety fee is out regardless, by the existing surcharge guard. [Kyle answers 1, 2]
6. **Exempt programs are listed on the row**, required, empty meaning none. [the program-exclusion invariant; -35's `exempt_program_codes`]
7. **The reference date is stored on the row**, required (period end is what the app offers). Where a change of rule also changes that choice, the rule in force on the period's last day says which date to use, so there is always one answer. [D6-1]
8. **A minimum-bill top-up is a gas sale**: it is priced by the tariff. [Kyle answer 1's list; batch 2 answer 3a "every line priced by the tariff"]
9. **No refusal above 2%.** A contract may pay more (§182.026(b)(2)), and the statute does not reach city-owned systems. A discrepancy report may be added where the statute applies. [Ryan 2026-09-30]
10. **A sales-tax exemption does not stop the fee**: it is a street-use charge, not a tax. Still to be confirmed with Kyle; not found in any batch sent so far. [tax-triage 10]
11. **CPI and step increases are successor rows.** [the template]

## 4. Open: one question

**Does "all billed lines" include a security deposit billed on the invoice?** `invoice_line_items.charge_type` allows `deposit`. Kyle's "gas sales" names deposits as out; his "all billed lines" excludes only taxes and the fee itself. Read literally, a deposit bears the fee. Asked of Ryan 2026-12-29. Recommendation: leave deposits out of both.

## 5. For the design

- **Snapshot citations.** Moving to the template changes the date columns (`created_at` / `closed_at`), so `validate_snapshot_reference()` cannot read the new table as it stands. The same gap already keeps `tax_levies` from being cited. Either -31 teaches the guard the template's columns, or it goes with the money stream's bill-line patch. The snapshot tables are not on the board's ownership list.
- **For the money stream (board note when -31 freezes):** a fee line naming its rule and its place; its line category (not `tax`); the check that the lines cited as its base match the rule's base; the liability by city and accounting period.
- **CI-044** stays PARTIAL after -31: the rule side closes, the line link and the liability do not.

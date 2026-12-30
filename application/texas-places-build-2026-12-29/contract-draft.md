# Draft contract for v5.4.2-32

Enters `application/APPLICATION-CONTRACTS.md` at the mirror, on Ryan's word.

### AC-NN — Take the places a sales tax is charged at from the lookup; stop a bill over the state's limit — SILENT

- **SILENT: which places.** Read `sales_tax_places_as_of(premise, date, instant)`, never `premise_place_memberships` or `premise_places_as_of` for sales tax: a premise in a combined tax area stays recorded in districts and counties that may not charge there. For each place returned, take the utility's own row (`tax_levy_as_of`).
- **SILENT: over the limit stops the bill (Ryan 2026-12-29).** Add the percents of the local sales tax rows a bill would charge for one service and system (every place but the state; for a home, only rows that reach homes). More than the state's `local_sales_tax_limit` in force that day: stop the bill until a clerk corrects the premise's places. Never trim the tax to the limit, never bill and report. Example: a business recorded in Amarillo (2%) and in a county assistance district (0.5%), its combined area missed: $100 of gas would carry $2.50 of local tax; the bill waits, then goes out at $2.00 under the area's code.
- **SILENT: the report code.** The tax is remitted under the code of the place that charged it: the combined area's own, or a city's `tax_authority_code` (a city's place code is its USGS number, not the Comptroller's).
- **Before billing,** `sales_tax_over_limit(tenant, date)` returns no row, run for the date the bills read. It judges the customer type as it stands now and does not see a place with no row of the utility's (`tax_levy_reference_gaps` does); keep the stop.
- **Recording a premise.** A premise in a combined area is recorded in the area, not the city, on the tax axis, and in the city on the regulatory axis. Exactly the limit is not over it.

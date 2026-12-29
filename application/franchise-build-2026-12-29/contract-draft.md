# Draft contract for v5.4.2-31, to enter APPLICATION-CONTRACTS.md at the mirror

Draft, not in force: `tally` does not carry -31. Take the next free AC number then. In the same edit, `franchise_fee_rules` leaves AC-14, AC-15 and AC-19; AC-19 gains `franchise_fee_tariffs` and `tax_levies` with their own rule (last bullet); AC-47 may then say that a bill's levies are cited there.

### AC-NN — Work out a franchise fee from the city's row; stop the bill when nobody recorded one — SILENT / REJECTS

- **SILENT: which city.** Take the premise's city on the regulatory axis (`premise_places_as_of`), on the period's last day, as known at the run's instant; never `franchise_city` or `inside_city_limits`. Recorded in unincorporated ground, a limited-purpose area or an extraterritorial area: no fee, no line. Nothing recorded either way: stop the bill as a setup error.
- **SILENT: no row stops the bill.** `franchise_fee_as_of(tenant, state, 'municipality', city code, customer type, service, system kind, that day, instant)` returning no row means nobody recorded a fee: a setup error, never a zero. A row with `charged: none` is the zero.
- **SILENT: the first day.** When the row says `period_start`, read the city and the row again on the period's first day and use those. No city or no row there: no fee. No proration.
- **TRUSTED: the base.** `gas_sales`: customer charge, usage, gas cost, riders, minimum-bill top-up. `all_billed_lines`: those and every fee and other charge. In neither: a tax, the franchise fee itself, a security deposit, a consolidated summary line, a rider excluded from every tax base, a rider the row names. A credit enters as the charge it corrects, with its own sign. Only lines of the row's service.
- **TRUSTED: a spared customer.** A row of `none`, or a customer enrolled in a program the row exempts: a $0.00 line. An exemption from sales tax does not spare the franchise fee.
- **REJECTS: the citation.** Cite the row in `invoice_snapshot_references` (`franchise_fee_tariffs`; each levy, `tax_levies`) before the status flip. The row must have been recorded by the snapshot's instant and, as known then, be in force on some day from the period's first to the later of its last day and the invoice date. The database does not check that it is the day the row's reference date names.
- **Before go-live,** `franchise_fee_setup_gaps(tenant, date)` returns no row.

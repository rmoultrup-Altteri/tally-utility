# Scenarios

The cases the C# core must pass, one file per family. Kyle checks the dollar figures; Ryan checks the rule; tests are built from Given / When / Then. Decided 2026-11-02 (DECISION-LOG: where scenarios live, and their shape). The source inventory behind this folder: `application/scenarios-source-inventory-2026-11-02/`.

## The shape of one scenario

```
### SCN-NNNN — <what happens, in plain words>

*Status:* draft | sent to Kyle (date) | checked by Kyle (date, file) | changed by <ruling>
*Rule:* one sentence on the rule under test. Sources: <ruling, who, date>; …

**Given**
- the facts, each with its source (a ruling, a tariff row, or "invented for this example")

**When** the one event.

**Then**
| Line | Arithmetic | Amount |      ← a worked bill, when money is involved
- refusals or records expected, in plain words

**Open:** what is not yet ruled, and for whom (Kyle, Ryan, a citation check).
```

## Conventions

- **Rules and rulings, not tables.** No column or table names in a scenario. Where a family's schema is still being built (the board's mirror queue), write against the ruling and say what the patch may still change.
- **Arithmetic** follows Kyle's 10-15 rounding: four decimals in working figures, half-up to the cent on each line. A tax line's base is the sum of the rounded lines it names.
- **A worked bill shows the bill's components**, not the stored line rows: how many rows a component becomes (for example whether the commodity rate rides on the usage line) is the build's choice. A test asserts each component's arithmetic and amount, not the row count.
- **Dates.** Every tariff record in the cast is taken as in force from Jan 1, 2025 unless a scenario says otherwise (**invented**: the source tariffs are dated 2015–2026), so scenarios in 2026 can use them.
- **Places.** The cast (`cast.md`) is invented names on real small-city tariffs, so a scenario never makes a claim about a real city's current policy. A Texas state rule appears only where it binds the utility in the scenario; a city system's policy is its own tariff row, or nothing. Where a rule is a per-jurisdiction row, the scenario says which row.
- **IDs** are `SCN-NNNN`, assigned once and never reused. The next free number is kept below.
- **Kyle's answers** are recorded on the scenario (its Status line) and, for a ruling, in the decision log and in GBM as today.

## Files

| File | Family | Scenarios |
|---|---|---|
| `cast.md` | the utilities, places and customers every scenario uses | — |
| `billing-pipeline-and-charge-composition.md` | the billing pipeline and charge composition | SCN-0001, 0048, 0053 – 0055 |
| `cancel-rebill.md` | voiding and rebilling a wrong bill | SCN-0002 – 0006, 0027, 0028, 0030, 0033 |
| `deposits.md` | taking, refunding and applying deposits | SCN-0007 – 0012, 0029, 0032, 0042 – 0047, 0056, 0057 |
| `backbilling.md` | how far back a correction may reach | SCN-0013 – 0019, 0031, 0035 – 0041, 0058, 0059 |
| `cash.md` | payments, what they pay, overpayments and credits, refunds, payments that come back | SCN-0081 – 0103 |
| `unmatched-cash-and-pledges.md` | money held with no customer yet, and assistance agencies' pledges | SCN-0117 – 0129 |
| `gas-cost-zones-and-reads.md` | the gas cost figure on a bill, zones and factors, meter reads: estimates, re-reads, rollovers, meter changes | SCN-0130 – 0168 |
| `disputes.md` | a customer's dispute of a bill or reading: which rule governs, what it protects and for how long, what is still owed, how it ends, how a payment on a disputed bill is applied | SCN-0169 – 0180 |
| `account-lifecycle.md` | the account's life: moving out and in, final bills, closing, a final balance owed, moves within the territory, landlords between tenants, departures with no notice, a death, a returning customer, a premise destroyed, a summer shut-off, a new customer after one who left owing, one premise of two given up; the account's statuses and who holds a premise | SCN-0181 – 0192, 0214 – 0230 |
| `bills.md` | a bill's life: drafted, held, issued, sent, paid, past due, written off, voided; which of those are stored and which are read; the pre-delivery check; the moves refused | SCN-0193 – 0198 |
| `meters-and-readings.md` | a reading's and a meter's life: review, approval, release, the lock and the void; a reading's second status; a meter in and out of service and its installation record; a month's read cycle; which are stored and which read | SCN-0199 – 0205 |
| `service-orders.md` | a field order's life: scheduled, sent out, worked, its charges and readings applied, completed; held, cancelled, superseded, followed up; a field order for a reading's exception | SCN-0206 – 0213 |
| `collections.md` | what happens when a bill is not paid: the late fee, the notice, the cut-off and the gas brought back; a payment plan kept, broken, keyed late or changed; later, protections, referral and write-off | SCN-0231 – 0239 |
| `tax.md` | tax by location: the stack of places, residential gas, exemptions, annexation, published rate changes, wrong jurisdictions, the liability | SCN-0104 – 0116 |
| `periods-and-aging.md` | periods, the close, GL mapping, aging, write-off recovery | SCN-0020 – 0026, 0034, 0049 – 0052 |
| `date-tracking-and-immutability.md` | two time axes, corrections and retractions, one time basis per bill, stale saves, issued bills and money never edited, nothing deleted, the bill snapshot, dated meter factors, dry runs | SCN-0069 – 0079 |
| `tenant-isolation.md` | one utility's records kept from another's; shared platform data; identifiers, imports and billing runs not duplicated | SCN-0060 – 0068, 0080 |

**Next free ID: SCN-0240.**

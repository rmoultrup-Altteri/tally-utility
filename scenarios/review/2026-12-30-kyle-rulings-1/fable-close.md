# Closing check, round 48 — Fable

Scope: commit 480fd4b against my round 47 report (`fable.md`), Kyle's two decision files, `sql/tu.sql` and `sql/v5.4.2-37-cutoffs.sql`. Read only.

**Verdict: ready, once the one date in R1 is corrected.** It is a one-word fix and needs no further round. Everything else left is small.

My blocking finding (B1) and should-fix S1, S2, S3, S5, S6, S7, S9, S10 and S11 are resolved. S4 and S8 are resolved except for the lines listed below. The new figure checks: SCN-0142 (d), 3.1 Mcf, $15.00 + 3.1 × $4.10 ($12.71) + 3.1 × $3.40 ($10.54) = **$38.25**. The "In review → Built" changes for -26 and -35 are right (both are in `tu.sql`), and -37 is correctly still called in review.

---

## What is left, ranked

### R1 (should-fix, new). SCN-0142 (d) dates Gulf Plains' July 2027 bill Jul 5; the cast and SCN-0168 put it on Jul 6

`gas-cost-zones-and-reads.md:299`: "the Jul 5 bill goes out estimated". `gas-cost-zones-and-reads.md:794` (SCN-0168): "Mon Jul 5, 2027 is the observed Independence Day holiday, so Gulf Plains' July bills … are issued Tue Jul 6", with `cast.md:141` (Gulf Plains bills on the next workday when the 5th is a holiday). Same utility, same month. Change to "the Jul 6 bill" (and its due date, if one is added, is Jul 26).

### R2 (should-fix, carried from S8). SCN-0093 still calls the payment-application setting "not built"

`cash.md:288`: "one dated rule on the utility … (**not built**, board)". The board note (item 11) was made exact: `payment_allocation_tariffs` (-23) covers the order within a bill; missing are the order across bills, a regulated-first default and a customer's direction as a basis. The scenario line was not changed to match.

### R3 (nit, new). SCN-0120 now expects an unset service level to block only the aged list, beside Ryan's settled line that the database keeps blocking

`unmatched-cash-and-pledges.md:118` (c): "other customers are not affected: the bar does not read the service level. **Built today:** it does". Three lines down, `:121`, "Settled (Ryan, 2026-11-25) … the database keeps blocking if one is ever missing". The new expectation follows from Kyle's ruling (protection no longer depends on age) but he did not say it, and it qualifies Ryan's decision. Label it as this stream's inference, or say in the settled line that it now covers the aged list only.

### R4 (nit, new). "The core refuses a dispute with no amount" beside SCN-0175's rule line

`disputes.md:7` now says the core refuses a dispute logged without an amount at a silent city. `disputes.md:141` (SCN-0175's rule) still says "With no amount recorded, the whole bill is treated as disputed (Ryan 2026-11-07)", and (a) has PF-12 "naming no amount". (a) itself is fine, since the operator records the whole bill as the claim; the rule line should say that.

### R5 (nit, carried from S4). Two leftovers

- `periods-and-aging.md:196` now cites the ruling but still says "SCN-0108's open question" and still does not state the method Bluebonnet chose for the Jan 1, 2027 start; leaving the tax off a bill for Dec 15 – Jan 14 is "by cycle", so say so (**invented**).
- `cash.md:332`: "the question above, for a return the bank caused" is no longer a question.

### R6 (nit). Wording

- `disputes.md:3`: "gated by v5.4.2-26, **built**: what is said here about those gates may still change" no longer reads right once it is built.
- SCN-0148's ruled line and Given date the field order "on Jun 1"; it is marked invented in the Given only.
- `roadmap/decisions.json` K-14 stays "answered" with its figures check moved to K-31 (6): fine, but K-14's text does not point there.

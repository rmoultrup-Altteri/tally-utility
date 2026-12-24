# v5.4.2-36 — Codex review round 1

Verdict: **not yet**.

Source-only review. One blocking predicted regression: the new cap can remove a delay that -35 granted. No database commands, Docker, psql, CI, batteries, or races were executed. The SQL files below are unexecuted probes for the author.

## Blocking

### B1 — predicted: capping the root before testing standing-request membership can remove an existing delay

Location: frozen patch lines 115–140, `due_date_delay_bill_day`; base reader `sql/tu.sql:63772`, `invoice_due_date_as_of`.

The changed `d.root` participates in both the membership test (`d.root >= d.named`) and the returned day. Lowering it can turn a previously qualifying root into a nonqualifying root. The later CASE arms do not necessarily recover the bill.

Reproduction: [01-battery-and-delay-regression.sql](codex-r1-probes/01-battery-and-delay-regression.sql), final B1 block. Run as the owner/superuser on a fresh clone of `tally` with frozen r1 applied and the brief's TEMP revocations. The file includes the frozen battery's helpers and fixtures, controls A–H, and renamed copies of the two live -35 reader bodies. Only the old due-date reader's call is redirected to the old bill-day helper; public functions remain patched.

Relative to UTC today T:

1. A bill dated and first issued T−10 is named in a standing request, requested and proved T−9.
2. Another original, dated T+3, was held and voided without issuance.
3. Its duplicate is dated and first issued T−11, with printed due date T+4 (its 15th day).
4. The standing request has no ended event. Compare the old and new readers on these identical rows.

Predicted output:

| Value | -35 | -36 r1 |
| --- | --- | --- |
| Bill day for request membership | T+3 | NULL |
| Effective due date | T+14 | T+4 |

Under -35 the original's T+3 date passes the named bill's T−10 threshold. Under -36 it becomes T−11 and fails. The original has no issuance timestamp; the duplicate's own date and issuance are also before the named bill/request, so every fallback fails. The request was made before the duplicate's 25th day, so -35's due-date reader grants the additional ten days; -36 skips the request altogether.

This is a membership regression, not the intended adjustment of the end cutoff. The battery's C1–C4 cases keep the copy's capped root after the named bill's date and therefore do not test this crossing. Decide and preserve existing membership separately from the new capped day, or obtain an explicit change to the no-loss requirement and document the loss. Add this boundary to the regression battery.

## Should fix

None independent of B1. The regression test and any explanation of the date change should be corrected with B1.

## Notes

### N1 — executed: frozen identities and carried invariant

Before source review, both files in `tests/v5.4.2-36/review/` matched the brief:

- `patch-36-frozen-r1.sql`: `3e6735827eca5cee7317e7c3bdd76777`.
- `battery-36-frozen-r1.sql`: `4f86d36e92d83550e52bb5c88bf0e25f`.

The initial MD5 command used their parent directory and found no files; locating them in `review/` and checking both succeeded before either was read.

Executed `python3 tests/v5.4.2-36/build-invariant.py --check`: exit 0. Because that tool checks the working patch, I also compared it with frozen r1: byte-for-byte equal. A separate source comparison of the marked carried function against tu.sql found exactly one changed line: the `due_date_delay_bill_day(uuid,uuid)` fingerprint changes from `587840403db9e0c8a697574263a7bc40` to `002113fc7d746fb1934d3d538699c6f9`. No database invariant execution is claimed; probe 01 includes the battery's invariant calls.

### N2 — predicted: the two guards retain their logical dry-run rejection conditions

Evidence/probe: [02-guard-null-role-matrix.sql](codex-r1-probes/02-guard-null-role-matrix.sql); full public-table controls are A and B in probe 01.

The ledger guard is still conditional on `reference_type = 'billing_run'` and a non-NULL reference ID. The reading guard still requires a non-NULL new run ID distinct from the old one. Moving the EXISTS into a nested IF preserves when the dry-run exception is raised: a false or NULL outer condition never makes the original conjunction true either. The intentional difference is the removal of incidental permission failures on irrelevant reads, not an unchanged set of *all* errors.

Probe 02 attaches old and patched guards to separate temporary harness tables, retaining the real `billing_runs` relation and its RLS. It exercises the owner, tally_app, tally_core and all four special roles with generic plans forced, NULL labels/IDs, real/dry/missing run IDs, and NULL/same/different old/new reading IDs. Every caught error prints effective role, SQLSTATE and message. The harness deliberately isolates these guards; it does not imply these roles can perform those writes on the public tables. Probe 01 covers the actual void workflow with and without a locked reading.

### N3 — predicted: no additional unreadable-table query identified in the reviewed special-role trigger paths

Evidence/probe: [03-role-trigger-inventory.sql](codex-r1-probes/03-role-trigger-inventory.sql), plus probe 01's generic-plan void controls. This is a bounded source finding, not a claim that all database paths passed.

I followed the last definitions and the writes made by the owning functions:

- **tally_void:** invoice/read/adhoc updates and ledger/event inserts. The invoice issuance checks return before snapshot/line reads on a void, including held-to-void. The read exception gate returns before meter/exception reads for the released state. Attach checks return for cleared pointers. The ledger reversal helpers read the ledger; cash-source reads are in separately entered branches. The suspense guard reads the referenced ledger entry before its payment query. Shortfall-reissue and positive shortfall-source checks have trigger WHEN restrictions distinct from an ordinary invoice-charge reversal. The late-fee guard returns before charge/line reads for the void's invoice_void reversal. I also inspected the metadata, image, first-issued, approval-capture and sending guards.
- **tally_seal:** version/updated_at header changes and receipt insertion. Activation/archive queries are behind status-change branches. The receipt helper runs as tally_seal and reads relations granted to that role; the receipt stamp has no application-table read.
- **tally_close:** close-head/period updates and snapshot inserts. Their trigger paths use row/role tests; the closing period path returns before withdrawal logic. The snapshot writer admits the closing role before other work.
- **tally_dispute:** the status projection updates only its three projection columns. The update guard's event query uses the columns explicitly granted to tally_dispute, rather than requiring SELECT on the whole event row.

Probe 03 uses `SET LOCAL ROLE` for each role's own privilege view, prints the actual write-table and read-column inventory, and lists attached triggers, including internal ones, and selected live function bodies for reconciliation. It does not substitute catalog inventory for behavioral coverage.

`enforce_dry_run_no_invoices` remains the old combined condition, but its INSERT / UPDATE OF billing_run_id firing conditions do not match these special functions' invoice writes. Probe 03 includes its live definition and trigger inventory.

### N4 — predicted: the other date controls are unchanged; header timing needs its automatic-plan qualification

Evidence/probes: probe 01's N1 comparison and probe 02's forced-generic old/new comparison.

If the original was issued, `s.root_at` is non-NULL and the new COALESCE selects the same value. If the bill is its own root, the preceding expression already coalesces its issuance to now(), so the new COALESCE again changes nothing. B1 concerns precisely the remaining case: a descendant whose original has no issuance timestamp.

The header's sixth-use explanation should be read as the earliest ordinary automatic-plan comparison for the relevant cached statement, not an unconditional sixth ledger row or sixth reading change. A forced generic plan can expose the old failure immediately; probe 02 deliberately does so. I did not verify the reported 0/3/100-run measurements or the historical count of eight failed batteries.

Executed source inspection confirms that `tests/ci.sh:143` onward defines a generic-plan battery runner and invokes it for 10, 11, 19, 20, 21, 22, 25, 26, 34 and 35. I did not run it. The frozen patch contains replacements for the stated three functions plus the carried invariant, with no table/grant/trigger DDL. Its final invariant calls are also unexecuted in this review.

## Probe handling and limits

Run each SQL file independently on the stipulated fresh patched clone, as owner/superuser. All end in `ROLLBACK`; role views use `SET LOCAL ROLE`, generic-plan probes use `SET LOCAL plan_cache_mode = force_generic_plan`, and caught errors print SQLSTATE and message. No COPY probe is used. Probe 01's fixture history timestamps follow the frozen battery's owner-only convention.

Executed verification was limited to source reads, MD5s, byte comparison, the invariant builder check, and source checks of probe transaction/role markers. SQL parsing and execution remain for the author. No other reviewer's round-1 review was read. Only this review and its probe files were written.

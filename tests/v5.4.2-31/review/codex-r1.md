# Codex — v5.4.2-31, round 1

Verdict: **not yet**.

Source-only review. **No database execution**: no docker, psql, CI, battery, mutation runner, race runner, or other test script was run. All database outcomes below are **predicted**. The author must run the supplied probes and append the results; this review does not reproduce the brief's runtime counts.

## Frozen inputs — executed

Read the brief, then checked all six MD5s before examining the patch. All match:

| Frozen file | MD5 |
|---|---|
| patch-31-frozen-r1.sql | 66f76de5fae0a8863cbd6ab7f4fb5b7e |
| battery-31-frozen-r1.sql | 14c4f82cc36f4f8d63bae59d3c8241b8 |
| mutations-31-frozen-r1.py | 87130001b6870bee4fa7ba6f4c02ded7 |
| preconditions-31-frozen-r1.sh | adbc7c11ee8c5134353f8cd921d34fcf |
| franchise-31-frozen-r1.sh | f468cf7ccbdb673e6b8ec69ba50c08a8 |
| older-tests-31-frozen-r1.diff | ea9939ed5efbdcb8c66d5388b0368b70 |

Read the design, inventory, contract draft, relevant Ryan and Kyle decisions, frozen test sources, and targeted schema extracts. Read DECISION-LOG headings before selecting entries. Did not read Opus's or Fable's review. Only this review and its probe files were written.

## Blocking

### B1 — predicted: the new citation window excludes an admitted correction rate-date election

**Location:** frozen patch lines 499–511, particularly the arguments at line 504. **Probe:** [02-correction-rate-date.sql](codex-r1-probes/02-correction-rate-date.sql).

The snapshot's `valid_at` is absent from the new template-table citation predicate. It only considers the interval from the invoice's period start through the later of period end and invoice date. That is not the whole set of dates the existing correction contract admits.

Concrete path in the probe:

1. Issue and void an original June 2025 bill through the existing paths, using the established battery-10 fixture.
2. Create its correction run and a target with `rate_date_mode='custom'`, `rate_date_override='2025-05-15'`.
3. Create the June correction invoice, dated July 1, and its snapshot with `valid_at='2025-05-15'`, `recorded_at=now()`.
4. Read a franchise tariff, and separately a levy, effective May 1 through June 1 exclusive, recorded by that snapshot's instant. The respective as-of lookups should return those rows at the admitted election.
5. Cite each returned row. The new guard should refuse both with **23514**, `not in force on any day of the bill`.

The snapshot admission and citation refusal disagree about the coordinate usable for this correction. This is not L4, a future-recorded row, or an expired transaction-time assertion: everything is already visible in one transaction, and the elected day is inside each source row's effective dates.

The existing authority is AC-15's explicit coordinate pair and AC-31's historical/current/custom correction election. In source, `calculation_snapshot_coordinate_violation()` checks `valid_at` against `get_correction_rate_date()`, whose custom branch returns the override without restricting it to the invoice period. The old `get_correction_rate_date()` comment explicitly includes franchise fees. The new contract draft instead always starts from period end and does not explain an exception for correction elections.

**Required resolution:** reconcile the citation rule and application contract with correction elections. If the election still governs these sources, admit rows effective at the validated correction coordinate as well as the ordinary period/reference-date cases; retain tenant and recorded-instant checks. If franchise fees deliberately cease to follow that election, state and authorize that exception explicitly, reconcile AC-15/AC-31 and the resolver documentation, and settle the levy case too. Add a correction regression test. Merely widening the end to invoice date does not cover an election before period start.

## Should fix

### S1 — predicted: an invisible invoice turns the new date check into an unbounded range

**Location:** frozen patch lines 488–504. **Probe:** the final `S1` section of [01-rules-and-citations.sql](codex-r1-probes/01-rules-and-citations.sql).

After fetching the invoice, the function checks `IF FOUND AND is_invoice_issued(...)`; it never rejects `NOT FOUND`. In the new branch, a missing invoice leaves both date bounds NULL. `daterange(NULL,NULL,'[]')` is unbounded, so the effective-date condition ceases to constrain the citation.

The probe first expects July's row to be refused for a March bill dated April 2. As owner it then adds a temporary restrictive SELECT policy hiding invoices from `tally_app`, while leaving the same-tenant snapshot visible. The same citation is predicted to be accepted. No role is created or altered, and the policy rolls back.

**Scope:** this requires an additional restrictive policy; I did not find it reachable through the current canonical same-tenant policies alone. Restrictive policies are explicitly permitted by the tenant-isolation invariant. The old issued-status check also had a missing-invoice weakness, but interpreting absent invoice dates as unlimited is new here. Accordingly this is a should-fix, not a claimed current cross-tenant exploit.

Reject an invoice not found/visible before consuming its status or dates. This is consistent with `validate_calculation_snapshot()`'s existing handling of an invisible invoice.

### S2 — executed source inspection: citation test coverage omits the two drafting cases above

The frozen battery's citation fixture is one regular March invoice with complete dates. S1–S13 cover the ordinary period/invoice-date window, tenant, source table, existence and recorded-time boundaries. They do not create a correction target/election or hide the invoice independently of its snapshot. Thus the stated 111 checks and 86 mutations cannot establish those behaviors. Add the two probes' scenarios to the permanent tests after settling B1 and S1.

The corrected mutation labels are reasonable as source descriptions of the **first failure**: for example, a missing service filter can fail Q5 before the nominal service test, and an unsupported schema mutation can fail during registration. Those catches are not independent proof that the later, more specifically named behavioral test ran. I found no basis from source alone to dispute the reported counts, and do not certify them.

## Notes and remaining review answers

### N1 — predicted behavior; executed source comparison: the ordinary rule paths are coherent

**Probe:** [01-rules-and-citations.sql](codex-r1-probes/01-rules-and-citations.sql), `N1` checks. This is a representative independent probe, not a replacement for the frozen battery.

The registration call uses the tariff template with city kind/code/customer type in the area key. The schema declares distinct charged/none shapes; required base, exclusions, programs, reference date, source and citation are explicit in the charged shape. The insert hook adds utility ownership, municipality coverage, decimal precision, gas-only gas-sales base and tenant-scoped excluded-item checks. The template supplies document/facet validation, scope checks, stamps, immutability and the dated exclusion. I found no additional source-level bypass in that composition.

The probe covers ordinary app writes, another tenant's refusal/read isolation, owner and platform-admin item scoping, the platform-admin exception, immutable/delete behavior, precision, vocabulary, overlap, city coverage, none/size-tier admission, succession and ordinary citations. The platform-admin exception is present explicitly and agrees with the existing canonical policy; “writer's own utility” is shorthand with that administrative exception. It does not make foreign rate-item codes valid for a target tenant.

For the seven older source tables, the allowlist retains their names and the dynamic transaction-time query is unchanged from the final -07 definition. The common invoice read changes from status-only to the full row, while retaining `FOR SHARE`. The probe checks the retained predicate text; this is **not** an end-to-end execution of every older table's citation path.

The source search found old-name references in historical migrations, comments and contracts; the draft already calls for updating AC-14/15/19. The surviving `get_correction_rate_date()` comment also needs updating as part of B1. I found no additional live caller in the searched source that requires the dropped overload. The probe checks removal of the old table/overload and invokes the three standing invariants. It does not test dump/restore or reapplication.

### N2 — predicted: effective dates and recorded instants; limits L1–L4

**Probe:** `N1` historical read / boundary / citation checks and `N2` ambiguity check in probe 01; probe 02 for the correction exception.

The ordinary as-of and citation paths use `created_at <= recorded_at` and `end_as_known`. A later-recorded close is ignored for an earlier instant; a closed row remains usable before its effective end; the end itself is exclusive. A historical instant with two answers should raise 21000. Probe 01 simulates historical stamps explicitly as owner; it does not claim to reproduce concurrent transactions.

L1 does not block this rule-side patch: calculation, bill-line linkage and liability remain outside its stated scope, and CI-044 stays PARTIAL. L2 is a real correction restriction, but a declared template-wide one; the probe checks refusal of a same-day close. L3 permits a current customer/type and service-level setup report rather than historical/system-specific completeness. L4 remains a real transaction-start visibility limitation addressed operationally by AC-47; neither this source review nor the timestamp simulation proves concurrency safety. None of L1–L4 resolves B1, and none independently changes my verdict.

### N3 — predicted: setup-report scope must remain explicit

**Probe:** `N1` gap checks and `N3` removed-meter check in probe 01.

Within the advertised current active-meter population, the query distinguishes absent municipal status from a missing city/type fee row, and an explicit none row supplies an answer. The tenant filter on fee existence is explicit. I did not identify an additional in-scope silent miss from source.

There is also an explicit population restriction beyond L3's customer/system wording: `m.status='active'` is read **now**, not as of `p_on`. The probe predicts that removing the only meter suppresses the premise even when querying a past service date with no municipal status. This restriction is already stated in the function comment and design, so I am not treating it as an undisclosed implementation defect. “Before go-live, returns no row” is a check of that population, not certification of every future, final or historical bill. Keep the core's stop checks; do not use the setup report as their substitute.

### N4 — executed source inspection; runtime unverified: place checks, older tests and reapply

Both fee insertion and levy insertion use shared locks on the city's place rows, ordered by UUID; the place closer uses its exclusive place lock. The two deferred coverage functions inspect their own tariff tables without acquiring tariff-row advisory locks. I found no new single-city fee-versus-levy lock-order inversion in those function bodies. This is not a proof against arbitrary multi-city transaction deadlocks, and I did not run races. Probe 01 exercises sequential mixed fee/levy succession and both deferred trigger definitions only.

The older battery change explicitly drains deferred checks before altering `places`, then restores deferred mode. It does not remove either coverage trigger or waive the fee check. Probe 01 uses the same drain pattern with a valid succession. The frozen race runner checks actual observed waiting for its three named fee/place schedules; it does not test simultaneous fee/levy writers or every deadlock schedule.

The old-table precondition, schema/registry existence guards and final invariant calls are present for apply/reapply. I did not run apply twice or verify restore counts. A probe that simply includes the frozen patch would execute its COMMIT and violate this review's rollback-only rule, so none of my probes does that. The brief's apply/restore claims remain author-reported, not reviewer-executed.

## Probe handoff

Run each SQL file separately as owner on a **fresh clone of tally with frozen r1 applied**, with TEMP revoked from PUBLIC, tally_app and tally_core as prescribed in the brief. Neither probe creates a database or role. Both end in `ROLLBACK`; each caught error prints its SQLSTATE and message with `RAISE NOTICE`. Probe 01 reports PASS/FAIL notices and continues after caught test errors, so inspect the complete output. Probe 02 labels the specific predicted incompatibility CONFIRMED / NOT REPRODUCED / INCONCLUSIVE.

| File | Purpose | Status |
|---|---|---|
| 01-rules-and-citations.sql | Representative guards, roles, dates, setup population, mixed succession, S1 | **predicted; not run** |
| 02-correction-rate-date.sql | Accepted correction snapshot / readable elected-date source / rejected citation, B1 | **predicted; not run** |

Author output: pending.

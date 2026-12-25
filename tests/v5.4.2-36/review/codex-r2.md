# v5.4.2-36 — Codex review round 2

Verdict: **ready**.

Source-only review. No blocking defect found. The accepted C10 decision is not reopened. Database behavior below is **predicted**, with unexecuted probe files for the author; none of the author's reported database runs is counted as my execution.

## Blocking

None identified by source inspection.

## Should fix

### S1 — executed (source inspection): broaden the ordinary-twin regression test

Location: `tests/v5.4.2-36/chains-36.sql`, generation of `bills`, construction of `firsts`, and the final comparisons.

The comparison is sound for the rows it retains: it detaches the first sent bill, preserves the surviving bills' own dates and due dates, and uses the actual -35 helper as the comparator. A request naming a sent bill in that same chain follows the detached lineage too. Removing unsent intermediate ancestors after that first sent bill would not affect either helper's selected original.

Its limits are significant for this rewrite:

- A separate named bill is always a single bill at position zero, never an independent replacement chain. Consequently the “original went out: differs from -35” check does not cover a target with a sent original and a request naming a different chain whose original never went out.
- Length is at most three. The comparison filters out wholly unsent chains. It can include an unsent descendant of a sent first bill, but does not deliberately pin that case.
- It compares helper days, not `invoice_due_date_as_of` results.
- Its final “better … by the date” query counts improvements without checking their stated cause.

Reproduce the coverage limits by reading those sections. Proposed executable coverage is [02-expanded-twins.sql](codex-r2-probes/02-expanded-twins.sql): 140 synthetic pairs, independently generated target and named chains, lengths 1/2/4/8/16/32/65, draft previews including wholly unsent target chains, and actual due-date comparisons. It detaches **both** chains, checks unchanged cases with an unchanged named side, and checks a necessary condition for any strict improvement. Predicted: T1–T4 pass. [01-battery-long-chain-and-roles.sql](codex-r2-probes/01-battery-long-chain-and-roles.sql), section D, complements that synthetic reader test with helper-created replacements and a genuine draft correction.

This is nonblocking: the limited generator is not evidence that the implementation is wrong, and the frozen battery already pins the principal r1 defects. Prefer retaining this broader coverage in the maintained tests after the author runs it.

## Notes

### N1 — executed: frozen identities, invariant, and review boundary

Checked both frozen files immediately after reading the brief, before inspecting either file:

- `patch-36-frozen-r2.sql`: `9dc9bd16ac49a40485f09d87fe2b0c43`.
- `battery-36-frozen-r2.sql`: `15069231a659f350657eac34058be806`.

Executed `python3 tests/v5.4.2-36/build-invariant.py --check`: exit 0. The working patch compared byte-for-byte equal to frozen r2. Independent extraction found the carried invariant has 442 lines in both versions and exactly one changed line: the bill-day fingerprint, from `587840403db9e0c8a697574263a7bc40` to `f32f8786c4505ba3fc9c611047b9bc4a`. The latter equals the MD5 of the frozen replacement's source body. This verifies source consistency, not a database invariant run; probe 01 includes the frozen battery's invariant calls.

Both dry-run replacement function definitions are byte-identical between frozen r1 and r2. I read the three r1 reviews, the r2 diff, frozen r2 battery, chain generator, invariant builder, and targeted schema definitions. I did not read `opus-r2.md` or `fable-r2.md`.

### N2 — predicted: question 1 needs a named-side qualification

It is **not** literally true that every target with no original, or with an original that went out, keeps its -35 answer. Fixing the named side intentionally changes some such targets. C8 already demonstrates this with an ordinary target.

Reproduction: probe 01, section E (the C8 shape with both live -35 readers copied into `pg_temp`). Relative to UTC today T:

1. An unsent original is dated T−2; its copy is dated and sent T−10.
2. An unrelated ordinary bill is dated and sent T−6, printed due T+9.
3. The standing request names the copy, requested and proved T−4.

Predicted: the ordinary bill's -35 helper result is NULL and its effective due date T+9; r2 returns T−6 and T+19. This is the intended named-side repair, not an additional regression or a reversal of C10.

The appropriate unchanged condition is: the target has no ancestor or its original went out, **and the named side's effective issue day is unchanged**. Probe 02 T3 checks a sufficient version of that condition. When the target original went out, `fi` selects that original and `d.first = d.root`; the extra first-day branch adds nothing. Any change then comes from the named side. When the target is its own unsent original, its preview still uses its own date capped at now's UTC day.

### N3 — predicted: ordinary-twin ordering extends to due dates and longer chains

Locations: frozen patch lines 124–175; `sql/tu.sql:63772` (`invoice_due_date_as_of`, last definition).

No contrary branch was found. Replacing leading unsent ancestry with the first sent bill leaves the first/own dates and timestamps unchanged. The retained original date can supply an earlier qualifying day; on the named side it can lower the membership threshold. Those additions do not remove a day supplied by the ordinary twin. The same reasoning applies to a wholly unsent target preview, with the previewed bill treated as the first issuance at now(). It does not depend on there being only three bills.

For the same surviving target, request/event history, and law rows, an earlier non-NULL helper day cannot make the end-event test less favorable. The due reader continues to use that target's own `invoice_date`, printed due date, and request date, and accumulates the greatest qualifying due date. Thus day ordering also preserves due-date ordering when both reads return successfully. This is not a claim that missing law becomes harmless: newly reached bills still require the law lookup.

Reproduction: probe 02 T1/T2, and probe 01 D1/D2. Predicted in D: the fifth link and its draft sixth-link correction both count from T−6 despite an end recorded T−3; their effective due dates are T+24 and T+25 respectively. Probe 02 includes 64-edge chains and a separate caught cycle check. These remain predictions, not measured results.

### N4 — predicted: the retained original date is the additional benefit mechanism, on either side

The header's C11 example correctly describes a surviving original-date benefit. There is also a named-side manifestation: an earlier date on the named chain's unsent original can lower the threshold and admit another bill. That is the same retained-date mechanism, not a second source of preference. The header explicitly says the substitution applies on both sides; its example should not be read as an exhaustive list of beneficiary shapes.

Reproduction: probe 01 C11; probe 02 T4 checks that every observed strict benefit over the two-sided ordinary twin has an omitted original date that lowers an effective issue day on at least one side. Predicted: pass. If neither side's omitted original date lowers that effective day, the substitution reduces to the ordinary-twin calculation.

### N5 — predicted: no partial first-bill visibility for a valid same-tenant chain

The last `invoice_lineage_root` definition is at `sql/tu.sql:20679`. The composite replacement FK introduced just above it binds every ancestor to the invoice's tenant. The invoice and line-item policies are tenant-wide, using the current active user's tenant or platform-admin status; they do not filter voids, drafts, customers, or older ancestors separately. The new recursive queries are invoker-rights reads of that same invoices relation. Consequently an authorized same-tenant caller should traverse the same ancestors as the owner. A different tenant should receive no helper day, and the due-date reader should refuse the invisible target with P0002.

Reproduction: probe 01 section D compares owner results with `tally_app` and `tally_core`, using the tenant's operator and then another tenant's operator. It covers both recursive sides and a draft target. Probe 02 prints the live replacement FK and relevant policies for reconciliation. Predicted: same-tenant results match; other-tenant reads are hidden/refused. Corrupt cross-tenant histories created with FK enforcement bypassed are not evidence about valid chains.

All functions called after a role switch receive explicit `GRANT EXECUTE` first. No default function grant is assumed.

### N6 — predicted: guard behavior and documentation remain consistent

Reproduction: probe 01 A/B for actual guard and void workflows; [03-guard-null-role-matrix.sql](codex-r2-probes/03-guard-null-role-matrix.sql) for isolated old/new trigger comparisons under forced generic plans, including NULL labels and IDs, same/different run IDs, and the application/core/special roles.

The nested IF preserves the dry-run rejection predicates while avoiding the irrelevant run-table statement when the outer condition is false or NULL. This does not mean the complete old and new error sets are identical: removing the incidental permission failure is the fix. Probe 03 retains the actual `billing_runs` relation and its RLS, but grants access to temporary harness tables; it does not assert those roles can make arbitrary writes to the production tables.

The r2 header now acknowledges NULL labels and qualifies the automatic-plan timing by the generic plan's estimated cost. Its first-sent-chain description, the function's inline comments, and its COMMENT agree at the level stated. “First” is earliest along the ancestor path, not a minimum timestamp over arbitrary malformed histories; the inline comment explicitly bounds the search to the bill asked about or named. The unqualified unchanged-target statement in the brief needs N2's qualification, but the patch header itself describes the named-side change.

## Execution and probe handling

Executed only source reads/comparisons, MD5 checks, the source-only invariant builder check, and static checks of probe transaction endings and role switches. No Docker, psql, database commands, CI, batteries, or races were executed. The probes have not been database-parsed or run.

Run each probe independently as the owner/superuser on a **fresh clone of `tally` with frozen r2 applied**, with TEMP revoked from PUBLIC, tally_app and tally_core as the brief requires. Each file ends in `ROLLBACK`; caught errors emit NOTICE containing SQLSTATE and message. Probe 01 embeds the frozen battery with logging and LOCAL-role adaptations, then adds D/E. Probe 02 embeds its fixtures and deliberately bypasses workflow triggers for synthetic reader histories. Probe 03 adapts the r1 isolated guard harness and fixes its missing temporary-function grants.

Only this review and files in `codex-r2-probes/` were written by this review.

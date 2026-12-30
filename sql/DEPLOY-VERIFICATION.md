# Deploy verification — tu.sql

**Current: v5.2.1 + v5.4.0-00 through v5.4.0-06 + v5.4.1-01 + v5.4.1-02 + v5.4.2-01 through v5.4.2-31 + v5.4.2-33 through v5.4.2-36, verified 2026-12-29.** After v5.4.2-31 (mirrored after -36): **190 tables** / **9 views** / **4 matviews** / **147 policies** / **146 FORCE-RLS** / **693 FKs** / **802 CHECKs** / **39 EXCLUDE** / **724 triggers** / **772 functions** / **927 indexes**; 254 Texas counties, each with one time_zone fact. tu.sql **66,673 lines**, md5 `afcfaf790af1d83d34dca22adbbd44c7` (the container init file matches by hash).

**Previous: v5.2.1 + v5.4.0-00 through v5.4.0-06 + v5.4.1-01 + v5.4.1-02 + v5.4.2-01 through v5.4.2-30 + v5.4.2-33 through v5.4.2-36, verified 2026-12-29.** After v5.4.2-36: **190 tables** / **9 views** / **4 matviews** / **147 policies** / **146 FORCE-RLS** / **691 FKs** / **806 CHECKs** / **39 EXCLUDE** / **725 triggers** / **769 functions** / **930 indexes**; 254 Texas counties, each with one time_zone fact. tu.sql **66,121 lines**, md5 `1a58cc077c280b00c96cd1ef8432fa6b` (the container init file matches by hash).

## v5.4.2-31 — franchise fees, keyed to the city as a place (mirror approved by Ryan 2026-12-29: "yes, add the franchise fee patch to the main schema")
`sql/v5.4.2-31-franchise-fees.sql` (613 lines, md5 `99fd4dc8db9b640f879bfd2feba7fdb9`, byte-identical to the frozen r4), mirrored into tu.sql after -36 (66,121 → **66,673**: a pure append of a 4-line banner, the 544-line body and a 4-line end banner; 552 insertions, 0 deletions). The header and BEGIN / COMMIT are omitted, as with every mirror. The body is byte-identical to the patch's lines 69–612. What it asks of the core is AC-71.

**What changes:**
- **`franchise_fee_tariffs`** (new, on the rule-terms template) replaces `franchise_fee_rules` (empty, keyed on a typed city name; dropped with its lookup): one row per utility, city, customer type, service and dates; a percent of gas sales or of all billed lines, or a stated none.
- `check_place_franchise_coverage()`: a city is not closed from under a fee row (at commit). `franchise_fee_as_of()`: the row in force as known at an instant. `franchise_fee_setup_gaps()`: what would stop a bill.
- `validate_snapshot_reference()`: a snapshot may cite a fee row or a tax levy, in force on a day of the bill or on its rate date; a correction's days end with its period; a bill not found is refused for every table.

**Review** (`tests/v5.4.2-31/review/`), three rounds; Opus, Fable and Codex ready on r2 and r3. r4 is one header comment and five checks: the database it builds is r3's, so it was not sent back.

**Known, left as they are:** a credit memo, a copy or a bill dated long after its period may cite a fee begun by its invoice date (L5; the audit record, never the charge). The bill line's link to its fee and the liability to each city are the money stream's (CI-044 PARTIAL).

**Method.**
1. Before the mirror, on r4: battery-31 151, breaks 113 of 113, races 3, preconditions 2 (r3), `ci.sh` 80 of 80 on the tu.sql with -36.
2. `pg_dump --schema-only` (with and without privileges) and `tests/v5.4.2-14/parity/catalog-identity.sql` taken of a clone of `tally` with the frozen patch strictly applied.
3. Mirror. -31 taken out of `PENDING` in `tests/ci.sh` (now empty). No other stream's database was in use and no run held the lock.
4. **`tests/ci.sh --build` on the new tu.sql: every step passes (78:** two fewer, -31's two strict-apply steps as a pending patch; its preconditions step now skips itself). No ERROR during init.
5. **Schema parity, full identity:** the build's dumps equal step 2's, with and without privileges (0 differing lines; pg_dump's random `\restrict` token excluded). Catalog identity: 15,221 lines, md5 `62fc21be4e1aab05dcb92b49d39043b4`, equal to step 2's.
6. Counts by catalog query, against -36: tables the same (one replaced), +2 FKs, −4 CHECKs, −1 trigger, +3 functions, −3 indexes. TEMP is false for `tally_app`, `tally_core`, `tally_seal`, `tally_close`, `tally_dispute` and `tally_void`.

**Before applying, on a database that holds data** (the build has none): it refuses while `franchise_fee_rules` holds a row; each needs its city, base and customer types decided, not guessed.

## v5.4.2-36 — cancelling a bill under any query plan; a copy of a bill that never went out: its delay and its late fee (mirror approved by Ryan 2026-12-29: "add the patch to the main schema as it is")
`sql/v5.4.2-36-void-under-any-plan.sql` (873 lines, md5 `5293daaf7ced168bcbf492fcea12c42d`, byte-identical to the frozen r7), mirrored into tu.sql (65,384 → **66,121**: a pure append of a 4-line banner and the 733-line body; 737 insertions, 0 deletions). The header and BEGIN / COMMIT are omitted, as with every mirror. The body is byte-identical to the patch's lines 140–872. What it asks of the core is AC-70.

**What changes** (no table, column or trigger):
- **A void is no longer refused** with "permission denied for table billing_runs": `enforce_dry_run_no_ledger()` and `enforce_dry_run_no_read_locks()` read the run only for a row that names one.
- **The date on a bill that was never sent never counts:** new `invoice_lineage_first_issued()` finds the first bill of a family that went out, at any depth; read by `due_date_delay_bill_day()`, `enforce_collections_decision_rule()` and `enforce_late_fee_rules_cited()`.
- `assert_lateness_guard_invariants()` refilled.

**Review** (`tests/v5.4.2-36/review/`), six rounds; Opus, Fable and Codex ready on r6. r7 is words and three checks: no function differs from r6, so it was not sent back.

**Known, left for a later patch:** the application can re-point a held original after its copy went out, which moves the copy's day, and a bill sent 65 levels below its original stops its state's due-date law row from being closed (both also in -35); cost grows with a family's size (10,000 copies: 8.9 s to accept a proof).

**Method.**
1. Before the mirror, on r7: battery-36 67 (also under generic plans), breaks 58 of 58, `ci.sh` 82 of 82. On r6, whose functions are the same: battery-35 317, random families 45,183 bills equal.
2. `pg_dump --schema-only` (with and without privileges) and `tests/v5.4.2-14/parity/catalog-identity.sql` taken of a clone of `tally` with the frozen patch strictly applied.
3. Mirror. -36 taken out of `PENDING` in `tests/ci.sh` (-31, rates, stays). No other stream's database was in use and no run held the lock.
4. **`tests/ci.sh --build` on the new tu.sql: every step passes (80:** two fewer than before, -36's two strict-apply steps as a pending patch), with -31 applied over the build. No ERROR during init.
5. **Schema parity, full identity:** dumps of a build equal step 2's, with and without privileges (0 differing lines; pg_dump's random `\restrict` token excluded). Catalog identity: 15,238 lines, md5 `c62b32877bcf33fe245cf74d44e625a0`, equal to step 2's. This was read on a **second build of the same file**, in a container of its own (init file equal to tu.sql by md5, no ERROR): the rates stream's queued `ci.sh --build` replaced `tally-pg` with a build of its clone, still at -35, seconds after step 4 ended.
6. Counts by catalog query, against -35: +1 function, nothing else. TEMP is false for `tally_app`, `tally_core`, `tally_seal`, `tally_close`, `tally_dispute` and `tally_void`.

**Before applying, on a database that holds data** (the build has none): it applies after -35. A history load writes `first_issued_at` on every bill that went out, cancelled ones too (AC-70).

## v5.4.2-35 — what lateness costs (collections rules, wave 7, first of two): law and tariff rows for due dates, late fees and payment plans; the utility's calendar; the 60-and-over due-date delay and the one reader of the date that counts; late fees and payment plans cite the rules they rest on (mirror approved by Ryan 2026-12-24: "I approve adding round 6 to the main schema file")
`sql/v5.4.2-35-lateness.sql` (3,776 lines, md5 `80ba7692b57c2f000c9c72c495199bba`, byte-identical to the frozen r6), mirrored into tu.sql (61,734 → **65,384**: a pure append of a 4-line banner and the 3,646-line body; 3,650 insertions, 0 deletions). The header, the psql re-run gate (`\gset` / `\if`) and BEGIN / COMMIT are omitted, as with every mirror. The body is byte-identical to the patch's lines 129–3774. The header's requirements and limits L1–L11 are read in the patch; what they ask of the core is AC-70; the design is `application/collections-rules-build-2026-12-23/v5.4.2-35-design.md`.

**What changes** (the patch header lists each item):
- **Rules:** a law table and a tariff table each for when a bill is due (`payment_due_*`), what a late payment costs (`late_fee_*`) and what breaks a payment plan (`payment_plan_*`), by customer class (`collections_customer_classes`); a tariff looser than binding law refused; 17 Texas gas law rows.
- **The calendar:** `utility_calendar_weeks`, `utility_calendar_days`, add-only, read by `utility_day_open()` and `utility_next_business_day()`.
- **The senior's delay** (Tex. Util. Code ch. 182): `due_date_delay_requests`, `due_date_delay_events`, and `invoice_due_date_as_of()`, the date that counts. The printed date is never rewritten.
- **Citations:** an eligible late-fee decision cites one law and one tariff row for each service on its bill, checked at commit (`collections_decision_rules`); `payment_plan_terms` cites its plan law and tariff, required at activation.
- `assert_lateness_guard_invariants()` pins what -35 relies on; -26's and -33's lists are refilled; -34's version-guard COMMENT is reissued.

**Review** (`tests/v5.4.2-35/review/`), six rounds (plans `v5.4.2-35-r2-plan.md` to `-r6-plan.md`). Rounds 1 and 2: all three not yet; rounds 3 and 5: Opus and Fable ready, Codex not yet; rounds 4 and 6: all three ready. Codex reviews source; the author ran its probes of every round (`codex-rN-probes/out/`).

**Known gap, for the next money patch** (Fable r6 S1, Opus r6 N2; Ryan 2026-12-24): a copy of a bill that was dated ahead and cancelled before it went out can lose a senior's delay when the delay ends between the copy's sending and that printed date. DECISION-LOG 2026-12-24.

**Method.**
1. Strict apply twice on a clone of `tally`, TEMP revoked: clean (the second skips: "already applied").
2. **battery-35: 317 PASS**, rolled back. **races/lateness-35.sh: 15 legs PASS.** **terms-35.py: 0 failures.** **mutations-35.py: 215 of 215**, each caught at its named check (213 in one run on r6's code; two whose label or target was corrected, rerun alone). The ported batteries -21, -26 and -33 and races -26 and -33 pass with -35.
3. `ci.sh` before the mirror: 64 of 64 on r6.
4. Before the mirror, `pg_dump --schema-only` (with and without privileges) and `tests/v5.4.2-14/parity/catalog-identity.sql` taken of a clone of `tally` with the frozen patch applied.
5. Mirror. -35 taken out of `PENDING` in `tests/ci.sh` (now empty). No other stream's database was in use, and no `ci.sh` run held the lock.
6. Image rebuilt on a fresh container (`tests/ci.sh --build`): no ERROR in the container log before "init process complete", and the init file equals tu.sql by md5 (`d54644b1c4a3c12fdf7db259e4b9be28`).
7. **Schema parity, full identity:** the build's `pg_dump --schema-only` equals step 4's, with and without privileges (0 differing lines; pg_dump's random `\restrict` token excluded). Catalog identity on the build: 15,236 lines, md5 `62f757930d7baebda8b63dbe3411a907`, equal to step 4's.
8. **On the build: every `ci.sh` step passes (62:** two fewer than before, -35's two strict-apply steps as a pending patch). TEMP is false for `tally_app`, `tally_core`, `tally_seal`, `tally_close`, `tally_dispute` and `tally_void`.
9. Counts by catalog query, against -34: +12 tables, +8 policies, +8 FORCE-RLS, +40 FKs, +41 CHECKs, +6 EXCLUDE (one rule in force at a time), +47 triggers, +27 functions, +40 indexes.

**Before applying, on a database that holds data** (the build has none): it applies after -34. Every payment plan activated later cites its rules, so enter a utility's plan and late-fee tariffs, and its calendar week, before its go-live; a bill's true first sending time belongs on the bill when history is loaded (L6, L10).

## v5.4.2-34 — one record of everything sent (notices, wave 5): an add-only record of every communication, bills included; versioned, supervisor-approved wording; acts cite what was sent; consent and format needs; the notice left at a disconnection a utility setting (Ryan 2026-12-21 "go ahead with notices, claim -34", "one record for everything sent, bills included", the notice left "option 2"; mirror approved by Ryan 2026-12-22 "approve the mirror of r6 as frozen")
`sql/v5.4.2-34-communications.sql` (2,803 lines, md5 `52ce7aba5d5b86ef868514f91d3c53fe`, byte-identical to the frozen r6), mirrored into tu.sql (59,137 → **61,734**: a pure append of a 4-line banner and the 2,593-line body; 2,597 insertions, 0 deletions). The header, the psql re-run gate (`\gset` / `\if`) and BEGIN / COMMIT are omitted, as with every mirror. The body is byte-identical to the patch's lines 209–2801. The header's lock order, residuals R1–R20 and notes are read in the patch; what they ask of the core is AC-66's second reason and the design (`application/notices-build-2026-12-21/v5.4.2-34-design.md`).

**What changes** (the patch header lists each item):
- **The record:** add-only `communications` (kind, channel, wording variant, language and format sent, content reference and SHA-256, recipient, address used, sent and recorded times; copies; loads before go-live) and `communication_events` (outcomes); a bill's sending fixed once and its delivery columns projected exactly from the record, behind a fence on `invoices`; existing sent bills backfilled once (`backfill_bill_sendings()`, owner only).
- **Wording:** `notice_templates`, `notice_template_versions` (numbered, bracketed, supervisor-approved, frozen; retirement never rewrites a past day) and `notice_template_variants`; approved `bill_messages` frozen.
- **Acts cite what was sent:** a reminder or shutoff-notice step cites its communication; a disconnection notice cites its decision, judged as of its mailing, and a decision begun before a mailing it could change is retried (`c_enforce_decision_after_notices` on `collections_decisions`; -26's `enforce_dunning_event` redefined); an executed disconnect cites the notice left and the final read, the notice left required unless the utility's setting is off (`settings.disconnect_notice_left_required`, changed only through `tenants.settings` after go-live); a protective enrollment's lapse cites its notice.
- **Customers:** `customer_delivery_consents` (add-only; grandfathered loads) and `customer_format_needs` (dated). `assert_communication_guard_invariants()` pins every object -34 relies on; -26's and -33's lists are refilled.

**Review** (`tests/v5.4.2-34/review/`), six rounds (plans `application/notices-build-2026-12-21/v5.4.2-34-r2-plan.md` to `-r6-plan.md`). Rounds 1–3: all three not yet; rounds 4, 5 and 6: Opus, Fable and Codex ready (r5 words and tests, r6 words only). Codex reviews source; the author ran its probes of every round (appended to `codex-rN.md`, outputs beside each probe).

**Method.**
1. Strict apply twice on a clone of `tally`, TEMP revoked: clean (the second skips: "already applied").
2. **battery-34: 273 PASS**, rolled back. **races/communications-34.sh: 36 PASS** (CM1–CM20). **mutations-34.py: 113 of 113**, each caught at its named check, in one full run on r6's code. The ported battery-13, battery-26, race -26 and battery-33 pass with -34.
3. `ci.sh` before the mirror: 60 of 60 on r6.
4. Before the mirror, `pg_dump --schema-only` (with and without privileges) and `tests/v5.4.2-14/parity/catalog-identity.sql` taken of a clone of `tally` with the patch applied.
5. Mirror. -34 taken out of `PENDING` in `tests/ci.sh` (now empty). No other stream's database was in use, and no `ci.sh` run held the lock.
6. Image rebuilt on a fresh container (`tests/ci.sh --build`): no ERROR in the container log before "init process complete", and the init file equals tu.sql by md5 (`7e25cd99302607b0b2181772eccc4b6e`).
7. **Schema parity, full identity:** the build's `pg_dump --schema-only` equals step 4's, with and without privileges (0 differing lines; pg_dump's random `\restrict` token excluded). Catalog identity on the build: 14,460 lines, md5 `c34bfb3bd615467d97aa05a0753a5212`, equal to step 4's.
8. **On the build: every `ci.sh` step passes (58:** two fewer than before, -34's two strict-apply steps as a pending patch). These include -34's races and the ported batteries. TEMP is false for `tally_app`, `tally_core`, `tally_seal`, `tally_close`, `tally_dispute` and `tally_void`.
9. Counts by catalog query, against -33: +7 tables (`communications`, `communication_events`, `notice_templates`, `notice_template_versions`, `notice_template_variants`, `customer_delivery_consents`, `customer_format_needs`), +7 policies, +7 FORCE-RLS, +31 FKs, +30 CHECKs, +1 EXCLUDE (versions of one template never overlap), +33 triggers, +29 functions, +24 indexes.

**Before applying, on a database that holds data** (the build has none): each sent bill gets one loaded sending, stated approximate (address not recorded), projected onto the bill; delivery history one sending cannot represent (attempts beyond one, a failure, a confirmation) is refused by name, and so is a sent bill with half an image pair or no `sent_at` (R20 names the two edges: void bills keep their columns; -05's gate can stop the patch on a legacy pending bill). It applies after -33. **History load order:** templates and their versions and variants approved, then communications as loads (no wording or decision checked), then steps citing them, all before go-live passes; setting history only with past dates.

**Dates:** the patch header's "r6, 2026-12-23" and the r6 review files' dates are UTC clock dates; the round and the mirror were on 2026-12-22 local time. The patch is left byte-identical to the frozen r6, so its header keeps that date.

**Carried to the next money patch:** reissue `COMMENT ON FUNCTION enforce_notice_template_version()` with the two retirement cases as separate sentences (Codex r6 S1; DECISION-LOG 2026-12-22).

## v5.4.2-33 — program enrollments: every move is an event the database checks; lifting a protection needs a supervisor and evidence; payment plans with terms and installments; breaches cite their cause; loads only before go-live (Ryan 2026-12-16 "go with your default, claim -33 and start the design"; mirror approved by Ryan 2026-12-20 "approve the mirror")
`sql/v5.4.2-33-program-enrollments.sql` (1,109 lines, md5 `967f8c029bc6b9dd77ffc28ed39f49b6`), mirrored into tu.sql (58,223 → **59,137**: a pure append of a blank line, a 4-line banner and the 909-line body; 914 insertions, 0 deletions). The header, the psql re-run gate (`\gset` / `\if`) and BEGIN / COMMIT are omitted, as with every mirror. The body is byte-identical to the patch's lines 199–1107. The header's lock order, residuals R1–R8 and notes are read in the patch; what they ask of the core is AC-69.

**The file mirrored is the frozen r6 (md5 `fe0d4a9edb5427868b13fb815775d6b1`) with one header comment corrected after the verdicts** (Opus r6 S1: a go-live typed wrong and corrected across 6 pm Central can also leave loading open). Every non-comment line is identical to the frozen r6 (`diff` of the two files with comment lines removed: none), as `PATCH-LESSONS` asks of a post-verdict comment edit; Ryan approved mirroring it without a seventh round (2026-12-20, DECISION-LOG).

**What changes** (the patch header lists each item; the design is `application/enrollments-build-2026-12-16/v5.4.2-33-design.md`):
- **Events:** add-only `customer_program_enrollment_events`; an enrollment is inserted `pending_application` and moves only by an event, whose id, recorder and from-status the database fills; the allowed moves; a move out of active dated today (a load may backdate); lifting a protection (cancel, completion, an event-type expiry, a shorter renewal) needs a supervisor and evidence; a renewal supersedes its predecessor in the same act; one active per type, in every mode.
- **Payment plans:** `payment_plan_terms` and `payment_plan_installments`, written only while pending; a plan activates only with a whole schedule; a breach names its cause: a missed installment fell due on or after the day the plan was recorded active and before the breach (Ryan 2026-12-19), new arrears and late payments cite evidence (Ryan 2026-12-17). A medical hold may name its installment agreement, set once.
- **Loads from the old system** only before go-live, never after live history; `tenant_load_window_closures` (one trigger on `tenants`) keeps them closed once a passed go-live is moved or cleared.
- **Frozen facts:** customer always, type once something hangs on it, dates once active. The reader `enrollments_past_end`. `assert_enrollment_guard_invariants()` pins every object -33 relies on.

**Review** (`tests/v5.4.2-33/review/`), six rounds (plans `application/enrollments-build-2026-12-16/v5.4.2-33-r2-plan.md` to `-r6-plan.md`). Round 6: Opus, Fable and Codex ready. Rounds 5 and 6 were short (round 6: comments, one test, AC-69). Codex reviews source; the author ran its probes of every round (appended to `codex-rN.md`, outputs beside each probe).

**Method.**
1. Strict apply twice on a clone of `tally`, TEMP revoked: clean (the second skips: "already applied").
2. **battery-33: 245 PASS**, rolled back, on the mirrored file. **races/enrollments-33.sh: 20 PASS** (ER1–ER8). **mutations-33.py: 129 of 129**, each caught at its named check, in one full run on r6's code. The ported batteries -19 (172), -25 (351) and -26 (424) pass with -33.
3. `ci.sh` before the mirror: 58 of 58 on r6.
4. Before the mirror, `pg_dump --schema-only` (with and without privileges) and `tests/v5.4.2-14/parity/catalog-identity.sql` taken of a clone of `tally` with the mirrored file applied.
5. Mirror. -33 taken out of `PENDING` in `tests/ci.sh` (now empty). No other stream's database was in use, and no `ci.sh` run held the lock.
6. Image rebuilt on a fresh container (`tests/ci.sh --build`): no ERROR in the container log before "init process complete", and the init file equals tu.sql by md5 (`0ef033ccec733dc6b8f4b9163093a093`).
7. **Schema parity, full identity:** the build's `pg_dump --schema-only` equals step 4's, with and without privileges (0 differing lines; pg_dump's random `\restrict` token excluded). Catalog identity on the build: 14,007 lines, md5 `220e8401b05514b62417c2d872384727`, equal to step 4's.
8. **On the build: every `ci.sh` step passes (56:** two fewer than before, -33's two strict-apply steps as a pending patch). These include -33's battery and races. TEMP is false for `tally_app`, `tally_core`, `tally_seal`, `tally_close`, `tally_dispute` and `tally_void`.
9. Counts by catalog query, against -26: +4 tables (`customer_program_enrollment_events`, `payment_plan_terms`, `payment_plan_installments`, `tenant_load_window_closures`), +4 policies, +4 FORCE-RLS, +10 FKs, +6 CHECKs, +1 EXCLUDE (one active per type, deferrable), +11 triggers, +8 functions, +6 indexes.

**Before applying, on a database that holds data** (the build has none): each existing enrollment gets one load event of its current status, with no recorder (an approximation); an active payment plan with no terms is listed by a NOTICE, not refused. Closures are backfilled from recorder rows whose change came after the old go-live had passed (an approximation). It applies after -26. **History load order:** program types, then customers, then enrollments (pending), their terms and installments, then their events as loads, all before go-live passes.

## v5.4.2-26 — collections decisions and field verification: every collections act cites a recorded decision; disconnect field visits with supervisor overrides (Ryan 2026-10-19 "go ahead with -26", 2026-12-01; mirror approved by Ryan 2026-12-16 "mirror it", with K-22 still open)
`sql/v5.4.2-26-collections-decisions.sql` (2,301 lines, md5 `3b880597c2e727a88d3ce572a21350ee`, the frozen r9), mirrored into tu.sql (56,306 → **58,223**: a pure append of a blank line, a 4-line banner and the 1,912-line body; 1,917 insertions, 0 deletions). The header, the psql re-run gate (`\gset` / `\if`) and BEGIN / COMMIT are omitted, as with every mirror. The body is byte-identical to the patch's lines 387–2298. The header's lock order and residuals R1–R10 are read in the patch; what they ask of the core is AC-61 to AC-68 (and AC-10's update).

**What changes** (the patch header lists each item; the design is `application/wave3-build-2026-10-18/v5.4.2-26-design.md`):
- **The decision record:** `collections_conditions` (the vocabulary) and add-only `collections_decisions`: one live decision per act and subject (Kyle's grain, CCK-7), its outcome, every active and unevaluable condition, its window, inputs, fingerprint and core version; a re-run on the same date and facts is refused.
- **Acts cite their decision:** `dunning_events`, `adhoc_charges` and `service_orders` gain `collections_decision_id`; a gated act needs an eligible, live decision for its act and subject whose window covers it; one act per decision. A late fee is a gated `late_fee` charge that reaches the account by one route, its ledger posting or one bill line (`enforce_late_fee_ledger` on `account_ledger`, `enforce_late_fee_line` on `invoice_line_items`).
- **Hardening:** `dunning_events` keyed to its bill and decision by composite keys; its stages filled by the database, which alone moves `invoices.dunning_stage`; `invoices.late_fee_assessed` and `late_fee_amount` dropped; `customers.do_not_disconnect` written only by the enrollment trigger.
- **Field verification:** add-only `service_order_field_visits` (captured and expected values, match, outcome, evidence, the execute decision) and `service_order_field_approvals` (a `tenant_admin` of the order's utility); a disconnect order is completed only by an executed visit.

**Review** (`tests/v5.4.2-26/review/`), nine rounds (plans `application/wave3-build-2026-10-18/v5.4.2-26-r2-plan.md` to `-r9-plan.md`). Round 8: Opus, Fable and Codex ready. Round 9 changed comments, the guard's COMMENT and its pinned body md5 only (no executable line; Opus and Codex confirmed). No function body changed after r7. Codex reviews source; the author ran its probes of every round (`codex-rN-probes/*.author-run.txt`).

**Method.**
1. Strict apply twice on a clone of `tally` (after -25 and -30), TEMP revoked: clean (the second skips: "already applied").
2. **battery-26: 424 PASS**, rolled back. **races/collections-26.sh: 35 PASS** (CR1–CR19), self-test 28. **mutations-26.py: 222 of 222**, each caught at its named check, in one full run on r9 (on r8's identical code, M179 and M208 were first reported missed on a lock-wait timing check under host load and caught when rerun alone). migration-26.py (P0–P7b): 0 failures. battery-21 (143) and battery-22 (170), which bill and post a gated late fee, pass with -26.
3. `ci.sh` before the mirror: 56 of 56 on r9 (load average about 4). Three earlier runs under load averages of 9–12 failed only race steps, each on the "session B was never seen waiting on a lock" timing check with the right outcome, a different check each time; each failing suite passed rerun alone.
4. Before the mirror, `pg_dump --schema-only` (with and without privileges) and `tests/v5.4.2-14/parity/catalog-identity.sql` taken of a clone of `tally` with frozen r9 applied.
5. Mirror. -26 taken out of `PENDING` in `tests/ci.sh` (now empty). No other stream's database was in use, and no `ci.sh` run held the lock.
6. Image rebuilt on a fresh container (`tests/ci.sh --build`): no ERROR in the container log before "init process complete", and the init file equals tu.sql by md5 (`e359074c0d85f9ebab715679ba7ad8c6`).
7. **Schema parity, full identity:** the build's `pg_dump --schema-only` equals step 4's, with and without privileges (0 differing lines; pg_dump's random `\restrict` token excluded). Catalog identity on the build: 13,855 lines, md5 `12fe1c766f218bfcaa6b063db50c9221`, equal to step 4's.
8. **On the build: every `ci.sh` step passes (53:** three fewer than before: -26's two strict-apply steps as a pending patch, and its migration test, which runs only on a base without -26). These include -26's battery and races. TEMP is false for `tally_app`, `tally_core`, `tally_seal`, `tally_close`, `tally_dispute` and `tally_void`.
9. Counts by catalog query, against -25: +4 tables (`collections_conditions`, `collections_decisions`, `service_order_field_visits`, `service_order_field_approvals`), +3 policies, +3 FORCE-RLS, +17 FKs, +10 CHECKs, +22 triggers, +24 functions, +23 indexes.

**Before applying, on a database that holds data** (the build has none): the patch refuses while any dunning event exists, any bill is past stage `current` or records a late fee, any late-fee or penalty charge or bill line exists, any disconnect order exists, or any customer's `do_not_disconnect` disagrees with their enrollments, naming the row. It needs -25, a superuser, and READ COMMITTED. **History load order:** program types, then customers (`do_not_disconnect` false), then enrollments; an approval loads only under an active `tenant_admin` of its utility; a `late_fee` ledger row or a row restoring one loads only after its gated, standing charge, at the same amount; ledger history loads oldest first, each entry before any row naming it or beneath it (AC-64, AC-68).

## v5.4.2-25 — disputes: the dispute rule family (law, the utility's own policy, the platform default) and the dispute record (Ryan 2026-10-18, 2026-11-22, 2026-11-26; mirror approved by Ryan 2026-11-27 "go ahead, mirror -25")
`sql/v5.4.2-25-disputes.sql` (4,553 lines, md5 `9dae050be1a905d5263d9293d8c83976`, the frozen r9), mirrored into tu.sql (51,955 → **56,306**: a pure append of a blank line, a 4-line banner and the 4,346-line body; 4,351 insertions, 0 deletions). The header, the psql re-run gate (`\gset` / `\if`) and BEGIN / COMMIT are omitted, as with every mirror. The body is byte-identical to the patch's lines 205–4550. The header's lock rule and residuals R1–R10 are read in the patch; what they ask of the core is AC-54 to AC-60 (and AC-46's update).

**What changes** (the patch header lists each item; the design is `application/wave3-build-2026-10-18/v5.4.2-25-design.md`):
- **The rule family:** vocabularies (`dispute_customer_classes`, `dispute_subjects`, `dispute_blocks`, `dispute_duties`); `dispute_rules` (law, seeded: Texas gas investor-owned and cooperative, protected under 7.45(6)(D) and unprotected; city-owned, a delegation per class); `dispute_tariffs` (the utility's own policy, never looser than the law in force when written: compared section by section); `dispute_platform_defaults` (Ryan 2026-11-22: a city-owned system with no policy of its own; seeded for Texas gas from 2026-11-22).
- **The record:** `disputes` (born open, its status moved by the database from its resolution or withdrawal event), add-only `dispute_amounts` and `dispute_amount_lines`, `dispute_determinations` (the core's reading, checked against the law, the policy, the two combined where the policy is looser in part, the platform default, or "no terms"), `dispute_events`. Readers `dispute_shelter_as_of` and `dispute_line_shelter_as_of`. Role `tally_dispute` owns the status move.
- **Two meaning changes on rows empty everywhere:** `pending_dispute` stops protecting an account and takes no new enrollment; `meter_readings`' six `dispute_*` columns go, and a reading is `disputed` only while an open dispute names it.

**Review** (`tests/v5.4.2-25/review/`), nine rounds (plans `application/wave3-build-2026-10-18/v5.4.2-25-r2-plan.md` to `-r9-plan.md`). Round 9: Opus, Fable and Codex ready, nothing to fix. Rounds 8 and 9 changed comments, one test's expected value and the header's residual R10 only (no function body). Codex reviews source; the author ran its probes of every round (`codex-rN-probes/*.author-run.txt`).

**Method.**
1. Strict apply twice on a clone of `tally` (after -24), TEMP revoked: clean (the second skips: "already applied").
2. **battery-25: 351 PASS**, rolled back. **races/disputes-25.sh: 30 PASS** (DR1–DR17). **mutations-25.py: 199 of 199**, each caught at its named check, in one full run on r9. terms-25.py and migration-25.py (P0–P4) pass in `ci.sh`.
3. `ci.sh` before the mirror: 59 of 59 on r9, with -26 pending after -25.
4. Before the mirror, `pg_dump --schema-only` (with and without privileges) and `tests/v5.4.2-14/parity/catalog-identity.sql` taken of a clone with frozen r9 applied.
5. Mirror. -25 taken out of `PENDING` in `tests/ci.sh`. No other stream's database was in use, and no `ci.sh` run held the lock.
6. Image rebuilt on a fresh container (`tests/ci.sh --build`): no errors during init (every ERROR in the container log follows "init process complete": the tests' expected refusals), and the init file equals tu.sql by md5 (`ac1901a75c6af1159a5b084738233c3c`).
7. **Schema parity, full identity:** the build's `pg_dump --schema-only` equals step 4's, with and without privileges (0 differing lines; pg_dump's random `\restrict` token excluded). Catalog identity on the build: 13,524 lines, md5 `fe30daf0ee869c1351d8318d3039dfbe`, equal to step 4's.
8. **On the build: every `ci.sh` step passes (56:** three fewer than before: -25's two strict-apply steps as a pending patch, and its migration test, which runs only on a base without -25). These include -25's battery, races and law format, and the pending -26 over it. TEMP is false for `tally_app`, `tally_core`, `tally_seal`, `tally_close` and `tally_dispute`.
9. Counts by catalog query, against -24: +12 tables (`disputes`, `dispute_amounts`, `dispute_amount_lines`, `dispute_determinations`, `dispute_events`, `dispute_rules`, `dispute_tariffs`, `dispute_platform_defaults`, `dispute_customer_classes`, `dispute_subjects`, `dispute_blocks`, `dispute_duties`), +6 policies, +6 FORCE-RLS, +33 FKs, +41 CHECKs, +3 EXCLUDE, +48 triggers, +32 functions, +43 indexes.

**Before applying, on a database that holds data** (the build has none): the patch refuses while any meter reading carries the old dispute notes or status `disputed`, or any customer is enrolled in `pending_dispute`, naming the row. It needs -23, a superuser, and READ COMMITTED.

## v5.4.2-24 — unmatched cash and agency pledges (Ryan 2026-10-16, 2026-11-07; mirror approved by Ryan 2026-11-24 "option 1, mirror -24 now", out of turn ahead of -25 and -26)
`sql/v5.4.2-24-unmatched-cash-and-pledges.sql` (2,118 lines, md5 `37630681b0dd63235ca3ab5c11b0b326`, the frozen r12 and r13), mirrored into tu.sql (49,958 → **51,955**: a pure append of a blank line, a 4-line banner and the 1,992-line body; 1,997 insertions, 0 deletions). The header, the psql re-run gate (`\gset` / `\if`) and BEGIN / COMMIT are omitted, as with every mirror. The body is byte-identical to the patch's lines 124–2115. The header's known limits L1–L6 are read in the patch; what they ask of the core is AC-48 to AC-53.

**What changes** (the patch header lists each item; the design is `application/wave2-build-2026-10-15/v5.4.2-24-design.md`):
- **`suspense_receipts`:** money the utility holds but cannot attribute to a customer. Add-only, its instrument evidence, the money date (the service-level clock) and the database's stamp; a provider transaction is held once across receipts and payments. **`suspense_receipt_candidates`:** evidence only.
- **Leaving suspense:** a payment naming the receipt (with a reason and the operator), or a disposition (returned to sender, bank returned, escheated, undo, misposting returned). On every date, what left never exceeds the receipt. A payment reversed as posted to the wrong customer gives back exactly its misposted share; what the bank took stays spent. A receipt's payment ends unambiguously (r11–r12) and is born pending or voided.
- **Agencies and pledges:** `assistance_agencies` and dated `assistance_agency_agreements`; `agency_pledges` (agreement and pay-by chosen by the database) ended once by `agency_pledge_events`; paid is derived. A refund of an agency's money names that agency (Ryan, 2026-11-07).
- **`payments`:** five nullable columns written once at insert, three CHECKs, two triggers. **`account_ledger`:** one AFTER INSERT trigger (a receipt's pending payment's posting entry is not undone). **`tenants`:** the suspense settings' CHECK. The `agency_pledge` program type takes no new enrollment.

**Review** (`tests/v5.4.2-24/review/`), thirteen rounds (plans `application/wave2-build-2026-10-15/v5.4.2-24-r2-plan.md` to `-r13-plan.md`). Round 12: Opus, Fable and Codex ready, no blocking item. Round 13 changed the battery and the mutation runner only (the patch is byte-identical to r12); Opus confirmed it. Codex reviews source; the author ran its probes of rounds 1–12 (`codex-rN-probes/*.author-run.txt`; r11's probe 08 also as an author variant, its helpers not executable by `tally_void`).

**Method.**
1. Strict apply twice on a clone of `tally` (after -30), TEMP revoked: clean (the second skips: "already applied").
2. **battery-24: 355 PASS**, rolled back. **races/suspense-24.sh: 29 PASS** (SU1–SU15b). **mutations-24.py: 169 of 169**, each caught at its named check, in one full run. After the freeze the deposit checks' labels became DP1–DP8 (Opus r13 N1: D1–D4b also name the closed-period checks); the battery (355) and the eight mutations naming them were re-run (8 of 8).
3. -23's own battery with -24 applied: **409 PASS** (the -24 port: an agency's payment names its agency), in `ci.sh`.
4. `ci.sh` before the mirror: 61 of 61 on r13, with -25 and -26 pending ahead of -24.
5. Before the mirror, `pg_dump --schema-only` (with and without privileges) and `tests/v5.4.2-14/parity/catalog-identity.sql` taken of a clone with frozen r13 applied.
6. Mirror. -24 taken out of `PENDING` in `tests/ci.sh`. No other stream's database was in use, and no `ci.sh` run held the lock.
7. Image rebuilt on a fresh container (`tests/ci.sh --build`): no errors during init, and the init file equals tu.sql by md5 (`982546c1057b6feaf78768e526a877eb`).
8. **Schema parity, full identity:** the build's `pg_dump --schema-only` equals step 5's, with and without privileges (0 differing lines; pg_dump's random `\restrict` token excluded). Catalog identity on the build: 12,782 lines, md5 `c3aeeb170262b34c9ef94d4c1809c821`, equal to step 5's.
9. **On the build: every `ci.sh` step passes (59:** two fewer than before, -24's own pending-patch applies). These include -24's battery, races and invariants, battery -23, and the pending -25 and -26 over it. TEMP is false for `tally_app`, `tally_core`, `tally_seal` and `tally_close`.
10. Counts by catalog query, against -30: +7 tables (`suspense_receipts`, `suspense_receipt_candidates`, `suspense_receipt_dispositions`, `assistance_agencies`, `assistance_agency_agreements`, `agency_pledges`, `agency_pledge_events`), +7 policies, +7 FORCE-RLS, +32 FKs, +34 CHECKs, +45 triggers, +34 functions, +29 indexes.

**Before applying, on a database that holds data** (the build has none): the patch refuses while any `agency_pledge` enrollment or any agency payment exists (an agency's payment must now name its agency). Every other change is a new table or a nullable column.

## v5.4.2-30 — tax rows keyed to places, and the taxability fixes (Kyle 2026-10-14, 2026-11-03, 2026-11-05; Ryan 2026-11-02; mirror approved by Ryan 2026-11-22 "mirror it once money's reviewers are done")
`sql/v5.4.2-30-tax-levies-and-taxability.sql` (991 lines, md5 `978f1cdf07ae36fb286b2a575a5eb7c5`, the frozen r6), mirrored into tu.sql (49,090 → **49,958**: a pure append; 868 insertions, 0 deletions, of which 857 are the body, byte-identical to the patch's lines 133–989). The header and BEGIN / COMMIT are omitted, as with every mirror; the header's known limits L1–L7 are read in the patch, and what L7 asks of the core is AC-47.

**What changes** (the patch header lists each item; the design is `application/rates-build-2026-11-05/tax-design.md`):
- **`tax_kinds` and `tax_levies`:** a utility's levy of a tax by a place (kind and code), dated, with its rate in percent; the Comptroller's published rate stays a reference fact, and `tax_levy_reference_gaps` reports where they differ. A place is never closed from under a levy (checked at commit).
- **Required answers on a rate item version:** taxable, is a tax, in the late-penalty base, customer types. No defaults. A tax is never in the late-penalty base.
- **Exemptions per service type;** `should_charge_tax` refuses a NULL service type. A state agency's documented basis is required and logged.
- **A premise's places as known at an instant** (`premise_places_as_of`, four arguments), with its state recorded on change (`service_location_state_history`). An ambiguous read refuses (21000). The three-argument form reads what is committed, as before.

**Review** (`tests/v5.4.2-30/review/`), five rounds (plans `application/rates-build-2026-11-05/v5.4.2-30-rN-plan.md`). Round 5: Opus, Fable and Codex ready, no blocking item. r6 is r5 with the header's L7 and one function comment reworded (Opus r5 S1; Opus confirmed it closed; Fable and Codex did not see r6). Schema dumps of r5 and r6 differ in that one comment and nothing else. Codex reviews source; the author ran its probes of rounds 1 and 3–5 (Codex did not run round 2: usage limit).

**Method.**
1. Strict apply twice on a clone of `tally` (after -27), TEMP revoked: clean.
2. On r6: **battery-30: 127 PASS**. On r5 (same code): **races/levy-30.sh R1–R8** and its selftest; **preconditions-30.sh 9 of 9**; **mutations-30.sh 78 of 78**, each at its named check (7 through the race test).
3. Order: -30, then money's pending -25, -26 and -24, strict-applied twice each on one clone; batteries -16, -23 and -24 to -30 pass there. -30 defines no function or trigger those define; -26 also alters `customers`.
4. `ci.sh` before the mirror: 63 of 63 on r6. Earlier that day, on r4, one run failed battery -22's R11d (1.34 s against 1 s). Timed four times each on `tally`, with -30, with -25/-26/-24 and with all four: about 0.3 s everywhere. The cause was not established; it has passed in every run since.
5. Before the mirror, `pg_dump --schema-only` (with and without privileges) and `tests/v5.4.2-14/parity/catalog-identity.sql` taken of a clone with frozen r6 applied.
6. Mirror. -30 taken out of `PENDING` in `tests/ci.sh`. The rebuild waited until money's round-10 reviewers had reported and dropped their databases, its suite run had ended, and nothing else used the container.
7. Image rebuilt on a fresh container (`tests/ci.sh --build`): no errors during init, and the init file equals tu.sql by md5 (`373668c99fe6b18496845ed59c5e1c65`).
8. **Schema parity, full identity:** the build's `pg_dump --schema-only` equals step 5's, with and without privileges (0 differing lines; pg_dump's random `\restrict` token excluded). Catalog identity on the build: 12,243 lines, md5 `55ee554895e762e9e1610da66d427c85`, equal to step 5's.
9. **On the build: every `ci.sh` step passes (61:** two fewer than before, -30's own pending-patch applies). These include the pending -25, -26 and -24 over it. TEMP is false for `tally_app`, `tally_core`, `tally_seal` and `tally_close`.
10. Counts by catalog query, against -27: +3 tables (`tax_kinds`, `tax_levies`, `service_location_state_history`), +2 policies, +2 FORCE-RLS, +9 FKs, +11 CHECKs, +1 EXCLUDE, +10 triggers, +10 functions, +7 indexes.

**Before applying, on a database that holds data** (the build has none): the patch refuses, with a count, over any rate item version (each needs its late-penalty answer decided), any exemption naming no service or an unknown one, any state agency with no basis, and any `sales_tax_rate` fact still a fraction. Every premise's state is backfilled at its `created_at`, or now if that is later.

## v5.4.2-27 — a credit applied to a bounced payment's shortfall, AC-44's netting recorded (Kyle 2026-10-30; Ryan 2026-11-02, 11-05; mirror approved by Ryan 2026-11-06 "waive Codex and mirror -27")
`sql/v5.4.2-27-shortfall-applications.sql` (1,619 lines, md5 `50e7b43da4def4e69883120b5b558333`, the frozen r5), mirrored into tu.sql (47,634 → **49,090**: a pure append of a blank line, a 4-line banner and the 1,450-line body; 1,456 insertions, 0 deletions). The header, the psql re-run gate (`\gset` / `\if`) and BEGIN / COMMIT are omitted, as with every mirror. The body is byte-identical to the patch's lines 168–1617.

**What changes** (the patch header lists each item, with residuals R1–R5; the design is `application/wave2-build-2026-10-15/v5.4.2-27-design.md`):
- **`shortfall_applications`:** a payment's or a credit's money applied to what a bounced or reversed payment of the same customer left owed. Add-only, with a negative `undo` row to take one back. Every key carries the tenant and customer. RLS is forced, and the table is frozen by the close.
- **The caps:** a source gives only what it has (-23's caps, with new purposes). A bounced payment and its credits never hold money (`check_shortfall_repaid`). A refund that comes back after its shortfall was repaid waits until the repayment is undone (Ryan 2026-11-05). An undo is dated no later than today (UTC+14), or than the repayment it undoes where that is later.
- **The carry:** an undo onto a credit since escheated is carried into a new credit (`shortfall_reissue`, Ryan 2026-11-05), born active and checked at commit. The database records, as each undo is written, whether its credit was already escheated (`gave_to_escheated`).
- **Readers:** `payment_position_as_of` gains a last column, `repaid`. Six -23 readers and three line walks re-issued with the new terms.

**Review** (`tests/v5.4.2-27/review/`), five rounds; each round's merged list is `application/wave2-build-2026-10-15/v5.4.2-27-rN-plan.md`. Round 4: Opus, Fable and Codex ready. Round 5, a narrow round Ryan asked for before the mirror (a corrected comment, one error code, tests): Opus and Fable ready, Codex waived by Ryan while rate-limited. Every Codex probe of rounds 2–4 was run by the author (`codex-rN-probes/*.author-run.txt`).

**Method.**
1. Strict apply twice on a clone of `tally` (after -29), TEMP revoked: clean (the second skips: "already applied").
2. **battery-27: 146 PASS**, rolled back. **races/shortfall-27.sh: 21 PASS** (SR1–SR11).
3. **mutations-27.py: 74 of 74**, each caught at its named check.
4. -23's own tests with -27 applied: **battery-23 409** (with -30 applied after -27, as the rates stream's port of it requires), **races/cash-23.sh 51**.
5. Before the mirror, `pg_dump --schema-only` (with and without privileges) and `tests/v5.4.2-14/parity/catalog-identity.sql` taken of that clone with the patch applied.
6. Mirror. -27 taken out of `PENDING` in `tests/ci.sh`. None of -25, -26 or -30 (still pending, applied over the build) redefines a function -27 re-issues.
7. Image rebuilt on a fresh container (`tests/ci.sh --build`): no errors during init, and the init file equals tu.sql by md5 (`26ea77de6d842fcca59b8c85a018d6f7`).
8. **Schema parity, full identity:** the build's `pg_dump --schema-only` equals step 5's, with and without privileges (0 differing lines; pg_dump's random `\restrict` token excluded). Catalog identity on the build: 12,079 lines, md5 `0712fe20324ad907064003b31caa929b`, equal to step 5's.
9. **On the build: every `ci.sh` step passes (56).** These include -27's battery and races and the pending -25, -26 and -30 over it. TEMP is false for `tally_app`, `tally_core`, `tally_seal` and `tally_close`.
10. Counts by catalog query, against -29: +1 table (`shortfall_applications`), +1 policy, +1 FORCE-RLS, +7 FKs, +8 CHECKs, +13 triggers, +10 functions, +8 indexes.

**Before applying, on a database that holds data** (the build has none): `customer_credits` gains a column and a CHECK and has its origin CHECK replaced, so a row whose `origin_type` is outside the new list fails the replacement. Nothing else reads existing rows.

**At deployment, run these; each must return 0** (an INSERT trigger does not inspect rows already present; on the build each returns 0):
```sql
-- no shortfall application yet exists where -27 is first applied
SELECT count(*) FROM public.shortfall_applications;
-- every shortfall_reissue credit names an undo that gave money to an escheated credit
SELECT count(*) FROM public.customer_credits c JOIN public.shortfall_applications s ON s.id = c.reissues_shortfall_application_id
 WHERE NOT s.gave_to_escheated;
```

## v5.4.2-29 — every Texas county and its time zone, loaded once as shared place data (Ryan 2026-11-04; mirror approved by Ryan 2026-11-05 "go ahead with the mirror")
`sql/v5.4.2-29-texas-counties.sql` (452 lines, md5 `a3030b836fce0eeb6609a2464a797362`, r3), mirrored into tu.sql (47,265 → **47,634**: a pure append of a blank line, a 4-line banner, a blank line, the 358-line body and the end banner; 369 insertions, 0 deletions). The header is omitted, as with every mirror; the patch has no BEGIN / COMMIT of its own. The body is byte-identical to the patch's lines 95–452. Data only: no object is created or changed.

**What it loads:** a `places` row for each of the 252 Texas counties -16 did not seed (kind county, the Census 2020 FIPS code and name, parent Texas, from 1900-01-01) and one `time_zone` fact each: Central (49 CFR 71.6(a), 71.7(e)). El Paso and Hudspeth, seeded by -16 in Mountain, are checked, not reloaded. Everything is judged as of 1900-01-01: a county (or Texas) already in force that day must match or the whole load refuses, the counties in force that day are afterwards exactly the Census list, and re-applying is a no-op after later corrections, including Texas itself being succeeded. Known limits L1–L6 in the header (Culberson is Central by law; towns on the New Mexico line are a city-load question).

**Review** (`tests/v5.4.2-29/review/`), three rounds:
- **Round 1:** Opus and Fable ready (should-fix: re-applying refused after a county was corrected; a citation one section off). Codex did not run (usage limit).
- **Round 2:** Codex not yet: re-applying refused after Texas itself was closed and succeeded, because the state was still looked up as open today; three test gaps. The author ran its five probes; every prediction held.
- **Round 3:** all three ready, nothing blocking. Codex reviewed source; the author ran its six probes, all pass. Two test-only items folded after the freeze (P7's fingerprints checked; `ci.sh`'s marker counts counties in force on 1900-01-01); the patch is unchanged (`application/rates-build-2026-11-04/v5.4.2-29-r3-plan.md`).

**Method.**
1. On `tally` with -23 and -28: strict apply twice clean (252 loaded, then 0); battery-29 22 PASS; reapply-29.sh 12/12 (P10 and P10b fail on frozen r2); source-check-29.sh 5/5; mutations-29.sh 20/20, each at its named case and outcome; `ci.sh` 54/54.
2. Expected result recorded first: a clone of `tally` with frozen r3 applied (schema dumps with and without privileges, the catalog identity, and every places and place_facts row without ids or times).
3. Mirror; -29 out of `PENDING` in `tests/ci.sh` (the reapply step is gated on the marker and now skips).
4. Image rebuilt on a fresh container (`tests/ci.sh --build`): no errors during init, init file equals tu.sql by md5 (`8db7a0b53daf42edae56a7563f52f5c2`). **55 of 55 steps pass**.
5. **Parity, full identity:** `pg_dump --schema-only` of the build equals the expected clone's, with and without privileges (0 differing lines; `\restrict` tokens excluded). `tests/v5.4.2-14/parity/catalog-identity.sql`: 0 differing lines. Place data: 0 differing lines (512 rows; 254 Texas counties, 254 zone facts).
6. Re-applied twice over the build (on a clone): 0 loaded each time, place data unchanged. TEMP is false for `tally_app`, `tally_core`, `tally_seal`, `tally_void` and `tally_close`.

## v5.4.2-23 — cash: reversals, positions, payment application, credits from overpayment (Ryan 2026-10-16 "split it, go with the default"; mirror approved by Ryan 2026-11-04 "Yes, go ahead and mirror it")
`sql/v5.4.2-23-cash-reversals-positions-application.sql` (4,890 lines, md5 `5256aeceba4ae9f38f46f2a109a4518b`), mirrored into tu.sql (42,838 → **47,265**: a pure append of a blank line, a 4-line banner and the 4,422-line body; 4,427 insertions, 0 deletions). The header, the psql re-run gate (`\gset` / `\if`) and BEGIN / COMMIT are omitted, as with every mirror. The body is byte-identical to the patch's lines 467–4888. It applies over -28, which was mirrored first.

**What changes** (the patch header lists each item, with residuals R1–R24; the design is `application/wave2-build-2026-10-15/v5.4.2-23-design.md`):
- **Reversals (X; R-02, K-10):** a ledger row is a reversal if and only if it names an entry, of its own tenant and customer, with the opposite sign. Every entry's tree stays between 0 and minus the entry at every date and recorded instant, under one lock per tree. The void reverses what is left.
- **Add-only money (M; R-05):** the stored counters on payments, credits and invoices are gone, read instead as positions as of a recorded instant. Amounts are write-once from insert. A status moves forward only, naming the row behind it.
- **Payment application (A; R-06, K-05, D7-1):** applications are per bill line, add-only (a mistake is undone by a row naming it), capped at the source, the line and the family of a payment and its credits, and record how each was chosen. The order within a bill is a tariff row, regulated first.
- **Credits from overpayment (C):** an add-only approval per credit. One live overpayment credit per payment. A returned refund of an escheated credit is carried to a reissue (Ryan 2026-10-21), and a family can be over its payment without blocking that carry (Ryan 2026-11-04, option 1).

**Review** (`tests/v5.4.2-23/review/`), ten rounds; each round's merged list is `application/wave2-build-2026-10-15/v5.4.2-23-rN-plan.md`. Round 9: Opus and Fable ready. Codex was rate-limited, so r9 plus their two should-fixes (the invariant checks the order functions' grants; race CR28c) was frozen as r10 and reviewed by Codex alone: ready, no blocking items. All eight of Codex's probes were run by the author and matched their predictions (`codex-r10-probes/*.author-run.txt`). After the freeze, Codex's S1 (stale test counts in comments) was fixed in comment lines only. Checked: the patch less its comment lines equals frozen r10 (md5 `9529d1f0a416f12ab7f49199b1ec3742`).

**Method.**
1. Strict apply twice on a clone of `tally` as it stood after -28, TEMP revoked: clean (the second skips: "already applied").
2. **battery-23: 409 PASS** on that clone after VACUUM (36 s). **races/cash-23.sh: 51 PASS** (CR1–CR28c).
3. **mutations-23.py: 233**, each caught at its named check (the r9 full run and reruns, and the changed legs and every apply-stage one after r10's changes; `v5.4.2-23-r9-plan.md`).
4. Before the mirror, `pg_dump --schema-only` (with and without privileges) and `tests/v5.4.2-14/parity/catalog-identity.sql` taken of that clone with the patch applied.
5. Mirror.
6. Image rebuilt on a fresh container (`tests/ci.sh --build`): no errors during init, and the init file equals tu.sql by md5 (`891000175b491278ed95878fb181b6a2`).
7. **Schema parity, full identity:** the build's `pg_dump --schema-only` equals step 4's, with and without privileges (0 differing lines; pg_dump's random `\restrict` token excluded). Catalog identity on the build: 11,962 lines, md5 `d2455140a176d91207156a2621448bc2`, equal to step 4's.
8. **On the build:** every `ci.sh` step passes (48) except battery -15 case V23 (its fixture's due date, 2026-11-01, has passed; the money stream's test-only fix, next). The -23 battery, races and `assert_cash_guard_invariants` run on the build as CI steps. -23's two pending strict-apply steps are gone, because the build now carries it. TEMP is false for `tally_app`, `tally_core`, `tally_seal`, `tally_void` and `tally_close`.
9. `PENDING` in `tests/ci.sh` holds -25 and -26.
10. Counts: tables and partitioned tables, views, matviews, policies, FORCE-RLS tables, FK, CHECK and EXCLUDE constraints, non-internal triggers, functions and indexes in `public`, by catalog query. +3 tables over -28: `customer_credit_approvals`, `payment_allocation_rules`, `payment_allocation_tariffs`.


**Before applying, on a database that holds data** (the build has none):
- **Cash rows.** The patch refuses while any payment, customer credit or invoice application exists. The counters become derived positions and applications move to bill lines, so each row has to be migrated first:
  - an application needs its bill line, money date, basis and cited tariff;
  - an overpayment credit needs its customer's approval row;
  - a status needs the row that caused it (`status_cause_id`).
- **Bill lines.** The patch refuses while any `invoice_line_items` row exists, because `regulatory_class` is added NOT NULL with no default (K-07). Classify each line first, from its one-off charge or rate item where it has one.
- **Tenants.** The patch refuses while any tenant has `overpayment_handling = 'apply_to_specific_invoices'` (retired by K-05).
- **Cross-customer reversals.** The new reversal FK is validated as it is added, so the patch fails if a ledger row names another customer's entry.

**At deployment, run these; each must return 0.** An INSERT trigger does not inspect rows already present. On the build each returns 0, because the ledger is empty.
```sql
-- every ledger row recorded at a finite time already reached (X2)
SELECT count(*) FROM public.account_ledger l WHERE NOT isfinite(l.created_at) OR l.created_at > clock_timestamp();
-- every reversal: the opposite sign, dated on or after its entry (X2)
SELECT count(*) FROM public.account_ledger l JOIN public.account_ledger p ON p.id = l.reverses_ledger_entry_id
 WHERE NOT ((l.amount > 0 AND p.amount < 0) OR (l.amount < 0 AND p.amount > 0)) OR l.transaction_date < p.transaction_date;
-- every entry's tree within its cap at every date (X2): what is left lies between 0 and the entry
SELECT count(*) FROM public.account_ledger e
 WHERE EXISTS (SELECT 1 FROM public.account_ledger l WHERE l.reverses_ledger_entry_id = e.id)
   AND (sign(e.amount) * public.ledger_entry_remaining(e.id) < 0 OR abs(public.ledger_entry_remaining(e.id)) > abs(e.amount));
```
The third query checks each tree as it stands today. The fourth checks it at every date, as the guard does (rows of one date net together). Tested 2026-11-04 on the battery's 118 trees: 0, and 1 after a planted over-reversal with the triggers off.
```sql
-- every entry's tree within its cap at every date (X2)
SELECT count(*) FROM public.account_ledger e
 CROSS JOIN LATERAL (
   SELECT t.transaction_date AS on_date, sum(sum(t.amount)) OVER (ORDER BY t.transaction_date) AS net
     FROM public.account_ledger t WHERE t.id = ANY (public.ledger_tree_ids(e.id))
    GROUP BY t.transaction_date) n
 WHERE n.net < least(0, -e.amount) OR n.net > greatest(0, -e.amount);
```

**At deployment, set a statement timeout for the application role** (patch residual R11). A reversal chain posted in one statement holds its tree's lock and the tenant's close head for as long as it runs: about 2 s at 200 deep, about 7 s at 300 deep, and minutes near the 1,000 bound. A timeout ends such a statement, and the chain is posted one row per statement instead. The value is the deployment's choice.
```sql
ALTER ROLE tally_app SET statement_timeout = '30s';
```

## v5.4.2-28 — rates small fixes: the state-agency day boundary in the bill's own zone (CI-010), rider dependencies dated in place (CI-101), four-decimal rates (CI-109) (Ryan 2026-11-02; mirror approved by Ryan 2026-11-04 "yes, mirror it now", ahead of -23/-25/-26)
`sql/v5.4.2-28-rates-small-fixes.sql` (662 lines, md5 `a18f1b8f2ab5ef829c04da86ae1339a2`, r2), mirrored into tu.sql (42,310 → **42,838**: a pure append of a blank line, a 4-line banner and the 523-line body; 528 insertions, 0 deletions). The header and BEGIN / COMMIT are omitted, as with every mirror. The body is byte-identical to the patch's lines 139–661. It is the first patch mirrored out of number order: -23, -25 and -26 (money) are not yet ready, and none of them redefines an object -28 changes (checked); they apply cleanly on top of the build.

**What changes** (the patch header lists each item, with known limits L1–L6):
- **The state-agency check's day boundary (CI-010):** the pipeline safety fee's exemption is judged at midnight in the bill's own zone. `invoice_time_zone_as_of` reads the premise's zone. A consolidated parent reads its live children's zones, and its own premise's too; they must agree. `customer_is_state_agency_as_of` requires the zone; the America/Chicago form is dropped. Until -29 loads every Texas county's zone, a non-zero fee outside El Paso and Hudspeth is refused (L1).
- **Rider dependencies dated in place (CI-101):** `rate_item_dependencies` joins A-1 group 2. It is dated and frozen; corrected by succession; retracted by a close that needs a reason. The cycle walk counts links in force over overlapping dates, including links another session closed after the writer's transaction began. -21's retire fields are dropped. Read through `rate_item_dependencies_as_of`.
- **Four-decimal rates (CI-109):** version rates, tier rates and schedule overrides carry at most four decimals, and NaN is refused. A fraction-unit rate has its own check, whose name says to store percentages in percent (AC-45). The tier check is written so that its stored form reparses (a dump restores).

**Review** (`tests/v5.4.2-28/review/`), two rounds:
- **Round 1:** Opus and Codex "not yet", Fable ready. Blocking: the tier check could not be restored from a dump; a close without a reason passed; a consolidated parent with its own premise skipped its children. The fourth, a summary bill changed after issue, is the money stream's rule (Ryan, option 1: L6).
- **Round 2:** all three ready, nothing blocking. Codex reviewed source only; the author ran its two probes, and every result matched its prediction. The reviewers' test additions went into the tests after the freeze; the patch is unchanged (`application/rates-build-2026-11-02/v5.4.2-28-r2-review-outcome.md`).

**Method.**
1. Strict apply twice on a clone of the -22 build, TEMP revoked: clean.
2. **battery-28: 101 PASS.** R6 reparses all 630 CHECK and exclusion constraints in public from their stored text.
3. **mutations-28.sh: 28 of 28**, each caught at its named check. The runner fails on a catch at the wrong check, and on a stop at an unlabelled error.
4. **races/past-cycle-28.sh:** P1–P3 pass. Run against frozen r1, it fails P1 and P2 with the ordering shown. The ported races `cycle-19.sh` and `labels-21.sh` pass.
5. Dump and restore of a patched clone: 0 errors, identical counts.
6. Mirror.
7. Image rebuilt on a fresh container (`tests/ci.sh --build`): no errors during init, and the init file equals tu.sql by md5 (`adc884faf2f19fe5c68963e750bebc55`).
8. **Schema parity, full identity:** `pg_dump --schema-only` of the build equals that of a clone of the -22 build with frozen r2 applied, with and without privileges (0 differing lines; pg_dump's random `\restrict` token excluded). `tests/v5.4.2-14/parity/catalog-identity.sql` on the build: 11,630 lines, md5 `7c0ef2b21b6798e4f1b315a81f576eab`.
9. **On the build:** every `ci.sh` step passes (50) except battery -15 case V23. That is the money stream's test, which dates a deposit return due 2026-11-01 against a closure stamped now(); it fails the same way without -28 (board note, 2026-11-02). The patch re-applied over the build twice is clean. TEMP is false for `tally_app`, `tally_core`, `tally_seal`, `tally_void` and `tally_close`.
10. `PENDING` in `tests/ci.sh` holds -23, -25 and -26.

## v5.4.2-22 — wave 2, part 1: accounting periods as freeze boundaries, the close snapshot, GL code mapping, receivables aging, write-off recovery (D-2, D-3, R-02; Ryan 2026-10-15 "yes, start wave 2"; mirror approved by Ryan 2026-10-16 "yes, mirror it")
`sql/v5.4.2-22-periods-snapshot-gl-aging.sql` (2,001 lines, md5 `d3422f3d9301e115893ec556929d44fb`, r9), mirrored into tu.sql (40,652 → **42,310**: a pure append of a blank line, a 4-line banner and the 1,653-line body; 1,658 insertions, 0 deletions). As with every mirror, the header, the psql re-run gate (`\gset` / `\if`) and BEGIN / COMMIT are omitted. The body is byte-identical to the patch's lines 347–1999.

**What changes** (the patch header lists each item; residuals R1–R12 are left on purpose):
- **Periods (P; D-2):**
  - `accounting_periods`: no overlaps and no gaps; born open; closed only by the close; a closed period never reopens. The latest open period may be withdrawn, by status, never deleted.
  - `accounting_close_heads`: one per tenant, "closed through", moved forward only by the close.
  - The freeze: ledger, payment and customer-credit rows dated on or before the closed-through date are refused, at INSERT and on a date or tenant change.
- **The close (P3, S):** `close_accounting_period()`, owned by the new seal role `tally_close` (NOLOGIN, no BYPASSRLS, an exact grant list). It is a supervisor's act, at READ COMMITTED, in order, after the period's last day has ended at UTC-12. It writes the snapshot and its lines (balances, activity by ledger type, aging by the edges in force at its instant, stored with it) at one recorded instant, then moves the head. Unbilled revenue is a reported figure with its basis, never a ledger row.
- **GL code mapping (G; CI-048):** `gl_account_mappings`, tenant configuration, dated and recorded. It is never edited; it may be closed once. It is frozen with the period. `gl_mapping_as_of()` applies the stated precedence.
- **Receivables aging (W; D-3; CI-076):** `receivables_aging_as_of()`. Every coordinate is required; RLS-safe; it nets a reversal's same-customer tree and carries the customer's status at the recorded instant. The tenant's bucket edges are validated wherever they are recorded.
- **Write-off recovery (W3; R-02; CI-110):** `write_off_recovery` names its write-off, of its own tenant and customer, with the opposite sign. Everything netted into a write-off stays between 0 and the amount written off, at every date of its tree. Its tree is in date order and recorded at finite times already reached. Reversal chains never loop and end within 1,000 entries.
- **Invariants:** `assert_periods_guard_invariants()`: every -22 guard and constraint exactly as defined, ENABLE ALWAYS, and the walks' plan settings. It is a CI step.
- **Lock order:** stated as a rule over the close's four rows (head, period, closing user, tenant), with what takes each. Every writer retries 40P01. No list of shapes is promised complete.

**Review** (`tests/v5.4.2-22/review/`), nine rounds:
- **Round 1:** all three "not yet". Loops, edges, the cap's scope, the close's instant, moves between tenants. Folded into r2.
- **Rounds 2–4:** Fable ready from round 2 and Opus from round 4. Codex held real blockers through round 4: the cap at every date, the close reading the edges without a lock, and a future-recorded row stranding a tree. Folded into r3–r5.
- **Round 5:** all three ready. At Ryan's call, the should-fix items went into r6 before the mirror.
- **Rounds 6–9:** Opus and Fable ready each round. They found the lock-order description still incomplete (r6, r7) and then notes only (r8). r7–r9 change comments and tests only. **Codex was not run after r5: its usage limit, then Ryan waived it** ("let's not wait for codex on this"). Codex had reviewed r1–r5 and said ready on r5; r6's one code change is the chosen-time 23514 split.
- Codex reviewed source only. The author ran its probes in every round it ran (8, 11, 12, 15, 18), and each result matched its prediction.

**Method.**
1. Strict apply twice on a clone of the -21 build, TEMP revoked. It is clean; the second run is skipped by the gate.
2. **battery-22: 167 PASS** on a vacuumed ledger.
3. **races/close-22.sh: 30 PASS** (CR1–CR20), three runs on fresh clones at r7. The tests are unchanged since. Two-session legs are seen blocked or ordered by barriers. CR16–CR20 each produce exactly one 40P01, the other side committing.
4. **mutations-22.py: 79 of 79**, each caught at its named check as the first failure of any kind (one full run at r9). The runner VACUUMs the ledger first and sets a 300 s statement timeout.
5. Mirror.
6. Image rebuilt on a fresh container: **zero error lines during init** (the 88 later lines are CI's expected refusals), and the init file equals tu.sql by md5 (`46af14814d8dea734264e5629da8b9cf`).
7. **Schema parity, full identity:**
   - `pg_dump --schema-only` of the build equals that of a clone of the -21 build with frozen r9 applied, with and without privileges. Only pg_dump's random `\restrict` token differs.
   - `tests/v5.4.2-14/parity/catalog-identity.sql` on the build: 11,580 lines, md5 `48d462f36293d53b98c7b03eb237b474`.
8. **On the build** (`tests/ci.sh --build`, all 33 steps pass): batteries 09–22, the -15/-17/-18 runners, isolation, every race script, and all seven invariants. The patch re-applied over the build twice is skipped. TEMP is false for `tally_app`, `tally_core`, `tally_seal`, `tally_void` and `tally_close`.
9. `PENDING` in `tests/ci.sh` is empty again.

**At deployment, on the real database** (Codex r5 N1): an INSERT trigger does not inspect rows already present. Before treating a database as deployed, run this; it must return 0. It is broader than the write-off tree on purpose. On the build it returns 0.
```sql
SELECT count(*) FROM public.account_ledger l
 WHERE (l.transaction_type IN ('write_off', 'write_off_recovery') OR l.reverses_ledger_entry_id IS NOT NULL)
   AND (NOT isfinite(l.created_at) OR l.created_at > clock_timestamp());
```

**Operational, from the header:**
- Close, withdraw, and change tenant and user rows each in a transaction of its own.
- Change the aging edges in an UPDATE that names no unique column.
- Load write-off history one statement per recorded instant, in recorded order (R12).

## v5.4.2-21 — wave 1 built: retention (CI-014), bill-line arithmetic (CI-016), lineage (CI-017); the void's reversal; identity follow-ups (R1); the -20 notes (Ryan 2026-10-14 "ok go ahead with -21"; mirror approved by Ryan 2026-10-14 "yes, mirror it")
`sql/v5.4.2-21-wave1-lineage-arithmetic-retention.sql` (1,468 lines, md5 `649db2b7094e585adde761f69a89a126`, r4), mirrored into tu.sql (39,349 → **40,652**: a pure append of a blank line, a 4-line banner and the 1,298-line body; 1,303 insertions, 0 deletions). As with every mirror, the header, the psql re-run gate (`\gset` / `\if`) and BEGIN / COMMIT are omitted. The body is byte-identical to the patch's lines 169–1466.

**What changes** (the patch header lists each item; residuals R1–R10 are left on purpose):
- **Retention (CI-014):**
  - 16 tables refuse DELETE and TRUNCATE for every role (ALWAYS), and `tally_app` loses both.
  - The custom labels are refused while in use. The guard takes SHARE on the entity table, waits at most 5 s and runs only at READ COMMITTED. Their keys are write-once.
  - `rate_item_dependencies` is retired, with the time and the retiring user stamped by the database, not deleted.
- **Bill-line arithmetic (CI-016):** a deferred check at issue, at the snapshot's `valid_at` under current knowledge. A surcharge whose rate item has no visible version there is refused.
- **Lineage (CI-017):**
  - A correction names its bill.
  - A `void_reversal` names its entry, of its own tenant, with a reason. It is filed against `invoice_void`, at most once per entry.
  - A refund names exactly one source (new: `refunds_customer_credit_id`).
  - A charge is never born with a void's pointer.
  - Every lineage column is indexed.
- **The void:** a posted bill's void names its charge, of the bill's tenant and customer, or is refused. A never-posted bill's void writes no ledger entry.
- **Identity:**
  - `users.cognito_sub` is unique and write-once.
  - For the application, binding, `is_active` and removing an administrator role require a supervisor. For a platform administrator, a platform administrator.
  - The RLS helpers require an active user.
- **Invariants:** `assert_no_hard_delete_invariants()` and `assert_wave1_guard_invariants()` (CI steps). `assert_seal_role_invariants()` says "relation" and notes PostgreSQL 16's rendering.
- **Contracts:** AC-43 is new (`application/APPLICATION-CONTRACTS.md`).
- **Older batteries:** -10, -11, -13, -15, -19 and -20 and the -20 races were adjusted for the new rules. The patch header lists them.

**Review** (`tests/v5.4.2-21/review/`), four rounds:
- **Round 1:** all three "not yet". An unclassifiable surcharge passed; the coordinate was the period end; an in-use label could be renamed; an operator could promote itself by binding an administrator. Folded into r2.
- **Round 2:** Codex ready. Fable showed the snapshot's `recorded_at` hides a reclassification; Opus showed a tenant_admin reviving a platform administrator. Folded into r3.
- **Round 3:** Codex ready. Opus and Fable found the same item: a role-only demotion. Folded into r4.
- **Round 4** (diff-scoped): all three ready.
- Codex reviewed source only; the author ran its 17 probes, and every result matched its prediction.

**Method.**
1. Strict apply twice on a clone of the -20 build, TEMP revoked. It is clean; the second run is skipped by the gate.
2. **battery-21: 143 PASS.**
3. **races/labels-21.sh: 9 PASS.** LR1–LR7 and LR2b check that session B was seen blocked by session A where it waits. AR1 covers two committed instants.
4. **mutations-21.py: 68 of 68**, each caught at its named check as the first failure of any kind.
5. Mirror.
6. Image rebuilt on a fresh container: **zero error lines during init**, and the init file equals tu.sql by md5.
7. **Schema parity, full identity:**
   - `pg_dump --schema-only` of the build equals that of a clone of the -20 build with the patch applied, with and without privileges. Only pg_dump's random `\restrict` token differs.
   - `tests/v5.4.2-14/parity/catalog-identity.sql` on the build: 11,326 lines, md5 `e5188de6fb68a80af8b682055861b984`.
8. **On the build** (`tests/ci.sh --build`, all 30 steps pass): batteries 09–21, the -15/-17/-18 runners, isolation, every race script, and all six invariants. The patch re-applied over the build twice is skipped. TEMP is false for `tally_app`, `tally_seal` and `tally_void`.
9. `PENDING` in `tests/ci.sh` is empty again.

**Left as is:** the -20 body's `REVOKE TEMP ON DATABASE :"DBNAME" FROM PUBLIC` stays in tu.sql (mirrored bodies are never edited). -21 carries the `current_database()` form (residual R5).

## v5.4.2-20 — seal the version check (CI-011) and the void (A-23 item 1, AC-12) (Ryan 2026-10-14 "yes, go ahead and draft it" after the three-reviewer design review; mirror approved by Ryan 2026-10-14 "yes, mirror it")
`sql/v5.4.2-20-seal-version-check-and-void.sql` (1,488 lines, md5 `0ae593499b0dbf52a5bf306b8e7f3eee`, r3), mirrored into tu.sql (38,016 → **39,349**: a pure append of a blank line, a 4-line banner and the 1,328-line body; 1,333 insertions, 0 deletions). As with every mirror, the header, the psql re-run gate (`\gset` / `\if`) and BEGIN / COMMIT are omitted. The body is byte-identical to the patch's lines 159–1486.

**What changes** (the patch header lists each item; residuals R1–R9 are left on purpose):
- **Two roles:** `tally_seal` owns `assert_reference_version()` and `reference_version_receipt_held()`, and `tally_void` owns `void_invoice()`. Both:
  - are NOLOGIN and do not bypass RLS;
  - have no members and are members of nothing;
  - cannot define code;
  - hold exactly an enumerated privilege list.
- **The version check (CI-011):**
  - `tally_app` loses UPDATE on the headers' `version`;
  - a header is born at version 1;
  - the check writes a receipt to `reference_version_receipts` (append-only, RLS, DB-stamped);
  - every write of the three version tables, and every header lifecycle move, needs this transaction's receipt for the entity at its current version;
  - `tally_core` loses EXECUTE on the check.
- **The void (A-23, AC-12, -19 R14):**
  - `void_invoice()` runs as `tally_void`, so RLS is the tenant check. This closes Opus's reproduced cross-tenant void by a caller with no user.
  - The read, charge and invoice guards admit the void's writes by `current_user = 'tally_void'`. The caller-settable `app.void_operation` is gone from every function.
  - The void locks the bill and runs only at READ COMMITTED.
  - An attach of a read or a charge takes FOR SHARE on the bill. It refuses a void bill, an invisible one, or another tenant's.
  - A charge is billed if and only if it names its bill.
- **`assert_seal_role_invariants()`** checks:
  - the roles, by identity;
  - their exact privileges, grant options included;
  - that PUBLIC holds no table or column privilege;
  - the 20 guard triggers, by exact definition and `ENABLE ALWAYS`;
  - the charge CHECK.

  CI runs it.
- **AC-12** is rewritten and **AC-42** is new (`application/APPLICATION-CONTRACTS.md`).
- **Older batteries:** -10 and -11 now name the void's caller. They passed only through the closed hole. -19 calls the check and writes as `tally_void`.

**Review.** The design was reviewed first (`application/a23-seal-review-2026-10-14/`), then the patch over three rounds (`tests/v5.4.2-20/review/`):
- **Round 1:** all three "not yet". The attach guard admitted an invisible bill, a REPEATABLE READ void stranded an attach, a charge could be billed with an unchanged pointer, and the new guards were origin-only. Folded into r2 (`review-findings-20-r1.md`).
- **Round 2:** all three ready. Their should-fix items, on the invariant's scope, were folded into r3.
- **Round 3** (diff-scoped, Ryan agreed): all three ready.

**Method.**
1. Strict apply twice (`search_path ''`, function bodies checked) on a clone of the -19 build, TEMP revoked. It is clean; the second run is skipped by the gate.
2. **battery-20: 80 PASS.**
3. **races/seal-20.sh: 19 PASS.** RC1–RC6 and RC3b check that session B was seen blocked by session A; T1–T7c cover cross-transaction, autocommit, unset-user, read-only, COPY and isolation.
4. **mutations-20.py: 53 of 53**, each caught at its named check as the first failure of any kind.
5. Mirror.
6. Image rebuilt on a fresh container: **zero error lines during init**, and the init file equals tu.sql by md5.
7. **Catalog parity, full identity:** `tests/v5.4.2-14/parity/catalog-identity.sql`, 11,215 lines, identical between the build and a clone of the -19 build with the patch applied (md5 `bbd206715fddd5166aeebb2e8889e1a7`). The counts are identical too.
8. **On the build** (`tests/ci.sh --build`, all 26 steps pass): batteries 09–20, -15/-17/-18 runners, isolation, every race script, and the tenant-isolation, core-role, seal-role and rule-table invariants. The patch re-applied over the build twice is skipped. TEMP is false for `tally_app`, `tally_seal` and `tally_void`.
9. `PENDING` in `tests/ci.sh` is empty again.

**Noted for the next patch** (no behaviour change, so not re-frozen):
- The body's `REVOKE TEMP ON DATABASE :"DBNAME" FROM PUBLIC` is the only psql variable in tu.sql. It works because the image loads tu.sql through psql, and it is redundant (TEMP was revoked from PUBLIC at -11). Convert it to `EXECUTE format(... current_database())` (Opus r3 aside; found at the mirror).
- The PUBLIC clause's message should say "relation", since it refuses sequences and views too (Opus r3 S1).
- The trigger-definition strings are PostgreSQL 16's rendering. Re-capture them after a major upgrade; until then the invariant fails closed (Opus r3 S2).

## v5.4.2-19 — hardening batch 1: close the holes in what is already built (step 1, wave 1; Ryan 2026-10-13 "yes, start batch 1"; running balance dropped by Ryan 2026-10-13, CI-019; mirror approved by Ryan 2026-10-13, Codex's r4 review waived)
`sql/v5.4.2-19-hardening-batch-1.sql` (1,572 lines, md5 `e9a4e02285416a6e375f08b16c91d074`, r5), mirrored into tu.sql (36,712 → **38,016**: a pure append of a blank line, a 4-line banner and the 1,299-line body; 1,304 insertions, 0 deletions). As with every mirror, the header, the psql re-run gate (`\gset` / `\if`) and BEGIN / COMMIT are omitted. The body is byte-identical to the patch's lines 272–1570.

**What changes** (the patch header lists each item with its CI row; residuals R1–R18 are left on purpose):
- **Reads:**
  - the database no longer writes usage;
  - a read is born unconsumed;
  - a consumed read (locked or void_released) is frozen except for named follow-up fields;
  - the lock pointers move only by `void_invoice()`'s write or a correction re-lock;
  - the lock record of an unconsumed read is written only by the move to locked;
  - locked and void_released require the lock flag (a table CHECK).
- **Rates:**
  - tier proration defaults to true;
  - coverage order is enforced;
  - WNA zone versions gain deadband columns;
  - rider dependencies form a DAG within one tenant, with a row-version mutex on the schedule header.
- **Payments:**
  - effective date and method;
  - the NACHA return code;
  - one receipt and one money-out row per processor id per source;
  - a refund is negative;
  - refund and replacement lineage are composite FKs on (id, tenant, customer).
- **Payment methods:** the identity is frozen and changes by supersession (the predecessor is always rewritten); notice-of-change fields.
- **Logs:**
  - dunning, escheatment and AI audit rows are append-only, with a DB-stamped `created_at`, as is the ledger's;
  - AI orders and charges cite a same-tenant audit row, write-once.
- **Anomalies:** a dedup key is required and immediately unique; identity and detection are write-once.
- **Ad-hoc approval:** the threshold is captured at creation.
- **Invoice image:** the SHA-256 is recorded with the image.
- **Imports:**
  - the file is named and hashed;
  - one live commit per file;
  - identity is write-once;
  - a finished job is final.
- **Programs:** attestation is required on active medical holds.
- **Ledger:** `account_balance_as_of()` is added. **`account_ledger.running_balance` is dropped** with its trigger; `void_invoice()` returns the summed balance.
- **Contracts:** AC-4 is rewritten (now REJECTS), and AC-34 to AC-41 are added (R9).

**Review:** five revisions; three reviewers (Opus, Fable, Codex) on each frozen revision through r3, and Opus and Fable on r4.
- **Round 1:** Opus and Fable "not yet", with overlapping blocking items:
  - a read could be born locked;
  - a void-released read's pointers could move;
  - duplicate receipts slipped through under lineage labels;
  - AI citations crossed tenants;
  - the ledger's recorded time was caller-supplied.

  Codex ran later on r1 and found the same plus B4: an inactive predecessor's reactivation race. It was **reproduced red** (a superseded card committed active), and r2 writes the predecessor unconditionally.
- **Round 2:** Codex and Opus ready; Fable "not yet": a refund delivered twice paid out twice. Fixed in r3 by `payments_provider_refund_once`.
- **Round 3:** Opus and Fable ready; Codex "not yet". All three found that a cited pending payment could move to another customer. Fixed in r4 with composite FKs, and races C8/C9 cover both orders.
- **Round 4:** Opus and Fable ready, no blocking item. Codex hit its usage limit mid-review; Ryan waived its r4 review.
- **r5:** documentation and tests only. The precondition names the r4 constraints; R13 and R17 state the one-write import finish and the three-write re-homing; new tests J10i/J10j and race C9. The catalog is identical to r4's.

The dispositions are in `tests/v5.4.2-19/review/`: briefs r1–r4, one report per reviewer per round, and the frozen patches and batteries r1–r5.

**Method.**
1. Strict apply twice (`search_path ''`, function bodies checked) on a clone of the -15 build, TEMP revoked: clean; the second run is skipped by the gate.
2. **battery-19: 173 PASS**, with a guard-specific `refuses_at` helper. Mutation runs, each on a fresh clone, fail their named case:
   - refund index → P7c
   - lineage trigger → P9
   - single-column lineage FKs → P9c / C8
   - consumed-flag CHECK → RF2
   - r1 typed file index → J2c
   - void sum → 0 → B5
   - r1 conditional supersession → C5 / C7

   Reviewers ran further mutations (L7c, RL1, J10, J10c, J10h, P9d, P9f, Q4i).
3. **races/cycle-19.sh C1–C9:** each leg checks that session B was seen blocked by session A (`pg_blocking_pids`).
4. Mirror.
5. Image rebuilt on a fresh volume: **zero error lines during init**; init file = tu.sql by md5.
6. **Catalog parity, full identity including every comment:** `tests/v5.4.2-14/parity/catalog-identity.sql`, 11,165 lines, identical between the build and a clone of the -15 build with the patch applied (md5 `8f1df2655386ca4eacd5119eee388b16`). The counts (`tests/v5.4.2-13/parity/catalog-counts.sql`) and the row count of every table (131) are also identical.
7. **On the build** (`tests/ci.sh --build`, all 23 steps pass):
   - batteries 09 / 10 / 11 / 12 / 13 / 14 / 16 / **19** / 17 / 18 / 15;
   - isolation-17;
   - races -17 / -15 / -16 / **-19** / -12;
   - law files;
   - evidence txn -15 / -13;
   - tenant isolation, core role and rule table invariants.

   The patch re-applied over the build twice is skipped ("already applied"), and TEMP is still false for tally_app.
8. `PENDING` in `tests/ci.sh` is empty. `tests/ci.sh` now counts a failed clone as a FAIL (`cstep`).

## v5.4.2-15 — deposits at the rule-terms convention: the law is a document the platform keeps and the core evaluates (rule-terms step 2; Ryan 2026-09-28 and 2026-10-12; mirror approved by Ryan 2026-10-13)
`sql/v5.4.2-15-deposits-law-to-core.sql` (5,401 lines, md5 `2dc8f61cda3bc6958ca42737d317a629`, the r8 freeze), mirrored into tu.sql (31,380 → **36,712**, pure append: a blank line, a 4-line banner and the 5,326-line body; 5,332 insertions, 0 deletions; header omitted as for every mirror, and so are the patch's psql re-run gate (`\gset` / `\if`) and its BEGIN / COMMIT — tu.sql is applied once, to a database that has none of this; the body is byte-identical to the patch's lines 73–5398).

**What changes:**
- **The -06 Texas deposit law leaves the database:** `deposit_refund_trigger_state()`, `deposit_accrual_amount()`, `deposit_interest_rate_as_of()` and the `deposits_refund_due` view are dropped (no CASCADE). The database no longer decides deposit law; it keeps the record coherent. AC-24 / AC-25 are rewritten in the same commit (residual R12).
- **Two kinds on the rule-terms convention:** `deposit` v1 (law) and `deposit_tariff` v1 (the utility's own policy), schemas embedded and compared by CI; four facets of `deposit`.
- **`deposit_rules`** is a registered law table: 16 rows, eight for investor-owned and cooperative Texas gas utilities (16 TAC 7.45, 11 U.S.C. 366) and eight **delegations** for a city-owned system (7.45 does not bind it). Another state or service has no row: unknown law is not permission.
- **`deposit_utility_categories` and `deposit_tariffs`:** the utility names its own categories (each mapped to one law class) and keeps one tariff per category, measured against the law when written (`deposit_tariff_compare`, never looser).
- **The utility's own interest rate** (`deposit_interest_rates`) gains state, service and an optional category; the state's rate is a **floor** (`deposit_rate_floor`) the utility's rate may not go below. Published value `tx_deposit_interest_rate` has no values yet.
- **Citing records:** every deposit, accrual and return-due row cites its law row (and the tariff row that applied), the document part that governed, and the core version. Return-due rows carry evidence in their own transaction, are withdrawn (never edited) and superseded; `deposits_return_owed` lists the live ones.
- **Arithmetic the database keeps:** instalments (a schedule complete at commit), partial returns, the dated-principal timeline (money cannot leave before it arrived; a refund is dated on or after every receipt, application and return and after its own notice), refund state read from the events (a multi-row statement is judged row by row), and a due row judged when its statement ends.
- **Precondition (Ryan, 2026-09-28: nothing is live):** the patch refuses to run over any non-legacy deposit, waiver determination, utility rate row or interest accrual. -06's `legacy_unknown` deposits are carried unchanged and cite no law row.
- Residuals R1–R12 are stated at the end of the patch (waiver determinations untouched, R6; the comparator's limits, R7; six shapes refused on purpose, R10).

**Review:** eight revisions, rounds with three reviewers (Opus, Fable, Codex):
- rounds 1–4: findings folded each round (rate floor over every class, comparator rewritten, a city's cap held to its tariff, coverage per profile segment, triggers matched by condition leaves);
- round 5: Opus and Fable ready, Codex (first look since round 3) "not yet" on one blocking item, **reproduced before folding** (−25.00 principal held): a later-dated instalment funded an earlier return → the dated-principal timeline guard (r6);
- round 6: Codex and Fable ready, Opus "not yet": status checks lag inside a multi-row INSERT (an AFTER ROW projection) — two refunds written in one statement paid the money out twice; **measured red** (I17, I21, I22) → refund state read from the events (r7);
- round 7: Opus and Fable ready, Codex "not yet", all three on the same item: the return-due BEFORE check also reads the lagging status, and a BEFORE check cannot see which part of a writable WITH runs first; **measured red** (V28b, V28c) → an AFTER INSERT trigger judges the due row when its statement ends (r8);
- round 8: all three **ready**, no blocking item. Non-blocking notes kept: a one-statement due row + citing notice + uncited refunded is refused where two statements are accepted (fails closed); a zero refund can close a deposit with unpaid instalments (the core's call); extend V28b/c to terminal refunds. Decision 1 (a deposit's own closed law row stays citable after its close) is Ryan's to confirm.
- Dispositions: `tests/v5.4.2-15/review/` (briefs r1–r8, one report per reviewer per round, probes).

**Method.**
1. Strict apply twice (`search_path ''`, function bodies checked) on a clone of the -18 build, TEMP revoked: clean.
2. **battery-15r: 356 PASS**, each block passing alone (`fail-first.py`); `migration-15r.py` P0–P6, all pass (no deposit data; carried legacy rows unchanged; twice; a real deposit, a waiver, a rate row, or an accrual stops it and leaves the database untouched; the -06 law gone); `races/due-mutex-15.sh` R1–R10; `evidence-txn-15.sh` X1–X2.
3. **mutations-15r: 175 of 175 caught**, each at its named check (run on the pre-mirror database; the runner clones `tally`, so a rerun now needs a pre-15 base — the -18 tu.sql).
4. Mirror.
5. Image rebuilt, fresh volume: **zero error lines during init**; init file = tu.sql by md5.
6. **Catalog parity, full identity including every comment:** `tests/v5.4.2-14/parity/catalog-identity.sql`, 11,020 lines, identical between the build and a clone of the -18 build with the patch applied (md5 `ed833ba7f7488f75cc1903f23dca7fbc`). Counts (`tests/v5.4.2-13/parity/catalog-counts.sql`) and the row count of every table (130) also identical; the 16 law rows hash the same.
7. **On the build** (`tests/ci.sh --build`, all pass): batteries 09 / 10 / 11 / 12 / 13 / 14 / 16 / 17 / 18 / **15**, isolation-17, races -17 / **-15** / -16 / -12, law files, evidence txn **-15** / -13, tenant isolation invariants, core role invariants, rule table invariants (now over `backbilling_rules`, `deposit_rules` and `deposit_tariffs`). The patch re-applied over the build twice: clean ("deposit_rules is already on the rule-terms convention; nothing to do"), TEMP still false.
8. `PENDING` in `tests/ci.sh` is empty; the -15 migration step is skipped on a post-15 base.

## v5.4.2-18 — backbilling at the rule-terms convention: the -13 rows adopted in place (rule-terms step 2; Ryan 2026-10-09; R10 delegation ruled "A" 2026-10-10; mirror approved by Ryan 2026-10-10)
`sql/v5.4.2-18-backbilling-rule-terms.sql` (895 lines, md5 `baa6e72a0555c344473eb3b099c44fca`, the r6 freeze), mirrored into tu.sql (30,570 → **31,380**, pure append: a blank line, a 4-line banner and the 804-line body, header omitted; 810 insertions, 0 deletions; the body is byte-identical to the patch's by `cmp`).

**What changes:**
- **`backbilling_rules` is a registered law table on the convention.** Each of the 16 Texas rows keeps its id, key, dates, note and stamps and gains a document (kind `backbilling` v1, validated against the registered schema) that says exactly what its old columns and window terms said; the database compares each document with the old columns key by key before they go.
- **Gone:** ten columns (outcomes, duty, straddles, delivery path, the two flags, enforcement scope, months, condition), the child table `backbilling_rule_window_terms`, and two vocabularies (`backbilling_window_term_kinds`, `backbilling_enforce_conditions`), with -13's history, record and overlap guards (the template's replace them). **Facet:** `anchor_basis` (from `$.anchor.strategy`).
- **Delegation (R10, Ryan "A"):** the eight unprotected-class rows say 16 TAC 7.45 does not reach their class, so each becomes a delegation to the utility (no anchor, no limits), not "law, uncapped". A billing case for that class is refused until a backbilling tariff exists; unknown law is not permission. Open: the backbilling tariff table.
- **Who the rows bind:** investor-owned and cooperative gas utilities running distribution systems; a municipal, propane or master-meter system finds no row.
- **Priority** of a window term is any integer from 1 to 2147483647 (what -13's column held).
- **Known cost (accepted by Ryan 2026-10-10):** the migration's first act is an ACCESS EXCLUSIVE lock on `backbilling_rules`, so a re-run of an already-applied patch also takes it before finding nothing to do, and readers queue behind it for the moment it holds it. Nothing is live.

**Review:** six revisions, rounds with three reviewers (Opus, Fable, Codex):
- round 1: Opus "not yet", Fable ready; rounds 2–3: Opus and Fable ready, subject to Ryan's R10 ruling;
- round 4 (Codex's first): Opus and Fable ready, Codex "not yet" on two blocking items, **both reproduced before folding**: a legacy priority above 8 aborted adoption; a delegation's own anchor was cleared without being compared. A repeated legacy outcome also aborted adoption;
- round 5: all three ready; Codex's one should-fix (a writer in flight could slip a delegation past the anchor pre-flight, **reproduced** by a model probe and by test P11, red on r5) folded in r6 as the table lock;
- round 6: all three **ready**, no blocking item. Codex's and Fable's should-fix (P11 synchronised by sleeps) was folded into the test, not the patch.
- Dispositions: `tests/v5.4.2-18/review/` (briefs r1–r6, one report per reviewer per round, Codex's probes).

**Method.**
1. Strict apply twice (`search_path ''`, function bodies checked) on a clone of the -17 build, TEMP revoked: clean.
2. **battery-18: 108 PASS**; migration-18.py **P1–P11, all pass** (the sixteen real rows; twice; extra legacy rows; aborts that leave the table untouched; the adoption check on its own; priority 9; repeated outcomes; a differing delegation anchor; a concurrent writer observed holding its row while the patch waits on the lock).
3. **mutations-18: 107 of 107 caught**, each at its named check (run on the pre-mirror database; the runner clones `tally`, so a rerun now needs a pre-18 base).
4. Mirror.
5. Image rebuilt, fresh volume: **zero error lines during init**; init file = tu.sql by md5.
6. **Catalog parity, full identity including every comment:** `tests/v5.4.2-14/parity/catalog-identity.sql`, 10,356 lines, identical between the build and a clone of the -17 build with the patch applied (md5 `527326fbe66f60cec4ccc1748973b1e9`). Counts (`tests/v5.4.2-13/parity/catalog-counts.sql`) also identical. (The identity script's row count of the dropped window-terms table was removed.)
7. **On the build** (`tests/ci.sh`): see the run below; the patch re-applied over the build twice: clean ("on the convention; the table-level invariants hold"), TEMP still false. `assert_rule_table_invariants()` is no longer vacuous: it checks `backbilling_rules`.
8. `PENDING` in `tests/ci.sh` is empty; the migration step is skipped on a post-18 base.

## v5.4.2-17 — the rule-terms convention, written once (rule-terms v2 §12 step 2; Ryan 2026-10-06/07; mirror approved by Ryan 2026-10-09)
`sql/v5.4.2-17-rule-terms-convention.sql` (3,459 lines, md5 `ed1b8298d22de9f5015a9007422eab19`, the r9 freeze), mirrored into tu.sql (27,331 → **30,570**, pure append: a blank line, a 5-line banner and the 3,233-line body, header omitted; prefix and body byte-identical by `cmp`).

**What changes** (the patch header has the full list of what the database refuses):
- **`tally_core`**, the calculation core's role: explicit grants only, no default privileges, member of no role, defines no code; checked by `assert_core_role_invariants()`.
- **The registry** `rule_term_schemas` / `rule_term_facets`, with one IMMUTABLE interpreter of a JSON Schema subset (`rule_terms_errors`), the duplicate-key parser, facets, applicability spans.
- **The law- and tariff-table template**: `rule_table_register()`, generic insert / history / no-truncate triggers (ENABLE ALWAYS), lookups, citations, the tariff check, seeds, one-time adoption of pre-convention rows. `assert_rule_table_invariants()` checks the template's triggers by function, events, WHEN and column list, and refuses an inheritance child or a rewrite rule.
- **Published values** (`rule_units`, `rule_parameters`, `rule_parameter_values`), **audit findings** and their dispositions, **core inputs** and their fingerprint (`stamp_core_inputs`).
- **No area's tables ship**: the machinery only. The -13 migration (adopt `backbilling_rules`, residual R14) and the -15 rewrite are the first consumers. Residuals R1–R26 are stated at the end of the patch.

**Review:** nine revisions, eight rounds with three reviewers (Opus, Fable, Codex):
- rounds 1–2: "not yet" (8 and 3 blocking items); round 3: Opus and Fable ready; round 4: Codex "not yet" (2 blocking), reproduced before folding; rounds 5–6: all three ready; round 7: Opus and Fable ready, Codex "not yet" on one blocking false refusal (the note dry-run), also found by Opus; round 8: all three ready.
- r9 added only a case and a mutation per clause round 8 found untested, and the R26 wording. Its non-comment lines are identical to r8's.
- Dispositions: `tests/v5.4.2-17/review/review-findings-17-r{1..8}.md`.

**Method.**
1. Strict apply twice (`search_path ''`, function bodies checked) on a clone of the -16 build, TEMP revoked: clean.
2. **battery-17: 276 PASS**; `isolation-17.sh` X1–X6; `races/rule-close-17.sh` RC1–RC7; `lawfiles-17.sh` W1–W5 (899 documents cross-checked against a standard validator, 0 disagreements).
3. **mutations-17: 198 of 198 caught**, each at its named check (run on the pre-mirror database; the runner clones `tally`, so a rerun now needs a pre-17 base).
4. Mirror.
5. Image rebuilt, fresh volume: **zero error lines during init** (the ERROR lines after init are the batteries' own refusals), init file = tu.sql by md5.
6. **Catalog parity, full identity including every comment:** `tests/v5.4.2-14/parity/catalog-identity.sql`, 10,435 lines, identical between the build and a database built from the -16 tu.sql with the patch applied (md5 `e2c35ff539dee4aa073e5ea900f2d0bd`). Counts (`tests/v5.4.2-13/parity/catalog-counts.sql`) also identical.
7. **On the build** (`tests/ci.sh`, all pass): batteries 09 / 10 / 11 / 12 / 13 / 14 / 16 / 17, isolation-17, races -17 / -16 / -12, law files, evidence txn -13, tenant isolation invariants, core role invariants, rule table invariants. -17 re-applied over the build twice: clean. The `PENDING` list in `tests/ci.sh` is now empty.
8. No rule-term schema or rule table is committed: the fixture area exists only inside the batteries' rolled-back transactions, so `assert_rule_table_invariants()` is vacuous on the build until -13 is migrated (residual R24).

## v5.4.2-16 — places and applicability: where a premise is, and what kind of utility serves it (rule-terms v2 §9, §12 step 1; Ryan 2026-10-06/07)
`sql/v5.4.2-16-places-and-applicability.sql` (1,434 lines, md5 `eec3f3a6c0310f1f6505c48e07486a1a`), mirrored into tu.sql (26,049 → **27,331**, pure append: a 5-line banner and the 1,277-line body, header omitted; prefix and body byte-identical by `cmp`).

**What changes** (the patch header has the full list of what the database refuses):
- **Platform tables (shared, read-only to `tally_app`, never edited, never truncated):**
  - five vocabularies: `place_kinds`, `place_fact_kinds`, `utility_owner_types`, `utility_system_kinds`, `place_membership_evidence_kinds`;
  - `places` (dated, cited, close-only, one unincorporated area per state);
  - `place_facts` (typed by vocabulary, ranged, keyed by citation code).
- **Tenant tables (RLS, FORCE, the canonical policy):**
  - `premise_place_memberships`: per axis (regulatory or tax), within or outside with a distance, exclusivity groups, evidence, close or void;
  - `utility_service_profiles`: owner type, system kind, commission jurisdiction, owning place; one per tenant, service, state and system kind at a time.
- **`jurisdictions.place_id`:** an open place below the state.
- **A premise's normalised state cannot change under its memberships.**
- **Three lookups that refuse rather than guess:** `premise_places_as_of`, `premise_time_zone_as_of`, `utility_service_profile_as_of(tenant, service, system kind, state, date)`.
- **The place-lock handshake:** advisory, citers shared and closes exclusive; both sides run only under READ COMMITTED, and a refusal is SQLSTATE 25000.
- **Seed:** Texas (not one time zone), Unincorporated Texas, and El Paso and Hudspeth counties (Mountain time).
- **Residuals R1–R22** are stated in section 10 of the patch.

**Review:** five rounds with three reviewers (Opus, Fable, Codex):
- rounds 1–3: all three "not yet";
- round 4: two "ready", Codex "not yet" on a successor-state race;
- round 5: all three **"ready"**.

The final revision (r6) folds round 5's should-fixes and Ryan's 2026-10-07 decision that a profile is per system kind. It was not reviewed again. Findings and dispositions are in `tests/v5.4.2-16/review/review-findings-16-r{1..5}.md`.

**Method.**
1. Strict apply twice on a clone of the -14 build (TEMP revoked): clean.
2. **battery-16: 97 PASS** (groups A–V).
3. **Races R1–R21** (`tests/v5.4.2-16/races/place-close-16.sh`): 20 legs. Every two-session leg checks that the second session itself was observed waiting and that session A succeeded.
4. **mutations-16: 157 of 157 caught**, each at its named check. A battery catch needs the check's own FAIL line, or the run's first error inside the check's own blocks with every earlier check passed.
5. Regressions on the clone: 28 / 58 / 41 / 116 / 99 / 6; isolation-12 3; X1 PASS.
6. Mirror.
7. Image rebuilt, fresh volume: **zero error/fatal lines during init**, init file = tu.sql by md5.
8. **Catalog parity, full identity including every comment:** `tests/v5.4.2-14/parity/catalog-identity.sql`, 9,964 lines, identical on the patched clone and the build (md5 `05ebd75bb7023d1eb071382da0728ac9`). Counts (`tests/v5.4.2-13/parity/catalog-counts.sql`) also identical.
9. **On the build:**
    - batteries 28 / 58 / 41 / 116 / 99 / 6 / **97**;
    - isolation-12 3;
    - X1 PASS;
    - pointer-mutex-12 race PASS;
    - -16 re-applied over the build is clean;
    - races R1–R21 PASS on the build;
    - AC-32 is clean (the patch's own tail).

## v5.4.2-14 — meter_governing_test() stops computing R-36's approval gate (-13 residual R8; audit §3.3)
`sql/v5.4.2-14-governing-test-gate-to-core.sql` (177 lines, md5 `5b45a0422123523bff91280ff7df8a6a`), mirrored into tu.sql (25,930 → **26,049**, pure append: a 6-line banner and the 113-line body, header omitted; prefix and body byte-identical by `cmp`).

**What changes:**
- `meter_governing_test(uuid, date)` is dropped and re-created without `supervisor_gate`. That column was Texas's `anchor − 6 months < cutover` in the database. Every other column, and the selection and ranking logic, is unchanged.
- EXECUTE is re-issued: `tally_app` only, not PUBLIC.
- Four comments that said the database computes the gate are re-issued: the function, `tenants.cutover_date`, `meter_tests.record_basis` and `meter_test_absence_declarations`.
- The gate is the calculation core's (`application/a2-rules-for-the-core.md` §9.1) and is recorded on `meter_correction_evaluations.approval_required`.
- The delivery patch the -13 text calls "-14" is now v5.4.2-15.
  - **Superseded (Ryan, R-D3, 2026-10-01):** it is "the delivery patch", with no number. Each patch takes the next number when it is drafted, so v5.4.2-15 is the deposits patch. Read "-14" in -13 and "-15" in -14 (and its tu.sql banner) as "the delivery patch".

**Method.**
1. Strict apply twice on a clone of the -13 build: clean.
2. **battery-14: 6 PASS.**
3. **mutations-14: 4 of 4 caught.** The first M3 (delete the explicit GRANT) was not caught, and correctly so: -11's default privileges give `tally_app` EXECUTE on every new public function. It now revokes outright.
4. battery-12 restated: F1, F3, F4, F5, F7 and F10 assert `weak_provenance` and the governing test instead of the gate. Still 116, and it passes with or without -14.
5. Regressions on the clone: 28 / 58 / 41 / 116 / 99; isolation-12 3.
6. Mirror.
7. Image rebuilt, fresh volume: **zero error/fatal lines**, init file = tu.sql.
8. **Catalog parity, full identity including every comment:** `tests/v5.4.2-14/parity/catalog-identity.sql`, 9,532 lines, identical on the patched clone and the build (md5 `9f5cffebde1227676613e7a47a85f301`).
9. **On the build:**
    - batteries 28 / 58 / 41 / 116 / 99 / **6**;
    - isolation-12 3;
    - X1 PASS;
    - pointer-mutex-12 race PASS;
    - -14 re-applied over the build is clean, and battery-14 still passes 6;
    - AC-32 is clean.

**Not reviewed** (Ryan, 2026-09-30: a 177-line mechanical change with mutation-proven tests).

**Consequence: -12 no longer re-applies over the build.** Its `CREATE OR REPLACE FUNCTION meter_governing_test` cannot change the re-created result back ("cannot change return type"). `races/pointer-mutex-12.sh` now applies -12 only to a base without `meter_tests`. Any other tool that re-applies -12 to a current build must do the same.

## v5.4.2-13 — backbilling at parity: per-state law as platform rows, correction records with integrity only (CI-008 / CI-092; Kyle R-19…R-39; Ryan 2026-09-28)
`sql/v5.4.2-13-backbilling-caps.sql` (2,567 lines, md5 `6a773f19d1a69b7b58821a41c5f3f713`), mirrored into tu.sql (23,452 → **25,930**, pure append: a 6-line mirror banner and the 2,472-line patch body, header omitted; the first 23,452 lines byte-identical to the previous file and the appended body byte-identical to the patch body by `cmp`).

**What lands:**
- **Law, platform-held.** `backbilling_causes`, `backbilling_customer_classes` (per state and service), `backbilling_anchor_bases`, `backbilling_window_term_kinds`, `backbilling_enforce_conditions`, `backbilling_rules` (dated, no overlap per key, cited, closed never edited) and `backbilling_rule_window_terms` (quantity + unit, fallback priority). TX gas is seeded once: 16 rules, 8 window terms.
- **The records of a correction.** `meter_correction_cases`, `meter_correction_case_events` (database-written), `meter_correction_evaluations` and `meter_correction_period_evidence` (written by the core, append-only), `meter_correction_approvals`, `meter_correction_holds`, `service_location_acquisitions`.
- **Integrity guards and read surfaces.** Deployment history hardening; `tenants.regulatory_class_mode` (platform-set) and `backbilling_adverse_limit_months`; tenant_admin granted only by a supervisor; composite keys and the `jurisdiction_id` repair; `correction_run_targets.backbill_cause` as a foreign key; the frozen-case supersession guard on `meter_tests`; three invoker views; the AC-32 tail.
- **What it leaves to the core.** It evaluates no law: the window, forfeitures, approvals required and reissue lawfulness are the C# core's (`application/a2-rules-for-the-core.md`).

**Method.**
1. Strict apply twice on a clone of the -12 build (`search_path=''`, `check_function_bodies=on`): clean and idempotent.
2. **battery-13: 99 PASS.**
3. `evidence-txn-13.sh`: **X1 PASS**.
4. **Mutations: 45 of 45 caught** (`mutations-13.py`).
5. Regressions on the clone: 28 / 58 / 41 / 116.
6. Catalog captured from the patched clone.
7. Mirror.
8. Image rebuilt and `tally-pg` recreated with a fresh volume: `PostgreSQL init process complete`, **zero error/fatal lines**, init file hash = committed tu.sql.
9. **Catalog parity, full identity:** `tests/v5.4.2-13/parity/catalog-identity.sql` covers every relation, column (type, nullability, default), constraint definition, trigger (definition and enabled state), function (signature, body md5, ACL), policy, index, table ACL and the seeded law-row counts. That is 6,182 lines, identical on the patched clone and the fresh build (md5 `2937f3b9b363624c37ee33c166660e58`).
10. **On the build:**
    - batteries 28 / 58 / 41 / 116 / **99**;
    - `isolation-check-12` 3 PASS;
    - `pointer-mutex-12` race PASS;
    - X1 PASS;
    - the patch re-applied over the build is clean (still 16 rules and 8 terms), and battery-13 still passes 99;
    - `assert_tenant_isolation_invariants()` is clean.

**Reviews.**
- **r1–r7.** Six rounds on the r7 draft (`570d437`), which evaluated law in triggers. It was superseded by the parity re-scope (Ryan, 2026-09-28).
- **Round P1** (Fable + Opus, frozen on `07ced77c`): both said "not yet". Every finding was reproduced, then folded or declined by Ryan.
- **Record:** `tests/v5.4.2-13/review/review-findings-13-parity-p1.md`.
- **Stopping rule:** no open-ended round after folding.

**Note on the mutation script after the mirror.** `mutations-13.py` clones `tally` and applies a mutated patch. Now that the -13 tables exist in `tally`, `CREATE TABLE IF NOT EXISTS` keeps the real ones, so mutations to a table definition no longer take. Re-run it only against a -12 base: an image built from tu.sql at `2aa59147…`, 23,452 lines.

## v5.4.2-12 — the meter test history (CI-091 / CI-092; Kyle R-31, R-34…R-36)
`sql/v5.4.2-12-meter-test-history.sql` (1,790 lines, md5 `a13e04334f2cfb9dcbfecad892ac8114`), mirrored into tu.sql (21,916 → **23,452**, pure append of 1,536 lines; mirror body byte-identical to the patch body by `diff`). **What lands:** `meter_tests` (append-only; outcome and `found_defective` derived from submitted raw readings against `meter_accuracy_thresholds`, never caller-set) and `meter_test_load_results` (written only by the test row's trigger); `meter_accuracy_thresholds` (platform-fixed, date-effective, TX gas 2.0% seeded); the meters test columns as a trigger-maintained pointer (direct writes refused) plus `test_history_absence`; `meter_test_absence_declarations`; `meter_governing_test()` (R-34) with the R-36 gate computed; `meter_test_history_gaps` (invoker view); `tenants.cutover_date` (platform-set; migrated ≤ cutover ≤ recorded; logged in `tenant_configuration_history`, whose known-key CHECK and recorder gain the one key; recorder ENABLE ALWAYS); `enforce_platform_admin_grant()` on users; `UNIQUE (id, tenant_id)` on `service_locations` and `users`; the AC-32 tail.

**Method.** Fresh clone (TEMPLATE tally) → strict apply ×2 (`search_path=''`, `check_function_bodies=on`), clean and idempotent → **battery-12 116 PASS** (`tests/v5.4.2-12/battery-12.sql`, `tally_app` end-to-end, two to four tenants) → `isolation-check-12.sql` **3 PASS** → race `races/pointer-mutex-12.sh` **PASS** → regressions 28 / 58 / 41 → **mutation: twenty-one guards broken one at a time (M1–M21), each caught by its named check** → mirror → image rebuilt, `tally-pg` recreated with a fresh volume, **zero error/fatal lines**, init file hash = committed tu.sql → **catalog parity**: tables 86 / views 6 / functions 407 / triggers 269 / policies 84 / FKs 369 / CHECKs 381 / EXCLUDE 11 / indexes 588 / FORCE RLS 83, identical on the patched clone and the build → on the build: batteries 28 / 58 / 41 / **116**, isolation 3, race PASS, patch re-applied over the build clean and battery-12 still 116 → `assert_tenant_isolation_invariants()` clean.

**Reviews (five rounds, Fable `general-purpose` + Opus `general-purpose`, hash-frozen: `75e33211` → `fd2418e2` → `ce8fcbe3` → `437ffb6b` → `3f74a76c`; Codex stalled in round 1 and was cancelled).** Round 1: tenant-movable cutover; unconstrained supersession (re-date, weaker basis, readings → reason); gate at month ends (48 cutover dates); back-dated "recorded" rows; equal-and-opposite filed inconclusive; FOR UPDATE / FOR SHARE lock strength and a deadlock; numeric scale; ENABLE ALWAYS. Round 2: self-promotion to platform_admin; migrated_full without readings; same-date parallel row by insertion order; cutover change under snapshot isolation; date-only failure superseded by a reason. Round 3: same-basis parallel row; users.id re-key; isolation refusal too broad. Round 4 (both "sound enough to mirror"): pointer from a stale RR snapshot; result-less row outranking a result; the round-3 guard refusing legitimate data. Round 5 (both "sound enough to mirror"): wording only — folded, re-verified, mirrored.

## v5.4.2-10 — A-3 follow-up: the snapshot's coordinate pair is bound to facts the database holds (A-23 1e; CI-015 / CI-005)
`sql/v5.4.2-10-snapshot-coordinate-binding.sql` (980 lines, md5 `f143c1cb8a7e894208ed353df8abd20c`), mirrored into tu.sql (20,407 → **21,165**, pure append; anchors intact). Closes the A-23 (1e) residue the A-7 reviews recorded: `invoice_calculation_snapshots.(valid_at, recorded_at)` was caller-chosen (only a future `recorded_at` refused), so a backdated pair made the provenance guard certify a retracted row as visible and froze a lie into the content hash. Ryan ruled strict on both drafting calls. **What lands:** **(1)** the binding in `validate_calculation_snapshot()` via `calculation_snapshot_coordinate_violation()` — ordinary invoice: `valid_at = period_end` exactly, `recorded_at ∈ [billing_runs.started_at | invoices.created_at, now()]`; correction: on a `correction` run with a `correction_run_targets` row, replaced bill RLS-visible + same-tenant + `void` + once issued, `valid_at = get_correction_rate_date()` at insert, `recorded_at` in the run's window or exactly the replaced bill's snapshot coordinate (original-world replay), one live snapshotted rebill per lineage (`invoice_lineage_root()` + recursive descent; credit memos / duplicates excluded and the only non-correction types allowed to carry `replaces_invoice_id`); **(2)** `billing_runs.started_at` DB-stamped and write-once; `correction_rate_mode` / `run_type` frozen under snapshots; **(3)** `correction_run_targets` election frozen (and undeletable) under the correction's snapshot; **(4)** `invoices.created_at` DB-stamped and write-once; a snapshotted draft's `invoice_type` / `replaces_invoice_id` / `billing_run_id` / period frozen; **(5)** the issuance gate re-runs the binding (no `valid_at` re-derivation for corrections — the freezes hold it); **(6)** concurrency: run row FOR KEY SHARE (heartbeat-compatible) with FOR UPDATE escalation in the run guard; row-version mutexes (UPDATE of `updated_at`) on the invoice, the lineage root, the replaced bill and the target; isolation pin only on the run guard, EXISTS-first; lock order invoice → lineage root → replaced bill → target → run; **(7)** `invoices.first_issued_at` (DB-stamped on the first draft/held → non-void issued transition; write-once; backfilled at deploy — void rows from their `voided` event, an approximation stated as such); **(8)** `replaces_invoice_id` FK made tenant-composite on A-3's `UNIQUE (id, tenant_id)`, with a self-verifying refusal on existing cross-tenant links. Report-only otherwise (pre-patch unbound snapshots counted, runs without `started_at` counted). NOT landed, by decision: `duplicate` bound beyond the ordinary shape; `data_cutoff_at` as a coordinate; AC-15 "one pair per run"; binding a correction's period / customer to the original's (`service_date_error` / `wrong_customer` are void reasons); revoking `tally_app`'s direct EXECUTE on `get_correction_rate_date` (A-23).

**Method.** Fresh-loaded scratch (TEMPLATE tally) → strict apply ×2 → **battery 58 checks green** (`tests/v5.4.2-10/battery-10.sql`; `tally_app` end-to-end) → pre-seeded pre-patch clone (unbound snapshot + unstarted run + issued row): all three report NOTICEs fire, battery green over that apply → **nine live two-session shapes** (`tests/v5.4.2-10/review/races/`) → mirror → fresh Docker rebuild (zero init errors) → catalog parity → patch re-applied over the build (idempotent) → battery 58 green on the build; the -09 battery (28) still green on the build.

**Reviews (five rounds, both reviewers — Fable `general-purpose`, Codex `codex:codex-rescue` — hash-frozen per round: `bb7cdbd9` → `9160f8af` → `2530daf7` → `2d0ece3c` → `f143c1cb`).** Round 1: Fable CRITICAL (`created_at` UPDATE-able on an unsnapshotted draft — the off-run bound forgeable), HIGH ×2 (a live draft as the "original"; a deletable draft snapshot anchoring original-world replay), MEDIUM ×2 (two-worker deadlock through the run-row FOR SHARE; `run_type` unfrozen), LOW ×3 (cross-tenant read via the SECURITY DEFINER resolver; two corrections per target; isolation pin before the EXISTS check); Codex HIGH (pin refused RR edits of never-snapshotted rows), MEDIUM ×2 (resolver leak; non-void original); author probe (heartbeat blocked behind the FOR SHARE). Round 2 on `9160f8af`: Fable MEDIUM ×2 (a held-then-voided never-billed discard as the original; per-run uniqueness let a second run rebill the same bill), LOW ×2 (lock-order deadlock; target pin redundant); Codex: the target pin provably redundant (row version) — both "sound enough to mirror". Round 3 on `2530daf7`: both found the per-hop uniqueness gap independently (C corrects void B while D corrects A). Round 4 on `2d0ece3c`: Fable LOW (a `regular` bill with `replaces_invoice_id` escaped the count); Codex LOW (tenant-blind `replaces_invoice_id` FK, pre-existing). Round 5 on `f143c1cb`: **both "sound enough to mirror", no findings.**

| test | result |
|---|---|
| strict apply ×2 fresh; ×1 over the mirrored build; reviewer re-applies | clean, idempotent |
| clocks: caller-supplied `started_at` / `created_at` overwritten at INSERT; NULL→value `started_at` stamped; value→value refused; `created_at` write-once with or without a snapshot (and after an on-run → off-run re-home); superuser exempt | as designed |
| ordinary binding: unstarted run refused; `valid_at` = period_end − 1 refused; `recorded_at` 1 s before run start / before draft creation / in the future refused; (period_end, now()) lands on-run and off-run | as designed |
| draft freezes: period / type / lineage frozen under a snapshot; notes free; delete → edit → re-snapshot works | as designed |
| correction: no lineage / off-run / regular run / no target refused; non-void original refused; never-issued void discard refused; cross-tenant original refused at the composite FK; historical / current / custom elections bind `valid_at`; original-world replay accepted, a third instant refused | as designed |
| lineage: correction of a void correction lands; correcting the root while a live correction stands deeper refused; second run refused; voided correction → new one lands; `regular` rebill refused, `credit_memo` beside it lands and does not count | as designed |
| election freezes: target mode / delete, run `correction_rate_mode` / `run_type` refused under snapshots; heartbeat / totals / status free | as designed |
| issuance: ordinary + correction issue; re-check refuses a re-pointed target (freeze trigger disabled as superuser); -04 behaviours intact (no snapshot refused; held → void discard exempt) | as designed |
| `first_issued_at`: stamped on issuance, kept through void; INSERT value discarded; UPDATE refused | as designed |
| live races (two sessions): heartbeat 3 ms while a writer holds; election change waits then refused; two corrections on one target — RC waits then refused, RR `serialization_failure`; two workers snapshot + bump totals — both commit; RR edit of a never-snapshotted draft succeeds; RR editor vs writer — `serialization_failure`; operator target→run vs writer — no deadlock; RR run-election change refused by the pin | as designed |
| pre-seeded: three report NOTICEs; battery green over the apply | as designed |

**Residuals (stated in the header):** `get_correction_rate_date` direct EXECUTE by `tally_app` reads any tenant's target by id (pre-existing; A-23); AC-15 "one pair per run" unenforced; `duplicate` unbound; the run-guard isolation pin (edit a run's election under READ COMMITTED — AC-31); `first_issued_at` backfill for pre-patch void rows is an approximation; the current-rules election inherits `CURRENT_DATE`'s session day boundary.

## v5.4.2-09 — A-9: tax exemption certificate evidence and renewal surfacing (CI-046)
`sql/v5.4.2-09-tax-exemption-renewal-and-certificate-evidence.sql` (464 lines, md5 `90af192e…`), mirrored into tu.sql (20,094 → **20,407**, pure append; anchors intact). Deliberately small: A-1 (v5.4.2-03) had already rebuilt `customer_tax_exemptions` (bi-temporal, R-12 verification lock, R-13 enum narrowing, coordinate-pair reads), so A-9 lands only CI-046's remainder: **(1)** `tax_exemption_certificate_required(tenant, exemption_type)` — the per-category certificate-required-vs-flag-only designation from `tenants.settings.tax_exemptions.certificate_required.<type>`, DEFAULT TRUE (R-13 / Comptroller Rule 3.287), raising on unknown category and on a wrong-shape node at EITHER level (the `tax_exemptions` node itself included — round-2 finding); **(2)** the certificate-evidence gate folded into `enforce_tax_exemption_lifecycle` (same trigger, redefined): ENTRY to any asserted state (active / expired / revoked successor) requires `certificate_number` or `certificate_url` containing **at least one alphanumeric character** — NOT a btrim-blank check, which passed a single tab / NBSP as evidence (Codex CRITICAL, round 1) — unless the category is flag-only; drafts stay editable, asserted rows are never re-judged by later config flips (flips are audited by v5.4.1-02's `tenant_configuration_history` — verified; the knob is an omission barrier, not a fraud barrier); **(3)** the self-verifying precondition (R-13/R-4 pattern) refusing to apply while any CURRENT assertion head — active OR expired OR revoked, since `customer_tax_exemption_as_of` does not filter on status and a current revoked head still suppresses tax on rebills (Codex HIGH, round 1) — lacks required evidence; closed history is NOTICE-only; **(4)** `tax_exemption_renewal_notice_days(tenant)` (settings, default 60, text-validated by regex before the cast so overflow gets the friendly refusal) and `customer_tax_exemptions_renewal_due` (security_invoker): a row enters the queue ON the day exactly N days remain (`<=` — round 2 shipped `<`, which silently gave N−1 days of notice; Codex round 2), `'lapsed'` rows stay listed even with a renewal on file until their expiry succession closes them (Fable round 1). NOT landed, by decision: no stored `renewal_due_at` / `renewal_notice_sent_at` (later facts on a frozen assertion — the A-7 `remitted_on` lesson; notice tracking is communication-log work); no guard on legacy `customers.is_tax_exempt` (display-only path — `should_charge_tax` never reads it, verified by both reviewers; recorded residual); no per-category validity-period seed (no citable figure — the R-21 lesson).
**Method.** Fresh-loaded scratch (TEMPLATE tally) → strict apply ×2 (search_path='', check_function_bodies=on) → **battery 28 checks green** (`tally_app` end-to-end with `app.user_id` context; SAVEPOINT-free DO-block negatives; succession close-then-insert under `SET CONSTRAINTS ALL DEFERRED`) → pre-seeded pre-patch scratch: an evidence-less current **revoked** head refuses the whole patch, flag-only remediation unblocks, re-apply clean, battery green → mirror → **fresh Docker rebuild** zero init errors, catalog identical to baseline +2 functions (counts above) → patch re-applied over the build clean → battery 28 green on the build.
**Reviews (three rounds, both reviewers — Fable `general-purpose`, Codex `codex:codex-rescue` — hash-frozen per round: `b8318398` → `af834c44` → `90af192e`).** Round 1: Codex CRITICAL (tab-as-evidence via btrim), HIGH (precondition ignored current expired/revoked heads), MEDIUM (wrong-shape `certificate_required` silently defaulted), LOW (overflow); Fable MEDIUM (config-flip auditability — resolved as verified fact: `tenant_configuration_history` records the flip), LOW ×2 (gapped renewal hid a lapsed row; shape NOTICE overstated), cosmetic ×3. Round 2: Fable "sound to mirror"; Codex found the window boundary fix had bent the display to the wrong boundary (`<` gave N−1 days) and the shape check missed the ancestor node — both folded. Round 3: **both "sound enough to mirror"** on `90af192e…`; Codex verified the boundary and ancestor fixes with independent fixtures, probed legitimate configs for false positives (none), and confirmed explicit JSON `null` raises consistently; Fable probed the boundary at four dates and deep wrong shapes at the leaves. Residuals (stated in header / AC-30): letter-bearing placeholders ("N/A") pass the evidence content test — inherent to any content check; one tenant's bad notice-days value loud-blocks the platform-admin's global queue (A-20 precedent); preconditions bind only under `-v ON_ERROR_STOP=1` (repo-standard apply contract).
| test | result |
|---|---|
| strict apply ×2 fresh; ×1 over the mirrored build; reviewer re-applies | clean, idempotent |
| evidence gate: draft without evidence free; verify into active without refused; spaces / tab / newline / NBSP / punctuation-only / empty all refused; certificate_url alone ok; born-asserted and backfill INSERT routes gated; expired/revoked successors gated; evidence strip on asserted row refused (freeze); notes edit free; asserted rows not re-judged on config flip | as designed |
| config: flag-only flip honored per category only; malformed value / wrong-shape node at either level / unknown or retired category ("industrial") raise; cross-tenant reads refused under RLS (no SECURITY DEFINER escape); explicit JSON null raises | as designed |
| precondition: evidence-less current active AND current revoked heads refuse the patch; closed history NOTICE-only; flag-only remediation unblocks; wrong-shape config NOTICEd at both levels | as designed |
| renewal queue: enters at exactly N days remaining (60 in, 61 out; opened_on = effective_end − N); lapsed listed; renewal on file quiets in-bracket rows only; lapsed stays despite gapped renewal; leaves the queue at expiry succession; RLS through the view; days 0 / non-integer / overflow refused with the friendly message | as designed |
| end-to-end: `should_charge_tax` honours the asserted evidence-backed exemption at coordinates; succession close-then-insert under deferred constraints lands with evidence, refused without | as designed |

**Current before this: v5.2.1 + v5.4.0-00 through v5.4.0-06 + v5.4.1-01 + v5.4.1-02 + v5.4.2-01 through v5.4.2-08, verified 2026-08-31.** After v5.4.2-08: **82 tables** / **81 policies** / **80 FORCE-RLS** / **357 CHECKs** / **357 FKs** / **10 EXCLUDE** / **59 UNIQUEs** / **251 triggers (183 ENABLE ALWAYS)** / **571 indexes** / **384 functions**; TEMP still revoked. tu.sql **20,094 lines** (pure appends; anchors 337/3600/3679 intact). After v5.4.2-07: **82 tables** / **81 policies** / **80 FORCE-RLS** / **357 CHECKs** / **357 FKs** / **10 EXCLUDE** / **59 UNIQUEs** / **250 triggers (182 ENABLE ALWAYS)** / **571 indexes** / **383 functions**; `has_database_privilege('tally_app', db, 'TEMP') = false`. tu.sql **19,779 lines** (pure appends; anchors 337/3600/3679 intact).

## v5.4.2-08 — A-7 follow-up: ruled surcharge lines, invoices and rules freeze together (CI-038)
`sql/v5.4.2-08-surcharge-line-invoice-freeze.sql` (409 lines, md5 `ebd8b75a…`; reviewed body `f7372b30…` at 399 lines — the delta is ten header-comment lines recording the two contract notes, verified with `diff` on non-comment lines), mirrored into tu.sql (19,779 → **20,094**, pure append; anchors intact). Ryan's directive: land the -07 residual now. Four review rounds grew it into the full closure of the 2.00-on-a-1.00-cap family — each round's fix was re-attacked by both reviewers and the next vector found: **(1)** a ruled surcharge line's `invoice_id` is frozen exactly like its `rate_item_id` (re-parenting onto an out-of-cycle draft freed the meter — Fable's -07 final-pass residual); **(2)** an invoice's `invoice_date` cannot walk a ruled line out of its rule — the NEW date must resolve to the SAME rule row (`enforce_invoice_date_rule_membership`, BEFORE UPDATE OF invoice_date, ENABLE ALWAYS; both reviewers found the vector independently; Codex showed it also blinded the compliance view); **(3)** a rule correction cannot shrink its cycle out from under existing non-void lines, and a rule with lines in its cycle cannot be retracted (retract-then-reassert was the route around the successor check; Codex reproduced 2.00-on-1.00 through a routine cycle-shortening correction; the unlinked-successor and two-hop-chain launderings are blocked by A-1's deferred successor trigger — verified); **(4)** the correction/line-write RACE (Fable: a correction committing between a line's check and its commit orphaned the in-flight line as a READ COMMITTED phantom): `assert_surcharge_line` now holds the governing rule row **FOR SHARE** for the rest of the line writer's transaction, so a correction's close-UPDATE waits behind every in-flight checked line and its orphan/retraction checks — which refuse any isolation level other than READ COMMITTED — see the waited-for lines; a REPEATABLE READ line writer whose rule changed fails with a serialization error and retries. Contract notes: rule corrections/retractions must run under READ COMMITTED; a line written before its rule exists is caught at issuance (verified: a pre-rule 50.00 line refused against the later 1.00 cap at the deferred gate).
**Method.** Fresh-loaded scratch from the committed tu.sql → strict apply ×2 (+ ×2 over a populated scratch) → **battery 173 checks green** (F10 re-parent, F11 date walk, F12 shrink/retract/extension/cap-only) → three live two-session races (in-flight line vs shrink: the correction blocks then refuses, zero orphans; RR line writer vs committed correction: serialization failure; RR correction: refused outright) → mirror → **fresh rebuild** zero init errors, catalog identical to a fresh load of the committed tu.sql + patch (counts above) → patch re-applied over the build clean → battery 173 green on the build.
**Reviews (four rounds, both reviewers, hash-frozen per round: `0f04ee93` → `7acb4dbd` → `cd9abc58` → `f7372b30`; every fix re-attacked).** Final round, both: **"sound enough to mirror"** on `f7372b30…`. Fable ran the race in five orderings (incl. the legit same-cycle correction — no false refusal; no deadlock: line writers hold compatible shared locks, the mutex upsert comes after the FOR SHARE, no ABBA cycle). Codex measured the block (~4s), probed the reverse interleaving (row-lock wait, explicit retry message, no deadlock), verified `tally_app` needs no new grant for FOR SHARE, and confirmed the pre-rule-line direction is closed at issuance.
| test | result |
|---|---|
| strict apply ×2 fresh; ×2 populated; ×1 over the mirrored build; reviewer re-applies | clean, idempotent |
| line freeze: ruled line re-parent (out-of-cycle / in-cycle / CTE / re-parent+re-label) refused; unruled line re-parent free; delete + reinsert works and is checked at the destination; meter swap allowed, attribution moves, both caps hold | as designed |
| date walk: out-of-cycle and cross-cycle (rule-id compared) refused, CTE and combined UPDATEs refused; within-cycle free; unruled invoice free; delete-the-line-then-walk works; replica mode holds | as designed |
| rule freeze: shrink orphaning a line refused; cap-only / extension / shrink-after-void free; retraction with a line refused, after void allowed; unlinked successor and two-hop chain blocked at commit; RR/SERIALIZABLE correction and retraction refused (invalid_transaction_state) | as designed |
| races: in-flight line vs shrink → correction blocks then refuses (zero orphans); RR line writer vs committed correction → serialization failure + retry; correction-first vs line writer → row-lock wait then explicit retry message; legit correction racing a line → no false refusal; no deadlocks either direction | as designed |
| fresh rebuild: init errors / catalog parity / patch re-apply / battery | 0 / identical / clean / 173 green |

## v5.4.2-07 — A-7: regulatory cost-recovery surcharge riders — the Texas Pipeline Safety Fee (Phase 4 Wave 2; CI-038/045; CI-015/121 touched) — Wave 2 complete
`sql/v5.4.2-07-regulatory-surcharge-riders.sql` (1,196 lines, md5 `6a322537…`; the reviewed body is `439d125f…` at 1,189 lines — the delta is seven header-comment lines recording Fable's two LOW residuals, verified with `diff` on non-comment lines), mirrored into tu.sql (18,822 → **19,779**, pure append; anchors intact). `regulatory_surcharge_rules` (rider classification per (rate item, assessment cycle of BILL dates): kind, `cap_per_service`, `excluded_from_tax_bases`, `exempts_state_agencies`; in-place bi-temporal on the A-1 group-2 pattern; one open rule per rate item per bill date and one open `pipeline_safety_fee` rule per tenant per bill date; `regulatory_surcharge_rule_as_of()`), `customers.is_state_agency` (CHECK: government only; ninth `customer_attribute_history` attribute; `customer_is_state_agency_as_of()` at midnight America/Chicago), `invoice_line_item_bases` (CI-045's materialized base composition; guard + issuance gate; an excluded surcharge line is never a base), the surcharge line guard (never `charge_type = 'tax'`; never taxable; 0.00 for a state agency at period end; per-(rate item, meter) cap over positive amounts on non-void invoices, drafts counted, serialised on `regulatory_surcharge_service_locks`; `rate_item_id` frozen on a ruled surcharge line), the two-way taxability refusal (rule vs `rate_item_versions` / `rate_schedule_items`), an INSERT fence on both A-21 ledgers (`enforce_event_written_by_db`, depth < 2 inside the guard; boolean attributes CHECKed), provenance (`invoice_snapshot_references` admits the rules table), `regulatory_surcharge_billing_summary` (security_invoker). Per Kyle D4-1: NO remittance gate, NO billing-window rule.
**Method.** Fresh-loaded scratch → strict apply ×2 → **battery 161 checks green** (inside one transaction; `tally_app` end-to-end; replica mode; deferred gates via `SET CONSTRAINTS ALL IMMEDIATE`) → two-session REPEATABLE READ race (S2 fails with a serialization error; 0.60 billed against 1.00) → pre-seeded scratch (customers before the patch) → apply: one `is_state_agency` history row per customer at `created_at`, re-apply a no-op (×3 by a reviewer) → mirror → **fresh Docker rebuild** zero init errors, catalog identical to a fresh load of the committed tu.sql + patch (counts above) → patch re-applied over the build clean → battery 161 green on the build. Note: the container now runs without a host port mapping (127.0.0.1:5432 belongs to another project's Postgres); every step uses `docker exec`.
**Reviews (fresh-load scratch DBs, strict prelude; the file changed four times during review — both reviewers froze copies and re-verified by hash; round 2 on `439d125f…`).** Fable round 1: HIGH ×4 (a negative draft line lent cap headroom, then was discarded — 6.00 on a 1.00 cap; the issuance gate trusted the snapshot's caller-chosen coordinate — a backdated `recorded_at` hid the rule, a bogus `valid_at` hid the rider's calculation type; `tally_app` INSERT on `customer_attribute_history` / `customer_state_events` with no fence — a direct row cancelled the exemption; the advisory lock serialised writers but not their REPEATABLE READ snapshots — 1.20 on a 1.00 cap), MEDIUM ×2 (session-TimeZone day boundary; two PSF riders each capped), LOW (view reports against the open rule). Codex round 1: CRITICAL ×2 (`UPDATE … SET rate_item_id = NULL` detached a capped line, then 999.00 issued under the label PSF; the same ledger-insert hole), MEDIUM (a rider re-classified to fixed after its base rows were written froze a false composition). Author's own probes: a re-parented draft line kept its base rows; a cited line could shrink under its base; deleting a draft with bases failed on the FK. Round 2 (both reviewers, `439d125f…`): every finding re-run and closed; nothing new; **both "sound enough to mirror"**. Residuals (LOW, stated in the header): the per-tenant PSF EXCLUDE keys on `surcharge_kind`; opposite-order multi-meter writes can deadlock on the mutex rows (a retry, never a breach); a meter change-out mid-cycle resets the cap.
| test | result |
|---|---|
| strict apply ×2 fresh; ×1 over the mirrored build; ×3 over populated (reviewer) | clean, idempotent |
| rules: PSF without cap / not excluded / cycle inverted / cap ≤ 0 / on a taxable rider / on a water rider / backfill change_type / cross-tenant actor / other tenant's rider refused; valid rule stamped + open; overlap refused, adjacent accepted; second PSF rider in the cycle refused; cap edit refused, notes ok; DELETE / TRUNCATE refused; correction close + successor (deferred) → as_of 0.50; superseded-without-successor refused; retraction → no row; as_of NULLs raise, outside cycle none | as designed |
| taxability both ways: taxable / is_a_tax successor version of an excluded rider refused, non-taxable accepted; schedule override true refused, false ok; rule refused while an override says taxable; taxable version on an unruled rider fine | as designed |
| customers: residential state agency refused; 9 initial rows; flag/unflag logged; retype flagged customer refused; as_of before history → earliest; flip → today false, yesterday true; NULL raises; history edit / bogus attribute / 'banana' refused; superuser depth-0 backfill insert allowed; direct app inserts into both ledgers refused, logger still writes; TimeZone-independent (Tokyo / Honolulu) | as designed |
| lines: PSF as tax / taxable / taxable_amount / no meter refused; 4 × 0.25 = cap; 5th and 0.01 refused; negative accepted and lends nothing; date-scoped (pre-cycle bill unruled); second meter own cap; draft discard frees; state agency 0.25 refused / 0.00 ok; government non-agency ok; historical exemption (period ended yesterday refused, today ok); wrong tenant refused; uncapped other-kind rider needs no meter, never taxable; `rate_item_id` null/swap on a ruled line refused, free on an unruled line | as designed |
| bases: FF ← CC ok; FF ← PSF / ST ← PSF refused; fixed charge citing refused; 0 / over / wrong sign refused, partial ok; self / other invoice / duplicate / wrong tenant refused; ST ← FF accepted (tax-on-tax not decided); draft update/delete ok; re-parent with composition refused (both sides); shrink under base / sign flip refused, grow ok; draft discard cascades; TRUNCATE refused | as designed |
| issuance: ST without base refused, with base issues; bases frozen after (I/U/D); moved bill date caught (cap); zero tax line without bases issues; percentage line without base refused; backdated snapshot `recorded_at` / bogus `valid_at` still refused; citing line re-classified to fixed refused; void releases the cap | as designed |
| provenance: cite open rule ok; retracted / other tenant's / unknown table refused | as designed |
| view: total_billed / services / dates; drafts pending; retracted rows absent; app sees only its tenant | as designed |
| `tally_app`: rule insert ok, DELETE denied, cross-tenant insert refused; over-cap / T2 invoice / state-agency line refused; base citing PSF refused, valid base + issuance ok; CREATE TEMP TABLE denied | as designed |
| replica mode: over-cap line, rule edit, bases on issued invoice still refused | as designed |
| catalog: every A-7 guard ENABLE ALWAYS; RLS + FORCE on the new tables; view security_invoker; every A-7 function pinned | as designed |
| fresh rebuild: init errors / catalog parity / TEMP / patch re-apply / battery | 0 / identical / false / clean / 161 green |

## v5.4.2-06 — A-21: account lifecycle state-events, date-effective account attributes, deposit / interest ledger (Phase 4 Wave 2; CI-121/125/129/130/131; CI-077/126 touched)

`sql/v5.4.2-06-account-lifecycle-and-deposits.sql` (1,328 lines, md5 `66c8babf…`), mirrored into tu.sql (17,704 → **18,822**, pure append; anchors intact). `customer_state_events` (written by the lifecycle guard from `customers.status_reason`, which is consumed into the event and cleared; closed reopens only to active; closed refused while a deposit is unsettled; `customer_status_as_of()`), `customer_attribute_history` (eight account attributes incl. autopay and the deposit projection; initial rows at insert; `customer_attribute_as_of()`), `deposit_interest_rates` (effective-dated per tenant, append-only, no-fallback lookup, backdating refused once an accrual is settled), `deposit_waiver_determinations` (CI-129; a §7.45-basis deposit is refused for a customer with a determination in force), `deposits` (basis / instrument / cap on the record; Texas residential cash deposits require the cap; identity frozen; status projected from events), `deposit_events` (the append-only sub-ledger: day-31 cliff, retroactive-to-day-1, contiguous periods, no overlap, rate-in-force, principal-in-force, exact amount, exhaustion horizon, credited-in-full at refund, sticky refund_pending, released = face value), `deposit_balance()` / `deposit_refund_trigger_state()` / `deposits_refund_due` (security_invoker), `customers.deposit_*` as a database-maintained projection, `payments` reconciled + VALID CHECK, `customer_credits.deposit_id` lineage trigger, `account_ledger` enums extended, composite FKs, RLS/FORCE, REVOKE DELETE/UPDATE, **REVOKE TEMP on the database from PUBLIC and `tally_app`**, every guard `ENABLE ALWAYS`; reporting-only backfill (initial state/attribute rows; legacy deposits incl. applied/refunded via synthetic events; payments/credits reconciled; `status_changed_at` stamped).

**Method.** Fresh-loaded scratch → strict apply ×2 → **battery 141 checks green** (inside one transaction; `tally_app` end-to-end: post → accrue across a rate change → apply → credit → refund; status change; TEMP denied; view isolation) → pre-seeded scratch (customers in every deposit_status, an is_deposit payment with NULL status, a non-deposit payment with a status, a deposit_refund credit) → apply: scalars project, legacy rows updatable, re-apply a no-op → mirror → **fresh rebuild** zero init errors, catalog identical to the patched scratch (79 tables / 237 triggers, **170 ENABLE ALWAYS** / 344 CHECKs / 345 FKs / 8 EXCLUDE / 78 policies / 77 FORCE RLS / 555 indexes / 56 UNIQUEs; `has_database_privilege('tally_app', db, 'TEMP') = false`) → patch re-applied over the build clean → battery 141 green on the build.

**Reviews (fresh-load scratch DBs incl. pre-seeded, strict prelude; four file revisions during review, both re-loaded by hash).** Codex round 1: CRITICAL (a deposit consumed by the final bill could never be settled — "accrue to the return date" with nothing held), HIGH (legacy applied/refunded scalars orphaned and frozen by the projection guard), MEDIUM (no terminal status on full application). Fable round 1: CRITICAL ×2 (**`pg_trigger_depth() < 2` is not a privilege boundary — `tally_app` reached depth 2 with a pg_temp trigger function and rewrote every projection**; the view was superuser-owned and bypassed RLS), HIGH ×2 (the exhaustion dead end again; NOT VALID CHECKs froze every legacy offending row), MEDIUM ×4 (stale reason reused; same-instant ordering; no attribute rows for new customers; backdated rate silently invalidated settled accruals), LOW ×3 (backfill stamp no-op; refund_pending not sticky / released unchecked; deposit on a closed customer — noted). Codex round 2/3: HIGH (exhaustion ≤ 30 days + a pre-exhaustion accrual blocked the zero refund), MEDIUM (apply after refund_initiated). **All fixed by mechanism** (D-2026-08-28-34…-43): accrual horizon = min(return, exhaustion); status `applied` + zero refund; TEMP revoked (no owned table, no function, no trigger → no route to depth 2); security_invoker; reason consumed into the event; identity `seq`; initial attribute rows; backdated-rate guard; legacy reconciliation instead of NOT VALID; sticky refund_pending; released amount; exhausted-within-30-days accrual refusal. Round 2 (Fable) / round 4 (Codex): both "sound enough to mirror" on md5 `66c8babf…`, each with a boundary matrix of the day-30/31 and exhaustion rules; Fable exhausted the TEMP fence (CREATE TEMP/TABLE/FUNCTION/TRIGGER/RULE/EVENT TRIGGER/ALTER … DISABLE TRIGGER all denied; DO blocks run at depth 0).

| test | result |
|---|---|
| strict apply ×2 fresh; ×1 over the mirrored build; ×2–3 after committed rows (reviewers) | clean, idempotent |
| lifecycle: initial event at insert; change without reason; with reason (stamp server''s, event logged, reason/actor cleared); cross-tenant actor; closed → collections; closed → active; edit/delete/blank-reason event; stale reason not reused; three transitions in one batch → as_of correct; reason on a non-status update dropped | as designed |
| attributes: delivery method + hold → 2 rows; as_of before/now; autopay enrol/disable; edit history; 8 initial rows for a new customer | as designed |
| rates: as_of 0.02 / 0.03; before history / other tenant raise; edit; duplicate date; cross-tenant created_by; backdated after a settled accrual refused; future accepted; accrual amount 200×0.02×31/365 = 0.34 | as designed |
| waivers + deposits: FV waiver without certification; recorded; §7.45 and additional-trigger deposits refused for a waived customer; §366 allowed; after expiry allowed; TX residential without cap; principal > cap; cap_binding with principal < cap; non-deposit source payment; legacy_unknown insert; born refunded; non-cash without reference; bond recorded; cross-tenant customer; posted event by the DB + customer projection + deposit_status history; identity frozen; direct status write; notes ok; direct customers.deposit_amount write; hand-written posted; DELETE; close with deposit held; payment is_deposit without status; credit deposit_refund without deposit_id | as designed |
| sub-ledger: accrual on day 20; first period not from posting; spanning the rate change; wrong rate; wrong amount; period ending on/after effective_on; Jan 10..Feb 28 = 0.55; gap; overlap; Mar 1..31 @0.03; total 1.06; apply inside a settled period; apply Apr 10 → partial_applied / projection 150; spanning the application; over-remainder; Apr 1..9 on 200, Apr 10..30 on 150; over-credit; refund without accrual to the return date; accrue May; refund with uncredited interest; credit all; wrong refund amount; refund_initiated + refunded → refunded / projection; event after refund; edit/delete event; then the customer closes; **day 30 refund (no interest) vs day 31 (accrual from day 1, 0.15 + 0.02)**; accrual then refund at 30 days; bond: accrual refused, refund refused, wrong release amount refused, released; cash release refused; event before posting; ledger link of another customer; deposit_interest ledger type; **exhaustion**: day 5 → status applied, accrual refused ("no interest is owed"), zero refund settles; day 45 → zero refund refused until accrued to the day before exhaustion (0.74) and credited; applied-unsettled blocks closure; refund_initiated then applied_to_balance refused | as designed |
| CI-131: twelve clean bills → trigger met, in the view; an overdue 13th → not; §366 never; inactive customer → in the view | as designed |
| replica mode: direct status write, event edit still rejected; `tally_app` end-to-end; DELETE event denied; rate insert ok / update denied; sees only T1; op2: view shows no T1, CREATE TEMP TABLE denied, no T1 rows, cannot post on a T1 customer | as designed |
| seeded backfill: held / applied / refunded / refund_pending scalars → legacy deposits + events; payments reconciled; credit linked; status_changed_at stamped; legacy rows updatable; legacy applied settled with a reason and the customer closed; re-apply no-op | as designed |
| fresh rebuild: init errors / catalog parity / TEMP revoked / patch re-apply / battery | 0 / identical / false / 0 errors / 141 green |

## v5.4.2-05 — A-20: read/bill exception queue and validation-state substrate (Phase 4 Wave 2; CI-112/113/115/023; Kyle D14-1)

`sql/v5.4.2-05-read-and-bill-exception-substrate.sql` (1,081 lines), mirrored into tu.sql (16,811 → **17,704**, pure append; anchors intact). New `read_validation_exceptions` (CI-112 queue: born open, resolved once with a disposition / reason / resolver / server time, frozen after; over-cap rows resolve only by override or field order), `invoice_exceptions` (CI-115 queue with table #35's routing outputs; resolved/overridden with reason, frozen; `blocks_delivery` frozen at insert), the read gate `enforce_read_exception_gate` (no open exception on any step into approved/released/locked; `validated_at` server-stamped on the first billable entry and frozen; validated-read facts frozen), the D14-1 counter on `meters` (`consecutive_estimate_count` / streak start / last validated actual, maintained only by the gate — `pg_trigger_depth` guard — and equal to `consecutive_estimate_state()` by construction: validated estimates dated after the latest-dated validated actual), the auto-raised `consecutive_estimate_over_cap` exception (`max_consecutive_estimates()` from tenant settings, default 3), `billing_run_meters` gates for open exceptions and `meter_master_incomplete_reasons()` (CI-023), the `invoices` pre-delivery gate (no pending/sent/`sent_at`/`delivery_confirmed_at` with an open blocking exception), `invoice_events` lineage (enum + 3), tenant-bound composite FKs (new UNIQUEs on meters/meter_readings/service_orders) and same-tenant user/anomaly checks, RLS + FORCE, `REVOKE DELETE`, every guard `ENABLE ALWAYS`. Backfill: `validated_at` stamped on historical billable reads (stray values on non-billable reads cleared), counter derived from the same function, three reporting NOTICEs, never a refusal.

**Method.** Fresh-loaded scratch → strict apply ×2 → **battery 154 checks green** (inside one transaction; `tally_app` end-to-end for both queues) → pre-seeded scratch (mixed history incl. same-day estimate+actual, back-dated actual, excluded-after-approval, stray `validated_at`, cap-0 tenant) → apply: stored = derived on every meter, NOTICEs, re-apply a no-op → mirror → **fresh rebuild** zero init errors, catalog identical to the patched scratch (73 tables / 213 triggers, **146 ENABLE ALWAYS** / 316 CHECKs / 324 FKs / 7 EXCLUDE / 72 policies / 71 FORCE RLS / 531 indexes / 50 UNIQUEs) → patch re-applied over the build clean → battery 154 green on the build.

**Reviews (fresh-load scratch DBs incl. pre-seeded, strict prelude, two rounds each; the file changed four times between rounds and both re-loaded).** Round 1 — Fable: CRITICAL (backfill aborted on a same-day estimate+actual), HIGH ×2 (the rework loop approved→pending→approved recounted one estimate to the cap; an exception raised after approval was not gated into released/locked), MEDIUM ×2 (stored ≠ derived after exclusion and after a back-dated actual; the backfill NOTICE raised on a cap < 1), LOW ×2 (INSERT skipped the reviewed_* checks; estimates pending together never auto-raised). Codex: CRITICAL (void_released → released_to_billing bypassed the gate), HIGH (derive dropped excluded reads), MEDIUM (cross-tenant `resolved_by`/`raised_by`/`assigned_to`/`anomaly_id`), then in round 2 a second CRITICAL against the first rework: a back-dated actual validated after in-streak estimates reset the streak and let five estimates pass a cap of 3. The author's own passes found: post-approval edits to `is_estimated`/register/date desyncing the counter; the backfill's trigger toggle failing on queued deferred-FK events; the v5.2.1 meters triggers breaking under the strict prelude inside the backfill. **All fixed by mechanism** (D-2026-08-28-25…-33): the streak is now defined once — validated estimates dated after the latest-dated validated actual — and the gate, the derivation and the backfill all use it. Round 2 — both "sound enough to mirror"; Fable wrote an independent battery of the date-bounded rule (chained back-dates, same-day actual, concurrent estimate + back-dated actual) and Codex re-ran all its repros incl. chained back-dating.

| test | result |
|---|---|
| strict apply ×2 fresh; ×1 over the mirrored build; ×3 after committed rows (reviewers) | clean, idempotent |
| read exception: born resolved / meter or tenant mismatch / duplicate open rule / resolve without reason / field order missing or other meter / replacement = same read / identity edit / edit resolved / DELETE / unknown rule / cross-tenant raised_by or resolved_by | each rejected; notes+severity edit on open ok |
| read gate: approve or reviewed_clean with open exception; reviewed_with_exception without a row (UPDATE and INSERT); approve after resolve; exception raised after approval blocks released_to_billing; exception on locked/void_released read; void_released → released_to_billing with an open exception | as designed |
| billing_run_meters: billed against open-exception read; billed on incomplete master (no pressure class / elevated without factor / no rollover or dials); skipped outcomes; complete → billed | as designed |
| counter: actual approved → 0 + last; estimates → 1, 2 (RF-collision counts); 3rd insert auto-raises; approve refused; resolve as estimate_accepted refused; override → 3; 4th → field order → 4; secondary register / excluded-before-approval / failed actual do not move it; validated actual → 0; direct writes to the three columns rejected (also replica mode); rework loop counts once; exclusion after validation keeps the count; back-dated actual does not clear later estimates and the next estimate is refused at cap; latest-dated actual clears; estimate dated before the last actual uncounted; three pending together → third auto-raises; cap 1 born-approved refused; cap 0 raises; default 3; cap lowered after insert → refused until an operator raises + overrides; stored = derived asserted after every step | as designed |
| validated-read freeze: is_estimated / register_type / meter_id / reading_date after approval; caller-supplied validated_at | rejected / replaced |
| invoice exceptions: blocking on draft → `exception_raised` event; born resolved / tenant or run mismatch / duplicate open criterion / carry-forward without link / flip blocks_delivery / resolve without reason / cross-tenant assigned_to or resolved_by / DELETE / bogus criterion or queue / blank routing_reason | each rejected |
| pre-delivery gate: draft→pending, held→pending blocked; override with reason → `exception_overridden` event; second blocking criterion still blocks; resolve → pending ok; pending→sent and `sent_at` blocked by a new blocking row; resolve → sent; blocking row on a delivered invoice rejected, non-blocking ok; non-blocking never gates; draft delete cascades; invoice_events append-only, old types valid | as designed |
| `tally_app`: raise/resolve read exception; estimate insert (auto-raise path) and approval (counter path); raise + override invoice exception and release; DELETE denied; op1 sees only T1; op2 sees nothing of T1 and cannot raise on it | as designed |
| backfill on seeded history: same-day tie / back-dated actual / excluded-after-approval / stray validated_at / cap-0 tenant | stored = derived on every meter; NOTICEs; re-apply no-op |
| fresh rebuild: init errors / catalog parity / patch re-apply / battery | 0 / identical / 0 errors / 154 green |

## v5.4.2-04 — A-3: invoice calculation snapshots, Option B (Phase 4 Wave 1; CI-015)

`sql/v5.4.2-04-invoice-calculation-snapshots.sql` (722 lines), mirrored into tu.sql (16,245 → **16,811**, pure append; anchors 337/3600/3679 intact). New `invoice_calculation_snapshots` (one per invoice, composite-FK'd to `invoices(id, tenant_id)` — new UNIQUE on invoices; the run's `(valid_at, recorded_at)` pair; `snapshot_schema_version` with an enumerated key contract `v1` enforced by `validate_calculation_snapshot()`; `formula_version`; eight JSONB sections mirroring CI-015's input list; GENERATED sha256 `content_hash`), `invoice_snapshot_references` (provenance citations into the seven A-1 tables, verified open at the snapshot's `recorded_at`), the DEFERRABLE `enforce_invoice_has_snapshot` completeness gate on `invoices` (draft/held → void exempt), immutability guards (UPDATE never; INSERT/DELETE only while the parent is draft/held; cascade on draft delete), RLS + FORCE, `REVOKE UPDATE` from `tally_app`, every guard `ENABLE ALWAYS`.

**Method.** Scratch DB fresh-loaded from the committed tu.sql → strict apply (`SET search_path = ''; SET check_function_bodies = on;`) twice, and again over the mirrored fresh build → **battery 90 checks green** (run inside one transaction so `SET LOCAL ROLE tally_app` takes effect) on the scratch DB and again on the fresh build → four two-session races (issue vs snapshot delete / line edit / delete-then-issue / citation insert) each rejecting exactly one side, no deadlock → **fresh rebuild** from `postgres/Dockerfile`: zero init errors, catalog identical to the patched scratch (71 tables / 201 triggers, **134 ENABLE ALWAYS** / 294 CHECKs / 308 FKs / 7 EXCLUDE / 70 policies / 69 FORCE RLS / 517 indexes / 46 UNIQUEs).

**Reviews (fresh-load scratch DBs, strict prelude, two rounds each).** Round 1 — Fable: CRITICAL ×2 (`SET search_path = ''` on the new functions made the first RLS policy evaluation call the unqualified v5.2.1 helpers `get_user_tenant_id()`/`is_platform_admin()` — `tally_app` could not write a snapshot or issue an invoice at all; a two-session race let an invoice commit as issued with its snapshot deleted / a line edited / a citation added), HIGH (`void_invoice()` on a held invoice demanded a snapshot), MEDIUM (amounts compared after a `numeric(12,2)` cast — `20.004` matched `20.00`; string amounts accepted), LOW ×2 (contract text; `CREATE TABLE IF NOT EXISTS` does not migrate an FK change) + a cascade addendum (replica-mode draft delete orphans a snapshot — accepted, noted). Codex: the same CRITICAL (search_path/RLS), everything else sound. The author's own second pass found the draft-delete FK block. **All fixed by mechanism** (D-2026-08-28-16…-23). Round 2 — both: "sound enough to mirror"; Fable re-ran every round-1 repro; Codex ran the races live with `clock_timestamp()` blocking proof and chained the void exemption (void is terminal; dead end).

| test | result |
|---|---|
| strict standalone apply on a fresh-loaded scratch, ×2; over the mirrored fresh build ×1; after committed post-patch rows (both reviewers) | clean, idempotent |
| valid `v1` snapshot on a draft; second snapshot; UPDATE (content, notes); `content_hash` write; `captured_at` forgery | ok; unique violation; rejected ×2; rejected; replaced by `now()` |
| unknown/malformed schema version; missing keys in every section incl. nested `items[]`/`reads[]`/`line_items[]`; WNA-when-applied keys; non-boolean `applied`; non-array/non-object sections | each rejected with the key named |
| period / customer / billing_run / tenant mismatch; future `recorded_at`; blank `formula_version` | each rejected |
| `line_items` missing a line, wrong amount, another invoice's line, duplicate citation, `20.004` vs `20.00`, amount as JSON string | each rejected |
| provenance: open version / active exemption cited; duplicate; cross-tenant; nonexistent; unknown `source_table`; tenant mismatch; UPDATE; row not yet asserted at the coordinate; row closed before it; pending (draft) exemption | as designed (draft and closed rows are not citable) |
| issuance: with snapshot; without; held without; stale (line edited) → delete + re-snapshot → issue; period changed after snapshot; new invoice draft → lines → snapshot → pending in one batch; direct INSERT as pending | as designed |
| after issuance: DELETE snapshot / INSERT+DELETE citation / TRUNCATE ×2; `void_invoice()` keeps the snapshot; voided snapshot DELETE; snapshot for a legacy already-issued invoice; `void_invoice()` on a held invoice without snapshot | rejected ×5; kept; rejected; rejected; allowed |
| replica mode: UPDATE snapshot; issue without snapshot | both still rejected |
| `tally_app`: no UPDATE privilege; no context → 0 rows; op1 sees only T1 on both tables; cannot write a T2 snapshot; **end-to-end draft → snapshot → citation → issue as tally_app**; cannot delete the issued snapshot; op2 sees only T2 | as designed |
| draft invoice DELETE with snapshot + citation cascades; issued invoice DELETE still rejected (A-4) | as designed |
| two-session races A/B/C/D (author; Fable both orderings; Codex with blocking timings) | exactly one side rejected each time; no deadlock |
| fresh rebuild: init errors / catalog parity / patch re-apply / battery | 0 / identical / 0 errors / 90 green |

## v5.4.2-03 — A-1: bi-temporal transaction-time substrate (Phase 4 Wave 1; CI-001/002/005/011; Kyle R-9…R-17)

`sql/v5.4.2-03-bitemporal-substrate.sql` (1,909 lines), mirrored into tu.sql (14,499 → **16,245**, pure append; anchors 337/3600/3679 intact). Header/version split for `rate_schedules` / `wna_zones` / `rate_items` (new `rate_schedule_versions`, `wna_zone_versions`, `rate_item_versions`); in-place `recorded_at`/`recorded_until` + closing-event columns on `rate_schedule_items`, `franchise_fee_rules`, `customer_tax_exemptions`, `wna_monthly_adjustments`; three table-wide UNIQUEs → open-rows exclusion/partial constraints; seven two-axis `*_as_of()` lookups; `should_charge_tax` / `get_partial_period_policy` re-issued on both axes; `get_effective_rate` and `archive_rate_item_history` disabled; `rate_item_history`/`_archive` retired read-only; six CASCADEs stripped; ten tables join the CI-014 set; every new guard `ENABLE ALWAYS`. Self-verifying preconditions refuse `industrial` exemptions, unverified asserted exemptions, unapproved non-pending WNA rows, `superseded` franchise rows, archived rows without an expiry, `expired`/`archived` schedules.

**Method.** Fresh container from the committed v5.4.2-02 build → pre-patch seed (2 tenants, schedule active + draft, zone, 3 rate items incl. 3 `rate_item_history` brackets, override, franchise rule, exemptions active/pending/**industrial**, WNA approved/pending, meter, draft invoice line) → strict apply refused on the `industrial` row (R-13) → re-keyed → strict apply (`SET search_path = ''; SET check_function_bodies = on;` prelude, `-1`) clean → applied again twice, and a fourth time after committing post-patch rows (Fable H7): all zero errors. **Battery: 166 checks green** on that container (backfill of all three history cases; guards; corrections/retractions/successions; R-9/R-11/R-12/R-13/R-14/R-17 rules; RLS as `tally_app` for two tenants; replica-mode bypass; every review finding). **Fresh rebuild** from `postgres/Dockerfile`: zero init errors; catalog identical to the patched container (69 tables / 194 triggers, **127 ENABLE ALWAYS** / 283 CHECKs / 302 FKs / **7 EXCLUDE** / 68 policies / 67 FORCE RLS / 333 functions / 507 indexes); the patch file re-applied over the mirrored build: zero errors; an 18-check functional smoke set on the fresh build green (the 166-battery needs pre-patch seed rows, so it runs on the upgrade path only — recorded, not hidden).

**Reviews (fresh-load scratch DBs, strict prelude, two rounds each).** Round 1 — Codex: CRITICAL (cross-entity `supersedes_id` / table-wide successor check on 6 of 7 tables — reproduced: a zone silently lost its current assertion under a "superseded" label), MEDIUM (caller-forgeable `recorded_at`). Fable: CRITICAL ×2 (caller-supplied transaction time on both axes; post-patch `backfill` inserts as a born-closed door), HIGH ×7 (lineage unvalidated; revoke-beside-active kept a customer exempt; R-9 bracket shift; R-17 bypass via retract-then-`initial`; retracted rows gaining successors; drafts satisfying "superseded"; re-apply broken by a post-patch row), MEDIUM ×5 (headers unreconciled with archive; version rows not tenant-bound; `should_charge_tax` definer leak; `get_correction_rate_date` unpinned; free-hand stamps), LOW ×5. **Every CRITICAL/HIGH/MEDIUM fixed** (DECISION-LOG D-2026-08-28-02…-12). Round 2 — both: "sound enough to mirror"; every round-1 repro re-run and rejected; residuals taken (N4 successor-retracted-in-txn, M1b archived terminal on all headers, N7/timing COMMENTs) or recorded (raw version bump; N anomalies per bracket; draft-header versions assert immediately; fan-out of `supersedes_id`).

| test | result |
|---|---|
| strict standalone apply on seeded v5.4.2-02 container; then ×3 more (one after committed post-patch rows) | clean, idempotent |
| R-13 precondition with a seeded `industrial` exemption | refused with count; clean after re-key |
| backfill: schedule/zone → one `backfill` version at `created_at`; rate item no-history → live row; closed+open brackets → two rows; all-closed → bracket + live row from `max(end_date)+1` | as designed (7 checks) |
| in-place edit / DELETE / TRUNCATE / born-closed / close without reason / close with content change / overlap / correction without reason / successor of open predecessor | each rejected |
| caller-supplied `recorded_at` (insert, draft→asserted) and `recorded_until` (close) | replaced by `now()`; `backfill` insert rejected |
| cross-entity, cross-tenant, retracted-predecessor `supersedes_id`; draft or retracted successor at commit | each rejected |
| correction: as_of at `now()` → corrected; at `now() − 1µs` and at last year → original; closed row frozen; FKs untouched | as designed |
| R-9: valid-time-dated service change; shifted-bracket correction; retract-then-`initial`/`succession` re-tag | each rejected; same-service succession accepted |
| R-17: basis missing / basis without change / illegal basis; legitimate correction on a billed schedule | rejected ×3; anomalies row with `invoices_affected = 1` |
| headers: identity frozen; version +2; DELETE/TRUNCATE; stale token → `serialization_failure`; current token → 2 | as designed |
| R-14: born draft; activate without content; draft/archived not assignable; archive reasons; archive with open unexpired version; archived accepts no versions; archived terminal (all three headers) | as designed |
| R-11: approve needs approver; frozen after; forward-only; draft beside live month; approve-while-open rejected; HDD restatement → 0.94 now / 0.95 at original bill time | as designed |
| R-12/13: DEFAULT pending; `industrial` rejected; activate needs verifier; asserted row frozen; in-place revoke rejected; revoke-beside-active rejected (exclusion); revocation as succession → exempt May, taxed August, still exempt at pre-revocation knowledge | as designed |
| RLS as `tally_app`: no context → 0 rows; operator → own rows; cross-tenant insert rejected; no DELETE; retired tables read-only; tenant-2 operator cannot see tenant-1 exemption through `should_charge_tax` | as designed |
| `session_replication_role = replica` | guards still fire |
| fresh rebuild: init errors / catalog parity / patch re-apply / 18-check smoke | 0 / identical / 0 errors / green |

## v5.4.2-02 — A-4 follow-up: void_invoice() hardened, direct-void gated, guards ENABLE ALWAYS

Triggered by two post-landing assessments of v5.4.2-01 (Fable, Codex) that Ryan requested. **New verification contract, applied to this patch and to every patch from here on:** the patch file must apply cleanly with `SET search_path = ''; SET check_function_bodies = on;` prepended — i.e. without the Docker preamble. v5.4.2-02 does (applied three times that way: scratch container, live container, fresh build); the v5.4.2-01 patch file, as a control, does not (fails at `void_invoice()` compile). Fresh rebuild from `postgres/Dockerfile`: **zero init errors**. Catalog deltas vs -01: none except `tgenabled` (9 → **80** ENABLE ALWAYS) and `void_invoice()`'s `proconfig` (NULL → `search_path=public, pg_temp`); the `enforce_invoice_immutable` trigger now fires on INSERT too. Both reviewers fresh-loaded with the strict prelude; Fable's round found the void gate sat below the draft/held early-return and missed INSERT (fixed, trigger re-created `BEFORE INSERT OR UPDATE OR DELETE`); Codex's round found the header claimed this document was already corrected before it was (it is now). Battery: 89 checks, green on the fresh build.

| test | result |
|---|---|
| strict standalone apply (`search_path = ''`, `check_function_bodies = on`), twice | clean, idempotent |
| same prelude against the v5.4.2-01 patch file (control) | `relation "invoices" does not exist` at `void_invoice()` compile |
| `void_invoice()` diff vs the -01 issue | only the `SET search_path` clause + 11 relation / 2 function qualifications (both reviewers diffed it) |
| `void_invoice()` with `SET search_path = ''` (tried first) | breaks at runtime inside `get_user_tenant_id()` (`users` unqualified, v5.2.1 helper) — hence `public, pg_temp` |
| definer hijack: caller's path `evil, public` with `evil.now()` / `evil.is_platform_admin()` | -01 body: cross-tenant void succeeded (Fable repro); -02 body: `Cross-tenant access denied` / `voided_at` real |
| `void_invoice()` end to end on sent / pending / held invoices | status void, `voided_at` stamped, billed charge reverted, `void_reversal` ledger row, `voided` event, GUC `false` after |
| direct `UPDATE … SET status='void', voided_at=now()` on sent / pending / **held** / **draft**; `INSERT … status='void'` | each rejected (`set by void_invoice() only`) |
| same direct void with `SET LOCAL app.void_operation='true'` | allowed — documented caller-settable carve-out (AC-12) |
| all -01 rules (frozen columns, backward transitions, line items, ledger, payments, adhoc, credits, CI-014 set) | unchanged, 86 earlier checks still green |
| `SET LOCAL session_replication_role = replica` (superuser): DELETE customer, UPDATE posted payment, DELETE sent invoice, TRUNCATE payments | each still rejected (previously bypassed on 68 of 77 guards) |
| `tgenabled = 'A'` count | 80 = 77 v5.4.2-01 guards + `enforce_pga_reconciliation_immutable` + the two `tenant_configuration_history` guards |
| `tally_app`: `SET session_replication_role` | permission denied (non-superuser) |

## v5.4.2-01 — bill immutability, append-only ledger, no hard deletes (Phase 4 Wave 1, A-4)

Fresh rebuild from `postgres/Dockerfile`: **zero init errors**; both reviewers (Fable, Codex) also fresh-loaded tu.sql + patch into throwaway containers and applied it twice (idempotent). **Correction (v5.4.2-02):** the original sentence here said "`search_path = ''` clean" — that was false. The re-issued `void_invoice()` in section 5 carried eleven unqualified relation references and compiled only because `postgres/00_preamble.sql` sets `check_function_bodies = off`; the patch file itself fails a standalone apply under `search_path = ''` with default body checking (control re-run confirmed: `ERROR: relation "invoices" does not exist`). Every fresh-load — mine and both reviewers' — went through the Docker image and inherited the preamble. Fixed by v5.4.2-02; the strict prelude is now part of the verification method below. No new tables/CHECKs/indexes/FKs — this patch is triggers and privileges: +77 triggers (33 tables × `no_hard_delete` + `no_truncate` from one generic function; three more `no_truncate` twins; eight table-specific guards), 9 of them `ENABLE ALWAYS`; `REVOKE DELETE` from `tally_app` on the 33 protected tables, `REVOKE UPDATE` on `account_ledger`/`invoice_events`, `REVOKE UPDATE, DELETE` on `pga_monthly_reconciliations`/`tenant_configuration_history`; `void_invoice()` re-issued with a `set_config('app.void_operation','false',true)` before `RETURN`. Battery: 83 checks, all green on the iteratively-patched container and again on the fresh build.

| test | result |
|---|---|
| draft / held invoice: edit totals, edit/add line items; held → pending | allowed |
| pending → held, pending: edit total; sent → draft | rejected (backward / frozen) |
| sent: amount_due, due_date, customer_id, pdf_url (once set), tax_breakdown, `id` | each rejected, column named in the message |
| sent: status → void without `voided_at`; `voided_at` set without status void | rejected both ways |
| sent: amount_paid/balance/status=partial, dunning_stage, late_fee_*, delivery_*, notes, metadata | allowed |
| sent: UPDATE / INSERT / DELETE line item; move a draft line onto a sent invoice | rejected |
| DELETE sent invoice, DELETE pending invoice, TRUNCATE invoices CASCADE, UPDATE/DELETE invoice_events | rejected |
| DELETE draft invoice | allowed; its line items and events cascade (0 left) |
| DELETE draft invoice with a billed adhoc charge attached | rejected (review fix — `fk_adhoc_invoice` is SET NULL) |
| `void_invoice()` on sent and on pending invoices | succeed under all new guards; status void, `voided_at` stamped; billed charge reverted to pending with `voided_from_invoice_id` |
| after `void_invoice()`: `current_setting('app.void_operation')`; un-bill an UNRELATED billed charge in the same transaction | **`false`**; **rejected** (review fix — previously `true` / allowed) |
| ~~sent: direct void with `voided_at` set~~ | *was accepted in -01 (assessment finding) — gated in v5.4.2-02* |
| void: un-void, change void_reason_code | rejected; notes allowed |
| account_ledger UPDATE / DELETE / TRUNCATE | rejected |
| payments: pending edit amount → posted; posted: amount, check_number, `id`, → pending | allowed; each rejected |
| payments: posted apply, → nsf; nsf → posted, change nsf_date; DELETE | allowed; rejected |
| payment inserted with DEFAULT status | `posted` — frozen immediately (Codex finding; rationale corrected, AC-11) |
| invoice_applications: change amount, reversed_by without reversed_at, re-stamp reversal, DELETE | rejected; notes + one reversal stamp allowed |
| adhoc_charges: pending edit amount → billed; billed: amount, description, repoint `billed_on_invoice_id`, → pending/void without GUC | allowed; each rejected |
| adhoc_charges: reverted-to-pending edit, pending → void, void → pending, DELETE | allowed, allowed, rejected, rejected |
| customer_credits: original_amount, source_reference; apply; → voided; voided → active; DELETE | rejected; allowed; allowed; rejected; rejected |
| DELETE customer / service_location / tenant; TRUNCATE meters CASCADE | rejected (cascade hits the first protected child) |
| `tally_app` privileges (`has_table_privilege`) | no DELETE on protected tables, no UPDATE on account_ledger/invoice_events; import_staging untouched; invoices keep DELETE for the draft exception |
| full patch re-applied on top of itself | idempotent, zero errors |

## v5.4.1-02 — tenant_configuration_history + time-aware get_partial_period_policy() (Phase 2 item 2.4)

Fresh rebuild from `postgres/Dockerfile`: **zero init errors** (both reviewers also fresh-loaded tu.sql + patch into throwaway databases before the mirror — clean). New table `tenant_configuration_history` (append-only, RLS + FORCE, identity `seq` tiebreaker), recorder trigger on `tenants`, immutability + TRUNCATE + source-guard triggers, backfill, and `get_partial_period_policy(uuid, timestamptz)` replacing the dropped one-arg form (only the two-arg signature exists in the catalog). Counts delta vs -01: +1 table, +1 policy, +5 CHECKs, +4 triggers, +3 indexes, +2 FKs.

| test | result |
|---|---|
| tenant INSERT (default settings `{}`) | 13 `onboarding` rows, one per policy key; `donation_program_name` recorded as JSON `null` |
| UPDATE two policy columns + add a settings key | exactly 3 `trigger` rows with old/new |
| UPDATE `name` only / numeric no-op (`5` on `5.00`) | 0 rows |
| nested change inside `settings.estimation` | 1 row, whole sub-object before/after |
| UPDATE / DELETE / TRUNCATE on history | each rejected (`enforce_tenant_configuration_history_immutable`) |
| manual row with `old_value = new_value` / unknown `config_key` / bogus `default_partial_period_policy` value / direct insert claiming `change_source='trigger'` | each rejected on its named CHECK or guard |
| history Jan=prorated, Jun=charge_both; as-of March / June 15 / now | prorated / charge_both / charge_both |
| two changes to one key in one transaction | latest wins (`seq DESC`) |
| `p_as_of` before the tenant's first row | **NULL** (no live fallback — review fix) |
| `p_as_of = NULL` | **RAISES** (review fix) |
| schedule override set | override wins regardless of date |
| unknown rate schedule | NULL |
| old one-arg signature | "function does not exist" |
| backfill on a simulated pre-existing tenant (trigger disabled, `created_at` 2025-01-01) | 13 rows at 2025-01-01 with the approximation `change_reason`; re-run inserts 0 |
| RLS as `tally_app` | sees own tenant's rows only; own-tenant UPDATE records with `changed_by` = GUC user; cross-tenant manual insert rejected |
| full patch re-applied on top of itself | idempotent, zero errors |

## v5.4.1-01 — factual-defect hardening, set 1 (Phase 2 items 2.1/2.2/2.3/2.5/2.6 + v5.4.0-06 review carryover)

Fresh rebuild from `postgres/Dockerfile`: **zero init errors**. First attempt FAILED — `CREATE EXTENSION IF NOT EXISTS btree_gist` without `WITH SCHEMA public` under tu.sql's `search_path = ''` ("no schema has been selected to create in"); masked all session by the iteratively-patched container's default search_path. Fixed in both the patch and the mirror before commit. All 11 new constraints, 5 new triggers, `import_jobs.idempotency_key` NOT NULL, and `meter_readings.location_id` confirmed in the catalog on the fresh build. Counts delta vs -06: +7 CHECKs, +1 EXCLUDE, +5 triggers, +3 indexes (1 UNIQUE, 1 EXCLUDE-backing, 1 partial), +2 FKs.

| test | result |
|---|---|
| 2.1 `final_read` order with no customer/location/meter | rejected (`service_orders_final_read_referents_check`) |
| 2.2 csv import, no key supplied | `idempotency_key` derived `f.csv:abc:preview` by trigger before insert |
| 2.3a landlord A→B then B→A | rejected (`landlord_customer_cycle`) |
| 2.6a second open deployment, same meter | rejected (`meter_deployments_no_overlap_excl`) |
| 2.6a closed range overlapping a closed range | rejected (EXCLUDE) |
| 2.6a `removal_date < install_date` | rejected (`…_removal_after_install_check`) |
| 2.6a same-day close + reopen (half-open) | allowed; `sync_meter_deployments` inactive→active round-trip passes |
| 2.6a Pattern A reactivation with stale `start_date` | rejected inside `sync_meter_deployments` (AC-1) |
| 2.6b read inside deployment #1 / on the boundary day / before any deployment | L1 / L2 / `meters.location_id` fallback — all as documented |
| 2.6b caller-supplied `location_id` | passes through; bogus value rejected by FK |
| 2.6b move deployment after the read | read's `location_id` unchanged (snapshot) |
| 2.6b same-day pull A → reinstall B: `removal` read / `regular_cycle` read / `final_read` with no move | A / B / A (review fix M2) |
| carryover `low=-5, medium=0` | rejected (`…_low_positive_check`) |
| carryover negative `actual_gas_cost` / `pga_recovered_revenue` | each rejected on its named CHECK |
| carryover negative `monthly_variance` (over-recovery) | allowed (signed by design) |
| full patch re-applied on top of itself | idempotent, zero errors |

Two independent adversarial reviews (Fable + Codex) on 2.6 + carryover before the mirror; consensus finding (in-place `meters.location_id` edit on an active meter leaves deployment history stale) recorded as APPLICATION-CONTRACTS AC-7 and as the leading reason CI-027 stays partial. Header's CI-032 grade corrected (register says partial, not enforced).

## v5.4.0-06 — PGA set (backlog item 14; ruling D3D-1) — Phase 1 complete

Two new tables: `pga_monitoring_settings` (tenant-overridable thresholds, one row per tenant, mutable, column defaults 10.00/20.00) and `pga_monthly_reconciliations` (immutable input-snapshot rows — **trigger-enforced**, the drafting call — with CHECK-enforced variance arithmetic and threshold-band consistency against the row's own snapshotted values). Both RLS + FORCE + `tenant_isolation`; grants via v5.4.0-01 default privileges. Runtime-tested:

| test | result |
|---|---|
| settings defaults | 10.00 / 20.00 / re-alert NULL |
| `medium <= low` / `re_alert_interval_days = 0` | each rejected on its named CHECK |
| settings UPDATE | allowed (mutable config); `updated_at` bumps |
| valid month row, balance at 0.83% of trailing revenue, band `none` | inserted |
| `monthly_variance ≠ cost − revenue` | rejected (`…_variance_arithmetic_check`) |
| `reconciliation_month` = mid-month date | rejected (`…_month_first_day_check`) |
| band `none` claimed at 25% ratio | rejected (`…_band_consistent_check`); same row as `medium` inserted |
| boundary: exactly 10% (negative balance, abs applies) | `none` rejected, `low` accepted (>= boundary) |
| `trailing_12mo_pga_revenue = 0` | band check disabled; row inserted |
| duplicate `(tenant_id, reconciliation_month)` | rejected (UNIQUE — CI-117) |
| UPDATE / DELETE on a posted month | **both rejected** (`enforce_pga_reconciliation_immutable`) |
| `metadata = []` | rejected (object-shape CHECK) |
| RLS as `tally_app` | no GUC → 0 rows both tables; operator → own tenant only (3 recon + 1 settings); cross-tenant INSERT denied; own-tenant INSERT succeeds |

The mid-year-config-change scenario (D3D-1's test note) is covered by construction: thresholds are snapshotted per row and the row can never be updated, so a settings change cannot rewrite prior months' workpapers.

## v5.4.0-05 — pipeline & events set (backlog items 11, 12, 13; rulings D3C-6/Part 4, D1-3, D3B-1/2)

Dry-run isolation is now a database property: guards on `invoices`, `account_ledger`, the read-lock transition, and `billing_runs` status; `dry_run` dropped from the `run_type` enum; `is_dry_run` immutable. Reversal-chain depth >3 auto-emits an `invoice_events` row. D3B-1/2 confirmation columns pair-CHECKed. Runtime-tested:

| test | result |
|---|---|
| `run_type = 'dry_run'` | rejected (enum value gone — split-brain closed) |
| invoice referencing a dry run | rejected (`enforce_dry_run_no_invoices`) |
| ledger entry referencing a dry run | rejected (`enforce_dry_run_no_ledger`) |
| read lock by a dry run | rejected (`enforce_dry_run_no_read_locks`) |
| dry run → `approved` / `is_dry_run` flip | both rejected; → `review` allowed |
| invoice on a real run | inserted |
| reversal chain to depth 3 | silent (legitimate bill→void→rebill→void) |
| chain link #4 | `reversal_chain_depth_exceeded` event, metadata `{depth: 4, severity: medium}` |
| `zone_confirmed_at` without `_by` | rejected (pair CHECK); full pair accepted |
| `fp_mismatch_confirmed_at/by` without reason | rejected (all-or-nothing CHECK); all three accepted |

Incidental discovery: creating a meter auto-creates `meter_deployments` row #1 (existing trigger behavior), so fixture deployments start at #2.

---
### Earlier v5.4.0-04 state Deploys **clean, zero errors** on fresh PostgreSQL via the repo harness (`postgres/Dockerfile`, base `postgres:16`, `check_function_bodies = off` preamble). Counts after v5.4.0-04: **63 tables** / **62 policies** / 61 FORCE-RLS / role `tally_app` present / 11 seeded `program_types` rows / 4 `customers.disconnect_protection_*` columns dropped / `compliance_statistics` rebuilt. tu.sql is now **11,966 lines** (11,351 baseline; all patch mirrors are pure appends at EOF, so every pre-existing line number — including anchors 337/3600/3679 — is unchanged and all register citations remain valid).

## v5.4.0-04 — programs & lifecycle: A-11 substrate + item 10 (D8-2)

`program_types` (platform-global, no RLS, **app-role read-only** — DML revoked from `tally_app`) and `customer_program_enrollments` (RLS + FORCE, full A-11 index set incl. the one-active-per-type partial UNIQUE and GIN on `enrollment_data`), three guard triggers, the `do_not_disconnect` denormalization, single-slot column drop, matview rebuild with `LEFT JOIN LATERAL`. Behavioral suite, all green:

| test | result |
|---|---|
| pending enrollment | `do_not_disconnect` stays false; flips true on activation |
| second active enrollment, same type | rejected (`idx_cpe_one_active_per_type`) |
| supersede flow (superseded → new active with lineage link) | works; flag stays true |
| supersede link crossing program_type | rejected (`validate_enrollment_supersedes_chain`) |
| `customer_id` UPDATE | rejected (`enforce_enrollment_customer_immutable`) |
| cancel last protective enrollment | flag flips false |
| active `budget_billing` (non-protective) | flag stays false |
| `enrollment_data` array / end<start / bad expiry_type | each rejected on its named CHECK |
| D8-2: bankruptcy, `expiry_type='event'`, NULL end date | inserted; flag true |
| matview refresh | shows `bankruptcy_automatic_stay` / `permanent` (surface preserved) |
| RLS as `tally_app` | enrollments tenant-scoped; `program_types` readable (11 rows) but INSERT → permission denied |

## v5.4.0-03 — rating & WNA set (backlog items 4, 5, 6, 7; Kyle rulings D7-2, D5-2, T-4, T-3)

New objects: `jurisdictions` and `wna_clamp_events` tables (both RLS + FORCE + `tenant_isolation` policy; grants arrive via v5.4.0-01's default privileges), `regulatory_class` NOT NULL on `rate_items` + `adhoc_charges`, floor/ceiling/basis on `wna_zones`, `service_locations.jurisdiction_id` FK, `prorate_tier_breakpoints` default → true. Runtime-tested:

| test | result |
|---|---|
| rate_item / adhoc_charge without `regulatory_class` | rejected (NOT NULL, both tables) |
| `regulatory_class = 'sorta'` | rejected (`rate_items_regulatory_class_check`) |
| valid `regulated` rate_item / `unregulated` adhoc charge | inserted |
| duplicate `(tenant_id, jurisdiction_code)` | rejected (UNIQUE) |
| jurisdiction → wna_zone pointer + service_location → jurisdiction link | both resolve |
| WNA floor set without `wna_clamp_basis` | rejected (`wna_zones_clamp_basis_required_check`) |
| floor > ceiling | rejected (`wna_zones_floor_le_ceiling_check`) |
| clamp event `bound_hit = 'middle'` | rejected; `'floor'` with snapshot bounds inserted |
| new rate_schedule | `prorate_tier_breakpoints = true` by default |
| RLS on both new tables as `tally_app` | no context → 0 rows; operator context → own rows |

## v5.4.0-02 — meters & reads set (backlog items 1, 2, 8, 9; Kyle rulings D3-1, D3A-3, D3A-4)

Six columns on `meters` (`rollover_point`, `meter_pressure_class`, `tamper_flag` + `tamper_reported_at`/`tamper_signal_source`/`tamper_reason`) and two constraints on `read_cycle_meters.skip_reason` (ruled enum; `other` requires `notes`). All six new CHECKs runtime-tested on the deployed instance:

| test | result |
|---|---|
| `meter_pressure_class = 'medium'` | rejected (`meters_meter_pressure_class_check`) |
| `rollover_point = -5` | rejected (`meters_rollover_point_check`) |
| `tamper_flag = true` without reported_at/source | rejected (`meters_tamper_flag_consistency_check`) |
| valid meter: elevated / 1,000,000 / tamper fully recorded | inserted |
| `skip_reason = 'poodle'` | rejected (`read_cycle_meters_skip_reason_check`) |
| `skip_reason = 'other'` without notes | rejected (`read_cycle_meters_skip_other_notes_check`) |
| `skip_reason = 'dog'`; `'other'` + notes | both inserted |

Incidental confirmation: `read_cycle_meters` UNIQUE (instance, meter) fired correctly during testing. Fixture note: the FK chain for these tests is tenant → customer → service_location → meter and billing_cycle → read_cycle_instance.

## v5.4.0-01 — app role, GRANTs, FORCE RLS (decision: Ryan, 2026-08-19 — split-role model)

Role `tally_app` (NOLOGIN privilege bundle; production LOGIN users get membership) with full DML GRANTs + default privileges for future objects; `FORCE ROW LEVEL SECURITY` on all 58 RLS tables (`materialized_view_refresh_log` stays non-RLS by design). Migrations remain the owner's job. **This is the moment the 59 policies bind anyone at all** — and the first true end-to-end RLS test (v5.4.0-00's caveat is closed):

| context (as `tally_app` via SET ROLE) | result |
|---|---|
| no `app.user_id` set | 0 users, 0 tenants visible — fail-closed |
| operator (tenant A) | only tenant-A rows (2 users, 1 tenant) |
| operator (tenant A), INSERT into tenant B | **denied** — `new row violates row-level security policy for table "customers"` |
| operator (tenant A), INSERT into own tenant | succeeds (grants + WITH CHECK both verified live) |
| platform_admin | all rows (3 users, 2 tenants) — policy branch, not role bypass |

**Caveat that remains:** the container owner (`tally`) is a superuser, and superusers bypass RLS regardless of FORCE — so FORCE's binding of the *owner* is only observable on AWS, where the owner won't be superuser. Fixture note: `customers.customer_number` is NOT NULL with no default (app-assigned).

## v5.4.0-00 — Supabase substrate removed (decision: Ryan, 2026-08-18 — PostgreSQL on AWS)

`get_user_tenant_id()` / `is_platform_admin()` now read the `app.user_id` session GUC instead of Supabase's `auth.uid()`; no `auth.*` references remain. **Runtime-tested for the first time** (impossible pre-patch — the old bodies would have raised `auth.uid() does not exist`):

| context | `get_user_tenant_id()` | `is_platform_admin()` |
|---|---|---|
| none set | NULL (all tenant policies deny — fail-closed) | false |
| operator user | their tenant uuid | false |
| platform_admin user | — | true |

**Caveat:** these were run as the `tally` superuser, which owns the tables — RLS never applies to owners (and no table sets FORCE). A true end-to-end policy test requires the app role, which is the open Phase 0.5 item (roles/GRANTs + the FORCE-RLS decision).

---

## Original baseline verification — v5.2.1 (2026-08-18)

## Provenance (why this file exists)

The schema was authored by Kyle Shaffer with Claude Opus and never run by Kyle. Ryan ran a version on a local PostgreSQL in May 2026 and exported a tables-only listing (`application/database/schema.sql`); that machine has since died and **no database with data exists anywhere**. This verification re-establishes the executable baseline from what is in the repo. `tu.sql` is the canonical schema; `schema.sql` is a column-reference document only.

## Deployed object counts (queried from the running instance)

| object | count | expected (from tu.sql) | note |
|---|---|---|---|
| tables | 59 | 59 | |
| triggers (non-internal) | 49 | 49 | |
| RLS policies | 59 | 59 | |
| functions (non-extension) | 23 | 23 | |
| CHECK constraints | 188 | — | grep of tu.sql says 191; 188 is the real count (grep hits include comments) |
| plain indexes | 352 | ~348 | grep undercounts; DB is authoritative |
| foreign keys | 252 | 252 | confirms the corpus finding: all single-column |
| RLS-enabled tables | 58 of 59 | — | |
| **FORCE ROW LEVEL SECURITY tables** | **0** | — | **independently confirms CI-116's read-isolation gap** |
| views + materialized views | 2 + 4 | 6 | the corpus's "six views" = both kinds |

## Method

```bash
docker build -t tally-postgres -f postgres/Dockerfile .
docker run -d --name tally-pg -e POSTGRES_PASSWORD=tally tally-postgres
docker logs tally-pg   # zero error/fatal lines
docker exec tally-pg psql -U tally -d tally -c "<catalog queries>"
```

No host port is required (5432 was occupied locally); use `docker exec`. Each container start applies the schema fresh — this is the standing deployability test. **Re-run this verification after every patch set and update this file's counts.**

## v5.4.2-11 verification (2026-09-09) — definer hygiene and the tenant-isolation gate

Fresh image build from the mirrored `tu.sql` (21,916 lines), container recreated, zero error/fatal lines in `docker logs`. Init file hash equals the committed file: `6edac2aad61505edd5654f214d62b351` both sides — verified by hash, never by timestamp.

| object | after -11 | after -10 | note |
|---|---|---|---|
| tables | 82 | 82 | unchanged |
| views | 5 | 5 | all five now `security_invoker = true` (was 3 of 5) |
| materialized views | 4 | 4 | now readable by **nobody but the owner** |
| RLS policies | 81 | 81 | unchanged |
| FORCE RLS relations | 80 | 80 | unchanged |
| triggers (non-internal) | 255 | 255 | unchanged |
| functions | **393** | 392 | +1 exactly: `assert_tenant_isolation_invariants()` |
| foreign keys | 357 | 357 | unchanged |
| SECURITY DEFINER functions | **3** | 5 | `validate_custom_fields` and `get_correction_rate_date` moved to invoker |
| definer functions PUBLIC-executable | **0** | 5 | the blanket grant is gone, and the default that would restore it |

### Batteries on the rebuilt image

| battery | result |
|---|---|
| `tests/v5.4.2-09/battery-09.sql` | 28 PASS, 0 errors |
| `tests/v5.4.2-10/battery-10.sql` | 58 PASS, 0 errors |
| `tests/v5.4.2-11/battery-11.sql` | 41 PASS, 0 errors |
| `tests/v5.4.2-11/probe-pre-11.sql` | 11 `as expected`, 0 holes (11 holes on the -10 build) |

`SELECT public.assert_tenant_isolation_invariants();` returns clean on the fresh build.

### Review

Five hash-frozen rounds: `133546f8` → `5b27cc38` → `1a0f6c84` → `c35698ac` → `a275c67d`. The final delta is comment-only (residuals R6/R7, recorded after both reviewers approved `c35698ac`); re-verified by strict apply ×2 and battery 41/41 after the edit. Both reviewers returned "confirmed, no findings" on round 5.

# Enrollments: source inventory and triage (money stream, 2026-12-16)

The spec for the enrollments patch (the next money patch after -26). Each row names its source and the rule that settles it. A shape is built only with a real source; one without is a recorded residual (memory `source-inventory-first-triage-by-rule`).

## 1. What exists today (live `tally`, through -26 and -30)

`customer_program_enrollments`: one row per enrollment with a type, start and end dates, `expiry_type` (calendar or event), `status` (pending_application, active, expired, breached, canceled, superseded), attestation columns, a free-form `enrollment_data` object, `enrolled_by`, `supersedes_enrollment_id`, `notes`. Rows are never deleted (`no_hard_delete`), and the customer can't change. Every other column, status included, is freely updatable. Only one enrollment per type can be active.

Triggers: `enforce_enrollment_attestation` (-19: a type that `requires_attestation`, today only `medical_certificate`, is active only with its document), `enforce_enrollment_not_pending_dispute` (-25), `enforce_enrollment_not_agency_pledge` (-24), `validate_enrollment_supersedes_chain`, `enrollment_customer_immutable`, and `enrollment_recompute_dnd` (-26: `customers.do_not_disconnect` = any active enrollment of a protective type; written by nothing else).

`program_types` (11): protective: bankruptcy_automatic_stay, elderly_disabled, medical_certificate, military_deployment_scra, other, payment_arrangement, regulatory_moratorium. Not protective: agency_pledge (retired to -24's pledge tables), budget_billing, pending_dispute (retired to -25's disputes), third_party_notification.

What is missing: no history of status changes (an update overwrites); any status can move to any other (canceled → active is accepted); no `completed`; dates such as a bankruptcy petition date can be edited after the fact; a payment plan's schedule is untyped; a medical hold has no link to its payment plan; anyone may end a protective enrollment.

## 2. Sources

| Source | What it says |
|---|---|
| **Kyle R-07** (GBM `kyle-decisions-2026-10-15-waves-1-to-7-and-texas-first.md`) | Enrollments keep an **add-only history of status changes with effective dates**, plus an optional end date per program type. **A lapse triggers a notice before protection ends and never silently drops the customer.** |
| **Kyle R-38 attachment 2** (GBM `kyle-decisions-2026-09-23-…`) | A move that **lifts** a disconnection protection needs **a supervisor and an evidence reference**; a move **toward** protection needs only a recorded reason. Kyle: "same shape as the CCK gate on removal from protected scope". |
| **Kyle CCK-15** (GBM `kyle-decisions-2026-09-03-topic8-cck15.md`) | The same pattern: leaving protected scope early needs a documentary basis, a reason, a reference, forward-only dating, an add-only row naming the actor; the automatic path needs no operator gate. |
| **K-CCK** (fail toward protection) | When in doubt, the customer stays protected. |
| **-26 R7** | Ending an enrollment lifts protection and is an operator's act on the enrollment table; "R-38's supervisor rule there is a later patch's" (this one). |
| **Kyle R-11** | Late-fee, estimation and **program-exclusion** rules become dated rule data with a citation (wave 7). |
| **Kyle R-08** | Death is a **customer status** with a date; a hold blocks shutoff and collections until changeover; a one-month review reminder. |
| **Kyle 2026-11-05, answers 18–19** | The chapter 182 (senior) delay is a standing per-account setting enacted only with proof of age. |
| **16 TAC §7.45** (Texas, utilities under GURA; not city-owned systems, memory `texas-muni-outside-gura`) | Deferred payment plans; a medical hold of 20 days with a physician's statement, conditioned on an installment agreement (CI-081). |
| **City tariffs** (`scenarios/cast-sources/texas-city-gas-tariffs-2026-11-02.md`) | Brady: an average monthly payment plan (residential, 12 months at the address, zero balance, ≤ 2 late payments; the average of the last 12 bills; over/under tracked; true-up each March; enrol March or July). Brenham: a plan form, terms unpublished. Fremont-style: a one-off plan after the 2021 storm. **No city text found on medical, disability or cold-weather holds.** |
| **Scenarios** | No enrollment family yet (the scenarios stream's collections family waits on -26, now mirrored). SCN-0187 (a death) is written ahead of its schema. |
| **Parity record** | The invariants below. |

## 3. Invariants and triage

| CI | Live grade | What is missing | Triage | Deciding rule |
|---|---|---|---|---|
| CI-065 lifecycle | PARTIAL | history of transitions (when, why, who); a guard on allowed moves; `completed`; protection ignores the end date | **Build.** An add-only event row for every status move, written by the database's own path; allowed moves fixed; `completed` added. **The end date alone does not end protection**: an enrollment leaves `active` only by a recorded event. | Kyle R-07 (never silently drops), K-CCK. R-07 is newer and specific, so it wins over CI-065's "auto-revert on expiry". |
| CI-082 bankruptcy stay | PARTIAL | the enrollment is freely editable; no who/when on set and clear | **Build** (falls out of CI-065): dates and type write-once after activation; the end is an event. | Kyle R-07; design permanent, record on change. |
| CI-083 petition split | PARTIAL | the petition date lives on an editable row | **Build** (same): the start date of an event-terminated enrollment is write-once once active. The split itself is derived (core). | Same. |
| — supervisor rule | (-26 R7) | anyone may end a protective enrollment | **Build.** An operator's move out of a protective enrollment (cancel, early end) needs a `tenant_admin` of the utility and an evidence reference; a move into protection, or a recorded lapse after its notice, needs only a reason. | Kyle R-38 att. 2 + CCK-15 (same shape); -26's approval pattern (a `tenant_admin` of the order's utility). |
| CI-060 payment plan breach | PARTIAL | schedule untyped; breach has no when/why/who | **Build** the record: a typed installment schedule (amount, count, due dates) and the breach as a transition event with its reason. Breach triggers and grace stay the core's; their values are wave 7 rule data. | §7.45 deferred plans; Brady's plan as the city shape; schema represents, core evaluates. |
| CI-081 medical hold + installment agreement | PARTIAL | no link from the hold to its agreement | **Build** the link (a medical hold may name its payment-plan enrollment; the agreement's breach is then visible from the hold). Whether the link is **required** is jurisdiction data (§7.45 binds GURA utilities only); the 20-day and 5-working-day values are wave 7. | Launch scope is not architecture scope; Texas munis outside GURA. |
| CI-062 medical attestation | REP+PROT | — | Keep; the transition path must keep -19's check. | — |
| CI-064 composition | REP+PROT | — | Keep; `recompute_do_not_disconnect` must still read every active protective row. | — |
| CI-059 budget billing | REP | — | No schema. Brady's plan fits as enrollment data plus ledger lines; a typed payload is a residual unless the design finds a check the database can make. | Schema represents, core evaluates. |
| CI-061 pledge, CI-066 third-party notice | REP | — | No change (pledges moved to -24's tables). | — |
| CI-063 SCRA | REP | the 6% cap sits in each row's payload | Residual for wave 7 (the cap is federal law data). | Utility owns regulated values; R-11. |
| CI-043, CI-054, CI-105 exclusion sets | PARTIAL | which programs are excluded from WNA, late fees, riders | **Not this patch:** wave 7 (Kyle R-11: dated rule data with a citation). | R-11. |
| CI-084 adequate assurance | PARTIAL | the demand record; a deposit-to-bankruptcy link | **Not this patch** (deposits and bankruptcy; no source beyond the statute yet). Residual. | Stopping rule. |
| CI-085 deceased hold | GAP | everything | **Not this patch.** Kyle R-08 makes death a customer status with a date, not an enrollment; it belongs with the account-life work (SCN-0187, Kyle batch 10 still open). | Kyle R-08. |
| — senior delay (ch. 182) | — | a per-account standing setting with proof of age | **Not this patch** unless the design finds it is an enrollment; Kyle 11-05 calls it a per-account setting. Residual noted. | Kyle answers 18–19. |

## 4. Pinned helpers

`recompute_do_not_disconnect` is one of the nine helpers -26's invariant pins. If the patch replaces it, -26's manifest is refilled in the same patch.

## 5. Patch number

The board's next free number is -31, but rates means -31 (franchise fees) and -32 (Texas cities). This patch claims **-33** on the board before its file is created.

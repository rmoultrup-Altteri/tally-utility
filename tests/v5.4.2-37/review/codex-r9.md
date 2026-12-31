# Codex review — v5.4.2-37, round 9

**Verdict: ready.** No blocking finding under this brief's scope (the two permanent 7.45 rows and their notes, and the new table's key and columns). No new should-fix finding in the r8-to-r9 changes. Database outcomes below are **predicted**, not executed; this verdict is a source review, not a report that the author's database results were reproduced.

## N1 — executed: provenance and scope

Before reviewing source, checked the brief against `review-brief-37-r9.md5` and every entry in both checksum tables: **38 matches, zero differences**. Brief md5: `bd1c308744c9c80b1040dcc881566492`. Rechecked all 38 after preparing the probes: still match.

Worked alone. Read the five r8-to-r9 diffs and corresponding frozen source, the r9 plan, all three r8 reviews, the collections design and inventory, relevant DECISION-LOG entries, the supplied `tac7-45.txt`, and GBM's `application/kyle-decisions-2026-12-30-cut-offs-and-pledges.md`. Did not read `opus-r9.md` or `fable-r9.md`. The legal assessment here is against those supplied sources and rulings, not a fresh legal survey.

No Docker, psql, CI, races, database tools, terms runner or mutation runner was executed. No database or role was created or changed. The brief's 408 checks, generic-plan results, race results, 235 mutations and 89 CI steps remain **author-reported**.

Only this review and the two SQL files in `codex-r9-probes/` were written.

## B — executed source assessment: none

### The two 7.45 rows and their notes

The small-commercial correction is right against the supplied text. Section (2)(D) offers the deferred plan for delinquent residential accounts; (4)(C) refers expressly to that paragraph's plan. Removing `payment_arrangement` from all three small-commercial stop lists avoids recording a residential duty as a commercial one. The new note assigns a commercial plan's effect to the utility's own rule and no longer attributes that extension to Kyle. My r8 approval of that extension was too broad; Fable's B1 was justified.

Both notes now preserve Kyle's worked dates: due Monday January 25, 2027; delinquent January 26; five working days January 27–29 and February 1–2; earliest cut-off February 3. The residential note also preserves February 2 as the last statutory medical-request day. Both distinguish the notice's inclusive fifth day from the earliest-day term's day after the fifth. A notice mailed January 27 reaches its fifth working day February 3, matching Kyle's second answer.

Residential terms remain unchanged from r8: five working days after delinquency, five-working-day medical filing window from delinquency, twenty-day hold that stands despite a broken plan, and medical hold/payment arrangement in the notice stops. The freeze law still uses the forecast high; the standard tariff separately labels the low and requests until actual cut-off as additional protection. This accords with the supplied Kyle answers and Ryan's DECISION-LOG ruling. The pledge terms and comment retain separate protection for the pledged amount and the unpaid remainder.

Evidence: frozen patch lines 2406 and 3000–3001; `law/disconnect/disconnect_rules.yaml`; supplied TAC (2)(D), (4)(A), (4)(C), (4)(H); Kyle answers 1–5 and pledge answer 1. Offline extraction of all nine embedded seed documents found only the residential `source_note`, and small-commercial `source_note`/`terms_source`, changed since r8. Database confirmation of the seed documents is **predicted**, probe 01, K1.

### New table key and columns

No change or missing field was identified in `agency_pledge_acceptances` (patch lines 4107–4123): one acceptance per pledge, tenant-linked pledge foreign key, acceptance day, reason, creation time and actor. The r9 rulings do not require a second acceptance identity or another field. The broader new-table contracts are retained in probe 01's V/L/H checks; database outcomes are **predicted**.

## S — executed source assessment: no new item

The r9 fixes address the actionable r8 findings listed in the plan. Fable's refused-letter policy question remains deferred, not resolved by a new ruling; see N4. It does not concern a permanent row or table shape and does not block this verdict.

## N2 — executed: definitions, seed and example consistency

The table comment now defines the relevant endpoints explicitly:

- `after_due` and `after_delinquent` consume the full count, with cut-off on the following day. `after_due: 0` means the day after the due date.
- Delinquency is the day after the due date; its count begins on the next day of the specified unit.
- Medical filing is permitted through the last day of `file_within`.
- A notice wait begins after sending and permits the following act on its last counted day.

The comparison's refusal text now says “the day after” the count. Its calendar-day adjustment in both earliest and medical comparisons matches those definitions. The working-day reverse comparison receives no credit: a nonworking delinquency day can leave the two working-day counts starting together. Exact working-day evaluation and the customer's local date remain core responsibilities, as the design and patch limits disclose. The database's notice checks are lower bounds, not an implementation of the entire calendar evaluator (predicted behavior: probe 01 D/N sections).

Reviewed every supplied example's relevant terms. Residential/small-commercial examples use the five-day delinquency anchor. The other seven seeded documents delegate or mark earliest/medical terms unverified as appropriate, rather than introducing conflicting counts. Brenham, Brady and CPS now use `after_due: 0`; Sealy and Stinnett retain explicit days of the month, and known-danger retains no wait. The standard tariff retains the delinquency anchor and a cutoff-date medical window of zero. The PA fixture's notice and cutoff-date window use the same endpoints; GA and IL introduce no competing counted earliest window. Stinnett's hour remains an expressly disclosed omission.

Executed offline checks, without importing or running the project test runners:

- All five frozen Python files parse with `ast.parse`.
- Both JSON schemas pass Draft 2020-12 schema validation and are embedded verbatim in the frozen patch. All **17 examples** pass their respective schemas with an independent Python JSON Schema validator. This does not establish database-validator parity.
- Seed SQL is embedded verbatim. Law YAML SHA-256 is `1f13f3f83d1144965bcc46bdbbfc14807416e405017a2e2456c1df6cb62254b5`, matching the embedded source annotation.
- All nine K1 law-document pins match their YAML examples exactly; the new F1a2 document matches `disconnect_tariff.tx_standard.yaml` exactly.
- The disconnect race, eight older battery/race ports, embed script and manifest filler are byte-identical to r8. The only changed runtime function bodies in the patch diff are the comparator and the cited-rules enforcement function.

## N3 — predicted: comparison and R2p fixes

**Evidence:** patch lines 2619–2630, 2674–2686, 3684–3685 and 3768–3786; probes 01 and 02.

Expected comparator outcomes in probe 02:

| Cases | Expected objections |
|---|---|
| `EARLIEST_CALENDAR_EQUIVALENT`, `MEDICAL_CALENDAR_EQUIVALENT` | Empty: law six from due date equals tariff five from delinquency |
| Calendar `TOO_SHORT` cases | Objection in the named part |
| `EARLIEST_ZERO_VS_ONE` | `earliest` objection |
| `EARLIEST_CALENDAR_SAME_COUNT` | Empty |
| Working `SHORT` and `REVERSE_SHORT` cases | Objection in the named part |
| Working `SUFFICIENT` cases | Empty |
| `MEDICAL_UNTIL_CUTOFF` | Empty for this Texas-shaped comparison |

These are direct comparator observations, not claims that arbitrary synthetic documents can be inserted. Probe 01 F1/F2 supplies the insertion and refusal checks, including the standard setup and the new F2l boundaries.

R2p now compares a medical end date with `v_day - v_early`, using the existing before-10:00-UTC allowance. Probe 01 D2r10 should refuse the evening sending with `23514 [R2p]`; D2r11 should admit the later sending. It remains a conservative allowance, not a premise-timezone calculation.

The new mappings cover bankruptcy, military deployment and regulatory moratorium, gated by the tariff's notice stop list. D2r12–14 should refuse each listed case with `23514 [R2p]`. Added controls should admit military/moratorium cases absent from that list, admit a bankruptcy ended before sending, and refuse one ended after sending. The pre-existing D2r controls retain the distinction between a medical end date and a plan requiring a recorded end.

## N4 — executed disposition review; database examples predicted

| r8 finding | r9 disposition |
|---|---|
| Fable B1, small-commercial plan | Corrected in lists and permanent note; see B |
| Opus/Fable S1, endpoints and delinquency | Defined in comment and both worked examples; three city examples corrected |
| Codex S1, reverse calendar equivalence | Fixed in both comparator branches; probes 01 F2l and 02 |
| Codex S2 / Fable N4, medical last evening | Fixed conservatively; probe 01 D2r10–11 |
| Fable/Opus S2, unhandled holds | Three enrollment mappings added; header explicitly leaves pledge, dispute and other unread holds to the core |
| Fable N7, unpinned standard setup | F1a2 plus T4 pin added; offline pin verified |
| Fable S3, refused certified letter | Explicitly deferred; R2q still treats returned/refused as invalidating the notice (probe 01 added refused-letter case: expected `23514 [R2q]`) |
| Fable N5, enrollment has no premises scope | Explicitly retained as a conservative limitation; no new premises distinction introduced |

The header's core responsibilities now cover expiry under a pledge, dispute or other hold outside R2p, addressing the earlier documentation omission. This is an assignment of responsibility, not an implementation of that core behavior. L1–L13 and the r9 plan remain material limits; readiness here does not assert those application obligations have been delivered.

## N5 — executed probe inspection; execution pending

- [01-battery-and-r9-controls.sql](codex-r9-probes/01-battery-and-r9-controls.sql): complete frozen battery, caught-error diagnostics, transaction-local UTC, and five additional R2p/R2q controls. Removing the documented additions recovers the frozen battery exactly. Predicted result: all checks pass and the file reaches its final `ROLLBACK`.
- [02-term-ranking.sql](codex-r9-probes/02-term-ranking.sql): independent direct comparator observations, with the expected results in N3 and an end-of-cases marker.

Run each as owner `tally` on its own fresh scratch clone with frozen r9 applied. Probe 01 retains the battery's role switches to exercise application guards. Its owner-only enrollment-history fixtures disable enrollment triggers inside rolled-back experiments: they test the citing guard, not whether ordinary application enrollment creation succeeds.

Both files end in `ROLLBACK`. Every caught error, including the intentional rollback sentinel, prints SQLSTATE and full message through `RAISE NOTICE`. Neither uses COPY, external includes or psql variable interpolation; the only psql directive is `\set ON_ERROR_STOP on`. Offline checks covered quote/dollar delimiters and executable-body parentheses; dynamic `$q$` fragments were checked for quoting, not required to balance standalone because the battery concatenates them. This is **not PostgreSQL compilation**. An unexpected error or a run stopping halfway is not a passing probe; probe 02 also requires no caught-error notices and the expected objection arrays, not merely its completion marker.

# Codex review — v5.4.2-37, round 7

**Verdict: ready.** No blocking or should-fix finding in this round. The r6 spring-transition finding is closed for the loaded-zone domain, with the remaining unloaded-zone refusal explicitly accepted as L1 below. This is a source-review verdict, not a report of successful database execution or clearance to skip the four answers that the plan says must precede the mirror.

## N1 — executed: provenance and scope

Before reviewing source, checked the brief against `review-brief-37-r7.md5`, then every entry in both tables: **37 matches, zero differences**. Brief md5: `96a0dd0ac6d834ef7b1fa795ca5392b2`. Rechecked all 37 before completing the review; all still match.

Reviewed the r7 plan, all three r6-to-r7 diffs against the frozen source, the r6 Codex finding and probes, the relevant r6 Opus/Fable findings, the design, source inventory, relevant DECISION-LOG entries, and GBM's December 2 batch 6 rulings. Did not read `opus-r7.md` or `fable-r7.md`. Worked alone.

No Docker, psql, CI, races, database tools, mutation runner or terms runner was run. No database or role was created or changed. The brief's 380 battery checks, generic-plan results, races, 210 caught mutations and 89 CI steps are **author-reported**, not reproduced here. Every database outcome below is **predicted** and has a supplied probe.

Offline source checks executed:

- All five frozen Python files parse with `ast.parse`; no importing or executing them. The mutation source contains 210 mutation entries.
- Both JSON schemas parse and occur verbatim in the patch; the seed SQL also occurs verbatim. The YAML SHA-256 is `3a943984bdae8bfae2e30c85cbfafc8fbd62f1cb7a13153346d761a56374fff6`.
- Comparing the nine embedded r6/r7 law documents finds only the first row's `source_note` changed; no law terms changed. Both schema texts were already embedded identically in r6.
- The terms, race, manifest, schema-builder and embed files, plus all eight older battery/race ports, are byte-identical to frozen r6. The patch, battery and mutations are the three changed frozen files.
- Independently calculated the transition examples with Python's `datetime`/`zoneinfo`; these are arithmetic observations, not PostgreSQL results.
- Checked both probe files' string/dollar delimiters and executable-body parentheses. Each has only `\set ON_ERROR_STOP on` as a psql directive, no psql variable interpolation, no COPY, and a final `ROLLBACK`. Verified that removing the added observation block and diagnostic lines from probe 01 recovers the complete frozen r7 battery apart from whitespace. These are lexical checks, **not PostgreSQL compilation**.

Only this review and the two files under `codex-r7-probes/` were written.

## B — predicted: none

No remaining defect identified in the permanent law-row terms, pledge terms, or acceptance table's key and columns. Evidence: frozen patch lines 2333–2336 and 4000–4047; the nine embedded law documents; GBM R-B6-1; probe 01's retained K/F/L/H assertions.

The acceptance record still has the pledge as its primary key and records tenant, acceptance date, reason, creation time and actor. Nothing in the four pending interpretations establishes a missing field or a different key. The distinction between pledged and uncovered amounts and the short-pledge qualification remain explicit. The revised Texas source note now names all four pending readings. As the r7 plan states, their answers and any resulting note/term edit precede the mirror; that later edit is outside this freeze and this verdict.

## S — predicted: none

No additional fix requested. The acceptance of L1 here is deliberate and limited, not a claim that the original New York example now succeeds without its zone data.

## N2 — predicted: r6 S1 disposition, spring and autumn boundaries

**Source:** `patch-37-frozen-r7.sql:2473–2490`, `3557–3610`, `3755–3771`; battery D2n8–D2n19. **Probes:** [01-regressions-and-transitions.sql](codex-r7-probes/01-regressions-and-transitions.sql), added ACTION observations; [02-calendar-helper.sql](codex-r7-probes/02-calendar-helper.sql), independent counts and zone inventory.

The helper retains every r6 fixed-offset candidate and adds date differences in every distinct `place_facts.time_zone`. It evaluates each endpoint in that zone, so the change of offset between sendings is represented. The caller still uses the **latest sending of the prior step and earliest sending of the next**, applies the least wait only for `wait_until = next_step`, and reports the calculated count. The helper's application grant and invariant entry were added too.

For the brief's Texas-only zone inventory, the predictions for a three-day first-step wait are:

| Probe label | First → second sending (UTC, 2026) | r7 count | Decision outcome |
|---|---|---:|---|
| SPRING_PLUS | Mar 7 05:30 → Mar 9 05:15 | 3 | ACCEPTED |
| SPRING_MINUS | Mar 7 05:30 → Mar 9 04:59 | 2 | 23514, [R2k], `went out 2 days after` |
| ORDINARY_MINUS | Mar 14 05:30 → Mar 16 05:15 | 2 | 23514, [R2k] |
| AUTUMN_PLUS | Oct 30 18:00 → Nov 2 18:00 | 3 | ACCEPTED |
| AUTUMN_MINUS | Oct 31 18:00 → Nov 2 18:00 | 2 | 23514, [R2k] |
| AUTUMN_MAX | Oct 31 05:30 → Nov 2 06:15 | 3 | ACCEPTED; Chicago itself counts 2 |
| NY_BASELINE | Mar 7 04:30 → Mar 9 04:15 | 2 | 23514, [R2k], although New York counts 3 |
| NY_LOADED | Same New York pair, with a synthetic New York place-zone fact | 3 | ACCEPTED |

SPRING_PLUS is March 6 at 23:30 CST through March 9 at 00:15 CDT: the honest three-date Chicago pair that r6's fixed offsets count as two. SPRING_MINUS ends before Chicago midnight and remains short. The autumn positive and negative controls straddle the November clock change on either side of the least wait.

**The literal r6 New York pair is still refused until the zone is loaded.** I accept the revised L1 for this round: current law scope is Texas, zones are place data under -28, and the function now uses those data rather than claiming fixed offsets reproduce all US calendars. A new second notice is the documented recovery for an already-refused pair; simply waiting to execute does not change its spacing. Before supporting another zone, its place data need to be present. This is a known scope limitation, not universal closure of all possible spring refusals.

**AUTUMN_MAX is pre-existing permissiveness.** Chicago's local dates are October 31 and November 2, but a constant six-hour offset dates the first sending October 30 and the second November 2. The fixed-offset maximum therefore counts three in both r6 and r7. The helper is a permissive database floor, not the customer's definitive calendar calculation. Exact local eligibility remains the core's stated responsibility. I do not treat an ACCEPTED observation here as authorization to cut off that customer.

## N3 — predicted: regressions and the four new return cases

**Source:** frozen patch R2o at lines 3653–3687; frozen battery D2p49–D2p52 and existing controls; mutations M207–M211. **Probe:** 01, retaining the complete r7 battery and its assertions.

| Added case | Predicted result | Source coverage |
|---|---|---|
| D2p49: payment for the first bill in a twice-corrected lineage | 23514 [R2o] | Lineage-root comparison; M210 substitutes a one-generation comparison |
| D2p50: ledger return plus payment status `nsf` | 23514 [R2o] | Effective ledger return remains readable after status ends; M208 |
| D2p51: two partial returns, before and after the notice | 23514 [R2o] | Latest effective return timestamp, not first; M209 |
| D2p52: partial earlier return, later reversal with bank code | 23514 [R2o] | Explicit bank-code status fallback even with a ledger return; M180/M211 |

These additions address the prior coverage gaps without changing R2o's executable predicate. Its changed comment now describes the bank-code exception. Existing no-return, old-return, refund, service, premises and bill-scope controls remain in the probe. The returned-payment reading awaiting Kyle remains explicitly outside the permanent schema question.

No new regression or unintended loosening identified within the stated contracts. R2k deliberately admits additional pairs when a loaded real calendar supplies the missing date; its fixed-offset candidates and endpoint selection remain intact. It reads all recorded zone values rather than selecting the customer's zone or filtering facts to a sending date. That is consistent with this permissive maximum, not an implementation of exact local eligibility. Probe 02 prints the actual zone inventory so an unexpected count can be distinguished from the Texas-only baseline assumed above.

## N4 — executed: wording and review record

The Texas residential example now includes the short-pledge qualification and marks the overlap question as awaiting Kyle. The rule-table comment handles `short_pledge = never` without implying it eventually protects. The law row's note names all four questions. The r6 plan's correction of Codex r5's checksum-stop verdict is present. No additional wording change requested in this review.

## Probe handling and direct answers

Both probes are entered **as owner, each on its own fresh disposable clone with frozen r7 already applied**, with TEMP revoked from PUBLIC, `tally_app` and `tally_core` during clone preparation. They create or alter no roles and end in `ROLLBACK`. Every caught error prints SQLSTATE and full message with `RAISE NOTICE`; neither uses COPY.

Probe 01 adds historical fixtures to the frozen battery. The added fixture helper restores each affected user trigger's original enable mode before the decision is attempted as `tally_app`. NY_LOADED temporarily substitutes a zone fact as an owner-only synthetic fixture and rolls that substitution back before continuing. This is not a test of production place-loading permissions. `SETUP COMPLETE` must precede an ACTION result; a `SETUP FAILED` line proves nothing about the intended decision. The inherited final battery banner covers the battery assertions, **not** the added observations: read their ACTION lines against N2. Probe 02 observes only the helper, including NULL input, and makes no decision-trigger claim.

1. **Is r6 S1 closed?** Yes for loaded zones; spring and autumn controls are supplied. The literal unloaded New York case remains a documented, accepted L1 limitation.
2. **Did r7 break or loosen anything, or refuse an honest act?** No unintended regression found. Loaded-zone spring admission is the intended change. Unloaded-zone honest refusal and autumn over-counting are stated above, with probes; autumn over-counting predates r7.
3. **Anything fixed at the mirror still wrong?** None identified in this freeze. The four pending answers and subsequent law-note edit remain prerequisites in the author's plan, outside this review's verdict.

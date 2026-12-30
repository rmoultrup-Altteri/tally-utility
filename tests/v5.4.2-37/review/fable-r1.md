# Fable review: v5.4.2-37 r1 (when service may be cut off)

**Date:** 2026-12-29 (the database's UTC day was 2026-12-30 during the run). **Reviewer:** Fable, alone; no opus-* or codex-* file was read.

**Verdict: not yet.** One blocking item (B1), five should-fix items (S1–S5), seven notes. No path was found by which an eligible notice, order or cut-off commits without its rule rows, its notices or its weather.

## What was done

- All 33 md5s in the brief match (15 frozen files, 18 law files).
- Clones `rv37fable` and `rv37fabler` made from `tally`, TEMP revoked, the frozen patch applied strictly. A second apply was skipped by its marker (`disconnect_rules exists; nothing to do`). Both clones and the copied patch file in the container are dropped; `tally`, `sql/tu.sql` and the repo are untouched (this file is the only write).
- **Reproduced:** `battery-37` passes (211 PASS) under default and `force_generic_plan`; `disconnect-37.sh` on `rv37fabler`: every leg passes (DR1–DR8, rc 0, no BROKEN); `terms-37.py`: 0 failures; all 16 `assert_*_invariants()` functions pass on the patched clone (so -24's, not carried, still holds).
- **Not run**, per the brief: `ci.sh`, `mutations-37.py`. Eight single mutations were made by hand inside a rolled-back transaction (S5).
- Probes ran as the battery's own fixtures (its lines 1–923) plus the statements quoted below, in one rolled-back transaction, as `tally_app` under `app.user_id` unless marked owner. `try()` runs a statement in a subtransaction and reports ACCEPTED or the SQLSTATE and message.

---

## B1. A medical hold shorter than the rule's days cannot be recorded, though the Texas rule allows one by agreement (executed)

**What it does.** 16 TAC 7.45(4)(H) gives a hold of "20 days from receipt, **or a shorter agreed time**" (the wording of `source-inventory.md` line 47, and again in its open question at line 116). The Texas residential row says only `hold: {days: 20, from: receipt}`, and the format (`medical_rule.hold` in both schemas) has no way to say that fewer days may be agreed. The activation guard then refuses any hold of fewer days than the rule's, and its message states a policy nobody ruled on: "more may be agreed, never fewer" [R6c]. R6f likewise refuses an end date before the full days.

So when a utility and a customer agree on 10 days, the clerk has two choices: key 20 days (a false record that the core will then honor), or not activate the hold at all (so the record shows no hold while one was agreed). Design R6 says the terms hold "the length agreed".

**Evidence.**

```sql
SELECT pg_temp.try('P3b', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM', 10), pg_temp.act('EM')));
-- REFUSED 23514 medical hold …: 10 days, where the rule it was granted under gives 20;
--   more may be agreed, never fewer [R6c] (v5.4.2-37)
```

Battery M1b pins the same refusal (19 days under a 20-day rule) as intended behavior. No DECISION-LOG entry or design line says a shorter agreed hold is refused (`grep -n -i "never fewer\|shorter" v5.4.2-37-design.md DECISION-LOG.md` finds only the inventory's own words).

**Why blocking, not a note.** The fix is a term in the document format (for example `hold.shorter_by_agreement: true|false`, with R6c and R6f applying only where it is false), and a changed Texas row. Both the format and the row freeze at the mirror: after it, the remedy is a version-2 kind and a closed-and-rewritten law row. If instead Ryan decides the platform never records a hold shorter than the rule, that is a policy call (it departs from the rule's text for investor-owned systems) and should be recorded as his, with the row's note saying so; then no code changes.

---

## S1. A cut-off can rest on a notice from an earlier, settled debt (executed)

**What it does.** An order or cut-off decision names the premises and no bill; R2b accepts any disconnection notice of the same customer, premises, meter, service and ground. Nothing ties the notice to the debt the cut-off is for. With `good_for: no_limit` (the Texas rule's value, and the battery's city tariff) a notice sent for a bill that has since been paid keeps serving every later cut-off at those premises.

```sql
-- owner marks bill 01 paid; then, as tally_app, the battery's own cut-off resting on N1 (bill 01's notice)
SELECT pg_temp.try('P1a', 'UPDATE public.invoices SET status = ''paid'' WHERE id = ' || quote_literal(pg_temp.u('01'))
                          || '; SET ROLE tally_app; ' || pg_temp.cut('N1'));
-- ACCEPTED
```

The same holds, by the code, where the notice's own decision was later superseded by a blocked one (R2b reads `nd` without asking whether it is still the live decision).

**Why it matters.** The refusal message says the notice "did not give this customer notice of a cut-off … for nonpayment", so the check reads as "a notice of *this* cut-off"; it is in fact "a notice of *some* cut-off, ever". The header's "Not done here (the core's)" list does not hand this to the core.

**Fix, either:** refuse a cited disconnection notice whose bill is paid or void on the decision's day (the notice names its bill, -34 N1a), or one whose decision has been superseded by a decision that is not eligible; or add the limit to the header and the application contract, so the core is told it alone guards this.

## S2. A notice brought over from the old system can carry a named day and wording, and a cut-off can rest on it; limit L4 says it cannot (executed)

L4: "A notice brought over from the old system has no approved wording and no named day, so no cut-off rests on it." Nothing enforces that. While a utility's load window is open, a loaded notice (`is_load`) takes a template variant, a decision and a `disconnect_notice_facts` row, and then passes every R2 and R3 check, having skipped -34's own checks on a live notice (N1a: the decision as of the sending, the void bill).

```sql
-- owner opens the load window; then as tally_app
SELECT pg_temp.try('B2b', 'UPDATE public.tenants SET cutover_date = CURRENT_DATE + 300 WHERE id = ' || quote_literal(pg_temp.u('a1')) || '; SET ROLE tally_app; '
  || pg_temp.chk(pg_temp.com('LX', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen', p_sent => now() - interval '12 days', p_load => true)
                 || '; ' || pg_temp.fact('LX', pg_temp.today())) || '; ' || pg_temp.cut('LX'));
-- ACCEPTED        (with go-live passed the load itself is refused: "[M] (v5.4.2-34, -33 M2)")
```

**Fix:** make L4 true in one line (refuse a fact on a loaded notice in `enforce_disconnect_notice_fact`, or refuse a loaded sending in R2), or reword L4 to what happens. Ryan's call which, since counting an old system's notice changes who must be re-noticed at go-live.

## S3. The forecast check accepts a forecast whose hours ended before the day of the cut-off (executed)

R5c asks for a forecast "issued that day or the day before" of at least the rule's hours. A 24-hour forecast issued at 00:00 UTC yesterday ended at 00:00 UTC today, so it says nothing about the 24 hours after the cut-off, which is what the rule asks about (7.460(b)(1): "the next 24 hours"). It is accepted:

```sql
-- owner: pg_temp.forecast('FY', date_trunc('day', now()) - interval '1 day', 24)
SELECT pg_temp.try('P9b', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RC') || '; ' || pg_temp.cw('x', 'forecast_id', 'FY')));
-- ACCEPTED
```

The design's own words are "a forecast … that covers the rule's hours". Judging the weather is the core's, but the record kept "so a decision can be replayed" can today be a forecast about the wrong hours. **Fix:** require the cited forecast to reach into the decision's day (`issued_at + hours` later than the start of `evaluation_date`), or issued on the day itself; or say plainly in the comment and the contract that coverage is the core's.

## S4. Texas rows: two places the row says more than was read (predicted, from the row text and the inventory)

1. **Districts' and counties' large customers** (`tx_gas_district_county_other`) say `delegated` on every part, citing 7.45's opening paragraph. The two sibling rows (homes, shops) say `unverified` because nobody has read what binds a district or county system. That same unread question covers large customers: 7.45 not reaching them shows only that 7.45 leaves them alone, not that no district or county statute speaks. As seeded, a district can write a cut-off tariff for its large customers and cut them off, while its homes' and shops' tariffs are refused. `unverified` is the consistent value until the district law is read.
2. **The three city rows** start 1997-09-01 and state the previous-occupant rule (Local Gov't Code 552.0025(a)) as binding from that day, while the row's own note says "when 552.0025 took its present number has not been read". The row over-claims for early dates. It cannot hurt a decision made today; it can make a replay of an old date wrong. Either read the date or start the rows where the text was read (as the residential row does with 2023-12-05).

Otherwise the rows match the inventory: the five working days, mail or hand delivery, the seven debts, the staffed-day test, 32 °F and 24 hours, the pledge's billing period, the five days to file. Silent, and reasonably so: 7.460(c)'s deferral of bills due in a freeze (a lateness rule, not a cut-off one).

## S5. Three checks are not tested: the battery passes with each removed (executed)

By hand, inside one rolled-back transaction: `CREATE OR REPLACE` of `enforce_disconnect_rules_cited` with one edit, then the frozen battery. Each of these three ran clean up to H5, the function-fingerprint pin, which catches any edit at all and so tests nothing about behavior:

| Edit | First failure |
|---|---|
| R2b: `AND (nd.meter_id IS NULL OR nd.meter_id = NEW.meter_id)` removed (a notice about another meter at the premises) | H5 only |
| R2b: `nr.service_type = v_service` removed (a notice about another service) | H5 only |
| R3d: `v_named IS NULL OR` removed (a cut-off resting on a notice with no named day, i.e. limit L4's case) | H5 only |

Five control edits were caught by a behavior test: the forecast's issue-day window (W2f), the reading's day (W2e), the season skip (W2a), the law and tariff of one class (D1g), R2h (D2e). `mutations-37.py`'s M40 edits the other half of the R3d line. **Add:** a second gas meter at one premises with a notice for the other meter; a notice whose decision cited another service; an execution citing a disconnection notice that has no fact row.

---

## Notes

- **N1. The comparison holds on every case tried (executed).** `disconnect_tariff_compare` called directly, law part against tariff part. Freeze test against the Texas law (low, 32, 24 h, with yesterday's high): same, low over 48 h and forecast-only pass; low over 12 h, the high over 24 h or 1 h, a colder threshold on either figure, `none`, an unknown kind and a NULL hour count are refused. Against a law on the high over 24 h: the high over 24 or 12 h and the low over 1 or 240 h pass; the high over 48 h and a test that also asks for yesterday's high are refused. Season: a window one day short is refused, a wider one and `all_year` pass, an unknown form is refused. Heat: fewer days after, or none, refused. Notices: steps out of order, one step for two, `no_limit` or 61 days against 60, an extra channel, working against calendar days are refused. Medical, earliest day, floor, charge: each side of each limit behaves as labeled; a part missing from the law is refused as an unknown form. Wrongly refused but stricter: a forecast-only test on the *high* at any threshold against a law on the low (even at 130 °F), and 30 calendar days against 5 working days. Both fail toward protection, as the design rules.
- **N2. The commit check cannot be skipped (executed).** No citations as the owner under `session_replication_role = replica`: refused [R1a]. Owner `UPDATE … SET outcome = 'eligible'` on a blocked decision: refused (append-only, 23001). `app.user_id` switched to another utility's user, or cleared, before the check runs: refused (R1a; 22P02), so row security hiding rows fails closed. Gas and water at one premises with no meter named: refused for water [R1a]; the gas meter named: accepted; the water meter named with gas rows: refused [R1e]; an order for the water meter under a gas-meter decision: refused by -26. Water meter removed that day: gas alone suffices, correctly. No meter at the premises: R1a with no citation, R2a with rows and no notice.
- **N3. A citation added after the check has run is not checked (executed).** `SET CONSTRAINTS ALL IMMEDIATE` after a good decision, then `collections_decision_notices` naming a landlord's copy: accepted (`P6a`). It adds a bad extra to a decision that already passed; nothing required is missing. Fixable by a small deferred check on the three citing tables if wanted.
- **N4. Medical holds (executed).** Dates and type are fixed once the hold leaves pending (-33 F1 refuses both a moved end date and a retype of an active enrollment); a pending end date shortened after the terms is caught at activation [R6f]; a load without terms is refused once go-live has passed (-33 M2) and accepted before, as designed; an open-ended hold (no end date) is accepted. One looseness: the rule counts 20 days from receipt of the request *and* the statement; R6f counts from the statement only, so a request arriving three days after the statement still passes with an end 20 days from the statement (`P3`: accepted).
- **N5. UTC days (L1) can refuse a lawful cut-off by one day (predicted).** A notice recorded as sent at 7 p.m. Texas time has the next day's UTC date, so R2g counts one day fewer than the local calendar and refuses a cut-off on the first lawful local day. It fails toward protection and costs a day; not blocking. The reverse (a cut-off the evening before the named day passing R3d) needs a cut-off after 6 p.m. local.
- **N6. Any operator can record a language exemption, back-dated (executed by battery D5f).** The exemption is the utility's own statement with a free-text reference; approving notice wording needs a supervisor, this does not. Worth a line in the application contract, or the supervisor rule, at Ryan's choice.
- **N7. Earlier patches and locks.** `enforce_collections_decision_rule()` differs from -36's only by additions; every late-fee rule (R4g, R4h, R4i, R4k, R4d, the first-issued bill) is kept verbatim (diff of `pg_get_functiondef` between `tally` and the clone). The four carried invariant functions differ from `tally`'s only in list entries. The eight ports only add what -37 requires (received day, terms, fact, citations, the second constraint name); no assertion is removed or loosened. `agency_pledges.received_on` cannot be updated (append-only) and its guard fires after the stamps. Lock order (predicted, from the code): a decision takes -26's subject lock, then rule rows shared, exemptions FOR SHARE in id order, weather keys shared; a close, an exemption's end and a correction each take one lock and then only read; activation takes -33's enrollment lock, then rule rows shared. No cycle found. The "never seen waiting" report did not recur in my run.

## Answers to the brief's six questions

1. **Design and rulings:** implemented, except B1 (the hold's agreed length) and the gap between L4 and behavior (S2).
2. **A path around a rule:** none found for the commit check, the weather, the terms or the pledge's day. S1 and S2 are sendings serving where they should not.
3. **Earlier patches:** fences hold; ports are faithful (N7).
4. **Concurrency:** nothing wrong found (N7).
5. **Tests:** three untested clauses (S5).
6. **Limits:** none blocks. L4 is not true as written (S2); L1 costs a day in one case (N5).

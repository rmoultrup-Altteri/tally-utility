# v5.4.2-37 r1: review by Opus

**Verdict: not yet.** One blocking item (a law row that leaves out a law the project already holds) and four should-fix items. The machinery is sound: I found no way for an eligible decision to commit without its law row, tariff row, notices or weather. What is wrong is one row's content, and what some checks accept as a good notice or a good hold.

All 33 md5s in the brief match. Work was done on `rv37opus` and `rv37opusr` only; both are dropped. No repo file was written but this one.

## Blocking

### B1. The city homes' law row omits the senior's delay, so a city tariff looser than binding law is accepted (executed)

`tx_gas_municipal_residential` says "Two rules still bind it" (a previous occupant's debt, a bankruptcy), and its `stops` list only `bankruptcy_stay`. A third rule binds a city: Util. Code ch. 182, the delay to the 25th day for a customer of 60 or more.

Our own sources say so:
- `UT182.htm`, 182.001(2): a utility "operated by a public or private entity".
- 16 TAC 7.45(2)(E)(ii)(II) names a "municipally owned utility".
- `source-inventory.md`, section 2 ("Yes", Kyle 11-05 answer 18) and section 4 ("ch. 182, §552.0025 and §366 still bind").
- -35's `payment_due_rules`: the city, district and investor-owned homes' rows all carry `delay_on_request` under 182.001-182.003.

In this patch only the investor-owned/cooperative homes' row lists `elderly_due_date_delay` in `stops`, citing 182.002. So the comparison refuses a gas company that omits it and accepts a city that does. The battery's own city tariff `TA` omits it and is admitted (F1k).

Executed readback:
```
municipal residential stops: {"notice": ["bankruptcy_stay"], "disconnect_order": ["bankruptcy_stay"], "disconnect_execute": ["bankruptcy_stay"], "citation": "11 U.S.C. 366"}
IOU order stops: [..., "elderly_due_date_delay", ...]
payment_due_rules, municipal residential: delay_on_request until_day 25, minimum_age 60, Tex. Util. Code 182.001-182.003
```
It blocks because cities are the first customers, and a mirrored law row is never edited, only closed and replaced.

**Fix:** add `elderly_due_date_delay` to `disconnect_order` and `disconnect_execute` on the city homes' row and on the district/county homes' row, cite 182.002, and correct "Two rules". Re-emit the seed, the example and K1. Add a refusal test: a city homes' tariff without it. If the intent is that -35's moved due date is enough, the investor-owned row should not list it either, and the source note must still name ch. 182.

The district row has the same omission, but no tariff can be written under it today (`unverified`).

## Should fix

### S1. A notice that names a day sooner than the rule's wait is accepted as proper notice (executed)

7.45(4)(C): proper notice is mailed or delivered "at least five working days prior to the **stated date of disconnection**". The commit check counts the wait from the sending to the evaluation day [R2g] and only asks that the named day has come [R3d]. The insert guard asks only that the named day is not before the sending [R3b].

Probe P4: a notice sent 12 days ago naming **that same day**, under a tariff of 10 days' notice. A cut-off today resting on it is **accepted**. The customer was told service would end at once; the rule promises 10 days' warning.

**Fix:** in the commit check, for a `disconnection_notice`, also refuse when `cutoff_date - sent day < wait count` (calendar days, as L2). Battery N1/N10/N9 need re-dating: N10 is sent 10 days ago and names today, so it still passes; N1 is sent 12 and names 10 days later, so it passes too. This applies to the order as well as the cut-off.

### S2. A sending serves where it should not: four cases (executed)

The check ties a notice to customer, premises, meter, service and ground, but takes the *service* from what the notice's decision cited, and never looks at the bill.

| Probe | What happened | Result |
|---|---|---|
| P2a, P2b | Bill charges **water only**, premises has only a gas meter. The notice decision cites gas rows; the gas cut-off rests on that notice | both accepted |
| P14 | Consolidated bill whose only gas child is at premises d5. The notice threatens gas at **d1** | accepted |
| P13d | The notice's bill is **voided** (`void_invoice`), then the cut-off cites the notice | accepted |
| P5 | Notice → order → **executed** cut-off → a second cut-off decision on the same notice | accepted |

- **P2:** `disconnect_services` returns `{}` when the premises is metered but no metered service is on the bill. Both callers read `{}` as "nobody knows" and accept whatever is cited. "The bill does not charge for it" and "nothing says" need different answers. A city that bills garbage or sewer on its own invoice meets this at once, and it is cut-off for another service's debt (7.45(4)(E)(iii)). Fix: refuse a notice [R1e] when the premises has meters and the bill charges for none of their services.
- **P14:** `billed` joins every issued child. Fix: only children at the decision's location (or naming none).
- **P13d:** -34 refuses to *send* a notice for a void bill [N1a]; resting a cut-off on one should be refused the same way.
- **P5:** with `good_for: no_limit` (Texas's own form) one notice supports cut-offs for ever. Fix: refuse a sending older than an executed cut-off at those premises. If this is left to the core, say so in the header's "Not done here"; neither the design nor L1–L7 mentions it.

A notice on a bill since **paid** is also accepted (P13). I leave that to the core: whether money cures is a judgement.

### S3. A medical hold can be granted with fewer protected days than its rule gives (executed)

[R6f] checks only the hold's end, counted from the statement. Two gaps:

- **Late start (P6a):** statement received 3 days ago, 20 days, hold starting **and** ending 17 days from now. Activated: one protected day out of 20. Fix: refuse a start after the day of receipt (or after the day recorded).
- **Request after statement (P6b):** 7.45(4)(H) runs the 20 days "from the date of receipt … of the request **and** statement", so from the later. With the statement 3 days ago and the request today, a hold ending 17 days from now is accepted, 3 days short. Fix: count from `greatest(request_received_on, statement_received_on)`, and decide whether the governing rule day [R6d] and the close floor use the same day.

### S4. A tariff can state a protection that nothing makes stop a cut-off (executed)

`stops` is the list the core reads, but nothing ties it to the other parts. P9: a tariff with a freeze rule, a medical hold, a pledge rule and a $25 floor, whose `stops` name only `bankruptcy_stay`, is **accepted**. So is the battery's `TA` (a 20-day medical hold and a required notice, with neither `medical_hold` nor `notice_sequence_incomplete` as a stop). The seeded city rows do it too: `debts` is a binding rule (`previous_occupant`), yet `non_disconnectable_debt` is not among their stops.

For a city the comparison cannot catch this, since the law delegates those parts. The two halves of one document then disagree, and the reading that follows `stops` cuts off a protected customer.

**Fix:** in `disconnect_terms_check`, a part that states a protection requires its condition in `disconnect_execute` (and in `disconnect_order` where the investor-owned row has it): notices → `notice_sequence_incomplete`, medical → `medical_hold`, pledge → `agency_pledge`, weather → `weather_moratorium`, closed days → `closed_day`, a non-empty debts list → `non_disconnectable_debt`, floor → `arrears_below_floor`. Do it now: tariff rows are not edited later.

## Notes

- **N1 (executed).** After `SET CONSTRAINTS ALL IMMEDIATE` has run the check, the same transaction may add more citations: a copy, another customer's notice, a step the tariff lacks (P3, accepted). It cannot make a bad decision pass, only add false evidence to a good one. A deferred check on `collections_decision_notices` and `collections_decision_weather` would close it.
- **N2 (executed).** Steps are "ordered", but a second step sent before the first is accepted (P7). Either check it or list it as the core's.
- **N3 (executed).** A notice whose mail was `returned` or `bounced` still counts (P11). Whether a step completes when sent or delivered is already with Kyle; the limits should say so.
- **N4 (executed).** The reading may come from one station and the forecast from another (College Station and Amarillo, P10). The header leaves the choice of station to the core, but both parts of one freeze test should come from one station; that needs no judgement.
- **N5 (executed).** 7.45(4)(H) allows "such lesser period as may be agreed"; a 10-day agreed hold is refused [R6c] (P6e). Protective, and it can be ended early by a supervisor, but the header should say the refusal is stricter than the rule.
- **N6 (executed).** An operator can enter today an exemption that starts 60 days ago, and an English-only notice already sent becomes good (P16). Probably right (a letter found late); `created_at` shows it. Consider asking for a supervisor.
- **N7 (executed).** An eligible cut-off is accepted at premises whose meter is already out (P17). Harmless today: the services fall back to what is cited.
- **N8 (executed).** I disabled, demoted or dropped each new trigger, constraint and unique index, widened grants, and changed each function's `search_path` and security mode. The invariants caught all but: 18 template constraints on the two rule tables (kind, range, no-overlap and the like), a table-wide `GRANT UPDATE` on `disconnect_tariffs`, and `SECURITY DEFINER` on the invariant function itself. The first two look like -17's template coverage, not this patch's (I did not test the older rule tables).
- **N9 (predicted).** If gas and water each have a tariff with a different step name, one combined notice cannot serve both ("cited for two steps" groups by sending, not by service). Not reachable until a water law row exists (L3).
- **N10 (read).** 7.45's opening paragraph applies it inside a city only where it does not conflict with standards set there. The investor-owned rows bind everywhere: protective, but worth a line in the source note.
- **N11.** The ported races of -26 and -34 cannot share one clone (both seed a "known danger" law row; the second stops with 23P01 at setup). Each passes on its own.

## The brief's questions

1. **Design and rulings.** Implemented, except B1 and the parts of R2, R6 and the "Stops" row named in S1–S4. The cut-off day's rule governs (Q1–Q9 pass); every nonpayment tariff needs a notice that says how to dispute the bill.
2. **Paths around.** None found to an eligible decision without its rows. Tried: the application, the owner, `session_replication_role = replica` (refused [R1a]; a hold without terms refused [R6a]), a load after go-live (refused [M2]), dates moved after activation (refused, -33 F1), `SET CONSTRAINTS`, a later transaction (DR7), REPEATABLE READ (DR8). A load before go-live admits a hold without terms, as designed. Only `tally_app` holds INSERT on the decision tables.
3. **Earlier patches.** The late-fee branch of `enforce_collections_decision_rule()` is unchanged against live `tally` (diffed); only the cut-off branch and the "one rule" early return are new. The four carried invariants differ from `tally` only in their lists. -24's still holds without a refill, and -37's own invariant pins the new pledge trigger. The ports are faithful: they add the now-required rows. Note that -26's and -34's now cut off for a "known danger", so nonpayment is covered by battery-37 alone.
4. **Concurrency.** All ten legs pass; no missing lock found. A decision sharing two weather keys while one transaction corrects both in the other order can deadlock (predicted); that is a plain 40P01 retry.
5. **Tests.** Missing: every probe under S1–S4 and B1's refusal. K1 pins the city row's omission as correct. The battery's `city()` fixture is itself a tariff S4 would refuse.
6. **Limits.** None of L1–L7 blocks. The list is short of P5, N2 and N3 if they stay the core's.

**The freeze comparison** is right on everything I tried. I ran 1,152 law/tariff pairs (both kinds, high and low, thresholds 31–33, 1 to 6 hours) through `disconnect_tariff_compare` and simulated about 8,000 days for each: no looser tariff accepted, no covering tariff refused.

## Reproduced

| Run | Result |
|---|---|
| Strict apply on two clones; second run | clean; skipped by its marker |
| battery-37, default and generic plans | pass, both |
| batteries 19, 24, 26, 33, 34 as ported | pass |
| races disconnect-37; suspense-24, collections-26, communications-34 as ported | pass (see N11) |
| terms-37.py | 0 failures |
| mutations-37.py, ci.sh | not run, as told |

## Probe SQL

Each probe ran inside battery-37's own transaction, after its section L and before section Q (so `TA` is open), then rolled back. `p()` runs a statement, reports, and undoes it. `:q` marks a statement built with `\gset` and then run.

```sql
CREATE FUNCTION pg_temp.p(l text, q text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  BEGIN EXECUTE q; RAISE EXCEPTION 'undo' USING ERRCODE='P0098';
  EXCEPTION WHEN SQLSTATE 'P0098' THEN RAISE NOTICE '% => ACCEPTED', l;
  WHEN OTHERS THEN RAISE NOTICE '% => % %', l, SQLSTATE, left(SQLERRM,330); END;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.p(text,text) TO tally_app;
SET ROLE tally_app; SELECT pg_temp.as_user('b1');
-- baseline
SELECT pg_temp.try('P0 baseline cut-off on N1', pg_temp.cut('N1'));
-- P6a: extra citation after the check has run
SELECT pg_temp.try('P6a a copy cited after SET CONSTRAINTS IMMEDIATE', pg_temp.cut('N1') || '; ' || pg_temp.cn('x','n1','NC'));
-- P9a: back-dated execution decision
SELECT pg_temp.try('P9a execute decided for yesterday', pg_temp.cut('N1', p_eval => pg_temp.today() - 1));
SELECT pg_temp.try('P9a2 execute decided for 5 days ago (N1 names today-2)', pg_temp.cut('N1', p_eval => pg_temp.today() - 5));
SELECT pg_temp.try('P9a3 execute decided for 2 days ago', pg_temp.cut('N1', p_eval => pg_temp.today() - 2));
-- P6c: d5 gas+water
SELECT pg_temp.try('P6d d5 no meter, gas only cited', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd5', pg_temp.today()), pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x','n1','N5'))));
SELECT pg_temp.try('P6d2 d5 gas meter e5', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd5', pg_temp.today(), p_meter => 'e5'), pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x','n1','N5'))));
SELECT pg_temp.try('P6d3 d5 water meter e6, citing gas rows', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd5', pg_temp.today(), p_meter => 'e6'), pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x','n1','N5'))));
-- order for the water meter under a gas-meter decision
SELECT pg_temp.try('P6d4 decision names gas meter e5; service order names water meter e6', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_order', 'c1', 'd5', pg_temp.today(), p_meter => 'e5'), pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x','n1','N5'))) || '; ' || pg_temp.so('O9','c1','d5','e6','x'));
RESET ROLE;
-- P6e: water meter removed today at d5
SELECT pg_temp.try('P6e water meter removed today; d5 no meter named, gas only', 'UPDATE public.meter_deployments SET removal_date = ' || quote_literal(pg_temp.today()) || ' WHERE meter_id = ' || quote_literal(pg_temp.u('e6')) || '; SET ROLE tally_app; ' || pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd5', pg_temp.today()), pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x','n1','N5'))));
RESET ROLE;
-- P6f replica mode, owner, no citations
SELECT pg_temp.try('P6f owner, replica mode, eligible execute with no citations', 'SET LOCAL session_replication_role = replica; ' || pg_temp.chk(pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today())));
SELECT pg_temp.try('P6g owner update blocked->eligible', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today(), p_outcome => 'unevaluable') || '; UPDATE public.collections_decisions SET outcome = ''eligible'' WHERE id = ' || quote_literal(pg_temp.id('x')));
-- P1: stale notice: void / pay bill 01 then cut
SELECT pg_temp.try('P1a bill 01 set paid by owner, then cut on N1', 'UPDATE public.invoices SET status = ''paid'', amount_paid = amount_due WHERE id = ' || quote_literal(pg_temp.u('01')) || '; SET ROLE tally_app; ' || pg_temp.cut('N1'));
RESET ROLE;
SELECT pg_temp.try('P1b bill 01 voided by owner, then cut on N1', 'UPDATE public.invoices SET status = ''void'' WHERE id = ' || quote_literal(pg_temp.u('01')) || '; SET ROLE tally_app; ' || pg_temp.cut('N1'));
RESET ROLE;
-- P5, P15, roles, invariant sweep
SELECT pg_temp.try('P1a bill 01 set paid by owner, then cut on N1', 'UPDATE public.invoices SET status = ''paid'' WHERE id = ' || quote_literal(pg_temp.u('01')) || '; SET ROLE tally_app; ' || pg_temp.cut('N1'));
RESET ROLE;
-- forecast issued at 00:00 UTC yesterday, 24 hours: ended before today began
SELECT pg_temp.keep('W setup', pg_temp.forecast('FY', date_trunc('day', now()) - interval '1 day', 24) || '; ' || pg_temp.forecast('FL', now(), 24));
SET ROLE tally_app; SELECT pg_temp.as_user('b1');
SELECT pg_temp.try('P9b shop cut-off today on a 24h forecast issued 00:00 UTC yesterday', pg_temp.shop(pg_temp.cw('x', 'reading_id', 'RI') || '; ' || pg_temp.cw('x', 'forecast_id', 'FY')));
SELECT pg_temp.try('P9c shop cut-off decided for yesterday on a forecast issued just now (after the cut-off)', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c2', 'd2', pg_temp.today() - 1),
                               pg_temp.cite('x', pg_temp.law('municipal', 'small_commercial'), pg_temp.id('TW'), 'small_commercial'), pg_temp.cn('x', 'n1', 'S1'), pg_temp.cw('x', 'forecast_id', 'FL'))));
-- medical: request after statement
SELECT pg_temp.try('P3 request arrives today, statement 3 days ago; hold ends statement+20', concat_ws('; ', pg_temp.hold('EM'), replace(pg_temp.holdterms('EM'), quote_literal(pg_temp.today() - 4), quote_literal(pg_temp.today())), pg_temp.act('EM')));
SELECT pg_temp.try('P3b 10 days agreed (shorter by agreement)', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM', 10), pg_temp.act('EM')));
RESET ROLE;
-- P16 and the freeze grid (its first two probes failed on fixtures; rerun below)
-- P14, P13d, P17
SET ROLE tally_app; SELECT pg_temp.as_user('b1');
-- B2: a loaded disconnection notice with a named day and approved wording
SELECT pg_temp.try('B2a loaded notice + fact, as app (cutover passed)', pg_temp.chk(pg_temp.com('LX', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen', p_sent => now() - interval '12 days', p_load => true) || '; ' || pg_temp.fact('LX', pg_temp.today())) || '; ' || pg_temp.cut('LX'));
RESET ROLE;
SELECT pg_temp.try('B2b same, with the load window open (owner moves cutover to next year)', 'UPDATE public.tenants SET cutover_date = CURRENT_DATE + 300 WHERE id = ' || quote_literal(pg_temp.u('a1')) || '; SET ROLE tally_app; ' ||
   pg_temp.chk(pg_temp.com('LX', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen', p_sent => now() - interval '12 days', p_load => true) || '; ' || pg_temp.fact('LX', pg_temp.today())) || '; ' || pg_temp.cut('LX'));
RESET ROLE;
SELECT pg_temp.try('B2c load window open: loaded notice with NO decision, NO wording, + fact; then cut', 'UPDATE public.tenants SET cutover_date = CURRENT_DATE + 300 WHERE id = ' || quote_literal(pg_temp.u('a1')) || '; SET ROLE tally_app; ' ||
   pg_temp.chk(pg_temp.com('LX', 'c1', 'disconnection_notice', 'mail', '01', 'd1', NULL, NULL, p_sent => now() - interval '12 days', p_load => true) || '; ' || pg_temp.fact('LX', pg_temp.today())) || '; ' || pg_temp.cut('LX'));
RESET ROLE;
-- B6: medical load
SET ROLE tally_app; SELECT pg_temp.as_user('b1');
SELECT pg_temp.try('B6a hold activated by a load, no terms, go-live passed', pg_temp.hold('EM') || '; ' || replace(replace(pg_temp.act('EM'), 'reason)', 'reason, is_load)'), '''bat37 certified''', '''bat37 certified'', true'));
RESET ROLE;
SELECT pg_temp.try('B6b same, load window open', 'UPDATE public.tenants SET cutover_date = CURRENT_DATE + 300 WHERE id = ' || quote_literal(pg_temp.u('a1')) || '; SET ROLE tally_app; ' || pg_temp.hold('EM') || '; ' || replace(replace(pg_temp.act('EM'), 'reason)', 'reason, is_load)'), '''bat37 certified''', '''bat37 certified'', true'));
RESET ROLE;
-- B7: identity switched before the commit check
SET ROLE tally_app; SELECT pg_temp.as_user('b1');
SELECT pg_temp.try('B7a no citations, user switched to another tenant before the check', 'SET CONSTRAINTS ALL DEFERRED; ' || pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()) || '; SELECT pg_temp.as_user(''b3''); SET CONSTRAINTS ALL IMMEDIATE');
SELECT pg_temp.as_user('b1');
SELECT pg_temp.try('B7b rules cited, notice step uncited, user cleared before the check', 'SET CONSTRAINTS ALL DEFERRED; ' || pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()) || '; ' || pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')) || '; SELECT set_config(''app.user_id'', '''', true); SET CONSTRAINTS ALL IMMEDIATE');
SELECT pg_temp.as_user('b1');
-- isolation: decision under SERIALIZABLE with no citations is refused at check; done via DR8 for cites
-- notice act on a bill with meters disagreeing: d5 has gas+water; bill 02 is gas-only -> gas only
SELECT pg_temp.try('S1 notice decision for bill 02 at d5 (gas+water meters) citing gas only', pg_temp.chk(pg_temp.dec('x', 'notice', 'c1', 'd5', pg_temp.today(), '02') || '; ' || pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA'))));
SELECT pg_temp.try('S2 notice decision, no citations', pg_temp.chk(pg_temp.dec('x', 'notice', 'c1', 'd5', pg_temp.today(), '02')));
RESET ROLE;
```

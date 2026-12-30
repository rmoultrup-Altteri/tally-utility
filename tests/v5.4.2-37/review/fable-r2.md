# Fable review: v5.4.2-37 r2 (when service may be cut off)

**Date:** 2026-12-30 (the database's UTC day throughout the run). **Reviewer:** Fable, alone; no `opus-r2.md`, `codex-r2.md` or `codex-r2-probes/` was read.

**Verdict: ready.** I found nothing blocking: no path by which service is cut off without its rule rows, its notices, its wait or its weather, and no error in a format or a law row that the mirror would freeze. Five should-fix items (S1 to S5) and eight notes. S1 to S4 are each a few lines of trigger body or one line of the application contract; none changes a document format or a seeded row, so each can also follow in a later patch. Fixing them before the mirror is cheaper than after; that is the author's and Ryan's call.

## What was done

- The brief's md5 matches `review-brief-37-r2.md5`. All 36 md5s in its two tables match (16 frozen files, 20 law files).
- Clones `rv37fable` and `rv37fabler` made from `tally`, TEMP revoked, frozen r2 applied strictly; a second apply was skipped by its marker (`disconnect_rules exists; nothing to do`). Both clones and the copied patch file in the container are dropped. `tally`, `sql/tu.sql` and the repo are untouched; this file is my only write.
- **Reproduced:** `battery-37` 256 PASS under default plans and under `plan_cache_mode=force_generic_plan`; `disconnect-37.sh` on `rv37fabler`: DR1 to DR8 all pass, rc 0; `terms-37.py` (run against my clone, `LAWC_DB=rv37fable`): 0 failures; all 16 `assert_*_invariants()` pass on the patched clone.
- **Not run**, per the brief: `ci.sh`, `mutations-37.py`. Eight single faults were planted by hand, each inside the battery's own rolled-back transaction (S5).
- Two `crystaldba/postgres-mcp` containers were running when I started; nothing ran short of memory.
- **Probes** ran as the battery's own fixtures (its lines 1 to 1037) plus the statements quoted below, in one rolled-back transaction, as `tally_app` under `app.user_id` unless marked owner. `try()` runs a statement in a subtransaction and prints ACCEPTED or the SQLSTATE and message. Helper names (`tar`, `dec`, `cite`, `sent`, `cut`, `chk`, `next`, `close`, `oth`) are the battery's.

---

## S1. A notice mailed in the evening, naming the earliest lawful day, never serves (executed)

**What it does.** The new "named a day too soon" rule [R3f] subtracts the UTC date of the sending from the day the notice names. The named day is a calendar day printed on the notice, so a local day. After 6 p.m. Central (7 p.m. in summer) the UTC date is already tomorrow. A notice run at 7 p.m. that names the day exactly ten local days later, under a ten-day rule, is therefore counted as nine days and refused, and R3f refuses for good: waiting does not mend it. In r1 the same UTC effect cost one day of waiting (my r1 note N5, on the wait [R2g]); r2 makes it permanent, and it is found only on the day of the cut-off, for every notice of that evening's batch. Limit L1 says "the core applies local days", which is exactly the behavior that walks into this. `application/APPLICATION-CONTRACTS.md` has no line on it yet.

**Evidence.**

```sql
-- sent at 01:00 UTC twelve UTC days ago (7 p.m. Central the evening before), naming the 10th local day after
SELECT pg_temp.try('C1', concat_ws('; ',
  pg_temp.chk(pg_temp.com('NV', 'c1', 'disconnection_notice', 'mail', '01', 'd1', 'DN', 'VAen',
      p_sent => date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC' - interval '12 days' + interval '1 hour') || '; ' || pg_temp.fact('NV', pg_temp.today() - 3)),
  pg_temp.cut('NV')));
-- REFUSED 23514 … communication … went out 2026-12-18 and named 2026-12-27; the rule it was sent under gives at least 10 days, so it warned of nothing [R3f]
-- C1b, the same notice naming one day more: ACCEPTED
```

**Fix, one of:** (a) a line in the application contract and in L1: a notice names a day at least the rule's count after the **UTC** date of its sending; (b) count from the premises' local day (the schema has `premise_time_zone_as_of` since -28); (c) refuse the too-short named day when the notice is recorded, not weeks later at the cut-off, so the clerk learns at once. (a) is enough to mirror on.

## S2. "The rule the notice was sent under" is read as the rule its decision cited, which is not the rule of the day it went out when the tariff changed in between (executed)

**What it does.** R3f takes the wait from the tariff row the notice's own decision cited. A notice decision is good for 30 days, and -34 lets a notice go out on it after the tariff row it cited has been closed. So where a city changes its notice period between the decision and the sending:

- **Lengthened (5 days to 10):** a notice sent after the change, naming a day 6 days off, passes R3f by the old 5. It named a day too soon for the rule in force when it went out, and it still serves once 10 days have passed. That is r1's finding 2 (Codex B1, Opus S1) surviving for this sequence.
- **Shortened (10 days to 5):** a notice sent after the change, naming a day 6 days off, is honest under the rule in force that day and is refused for good by the old 10.

Ryan's ruling itself holds in both: the cut-off's own day decides how many days must have passed (R2g; battery Q5 to Q7), and nothing is cut off before the named day.

**Evidence** (class `other` for c1, so the battery's residential rows are left alone; `DX` replaces the notice decision `DN`, recorded 20 days ago).

```sql
-- B2: decided under 5 days; rule made 10 days, 15 days ago; notice sent 12 days ago naming 6 days off; cut-off today under the 10-day row
SELECT pg_temp.try('B2', concat_ws('; ', 'SET LOCAL ROLE tally_app',
 pg_temp.tar('TX1','a1','other', pg_temp.city(pg_temp.steps(pg_temp.step('{"wait": {"count": 5, "unit": "calendar_days"}}')))),
 pg_temp.chk(pg_temp.next(pg_temp.dec('DX','notice','c1','d1', pg_temp.today()-20,'01'),'DN') || '; ' || pg_temp.cite('DX', pg_temp.law('municipal','other'), pg_temp.id('TX1'),'other')),
 'RESET ROLE; SELECT pg_temp.backdate_dec(''DX'', interval ''20 days''); SET LOCAL ROLE tally_app',
 pg_temp.close('TX1', pg_temp.today()-15),
 pg_temp.tar('TY','a1','other', pg_temp.city(), 'nonpayment', pg_temp.today()-15),
 pg_temp.chk(replace(pg_temp.sent('NX',12, pg_temp.today()-6), pg_temp.id('DN')::text, pg_temp.id('DX')::text)),
 pg_temp.chk(concat_ws('; ', pg_temp.dec('x','disconnect_execute','c1','d1',pg_temp.today()), pg_temp.cite('x', pg_temp.law('municipal','other'), pg_temp.id('TY'),'other'), pg_temp.cn('x','n1','NX')))));
-- ACCEPTED
-- B1: the mirror image (TX1 ten days, TY five): REFUSED 23514 … went out 2026-12-18 and named 2026-12-24; the rule it was sent under gives at least 10 days … [R3f]
```

**Fix, either:** measure by the tariff row in force on the day the notice went out (same utility, service, system, class and ground as its decision cited); or have the sending itself refuse a cut-off notice whose decision's tariff row is not in force that day, so the decision is made again first. The second closes both directions with one check.

## S3. The too-soon check is skipped, silently, where no step of the notice's own tariff matches (executed)

**What it does.** R3f looks, in the notice's own tariff, for a step of the notice's kind with the same step name as the step it is now cited for; only where that tariff has no step of that name does it fall back to every step of the kind. Where the old tariff used the name for a step of another kind (`n1` a door hanger, `n2` the notice) and the new tariff calls its notice `n1`, nothing matches, the wait read is NULL, the comparison is NULL, and the notice passes unmeasured.

**Evidence.**

```sql
-- own tariff: n1 door hanger, n2 notice (10 days). Notice sent 12 days ago naming 3 days off. Later tariff: n1 notice (10 days).
SELECT pg_temp.try('P1', concat_ws('; ', 'SET LOCAL ROLE tally_app',
 pg_temp.tar('TX1','a1','other', pg_temp.city(pg_temp.steps(pg_temp.step('{"id":"n1","notice":"door_hanger","channels":["door_hanger"],"contents":[],"wait":{"count":1,"unit":"calendar_days"}}'), pg_temp.step('{"id":"n2"}')))),
 … the same DX, backdate, sending (naming today-9), close of TX1 at today-3, TY = city() from today-3, and cut-off as in S2 …));
-- ACCEPTED
-- P1c, control, own tariff n1 the notice step: REFUSED 23514 … named 2026-12-21; the rule it was sent under gives at least 10 days … [R3f]
```

Related, by the code: where the fallback is used and the old tariff had two notice steps, the **shortest** wait is taken (`min`), the looser reading.

**Fix:** treat a NULL wait as a refusal (`IF v_wait IS NULL OR v_named - v_day < v_wait`), or fall back to the steps of the kind whenever the same-name step is not of the kind. One line either way.

## S4. A consolidated bill that carries a service line of its own threatens every premises (executed)

**What it does.** r1's finding 3 (a notice for a bill that charges only at other premises) is closed for child bills: a child's lines count only at the child's premises. A parent bill names no premises, and its own lines are counted as "here" everywhere (`coalesce(b.location_id = …, true)`). Nothing in the schema keeps service lines off a parent (the charge type `consolidated_summary` exists for a parent's lines, with any service). The battery's own check, N4d, first rewrites the parent's line to `general`, "as the owner alone can". With a gas summary line on the parent, a notice decision at a premises the bill does not charge is accepted again.

**Evidence** (owner; N4d's fixture without the rewrite to `general`: parent 04 keeps its gas line, typed `consolidated_summary`; child 05 charges gas at d5).

```sql
SELECT public.disconnect_services(… invoice 04, premises d1 …), public.disconnect_services(… invoice 04, premises d5 …);
-- {gas} / {gas}        (N4d, with the parent's line general: NULL / {gas})
SELECT pg_temp.try('P4b', 'SET LOCAL ROLE tally_app; ' || pg_temp.chk(pg_temp.dec('DZ','notice','c1','d1',pg_temp.today(),'04') || '; ' || pg_temp.cite('DZ', pg_temp.law('municipal'), pg_temp.id('TA'))));
-- ACCEPTED
```

**Fix:** where the bill has issued, unvoided children, read the children's lines only; or record in the contract that a parent bill carries `general` lines only and let a check hold it.

## S5. Five new clauses are not tested: the battery passes with each changed (executed)

By hand: `CREATE OR REPLACE` of the function with one edit, inside the battery's transaction, then the frozen battery. Six edits, to five clauses, each ran clean (251 PASS) to H5, the function-fingerprint pin, which catches any edit and tests no behavior. Two controls were caught by a behavior test.

| Edit | First failure |
|---|---|
| R3f: the fallback for a tariff that lacks the step name removed (`OR NOT jsonb_path_exists(…)`) | H5 only |
| R3f: `min` of the waits made `max` | H5 only |
| R2k: the next step measured from the prior step's **first** sending, not its last (`v_gone := v_first`) | H5 only |
| R6c: the law's own say on a shorter hold dropped (`v_law … IS DISTINCT FROM 'true'` made `false`) | H5 only |
| R2m: the meter condition removed (a notice then serves once per premises, not per meter) | H5 only |
| R2l: a paid bill kills its notice on every ground, not only nonpayment | H5 only |
| control, R5g: forecasts only counted | W2h4 |
| control, R6g: one day's grace | M1d4 |

(The sixth row refuses more, not less; it shows only that "for nonpayment" is unpinned.) **Add:** a notice whose own tariff names its step otherwise (short and long); a first step in two languages sent on different days, with the second step between them; a shorter hold where the law forbids it and the tariff, written before the law tightened, allows it; a second meter at the premises cut off on the same notice.

---

## Notes

- **N1. Every r1 finding is answered; two only for the example given.** Finding 2 (the day named too soon): S2, S3. Finding 3 (a bill that charges elsewhere): S4. The other twelve are closed by the rule stated, each with a check that fails without the fix where I planted one (S5's controls; the author's M86 to M111 by their list). My own r1 items: B1 closed (`shorter_by_agreement` in both formats, the Texas investor-owned row `true`, the hold's `shorter_agreed_on`; M1b to M1b5, F2i); S1 closed for a paid or void bill [R2l] and a served notice [R2m], the rest stated as limit L9 and the header's "the core's" list; S2 closed [R2n]; S3 closed [R5c]; S4 closed (district large customers `unverified`; the city rows' note corrected with the 1989 act); S5 closed (D2r, D2s, D2t).
- **N2. A notice serves once (executed).** After an executed visit, a second execution decision the same day resting on the same notice is refused [R2m], location-wide and naming the meter (`P3a`, `P3b`); an order or execution naming a bill is refused by -26 [C3a], so the bill cannot be used to narrow the services a location-wide cut-off must cite (`P2a`, `P2b`). By the code: a visit that did not execute leaves the notice good; a cut-off of one meter leaves a location-wide notice good for the premises' other meter, and refuses a later location-wide decision.
- **N3. Paid, part paid, written off (executed).** `paid` and `void` refuse; `partial`, `write_off` and `held` do not (`P5`). A payment reversed makes the bill unpaid again and the notice serves again. One consequence for the application contract: a notice dies when **its** bill is paid, so a customer three bills behind who pays only the oldest, where the notice names the oldest, resets the notice each time. The core should name the newest overdue bill, or the contract should say which. A written-off bill's notice still serves; if a written-off debt may not ground a cut-off, that is a debt code, the core's.
- **N4. Steps in order (executed and by the code).** Two languages on one day, then the next step: accepted (`B3b`). One sending as steps 1 and 3 of three: refused [R2k] (`B3c`). The format's least wait is 1, so one sending can never be two steps. A late Spanish sending of step 1 pushes step 2 back (it is measured from the step's last sending): the protective reading; a decision should cite only the sendings it rests on. Two services share step names across their tariffs, and each cited sending is checked under every service's loop, so a gas notice and a water notice cited together would each fail the other's [R2b]; with law rows for gas only (L3) this cannot arise yet. It needs a look when a second service gets rows.
- **N5. Weather hours (by the code; W2h2 to W2h4 reproduce).** A forecast must reach the rule's hours past 00:00 UTC of the cut-off's day. 00:00 UTC is 6 p.m. Central the evening before, so the check guarantees cover until 6 p.m. local on the day of the cut-off, not "the next 24 hours" after a 2 p.m. cut-off. The database has no hour of the cut-off (left for later, with the hour of the day), so judging cover stays the core's; the comment's "the hours after the cut-off" says more than is checked. One station [R5g] counts readings and forecasts, not advisories (a county's): right.
- **N6. Medical holds (by the code; M1b to M1i2 reproduce).** The later of request and statement is used for the rows' day, the start [R6g], the end [R6f] and both close floors. A shorter hold needs the day agreed, the tariff's leave, and the law's where the law has a rule; a city's tariff decides alone, since the law delegates. The start may be any day up to the day both were in; an open-ended hold still passes.
- **N7. The stops list [F1c] (executed).** Every example tariff (Brady, Brenham, CPS, Sealy, Stinnett, the known danger) and every Texas and fixture law document passes `disconnect_terms_check`, **except** `law/fixtures/disconnect-states/examples/disconnect.pa_residential.yaml`: it states a notice, closed days, barred debts and a floor, and its list has only `bankruptcy_stay, dispute, medical_hold`, so the database would refuse it as a law row ("arrears_below_floor in disconnect_execute, … closed_day …, non_disconnectable_debt …, notice_sequence_incomplete … [F1c]"). `terms-37.py` checks the format only. Correct the fixture's list. A law row with a medical rule and a list that omits it is refused; one that delegates its list is accepted and its tariff is then asked (`B12a`, `B12b`). Not tied to the list, reasonably: the earliest day (no condition exists for it), and a notice that says how to dispute where the city does not stop for a dispute (the city's policy). No honest tariff I could build was refused.
- **N8. Law rows, ports, limits, concurrency.** The senior's delay is in the city and district rows for homes, for the order and the cut-off, and a city tariff without it is refused (F1g2); the repo's inventory records Util. Code 182.001 to .005 as binding a public or private entity (Kyle 11-05), and -35's due-date rows already rest on it. The three district rows are `unverified` on every unread part. The ports of -19 and -33 changed only their fixture tariff (the stop lists, `shorter_by_agreement: false`); no assertion changed. Limits L1 to L9: none blocks; L1 needs S1's line. The calendar-day count of a rule in working days (L2) is a floor under the core's own count and is not blocking: tightening it later changes no format and no stored row, and nothing is live. The other two points of the scenarios' note (a plan's terms; a break recorded in error) are additive or Kyle's. Concurrency: R2l and R2m read the bill's status and the visits without a lock of their own (predicted); a payment or a visit committing beside the decision is not seen, the window is one transaction, and an execution decision lives one day. The lock order is r1's; DR1 to DR8 pass.

## Answers to the brief's six questions

1. **Every r1 finding answered?** Yes, two of them only for the example given: the day named too soon (S2, S3) and the bill that charges elsewhere (S4).
2. **Did r2 break, loosen or refuse an honest act?** One honest act refused for good: the evening sending (S1); and the shortened-tariff case of S2. Nothing loosened.
3. **A path around a new rule?** S2 (lengthened), S3, S4. None reaches a cut-off without its rows, notices, wait or weather. Roles, replica mode and the history load behave as in r1 (a loaded notice is now refused [R2n]).
4. **Concurrency.** Nothing wrong found; see N8.
5. **The tests.** Five untested clauses (S5); the Pennsylvania fixture (N7).
6. **Limits.** None blocking.

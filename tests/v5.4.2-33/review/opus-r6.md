# Opus review: v5.4.2-33 r6 (program enrollments)

**Verdict: ready.** Nothing blocking. Two wording items (S1 in the patch header, S2 in AC-69 and the decision record), with no change to behaviour, and three notes.

**Setup (executed).** All eight frozen files match the brief's md5s. The live `battery-33.sql`, `races/enrollments-33.sh` and `mutations-33.py` are identical to the frozen copies. The brief matches `review-brief-33-r6.md5` (`e1251f81…`). I cloned `rv33opus6` from `tally` and revoked TEMP from PUBLIC, `tally_app` and `tally_core` right away. Then I applied `patch-33-frozen-r6.sql` strictly (`search_path=''`, `check_function_bodies=on`, ON_ERROR_STOP), twice. Both runs exit 0; the second is skipped by its marker. The battery passes **245** checks ("all checks passed"). After it, `enrollments-33.sh rv33opus6` passes **20** legs, none inconclusive. I then rebuilt the clone for one hand-made mutant run (below), and dropped it at the end. I did not run the ported batteries, `mutations-33.py` or `ci.sh`.

## Round-5 findings

| r5 finding | Status | Evidence |
|---|---|---|
| The UTC note said every effect fails toward protection (Codex N5, Fable S1) | **Closed for the breach case** (read). Partly open for the go-live case: see S1 | The header now has an "against the customer" bullet for an installment due today, breachable from 6 pm Central on the due date, and points to AC-69. AC-69 and the DECISION-LOG entry (money, -33 r6) give the same example (due Dec 20, the database admits a breach from 6 pm Central Dec 20, the core waits until midnight Central Dec 21). Winter: 6 pm CST = 00:00 UTC; summer: 7 pm CDT. Both are right. |
| The "set today" edge was not held one day out (my S1) | **Closed** (executed) | M2x1 passes: tenant `ad`'s go-live recorder row is aged exactly one day, the go-live (today−5) has passed, and it is moved to today+10; the load is refused at [M2]. Since the new cutover is in the future, `v_today > v_cutover` is false, so the refusal can only come from the closure row; it is the right reason. The mutant `>= v_today - 1` (M86k), applied by hand to a fresh clone, first fails at **M2x1** ("accepted"), after 195 passes, before the H5a pin. In r5 the same mutant passed every behavioural check. |
| Function comment said r4; "latest" by seq unexplained; a sequence reordered by restore or failover (Fable N1, N7, N8) | **Closed** (read) | The comment now reads "r4, r5". The header explains "latest" = highest seq (an uncached identity in write order, writers wait on the tenant row). The reorder claim holds; see N2. |
| No behavioural check tells seq order from time order (Fable N2) | **Accepted as stated** (read) | Plan item 4: a time-order mutant could be told apart only with artificially reordered rows, which no real path produces. The body pin holds the `ORDER BY h.seq`. |
| The app can pick a history row's seq (my r5 N2; -02's table) | **Closed as routed** (read) | Board line 89 records it for the owner of `tenant_configuration_history`, as fail-closed and outside -33. |

**Behaviour (question 2), read.** The patch diff touches only header comments and the `COMMENT ON FUNCTION` text; no function body, trigger, grant or list changed. The battery diff adds one tenant (`ad`), its operator `c0` and customer `e5`, one aging call, one owner move, and the M2x1 check. The tenant, operator and customer ids are new, so no other check's fixture changes. The mutation diff adds only M86k.

## S1 (wording; predicted from the code, with an executed part): the go-live correction also cuts against protection, and the header gives only one direction

The header's "toward protection" bullet says: "a go-live typed wrong and corrected across 6 pm Central is corrected on a later UTC day, and closes loading." That is true. The reverse is also true and is not stated. Take a past go-live recorded after 6 pm Central and corrected the next local morning, before 6 pm. Both changes fall on the same UTC day, so the trigger counts the go-live as "set today" and **does not close loading**. That happens even though the wrong go-live was in force across a local midnight, which by local days is "in force before today".

- Executed part: on the clone, in a rolled-back transaction, I created a tenant whose go-live was today−5, then dated its one recorder row 00:01 UTC Dec 20 (6:01 pm Central Dec 19). Moving the go-live at 23:18 Central (05:18 UTC Dec 20) recorded **0 closures**. So a row from just after 6 pm Central counts as "today" for the whole of the next UTC day, which runs until 5:59 pm Central the following local day.
- Predicted part: a correction at, say, 10 am Central Dec 20 (16:00 UTC Dec 20) falls on that same UTC day, so it closes nothing either. I could not run this one, because the clock was past 6 pm local.

What it costs: little. Loads stay open after a wrong go-live was in force overnight. M3 still refuses a load on any enrollment that already has a live event, and the window is at most one UTC day, the same size as the direction the header does state. I see no need for a ruling. But r5's error was exactly a direction claim that holds only one way, and question 1 asks for both directions. Suggested wording: "a go-live corrected on the same UTC day closes nothing, and one corrected on a later UTC day closes loading. Measured in local days, this may close a correction made the same evening, or leave open one made the next morning before 6 pm." Comment only, no behaviour change.

## S2 (wording in AC-69 and the decision record; read): which time zone is "the utility's own" is not named, and "the schema has none" is not quite right

- AC-69 tells the core to wait until the due date "has ended in the utility's own time zone (in Texas, from midnight Central …)". The schema has no tenant time zone, so the core needs to be told where that zone comes from. The schema does hold zones for premises: `premise_time_zone_as_of` and `invoice_time_zone_as_of` (-16, built on place facts) answer the IANA zone of a premise or an invoice on a date. El Paso and Hudspeth counties are Mountain time (tu.sql 27190, 27202), so "in Texas, midnight Central" is wrong for a utility there (its day ends at 11 pm Central). Suggested: AC-69 names the source, for example the enrollment's premise zone via `premise_time_zone_as_of` (or the invoice's, for an installment billed on an invoice). If the intent really is one zone per utility, AC-69 should say it is not stored yet and where the core gets it. Either way, the Texas example should say "Central (Mountain in El Paso and Hudspeth counties)".
- The DECISION-LOG entry's "Not chosen" says the schema "has none" (no local time zone). More exactly: it has a premise zone lookup but no utility zone. This does not change the decision (the reason not chosen still stands: departing from UTC would be a cross-patch change), but the record should be accurate, since it is meant to defend the choice later.

## N1 (read): the r4 entry still says "Both fail toward protection" with no pointer

The correction lives in the new r6 entry ("Correction (same day) of the r4 entry's r5 note below"). The r4 entry's own note is unchanged and does not point forward. Someone who reads only the r4 entry, which is where a search for P4b's day rule lands, sees the wrong claim. Suggest a short "(corrected: see 2026-12-19 money, -33 r6)" after it, if the log's conventions allow amending an old entry's note.

## N2 (read): the "reordered sequence closes loading" claim holds

Rows are written in time order, and while the recorder is on the true latest row names the current go-live. Suppose a restore makes an older row rank highest by seq. That row's `effective_from` is no later than the true latest's. So it can show "set today" only if the true latest is also from today, and then it must also name the current value. Otherwise it names an earlier day or another value, and loading closes. A reordering therefore cannot invent a "set today" that the true order would not give. A sequence reset lower collides on `seq`'s unique key (fails closed). A jump forward after a crash keeps the order.

## N3 (executed): the M2x1 fixture is exact under any session time zone

`age_history('ad', 1)` subtracts one calendar day in the session's zone. Even across a daylight-saving change, where that is 23 or 25 hours, the UTC date of `now() − 1 day` is still today−1 at any hour, so M2x1 always tests exactly "recorded yesterday". It also fills the gap between M2y/M2s (today) and M2x (60 days ago) for any mutant that widens "today" by 1 to 59 days.

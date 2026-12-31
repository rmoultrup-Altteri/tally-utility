# Fable — v5.4.2-37 r10 (check of the changes since r9)

**Verdict: ready.**

Hashes: the brief matches `review-brief-37-r10.md5`; all 16 frozen files and all 21 law files match the brief's tables (executed). The twelve frozen files with no r9-to-r10 diff are byte-identical to their r9 copies (executed, `cmp`). The nine seed calls in `law/disconnect/disconnect_rules.seed.sql` are embedded verbatim in the frozen patch, and the sha256 the patch names is the YAML's (executed).

Runs on my own clones, frozen r10 applied strictly (`search_path=`, `check_function_bodies=on`), both dropped afterwards:

- `battery-37-frozen-r10.sql` on `rv37fable`: "all checks passed", 410 PASS lines, no FAIL (executed).
- `disconnect-37-frozen-r10.sh` on `rv37fabler`: "all legs pass" (executed).
- My probes: the frozen battery cut after D2r16, five cases added, ROLLBACK (executed; described under question 2).

## B — blocking

None.

## S — should fix

None.

## Question 1: the two 7.45 rows and their notes

Both notes read sentence by sentence against `tac7-45.txt` (opening paragraph, (2)(D), (4)(A)-(H), (6)(D)), `tac7-460.txt`, and Kyle's answers of 2026-12-30; the stored text was read back from the clone (executed). Every sentence holds.

Residential:

| Sentence | Source | Result |
|---|---|---|
| What (C), (F), (E), (H) and 7.460 cover | 7.45(4); 7.460(b) | right |
| In force from December 5, 2023, the only text read | 7.460 history note: "eff. 12/5/2023" | right |
| A pledge protects the amount pledged to the later of the period's end and the pay-by date; the rest to the period's end; a short pledge protects nothing until made up or accepted | Kyle 2026-12-02; pledge answer 1 of 2026-12-30 ($30 to the 30th, $70 to the 15th) | right |
| The five working days and the medical window count from the first working day after the bill becomes delinquent, the day after it is due | Kyle answer 1 | right |
| Due Monday January 25, 2027; delinquent the 26th; January 27, 28, 29, February 1, 2; first cut-off February 3; last medical request February 2 | Kyle answer 1. January 25, 2027 is a Monday | right |
| The notice's five may run beside them, allow the cut-off on the fifth working day after mailing, and the cut-off clears both | Kyle answer 2: mailed January 27, the fifth working day after is February 3; mailed January 26 it is February 2 and the other count holds the cut-off to February 3. (C): "at least five working days prior to the stated date" | right; the r9 fix is in |
| A plan or a medical hold stops the notice too | Kyle answer 3 | right |
| A broken plan does not shorten the 20 days | Kyle answer 5 | right |
| The forecast is the high, at or below 32 F over the 24 hours after the cut-off | Kyle answer 4; 7.460(b)(1) | right |
| Bankruptcy, the senior delay, the city sentence | 11 U.S.C. 366; Util. Code 182.002; 7.45 opening paragraph | right |

Small commercial: the same count, example and notice sentence, right for the same reasons; "the payment plan (C) speaks of is (2)(D)'s, for residential accounts" matches (2)(D) ("delinquent residential accounts"); "(H) and 7.460 name residential customers only" matches (H) and 7.460(b)(1)-(3); in force July 12, 2004 matches the section's history note.

The terms agree with the notes: `earliest` 5 working days after delinquency, the notice step's wait 5 working days until the cut-off, `file_within` 5 working days from the delinquent day, hold 20 days from receipt, `on_plan_breach: hold_stands`, forecast `high` over 24 hours. The table's key and columns are unchanged from r9.

## Question 2: the bankruptcy change

It neither admits a cut-off the schema should refuse nor leaves an honest one refused. Executed on the clone, under a rule whose list of what stops a notice names bankruptcy:

| Case | Result |
|---|---|
| Recorded since the notice went out (D2r12) | refused [R2p] |
| Already open 60 days when the notice went out (D2r15) | admitted |
| Open before the notice, its end recorded after the notice (FP1) | admitted |
| The same for a regulator's moratorium (FP1m) | refused [R2p], unchanged |
| Began and ended before the notice (FP3) | admitted |
| Ended before the notice, made active again since (FP2) | refused [R2p]: the new activation is read, not the first |
| A moratorium open since before the notice (D2r16) | refused [R2p], unchanged |

The honest case Opus raised in r9 now has a way through: a bankruptcy recorded after a notice spends it; a new notice sent while the case is open is not spent by it, and whether the cut-off is then allowed (the assurance of payment under 366(b)) is left to the core, as the header says.

The test cannot be turned by dating (predicted from `sql/tu.sql`): an enrollment event's `recorded_at` is set to `now()` by the database (line 58543), and a communication's `sent_at` may not be later than its own database-set `recorded_at` (line 59585). A notice entered late with an earlier sending time, and a bankruptcy recorded in between, reads as "since": the protective side.

## Question 3: the comment's definitions, and what else changed

- `day_of_month` is the first day a cut-off may come: Sealy (delinquent on the 20th) says 21, Stinnett (cut off on the 10th) says 10, and the comparison asks the tariff's day to be no earlier than the law's (patch line 2633). Agree.
- Medical window: the Texas row's 5 working days from the delinquent day gives February 2 in the note's example; the comparison's one-day adjustments between `due_date` and `delinquent_day`, and its reversed direction for `cutoff_date`, follow the definition (lines 2678-2684). Agree.
- A hold's last day is the day it runs from plus its days: R6f refuses an end before receipt + days (line 4078). Agree.
- `good_for` runs through the day of the sending plus its days: R2i refuses when the evaluation day minus the sending day exceeds the days (line 3814). Agree.
- The refusal's wording ("from the day the bill becomes delinquent") changes the function's fingerprint only; the manifest carries the new one and the battery's fingerprint check passes (executed).
- Nothing else in the patch differs from r9: the diff holds the header, the comment, the wording, the two notes with the YAML's hash, the one bankruptcy line and two manifest hashes. `battery-19` changes two "known at" instants to `now()`, a calendar fix unrelated to this patch.

## N — notes

**N1 (predicted). "After mailing" in both notes stands for hand delivery too.** (C) allows mail or hand delivery, and Kyle's answer 6 says "the day it's mailed, or the day it's handed over". The rows' own terms list `hand_delivery` as a channel and the table comment says the wait counts "from the day after the sending", so nothing is wrong, only narrower in the note than in the terms. Not worth another round on its own; if the notes are touched again for any other reason, "after it is sent" would cover both.

**N2 (executed, FP1). For the contracts list after the mirror.** A bankruptcy that was open when the notice went out and whose end is recorded afterwards does not spend the notice, where any other listed hold in that position does. That follows from the r10 rule and is right for bankruptcy (the case was not a reason to withhold the notice under the core's reading, or the core refused the notice). The core's contract should say that the core, not the schema, decides both whether a notice may go out and whether a cut-off may happen while a bankruptcy recorded earlier is open; the plan already lists the second half.

**N3 (predicted).** The comparison lets a tariff that takes medical requests "until the gas is cut off" (`cutoff_date`, 0) stand against any law window. That is right for Texas, where the cut-off cannot come before the law's window ends. For a future state whose window can outlast its earliest cut-off day it would need a second look. Unchanged since r9; no action for this patch.

## Reproduction

```
CREATE DATABASE rv37fable TEMPLATE tally;  REVOKE TEMP ON DATABASE rv37fable FROM PUBLIC, tally_app, tally_core;
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d rv37fable -v ON_ERROR_STOP=1 -q -f <frozen r10 patch>
docker exec -i tally-pg psql -U tally -d rv37fable -v ON_ERROR_STOP=1 -q < battery-37-frozen-r10.sql
```

Probes: the battery through its D2r16 line, then for example

```
SELECT pg_temp.undone('FP1', concat_ws('; ', pg_temp.planned('bankruptcy_automatic_stay'), pg_temp.past('60 days', '1 hour'), pg_temp.stopped('["bankruptcy_stay", "dispute"]')));
SELECT pg_temp.refuses_at('FP2', concat_ws('; ', pg_temp.planned('bankruptcy_automatic_stay'), pg_temp.past('60 days', '40 days'),
  format($q$RESET ROLE; INSERT INTO public.customer_program_enrollment_events (tenant_id, enrollment_id, to_status, from_status, effective_date, reason, recorded_by) VALUES (%L, %L, 'active', 'canceled', %L, 'again', %L); SET LOCAL ROLE tally_app$q$, pg_temp.u('a1'), pg_temp.id('EM'), pg_temp.today(), pg_temp.u('b1')),
  pg_temp.stopped('["bankruptcy_stay", "dispute"]')), '23514', '[R2p]');
ROLLBACK;
```

Scratch files (probe script and logs): `/private/tmp/claude-501/s/442918085372/scratchpad/fable-r10/`.

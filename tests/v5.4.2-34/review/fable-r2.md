# Fable review: v5.4.2-34 r2 (one record of everything sent)

**Date:** 2026-12-22. **Verdict: not yet.** One blocking item, four should-fix, notes.

Worked alone; did not read `opus-r2.md` or `codex-r2.md`.

Round 2 closes most of round 1. Consent, the void bill, the copy filters, the projection's lock, the notice's bill lock, bill-message approval, outcome order and the test repairs all hold under the probes below. What is left: one interleaving in which a notice that was validly sent can never be logged as its step (B1), a hole in the final-read rule that was already in r1 and that nobody found (S1), the notice-left setting still read from rows an operator writes by hand (S2), and a dead end r2's own retirement rule creates (S3).

## What I checked first

- The brief's md5 (`dbbd4b6b9f322fafabe43fe84c50493e`) and all nine frozen md5s match.
- Strict apply (`search_path = ''`, `check_function_bodies = on`) on a fresh clone of `tally` (`rv34fable`), twice: the first clean, the second "already applied (communications exists); nothing to do".
- `battery-34-frozen-r2.sql`: 221 PASS lines, "battery-34: all checks passed".
- `communications-34-frozen-r2.sh` on `rv34fabler`: 29 PASS, exit 0; `--selftest` passes.
- All fourteen zero-argument `assert_*_invariants()` pass on the patched clone.
- The three carried functions against `tally`'s (`prosrc` diff, executed): `enforce_dunning_event` differs by the six comment lines and the one `p_at` argument; `assert_collections_guard_invariants` by two triggers, two foreign keys and the dunning guard's md5; `assert_enrollment_guard_invariants` by three triggers, one foreign key, one column and one index. Nothing else.
- **Not re-run by me:** battery-13, battery-26, battery-33, race -26, `ci.sh`, the mutation runner (read only, as told).
- TEMP revoked on both clones right after creating them. Both clones and my patch copy in the container are dropped. No role changed; `tally` only read.

"Executed" means I ran it and quote what came back. Single-session probes ran appended to battery-34's own end state inside its transaction (the battery without its last two lines, then my statements, then ROLLBACK), as `tally_app` under `app.user_id` unless stated. Two-session probes ran on `rv34fabler` (the race fixtures) and committed there.

---

## B: blocking

### B1. A notice sent under a live decision can never be logged when the successor decision's transaction began before the notice's. Executed.

Plan item 5, departure 5. r2 checks the late `shutoff_notice_sent` step with `collections_act_check(..., p_at = the communication's recorded_at)`, and the superseded test is `s.created_at <= p_at`. Both stamps are `now()`, each its own transaction's start (`stamp_log_created_at` writes `now()` on decisions; `enforce_communication` writes `now()` on the communication). So the comparison asks which transaction began first, not which committed first. This is the lesson `as-of-now-is-not-committed` again, and the same harm Codex B2 named.

Probe on `rv34fabler` (live decision `…34d7` for bill `…34b5`):

```
S (a decision run): BEGIN; now() = 17:26:30.33; pg_sleep(3); INSERT successor of d7; COMMIT   -- written 17:26:33.36
C (a clerk):        BEGIN; now() = 17:26:31.36; INSERT disconnection notice under d7; COMMIT  -- committed 17:26:31.39, admitted (d7 was live)
later:              INSERT dunning step shutoff_notice_sent citing the notice, decision d7
ERROR:  dunning event shutoff_notice_sent: decision …34d7 is superseded by one recorded by 2026-12-22 17:26:31.358406+00 — … [A4] (v5.4.2-26)
                    the same step citing the successor
ERROR:  dunning event: shutoff_notice_sent cites a disconnection_notice … under the same decision, not a copy [N1b] (v5.4.2-34)
notice recorded_at   | 17:26:31.358406
successor created_at | 17:26:30.332326
```

The notice was sent lawfully and is on record; its step is refused under either decision, for good. The bill's stage never reaches `shutoff_warning` for it. The shape is ordinary: decisions are written by the core in a run (one transaction, many customers), and a clerk records a mailing while the run is open. Only a step logged inside the notice's own transaction escapes.

Why I call it blocking: the plan classed this refusal as blocking in round 1, and CM10 passes only because its three transactions run one after another.

**Is `recorded_at` the right instant (departure 5)?** It is better than "its sent day" (a day cannot order two decisions of one day), but no stamp works, because the stamps are transaction starts. **Fix to measure:** do not re-test supersession at all for this step. The communication is the act's own record: it was checked live under the subject lock when it was inserted, and N1b already binds the step to that communication, decision, bill and day. That is A8's pattern for the three log lines (`late_fee_applied` needs its charge, `disconnected` its visit): treat a `shutoff_notice_sent` step that cites a communication as a log line whose record is the communication. A void bill is still refused by E2c. Keep the live check for a step with no communication (load window). Add the race leg above (the successor begun first, written last).

For the record, the plain late case works (executed, sequential transactions): notice sent two days ago under a decision evaluated three days ago, superseded today, logged today with `event_date` two days ago: admitted, `current -> shutoff_warning`. CM10 itself only covers a same-day log.

---

## S: should fix

### S1. For a disconnect order that names no meter, the "final read" can be a read of any meter of the utility, another customer's included. Executed.

Plan item 10. The meter test is

```
NOT (v_r.meter_id = v_o.meter_id
     OR (v_o.meter_id IS NULL AND EXISTS (… the reading's meter is at the order's location)))
```

When the order's `meter_id` is NULL and the reading's meter is elsewhere, this is `NOT (NULL OR false)` = NULL, the other legs are false, and `IF NULL` raises nothing. `service_orders` lets a disconnect order name no meter (its CHECK asks only for customer and location).

```
order FSO: disconnect at d2 (customer C2), meter_id NULL
reading 71: final_read, today, meter B34-M1 at L1 (customer C1's premises)
INSERT visit … executed, notice left FH (door hanger at d2), final_reading_id = 71
NOTICE:  A1 visit at d2 citing c1's meter's read: ADMITTED
visit | final read meter B34-M1 | order location L2
```

The same expression was in r1 (none of us caught it); r2's label now says "of the order's meter", and N2f tests only an order that names its meter. **Fix:** write the leg so NULL cannot pass, for example `coalesce(v_r.meter_id = v_o.meter_id, false) OR (v_o.meter_id IS NULL AND EXISTS (…))` under the `NOT`, or `IS NOT TRUE` on the whole test. Add the battery check (an order with no meter, a read from another premises) and its mutation. The battery-26 port never meets this: its helper always picks a read at the order's location.

### S2. The notice-left requirement is still read from rows any operator writes by hand, and "forward only" is measured from the transaction's start. Executed, two parts.

Plan item 4, departure 1. The forward-only rule does close what round 1 showed: a row dated days back is refused after go-live (R2-4a, reproduced). Two things remain.

**(a) The switch needs no settings change and carries no name.** As operator `b1` (role `operator`), utility `a1` live, `tenants.settings` never touched:

```
required before | t
INSERT INTO tenant_configuration_history (… 'settings.disconnect_notice_left_required', new_value false, effective_from now(), 'manual');   -- admitted
required after | f | tenants.settings has key | f | row changed_by | (null)
INSERT visit … executed, final read 72, NO notice left      -> ADMITTED
INSERT … new_value true, effective_from clock_timestamp(), 'manual'   -- back on a moment later
control, without the first row: the same visit              -> REFUSED 23514 … [N2a]
```

So a clerk who knows the crew left nothing turns the requirement off, records the visit, and turns it back on. The utility's settings never said "off", and the history shows two unnamed rows. The brief says these rows "are written by the trigger on `tenants` with no session user"; that trigger (`record_tenant_configuration_change`) does record `app.user_id` when there is one, and the hand-written rows are a second door beside it. -33's own reader of this table already trusts only the recorder's rows (`close_tenant_load_window` reads `change_source IN ('onboarding', 'trigger')`); lesson `app-written-logs-are-not-guards`.

**(b) A row takes effect at its transaction's start, which the writer chooses.** Two sessions on `rv34fabler`:

```
A: BEGIN; now() = 17:27:44.16; pg_sleep(4); INSERT … new_value false, effective_from now(), 'manual'; COMMIT
   A wrote the row at 17:27:48.17 | effective_from 17:27:44.16
B: required as of 17:27:46.16, read while A is open:  t
B: required as of 17:27:46.16, read after A commits:  f
```

The function comment says "a later row never changes the answer for an earlier arrival"; here it did, by the length of the transaction. R15 states only the harmless side (a visit recorded meanwhile reads the earlier setting).

**Is `effective_from < now()` the right comparison?** It is the right direction and the wrong clock. **Fix to measure:** after go-live, for this key, (1) only the recorder's rows count: either refuse `manual` and `backfill` rows for the key, or have `disconnect_notice_left_required_as_of` read `change_source IN ('onboarding', 'trigger')` plus rows loaded before go-live; that keeps the history equal to `tenants.settings` and gives every row the session's name; (2) the database stamps the moment (`effective_from := clock_timestamp()` for this key) instead of comparing with `now()`. A window from the stamp to the commit remains; closing it fully needs the visit to wait on the setting's writer, which R15 can keep as the stated residual. Who may change a utility's settings at all (today any user of the utility may update `tenants.settings`) is a wider question than this patch; see N8.

### S3. An approved version that was given a future end date can be neither retired nor replaced before that date. Executed.

Plan item 9; opened by r2. An end date may be set once (T2b). Retirement now needs an end date no later than today (T2f). The exclusion now covers retired and approved alike. Together:

```
version VZ approved, from today, end date set to today + 60
UPDATE … SET status = 'retired'                              -> [T2f]
UPDATE … SET status = 'retired', effective_end = today       -> [T2b] (the end date is already set)
UPDATE … SET effective_end = today                           -> [T2b]
version 2 from tomorrow, approved                            -> 23P01 notice_template_versions_no_overlap
```

A utility that scheduled a wording's end and then finds an error in it (a wrong phone number, a wrong statutory day count) must keep sending it for the days left: no other wording of that template can be cited, and regulated kinds must cite one. **Fix to measure:** let retirement shorten an end date that is still in the future (to today or earlier, T2e still applying), or let an end date move earlier as long as it stays on or after today and the last sending's day. Add the check.

A smaller cousin (predicted): a version approved ahead of its start and retired before it took effect must end on its start day (`GREATEST(today, start)`), so it keeps a one-day bracket on which it, a retired wording never in effect, is the only citable version.

### S4. Tests and mutations: what r2 states and does not test.

No new check is weaker than its label that I found; V5, H4, H5, P4b, T2c3, T2d3 and N2c2 are repaired as planned. What is missing:

- **Departure 3 has no test at all.** "A value from before -34 is kept" (`GREATEST`, `LEAST`, `coalesce` in `project_bill_sending`) has no battery check and no mutation; removing all three leaves every run green. The backfill's refusal by name is untested too (lesson `every-branch-and-stated-default-tested`).
- **Plan item 17 promised "each tenant or customer equality in L9, L5, N1b, N2 and N3".** N1b has none (customer, bill, kind, decision: M47 to M49 mutate only the day, the `p_at` and the index). N2 has none for the location of the door hanger, its day, the reading's tenant or its meter (M50 to M52 mutate purpose, day and copy). N3 has only the customer (M58), not the kind.
- **"Each load exemption":** covered for the communication (M46), the election (M21, M22) and the setting (M54). Not covered: N1b's load-window return (R2-16h and R2-16i exist, no mutation), N3's (`NOT tenant_load_window_open`, `NEW.is_load`), and the four `NOT NEW.is_load` skips in `enforce_communication` (L2a, L2d, B1's gate and image, N1a).
- **"Each isolation pin":** the election (M18) and the version (M25) only; the four pins CM9 tests (communication, outcome, consent, format need) have none.
- **"Each lock":** no mutation for the format need's customer lock or the variant's version lock.
- **No test anywhere:** one door hanger for one visit (`service_order_field_visits_one_per_notice_left`: no battery check, no race, no mutation); the first branch of L6 (a delivery after a bounce) has a check but no mutation; R2-9d's "no later than today" shares M26 with R2-9c, which catches first; another utility's or an inactive supervisor putting a bill message on bills; `customers_electronic_without_consent` returning nothing for a customer with a live grant.
- **R2-2** records only the return. The plan said return and delivery; I ran the delivery: admitted, bill 03 still `void | 1 | | ` (executed).
- **CM10** is three transactions in sequence on one day; it cannot see B1.

---

## N: notes

- **N1. Departure 3 (the backfill): not equivalent, and something is lost, though nothing is live.** Executed on `rv34fabler`: a bill with one sending on record and, from before -34, `delivery_attempts 3`, a failure and a confirmation; re-sent and returned after -34: `attempts 3 | returned: moved | old confirmation kept | sendings on record 2`. The fourth attempt reads as the third until the record's own count passes the old number. And the record holds no delivery or bounce for those bills, so a reader of `communication_events` and a reader of the bill disagree for good (the brief asks for either direction: this is "the bill says more than the record"). The planned load events would have made the record whole. Acceptable only because `tally` has no bills; say in the header that these three columns are not derivable from the record for bills sent before -34.
- **N2. Departure 4 (`project_bill_sending` stays executable by `tally_app`): fine.** Executed: a direct call on bill 01 changes nothing (`sent | … | 2 | bounced: mailbox full | …` before and after); on another utility's bill it reads nothing and returns. The function takes only a bill id and writes only what the record says, so even at depth 2 it could write nothing false. Its one new effect is a row lock on a bill of the caller's own utility until the caller commits.
- **N3. Departure 2 (the load window alone marks a grandfathered election): sufficient.** After go-live I found no route back: an insert is refused outright, an update needs a grant that no withdrawal names, read fresh after the customer's row lock (`GetTupleForTrigger` locks before the trigger runs; the plpgsql expression takes a new snapshot), REPEATABLE READ is refused, and the forced move to mail runs in the withdrawal's own statement under the same lock. CM11, CM11b, CM11c, CM5 and CM15 reproduce. Two things to know: the window is open through the go-live day itself (`today <= cutover_date`), and an election a clerk types before go-live for a new customer is indistinguishable from a loaded one; both appear in `customers_electronic_without_consent`, which is the ruling's worklist. No other `customers` trigger refuses the forced move to mail (`enforce_customer_lifecycle` and the hold-metadata trigger read other columns).
- **N4. Outcomes by `occurred_at` (item 14): the pair is refused in both orders, but which fact survives still depends on arrival.** Executed: bounce at -3 h then delivery at -2 h keeps the bounce; the same two facts arriving the other way keep the delivery. So "the same facts are accepted whatever order the feeds report" is true of what is refused, not of what is stored. An email provider's deferral followed by a delivery of the same message is the ordinary case. Also the bounce branch raises the delivery branch's message ("… it is not delivered after that (send it again)") when the row refused is the bounce, and equal instants are refused both ways.
- **N5. Locks: no inversion found per writer.** A notice takes the version (share), -26's subject lock, then the bill (share); -26's step takes the subject lock, then the bill; `void_invoice` takes the bill and never a subject lock or the customer (its source names neither); an outcome takes the customer, then the bill; -33 takes the enrollment, then the customer, and -34's lapse triggers take nothing. CM13, CM14 and CM16 show the waits. The header's "nothing takes the bill then the customer, or the bill then a subject lock" is true of single writers only. One transaction that sends a bill and then records a disconnection notice for the same bill (bill, then subject) can deadlock against another notice for it (subject, then bill); one that records a notice and then an outcome for the same customer (bill share, then customer) can deadlock against a bill's outcome (customer, then bill). Both are 40P01 and retried; say "per statement" in the header. Predicted, not raced.
- **N6. A share lock on the bill held by a notice** conflicts with every plain update of that bill (a payment, a stage move) until the notice's transaction commits. Bills are not heartbeated, so this is a wait, not the -10 deadlock; worth knowing for a long notice batch.
- **N7. The backfill** still stops on an unnamed constraint error for an image reference with no letter or digit, a hash that is not 64 lowercase hex, or a customer language outside the six codes. Nothing is live.
- **N8. Who may change the setting.** `tally_app` holds UPDATE on `tenants.settings`, and row security admits any user of the utility, so an operator can also turn the notice-left requirement off the proper way, with their name recorded. Ryan's call made it "a utility setting, required by default"; whether a disconnection safeguard should be a supervisor's switch is a policy point for him, outside this patch, and S2 does not depend on it.
- **N9. Residuals R1 to R15.** None blocking. R15 understates what S2(b) shows. R13 and R10 are as stated. R14's extension is N3.
- **N10. The duplicate-grant rule** refuses a customer's second "yes" on the portal with 23514; the app treats it as nothing to do. As decided (Ryan 2026-12-22).

---

## Round 1's findings, one by one

| Plan item | State | Evidence |
|---|---|---|
| 1. Election survives withdrawal | closed | CM11, CM11b, CM11c, CM5, CM15 reproduced; N3 |
| 2. Outcome on a voided bill | closed | R2-2; a delivery after the void also admitted, bill unchanged (executed) |
| 3. End date under REPEATABLE READ | closed | CM12; the pin is on every version update |
| 4. Notice-left setting switched after the fact | partly closed | days-back rows refused (R2-4a); S2 |
| 5. Late notice log | partly closed | plain late log admitted across days (executed); B1 |
| 6. A copy's outcomes | closed | R2-6c; three filters, M13 to M15 |
| 7. Projection counts before it locks | closed | CM13b, CM16b |
| 8. Notice does not lock its bill | closed | CM14; order subject then bill, N5 |
| 9. Retirement frees dates | closed, and opens S3 | R2-9b to R2-9g |
| 10. Final read | partly closed | purpose, active, day, not a copy hold (N2f2 to N2f4, N2c3); S1; the one-visit index untested |
| 11. Sending dated before the bill | closed | R2-11 |
| 12. Bill-message approval | closed | T4a to T4i; going active is the stamped approval |
| 13. One communication cited again and again | closed | R2-13c, R2-13d, R2-5d |
| 14. Outcome order | closed | R2-14b, R2-14c; N4 |
| 15. Checks weaker than labels | closed | read |
| 16. Missing checks | mostly closed | R2-16a to R2-16l; S4 |
| 17. Mutation runner | partly closed | 65 mutations read; S4 lists the promised ones absent |
| 18. Small code changes | closed | fill guard, delete triggers present; departure 4 is N2 |
| 19. Backfill | departure | N1 |
| 20. Header lines | closed | R10 to R15 present; N5 on the lock sentence |
| Q1. Two grants | closed | R2-1a to R2-1f, CM15 |
| Q2. Grandfathered elections | closed | R2-1j to R2-1l; N3 |

## The five departures

1. **Notice-left setting, forward only:** not enough alone (S2).
2. **Elections in the load window:** sufficient (N3).
3. **Backfill by keeping old values:** not equivalent; attempts undercount and the record lacks the old outcomes; untested (N1, S4).
4. **`project_bill_sending` executable by `tally_app`:** harmless (N2).
5. **`recorded_at` for the late log:** not the right instant, because no stamp is; drop the re-test (B1).

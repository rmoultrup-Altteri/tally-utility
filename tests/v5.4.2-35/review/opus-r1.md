# Opus review: v5.4.2-35 r1 (what lateness costs)

**Date:** 2026-12-23. **Verdict: not yet.** One blocking item (B1), nine should-fix (S1–S9), six notes.

The commit-time citation check, the comparators, the tenancy and the invariants held against everything I tried. The blocking item is in the close floors: one cancelled payment plan can freeze a Texas law row for every utility, with no repair.

## What I ran

- The brief's md5 and all 45 file md5s match.
- Strict apply on `rv35opus`: clean. Second run: skipped by its marker. Strict apply on `rv35opusr`: clean.
- `battery-35`: passes. Ported batteries 21, 26 and 33: pass.
- `lateness-35.sh`: 14 legs pass, and `--selftest` passes. The ported -33 and -26 races ran to their last legs; I read only the last four lines of each, all PASS.
- `terms-35.py` against `rv35opus`: 0 failures.
- Not run: `mutations-35.py` and `ci.sh` (the brief forbids both).
- My probes use the battery's own fixtures and helpers (lines 1–395), in one rolled-back transaction, unless they say "committed". They are in `/private/tmp/claude-501/s/955566237746/scratchpad/rv35opus/` (`p1.sql` to `p4.sql`, `r.sh`).
- Both databases are dropped.
- **Independence:** a closing `git status` showed me the file names in `codex-r1-probes/`. I opened none of them, and every finding below had been executed or drafted by then.

Line numbers are those of `patch-35-frozen-r1.sql`.

---

## B — blocking

### B1. A cancelled payment plan with a mistyped first day freezes the utility's plan tariff and the state's law row, for every utility, with no repair (executed)

**What goes wrong.** The two plan floors take the latest first day of *any* plan citing the row, whatever became of the plan. A clerk types 2099 for a start date, sees it, and cancels the plan. From then on:

- the utility cannot close its plan tariff before 2099, and cannot add a new one beside it (they would overlap);
- the platform cannot close the Texas city plan-law row before 2099 either. That row binds every city, so one utility's typo stops a change in the law being recorded for all of them.

-33 fixes a plan's dates and terms once it leaves pending, so neither the utility nor the owner can repair it.

**Steps** (as `tally_app`; the law-row close as the owner):

```sql
enr('EX','c5',DATE '2099-01-01'); terms('EX', <city plan law>, <PP1>);
INSERT INTO customer_program_enrollment_events (... to_status 'canceled', effective_date CURRENT_DATE ...);
```

**Output:**

```
status canceled | effective_start_date 2099-01-01
close plan tariff 2027-01-01: 23514 payment_plan_tariffs row … cannot close on 2027-01-01: a citing record needs it in force on 2099-01-01
new tariff beside it:         23P01 … "payment_plan_tariffs_rule_no_overlap"
repair: clear terms:          23514 … plan … is canceled — its terms and installments are fixed [P3c]
repair: move date:            23514 … once an enrollment has left pending its … dates … are fixed [F1]
owner closes the Texas law row 2027-01-01: 23514 payment_plan_rules row … cannot close … needs it in force on 2099-01-01
owner clears terms:           23514 … [P3c]
```

An *activated* plan starting in 2099 is accepted too, and pins the law row the same way (executed).

**The same shape in the due-date floor (executed).** A customer with a standing delay gets a bill misdated 2072-12-16, and the bill is then voided. The void bill still counts:

```
status void | invoice_date 2072-12-16
close city due-date law 2027-06-01: 23514 payment_due_rules row … cannot close on 2027-06-01: a citing record needs it in force on 2072-12-16
```

**Where.** `payment_plan_rule_close_floor` (2212), `payment_plan_tariff_close_floor` (2219), and the bill arm of `payment_due_rule_close_floor` (from 2161).

**Suggested fix (not measured).**
- Plans: count only plans that were ever activated (an `active` event exists). A pending plan needs no floor, because `require_payment_plan_rules` judges it again at activation; a plan cancelled while pending never will be. Race LR4 would then need its close to meet an activation, not a pending write.
- An activated plan that starts far ahead still pins the row. Either refuse activation before the first day, or stop counting a plan that ended before its first day.
- Bills: leave out void bills, and bills never issued.

---

## S — should fix

### S1. A fee change can still reach a bill already sent: record it today with a past first day (executed, committed)

**What goes wrong.** Ryan's ruling is that a fee change never reaches a bill already sent. The check compares only the tariff's stated first day with the bill's issue day, never when the tariff was recorded. A utility with no tariff in force for those days, or with one no decision cites yet, can write one now with a past start. It then governs bills issued before it existed.

**Output** (`tally_app`, two committed transactions, after the bill's own commit):

```
bill issued 22:49:33 | tariff recorded 22:51:10 | percent 50     -- decision and both citations committed
```

Closing an uncited 5% tariff back to June 1 and entering 50% from June 1, both today, is accepted too. A June 16 bill then takes the 50% fee.

**Where.** `enforce_collections_decision_rule`, `lateness_rules_cite`. The comment on `collections_decision_rules` says "so a fee change never reaches a bill already sent", which is not true as built.

**Suggested fix.** Either refuse a cited late-fee tariff whose `created_at` is later than the original bill's `first_issued_at`, with an exception for onboarding, or state it as a limit and in AC-70, as AC-56 does for a back-dated dispute policy. The choice touches a ruling, so it is Ryan's.

### S2. The investor-owned law rows leave out two things 16 TAC 7.45(4) says (executed against the patch; read in `law-text/tac7-45.txt`)

1. **(4)(B), the prompt-payment discount.** The rule allows "a discount in the amount of 5.0% for payment of bills within 10 days", except where it conflicts with existing orders or ordinances. A lost discount is one of this patch's two late-fee types (`forfeited_discount`). The investor-owned rows say only "delegated", and the YAML header says no Texas gas rule we have read caps a late charge. The inventory itself lists (4)(B). Result: an investor-owned system's **40% forfeited discount for residential customers is ACCEPTED**.
2. **(4)(A), the other half of the sentence.** The due date is not less than 15 days after issue "**or such other period of time as may be provided by order of the regulatory authority**". The row states only the 15 days. A 12-day tariff citing a commission order is refused, with no way to record the order:

```
23514 payment_due_tariffs: looser than the law: minimum_days: … no sooner than 15 days after issue; the tariff allows 12
```

**Where.** `late_fee_rules.yaml` and `payment_due_rules.yaml`, investor-owned residential and small commercial rows.

**Suggested fix.** At least put both in the source notes and correct the header's claim. Whether 5% is a ceiling on a forfeited discount is a reading for Kyle. If it is, version 1 has no cap that applies to one fee type only.

### S3. A back-dated end takes away a delay a bill already had, so the bill becomes overdue in the past (executed)

**What goes wrong.** `ended` may carry any date back to the request. The reader then drops the delay from every bill issued since that date, including bills whose later due date the customer was relying on.

**Output:** a standing request of October 5, and a bill issued November 16 (printed due December 1):

```
12 reads 2026-12-11
end dated Oct 6, recorded today: ACCEPTED
12 reads 2026-12-01
```

A one-bill delay ended on the named bill's own issue day also loses its delay (reads December 1, not December 11).

**Where.** `enforce_due_date_delay_event`; the reader at 2076. Battery S4a–S4c pins the two-day-late form as intended. The unbounded form conflicts with "fail toward protection" and with -33's rule that a move out of active is never retroactive.

**Suggested fix.** Judge a bill by the later of `occurred_on` and the day the end was recorded, or refuse an end dated before today outside a history load.

### S4. A corrected bill loses its delay when the correction moves it to another premise (executed)

**What goes wrong.** The reader looks for requests at the *corrected* bill's premise before it looks at the lineage. The function's comment promises the delay covers "the bill it names and every correction of it".

**Output:** bill 0a at premise d1 has a delay and reads December 11. Its correction, issued November 25 at premise d5 for the same customer:

```
corrects_0a t | correction_due_reader 2026-12-10 | day25 2026-12-20
```

**Where.** `r.location_id = i.location_id` (2073), and the same join in `payment_due_rule_close_floor`.

**Suggested fix.** For the named bill's lineage, match on customer and lineage only; keep the premise match for later bills. Change the floor the same way. If losing the delay is intended because the statute speaks of "the premises for which a delay is requested", say so in the comment and the limits.

### S5. A request is accepted for a bill the reader then refuses to read (executed)

**What goes wrong.** The request guard looks up the law on the day *asked*; the reader looks it up on the bill's *issue* day. If the utility's profile (or the law row) starts between the two, the request and its proof go in, and every later read of that bill raises. This answers the brief's question "is that reachable in ordinary use?": yes, for bills dated before the profile's first day, as at go-live or a change of owner.

**Output:** profile from October 20, bill of October 16, request October 25:

```
request: ACCEPTED   proof: ACCEPTED
read: P0002 no utility profile is recorded … on 2026-10-16
```

It fails loudly, never as "no delay". But both records are add-only, so the clerk's only way out is a back-dated end.

**Where.** `enforce_due_date_delay_request`.

**Suggested fix.** Also resolve the law on the named bill's `invoice_date`, and refuse there with [R2c], so the clerk learns at entry.

### S6. Accepting proof locks the wrong law row when the law changed after the request (executed, two sessions, committed)

**What goes wrong.** The event guard locks the law row in force on the day *asked*, "so a close in flight waits and counts them". A standing request's later bills may be read under a later row, which nobody locks. A close of that row neither waits nor counts them.

**Steps:** law row A closed August 10, row B from August 10. Standing request July 10, bill issued August 20. Session 1 accepts proof and holds; session 2 closes B on August 15.

```
closed on 2026-08-15
close took 0 s
invoice_due_date_as_of(bill of Aug 20): ERROR no law in payment_due_rules binds … on 2026-08-20
```

**Control:** with the proof committed first, an equivalent close is refused ("needs it in force on 2026-08-20"). L5 covers only a bill issued during a close, not this.

**Where.** `enforce_due_date_delay_event` (1960). Race LR8 passes because one row covers both days.

**Suggested fix.** Lock every residential due-date row of that state and service in force on or after the request's day, in id order; or add the case to L5.

### S7. "Keep the instant used, so the answer can be repeated" is not true for a recent instant (executed, two sessions, committed)

**What goes wrong.** An entry is stamped with its transaction's start but seen only at commit. A due date rolled while another session is entering a holiday reads one answer, and the same instant reads another afterwards.

```
instant 22:51:12.157; first read:            2027-03-01
same instant, after the other commit:        2027-03-02
```

The guard's 40001 retry covers corrections only, not first entries. The same holds for a delay's proof and end, by the same mechanism (predicted). -30 records this as its limit L7; this patch's header does not, and AC-70 and the calendar comments promise the opposite.

**Suggested fix.** Add the limit to the header and the comments. In AC-70, tell the core to store the date it worked out, not only the instant.

### S8. An unissued draft counts as a "live child bill" and blocks the consolidated bill's fee (executed)

**What goes wrong.** Both citation functions take a child as live if it is not void, so drafts and held bills count. A draft water child on an issued parent makes the parent's gas-only fee impossible:

```
baseline (gas child only): ACCEPTED
with a draft water child:  23514 … no law row is cited for its water charges [R4a]
```

The reverse follows too: a decision may cite a service that only a draft carries (predicted).

**Where.** Lines 2355 and 2389.

**Suggested fix.** Use `public.is_invoice_issued(b.status) AND b.status <> 'void'` for the children.

### S9. The tests do not reach these cases

Each finding above passes the battery and the races. Missing checks:

- the floors with a cancelled plan and with a void bill (B1);
- a tariff recorded after the bill (S1);
- an end dated well before the bills it affects (S3);
- a correction at another premise (S4);
- a request whose bill predates the profile (S5);
- LR8 with two law rows (S6);
- a draft child (S8).

No check calls the readers as `tally_core`, though battery V12 tests its table grants. I ran them: `invoice_due_date_as_of`, `utility_next_business_day` and `rule_law_row_as_of` all work as `tally_core`.

---

## N — notes

- **N1 (executed).** A child bill issued after the decision was checked is not seen. In one transaction: the fee passes its check, a water child is then issued, every deferred check passes, and the bill carries {gas, water} with only {gas} cited. I issued the child as the owner; nothing re-checks in a later transaction either (predicted). An issued bill's own lines are frozen, so only children are open. It fits L7's "not yet defined"; add a sentence to L3 or L7.
- **N2 (predicted).** L3 matters more than its wording suggests. A city that puts gas, water, sewer or trash on one bill can charge no late fee at all until each service has law rows and classes. That does not block this patch; it blocks go-live for such a city.
- **N3 (read).** 16 TAC 7.45(2)(E) repeats the senior delay, and its own definition of "utility" names a municipally owned utility. The rows cite only ch. 182. The outcome is the same, but the citation belongs in the source notes. So does (2)(E)(vi): the utility must tell customers of the option yearly, which nothing here records.
- **N4 (read).** The municipal note says a city "is not a gas utility, so 7.45's 15 days do not bind it". I found nothing against that, but N3's definition shows that part of 7.45 does address cities. The note should say which part does not.
- **N5 (predicted).** One decision holds one law row per service, so a consolidated bill with gas premises in two states can cite only one state's law. Not reachable with Texas rows alone.
- **N6 (read).** `invoice_due_date_as_of` returns early for a bill with no due date or issue date, and the citation guards test for the same. Both columns are NOT NULL, so those branches are dead.

---

## The brief's questions

1. **Design and rulings.** Implemented, except that the issue-day ruling can be got round by back-dating (S1), "every correction" is not every correction (S4), and the investor-owned rows are silent where 7.45(4) speaks (S2). The other Texas rows match the saved texts and their dates. 16 TAC 7.315 is not among the saved texts, so I could not check it.
2. **Paths around the rules.** I found no way to commit an eligible late fee with no citations:
   - replica mode as a superuser: still refused, [R4a] (executed);
   - citing inside a savepoint, `SET CONSTRAINTS ALL IMMEDIATE`, then rolling the savepoint back: PostgreSQL re-queues the check, and it is refused [R4a] (executed);
   - REPEATABLE READ: refused (LR6, run). SERIALIZABLE takes the same check (read);
   - `recorded_txid` is sound under savepoints: `txid_current()` is the top-level transaction's (read).
   - A plan reaches active without both rows only by a history load, and -33 closes loads for good after go-live (read). Moving a pending plan's first day is judged again at activation (battery P3g, run).
3. **Earlier patches.** The -26 and -33 invariants hold with their refilled lists. The ports add citations and weaken nothing I could see. -26's port settles its queued checks before the TRUNCATE test, which is right.
4. **Concurrency.** S6 is the one missing lock; S7 is a stated-limit gap. I found no deadlock against the closers: citations take shared locks, and a close's row lock does not conflict with the foreign key's. This is by reading, not a stress test.
5. **Tests.** See S9.
6. **Limits.** None blocks the patch. L5's reason is true as far as it goes, but S6 is a second case. L3: see N2.

**Comparators (executed).** Seven fee shapes against four late-fee laws, both sides of the monthly and yearly limits: no looser tariff admitted. The only stricter ones refused are flat amounts under a percent cap, as the comment states.

**Invariant (executed).** I made 15 single changes: indexes, forced row security, table and column grants, a grant to PUBLIC, function bodies, SECURITY DEFINER, EXECUTE, triggers and a foreign key. All were caught, one of them by -17's own invariant.

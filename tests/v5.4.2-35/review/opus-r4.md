# Opus review: v5.4.2-35 r4 (what lateness costs)

**Date:** 2026-12-23 (the database's UTC day was December 24). **Verdict: ready.** No blocking item, one should-fix (S1), six notes.

**Should anything hold the patch back? No.** All three of my r3 should-fix items are closed.

S1 deserves a deliberate decision, because its harm is the one Codex called blocking in r3: a senior with a standing delay gets a later bill without it. I do not call it blocking. It needs a bill dated earlier than one already sent, r3 already had almost all of it, and the customer can ask again on that bill. It can be fixed with one added condition (tried) or stated as a limit. What should not stay is the r4 plan's reason for leaving back-dated bills alone, "in the customer's favour", which is untrue in this case.

## What I ran

- The brief's md5 and all 45 file md5s match.
- Strict apply on fresh clones: clean; the second run is skipped by its marker.
- `battery-35`: passes. `terms-35.py`: 0 failures. `mutations-35.py --anchors`: 195 of 195 unique.
- `lateness-35.sh`: `--selftest` passes. **The first run reported one FAIL and one BROKEN**; a second run on a fresh clone, with nothing else of mine running, passed all 15 legs. The first was timing (N1).
- Ported batteries 21, 26 and 33, and battery 34: pass. Ported races: -26 passes 35 legs, -33 passes 20.
- The five ported files and `terms-35` are byte-identical to their r3 copies.
- Not run: `ci.sh`, and the 195 mutations themselves.
- My probes put the frozen battery's fixtures ahead of my statements, in one rolled-back transaction. Scripts: `/private/tmp/claude-501/s/955566237746/scratchpad/rv35opus-r4/` (`a.sql`, `b.sql`, `c.sql`, `fix.sql`).
- All my databases are dropped and my file is removed from the container.
- **Independence:** a `git status` showed me the names of Codex's r4 probe files. I opened none.

Line numbers are those of `patch-35-frozen-r4.sql`.

---

## My r3 findings: is each closed?

| r3 | What it was | Closed? |
|---|---|---|
| S1 | After a standing delay asked for on a bill dated ahead, the next bill, dated earlier, had no delay | **Yes** (executed). The same steps now read January 19 instead of January 9, and the law row's close floor holds both bills. S1 below is the opposite case |
| S2 | A plan brought over could cite its tariff, leave the law off, and keep a penalty the law forbids | **Yes** (executed). The tariff alone and the law alone are both refused [R5b]; both or neither are accepted |
| S3 | The contract did not say whose sending day decides whether a service is set aside | **Yes.** AC-70 names the original's and warns against the correction's |
| N1 | Voiding a bill can fail on `billing_runs` (an earlier patch's defect) | Left for its own patch, as recorded |
| N2 | The day of grace was described wrongly | **Yes** (comments) |
| N3 | The first edit after go-live was refused without saying why | **Yes**, for the usual refusal (executed). One rarer refusal is still bare: N2 below |
| N4 | A fee can rest on a service that owes nothing | **Stated** (L4) |
| N5 | The rule tables' column types and NOT NULL were not pinned | **Yes.** An added column is caught too (executed) |
| N6 | A tariff that was set aside still holds its close | Kept, with its reason |

---

## S — should fix

### S1. A bill sent after a standing request, but dated before the bill it names, gets no delay (executed)

**What goes wrong.** A customer asks for the delay on "this and every later bill". The utility then sends another bill for that service and premise, but prints an earlier date on it, for example a late-prepared bill dated by its meter reading. The customer receives it after asking, yet the request does not reach it: the reader gives the printed due date, and a late fee could follow.

r4 gives each bill one issue day, the *earlier* of its printed date and its sending. That is right for a bill dated ahead. For a back-dated bill, it takes the printed date and ignores that the bill was sent later.

**Steps** (`a.sql`, A2; today is December 24):

```sql
newbill('40','c5','d6', today()-3, today()+12); issued('40', now() - interval '3 days');
req('QD','c5','d6','40','this_and_later', today()-3, now() - interval '3 days');
rev('QD','proof_accepted', today()-3, now() - interval '3 days');
newbill('41','c5','d6', today()-4, today()+11);     -- sent today, dated one day before bill 40
```

**Output:**

```
bill | dated      | printed due | sent       | bill_day | reads
40   | 2026-12-21 | 2027-01-05  | 2026-12-21 | 12-21    | 2027-01-15
41   | 2026-12-20 | 2027-01-04  | 2026-12-24 | (none)   | 2027-01-04      <- 2027-01-14 if it were covered
```

**Is it new in r4?** Mostly not: r3 answers the same for bill 41. One narrow case is new. Bill 40 is sent December 18 and dated December 27; bill 41, sent and dated December 22, is named in a standing request; bill 40 is then corrected by a bill sent today and dated December 21. r3's function reaches that correction and r4's does not, so it reads January 5 instead of January 15 (A3, with r3's function run beside r4's).

**How far it reaches.** I compared the two rules over every combination of printed and sending days on a five-day grid (`c.sql`):

- Every *original* bill r4 stopped covering had been sent before the named one. That is the change S4n makes on purpose.
- Every original bill r4 leaves out although it was sent after the named one is dated before the named bill and before its own sending. So back-dating is the only way in.

**Where.** `due_date_delay_bill_day()`, lines 1990–1991. The plan's "Kept as it is", first bullet, says a bill entered late and dated back counts from its printed date "in the customer's favour". That holds when the *named* bill is back-dated, not when the *later* one is. L6 does not mention it, and the reader's comment promises "every later bill".

**Suggested fix (tried).** Add one branch after the `d.own` one:

```sql
WHEN i.first_issued_at > q.created_at THEN (i.first_issued_at AT TIME ZONE 'UTC')::date
```

A bill first sent after the request was recorded is a later bill, whatever its date. Returning the sending day keeps a bill sent after the delay's end outside it. Both cases above are then delayed (January 14 and January 15). `battery-35` passes every check up to H9, which refuses only because the function's fingerprint changed; nothing after H9 ran. That also shows no check up to there covers this case, so add one.

If you prefer words, add to L6: "Nor is a bill sent after the request but dated before the bill named; the customer can ask on that bill too." Correct the plan's bullet as well.

---

## N — notes

- **N1 (executed). On a busy machine the race script can report damage that did not happen.** My first run printed `FAIL LR3 … no lock wait, and the damage: B was admitted`, and LR8 as inconclusive, at a load average of about 46.
  - The rows show why. B's proof is stamped 04:55:45.726 and A's end 04:55:45.779, so B started first and both were correctly admitted in that order.
  - `two()` starts B one second after A without checking that A holds its lock. Making B wait until A is seen in `pg_sleep` would remove the false FAIL. The database is not at fault.
- **N2 (executed). One refusal of the first edit after setup still does not name the plan.** The new catch takes `check_violation` only. If the utility's service profile no longer covers today, editing the covered amount fails with P0002, "no utility profile is recorded (or visible) for tenant …", with no mention of the plan. This is rare, and the refusal is right. Catching `no_data_found` as well would cover it, keeping its code.
- **N3 (executed). "Judges them by today" is not exact for a plan that starts later.** With a first day ten days ahead, the message says "by today" and then "is not in force on 2027-01-03". The plan is judged by its first day or today, whichever is later.
- **N4 (executed). The refused load is not told it may cite neither row.** The [R5b] text is the ordinary activation's. A clerk loading history who cites the tariff alone is told only that both are needed. Half a sentence would do.
- **N5 (read). A plan brought over for water can no longer record its tariff.** Only Texas gas has law rows, so such a load can cite neither row, where r3 let it cite the tariff alone. After go-live a water plan cannot be activated at all. That follows from the rule, but L3 says it only of late fees; add plans there.
- **N6 (executed). Column defaults on the rule tables are still not pinned, and need not be.** I moved the default of `late_fee_tariffs.created_at` to the year 2000 and the invariants passed, but the insert guard stamps the real time anyway, so [R4j] is safe.

---

## The brief's questions on r4

- **One issue day.**
  - *Does a bill now go the other way wrongly?* Only S1's back-dated correction. The other original bills r4 drops were already in the customer's hands when the named bill was sent. For S4n's bill, a separate request on it is accepted and delays it (executed).
  - *Do the proof's locks and the close floor still hold every row the reader reads?* Yes. All three ask the same function which bills are reached, and then use the bill's printed date to find the law. With a newly reached bill in place, closing the law row on the later bill's date is refused and the day after is accepted (executed).
- **Every activation cites both rows; a load may cite neither.** Built as stated. After a load that cites neither, adding a citation is refused by -33, because an active plan's terms are fixed (executed).
- **The caught refusal.**
  - *Do the locks last to commit?* Yes. The rule row's lock is a transaction-level advisory lock, and it survives the end of the inner block. One session edited the amount and held its transaction open; another session's close of that tariff was seen blocked by it, and finished only after the commit (executed).
  - *Is any other refusal hidden or changed?* No. A changed citation that is refused keeps its original message (executed). Other error classes pass through untouched: P0002 executed; the READ COMMITTED refusal (25000) read.
- **The column pins.** They hold on a fresh apply. A changed type or a dropped NOT NULL is caught (battery H9e3–H9e5), and so is an added column (executed).

## The standing questions

1. **Design and rulings.** Implemented. S1 is the one place where "every later bill" is not quite what the function does.
2. **Paths around.** I found none new. The gap I reported in r3 is closed.
3. **Earlier patches.** Their batteries and races pass, and the ports are unchanged since r3.
4. **Concurrency.** r4 adds no lock and changes no order.
5. **Tests.** Missing: S1's case. N1 is a weakness of the race script, not of a check.
6. **Limits L1–L11.** None blocks the patch. L6 needs a clause if S1 is not fixed, and L3 should mention plans.

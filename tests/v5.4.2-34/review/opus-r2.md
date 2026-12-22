# v5.4.2-34 r2 — Opus review

**Date:** 2026-12-22. **Verdict: not yet** (1 B, 4 S, 9 N).

Most of round 1 is closed. Each of my executed probes passed, and each round-1 finding is closed or partly closed. One finding stays open. A disconnection notice that is recorded late, after its decision was superseded, cannot cite the decision it was mailed under. It can cite the successor decision instead, which did not exist when the notice was mailed (B1). Two timing gaps remain open: a held transaction can still backdate the notice-left setting (S1), and the late notice log can be refused by a stamp-order race (S2). Retirement has a new dead end (S4).

## How this was checked

- All nine frozen md5s match, and so does the brief (`dbbd4b6b9f322fafabe43fe84c50493e`). The live copies (`sql/v5.4.2-34-communications.sql`, `tests/v5.4.2-34/{battery-34.sql,fill-manifest.py,mutations-34.py,races/communications-34.sh}`) are byte-identical to the frozen files.
- Before using Docker I counted the `crystaldba/postgres-mcp` containers: 2 were running. They are not mine, and I left them alone.
- I created two clones, `rv34opus` and `rv34opusr`, each `TEMPLATE tally`. TEMP was revoked from PUBLIC, tally_app and tally_core right after each was created. Frozen r2 was applied strictly (`search_path=`, `check_function_bodies=on`, `ON_ERROR_STOP`). Both clones and the patch copy in the container are dropped. No role was touched, `ci.sh` and the mutation runner were not run, and no repo file was changed except this report.
- **Reproduced (executed):**
  - Strict apply, twice. The first run was clean. The second printed `already applied (communications exists); nothing to do`.
  - battery-34: 221 PASS lines, then `battery-34: all checks passed`.
  - races: 29 PASS (CM1–CM16) in 57 s.
  - On the patched clone, all 14 zero-argument `assert_*_invariants()` pass, including -26's and -33's refilled ones.
- **How the probes ran:**
  - The in-transaction probes ran appended to battery-34's own state: the battery with its final ROLLBACK removed, then my statements, then ROLLBACK. They ran as tally_app under `app.user_id` unless noted.
  - The two-session probes committed rows on `rv34opusr`, using the race fixtures (live tenant `…34f0`, operator `…34f1`).

---

## B — blocking

### B1. A notice recorded late cannot cite the decision it went out under, and can cite a successor that did not exist yet (executed)

`enforce_communication` checks a disconnection notice's decision **live now**: `collections_act_check(…, v_day, true, …, NULL)`, where a NULL `p_at` means "any successor at all". r2 left that unchanged. r2 makes the late *log* of a notice read its decision as of the notice's recording (departure 5), but the notice itself must still be recorded first. On `rv34opusr`:

```
Dx (notice decision for bill I5) committed
T1 (the notice is mailed)                 2026-12-22 17:30:17.402592+00
Dy supersedes Dx, created_at              2026-12-22 17:30:19.474682+00
record the notice, sent_at T1, citing Dx: ERROR [A4] decision …a011 is superseded — the act cites the live decision
record it, sent_at T1, citing Dy:         admitted  (a014 | decision a012 | sent 17:30:17.40 | recorded 17:30:19.62)
```

There are two faults:

1. **A false fact is admitted.** The record says a notice mailed at T1 went out under a decision recorded after T1. A6 (the decision's window) lets this through whenever both fall on the same day. N1b then binds the dunning step to that successor.
2. **A true fact is refused.** A mailed notice whose decision was superseded before the mailing was recorded cannot be recorded at all. It cannot cite Dx (A4). On any later day it cannot cite Dy either, because A6 refuses it: Dy's evaluation date falls after the day sent. Recording a day's mail the next day is ordinary. Kyle 5.1 says a termination notice's method "is recorded even when unlawful", and CI-095 says the record holds every true fact. This is Codex r1 B2's family, one step earlier than r2's fix reached.

**Fix (measure it):**
- Refuse a notice citing a decision recorded after its `sent_at` (`d.created_at > NEW.sent_at`). This part has no trade-off.
- Then choose one of two readings for the decision that was superseded after the mailing:
  - read the decision as of `sent_at` (decisions recorded by then), the same instant r2's log uses; or
  - keep the live check as protection, and record the mailing with a refusal reason instead of rejecting it.

  The first is consistent with r2's log and with Kyle 5.1. Its cost is that a caller-supplied `sent_at` can be backdated past a supersession, but `sent_at` is already trusted from below for every kind. Whichever is chosen, the log's `p_at` should use the same instant as the notice. If the trade-off is Ryan's call, ask it as one question.

---

## S — should fix

### S1. The notice-left setting can still be backdated by holding a transaction open; R15 understates this (executed, two sessions)

`enforce_notice_left_setting_forward` refuses `effective_from < now()`. But `now()` is the writer's transaction start, so a row inserted hours into a transaction takes effect at the transaction's start. The same applies to a row the tenants trigger writes (`effective_from` defaults to `now()`). Probe on `rv34opusr`. Session A is an operator inserting a `manual` row, value false. Session B reads the setting at an arrival instant.

```
A txn start                       17:24:39.708068   (A then sleeps 6 s and inserts)
B arrival instant                 17:24:41.764629
B required at arrival (before A commits)  t
A inserted: effective_from        17:24:39.708068   clock 17:24:45.722046
B required at the same arrival (after A commits)  f
```

A visit for that arrival recorded before A commits is refused [N2a]. The same visit recorded after A commits is admitted. The hold has no limit (`idle_in_transaction_session_timeout` is 0, and tally_app has no role setting), so `BEGIN`, wait a day, then `INSERT` backdates the switch by a day. This works in both directions: a switch *on* inserted this way makes the history say "required" at the arrival of a visit that was admitted without a notice. The plan's claim that "a later row then never changes the answer for an earlier arrival" is therefore not true. R15 describes only the in-flight visit.

**Fix (lesson `history-stamped-at-xact-start`; -26 r4 did the same for decisions against executions):** for this key, refuse with 40001 when an executed disconnect visit of the tenant with `arrived_at >= NEW.effective_from` is already recorded, so a retry records the row later. Then R15 shrinks to what it says: a visit still in flight. Add a race leg in which the setting's transaction begins before an arrival and inserts after the visit commits.

### S2. A faithful late notice log can still be refused when the successor decision's transaction began first (executed, two sessions)

Departure 5 reads the decision as of the communication's `recorded_at`, which is the communication transaction's `now()`. The superseded test compares that with the successor's `created_at`, which is the successor transaction's `now()`. When the successor's transaction began before the notice's but inserted (and took the subject lock) after the notice committed, the successor's stamp sorts first. The notice's own live check never saw that decision. Probe:

```
A (successor of D7) txn start           17:25:48.367193   (inserts at 17:25:52)
B notice citing D7, recorded_at         17:25:49.880349   admitted (D7 live: A not yet committed)
decisions: a001 supersedes D7, created_at 17:25:48.367193
log shutoff_notice_sent for B's notice under D7:
ERROR: dunning event shutoff_notice_sent: decision …34d7 is superseded by one recorded by 2026-12-22 17:25:49.880349+00 … [A4]
```

This is the same shape -26 r4 closed for disconnect decisions against executions (`enforce_collections_decision`'s 40001 branch). **Fix:** a notice decision that supersedes D refuses with 40001 when a communication citing D has `recorded_at > now()`. Both writers hold the subject lock. CM10 is sequential, so it cannot see this; it needs a staggered race leg. With B1's first fix the same rule protects the notice's own check.

### S3. An approved version given a future end date can be neither retired nor replaced before that date (executed; new in r2)

r2 makes retirement require an end date no later than today [T2f], and it keeps "an end date set once" [T2b]. Together they leave no way out for a version whose end date lies in the future:

```
PA0 version 2020-01-01 .. today+100, approved                 ADMITTED
PA1 retire it with end today                                  REFUSED 23514 … may be given an end date once … [T2b]
PA2 retire it keeping its end                                 REFUSED 23514 … an end date no later than today … [T2f]
PA3 shorten the end to today (no sending after today)         REFUSED 23514 … [T2b]
PA4 a replacement version from tomorrow                       REFUSED 23P01 notice_template_versions_no_overlap
```

A utility that scheduled wording to run until a date, and then must change it early (a tariff or law change, an error in the wording), has to keep sending the old wording until that date. In r1 retirement had no such condition. **Fix:** allow an end date to move *earlier*, never later and never before today or the last sending's day (T2e). Retirement then works. Battery: the four probes above, with PA1 and PA3 admitted.

### S4. The tests miss three r2 rules (read)

- **One door hanger, one visit** (`service_order_field_visits_one_per_notice_left`). The trigger has no check of its own, the index is the only enforcement, and no battery check or race leg reaches it. The invariant pins the index definition, so dropping it fails at apply, but nothing shows that it refuses a second visit. My probe could not reach it: a second execute decision at d1 is refused by -26's supersession rule [C4a] first. It needs a fixture with a supersession, or a second location.
- **The final read is `active`.** There is no check with a voided or replaced reading, and no mutation of `v_r.status IS DISTINCT FROM 'active'`. M50 and M51 cover purpose and day only.
- **The projection keeps pre-34 values** (departure 3: `GREATEST`, `LEAST`, `coalesce`). There is no check and no mutation. Replacing `GREATEST(v_count, coalesce(i.delivery_attempts, 0))` with `v_count` would pass the whole suite. N3 below has a ready fixture: the owner disables the sending fence for one statement.

---

## N — notes

- **N1. Departure 1: the forward rule alone (executed).** It does close the retroactive switch by a backdated row, apart from S1. The reason given for dropping the `changed_by` requirement covers only rows written by the tenants trigger, which run at depth 2. A manual row (depth 1) could require the session's active tenant_admin and stamp `changed_by`; nothing prevents that. As built, an operator switches the safeguard off from now on, unnamed, without touching `tenants.settings`:

  ```
  PD1 operator b1, manual row, effective now, no name : ADMITTED
  PD2 required now f | tenants.settings has the key f | changed_by (null)
  ```

  That matches every other utility setting (-24's included, and the DECISION-LOG says this one is changed "like -24's"), so I do not call it a fault of -34. It is still a disconnection safeguard. Either require the tenant_admin for this key, or add a residual that names it.
- **N2. Departure 2: the load window as the mark of a load (read).** This is consistent with -33 and with communication loads. Two consequences:
  - A utility whose `cutover_date` is NULL, with no closure recorded, keeps the window open indefinitely. R-6's grant requirement then never applies there (battery a2 is exactly this).
  - A platform admin who moves `cutover_date` later reopens the window, unless a closure is recorded.

  Before go-live, a customer moved to mail by a withdrawal can be put back on email with no grant. That is acceptable for a load but worth one line in R14. Recording the closure belongs on the go-live checklist.
- **N3. Departure 3: the backfill (executed).** The bill's columns come out equivalent. The owner simulated a bill sent before -34 (attempts 2, `returned: moved`) plus the backfill's load row, then recorded a `delivered` an hour ago:

  ```
  PB1 delivered on the old mailing : ADMITTED
  PB2 bill 0c | sent | 2 | returned: moved | confirmed t
  PB3 record events for 0c | 1 | delivered
  ```

  What is lost: the record holds no pre-34 outcome. So L6 admits a delivery after a pre-34 return, and a reader of the record (CI-085's "returned, deceased") does not see pre-34 returns. The plan's load events would have kept them. Nothing is live, so this is a note. The refusal by name of half image pairs is right.
- **N4. Departure 4: `project_bill_sending`'s grant (executed).** It is harmless.

  ```
  PE1 tally_app calls it on bill 01 (record and bill agree) : ADMITTED (no change)
  PE2 after the owner zeroed attempts (the call would change it) : REFUSED 23514 … [B3]
  ```

  A direct call runs its UPDATE at depth 1, where the fence refuses any change. The row lock it takes is one tally_app can already take with `SELECT … FOR NO KEY UPDATE`.
- **N5. Departure 5: is `recorded_at` the right instant? (read).** Yes in principle, and better than the sent day. The communication's own check ran at recording, against what was committed then. Two gaps remain: the stamp race (S2), and that the notice's own check is live rather than as of `sent_at` (B1).
- **N6. Lock order (read, plus races).** I found no inversion. Every path takes the customer before the bill, or the subject lock before the bill:
  - an outcome takes the customer, then the bill (the projection's lock);
  - a bill's sending takes the bill only (the foreign key's KEY SHARE on the customer does not conflict with NO KEY UPDATE);
  - a notice takes -26's subject lock, then the bill FOR SHARE;
  - -26's dunning step takes the subject lock, then the bill;
  - `void_invoice` takes the bill and touches no customer row.

  Of the functions that update `customers`, only `project_customer_deposit_scalars` and `recompute_do_not_disconnect` are not -34's, and neither takes a bill lock. -33 takes the enrollment, then the customer. CM13, CM14 and CM16 each wait where they should. The new trigger order on `dunning_events` is right: `b_enforce_dunning_communication` sorts before `b_enforce_dunning_event`, as the carried function's comment says.
- **N7. Retiring a version whose start is in the future (predicted).** `GREATEST(today, effective_start)` lets the end equal the future start. The retired version then claims that one day. Once the day arrives, a sending dated that day may cite it (L2b admits retired versions), and the exclusion bars any other version from that day. This is minor. "End before start" is impossible under the CHECK, so either refuse retiring a never-effective version, or accept and state it.
- **N8. CM14's verdict matches "void" (read).** -26's A11 and -34's [N1a] refusal both contain that word. Today it still names the right guard: without the share lock, A11 reads the bill unlocked, sees it pending, and admits the notice. Matching `[N1a]` would follow `check-names-its-own-guard`.
- **N9. A bill's sending loaded with a date before its issue (executed).** It is admitted (`PC1 … ADMITTED`) because loads skip B1 as a whole. That is consistent with M, and harmless while the window is open.

---

## Round-1 findings, item by item (the plan's 1–20, Q1, Q2)

| Item | State | Evidence |
|---|---|---|
| 1 consent read as committed | **closed** | `customer_consent_live_now` (no withdrawal names the grant) is read after the customer lock. The election pins READ COMMITTED. CM11, CM11b and CM11c pass (all three r1 routes), and M16–M18 are named. |
| 2 outcome on a voided bill | **closed** | R2-2a–c and CM16/16b pass. The projection returns on a void or missing bill. |
| 3 T2e under REPEATABLE READ | **closed** | Every version update is pinned (CM12, M25). |
| 4 notice-left backdating | **partly closed** | A backdated row is refused (R2-4a). The held-transaction route remains (S1). The `changed_by` requirement was dropped (N1). |
| 5 late notice log | **partly closed** | CM10 passes (sequential). The stamp race still refuses a faithful log (S2), and the notice itself cannot be recorded late (B1). |
| 6 copies in the projection | **closed** | R2-6a–c and M13–M15. |
| 7 projection locks first | **closed** | CM13/13b (three sendings counted) and M11. |
| 8 notice locks its bill | **closed** | CM14 and M41 (N8 on the match). |
| 9 retirement and brackets | **closed, one regression** | R2-9a–g and M26–M29. The future end date dead end is new (S3). |
| 10 final read, copy, one visit | **closed in code, partly tested** | N2f2–f4, N2c3 and M50–M52. No check for `active` or the one-visit index (S4). |
| 11 not sent before issue | **closed** | R2-11 and M09. Loads exempt (N9). |
| 12 bill messages | **closed** | Insert as draft only, draft → active only by the session's tenant_admin (stamped), frozen once active or archived. T4 checks and M35–M38. |
| 13 one step, one lapse per communication | **closed** | R2-5d, R2-13c/d and M49, M55, M56. The refilled -26 and -33 lists pass. |
| 14 outcomes by when they happened | **closed** | R2-14a–c and M39, under the customer lock. |
| 15 weak checks | **closed** | V5, H4 and H5 are standalone `admits`. P4b asserts old, new and time. N3g uses UTC. T2c and T2d are relabelled, with owner-run T2c3 and T2d3 that reach the trigger. N2c is split (N2c2). |
| 16 missing checks | **mostly closed** | R2-16a–l and R2-1g–j. Gaps in S4. |
| 17 mutation runner | **closed, with gaps** | 65 mutations; the order matches round 1's. No mutation for the `active` read, the projection's pre-34 terms, or the door-hanger index's behaviour (S4). |
| 18 small changes | **closed** | The fill's regex guard (M57). The projection grant is a stated departure (N4). Wording has no_hard_delete and no_truncate (in the invariant). The stale comments are gone. |
| 19 backfill | **closed as departed** | N3. |
| 20 header lines | **closed** | R10–R15 are added. R15 is understated (S1). |
| Q1 duplicate grant | **closed** | R2-1a–f, CM15 and M19. |
| Q2 grandfathered elections | **closed** | R2-1k/l, M21 and M22. Caveats in N2. |

## The brief's questions

1. **Round-1 findings:** see the table. On the five departures: (1) not enough on its own (S1, N1); (2) enough, with N2's caveats; (3) equivalent for the bill, with record-side facts lost (N3); (4) harmless (N4); (5) the right instant, but S2 and B1 remain.
2. **Newly opened by r2:**
  - S3, the end date dead end created by T2f together with T2b.
  - R15 understates a real backdating route (S1).
  - B1 was already in r1, unchanged, and is newly visible because r2 relies on the notice's own check.
  - No lock inversion, and no earlier patch's invariant regressed (all 14 pass).
3. **Tests and mutations:** S4, N8. Every other new check I read does what its label says.
4. **Residuals:** R15 is not acceptable as worded (S1). R1–R14 are not blocking, with R14 to take N2's line.

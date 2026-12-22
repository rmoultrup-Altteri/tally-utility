# v5.4.2-34 r3 — Opus review

**Date:** 2026-12-22. **Verdict: not yet** (1 B, 2 S, 8 N).

Round 2's blocking items are closed. A notice step citing its communication is now a log line. A notice is checked as of its mailing. The setting's history follows `tenants.settings`, is stamped at the clock, and is ordered against visits by the share lock. The final read, the projection's exact values and the test and mutation repairs all hold under my probes.

One new path is blocking. Departure 2 dropped the clause "never later than an end already set" as implied, and it is not implied. Retiring a version whose end date has already passed moves that end date later, up to today. The wording record then says the version was in effect on days it was not, and a sending dated in that gap, refused before the retirement, is admitted after it (B1, executed).

Two should-fix items:
- A setting row loaded before go-live with a future date overrides a change made through `tenants.settings` after go-live (S1, executed).
- A notice mailed while a superseding decision's transaction was still open, and recorded after that decision committed, can never be recorded (S2, executed, two sessions).

## How this was checked

- **Hashes.** The brief's md5 (`faa2d14afa061dad3cf0dae9bc57c383`) and all nine frozen md5s match.
- **Docker.** Two `crystaldba/postgres-mcp` containers were running before I started. They are not mine, and I left them alone.
- **Clones.** I made `rv34opus` and `rv34opusr`, each `TEMPLATE tally`, and revoked TEMP from PUBLIC, tally_app and tally_core right after creating each. Frozen r3 was applied strictly (`search_path=`, `check_function_bodies=on`, `ON_ERROR_STOP`). Both clones and the patch copy in the container are dropped.
- **Restrictions kept.** No role was touched. `ci.sh` and the mutation runner were not run. No repo file was changed except this report.
- **Reproduced (executed):**
  - Strict apply, twice. The first run was clean. The second printed `already applied (communications exists); nothing to do`.
  - battery-34: 254 PASS lines, then `battery-34: all checks passed`. The invariant checks V5, H4 and H5 pass, so all three manifests hold as refilled.
  - Races on `rv34opusr`: 35 PASS lines, `races rc=0`. `--selftest` prints `selftest: all cases pass`.
  - The ports (battery-13, battery-26, race -26, battery-33) were not re-run; they are unchanged since round 2.
- **How the probes ran.**
  - Single-session probes ran on the battery's own end state: the frozen battery without its final ROLLBACK (for P3, with statements inserted right after R3-2d), then my statements, then ROLLBACK. They ran as tally_app under `app.user_id` unless noted.
  - Two-session probes committed rows on `rv34opusr` after the races, using the race fixtures: tenant `…34f0`, operator `…34f1`, bill I5 and its notice decision chain.

---

## B — blocking

### B1. Retirement moves an ended version's end date later; the clause departure 2 dropped is not implied (executed)

The retirement test refuses a new end date only in two cases:
- a version in effect (`effective_start <= today`) given an end after today;
- a version not yet in effect given any end other than its start minus one.

The T2b freeze exempts approved → retired from "an end date set once". So an approved version whose end date has already passed (it ended last year and was never retired) can be retired with any end up to today. Its end then moves *later*.

The comment's argument ("an end is at least its start, so a version in effect has today at most") holds for the new end only. It says nothing about the old end, which may lie well before today.

The fixture: reminder template TP, version VP1 from 2025-01-01, approved. The owner then moved its end to 2025-06-30 and its approval to 2024-12-01, which stands for time passing.

```
P1b before:  status approved, 2025-01-01 .. 2025-06-30
P1c a reminder sent 2025-09-01 citing VP1                 REFUSED 23514 … in effect on the day sent (2025-09-01) [L2b]
P1d supervisor b2 retires VP1 with end today              ADMITTED
P1e after:   status retired, 2025-01-01 .. 2026-12-22
P1f the same reminder sent 2025-09-01 citing VP1          ADMITTED
```

What this does:
- The wording record (CI-094: which approved wording was in effect on a date) is rewritten after the fact. A version that ended on 2025-06-30 now answers for 2025-07-01 to today.
- A regulated sending dated in that gap, refused before the retirement, is admitted after it.
- The extension also takes those days from any version that might cover them: the exclusion covers retired brackets.

This is a later act changing the answer for earlier days (the design-permanent rule). It is a path around T2b, which r3 relaxed only to let an end date move *earlier* (plan item 5: "the one move an end date may make after it is set").

A smaller case on the same rule (P2, executed): a version in effect since 2025-01-01, with no sendings, retires with end 2024-12-31, an empty bracket. It is admitted.

```
P2b retire VQ21 (in effect since 2025-01-01) with end 2024-12-31   ADMITTED
```

The relaxed CHECK (`status = 'retired' AND effective_end = effective_start - 1`) admits an empty bracket for any retired version. The plan meant it for a version retired before its start. A version that was in effect for two years now "claims no day". T2e stops this only when a sending cites the version.

**Fix:**
- For a version in effect, retirement requires `NEW.effective_end <= LEAST(today, coalesce(OLD.effective_end, today))` and `NEW.effective_end >= OLD.effective_start`. T2e still applies.
- Keep `effective_start - 1` for versions not yet in effect only.
- Add the battery checks P1d (refused) and P2b (refused), and a mutation of each clause named at them. M88 and R3-5b do not reach these: R3-5b's old end is in the future.

---

## S — should fix

### S1. A setting row loaded before go-live with a future date overrides a change made through `tenants.settings` after go-live (executed)

Item 3's rule is that after go-live "the history always agrees with the setting". In the load window, though, `enforce_notice_left_setting_forward` admits any `effective_from`, including future dates. The reader takes the latest `effective_from <= p_at`. So a row loaded before go-live and dated after it switches the safeguard later, whatever `tenants.settings` says by then.

Tenant a2, not yet live, operator b3:

```
P4a before go-live, a2 loads "off from now+30 days" (manual)       ADMITTED
P4b go-live passes (owner sets a2's cutover to yesterday)           ADMITTED
P4c window open now: f
P4d after go-live a2 switches the requirement on via tenants.settings  ADMITTED
P4e tenants.settings says true; required at now+1h: t; at now+31 days: f
P4f rows: backfill false 2020-01-01 | manual false 2027-01-21 19:28 | trigger true 2026-12-22 19:28:42
```

From 2027-01-21 on, an executed disconnect with no door hanger is admitted, though the utility's setting says the notice is required and was set after go-live. No one changes `tenants.settings`, and no named person changes the rule after go-live.

**Fix:** a row loaded in the window records the past, so refuse `effective_from > now()` for this key in the window. Alternatively, refuse `effective_from` later than the go-live day. Add the battery check.

### S2. A notice mailed while a superseding decision's transaction was open, and recorded after it committed, cannot be recorded (executed, two sessions)

The notice is checked as of `sent_at`, and a decision's `created_at` is its transaction's start. Take a successor whose transaction began before the mailing and committed after it. A notice for that mailing recorded *after* the successor commits is placed after the successor by the stamps, although at the mailing only the earlier decision was visible.

`c_enforce_decision_after_notices` cannot help: the notice was not yet recorded when the successor checked. The plan's third bullet under item 2 covers only a notice recorded *before* the successor commits; CM18 is that case.

On `rv34opusr`, the live decision for I5 is `…34da`:

```
A (successor 98a1 of …34da, outcome blocked) txn start   19:29:36.048
mailing instant T1 (no successor visible)                19:29:37.587
A inserted and committed                                  19:29:39.07
record the notice, sent_at T1, citing …34da:  ERROR … is superseded by one recorded by 19:29:37.587 … [A4]
the same mailing, citing 98a1:                 ERROR … decision 98a1 is blocked … [A3]
```

The mailing went out under the only decision anyone could see, and it can be recorded under neither. Two more cases follow from the same rule (predicted):
- **The successor is eligible.** The notice is admitted only against the successor, a decision that was not committed when the notice went out.
- **The successor is blocked or unevaluable.** The true fact is refused for good. This is round 2's B1 family (Kyle 5.1, CI-095), narrowed to mailings inside a superseding decision's transaction.

How likely it is depends on how long decision runs keep their transaction open: Fable noted that the core writes decisions in one run across many customers.

The stamps cannot place this case as long as `created_at` is the transaction start (-26's `stamp_log_created_at`; lesson `history-stamped-at-xact-start`). I see no full fix inside -34. **Fix (minimum):** state it as a residual. r3 removed R15, and nothing in the header names this window. Name what a clerk does: the record refuses, and the mailing is a matter for the core run's operator. If the author prefers a fix, the measurable option is a successor that stamps `created_at` at the clock after the subject lock. That shrinks the window to the run's insert-to-commit, but it changes -26's stamp, and the lesson above explains why one transaction keeps one instant. So the residual is my recommendation.

---

## N — notes

- **N1. Departure 1: the boundary `c.sent_at >= now()` is right (read, plus CM18 and R3-2d).**
  - A notice's `sent_at` is never after its `recorded_at`, which is the notice transaction's `now()`.
  - Both writers take the same advisory lock: -26 requires a successor to name its subject's live decision [C4a], so the subject key (tenant, act, customer, bill, location) is the same.
  - The new trigger runs after -26's guard, by name, under READ COMMITTED. Its query takes a fresh snapshot after the lock wait (a volatile plpgsql trigger), so it sees every committed notice.
  - Row security: decisions are inserted by **tally_app**, not tally_core. tally_core has SELECT only on `collections_decisions` (executed: `has_table_privilege` INSERT false), so the brief's premise is off. tally_app's `tenant_isolation` policy shows every communication of the decision's tenant, and a successor and the notices under its predecessor always share a tenant.
  - Equality goes to the successor in both directions: `>=` here, and `<=` in A4 as of `sent_at`. So a notice can never be recorded against a decision the stamps call superseded at its mailing:
    - a notice backdated below a committed successor → A4;
    - a notice backdated below its own decision → `[N1a] … before its decision` (R3-2b);
    - a notice committed first → the successor 40001.
  - One edge (executed, P3): in a single transaction, the 40001 repeats on every retry when the notice's `sent_at` equals the transaction's `now()` exactly, which is R3-2d's own shape. A `sent_at` of `clock_timestamp()` is refused by L1a (after `recorded_at`); one a moment earlier fails the decision's `created_at > sent_at` instead. The "retry" is futile only at exact equality. Worth one clause in the comment ("a notice and its decision's successor in one transaction: record the notice with its mailing time, or split the transaction").
- **N2. The step as a log line (item 1): nothing a live check protected is lost (read and executed).**
  - With `p_live = false` the step skips A4, A10 and A11. A11 is refused later under the bill's lock (E2c).
  - A10 is decided on the notice as of `sent_at`. A block recorded after the notice does not stop the stage moving to `shutoff_warning`, but the disconnect order and the execution are checked live.
  - The binding (`enforce_dunning_communication`) is complete. It covers tenant, customer, bill, kind, not a copy, the notice's decision and the UTC day, every comparison NULL-safe, with one step per communication (R3-1c0/1/2, R2-5d/e, CM10, CM18b).
  - The cost the plan accepted, now stated: a caller can backdate `sent_at` as far as the decision's `created_at`, and A10 then skips blocks recorded in between. This is the same trust "`sent_at` from below" already carries. It deserves a line next to R14 or R15.
- **N3. Departure 3: the backfill function is acceptable; two edges (executed ACL, predicted data).**
  - `backfill_bill_sendings()` is `{tally=X/tally}`, invoker, and pinned in -34's FUNCS manifest with that ACL. R3-6b shows tally_app refused (42501).
  - **Not idempotent.** A second owner run inserts a second load sending for every sent bill whose columns pass the refusal, with the projection disabled. Have it refuse when any `is_load` bill sending exists, or drop it after the patch runs it.
  - **Not exact for a sent bill with `delivery_attempts` 0.** 0 is the column's default (executed: `NOT NULL DEFAULT 0`), and the refusal (`> (sent_at IS NOT NULL)::int`) admits it. After the backfill the bill shows 0 attempts while the record holds one sending, until the next sending makes it 2. The header's "the delivery columns are the record's exactly" is untrue for these bills. Nothing is live.
- **N4. Item 3's share lock: no inversion (read).**
  - A visit takes -26's locks and then the tenants row FOR SHARE.
  - A setting change takes the tenants row FOR NO KEY UPDATE, then writes history at depth 2. The history triggers take no further row lock.
  - -33's `close_tenant_load_window` (BEFORE UPDATE OF cutover_date) inserts a closure row and reads only recorder rows. -12's cutover change takes the tenants row FOR UPDATE first, as its comment asks.
  - No other function updates `tenants` (grep of `tu.sql`).
  - tally_app, the only role that inserts visits, holds UPDATE on `tenants`, which FOR SHARE needs, and the ALL policy admits its own utility's row.
  - What now waits: every `tenants` UPDATE (a cutover change, an aging-edges change, any settings edit) waits for in-flight disconnect visits recorded without a door hanger, and those visits wait for it. These are short waits, not the -10 deadlock.
  - The only writer of this key's history after go-live is `record_tenant_configuration_change` (AFTER UPDATE on tenants, at depth 2). Onboarding runs with the window open. -33's closures write `tenant_load_window_closures`, not history. CM17 and CM17c pass.
- **N5. Item 5's exclusion (executed).** P2b's empty bracket was written without error, so the partial exclusion never evaluated `daterange(start, start - 1)`. That call would raise 22000; it doesn't, because the predicate is checked first. The patch has no other `daterange` over versions. A retired version cannot be retired again (T2b: retired → retired with a changed end is refused). An empty bracket is in effect on no day, so L2b cannot cite it.
- **N6. Item 4 (read and executed): closed.** `NOT coalesce(…, false)` refuses a NULL meter on either side. R3-4b and M86 cover it.
- **N7. A duplicated label (read).** Two battery checks print `PASS B3c`: "the confirmation is not written directly" (r3) and "attempts counted, the failure kept, sent_at unchanged" (r1). M94 names B3c, so the classifier accepts whichever fails first (lesson `check-names-its-own-guard`). Rename one.
- **N8. Items 7–10 (read).**
  - CM10 and CM18b run through `seqleg`, with literal self-test cases.
  - `staggered()` checks a committed-row barrier before A's statement, and CM18 reports BROKEN when the barrier fails.
  - CM14 matches N1a's own phrase ("is void; no disconnection notice"), not -26's A11.
  - The one-visit index and the active read have checks (R3-8b, R3-8a) and mutations (M109, M108).
  - The header states the lock order per statement, the 40P01 and 40001 retries, and R15's two lines.
  - The new mutations M80–M110 are each named at a check that their shape reaches. M85 is caught by R3-2d's equal instant.

---

## Round 2's findings (r3 plan items 1–10)

| Item | State | Evidence |
|---|---|---|
| 1 faithful late notice log | **closed** | R3-1c (same transaction), CM10, CM18b (earlier-begun successor) pass; M48. N2. |
| 2 notice as of its mailing | **closed as planned; one window left** | R3-2a/b/c/d, CM18, M82–M85. A notice mailed inside a superseding decision's open transaction and recorded after it can be recorded under neither decision (S2). |
| 3 setting reaching backward | **closed after go-live; open through a load** | R3-3a–e, CM17/17b/17c, M53, M80, M81. A future-dated row loaded before go-live overrides the setting later (S1). |
| 4 final read of any meter | **closed** | R3-4b, R3-4c, M86, M110. |
| 5 retirement dead end, start-day claim | **closed as asked; r3 opened B1** | R3-5a–g. The future-end dead end and the start-day claim are gone. The end can now move *later*, and an in-effect version can take an empty bracket (B1). |
| 6 pre-34 delivery values | **closed** | Exact projection; R3-6a/6b; M91/M92. Edges in N3. |
| 7 race harness | **closed** | `seqleg`, the barrier, CM14's tag; self-test passes (N8). |
| 8 missing checks | **closed** | R3-8a/8b, R3-3*, R3-1c*. B1's two shapes have none. |
| 9 mutations | **closed, one gap** | 96; B3 comparisons M93–M96, pins M97–M99, the format-need lock M101, load exemptions M102–M104, N1b's conjuncts M105–M107. No mutation of the dropped clause, which would have been caught by P1d (B1). |
| 10 header | **closed** | Per-statement lock order; R15 replaced (loads skip not-before-issue; no go-live date keeps the window open). The S2 window is unnamed. |

## The three departures

1. **The retry falls on the decision.** It is right, and its boundary is right (N1). It cannot reach a notice recorded after the successor commits (S2).
2. **"Never later than an end already set" was dropped as implied.** It is not implied: an old end in the past is the counter-case (B1, executed).
3. **The backfill as an owner-only function.** Acceptable, and its grant is pinned. It is not idempotent, and it is not exact for 0 attempts (N3).

## The brief's questions

1. Items 1–10: see the table.
2. **Newly opened by r3:**
   - B1, from dropping the clause and relaxing the bracket CHECK.
   - S1, not new in kind, but r3's claim that "the history always agrees with the setting" makes it a gap.
   - I found no lock inversion against -26's or -33's orders (N4), and no regression in an earlier patch: all three invariants pass, and -26's carried guard differs only in its live flag and comment.
3. **Tests and mutations:** B1's shapes are untested and unmutated. The duplicated B3c label is N7. Every other new check I read does what its label says.
4. **Residuals R1–R15:** none blocking. R15 is now accurate. Add the S2 window, and N2's backdating trade-off, as residuals.

# Fable review — v5.4.2-36 r1 (2026-12-24)

Frozen files checked first: `patch-36-frozen-r1.sql` md5 3e6735827eca5cee7317e7c3bdd76777, `battery-36-frozen-r1.sql` md5 4f86d36e92d83550e52bb5c88bf0e25f. Both match the brief, before and after my work.

## Verdict: ready

Nothing blocking. The two guard rewrites refuse exactly what they refused before for the owner and the app, and the void's role is no longer refused by the plan. The change to the day a copy counts from touches only the one shape it claims to touch. Three things below are worth a decision or a later patch; none is a regression that the patch does not intend, and two of them give the same answer under -35.

One item needs Ryan's knowing acceptance because it changes where money ends up: the patch does not only give delays back, it also takes one away in one shape (S1).

## Blocking

None.

## Should fix

### S1. The patch takes a delay away from one kind of copy; the header only describes the delay it gives back, and no test pins the loss

**What happens.** A copy that went out *before* the bill the standing request names, and before the customer asked, used to get the delay under -35 purely because the cancelled, never-sent original carried a later printed date. Under -36 it gets none. This follows from the patch's own rule (the unsent original's date counts no later than the day the copy went out), and it now matches how an ordinary bill dated ahead is treated, so I think the new answer is the right one. But it is a due date that moves 10 days earlier for a customer, the header says only "a delay that ended in between was lost … now that date counts no later than the day the copy went out", and battery section C has no leg for it (C4, "a copy sent after the delay ended has none", reads the same under -35).

**The exact shape** (from 40,000 random chains, every one of the 190 losses fits it, none outside it): the bill is a replacement whose original never went out; the request is a standing one naming a different bill; the copy's sending day is before the named bill's issue day; the copy went out no later than the request was recorded and no later than the day asked; the unsent original is dated on or after the named bill's issue day.

**Reproduce** (two clones of `tally`, TEMP revoked: one as is = -35, one with the frozen patch applied). Take lines 1–418 of `battery-36-frozen-r1.sql` (fixtures and helpers, inside its BEGIN), then run, then ROLLBACK:

```sql
-- one EXECUTE-able string built from the battery's helpers (as its undone() runs them)
DO $$ BEGIN EXECUTE
  pg_temp.copyof('2a', '29', pg_temp.today() - 12, pg_temp.today() + 3, pg_temp.today() - 5, pg_temp.today() + 10, now() - interval '12 days')
  || '; ' || pg_temp.standing();
END $$;
SELECT public.due_date_delay_bill_day(pg_temp.id('QE'), pg_temp.u('2a')) - pg_temp.today() AS day,
       pg_temp.due_on('2a') - pg_temp.today() AS due;
```

Copy 2a is dated and sent 12 days ago, printed due today+3; its original 29 is dated today-5 and never went out; the standing request names bill 28 (dated and sent today-10), asked today-9.

| | bill day | due |
|---|---|---|
| -35 | today-5 | **today+13** (delayed) |
| -36 | none | **today+3** (as printed) |
| control, both: an ordinary bill dated today-5 and sent today-12 | none | as printed |

**Ask.** Record it as intended (header and decision log), and add a battery leg and a mutation that pin it, so that the next change to this function cannot move it silently.

### S2. A correction of the copy still loses the delay the copy keeps (same answer under -35; the fix stops one link short)

**What happens.** The patch measures the unsent original against the sending day of *the bill being asked about*, not against the day the first bill in the chain went out. So in a three-step chain (original never sent, copy sent, correction of the copy sent later) the copy now keeps its delay but its correction does not, where the delay ended between the two sendings and the original was dated after the end. Correcting a senior's bill shortens their time to pay by ten days. With an ordinary original that did go out, the correction keeps the delay, as the function's own comment says ("the bill named and every correction of it: the original's issue day").

**Reproduce** (same prefix as S1):

```sql
DO $$ BEGIN EXECUTE
  pg_temp.standing() || '; '
  || pg_temp.copyof('2a', '29', pg_temp.today() - 6, pg_temp.today() + 9, pg_temp.today() + 3, pg_temp.today() + 18, now() - interval '6 days') || '; '
  || pg_temp.newbill('2b', 'c5', 'd6', pg_temp.today() - 1, pg_temp.today() + 14, '2a') || '; ' || pg_temp.issued('2b', now() - interval '1 day') || '; '
  || pg_temp.rev('QE', 'ended', pg_temp.today() - 3, now() - interval '3 days');
END $$;
SELECT pg_temp.due_on('2a') - pg_temp.today() AS copy_due, pg_temp.due_on('2b') - pg_temp.today() AS correction_due;
```

Original 29 dated today+3, never sent; copy 2a sent today-6; correction 2b of the copy sent today-1; the delay's end recorded today-3.

| | copy 2a | correction 2b |
|---|---|---|
| -35 | today+9 (no delay: the defect -36 fixes) | today+14 (no delay) |
| -36 | today+19 (delayed) | **today+14 (no delay)** |
| control, both: ordinary bill sent today-6, corrected today-1 | today+19 | today+24 (delayed) |

With the original dated before the end (today-7) the correction is delayed in both versions (today+24), so the gap is only where the unsent original is dated after the end. In the random run, of 3,199 last bills of such three-step chains whose middle bill went out, 980 count from a later day than the middle bill does.

**Ask.** Either count the unsent original no later than the first day any bill of the chain went out (measure it before folding it in), or state it as a limit beside the reworded L6. Not a regression.

### S3. The named bill's side still uses the unsent original's printed date (same answer under -35; the two sides now disagree)

**What happens.** The patch changes the day of the bill asked about; it does not change `named`, the day of the bill the request names. When a standing request names a copy whose original never went out, `named` is still the unsent original's printed date, though the copy itself now counts from the day it went out. A later bill that went out between the copy and the recording of the request is then judged "earlier than the bill named" and gets no delay. The function's comment says "Every issue day here, the named bill's too, is the bill's date, or the UTC day it first went out where it was dated ahead"; for this shape that is not true of the named side.

**Reproduce** (same prefix):

```sql
DO $$ BEGIN EXECUTE
  pg_temp.copyof('2a', '29', pg_temp.today() - 2, pg_temp.today() + 13, pg_temp.today() + 3, pg_temp.today() + 18, now() - interval '2 days') || '; '
  || pg_temp.newbill('2b', 'c5', 'd6', pg_temp.today() - 1, pg_temp.today() + 14) || '; ' || pg_temp.issued('2b', now() - interval '30 hours') || '; '
  || pg_temp.req('QE', 'c5', 'd6', '2a', 'this_and_later', pg_temp.today() - 1, now() - interval '1 day') || '; '
  || pg_temp.rev('QE', 'proof_accepted', pg_temp.today() - 1, now() - interval '1 day');
END $$;
SELECT pg_temp.due_on('2a') - pg_temp.today() AS named_copy_due, pg_temp.due_on('2b') - pg_temp.today() AS later_bill_due;
```

The request names copy 2a (sent today-2; original dated today+3, never sent), asked today-1; bill 2b is dated today-1 and went out 30 hours ago.

| | named copy 2a | later bill 2b |
|---|---|---|
| -35 and -36 | today+23 (delayed) | **today+14 (no delay)** |
| control: the request names an ordinary bill dated and sent today-2 | today+23 | today+24 (delayed) |

Narrow (the later bill must go out before the request is recorded and no later than the day asked), and not a regression. **Ask:** the same least-of-date-and-sending-day on the named side, using the named bill's own sending day where its original never went out; or a stated limit.

## Notes

- **N1 (header wording, part 1).** The header says the read of `billing_runs` falls away under a custom plan because "the first half is a constant false". That holds for a row with a label; for a ledger row with a NULL `reference_type` and a non-null `reference_id` the old guard refused the void's role under a custom plan too (NULL AND … is not folded away). -36 fixes that case as well. Executed: see the table under question 1.
- **N2.** `enforce_late_fee_ledger` and `enforce_dispute_update` still hold the one-condition shape (`label OR/AND EXISTS (… other table)`). Neither can fail today: the first is reached only by late-fee rows, which none of the four roles writes; the second reads only columns `tally_dispute` is granted. Worth a line in the lesson's list of places to re-check when a grant changes. Read only.
- **N3.** I saw the file names `codex-r1.log`, `codex-r1-probes/`, and later `codex-r1.md`, `codex-r1.final.md`, `opus-r1.md` in directory and `git status` listings. I opened none of them. The harness also moved my shell's working directory into `codex-r1-probes/out`; I listed and read nothing there.

## The five questions

**1. Is what the two guards refuse unchanged for every writer and every row, NULLs included?** Yes for the owner and for `tally_app`; for `tally_void` the only change is that a permission refusal becomes the answer the guard itself gives. Executed: 32 statements (20 ledger rows over label ∈ {NULL, `billing_run`, `invoice`, `BILLING_RUN`, empty} × run ∈ {NULL, dry, real, no such run}; 11 reading updates including a reading that already names a dry run, set again and left alone; the void's own release of a reading), as owner, `tally_app` and `tally_void`, under `force_custom_plan` and `force_generic_plan`, on a -35 clone and a -36 clone. 192 results each; they differ in 21 rows, all `tally_void`, all "42501 permission denied for table billing_runs" under -35 becoming "written" or the next constraint's refusal under -36. A row that does name a run is still refused 42501 for `tally_void` in both versions and both plan modes, as the header says it should be.

**2. Any other trigger path the four roles reach that names a table the role may not read?** None found. Executed: a catalogue sweep of every trigger on every table each role may insert into or update (column grants included), following each trigger function into the functions it calls, listing every table name in a body that the acting role cannot read. Read by hand: every listed query in the trigger functions themselves (`enforce_read_exception_gate`, `enforce_invoice_has_snapshot`, `…_line_arithmetic`, `…_line_class`, `…_surcharge_lines_and_bases`, `…_predelivery_gate`, `enforce_ledger_reversal`, `…_shortfall_source`, `…_suspense_posted`, `enforce_shortfall_reissue_rows`, `enforce_late_fee_ledger`, `enforce_rate_schedule_lifecycle`, `enforce_reference_header` (dynamic SQL), `enforce_dispute_update`, the three accounting guards). In each, the read of the unreadable table is a statement of its own behind a condition the role's rows do not meet (a void's row is `void_reversal` / `invoice_void` under an invoice charge; its bill update is to `void`; its reading update is to `void_released`; the seal moves only `version` and `updated_at`). Not executed: I did not run other patches' batteries under a forced generic plan (ci.sh is off limits), so this rests on the reading plus the author's runs.

**3. Does part 2 change any bill whose original went out, or that has no original? Does it take a delay away?** No to the first two; yes to the third, in the one shape of S1. Executed: 40,000 random scenarios (80,043 bill/request pairs; chains of one to three bills; each bill sent or not, at 00:00:30, 12:00 or 23:59:30 UTC on any of nine days; printed dates from nine days back to four ahead; requests of both scopes naming a bill of the chain or a separate bill, backdated day asked and recording instant; other premise; no line for the service), the -35 body beside the -36 one in the same transaction. 5,455 pairs differ; 0 of them where the bill is its own original or its original went out; all in the shape "replacement of an original that never went out". 5,265 move to an earlier day (never a later one, never later than the bill's own sending day); 190 go from a day to none (S1). An independent model of the new rule matched all 16,011 pairs of the changed shape. End to end through the real guards on both clones: the header's example (as printed under -35, 25th day under -36), an unsent copy read as sent now, and the cases of S1–S3 with their controls.

**4. Is the carried invariant tu.sql's but for the one line?** Yes. Executed: `build-invariant.py --check` exits 0; my own extraction and diff of the two bodies shows one changed line, the fingerprint of `due_date_delay_bill_day` (587840…bc40 → 002113…c6f9), and the new value equals `md5(prosrc)` in a patched clone.

**5. Are the header's statements true, including on failure?** Yes, with the gaps of S1 and N1. Executed: strict apply twice (second run leaves the same bodies); owner, settings and grants of the three functions unchanged; no trigger changed; none of the four roles holds INSERT on `invoices` or UPDATE of `billing_run_id`, so `enforce_dry_run_no_invoices` cannot fire for them; frozen battery 16 of 16 on -36, and on -35 it fails first at B1 with the 42501 the header describes. Failure: with an invariant made to fail at the end (a stray grant in my clone) and with -35's invariant function missing, with and without ON_ERROR_STOP, the apply stops with the stated message and all four bodies are byte-identical to before. Not reproduced: "refused with 3 billing runs on record, not with none, nor with 100", and "8 batteries failed before".

## What I ran, and where

Three clones of `tally` (`rv36fable_a` as is, `rv36fable_b` patched, `rv36fable_c` for the failed applies), TEMP revoked on each, all dropped at the end. Nothing was written to `tally`, tu.sql, the patch or the frozen files; no ci.sh, no commits. Scratch scripts: `/private/tmp/claude-501/s/955566237746/scratchpad/rv36fable/` — `grid_run2.sql` (question 3, run with `-v N=40000`), `e2e.sql` (S1–S3 and controls), `q1.sql` (question 1), `sweep.py` and `sweep.out` (question 2).

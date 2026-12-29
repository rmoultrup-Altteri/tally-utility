# Fable review — v5.4.2-36 r5 (2026-12-29)

Frozen files, checked first and again at the end: `patch-36-frozen-r5.sql` md5 ec2b52f958f10a3097b2273a715f8be2, `battery-36-frozen-r5.sql` md5 c30ad4ffc16a53cae6ac3bf753270798.

**The brief gives these two hashes the other way round** (patch c30ad4ff…, battery ec2b52f9…). The pair is the same, each frozen file is byte-identical to its working copy (`sql/v5.4.2-36-void-under-any-plan.sql`, `tests/v5.4.2-36/battery-36.sql`), and both are committed in da5db36 with a clean tree. I took it for a typing slip in the brief, told the lead before going on, and reviewed the bytes with the hashes above. The lead has since confirmed it: the brief's line was the author's mistake and is corrected, and the frozen files are the right bytes.

## Verdict: not yet

The rule is implemented as written. My own model of it (from the brief, the header and the decision log) agrees with the functions on every one of 108,540 request-and-bill pairs and 41,261 bills in random families with credit memos, copies of memos, loaded bills, cancelled and held bills at every level, branches and chains up to 69 levels, for the owner, the application's role and the core's. Where no credit memo, loaded bill or chain past 64 is involved, r5 gives r4's answer on all 119,607 pairs and 45,889 due dates. Every round-4 finding is closed, with one exception that is the reason for "not yet":

- **S1. Deciding a late fee, as the application or the core, now reads every bill of the utility, calling the search for the first bill on each one.** 3.4 seconds for one decision at 18,000 bills; 6 ms on -35. It is the same cause as round 4's finding on the due-date reader, in the one place round 5 did not fix. One line fixes it; it changes the frozen bytes.

No wrong day, due date or fee found.

## Blocking

None.

## Should fix

Clones: `a` = `tally` as cloned (-35), `c` = frozen r4, `b` = frozen r5. Scripts are in `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/`.

### S1. A late-fee decision by the application's role scans all the utility's bills, running the search on each

**What happens.** `enforce_collections_decision_rule()` sets the fee's day with

```sql
SELECT i.invoice_date INTO NEW.governing_date FROM public.invoices i
 WHERE i.id = coalesce(public.invoice_lineage_first_issued(d.invoice_id), d.invoice_id);
```

For a role under row security, PostgreSQL treats a `coalesce(...)` in a condition as possibly leaking, whatever is inside it, and will not use it as an index condition. So the statement walks `invoices` from the start, and for every bill the role may see it calls `invoice_lineage_first_issued()` again (a walk up and a recursive walk down), until it reaches the row it wants. The trigger fires once for each rule row cited, so at least twice for a decision. The owner is not affected. -35's statement had no `coalesce` and used the primary key. r4 had the same `coalesce`; my predecessor measured the reader, not this guard. The other late-fee guard (`enforce_late_fee_rules_cited()`, no `coalesce`) uses the index.

The plan, as `tally_app`, at 6,000 bills (`perf5.sql` shows the same from a query):

```
Seq Scan on invoices i (actual rows=1 loops=1)
  Filter: ((is_platform_admin() OR (tenant_id = get_user_tenant_id())) AND (id = COALESCE(invoice_lineage_first_issued($1), $1)))
  Rows Removed by Filter: 5999
Execution Time: 1231.085 ms
```

**Measured through the real guards** (one eligible late-fee decision with its law row and its tariff row, by `tally_app`, on an ordinary bill; the utility's other bills are families of three):

| bills of the utility | -35 | r4 | r5 | r5, owner |
|---|---|---|---|---|
| 6,033, the bill stored after the others | 7 ms | 986 ms | 1,183 ms | 5 ms |
| 18,033, the bill stored after the others | 6 ms | 3,039 ms | 3,418 ms | 4 ms |
| 18,033, the bill stored before the others | 7 ms | 12 ms | 12 ms | 2 ms |

At 18,033 bills the decision read 36,066 rows of `invoices` one after another (two full passes); on -35, none. The cost grows with the number of bills the utility has, and a bill a fee is being decided on is a recent one, so it lies near the end. At 200,000 bills one decision would take about 40 seconds; a month's late fees are decided bill by bill.

**Reproduce.** `cat prefix5.sql lfperf2.sql | psql … -v M=2000` (or `M=6000`) on each clone; `lfperf.sql` is the same with the bill stored first. `prefix5.sql` is the frozen battery's lines 1 to 425, 504 to 522, 615 to 636 and 655 to 664, with two helpers.

**A fix I measured, not reviewed.** Work the bill out into a variable first, then read it by id (`fix5.sql`, applied inside the test's own transaction and rolled back):

```sql
v_first := coalesce(public.invoice_lineage_first_issued(d.invoice_id), d.invoice_id);
SELECT i.invoice_date INTO NEW.governing_date FROM public.invoices i WHERE i.id = v_first;
```

With it the same decision at 18,033 bills takes 8 ms, reads no row end to end, and is accepted as before. It needs the battery, battery-35 and the fingerprint.

**Ask.** Fix it in this patch: the patch adds the scan, and the body becomes append-only at the mirror. Add a check beside chains-36's "without reading the table of bills from end to end" for a late-fee decision by the application's role (battery D9 does the act but does not count rows). AC-70 tells the application to call `invoice_lineage_first_issued(bill)` for its own test of a tariff: one sentence there, "call it first and read the bill by the id it returns", keeps the application's own queries off the same scan.

## Notes

- **N1. What refusing past 64 levels blocks.** Nothing ordinary. But the refusal reaches further than the deep bill. The application's role can write 65 unsent copies, each of the one before, under a bill the customer holds, through every guard (I did, as `tally_app`). From then on, on r5: the due date of the bill the customer holds cannot be read; a late fee on it is refused; and `payment_due_rule_close_floor()` raises for the whole state's due-date law row, since it reads every sent bill of every customer with a request. On -35 all three still answer, because there only a bill that is itself 65 links down is refused. A request that names a bill of such a family makes every bill of that customer unreadable, since the reader works out the named bill's family at each call. It is recoverable (drafts can be deleted), and the refusal is the decision taken. Worth a sentence in AC-70 (what the application does on this error), and, in a later patch, refusing the 65th level when it is written. Steps: `cat prefix5.sql app5.sql | psql …` on `b` and `a`.
- **N2. Breaks only the fingerprint catches.** Of 26 breaks of my own (`mut5.py`), 14 are caught by a named battery check (among them every break of the three new rules' main line: C25, C27 to C29, D14, D16), 5 more by chains-36 (X1 four times, X6 once), 2 by battery-35, and 5 by the fingerprint alone:
  - *a copy cancelled with no sending on record is read as loaded* (the `x.status <> 'void'` test dropped), and *a held copy is read as loaded*. These matter: with the first, a second-level bill cancelled unsent becomes "the first bill that went out". Neither the battery nor chains-36 has a cancelled or held bill below the original where it changes the answer; chains-36 makes only drafts and pending bills. My generator has both at every level, and r5 is right.
  - *an original that went out and was then cancelled is read as never sent*. No check in battery-36, chains-36 or battery-35 has a copy of a bill that was sent and then cancelled where it shows.
  - *the fee's day, where no bill of the family went out, is the original's* (r4's form; the one statement r5 changed in this guard). It can only show on a fee decided on a credit memo, so it may not deserve a check.
  - one break of the request side that shows only where the request names a credit memo in a family of which no bill went out (what chains-36 leaves out).
  
  One line in chains-36 would cover the first three: give the bills never sent a status of draft, held or void at random, and some sent bills the status void.
- **N3. A sent copy loses its fee to a loaded sibling.** A bill is cancelled unsent; copy A is dated and sent 30 days ago in the ordinary way; a second copy B of the same bill is loaded with no sending on record, dated 40 days ago. B is "before everything", so it is the first bill: the fee's day is B's date and nothing recorded after setup can be taken, on B or on A. r4 took 10% on A; -35 took nothing on either. It follows from the rule as settled (battery D16 is the same family read from B's reprint) and it errs toward the customer; the header says "every reprint of it", and A is not a reprint of B. Steps: `cat prefix5.sql lf5.sql | psql …`, case E3.
- **N4. The COMMENT on `enforce_late_fee_rules_cited()`** is still -35's ("v5.4.2-35 (R4) … was on record before the bill first went out"). Not false, but it does not say that the bill is now the first of the family that went out, as the other guard's COMMENT does.
- **N5. Outside the patch.** As `tally_app`, a bill cannot be born in an issued status (three attempts: refused for its snapshot, its lines, or its sending record), so the header's "only a superuser's load makes one" held in what I tried.
- **N6. What I saw of this round.** Directory listings and `git status` showed the names `opus-r5.md`, `codex-r5.md`, `codex-r5.final.md`, `codex-r5.log` and `codex-r5-probes/`. I opened none of them. The commit message in my session's opening context summarises round 4's findings, which I was allowed to read.

## The five questions

**1. The search.** Right or refused, never a part answer. Model against function, as the owner: 41,261 bills in 6,750 families, of which 2,666 with a credit memo, 3,012 with a loaded bill, 2,249 whose first bill is loaded, 9 refused for depth, about 1,350 whose two earliest sendings are of one instant; no difference in the first bill, the day, the due date, or the fee's two inputs. As the application and as the core: 12,073 bills and 31,257 pairs, the same answers; another utility's operator sees no first bill. The edge, by hand (`depth5.sql`): 63 and 64 levels found from the original, a side copy, the middle and the deepest; 65 and 66 refused from each; a credit memo at level 65, or copies below a credit memo, are not counted and do not refuse the family, and asked about by themselves they are refused by the walk up; 65 drafts under a sent original are refused although only the original went out. What refusing blocks: N1.

**2. The reader against r4.** The same day on 119,607 pairs and the same due date on 45,889 bills (two seeds, families up to 30 bills, no credit memo, loaded bill or chain past 64), as the owner. r4's own answers as the application and the core equal the model on 1,164 pairs (a small run, because r4 is slow there); r5's equal the model in all three roles (question 1).

**3. Late fees.** The two guards differ from -35 by one statement each, and r5's from r4's by the one fallback (compared from the catalogue). The two things they read, the first bill's date and its sending, equal my model on every bill. Against r4: identical on all 1,573 bills a fee can be decided on in a run with no credit memo or loaded bill; the fallback differs only for bills that are not issued. Against -35: identical on every bill a fee can be decided on in a family whose original went out first (309 without, 752 with credit memos and loaded bills, including loaded originals), and 3,702 pairs' days. Through the real guards: battery D1 to D16, and my E3 to E5. A fee refused that r4 took: N3, by the rule. A fee taken that should not be: none found.

**4. chains-36.** Run at N=3000 (11,400 bills): X1 to X6 pass. The twin is right: it re-roots each family on the first bill by the generator's own selection (written independently of the function, and equal to my model's), and -35's body on the re-rooted bills is what the header promises; X3 compares the untouched bills with -35 where the original is first, loaded originals and credit memos included. The request naming a credit memo in a family of which no bill went out has no twin, as the script says; my generator has it (23 such requests in the two runs that counted them) and the function equals the model there. What the script's families lack is in N2 (statuses), and depth, which the battery's C28 and C29 pin.

**5. Header, COMMENTs, AC-70, decision log.** True of these bytes, as far as I could test: examples a to i (i through C26), the credit memo, the loaded bill, the refusal, "five function bodies … and one new function" (the catalogue shows exactly those and the invariant), the three fingerprints. The speed sentence is of the right order: I measured 965 ms on -35 and 15 ms on r5 for 20 bill days by the application at 18,000 bills (the header says 1.5 seconds and 27 ms); `invoice_due_date_as_of()`, 20 reads: 20 ms on -35, 31 ms on r5; with 3,000 requests on record, 60 reads: 6.6 seconds on -35, 0.3 on r5. The header says nothing of what a late-fee decision costs (S1). N3 and N4 are the two places where the words are narrower than the code.

## Round 4's findings

| Finding | Closed? |
|---|---|
| A credit memo taken for the first bill (Opus, blocking) | Yes: never read, nor its copies; C25, D10, D11; my model. |
| Past 64 levels a wrong bill, silently (Codex blocking; Opus, Fable) | Yes: refused from every bill of the family; C28, C29; `depth5.sql`. Its reach: N1. |
| A loaded bill opened to a later fee by one reprint (Opus, Fable) | Yes: C27, D8, D12 to D14, D16; AC-70 has the load's duty. |
| The held original that goes out after its copy, unlisted (Opus, Fable) | Yes: header i and part 3, C26, D15, and the decision log says it follows from the rule. |
| The reader scans all bills for the application (Fable) | Yes for the reader: no row read end to end, X5 and X6. **Not for the late-fee guard: S1.** |
| The fee guard's COMMENT named the structural original; the tie-break by id unstated (Codex) | Yes. The other guard's COMMENT: N4. |
| Breaks caught only by the fingerprint (Fable) | Mostly: ties and depth now have named checks or X1. What remains: N2. |

## What I ran, and what I only read

**Executed,** on three clones of my own (TEMP revoked; all dropped at the end): the frozen patch applied with ON_ERROR_STOP, twice, on `b`, and r4's on `c`; the frozen battery, 60 of 60; `build-invariant.py --check`, exit 0; `chains-36.sql` at N=3000; my generator and model (`fam5.py`) on seeds 1, 2, 6, 7, 11 and 12, and without credit memos, loaded bills and deep chains on seeds 3, 4 and 9, on the clones named above; the depth cases; the application's attempts in N1 and N5; the late-fee cases E3 to E5 on all three clones; 26 breaks against the frozen battery, and against chains-36 and battery-35 where only the fingerprint failed (the frozen patch applied again after, battery passing); the timings and plans in S1 and question 5; the measured alternative.

**Only read:** part 1 (the two dry-run guards, unchanged since r1 by the catalogue comparison with r4); `mutations-36.py`; `void_invoice()`; consolidated bills; two sessions at once.

**Not as asked:** four of my runs went well past the minute I was given (one of about three and a half minutes, three of two to five), all on my own clones; one I cancelled (my own backend). Nothing was written to `tally`, tu.sql, the patch or the frozen files; no ci.sh, no race script, no commits.

Scratch scripts: `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/fam5.py` (generator, model, comparisons; arguments: clone, N, seed, longest family; `--plain`, `--roles`, `--v4`, `--v35`), `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/prefix5.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/lfperf.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/lfperf2.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/fix5.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/perf5.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/dueapp.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/depth5.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/app5.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/app6.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/app7.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/lf5.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r5fable/mut5.py`.

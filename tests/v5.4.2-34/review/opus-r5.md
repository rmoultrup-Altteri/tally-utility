# v5.4.2-34 r5 — Opus review (confirmation round: words and tests)

**Date:** 2026-12-22. **Verdict: ready** (0 B, 2 S, 4 N).

No behaviour changed in r5. Every new check tests what its label says, and every new mutation is caught at the check it names. I planted each one by hand and the check's write was admitted. The three equivalence accounts in the plan's As built hold. One of them, the door hanger's utility, rests on an assumption the schema does not enforce (N1), but under row security that gap cannot be reached by the app.

There are two should-fix items, both about words, and neither would lead a caller into a wrong write:
- **S1.** R16 and AC-66 now describe the late-notice outcomes correctly for a decision that **supersedes** the notice's decision. They are still wrong for a decision that only **covers** it, for example a location-wide decision over a meter's notice. Under an eligible covering decision, the notice under its own decision is **admitted**, not refused. Under a blocked covering decision, it is refused by the covering-block rule (A10), not by the superseded rule (A4). Both executed.
- **S2.** The backfill function's catalogue comment still says "its attempts become 1". For a void legacy bill they stay 0. The plan (item 4) promised this edge in the function comment, but it landed only in R20.

## How this was checked

- **Hashes.** The brief's md5 (`25cf113f720925ffa6e237b25dc898c8`, matching `review-brief-34-r5.md5`) and all nine frozen md5s match the table. The live patch, battery and mutation runner match their frozen copies. The fill-manifest r4-to-r5 diff is empty, so it is unchanged since r4.
- **Docker.** Two `crystaldba/postgres-mcp` containers were running. They are not mine, and I left them alone. Fable's `rv34fable` was present and I did not touch it.
- **Clone.** I made `rv34opus` with `TEMPLATE tally` and revoked TEMP from PUBLIC, tally_app and tally_core right after creating it. Frozen r5 was applied strictly, as the brief shows. The clone and my patch copy in the container are dropped. I made no race clone, because the races are unchanged since r4 and I re-ran them then.
- **Restrictions kept.** No role was touched. `ci.sh` and the mutation runner were not run. No repo file was changed except this report.
- **Reproduced (executed):**
  - Strict apply, twice: the first is clean (rc 0); the second prints `already applied (communications exists); nothing to do`.
  - battery-34: 273 PASS, then `battery-34: all checks passed`; V5, H4 and H5 come last.
- **Probes.** Probes ran inside the battery's own transaction through a helper (`pg_temp.mprobe`). Each one optionally plants a mutation with `CREATE OR REPLACE` from `pg_get_functiondef` (the old text must occur exactly once), runs the check's own SQL, and reports ADMITTED or the SQLSTATE and message. Every probe rolls back in a subtransaction, and the battery still passed 273 around them.

---

## S — should fix

### S1. R16 and AC-66: the outcomes are stated for a superseding decision only; R16 also covers a decision that covers the notice's (executed)

Both texts open with "a decision that supersedes **or covers** its decision". Then:
- R16 says "Under its own decision it is refused [A4]".
- AC-66 says "Under its own decision it is refused."

For a superseding decision this is right, and so are the blocked and eligible branches. For a covering decision it is not. I reproduced the stamp order in one session: the decision is stamped at the transaction's start, and the notice's `sent_at` is that same instant. This was at the battery's R5-6a point, with DN3 live and location-wide.

```
Q9   DM (meter e2, eligible); DN6 = eligible location-wide successor of DN3; notice "now" under DM   ADMITTED
Q10  DM; DN6 blocked; notice "now" under DM          REFUSED 23514 … is eligible, but the live decision for the same act at location … [A10]
Q11  DN6 blocked successor of DN3; notice under DN3  REFUSED 23514 … is superseded by one recorded by … [A4]
Q12  DN6 blocked successor of DN3; notice under DN6  REFUSED 23514 … is blocked … [A3]
```

Q11 and Q12 confirm the text for a successor. Q9 and Q10 show where the covering case differs:
- **Eligible covering decision:** the notice under its own decision is admitted, and that citation is truthful. My r4 R16b showed the same thing with two sessions, and the r5 plan's item 1 names it ("an eligible covering decision refuses nothing"), but the As-built text dropped it.
- **Blocked covering decision:** the notice is refused under its own decision by A10, not A4, and under the covering decision by A3. So "it cannot be recorded" still holds.

No caller is misled into a false record. The operator's rule ("never cite a decision that was not committed at the mailing") covers every case. A reader of AC-66 would simply expect a refusal that does not come.

**Fix (text only):** in R16, write "Under its own decision it is refused when that decision is superseded [A4] or covered by a decision that is not eligible [A10]; an eligible covering decision refuses nothing." Put the same words in AC-66.

### S2. `backfill_bill_sendings`' COMMENT: "its attempts become 1" is wrong for a void legacy bill (read)

The r5 plan's item 4 said: "State both in the header and the function comment." R20 states both edges, but the `COMMENT ON FUNCTION public.backfill_bill_sendings()` (line 1861) is unchanged: "projected onto the bill (its attempts become 1)".

`project_bill_sending` returns early for a void bill (line ~887), so such a bill ends with attempts 0 and one sending. My r4 B5b executed this, and R20 now says it. The comment above the `ALTER TABLE` ("a sent bill's attempts become its one sending (0 before -34 …, or 1)") is also silent on void bills.

**Fix:** "(its attempts become 1; a void bill keeps its columns, R20)". The comment can also name the second edge: a pending bill with an open delivery-blocking exception stops the patch at -05's gate.

---

## N — notes

- **N1. The door hanger's utility (L9) account holds for the app, but rests on an assumption the schema does not enforce (read; predicted).**
  - The account says L9 makes a hanger at the order's premises the order's utility's. Two facts give it:
    - L9 (`l.tenant_id = NEW.tenant_id AND l.customer_id = NEW.customer_id`);
    - `communications_customer_fkey (customer_id, tenant_id)`.
  - Together they make the hanger's utility equal to the location's own `tenant_id`.
  - Getting from there to the **order's** utility takes one more step, and it is not enforced:
    - `service_orders_location_id_fkey` is a plain `(location_id)` key;
    - `service_locations_customer_id_fkey` is a plain `(customer_id)` key;
    - C3c reads only `l.customer_id`.
  - So a location row whose `tenant_id` differs from its customer's is not refused anywhere, and C3c passes when row security hides the location.
  - For tally_app the gap is closed anyway. A hanger of another utility is invisible under row security, so `v_c` is all NULL and the kind conjunct refuses it.
  - Only the owner, or a platform admin, could reach the case where the tenant conjunct alone decides. That would take inconsistent location data, which predates -34.
  - **No change needed.** The account could add "and a location's tenant is its customer's, which the app cannot contradict under row security".
- **N2. The other two accounts are right (read).**
  - **The retry's `x.id = NEW.supersedes_id`.** -26's `b_enforce_collections_decision` fires first and refuses a successor whose `supersedes_id` is not `collections_live_decision(tenant, act, customer, invoice, location, meter)`. That function matches every key exactly, the meter by IS NOT DISTINCT FROM. So `x` and NEW share every coverage key. `x.location_id` is non-null because the notice's location must equal it (`collections_act_check`, the `p_location_id IS DISTINCT FROM d.location_id` test), and N1a requires the notice's location. The disjunct is implied, as the comment now says.
  - **The backfill's first-refusal exemption.**
    - The first leg (half an image pair) cannot hold on any bill: `invoices_pdf_sha256_pair_check` is a CHECK, validated (`convalidated = t`).
    - The second leg (status `sent` with no `sent_at`) cannot hold once a bill has a sending. The projection writes `sent_at` once, a direct statement cannot change it (`enforce_invoice_sending_record`, `NEW.sent_at IS DISTINCT FROM OLD.sent_at` at depth 1), and a bill sending needs an issued bill that is not void [B1].
    - On the patch's own run the exemption is vacuous anyway, because no communications exist yet.
- **N3. The new tests and mutations (executed).** Each mutation was planted by hand at its named check:

  | Mutation | Check | Check's write under the mutation | Control |
  |---|---|---|---|
  | M123 `x.meter_id IS NULL OR` removed | R5-6a | ADMITTED (Q5) | DM2 alone, without N10: ADMITTED (Q6), so N10 is what triggers the retry. N10 alone: ADMITTED. M114 (the other leg) at R5-6a: still 40001 (Q7). M123 at R4-2a: still 40001 (Q8). The two legs are independent and each has its own check. |
  | M124 the kind conjunct removed | N2c2 | ADMITTED (Q1) | — |
  | M127 `v_r.meter_id = v_o.meter_id` replaced by `v_o.meter_id IS NOT NULL` | N2f | ADMITTED (Q2) | — |
  | M125 the day conjunct removed | R5-8a | ADMITTED (Q3) | H6 (yesterday's hanger) alone: ADMITTED, so the refusal is the visit's |
  | M126 the tenant conjunct replaced by `false` | R5-8b | ADMITTED (Q4) | The same write as tally_app is refused [N2b] anyway, since row security hides the read. "As the owner" in the label is needed and correct. |

  - The renamed labels are right. T2a2 and T2a3 sit in the T2a block. R3-5b now says "a future end later, past today", which is what it tests (end today+61 over end today+60). M114's new name gives its direction correctly.
  - No battery label is repeated across all 273 executed PASS lines.
- **N4. The runner's duplicate-label self-test is narrower than its comment (read).**
  - The SQL pattern matches `ok|admits|refuses_at|refuses`. It finds 266 calls (the plan says 267). It misses the 7 `refuses_state` checks (266 + 7 = 273).
  - For the race script, duplicates are printed, not failed. That is inevitable, since each CM label has several `echo` branches. Still, the comment says "(and the race labels)".
  - All 273 labels are unique today.
  - **Fix (optional):** add `refuses_state` to the pattern, and word the comment as "battery labels; race labels counted".

## The brief's five questions

1. **No behaviour changed (read).** The patch diff touches:
   - the header and the r5 paragraph, plus R16 and the new R18–R20;
   - two in-body comments (T2f's in `enforce_notice_template_version`, and the retry's in `enforce_decision_after_notices`);
   - four `COMMENT ON` strings;
   - two pinned md5s, for exactly the two functions whose bodies gained comment lines.

   No executable line changed.
2. **The words.**
   - R16 and AC-66 are right for successors but incomplete for covering decisions (S1).
   - Retirement's claim is now exact in the header, the T2f comment and the version guard's COMMENT ("never later than an end already set … not before its start … empty bracket"; an end may come back toward the last sending's day).
   - R18–R20 are accurate. R19 is my r4 N4 and R20 my r4 N2.
   - The four corrected COMMENTs are current. Two older block comments still carry their round's wording:
     - "a notice it did not see" above `enforce_decision_after_notices`, and the r3 comment in `enforce_communication`;
     - "loaded with its own dates" above `enforce_notice_left_setting_forward`.

     Both are dated history notes, and the catalogue comments readers see are right. That is acceptable.
   - The equivalence comment in the retry is right (N2).
3. **The new tests and mutations** each test what their label says, and each mutation is caught at its named check (N3). The self-test is narrower than its comment (N4).
4. **The equivalence accounts** are right. L9's rests on location data the app cannot make inconsistent under row security (N1, N2).
5. **Nothing else blocks the mirror.** S1 and S2 are text-only and can be fixed at the mirror or in a follow-up comment patch.

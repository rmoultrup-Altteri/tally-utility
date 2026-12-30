# Fable review: v5.4.2-37 r4 (when service may be cut off)

**Verdict: not yet.** Nothing blocking. Six things to fix, all small, none needing a new design; two of them (S2, S3) concern what is fixed for good at the mirror. With those fixed I would call it ready without another full round.

Date 2026-12-30. Reviewer worked alone; `opus-r4.md`, `codex-r4.md`, `codex-r4.log` and `codex-r4-probes/` were not read.

## What was done

- **Hashes (executed).** The brief matches its `.md5` (`ad434ffa…`). All 36 entries in its two tables matched at the start of the review.
- **One thing to know (executed).** At 11:57 CST, while I was finishing, the working tree changed under me, not by my hand: `law/disconnect/disconnect_rules.yaml` (now md5 `bfd4d587…`, no longer the brief's `7342e480…`), `sql/v5.4.2-37-cutoffs.sql` and `tests/v5.4.2-37/battery-37.sql` show as modified. The frozen review copies are untouched. Everything below is about the frozen r4 files and the law files as they stood when they matched (the yaml's sha256 was still the one embedded in the patch, `2911b3ec…`, when I checked the embedding).
- **Clones.** `rv37fable` and `rv37fabler`, made as the brief says (TEMP revoked, patch applied strictly, exit 0). Both dropped at the end, and my copy of the patch removed from the container. No role was changed; `ci.sh` and `mutations-37.py` were not run; `tally` and `ci_*` were not written.
- **Reproduced (executed).** `battery-37-frozen-r4.sql`: 333 PASS, and 333 again with `plan_cache_mode=force_generic_plan`. `disconnect-37-frozen-r4.sh` on `rv37fabler`: 12 legs pass, DR10 among them. `terms-37.py` (live copy, byte-identical to the frozen one): 0 failures. The seed file and both schemas are embedded verbatim in the patch.
- **Probes (executed).** Built on the battery's own fixtures: the frozen battery up to line 1027, then a helper that runs a statement in a subtransaction and prints ADMITTED or REFUSED with SQLSTATE and message, then ROLLBACK. Four planted faults were applied by hand to `rv37fable` (two runs), the battery run, and the functions restored (their md5s again equal the manifest's).
- Two leaked `crystaldba/postgres-mcp` containers were running throughout (about 73 MB each); I left them alone.

---

## Should fix

### S1. The evening allowance for the days between two steps lets two evening sendings pass one or two days too close (executed; new in r4)

r3 compared the UTC day of the earlier step's last sending with the UTC day of the next step's first. That refused an honest pair (first sent in a Texas evening, second at midday). r4 mends it by moving the earlier sending back a day whenever it went out before 10:00 UTC, and leaves the later sending where it is. But a utility's notices usually leave in one nightly batch, at the same hour. Then both sendings are "evening" ones, the real gap is the UTC gap, and r4 adds a day that never passed.

Rule: step n1 waits 3 calendar days before n2 (`pg_temp.pair`, as D2n8 and D2n9 use).

| Probe | n1 sent | n2 sent | Real gap in Texas | r3 | r4 |
|---|---|---|---|---|---|
| A0 (control, = D2n8) | day 0, 18:00 UTC | day 2, 18:00 UTC | 2 days | refused | **refused** [R2k] |
| A1 | day 0, 01:00 UTC | day 2, 01:00 UTC | 2 days | refused | **ADMITTED** |
| A2 | day 0, 09:59 UTC | day 2, 00:05 UTC | 1 day (03:59 on the 15th, 18:05 on the 16th) | refused | **ADMITTED** |

A1 is the ordinary case: a job at 7 p.m. Central every night. Every utility that mails in the evening gets its between-step wait shortened by a day, which r3 did not allow.

The allowance is right only where some time zone puts the first sending on the day before and the second not, which is exactly when the first went out before 10:00 UTC **and at an earlier time of day than the second**. With that one extra condition A1 and A2 are refused again and D2n9 still passes. R3f does not have this problem: the day a notice names is a date, with no hour.

Reproduce (after battery line 1027, as the owner):
```
SELECT pg_temp.try('A1', 'SET LOCAL ROLE tally_app; ' || pg_temp.pair(date_trunc('day', now()) - interval '15 days' + interval '1 hour',
                                                                     date_trunc('day', now()) - interval '13 days' + interval '1 hour'));
```
Also: the R2k message still prints `v_gone` (the unshifted day) beside a comparison made with `v_since`.

### S2. The pledge term says when protection ends, but not for which debt; Kyle ruled two ends (source reading; matters before the format is fixed)

Kyle's ruling on what a pledge protects has two sentences. The amount pledged is protected to the later of the billing period's end and the agency's pay-by date. **A delinquent amount the pledge does not cover can ground a cut-off once the billing period ends.** So there are two ends: one for the pledged amount, one (the billing period) for everything else.

`pledge.protects` holds one value. The r4 plan's table quotes only the first sentence, and nothing in the patch header, the schema, the table comment or the examples says which debt the named end belongs to. A reader of `protects: later_of_billing_period_and_pay_by` will take it that the customer cannot be cut off at all until the later date. A core written to the ruling will cut off for an uncovered amount after the billing period, under a row that seems to say otherwise. That is a term read two ways.

It also limits the comparison with the law. A tariff that protects only the pledged amount, and lets other debt be cut off during the billing period, is looser than the Texas rule; the terms cannot say that, so the comparison cannot see it.

Two ways to settle it, either one before the mirror:
- cheapest: say in the format's own text (the header's R7 lines, and the law file) that the end named is the pledged amount's, and that what the pledge does not cover is protected to the end of the billing period, always;
- fuller: a second term for the uncovered amount (for example `uncovered: billing_period | as_pledged | none`), compared with the law like the first. This is additive later only if the default is fixed now as "billing period".

Smaller points on the same terms, each permanent once mirrored (notes, not conditions):
- `short_pledge: protects` sits beside the key `protects`: `pledge: {protects: billing_period, short_pledge: protects}`. The same word as a key and as a value of its neighbour.
- `pay_by_date` and `later_of_billing_period_and_pay_by`: one says "pay_by_date", the other "pay_by" (the column is `agency_pledges.pay_by`).
- `when_made_up_or_accepted` joins two things. A city that lets a short pledge count only when the customer pays the rest, with no operator's acceptance, has no value except the less protective `no_protection`. Adding a value later is additive.

**The comparison and the ranking are right (executed).** I ran all 81 pairs of (law, tariff) through `disconnect_tariff_compare`. A tariff meets the law exactly when its end is the law's or the later-of, and its short-pledge answer is at or above the law's in the order no_protection, when_made_up_or_accepted, protects. No pair came out wrong.

### S3. The Texas residential law row cites 16 TAC 7.460(b)(2) for something the rule's words do not say, and does not say whose reading it is (source reading; costly after the mirror)

The seeded row now says `protects: later_of_billing_period_and_pay_by, short_pledge: when_made_up_or_accepted`, citation 16 TAC 7.460(b)(2). The rule's words speak of "a billing period in which" the pledge is received and of "sufficient payment"; the pay-by date and the operator's acceptance are Kyle's ruling of 2026-12-02. The row's `source_note` in the frozen files is unchanged from r3: it lists two readings that await Kyle and says nothing of this one, which Kyle has given.

This row binds: an investor-owned utility whose filed tariff repeats the rule word for word (`billing_period`) is refused as looser than the law. Someone defending that refusal later needs the row to say where the stricter reading came from. A law row is seeded once (`rule_row_seed` inserts, finds unchanged, or raises), so the note is far cheaper to correct now than after the mirror.

Fix: one sentence in the `source_note` (and the example file's header comment), naming Kyle's ruling and its date. (The uncommitted edit to the yaml that appeared at 11:57 seems to do this; it is not part of the frozen r4.)

### S4. A bill inside a consolidated one that has no first-issue stamp never keeps a notice alive (executed)

r4's rule for a consolidated bill asks that a bill inside it was "issued by the time the notice went out": `b.first_issued_at <= n.sent_at`. Where `first_issued_at` is NULL the comparison is NULL, the bill does not count, and the cut-off is refused for good, with a message that says the bill "has been paid or voided", which is untrue.

| Probe | The bill inside | Result |
|---|---|---|
| B0 (control, = D2p2) | sent, first issued 100 days ago | ADMITTED |
| B1 | sent, `first_issued_at` NULL | **REFUSED** 23514 [R2l] "has been paid or voided" |

How a bill gets there: not through the application (I tried; a bill born in an issued status is refused, and one issued from draft is stamped by the database). It is the history load: a superuser's insert keeps whatever stamp it is given, including none. The schema already has a convention for this, in `invoice_lineage_first_issued` (-10): "one in an issued status with no sending on record went out no one knows when", read as long ago. r4 reads it as never. A utility brought over with consolidated bills still owed could then never cut off on a notice about one of them, and nothing mends it, since the stamp is write-once.

Fix: `coalesce(b.first_issued_at, '-infinity') <= n.sent_at`, the -10 convention; and a check (the battery's `kid()` always sets the stamp, so the NULL case is never exercised). If the load is instead required to stamp every issued bill, say so in the contracts.

### S5. A refund the utility paid back to an agency, when it comes back, counts as "an agency's payment returned" (executed for the rule's test and the constraints; reachability by source)

The bounced-payment rule looks for a payment of the customer with `payer_class = 'agency'`, status `nsf` or `reversed` with a return code, recorded after the notice. It does not ask that the row is money in. A refund is also a row in `payments` (method `refund`, negative amount), and Kyle's ruling on leftovers sends them back to the agency. `payments_agency_check` exempts refunds, so a refund may carry `payer_class = 'agency'`; no trigger reads `payer_class` (grep of `tu.sql`: only the constraints and the write-once list).

Probe E1: a posted agency payment of 50.00 sixty days ago; its leftover of 12.60 refunded to the agency, the refund `reversed` with return code R03 yesterday; the customer's notice N1 sent before that. The cut-off is **REFUSED** 23514 [R2o] "an agency's payment was returned". Control E0 (no payments): ADMITTED.

Nothing of the customer's bounced: the utility's own transfer to the agency failed. The customer loses nothing by a fresh notice, so this fails the safe way, but it refuses an honest cut-off for a reason that is not true.

Fix: `AND p.payment_method <> 'refund'` (or `p.amount > 0`), and a check.

### S6. Tests: four clauses of the new rules that no behaviour check covers (executed), and one judgment the plan calls a ruling

**Planted by hand, the battery run each time; every behaviour check passed, and only the body-hash invariant (H5) noticed:**

| Fault planted | What it would let through or refuse |
|---|---|
| R2o: `(p.status = 'nsf')` alone, dropping `reversed` with a return code | an agency's ACH payment taken back by the bank (reversed, R01) no longer calls for a fresh notice. M159 tests only the other side (reversed with no code must not count) |
| R2o: `p.customer_id = NEW.customer_id` removed | one customer's bounced agency payment kills every customer's notices in the utility |
| R2o: `n.kind = 'disconnection_notice'` removed | earlier steps (a reminder) would be killed too |
| Close floor: `n.kind = 'disconnection_notice'` removed | any message tied to a notice decision would hold a rule open |

Runs: the first fault alone, then the other three together. Each wants one check and one planted fault.

**The judgment.** The plan says no finding is Ryan's to decide because each follows a ruling. One part does not: an agency's returned payment that was restricted to a *different* bill than the notice's does not call for a fresh notice (D2p16 pins this). Kyle's ruling has no such limit: "when an agency's payment bounces … the customer gets a fresh termination notice … the old notice's date is spent". A pledge keeps the customer, not one bill, from being cut off, so while it stood the date on every notice of theirs was spent. The narrower rule may well be right (a notice is bound to its bill, limit L9), but it is the author's reading, in the direction that protects less. Either drop the restriction test (any returned agency payment of the customer; simpler, and three planted faults go with it), or list it among the limits and put it to Kyle. This is a question of law, so I would ask rather than settle it by rule.

---

## Notes

- **N1. The answers to r3 hold (executed).** Each row of the plan's table is in the code and has a check that passes: the evening's notice by each day's own rule (D2o11 to D2o16); each service's steps in their own order (D2t4); a consolidated bill's notice standing on a bill for that service, there, issued before it and still owed (D2p5 to D2p12, D2p20); what a notice would stop (N4g to N4j); the close floor counting notices sent (Q1b). The reasons under "Left as they are" are sound; I have nothing against L10 to L12.
- **N2. The acceptance table (executed).** Admitted as the session's user; `created_by` and `created_at` are stamped whatever the application supplies (H3: another user's id and a time 30 days ago were both overwritten). Refused: no session user, `tally_core`, a second acceptance, update or delete as the application (42501) and as the owner (append-only), another utility's pledge, an ended pledge, a day before it came or after it is keyed. Accepted then withdrawn: admitted, as it should be. DR10 shows the lock shared with a pledge's events. The key, columns, fences and tenancy are right. Two things it cannot say, both additive later: an acceptance made in error cannot be withdrawn (the remedy is to mark the pledge recorded in error and enter it again); and it does not record what was owed that day, so "short by how much" is not on the row. Its recorder column is `created_by` where `agency_pledges` and its events use `recorded_by`; a name fixed at the mirror.
- **N3. A draft inside a consolidated bill (executed).** A consolidated bill with one issued bill here for a fee alone and a gas bill still in draft: `disconnect_services` gives {gas,water}, so the notice is decided; the cut-off is then refused [R2l] (G2), and stays refused after the gas bill is issued (G3), because the fee-only bill counts only where no bill there charges the service, and that test counts drafts while `disconnect_services` does not. Protective, and a parent that has gone out rarely holds a draft, but the two functions disagree about what a draft is. Counting only issued or voided bills in the fee-only clause would align them. The message again says "paid or voided".
- **N4. Gas paid, a fee still owed, inside one consolidated bill (executed, G4):** refused [R2l]. Consistent with the rule as written.
- **N5. The close floor (executed).** For the city's rule in the battery the floor is the last notice's day; closing at any later day is admitted, so it does not hold open a rule that should close. A notice sent in a UTC early morning on the first day after a row's end may be measured by that row (the evening allowance) without being in its floor; this is inside L10's "a day with no rule can be given one later".
- **N6. The bounced-payment rule's time and statuses (source, with the status guard read in full).** `nsf` and `reversed` are terminal, and `status_recorded_at` is stamped by the database for every role but a superuser's history load, so the application cannot move a return to before a notice. A payment restricted to a line is covered through its bill. A notice about a bill inside a consolidated one, with the payment restricted to the parent, is not matched (predicted; the reverse, D2p15, is). A return being recorded while a cut-off is decided is not serialised; the next decision sees it, as with the other races the header leaves to the core.
- **N7. Only `tally_app` writes decisions (executed),** and it can read `payments`, so the new read inside the decision's trigger does not fail for want of a grant. `tally_core` has SELECT only.
- **N8. Roles, isolation, statement shapes.** I found no way around R2o, R7c or R7d by role (app, core, owner), by naming columns the stamps own, or by order of statements. The acceptance requires READ COMMITTED like a pledge's events (by source; not run under REPEATABLE READ).

---

## The brief's six questions

1. **Is every r3 finding answered?** Yes, each one (N1). None half-done.
2. **Did r4 break or loosen anything, or refuse an honest act?** Loosened: the days between steps for two evening sendings (S1). Refuses an honest act: a consolidated bill whose bills inside have no first-issue stamp (S4); a returned refund to an agency (S5); a draft beside a fee-only bill (N3).
3. **A path around a new rule?** None found (N8).
4. **Do the pledge terms and the bounced-payment rule say what Kyle ruled?** The comparison and the ranking do. The term does not carry the ruling's second end, for what the pledge does not cover (S2). The law row does not say the reading is Kyle's (S3). The bounced-payment rule is narrower than the ruling for a payment restricted to another bill (S6).
5. **The tests.** Four clauses with no behaviour check (S6); the NULL stamp never exercised (S4). The new checks I traced by reading the code against r3's (D2o14, D2o15, D2n9, D2p7; predicted, not run against r3) fail without their fix for the reason their label gives; I did not re-run the author's planted faults.
6. **Costly after the mirror.** The pledge terms' meaning and names (S2); the law row's source note (S3); the acceptance table's column name and its lack of a way back (N2).

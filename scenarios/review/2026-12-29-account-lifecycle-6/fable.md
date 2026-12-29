# Review (Fable): account's life SCN-0226 – 0230, round 34 (2026-12-29)

Reviewed: `scenarios/account-lifecycle.md` lines 444 – 520 (the five scenarios), findings items 20 – 23 (lines 546 – 549), the "Not yet written" line (551); `scenarios/cast.md` rows BB-57 – BB-62, PF-25, and the settings rows at lines 30, 73, 74. Commit 4fff580. Checked against `sql/tu.sql` (last definitions), `deposits.md` SCN-0007/0009/0044, `cash.md` SCN-0084/0088, `disputes.md` SCN-0178, `gas-cost-zones-and-reads.md` SCN-0140, and SCN-0182, 0185, 0186, 0190, 0214 – 0216, 0218, 0220, 0225.

**Verdict: not ready.** Three blocking findings, nine should-fix, nits. The arithmetic is clean (every figure recomputed and right); one weekday is wrong. The problems are one false "Today" claim, two money questions settled by rule that the file's own earlier scenarios hold open or that conflict with a rule the file uses elsewhere, and one term ("recorded paid") used in two incompatible senses.

---

## What was verified and holds

**Built claims, against `sql/tu.sql`:**
- A deposit's refund is two events, started and paid: `refund_initiated` → status `refund_pending`, `refunded` → `refunded` (`project_deposit_status`, last definition tu.sql:36573 – 36594).
- While a refund is pending the deposit takes no application, with the quoted words "a refund is pending — the remainder is committed to the customer" (last `enforce_deposit_event`, tu.sql:36415 – 36417); it receives nothing more (36406 – 36408); no partial return (36496 – 36498); a second start is refused (36505 – 36507).
- No event withdraws a pending refund: the event vocabulary is posted, instalment received, applied, interest accrued, interest credited, principal returned, refund started, refunded, released (tu.sql:36250 – 36252). Nothing after refunded or released (36340 – 36342).
- The account status guard is still -06's: a reason on every change; closed reopens only to active; no close while a deposit is held, partly applied, applied or awaiting its refund; everything else free (tu.sql:17783 – 17826; no later redefinition). So final billed → active and closed → active are accepted, closed → final billed is refused, and a pending refund blocks the close: all as SCN-0226, 0228, 0229 say.
- A dispute names its bill and/or its reading, the day received and the channel (tu.sql:53930 – 53958).
- The deposits' return reasons: "account closed" accepts a state change to closed, final billed or inactive (tu.sql:31557); the evidence check reads the change by its UTC date (36144 – 36149).
- The tenant account's "landlord responsible" mark exists (tu.sql:2493 – 2494).
- Money is applied only to a line of an issued, unvoided bill, and a voided bill keeps its applications until the core undoes them (tu.sql:45889, 44616).

**Figures (all right):**
- SCN-0226: final bill $46.15 (10.74 + 11.84 + 21.40 + 1.60 = 45.58; city 0.4558 → 0.46; district 0.11395 → 0.11); regular bill $57.94 (12.80 + 15.10 + 27.29 + 2.04 = 57.23; 0.57; 0.14); 150.00 − 46.15 = 103.85; 57.94 − 46.15 = 11.79.
- SCN-0228: 100.00 − 31.40 = 68.60; 68.60 − 64.30 = 4.30; 25.00 − 4.30 = 20.70; 20.70 + 7.00 = 27.70; 64.30 + 25 + 7 + 20 = 116.30; 10% × 64.30 = 6.43; 122.73; (c) 20.70 + 7.00 + 20.00 = 47.70. Jul 1 + 30 days = Sat Jul 31.
- SCN-0229: original $115.75 (8.67 + 18.65 + 33.71 + 3.91 = 64.94; 0.65; 0.16; + 50.00); rebill on 5.3 Mcf: 15.6880 → 15.69; 28.3550 → 28.36 (half-up); 3.2860 → 3.29; base 56.01; city 0.5601 → 0.56; district 0.1400 → 0.14; + 50.00 = $106.71; 115.75 − 106.71 = 9.04; 250.00 − 115.75 = 134.25. The rebill is issued in February, so February's gas cost figure ($0.62) is the right one.
- SCN-0230: the four spells fall on five bills (Mar 16, Apr 16, Jul 16, Oct 16, Dec 16), as (a) says.

**Dates:** every weekday checked. Bluebonnet's due dates: Jun 11 + 15 = Sat Jun 26 → Mon Jun 28; Feb 6 + 15 = Sun Feb 21 → Mon Feb 22; Jul 16 + 15 = Sat Jul 31 → Mon Aug 2; Jun 16 + 15 = Thu Jul 1; Dec 16 + 15 = Fri Dec 31. All right, with one exception (S1).

**Cross-file:** the README's next free ID (0231) and range are right; the cast rows match the scenarios; SCN-0229's lines match SCN-0182 (a); SCN-0228 (b)'s totals match SCN-0225; the 16 TAC §7.45(5)(F)(i) quotations match the law text (`application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt:418 – 424`).

---

## Blocking

### B1. SCN-0230 (c)'s "Today" claim is false at Bluebonnet: a city's deposit can carry no "return fell due" record at all, so the move to inactive opens nothing there

`account-lifecycle.md:519`: "**Today** it is accepted, and the deposits' evidence accepts the move as an account closing (item 5), so a return could be recorded on Mar 22 that the tariff does not allow." Also the Status line's "Built" list (`:509`).

What the schema does:
- A "return fell due" record must cite the deposit's law row, and is refused unless that row's document has a return rule for the deposit's instrument: "law row %s has no return rule for a %s deposit — nothing makes its return mandatory" (tu.sql:35964 – 35971).
- For a city-owned Texas system the law row is a delegation with no return rules: `{"governs": "delegated_to_utility", "citation": "Tex. Util. Code 101.003(7)", "note": …}` (tu.sql:34558 – 34566). A deposit at a city always cites that row (table comment, tu.sql:35795: "rule_id: always — a city's delegation row for a city").
- The utility's own tariff document has no return section at all (`law/deposit/deposit_tariff.v1.schema.json`: zero occurrences of "return"; example `deposit_tariff.city_homeowner.yaml`).
- The evidence check that accepts inactive (tu.sql:36144 – 36149) is reached only through such a record.

So at Bluebonnet (and Pecan Flat) the evidence path that item 5 describes does not exist. Item 5 was found at Gulf Plains (SCN-0184 (b)), where the Texas row has an "account closed" return rule (tu.sql:34525 – 34526); it does not carry over to a city. What is true today at Bluebonnet is different and arguably worse: the refund events themselves need no "fell due" record and no reason (`return_due_id` is optional, tu.sql:36267 – 36268), so a refund of BB-62's $300 can be recorded on any day, in any account status, with nothing checked; and conversely the due record that `deposits.md` SCN-0007 expects ("the core records that the return fell due … citing Bluebonnet's tariff record", `deposits.md:22`) cannot be written for any city deposit. That second point also touches SCN-0230 (a): the twelve-month return it tests cannot be recorded as "fell due" today.

Fix: rewrite (c)'s "Today" (the status move is accepted; no due record can be written for a city deposit either way; a refund can be recorded with no evidence), drop "a move to inactive accepted as a close, item 5" from this scenario's Built list or scope it to where the Texas rule binds, and add to the findings that a city's deposit has no way to record why its return fell due (the tariff document has no return terms). If that last gap is already on the money stream's list, cite it.

### B2. SCN-0226 settles by rule that the refund stands and that no new deposit is asked; the file's own SCN-0190 holds the second point open with Kyle, and the first conflicts with Bluebonnet's tariff

`account-lifecycle.md:451` ("*Rule (settled by rule, 2026-12-29)*"), `:458` ("From Jun 17 BB-57 holds no deposit, and none is asked of it"), `:459`.

- **"No new deposit is asked … (SCN-0190)".** SCN-0190 does not settle that. Its Open (Kyle) question (2) is exactly this: "If it is refunded, may a deposit be asked again at the turn-on, of a customer who held the premise throughout? … Bluebonnet's tariff states deposits for new service only" (`:216`), with the scenario's status "Open (Kyle, batch 10): the deposit at both utilities" (`:201`). SCN-0226 cites an open question as its authority for a settled rule. It is the same question (a continuing customer whose deposit went back for a reason that did not last), and it decides whether the utility holds $150 of security or none.
- **The refund itself.** Bluebonnet's tariff has two refund routes only (twelve good months, or at disconnection: `cast.md:71`, Kyle 11-03 answer 13). Once the move-out is cancelled, the scenario's own rule says "the seller's holding never ended"; the final bill is voided because it "states an ending that did not happen" (SCN-0214, `:259`). The refund rests on the same ending, and with it gone neither tariff route is met (deposit posted Sep 15, 2026: nine months). The scenario lets it stand by citing SCN-0225 ("a deposit settled on the facts of its day stays settled"), but in SCN-0225 the facts of the day were true (the customer did leave); here they were not. In (a) the refund has not even been paid when the cancellation is known. Letting a refund stand that the tariff gives no route for is a conflict between the tariff and the invented setting: by the standing rule (money, law or rule conflicts go to Kyle as Open, with a provisional customer-protective outcome) this is Open, not settled.
- The §7.45 sentence quoted in support ("no additional deposit may be demanded unless permitted by these rules", `:451`) is about a transfer between premises (law text lines 421 – 424), not about a customer whose deposit was refunded while its service went on. It should not be offered as "the same point".

The outcome written (refund goes out, no new deposit) is the customer-protective one and can stay as the provisional outcome. Fix: mark both points **Open (Kyle)** (they fit beside SCN-0190's question (2)), keep the figures as provisional, and state the other reading's figures: in (a), the pending refund withdrawn and $103.85 held again (which needs finding 20's missing event), or $150 asked again on a later bill.

### B3. "Recorded paid" means two different things inside this section, and the difference decides when an account can close and whether finding 9 exists

- SCN-0226 (a): the refund is "recorded paid when it clears, Thu Jun 17" (`:455`). SCN-0228: "recorded paid when it is cashed, Wed Jun 16" (`:483`). Here "paid" is the bank's act, and "started" is the check being written.
- SCN-0229: "$134.25 is refunded to the forwarding address, recorded paid Mon Feb 8", two days after a Saturday final bill (`:497`). SCN-0230 (b): "refunded by check, recorded paid Fri Dec 3", two days after Dec 1 (`:518`). SCN-0225: paid two days after the move-out (`:435`). These read as the day the check went out.
- SCN-0186 and finding 9 need the second sense: "If the check comes back undelivered, nothing can record it today: a deposit's refund is final once recorded as paid" (`:144`, `:535`). If paid means cleared, an undelivered check never reaches paid, and the gap is a different one (a refund stuck pending for ever, which also cannot be withdrawn: finding 20).
- The common section says only that "a refund counts once it is recorded as **paid**, not merely started" (`:10`), and the built guard blocks the close while a refund is pending (tu.sql:17807). Under the first sense, a customer who never cashes the check keeps the account final billed indefinitely (`cash.md` SCN-0088's uncashed refund check), and the whole window in which SCN-0228 (b) and (c) can happen is as long as the customer takes to visit the bank. Under the second sense the window is the few days before the Friday mailing.

A test cannot be written for SCN-0226 (a), 0228 (b)/(c) or the close without knowing which act records each event. Fix: define once, in the common section, what act starts a refund and what act records it paid (and say so if it differs by payment method: a bank transfer in SCN-0226 (b) has no window), then make the five scenarios and SCN-0186 agree. If the definition is itself the utility's choice, say so and give the cast's two.

---

## Should-fix

### S1. Wrong weekday: Sep 15, 2026 is a Tuesday
`account-lifecycle.md:453` (SCN-0226 Given): "a $150 deposit posted **Wed** Sep 15, 2026". SCN-0229 (`:497`) has the same date right ("Tue Sep 15, 2026").

### S2. SCN-0228: "whether a refund once started may be stopped" is set as a utility setting without reconciling it with Kyle's answer that a credit is never refundable while the customer owes
`:481`, `:489`, `cast.md:30, 73`. The file's own SCN-0220 and 0223 rest on "a customer's credits are one balance, never refundable while the customer owes (Kyle 10-30, answer 1; `deposits.md` SCN-0009: the refund draws on the net position)" (`:356`, `:403`). In (b), on Jun 14 PF-25 owes $116.30 and the $68.60 has not been paid (it is recorded paid Jun 16); the setting "goes out" completes a refund to a customer who owes more than the refund. Either that is consistent with Kyle's answer (the refund was made on Jun 11, when nothing was owed, and cashing is not the utility's act: then say so in the Rule), or it is a rule conflict, which the standing rule sends to Kyle as Open with the customer-protective provisional outcome (the refund goes out). As written it is neither argued nor asked. The same applies to SCN-0226 (a), where the refund is paid Jun 17 with $11.79 owed from Jun 16.

### S3. SCN-0230: "a month with no bill counts like a month billed and paid on time" is not what SCN-0190 settled, and "the deposit stays at the end of a spell" is settled in the opposite direction from SCN-0190's open question
`:510`, `:517`.
- SCN-0190's settled sentence is about months in which the customer charge is billed and paid every month while the gas is off ("the months off count toward the twelve-month refund route like any month billed and paid on time", `:216`; the bills are $14.75 each, `:210`). BB-62's empty months have no bill and no service at all: about 47 days of service in twelve months, five bills. Counting those twelve months as "12 months" of good payment decides when $300 goes back; the tariff's words are "after 12 months with no returned checks …" and do not speak to a customer with no service. That is a reading of the tariff on a money point: Open for Kyle, with the written outcome (returned at twelve months) as the provisional, customer-protective one.
- "The end of a spell … is no disconnection … so the deposit stays (*settled by rule*)". In SCN-0190 the mirror question (a turn-off that does not end the holding: is it a "disconnection" that returns the deposit?) is Open with Kyle, with the provisional outcome that the deposit is **returned** by the tariff's word. Here a holding that does end, at an account that goes on, is settled as **not** a disconnection, with the deposit **kept**. Both turn on what Bluebonnet's "at disconnection" covers; one cannot be Kyle's and the other settled, and the provisional directions differ. SCN-0192 (one premise of two given up) and SCN-0184 are the nearer precedents; cite whichever actually decides it, or add it to SCN-0190's question.

### S4. SCN-0227: the invented setting decides a dispute over who may live in a house by the owner's word, and leaves an applicant with a signed lease without gas; the law question is not asked
`:466`, `:474`, `cast.md:74`. In (b) BB-59 holds a lease signed by the owner, has paid $250, and asked for gas from Jun 22; the utility withholds service from Jun 22 and then refuses BB-59 because the owner "writes that it cancelled BB-59's lease". The scenario says "the platform does not decide who may live in a house", but the setting makes the utility decide it, on one party's say-so. Whether a city may refuse or delay service to an applicant who has shown a right to the house, on the landlord's word, is a law question (a landlord's power over a tenant's utilities is regulated; a lease is not cancelled by a letter to the gas office), not only the utility's policy. It should be noted as Open (law: Kyle or counsel) with a provisional outcome, and the provisional outcome should be argued as the customer-protective one: here both applicants go without gas for three days and the one refused is the one with the earlier lease and the earlier application. At minimum say why "neither is set up" protects a customer better than "the first to show a right is served until the owner or a court says otherwise".

### S5. SCN-0227 (c): the proposed behaviour contradicts the setting, and a "supervisor" appears whom the setting does not name
`:475`: "the second holding is refused as an overlap (R-10), and the application waits for the supervisor under the setting." (i) Under the setting, with both showing a lease, **neither** is set up; refusing only the second lets whichever was keyed first stand. The overlap refusal is the database's backstop, not the rule; the core should refuse both move-ins until the utility has accepted one. (c) also does not say whether it runs on (a)'s facts or (b)'s. (ii) The cast row (`cast.md:74`) and the Rule name only the owner's written word; (c) and the Gap bullet (`:476`: "a supervisor's choice between two applicants") introduce a supervisor who chooses. Pick one.

### S6. SCN-0226 (c) and finding 21 disagree with each other and with the schema about the "reason" for returning a never-served applicant's deposit
- `:461`: "Whether the deposits' built list of reasons for a return has one that fits … is for the money stream." Finding 21 (`:547`): the deposit "has no fitting reason to return in the deposits' built list." One is a question, the other an answer.
- The built facts: (i) at a city no "fell due" record can be written at all (B1), so no reason is asked for; the refund events are accepted without one. (ii) Where the Texas rule binds, its return rules name only "clean bill history" and "account closed" (tu.sql:34521 – 34526); "account closed" needs a state change to closed, final billed or inactive dated on or before the due date, but the account cannot close while the deposit is held (tu.sql:17807): for an applicant never served, the only citable moves are to final billed (there is no final bill) or inactive (not used). That circle is the real finding and is not stated. (iii) The vocabulary does have "customer demand" (tu.sql:31559), which the Texas document does not name.
- Finding 21's first clause, "A holding recorded ahead of its start cannot be withdrawn", describes a record that is not built; today's fact is the one (c) states (the premise is re-pointed and pointing it back leaves no trace).

### S7. SCN-0228 (a): the bill that carries the returned-check charges is not named, and "no bill is unpaid" is not the reason there is no penalty
`:488`. The $25.00 and $7.00 post on Jun 9, after the final bill (Jun 8). By SCN-0182's rule a charge after the final bill goes on a bill of its own (`:66`), and money is applied only to a line of an issued bill (tu.sql:45889), so the deposit's $4.30 has nowhere to land until that bill exists; Pecan Flat's collections day is "30 days after the final bill's due date, or after the due date of the bill carrying the amount if that is later" (`cast.md:26`). Jul 31 holds if that bill is issued by Jun 20 (due Jul 1), but the scenario should say which bill, when issued and when due, in (a), (b) and (c). And on Jul 2 that bill **is** unpaid ($27.70): the reason no penalty posts is only that the fees are provisionally left out of the base, so "no bill is unpaid" should go. (a) should also say that the $4.30 paid toward a charge not yet billed or due depends on the pending question to Kyle about a deposit paying amounts owed but not yet due (K-27).

### S8. Gaps: cases a test needs that are missing
- **SCN-0226, the sale falls through after the deposit paid the final bill and before the refund is started.** The deposit is partly applied, $103.85 held. No event reverses an application, and a top-up is refused once the principal was received in full (tu.sql:36409 – 36414), so the deposit cannot be brought back to $150 except by posting a new deposit. Is BB-57 asked for $46.15? This is the one case of the three where the deposit question cannot be answered by "it already went".
- **SCN-0230 (b) avoids the case its Rule states.** The Rule says that at the agreement's end "the deposit pays what is owed and the rest is refunded"; (b) removes the Nov 20 – 30 spell so that nothing is owed and nothing is unbilled. The real case is the Given's own: notice ending the agreement from Dec 1 with the Nov 20 – 30 days not billed until Dec 16. Is that house's bill issued early as a final bill, does the refund wait for Dec 16, and what does the deposit pay? Also an agreement ending while the landlord is holding a house.
- **SCN-0229, a correction upward.** The re-read finds the final reading keyed too low: the customer owes more after the deposit was refunded and the account closed (a post-closure bill, SCN-0182 (c); the refund is not asked back, SCN-0225). It is the mirror of (a) and the more awkward one.
- **SCN-0227, the second applicant after the first holding has begun** (BB-59 served from Jun 22; BB-60 and the owner's letter arrive Jun 24): is a holding that has begun ended on the owner's word? And the owner who never answers: how long both wait, and when each deposit goes back.
- **SCN-0228, the check returned on the day the refund is started** (order within Fri Jun 11), and (c) when the stop comes too late (the check already cashed): which falls back to (b).

### S9. SCN-0227 and SCN-0226 (c) give no dates for the refusal and the refunds
`:473 – 474`, `:460`. BB-60's refusal in (a) has no day (the owner's word on Jun 22? when BB-60 fails to show a lease by some day?), and the setting gives an applicant no time limit to show its right. None of the three full refunds ($250, $250, $150) has a started or paid date, so "its account closes from active when that refund is recorded paid" cannot be asserted on a controlled clock. In (b), BB-60's holding starting "Fri Jun 25, the day after the owner's word" is a rule of its own (why not the day of the word, or the next workday?) and is not marked invented or tied to the setting.

---

## Nits

- **N1.** SCN-0229 Rule (`:495`): "a re-read that finds the city's reading wrong costs nothing (SCN-0140)". SCN-0140 is Pecan Flat's tariff. Bluebonnet's tariff has no re-read fee at all (`service-orders.md:35`), which is why (b) is also free; cite that instead.
- **N2.** SCN-0229 (c) (`:499`): a dispute raised "before the final bill" has no bill to name; it is a dispute of the move-out reading (the dispute record needs a bill or a reading, tu.sql:53953). Say so, and say whether the reading is marked disputed when the final bill is issued from it.
- **N3.** SCN-0229 (a) does not name how the dispute ends ("adjusted", as SCN-0218 (c)), nor the rebill's issue and due dates; the account "closes when that refund is recorded paid" with no date.
- **N4.** SCN-0228 (a): the $0.00 refund is "recorded on Fri Jun 11" though the deposit is used up on Jun 9; SCN-0215 records its zero refund the day the deposit is used up. A zero refund has no check to wait for Friday's mailing.
- **N5.** SCN-0228 (c) stops at the debt ($47.70) and does not carry it to Jul 2 and Jul 31 as (a) and (b) do.
- **N6.** SCN-0230 (b) (`:518`): "The three houses are **vacant** from Dec 1 between tenants" reads as if all three empty on Dec 1; they are held by their tenants, and vacant only between tenants.
- **N7.** SCN-0230 (b): "active → final billed … citing that bill" calls the Oct 16 bill a final bill after the fact; the status table defines final billed as "its last premise's final bill has been issued". Say that each spell's end is that house's final bill (as SCN-0184, 0192), if that is the intent.
- **N8.** Section intro (`:446`) and finding 20: "it can only be recorded paid". Interest can still be accrued and credited while a refund is pending (only receipts, applications and partial returns are refused). Harmless at the two cities (no interest); wrong as a general statement for Gulf Plains.
- **N9.** SCN-0226 (c): "as (a)" puts the cancellation on Jun 14, after BB-58's move-in was keyed; say when the move-in was keyed (Jun 9 with the application, or Jun 11), since the "Today" sentence depends on it.
- **N10.** SCN-0230's $0.98 penalty is plausible as a given (10% of about $9.70 plus the two taxes) but cannot be checked without the Jul 16 bill's amount; give the bill's pre-tax amount beside it, as SCN-0218 does.

---

## On the brief's question 4, scenario by scenario

| Scenario | What is settled by rule or by setting | Really bookkeeping or the utility's policy? |
|---|---|---|
| 0226 | the final bill voided, the payment moved, the buyer's holding withdrawn | Bookkeeping. Yes. |
| 0226 | the refund stands; no new deposit is asked | **No**: money, in conflict with the tariff's two routes, and the same question SCN-0190 holds open (B2). |
| 0226 (c) | a never-served applicant's deposit returned in full | The outcome is right and customer-protective; no tariff route names it. Acceptable as settled, since the scenario says plainly what it rests on. |
| 0227 | no overlap; time received decides nothing | Bookkeeping. Yes. |
| 0227 | whom the utility accepts, on the owner's word | A utility's policy in form, but it touches law (S4). |
| 0228 | the deposit pays what comes to be owed until its refund is started | Consistent with Kyle 10-30 answer 1. Yes. |
| 0228 | whether a started refund may be stopped | The utility's policy only if it does not conflict with Kyle's answer; not argued (S2). |
| 0229 | closed → final billed on a dispute; the credit refunded outside the deposit; void and rebill | Bookkeeping, and consistent with SCN-0218, 0140, 0088. Yes. |
| 0230 | the account stays active between spells | Bookkeeping. Yes. |
| 0230 | the deposit stays at a spell's end; empty months count toward the twelve | **No**: readings of the tariff on where $300 sits (S3). |
| 0230 | the agreement's end is a disconnection | Marked as this stream's reading; consistent with SCN-0009. Fine as marked. |

Provisional outcomes are customer-protective everywhere a provisional outcome is given, except SCN-0227 (b), where it is not shown to be (S4).

**Verdict: not ready** (B1 – B3; S1 – S9 before the next round).

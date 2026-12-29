# Review (Fable): account's life SCN-0226 – 0230, round 35 (2026-12-29)

Reviewed: the author's fixes in commit d3d0cff, in `scenarios/account-lifecycle.md` (the common section's refund sentence at line 9, the status table's closed → final billed entry at line 17, the section at lines 444 – 527, findings 20 – 24 at lines 553 – 557, "Not yet written" at line 559) and `scenarios/cast.md` (lines 27 – 30, 69 – 72, 259). Checked against the three round-34 reports, `sql/tu.sql` (last definitions; unchanged since round 34), SCN-0182, 0185, 0186, 0190, 0192, 0214, 0215, 0225, `cash.md` SCN-0083/0084/0088 and `service-orders.md`.

**Verdict: ready**, on one condition: should-fix 1 below (a contradiction the edit introduced in SCN-0230 about when a landlord's spell is billed) is closed by the one-sentence route, which changes no figure. If it is closed by re-dating the bills instead, the new dates need a check. Every round-34 blocking finding of all three reviewers is fixed; every new or changed figure and weekday is right.

---

## 1. Round-34 findings: fixed, partial or missing

### Blocking

| Finding (reviewer) | State | Evidence |
|---|---|---|
| "Recorded paid" meant cashed in two scenarios and issued everywhere else (Fable B3, Opus 1) | **Fixed** | Settled once: a refund is started when approved for payment and paid the day its check is issued or its transfer sent (`:9`, `:447`). SCN-0226 (a) now has the check issued Tue Jun 15 (`:456`, `:459`); SCN-0228 has the refund started Thu Jun 10 and the check issued Mon Jun 14 (`:486`), so (b)'s window is the days before issue, as Opus suggested. No "cashed" or "clears" date remains (grep: only the two defining sentences). SCN-0186 and finding 9 (`:144`, `:542`) now agree with it unchanged. |
| SCN-0230 (c)'s "Today" was false at a city: no "return fell due" record can be written there (Fable B1, Opus 5) | **Fixed** | Preamble (`:446`), SCN-0230's Built line (`:515`), (a) and (c) (`:523`, `:525`) and new finding 24 (`:557`) all state it as the schema has it: the record is refused without a return rule (tu.sql:35966 – 35971), and the refund events need no such record (tu.sql:36267 – 36268). Finding 24 also scopes finding 5's inactive path to where the Texas rule binds. |
| SCN-0226 settled by rule that the refund stands and no deposit is asked again (Fable B2, Opus 4) | **Fixed** | Both are now provisional under an Open (Kyle) question that states the other reading with its figures ($103.85 held again, or $150.00 asked again; in (c) $46.15 asked) and ties it to SCN-0190's question (2) (`:452`, `:463`). The §7.45 sentence is now cited "by analogy only", and a different sentence (service not connected) replaces the transfer one. |
| Whether a started refund may be stopped was a utility setting (Opus 2, Codex 1; Fable S2) | **Fixed** | Open (Kyle) with the provisional "goes out" (`:484`, `:495`); the question names the two rules that meet (a credit is not refundable while the customer owes; a refund is never held back) and §7.45's "unpaid bills for service furnished". The two cast rows are removed (`cast.md` diff); finding 20 no longer records it as decided (`:553`). (c) is kept as the case Kyle's other answer would produce. |
| SCN-0230 settled that a spell's end is no disconnection (Codex 2; Fable S3) | **Fixed** | Provisional, with Open (Kyle) (1) giving the other reading with dates (refund on Mar 19, $300 asked again Jul 1) and (2) the twelve-month count (`:516`, `:526`). |
| The unserved applicant's full refund settled a tariff gap without Kyle (Codex 3) | **Fixed** | Open (Kyle) (2) at `:463`, carried to SCN-0227's Rule (`:468`). |

### Should-fix

| Finding (reviewer) | State | Evidence |
|---|---|---|
| Sep 15, 2026 called a Wednesday (Fable S1, Opus 3, Codex 9) | **Fixed** | "Tue Sep 15, 2026" (`:454`). |
| SCN-0227's setting let the owner's word decide and left a lease-holder without gas (Fable S4) | **Fixed** | Provisional rule: the first to show a right is served from the day it asked; a holding begun never ends on the owner's or the other applicant's word; the law question is Open for Kyle or counsel, and (b) says why the other reading protects no one (`:468`, `:476`, `:478`; `cast.md:72`). |
| SCN-0227 (c) refused only the second move-in; a "supervisor" appeared (Fable S5, Codex 4, Opus 17) | **Fixed** | "A holding starts only for an application the utility has accepted (the core's)", with the overlap refusal as the database's backstop (`:477`); the supervisor is gone (`:479`, `:555`). |
| SCN-0226's never-served deposit: the scenario and finding 21 disagreed about a "reason" (Fable S6, Opus 5, Opus 12) | **Fixed for the city; one clause declined, acceptably** | (d) and finding 24 say a city deposit can record no reason; finding 21 is now only about withdrawing a holding "when its start day has come but it never took effect" (`:462`, `:554`). The circle at a utility the Texas rule binds (the "account closed" reason needs a status move the held deposit blocks) is not stated; the scenario is Bluebonnet's, so that is out of its scope. |
| SCN-0228 (a): the fee bill not named; "no bill is unpaid"; the not-yet-due question (Fable S7, Opus 6, Opus 7) | **Fixed** | Fees go on a bill issued the day they post, due the 1st (`:484`); (a), (b), (c) each name it (Jun 9 or Jun 11, due Thu Jul 1); "that bill is unpaid, but no penalty posts: its lines are fees" (`:492`); the $4.30 is marked provisional on the question with Kyle about amounts owed but not yet due, in plain words. |
| "Pecan Flat mails refund checks on Fridays" contradicted SCN-0225 (Opus 8) | **Fixed** | Replaced by an issue date "invented for this case" (`:486`). |
| Gaps (Fable S8, Opus 11, Opus's two extra) | **Fixed, one small one left** | New SCN-0226 (c) (deposit partly applied, no refund started), SCN-0229 (d) (re-read finds the reading too low), SCN-0230 (b) (agreement ends while a house is held), SCN-0227 (b) (owner's letter after the holding began), SCN-0228 (c)'s last sentence (check back on Jun 11 with no refund started). Left out: a check returned on the very day the refund is started (order within one day). Nit 6. |
| SCN-0227 and SCN-0226's refusals and refunds had no dates; the unexplained day after the owner's word (Fable S9, Codex 5, Opus 16, Opus 18) | **Fixed** | BB-60 refused Jun 21, refunded to its card Jun 22 (`:475`); BB-58 refunded Jun 15 (`:462`); the Jun 25 start is gone. |
| SCN-0230 (b): final billed with no final bill (Opus 9, Fable N7) | **Fixed in (b)**, but the sentence added for it creates should-fix 1 below | (b) now has a final bill of its own, issued Dec 1 (`:524`). |
| Status table lacked the dispute entry (Opus 10, Codex 7) | **Fixed** | "a dispute of its final bill received, SCN-0229" (`:17`). |
| SCN-0229 (c): a dispute before the bill exists (Codex 6, Fable N2, Opus 15) | **Fixed** (see nit 1) | The Feb 5 dispute names the reading; a bill dispute is recorded Feb 6; both resolved together; the account stays final billed (`:509`). Matches the guard: a bill, a reading or both (tu.sql:54226); not received before the bill's date (tu.sql:54250). |
| SCN-0229 imported Pecan Flat's re-read rule (Codex 8, Fable N1, Opus 13) | **Fixed** | "Bluebonnet's tariff names no re-read fee (`service-orders.md`), so the re-read costs nothing either way" (`:500`; `service-orders.md:35`, `:94`). |

### Nits

All of mine (N1 – N10) and Opus's (12 – 22) are fixed: interest while a refund is pending (`:446`); "adjusted" and the rebill's dates (`:507`); the $0.00 refund recorded Jun 9 (`:492`); (c) carried to Jul 31 (`:494`); "vacant from Dec 1" (`:524`); the Jul 16 bill's amount beside its penalty (`:518`); the move-in's keying day (`:456`); `cash.md` SCN-0083 for a credit's refund (`:500`); the card refund's route; the Jun 2 penalty line (`:491`); "from Jun 11 the deposit can pay nothing" (`:459`); the bare code for the question with Kyle is gone (grep: none); the cast says the other two utilities state the two-applicant setting when their scenarios reach it (`cast.md:72`).

---

## 2. New or changed figures and weekdays

All recomputed; all right.

- **Weekdays** (every date in lines 454 – 526): Tue Sep 15, 2026; Thu Jun 10, Fri Jun 11, Mon Jun 14, Tue Jun 15, Wed Jun 16, Mon Jun 28, Thu Jul 1, 2027; Fri Jun 4, Sat Jun 5, Fri Jun 18, Sat Jun 19, Mon Jun 21, Tue Jun 22, Thu Jun 24; Fri May 28, Tue Jun 1, Tue Jun 8, Wed Jun 9, Thu Jun 10, Fri Jul 2, Sat Jul 31; Fri Feb 5, Sat Feb 6, Mon Feb 8, Wed Feb 17, Mon Feb 22, Thu Feb 25, Fri Feb 26, Fri Mar 12; Fri Jan 15, Mon Mar 22, Fri Jul 16, Mon Aug 2, Tue Aug 3, Thu Aug 5, Mon Nov 15, Sat Nov 20, Tue Nov 30, Wed Dec 1, Fri Dec 3, Thu Dec 16, Tue Dec 28, Fri Dec 31, 2027; Sat Jan 15, 2028.
- **Due dates:** Feb 25 + 15 = Fri Mar 12; Dec 1 + 15 = Thu Dec 16; Jul 16 + 15 = Sat Jul 31 → Mon Aug 2. Pecan Flat's fee bills of Jun 9 and Jun 11 are due Thu Jul 1 (due the 1st), so Jul 1 + 30 = Sat Jul 31 holds for both the final bill and the fee bill.
- **SCN-0226:** $150.00 − $46.15 = $103.85; $57.94 − $46.15 = $11.79; (c) $46.15 to make up $150.00.
- **SCN-0228:** $100.00 − $31.40 = $68.60; $68.60 − $64.30 = $4.30; $20.70 + $7.00 = $27.70; (b) $64.30 + $52.00 = $116.30, + $6.43 = $122.73; (c) $20.70 + $7.00 + $20.00 = $47.70.
- **SCN-0229 (d)**, 7.3 Mcf: 21.6080 → $21.61; 39.0550 → $39.06 (half-up); 4.5260 → $4.53; base $73.87; city 0.7387 → $0.74; district 0.184675 → $0.18; + $50.00 = **$124.79**; $124.79 − $115.75 = $9.04 owed. (a) unchanged: $106.71, $9.04 credit.
- **SCN-0230:** the Jul 16 bill $9.70 + $0.10 (0.097) + $0.02 (0.02425) = $9.82; penalty $0.97 + $0.01 + $0.00 = $0.98; (b) $300.00 − $14.60 = $285.40.

---

## 3. New contradictions the edits introduce

### Should-fix

**1. SCN-0230: when a landlord's spell is billed now reads three ways inside one scenario.**
- The Rule sentence added this round: "Each spell's end is a holding's end at that house, and the bill for it is that house's final bill (as SCN-0184, 0192)" (`:516`). In this family a Bluebonnet final bill is issued the day after the holding ends (SCN-0192: ended Feb 11, issued Feb 12, `:245`; SCN-0226: ended Jun 10, issued Jun 11; and this scenario's own (b): ended Nov 30, issued Dec 1, `:524`).
- The Given and (a) bill every spell on the regular cycle: "each billed like any holder's days (SCN-0185)", the spell ending Jul 9 billed Fri Jul 16, and (a)'s five bills all on the 16th, including Dec 16 for the spell ending Nov 30 (`:518`, `:520`, `:523`). SCN-0185 does the same (the landlord's Nov 21 – Dec 8 days billed Dec 20 with December's bills, `:124`).
- So the same Nov 30 ending is billed Dec 16 in (a) and Dec 1 in (b), and the Rule sentence sides with (b). The dates matter to a test: the Jul bill's issue date sets its due date (Aug 2), the penalty's day (Aug 3) and whether Aug 5 is late.
- Fix (no figure changes): say that a spell's days are billed on the house's regular cycle bill, as SCN-0185, and that only the agreement's end in (b) issues a final bill at once, because the account itself is ending. Drop "(as SCN-0184, 0192)" or keep it for (b) alone. The other route (a final bill the day after each spell) re-dates the Mar, Jul and Dec bills, the Aug 2 due date and the penalty, and would need its weekdays checked.

### Nits

1. **SCN-0229 (c), the second dispute's received date** (`:509`). The core records a dispute of the bill "on Feb 6", though BB-61 sent nothing that day; the guard forces it (a bill's dispute cannot be received before the bill's date, tu.sql:54250). Say this is a bookkeeping rule (settled by rule), that the reading's dispute carries the true received day (Feb 5), and that where a rule counts time from a dispute's receipt, the earlier record is the one that counts. Or drop the second record: the reading's dispute alone already keeps the account from closing ("no open dispute").
2. **SCN-0226 (d), "the move-in keyed on Jun 9 re-pointed the premise to BB-58 from Jun 11"** (`:462`). Today a premise names one customer with no date (`:6`), so a move-in keyed on Jun 9 re-points it on Jun 9, the day before BB-57's final reading. Say the core re-pointed it on Jun 11, or that it was keyed that day.
3. **SCN-0230 Open (1) and SCN-0190's question (1) are provisional in opposite directions** (`:526`; `:214`). At a summer turn-off the deposit is provisionally returned; at a landlord's spell-end it is provisionally kept. The reason is given (returning it would mean $300 asked again at each spell), but the sentence "SCN-0190's question (1) asks the same" should add that the provisional answers differ and why, so Kyle sees one question with two provisional outcomes.
4. **SCN-0226 (c) omits a third reading**: undoing the deposit's $46.15 application so that the deposit is whole again and BB-57 owes the full $57.94. It is not built ("no application reverses") and less protective, so one clause in the Open question is enough.
5. **SCN-0227 (a) and (b)** state BB-60's refund flatly; the Rule marks it provisional through SCN-0226's Open (2). Add "provisionally" in the Then lines, as SCN-0226 (d) has it.
6. **SCN-0228:** a check returned on the day the refund is started is still not said (which is recorded first that day). One sentence in (a) or (b) would do.
7. **SCN-0229 (d):** "Bluebonnet's collections day" counts from "the final bill's due date" (`cast.md:74`); say whether that is the voided bill's (Feb 22) or the rebill's (Mar 12), even though the path is not worked.
8. **SCN-0228's Rule** cites SCN-0182 (c) for a fee bill "issued the day they post"; in SCN-0182 (c) the bill is issued the day after the charge is found (`:75`). Cite it for "a bill of its own" only.

---

## 4. Built claims re-checked (last definitions)

- A pending refund takes no application ("the remainder is committed to the customer"), no receipt and no partial return; interest events are not refused; a second start is refused (`enforce_deposit_event`, last definition at tu.sql:36305, lines 36406 – 36417, 36496 – 36507).
- A "return fell due" record is refused when the cited law row has no return rule (tu.sql:35966 – 35971); refund events may carry no such record (tu.sql:36267 – 36268).
- The account status guard is still the only definition (tu.sql:17783): closed → final billed refused; a close refused only for the deposit.
- A dispute names a bill, a reading or both; the bill must be issued; received on or after the bill's date and the reading's (tu.sql:54226 – 54275). No rule limits a customer to one open dispute, so SCN-0229 (c)'s two records are accepted.

**Verdict: ready**, with should-fix 1 closed by the wording route; nits at the author's discretion.

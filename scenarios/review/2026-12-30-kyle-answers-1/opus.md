# Review, round 50: Kyle's answers of 2026-12-30 folded into the scenarios (Opus)

Commit 4ab7d73, read against `../gas-billing-memory/application/kyle-decisions-2026-12-30-bills-fees-and-moving-out.md`, the earlier rulings, the tariff source, 16 TAC §7.45 as filed, and the last definitions in `sql/tu.sql`. Read only; no database was run. `AL` = `scenarios/account-lifecycle.md`.

**Verdict: not ready.** One blocking finding, seven should-fix. Every new or changed figure recomputes. The money outcomes follow Kyle, apart from the readings listed below.

## Blocking

### B1. The late-sent bill's due date is stated three ways, and two of them can make a bill due earlier than the date printed on it
- `scenarios/bills.md:35` (past due): "for a bill sent after the day it was posted, the end of **the utility's period** counted from the day it was first sent". The old text said "**the later of** it and the end of the utility's period". The edit dropped "the later of".
- `HANDOFF.md:106` (1), the line money will build from: the due date "moves to **15 days** from the day a bill was sent when it went out late". No "later of", and 15 days for every utility.
- `scenarios/bills.md:132`: 15 days from sending, worked at Bluebonnet only, where period and minimum are both 15 days, so the difference does not show.

Two cases go wrong:
- **Gulf Plains** (20 days after issue, `cast.md` §3). Posted Tue Jan 5, 2027, printed due Mon Jan 25, sent Thu Jan 7. By the board's words it is due Fri Jan 22, three days before the printed date, so a penalty and the notice count would start early. By `bills.md:35` it is due Wed Jan 27. By Kyle's reasoning ("the printed due date is short too") it stays Jan 25, since 18 days from sending is not short.
- **A senior's delay** (built: `invoice_due_date_as_of`, `sql/tu.sql:63772`, takes the greatest of the printed day and issue + 25). On the same bill that is Jan 30. Both new wordings replace it with an earlier day.

Also undefined: Pecan Flat's due date is a day of the month (issued the 20th, due the 1st), so it has no "period" to count from sending.

**Fix:** state one rule in all three places: the latest of the printed date, any senior's delay, and the count from sending. Say whether that count is the law's 15 days or the utility's own period (the first is what Kyle said; the second is this stream's addition and must be labelled). State what a fixed-day utility does. Add a Gulf Plains line to SCN-0196 (d).

## Should-fix

### S1. `bills.md` still says the question is open
`scenarios/bills.md:40` (common section, unchanged): "Whether 'issue' means the day the bill is posted or the day it is sent matters only when the two differ (SCN-0196 (d), **Open (Kyle)**)". Kyle answered it. The same line says the due date is "frozen with it" and that `invoice_due_date_as_of` is the reader to use, without saying that the reader does not yet know the sending day.

### S2. SCN-0007 still reads Bluebonnet's twelve months as calendar months
- `scenarios/deposits.md:23`: "Bluebonnet's tariff counts **months**, read here as the deposit's anniversary; the Texas rule counts twelve bills instead". SCN-0230 (`AL:515`, `AL:522`) counts billed months at the same utility under the same route. Both cannot be the core's rule.
- SCN-0008, 0045, 0046 and 0047 rest on the same anniversary, as does BB-63's credit from Jan 16, 2027 (`collections.md:48`). On billed months BB-02's twelfth bill is Dec 15, 2026, so the day the return falls due needs restating even if it stays Jan 5.
- Kyle checked SCN-0007's figures on 2026-11-03 (`deposits.md:11`). That bears directly on the question now being put to him, and neither SCN-0230 nor the draft message mentions it.
- SCN-0230 also does not say how the rolling twelve-month limits (late penalties, returned checks) work when twelve billed months take three years.
- `HANDOFF.md:106` (6) tells money "twelve good months are billed months" with no word that Bluebonnet's case is awaiting confirmation.

**Fix:** mark SCN-0007's sentence as with Kyle (K-32) and cross-refer; add the caveat to the board.

### S3. The final bill is voided although Kyle said it "becomes an ordinary bill", and he is not asked
`AL:450` labels this "this stream's reading", which is right. But it departs from his literal words, and it is missing from the DECISION-LOG's list of readings to confirm, from K-32 (whose "needed by" names SCN-0226 while none of its seven points concerns it), and from the draft message.

The reading is sound in substance: the gas is billed once either way. It is not identical. Kept as an ordinary bill, $46.15 is due Jun 28 and Jun 11 – 15 is billed at $11.80 (SCN-0221 (a)'s lines), **$57.95** in all. Voided, it is $57.94, all due Jul 1. **Fix:** add it to K-32 and to the message as a one-line confirmation.

### S4. SCN-0217: the tariff's own words about the "final bill" are left out, and Kyle was not shown them
- The source says: "At disconnection, the deposit is applied to **the final bill**" (`scenarios/cast-sources/texas-city-gas-tariffs-2026-11-02.md:81`; quoted in `deposits.md:51`). A final bill points to the end of service, not a cut-off.
- `AL:304` instead puts "to what is owed and the rest refunded" in quotation marks beside "at disconnection". That is the cast's paraphrase of Kyle's 11-03 answer 13, whose route (b) reads "At **termination**". It is not the tariff's text.
- Kyle's ruling yields where "a city's own tariff controls if it says otherwise". The stream finds "otherwise" at Pecan Flat by inference from a top-up clause, but does not mention the more direct wording at Bluebonnet.

His general answer still supports the outcome, so the figures can stand. **Fix:** quote the source correctly, label the Bluebonnet result as resting on his general ruling, and add the wording to question 10 of the message. It decides whether $88.45 goes out on the cut-off day.

### S5. SCN-0216 still says SCN-0217's question is with Kyle
`AL:288`: "what else the word covers is with Kyle, SCN-0190, 0217". Only SCN-0190 is. Similarly, `AL:515` still calls the refund at the end of a landlord's agreement "*this stream's reading* a disconnection", though Kyle ruled it ("When the agreement ends, refund it less unpaid bills"), as the same line says two sentences later.

### S6. Pecan Flat's refund row contradicts SCN-0228 on the $6.43 penalty
`scenarios/cast.md:28`: the deposit pays "the final bill **and whatever else is owed**, oldest first", with two exceptions: a disputed share and "returned-check fees". The 10% late penalty is neither, so by the cast row the deposit pays $4.30 of it and refunds $0.00. SCN-0228 (a) (`AL:490`) refunds $4.30 and leaves the $6.43 to be collected. The scenario raises this as Open (2); the cast row must carry the same provisional exception.

The provisional answer itself is sound: it is Kyle's own figure, it is open, and it is asked. Without his figure, SCN-0217, 0218 and 0224 (where deposits pay penalties) and his 10-30 rule would point the other way.

### S7. The draft message: gaps in what Kyle needs
`application/kyle-brief-2026-12-30-scenario-batch-11.md`, second message:
- **Q5** omits the evidence against our answer: his own 11-03 wording, "12 consecutive months of good payment" (SCN-0230 cites it), and SCN-0007, which he checked on the anniversary reading.
- **Q9** names only SCN-0218. SCN-0229 (c) (`AL:508`) rests on the same reading: the deposit pays a bill whose reading is already disputed, and $134.25 goes out. If he says no, both change. K-32 (4) needs SCN-0229 too.
- **Q10** should carry S4's wording.
- **Q13** does not state the provisional answer, as every other question does. It also omits that he rejected the original-due-date reasoning where §7.45 binds, which is why it is being asked.
- **Missing:** the voided final bill (S3).

The rest is accurate and not already answered. Both replies to his own questions are right: the $300.00 deposit is a city's, and no summer turn-off answer is on file (K-24 is open).

## Nits

- **N1.** `deposits.md:76` and `:89` (SCN-0010) still say flatly that where §7.45 binds a disconnection "cannot trigger an additional deposit at all". SCN-0217 (`AL:313`) reconciles this with the full new deposit Kyle now allows, soundly and labelled (the old deposit was used up or refunded; the one-sixth cap still applies). SCN-0010 should point there. The reading reconciles two of Kyle's rulings, so list it in the DECISION-LOG's readings.
- **N2.** `cast.md:74`: "provisionally (law, **with Kyle or counsel**)" is now counsel only, and "a holding begun ends only on the holder's word or when it has left" lacks Kyle's addition (non-payment, safety, a court order). C-04 has the additions but drops "or when it has left".
- **N3.** `AL:365` (SCN-0220 (a)): "today nothing stops it closing once the deposit is settled" is true but no longer bites. While the $45.00 is held the deposit is partly applied, and the close is refused today (`sql/tu.sql:17806`). Finding 16 still cites SCN-0220 as an example of the gap; SCN-0218 is the one that shows it.
- **N4.** `AL` item 20 and `HANDOFF.md:106` (2) ask that a refund's sending be "its own fact". By the family's settled rule (`AL:446`) a refund is recorded *paid* on the day its check is issued, so the fact exists. What is missing is the withdrawal. Either drop the request or say what differs (a check issued but not yet mailed). "A refund is *sent* when its check is issued" (`AL:482`) is this stream's definition of Kyle's "money has left" and should be labelled so.
- **N5.** The partial return SCN-0220 relies on is a single event with no "started" step (`principal_returned`), so Kyle's stop-before-it-leaves rule cannot be shown for the $25.00 between Jun 14 and Jun 17. Worth a clause on the board.
- **N6.** SCN-0228 drops Kyle's "plus any interest due". Add that Pecan Flat pays none (`cast.md` §1).
- **N7.** SCN-0228's title and PF-25's row (`cast.md:291`) predate the new case (c), where the check comes back after the refund was sent.
- **N8.** `deposits.md:277` says SCN-0045's reading "is still open with Kyle"; he confirmed it 2026-11-05 (`deposits.md:232`). Older than this commit.
- **N9.** In the message, SCN-0228 appears in two figure lists.

## 1. The twelve answers

| Answer | Home | Faithful? |
|---|---|---|
| 1.1 due date from sending | SCN-0196 (d); `bills.md:35`, finding 5 | the ruling yes; the general rule no (B1); stale line (S1) |
| 1.2 corrected write-off | SCN-0198 (c), finding 6 | yes: agency, credit reporting and refund all present |
| 1.3 forgiving a fee | `service-orders.md:36`, finding 11; SCN-0084 | yes |
| 1.4 cut-off and deposit; before reconnection | SCN-0217; `collections.md` SCN-0231, 0232, finding 3 | yes, with every condition; S4 on Bluebonnet's wording |
| 1.5 final check bounces | SCN-0215 | yes |
| 1.6 plan paid, disputed share held | SCN-0223, 0220, 0229 | yes; SCN-0218 is a labelled departure, asked |
| 1.7 the plan keeps its dates | SCN-0223 (b) | yes |
| 2.1 stop an unsent refund | SCN-0228 | yes, less "plus any interest" (N6) |
| 2.2 the sale falls through | SCN-0226 | yes, except "becomes an ordinary bill" (S3) |
| 2.3 applicant never served | SCN-0226 (d), 0227 (a) | yes: 30-day interest and the single deduction present |
| 2.4 landlord's deposit | SCN-0230 | yes; not carried to SCN-0007 (S2) |
| 2.5 two leases | SCN-0227, C-04 | yes; cast row stale (N2) |

No answer is without a home.

## 2. Old answers left standing
S1, S2, S5, S6, N1, N2 and N8. I also searched every scenario file for waivers, twelve-month counts, deposits paying amounts, late sending and "with Kyle", and read SCN-0009, 0084, 0095, 0183, 0187, 0190 and 0192. They need no change. SCN-0187 (c)'s deposit order fits the new ruling. SCN-0190's count of months with the gas off is consistent, since a bill is issued every month.

## 3. Figures recomputed (all agree)
- **SCN-0196 (d):** Mar 19 + 15 = Sat Apr 3, moved to Mon Apr 5.
- **SCN-0198 (c):** 211.40 − 100.00 = 111.40; 5% = 5.57.
- **SCN-0217:** 250.00 − 161.55 = 88.45.
- **SCN-0220:** 100 − 30 − 45 = 25; the held 45 pays the charge or is refunded.
- **SCN-0223:** interest 1.51 + 2.27 = 3.78 (92 and 166 days); (a) 203.78 − 188.40 = 15.38; (c) 70.88; (d) 203.78 − 98.40 = 105.38, leaving 44.62; grace ends Sat Sep 11, break Sun Sep 12. Paying strictly by due day (July's installment on Jul 1 before the final bill on Jul 6) also leaves 44.62.
- **SCN-0226:** 150.00 − 46.15 = 103.85; 57.94 − 46.15 = 11.79.
- **SCN-0228:** 68.60 − 64.30 = 4.30; (a) 38.43; (b) 58.43; (c) 122.73, then 129.16; the alternative 34.13; Jul 1 + 30 = Sat Jul 31.
- **SCN-0230:** five bills (Mar 16, Apr 16, Jul 16, Oct 16, Dec 16); the twelfth falls in the third year.
- Every changed weekday I checked is right.

## 4. Built and not-built claims (last definitions in `sql/tu.sql`)
- **SCN-0220 (a)'s partial return at a city: true.** `principal_returned` needs only an amount above zero and below the remainder, with no refund pending (`enforce_deposit_event`, line 36305). It does not require a "return fell due" record, so the city's lack of one does not block it. $25.00 of $70.00 passes and $45.00 stays; the later application and $0.00 refund pass too.
- **No withdrawal of a pending refund, no reversal of an application, no application while one is pending: true** (same function; the list of event types above it).
- **The due-date reader knows only the printed date and a senior's delay: true** (line 63772).
- **A waiver needs only a reason: true** (line 45261).
- **Closed reopens only to active: true** (line 17801). The deposit check on closing is as stated, but see N3.

## 5. The stream's own readings

| Reading | Labelled | Asked | Sound? |
|---|---|---|---|
| Final bill before later installments (0223) | yes | Q8 | yes; same money by strict due day here |
| Bluebonnet's disputed bill paid from the deposit (0218) | yes | Q9 | defensible on "always follow the tariff"; also decides 0229 (S7) |
| Pecan Flat's deposit survives a cut-off (0217, 0231) | yes | Q10 | reasonable inference; see S4 |
| Billed months at Bluebonnet (0230) | yes | Q5 | defensible, but contradicts SCN-0007 (S2) |
| Penalty outside the deposit's reach (0228) | Open | Q6 | yes, as his figure; cast row disagrees (S6) |
| Final bill voided (0226) | yes | **no** | sound in substance; must be asked (S3) |
| New deposit is not an "additional" one (0217) | yes | no | yes; list it (N1) |

No money or law point is hidden as "settled by rule". The two that should be with Kyle and are not are S3 and the Bluebonnet wording in S4.

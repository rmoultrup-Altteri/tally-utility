**Round 23 review — not ready.** The round 22 fixes substantially improve the family, but replacement orders still undermine the exception-resolution rules, and several new rules conflict with existing scenarios or leave money decisions unsettled.

Line references below use the current files. `SO` means [scenarios/service-orders.md](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md). Explicit deferrals count as fixed, as the brief requires.

**Blocking**

**B1. Superseding an exception’s order neither preserves its qualifications nor explains how its frozen resolution changes.**

Evidence: [SO:28](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:28), lines 29, 152–153, 177–179.

The replacement “takes over” the exception resolution, but the replacement rule requires only the same **premise or meter**. It does not require the replacement to:

- name the exception’s meter;
- have a permitted order type;
- already be dispatched.

Consequently, the dispatched re-read in SCN-0212 can be superseded by a merely scheduled meter test—or an unsuitable order at the same premise—and the resolution remains effective. This bypasses the conditions SCN-0212(c) now correctly enforces.

There is also an unresolved contract change. The last `enforce_read_validation_exception` rejects **every update** to an already resolved row, including changing `field_order_id`: [tu.sql:17165](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17165). SO line 142 acknowledges that the resolution is frozen, but the migration paragraph does not explain the proposed exception.

**Required fix:** specify whether the original resolution stays frozen and readers follow a replacement chain, or whether a narrowly guarded, recorded reassignment is proposed. Whichever shape is chosen, every successor must preserve the meter, permitted type and dispatch requirements. Add a supersession case that refuses an undispatched or unsuitable successor.

**Should-fix**

**S1. SCN-0213 settles the fee for an inconclusive re-read without authority.**

Evidence: [SO:157](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:157), lines 158–166; [cast.md:33](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:33).

The tariff supplies “free once a calendar year, otherwise $5, waived if the city’s read was wrong.” The scenario adds a substantive interpretation: an inconclusive re-read bears the fee.

June’s 4,560 does not establish that May’s 4,512 was correct. May could actually have been 4,480, followed by 80 Ccf of use. Calling this “this stream’s reading” identifies its author but does not make it an authorized money rule.

**Required fix:** refer the inconclusive-result treatment to Kyle, with an explicitly provisional, customer-protective outcome. Alternatively, make branch (b) demonstrate that the original reading was correct and defer the inconclusive branch. The arithmetic itself is correct: 4,512 − 4,431 = 81 Ccf = 8.1 Mcf.

**S2. The supervisor’s missing-consequence exit can bypass the fee-waiver rule.**

Evidence: [SO:21](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:21), lines 36, 61, 69 and 173.

The new exit permits completion without **a consequence** that cannot be brought, with a supervisor’s reason. Consequences include charges. Elsewhere, the family says a tariff charge must be keyed, then waived if forgiveness is authorized, and explicitly leaves that authorization with Kyle.

As written, the broad exception supplies another route: complete without the charge, with no requirement to preserve the outstanding charge obligation or follow the waiver bookkeeping.

**Required fix:** distinguish unavailable evidence, such as a missing reading, from an owed charge. Missing evidence may have a recorded completion exception; an owed charge must remain explicitly outstanding or follow an authorized disposition. A completion exception must not itself authorize forgiveness.

**S3. Bluebonnet’s new after-hours setting contradicts SCN-0182, which this family still cites as the same surcharge case.**

Evidence: [SO:35](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:35), lines 61 and 69; [account-lifecycle.md:68](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:68), lines 70 and 75.

The new setting charges only when the customer requests an after-hours visit. SCN-0182 says BB-32 requested gas off **that day**, and the technician performed it at 6:30 p.m. It nevertheless bills a subsequently discovered $25 surcharge without establishing an after-hours request.

SCN-0207’s revised facts support $75 under the invented setting; SCN-0182’s existing facts do not.

**Required fix:** align SCN-0182 by stating that BB-32 requested the after-hours visit, or revise its surcharge outcome. A dated policy change could also distinguish them, but none is currently stated.

**S4. SCN-0207 still describes partial application despite the new atomic rule.**

Evidence: [SO:25](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:25), lines 55, 65 and 69.

The common rule makes applying consequences and completing the order one step. SCN-0206(f) explicitly rolls the reading back when its charge fails.

SCN-0207(b), however, applies the final reading and $50, refuses completion, and then asks only for the missing $25. It never says whether the original reading and $50 rolled back. Its final-bill discussion also assumes consequences can remain available while the order awaits the surcharge.

These are different transaction contracts, with different retry and billing outcomes.

**Required fix:** give SCN-0207 an explicit post-refusal state. Under the chosen atomic rule, the attempted application leaves neither the reading nor either charge applied; the successful retry applies all three once. Reconcile the final-bill deadline with that result. If partial application is intended instead, revise the common rule and specify idempotent resumption.

**S5. A later replacement reading can be required to name two different orders through one link.**

Evidence: [SO:25](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:25), lines 103, 151 and 174.

The rule says every reading names the order that brought it, through one link, and that a reading which later replaces it “names the order too.”

Consider order A bringing reading R1. A later re-read order B brings R2, which replaces R1:

- R2 must name B because B brought it.
- R2 must name A because it replaces A’s reading.

The single ownership link cannot satisfy both. The reading family expressly supports replacement chains: [meters-and-readings.md:91](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:91).

**Required fix:** distinguish the order that produced a reading from its correction lineage. For example, R2 names B, its replacement pointer identifies R1, and A’s history remains attached to R1. State how A’s consequences are read after replacement without assigning R2 two producing orders.

**Round 22 disposition — Opus**

| Finding | Status | Current evidence |
|---|---|---|
| B1 — Follow-up disappears without a child | **Fixed** | SO 24, 128–134: finding stored; child entered atomically; cancellation without a replacement refused; shut-off reading required. |
| S1 — Disconnect table/link conflicts | **Fixed** | SO 3, 10–11 explicitly exclude disconnects from the proposal. |
| S2 — Finish time decides surcharge | **Fixed** | SO 35, 63–71: explicit invented customer-request setting, utility-delay and Saturday branches. Cross-family reconciliation remains S3 above. |
| S3 — Unauthorized tariff waiver | **Partial** | SO 36 and 69 refer authorization to Kyle; the new supervisor exception still bypasses that boundary, S2 above. |
| S4 — Uncharged relight | **Fixed** | SO 35 lists the relight fee; line 47 explicitly removes standing pilots. |
| S5 — Unnamed/missing order types | **Fixed** | SO 44, 60, 89, 112–117 name the relevant types; 133 and 181 explicitly defer the safety-restore type and missing customer turn-off type. |
| S6 — Transfer needs two premises | **Fixed — deferred** | SCN-0210 is recast; SO 185 explicitly defers the transfer’s two-premise structure. |
| S7 — Resolved exception names a dead order | **Partial** | SO 29, 147–153 refuse cancellation and require initial dispatch; supersession remains incomplete, B1 above. |
| S8 — Reading “applied” undefined | **Partial** | SO 25 defines application as entry, independent of review; replacement-reading ownership remains contradictory, S5 above. |
| S9 — Rates ownership omitted | **Fixed** | SO 3, 33 and 170 address rates for reading links and exceptions. |
| S10 — Final-bill deadline omitted | **Fixed** | SO 69 explicitly gives Mon Jun 7 and the SCN-0182 fallback. Atomicity remains S4 above. |
| S11 — BB-49’s account money omitted | **Fixed — deferred** | SO 89 states the visit time, provisional fees and holding interval, and explicitly defers the final bill/deposit; line 185 repeats the deferral. |
| S12 — Emergency dispatch and cancellation moves missing | **Fixed** | SO 16 and 19 add both moves; 131 uses emergency dispatch. |
| N1 — Meter pointers called lists | **Fixed** | SO 9 says two single pointers. |
| N2 — Premise-order list incomplete | **Fixed** | SO 8 includes backflow, tamper response and damage repair. |
| N3 — Completion “by” visit imprecise | **Fixed** | SO 10 says completion requires an executed visit to exist. |
| N4 — Charge number versus id | **Fixed** | SO 9 and 56 use ids. |
| N5 — Date scope and tax qualification | **Fixed** | SO 35 excepts April and marks tax treatment invented/open. |
| N6 — Reading purposes unnamed | **Fixed** | SO 53 names turn on; 103 names special request. |
| N7 — Re-read versus dispute unclear | **Fixed** | SO 96 excludes a written dispute; 103 states the later reading’s limited evidence. |
| N8 — Exception and reading “name each other” | **Fixed** | Revised SCN-0212 title and SO 142–151 describe separate links to the order. |
| N9 — Repair under a re-read order | **Fixed** | SO 147 removes glass replacement; 152 requires a tamper-response order to name the meter. |
| N10 — Gulf Plains tariff and shut-off reading | **Fixed** | SO 126–133 and cast 89 mark both fees invented pending drafting and require the shut-off reading. |

**Round 22 disposition — Fable**

| Finding | Status | Current evidence |
|---|---|---|
| B1 — Missing finding, follow-up and shut-off evidence | **Fixed** | SO 24 and 128–134 store the finding, require its child and record the shut-off reading. |
| S1 — Unsupported after-hours rule | **Fixed** | SO 35 and 63–71 establish the invented setting and divergent outcomes. |
| S2 — Relight fee omitted | **Fixed** | SO 35 and 47. |
| S3 — Disconnect conflicts with table | **Fixed** | SO 3 and 10–11 exclude disconnects outright. |
| S4 — No exit for unavailable consequences | **Partial** | SO 21 and 173 add an exit; 185 defers wrong-premise work. The exit needs the money boundary in S2 above. |
| S5 — Field times editable without history | **Fixed** | SO 26 specifies local business times and recorded corrections; 69 tests the correction requirement. |
| S6 — BB-49’s account consequences | **Fixed — deferred** | SO 87 cites withdrawn applicants; 89 and 185 explicitly defer the day-of-service accounting. |
| S7 — Exception order later cancelled | **Partial** | SO 153 refuses cancellation; successor handling still fails B1 above. The audit reading’s role is now stated at 151. |
| S8 — Gulf Plains restore fee not in cast | **Fixed** | Cast 89 records both invented no-charge assumptions; SO 126 cites them. |
| S9 — Missing coverage | **Fixed through additions/deferrals** | Meter change-out/pointers, wrong-premise work, disconnect visits and failed-review turn-ons: SO 181–185; result-dependent fee: 155–166; exception cancellation: 153; Saturday: 71. SCN-0213’s new money interpretation remains S1 above. |
| N1 — Paraphrase presented as quotation | **Fixed** | SO 7 explicitly says “in plain words.” |
| N2 — Built referent rules omitted | **Fixed** | SO 8 includes incident orders and unconstrained complaint/adjustment/other types. |
| N3 — Tenant ownership of links | **Fixed** | SO 9 distinguishes current FK limitations; 30 and 180 require same-utility links. |
| N4 — Disconnect reading-link direction | **Fixed** | SO 10 preserves -34’s visit-to-reading link outside this proposal. |
| N5 — Why hold is stored | **Fixed** | SO 31 explains the recorded human act and reading-dispute precedent. |
| N6 — Missing moves and re-read consequence | **Fixed** | SO 16, 19 and 25 add the moves and required reading. |
| N7 — Transfer shape | **Fixed — deferred** | SO 185 explicitly identifies the two-premise design choice. |
| N8 — Restore path/type and re-read repair | **Fixed** | SO 133 uses awaiting billing action and defers the type; 147 removes the repair. |
| N9 — Waiver bookkeeping, cast reference, decision log | **Fixed** | SO 36 says keyed then waived; cast 242 cites SCN-0212; DECISION-LOG 9–11 records the decision. |

**Round 22 disposition — Codex**

| Finding | Status | Current evidence |
|---|---|---|
| 1 — Resolution before dispatch | **Fixed for initial resolution** | SO 147 dispatches before resolving; 152 explicitly refuses the undispatched order. The successor loophole is B1 above. |
| 2 — Incorrect claim that superseded cannot be set | **Fixed** | SO 7 and 109 acknowledge the bare label; 118 distinguishes it from a linked replacement. |
| 3 — Built disconnect path overstated | **Fixed** | SO 10 accurately separates free pre-execution moves, execution and completion, and excludes disconnects from the table. |
| 4 — Consequence links lack ownership checks | **Fixed** | SO 25 and 56 require subject agreement and test wrong-customer/wrong-meter refusals. Multi-premise and change-out designs are explicitly deferred at 185. |
| 5 — Unsupported finish-time tariff rule | **Fixed** | SO 35 and 63–71 replace it with the explicit invented setting. |
| 6 — Superseded child loses parent | **Fixed** | SO 24 and 28 require successors to retain the parent; outstanding work no longer depends on an undefined “open child.” |
| 7 — Hold release bypasses dispatch | **Fixed** | SO 20 limits release; 98 and 105 explicitly refuse next-visit resumption without dispatch. |
| 8 — Partial application/retry coverage absent | **Fixed in SCN-0206** | SO 25 and 49–55 specify rollback, retry and competing clerks. SCN-0207 still needs alignment, S4 above. |
| 9 — Tax qualification omitted | **Fixed** | SO 35 marks it invented and open with the tax advisor. |
| 10 — April outside stated date scope | **Fixed** | SO 35 explicitly excepts SCN-0212. |

**Other verification**

The revised built disconnect description matches the last definitions: `enforce_disconnect_order` at [tu.sql:57571](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57571), `enforce_field_visit` at [57652](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57652), and `enforce_visit_notice_and_read` at [60220](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:60220). No remaining -26/-34 table collision was found.

SCN-0210’s meter-test link agrees with the same-meter/type guard at [tu.sql:22805](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:22805). SCN-0212’s “today” acceptance claims agree with the meter-only resolution check at [17179](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17179).

The stated weekdays and arithmetic check out, including the new March 16, May 17 and June 16 dates. The review was read-only; no database execution or file changes were performed.

**Verdict: not ready.** Resolve B1 and the five should-fix findings before treating the board note as a coherent implementation contract.
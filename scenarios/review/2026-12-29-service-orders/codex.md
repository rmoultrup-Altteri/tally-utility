**Round 22 findings**

1. **Blocking — SCN-0212 permits resolving “field order dispatched” before dispatch.**  
   [service-orders.md:133](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:133), also lines 128–138.  
   The order is merely *entered* when the exception is resolved. The proposal requires a suitable, live order, so an *open* or *scheduled* order qualifies without ever reaching dispatch. This differs from SCN-0200(d), which releases the reading after the field order **is dispatched** ([meters-and-readings.md:89](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:89)). The distinction matters because resolving the exception permits approval and billing.

   The “today” claim is accurate: the last exception guard checks only the order’s meter ([tu.sql:17179](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17179)). The proposed case should explicitly dispatch the order before resolution and refuse resolution against an order never dispatched.

2. **Should-fix — “Today … only by cancelling … or leaving both orders open” is false.**  
   [service-orders.md:96](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:96).  
   Today the clerk can directly set the old turn-on order to `superseded`. That value is accepted by the status constraint ([tu.sql:4525](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:4525)); the disconnect-specific transition guard does not restrict this turn-on ([tu.sql:57612](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57612)). The family itself correctly describes these free moves at line 7.

   Distinguish “nothing automatically sets superseded or records its replacement” from “superseded cannot be set.” The missing feature is the linked, recorded replacement operation.

3. **Should-fix — The built disconnect description overstates the enforced path.**  
   [service-orders.md:10](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:10), repeated at line 24.  
   “With no awaiting billing action” and “skips … as built” are not enforced today. The last `enforce_disconnect_order` permits any non-completed status at insertion and leaves pre-execution dispatch moves free ([tu.sql:57585](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57585), [tu.sql:57642](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57642)). After execution, it restricts subsequent **status changes** to completed; the visit function does not itself complete the order ([tu.sql:57612](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57612), [tu.sql:57821](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57821)).

   Describe the actual guard separately from the proposed core path. Keep the explicit disconnect exception to the general table, including -34’s conditional door-hanger requirement and final-reading/no-evidence-approval rules ([tu.sql:60247](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:60247)).

4. **Should-fix — Reversing link direction does not establish ownership.**  
   [service-orders.md:46](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:46), also lines 21 and 146.  
   Removing the order’s charge list prevents that particular malformed list, but does not prevent another customer’s charge from naming this order through the proposed new link. The same issue applies to a reading of the wrong meter or premise. Charges already carry their own customer, premise and meter ([tu.sql:1436](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:1436)).

   State the required subject agreement explicitly, and add negative cases using the new link direction. For transfers and meter replacements, describe agreement with the appropriate work component rather than assuming every consequence has one premise or meter.

5. **Should-fix — Finish time is introduced as a settled tariff rule without supporting authority.**  
   [service-orders.md:59](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:59).  
   The core is instructed to compute the surcharge from the **finish time**. The tariff recorded in [cast.md:72](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:72) says “after hours,” with invented office hours; it does not choose dispatch, arrival, service operation, or finish as the charging instant. An arrival at 4:50 p.m. and finish at 5:10 p.m. exposes the unresolved money rule.

   This scenario’s $75 remains correct under its stated after-hours operation. Remove the universal finish-time rule, or identify the utility’s explicit policy and mark the example choice invented. Refer unresolved tariff interpretation to Kyle, with a customer-protective provisional outcome.

6. **Should-fix — The follow-up reader loses outstanding work when a child is superseded.**  
   [service-orders.md:24](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:24), also lines 110–120 and 150.  
   Suppose leak-check order A has child B. B is superseded by C under the proposed replacement rule. C must name B as its replacement target, but nothing requires C to retain A as its parent. A now has no open child even though restoration remains outstanding.

   Reading “needs follow-up” rather than storing it is coherent, but the relationship rules are incomplete. Require replacement children to preserve the parent relationship, or define traversal through replacement chains. Also define “open child” as the relevant nonterminal states, including scheduled and on hold, and test the indicator throughout replacement and completion.

7. **Should-fix — Hold/release can bypass the proposed ordered steps.**  
   [service-orders.md:17](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:17)–20.  
   The table permits `scheduled → on hold → in progress`, so an order can start without a recorded dispatch. A reason alone satisfies both transitions, despite SCN-0206’s rule that the order advances one step at a time.

   Specify which stage a hold interrupts and which stages release may enter. Add a refusal for a release that skips a required step. Also clarify cancellation or supersession after work starts but before anything is accomplished: the prose permits it before field work is done, while the table requires an unexplained detour through on hold.

8. **Should-fix — The principal billing recovery path is missing: partial application and retry.**  
   [service-orders.md:21](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:21), lines 41–46 and 156.  
   The proposal guards against missing consequences but never specifies what happens when the $50 charge is created and applying the reading fails, or when completion succeeds but the caller retries after losing the response. Both can produce duplicate charges or readings while satisfying “every consequence names the order.”

   Add a scenario establishing either atomic application or safe resumption of partial work, with exactly one charge and reading after retry. Include competing clerk attempts. This is a more immediate coverage need than several deferred paths because it exercises the family’s central application step.

9. **Nit — The common tax statement drops the invented/provisional qualification.**  
   [service-orders.md:28](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:28).  
   “Untaxed” appears alongside tariff facts, while only office hours are marked invented. [cast.md:73](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:73) explicitly marks service-fee taxability invented and pending tax-advisor review; SCN-0182 repeats that open question. Preserve that qualification here.

10. **Nit — The common date scope excludes SCN-0212.**  
    [service-orders.md:28](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:28).  
    “Dates are June 2027” should except SCN-0212, which deliberately continues April’s reading scenario.

The stated weekdays and arithmetic check out: $50 + $25 = $75, and two qualifying $50 visits total $100. The cast rows match the scenario identities. SCN-0207’s next-workday limit agrees with SCN-0182; the transfer’s continuing account agrees with SCN-0184 without settling its open deposit question. Refusing cancellation after the completed field work in SCN-0208(c) is consistent with preserving and applying that work’s consequences.

The remaining basic built claims are supported: referent constraints, nullable application/cancellation fields, unvalidated charge/reading arrays, meter foreign keys, parent-cycle checking, meter-test matching, and deletion protection. The relevant definitions are at `tu.sql` lines 4484–4568, 10527–10535, 12297–12299, 12407–12438, 13266–13292, and 22805–22813.

**Verdict: not ready.**
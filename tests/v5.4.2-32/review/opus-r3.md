# Review of v5.4.2-32 r3 — Opus

**Verdict: ready.** No blocking item. The three should-fix items are two sentences for the contract draft and one test; none changes the patch's SQL.

Marks: **executed** = run on my clone (`rv32opus3`: strict apply twice, 1,861 and 6,844 then 0 and 0; TEMP revoked; dropped afterwards). **predicted** = from reading. The brief's and all seven frozen files' md5s matched.

## Blocking

None.

## Should fix

**S1. From 2027-01-01 only the combined areas stop; outside them bills go on from the fourth quarter's data, and the contract does not say so (executed).**
The example is Rosenberg. The inventory (section 3, item 9) records its published change for 2027-01-01: the city falls from 2% to 1.75%, and a new 0.25% crime-control district starts. With a premise recorded in the city and the utility's levy still at 2%, on 2027-01-01:
- the lookup answers the state and the city;
- `sales_tax_premise_gaps()` does not list the premise;
- `tax_levy_reference_gaps()` does not list the levy, because it compares 2% with the old published 2%.

So a stale levy passes as agreeing. The new district is not loaded, so no premise can be recorded in it. The total charged stays 2% here, but part of it is reported under the wrong code. A utility that lowers its levy correctly is reported as wrong, and is 0.25% short with nothing listing it (predicted).
L3 says the outside rates "may be out of date". It does not say that the reports then look clean, or that new districts are missing. The contract draft says nothing: its "Not known stops the bill" line covers the areas only, and a reader could take it that the quarter's end is guarded everywhere.
Fix: a SILENT line in the contract, for example "Outside the combined areas nothing stops at the quarter's end. Do not bill a date in a quarter whose file is not loaded; both reports compare with the old quarter and can look clean." One clause in L3 would help too. I do not call it blocking: Ryan's decision was about the areas' lists, the limit is partly disclosed, and nothing is live.

**S2. The silence outside an area is wider than San Antonio (executed).**
L11 and the contract describe a premise in San Antonio recorded in one of two authorities. The same happens in any city when an authority, district or county is not recorded. A Houston business recorded in the city only is charged the state and the city; Houston MTA's 1% is left off. Neither report mentions the premise or the authority. That is a bigger undercharge than San Antonio's, and probably a commoner slip.
L11's last clause ("no list says what must be recorded") is general, but its subject is San Antonio, and so is the contract's SILENT line. State the general rule and keep San Antonio as the example.

**S3. The rule that the report and the lookup must agree is tested by examples only, and two faults in the report survive the battery (executed).**
All 181 checks still pass when the report's `missing` step:
- matches a place by code alone, not kind and code. The lookup would then refuse a premise the report thought answerable, which ends the report for the whole utility;
- ignores the start date of a named place. The report would then list premises early.

P11c and P16b test both in the lookup only. The shipped code is right, and no Texas code is shared by two kinds today. Repeat those two cases against the report, with a mutation each.

## Notes

- **N1. What the fixed end blocks (executed).** Besides L15's own case:
  - A list cannot be marked "not known" from a day inside the quarter: a `false` word is refused by the no-overlap constraint. If the Comptroller's answer put another area in Itasca's position, only an owner's repair could record that.
  - An area cannot be closed inside the quarter, because the word is in force after it. Closing it on 2027-01-01 works.
  - A place wrongly named from the first day can be removed only from 2026-10-02, since a fact cannot end on its first day. 1 October keeps the error. This is -16's rule, not new.

  The first of these belongs in L15.
- **N2. A refusal at a bill's instant is permanent for that instant (executed: battery P18, P18b).** Recording the missing county does not clear it; the bill has to be read again at a later instant. The contract says "stop the bill" but not how it restarts. One clause would do.
- **N3. A list naming `state:TX` makes the report list the area's premises as "not recorded within Texas", while the lookup answers (executed).** It is the only disagreement I found. It needs a nonsensical platform fact and gives a false alarm, not an aborted report.
- **N4. The check for memberships under the old transit group (predicted).** It also counts voided and "outside" records, which cannot be edited, so "repair" means an owner's repair. It cannot see a membership another session has not yet committed. That would show up later as a refused second authority, not a wrong answer. No such record exists.
- **N5. A limit of 100.5 is accepted (executed).** Harmless.
- **N6. Two more survivors change only the message:** asking about missing places before asking whether the list is known, and reading "known" as of now in that first test. Both still end in P0002 (predicted for the case where they differ).

## The brief's questions

**1. Round two's findings.** All answered.

| Round two | Now |
|---|---|
| 100 refused as "no limit" (mine, B1) | accepted for Texas (V8) and for Oklahoma (executed) |
| Lists open after the quarter (mine, S1) | refused from 2027-01-01 (E2); S1 above is what remains |
| Report's tax-axis filter untested (mine, S2) | X19 |
| Two transit authorities (Fable) | both recorded and charged, in the area and in the city (Q1 to Q4) |
| Short answer at an earlier instant (Codex) | refused (P18) |

**The drafting calls:**
- *Can a premise in an area still get a short answer?* I found none. I planted 600 premises in random areas, with random dates, axes, "outside" and voided records, and random extra, false, late-starting and ending list facts. I compared the lookup with an oracle of my own:
  - as committed, on nine dates from 2026-09-30 to 2027-01-15, two seeds, 5,400 reads each: 0 wrong answers, 0 answers short of a listed place;
  - as known at five instants, with recording, closing and voiding times shuffled: 12,000 reads, 0 wrong. 6,973 answered, 2,723 were refused for a missing place, 2,304 for a list not known.
- *Can the report and the lookup differ?* 0 disagreements over the same two sets of 5,400. N3 is the only case I could build. A premise cannot change state under its memberships (refused, 23001).
- *Can a rightful premise be refused with nobody able to clear it?* Only L12's case, and N2's for a fixed instant.
- *The word born with its end:* N1.
- *Lifting the group.* Three functions read the column: the membership trigger, `premise_places_as_of()` and `franchise_fee_setup_gaps()`. The last reads only the city group. A re-apply leaves the description extended once and the guard at ALWAYS (executed). I did not build `tu.sql` from nothing; the brief leaves `ci.sh` to the author.
- *From 2027-01-01:* the false alarm is real and stated correctly. The report asks for district 5109527, which Abbott's area silences, on 2027-01-01 and not in November (executed). S1 is the part not stated strongly enough.
- *San Antonio:* disclosure is enough for this patch, once it is general (S2).

**2. Paths around a rule.** None found. Privileges and invoker rights are as in round two, and the battery now runs the functions as `tally_core`.

**3. Earlier patches (executed).** On `tally` + -32, batteries -16, -25, -29, -30 and -31 pass: 97, 352, 22, 127 and 151.

**4. The tests.** Battery -32: 181 PASS, and 181 with generic plans forced (executed). Of 15 mutations of my own, 11 were caught, each by a check about the thing broken; four survived (S3's two, N6's two). **Not run,** as the brief forbids: `mutations-32.py`, `load-rules-32.sh`, `ci.sh`. I did not repeat the timings or the run with money's -37.

**5. The contract.** It contradicts the schema nowhere. Left unsaid: S1, S2's general form, and N2.

**6. Do L1–L15 block?** No. L3, L11 and L15 would each gain from a clause.

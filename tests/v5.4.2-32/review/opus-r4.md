# Review of v5.4.2-32 r4 — Opus

**Verdict: ready.** No blocking item: I found no short or wrong answer. One should-fix (S1) changes one line of SQL. It is worth making before the mirror, because the fault it removes cannot be undone through the guards.

Marks: **executed** = run on my clone (`rv32opus4`, TEMP revoked, strict apply twice: 1,861 and 6,844, then 0 and 0; dropped afterwards). **predicted** = from reading. The seven md5s matched.

## Blocking

None.

## Should fix

**S1. A word naming an impossible date goes on raising after it is closed, on dates it does not cover, and no guarded write clears it (executed).**

The brief says a value like `2027-02-30` raises. What it does not say is that closing that word does not help.

Repro, on Amarillo's area 6191606, every write through the guards:
1. Close the loaded word on 2026-11-01.
2. Add a word `"2027-02-30"` from 2026-11-01.
3. Notice the slip: close it on 2026-11-02 and add `"2027-01-01"` from 2026-11-02.

For 2026-11-15, which the good successor covers:
- `sales_tax_places_as_of()` raises 22008, "date/time field value out of range";
- `sales_tax_premise_gaps()` and `tax_levy_reference_gaps()` raise too, so a utility with one premise in that area gets neither report;
- `combined_area_list_known()` also raises for 2027-01-01, so a later load's word may not clear it either.

October still answered, because the first word matched before the bad one was read.

Cause: in `combined_area_list_known()` the planner puts the `CASE` with the cast ahead of the test that the word is in force on the date. `EXPLAIN` shows the filter order: `created_at`, `CASE`, `daterange`. The likely reason is that `end_as_known()` costs more (predicted). So the cast is made on words the date rules out.

A fact cannot be edited or deleted, so the only repair is an owner lifting the always-on guard or replacing the function. The new fact kind's description says two things this contradicts: that a value that is no date is "not known and the lookup refuses", and that a list found wrong is withdrawn by closing its word.

Why it does not block: it needs a slip by the platform, it is loud, it never gives an answer, and replacing the function later would heal it.

Fix, tried on the clone:

```
CASE WHEN f.value #>> '{}' ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' AND pg_input_is_valid(f.value #>> '{}', 'date') THEN …
```

With it, the same rows give: known on 31 October, not known on 1 November, known from 2 November, not known on 1 January. The report runs, and the battery still passes 193. Add a check beside K13b: a bad word, closed, with a good successor, answers.

## Notes

- **N1. A valid date that is too late is believed (executed: `9999-12-31` answers).** The load checks its own 111 words (P17), but nothing checks a word added by hand or by a later load. `"2028-04-01"` for `"2027-04-01"` would leave a stale list good for a year with both reports clean. A later load should compare its words with its quarter's end, as this one does; one clause in "Rules of the load" would say so.
- **N2. A withdrawal dated back does not reach bills already read (predicted).** A word closed on 20 December from 15 November leaves the bills of those weeks standing. The report names the premises, not the bills. That is true of any corrected fact, but withdrawing is now a normal act, so the contract could say: look again at bills for dates from the day of withdrawal.
- **N3. The pattern's end anchor is untested (executed).** Without the final `$` the battery still passes 193. Harmless; S1's fix makes it nearly moot.

## The brief's questions

**1. Round three's findings.** All answered. Mine: the quarter's end outside the areas is in L3 and the contract; the silence outside an area is general in L11 and the contract; X20 and X20b hold the report to the lookup's two rules; the permanent refusal at an instant is in the contract. Codex's withdrawal works. What it opens is S1.

**The drafting calls:**
- *Does a withdrawn, superseded or expired word still count, or a good one not?* No, S1 apart.
  - With real commits I loaded, withdrew from 15 November, restored from 1 December with one place fewer, then loaded the next quarter, and read 10 dates at the four instants between. Every read was right: the old list to 31 December before the withdrawal was known, and never past its quarter (executed).
  - Then random words on all 112 areas (gaps, early closes, closes recorded late, short, long and malformed values) and 224 premises, some missing a place, against an oracle of my own: 26,880 reads over three seeds, 0 wrong. The report and the lookup agreed on all 5,376 comparisons (executed).
- *The date as text.* Never an answer from a value that is no date. `2027-1-1`, a trailing space or newline, `infinity`, a number, true and JSON null all count as not known; `0000-01-01` and `2027-13-01` raise (executed). The session's date style makes no difference (executed). The cast meeting another kind of fact's value: not in the plan I saw, where the fact code is an index condition.
- *The next quarter's load.* I found no way to a short answer if the word and the list go in one transaction, which the header now requires. A successor added without closing the old word is refused by the no-overlap constraint (predicted).
- *Anything still calling the word a yes or no, or born with its end?* Nothing in the patch, tests, contract or design. The round-two plan has the old name, as history.

**2. Paths around a rule.** None found. `tally_app` and `tally_core` can only read `place_facts` (executed). NULL arguments refuse (battery). A re-apply after a withdrawal, a bad word and a restoration changes nothing; a word for Itasca from 2026-10-01 makes it refuse, naming the area (executed).

**3. Earlier patches (executed).** On `tally` + -32, batteries -16, -25, -29, -30 and -31 pass.

**4. The tests.** Battery -32: 193, and 193 with generic plans forced (executed). Of three mutations of my own, two were caught for the right reason: the named day ignored once a word is closed (W5) and ignored on successor words (E5c). The third is N3. K13b covers a malformed word only while it is open, and only one the pattern rejects; that is how S1 got through. **Not run,** as the brief forbids: `mutations-32.py`, `load-rules-32.sh`, `ci.sh`. I did not repeat the timings or the run with money's -37.

**5. The contract.** It contradicts the schema nowhere. Unsaid: N2. If S1 is not taken, it should also say the lookup can raise 22008, and that this stops the bill too.

**6. Do L1–L15 block?** No.

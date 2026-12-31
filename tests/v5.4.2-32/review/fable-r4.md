# Review of v5.4.2-32 r4 (Texas places and combined tax areas): Fable

**Date:** 2026-12-30. **Brief:** `review-brief-32-r4.md`. **Frozen files:** all seven md5s match the brief; `sql/v5.4.2-32-texas-places.sql` and `tests/v5.4.2-32/battery-32.sql` are byte-identical to the frozen copies.
**Method:** scratch clone `rv32fable4` of `tally` (TEMP revoked), frozen r4 applied strictly. Most probes ran on the battery's own fixtures in a transaction rolled back, every write through the guards (no trigger disabled). One run committed a withdrawal, a restoration and a next-quarter load a few hundred milliseconds apart so the lookup could be asked at real instants; the clone was then dropped, made again, and used for mutants of my own. The clone is dropped and my files in the container are removed. I did not read `opus-r4.md` or `codex-r4.md`. No repo file but this one was written. I did not run `ci.sh`, the mutation script, the load rules or the try script.

## Verdict: ready

No blocking item. The round-three blocking item (a list could not be withdrawn inside its quarter) is answered, and I could not find an instant or a date at which a withdrawn, superseded or expired word still counts, or a good one does not. One should-fix worth doing before the mirror if it is cheap (S1): a word whose value looks like a date but is not one (2027-02-30) never gives an answer, but it cannot be repaired through the guards and it takes both reports down. It is a refusal, never a wrong bill, and only the platform can write it, which is why I do not block on it.

## Reproduced

| Claim | Result |
|---|---|
| Strict apply, twice | clean; "1861 places and 6844 facts loaded", then "0 places and 0 facts loaded" (**executed**) |
| Battery | 193 PASS on my clone (**executed**) |
| Re-apply after later changes | "0 places and 0 facts loaded" after, committed: one area's word withdrawn from 2026-11-15, a new word from 2026-12-01, then a next-quarter load (word closed at 2027-01-01, one list fact closed and another added from 2027-01-01, a successor word to 2027-04-01) (**executed**) |
| My own mutants of the changed function | 8 of 8 caught by the battery, each at a check that names the behaviour changed (N3) (**executed**) |
| Cost | 3,330 calls of `combined_area_list_known` in 6.7 ms (**executed**) |
| `load-rules`, `mutations`, `digests`, `ci.sh` | not run (forbidden) |

## Blocking

None.

## Should fix

### S1. A word that has a date's form but is no date cannot be repaired, raises on days it does not cover, and stops both reports (**executed**)

The brief says such a value "raises". It does, and so never ends in an answer. Four things about how it raises are not said anywhere, and none is tested:

- **The guards accept it.** `"2027-02-30"`, `"2027-04-31"`, `"2027-13-01"` and `"0000-01-01"` are all taken by the fact guard (a text fact needs only one letter or digit).
- **Closing it does not cure it.** The cast is evaluated before the fact's own dates are looked at. I closed the bad word on its second day and added a good one from that day: the lookup still raised 22008 ("date/time field value out of range") for every date the good word covers. A fact is never deleted or edited, so nothing done through the guards brings the area back. The way out is a migration by the owner with the guard lifted.
- **Whether it raises depends on the order of the rows.** With a good word recorded first (to 2026-12-01) and the bad one after it, a bill for 2026-11-15 answered and both reports ran; a bill for 2026-12-15 raised. With the bad word alone from 2026-10-01, a date before it starts (2026-09-30) raised as well. The search stops at the first row that fits and raises at the first bad row it meets on the way.
- **Both reports raise for the whole utility.** After the repair attempt, `sales_tax_premise_gaps` and `tax_levy_reference_gaps` both raised 22008 for the utility with a premise in that area, as `tally_app`. The reports are built so that one refusal does not end them; this one does. A premise in a city is not affected by the lookup, but the utility's reports are.

The error is also 22008, not the P0002 the contract tells the core to treat as "stop this bill".

Smallest fix, schema-side and additive: refuse the value when it is written, for example a check on `place_facts` for this fact kind that the value has the YYYY-MM-DD form and is a real date (built with `make_date` from its three parts, so a bad one is refused at the insert). Then the lookup's cast can never meet one. If that is left for later, add a known limit saying all four points above and that the repair is a migration, and one battery check with `2027-02-30`.

Related, smaller: the guard also accepts any real date. `"9999-12-31"` recorded from 2026-11-15 made the area answer on 2031-06-01, which defeats "the lists end with their quarter" for that area. That is the platform's own value and the next load would close it; a line in the rules of the load ("the date is the first day of the next quarter") is enough.

### S2. The contract does not say what a value error from the lookup means (**predicted**)

The contract lists P0002 as the refusal. If S1's check is not added, say that any error from `sales_tax_places_as_of` stops the bill, not only P0002. If the check is added, nothing to do.

## Notes

- **N1. Withdrawn, restored, superseded, expired: the lookup at real instants (the brief's first question).** Committed in order: T0; the word of Abbott's second area closed from 2026-11-15; T1; a new word from 2026-12-01 naming 2027-01-01; T2; a next-quarter load in one transaction (word closed at 2027-01-01, one district's list fact closed and another added from that day, successor naming 2027-04-01); T3. Asked as `tally_core` for nine dates at each instant:
  - at T0: answers 2026-10-01 to 2026-12-31, refused from 2027-01-01;
  - at T1: answers to 2026-11-14, refused from 2026-11-15 on, for every later date;
  - at T2: answers to 11-14, refused 11-15 to 11-30, answers 12-01 to 12-31, refused from 2027-01-01;
  - at T3: the same up to 12-31 with the old list, 2027-01-01 to 03-31 with the new list (the new district, not the old), refused on 2027-04-01.

  A bill read at T0 for a December date gets the list as then known, which is what "as known" means; nothing read at or after T1 does. The quarter's end held at every instant, including those before a close was recorded (**executed**).
- **N2. The next load done other ways (the brief's third question).** A successor added without closing the old word is refused (23P01, no overlap). A word closed late, at 2027-01-15 with its successor from that day, refuses 2027-01-01 to 01-14 and answers from 01-15: the old word's date stops it, so a late close leaves a gap of refusals, never a stale answer. A second close of a closed word is refused (23001). A word cannot be closed on its first day (the range check); closed from 2026-10-02 it answers on 10-01 only, as L15 now says. The one way I see to leave a short answer is the one the header now names: the word committed before a list fact. Nothing enforces that order; the sentence is the control (**executed**, the last **predicted** as in round three).
- **N3. My mutants** of `combined_area_list_known`, each run against the frozen battery on a fresh clone; first failing check in brackets: the date test dropped so any date-shaped word is good (K13); the close read raw and not as known (K15b); `<=` for `<` (K13); a non-date counts as known (K13b); the form test dropped so the cast meets "soon" (K13b, by the wrong SQLSTATE); the word's own dates not read (K2); the close never read (K15); the word's recorded-at not read (K14). K13 and K13b plant their values with the fact guard disabled, which is fine for "soon" and for an early date; the value the guard does not stop and the code does not survive is the one in S1, and no check plants it.
- **N4. The cast and other kinds of fact (the brief's second question).** The cast is inside the form test, so only a value of the date form reaches it. On a combined area the vocabulary admits three other kinds: the rate (a number), the list (a boolean) and nothing else that is text; neither can match the form. So the cast cannot meet another kind's value today. A later text fact kind opened to combined areas could, if it held date-shaped text and the plan tested the value before the fact code; S1's check would not cover that kind. A value with a trailing space, a leading space, a trailing newline, full-width digits, `2027-1-1`, `20270101` or `infinity` is accepted by the guard and counts as not known (refused, P0002). A boolean, a number, null and the empty string are refused by the guard (**executed**).
- **N5. The session's date style.** With `datestyle` set to `SQL, DMY` and to `German, YMD` the answers are the same (known on 2026-12-31, not on 2027-01-01): the stored form is read the same way whatever the session says (**executed**).
- **N6. As loaded.** 111 areas are known on 2026-12-31, none on 2027-01-01, none on 2026-09-30; Itasca's has no word. If the mirror lands on or after 2027-01-01, every premise in a combined area is refused from the first day (my round-three N5 stands): the first-quarter file is then the next piece of work.
- **N7. Wording (the brief's fourth question).** No file of the patch, the battery, the mutation script, the load rules, the contract draft or the design still names the old fact kind, says the word is a yes or no, or says it is born with its end. The area kind's description, both fact kinds' descriptions, the function comments and the refusal's hint all name the new kind (**executed**, by search).
- **N8. Roles.** `tally_app` and `tally_core` can only read `place_facts`; only the owner writes it, and the table has no row-level security. The withdrawal reads the same as the core and as the app: answer on the day before, P0002 from the day, and the premise listed as `area_list_not_known` (**executed**).
- **N9. My round-three items.** S1 (what "born with its end" locks) is answered by the redesign: the word can be withdrawn, said again, and an area closed inside the quarter (W1 to W8; reproduced in N1). S2 (the published-rate report after a quarter ends) is in the header's L3 and in the contract's last paragraph, with "never a missed one" now fenced to the areas. S3 (record the word with its list) is in the rules of the load. N9 (San Antonio is an example, not the rule) is in L11 and the contract.

## The brief's six questions

1. Every round-three finding is answered (N9). The answer to the blocking one opens one new thing: a text date can be a non-date that the guards accept (S1).
2. No path around the rules through roles, row-level security, the as-of instants, NULLs or a re-apply (N1, N2, N8). S1 is a way to break an area, not to get a wrong answer from it.
3. Nothing earlier patches had right is broken: the change is confined to the new fact kind, the load's own rows and one function; the battery passes and a re-apply after later changes is a no-op.
4. Tests: eight mutants of my own caught for the right reason (N3). One claim wider than its check: the brief's "one of that form that is no date raises" is checked nowhere, and its consequences are not known to the tests (S1).
5. Contract: nothing the schema contradicts. Unsaid: an error that is not P0002 (S2), only if S1's check is not added.
6. L1 to L15 do not block. L15 is now exact (executed in N2). A limit for S1 is missing if the check is not added.

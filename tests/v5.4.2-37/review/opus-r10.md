# v5.4.2-37 r10: review by Opus

**Verdict: ready.** Nothing blocking, nothing that should be fixed first. Both permanent notes are right, and the bankruptcy change does what r9's S1 asked for.

The brief's md5 and all 37 in its two tables match. I read none of the other reviewers' r10 files.

## B: blocking

None.

## S: should fix

None.

## Question 1: the two 7.45 rows and their notes

Read sentence by sentence, as stored in the clone, against `tac7-45.txt` (2)(D) and (4), `tac7-460.txt` and Kyle's answers of 2026-12-30.

| Sentence in the note | Source | Result |
|---|---|---|
| Notice and its 5 working days (C); days with no staff (F); debts (E); illness (H) | (4)(C), (F), (E), (H) | right |
| In force from 7.460's latest amendment, December 5, 2023 | `tac7-460.txt`, history note: "eff. 12/5/2023" | right |
| The pledge covers the amount pledged to the later day, the rest to the end of the billing period | Kyle, pledge answer 1 ($30 to the 30th, $70 to the 15th) | agrees |
| A short pledge protects nothing until made up or accepted (Kyle, 2026-12-02) | not in the sources named for this round; unchanged since r9 | not rechecked |
| Counted from the first working day after the bill becomes delinquent, the day after it is due | (4)(A), (C), (H); Kyle answer 1 | right |
| Due January 25, 2027; the five; first cut-off February 3; last medical request February 2 | Kyle answer 1 | right (dates executed) |
| **Changed:** the notice's five "allow the cut-off on the fifth working day after mailing", and the cut-off clears both | (4)(C) "at least five working days prior to the stated date"; Kyle answer 2 | right (executed: mailed January 26 or 27, both counts clear on February 3; mailed January 28, February 4) |
| A plan or a medical hold stops the notice too | Kyle answer 3 | right |
| A broken plan does not shorten the 20 days | (H); Kyle answer 5 | right |
| The freeze forecast is the high, at or below 32 F over the 24 hours after the cut-off | 7.460(b)(1); Kyle answer 4 | right |
| Inside a city 7.45 yields to the city's standards | opening paragraph | right |
| Small commercial: (C)'s plan is (2)(D)'s, for residential accounts | (2)(D) "delinquent residential accounts"; (4)(C) "pursuant to paragraph (2)(D)" | right |
| Small commercial: (H) and 7.460 name residential customers only | (H); 7.460(b)(1) to (3) | right |

The r9-to-r10 diff changes only that one phrase in each row; the terms are unchanged. The new table's key and columns are not in the diff.

## Question 2: the bankruptcy change

Executed on `rv37opus` after the battery's fixture, with a notice sent 12 days ago under a rule by which a bankruptcy stops a notice:

| Case | r10 |
|---|---|
| Recorded 60 days ago, still open | accepted (r9 refused) |
| Recorded one second before the sending / one second after | accepted / refused [R2p] |
| Recorded since the notice, still open; or recorded since and already ended | refused / refused |
| Recorded 60 days ago, ended before the notice, reopened since | refused |
| Recorded 60 days ago, ended and reopened, both since the notice | refused |
| Recorded 60 days ago, **ended one hour ago** | **accepted** (r9 refused; see N1) |
| A payment plan, or a military deployment, open for 60 days | refused / refused (unchanged) |

It no longer blocks an honest cut-off for as long as a court case is open. The exemption reaches only bankruptcies.

## Question 3: the definitions, and anything else

- **They agree with the code** (by reading): a hold's last day is the receipt day plus its days (R6f); `good_for` refuses only past the sending day plus its days (R2i); a notice's wait allows its last day (R2g, R3f); `day_of_month` compares as a first day; a window counted from the cut-off ranks a smaller count as more generous.
- **They agree with the examples** (by reading): Sealy, "delinquent on the 20th", is 21; Stinnett, "cut off on the 10th", is 10; Brenham, Brady and CPS count 0 from the due date; the Pennsylvania fixture, CPS and the standard setup use 0 from the cut-off.
- **Nothing else moved** (executed): the diff touches one refusal's words, the R2p query, one table comment, code comments, the header, the two notes, the seed's source hash and two function hashes. The nine seed lines and both schemas are embedded verbatim, and the law file's sha256 is the one the patch names.

## N: notes

- **N1. A bankruptcy open when the notice went out, and closed since, no longer spends it (executed).** This follows from the change. It is right for a bill from after the filing. For a debt the bankruptcy covered, the notice went out while collection was barred, and Kyle's answer 3 would ask for a new one. The header gives the core the question for a bankruptcy "already open when the notice went out". When this goes to the contracts, say that it includes one that has since ended.
- **N2. A bankruptcy recorded after a notice is decided but before it is mailed is also the core's (executed: one second before the sending is accepted).** Worth the same line in the contracts: check again when the letter goes out.
- **N3. The comment on the citing function still says "a payment plan or hold that stops a notice stood after [R2p]" (by reading).** It does not mention that an earlier bankruptcy is excepted. The header and the code comment do. A comment can be corrected later.
- **N4. Two day counts stay outside the comment (by reading):** the days after a heat advisory (CPS: 2), and the staffed day after. Their names say what they mean, and no Texas row uses the first.
- **N5. The balance test in battery-19 no longer fails by the calendar (executed).** It passes as frozen, and with 2026-12-31 moved back to 2026-12-29, which imitates running it after New Year.

## What was run

| Check | Result |
|---|---|
| Patch applied strictly to `rv37opus` and `rv37opusr` | clean |
| `battery-37-frozen-r10.sql` | 410 pass |
| `disconnect-37-frozen-r10.sh rv37opusr` | all legs pass |
| `terms-37.py` (live copy, identical to the frozen one) | 0 failures |
| `battery-19-for-37` | 172 pass; 172 with the date moved |
| `battery-24-for-37` | 355 pass |
| `battery-24-for-37` with the date moved | **not finished**: 287 passed, none failed, then I cancelled its conservation check (S4b) after more than 7 minutes, so this says nothing about S4b or what follows it |
| 10 bankruptcy and hold probes, rolled back | as in question 2 |

Not run: `mutations-37.py`, `ci.sh`, the other ported batteries. The probes write bankruptcies and plans as the battery does, with the enrollment triggers off. Both clones are dropped. Probe and logs: `/private/tmp/claude-501/s/442918085372/scratchpad/opus-r10/stay.sql`, `/private/tmp/claude-501/s/442918085372/scratchpad/opus-r10/stay.log`.

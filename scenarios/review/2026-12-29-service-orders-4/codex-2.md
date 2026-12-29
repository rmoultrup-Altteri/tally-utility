**Round 26 — ready.** Reviewed commit `ec70db9` against the round-25 open points. Static review; no files changed. Previously settled findings were not reopened.

| Round-25 open point | Status | Confirmation |
|---|---|---|
| **Fable B1, remaining portion — final and turn-off readings appear separately required** | **Fixed** | [SO 25](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:25) explicitly states that one reading serves both purposes when taken as the gas is turned off. This resolves SCN-0207’s apparent requirement for a second reading. |
| **Contradiction 1 — board-note items 2–3 omit the correction exceptions** | **Fixed** | [Item 2](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:175) now limits uniqueness to live consequences, excluding voided charges and replaced readings. [Item 3](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:176) permits a replacement reading without an order when no order brought it, including a clerk’s correction. Both now agree with the common rule. |
| **Contradiction 2 — blanket built protection for consumed readings** | **Fixed** | [SO 29](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:29) now distinguishes the built guard on currently `locked` or `void_released` readings from the proposed protection for every previously consumed reading. This matches [the SQL guard](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17149) and [SCN-0199(f)](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:74). |

**New contradictions introduced by this edit:** none found.

**Verdict: ready** within this narrow confirmation scope.
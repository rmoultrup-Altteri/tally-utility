The diff is mostly correct about status transitions, but needs qualifications around loads, outcomes, and due-date enforcement. References below are line numbers in [sql/tu.sql](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql); I checked the last definitions.

| Added claim | Verdict and SQL evidence |
|---|---|
| Entering pending from draft/held, or entering sent, is blocked by an open delivery exception; failure is an error. | **TRUE** — 17633–17646. |
| Since -34, sending requires a `communications` row of kind `bill`. | **TRUE**, specifically an original, not a copy. Projection also runs on outcomes of that original: 59870–59889; direct transition guard: 59903–59919. |
| Sending draft, held, or void bills is refused. | **TRUE**, including loads — 59660–59668. |
| Every sending is checked for open blocking exceptions. | **OVERSTATED** — the communication-level check excludes `is_load`: 59670–59677. The invoice gate still blocks a load that transitions to sent or first sets `sent_at`: 17633–17646. |
| Sending must carry `pdf_sha256` and not predate `first_issued_at`. | **OVERSTATED** — true for non-loads; loads skip both. The time comparison falls back to `created_at` when first issue is null: 59670–59689. |
| Projection moves only pending → sent; other issued statuses stay unchanged. | **TRUE** — 59829–59848. Copies do not project. |
| `sent_at` is written once, never subsequently changed or cleared. | **TRUE** — `coalesce(i.sent_at, v_first)` at 59847; direct changes refused at 59916–59919. |
| That timestamp always means the chronologically first sending. | **OVERSTATED** — it takes the earliest sending available when first populated, then stays frozen even if an earlier sending is recorded later: 59832–59847. |
| A direct write of sent or its timestamp is refused. | **TRUE** for insertion, transition into sent, or changing the timestamp; assigning existing values again is allowed: 59903–59919. |
| Direct sent → pending remains allowed and preserves `sent_at`. | **TRUE** — 59916–59927; the existing status guard prohibits returning to draft/held, not pending: 38643–38648. |
| A subsequent sending moves that pending bill back to sent. | **TRUE** — 59848, 59870–59879. An outcome for an existing original sending can also do this. |
| Resends and outcomes are rows “of the record,” with delivery counts derived from them. | **TRUE** if “record” means both tables; **FALSE** if it means `communications` alone. Outcomes occupy `communication_events`: 59742–59753. Attempts count original bill communications: 59832–59850. |
| Tests can insert pending and then record sending. | **TRUE** as a permitted fixture pattern — 59903–59914, 59848. Other issuance requirements still apply. |
| Mail defaults; electronic delivery needs consent after go-live. | **TRUE** for a new election, with grandfathered unchanged elections preserved: 60579–60612. |
| First issuance checks snapshot, arithmetic, bases, and class, and stamps first issue once. | **TRUE** — 16311, 21039–21085, 39673–39694, 19541–19564, 45309–45328, 20623–20634. |
| Sending is recorded outside invoice history; issue/hold/release are not automatically logged there; no issued event type exists. | **TRUE** — 59863–59890, 17591–17594. “Not recorded” should mean “not automatically recorded”; application-written history is supported: 3268. |
| Other issued-status changes run no issuance checks; held → draft remains allowed. | **TRUE**, subject to the separately stated void restrictions — 21044–21045, 39678–39679, 45312–45313, 38621–38622. |
| `invoice_due_date_as_of` supplies the effective due date, including the senior delay. | **TRUE** — starts from printed due date, requires recorded accepted proof, and takes the later qualifying law date: 63795–63820. |
| Since -35, lateness everywhere actually uses that reader. | **OVERSTATED** — 63824 specifies that contract, but `tu.sql` contains no executable callers of this function establishing universal adoption. |
| -35 represents due rules through law and tariff rows. | **TRUE** — 62970–63021, 63218–63250. |
| Those rows are of kind `days_after_issue`. | **FALSE** as a general statement — law kind is `payment_due`; tariff kind is `payment_due_tariff`. Tariff `due.kind` permits both `days_after_issue` and `day_of_month`: 62997, 62008, 62040–62080. |
| The database sets the printed due date from those rows at issue. | **OVERSTATED** — calculation belongs to the core when printing: 63021. SQL freezes the supplied date: 38666. |

Repeated claims in SCN-0193, SCN-0196(d), SCN-0197(e), and board items 3–5 inherit these verdicts.

Unchanged text needing attention:

- **OVERSTATED:** “Three places still read them” (`bills.md:14`, repeated at 172) is no longer exhaustive: -34’s sending validator and projection also inspect invoice status — SQL 59665, 59826–59848.
- **OVERSTATED:** “every reading below … [is] proposed” (`bills.md:76`) now needs to acknowledge the built effective-due-date component — SQL 63772–63824.
- I found no other unchanged sentence clearly made false specifically by -34/-35. The held-bill due-date calculation remains correctly assigned to the core.
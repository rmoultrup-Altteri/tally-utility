# Notices: source inventory and triage (money stream, 2026-12-21; patch -34)

The spec for the notices patch (wave 5, Ryan's 2026-11-02 order; -34 claimed 2026-12-21). Each row names its source and the rule that settles it. A shape is built only with a real source; one without is a recorded residual (memory `source-inventory-first-triage-by-rule`). Sources were read on 2026-12-21: GBM at `0a3c641` (HEAD = origin/main), `law/`, the scenarios clone, APPLICATION-CONTRACTS, DECISION-LOG, the board's notes, and live `tally` (through -33).

## 1. What exists today (live `tally`)

- **`dunning_events`** (append-only since -26): one row per collections step on a bill; `shutoff_notice_sent` and `reminder_sent` are notices. Since -26 a notice cites a live, eligible `collections_decisions` row (AC-61) and names its bill and the service it threatens. No channel, no content or template version, no delivery outcome, no language. -26's invariant pins this table (an added trigger is refused; a patch that changes it refills -26's manifest).
- **`bill_messages`**: bill copy with targeting, `effective_start/end`, `status` draft/active/archived, `approved_by/at`. Editable in place (only `set_updated_at`); no jurisdiction, no version, no language variant. A live CI-094 violation (GBM 3G-3H brief, lines 70-78).
- **Bills' delivery**: `invoices.delivery_method` (email/mail/both/portal_only/text_message), `sent_at`, `delivery_confirmed_at`, `delivery_failed_reason`, `delivery_attempts`, `pdf_url` (frozen at issue with its SHA-256, AC-39); `invoice_events` has `sent`, `held`, `released_from_hold`.
- **Customer**: `preferred_language` (en/es/vi/zh/ko/other), `billing_delivery_method` (dated in `customer_attribute_history`), `email`, `phone`; `customer_contacts` (billing, service, emergency, authorized_agent, property_manager, other). No accessibility format, no electronic-delivery consent record, no per-class preference.
- **`customer_interactions`**: the clerk's contact log (inbound and outbound calls, emails, walk-ins), freely updatable. Not a record of what was sent.
- **Notice stand-ins in other patches**: -33's lapse event carries `notice_ref` + `notice_sent_on` (-33 R3: "until the notices patch gives it a row to cite"); `escheatment_events.notice_method/notice_reference` (-23); `customer_tax_exemptions_renewal_due.notice_window_opened_on` (D-2026-09-04-04/05: "notice-sent tracking belongs to the communication-log work").
- **Disconnect visit** (`service_order_field_visits`, -26): arrival, captured meter, outcome, evidence refs, decision. No notice-left flag, no final read (CI-070's remainder).

## 2. Sources

| Source | What it says | Binds a city-owned system? |
|---|---|---|
| **CI-094** (GBM register 1648) + **A-17** (2611) | Regulated notices render from versioned templates: key, version, effective bracket, jurisdiction, notice type, approval (who, when), language and accessibility variants; **never edited in place**; the notice keeps its template version and rendered content or a reference. | Platform invariant |
| **CI-095** (1664) + **A-16** (2607) | Every customer-directed communication (bill, statement, dunning, disconnect, rate change, dispute response, program notice, third-party copy, system message) is logged per account: channel, time, template version, content or reference, language and format actually delivered, outcome (sent / bounced / delivered / returned) fed back from vendors. **No entry = legally not sent.** | Platform invariant |
| **CI-097** (1695) | Elected language and accessibility needs (paper required, large print, Braille, screen reader) honoured on every communication; wrong language or format = not served. | Platform invariant |
| **CI-088** (1545) + **Q-8** (2429) | Texas: disconnect notices, new-customer packet, annual rights notice in English and Spanish unless exempted for good cause; English-only without exemption = not served. Q-8: two-language standard + a per-utility exemption on file, no county table. | **No** (16 TAC §7.45; scenarios audit p-to-w 231, 246) |
| **CI-068** (1207) | Disconnect only after the jurisdiction's notice sequence, in order, with minimum elapsed times; each step's content, method and time configured per jurisdiction; steps recorded with content references; content changed mid-sequence is a named failure. | Sequence values: §7.45 only; the record: platform |
| **CI-070** (1240) | Every executed disconnect records the notice left at the premises (door hanger) with its content version. | Platform invariant |
| **CI-066** (1167) + Kyle **D-3** | A third party enrolled for notification is copied; the copy carries no obligation. D-3: the designee is a `customer_contacts` row. | Platform |
| **CI-093** (1633) | Every customer-directed communication must be reproducible (register 1638: the missing log makes this the weakest link). | Platform |
| **CI-096** (1679) | The as-delivered bill image kept (7 years, Kyle catalog). | Platform (bills) |
| **CI-135** (2332) | Print vendor's content-to-envelope match per bill; a mismatch is a PII breach with a statutory clock. | Platform; breach consequence with counsel |
| **CI-087** (1529), **CI-104** (1815), **CI-111** (1929) | Rate-change statement of intent with newspaper notice; reclassification triggers its tariff notice (30-day lead, Kyle D3C-5); bill template and rate engine change together. | CI-087: **No** (ch. 104, investor-owned); CI-104: tariff |
| **CI-060, CI-064, CI-065, CI-074, CI-075, CI-082, CI-085, CI-090** | Plan breach notified per tariff; copies stack; recertification flagged ahead of expiry; no dunning notice on a disputed amount; a re-run sends no duplicate notice; bankruptcy stops dunning notices; returned mail marked deceased is a trigger; a self-read postcard after two estimated months. | Mixed |
| **Kyle 5.1** (coda 4-7, 229-243) | §7.45 termination notice: US mail postage prepaid or hand delivery, ≥ 5 working days before the stated date, "Termination Notice" prominent. Record the method on the notice; the allowed values include email, portal and text so an unlawful send is still recorded. E-SIGN consent does not override a mailed termination notice. "Likely home: the comms substrate (A-16/A-17)." Recommended, not ruled: the mailing date (deposit, not receipt) starts the clock. | **No** (§7.45) |
| **Kyle R-3 / R-6** (coda 111-166) | Delivery preference elected, default mail; electronic delivery only with live consent (portal or confirmed email); withdrawal always succeeds and forces mail. | Platform |
| **Kyle K-06** (2026-10-15, 55) | A customer preference for an accessible format (large print, braille, language) and **a record of the format actually sent**. | Platform |
| **Kyle R-07** (2026-10-15, 33) | A lapse triggers a notice before protection ends (built in -33 as a reference + date). | Platform |
| **Kyle R-08** (2026-10-15, 35) | A death hold: collection notices stop; the review reminder is an internal exception, not a customer notice. | Platform |
| **Kyle D11-2** (wu5-wu6, 97) | A bill on an estimated read uses the estimated-bill template automatically; operators cannot override. | Platform |
| **Kyle catalog: returned mail** (de-review 335) | After N returned bills, flag the account and email the address on file. | Utility setting |
| **16 TAC §7.45** (scenarios `tac7-45.txt`) | Termination notice content (date, where and when to pay, emergency statement) (4)(C); new-customer packet in English and Spanish (2)(A)(vi); annual notice (2)(A)(vii); complaint result and record kept 1 year (2)(B); deferred-plan bold text (2)(D)(iii); meter-read postcard (6)(C); meter test time and result (7)(B)(iv). | **No** |
| **Util. Code ch. 182 / §7.45(2)(E)** | The 60+ due-date delay and its **yearly notice**; "utility" expressly includes a municipally owned one. | **Yes** (statute; Kyle 11-05 answers 18-19; pending) |
| ***Memphis Light v. Craft*** | Before a cutoff, notice of a way to protest to someone who can cancel it. | With counsel (AC-56) |
| **City tariffs** (`cast-sources/texas-city-gas-tariffs-2026-11-02.md`) | Sealy: ≥ 7 days' notice of termination, hearing before the office manager, appeal to council. Brady (reference): 5 days. Stinnett, Brenham: no notice step stated. Stinnett: certified mail $7 (a billed notice cost). Brenham: a deposit refund needs 12 months with **no disconnect notice** (a notice is a counted event). No city text on language, accessibility, medical or weather notices. | Tariff |
| **`law/`** | No notice rule kind. Dispute duties (`report_result`, `inform_complaint_route`) for Texas investor-owned; none for the silent-city default; a deposit `notice_days` guard shape; a PA fixture's `notice_issue` block. | Mixed |
| **AC-61, AC-62, AC-37, AC-22, AC-30, AC-39, AC-46** | A notice cites its decision and names bill and service; a waiting period counts from the later of the notice's date and the day it was recorded; dunning rows append-only; the day-60 carry is shown on the next bill. | Platform |
| **Ryan's rulings** | 2026-10-14: the line is posting, not mailing (a bill is owed once posted). 2026-11-22: the silent-city dispute default does **not** block a disconnection notice (K-14 asks Kyle about CI-074). 2026-12-16: a protection ends only by a recorded lapse after its notice. 2026-12-17: the core sends a bill the day it posts it, or holds it. | Platform |
| **Scenarios** | No notices family yet. Gaps the scenarios name: nothing records that a dispute duty was done (disputes.md 8; SCN-0170); a bill's first sending is not write-once, and sending, hold and release are not in its history (bills.md 171-178); a bounced or returned bill sent again has no record (bills.md 182); a death stops collection notices (SCN-0187); Pecan Flat's NSF certified letter (SCN-0084). | — |

## 3. Open questions found (not ours to settle)

- **Kyle (3G-3H brief, open):** whether bill consent and regulated-notice consent are one grant or two; whether a step completes on sending or on confirmed delivery (5.1 answers "mailing" for §7.45 termination notices only); hold or fall back to English when a language variant is missing; the channel vocabularies (coda item 8). **Kyle (domain 11):** the holiday calendar for working days. **K-25:** whether a bill's 15 days run from posting or sending. **K-14:** CI-074 vs the silent-city default on notices. **After a bounced pledge payment**, a fresh notice before disconnection resumes (SCN-0125 d).
- **Counsel:** *Craft*; CI-135's breach clock.

None blocks the record. Each is a value or a reading the core applies over it.

## 4. Triage

Rules used: schema represents, core evaluates; design permanent, record on change; launch scope is not architecture scope (§7.45 values are per-jurisdiction rows, never hard-coded); utility owns regulated values; storage, not entry or display; Kyle K-CCK (fail toward protection).

| CI / item | Live grade | Triage | Deciding rule |
|---|---|---|---|
| **CI-094** templates | GAP | **Build.** A utility's notice templates: key, notice type, version, effective bracket, approval (supervisor, when), language and format variants; a version is frozen once approved; a change is a new version. Jurisdiction binding = which law or tariff row the template answers (a reference), not a copy of the law. | CI-094/A-17; utility owns regulated values |
| **CI-095** communication log | PARTIAL | **Build.** One add-only row per communication sent to a customer (or a copy to a contact): type, channel, template version, language and format actually sent, a content hash or reference, recipient and address used, when recorded and when sent (written once); outcomes (delivered, bounced, returned) as add-only events. Subject links: bill, service location, collections decision, enrollment event, dispute. | CI-095/A-16; Kyle 5.1, K-06 |
| **CI-068** notice step content | PARTIAL | **Build the link:** a `shutoff_notice_sent` / `reminder_sent` step cites its communication row (content, channel, version). The sequence's days and order stay wave 7 rule data; working days wait for Kyle's calendar. -26's manifest is refilled. | CI-068; schema represents |
| **CI-070** notice left at disconnect | PARTIAL | **Build** the notice-left record on the visit as a communication row (channel hand delivery or door hanger, template version) the visit cites. The final read at disconnect: a reading row the visit cites. | CI-070; Kyle D9-1 |
| **CI-097, K-06** language and accessibility | PARTIAL | **Build:** the customer's accessible-format preference, dated (record on change); the language and format actually sent on each communication. Whether a wrong one is "not served" is the core's, per jurisdiction. | K-06; CI-097 |
| **Kyle R-3/R-6** electronic consent | — | **Build:** consent as an add-only record (granted how, when; withdrawn), so an electronic communication can be checked against a live grant by the core. Whether bills and regulated notices need separate grants is Kyle's (open); the record carries a scope. | R-3/R-6; design permanent |
| **CI-088** Texas bilingual | PARTIAL | Record only: the languages sent are on the log; the Spanish exemption is a utility-level record with its basis (Q-8). The duty itself is a §7.45 row (wave 7), not a city default. | Q-8; Texas munis outside GURA |
| **CI-066** copies to a third party | REP | Falls out: a copy is a log row naming the `customer_contacts` recipient and the original it copies. Routing rules stay the core's. | D-3 |
| **-33 R3**, escheat notice, exemption renewal | — | **Build the link:** a lapse event may cite its communication row (the reference + date stay valid for loaded history). Escheat and renewal notices: log rows; their existing columns are not touched (other patches' records). | -33 R3; D-2026-09-04-04 |
| **`bill_messages`** in place | (CI-094) | **Decide in design:** freeze an approved message (a change is a new row) or fold it into templates. | CI-094 |
| **Bills' sending** | (CI-095) | **The scope question (section 5).** | — |
| CI-093 | PARTIAL | Re-graded after the log exists. | — |
| CI-096 bill image, CI-135 print-mail | PARTIAL / GAP | **Not this patch** unless the bills scope (section 5) takes them: the image's retention and the vendor's match record. CI-135's breach consequence is counsel's. | Stopping rule |
| CI-087 rate-change SOI, CI-104 reclassification, CI-111 | GAP / PARTIAL | **Not this patch** (rates' tables; CI-087 is ch. 104, not cities). A reclassification notice can later be a log row. | Board ownership |
| Notice sequences, minimum days, holiday calendar (CI-068, CI-079) | — | **Wave 7** (rule data). | R-11 |
| Dispute duties done (SCN-0170) | — | Falls out partly: a result letter is a log row citing the dispute; a phone result is a `customer_interactions` entry. Whether the dispute record must cite it is -25's (a later patch). | — |
| Ch. 182 yearly notice, annual rights notice, new-customer packet | — | Log rows of a mass mailing (one row per customer, or a campaign with its recipients): **decide in design**. | — |

## 5. The scope question for Ryan

Bills are a communication (CI-095 lists them first), and the scenarios stream's bills note asks for the first sending to be write-once and for sending, hold and release to be in the bill's history. Either the log covers bills too, or this patch covers notices only and bills keep their own columns.

**Settled 2026-12-21 (Ryan, option 2 of 3): one record of everything sent, bills included** (DECISION-LOG 2026-12-21). A bill's first sending is fixed once from its first row; resends and outcomes are rows and events. The bill-status clean-up (paid, part paid, past due, written off read, not stored) stays its own patch. CI-096 (the bill image) and CI-135 (the print vendor's match record) are weighed in design as part of the bill's sending.

## 6. Pinned helpers and other streams

- `dunning_events` and `service_order_field_visits` are in -26's invariant: a new trigger or a changed pinned helper refills -26's manifest in the same patch.
- `customers` has no owner; the format preference and consent are new tables keyed to it (no change to `customers`).
- Patch number: **-34**, claimed on the board 2026-12-21.

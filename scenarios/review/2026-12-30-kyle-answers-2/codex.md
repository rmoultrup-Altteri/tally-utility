Reviewed both commits at HEAD against Kyle’s answers, Ryan’s freeze-margin ruling, the round-eight patch and plan, and targeted searches of the last definitions in `sql/tu.sql`. No database was run and no file was changed. I did not read other reviewers’ reports in the specified review folder.

**Blocking: none.**

**Should-fix**

1. **SCN-0124 (e) promises protection beyond what the short pledge covers.**  
   `scenarios/unmatched-cash-and-pledges.md:207` gives GP-06 an additional **$39.60 August bill**, due Sep 25. The replacement $30 pledge in `:221` covers part of July’s $47.80, but the conclusion says paying July’s remaining $17.80 means “nothing is cut off while the $30.00 is protected”—through Oct 26. Nothing says August’s bill was paid.

   Under `:217`, uncovered delinquent money can ground a cut-off after the billing period ends. August becomes delinquent Sep 26; its five working days are Sep 28–Oct 2, allowing a cut-off from **Mon Oct 5**, with sufficient notice. The $30 protection does not prevent that.

   **Fix:** explicitly assume August’s bill is paid on time, or limit the conclusion to a cut-off resting on July’s bill and describe August separately. The $17.80 notice and Oct 1 date themselves are correct.

2. **The handoff still tells money to omit the law citation, contradicting the revised scenario.**  
   `HANDOFF.md:108`, item 4, says a decision blocked by the margin “should not cite 7.460,” while also declaring items 2–4 met by round eight. But `scenarios/collections.md:75` now correctly describes two cited rows: Texas’s high and Gulf Plains’ low. Ryan’s ruling at `application/DECISION-LOG.md:11` puts the margin in the utility’s rule; it does not prohibit recording the applicable law alongside it. The patch expressly permits blocked decisions to cite what they found (`sql/v5.4.2-37-cutoffs.sql:3937`).

   **Fix:** say the decision must identify the utility’s margin as the blocking basis, rather than attribute that block to §7.460. Retain the applicable law citation.

**Nits**

3. **Finding 14 retains the pre-round-eight description of notice reuse.**  
   `scenarios/collections.md:218` says the erroneous notice “stays good for its 30 days” and refers to “finding 6 (iii),” which no longer exists. Round eight already rejects reuse after the replacement plan (`sql/v5.4.2-37-cutoffs.sql:3765`), as `scenarios/collections.md:146` acknowledges.

   Keep the genuine gap—the break and sending cannot be marked erroneous—but state that the replacement plan already makes that notice unusable.

4. **The freeze-margin decision remains simultaneously labelled Open and settled.**  
   `application/DECISION-LOG.md:25` calls its location Open; `:26` records its resolution. The correction is understandable, but changing the earlier label to “Previously open; resolved below” would make the current state unambiguous.

**Check 1 — Coverage of all nine answers**

All nine have homes; I found no orphaned answer or omitted substantive condition:

| Answer | Home |
|---|---|
| Delinquency count and medical-window endpoint | `collections.md:72` |
| Overlapping notice; medical requests until shut-off | `collections.md:73`, `:79`; `cast.md:172`, `:175` |
| Plan or medical hold cancels the notice | `collections.md:13`, `:78` |
| Forecast high versus margin low; preceding-day condition; two checks | `collections.md:14`, `:74–76` |
| Full medical hold despite broken plan; new notice | `collections.md:78` |
| Mailing/hand-delivery; returned before versus after shut-off | `collections.md:12`, `:81–82` |
| Payment/signature time; proof; wrongful cut-off; deposit; bounced check; year | `collections.md:98–100`, `:177`; `account-lifecycle.md:313` |
| Accepted short pledge’s two amounts and dates; customer informed | `unmatched-cash-and-pledges.md:221`, subject to finding 1 |
| Another bill’s notice survives only while its named date remains ahead | `unmatched-cash-and-pledges.md:245` |

K-29 correctly records the answers as folded. K-30 retains the separate unanswered plan questions; K-31 and K-32 remain open for their stated unresolved matters (`application/roadmap/decisions.json:70–73`).

**Check 2 — Superseded answers**

The operative scenarios and cast now use the corrected count, overlapping notice, medical acceptance until shut-off, high/low distinction, full medical hold, mailing-based notice, fresh notice after a plan, and wrongful-cut-off treatment for earlier payments or signatures.

The remaining stale descriptions are findings 2–4 above. Historical descriptions of the superseded answers are identified as historical, rather than presented as current rules.

**Check 3 — Recomputed figures and dates**

I independently counted weekdays with the mailing day included and the named day excluded, checked elapsed calendar days, and recomputed the money:

- **SCN-0233:** $15 + $32.80 + $27.20 = **$75.00**; 5% = **$3.75**; total **$78.75**. Delinquency Jan 26 gives Jan 27–29 and Feb 1–2 as the five working days; earliest cut-off **Feb 3**. Jan 26’s notice has sufficient time; Jan 27 also permits Feb 3, and Jan 28 permits Feb 4. Weather/closed-day alternatives correctly reach **Feb 8** and **Feb 16**, respectively **13** and **21** days after mailing.
- **Medical holds:** receipt Feb 2 gives **Feb 3–22**; receipt Feb 3 gives **Feb 4–23**. Feb 10’s installment has grace Feb 11–20. A new Feb 23 notice permits **Mar 2**. A replacement notice mailed Feb 2 permits **Feb 9**.
- **SCN-0234 (e2):** Jul 20 + 10 calendar days = **Fri Jul 30**, barred by Saturday closure; **Mon Aug 2** is correct. Jul 12 is Monday in **2027**.
- **SCN-0235:** January’s **$195.00 + $9.75 = $204.75**; less $54.75 leaves **$150.00**. The $140/$200/$70 allocation examples yield the stated balances. The changed Jun 28 notice and **Jul 5** date are correct under Gulf Plains’ stated holiday calendar.
- **SCN-0236:** grace Mar 20–29, breach **Mar 30**; the Mar 8 notice is **22 days** old. A Mar 30 replacement permits **Apr 6**. Apr 12–May 12 is **30 days**.
- **SCN-0217 (c):** $88.40 + $73.15 = **$161.55**; $250 − $161.55 = **$88.45**. Restoring $161.55 while leaving $88.45 refunded conserves the original deposit.
- **SCN-0124 (e):** $47.80 − $30 = **$17.80**. Sep 10 + 45 days = **Sun Oct 25**, moved to **Mon Oct 26**. Sep 24–30 contains five working days, permitting **Thu Oct 1**.
- **SCN-0125 (d):** Oct 26–30 contains five working days, permitting **Mon Nov 2**; that date remains ahead on the Oct 28 bounce.

No arithmetic or calendar error found in the changed examples. Finding 1 concerns an omitted outstanding debt.

**Check 4 — Built versus round eight versus core**

The principal distinctions are sound:

- Round eight supplies the delinquency-based terms, high-based law row and full medical hold (`sql/v5.4.2-37-cutoffs.sql:2994`).
- R2p rejects notices superseded by a plan or medical hold; R2q rejects returned notices (`:3765`, `:3779`).
- Working-day calculation and substantive eligibility judgments remain core responsibilities (`:64`). Recording a returned notice is distinct from actively recalling a crew.
- The mirrored visit guard checks the order’s current status (`sql/tu.sql:57727`), supporting the late-sync limitation in SCN-0234 (f).
- A plan’s recorded end takes effect on its recording day (`sql/tu.sql:58588`).
- Deposit restoration and a wrongful-cut-off marker remain implementation gaps, correctly identified in `collections.md:207`; the scenarios do not establish that these are built.

These are static verification conclusions, not database execution results.

**Check 5 — Interpretations and ownership**

The four highlighted readings are sound within the stated facts:

- **Plan signed after the five days:** explicitly labelled as the stream’s interpretation at `collections.md:148`, supported by the requirement for a new notice after protection, and implemented by R2p.
- **No top-up and retained deposit age:** explicitly distinguished from Kyle’s direct words at `account-lifecycle.md:313` and `DECISION-LOG.md:23`. Restoring the existing deposit rather than creating a new one supports both.
- **Bill-only check:** $57.05 suffices because Bluebonnet explicitly excludes a late penalty alone from cut-off grounds (`cast.md:178`). This is the example utility’s policy, not an added universal ruling.
- **Medical request after shut-off:** ordinary reconnection follows from acceptance ending at actual shut-off; a signed plan may replace payment under the separate reconnection answer (`collections.md:80`; source answer 4 in `kyle-decisions-2026-12-30-bills-fees-and-moving-out.md:14`).

I found no additional money or law question in these four readings that needs to be reopened. Existing tariff-specific uncertainties remain tracked in K-32.

**Verdict: not ready.** Correct the short-pledge conclusion and the contradictory handoff instruction; the remaining findings are editorial.
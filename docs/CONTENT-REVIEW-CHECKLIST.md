# Content review checklist (before each release)

A source's `editorialStatus` becomes `reviewedByAuthor` only after **a person** re-reads it. "checkedByAssistant" means an AI assistant compared the text with the live page; it is not a human review.

## Pass of 2026-12-08 (AI assistant re-read the live pages)
| Source | Status | Notes |
|---|---|---|
| ade-tin-foreign | checkedByAssistant | Routes include consulates, the Questura for permit applicants, and Revenue Agency offices. First applicants book in person. Duplicates can be requested online or at an office. |
| polito-fiscal-code | checkedByAssistant | Monday mornings by appointment via the Booking Tool. The listed closing time "12:00 AM" looks like a typo, so the app shows no hours. |
| polito-permits | checkedByAssistant | 2 copies of the passport data page + 2 copies of the visa and stamps, all on A4. 4 identical photos at fingerprinting. €30 postal + €70.46 e-permit + €16 stamp. Immigration Desk: immigration.desk@polito.it, Corso Castelfidardo 39. Patronato mentioned. |
| polizia-permit | checkedByAssistant | Italian-language page: 8 working days from entry; post-office route "in certain cases"; 4 photos. **Discrepancy:** it lists permit fees of €40 / €50 by duration and does not mention €70.46 or €30. The app attributes the cost example to PoliTO only. A person should resolve this. |
| polito-accommodation | checkedByAssistant | "free service to support international students and guests in finding housing". Email ufficiotorino@happacasa.it. EDISU Borsellino stays generally ≤ 1 month. No deposit/scam warning on the page, so the app's tip is labelled editorial. |
| asl-to-voluntary, asl-to-form | needsReview | Not re-read in this pass. |
| pisa-constitution | needsReview | Not re-read in this pass. Still no verified contact channel. |

## Every release
- [ ] Re-open every URL in `content-en.json` → `sources`; update `researchDate` and set `editorialStatus` honestly
- [ ] Resolve the Polizia vs PoliTO fee discrepancy before showing any fee
- [ ] "8 working days" wording is still in both permit sources
- [ ] PoliTO copy counts, A4, photos and "tax code if available" are unchanged
- [ ] Desk emails and the address are still listed on the cited pages; no opening hours are embedded
- [ ] ASL: registration start, 31 December end, not divisible, not retroactive, €700 category
- [ ] PISA: still "to be confirmed"; no invite link or endorsement
- [ ] Rehearsal is still labelled an authored scenario, not a transcript
- [ ] Glossary explanations still match the related sources
- [ ] All copy is English; no generated legal or procedural text
- [ ] `ContentIntegrity` tests pass

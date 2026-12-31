# Memory decay corpus

This file documents the analytical corpus used in the memory-decay case study in the *Theory Discourse Analysis* project.

The final corpus contains 291 articles published between 1958 and 2023, together with bibliographic metadata, human consensus classifications, and LLM-generated classifications.

---

## Corpus description

The corpus comprises peer-reviewed scientific articles that substantively engage with memory-decay theory in human memory research. Articles were identified through bibliographic searches, followed by deduplication, relevance screening, and manual review.

The goal is to characterize how memory-decay theory is evaluated and used within scientific discourse, rather than to assess its empirical validity.

---

## Variables

Each row corresponds to one article. The analytical dataset includes:

- `ID`: Unique article identifier
- `title`: Article title
- `year`: Publication year
- `author`: Article authors
- `abstract`: Article abstract used for stance classification
- `rater1_rating`: Final human consensus classification
- `rater2_rating`: Final human consensus classification
- `AI_rating`: LLM-generated stance classification
- `rater1_2_rationale`: Field reserved for classification rationales; unpopulated in the analytical CSV

---

## Classification categories

The four mutually exclusive stance categories are:

- `support`: Explicit support
- `against`: Opposition
- `tacit_acceptance`: Tacit acceptance
- `ambiguous`: Ambiguous engagement

Classification definitions, decision rules, and coding procedures are documented in the accompanying manuscript and supplementary materials.

---

## Classification procedure

Two human raters independently classified article abstracts using the predefined codebook. Disagreements were resolved through discussion to establish consensus classifications.

The two human rating columns in the final dataset contain identical post-discussion consensus labels and should not be used to calculate independent human interrater reliability.

LLM-generated classifications were compared with human consensus classifications. All substantive and temporal analyses were based on the human consensus labels.

---

## Notes

The dataset supports reproducibility of the reported analyses and provides a proof of concept for discourse-based measurement of theory reception.

Full-text articles and intermediate parsed representations are not distributed.

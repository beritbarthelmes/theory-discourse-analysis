# Scripts

This directory contains the analysis pipeline for the *Theory Discourse Analysis* project.

Scripts are organized sequentially to reflect the workflow from literature retrieval and relevance screening to stance classification, statistical analysis, and visualization.

The final memory-decay case study is based on 291 articles published between 1958 and 2023.

---

## Directory Structure

- `01_search/`  
  Query construction and literature retrieval metadata (e.g., PubMed and EBSCOhost exports).

- `02_download/` *(not included in public version)*  
  Helpers for downloading full texts (e.g., PDFs).  
  Omitted from the public repository due to copyright restrictions.

- `03_parse_xml/`  
  XML parsing and metadata reconstruction.

- `04_relevance_filter/`  
  LLM-assisted relevance screening using predefined inclusion and exclusion criteria.

- `05_extract_text/`  
  Extraction of article text and paragraph-level units from XML as part of the original workflow.

- `06_stance_classification/`  
  LLM-assisted stance classification, including earlier paragraph-level approaches and the final abstract-based classification procedure.

- `07_visualization/`  
  Statistical analyses, descriptive summaries, classification agreement, temporal distributions, and visualizations of theory reception for the final 291-article corpus.

- `notebooks/`  
  Exploratory and legacy notebooks used during development. These are retained for transparency but are not required to reproduce the final analyses.

---

## Reproducing the Final Analyses

The final substantive analyses use human consensus classifications established by two human raters following independent classification and discussion of disagreements.

LLM-generated classifications are retained for agreement assessment and are not used as the primary source for temporal analyses.

The final analysis script generates:

- Data quality checks
- Human consensus–LLM classification agreement
- Overall stance distributions
- Temporal stance distributions
- Tacit acceptance among affirmative articles
- Descriptive 95% Wilson confidence intervals
- Classification confusion matrices
- Manuscript tables and figures
- A consolidated CSV containing the numerical results

The final analyses can be reproduced from the screened 291-article dataset without repeating the earlier literature retrieval or LLM classification steps.

---

## Notes on Reproducibility

- Scripts assume local directory paths as documented in the main `README.md`.
- Generated results are written to the designated output directory.
- API-dependent steps require user-provided credentials.
- The final statistical analyses do not require API access.
- Full texts and PDFs are intentionally excluded from the public repository.
- Earlier scripts and notebooks document the development of the methodology but do not necessarily correspond to the final analytical corpus.

For details on variables, coding schemes, and analytic decisions, see the manuscript, supplementary materials, and documentation in `manifests/`.

# Theory discourse analysis: final 291-article corpus

# Install packages if needed:
# install.packages(c(
#   "dplyr", "tidyr", "stringr",
#   "ggplot2", "readr", "scales", "tibble", "flextable"
# ))

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(stringr)
  library(ggplot2)
  library(readr)
  library(scales)
  library(tibble)
})

# 1. Settings

# Use the final 291-article consensus CSV.
INPUT_FILE <- "CONSENSUSrater1rater2_GPT.csv"
OUT <- "Scientometrics_results_291"

# Set TRUE to export individual CSVs as well.
EXPORT_COMPONENT_CSVS <- FALSE

write_component_csv <- function(x, file, ...) {
  if (EXPORT_COMPONENT_CSVS) readr::write_csv(x, file, ...)
  invisible(x)
}

# Use human consensus for the main analyses.
PRIMARY_SOURCE <- "Rater1"

YEAR_MIN <- 1958L
YEAR_MAX <- 2023L

# 340 articles screened; 49 excluded.
EXPECTED_N <- 291L

# Check the final corpus and labels. Independent ratings are not included.
HUMAN_RATINGS_VERIFIED <- TRUE
RECORDS_VERIFIED <- TRUE
CODEBOOK_VERIFIED <- TRUE

# Minimum sample size for the conditional figure.
MIN_AFFIRMATIVE_N <- 5L

# Stance categories
CODEBOOK <- c(
  "ambiguous" = "Ambiguous engagement",
  "against" = "Opposition",
  "support" = "Support",
  "tacit_acceptance" = "Tacit acceptance"
)

STANCE_LEVELS <- c(
  "Opposition",
  "Ambiguous engagement",
  "Support",
  "Tacit acceptance"
)

STANCE_COLORS <- c(
  "Opposition" = "#BD5960",
  "Ambiguous engagement" = "#8E99A6",
  "Support" = "#148D9D",
  "Tacit acceptance" = "#7657B1"
)

if (!file.exists(INPUT_FILE)) {
  if (interactive()) {
    INPUT_FILE <- file.choose()
  } else {
    stop("Input CSV file not found. Put CONSENSUSrater1rater2_GPT.csv in the working directory, or supply its full path.")
  }
}

dir.create(
  OUT,
  showWarnings = FALSE,
  recursive = TRUE
)

DRAFT <- !all(
  HUMAN_RATINGS_VERIFIED,
  RECORDS_VERIFIED,
  CODEBOOK_VERIFIED
)

TAG <- if (DRAFT) {
  "PROVISIONAL / verify coding provenance"
} else {
  "Confirmed final consensus dataset"
}

# 2. Load and prepare data

raw <- readr::read_csv(
  INPUT_FILE,
  show_col_types = FALSE
)

names(raw) <- sub("^\uFEFF", "", names(raw))

# Required input columns
required <- c(
  "ID", "title", "year", "author", "abstract",
  "rater1_rating", "rater2_rating", "AI_rating"
)

missing_columns <- setdiff(required, names(raw))
if (length(missing_columns) > 0) {
  stop("Missing columns: ", paste(missing_columns, collapse = ", "))
}

# Check sample size.
if (nrow(raw) != EXPECTED_N) {
  stop("Expected ", EXPECTED_N, " articles, but found ", nrow(raw),
       ". Check INPUT_FILE: the older CSV has the same filename but more rows.")
}

# Check renumbered article IDs.
if (anyNA(raw$ID) ||
    !identical(as.integer(raw$ID), seq_len(EXPECTED_N))) {
  stop("The 291 input article IDs must be consecutive integers from 1 to 291.")
}

# Publication year

parse_year <- function(x) {
  suppressWarnings(as.integer(as.character(x)))
}

# Clean and label stance categories.

clean_code <- function(x) {
  
  z <- tolower(trimws(as.character(x)))
  
  z[
    is.na(x) |
      z %in% c("", "na", "n/a", "?", "repeated")
  ] <- NA_character_
  
  z
}

label_code <- function(x) {
  
  factor(
    unname(CODEBOOK[clean_code(x)]),
    levels = STANCE_LEVELS
  )
}

# Prepare data

records <- raw %>%
  mutate(
    record_id = as.character(ID),
    year = parse_year(year),
    title_key = str_squish(tolower(as.character(title))),
    Rater1 = label_code(rater1_rating),
    Rater2 = label_code(rater2_rating),
    GPT = label_code(AI_rating),
    
    # Human rating columns contain consensus labels, not independent ratings.
    consensus_mismatch =
      is.na(Rater1) | is.na(Rater2) |
      as.character(Rater1) != as.character(Rater2),
    
    duplicate_id =
      !is.na(record_id) &
      (duplicated(record_id) | duplicated(record_id, fromLast = TRUE)),
    
    duplicate_title =
      !is.na(title_key) & title_key != "" &
      (duplicated(title_key) | duplicated(title_key, fromLast = TRUE)),
    
    unrecognized_rater1 =
      !is.na(clean_code(rater1_rating)) & is.na(Rater1),
    
    unrecognized_rater2 =
      !is.na(clean_code(rater2_rating)) & is.na(Rater2),
    
    unrecognized_gpt =
      !is.na(clean_code(AI_rating)) & is.na(GPT),
    
    abstract_missing =
      is.na(abstract) |
      !nzchar(trimws(as.character(abstract))),
    
    missing_year = is.na(year),
    year_outside_scope =
      !is.na(year) & (year < YEAR_MIN | year > YEAR_MAX)
  )

# Check that human consensus labels match.
if (any(records$consensus_mismatch)) {
  stop("Rater 1 and Rater 2 are not identical in every record: verify the CSV.")
}

# 3. Data quality checks

quality <- tibble(
  issue = c(
    "input_rows", "unique_nonmissing_record_ids",
    "rows_with_duplicate_ids", "rows_with_duplicate_titles",
    "missing_publication_year", "year_outside_scope",
    "unrecognized_rater1_code", "unrecognized_rater2_code",
    "unrecognized_gpt_code", "missing_rater1_labels",
    "missing_gpt_labels", "human_consensus_mismatches",
    "missing_abstracts"
  ),
  value = c(
    nrow(records), n_distinct(records$record_id, na.rm = TRUE),
    sum(records$duplicate_id), sum(records$duplicate_title),
    sum(records$missing_year), sum(records$year_outside_scope),
    sum(records$unrecognized_rater1), sum(records$unrecognized_rater2),
    sum(records$unrecognized_gpt), sum(is.na(records$Rater1)),
    sum(is.na(records$GPT)), sum(records$consensus_mismatch),
    sum(records$abstract_missing)
  )
)

write_component_csv(quality, file.path(OUT, "QA_summary.csv"))
# Stop if the final corpus contains invalid or missing records.
if (any(records$duplicate_id | records$duplicate_title |
        records$missing_year | records$year_outside_scope |
        records$abstract_missing | is.na(records$GPT) |
        is.na(records$Rater1) | is.na(records$Rater2))) {
  stop("The final corpus has missing/invalid data or duplicates. Inspect quality before analysis.")
}

records %>%
  filter(duplicate_id | duplicate_title) %>%
  select(record_id, title, year, rater1_rating, rater2_rating,
         AI_rating, duplicate_id, duplicate_title) %>%
  write_component_csv(file.path(OUT, "QA_duplicate_articles_review.csv"))

records %>%
  filter(duplicate_id | duplicate_title | missing_year | year_outside_scope |
           unrecognized_rater1 | unrecognized_rater2 | unrecognized_gpt |
           abstract_missing) %>%
  select(record_id, title, year, rater1_rating, rater2_rating,
         AI_rating, duplicate_id, duplicate_title,
         missing_year, year_outside_scope,
         unrecognized_rater1, unrecognized_rater2, unrecognized_gpt,
         abstract_missing) %>%
  write_component_csv(file.path(OUT, "QA_flagged_rows.csv"))

if (any(records$duplicate_id | records$duplicate_title)) {
  warning("Duplicate article IDs/titles found; records were not removed.")
}

if (RECORDS_VERIFIED &&
    any(records$duplicate_id | records$duplicate_title |
        records$missing_year | records$year_outside_scope)) {
  stop("Resolve article ID/title or publication-year problems first.")
}

if (HUMAN_RATINGS_VERIFIED &&
    any(is.na(records$Rater1) | is.na(records$Rater2) |
        records$consensus_mismatch)) {
  stop("Missing or inconsistent human consensus classifications.")
}

if (CODEBOOK_VERIFIED &&
    any(records$unrecognized_rater1 | records$unrecognized_rater2 |
        records$unrecognized_gpt)) {
  stop("Unrecognized rating labels remain.")
}

# 4. Human consensus and GPT agreement

# This comparison does not estimate independent interrater reliability.

kappa_pair <- function(df, source_a, source_b) {
  a <- as.character(df[[source_a]])
  b <- as.character(df[[source_b]])
  ok <- !is.na(a) & !is.na(b)
  
  tab <- table(
    factor(a[ok], levels = STANCE_LEVELS),
    factor(b[ok], levels = STANCE_LEVELS)
  )
  
  n <- sum(tab)
  if (n == 0) {
    return(tibble(comparison = paste(source_a, "vs", source_b),
                  n = 0L, agreement = NA_real_, kappa = NA_real_))
  }
  
  observed <- sum(diag(tab)) / n
  expected <- sum(rowSums(tab) * colSums(tab)) / n^2
  kappa <- if (expected >= 1) NA_real_ else (observed - expected) / (1 - expected)
  
  tibble(comparison = paste(source_a, "vs", source_b),
         n = n, agreement = observed, kappa = kappa)
}

reliability <- kappa_pair(records, "Rater1", "GPT")
write_component_csv(reliability, file.path(OUT, "DIAGNOSTIC_Rater1_GPT_agreement.csv"))

confusion_counts <- records %>%
  transmute(Rater1 = as.character(Rater1), GPT = as.character(GPT)) %>%
  filter(!is.na(Rater1), !is.na(GPT)) %>%
  count(Rater1, GPT, name = "n")
write_component_csv(confusion_counts, file.path(OUT, "DIAGNOSTIC_confusion_Rater1_GPT.csv"))

# 5. Overall stance distributions

sources <- c("Rater1", "GPT")

stance_table <- bind_rows(
  lapply(sources, function(source) {
    tab <- records %>%
      filter(!is.na(.data[[source]])) %>%
      count(stance = .data[[source]], .drop = FALSE, name = "n")
    
    if (sum(tab$n) == 0) return(NULL)
    
    tab %>%
      mutate(source = source, N = sum(n), percent = 100 * n / N) %>%
      select(source, stance, n, N, percent)
  })
)

write_component_csv(stance_table, file.path(OUT, "Table1_stance_by_source.csv"))

# 6. Prepare temporal data

if (!identical(PRIMARY_SOURCE, "Rater1")) {
  stop("Main analyses must use human consensus. Set PRIMARY_SOURCE to Rater1.")
}

if (all(is.na(records[[PRIMARY_SOURCE]]))) {
  stop(
    "No available ratings for PRIMARY_SOURCE."
  )
}

analysis_data <- records %>%
  transmute(
    record_id,
    title,
    year,
    
    stance = factor(
      as.character(.data[[PRIMARY_SOURCE]]),
      levels = STANCE_LEVELS
    )
  ) %>%
  filter(
    !is.na(year),
    year >= YEAR_MIN,
    year <= YEAR_MAX,
    !is.na(stance)
  )

if (nrow(analysis_data) == 0) {
  stop("No eligible classified articles.")
}

# Aggregate by time period.

summarize_period <- function(df, width, anchor) {
  
  df %>%
    mutate(
      period_start =
        anchor +
        width * floor((year - anchor) / width)
    ) %>%
    count(
      period_start,
      stance,
      name = "n"
    ) %>%
    tidyr::complete(
      period_start,
      
      stance = factor(
        STANCE_LEVELS,
        levels = STANCE_LEVELS
      ),
      
      fill = list(n = 0L)
    ) %>%
    group_by(period_start) %>%
    mutate(
      N = sum(n),
      
      prop = if_else(
        N > 0,
        n / N,
        NA_real_
      ),
      
      pct = 100 * prop
    ) %>%
    ungroup() %>%
    arrange(period_start, stance)
}

# Decades

decades <- summarize_period(
  analysis_data,
  10L,
  1950L
) %>%
  mutate(
    period = paste0(period_start, "s")
  )

# Five-year intervals

five_years <- summarize_period(
  analysis_data,
  5L,
  1955L
) %>%
  mutate(
    period = paste0(
      period_start,
      "-",
      period_start + 4L
    )
  )

# Annual counts

annual <- analysis_data %>%
  count(
    year,
    stance,
    name = "n"
  ) %>%
  tidyr::complete(
    year = seq(YEAR_MIN, YEAR_MAX),
    
    stance = factor(
      STANCE_LEVELS,
      levels = STANCE_LEVELS
    ),
    
    fill = list(n = 0L)
  )

write_component_csv(
  decades,
  file.path(OUT, "DATA_decade_proportions.csv")
)

write_component_csv(
  five_years,
  file.path(OUT, "DATA_fiveyear_proportions.csv")
)

write_component_csv(
  annual,
  file.path(OUT, "DATA_annual_absolute_counts.csv")
)

# 7. Stance by decade

trend_table <- decades %>%
  mutate(
    cell = sprintf(
      "%d (%.1f%%)",
      n,
      pct
    )
  ) %>%
  select(
    period_start,
    period,
    N,
    stance,
    cell
  ) %>%
  pivot_wider(
    names_from = stance,
    values_from = cell
  ) %>%
  arrange(period_start) %>%
  select(-period_start)

write_component_csv(
  trend_table,
  file.path(
    OUT,
    "Table2_decade_stance_n_percent.csv"
  )
)

# 8. Tacit acceptance among affirmative articles

# Tacit share = tacit acceptance / (support + tacit acceptance).

tacit_indicator <- decades %>%
  filter(
    as.character(stance) %in% c(
      "Support",
      "Tacit acceptance"
    )
  ) %>%
  select(
    period_start,
    period,
    stance,
    n,
    N
  ) %>%
  pivot_wider(
    names_from = stance,
    values_from = n,
    values_fill = 0
  ) %>%
  mutate(
    affirmative_n =
      Support + `Tacit acceptance`,
    
    tacit_n = `Tacit acceptance`,
    
    tacit_conditional = if_else(
      affirmative_n > 0,
      tacit_n / affirmative_n,
      NA_real_
    ),
    
    tacit_overall = if_else(
      N > 0,
      tacit_n / N,
      NA_real_
    )
  )

# Wilson confidence intervals

wilson <- function(k, n, z = qnorm(.975)) {
  
  p <- ifelse(
    n > 0,
    k / n,
    NA_real_
  )
  
  center <- (
    p + z^2 / (2 * n)
  ) / (
    1 + z^2 / n
  )
  
  half <- z * sqrt(
    p * (1 - p) / n +
      z^2 / (4 * n^2)
  ) / (
    1 + z^2 / n
  )
  
  tibble(
    lower = pmax(0, center - half),
    upper = pmin(1, center + half)
  )
}

tacit_indicator <- bind_cols(
  tacit_indicator,
  
  wilson(
    tacit_indicator$tacit_n,
    tacit_indicator$affirmative_n
  )
) %>%
  mutate(
    show_interval =
      affirmative_n >= MIN_AFFIRMATIVE_N
  )

write_component_csv(
  tacit_indicator,
  file.path(
    OUT,
    "Table3_tacit_acceptance_indicator.csv"
  )
)

# 9. Figure style and export

pub_theme <- function() {
  
  theme_minimal(
    base_size = 12,
    base_family = "sans"
  ) +
    theme(
      panel.grid.minor = element_blank(),
      
      panel.grid.major.x = element_blank(),
      
      panel.grid.major.y = element_line(
        color = "#E4E9EE",
        linewidth = 0.35
      ),
      
      axis.text = element_text(
        color = "#334155"
      ),
      
      axis.title = element_text(
        color = "#243447"
      ),
      
      plot.title = element_text(
        face = "bold",
        color = "#182736",
        size = 15
      ),
      
      plot.subtitle = element_text(
        color = "#506074",
        size = 10.5
      ),
      
      plot.caption = element_text(
        color = "#657387",
        hjust = 0,
        size = 8.3
      ),
      
      legend.position = "bottom",
      
      legend.title = element_blank(),
      
      plot.margin = margin(
        14, 18, 12, 14
      )
    )
}

manual_colors <- function() {
  
  scale_color_manual(
    values = STANCE_COLORS,
    breaks = STANCE_LEVELS,
    drop = FALSE
  )
}

manual_fills <- function() {
  
  scale_fill_manual(
    values = STANCE_COLORS,
    breaks = STANCE_LEVELS,
    drop = FALSE
  )
}

plot_note <- paste0(
  "Source: human consensus (Rater 1) article labels. ", TAG,
  ". No duplicate removal or missing-value imputation."
)

# Save figures as PDF, PNG and TIFF.

save_figure <- function(
    p,
    name,
    width = 10,
    height = 6
) {
  
  for (ext in c("pdf", "png", "tiff")) {
    
    file <- file.path(
      OUT,
      paste0(
        if (DRAFT) "DRAFT_" else "",
        name,
        ".",
        ext
      )
    )
    
    args <- list(
      filename = file,
      plot = p,
      width = width,
      height = height,
      units = "in",
      bg = "white"
    )
    
    if (ext != "pdf") {
      args$dpi <- 320
    }
    
    if (ext == "tiff") {
      args$compression <- "lzw"
    }
    
    do.call(ggsave, args)
  }
}

# 10. Stance composition by decade

decade_totals <- decades %>%
  distinct(
    period_start,
    period,
    N
  )

p1 <- ggplot(
  decades,
  
  aes(
    x = factor(
      period,
      levels = unique(period)
    ),
    
    y = prop,
    fill = stance
  )
) +
  
  geom_col(
    width = 0.77,
    color = "white",
    linewidth = 0.45
  ) +
  
  geom_text(
    data = decade_totals,
    
    aes(
      x = factor(
        period,
        levels = unique(decades$period)
      ),
      
      y = 1.045,
      label = paste0("n=", N)
    ),
    
    inherit.aes = FALSE,
    size = 3,
    color = "#526171"
  ) +
  
  manual_fills() +
  
  scale_y_continuous(
    labels = percent_format(accuracy = 1),
    breaks = seq(0, 1, 0.2)
  ) +
  
  coord_cartesian(
    ylim = c(0, 1.13),
    clip = "off"
  ) +
  
  labs(
    title = "Theory reception across publication decades",
    
    subtitle = paste(
      "Memory-decay literature |",
      "Support, opposition, ambiguity, tacit acceptance"
    ),
    
    x = "Publication decade",
    
    y = "Share of classified articles",
    
    caption = paste(
      "Percentages are conditional on classified articles",
      "within each decade.",
      plot_note
    )
  ) +
  
  pub_theme()

print(p1)

save_figure(
  p1,
  "Figure1_decade_stance_composition"
)

# 11. Tacit share by decade

tacit_plot <- tacit_indicator %>%
  filter(show_interval)

p2 <- ggplot(
  tacit_plot,
  
  aes(
    x = period_start + 5,
    y = tacit_conditional
  )
) +
  
  geom_line(
    linewidth = 1.05,
    color = STANCE_COLORS[["Tacit acceptance"]]
  ) +
  
  geom_errorbar(
    aes(
      ymin = lower,
      ymax = upper
    ),
    
    width = 1,
    linewidth = 0.5,
    color = STANCE_COLORS[["Tacit acceptance"]]
  ) +
  
  geom_point(
    size = 3,
    shape = 21,
    fill = "white",
    color = STANCE_COLORS[["Tacit acceptance"]],
    stroke = 1.2
  ) +
  
  geom_text(
    aes(
      label = paste0(
        "n=",
        affirmative_n
      )
    ),
    
    vjust = -1.65,
    size = 3,
    color = "#445569"
  ) +
  
  scale_y_continuous(
    labels = percent_format(accuracy = 1),
    breaks = seq(0, 1, 0.2)
  ) +
  
  scale_x_continuous(
    breaks = seq(1960, 2020, 10)
  ) +
  
  coord_cartesian(
    ylim = c(0, 1.08)
  ) +
  
  labs(
    title = "Tacit acceptance among affirmative theory uses",
    
    subtitle = paste(
      "Tacit acceptance /",
      "(explicit support + tacit acceptance), by decade"
    ),
    
    x = "Publication decade (midpoint)",
    
    y = "Share classified as tacit acceptance",
    
    caption = paste0(
      "Error bars: descriptive 95% Wilson intervals. ",
      "Decades with fewer than ",
      MIN_AFFIRMATIVE_N,
      " affirmative articles omitted from figure.\n",
      "This does not measure theoretical correctness ",
      "or population-wide consensus. ",
      plot_note
    )
  ) +
  
  pub_theme()

if (nrow(tacit_plot) > 0) {
  
  print(p2)
  
  save_figure(
    p2,
    "Figure2_tacit_within_affirmative",
    10,
    6.3
  )
}

# 12. Supplementary figure S1: Five-year proportions

pS1 <- ggplot(
  five_years,
  
  aes(
    x = period_start + 2,
    y = prop,
    color = stance,
    group = stance
  )
) +
  
  geom_line(
    linewidth = 1,
    na.rm = TRUE
  ) +
  
  geom_point(
    size = 2.6,
    shape = 21,
    fill = "white",
    stroke = 1.1,
    na.rm = TRUE
  ) +
  
  manual_colors() +
  
  scale_y_continuous(
    labels = percent_format(),
    breaks = seq(0, 1, 0.2)
  ) +
  
  scale_x_continuous(
    breaks = seq(1960, 2020, 10)
  ) +
  
  coord_cartesian(
    ylim = c(0, 1)
  ) +
  
  labs(
    title = "Temporal stance proportions",
    
    subtitle = paste(
      "Five-year intervals |",
      "Equal-sized points, no smoothing"
    ),
    
    x = "Publication year (five-year bin midpoint)",
    
    y = "Within-bin proportion",
    
    caption = paste(
      "Equal-sized markers do not remove unequal",
      "sample sizes between bins.",
      plot_note
    )
  ) +
  
  pub_theme()

print(pS1)

save_figure(
  pS1,
  "FigureS1_fiveyear_equal_points"
)

# 13. Supplementary figure S2: Five-year counts

pS2 <- ggplot(
  five_years,
  
  aes(
    x = factor(
      period,
      levels = unique(period)
    ),
    
    y = n,
    fill = stance
  )
) +
  
  geom_col(
    width = 0.78,
    color = "white",
    linewidth = 0.3
  ) +
  
  manual_fills() +
  
  scale_y_continuous(
    breaks = pretty_breaks(7),
    expand = expansion(
      mult = c(0, 0.07)
    )
  ) +
  
  labs(
    title = "Absolute article counts by stance",
    
    subtitle = paste(
      "Five-year intervals |",
      "Differences in publication volume"
    ),
    
    x = "Publication interval",
    
    y = "Articles (n)",
    
    caption = plot_note
  ) +
  
  pub_theme() +
  
  theme(
    axis.text.x = element_text(
      angle = 45,
      hjust = 1
    )
  )

print(pS2)

save_figure(
  pS2,
  "FigureS2_fiveyear_raw_counts",
  11,
  6
)

# 14. Supplementary figure S3: Annual counts

pS3 <- ggplot(
  annual,
  
  aes(
    x = year,
    y = n,
    color = stance
  )
) +
  
  geom_line(
    linewidth = 0.83
  ) +
  
  facet_wrap(
    ~stance,
    ncol = 2,
    scales = "fixed"
  ) +
  
  manual_colors() +
  
  scale_x_continuous(
    breaks = seq(1960, 2020, 20)
  ) +
  
  scale_y_continuous(
    breaks = pretty_breaks(5),
    
    expand = expansion(
      mult = c(0, 0.07)
    )
  ) +
  
  labs(
    title = "Annual article counts by stance",
    
    subtitle = paste(
      "Updated version of the original",
      "Supplementary Figure S1"
    ),
    
    x = "Publication year",
    
    y = "Articles (n)",
    
    caption = plot_note
  ) +
  
  pub_theme() +
  
  theme(
    legend.position = "none",
    
    strip.text = element_text(
      face = "bold",
      color = "#243447"
    )
  )

print(pS3)

save_figure(
  pS3,
  "FigureS3_annual_counts",
  10,
  7
)

# 15. Supplementary figure S4: Stance heatmap

pS4 <- ggplot(
  decades,
  
  aes(
    x = factor(
      period,
      levels = unique(period)
    ),
    
    y = stance,
    fill = prop
  )
) +
  
  geom_tile(
    color = "white",
    linewidth = 0.8
  ) +
  
  geom_text(
    aes(
      label = sprintf(
        "%.0f%%",
        100 * prop
      )
    ),
    
    size = 3.2,
    color = "#233344"
  ) +
  
  scale_fill_gradient(
    low = "#F0F5F8",
    high = "#93C5D3",
    
    labels = percent_format(
      accuracy = 1
    ),
    
    name = "Share"
  ) +
  
  labs(
    title = "Reception-profile heatmap",
    
    subtitle = paste(
      "Proportion of articles in each stance category",
      "across publication decades"
    ),
    
    x = "Publication decade",
    
    y = NULL,
    
    caption = paste(
      "See Table 2 for article counts and denominators.",
      "Low-N decades are unstable.",
      plot_note
    )
  ) +
  
  pub_theme() +
  
  theme(
    legend.position = "right"
  )

print(pS4)

save_figure(
  pS4,
  "FigureS4_reception_heatmap",
  10,
  4.8
)

# 16. Supplementary figure S5: Consensus–GPT confusion matrix

confusion <- records %>%
  transmute(
    human = as.character(Rater1),
    model = as.character(GPT)
  ) %>%
  filter(
    !is.na(human),
    !is.na(model)
  ) %>%
  count(
    human,
    model,
    name = "n"
  ) %>%
  right_join(
    expand_grid(
      human = STANCE_LEVELS,
      model = STANCE_LEVELS
    ),
    
    by = c("human", "model")
  ) %>%
  mutate(
    n = replace_na(n, 0L)
  ) %>%
  group_by(human) %>%
  mutate(
    row_n = sum(n),
    
    row_share = if_else(
      row_n > 0,
      n / row_n,
      NA_real_
    )
  ) %>%
  ungroup()

write_component_csv(
  confusion,
  file.path(
    OUT,
    "DIAGNOSTIC_confusion_heatmap_data.csv"
  )
)

pS5 <- ggplot(
  confusion,
  
  aes(
    x = model,
    y = human,
    fill = row_share
  )
) +
  
  geom_tile(
    color = "white",
    linewidth = 1
  ) +
  
  geom_text(
    aes(
      label = paste0(
        n,
        "\n",
        ifelse(
          is.na(row_share),
          "-",
          percent(
            row_share,
            accuracy = 1
          )
        )
      )
    ),
    
    size = 3.2
  ) +
  
  scale_fill_gradient(
    low = "#F1F5F8",
    high = "#97BBD4",
    limits = c(0, 1),
    labels = percent_format(),
    na.value = "#ECEFF3",
    name = "Within-row share"
  ) +
  
  labs(
    title = "Human consensus (Rater 1) versus GPT",
    
    subtitle = paste(
      "Each cell shows article count and",
      "percentage within the human-rated category"
    ),
    
    x = "GPT classification",
    
    y = "Human consensus classification",
    
    caption = paste(
      "Diagnostic comparison against supplied GPT ratings.",
      TAG
    )
  ) +
  
  pub_theme() +
  
  theme(
    legend.position = "right",
    
    axis.text.x = element_text(
      angle = 20,
      hjust = 1
    )
  )

print(pS5)

save_figure(
  pS5,
  "FigureS5_Rater1_GPT_confusion_DIAGNOSTIC",
  9.8,
  6.2
)

# 17. Supplementary figure S6: Stance distributions by source

pS6 <- stance_table %>%
  ggplot(
    aes(
      x = source,
      y = percent / 100,
      fill = stance
    )
  ) +
  
  geom_col(
    width = 0.7,
    color = "white"
  ) +
  
  manual_fills() +
  
  scale_y_continuous(
    labels = percent_format(),
    breaks = seq(0, 1, 0.2)
  ) +
  
  labs(
    title = "Stance distribution by annotation source",
    
    subtitle = paste(
      "Human consensus (Rater 1) and GPT",
      "classification distributions"
    ),
    
    x = NULL,
    
    y = "Within-rater proportion",
    
    caption = TAG
  ) +
  
  pub_theme()

print(pS6)

save_figure(
  pS6,
  "FigureS6_Rater1_GPT_distributions_DIAGNOSTIC",
  8,
  5.6
)

# 18. Optional Word tables

if (requireNamespace("flextable", quietly = TRUE)) {
  
  fmt <- function(dat) {
    
    flextable::flextable(dat) %>%
      flextable::theme_booktabs() %>%
      flextable::bold(part = "header") %>%
      flextable::bg(
        bg = "#EAF1F5",
        part = "header"
      ) %>%
      flextable::font(
        fontname = "Aptos",
        part = "all"
      ) %>%
      flextable::fontsize(
        size = 9,
        part = "all"
      ) %>%
      flextable::padding(
        padding = 5,
        part = "all"
      ) %>%
      flextable::autofit()
  }
  
  stance_display <- stance_table %>%
    mutate(
      percent = sprintf(
        "%.1f%%",
        percent
      )
    )
  
  tacit_display <- tacit_indicator %>%
    transmute(
      period,
      N,
      affirmative_n,
      tacit_n,
      
      `Tacit among affirmative` =
        percent(
          tacit_conditional,
          accuracy = 0.1
        ),
      
      `Tacit among all` =
        percent(
          tacit_overall,
          accuracy = 0.1
        )
    )
  
  flextable::save_as_docx(
    
    `Table 1: Stance distribution by source` =
      fmt(stance_display),
    
    `Table 2: Stance distribution by decade` =
      fmt(trend_table),
    
    `Table 3: Tacit acceptance indicator` =
      fmt(tacit_display),
    
    path = file.path(
      OUT,
      paste0(
        if (DRAFT) "DRAFT_" else "",
        "tables.docx"
      )
    )
  )
}

# 19. Output summary

message(
  "\nAll tables and figures exported to: ",
  normalizePath(OUT)
)

message(
  "Main figures: Figure 1 and Figure 2."
)

message(
  "Supplementary figures: S1 to S6."
)

message(
  "Primary classification source (temporal analyses): ",
  PRIMARY_SOURCE
)

print(
  quality,
  n = Inf
)

print(
  reliability,
  n = Inf
)

if (DRAFT) {
  
  message(
    "\nIMPORTANT: Results remain provisional."
  )
  
  message(
    "Verify historical consensus provenance and AI classifications ",
    "before interpreting these as observed research findings."
  )
}

# 20. Manuscript figures

MANUSCRIPT_OUT <- file.path(OUT, "Manuscript_figures")
dir.create(MANUSCRIPT_OUT, showWarnings = FALSE, recursive = TRUE)

manuscript_theme <- function() {
  theme_classic(base_size = 13) +
    theme(
      axis.title = element_text(size = 13, color = "#253341"),
      axis.text = element_text(size = 11, color = "#253341"),
      axis.line = element_line(linewidth = 0.55, color = "#253341"),
      axis.ticks = element_line(color = "#253341"),
      legend.position = "bottom",
      legend.title = element_blank(),
      legend.text = element_text(size = 10.5),
      panel.grid.major.y = element_blank(),
      plot.margin = margin(12, 20, 12, 12)
    )
}

save_manuscript_plot <- function(p, filename, width = 9, height = 5.8) {
  file_base <- paste0(if (DRAFT) "DRAFT_" else "", filename)
  
  ggsave(file.path(MANUSCRIPT_OUT, paste0(file_base, ".pdf")),
         plot = p, width = width, height = height, units = "in",
         bg = "white")
  
  ggsave(file.path(MANUSCRIPT_OUT, paste0(file_base, ".png")),
         plot = p, width = width, height = height, units = "in",
         dpi = 400, bg = "white")
  
  ggsave(file.path(MANUSCRIPT_OUT, paste0(file_base, ".tiff")),
         plot = p, width = width, height = height, units = "in",
         dpi = 400, compression = "lzw", bg = "white")
}

# Overall human stance distribution

m1_data <- records %>%
  filter(!is.na(Rater1)) %>%
  count(stance = Rater1, .drop = FALSE, name = "n") %>%
  mutate(
    percentage = 100 * n / sum(n),
    bar_label = sprintf("%d (%.1f%%)", n, percentage)
  )

pM1 <- ggplot(m1_data,
              aes(x = reorder(as.character(stance), n), y = n,
                  fill = stance)) +
  geom_col(width = 0.68) +
  geom_text(aes(label = bar_label), hjust = -0.13, size = 4.1,
            color = "#253341") +
  coord_flip(clip = "off") +
  scale_fill_manual(values = STANCE_COLORS, drop = FALSE) +
  scale_x_discrete(labels = function(z) ifelse(z == "Support", "Explicit support", z)) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.20)),
                     breaks = scales::pretty_breaks(n = 6)) +
  labs(x = "Classification", y = "Number of articles") +
  manuscript_theme() +
  theme(legend.position = "none",
        panel.grid.major.x = element_line(color = "#E6EAF0", linewidth = 0.3))

print(pM1)
save_manuscript_plot(pM1, "Figure1_overall_human_stance", 9, 5.2)

# Stance composition by decade

m2_data <- decades %>%
  filter(N > 0) %>%
  mutate(period_label = if_else(period_start == 2020L,
                                "2020–23", paste0(period_start, "s")))

m2_data$period_label <- factor(m2_data$period_label,
                               levels = unique(m2_data$period_label))

m2_totals <- m2_data %>%
  distinct(period_label, N)

pM2 <- ggplot(m2_data,
              aes(x = period_label, y = prop, fill = stance)) +
  geom_col(width = 0.74, color = "white", linewidth = 0.45) +
  geom_text(data = m2_totals,
            aes(x = period_label, y = 1.04, label = paste0("n=", N)),
            inherit.aes = FALSE, size = 3.5, color = "#394554") +
  scale_fill_manual(values = STANCE_COLORS,
                    breaks = STANCE_LEVELS,
                    labels = c("Opposition", "Ambiguous engagement",
                               "Explicit support", "Tacit acceptance"),
                    drop = FALSE) +
  scale_y_continuous(breaks = seq(0, 1, 0.2),
                     labels = scales::percent_format(accuracy = 1)) +
  coord_cartesian(ylim = c(0, 1.12), clip = "off") +
  labs(x = "Publication decade", y = "Share of articles within decade (%)") +
  manuscript_theme() +
  theme(panel.grid.major.y = element_line(color = "#E6EAF0", linewidth = 0.3),
        axis.line.x = element_blank())

print(pM2)
save_manuscript_plot(pM2, "Figure2_human_stance_by_decade", 10, 6.1)

# Tacit share by decade with 95% Wilson intervals

m3_data <- tacit_indicator %>%
  filter(affirmative_n >= MIN_AFFIRMATIVE_N) %>%
  arrange(period_start) %>%
  mutate(period_label = if_else(period_start == 2020L,
                                "2020–23", paste0(period_start, "s")))

m3_data$period_label <- factor(m3_data$period_label,
                               levels = m3_data$period_label)

pM3 <- ggplot(m3_data,
              aes(x = period_label, y = tacit_conditional, group = 1)) +
  geom_line(linewidth = 0.9, color = STANCE_COLORS[["Tacit acceptance"]]) +
  geom_errorbar(aes(ymin = lower, ymax = upper), width = 0.12,
                linewidth = 0.65,
                color = STANCE_COLORS[["Tacit acceptance"]]) +
  geom_point(size = 3.0, shape = 21, fill = "white", stroke = 1.0,
             color = STANCE_COLORS[["Tacit acceptance"]]) +
  geom_text(aes(y = pmin(upper + 0.055, 1.08),
                label = paste0("n=", affirmative_n)),
            size = 3.5, color = "#394554") +
  scale_y_continuous(breaks = seq(0, 1, 0.2),
                     labels = scales::percent_format(accuracy = 1)) +
  coord_cartesian(ylim = c(0, 1.14), clip = "off") +
  labs(x = "Publication decade",
       y = "Tacit acceptance among affirmative articles (%)") +
  manuscript_theme() +
  theme(panel.grid.major.y = element_line(color = "#E6EAF0", linewidth = 0.3))

print(pM3)
save_manuscript_plot(pM3, "Figure3_tacit_among_affirmative", 10, 5.9)

message("Three title-free manuscript figures saved in: ",
        normalizePath(MANUSCRIPT_OUT))

# 21. Manuscript figure: Four stances by decade
# Exclude the 1950s (n = 1); the last period ends in 2023.

m4_data <- decades %>%
  filter(N >= 5) %>%
  arrange(period_start, stance) %>%
  mutate(
    period_label = if_else(
      period_start == 2020L,
      "2020–23",
      paste0(period_start, "s")
    )
  )

m4_data$period_label <- factor(
  m4_data$period_label,
  levels = unique(m4_data$period_label)
)

m4_data <- bind_cols(
  m4_data,
  wilson(m4_data$n, m4_data$N)
)

m4_totals <- m4_data %>%
  distinct(period_label, N)

m4_dodge <- position_dodge(width = 0.35)

pM4 <- ggplot(
  m4_data,
  aes(x = period_label, y = prop, color = stance, group = stance)
) +
  geom_line(
    position = m4_dodge,
    linewidth = 0.95
  ) +
  geom_errorbar(
    aes(ymin = lower, ymax = upper),
    position = m4_dodge,
    width = 0.11,
    linewidth = 0.52,
    alpha = 0.65
  ) +
  geom_point(
    position = m4_dodge,
    size = 2.9,
    shape = 21,
    fill = "white",
    stroke = 1.1
  ) +
  geom_text(
    data = m4_totals,
    aes(x = period_label, y = 1.065, label = paste0("n=", N)),
    inherit.aes = FALSE,
    color = "#394554",
    size = 3.6
  ) +
  scale_color_manual(
    values = STANCE_COLORS,
    breaks = STANCE_LEVELS,
    labels = c(
      "Opposition",
      "Ambiguous engagement",
      "Explicit support",
      "Tacit acceptance"
    ),
    drop = FALSE
  ) +
  scale_y_continuous(
    breaks = seq(0, 1, 0.2),
    labels = scales::percent_format(accuracy = 1)
  ) +
  coord_cartesian(ylim = c(0, 1.13), clip = "off") +
  labs(
    x = "Publication decade",
    y = "Share of articles within decade (%)"
  ) +
  manuscript_theme() +
  theme(
    panel.grid.major.y = element_line(
      color = "#E6EAF0", linewidth = 0.35
    ),
    legend.position = "bottom"
  ) +
  guides(color = guide_legend(nrow = 1, byrow = TRUE))

print(pM4)

save_manuscript_plot(
  pM4,
  "Figure4_all_four_stances_by_decade",
  width = 10.5,
  height = 6.2
)

write_component_csv(
  m4_data %>%
    transmute(
      decade = as.character(period_label),
      stance = as.character(stance),
      articles_in_stance = n,
      articles_in_decade = N,
      proportion = prop,
      wilson_lower = lower,
      wilson_upper = upper
    ),
  file.path(MANUSCRIPT_OUT, "Figure4_all_four_stances_by_decade_data.csv")
)

message("Fourth manuscript figure saved in: ", normalizePath(MANUSCRIPT_OUT))
# 22. Manuscript descriptive table
# Use all articles as the denominator, except for tacit share among affirmative articles.

TABLE_OUT <- file.path(OUT, "Manuscript_tables")
dir.create(TABLE_OUT, showWarnings = FALSE, recursive = TRUE)

descriptives_long <- dplyr::bind_rows(
  analysis_data %>%
    mutate(
      period = if_else(
        year >= 2020L,
        "2020–23",
        paste0(10L * (year %/% 10L), "s")
      ),
      period_order = 10L * (year %/% 10L)
    ),
  analysis_data %>%
    mutate(
      period = sprintf(
        "Overall (%d–%d)",
        min(analysis_data$year),
        max(analysis_data$year)
      ),
      period_order = 0L
    )
)

descriptives_counts <- descriptives_long %>%
  group_by(period, period_order) %>%
  summarise(
    N = n(),
    opposition = sum(stance == "Opposition"),
    ambiguous = sum(stance == "Ambiguous engagement"),
    support = sum(stance == "Support"),
    tacit = sum(stance == "Tacit acceptance"),
    .groups = "drop"
  ) %>%
  mutate(affirmative = support + tacit) %>%
  arrange(period_order)

format_count_percent <- function(count, total) {
  sprintf("%d (%.1f%%)", count, 100 * count / total)
}

manuscript_descriptives <- descriptives_counts %>%
  transmute(
    `Publication period` = period,
    `Articles (N)` = N,
    `Opposition` = format_count_percent(opposition, N),
    `Ambiguous engagement` = format_count_percent(ambiguous, N),
    `Explicit support` = format_count_percent(support, N),
    `Tacit acceptance` = format_count_percent(tacit, N),
    `Affirmative articles` = format_count_percent(affirmative, N),
    `Tacit among affirmative (%)` = if_else(
      affirmative > 0,
      sprintf("%.1f%%", 100 * tacit / affirmative),
      "—"
    )
  )

write_component_csv(
  manuscript_descriptives,
  file.path(TABLE_OUT, "Table1_manuscript_descriptives.csv")
)

if (requireNamespace("flextable", quietly = TRUE)) {
  ft <- flextable::flextable(manuscript_descriptives) %>%
    flextable::theme_booktabs() %>%
    flextable::bold(part = "header") %>%
    flextable::bold(i = 1, part = "body") %>%
    flextable::fontsize(size = 8.5, part = "all") %>%
    flextable::align(j = 2:ncol(manuscript_descriptives),
                     align = "center", part = "all") %>%
    flextable::autofit() %>%
    flextable::add_footer_lines(
      values = paste(
        "Note. Stance and affirmative cells are n (% within period).",
        "Affirmative = explicit support + tacit acceptance.",
        "The final column is tacit acceptance / affirmative articles × 100.",
        "The 1950s contain only one article; the 2020s end in 2023."
      )
    )
  
  flextable::save_as_docx(
    `Descriptive distribution of memory-decay theory reception` = ft,
    path = file.path(TABLE_OUT, "Table1_manuscript_descriptives.docx")
  )
} else {
  message("Install flextable to also export the table to Word.")
}

print(manuscript_descriptives, n = Inf, width = Inf)
message("Manuscript descriptive table saved in: ",
        normalizePath(TABLE_OUT))

# 23. Consolidated results CSV
# Percentages and Wilson bounds use a 0–100 scale; blanks mean unavailable.

display_stance <- function(x) {
  ifelse(as.character(x) == "Support", "Explicit support", as.character(x))
}
display_source <- function(x) {
  ifelse(as.character(x) == "Rater1", "Human consensus", as.character(x))
}

result_rows <- function(section, source = NA_character_,
                        period_type = NA_character_, period = NA_character_,
                        stance = NA_character_, model_stance = NA_character_,
                        metric = NA_character_, n = NA_real_,
                        denominator = NA_real_, percent = NA_real_,
                        wilson_lower_pct = NA_real_, wilson_upper_pct = NA_real_,
                        kappa = NA_real_, value = NA_real_, note = NA_character_) {
  tibble(section, source, period_type, period, stance, model_stance,
         metric, n, denominator, percent, wilson_lower_pct,
         wilson_upper_pct, kappa, value, note)
}

# Data quality checks
qa_results <- bind_rows(
  result_rows("Quality checks", metric = quality$issue,
              value = as.numeric(quality$value)),
  result_rows("Quality checks", metric = c("first_year", "last_year"),
              value = c(min(analysis_data$year), max(analysis_data$year)))
)

# Overall stance distributions
overall_results <- result_rows(
  "Overall stance distribution", source = display_source(stance_table$source),
  period_type = "Overall", period = sprintf("%d-%d", YEAR_MIN, YEAR_MAX),
  stance = display_stance(stance_table$stance), metric = "Share of articles",
  n = stance_table$n, denominator = stance_table$N, percent = stance_table$percent
)

# Main descriptive results
overall_human <- analysis_data %>%
  count(stance, .drop = FALSE, name = "n") %>%
  mutate(N = nrow(analysis_data),
         period = sprintf("%d-%d", YEAR_MIN, YEAR_MAX))

decade_human <- decades %>%
  mutate(period = if_else(period_start == 2020L, "2020-2023", period))

stance_results <- function(d, type) {
  ci <- wilson(d$n, d$N)
  result_rows("Temporal stance distribution", source = "Human consensus",
              period_type = type, period = d$period,
              stance = display_stance(d$stance), metric = "Share of articles",
              n = d$n, denominator = d$N,
              percent = ifelse(d$N > 0, 100*d$n/d$N, NA_real_),
              wilson_lower_pct = 100*ci$lower,
              wilson_upper_pct = 100*ci$upper)
}

affirmative_results <- function(d, type) {
  a <- d %>% group_by(period) %>% summarise(
    N = first(N),
    support = sum(n[as.character(stance) == "Support"]),
    tacit = sum(n[as.character(stance) == "Tacit acceptance"]),
    .groups = "drop"
  ) %>% mutate(affirmative = support + tacit)
  ci_a <- wilson(a$affirmative, a$N)
  ci_t <- wilson(a$tacit, a$affirmative)
  bind_rows(
    result_rows("Affirmative engagement", source = "Human consensus",
                period_type = type, period = a$period,
                metric = "Affirmative among all articles",
                n = a$affirmative, denominator = a$N,
                percent = ifelse(a$N > 0, 100*a$affirmative/a$N, NA_real_),
                wilson_lower_pct = 100*ci_a$lower,
                wilson_upper_pct = 100*ci_a$upper),
    result_rows("Affirmative engagement", source = "Human consensus",
                period_type = type, period = a$period,
                metric = "Tacit acceptance among affirmative articles",
                n = a$tacit, denominator = a$affirmative,
                percent = ifelse(a$affirmative > 0, 100*a$tacit/a$affirmative, NA_real_),
                wilson_lower_pct = 100*ci_t$lower,
                wilson_upper_pct = 100*ci_t$upper,
                note = if (type == "Decade") {
                  ifelse(a$affirmative >= MIN_AFFIRMATIVE_N,
                         "Included in conditional figure",
                         "Not plotted: fewer than 5 affirmative articles")
                } else NA_character_)
  )
}

# Supplementary temporal results
five_human <- five_years %>%
  mutate(period = sprintf("%d-%d", pmax(period_start, YEAR_MIN),
                          pmin(period_start + 4L, YEAR_MAX)))
annual_human <- annual %>% group_by(year) %>%
  mutate(N = sum(n), period = as.character(year)) %>% ungroup()

# Human consensus vs. GPT agreement
agreement_results <- bind_rows(
  result_rows("Classification agreement", source = "Human consensus vs GPT",
              metric = "Exact agreement and Cohen's kappa",
              n = sum(records$Rater1 == records$GPT),
              denominator = reliability$n,
              percent = 100*reliability$agreement,
              kappa = reliability$kappa),
  result_rows("Classification agreement", source = "Independent human raters",
              metric = "Pre-discussion Cohen's kappa",
              note = "Unavailable: supplied human columns are post-discussion consensus labels."),
  result_rows("Classification agreement", source = "Independent human raters vs GPT",
              metric = "Pre-discussion Cohen's kappa",
              note = "Unavailable without the matching independent ratings for this final corpus.")
)
confusion_results <- result_rows(
  "Confusion matrix", source = "Human consensus vs GPT",
  stance = display_stance(confusion$human),
  model_stance = display_stance(confusion$model),
  metric = "Within-human-category agreement distribution",
  n = confusion$n, denominator = confusion$row_n,
  percent = 100*confusion$row_share
)

all_results <- bind_rows(
  qa_results, overall_results,
  affirmative_results(overall_human, "Overall"),
  stance_results(decade_human, "Decade"),
  affirmative_results(decade_human, "Decade"),
  stance_results(five_human, "Five-year"),
  stance_results(annual_human, "Annual"),
  agreement_results, confusion_results
) %>% mutate(input_file = basename(INPUT_FILE), corpus_n = nrow(records))

# Check that counts sum to the final corpus.
stopifnot(nrow(analysis_data) == EXPECTED_N,
          sum(decades$n) == EXPECTED_N,
          sum(five_years$n) == EXPECTED_N,
          sum(annual$n) == EXPECTED_N,
          sum(confusion$n) == EXPECTED_N)

all_results_file <- file.path(OUT, "Scientometrics_all_results_291.csv")
readr::write_csv(all_results, all_results_file, na = "")
message("\nConsolidated numerical results saved to: ",
        normalizePath(all_results_file))

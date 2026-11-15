# T-3: Treatment-emergent adverse events by SOC and PT
# Input: ADSL, ADAE (output/adam/)
# Spec: docs/sap.md, section 6

source("R/00_setup.R")
suppressPackageStartupMessages({
  library(rtables)
  library(tern)
})

# Denominators: safety set per actual treatment (SAP 6).
adsl <- readRDS("output/adam/adsl.rds") %>%
  filter(SAFFL == "Y") %>%
  mutate(TRT01A = factor(TRT01A, levels = trt_levels))

adae <- readRDS("output/adam/adae.rds") %>%
  filter(SAFFL == "Y", TRTEMFL == "Y")

# Sort by subjects over all arms, highest first, ties alphabetically (SAP 6).
# dplyr sorts strings in the C locale, so the order does not depend on the system.
by_frequency <- function(df, var) {
  df %>%
    distinct(USUBJID, .data[[var]]) %>%
    count(.data[[var]]) %>%
    arrange(desc(n), .data[[var]]) %>%
    pull(1)
}

adae <- adae %>%
  mutate(
    TRT01A = factor(TRT01A, levels = trt_levels),
    AEBODSYS = factor(AEBODSYS, levels = by_frequency(adae, "AEBODSYS")),
    AEDECOD = factor(AEDECOD, levels = by_frequency(adae, "AEDECOD"))
  )

# SOC row: subjects with at least one TEAE in the SOC, counted once.
count_soc <- function(df, labelstr, .N_col) {
  k <- length(unique(df$USUBJID))
  in_rows(rcell(c(k, k / .N_col), format = format_count_fraction_fixed_dp), .labels = labelstr)
}

lyt <- basic_table(
  title = "Table T-3: Treatment-Emergent Adverse Events by System Organ Class and Preferred Term",
  subtitles = "Safety Set",
  main_footer = c(
    "A subject is counted once per row, however many events they had.",
    "Percentages are based on the number of subjects in each treatment group.",
    "SOCs and PTs are sorted by the number of subjects over all groups."
  ),
  show_colcounts = TRUE
) %>%
  split_cols_by("TRT01A") %>%
  analyze_num_patients(
    vars = "USUBJID",
    .stats = "unique",
    .labels = c(unique = "Subjects with at least one TEAE")
  ) %>%
  split_rows_by("AEBODSYS", nested = FALSE, split_fun = drop_split_levels) %>%
  summarize_row_groups(var = "USUBJID", cfun = count_soc) %>%
  count_occurrences(vars = "AEDECOD")

t3 <- build_table(lyt, df = adae, alt_counts_df = adsl)

saveRDS(t3, "output/tlf/t3_teae.rds")
# One wide page: the long SOC names do not fit the default page width.
export_as_txt(t3, file = "output/tlf/t3_teae.txt", hsep = "-", paginate = FALSE)
message("T-3: written to output/tlf/t3_teae.txt")

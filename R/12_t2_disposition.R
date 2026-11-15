# T-2: Subject disposition
# Input: ADSL (output/adam/adsl.rds)
# Spec: docs/sap.md, section 6

source("R/00_setup.R")
suppressPackageStartupMessages({
  library(rtables)
  library(tern)
})

adsl <- readRDS("output/adam/adsl.rds") %>%
  filter(SAFFL == "Y")

# Reasons sorted by total count, highest first, ties alphabetically (SAP 6).
reason_order <- adsl %>%
  filter(!is.na(DCSREAS)) %>%
  count(DCSREAS) %>%
  arrange(desc(n), DCSREAS) %>%
  pull(DCSREAS)

# Subjects whose actual arm differs from the randomized arm (SAP 6, T-2).
n_switch <- sum(adsl$TRT01P != adsl$TRT01A)

# Columns by planned treatment: disposition follows randomization (SAP 6).
adsl <- adsl %>%
  mutate(
    TRT01P = factor(TRT01P, levels = trt_levels),
    EOSSTT = factor(
      EOSSTT,
      levels = c("COMPLETED", "DISCONTINUED"),
      labels = c("Completed study", "Discontinued study")
    ),
    DCSREAS = factor(DCSREAS, levels = reason_order, labels = str_to_sentence(reason_order))
  )

lyt <- basic_table(
  title = "Table T-2: Subject Disposition",
  subtitles = "Safety Set, by randomized treatment",
  main_footer = c(
    "Percentages are based on the number of subjects randomized to each treatment group.",
    paste(
      n_switch, "subjects randomized to high dose received only the low dose (54 mg)",
      "and are counted under Xanomeline Low Dose in T-1 and T-3."
    )
  ),
  show_colcounts = TRUE
) %>%
  split_cols_by("TRT01P") %>%
  count_occurrences(vars = "EOSSTT", .stats = "count_fraction", show_labels = "hidden") %>%
  count_occurrences(
    vars = "DCSREAS",
    .stats = "count_fraction",
    drop = FALSE,
    show_labels = "visible",
    var_labels = "Reason for discontinuation",
    .indent_mods = 1L
  )

t2 <- build_table(lyt, df = adsl)

saveRDS(t2, "output/tlf/t2_disposition.rds")
export_as_txt(t2, file = "output/tlf/t2_disposition.txt", hsep = "-")
message("T-2: written to output/tlf/t2_disposition.txt")

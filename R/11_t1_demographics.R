# T-1: Demographics and baseline characteristics
# Input: ADSL (output/adam/adsl.rds)
# Spec: docs/sap.md, section 6

source("R/00_setup.R")
suppressPackageStartupMessages({
  library(rtables)
  library(tern)
})

# Safety set, by actual treatment. Factors fix the order of columns and rows.
adsl <- readRDS("output/adam/adsl.rds") %>%
  filter(SAFFL == "Y") %>%
  mutate(
    TRT01A = factor(TRT01A, levels = trt_levels),
    AGEGR2 = factor(AGEGR2, levels = c("<65", "65-80", ">80")),
    SEX = factor(SEX, levels = c("F", "M"), labels = c("Female", "Male")),
    RACE = factor(RACE),
    ETHNIC = factor(ETHNIC)
  )

lyt <- basic_table(
  title = "Table T-1: Demographics and Baseline Characteristics",
  subtitles = "Safety Set",
  main_footer = "Percentages are based on the number of subjects in each treatment group.",
  show_colcounts = TRUE
) %>%
  split_cols_by("TRT01A") %>%
  analyze_vars(
    vars = c("AGE", "AGEGR2", "SEX", "RACE", "ETHNIC"),
    var_labels = c(
      "Age (years)", "Age group, n (%)", "Sex, n (%)", "Race, n (%)", "Ethnicity, n (%)"
    ),
    .stats = c("n", "mean_sd", "median", "range", "count_fraction")
  )

t1 <- build_table(lyt, df = adsl)

saveRDS(t1, "output/tlf/t1_demographics.rds")
export_as_txt(t1, file = "output/tlf/t1_demographics.txt", hsep = "-")
message("T-1: written to output/tlf/t1_demographics.txt")

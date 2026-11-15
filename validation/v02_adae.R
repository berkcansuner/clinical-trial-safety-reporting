# Validation: check the SAP section 4 rules on the derived ADAE, then compare it
# with the reference ADAE in pharmaverseadam. Only variables present in both
# datasets are compared. Variables that exist in only one of them are listed,
# not treated as errors.

suppressPackageStartupMessages({
  library(dplyr)
  library(diffdf)
})

dir.create("output/validation", recursive = TRUE, showWarnings = FALSE)

ours <- readRDS("output/adam/adae.rds")
ref <- pharmaverseadam::adae

# SAP rule checks ----
# TRTEMFL is restated in base R from the SAP rule (start on or after TRTSDT and
# no later than TRTEDT + 30 days), independent of admiral. Limitation: no AE in
# the data starts between TRTEDT + 25 and + 36, so this check cannot tell a
# 30-day window from a nearby one. The window value is checked by code review.

# A missing start date counts unless the AE ended before TRTSDT.
trtemfl_rule <- ifelse(
  is.na(ours$ASTDT),
  is.na(ours$AENDT) | ours$AENDT >= ours$TRTSDT,
  ours$ASTDT >= ours$TRTSDT & ours$ASTDT <= ours$TRTEDT + 30
)

stopifnot(
  "one record per AE" = nrow(ours) == 1191,
  "unique keys" = !anyDuplicated(ours[, c("STUDYID", "USUBJID", "AESEQ")]),
  "1122 treatment-emergent" = sum(ours$TRTEMFL == "Y", na.rm = TRUE) == 1122,
  "TRTEMFL follows SAP rule" = identical(
    ours$TRTEMFL == "Y" & !is.na(ours$TRTEMFL),
    trtemfl_rule & !is.na(trtemfl_rule)
  ),
  "15 day imputations" = sum(ours$ASTDTF == "D", na.rm = TRUE) == 15,
  "11 month imputations" = sum(ours$ASTDTF == "M", na.rm = TRUE) == 11,
  "no study day 0 (start)" = !any(ours$ASTDY == 0, na.rm = TRUE),
  "no study day 0 (end)" = !any(ours$AENDY == 0, na.rm = TRUE),
  "AENDY missing only when AENDT missing" = all(is.na(ours$AENDY) == is.na(ours$AENDT))
)

# Comparison with reference ----

common <- intersect(names(ours), names(ref))
only_ours <- setdiff(names(ours), names(ref))
only_ref <- setdiff(names(ref), names(ours))

strip_attrs <- function(df) {
  df[] <- lapply(df, function(x) {
    attr(x, "label") <- NULL
    x
  })
  as.data.frame(df)
}

result <- diffdf(
  base = strip_attrs(ref[, common]),
  compare = strip_attrs(ours[, common]),
  keys = c("STUDYID", "USUBJID", "AESEQ"),
  suppress_warnings = TRUE
)

report <- c(
  paste("Compared variables:", length(common)),
  paste("Only in derived ADAE:", paste(only_ours, collapse = ", ")),
  paste("Only in reference ADAE:", paste(only_ref, collapse = ", ")),
  "",
  capture.output(print(result))
)
writeLines(report, "output/validation/v02_adae.txt")

# A difference stops the script so that run_all.R fails too.
if (diffdf_has_issues(result)) {
  stop("ADAE validation: differences found, see output/validation/v02_adae.txt")
} else {
  message("ADAE validation: all ", length(common), " common variables match")
}

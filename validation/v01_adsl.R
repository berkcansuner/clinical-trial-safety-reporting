# Validation: compare derived ADSL with the reference ADSL in pharmaverseadam.
# Only variables present in both datasets are compared. Variables that exist in
# only one of them are listed, not treated as errors.

suppressPackageStartupMessages({
  library(dplyr)
  library(diffdf)
})

dir.create("output/validation", recursive = TRUE, showWarnings = FALSE)

ours <- readRDS("output/adam/adsl.rds")
ref <- pharmaverseadam::adsl

# AGEGR2 is study-specific (SAP 3) and not in the reference: check the rule.
agegr2_rule <- ifelse(ours$AGE < 65, "<65", ifelse(ours$AGE <= 80, "65-80", ">80"))
stopifnot(
  "AGEGR2 follows SAP rule" = identical(ours$AGEGR2, agegr2_rule)
)

# DCSREAS is study-specific (SAP 3): recompute it from SDTM DS.
ds <- pharmaversesdtm::ds
ds <- ds[ds$DSCAT == "DISPOSITION EVENT", ]
dsdecod <- ds$DSDECOD[match(ours$USUBJID, ds$USUBJID)]
dcsreas_rule <- ifelse(ours$EOSSTT == "DISCONTINUED", dsdecod, NA_character_)
stopifnot(
  "DCSREAS follows SAP rule" = identical(as.character(ours$DCSREAS), dcsreas_rule),
  "every discontinued subject has a reason" = !any(is.na(ours$DCSREAS[which(ours$EOSSTT == "DISCONTINUED")]))
)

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
  keys = c("STUDYID", "USUBJID"),
  suppress_warnings = TRUE
)

report <- c(
  paste("Compared variables:", length(common)),
  paste("Only in derived ADSL:", paste(only_ours, collapse = ", ")),
  paste("Only in reference ADSL:", paste(only_ref, collapse = ", ")),
  "",
  capture.output(print(result))
)
writeLines(report, "output/validation/v01_adsl.txt")

# A difference stops the script so that run_all.R fails too.
if (diffdf_has_issues(result)) {
  stop("ADSL validation: differences found, see output/validation/v01_adsl.txt")
} else {
  message("ADSL validation: all ", length(common), " common variables match")
}

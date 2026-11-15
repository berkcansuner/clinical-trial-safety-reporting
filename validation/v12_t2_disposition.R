# Validation: recompute every number in T-2 in base R and compare with the cell
# values of the table object (output/tlf/t2_disposition.rds). Reasons are read
# from SDTM DS, not from ADSL, so the check does not reuse DCSREAS.

suppressPackageStartupMessages(library(rtables))

tbl <- readRDS("output/tlf/t2_disposition.rds")
res <- as_result_df(tbl)

adsl <- readRDS("output/adam/adsl.rds")
adsl <- adsl[which(adsl$SAFFL == "Y"), ]
arms <- c("Placebo", "Xanomeline Low Dose", "Xanomeline High Dose")

ds <- pharmaversesdtm::ds
ds <- ds[ds$DSCAT == "DISPOSITION EVENT", ]
adsl$DSDECOD <- ds$DSDECOD[match(adsl$USUBJID, ds$USUBJID)]
adsl$REASON <- ifelse(adsl$DSDECOD == "COMPLETED", NA, adsl$DSDECOD)

sentence <- function(x) paste0(substr(x, 1, 1), tolower(substring(x, 2)))

cell <- function(var, row, arm) {
  i <- which(res$avar_name == var & res$row_name == row)
  if (length(i) != 1) stop("T-2 row not found: ", var, " / ", row)
  unname(unlist(res[[arm]][[i]]))
}

near <- function(x, y) isTRUE(all.equal(x, y, tolerance = 1e-8))

problems <- character()
check <- function(ok, what) if (!ok) problems <<- c(problems, what)

# Reasons sorted by total count, highest first, ties alphabetically (SAP 6).
counts <- table(adsl$REASON)
expected_order <- sentence(names(counts)[order(-counts, names(counts))])
check(identical(res$row_name[res$avar_name == "DCSREAS"], expected_order), "reason order")

# Columns are planned treatment TRT01P (SAP 6).
for (arm in arms) {
  a <- adsl[adsl$TRT01P == arm, ]
  n <- nrow(a)
  k <- sum(a$DSDECOD == "COMPLETED")
  check(near(cell("EOSSTT", "Completed study", arm), c(k, k / n)), paste(arm, "completed"))
  k <- sum(a$DSDECOD != "COMPLETED")
  check(near(cell("EOSSTT", "Discontinued study", arm), c(k, k / n)), paste(arm, "discontinued"))
  for (reason in names(counts)) {
    k <- sum(a$REASON == reason, na.rm = TRUE)
    check(near(cell("DCSREAS", sentence(reason), arm), c(k, k / n)), paste(arm, reason))
  }
}

check(identical(as.integer(col_counts(tbl)), as.integer(table(factor(adsl$TRT01P, arms)))), "column N")

# Footnote must give the right number of subjects whose actual arm differs.
n_switch <- sum(adsl$TRT01P != adsl$TRT01A)
check(any(grepl(paste0("^", n_switch, " subjects"), main_footer(tbl))), "footnote count")

if (length(problems) > 0) {
  stop("T-2 validation: ", length(problems), " differences: ", paste(problems, collapse = "; "))
}
message("T-2 validation: all cells match an independent base R count from DS")

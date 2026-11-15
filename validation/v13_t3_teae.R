# Validation: recompute every number and the row order of T-3 in base R from
# ADAE and compare with the table object (output/tlf/t3_teae.rds).

suppressPackageStartupMessages(library(rtables))

tbl <- readRDS("output/tlf/t3_teae.rds")
res <- as_result_df(tbl)

adsl <- readRDS("output/adam/adsl.rds")
adsl <- adsl[which(adsl$SAFFL == "Y"), ]
adae <- readRDS("output/adam/adae.rds")
te <- adae[which(adae$TRTEMFL == "Y" & adae$SAFFL == "Y"), ]
arms <- c("Placebo", "Xanomeline Low Dose", "Xanomeline High Dose")
N <- table(factor(adsl$TRT01A, arms))

near <- function(x, y) isTRUE(all.equal(x, y, tolerance = 1e-8))
n_subj <- function(x) length(unique(x))

problems <- character()
check <- function(ok, what) if (!ok) problems <<- c(problems, what)

# Expected order: subjects over all arms, highest first, ties alphabetically
# (SAP 6). Radix sort is byte order, independent of the system locale.
freq_order <- function(subj, group) {
  tot <- tapply(subj, group, n_subj)
  names(tot)[order(-tot, names(tot), method = "radix")]
}

soc_order <- freq_order(te$USUBJID, te$AEBODSYS)
soc_rows <- res[res$avar_name == "AEBODSYS", ]
check(identical(soc_rows$row_name, soc_order), "SOC order")

# All PTs are shown: one row per PT, no threshold (SAP 6).
check(sum(res$avar_name == "AEDECOD") == length(unique(te$AEDECOD)), "number of PT rows")

# as.numeric drops the label attribute that some tern cells carry.
cell_values <- function(i, arm) as.numeric(unlist(res[[arm]][[i]]))

for (arm in arms) {
  a <- te[te$TRT01A == arm, ]
  n <- as.integer(N[arm])
  i <- which(res$row_name == "Subjects with at least one TEAE")
  k <- n_subj(a$USUBJID)
  check(near(cell_values(i, arm), c(k, k / n)), paste(arm, "any TEAE"))

  for (soc in soc_order) {
    i <- which(res$avar_name == "AEBODSYS" & res$row_name == soc)
    k <- n_subj(a$USUBJID[a$AEBODSYS == soc])
    check(length(i) == 1 && near(cell_values(i, arm), c(k, k / n)), paste(arm, soc))

    s <- te[te$AEBODSYS == soc, ]
    for (pt in unique(s$AEDECOD)) {
      i <- which(res$avar_name == "AEDECOD" & res$group1_level == soc & res$row_name == pt)
      k <- n_subj(a$USUBJID[a$AEBODSYS == soc & a$AEDECOD == pt])
      check(length(i) == 1 && near(cell_values(i, arm), c(k, k / n)), paste(arm, soc, pt))
    }
  }
}

for (soc in soc_order) {
  s <- te[te$AEBODSYS == soc, ]
  shown <- res$row_name[res$avar_name == "AEDECOD" & res$group1_level == soc]
  check(identical(shown, freq_order(s$USUBJID, s$AEDECOD)), paste("PT order in", soc))
}

check(identical(as.integer(col_counts(tbl)), as.integer(N)), "column N")

# Text output: one decimal in every percentage, and all columns on one page.
txt <- readLines("output/tlf/t3_teae.txt")
check(!any(grepl("\\([0-9]+%\\)", txt)), "percentages without decimal")
check(sum(grepl("Xanomeline High Dose", txt)) == 1, "columns split over pages")

if (length(problems) > 0) {
  stop("T-3 validation: ", length(problems), " differences: ",
       paste(head(problems, 20), collapse = "; "))
}
message("T-3 validation: all cells and the row order match an independent base R count")

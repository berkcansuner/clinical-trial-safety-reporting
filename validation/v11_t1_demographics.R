# Validation: recompute every number in T-1 in base R from ADSL and compare
# with the cell values of the table object (output/tlf/t1_demographics.rds).

suppressPackageStartupMessages(library(rtables))

tbl <- readRDS("output/tlf/t1_demographics.rds")
res <- as_result_df(tbl)

adsl <- readRDS("output/adam/adsl.rds")
adsl <- adsl[which(adsl$SAFFL == "Y"), ]
arms <- c("Placebo", "Xanomeline Low Dose", "Xanomeline High Dose")

cell <- function(var, row, arm) {
  i <- which(res$avar_name == var & res$row_name == row)
  if (length(i) != 1) stop("T-1 row not found: ", var, " / ", row)
  unname(unlist(res[[arm]][[i]]))
}

near <- function(x, y) isTRUE(all.equal(x, y, tolerance = 1e-8))

# Categorical rows: data value -> row label in the table.
categories <- list(
  AGEGR2 = c("<65" = "<65", "65-80" = "65-80", ">80" = ">80"),
  SEX = c(F = "Female", M = "Male"),
  RACE = setNames(sort(unique(adsl$RACE)), sort(unique(adsl$RACE))),
  ETHNIC = setNames(sort(unique(adsl$ETHNIC)), sort(unique(adsl$ETHNIC)))
)

problems <- character()
check <- function(ok, what) if (!ok) problems <<- c(problems, what)

for (arm in arms) {
  a <- adsl[adsl$TRT01A == arm, ]
  n <- nrow(a)
  check(near(cell("AGE", "n", arm), n), paste(arm, "AGE n"))
  check(near(cell("AGE", "mean_sd", arm), c(mean(a$AGE), sd(a$AGE))), paste(arm, "AGE mean/SD"))
  check(near(cell("AGE", "median", arm), median(a$AGE)), paste(arm, "AGE median"))
  check(near(cell("AGE", "range", arm), range(a$AGE)), paste(arm, "AGE range"))

  for (var in names(categories)) {
    check(near(cell(var, "n", arm), sum(!is.na(a[[var]]))), paste(arm, var, "n"))
    for (value in names(categories[[var]])) {
      k <- sum(a[[var]] == value, na.rm = TRUE)
      row <- paste0("count_fraction.", categories[[var]][[value]])
      check(near(cell(var, row, arm), c(k, k / n)), paste(arm, var, value))
    }
  }
}

# Column header N must be the safety set count per arm.
check(identical(as.integer(col_counts(tbl)), as.integer(table(factor(adsl$TRT01A, arms)))), "column N")

if (length(problems) > 0) {
  stop("T-1 validation: ", length(problems), " differences: ", paste(problems, collapse = "; "))
}
message("T-1 validation: all cells match an independent base R count")

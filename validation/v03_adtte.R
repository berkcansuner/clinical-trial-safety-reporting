# Validation: second derivation of ADTTE (time to first dermatologic event) in
# base R, from docs/sap.md section 5, written before the admiral code. No admiral.
# Compared with output/adam/adtte.rds using diffdf.

adsl <- readRDS("output/adam/adsl.rds")
adsl <- adsl[adsl$SAFFL == "Y", ]
adae <- readRDS("output/adam/adae.rds")

# Qualifying events (SAP 5): pilot dermatologic category (pilot ADAE.CQ01NAM),
# starting from TRTSDT to TRTEDT + 30 days.
is_derm <- grepl("APPLICATION|DERMATITIS|ERYTHEMA|BLISTER", adae$AEDECOD) |
  (adae$AEBODSYS == "SKIN AND SUBCUTANEOUS TISSUE DISORDERS" &
     !adae$AEDECOD %in% c("COLD SWEAT", "HYPERHIDROSIS", "ALOPECIA"))
in_window <- adae$ASTDT >= adae$TRTSDT & adae$ASTDT <= adae$TRTEDT + 30

# Check of the rule against the source (SAP 7): with no upper limit on the
# window and by planned treatment, the pilot CSR (12.3.3) reports 29 / 62 / 61
# subjects with a dermatologic event.
saf <- adae$USUBJID %in% adsl$USUBJID
csr <- unique(adae[which(is_derm & saf & adae$ASTDT >= adae$TRTSDT), c("USUBJID", "TRT01P")])
stopifnot(
  "pilot CSR counts reproduced" = identical(
    as.integer(table(factor(csr$TRT01P, c("Placebo", "Xanomeline Low Dose", "Xanomeline High Dose")))),
    c(29L, 62L, 61L)
  )
)
derm <- adae[which(is_derm & in_window), ]

# First qualifying event per subject; ties on the same date broken by AESEQ.
derm <- derm[order(derm$USUBJID, derm$ASTDT, derm$AESEQ), ]
first <- derm[!duplicated(derm$USUBJID), c("USUBJID", "ASTDT", "AESEQ")]

# Censoring (SAP 5): earlier of TRTEDT + 30 and EOSDT; EOSDT when TRTEDT is
# missing (na.rm drops the missing TRTEDT + 30).
adsl$CENSDT <- pmin(adsl$TRTEDT + 30, adsl$EOSDT, na.rm = TRUE)

# One row per safety subject; subjects without an event are censored.
tte <- merge(
  adsl[, c("STUDYID", "USUBJID", "TRT01A", "TRTSDT", "TRTEDT", "EOSDT", "CENSDT")],
  first,
  by = "USUBJID",
  all.x = TRUE
)
tte$PARAMCD <- "TTDE"
tte$STARTDT <- tte$TRTSDT
tte$CNSR <- ifelse(is.na(tte$ASTDT), 1L, 0L)
tte$ADT <- tte$CENSDT
tte$ADT[tte$CNSR == 0] <- tte$ASTDT[tte$CNSR == 0]
tte$AVAL <- as.numeric(tte$ADT - tte$STARTDT) + 1
tte$SRCSEQ <- tte$AESEQ

events <- table(tte$TRT01A[tte$CNSR == 0])
stopifnot(
  "one row per safety subject" = nrow(tte) == 254,
  "events by arm 29 / 63 / 59" = identical(
    as.integer(events[c("Placebo", "Xanomeline Low Dose", "Xanomeline High Dose")]),
    c(29L, 63L, 59L)
  ),
  "no event or censoring before start" = all(tte$ADT >= tte$STARTDT),
  "no censoring after end of study" = all(tte$ADT[tte$CNSR == 1] <= tte$EOSDT[tte$CNSR == 1]),
  "late AE of 01-705-1303 is not an event" =
    tte$CNSR[tte$USUBJID == "01-705-1303"] == 1,
  "deaths censored at death, not 30 days later" = identical(
    tte$ADT[tte$USUBJID %in% c("01-704-1445", "01-710-1083")],
    as.Date(c("2014-11-01", "2013-08-02"))
  ),
  "missing TRTEDT censored at EOSDT" = identical(
    tte$AVAL[tte$USUBJID %in% c("01-705-1018", "01-705-1382")], c(8, 1)
  )
)

# Comparison with the admiral derivation ----

library(diffdf)

adtte <- readRDS("output/adam/adtte.rds")
cols <- c(
  "STUDYID", "USUBJID", "PARAMCD", "TRT01A",
  "STARTDT", "ADT", "AVAL", "CNSR", "SRCSEQ"
)

strip_attrs <- function(df) {
  df[] <- lapply(df, function(x) {
    attr(x, "label") <- NULL
    x
  })
  as.data.frame(df)
}

result <- diffdf(
  base = strip_attrs(tte[, cols]),
  compare = strip_attrs(adtte[, cols]),
  keys = c("STUDYID", "USUBJID", "PARAMCD"),
  suppress_warnings = TRUE
)

dir.create("output/validation", recursive = TRUE, showWarnings = FALSE)
writeLines(capture.output(print(result)), "output/validation/v03_adtte.txt")

# A difference stops the script so that run_all.R fails too.
if (diffdf_has_issues(result)) {
  stop("ADTTE validation: differences found, see output/validation/v03_adtte.txt")
} else {
  message("ADTTE validation: base R and admiral derivations match")
}
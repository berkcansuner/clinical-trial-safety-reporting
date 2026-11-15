suppressPackageStartupMessages({
  library(admiral)
  library(pharmaversesdtm)
  library(dplyr)
  library(lubridate)
  library(stringr)
})

dir.create("output/adam", recursive = TRUE, showWarnings = FALSE)
dir.create("output/tlf", recursive = TRUE, showWarnings = FALSE)
dir.create("output/validation", recursive = TRUE, showWarnings = FALSE)

# Column order for all outputs: actual treatment, placebo first (SAP 6).
trt_levels <- c("Placebo", "Xanomeline Low Dose", "Xanomeline High Dose")

read_sdtm <- function(name) {
  convert_blanks_to_na(get(name, envir = asNamespace("pharmaversesdtm")))
}

# A record counts as a dose if active drug was given, or if placebo was given
# (placebo is recorded with EXDOSE = 0).
is_valid_dose <- function(exdose, extrt) {
  exdose > 0 | (exdose == 0 & str_detect(extrt, "PLACEBO"))
}

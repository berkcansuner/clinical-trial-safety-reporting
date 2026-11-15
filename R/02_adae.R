# ADAE: Adverse Events Analysis Dataset
# Inputs: AE (pharmaversesdtm), ADSL (output/adam/adsl.rds)
# Spec: docs/sap.md, section 4

source("R/00_setup.R")

ae <- read_sdtm("ae")
adsl <- readRDS("output/adam/adsl.rds")

# Subject-level variables needed for the treatment-emergent rule and for T-3.

adae <- ae %>%
  derive_vars_merged(
    dataset_add = adsl,
    by_vars = exprs(STUDYID, USUBJID),
    new_vars = exprs(TRTSDT, TRTEDT, TRT01A, TRT01P, SAFFL)
  )

# Analysis dates ----
# Start: missing day/month imputed to the first; if the partial date could fall
# on or after TRTSDT, imputed to TRTSDT (conservative for the TEAE rule).
# End: not imputed (no partial end dates in the data).

adae <- adae %>%
  derive_vars_dt(
    dtc = AESTDTC,
    new_vars_prefix = "AST",
    highest_imputation = "M",
    date_imputation = "first",
    min_dates = exprs(TRTSDT)
  ) %>%
  derive_vars_dt(dtc = AEENDTC, new_vars_prefix = "AEN") %>%
  derive_vars_dy(reference_date = TRTSDT, source_vars = exprs(ASTDT, AENDT))

# Treatment-emergent flag ----
# Start on or after TRTSDT and no later than TRTEDT + 30 days.

adae <- adae %>%
  derive_var_trtemfl(
    start_date = ASTDT,
    end_date = AENDT,
    trt_start_date = TRTSDT,
    trt_end_date = TRTEDT,
    end_window = 30
  )

saveRDS(adae, "output/adam/adae.rds")
message(
  "ADAE: ", nrow(adae), " records, ",
  sum(adae$TRTEMFL == "Y", na.rm = TRUE), " treatment-emergent"
)

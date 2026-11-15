# ADSL: Subject-Level Analysis Dataset
# Inputs: DM, DS, EX, AE, LB (pharmaversesdtm, CDISC pilot study CDISCPILOT01)
# Spec: docs/sap.md, section 3

source("R/00_setup.R")

dm <- read_sdtm("dm")
ds <- read_sdtm("ds")
ex <- read_sdtm("ex")
ae <- read_sdtm("ae")
lb <- read_sdtm("lb")

# Grouping functions ----

format_agegr1 <- function(age) {
  case_when(
    age < 18 ~ "<18",
    between(age, 18, 64) ~ "18-64",
    age > 64 ~ ">64",
    TRUE ~ "Missing"
  )
}

# Study-specific age groups for T-1 (SAP 3): AGEGR1 is uninformative here.
format_agegr2 <- function(age) {
  case_when(
    age < 65 ~ "<65",
    between(age, 65, 80) ~ "65-80",
    age > 80 ~ ">80",
    TRUE ~ NA_character_
  )
}

format_racegr1 <- function(race) {
  case_when(
    race == "WHITE" ~ "White",
    !is.na(race) ~ "Non-white",
    TRUE ~ "Missing"
  )
}

format_region1 <- function(country) {
  case_when(
    country %in% c("CAN", "USA") ~ "NA",
    !is.na(country) ~ "RoW",
    TRUE ~ "Missing"
  )
}

format_eosstt <- function(dsdecod) {
  case_when(
    dsdecod == "COMPLETED" ~ "COMPLETED",
    dsdecod == "SCREEN FAILURE" ~ NA_character_,
    !is.na(dsdecod) ~ "DISCONTINUED",
    TRUE ~ "ONGOING"
  )
}

format_lddthgr1 <- function(days) {
  case_when(
    days <= 30 ~ "<= 30",
    days > 30 ~ "> 30",
    TRUE ~ NA_character_
  )
}

# Treatment start and end ----
# Missing times are imputed (start: 00:00, end: 23:59:59). Dates are not imputed.

ex_dtm <- ex %>%
  derive_vars_dtm(dtc = EXSTDTC, new_vars_prefix = "EXST") %>%
  derive_vars_dtm(dtc = EXENDTC, new_vars_prefix = "EXEN", time_imputation = "last")

adsl <- dm %>%
  mutate(TRT01P = ARM, TRT01A = ACTARM) %>%
  derive_vars_merged(
    dataset_add = ex_dtm,
    by_vars = exprs(STUDYID, USUBJID),
    filter_add = is_valid_dose(EXDOSE, EXTRT) & !is.na(EXSTDTM),
    new_vars = exprs(TRTSDTM = EXSTDTM, TRTSTMF = EXSTTMF),
    order = exprs(EXSTDTM, EXSEQ),
    mode = "first"
  ) %>%
  derive_vars_merged(
    dataset_add = ex_dtm,
    by_vars = exprs(STUDYID, USUBJID),
    filter_add = is_valid_dose(EXDOSE, EXTRT) & !is.na(EXENDTM),
    new_vars = exprs(TRTEDTM = EXENDTM, TRTETMF = EXENTMF),
    order = exprs(EXENDTM, EXSEQ),
    mode = "last"
  ) %>%
  derive_vars_dtm_to_dt(source_vars = exprs(TRTSDTM, TRTEDTM)) %>%
  derive_var_trtdurd()

# Disposition ----

ds_dt <- derive_vars_dt(ds, dtc = DSSTDTC, new_vars_prefix = "DSST")

adsl <- adsl %>%
  derive_vars_merged(
    dataset_add = ds_dt,
    by_vars = exprs(STUDYID, USUBJID),
    filter_add = DSCAT == "DISPOSITION EVENT" & DSDECOD == "SCREEN FAILURE",
    new_vars = exprs(SCRFDT = DSSTDT)
  ) %>%
  derive_vars_merged(
    dataset_add = ds_dt,
    by_vars = exprs(STUDYID, USUBJID),
    filter_add = DSCAT == "DISPOSITION EVENT" & DSDECOD != "SCREEN FAILURE",
    new_vars = exprs(EOSDT = DSSTDT)
  ) %>%
  derive_vars_merged(
    dataset_add = ds_dt,
    by_vars = exprs(STUDYID, USUBJID),
    filter_add = DSCAT == "DISPOSITION EVENT",
    new_vars = exprs(EOSSTT = format_eosstt(DSDECOD)),
    missing_values = exprs(EOSSTT = "ONGOING")
  ) %>%
  # Reason for discontinuation, used in T-2 (SAP 3).
  derive_vars_merged(
    dataset_add = ds_dt,
    by_vars = exprs(STUDYID, USUBJID),
    filter_add = DSCAT == "DISPOSITION EVENT" &
      !DSDECOD %in% c("COMPLETED", "SCREEN FAILURE"),
    new_vars = exprs(DCSREAS = DSDECOD)
  ) %>%
  derive_vars_merged(
    dataset_add = ds_dt,
    by_vars = exprs(STUDYID, USUBJID),
    filter_add = DSCAT == "OTHER EVENT" & DSDECOD == "FINAL RETRIEVAL VISIT",
    new_vars = exprs(FRVDT = DSSTDT)
  ) %>%
  derive_vars_merged(
    dataset_add = ds_dt,
    by_vars = exprs(STUDYID, USUBJID),
    filter_add = DSDECOD == "RANDOMIZED",
    new_vars = exprs(RANDDT = DSSTDT)
  )

# Death ----
# Partial death dates are imputed to the first day/month.

adsl <- adsl %>%
  derive_vars_dt(
    dtc = DTHDTC,
    new_vars_prefix = "DTH",
    highest_imputation = "M",
    date_imputation = "first"
  ) %>%
  derive_vars_duration(new_var = DTHADY, start_date = TRTSDT, end_date = DTHDT) %>%
  derive_vars_duration(
    new_var = LDDTHELD,
    start_date = TRTEDT,
    end_date = DTHDT,
    add_one = FALSE
  ) %>%
  derive_vars_extreme_event(
    by_vars = exprs(STUDYID, USUBJID),
    events = list(
      event(
        dataset_name = "ae",
        condition = AEOUT == "FATAL",
        set_values_to = exprs(DTHCAUS = AEDECOD, DTHDOM = DOMAIN)
      ),
      event(
        dataset_name = "ds",
        condition = DSDECOD == "DEATH" & grepl("DEATH DUE TO", DSTERM),
        set_values_to = exprs(DTHCAUS = DSTERM, DTHDOM = DOMAIN)
      )
    ),
    source_datasets = list(ae = ae, ds = ds),
    tmp_event_nr_var = event_nr,
    order = exprs(event_nr),
    mode = "first",
    new_vars = exprs(DTHCAUS, DTHDOM)
  ) %>%
  mutate(
    DTHCGR1 = case_when(
      is.na(DTHDOM) ~ NA_character_,
      DTHDOM == "AE" ~ "ADVERSE EVENT",
      str_detect(DTHCAUS, "PROGRESSIVE DISEASE|DISEASE RELAPSE") ~ "PROGRESSIVE DISEASE",
      TRUE ~ "OTHER"
    )
  )

# Last known alive date ----
# Latest of: AE start, AE end, lab sample date, treatment end date.

adsl <- adsl %>%
  derive_vars_extreme_event(
    by_vars = exprs(STUDYID, USUBJID),
    events = list(
      event(
        dataset_name = "ae",
        order = exprs(AESTDTC, AESEQ),
        condition = !is.na(AESTDTC),
        set_values_to = exprs(
          LSTALVDT = convert_dtc_to_dt(AESTDTC, highest_imputation = "M"),
          seq = AESEQ
        )
      ),
      event(
        dataset_name = "ae",
        order = exprs(AEENDTC, AESEQ),
        condition = !is.na(AEENDTC),
        set_values_to = exprs(
          LSTALVDT = convert_dtc_to_dt(AEENDTC, highest_imputation = "M"),
          seq = AESEQ
        )
      ),
      event(
        dataset_name = "lb",
        order = exprs(LBDTC, LBSEQ),
        condition = !is.na(LBDTC),
        set_values_to = exprs(
          LSTALVDT = convert_dtc_to_dt(LBDTC, highest_imputation = "M"),
          seq = LBSEQ
        )
      ),
      event(
        dataset_name = "adsl",
        condition = !is.na(TRTEDT),
        set_values_to = exprs(LSTALVDT = TRTEDT, seq = NA_integer_)
      )
    ),
    source_datasets = list(ae = ae, lb = lb, adsl = adsl),
    tmp_event_nr_var = event_nr,
    order = exprs(LSTALVDT, seq, event_nr),
    mode = "last",
    new_vars = exprs(LSTALVDT)
  )

# Population flags and groupings ----
# SAFFL: subject received at least one dose of study treatment (SAP 2).

adsl <- adsl %>%
  derive_var_merged_exist_flag(
    dataset_add = ex,
    by_vars = exprs(STUDYID, USUBJID),
    new_var = SAFFL,
    condition = is_valid_dose(EXDOSE, EXTRT),
    false_value = "N",
    missing_value = "N"
  ) %>%
  mutate(
    AGEGR1 = format_agegr1(AGE),
    AGEGR2 = format_agegr2(AGE),
    RACEGR1 = format_racegr1(RACE),
    REGION1 = format_region1(COUNTRY),
    LDDTHGR1 = format_lddthgr1(LDDTHELD),
    DTH30FL = if_else(LDDTHGR1 == "<= 30", "Y", NA_character_),
    DTHA30FL = if_else(LDDTHGR1 == "> 30", "Y", NA_character_),
    DTHB30FL = if_else(DTHDT <= TRTSDT + 30, "Y", NA_character_),
    DOMAIN = NULL
  )

saveRDS(adsl, "output/adam/adsl.rds")
message("ADSL: ", nrow(adsl), " subjects, ", ncol(adsl), " variables")

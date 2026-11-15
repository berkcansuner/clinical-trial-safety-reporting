# ADTTE: Time-to-Event Analysis Dataset, time to first dermatologic event (TTDE)
# Inputs: ADSL, ADAE (output/adam)
# Spec: docs/sap.md, section 5

source("R/00_setup.R")

adsl <- readRDS("output/adam/adsl.rds")
adae <- readRDS("output/adam/adae.rds")

# Safety set only. CENSDT_TRT: end of the observation period, same window as
# the treatment-emergent rule (SAP 4).

adsl_saf <- adsl %>%
  filter(SAFFL == "Y") %>%
  mutate(CENSDT_TRT = TRTEDT + 30)

# Event: first AE in the pilot dermatologic category (pilot ADAE.CQ01NAM, set by
# blinded medical review) starting from TRTSDT to TRTEDT + 30.
# Ties on the same date: lowest AESEQ.
# The window must stay in this filter: derive_param_tte always prefers an event
# over a censoring and does not compare it with the censoring date.

derm_event <- event_source(
  dataset_name = "adae",
  filter = (str_detect(AEDECOD, "APPLICATION|DERMATITIS|ERYTHEMA|BLISTER") |
    (AEBODSYS == "SKIN AND SUBCUTANEOUS TISSUE DISORDERS" &
      !AEDECOD %in% c("COLD SWEAT", "HYPERHIDROSIS", "ALOPECIA"))) &
    ASTDT >= TRTSDT & ASTDT <= TRTEDT + 30,
  date = ASTDT,
  order = exprs(AESEQ),
  set_values_to = exprs(
    EVNTDESC = "DERMATOLOGIC EVENT",
    SRCDOM = "ADAE",
    SRCVAR = "ASTDT",
    SRCSEQ = AESEQ
  )
)

# Censoring: earlier of TRTEDT + 30 and EOSDT; EOSDT when TRTEDT is missing.
# A subject is not at risk after leaving the study.

end_of_obs <- censor_source(
  dataset_name = "adsl",
  filter = !is.na(TRTEDT) & CENSDT_TRT <= EOSDT,
  date = CENSDT_TRT,
  set_values_to = exprs(
    EVNTDESC = "END OF TREATMENT + 30 DAYS",
    SRCDOM = "ADSL",
    SRCVAR = "TRTEDT"
  )
)

end_of_study <- censor_source(
  dataset_name = "adsl",
  filter = is.na(TRTEDT) | EOSDT < CENSDT_TRT,
  date = EOSDT,
  set_values_to = exprs(
    EVNTDESC = "END OF STUDY",
    SRCDOM = "ADSL",
    SRCVAR = "EOSDT"
  )
)

adtte <- derive_param_tte(
  dataset_adsl = adsl_saf,
  source_datasets = list(adsl = adsl_saf, adae = adae),
  start_date = TRTSDT,
  event_conditions = list(derm_event),
  censor_conditions = list(end_of_obs, end_of_study),
  set_values_to = exprs(
    PARAMCD = "TTDE",
    PARAM = "Time to First Dermatologic Event (days)"
  )
) %>%
  # AVAL in days; the day of first dose is day 1.
  derive_vars_duration(new_var = AVAL, start_date = STARTDT, end_date = ADT) %>%
  derive_vars_merged(
    dataset_add = adsl_saf,
    by_vars = exprs(STUDYID, USUBJID),
    new_vars = exprs(TRT01A, SAFFL)
  )

saveRDS(adtte, "output/adam/adtte.rds")
message(
  "ADTTE: ", nrow(adtte), " subjects, ",
  sum(adtte$CNSR == 0), " events, ", sum(adtte$CNSR == 1), " censored"
)

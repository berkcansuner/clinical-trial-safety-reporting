# Statistical analysis plan (safety reporting)

Status: final. The rules were checked against the original CDISC pilot SAP and
CSR (see Sources). Where this plan differs from the pilot, section 7 says how
and why.

## 1. Study

Source data: `pharmaversesdtm`, derived from the CDISC SDTM/ADaM pilot study
CDISCPILOT01.

Randomized, multi-center, double-blind, placebo-controlled, parallel-group
study of a xanomeline transdermal patch (50 cm2 low dose, 75 cm2 high dose) in
subjects with mild to moderate Alzheimer's disease, followed for 26 weeks.
Arms: Placebo, Xanomeline Low Dose, Xanomeline High Dose.
Verified against the pilot CSR synopsis (see Sources at the end).

Scope of this project: safety analyses only. The efficacy questionnaire data
(ADAS-Cog, CIBIC+) are not included in `pharmaversesdtm`, so efficacy
populations and endpoints are out of scope.

## 2. Analysis sets

| Set | Definition | Flag |
|---|---|---|
| Screened | All subjects in DM | none |
| Safety | Subjects who received at least one dose of study treatment (active or placebo) | SAFFL = "Y" |

Counts from the derived ADSL:

| Actual treatment (TRT01A) | Safety set |
|---|---|
| Placebo | 86 |
| Xanomeline Low Dose | 96 |
| Xanomeline High Dose | 72 |
| Screen failures (excluded) | 52 |

Planned arms (ARM) are 86 / 84 / 84. Actual arms differ: 12 subjects
randomized to high dose are recorded under low dose in ACTARM.

Safety tables are summarized by actual treatment (TRT01A), not planned
treatment (TRT01P).
Reason: adverse events relate to the drug a subject actually received. In the
data, the 12 subjects who moved were randomized to high dose and discontinued
within the first 14 days, during titration, having received only 54 mg (one EX
record each), so ACTARM is low dose. Exception: T-2 uses TRT01P (section 6).

## 3. ADSL (subject-level dataset)

Derived in `R/01_adsl.R`. Core derivations follow the admiral ADSL template and
are validated against `pharmaverseadam::adsl` (`validation/v01_adsl.R`).

Key rules:

- TRTSDTM / TRTEDTM: first and last valid dose in EX. A valid dose is
  EXDOSE > 0, or EXDOSE = 0 when the treatment is placebo. Missing times are
  imputed (start 00:00, end 23:59:59). Dates are not imputed.
- TRTDURD: TRTEDT - TRTSDT + 1.
- EOSSTT: COMPLETED, DISCONTINUED or ONGOING from DS disposition events.
- DCSREAS (study-specific, used in T-2): reason for discontinuation of study.
  DSDECOD of the DS disposition event when EOSSTT = "DISCONTINUED", missing
  otherwise. Reason: outputs are produced from ADaM only, so the reason must be
  in ADSL. The reference ADSL does not have it.
- DTHDT: partial death dates imputed to the first day/month.
- LSTALVDT: latest of AE start, AE end, lab date and treatment end date.
- AGEGR2 (study-specific, used in T-1): "<65", "65-80", ">80" years.
  Reason: AGEGR1 from the admiral template ("18-64", ">64") puts 87% of this
  elderly population in one group.
  Verified: these are the age categories of the pilot SAP (section 9.2) and
  of AGEGR1 in the pilot ADSL define.xml. The placebo counts in T-1
  (14 / 42 / 30) equal those in the pilot CSR demographics table.

## 4. ADAE (adverse events)

Derived in `R/02_adae.R`, validated against `pharmaverseadam::adae`
(`validation/v02_adae.R`).

- Treatment-emergent (TRTEMFL = "Y"): AE start date (ASTDT) on or after TRTSDT
  and no later than TRTEDT + 30 days.
  Reason: The effect of study drug does not stop at the last dose, so events
  that start shortly after treatment ends may still be caused by it. A 30-day
  window is a common convention for safety analyses and covers this carry-over
  period without counting events that are too late to be linked to treatment.
  It is also the rule used in the reference ADaM data, which keeps the
  validation comparable.
  Effect in the data: 1122 of 1191 AE records are treatment-emergent. With
  N = 0 there would be 1086; with N = 60, 1126 (one extra subject,
  01-705-1303, pruritus and rash 37 days after the last dose).
- Partial AE start dates: a missing day or month is imputed to the first
  day/month. If the partial date could fall on or after TRTSDT (same month, or
  same year for year-only dates), it is imputed to TRTSDT instead. The
  imputation level is kept in ASTDTF. End dates are not imputed.
  Reason: When the true start date is unknown and the event may have started
  on or after the first dose, the conservative choice for safety is to count
  it as treatment-emergent rather than risk missing a possible drug effect.
  Imputing to TRTSDT, instead of the first of the month, prevents an event
  from being placed before treatment only because of how the missing day was
  filled in.
  Effect in the data: 26 records have a partial start date (11 year only,
  15 year-month). None falls in the month or year of TRTSDT, so the rule
  gives the same flags as plain first-day imputation (6 of the 26 are
  treatment-emergent).
- Missing AE start dates: an AE with a completely missing start date is
  treatment-emergent unless it ended before TRTSDT.
  Reason: without a start date it cannot be shown that the event began before
  treatment, so the conservative choice is to count it; an end date before
  TRTSDT is the only evidence that rules this out.
  Effect in the data: no AE has a missing start date.
- Coding: MedDRA system organ class (AEBODSYS) and preferred term (AEDECOD).

## 5. ADTTE (time to first dermatologic event)

Derived in `R/03_adtte.R` (admiral). No reference dataset exists for this
endpoint, so the validation is a second derivation in base R
(`validation/v03_adtte.R`), compared with diffdf.

- Event: first AE in the pilot category of dermatologic events (ADAE.CQ01NAM
  in the pilot define.xml): AEDECOD contains "APPLICATION", "DERMATITIS",
  "ERYTHEMA" or "BLISTER", or AEBODSYS is "SKIN AND SUBCUTANEOUS TISSUE
  DISORDERS" and AEDECOD is not COLD SWEAT, HYPERHIDROSIS or ALOPECIA.
  Which AEs fall inside the observation period is set by the censoring rule.
  Reason: this is the study's own definition. The pilot SAP asked for a
  category set by blinded medical review of the coded terms before
  unblinding, so it was not chosen after seeing the results. It also fits
  the clinical picture better than a rule built only on MedDRA groups: the
  patch causes skin reactions at the application site, which MedDRA codes to
  the general disorders SOC, so the category reaches outside the skin SOC to
  include them. Sweating (hyperhidrosis, cold sweat) is a systemic
  cholinergic effect of xanomeline, a muscarinic agonist, and alopecia is not
  a reaction to a patch, so they are left out although MedDRA places them in
  the skin SOC.
  Known limitation: the rule searches the term text, so it also picks up
  PHARYNGEAL ERYTHEMA (respiratory SOC, 2 records), which is not a skin
  event. It is kept so the category stays the same as in the pilot. It
  changes no subject's count.
  Effect in the data (treatment-emergent AEs, safety set): subjects with an
  event are 29/86 (33.7%) placebo, 63/96 (65.6%) low dose, 59/72 (81.9%)
  high dose. The earlier definition used in this project (skin SOC or
  "APPLICATION SITE" PT) gave 30 / 65 / 61.
  Check: the validation reproduces the pilot CSR counts (section 7).
- Origin: TRTSDT.
- Censoring: an event must start from TRTSDT to TRTEDT + 30 days, the same
  window as the treatment-emergent rule (section 4), so events are exactly the
  dermatologic TEAEs. Subjects without such an event are censored at the
  earlier of TRTEDT + 30 and EOSDT (end of study). When TRTEDT is missing,
  they are censored at EOSDT.
  Reason: using one window for "caused by treatment" in both ADAE and ADTTE
  keeps the Kaplan-Meier results consistent with T-3 and avoids counting late
  events that the TEAE rule has already judged too far from dosing. Most
  subjects leave the study within days of their last dose, so TRTEDT + 30
  alone would keep them at risk after they were no longer observed (94 of 103
  censored subjects; two placebo subjects would be censored about 30 days
  after death, where EOSDT equals the death date). EOSDT is the last date a
  subject is known to be event-free on study. No AE starts after EOSDT, so
  the cap removes no events.
  The alternatives change few events: censoring at TRTEDT loses 3 events,
  counting AEs up to EOSDT adds 1 (subject 01-705-1303, high dose, 37 days
  after the last dose). Two subjects (01-705-1018 placebo, 01-705-1382 low
  dose) have no TRTEDT and no AEs.
  Effect in the data: events 29/86 placebo, 63/96 low dose, 59/72 high dose.
  Note: far more subjects stop treatment for adverse events on xanomeline
  (49 low dose, 35 high dose) than on placebo (8), so censoring may not be
  independent of the event risk. Interpret the Kaplan-Meier estimates with
  this in mind.
- Analysis set: Safety set, by TRT01A.

## 6. Outputs

| ID | Output | Analysis set | Method |
|---|---|---|---|
| T-1 | Demographics and baseline characteristics | Safety | n, mean, SD, median, min, max; n (%) |
| T-2 | Subject disposition | Safety | n (%) |
| T-3 | Treatment-emergent AEs by SOC and PT | Safety | Subjects with at least one event, n (%) |
| F-1 | Kaplan-Meier plot, time to first dermatologic event | Safety | KM estimate; one log-rank test over the three arms, nominal (see below) |

Percentages use the number of subjects in the analysis set per treatment as
the denominator. Columns are actual treatment (TRT01A): Placebo, Xanomeline
Low Dose, Xanomeline High Dose, except T-2 (see below). Tables are produced
with rtables/tern.

T-1 content: age in years (n, mean (SD), median, min - max); age group AGEGR2;
sex; race; ethnicity (n (%)). Not included: country (all subjects are from the
USA); height, weight and BMI (in VS, not in ADSL).

T-2 content: completed study; discontinued study; reason for discontinuation
(DCSREAS), all reasons shown, including zero counts. Reasons are sorted by
total count over all arms, highest first; ties alphabetically.
- Columns: planned (randomized) treatment, TRT01P, in the same order.
  Reason: disposition describes what happened to the subjects randomized to
  each arm (ICH E3, 10.1). Discontinuation is an outcome of treatment, so
  grouping by the dose received moves outcomes between arms.
  Effect in the data: 12 subjects randomized to high dose discontinued within
  the first 14 days, during titration, and received only 54 mg, so TRT01A is
  low dose for them. By TRT01A the arms are 96 low / 72 high, and completion is
  26.0% low / 37.5% high. By TRT01P the arms are 84 / 84, and completion is
  29.8% / 32.1%. Grouping by TRT01A would make high dose look better tolerated.
  T-1, T-3 and F-1 stay on TRT01A, because adverse events relate to the drug
  actually received. A footnote in T-2 explains the difference in N.

T-3 content: treatment-emergent AEs (TRTEMFL = "Y") in the safety set.
- First row: subjects with at least one TEAE. Then each SOC (AEBODSYS) with
  the subjects with at least one TEAE in that SOC, and under it each PT
  (AEDECOD). A subject is counted once per row, however many events they had.
  No event counts.
- All PTs are shown, no frequency threshold.
  Reason: this is the complete TEAE table. A threshold would remove rare but
  important events: the 3 serious AEs (2 syncope, 1 partial seizure) occur in
  1 or 2 subjects each. Effect in the data: 23 SOCs, 230 PTs; 24 PTs reach 5%
  in at least one arm, 135 PTs occur in a single subject.
- SOCs, and PTs within each SOC, are sorted by the number of subjects over
  all arms, highest first; ties alphabetically. Same rule as T-2, so the most
  frequent events are seen first.

F-1 content: Kaplan-Meier curves of time to first dermatologic event (ADTTE,
PARAMCD = "TTDE", AVAL in days, event when CNSR = 0) by TRT01A, with censoring
marks, a number-at-risk table, and the median time with its 95% confidence
interval per arm. Confidence intervals use the log-log transformation.
Reason for log-log: the interval stays between 0 and 1, and it is the default
of SAS PROC LIFETEST, so results are comparable with SAS-based programs.
- Log-rank test: one unstratified log-rank test of equality of the three
  curves (2 degrees of freedom) is reported on the figure, labelled nominal
  and exploratory. No pairwise tests.
  Reason: the study was not designed or powered for this endpoint, which was
  defined for this analysis, so any p-value is descriptive. One test fixed in
  advance avoids a multiple-comparison problem; pairwise tests against
  placebo would add p-values without a plan to control the error rate. The
  test assumes that censoring is independent of the risk of the event. That
  is doubtful here (section 5: far more discontinuations for adverse events
  on xanomeline), so the figure carries this caveat in a footnote. The
  decision was made before the test result was seen.

## 7. Differences from the pilot SAP

The pilot SAP and CSR were checked for the rules used here. Differences that
remain by design:

- Treatment-emergent window: the pilot counts every AE that starts on or after
  the first dose, with no upper limit. Here the limit is TRTEDT + 30 days
  (section 4), as in the reference ADaM data in `pharmaverseadam`.
- ADTTE censoring: the pilot censors at the subject's reference end date
  (RFENDTC). Here censoring is at the earlier of TRTEDT + 30 and EOSDT
  (section 5).
- T-2: the pilot also counts subjects per analysis population and compares
  three discontinuation reasons with Fisher's exact test. Here only the safety
  set is used and no test is done, because efficacy populations are out of
  scope.
- T-3: the pilot compares each active arm with placebo per PT with Fisher's
  exact test. Here the table is descriptive.
- F-1: same analysis as the pilot (PROC LIFETEST with a log-rank test across
  the treatment groups, pre-specified in the pilot SAP; log-log confidence
  intervals are the PROC LIFETEST default).

Check of the source: with the pilot dermatologic rule, no upper limit on the
window, and planned treatment, the subjects with an event are 29 / 62 / 61.
These are the numbers in the pilot CSR (section 12.3.3).

## Sources

- CDISC SDTM/ADaM Pilot Project, submission package:
  https://github.com/cdisc-org/sdtm-adam-pilot-project
  - CSR with the SAP as Appendix 9:
    `updated-pilot-submission-package/900172/m5/53-clin-stud-rep/535-rep-effic-safety-stud/5351-stud-rep-contr/cdiscpilot01/cdiscpilot01.pdf`
  - ADaM define.xml:
    `updated-pilot-submission-package/900172/m5/datasets/cdiscpilot01/analysis/adam/datasets/define.xml`

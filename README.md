# Clinical trial safety reporting pipeline (CDISC)

A clinical trial safety reporting pipeline in R: SDTM data are turned into
ADaM analysis datasets with [admiral](https://pharmaverse.github.io/admiral/),
each dataset is validated, and tables and figures are produced from a written
statistical analysis plan.

Data: CDISC pilot study CDISCPILOT01, as provided in `pharmaversesdtm`
(public, no patient privacy restrictions).

## Status

| Step | Script | Validation | Status |
|---|---|---|---|
| Analysis plan | `docs/sap.md` | Checked against the pilot SAP and CSR | Final |
| ADSL | `R/01_adsl.R` | `validation/v01_adsl.R` vs `pharmaverseadam::adsl` | Done, 57/57 variables match |
| ADAE | `R/02_adae.R` | `validation/v02_adae.R` vs `pharmaverseadam::adae`, plus SAP rule checks | Done, 46/46 variables match |
| ADTTE (time to first dermatologic event) | `R/03_adtte.R` (admiral) | `validation/v03_adtte.R`, second derivation in base R | Done, both derivations match; the event rule reproduces the pilot CSR counts |
| T-1 Demographics | `R/11_t1_demographics.R` | `validation/v11_t1_demographics.R`, every cell recomputed in base R | Done |
| T-2 Disposition (by randomized treatment) | `R/12_t2_disposition.R` | `validation/v12_t2_disposition.R`, every cell recomputed in base R from SDTM DS | Done |
| T-3 TEAEs by SOC and PT | `R/13_t3_teae.R` | `validation/v13_t3_teae.R`, every cell and the row order recomputed in base R | Done |
| F-1 Kaplan-Meier, time to first dermatologic event | `R/14_f1_km.R` | `validation/v14_f1_km.R`, KM estimates, medians, numbers at risk and log-rank test recomputed in base R without the survival package | Done |

ADSL core derivations follow the admiral ADSL template. The reference dataset
was built from the same template, so a full match shows the pipeline runs
correctly. It does not show independent work. The study-specific parts of this
project are the analysis plan, ADAE, ADTTE and the outputs.

ADTTE has no reference dataset. It is validated by a second derivation in base
R (no admiral), written from the analysis plan before the admiral code. Both
derivations were written by the same programmer, so this is not independent
double programming in the regulatory sense: a misreading of the plan shared by
both would not be caught.

The dermatologic event is the pilot study's own category (ADAE.CQ01NAM in the
pilot define.xml). As a check of the source, the validation applies it the way
the pilot did (no upper limit on the treatment-emergent window, planned
treatment) and gets 29 / 62 / 61 subjects with an event, the numbers in the
pilot CSR. The analysis itself uses the 30-day window and actual treatment;
`docs/sap.md` section 7 lists every difference from the pilot.

## Limitations

- ADTTE has no AVALU or CNSDTDSC; units (days) and censoring reasons are in
  PARAM and EVNTDESC.
- Discontinuations for adverse events are much more frequent on xanomeline, so
  censoring in F-1 may not be independent of the event risk. The figure says so
  in a footnote.
- Efficacy data (ADAS-Cog, CIBIC+) are not in `pharmaversesdtm`, so the
  project covers safety only.

## Run

```r
source("R/install_packages.R")
```

```
Rscript run_all.R
```

Outputs are written to `output/` (not tracked in git).

## Structure

```
docs/sap.md          analysis plan
R/00_setup.R         packages, helpers, output folders
R/01_adsl.R          subject-level dataset
R/02_adae.R          adverse events dataset
R/03_adtte.R         time to first dermatologic event
R/1x_*.R             tables and figure (rtables/tern), written to output/tlf/
validation/          comparisons against reference or second derivation
run_all.R            runs every step in order
```

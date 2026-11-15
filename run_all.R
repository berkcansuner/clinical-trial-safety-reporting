# Run from the project root: Rscript run_all.R
# Each step runs in its own R session so that no step depends on objects left
# in memory by an earlier one.

steps <- c(
  "R/01_adsl.R",
  "validation/v01_adsl.R",
  "R/02_adae.R",
  "validation/v02_adae.R",
  "R/03_adtte.R",
  "validation/v03_adtte.R",
  "R/11_t1_demographics.R",
  "validation/v11_t1_demographics.R",
  "R/12_t2_disposition.R",
  "validation/v12_t2_disposition.R",
  "R/13_t3_teae.R",
  "validation/v13_t3_teae.R",
  "R/14_f1_km.R",
  "validation/v14_f1_km.R"
)

rscript <- file.path(R.home("bin"), "Rscript")

for (step in steps) {
  message("Running ", step)
  status <- system2(rscript, step)
  if (status != 0) stop("Step failed: ", step)
}

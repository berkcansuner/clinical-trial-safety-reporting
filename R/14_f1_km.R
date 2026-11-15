# F-1: Kaplan-Meier plot, time to first dermatologic event
# Input: ADTTE (output/adam/adtte.rds)
# Spec: docs/sap.md, sections 5 and 6
# Writes the figure and the numbers shown on it, so they can be validated.

source("R/00_setup.R")
suppressPackageStartupMessages({
  library(survival)
  library(tern)
})

adtte <- readRDS("output/adam/adtte.rds") %>%
  filter(PARAMCD == "TTDE") %>%
  mutate(
    TRT01A = factor(TRT01A, levels = trt_levels),
    is_event = CNSR == 0
  )

xticks <- seq(0, 196, by = 28)

# Log-log confidence intervals (SAP 6, F-1). One setting for the numbers and the
# plot, so the plotted medians are the validated ones.
ci_type <- "log-log"
fit <- survfit(Surv(AVAL, is_event) ~ TRT01A, data = adtte, conf.type = ci_type)

# One log-rank test over the three arms, reported as nominal (SAP 6, F-1).
lr <- survdiff(Surv(AVAL, is_event) ~ TRT01A, data = adtte)
lr_df <- length(lr$n) - 1
lr_p <- pchisq(lr$chisq, df = lr_df, lower.tail = FALSE)
p_text <- if (lr_p < 0.001) "p < 0.001" else sprintf("p = %.3f", lr_p)

footnote <- c(
  "Event: first treatment-emergent adverse event in the pilot dermatologic category (SAP 5).",
  paste0(
    "Log-rank test of equality of the three curves: ", p_text,
    " (nominal, exploratory; the study was not designed for this endpoint)."
  ),
  "The test assumes censoring is independent of the event risk; discontinuations for",
  "adverse events were more frequent on xanomeline. Median and 95% CI: log-log method."
)

arm_of <- function(strata) sub("^TRT01A=", "", as.character(strata))

s <- summary(fit)
km <- data.frame(
  TRT01A = arm_of(s$strata), time = s$time, n.risk = s$n.risk, n.event = s$n.event,
  surv = s$surv, std.err = s$std.err, lower = s$lower, upper = s$upper
)

tab <- summary(fit)$table
median_tbl <- data.frame(
  TRT01A = arm_of(rownames(tab)),
  median = tab[, "median"], lower = tab[, "0.95LCL"], upper = tab[, "0.95UCL"],
  row.names = NULL
)

r <- summary(fit, times = xticks, extend = TRUE)
at_risk <- data.frame(TRT01A = arm_of(r$strata), time = r$time, n.risk = r$n.risk)

saveRDS(
  list(
    km = km, median = median_tbl, at_risk = at_risk,
    logrank = list(chisq = lr$chisq, df = lr_df, p = lr_p, p_text = p_text),
    footnote = footnote
  ),
  "output/tlf/f1_km_stats.rds"
)

plot <- g_km(
  df = adtte,
  variables = list(tte = "AVAL", is_event = "is_event", arm = "TRT01A"),
  control_surv = control_surv_timepoint(conf_type = ci_type),
  xticks = xticks,
  xlab = "Days since first dose",
  ylab = "Probability of no dermatologic event",
  ylim = c(0, 1),
  title = "Figure F-1: Time to First Dermatologic Event, Kaplan-Meier Estimate (Safety Set)",
  footnotes = paste(footnote, collapse = "\n"),
  annot_surv_med = TRUE,
  annot_at_risk = TRUE
)

png("output/tlf/f1_km.png", width = 10, height = 7.5, units = "in", res = 150)
print(plot)
invisible(dev.off())
message("F-1: written to output/tlf/f1_km.png")

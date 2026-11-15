# Validation: recompute the numbers behind F-1 in base R, without the survival
# package, and compare with output/tlf/f1_km_stats.rds:
# Kaplan-Meier estimates, Greenwood standard errors, log-log confidence limits,
# medians with confidence limits, numbers at risk and the log-rank test.

stats <- readRDS("output/tlf/f1_km_stats.rds")
adtte <- readRDS("output/adam/adtte.rds")
adtte <- adtte[adtte$PARAMCD == "TTDE", ]
arms <- c("Placebo", "Xanomeline Low Dose", "Xanomeline High Dose")
z <- qnorm(0.975)
tol <- sqrt(.Machine$double.eps)

near <- function(x, y) isTRUE(all.equal(x, y, tolerance = 1e-6, check.attributes = FALSE))
problems <- character()
check <- function(ok, what) if (!ok) problems <<- c(problems, what)

# Product-limit estimate at each event time, Greenwood variance, log-log CI.
km_by_hand <- function(time, event) {
  t <- sort(unique(time[event]))
  n <- sapply(t, function(x) sum(time >= x))
  d <- sapply(t, function(x) sum(time == x & event))
  s <- cumprod(1 - d / n)
  se_h <- sqrt(cumsum(d / (n * (n - d))))
  s_ok <- ifelse(s > 0 & s < 1, s, NA)
  data.frame(
    time = t, n.risk = n, n.event = d, surv = s, std.err = s * se_h,
    lower = exp(-exp(log(-log(s_ok)) + z * se_h / abs(log(s_ok)))),
    upper = exp(-exp(log(-log(s_ok)) - z * se_h / abs(log(s_ok))))
  )
}

# First time the curve reaches 0.5; if it stays exactly at 0.5, the midpoint
# to the next drop (the survival package convention).
time_at_half <- function(t, s) {
  i <- which(!is.na(s) & s <= 0.5 + tol)
  if (length(i) == 0) return(NA_real_)
  i <- i[1]
  if (abs(s[i] - 0.5) < tol && i < length(t)) (t[i] + t[i + 1]) / 2 else t[i]
}

for (arm in arms) {
  a <- adtte[adtte$TRT01A == arm, ]
  hand <- km_by_hand(a$AVAL, a$CNSR == 0)

  got <- stats$km[stats$km$TRT01A == arm, ]
  for (v in c("time", "n.risk", "n.event", "surv", "std.err", "lower", "upper")) {
    check(near(got[[v]], hand[[v]]), paste(arm, "KM", v))
  }

  med <- stats$median[stats$median$TRT01A == arm, ]
  check(near(med$median, time_at_half(hand$time, hand$surv)), paste(arm, "median"))
  check(near(med$lower, time_at_half(hand$time, hand$lower)), paste(arm, "median lower CI"))
  check(near(med$upper, time_at_half(hand$time, hand$upper)), paste(arm, "median upper CI"))

  risk <- stats$at_risk[stats$at_risk$TRT01A == arm, ]
  check(near(risk$n.risk, sapply(risk$time, function(x) sum(a$AVAL >= x))), paste(arm, "at risk"))
}
check(identical(stats$at_risk$time[stats$at_risk$TRT01A == arms[1]], seq(0, 196, by = 28)), "at-risk times")

# Log-rank test over the three arms: observed minus expected events and the
# hypergeometric covariance at each event time (SAP 6, F-1).
event <- adtte$CNSR == 0
grp <- factor(adtte$TRT01A, arms)
o_e <- numeric(3)
v <- matrix(0, 3, 3)
for (t in sort(unique(adtte$AVAL[event]))) {
  nj <- as.numeric(table(grp[adtte$AVAL >= t]))
  dj <- as.numeric(table(grp[adtte$AVAL == t & event]))
  n <- sum(nj)
  d <- sum(dj)
  o_e <- o_e + dj - d * nj / n
  if (n > 1) v <- v + d * (n - d) / (n - 1) * (diag(nj / n) - outer(nj, nj) / n^2)
}
chisq <- as.numeric(t(o_e[-1]) %*% solve(v[-1, -1]) %*% o_e[-1])
p <- pchisq(chisq, df = 2, lower.tail = FALSE)
check(near(stats$logrank$chisq, chisq), "log-rank chi-square")
check(stats$logrank$df == 2, "log-rank df")
check(near(stats$logrank$p, p), "log-rank p")
check(any(grepl("nominal", stats$footnote)) && any(grepl(stats$logrank$p_text, stats$footnote, fixed = TRUE)),
      "footnote states the nominal p-value")

check(file.exists("output/tlf/f1_km.png") && file.size("output/tlf/f1_km.png") > 10000, "figure file")

if (length(problems) > 0) {
  stop("F-1 validation: ", length(problems), " differences: ", paste(problems, collapse = "; "))
}
message("F-1 validation: KM estimates, medians, numbers at risk and log-rank test match base R")

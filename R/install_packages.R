pkgs <- c(
  "admiral",
  "pharmaversesdtm",
  "pharmaverseadam",
  "dplyr",
  "lubridate",
  "stringr",
  "diffdf",
  "rtables",
  "tern",
  "survival"
)

missing <- setdiff(pkgs, rownames(installed.packages()))
if (length(missing) > 0) install.packages(missing)

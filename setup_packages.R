# ============================================================================
# R/setup_packages.R  -  The single place that makes sure every package the
# project needs is installed and loaded. Sourced FIRST by run_import.R and
# test_connection.R, so on a brand-new machine everything installs itself 
# with no manual steps. Nobody should have to run install.packages() by hand.
#
# Add a new package here (once) and everyone gets it automatically.
# ============================================================================

required_packages <- c(
  "here",         # project-relative file paths
  "tidyverse",    # dplyr / purrr / readr / stringr / tibble ...
  "sf",           # SF package
  "dplyr",
  "DBI",          # database interface
  "RPostgres"     # PostgreSQL driver
)

# Install only the ones that are missing (first run may take a few minutes).
missing_packages <- setdiff(required_packages, rownames(installed.packages()))
if (length(missing_packages)) {
  message("Installing missing packages: ",
          paste(missing_packages, collapse = ", "),
          "\n(This is a one-off - it can take a few minutes.)")
  install.packages(missing_packages)
}

# Load them all. character.only = TRUE lets us library() from a vector.
invisible(lapply(required_packages, library, character.only = TRUE))

message("Packages ready: ", paste(required_packages, collapse = ", "))

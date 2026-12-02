repos <- c(
  ship = "https://packages.qihs.uni-greifswald.de/repository/ship-snapshot-r/",
  CRAN = "https://cloud.r-project.org/"
)

options(repos = repos, Ncpus = max(1L, parallel::detectCores(logical = TRUE) - 1L))

site_library <- Sys.getenv("DATAQUIER_INSTALL_LIB")
if (!nzchar(site_library)) {
  site_library <- .Library.site[1L]
}
if (!nzchar(site_library) || is.na(site_library)) {
  stop("DATAQUIER_INSTALL_LIB or .Library.site[1L] must point to the runtime library")
}
dir.create(site_library, recursive = TRUE, showWarnings = FALSE)

source("/usr/local/bin/runtime-packages.R", local = TRUE)
packages <- runtime_packages

installed <- rownames(installed.packages(lib.loc = site_library))
missing <- setdiff(packages, installed)
if (length(missing)) {
  install.packages(missing,
    dependencies = c("Depends", "Imports", "LinkingTo"),
    lib = site_library
  )
}

installed <- rownames(installed.packages(lib.loc = site_library))
failed <- setdiff(packages, installed)
if (length(failed)) {
  stop("Failed to install required packages: ", paste(failed, collapse = ", "))
}

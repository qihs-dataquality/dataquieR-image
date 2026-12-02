output <- commandArgs(trailingOnly = TRUE)[[1L]]
if (is.na(output) || !nzchar(output)) {
  stop("Provide the output lockfile path.", call. = FALSE)
}

site_library <- Sys.getenv("DATAQUIER_INSTALL_LIB")
if (!nzchar(site_library)) {
  stop("DATAQUIER_INSTALL_LIB must point to the runtime library.", call. = FALSE)
}
if (!requireNamespace("renv", quietly = TRUE)) {
  stop("renv must be installed before creating a runtime lockfile.", call. = FALSE)
}

repos <- c(
  ship = "https://packages.qihs.uni-greifswald.de/repository/ship-snapshot-r/",
  CRAN = "https://cloud.r-project.org/"
)
options(repos = repos)
libraries <- unique(c(site_library, .Library, .libPaths()))

renv::snapshot(
  library = libraries,
  lockfile = output,
  type = "all",
  prompt = FALSE,
  force = TRUE
)

lock <- renv::lockfile_read(output)
unknown <- names(Filter(function(record) {
  identical(record[["Source"]], "Unknown")
}, lock[["Packages"]]))
unexpected <- setdiff(unknown, "dataquieR")
if (length(unexpected)) {
  stop(
    "Unexpected package source(s) in runtime lock: ",
    paste(unexpected, collapse = ", "),
    call. = FALSE
  )
}

if ("dataquieR" %in% unknown) {
  record <- lock[["Packages"]][["dataquieR"]]
  record[["Source"]] <- "Repository"
  record[["Repository"]] <- "ship"
  record[["RemoteType"]] <- NULL
  record[["RemoteUrl"]] <- NULL
  lock[["Packages"]][["dataquieR"]] <- record
}
lock[["R"]][["Repositories"]] <- as.list(repos)
renv::lockfile_write(lock, output)
renv::lockfile_validate(lockfile = output, error = TRUE)

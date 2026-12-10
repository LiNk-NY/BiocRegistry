## fetch checks.json for each repository, in parallel
.registry_checks <- function(version, repos) {
    paths <- paste0("packages/", version, "/", unname(repos), "/checks.json")
    res <- .registry_json_many(paths)
    res <- lapply(res, function(x) {
        pkgs <- if (is.null(x)) list() else x[["packages"]]
        if (is.null(pkgs)) list() else pkgs
    })
    names(res) <- names(repos)
    structure(
        res, class = "biocRegistryChecks", version = version, repos = repos
    )
}

#' Check results and gate decisions from the registry, as parsed (experimental)
#'
#' Fetch the registry's `checks.json` for one or more repositories: for each
#' package, the r-universe check result of every build configuration, the
#' propagation (gate) decision and the rules behind it, its current
#' publication and any build of a newer commit that failed. The repositories
#' are fetched in parallel. See [registry] for the registry's status and
#' configuration.
#'
#' This is the raw data. For tables of check results and gate decisions, see
#' `BiocPropagate::biocCheckResults()` and `BiocPropagate::biocGateDecisions()`,
#' which accept the object returned here as `checks =`, so the file is
#' fetched once for both.
#'
#' @inheritParams biocPkgIndex
#'
#' @param pkgType `character()` One or more of `"software"`,
#'   `"data-experiment"`, `"data-annotation"`, `"workflows"` and `"books"`.
#'   Defaults to `"software"`.
#'
#' @return A `biocRegistryChecks` object: a list named by `pkgType`, each
#'   element a list named by package of that package's `checks.json` entry,
#'   itself a list with elements `repo`, `package`, `published`
#'   (`{version, origin, published_at}` or `NULL`), `gate` (`{version,
#'   propagate, archs, reasons, decided_at}` or `NULL`), `jobs` (one list per
#'   build configuration: `config`, `version`, `r`, `check`, `time_s`, `job`,
#'   `commit`, `gating`) and `failure` (a newer failed build or `NULL`).
#'   Fields may be added, never renamed. Attributes: `version` (a version
#'   number) and `repos` (the registry repositories, named by `pkgType`).
#'
#' @family registry
#'
#' @examples
#' x <- biocChecksData("release", "software")
#' x
#' limma <- x$software$limma
#' limma$gate$propagate
#' vapply(limma$jobs, `[[`, character(1), "check")
#' @export
biocChecksData <- function(version = "release", pkgType = "software") {
    repos <- .registry_pkgtypes(pkgType)
    version <- .registry_version(version)
    .registry_checks(version, repos)
}

#' @export
print.biocRegistryChecks <- function(x, ...) {
    n <- vapply(unclass(x), length, integer(1L))
    cat(
        "<biocRegistryChecks> Bioconductor ", attr(x, "version"), ": ",
        paste0(n, " ", names(n), collapse = ", "), " packages\n",
        sep = ""
    )
    invisible(x)
}

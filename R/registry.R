#' BiocRegistry: a client for the Bioconductor registry (experimental)
#'
#' @description
#' BiocRegistry is a client for the Bioconductor registry (`registry-next`),
#' for developers of tools that use it. It reads package metadata, reverse
#' dependencies, r-universe check results, propagation decisions and build
#' jobs. The registry serves these as a few JSON files per Bioconductor
#' version, so there is no need to download and parse `VIEWS`, `PACKAGES`
#' and `BUILD_STATUS_DB.txt`. [registryJSON()] reaches any other GET
#' endpoint.
#'
#' [biocCheckResults()] and [biocGateDecisions()] turn check results and
#' propagation decisions into tables, and [biocPkgRegistryInfo()] summarises
#' one package's record.
#'
#' **The package is experimental.** The registry is a shadow deployment:
#' nothing reads from it yet, its hostname will change, and fields may be
#' added to its responses.
#'
#' @section Base URL:
#' The registry's base URL is taken, in order, from
#' * the `BiocRegistry.url` option,
#' * the `BIOCREGISTRY_URL` environment variable,
#' * the default, `https://bioc-registry-next.seandavi.workers.dev`.
#'
#' @section Versions:
#' Every function's `version` accepts a Bioconductor version number
#' (`"3.24"`), `"release"`, `"devel"` or a branch name (`"RELEASE_3_24"`).
#' It is resolved to a number with the registry's `versions.json`, and the
#' number is stored in the result's `"version"` attribute.
#'
#' @section Caching:
#' The registry client caches nothing: no HTTP cache, no `BiocFileCache`, no
#' memoisation. Every call fetches current data. The files are small (a few
#' MB at most) and parse in well under a second.
#'
#' To avoid fetching a file twice:
#' * fetch check results once with [biocChecksData()] and pass the result to
#'   every function that needs it, e.g. as `checks =` to
#'   [biocCheckResults()] and [biocGateDecisions()];
#' * long-running consumers, such as Shiny apps, should cache results
#'   themselves (e.g. with `shiny::bindCache()`), where the right lifetime
#'   is known.
#'
#' @section Errors:
#' An HTTP error other than 404, or a network failure, raises an error of
#' class `biocregistry_error` with fields `status` (`NA` for a
#' network failure) and `url`.
#'
#' @seealso [biocRegistryVersions()], [biocPkgIndex()], [biocChecksData()],
#'   [biocJob()], [registryJSON()]
#'
#' @name BiocRegistry-package
#' @aliases BiocRegistry registry biocregistry_error
"_PACKAGE"

.registry_default_url <- "https://bioc-registry-next.seandavi.workers.dev"

.registry_url <- function() {
    env <- Sys.getenv("BIOCREGISTRY_URL", "")
    if (!nzchar(env))
        env <- .registry_default_url
    url <- getOption("BiocRegistry.url", env)
    sub("/+$", "", url)
}

## pkgType (the vocabulary BiocPkgTools uses) -> registry repository
.registry_repos <- c(
    "software" = "bioc",
    "data-experiment" = "data/experiment",
    "data-annotation" = "data/annotation",
    "workflows" = "workflows",
    "books" = "books"
)

.registry_abort <- function(
    message, status = NA_integer_, url = NA_character_
) {
    cond <- structure(
        class = c("biocregistry_error", "error", "condition"),
        list(message = message, call = NULL, status = status, url = url)
    )
    stop(cond)
}

.registry_request <- function(path, query = list()) {
    req <- httr2::request(paste0(.registry_url(), "/", path))
    if (length(query))
        req <- do.call(httr2::req_url_query, c(list(req), query))
    req <- httr2::req_user_agent(
        req,
        paste0("BiocRegistry/", utils::packageVersion("BiocRegistry"))
    )
    req <- httr2::req_timeout(req, 60)
    req <- httr2::req_retry(
        req,
        max_tries = 3,
        is_transient = function(resp)
            httr2::resp_status(resp) %in% c(429L, 503L)
    )
    httr2::req_error(req, is_error = function(resp) FALSE)
}

## turn a response (or the error from performing a request) into parsed JSON,
## NULL for a 404, or a biocregistry_error
.registry_parse <- function(resp, req) {
    url <- req$url
    if (inherits(resp, "error"))
        .registry_abort(
            paste0(
                "could not reach the Bioconductor registry at ", url, ": ",
                conditionMessage(resp)
            ),
            url = url
        )
    status <- httr2::resp_status(resp)
    if (identical(status, 404L))
        return(NULL)
    if (status >= 400L) {
        detail <- tryCatch(
            jsonlite::fromJSON(httr2::resp_body_string(resp))[["error"]],
            error = function(e) NULL
        )
        .registry_abort(
            paste0(
                "Bioconductor registry request failed (HTTP ", status, "): ",
                url,
                if (is.character(detail) && length(detail))
                    paste0("\n  ", detail[[1L]])
            ),
            status = status, url = url
        )
    }
    jsonlite::fromJSON(httr2::resp_body_string(resp), simplifyVector = FALSE)
}

.registry_json <- function(path, query = list()) {
    req <- .registry_request(path, query)
    resp <- tryCatch(httr2::req_perform(req), error = function(e) e)
    .registry_parse(resp, req)
}

## several requests, sent in parallel; results in the order of `paths`
.registry_json_many <- function(paths, queries = NULL) {
    if (is.null(queries))
        queries <- rep(list(list()), length(paths))
    if (length(paths) == 1L)
        return(list(.registry_json(paths[[1L]], queries[[1L]])))
    reqs <- Map(.registry_request, paths, queries)
    resps <- httr2::req_perform_parallel(
        unname(reqs), on_error = "continue", progress = FALSE
    )
    Map(.registry_parse, resps, unname(reqs))
}

.registry_versions_json <- function() {
    x <- .registry_json("packages/versions.json")
    if (is.null(x))
        .registry_abort(
            "the Bioconductor registry has no versions.json", status = 404L,
            url = paste0(.registry_url(), "/packages/versions.json")
        )
    x
}

## resolve 'release', 'devel', 'RELEASE_3_24' or '3.24' to a version number
.registry_version <- function(version, versions = .registry_versions_json()) {
    if (length(version) != 1L || is.na(version))
        stop("'version' must be a single Bioconductor version")
    version <- as.character(version)
    if (version %in% c("release", "devel"))
        return(as.character(versions[[version]]))
    if (grepl("^RELEASE_[0-9]+_[0-9]+$", version))
        version <- gsub("_", ".", sub("^RELEASE_", "", version))
    known <- names(versions[["versions"]])
    if (!version %in% known)
        stop(
            "Unknown Bioconductor version '", version, "'; the registry knows ",
            "'release', 'devel' and ", known[1L], " to ", utils::tail(known, 1L)
        )
    version
}

## pkgType values -> named registry repositories
.registry_pkgtypes <- function(pkgType) {
    pkgType <- match.arg(pkgType, names(.registry_repos), several.ok = TRUE)
    .registry_repos[unique(pkgType)]
}

## --- small extractors for parsed JSON (lists) --------------------------------

.reg_chr <- function(x, field) {
    v <- x[[field]]
    if (is.null(v) || !length(v)) NA_character_ else as.character(v[[1L]])
}

.reg_lgl <- function(x, field) {
    v <- x[[field]]
    if (is.null(v) || !length(v)) NA else as.logical(v[[1L]])
}

.reg_num <- function(x, field) {
    v <- x[[field]]
    if (is.null(v) || !length(v)) NA_real_ else as.numeric(v[[1L]])
}

.reg_chrv <- function(x, field) {
    v <- x[[field]]
    if (is.null(v))
        return(character(0L))
    as.character(unlist(v, use.names = FALSE))
}

## job ids are larger than .Machine$integer.max; keep them as digit strings
.reg_job <- function(x, field = "job") {
    v <- x[[field]]
    if (is.null(v) || !length(v))
        return(NA_character_)
    v <- v[[1L]]
    if (is.numeric(v)) formatC(v, format = "f", digits = 0) else as.character(v)
}

## ISO 8601 timestamps in UTC to POSIXct; "" gives NA
.reg_time <- function(x) {
    x[!nzchar(x)] <- NA_character_
    as.POSIXct(
        sub("(\\.[0-9]+)?(Z|[+-]00:?00)$", "", x),
        format = "%Y-%m-%dT%H:%M:%S", tz = "UTC"
    )
}

#' Low-level access to the Bioconductor registry (experimental)
#'
#' Helpers for packages built on BiocRegistry that need registry endpoints
#' the higher-level functions do not cover. They apply the same base URL,
#' user agent, timeout, retries and error handling. See [registry] for the
#' registry's status and endpoints. `registryJSON()` makes GET requests only,
#' so it cannot reach `POST /gate`.
#'
#' @param path `character(1)` A path relative to the registry's base URL,
#'   such as `"api/v1/packages/release/limma"`.
#'
#' @param query `list()` Named query parameters, such as
#'   `list(repo = "bioc")`.
#'
#' @inheritParams biocPkgIndex
#'
#' @return `registryURL()`: `character(1)`, the base URL, without a trailing
#'   slash.
#'
#' @family registry
#'
#' @examples
#' registryURL()
#' registryVersion("release")
#' str(registryJSON("packages/versions.json"), max.level = 1)
#' @export
registryURL <- function() {
    .registry_url()
}

#' @rdname registryURL
#'
#' @return `registryJSON()`: the response to a GET request, parsed with
#'   `jsonlite::fromJSON(simplifyVector = FALSE)`, or `NULL` for a 404. Other
#'   HTTP errors and network failures raise a `biocregistry_error`.
#'
#' @export
registryJSON <- function(path, query = list()) {
    stopifnot(is.character(path), length(path) == 1L, !is.na(path))
    .registry_json(sub("^/+", "", path), query)
}

#' @rdname registryURL
#'
#' @return `registryVersion()`: `character(1)`, the Bioconductor version
#'   number `version` resolves to, e.g. `"3.24"` for `"release"`. An error
#'   for a version the registry does not know.
#'
#' @export
registryVersion <- function(version = "release") {
    .registry_version(version)
}

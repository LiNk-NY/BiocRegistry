# BiocRegistry 0.99.1

* `biocCheckResults()`, `biocGateDecisions()` and `biocPkgRegistryInfo()`
  move here from BiocPropagate. `biocCheckResults()` and
  `biocGateDecisions()` accept a `biocChecksData()` object as `checks =`, so
  `checks.json` is fetched once for both tables.

# BiocRegistry 0.99.0

* First version, moved from a BiocPkgTools branch. A client for the
  experimental Bioconductor registry:
  * `biocRegistryVersions()` lists Bioconductor versions and their roles.
  * `biocPkgIndex()` returns package metadata, dependencies and Bioconductor
    reverse dependencies from the registry's `packages.json`.
  * `biocChecksData()` returns the parsed `checks.json`: r-universe check
    results and propagation decisions.
  * `biocJob()`, `biocJobCheckLog()`, `biocJobBuildEnv()` and
    `biocJobDepsDiff()` inspect r-universe build jobs.
* `registryURL()`, `registryJSON()` and `registryVersion()` give low-level
  access to any registry endpoint.
* The base URL is set with the `BiocRegistry.url` option or the
  `BIOCREGISTRY_URL` environment variable. Nothing is cached.

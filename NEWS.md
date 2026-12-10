# BiocRegistry 0.99.0

* First version, moved from a BiocPkgTools branch. A client for the
  experimental Bioconductor registry:
  * `biocRegistryVersions()` lists Bioconductor versions and their roles.
  * `biocPkgIndex()` returns package metadata, dependencies and Bioconductor
    reverse dependencies from the registry's `packages.json`.
  * `biocChecksData()`, `biocCheckResults()` and `biocGateDecisions()` return
    r-universe check results and propagation decisions from `checks.json`.
  * `biocPkgRegistryInfo()` summarises one package's registry record.
  * `biocJob()`, `biocJobCheckLog()`, `biocJobBuildEnv()` and
    `biocJobDepsDiff()` inspect r-universe build jobs.
* The base URL is set with the `BiocRegistry.url` option or the
  `BIOCREGISTRY_URL` environment variable. Nothing is cached.

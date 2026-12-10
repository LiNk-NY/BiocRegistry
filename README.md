# BiocRegistry

A client for the Bioconductor package registry (experimental).

The registry serves package metadata, reverse dependencies, r-universe check
results and propagation decisions as a few JSON files per Bioconductor
version. BiocRegistry is a client for developers of tools built on the
registry: it returns the package index as a tidy table, the check and
propagation data as parsed, build-job details, and low-level helpers for any
other endpoint. For user-facing tables of check results and propagation
decisions, see BiocPropagate.

**Status:** experimental. The registry is a shadow deployment and its
hostname will change; set the `BiocRegistry.url` option or the
`BIOCREGISTRY_URL` environment variable to point at another registry.

## Usage

```r
library(BiocRegistry)

## package index, with reverse dependencies as list columns
idx <- biocPkgIndex("release", "software")

## r-universe check results and propagation decisions, as parsed
x <- biocChecksData("release", "software")
x$software$limma$gate$propagate

## any other endpoint
registryJSON(paste0("api/v1/packages/", registryVersion(), "/limma"))
```

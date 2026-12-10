# BiocRegistry

A client for the Bioconductor package registry (experimental).

The registry serves package metadata, reverse dependencies, r-universe check
results and propagation decisions as a few JSON files per Bioconductor
version. BiocRegistry turns them into tidy tables.

**Status:** experimental. The registry is a shadow deployment and its
hostname will change; set the `BiocRegistry.url` option or the
`BIOCREGISTRY_URL` environment variable to point at another registry.

## Usage

```r
library(BiocRegistry)

## package index, with reverse dependencies as list columns
idx <- biocPkgIndex("release", "software")

## r-universe check results and propagation decisions, from one download
x <- biocChecksData("release", "software")
biocCheckResults(checks = x, packages = "limma")
gate <- biocGateDecisions(checks = x)
gate[!gate$ok, c("Package", "rule", "detail")]

## one package, and what changed in a build's dependencies
biocPkgRegistryInfo("limma")
```

# dsBiomarkerClient

Client-side package for biomarker analysis in DataSHIELD, starting with microbiome data.

<!-- badges: start -->
[![R-CMD-check](https://github.com/nfdi4health/dsIntestinalMicrobiomicsClient/actions/workflows/r-cmd-check.yml/badge.svg)](https://github.com/nfdi4health/dsIntestinalMicrobiomicsClient/actions/workflows/r-cmd-check.yml)
[![codecov](https://codecov.io/gh/nfdi4health/dsIntestinalMicrobiomicsClient/graph/badge.svg)](https://codecov.io/gh/nfdi4health/dsIntestinalMicrobiomicsClient)
<!-- badges: end -->

> **Renamed with release 2.0.0:** the package was called `dsIntestinalMicrobiomicsClient` until then (its server-side package `dsIntestinalMicrobiomics`, now `dsBiomarker`). The function names are unchanged. Release 2.0.0 is a breaking release: the 1.x versions are no longer maintained. The repositories keep their former names until they are renamed, so the links and the install line below still use them.

## About DataSHIELD

DataSHIELD is a software package for non-disclosive federated data analysis using a client - server function architecture. For further information, visit https://www.datashield.org. The most comprehensive packages - dsBaseClient and dsBase - can be found at https://github.com/datashield/dsBaseClient and https://github.com/datashield/dsBase, respectively.
The dsBiomarkerClient package together with the dsBiomarker package (https://github.com/nfdi4health/dsIntestinalMicrobiomics) provides additional functionality for DataSHIELD.

## What the package offers

| Function | What it does | Result |
|---|---|---|
| `ds.summarizedExperiment` | builds a SummarizedExperiment object from a data frame of microbiome variables (taxa) and one of covariates | on the servers (`sumExp.newobj`) |
| `ds.microbiomeMZILN` | multivariate zero-inflated logistic normal model: associations of covariates with the ratios of taxa to given reference taxa | a table of estimates, per study (`type = "split"`) or over all studies (`type = "pooled"`) |
| `ds.microbiomeIFAA` | the IFAA model with given reference taxa: associations of covariates of interest with the taxa, adjusted for further covariates | a table of estimates, per study (`"split"`), over all studies (`"pooled"`) or both (`"both"`) |

The pooled estimates are those of the studies' combined data: every study returns the cross products of its regressions, which are summed on the client. No individual-level data leave a study. The studies need the same microbiome variables and covariates for this.

Unlike `IFAA::IFAA`, `ds.microbiomeIFAA` does not choose the reference taxa itself: they are given in `refTaxa`.

## Installation

```r
install.packages("remotes")
remotes::install_github("nfdi4health/dsIntestinalMicrobiomicsClient")
```

The server-side package [dsBiomarker](https://github.com/nfdi4health/dsIntestinalMicrobiomics) has to be installed on every DataSHIELD server (Opal or Armadillo) of the analysis, by its administrator.

## Example

After logging in to the servers with `DSI::datashield.login()`, with the data assigned to `D`:

```r
library(dsBaseClient)
library(dsBiomarkerClient)

# data frames with the microbiome variables and the covariates
ds.dataFrame(x = c("D$P_ACTINOBACTERIA", "D$P_BACTEROIDETES", "D$P_FIRMICUTES", "D$P_VERRUCOMICROBIA"),
             newobj = "microbdata", stringsAsFactors = FALSE)
ds.dataFrame(x = c("D$Age", "D$Sex", "D$Weight", "D$Height"),
             newobj = "covdata", stringsAsFactors = FALSE)

# the SummarizedExperiment object on the servers
ds.summarizedExperiment(microbiomeData = "microbdata", covariateData = "covdata", newobj = "experiment")

# associations of weight and age with the ratios of the taxa to a reference taxon, over all studies
ds.microbiomeMZILN(SumExp = "experiment",
                   refTaxa = "P_VERRUCOMICROBIA",
                   allCov = c("Weight", "Age"),
                   type = "pooled")

# associations of weight with the taxa, adjusted for age and sex, over all studies and per study
ds.microbiomeIFAA(SumExp = "experiment",
                  refTaxa = "P_VERRUCOMICROBIA",
                  testCov = "Weight",
                  ctrlCov = c("Age", "Sex"),
                  type = "both")
```

The functions can be tried without a server with [DSLite](https://github.com/datashield/DSLite); the package's tests (`tests/testthat/setup.R`) show how.

## Help and feedback

Questions, problems and ideas are welcome as [issues](https://github.com/nfdi4health/dsIntestinalMicrobiomicsClient/issues).

## Acknowledgements

The models and the calculation of the estimates are adapted from the R package [IFAA](https://bioconductor.org/packages/IFAA) by Quran Wu and Zhigang Li (doi: [10.18129/B9.bioc.IFAA](https://doi.org/10.18129/B9.bioc.IFAA)).

I am thankful for the help and support of the DataSHIELD Developer Team.

## Contact

Florian.Schwarz@dife.de

## [2.0.0](https://github.com/nfdi4health/dsIntestinalMicrobiomicsClient/compare/1.0.0...2.0.0) (2026-12-15)

### ⚠ BREAKING CHANGES

* the package is renamed from dsIntestinalMicrobiomicsClient to dsBiomarkerClient: library(dsBiomarkerClient) replaces library(dsIntestinalMicrobiomicsClient). The function names (ds.summarizedExperiment, ds.microbiomeMZILN, ds.microbiomeIFAA) are unchanged. The servers need the server-side package under its new name, dsBiomarker 2.0.0. Also changed since 1.0.0: in the pooled result of ds.microbiomeMZILN the columns p.value_unadj and p.value_adj were exchanged and adjust_method was ignored (always BY), both are corrected, so results differ from 1.0.0; type without a value now means split; ds.microbiomeMZILN(type = split) works; both analysis functions stop when the model is too large for a study's data (the servers' nfilter.glm and nfilter.tab) and when refTaxa is missing; DescTools, dplyr, MatrixExtra and S4Vectors are no longer needed. The 1.x versions get no further fixes.

### Features

* rename the package to dsBiomarkerClient ([db31de6](https://github.com/nfdi4health/dsIntestinalMicrobiomicsClient/commit/db31de60bcf3aab802547dbbb93b888ee865e243))

### Bug Fixes

* declare SummarizedExperiment for the tests ([9216584](https://github.com/nfdi4health/dsIntestinalMicrobiomicsClient/commit/9216584fb7d297bcd4375cc76fdac8abc3672038))
* make the package pass R CMD check and correct the pooled MZILN result ([3c0c63f](https://github.com/nfdi4health/dsIntestinalMicrobiomicsClient/commit/3c0c63fcdb9b71b03c53b93513c8643ed63a7b83))
* name the server package in the Remotes line ([7ef7429](https://github.com/nfdi4health/dsIntestinalMicrobiomicsClient/commit/7ef742952cf4ecf623a3ead0eed140064f4084b1))

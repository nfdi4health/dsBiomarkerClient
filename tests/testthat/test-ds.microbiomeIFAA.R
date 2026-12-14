result_columns <- c("Taxa", "RefTaxa", "Covariate", "Confounder", "Estimate", "Std.Error", "CI_lower", "CI_upper",
                    "p.value_unadj", "p.value_adj", "FDR", "Significance", "Valid_Observations", "Adjustment_Method",
                    "Time_min", "Analysis")

test_that("ds.microbiomeIFAA returns one row per taxon and covariate of interest", {

  skip_without_server()

  res <- ds.microbiomeIFAA(SumExp = "experiment", refTaxa = c("taxon1", "taxon2"), testCov = "age", ctrlCov = c("sex", "bmi"),
                           type = "pooled", verbose = FALSE, datasources = conns)

  expect_s3_class(res, "data.frame")
  expect_named(res, result_columns)
  expect_equal(res$Taxa, paste0("taxon", 1:6))
  expect_true(all(res$Covariate == "age"))
  expect_true(all(res$RefTaxa == "taxon1 & taxon2"))
  expect_true(all(res$Confounder == "sex & bmi"))
  expect_true(all(res$Analysis == "pooled"))
  expect_true(all(res$Adjustment_Method == "BY"))

  # the samples of the three studies that are in the analysis
  expect_true(all(res$Valid_Observations <= 360))
  expect_true(all(res$Valid_Observations > 300))

  # the reference taxa have no estimate of their own
  references <- res$Taxa %in% c("taxon1", "taxon2")
  expect_equal(res$Estimate[references], c(0, 0))
  expect_equal(res$p.value_adj[references], c(1, 1))
  expect_true(all(is.na(res$Std.Error[references])))
  expect_false(any(res$Significance[references]))

  others <- res[!references, ]
  expect_equal(others$p.value_unadj, 2 * (1 - stats::pnorm(abs(others$Estimate / others$Std.Error))))
  expect_equal(others$p.value_adj, stats::p.adjust(others$p.value_unadj, "BY"))
  expect_equal(others$Significance, others$p.value_adj < 0.05)

})

test_that("the IFAA estimates are the means over the reference taxa of the regressions with all covariates", {

  skip_without_server()

  ifaa <- ds.microbiomeIFAA(SumExp = "experiment", refTaxa = c("taxon1", "taxon2"), testCov = "age", ctrlCov = c("sex", "bmi"),
                            type = "pooled", verbose = FALSE, datasources = conns)
  mziln <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = c("taxon1", "taxon2"), allCov = c("age", "sex", "bmi"),
                              type = "pooled", verbose = FALSE, datasources = conns)

  for (taxon in paste0("taxon", 3:6)){
    rows <- mziln$Taxa == taxon & mziln$Covariate == "age"
    expect_equal(sum(rows), 2)
    expect_equal(ifaa$Estimate[ifaa$Taxa == taxon], mean(mziln$Estimate[rows]))
    expect_equal(ifaa$Std.Error[ifaa$Taxa == taxon], mean(mziln$Std.Error[rows]))
  }

})

test_that("the pooled IFAA estimates are those of the studies' combined data", {

  skip_without_server()

  pooled <- ds.microbiomeIFAA(SumExp = "experiment", refTaxa = c("taxon1", "taxon2"), testCov = c("age", "sex"), ctrlCov = "bmi",
                              type = "pooled", verbose = FALSE, datasources = conns)
  combined <- ds.microbiomeIFAA(SumExp = "experiment", refTaxa = c("taxon1", "taxon2"), testCov = c("age", "sex"), ctrlCov = "bmi",
                                type = "split", verbose = FALSE, datasources = conns_all)

  expect_equal(nrow(pooled), 6 * 2)
  expect_equal(estimates_of(pooled), estimates_of(combined))
  expect_equal(unique(pooled$Valid_Observations), unique(combined$Valid_Observations))

})

test_that("type split gives every study's result and type both adds the pooled one", {

  skip_without_server()

  arguments <- list(SumExp = "experiment", refTaxa = "taxon1", testCov = "age", ctrlCov = "sex", verbose = FALSE, datasources = conns)

  pooled <- do.call(ds.microbiomeIFAA, c(arguments, type = "pooled"))
  split <- do.call(ds.microbiomeIFAA, c(arguments, type = "split"))
  both <- do.call(ds.microbiomeIFAA, c(arguments, type = "both"))
  default <- do.call(ds.microbiomeIFAA, arguments)

  expect_equal(split$Analysis, rep(c("Study1", "Study2", "Study3"), each = 6))
  expect_equal(estimates_of(default), estimates_of(split))
  expect_equal(both$Analysis, c(rep("pooled", 6), split$Analysis))
  expect_equal(estimates_of(both), rbind(estimates_of(pooled), estimates_of(split)))

  # a study's own result is what the study alone returns
  alone <- ds.microbiomeIFAA(SumExp = "experiment", refTaxa = "taxon1", testCov = "age", ctrlCov = "sex",
                             type = "pooled", verbose = FALSE, datasources = conns[2])
  expect_equal(estimates_of(split[split$Analysis == "Study2", ]), estimates_of(alone))

  # the numbers of samples of the studies add up to the pooled one
  expect_equal(sum(tapply(split$Valid_Observations, split$Analysis, unique)), unique(pooled$Valid_Observations))

})

test_that("a subset of microbiome variables limits the result and the adjustment", {

  skip_without_server()

  all_taxa <- ds.microbiomeIFAA(SumExp = "experiment", refTaxa = "taxon1", testCov = "age", ctrlCov = "sex", adjust_method = "BH",
                                type = "pooled", verbose = FALSE, datasources = conns)
  subset <- ds.microbiomeIFAA(SumExp = "experiment", microbVar = c("taxon3", "taxon4"), refTaxa = "taxon1", testCov = "age",
                              ctrlCov = "sex", adjust_method = "BH", type = "pooled", verbose = FALSE, datasources = conns)

  expect_equal(subset$Taxa, c("taxon3", "taxon4"))
  expect_equal(subset$Estimate, all_taxa$Estimate[all_taxa$Taxa %in% c("taxon3", "taxon4")])
  expect_equal(subset$p.value_adj, stats::p.adjust(subset$p.value_unadj, "BH"))
  expect_true(all(subset$Adjustment_Method == "BH"))

})

test_that("the pooled IFAA calculation puts the partitions of many taxa together", {

  skip_without_server()

  pooled <- ds.microbiomeIFAA(SumExp = "experiment", refTaxa = c("taxon1", "taxon2"), testCov = "age", ctrlCov = "sex",
                              type = "pooled", verbose = FALSE, datasources = conns_many)
  combined <- ds.microbiomeIFAA(SumExp = "experiment", refTaxa = c("taxon1", "taxon2"), testCov = "age", ctrlCov = "sex",
                                type = "split", verbose = FALSE, datasources = conns_many_all)

  expect_equal(nrow(pooled), 140)
  expect_equal(estimates_of(pooled), estimates_of(combined))

})

test_that("ds.microbiomeIFAA runs on the package's test data, as in its example", {

  skip_without_server()

  res <- ds.microbiomeIFAA(SumExp = "experiment",
                           microbVar = "P_BACTEROIDETES",
                           refTaxa = "P_VERRUCOMICROBIA",
                           testCov = "Weight",
                           ctrlCov = c("Age", "Sex"),
                           adjust_method = "BY",
                           fdrRate = 0.05,
                           type = "both",
                           verbose = FALSE,
                           datasources = conns_file)

  expect_named(res, result_columns)
  expect_equal(res$Analysis, c("pooled", "Study1", "Study2", "Study3"))
  expect_true(all(res$Taxa == "P_BACTEROIDETES"))
  expect_true(all(res$Covariate == "Weight"))
  expect_true(all(is.finite(res$Estimate)))
  expect_true(all(res$p.value_unadj >= 0 & res$p.value_unadj <= 1))

})

test_that("ds.microbiomeIFAA checks its arguments", {

  skip_without_server()

  expect_error(ds.microbiomeIFAA(refTaxa = "taxon1", testCov = "age", datasources = conns), "name of the SummarizedExperiment object")
  expect_error(ds.microbiomeIFAA(SumExp = "experiment", testCov = "age", datasources = conns), "reference taxa")
  expect_error(ds.microbiomeIFAA(SumExp = "covdata", refTaxa = "taxon1", testCov = "age", datasources = conns),
               "Only objects of type 'SummarizedExperiment' are allowed")
  expect_error(ds.microbiomeIFAA(SumExp = "experiment", refTaxa = "taxon1", testCov = "age", type = "combined", datasources = conns),
               "should be one of")
  expect_error(ds.microbiomeIFAA(SumExp = "experiment", refTaxa = "taxon1", testCov = "age", datasources = "conns"),
               "DSConnection-class")

})

test_that("ds.microbiomeIFAA stops when a study's disclosure check fails", {

  skip_without_server()

  # taxon6 has two non-zero values in the second study
  expect_error(suppressMessages(ds.microbiomeIFAA(SumExp = "experiment", refTaxa = "taxon1", testCov = "age", ctrlCov = "sex",
                                                  type = "pooled", verbose = FALSE, datasources = conns_few)))

  expect_match(unlist(DSI::datashield.errors()), "disclosure check", all = FALSE)

})

test_that("ds.microbiomeIFAA stops when the model is too large for a study", {

  skip_without_server()

  # the second study has 12 samples: too few for three covariates and an intercept per taxon
  expect_error(suppressMessages(ds.microbiomeIFAA(SumExp = "experiment", refTaxa = "taxon1", testCov = "age", ctrlCov = c("sex", "bmi"),
                                                  type = "split", verbose = FALSE, datasources = conns_small)))
  expect_match(unlist(DSI::datashield.errors()), "too many parameters for the number of samples", all = FALSE)

  res <- ds.microbiomeIFAA(SumExp = "experiment", refTaxa = "taxon1", testCov = "age", ctrlCov = NULL,
                           type = "both", verbose = FALSE, datasources = conns_small)
  expect_equal(unique(res$Analysis), c("pooled", "Study1", "Study2"))

})

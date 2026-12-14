result_columns <- c("Taxa", "RefTaxa", "Covariate", "Estimate", "Std.Error", "CI_lower", "CI_upper", "p.value_unadj",
                    "p.value_adj", "FDR", "Significance", "Adjustment_Method", "Analysis", "Time_min")

test_that("ds.microbiomeMZILN returns the estimates of every study with type split", {

  skip_without_server()

  res <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = c("taxon1", "taxon2"), allCov = c("age", "sex"),
                            type = "split", verbose = FALSE, datasources = conns)

  expect_s3_class(res, "data.frame")
  expect_named(res, result_columns)

  # per study: 2 reference taxa, 5 other taxa each, 2 covariates
  expect_equal(nrow(res), 3 * 2 * 5 * 2)
  expect_equal(as.vector(table(res$Analysis)[c("Study1", "Study2", "Study3")]), c(20, 20, 20))
  expect_setequal(res$RefTaxa, c("taxon1", "taxon2"))
  expect_setequal(res$Covariate, c("age", "sex"))
  expect_false(any(res$Taxa == res$RefTaxa))
  expect_true(all(res$Adjustment_Method == "BY"))
  expect_true(all(res$FDR == 0.05))

  # the estimates differ between the studies
  expect_false(isTRUE(all.equal(res$Estimate[res$Analysis == "Study1"], res$Estimate[res$Analysis == "Study2"])))

})

test_that("ds.microbiomeMZILN uses type split by default", {

  skip_without_server()

  res <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = "age", verbose = FALSE, datasources = conns)

  expect_setequal(res$Analysis, c("Study1", "Study2", "Study3"))

})

test_that("the pooled estimates are those of the studies' combined data", {

  skip_without_server()

  pooled <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = c("taxon1", "taxon2"), allCov = c("age", "sex"),
                               type = "pooled", verbose = FALSE, datasources = conns)

  # one server that holds the data of all three studies
  combined <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = c("taxon1", "taxon2"), allCov = c("age", "sex"),
                                 type = "split", verbose = FALSE, datasources = conns_all)

  expect_named(pooled, result_columns)
  expect_equal(nrow(pooled), 2 * 5 * 2)
  expect_true(all(pooled$Analysis == "pooled"))
  expect_equal(estimates_of(pooled), estimates_of(combined))

})

test_that("the pooled result of a single study is the study's own result", {

  skip_without_server()

  pooled <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = c("age", "sex"),
                               type = "pooled", verbose = FALSE, datasources = conns[2])
  split <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = c("age", "sex"),
                              type = "split", verbose = FALSE, datasources = conns[2])

  expect_equal(estimates_of(pooled), estimates_of(split))

})

test_that("the pooled result has confidence limits and p-values that belong to the estimates", {

  skip_without_server()

  res <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = c("age", "sex"),
                            type = "pooled", verbose = FALSE, datasources = conns)

  expect_equal(res$CI_lower, res$Estimate - 1.96 * res$Std.Error)
  expect_equal(res$CI_upper, res$Estimate + 1.96 * res$Std.Error)
  expect_equal(res$p.value_unadj, 2 * (1 - stats::pnorm(abs(res$Estimate / res$Std.Error))))

  # an adjusted p-value is never smaller than the unadjusted one
  expect_true(all(res$p.value_adj >= res$p.value_unadj))
  expect_equal(res$Significance, res$p.value_adj < 0.05)

  # the data were made with an effect of age on every ratio to taxon1
  expect_true(all(res$Estimate[res$Covariate == "age"] > 0))
  expect_true(all(res$Significance[res$Covariate == "age"]))

})

test_that("the p-values are adjusted with the given method, per covariate", {

  skip_without_server()

  for (type in c("pooled", "split")){

    by <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = c("age", "sex"),
                             type = type, verbose = FALSE, datasources = conns_all)
    bh <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = c("age", "sex"), adjust_method = "BH",
                             type = type, verbose = FALSE, datasources = conns_all)

    expect_true(all(bh$Adjustment_Method == "BH"))
    expect_equal(bh$p.value_unadj, by$p.value_unadj)

    for (covariate in c("age", "sex")){
      rows <- bh$Covariate == covariate
      expect_equal(bh$p.value_adj[rows], stats::p.adjust(bh$p.value_unadj[rows], "BH"))
      expect_equal(by$p.value_adj[rows], stats::p.adjust(by$p.value_unadj[rows], "BY"))
    }

  }

})

test_that("a subset of microbiome variables limits the result and the adjustment", {

  skip_without_server()

  all_taxa <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = "age",
                                 type = "pooled", verbose = FALSE, datasources = conns)
  subset <- ds.microbiomeMZILN(SumExp = "experiment", microbVar = c("taxon3", "taxon5"), refTaxa = "taxon1", allCov = "age",
                               type = "pooled", verbose = FALSE, datasources = conns)

  expect_equal(subset$Taxa, c("taxon3", "taxon5"))
  expect_equal(subset$Estimate, all_taxa$Estimate[all_taxa$Taxa %in% c("taxon3", "taxon5")])
  expect_equal(subset$p.value_adj, stats::p.adjust(subset$p.value_unadj, "BY"))

})

test_that("the pooled calculation puts the partitions of many taxa together", {

  skip_without_server()

  # 140 taxa: the server-side functions fit the regressions in two partitions
  raw <- DSI::datashield.aggregate(conns_many[1], call("microbiomeMZILNPooledDS", "experiment", "all", "taxon1", "age,sex",
                                                       NULL, "BY", 0.05, NULL, 0, FALSE, FALSE))
  expect_gt(length(raw[[1]]$analysisResults$estiList$taxon1), 1)

  pooled <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = c("age", "sex"),
                               type = "pooled", verbose = FALSE, datasources = conns_many)
  combined <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = c("age", "sex"),
                                 type = "split", verbose = FALSE, datasources = conns_many_all)

  expect_equal(nrow(pooled), 139 * 2)
  expect_equal(pooled$Taxa[c(1, 3, 277)], c("taxon2", "taxon3", "taxon140"))
  expect_equal(estimates_of(pooled), estimates_of(combined))

})

test_that("ds.microbiomeMZILN reports the duration when verbose", {

  skip_without_server()

  expect_message(res <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = "age",
                                           type = "pooled", verbose = TRUE, datasources = conns[1]),
                 "The entire analysis took")
  expect_true(all(res$Time_min >= 0))

})

test_that("ds.microbiomeMZILN checks its arguments", {

  skip_without_server()

  expect_error(ds.microbiomeMZILN(refTaxa = "taxon1", datasources = conns), "name of the SummarizedExperiment object")
  expect_error(ds.microbiomeMZILN(SumExp = 5, refTaxa = "taxon1", datasources = conns), "single string character")
  expect_error(ds.microbiomeMZILN(SumExp = "experiment", datasources = conns), "reference taxa")
  expect_error(ds.microbiomeMZILN(SumExp = "microbdata", refTaxa = "taxon1", datasources = conns),
               "Only objects of type 'SummarizedExperiment' are allowed")
  expect_error(ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", type = "combined", datasources = conns),
               "should be one of")
  expect_error(ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", datasources = "conns"), "DSConnection-class")

})

test_that("ds.microbiomeMZILN stops when a study's disclosure check fails", {

  skip_without_server()

  # taxon6 has two non-zero values in the second study
  for (type in c("split", "pooled")){
    expect_error(suppressMessages(ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = "age",
                                                     type = type, verbose = FALSE, datasources = conns_few)))
  }

  errors <- unlist(DSI::datashield.errors())
  expect_match(errors, "disclosure check", all = FALSE)

})

test_that("ds.microbiomeMZILN stops when the model is too large for a study", {

  skip_without_server()

  # the second study has 12 samples: too few for three covariates and an intercept per taxon
  for (type in c("split", "pooled")){

    expect_error(suppressMessages(ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = c("age", "sex", "bmi"),
                                                     type = type, verbose = FALSE, datasources = conns_small)))
    expect_match(unlist(DSI::datashield.errors()), "too many parameters for the number of samples", all = FALSE)

    # one covariate is few enough
    res <- ds.microbiomeMZILN(SumExp = "experiment", refTaxa = "taxon1", allCov = "age",
                              type = type, verbose = FALSE, datasources = conns_small)
    expect_s3_class(res, "data.frame")

  }

})

test_that("ds.summarizedExperiment builds the object in every study", {

  skip_without_server()

  expect_no_error(ds.summarizedExperiment(microbiomeData = "microbdata", covariateData = "covdata",
                                          newobj = "experiment_test", datasources = conns))

  classes <- dsBaseClient::ds.class("experiment_test", datasources = conns)
  expect_true(all(vapply(classes, function(x){"SummarizedExperiment" %in% x}, logical(1))))

  # the taxa are the rows, the samples the columns, the covariates describe the samples
  experiments <- server_object(conns, "experiment_test")
  expect_equal(dim(experiments[[1]]), c(6, 120))
  expect_equal(dim(experiments[[2]]), c(6, 90))
  expect_equal(rownames(experiments[[1]]), paste0("taxon", 1:6))
  expect_equal(colnames(SummarizedExperiment::colData(experiments[[1]])), c("age", "sex", "bmi"))

})

test_that("ds.summarizedExperiment uses the default name and returns nothing", {

  skip_without_server()

  expect_null(ds.summarizedExperiment(microbiomeData = "microbdata", covariateData = "covdata", datasources = conns_all))
  expect_s4_class(server_object(conns_all, "sumExp.newobj")[[1]], "SummarizedExperiment")

})

test_that("ds.summarizedExperiment checks its arguments", {

  skip_without_server()

  expect_error(ds.summarizedExperiment(covariateData = "covdata", datasources = conns), "microbiome data")
  expect_error(ds.summarizedExperiment(microbiomeData = "microbdata", datasources = conns), "covariate data")
  expect_error(ds.summarizedExperiment(microbiomeData = "microbdata", covariateData = "covdata", datasources = "conns"),
               "DSConnection-class")

})

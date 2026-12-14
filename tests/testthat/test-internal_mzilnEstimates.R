# The result of a server-side regression for one study and one reference taxon,
# built by hand: `taxa` taxa other than the reference taxon, each with an
# intercept and the covariates age and sex, in one partition and one run.
make_products <- function(seed, n = 60, taxa = 2, columns = NULL){

  set.seed(seed)

  age <- stats::rnorm(n, 50, 10)
  sex <- stats::rbinom(n, 1, 0.5)

  # the design matrix has one block of columns per taxon
  X <- do.call(rbind, lapply(seq_len(taxa), function(k){
    block <- matrix(0, nrow = n, ncol = 3 * taxa)
    block[, (3 * (k - 1) + 1):(3 * k)] <- cbind(1, age, sex)
    block
  }))
  y <- unlist(lapply(seq_len(taxa), function(k){0.5 * k + 0.03 * k * (age - 50) + 0.4 * sex + stats::rnorm(n)}))

  if(is.null(columns)){
    columns <- seq_len(ncol(X))
  }

  products <- list(Matrix::crossprod(Matrix::Matrix(X[, columns], sparse = TRUE)),
                   Matrix::crossprod(Matrix::Matrix(X[, columns], sparse = TRUE), y),
                   Matrix::crossprod(y),
                   ncol(X),
                   length(y) - length(columns),
                   columns,
                   NULL,
                   FALSE,
                   "taxonR",
                   c("age", "sex"),
                   1,
                   list(c(paste0("microb", seq_len(taxa)), paste0("microb", taxa + 1))),
                   2,
                   1,
                   c(paste0("taxon", LETTERS[seq_len(taxa)]), "taxonR"),
                   character(0),
                   character(0),
                   0.05)

  list(study = list(list(products)), X = X, y = y)

}

test_that("internal_mzilnEstimates gives the regression of one study", {

  study <- make_products(1)

  res <- internal_mzilnEstimates(list(study$study))
  fit <- summary(stats::lm(study$y ~ study$X - 1))$coefficients

  expect_named(res, c("est_save_mat", "se_mat", "CI_low_mat", "CI_up_mat", "p_value_save_mat"))
  expect_equal(dimnames(res$est_save_mat), list(c("age", "sex"), c("taxonA", "taxonB")))

  # per taxon: intercept, age, sex
  expect_equal(unname(res$est_save_mat["age", ]), unname(fit[c(2, 5), "Estimate"]))
  expect_equal(unname(res$est_save_mat["sex", ]), unname(fit[c(3, 6), "Estimate"]))
  expect_equal(unname(res$se_mat["age", ]), unname(fit[c(2, 5), "Std. Error"]))
  expect_equal(unname(res$se_mat["sex", ]), unname(fit[c(3, 6), "Std. Error"]))

  expect_equal(res$CI_low_mat, res$est_save_mat - 1.96 * res$se_mat)
  expect_equal(res$CI_up_mat, res$est_save_mat + 1.96 * res$se_mat)
  expect_equal(res$p_value_save_mat, 2 * (1 - stats::pnorm(abs(res$est_save_mat / res$se_mat))))

})

test_that("internal_mzilnEstimates gives the regression on the combined data of several studies", {

  study1 <- make_products(1, n = 60)
  study2 <- make_products(2, n = 45)
  study3 <- make_products(3, n = 80)

  res <- internal_mzilnEstimates(list(study1$study, study2$study, study3$study))

  X <- rbind(study1$X, study2$X, study3$X)
  y <- c(study1$y, study2$y, study3$y)
  fit <- summary(stats::lm(y ~ X - 1))$coefficients

  expect_equal(unname(res$est_save_mat["age", ]), unname(fit[c(2, 5), "Estimate"]))
  expect_equal(unname(res$est_save_mat["sex", ]), unname(fit[c(3, 6), "Estimate"]))

  # also the standard errors: the residual degrees of freedom are those of the combined data
  expect_equal(unname(res$se_mat["age", ]), unname(fit[c(2, 5), "Std. Error"]))
  expect_equal(unname(res$se_mat["sex", ]), unname(fit[c(3, 6), "Std. Error"]))

})

test_that("internal_mzilnEstimates averages over the runs and joins the partitions in the taxa's order", {

  first <- make_products(1)
  second <- make_products(2)

  # two runs of one partition
  two_runs <- list(list(first$study[[1]][[1]], second$study[[1]][[1]]))
  for (run in 1:2){
    two_runs[[1]][[run]][[11]] <- 2
  }

  res <- internal_mzilnEstimates(list(two_runs))
  separate <- list(internal_mzilnEstimates(list(first$study)), internal_mzilnEstimates(list(second$study)))

  expect_equal(res$est_save_mat, (separate[[1]]$est_save_mat + separate[[2]]$est_save_mat) / 2)
  expect_equal(res$se_mat, (separate[[1]]$se_mat + separate[[2]]$se_mat) / 2)

  # two partitions, of which the first holds the taxa 3 and 4 and the second the taxa 1 and 2
  partitions <- list(first$study[[1]], second$study[[1]])
  taxa_list <- list(c("microb3", "microb4", "microb5"), c("microb1", "microb2", "microb5"))
  for (partition in 1:2){
    partitions[[partition]][[1]][[12]] <- taxa_list
    partitions[[partition]][[1]][[14]] <- partition
    partitions[[partition]][[1]][[15]] <- c(paste0("taxon", LETTERS[1:4]), "taxonR")
  }

  res <- internal_mzilnEstimates(list(partitions))

  expect_equal(colnames(res$est_save_mat), paste0("taxon", LETTERS[1:4]))
  expect_equal(unname(res$est_save_mat[, 1:2]), unname(separate[[2]]$est_save_mat))
  expect_equal(unname(res$est_save_mat[, 3:4]), unname(separate[[1]]$est_save_mat))

})

test_that("internal_mzilnEstimates sets what cannot be estimated to NA", {

  study <- make_products(1)
  study$study[[1]][[1]][[16]] <- "taxonB"
  study$study[[1]][[1]][[17]] <- "sex"

  res <- internal_mzilnEstimates(list(study$study))

  for (values in res){
    expect_true(is.na(values["sex", "taxonB"]))
    expect_false(anyNA(values[c(1, 2, 3)]))
  }

})

test_that("internal_mzilnEstimates stops when the studies' results don't fit together", {

  study1 <- make_products(1)
  study2 <- make_products(2)

  # a covariate that is redundant in one study
  fewer_columns <- make_products(2, columns = c(1, 2, 4, 5, 6))
  expect_error(internal_mzilnEstimates(list(study1$study, fewer_columns$study)), "do not use the same columns")

  # more runs in one study
  two_runs <- study2$study
  two_runs[[1]][[2]] <- two_runs[[1]][[1]]
  expect_error(internal_mzilnEstimates(list(study1$study, two_runs)), "different numbers of subsamples")

  # more partitions in one study
  two_partitions <- study2$study
  two_partitions[[2]] <- two_partitions[[1]]
  expect_error(internal_mzilnEstimates(list(study1$study, two_partitions)), "different numbers of partitions")

  # a regression that failed on the server
  failed <- study2$study
  failed[[1]] <- simpleError("singular")
  expect_error(internal_mzilnEstimates(list(study1$study, failed)), "The regression failed in a study: singular")

})

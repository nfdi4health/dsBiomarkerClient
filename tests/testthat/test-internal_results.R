# The matrices internal_mzilnEstimates returns, made up: two covariates and the
# given taxa.
make_estimates <- function(taxa, shift = 0){
  est <- matrix(seq(0.1, by = 0.1, length.out = 2 * length(taxa)) + shift, nrow = 2,
                dimnames = list(c("age", "sex"), taxa))
  se <- matrix(0.05, nrow = 2, ncol = length(taxa), dimnames = dimnames(est))
  list(est_save_mat = est,
       se_mat = se,
       CI_low_mat = est - 1.96 * se,
       CI_up_mat = est + 1.96 * se,
       p_value_save_mat = 2 * (1 - stats::pnorm(abs(est / se))))
}

test_that("internal_mzilnResults builds one table over the reference taxa", {

  estimates <- list(taxon1 = make_estimates(c("taxon2", "taxon10", "taxon3")),
                    taxon2 = make_estimates(c("taxon1", "taxon10", "taxon3"), shift = 1))

  res <- internal_mzilnResults(estimates, microbVar = NULL, adjust_method = "BH", fdrRate = 0.01)

  expect_named(res, c("Taxa", "RefTaxa", "Covariate", "Estimate", "Std.Error", "CI_lower", "CI_upper", "p.value_unadj",
                      "p.value_adj", "FDR", "Significance", "Adjustment_Method"))
  expect_equal(nrow(res), 12)

  # per reference taxon, the taxa in their natural order (taxon10 after taxon3)
  expect_equal(res$RefTaxa, rep(c("taxon1", "taxon2"), each = 6))
  expect_equal(res$Taxa[1:6], c("taxon2", "taxon2", "taxon3", "taxon3", "taxon10", "taxon10"))
  expect_equal(res$Covariate[1:2], c("age", "sex"))
  expect_equal(res$Estimate[res$RefTaxa == "taxon1" & res$Taxa == "taxon10"], c(0.3, 0.4))

  # adjusted per reference taxon and covariate
  rows <- res$RefTaxa == "taxon1" & res$Covariate == "age"
  expect_equal(res$p.value_adj[rows], stats::p.adjust(res$p.value_unadj[rows], "BH"))
  expect_equal(res$Significance, res$p.value_adj < 0.01)
  expect_true(all(res$FDR == 0.01))
  expect_true(all(res$Adjustment_Method == "BH"))

  # "all" means the same as NULL
  expect_equal(internal_mzilnResults(estimates, microbVar = "all", adjust_method = "BH", fdrRate = 0.01), res)

})

test_that("internal_mzilnResults limits the result and the adjustment to the taxa of interest", {

  estimates <- list(taxon1 = make_estimates(c("taxon2", "taxon3", "taxon4")))
  estimates$taxon1$p_value_save_mat["age", ] <- c(0.01, 0.02, 0.03)

  res <- internal_mzilnResults(estimates, microbVar = c("taxon2", "taxon4"), adjust_method = "bonferroni", fdrRate = 0.05)

  expect_equal(res$Taxa, c("taxon2", "taxon2", "taxon4", "taxon4"))
  expect_equal(res$p.value_adj[res$Covariate == "age"], c(0.02, 0.06))
  expect_equal(res$Significance[res$Covariate == "age"], c(TRUE, FALSE))

})

test_that("internal_mzilnResults counts a missing p-value as not significant", {

  estimates <- list(taxon1 = make_estimates(c("taxon2", "taxon3")))
  estimates$taxon1 <- lapply(estimates$taxon1, function(x){x["sex", "taxon3"] <- NA; x})

  res <- internal_mzilnResults(estimates, microbVar = NULL, adjust_method = "BY", fdrRate = 0.05)

  expect_true(is.na(res$p.value_adj[res$Taxa == "taxon3" & res$Covariate == "sex"]))
  expect_false(res$Significance[res$Taxa == "taxon3" & res$Covariate == "sex"])

})

test_that("internal_ifaaResults averages over the reference taxa", {

  # with two reference taxa, each is left out of the other's regression
  estimates <- list(taxon1 = make_estimates(c("taxon2", "taxon3", "taxon4")),
                    taxon2 = make_estimates(c("taxon1", "taxon3", "taxon4"), shift = 1))

  res <- internal_ifaaResults(estimates, microbVar = "all", adjust_method = "BH", fdrRate = 0.05)

  expect_named(res, c("Taxa", "Covariate", "Estimate", "Std.Error", "CI_lower", "CI_upper", "p.value_unadj", "p.value_adj",
                      "Significance"))
  expect_equal(res$Taxa, rep(paste0("taxon", 1:4), each = 2))
  expect_equal(res$Covariate, rep(c("age", "sex"), 4))

  # taxon3, age: 0.3 with the first and 1.3 with the second reference taxon
  taxon3 <- res[res$Taxa == "taxon3", ]
  expect_equal(taxon3$Estimate, c(0.8, 0.9))
  expect_equal(taxon3$Std.Error, c(0.05, 0.05))
  expect_equal(taxon3$CI_lower, taxon3$Estimate - 1.96 * 0.05)
  expect_equal(taxon3$p.value_unadj, 2 * (1 - stats::pnorm(taxon3$Estimate / 0.05)))

  # the reference taxa themselves
  references <- res[res$Taxa %in% c("taxon1", "taxon2"), ]
  expect_equal(references$Estimate, rep(0, 4))
  expect_true(all(is.na(references$Std.Error)))
  expect_equal(references$p.value_unadj, rep(1, 4))
  expect_equal(references$p.value_adj, rep(1, 4))
  expect_false(any(references$Significance))

  # adjusted per covariate over the other taxa
  others <- res[res$Taxa %in% c("taxon3", "taxon4") & res$Covariate == "age", ]
  expect_equal(others$p.value_adj, stats::p.adjust(others$p.value_unadj, "BH"))

})

test_that("internal_ifaaResults works with one taxon besides the reference taxon and with a subset", {

  estimates <- list(taxon1 = make_estimates("taxon2"))

  res <- internal_ifaaResults(estimates, microbVar = NULL, adjust_method = "BY", fdrRate = 0.05)

  expect_equal(res$Taxa, c("taxon1", "taxon1", "taxon2", "taxon2"))
  expect_equal(res$Estimate, c(0, 0, 0.1, 0.2))

  estimates <- list(taxon1 = make_estimates(c("taxon2", "taxon3", "taxon4")))
  estimates$taxon1$est_save_mat["age", ] <- c(0.10, 0.11, 0.12)

  all_taxa <- internal_ifaaResults(estimates, microbVar = "all", adjust_method = "bonferroni", fdrRate = 0.05)
  subset <- internal_ifaaResults(estimates, microbVar = c("taxon1", "taxon3"), adjust_method = "bonferroni", fdrRate = 0.05)

  expect_equal(subset$Taxa, c("taxon1", "taxon1", "taxon3", "taxon3"))

  # adjusted over the two taxa of the subset instead of the three other taxa
  unadjusted <- all_taxa$p.value_unadj[all_taxa$Taxa == "taxon3" & all_taxa$Covariate == "age"]
  expect_equal(all_taxa$p.value_adj[all_taxa$Taxa == "taxon3" & all_taxa$Covariate == "age"], min(1, 3 * unadjusted))
  expect_equal(subset$p.value_adj[subset$Taxa == "taxon3" & subset$Covariate == "age"], min(1, 2 * unadjusted))

})

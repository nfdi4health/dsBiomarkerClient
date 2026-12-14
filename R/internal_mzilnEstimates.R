#'
#' @title Estimates from the cross products of the studies' regressions
#' @description Turns the cross products that \code{microbiomeMZILNPooledDS} and
#' \code{microbiomeIFAAPooledDS} return for one reference taxon into estimates,
#' standard errors, confidence limits and p-values. With several studies the cross
#' products are summed first, which gives the regression on the studies' combined data.
#' @details The server-side functions fit one regression per partition of taxa (many
#' taxa are split into partitions) and, for very large data, per subsample ("run").
#' Per partition and run, the function sums the studies' cross products
#' (\code{X'X}, \code{X'y}, \code{y'y}) and residual degrees of freedom, solves the
#' regression, averages over the runs and puts the partitions side by side with the
#' taxa in their original order. The calculation follows the R package IFAA by
#' Quran Wu and Zhigang Li (doi: 10.18129/B9.bioc.IFAA).
#' @param studies a list with one element per study: the server-side result for one
#' reference taxon (\code{analysisResults$estiList[[refTaxon]]}), a list of partitions,
#' each a list of runs
#' @return a list of five matrices with one row per covariate of interest and one column
#' per taxon other than the reference taxon: \code{est_save_mat}, \code{se_mat},
#' \code{CI_low_mat}, \code{CI_up_mat} and \code{p_value_save_mat} (unadjusted).
#' Combinations of taxon and covariate that cannot be estimated are \code{NA}.
#' @author Florian Schwarz for the German Institute of Human Nutrition
#' @importFrom Matrix solve crossprod diag
#' @noRd
#'

internal_mzilnEstimates <- function(studies){

  for (study in studies){
    failed <- vapply(study, function(x){inherits(x, "error")}, logical(1))
    if(any(failed)){
      stop("The regression failed in a study: ", conditionMessage(study[[which(failed)[1]]]), call.=FALSE)
    }
  }

  nStudies <- length(studies)
  nPartitions <- unique(vapply(studies, length, integer(1)))

  if(length(nPartitions) != 1){
    stop("The studies split the taxa into different numbers of partitions, so their results cannot be combined. Do all studies have the same taxa?", call.=FALSE)
  }

  # what describes the regressions is the same in every partition and run
  info <- studies[[1]][[1]][[1]]
  originRefTaxNam <- info[[9]]
  testCovInOrder <- info[[10]]
  taxa_sepname_list <- info[[12]]
  nPredics <- info[[13]]
  microbName <- info[[15]]
  unbalanceTaxa_ori_name <- info[[16]]
  unbalancePred_ori_name <- info[[17]]

  nTestcov <- length(testCovInOrder)

  per_partition <- lapply(seq_len(nPartitions), function(partition){

    runs_per_study <- lapply(studies, function(study){study[[partition]]})
    nRuns <- unique(vapply(runs_per_study, length, integer(1)))

    if(length(nRuns) != 1){
      stop("The studies used different numbers of subsamples for their regressions, so their results cannot be combined.", call.=FALSE)
    }

    i <- runs_per_study[[1]][[1]][[14]]

    estimate_sum <- 0
    se_sum <- 0

    for (run in seq_len(nRuns)){

      products <- lapply(runs_per_study, function(runs){runs[[run]]})

      nvar <- products[[1]][[4]]
      keep <- as.vector(products[[1]][[6]])

      same_columns <- vapply(products, function(x){identical(as.vector(x[[6]]), keep)}, logical(1))
      if(!all(same_columns)){
        stop("The studies' regressions do not use the same columns (a covariate may be constant or redundant in one study), so their results cannot be combined.", call.=FALSE)
      }

      XTX <- Reduce("+", lapply(products, function(x){x[[1]]}))
      Xy <- Reduce("+", lapply(products, function(x){x[[2]]}))
      yy <- Reduce("+", lapply(products, function(x){x[[3]]}))

      # every study has taken the number of columns from its degrees of freedom
      dfr <- Reduce("+", lapply(products, function(x){x[[5]]})) + (nStudies - 1) * nrow(XTX)

      coef <- Matrix::solve(XTX, Xy, tol = 1e-7)
      coefficients <- rep(NA, nvar)
      coefficients[keep] <- as.vector(coef)

      RSS <- yy - 2 * Matrix::crossprod(coef, Xy) + Matrix::crossprod(coef, Matrix::crossprod(XTX, coef))
      var_res <- as.numeric(RSS) / dfr

      se_coef <- rep(NA, nvar)
      inv <- Matrix::solve(XTX, diag(nrow(XTX)), tol = 1e-7)
      se_coef[keep] <- sqrt(var_res * Matrix::diag(inv))

      estimate_sum <- estimate_sum + coefficients
      se_sum <- se_sum + se_coef

    }

    boot_est <- estimate_sum / nRuns
    se_est_all <- se_sum / nRuns

    nTaxaPartition <- length(taxa_sepname_list[[i]]) - 1

    est_save_mat <- matrix(nrow = nTestcov, ncol = nTaxaPartition)
    se_mat <- matrix(nrow = nTestcov, ncol = nTaxaPartition)

    # per taxon: the intercept, then the covariates, those of interest first
    for (ii in seq_len(nTestcov)) {
      est_save_mat[ii, ] <- boot_est[seq(ii + 1, length(boot_est), nPredics + 1)]
      se_mat[ii, ] <- se_est_all[seq(ii + 1, length(se_est_all), nPredics + 1)]
    }

    list(est_save_mat = est_save_mat, se_mat = se_mat)

  })

  # the partitions side by side, with the taxa back in their original order
  # (the server-side functions number the taxa: "microb1", "microb2", ...)
  taxa_noref <- unlist(lapply(taxa_sepname_list, function(x){x[-length(x)]}))
  taxa_order <- order(as.numeric(sub(pattern = "^\\D*", replacement = "", x = taxa_noref)), decreasing = FALSE)

  est_save_mat <- do.call(cbind, lapply(per_partition, function(x){x[["est_save_mat"]]}))[, taxa_order, drop = FALSE]
  se_mat <- do.call(cbind, lapply(per_partition, function(x){x[["se_mat"]]}))[, taxa_order, drop = FALSE]

  results <- list(est_save_mat = est_save_mat,
                  se_mat = se_mat,
                  CI_low_mat = est_save_mat - 1.96 * se_mat,
                  CI_up_mat = est_save_mat + 1.96 * se_mat,
                  p_value_save_mat = (1 - stats::pnorm(abs(est_save_mat / se_mat))) * 2)

  colname_use <- microbName[microbName != originRefTaxNam]

  results <- lapply(results, function(x){

    rownames(x) <- testCovInOrder
    colnames(x) <- colname_use

    if (length(unbalanceTaxa_ori_name) > 0) {
      x[cbind(unbalancePred_ori_name, unbalanceTaxa_ori_name)] <- NA
    }

    x

  })

  return(results)

}

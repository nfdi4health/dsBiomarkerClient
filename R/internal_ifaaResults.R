#'
#' @title Result table of the IFAA model
#' @description Averages the estimates over the reference taxa and puts them into one
#' table, following the R package IFAA by Quran Wu and Zhigang Li
#' (doi: 10.18129/B9.bioc.IFAA).
#' @details The estimates, standard errors and confidence limits of a taxon are the means
#' over the regressions with the different reference taxa; the p-values come from the mean
#' estimate and the mean standard error. The reference taxa themselves get an estimate of 0
#' and a p-value of 1.
#' @param estimates a named list with one element per reference taxon: the matrices
#' returned by \code{internal_mzilnEstimates}
#' @param microbVar the microbiome variables of interest; \code{NULL} or "all" for all. With
#' a subset, the p-values are adjusted over that subset only.
#' @param adjust_method the method for the p-value adjustment (see \code{stats::p.adjust}).
#' The adjustment is made per covariate.
#' @param fdrRate the false discovery rate below which an adjusted p-value counts as significant
#' @return a data.frame with one row per taxon and covariate
#' @author Florian Schwarz for the German Institute of Human Nutrition
#' @noRd
#'

internal_ifaaResults <- function(estimates, microbVar, adjust_method, fdrRate){

  ref_taxon_name <- names(estimates)
  nRef <- length(estimates)

  # the taxa that are a reference taxon in another regression are left out
  without_references <- function(matrix_name){
    lapply(seq_len(nRef), function(i){
      values <- estimates[[i]][[matrix_name]]
      values[, !colnames(values) %in% ref_taxon_name[-i], drop = FALSE]
    })
  }

  est_save_mat_mean <- Reduce("+", without_references("est_save_mat")) / nRef
  se_mat_mean <- Reduce("+", without_references("se_mat")) / nRef
  CI_low_mat_mean <- Reduce("+", without_references("CI_low_mat")) / nRef
  CI_up_mat_mean <- Reduce("+", without_references("CI_up_mat")) / nRef

  p_value_unadj_mean <- (1 - stats::pnorm(abs(est_save_mat_mean / se_mat_mean))) * 2

  p_value_adj_mean <- p_value_unadj_mean
  for (j in rownames(p_value_adj_mean)){
    p_value_adj_mean[j, ] <- stats::p.adjust(p_value_unadj_mean[j, ], method = adjust_method)
  }

  full_results <- list()

  for (j in rownames(est_save_mat_mean)){

    est_res <- data.frame(Taxa = colnames(est_save_mat_mean),
                          Covariate = j,
                          Estimate = est_save_mat_mean[j, ],
                          Std.Error = se_mat_mean[j, ],
                          CI_lower = CI_low_mat_mean[j, ],
                          CI_upper = CI_up_mat_mean[j, ],
                          p.value_unadj = p_value_unadj_mean[j, ],
                          p.value_adj = p_value_adj_mean[j, ],
                          row.names = NULL,
                          stringsAsFactors = FALSE)

    ref_res <- data.frame(Taxa = ref_taxon_name,
                          Covariate = j,
                          Estimate = 0,
                          Std.Error = NA,
                          CI_lower = NA,
                          CI_upper = NA,
                          p.value_unadj = 1,
                          p.value_adj = 1,
                          stringsAsFactors = FALSE)

    res <- rbind(est_res, ref_res)

    if (any(microbVar != "all")) {
      res <- res[res$Taxa %in% microbVar, , drop = FALSE]
      res$p.value_adj <- stats::p.adjust(res$p.value_unadj, method = adjust_method)
    }

    full_results[[j]] <- res

  }

  full_results <- do.call("rbind", full_results)
  rownames(full_results) <- NULL
  full_results <- full_results[stringr::str_order(full_results$Taxa, decreasing = FALSE, numeric = TRUE), ]

  full_results$Significance <- full_results$p.value_adj < fdrRate
  full_results$Significance[is.na(full_results$Significance)] <- FALSE

  return(full_results)

}

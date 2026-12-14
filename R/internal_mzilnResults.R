#'
#' @title Result table of the MZILN model
#' @description Puts the estimates per reference taxon into one table, as the server-side
#' function \code{microbiomeMZILNDS} does for a single study.
#' @param estimates a named list with one element per reference taxon: the matrices
#' returned by \code{internal_mzilnEstimates}
#' @param microbVar the microbiome variables of interest; \code{NULL} or "all" for all
#' @param adjust_method the method for the p-value adjustment (see \code{stats::p.adjust}).
#' The adjustment is made per reference taxon and covariate, over the taxa of interest.
#' @param fdrRate the false discovery rate below which an adjusted p-value counts as significant
#' @return a data.frame with one row per taxon, reference taxon and covariate
#' @author Florian Schwarz for the German Institute of Human Nutrition
#' @noRd
#'

internal_mzilnResults <- function(estimates, microbVar, adjust_method, fdrRate){

  per_refTaxon <- list()

  for (ref_tax in names(estimates)){

    matrices <- estimates[[ref_tax]]
    per_covariate <- list()

    for (j in rownames(matrices$est_save_mat)){

      est_res <- data.frame(Taxa = colnames(matrices$est_save_mat),
                            RefTaxa = ref_tax,
                            Covariate = j,
                            Estimate = matrices$est_save_mat[j, ],
                            Std.Error = matrices$se_mat[j, ],
                            CI_lower = matrices$CI_low_mat[j, ],
                            CI_upper = matrices$CI_up_mat[j, ],
                            p.value_unadj = matrices$p_value_save_mat[j, ],
                            stringsAsFactors = FALSE)

      if (any(microbVar != "all")) {
        est_res <- est_res[est_res$Taxa %in% microbVar, , drop = FALSE]
      }

      est_res$p.value_adj <- stats::p.adjust(est_res$p.value_unadj, adjust_method)

      per_covariate[[j]] <- est_res

    }

    unordered <- do.call("rbind", per_covariate)
    per_refTaxon[[ref_tax]] <- unordered[stringr::str_order(unordered$Taxa, decreasing = FALSE, numeric = TRUE), ]

  }

  outcome <- do.call("rbind", per_refTaxon)
  rownames(outcome) <- NULL

  outcome$FDR <- fdrRate
  outcome$Significance <- outcome$p.value_adj < fdrRate
  outcome$Significance[is.na(outcome$Significance)] <- FALSE
  outcome$Adjustment_Method <- adjust_method

  return(outcome)

}

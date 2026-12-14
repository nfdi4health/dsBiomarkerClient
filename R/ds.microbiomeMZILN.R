#'
#' @title Associations of covariates with microbiome ratios (multivariate zero-inflated logistic normal model)
#' @description Estimates the associations of covariates with the abundance ratios of microbiome variables (taxa)
#' to one or more reference taxa, with the multivariate zero-inflated logistic normal (MZILN) model. The function
#' corresponds to \code{MZILN} of the R package IFAA.
#' @details The model is fitted on a SummarizedExperiment object, which \code{\link{ds.summarizedExperiment}} creates
#' on the server-side. Per reference taxon, the logarithm of the ratio of every other taxon to the reference taxon is
#' regressed on the covariates, using the samples in which both are not zero.
#'
#' With \code{type = "split"} the server-side function \code{microbiomeMZILNDS} fits the model in every study and returns
#' its estimates. With \code{type = "pooled"} the server-side function \code{microbiomeMZILNPooledDS} returns the cross
#' products of the regressions; they are summed over the studies, which gives the estimates of the studies' combined data
#' without any individual-level data leaving a study. The studies need the same microbiome variables and covariates for this.
#'
#' The server-side functions stop when the disclosure settings of a server are not met: when a microbiome variable has
#' too few non-zero values or a covariate too few values, when the model has too many parameters (covariates and
#' intercept) for the number of samples of a study, or when a value of a binary covariate occurs in too few samples.
#' This holds for both types: the cross products of a study give the study's estimates.
#'
#' The model and its implementation are adapted from the R package IFAA by Quran Wu and Zhigang Li
#' (doi: 10.18129/B9.bioc.IFAA).
#' @param SumExp a string character, the name of the server-side SummarizedExperiment object
#' @param microbVar a single or a vector of microbiome variable names (e.g. taxa, OTU and ASV names) of interest.
#' The default \code{NULL}, like "all", means that all microbiome variables are analyzed. If a subset is specified,
#' the output only contains these variables, and the p-value adjustment for multiple testing is applied to the subset only.
#' @param refTaxa a single or a vector of microbiome variable names: the reference taxa, the denominators of the ratios.
#' Must be given.
#' @param allCov a single or a vector of covariate names whose associations with the ratios are estimated and tested.
#' The default \code{NULL} means all covariates of the SummarizedExperiment object.
#' @param sampleIDname a string character, the name of the sample ID variable. Default \code{NULL}.
#' @param adjust_method the method for the p-value adjustment. Default is "BY" for dependent FDR adjustment. It can take
#' any adjustment method of \code{stats::p.adjust}. The adjustment is made per reference taxon and covariate.
#' @param fdrRate the false discovery rate for identifying microbiome variables associated with the covariates. Default 0.05.
#' @param paraJobs the number of parallel jobs. Without effect at present: the server-side functions run sequentially.
#' @param taxDropThresh the threshold of the number of non-zero sequencing reads below which a taxon is dropped from the
#' analysis. The default 0 means that taxa without any sequencing reads are dropped.
#' @param standardize a logical. If \code{TRUE}, the covariates are standardized in the analysis and the results. Default \code{FALSE}.
#' @param verbose a logical, whether progress messages are printed. Default \code{TRUE}.
#' @param type "split" for the estimates of every study, or "pooled" for one set of estimates over all studies. Default "split".
#' @param datasources a list of \code{\link[DSI]{DSConnection-class}} objects obtained after login.
#' If the \code{datasources} argument is not specified, the default set of connections will be used: see \code{\link[DSI]{datashield.connections_default}}.
#' @return a data.frame with one row per microbiome variable, reference taxon and covariate (and, with \code{type = "split"},
#' study): \code{Taxa}, \code{RefTaxa}, \code{Covariate}, \code{Estimate}, \code{Std.Error}, the 95 \% confidence limits
#' \code{CI_lower} and \code{CI_upper}, \code{p.value_unadj}, \code{p.value_adj}, \code{FDR}, \code{Significance}
#' (whether the adjusted p-value is below \code{fdrRate}), \code{Adjustment_Method}, \code{Analysis} (the name of the study,
#' or "pooled") and \code{Time_min} (the duration of the analysis in minutes).
#' @author Florian Schwarz for the German Institute of Human Nutrition
#' @references Li et al. (2018) Conditional Regression Based on a Multivariate Zero-Inflated Logistic-Normal Model for
#' Microbiome Relative Abundance Data. Statistics in Biosciences 10(3): 587-608.
#'
#' Wu Q, Li Z. IFAA: Robust Inference for Absolute Abundance in Microbiome Analysis. R package, doi: 10.18129/B9.bioc.IFAA.
#' @export
#' @examples
#' \dontrun{
#'
#'   # log in to the DataSHIELD servers of the studies (see DSI::datashield.login);
#'   # the tables are assigned to the symbol "D"
#'
#'   require('DSI')
#'   require('DSOpal')
#'   require('dsBaseClient')
#'   require('dsIntestinalMicrobiomicsClient')
#'
#'   builder <- DSI::newDSLoginBuilder()
#'   builder$append(server = "study1", url = "https://opal.study1.example.org",
#'                  user = "...", password = "...",
#'                  table = "MicrobSIM.MicrobSIM1", driver = "OpalDriver")
#'   builder$append(server = "study2", url = "https://opal.study2.example.org",
#'                  user = "...", password = "...",
#'                  table = "MicrobSIM.MicrobSIM2", driver = "OpalDriver")
#'   logindata <- builder$build()
#'
#'   connections <- DSI::datashield.login(logins = logindata, assign = TRUE, symbol = "D")
#'
#'
#'   # data.frames with the microbiome variables and the covariates of interest
#'
#'   ds.dataFrame(x = c("D$P_ACTINOBACTERIA",
#'                      "D$P_BACTEROIDETES",
#'                      "D$P_FIRMICUTES",
#'                      "D$P_VERRUCOMICROBIA"),
#'                newobj = "microbdata",
#'                stringsAsFactors = FALSE)
#'
#'   ds.dataFrame(x = c("D$AGE",
#'                      "D$SEX",
#'                      "D$WEIGHT",
#'                      "D$HEIGHT"),
#'                newobj = "covdata",
#'                stringsAsFactors = FALSE)
#'
#'
#'   # the SummarizedExperiment object on the server-side
#'
#'   ds.summarizedExperiment(microbiomeData = "microbdata",
#'                           covariateData = "covdata",
#'                           newobj = "SumExpT")
#'
#'
#'   # the associations of weight with the ratio of a taxon to the reference taxon,
#'   # over all studies
#'
#'   results <- ds.microbiomeMZILN(SumExp = "SumExpT",
#'                                 microbVar = "P_ACTINOBACTERIA",
#'                                 refTaxa = "P_VERRUCOMICROBIA",
#'                                 allCov = "WEIGHT",
#'                                 type = "pooled")
#'
#'   # the same in every study
#'
#'   results_split <- ds.microbiomeMZILN(SumExp = "SumExpT",
#'                                       microbVar = "P_ACTINOBACTERIA",
#'                                       refTaxa = "P_VERRUCOMICROBIA",
#'                                       allCov = "WEIGHT",
#'                                       type = "split")
#'
#'   # clear the DataSHIELD R sessions and log out
#'   DSI::datashield.logout(connections)
#' }
#'

ds.microbiomeMZILN <- function(SumExp = NULL,
                               microbVar = NULL,
                               refTaxa = NULL,
                               allCov = NULL,
                               sampleIDname = NULL,
                               adjust_method = "BY",
                               fdrRate = 0.05,
                               paraJobs = NULL,
                               taxDropThresh = 0,
                               standardize = FALSE,
                               verbose = TRUE,
                               type = c("split", "pooled"),
                               datasources = NULL){


  # look for DS connections
  if(is.null(datasources)){
    datasources <- DSI::datashield.connections_find()
  }


  # ensure datasources is a list of DSConnection-class
  if(!(is.list(datasources) && all(unlist(lapply(datasources, function(d) {methods::is(d,"DSConnection")}))))){
    stop("The 'datasources' were expected to be a list of DSConnection-class objects", call.=FALSE)
  }


  type <- match.arg(type)


  # the object must be a SummarizedExperiment in every study
  internal_checkSumExp(SumExp, datasources)


  if(is.null(refTaxa)){
    stop("Please provide the reference taxa ('refTaxa')!", call.=FALSE)
  }


  if(!(is.null(microbVar))){
    microbVar_ds <- paste0(microbVar, collapse = ",")
  } else {
    microbVar_ds <- microbVar
  }

  refTaxa_ds <- paste0(refTaxa, collapse = ",")

  if(!(is.null(allCov))){
    allCov_ds <- paste0(allCov, collapse = ",")
  } else {
    allCov_ds <- allCov
  }


  start.time <- proc.time()[3]


  if(type == "split"){

    # every study returns its own estimates
    cally <- call("microbiomeMZILNDS", SumExp, microbVar_ds, refTaxa_ds, allCov_ds, sampleIDname, adjust_method, fdrRate, paraJobs, taxDropThresh, standardize, verbose)
    output <- DSI::datashield.aggregate(datasources, cally)

    for (t in seq_along(datasources)){
      output[[t]]$Analysis <- datasources[[t]]@name
    }

    output_obj <- do.call("rbind", unname(output))
    rownames(output_obj) <- NULL

  }


  if(type == "pooled"){

    # every study returns the cross products of its regressions
    cally <- call("microbiomeMZILNPooledDS", SumExp, microbVar_ds, refTaxa_ds, allCov_ds, sampleIDname, adjust_method, fdrRate, paraJobs, taxDropThresh, standardize, verbose)
    outcome <- DSI::datashield.aggregate(datasources, cally)

    # per reference taxon: the studies' cross products summed and turned into estimates
    estimates <- list()

    for (ref_tax in names(outcome[[1]]$analysisResults$estiList)){
      estimates[[ref_tax]] <- internal_mzilnEstimates(lapply(outcome, function(study){study$analysisResults$estiList[[ref_tax]]}))
    }

    output_obj <- internal_mzilnResults(estimates = estimates,
                                        microbVar = microbVar,
                                        adjust_method = adjust_method,
                                        fdrRate = fdrRate)

    output_obj$Analysis <- "pooled"

  }


  totalTimeMins <- as.numeric(proc.time()[3] - start.time) / 60

  if(verbose){
    message("The entire analysis took ", round(totalTimeMins, 2), " minutes")
  }

  output_obj$Time_min <- totalTimeMins

  return(output_obj)

}

# aggregate function

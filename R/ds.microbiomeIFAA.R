#'
#' @title Associations of covariates with microbiome data (IFAA model)
#' @description Estimates the associations of covariates with the abundance of microbiome variables (taxa), adjusted for
#' further covariates, with the model of the R package IFAA and given reference taxa.
#' @details The model is fitted on a SummarizedExperiment object, which \code{\link{ds.summarizedExperiment}} creates
#' on the server-side. Per reference taxon, the logarithm of the ratio of every other taxon to the reference taxon is
#' regressed on the covariates; the estimates of a taxon are then averaged over the reference taxa. The reference taxa
#' themselves get an estimate of 0.
#'
#' Unlike \code{IFAA::IFAA}, the function does not choose the reference taxa itself (IFAA's first phase):
#' they must be given in \code{refTaxa}.
#'
#' The server-side function \code{microbiomeIFAAPooledDS} returns the cross products of the regressions of every study.
#' With \code{type = "pooled"} they are summed over the studies, which gives the estimates of the studies' combined data
#' without any individual-level data leaving a study; the studies need the same microbiome variables and covariates for
#' this. With \code{type = "split"} the estimates of every study are calculated from its own cross products, and
#' \code{type = "both"} returns both.
#'
#' The server-side function stops when the disclosure settings of a server are not met: when a microbiome variable has
#' too few non-zero values or a covariate too few values, when the model has too many parameters (the covariates of
#' interest, those adjusted for and the intercept) for the number of samples of a study, or when a value of a binary
#' covariate occurs in too few samples.
#'
#' The model and its implementation are adapted from the R package IFAA by Quran Wu and Zhigang Li
#' (doi: 10.18129/B9.bioc.IFAA).
#' @param SumExp a string character, the name of the server-side SummarizedExperiment object
#' @param microbVar a single or a vector of microbiome variable names (e.g. taxa, OTU and ASV names) of interest.
#' The default "all" means that all microbiome variables are analyzed. If a subset is specified, the output only
#' contains these variables, and the p-value adjustment for multiple testing is applied to the subset only.
#' @param refTaxa a single or a vector of microbiome variable names: the reference taxa, the denominators of the ratios.
#' Must be given.
#' @param testCov a single or a vector of covariate names whose associations with the microbiome variables are estimated and tested
#' @param ctrlCov a single or a vector of covariate names that are adjusted for in the model (confounders)
#' @param sampleIDname a string character, the name of the sample ID variable. Default \code{NULL}.
#' @param testMany a logical. If \code{TRUE} and \code{testCov} is \code{NULL}, all covariates that are not in
#' \code{ctrlCov} are tested. Default \code{TRUE}.
#' @param ctrlMany a logical. If \code{TRUE} and \code{ctrlCov} is \code{NULL}, all covariates that are not in
#' \code{testCov} are adjusted for. Default \code{FALSE}.
#' @param adjust_method the method for the p-value adjustment. Default is "BY" for dependent FDR adjustment. It can take
#' any adjustment method of \code{stats::p.adjust}. The adjustment is made per covariate.
#' @param fdrRate the false discovery rate for identifying microbiome variables associated with the covariates. Default 0.05.
#' @param paraJobs the number of parallel jobs. Without effect at present: the server-side function runs sequentially.
#' @param standardize a logical. If \code{TRUE}, the covariates are standardized in the analysis and the results. Default \code{FALSE}.
#' @param taxDropThresh the threshold of the number of non-zero sequencing reads below which a taxon is dropped from the
#' analysis. The default 0 means that taxa without any sequencing reads are dropped.
#' @param verbose a logical, whether progress messages are printed on the server-side. Default \code{TRUE}.
#' @param type "split" for the estimates of every study, "pooled" for one set of estimates over all studies, or "both".
#' Default "split".
#' @param datasources a list of \code{\link[DSI]{DSConnection-class}} objects obtained after login.
#' If the \code{datasources} argument is not specified, the default set of connections will be used: see \code{\link[DSI]{datashield.connections_default}}.
#' @return a data.frame with one row per microbiome variable and covariate of interest (and per study with
#' \code{type = "split"} or "both"): \code{Taxa}, \code{RefTaxa}, \code{Covariate}, \code{Confounder}, \code{Estimate},
#' \code{Std.Error}, the 95 \% confidence limits \code{CI_lower} and \code{CI_upper}, \code{p.value_unadj},
#' \code{p.value_adj}, \code{FDR}, \code{Significance} (whether the adjusted p-value is below \code{fdrRate}),
#' \code{Valid_Observations} (the number of samples in the analysis), \code{Adjustment_Method}, \code{Time_min}
#' (the duration of the analysis in minutes) and \code{Analysis} (the name of the study, or "pooled").
#' @author Florian Schwarz for the German Institute of Human Nutrition
#' @references Li et al. (2021) IFAA: Robust association identification and Inference For Absolute Abundance in
#' microbiome analyses. Journal of the American Statistical Association 116(536): 1595-1608.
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
#'   # the associations of weight with the taxa, adjusted for age and sex,
#'   # over all studies and in every study
#'
#'   results <- ds.microbiomeIFAA(SumExp = "SumExpT",
#'                                microbVar = "P_BACTEROIDETES",
#'                                refTaxa = "P_VERRUCOMICROBIA",
#'                                testCov = "WEIGHT",
#'                                ctrlCov = c("AGE", "SEX"),
#'                                adjust_method = "BY",
#'                                fdrRate = 0.05,
#'                                type = "both")
#'
#'   # clear the DataSHIELD R sessions and log out
#'   DSI::datashield.logout(connections)
#' }
#'

ds.microbiomeIFAA <- function(SumExp = NULL,
                              microbVar = "all",
                              refTaxa = NULL,
                              testCov = NULL,
                              ctrlCov = NULL,
                              sampleIDname = NULL,
                              testMany = TRUE,
                              ctrlMany = FALSE,
                              adjust_method = "BY",
                              fdrRate = 0.05,
                              paraJobs = NULL,
                              standardize = FALSE,
                              taxDropThresh = 0,
                              verbose = TRUE,
                              type = c("split", "pooled", "both"),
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


  start.time <- proc.time()[3]


  if(!(is.null(microbVar))){
    microbVar_ds <- paste0(microbVar, collapse = ",")
  } else {
    microbVar_ds <- microbVar
  }

  refTaxa_ds <- paste0(refTaxa, collapse = ",")

  if(!(is.null(testCov))){
    testCov_ds <- paste0(testCov, collapse = ",")
  } else {
    testCov_ds <- testCov
  }

  if(!(is.null(ctrlCov))){
    ctrlCov_ds <- paste0(ctrlCov, collapse = ",")
  } else {
    ctrlCov_ds <- ctrlCov
  }


  # every study returns the cross products of its regressions
  cally <- call("microbiomeIFAAPooledDS", SumExp, microbVar_ds, testCov_ds, ctrlCov_ds, sampleIDname, testMany, ctrlMany, refTaxa_ds, adjust_method,
                fdrRate, paraJobs, standardize, taxDropThresh, verbose)
  outcome <- DSI::datashield.aggregate(datasources, cally)


  # the result table from the cross products of the given studies: summed over them
  # and turned into estimates per reference taxon, then averaged over the reference taxa
  result_table <- function(studies, analysis){

    estimates <- list()

    for (ref_tax in names(studies[[1]]$analysisResults$estiList)){
      estimates[[ref_tax]] <- internal_mzilnEstimates(lapply(studies, function(study){study$analysisResults$estiList[[ref_tax]]}))
    }

    results <- internal_ifaaResults(estimates = estimates,
                                    microbVar = microbVar,
                                    adjust_method = adjust_method,
                                    fdrRate = fdrRate)

    valid_observations <- sum(vapply(studies, function(study){as.numeric(study$analysisResults$qualifyData)}, numeric(1)))

    data.frame(Taxa = results$Taxa,
               RefTaxa = paste0(refTaxa, collapse = " & "),
               Covariate = results$Covariate,
               Confounder = paste0(ctrlCov, collapse = " & "),
               Estimate = results$Estimate,
               Std.Error = results$Std.Error,
               CI_lower = results$CI_lower,
               CI_upper = results$CI_upper,
               p.value_unadj = results$p.value_unadj,
               p.value_adj = results$p.value_adj,
               FDR = fdrRate,
               Significance = results$Significance,
               Valid_Observations = valid_observations,
               Adjustment_Method = adjust_method,
               Time_min = as.numeric(proc.time()[3] - start.time) / 60,
               Analysis = analysis,
               stringsAsFactors = FALSE)

  }


  tables <- list()

  if(type %in% c("pooled", "both")){
    tables[["pooled"]] <- result_table(outcome, "pooled")
  }

  if(type %in% c("split", "both")){
    for (q in seq_along(datasources)){
      tables[[paste0("study", q)]] <- result_table(outcome[q], datasources[[q]]@name)
    }
  }

  return_obj <- do.call("rbind", unname(tables))
  rownames(return_obj) <- NULL

  return(return_obj)

}

# aggregate function

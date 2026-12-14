#'
#' @title Builds a SummarizedExperiment object on the server-side
#' @description Builds a SummarizedExperiment object from a data.frame of microbiome variables
#' and a data.frame of covariates in every study. It is the input of \code{\link{ds.microbiomeMZILN}}
#' and \code{\link{ds.microbiomeIFAA}}.
#' @details The function calls the server-side function \code{summarizedExperimentDS}, which builds the
#' object with \code{SummarizedExperiment::SummarizedExperiment} (Bioconductor) and assigns it on the
#' server-side: the microbiome variables (e.g. taxa, OTU or ASV counts) become the assay, the covariates the
#' data of the samples. Both data.frames must have one row per sample, in the same order. They can be
#' created with \code{dsBaseClient::ds.dataFrame}.
#' @param microbiomeData a string character, the name of the server-side data.frame with the microbiome variables of interest
#' @param covariateData a string character, the name of the server-side data.frame with the covariates of interest
#' @param newobj a string character, the name of the object that is created on the server-side. Default \code{sumExp.newobj}.
#' @param datasources a list of \code{\link[DSI]{DSConnection-class}} objects obtained after login.
#' If the \code{datasources} argument is not specified, the default set of connections will be used: see \code{\link[DSI]{datashield.connections_default}}.
#' @return nothing is returned to the client. The SummarizedExperiment object is assigned on the server-side under the name
#' given in \code{newobj}.
#' @author Florian Schwarz for the German Institute of Human Nutrition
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
#'   # clear the DataSHIELD R sessions and log out
#'   DSI::datashield.logout(connections)
#' }
#'

ds.summarizedExperiment <- function(microbiomeData = NULL, covariateData = NULL, newobj = NULL, datasources = NULL){


  # look for DS connections
  if(is.null(datasources)){
    datasources <- DSI::datashield.connections_find()
  }


  # ensure datasources is a list of DSConnection-class
  if(!(is.list(datasources) && all(unlist(lapply(datasources, function(d) {methods::is(d,"DSConnection")}))))){
    stop("The 'datasources' were expected to be a list of DSConnection-class objects", call.=FALSE)
  }




  if(is.null(microbiomeData)){
    stop("Please provide the name(s) of the microbiome data!", call.=FALSE)
  }


  if(is.null(covariateData)){
    stop("Please provide the name(s) of the covariate data!", call.=FALSE)
  }




  if(is.null(newobj)){
    newobj <- "sumExp.newobj"
  }


  # call the server side function that does the operation
  cally <- call("summarizedExperimentDS", microbiomeData, covariateData)
  DSI::datashield.assign(datasources, newobj, cally)



}

# assign function

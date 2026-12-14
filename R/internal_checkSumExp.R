#'
#' @title Checks the name of a SummarizedExperiment object
#' @description Stops unless \code{SumExp} names an object of class SummarizedExperiment
#' in every study.
#' @param SumExp a string character, the name of the server-side object
#' @param datasources a list of \code{\link[DSI]{DSConnection-class}} objects obtained after login
#' @return \code{TRUE}, invisibly
#' @author Florian Schwarz for the German Institute of Human Nutrition
#' @noRd
#'

internal_checkSumExp <- function(SumExp, datasources){

  if(is.null(SumExp)){
    stop("Please provide the name of the SummarizedExperiment object!", call.=FALSE)
  }

  if(!(is.character(SumExp) && length(SumExp) == 1)){
    stop("'SumExp' must be the name of the SummarizedExperiment object, as a single string character.", call.=FALSE)
  }

  # the class of the object in every study
  typ <- dsBaseClient::ds.class(SumExp, datasources)

  is_experiment <- vapply(typ, function(x){"SummarizedExperiment" %in% x}, logical(1))

  if(!all(is_experiment)){
    stop("Only objects of type 'SummarizedExperiment' are allowed.", call.=FALSE)
  }

  invisible(TRUE)

}

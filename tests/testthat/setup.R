# The tests run the client-side functions against DSLite servers that have the
# server-side package dsBiomarker, in this R session.

server_available <- requireNamespace("DSLite", quietly = TRUE) &&
  requireNamespace("dsBase", quietly = TRUE) &&
  requireNamespace("dsBiomarker", quietly = TRUE)

# In CI the server-side package has to be there. Without it every test against
# the servers is skipped, and the check is green although nothing was tested.
# Elsewhere (CRAN, a computer without the server-side package) they are skipped.
if (!server_available && identical(tolower(Sys.getenv("CI")), "true")) {
  stop("DSLite, dsBase or dsBiomarker is not installed. In CI the tests against the servers must run, not be skipped.",
       call. = FALSE)
}

skip_without_server <- function(){
  testthat::skip_if_not(server_available, "DSLite, dsBase or dsBiomarker is not installed")
}

# Made-up microbiome data: reads of `n_taxa` taxa, of which a share is zero,
# and three covariates. The reads depend on age and, for every second taxon,
# on sex.
make_microbiome_data <- function(seed, n = 150, n_taxa = 6, zero_share = 0.2){
  set.seed(seed)
  age <- round(stats::rnorm(n, 50, 10))
  sex <- stats::rbinom(n, 1, 0.5)
  bmi <- round(stats::rnorm(n, 26, 4), 1)
  taxa <- sapply(seq_len(n_taxa), function(k){
    counts <- round(exp(stats::rnorm(n, 4 + 0.02 * k * (age - 50) + 0.3 * (k %% 2) * sex, 1)))
    counts[stats::runif(n) < zero_share] <- 0
    counts
  })
  colnames(taxa) <- paste0("taxon", seq_len(n_taxa))
  data.frame(taxa, age = age, sex = sex, bmi = bmi)
}

# The columns of a result that don't depend on the run or the study's name.
estimates_of <- function(result){
  result <- result[, !colnames(result) %in% c("Time_min", "Analysis", "Valid_Observations"), drop = FALSE]
  rownames(result) <- NULL
  result
}

if(server_available){

  # The disclosure settings the server-side functions read, as a DataSHIELD
  # server provides them.
  withr::local_options(list(nfilter.tab = 3, nfilter.glm = 0.33), .local_envir = testthat::teardown_env())

  #### Three studies with six taxa, and the three together as one study
  Gen1 <- make_microbiome_data(seed = 1, n = 120)
  Gen2 <- make_microbiome_data(seed = 2, n = 90)
  Gen3 <- make_microbiome_data(seed = 3, n = 150)
  GenAll <- rbind(Gen1, Gen2, Gen3)

  #### A study in which one taxon has fewer non-zero values than a server allows
  GenFew <- make_microbiome_data(seed = 4, n = 100)
  GenFew$taxon6 <- c(12, 7, rep(0, 98))

  #### A study with too few samples for a model with three covariates
  GenSmall <- make_microbiome_data(seed = 5, n = 12, zero_share = 0)

  #### Two studies with so many taxa that the regressions are split into partitions
  Many1 <- make_microbiome_data(seed = 11, n = 130, n_taxa = 140)
  Many2 <- make_microbiome_data(seed = 12, n = 110, n_taxa = 140)
  ManyAll <- rbind(Many1, Many2)

  #### The made-up test data of the package: 200 rows per study
  FullData <- utils::read.csv("testsets/TestData_Microb.csv", sep = ",", dec = ".")
  FullData$Sex <- as.factor(FullData$Sex)
  File1 <- FullData[1:200, ]
  File2 <- FullData[201:400, ]
  File3 <- FullData[401:600, ]

  #### Defining the server-side data and packages
  # DSLite looks the server up by its name in the global environment
  dslite.server <<- DSLite::newDSLiteServer(tables = list(Gen1 = Gen1, Gen2 = Gen2, Gen3 = Gen3, GenAll = GenAll,
                                                          GenFew = GenFew, GenSmall = GenSmall,
                                                          Many1 = Many1, Many2 = Many2, ManyAll = ManyAll,
                                                          File1 = File1, File2 = File2, File3 = File3))
  dslite.server$config(DSLite::defaultDSConfiguration(include = c("dsBase", "dsBiomarker")))

  # Logs in to one DSLite study per table and builds the SummarizedExperiment
  # object "experiment" from the given columns.
  login_dslite <- function(tables, taxa = paste0("taxon", 1:6), covariates = c("age", "sex", "bmi")){

    logindata <- data.frame(server = paste0("Study", seq_along(tables)),
                            url = "dslite.server",
                            user = "",
                            password = "",
                            table = tables,
                            options = "",
                            driver = "DSLiteDriver")

    conns <- DSI::datashield.login(logindata, assign = TRUE, symbol = "D")

    dsBaseClient::ds.dataFrame(x = paste0("D$", taxa), newobj = "microbdata", stringsAsFactors = FALSE, datasources = conns)
    dsBaseClient::ds.dataFrame(x = paste0("D$", covariates), newobj = "covdata", stringsAsFactors = FALSE, datasources = conns)
    ds.summarizedExperiment(microbiomeData = "microbdata", covariateData = "covdata", newobj = "experiment", datasources = conns)

    conns
  }

  conns <- suppressMessages(login_dslite(c("Gen1", "Gen2", "Gen3")))
  conns_all <- suppressMessages(login_dslite("GenAll"))
  conns_few <- suppressMessages(login_dslite(c("Gen1", "GenFew")))
  conns_small <- suppressMessages(login_dslite(c("Gen1", "GenSmall")))
  conns_many <- suppressMessages(login_dslite(c("Many1", "Many2"), taxa = paste0("taxon", 1:140)))
  conns_many_all <- suppressMessages(login_dslite("ManyAll", taxa = paste0("taxon", 1:140)))
  conns_file <- suppressMessages(login_dslite(c("File1", "File2", "File3"),
                                              taxa = c("P_ACTINOBACTERIA", "P_BACTEROIDETES", "P_FIRMICUTES", "P_VERRUCOMICROBIA"),
                                              covariates = c("Age", "Sex", "Weight", "Height")))

  # the server-side object of a study
  server_object <- function(conns, name){
    DSLite::getDSLiteData(conns, name)
  }

  withr::defer({
    for (connections in list(conns, conns_all, conns_few, conns_small, conns_many, conns_many_all, conns_file)){
      DSI::datashield.logout(connections)
    }
    rm("dslite.server", envir = globalenv())
  }, envir = testthat::teardown_env())

}

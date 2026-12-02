# Plumber REST API for gradetrige
# Run locally:
#   plumber::pr(system.file("api", "plumber.R", package = "gradetrige"))$run(host = "0.0.0.0", port = 8080)

library(gradetrige)

#* Health check endpoint (returns verdict only)
#* @get /health
#* @serializer unboxedJSON
function() {
  list(status = "ok")
}

#* Run single-outcome pre-extraction GRADE surveillance
#* @post /triage/single
#* @serializer json list(auto_unbox = TRUE, na = "null", force = TRUE)
function(req, res) {
  tryCatch(
    handle_triage_single(req$postBody),
    error = function(e) {
      res$status <- 400L
      list(ok = FALSE, error = conditionMessage(e))
    }
  )
}

#* Run batch portfolio GRADE surveillance
#* @post /triage/portfolio
#* @serializer json list(auto_unbox = TRUE, na = "null", force = TRUE)
function(req, res) {
  tryCatch(
    handle_triage_portfolio(req$postBody),
    error = function(e) {
      res$status <- 400L
      list(ok = FALSE, error = conditionMessage(e))
    }
  )
}

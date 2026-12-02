test_that("handle_triage_single and handle_triage_portfolio process JSON requests with error isolation", {
  skip_if_not_installed("jsonlite")

  req_single <- list(
    yi = c(-0.42, -0.10, -0.35, 0.05, -0.28),
    sei = c(0.21, 0.18, 0.30, 0.25, 0.16),
    ni = c(180, 240, 90, 130, 310),
    measure = "RR",
    n_new = 600,
    profile = list(
      certainty = "low", risk_of_bias = -1, imprecision = -1,
      baseline_risk = 0.15, mid_lower = -0.01, mid_upper = 0.01
    ),
    lang = "es"
  )
  res1 <- handle_triage_single(jsonlite::toJSON(req_single, auto_unbox = TRUE))
  expect_true(res1$ok)
  expect_identical(res1$editorial_verdict, "[CRITICAL_SHIFT]")
  expect_false(res1$recommendation$automated_clinical_decision)
  expect_true(res1$recommendation$requires_human_confirmation)
  expect_true(nzchar(res1$audit_trail$input_data_sha256))

  # Portfolio with 1 valid high-risk, 1 limited-applicability, and 1 malformed review
  req_port <- list(
    items = list(
      list(
        review_id = "REV-OK",
        yi = c(-0.42, -0.10, -0.35, 0.05, -0.28),
        sei = c(0.21, 0.18, 0.30, 0.25, 0.16),
        ni = c(180, 240, 90, 130, 310),
        measure = "RR",
        n_new = 800,
        profile = list(certainty = "low", imprecision = -1, baseline_risk = 0.15)
      ),
      list(
        review_id = "REV-K2",
        yi = c(-0.40, -0.25),
        sei = c(0.22, 0.25),
        ni = c(160, 140),
        measure = "OR",
        n_new = 200
      ),
      list(
        review_id = "REV-BAD",
        yi = numeric(0),
        sei = numeric(0)
      )
    )
  )
  port <- handle_triage_portfolio(req_port)
  expect_true(port$ok)
  expect_identical(port$n_total, 3L)
  expect_identical(port$n_failed, 1L)
  expect_identical(port$table$review_id[1L], "REV-OK")
  expect_identical(port$table$editorial_verdict[port$table$review_id == "REV-K2"], "[LIMITED_APPLICABILITY]")
  expect_identical(port$table$editorial_verdict[port$table$review_id == "REV-BAD"], "[ERROR]")

  # Plumber entry file parses cleanly
  api_p <- system.file("api", "plumber.R", package = "gradetrige")
  expect_true(nzchar(api_p) && file.exists(api_p))
  expect_silent(parse(file = api_p))
})

test_that("triage_portfolio_manifest processes a folder and a JSON manifest with isolated errors", {
  skip_if_not_installed("jsonlite")

  ex_dir <- system.file("extdata", "examples", package = "gradetrige")
  expect_true(dir.exists(ex_dir))
  p_dir <- triage_portfolio_manifest(ex_dir, default_n_new = 300)
  expect_s3_class(p_dir, "gradetrige_portfolio")
  expect_equal(p_dir$n_total, 2L)
  expect_equal(p_dir$n_isolated_errors, 0L)
  expect_identical(nchar(p_dir$manifest_sha256), 64L)

  man_p <- tempfile(fileext = ".json")
  on.exit(unlink(man_p), add = TRUE)
  man_obj <- list(
    reviews = list(
      list(review_id = "R1", file = file.path(ex_dir, "ejemplo-binario-revman.csv"), n_new = c(250, 400)),
      list(review_id = "R2", file = file.path(ex_dir, "missing-file.csv"), n_new = 200)
    )
  )
  jsonlite::write_json(man_obj, man_p, auto_unbox = TRUE)
  p_man <- triage_portfolio_manifest(man_p)
  expect_equal(p_man$n_total, 2L)
  expect_equal(p_man$n_isolated_errors, 1L)
  expect_identical(p_man$ranking$editorial_verdict[p_man$ranking$id == "R2"], "[ERROR_ISOLATED]")
})

test_that("watch_evidence normalises OpenAlex, Crossref, and ClinicalTrials.gov offline and isolates source errors", {
  mock_fetcher <- function(url) {
    if (grepl("openalex", url)) {
      return(list(results = list(
        list(id = "https://openalex.org/W1", doi = "10.1000/oa1",
             title = "New Trial OA", publication_date = "2026-10-01")
      )))
    }
    if (grepl("clinicaltrials", url)) {
      return(list(studies = list(
        list(protocolSection = list(
          identificationModule = list(nctId = "NCT09999999", briefTitle = "Large RCT"),
          statusModule = list(overallStatus = "COMPLETED",
                              primaryCompletionDateStruct = list(date = "2026-11-15")),
          designModule = list(enrollmentInfo = list(count = 450))
        ))
      )))
    }
    stop("Simulated Crossref timeout")
  }

  w <- watch_evidence(
    pico = list(population = "heart failure", intervention = "SGLT2"),
    since = "2026-01-01",
    sources = c("openalex", "crossref", "clinicaltrials"),
    .fetcher = mock_fetcher
  )
  expect_s3_class(w, "gradetrige_watch")
  expect_equal(nrow(w$candidates), 2L)
  expect_identical(w$candidate_n_new, 450)
  expect_true("crossref" %in% names(w$errors))
  expect_false("openalex" %in% names(w$errors))
})

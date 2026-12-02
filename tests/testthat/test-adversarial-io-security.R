test_that("validate_inputs catches impossible clinical counts, double zeros, zero SDs, and non-finite inputs", {
  # Impossible events (e1 > n1) must be flagged clearly
  bad_e <- data.frame(
    study = c("S1", "S2", "S3"),
    e1 = c(120, 5, 8), n1 = c(100, 80, 90),
    e2 = c(10, 8, 12), n2 = c(100, 80, 90),
    stringsAsFactors = FALSE
  )
  v_bad <- validate_inputs(bad_e, measure = "RR", lang = "es")
  expect_true(v_bad$degraded)
  expect_equal(v_bad$k_valid, 2L)
  expect_false("S1" %in% v_bad$clean_data$study)
  expect_true(any(v_bad$issues$severity == "error"))

  # Double-zero study excluded gracefully while remaining 3 studies stay valid
  dz <- data.frame(
    study = c("ZeroZero", "S2", "S3", "S4"),
    e1 = c(0, 10, 12, 8), n1 = c(50, 100, 110, 90),
    e2 = c(0, 18, 20, 15), n2 = c(50, 100, 110, 90),
    stringsAsFactors = FALSE
  )
  v_dz <- validate_inputs(dz, measure = "OR", lang = "en")
  expect_true(v_dz$ok)
  expect_equal(v_dz$k_valid, 3L)

  # Single-zero cell applies continuity correction without NaN/Inf
  sz <- data.frame(
    study = c("SingleZero", "S2", "S3"),
    e1 = c(0, 10, 12), n1 = c(50, 100, 110),
    e2 = c(6, 18, 20), n2 = c(50, 100, 110),
    stringsAsFactors = FALSE
  )
  v_sz <- validate_inputs(sz, measure = "RR")
  expect_true(v_sz$ok)
  expect_true(all(is.finite(v_sz$clean_data$yi)))
  expect_true(all(is.finite(v_sz$clean_data$sei) & v_sz$clean_data$sei > 0))

  # Zero or negative SD in continuous data must be caught
  bad_sd <- data.frame(
    study = c("S1", "S2", "S3"),
    m1 = c(10, 12, 11), sd1 = c(0, 2, 2), n1 = c(50, 50, 50),
    m2 = c(8, 9, 10), sd2 = c(2, 2, 2), n2 = c(50, 50, 50),
    stringsAsFactors = FALSE
  )
  v_sd <- validate_inputs(bad_sd, measure = "SMD")
  expect_equal(v_sd$k_valid, 2L)
})

test_that("XML escaping and special characters round-trip safely through rm5_xml and revman_web_zip", {
  skip_if_not_installed("xml2")

  df <- data.frame(
    study = c("Mueller & Co <2021>", "Estudio \"Beta\" 2022", "Trial 'Gamma' 2023", "Study D 2024"),
    e1 = c(10, 14, 9, 12), n1 = c(100, 120, 95, 110),
    e2 = c(20, 22, 17, 21), n2 = c(100, 120, 95, 110),
    stringsAsFactors = FALSE
  )
  m <- as_gradetrige(df, measure = "RR")

  rm5_p <- tempfile(fileext = ".rm5")
  zip_p <- tempfile(fileext = ".zip")
  on.exit(unlink(c(rm5_p, zip_p)), add = TRUE)

  export_revman_data(m, rm5_p, format = "rm5_xml", on_loss = "error")
  re_rm5 <- read_revman_data(rm5_p)
  m_rm5 <- as_gradetrige(re_rm5, analysis_id = "1.1")
  expect_equal(m_rm5$estimate, m$estimate, tolerance = 1e-10)
  expect_equal(m_rm5$k, 4L)

  export_revman_data(m, zip_p, format = "revman_web_zip", on_loss = "error")
  re_zip <- read_revman_data(zip_p)
  m_zip <- as_gradetrige(re_zip, analysis_id = "1.1")
  expect_equal(m_zip$estimate, m$estimate, tolerance = 1e-10)
})

test_that("SHA-256 audit fingerprint detects single-digit data or rule tampering", {
  base1 <- analyse_meta(yi = c(-0.42, -0.10, -0.35, 0.05), sei = c(0.21, 0.18, 0.30, 0.25), ni = c(180, 240, 90, 130), measure = "RR")
  base2 <- analyse_meta(yi = c(-0.420001, -0.10, -0.35, 0.05), sei = c(0.21, 0.18, 0.30, 0.25), ni = c(180, 240, 90, 130), measure = "RR")
  prof <- grade_profile("moderate", imprecision = -1L, baseline_risk = 0.15)

  r1 <- load_grade_rules("default")
  r2 <- r1
  r2$surveillance$p_monitor <- r1$surveillance$p_monitor + 0.001

  s1 <- surveil_outcome(base1, n_new = 300, profile = prof, rules = r1)
  s2 <- surveil_outcome(base2, n_new = 300, profile = prof, rules = r1)
  s3 <- surveil_outcome(base1, n_new = 300, profile = prof, rules = r2)

  expect_false(identical(s1$audit_trail$input_data_sha256, s2$audit_trail$input_data_sha256))
  expect_false(identical(s1$audit_trail$rules_sha256, s3$audit_trail$rules_sha256))
  expect_identical(s1$audit_trail$input_data_sha256, s3$audit_trail$input_data_sha256)
})

test_that("API handlers reject malformed JSON and invalid numeric inputs safely without crashing", {
  skip_if_not_installed("jsonlite")

  expect_error(handle_triage_single("{not valid json"))
  expect_error(handle_triage_single(list(yi = c(0.1, 0.2))))
  expect_error(handle_triage_single(list(yi = c(0.1, NA, 0.2), sei = c(0.1, 0.1, 0.1))))
  expect_error(handle_triage_single(list(yi = c(0.1, 0.2, 0.3), sei = c(0.1, -0.2, 0.1))))
  expect_error(handle_triage_portfolio(list(items = list())))
})

test_that("calibrate_shadow_thresholds respects strict sensitivity floor and rejects empty/invalid logs", {
  expect_error(calibrate_shadow_thresholds(data.frame()))
  expect_error(calibrate_shadow_thresholds(data.frame(human_decision = "maybe", p_statement_change = 0.5)))

  # Mutation check: raising min_sensitivity from 0.50 to 1.00 must yield a threshold <= previous
  log_df <- data.frame(
    human_decision = c("defer", "defer", "defer", "update", "update", "update"),
    p_statement_change = c(0.10, 0.20, 0.35, 0.28, 0.55, 0.85),
    stringsAsFactors = FALSE
  )
  c50 <- calibrate_shadow_thresholds(log_df, min_sensitivity = 0.50)
  c100 <- calibrate_shadow_thresholds(log_df, min_sensitivity = 1.00)
  expect_lte(c100$recommended_threshold, c50$recommended_threshold)
  expect_equal(c100$recommended_metrics$sensitivity, 1.0)
})

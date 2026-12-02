test_that("applicability guard flags K < 3, raw MD without MID, and extreme size ratio", {
  # K = 2 baseline
  m2 <- analyse_meta(yi = c(-0.40, -0.25), sei = c(0.22, 0.25), ni = c(160, 140), measure = "OR")
  prof <- grade_profile("moderate", imprecision = -1L, baseline_risk = 0.20)
  s2 <- surveil_outcome(m2, n_new = 200, profile = prof)
  expect_identical(s2$applicability$status, "limited")
  expect_true("few_studies" %in% s2$applicability$flags)
  expect_identical(s2$editorial_verdict, "[LIMITED_APPLICABILITY]")
  expect_false(s2$recommendation$is_conclusive)
  expect_false(s2$recommendation$automated_clinical_decision)
  expect_true(s2$recommendation$requires_human_confirmation)

  # Raw MD without contextual MID
  m_md <- analyse_meta(
    yi = c(-2.1, -1.8, -2.5, -1.9),
    sei = c(0.5, 0.6, 0.7, 0.5),
    ni = c(100, 110, 95, 105),
    measure = "MD"
  )
  prof_md <- grade_profile("moderate", imprecision = -1L)
  s_md <- surveil_outcome(m_md, n_new = 120, profile = prof_md)
  expect_identical(s_md$applicability$status, "limited")
  expect_true("missing_contextual_mid" %in% s_md$applicability$flags)
  expect_identical(s_md$editorial_verdict, "[LIMITED_APPLICABILITY]")

  # Extreme candidate size ratio (> 15x between candidate studies)
  m_small <- analyse_meta(
    yi = c(-0.30, -0.25, -0.35, -0.20),
    sei = c(0.20, 0.22, 0.24, 0.21),
    ni = c(40, 50, 45, 55),
    measure = "RR"
  )
  s_ext <- surveil_outcome(m_small, n_new = c(50, 1000), profile = prof)
  expect_identical(s_ext$applicability$status, "limited")
  expect_true("extreme_size_ratio" %in% s_ext$applicability$flags)
  expect_identical(s_ext$editorial_verdict, "[LIMITED_APPLICABILITY]")

  # Qualitative safety trigger still escalates to [CRITICAL_SHIFT] even when applicability is limited
  q_fire <- qualitative_checklist(new_harm = TRUE)
  s2_crit <- surveil_outcome(m2, n_new = 200, profile = prof, qualitative = q_fire)
  expect_identical(s2_crit$editorial_verdict, "[CRITICAL_SHIFT]")
  expect_true(s2_crit$recommendation$is_conclusive)
})

test_that("prediction and recommendation blocks are formally separated in output and print()", {
  base <- analyse_meta(
    yi = c(-0.42, -0.10, -0.35, 0.05, -0.28),
    sei = c(0.21, 0.18, 0.30, 0.25, 0.16),
    ni = c(180, 240, 90, 130, 310),
    measure = "RR"
  )
  prof <- grade_profile("moderate", imprecision = -1L, baseline_risk = 0.20)
  surv <- surveil_outcome(base, n_new = 300, profile = prof)
  expect_true(is.list(surv$prediction))
  expect_true(is.list(surv$recommendation))
  expect_false(surv$recommendation$automated_clinical_decision)
  expect_true(surv$recommendation$requires_human_confirmation)

  out_txt <- paste(capture.output(print(surv)), collapse = "\n")
  expect_match(out_txt, "\\[Prediction / Assumptions\\]")
  expect_match(out_txt, "\\[Editorial Recommendation - Non-Automatic\\]")

  upd <- analyse_meta(
    yi = c(-0.42, -0.10, -0.35, 0.05, -0.28, -0.30),
    sei = c(0.21, 0.18, 0.30, 0.25, 0.16, 0.12),
    ni = c(180, 240, 90, 130, 310, 400),
    measure = "RR"
  )
  aud <- audit_grade_update(base, upd, profile = prof)
  expect_true(is.list(aud$prediction))
  expect_true(is.list(aud$recommendation))
  aud_txt <- paste(capture.output(print(aud)), collapse = "\n")
  expect_match(aud_txt, "\\[Prediction / Assumptions\\]")
  expect_match(aud_txt, "\\[Editorial Recommendation - Non-Automatic\\]")
})

test_that("export_revman_data round-trips losslessly (zip and rm5) and guards against CSV measure loss", {
  skip_if_not_installed("xml2")

  df_dich <- data.frame(
    study = c("Trial A", "Trial B", "Trial C", "Trial D"),
    e1 = c(12, 8, 15, 10), n1 = c(100, 90, 120, 110),
    e2 = c(22, 16, 25, 19), n2 = c(100, 90, 120, 110),
    stringsAsFactors = FALSE
  )
  m_rr <- as_gradetrige(df_dich, measure = "RR")

  # Standalone CSV with RR must error under on_loss = "error" and disclose under "declare"
  csv_p <- tempfile(fileext = ".csv")
  on.exit(unlink(csv_p), add = TRUE)
  expect_error(
    export_revman_data(m_rr, csv_p, format = "revman_web_csv", on_loss = "error"),
    "lose canonical fields"
  )
  ex_decl <- export_revman_data(m_rr, csv_p, format = "revman_web_csv", on_loss = "declare")
  expect_false(ex_decl$lossless)
  expect_true(length(ex_decl$declared_losses) >= 1L)

  # RevMan Web ZIP round-trip preserves measure, study counts, and REML estimate exactly
  zip_p <- tempfile(fileext = ".zip")
  on.exit(unlink(zip_p), add = TRUE)
  ex_zip <- export_revman_data(m_rr, zip_p, format = "revman_web_zip", on_loss = "error")
  expect_true(ex_zip$lossless)
  re_zip <- read_revman_data(zip_p)
  m_re_zip <- as_gradetrige(re_zip, analysis_id = "1.1")
  expect_identical(m_re_zip$measure, "RR")
  expect_equal(m_re_zip$estimate, m_rr$estimate, tolerance = 1e-10)
  expect_equal(m_re_zip$tau2, m_rr$tau2, tolerance = 1e-10)
  expect_equal(m_re_zip$n_total, m_rr$n_total)

  # RevMan 5 XML round-trip preserves measure, study counts, and REML estimate
  rm5_p <- tempfile(fileext = ".rm5")
  on.exit(unlink(rm5_p), add = TRUE)
  ex_rm5 <- export_revman_data(m_rr, rm5_p, format = "rm5_xml", on_loss = "error")
  expect_true(ex_rm5$lossless)
  re_rm5 <- read_revman_data(rm5_p)
  m_re_rm5 <- as_gradetrige(re_rm5, analysis_id = "1.1")
  expect_identical(m_re_rm5$measure, "RR")
  expect_equal(m_re_rm5$estimate, m_rr$estimate, tolerance = 1e-10)
  expect_equal(m_re_rm5$n_total, m_rr$n_total)
})

test_that("export_grade_sof round-trips CSV/JSON and export_editorial_bundle verifies SHA-256 manifest", {
  skip_if_not_installed("jsonlite")

  prof <- grade_profile(
    certainty = "moderate", risk_of_bias = 0L, inconsistency = 0L,
    indirectness = 0L, imprecision = -1L, publication_bias = 0L,
    mid_lower = -0.20, mid_upper = 0.20, baseline_risk = 0.18, ois = 800
  )

  csv_p <- tempfile(fileext = ".csv")
  json_p <- tempfile(fileext = ".json")
  on.exit(unlink(c(csv_p, json_p)), add = TRUE)

  ex_c <- export_grade_sof(prof, csv_p, format = "gradepro_csv", on_loss = "error")
  expect_true(ex_c$lossless)
  re_c <- read_grade_sof(csv_p)
  expect_identical(re_c$profiles[[1L]]$certainty, "moderate")
  expect_equal(re_c$profiles[[1L]]$baseline_risk, 0.18)
  expect_equal(re_c$profiles[[1L]]$mid_lower, -0.20)
  expect_equal(re_c$profiles[[1L]]$ois, 800)

  ex_j <- export_grade_sof(prof, json_p, format = "magicapp_json", on_loss = "error")
  expect_true(ex_j$lossless)
  re_j <- read_grade_sof(json_p)
  expect_identical(re_j$profiles[[1L]]$certainty, "moderate")
  expect_equal(re_j$profiles[[1L]]$baseline_risk, 0.18)

  # Full surveillance object -> flat CSV errors under on_loss = "error"
  base <- analyse_meta(
    yi = c(-0.35, -0.22, -0.40, -0.18),
    sei = c(0.18, 0.16, 0.22, 0.19),
    ni = c(200, 220, 150, 180),
    measure = "RR"
  )
  surv <- surveil_outcome(base, n_new = 300, profile = prof, lang = "es")
  expect_error(
    export_grade_sof(surv, csv_p, format = "gradepro_csv", on_loss = "error"),
    "lose structured triage fields"
  )

  # Editorial bundle creates all 4 files with matching SHA-256 manifest
  b_dir <- tempfile("gradetrige_bundle_")
  on.exit(unlink(b_dir, recursive = TRUE), add = TRUE)
  bnd <- export_editorial_bundle(surv, b_dir, lang = "es")
  expect_s3_class(bnd, "gradetrige_bundle")
  expect_true(all(file.exists(bnd$files)))

  man <- jsonlite::fromJSON(bnd$manifest_path, simplifyDataFrame = TRUE)
  expect_identical(man$schema, "gradetrige-editorial-bundle-v1")
  for (i in seq_len(nrow(man$files))) {
    fp <- file.path(b_dir, man$files$filename[i])
    expect_identical(sha256_digest(fp, file = TRUE), man$files$sha256[i])
  }
  md_txt <- paste(readLines(bnd$files[["editorial_report"]], warn = FALSE), collapse = "\n")
  expect_match(md_txt, "Recomendaci")
  expect_match(md_txt, "Lista de Verificaci")
})

test_that("public anonymised reference benchmark passes across cpp and pure-R engines", {
  skip_if_not_installed("jsonlite")
  bm_cpp <- evaluate_reference_benchmark(engine = "cpp")
  expect_s3_class(bm_cpp, "gradetrige_benchmark")
  expect_equal(nrow(bm_cpp$summary), 8L)
  expect_true(bm_cpp$all_passed)

  bm_r <- evaluate_reference_benchmark(engine = "r")
  expect_true(bm_r$all_passed)
  expect_identical(bm_cpp$summary$editorial_verdict, bm_r$summary$editorial_verdict)
})

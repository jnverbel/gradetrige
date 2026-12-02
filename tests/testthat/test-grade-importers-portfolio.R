test_that("Core GRADE 2 & 3, GRADE 34/35, and Santesso 26 rules behave per primary guidance", {
  # 1. Precision UPGRADE without statistical significance flip (already p < 0.05 at baseline,
  #    but CI straddled MID of -1% RD -> adding large trials clears MID -> upgrades low -> high)
  # Baseline CI excludes the null but its absolute-risk upper bound sits inside
  # the MID zone (crosses -1 percentage point): Core GRADE 2 rates down once.
  base_sig <- analyse_meta(
    yi = c(-0.18, -0.22, -0.15, -0.25),
    sei = c(0.15, 0.15, 0.15, 0.15),
    ni = c(200, 180, 160, 210),
    measure = "RR"
  )
  upd_narrow <- analyse_meta(
    yi = c(-0.18, -0.22, -0.15, -0.25, -0.24, -0.23),
    sei = c(0.15, 0.15, 0.15, 0.15, 0.03, 0.03),
    ni = c(200, 180, 160, 210, 2500, 2500),
    measure = "RR"
  )
  prof <- grade_profile("moderate", imprecision = -1L, baseline_risk = 0.10,
                        mid_lower = -0.01, mid_upper = 0.01)
  rated_base <- rate_grade_outcome(base_sig, prof)
  expect_equal(rated_base$imprecision_reason, "ci_crosses_one_mid")
  expect_equal(rated_base$certainty, "moderate")
  aud_up <- audit_grade_update(base_sig, upd_narrow, profile = prof, lang = "en")
  expect_true(base_sig$excludes_threshold && upd_narrow$excludes_threshold)
  expect_equal(aud_up$certainty_updated, "high")
  expect_equal(aud_up$grade_transition, "[UPGRADE]")
  expect_true(aud_up$statement_changed)

  # 2. Core GRADE 3 Figure 4 rule: high I2 (e.g. > 90%) does NOT trigger inconsistency
  #    downgrade when the prediction interval stays wholly on the benefit side of the threshold!
  consistent_dir <- analyse_meta(
    yi = c(-0.90, -1.10, -0.75, -1.25, -0.85, -1.05),
    sei = c(0.04, 0.04, 0.04, 0.04, 0.04, 0.04),
    ni = rep(600, 6),
    measure = "SMD"
  )
  expect_gt(consistent_dir$i2, 0.85)
  expect_lt(consistent_dir$pi_hi, -0.20) # Entire PI demonstrates benefit beyond SMD MID -0.20!
  aud_no_inc <- audit_grade_update(
    consistent_dir, consistent_dir,
    profile = grade_profile("high", mid_lower = -0.20, mid_upper = 0.20)
  )
  expect_equal(aud_no_inc$domains_updated$inconsistency, 0L)
  expect_equal(aud_no_inc$certainty_updated, "high")

  # Conversely, when high I2 causes PI to cross the threshold into harm, inconsistency fires (-1):
  discordant_upd <- analyse_meta(
    yi = c(-0.90, -1.10, -0.75, 0.35, 0.45),
    sei = c(0.10, 0.12, 0.11, 0.12, 0.11),
    ni = rep(400, 5),
    measure = "SMD"
  )
  aud_inc <- audit_grade_update(
    consistent_dir, discordant_upd,
    profile = grade_profile("high", mid_lower = -0.20, mid_upper = 0.20)
  )
  expect_equal(aud_inc$domains_updated$inconsistency, -1L)
  expect_equal(aud_inc$grade_transition, "[DOWNGRADE]")

  # 3. Large-effect OIS rules (Core GRADE 2 Fig 4 & GRADE 34 Box 5):
  #    OR with wide CI ratio (>= 2.5) and small N rates down -2 even when excluding null
  small_large_or <- analyse_meta(
    yi = c(log(0.25), log(0.30), log(0.28)),
    sei = c(0.45, 0.50, 0.48),
    ni = c(40, 35, 45),
    measure = "OR"
  )
  expect_true(small_large_or$excludes_threshold)
  expect_gte(exp(small_large_or$ci_hi - small_large_or$ci_lo), 2.5)
  rated_ois <- rate_grade_outcome(
    small_large_or,
    profile = grade_profile("high", baseline_risk = 0.20),
    target = "null"
  )
  expect_equal(rated_ois$domains$imprecision, -2L)
  expect_equal(rated_ois$certainty, "low")

  # 4. Very-low ceiling due to severe indirectness (-2) + publication bias (-1):
  prof_vlow <- grade_profile("very_low", indirectness = -2L, publication_bias = -1L,
                             imprecision = -1L, baseline_risk = 0.15)
  surv_vlow <- surveil_outcome(base_sig, n_new = c(1000, 1000), profile = prof_vlow)
  expect_equal(surv_vlow$rob_bounds$ceiling_certainty, "very_low")
  expect_equal(unname(surv_vlow$p_certainty["very_low"]), 1)
  expect_equal(surv_vlow$p_statement_change, 0)

  # 5. Qualitative human trigger overrides to [CRITICAL_SHIFT] while preserving NA flags:
  qc <- qualitative_checklist(new_harm = TRUE)
  expect_true("comparator_obsolete" %in% qc$unchecked)
  surv_qual <- surveil_outcome(base_sig, n_new = numeric(0), profile = prof, qualitative = qc)
  expect_equal(surv_qual$editorial_verdict, "[CRITICAL_SHIFT]")
})

test_that("RevMan (.rm5, .zip, .csv), GRADE SoF (.csv, .json), and metafor/meta adapters work", {
  # 1. GRADE SoF template round-trip (CSV + JSON)
  sof_csv <- withr::local_tempfile(fileext = ".csv")
  write_grade_sof_template(sof_csv)
  sof <- read_grade_sof(sof_csv)
  expect_s3_class(sof, "grade_sof")
  expect_equal(nrow(sof$table), 2L)
  expect_equal(sof$profiles[["1.1"]]$certainty, "moderate")

  if (requireNamespace("jsonlite", quietly = TRUE)) {
    sof_json <- withr::local_tempfile(fileext = ".json")
    jsonlite::write_json(sof$table, sof_json)
    sof2 <- read_grade_sof(sof_json)
    expect_equal(sof2$table$certainty, sof$table$certainty)
  }

  # 2. RevMan Web ZIP package import (including zero-cell & double-zero handling)
  tmp_dir <- withr::local_tempdir()
  rows_path <- file.path(tmp_dir, "CD000001-data-rows.csv")
  set_path  <- file.path(tmp_dir, "CD000001-overall-estimates-and-settings.csv")

  rows_df <- data.frame(
    `Analysis group` = c("1", "1", "1", "1", "1"),
    `Analysis number` = c("1", "1", "1", "1", "2"),
    Study = c("Trial 1", "Trial 2", "Trial 3 (Zero)", "Trial 4 (DoubleZero)", "OnlyOne"),
    `Study year` = c("2018", "2019", "2020", "2021", "2020"),
    Subgroup = c("", "", "", "", ""),
    `Experimental cases` = c("12", "8", "0", "0", "5"),
    `Experimental N` = c("120", "100", "80", "50", "60"),
    `Control cases` = c("20", "15", "6", "0", "7"),
    `Control N` = c("120", "100", "80", "50", "60"),
    `Experimental mean` = "", `Experimental SD` = "",
    `Control mean` = "", `Control SD` = "",
    `O-E` = "", Variance = "", `GIV Mean` = "", `GIV SE` = "",
    check.names = FALSE, stringsAsFactors = FALSE
  )
  set_df <- data.frame(
    `Analysis group` = c("1", "1"),
    `Analysis number` = c("1", "2"),
    `Analysis name` = c("All-cause mortality at 30 days", "Underpowered secondary"),
    `Data type` = c("Dichotomous", "Dichotomous"),
    `Effect measure` = c("Risk Ratio", "Odds Ratio"),
    check.names = FALSE, stringsAsFactors = FALSE
  )
  utils::write.csv(rows_df, rows_path, row.names = FALSE)
  utils::write.csv(set_df, set_path, row.names = FALSE)

  zip_path <- withr::local_tempfile(fileext = ".zip")
  withr::with_dir(tmp_dir, {
    utils::zip(zip_path, files = c(basename(rows_path), basename(set_path)), extras = "-q")
  })

  rm_zip <- read_revman_data(zip_path, primary_outcomes = sof, lang = "es")
  expect_s3_class(rm_zip, "gradetrige_revman")
  expect_equal(rm_zip$outcomes$measure[1L], "RR")
  expect_true(rm_zip$outcomes$is_primary[1L])
  expect_equal(rm_zip$outcomes$k_usable[1L], 3L) # Double-zero excluded, single-zero 0.5 corrected!
  expect_false(rm_zip$outcomes$ok[2L])           # Only 1 study -> flagged cleanly!

  # Portfolio isolates outcome 1.2 error without crashing outcome 1.1:
  port <- triage_portfolio(rm_zip, n_new_map = list(`1.1` = c(500, 600)), sof = sof, lang = "es")
  expect_s3_class(port, "gradetrige_portfolio")
  expect_equal(port$n_isolated_errors, 1L)
  expect_true("[ERROR_ISOLATED]" %in% port$ranking$editorial_verdict)

  # 3. Legacy RevMan 5 (.rm5) XML import
  if (requireNamespace("xml2", quietly = TRUE)) {
    rm5_path <- withr::local_tempfile(fileext = ".rm5")
    xml_txt <- paste(
      '<?xml version="1.0" encoding="UTF-8"?>',
      '<COCHRANE_REVIEW>',
      '  <STUDIES_AND_REFERENCES><STUDIES>',
      '    <STUDY ID="STD-A" NAME="Smith 2019" YEAR="2019"/>',
      '    <STUDY ID="STD-B" NAME="Jones 2020" YEAR="2020"/>',
      '    <STUDY ID="STD-C" NAME="Patel 2021" YEAR="2021"/>',
      '  </STUDIES></STUDIES_AND_REFERENCES>',
      '  <ANALYSES_AND_DATA>',
      '    <COMPARISON NO="1"><NAME>Intervention vs Control</NAME>',
      '      <DICH_OUTCOME NO="1" EFFECT_MEASURE="OR"><NAME>Mortality</NAME>',
      '        <DICH_DATA STUDY_ID="STD-A" EVENTS_1="10" TOTAL_1="100" EVENTS_2="18" TOTAL_2="100"/>',
      '        <DICH_DATA STUDY_ID="STD-B" EVENTS_1="8" TOTAL_1="90" EVENTS_2="14" TOTAL_2="90"/>',
      '        <DICH_DATA STUDY_ID="STD-C" EVENTS_1="12" TOTAL_1="110" EVENTS_2="20" TOTAL_2="110"/>',
      '      </DICH_OUTCOME>',
      '    </COMPARISON>',
      '  </ANALYSES_AND_DATA>',
      '</COCHRANE_REVIEW>',
      sep = "\n"
    )
    writeLines(xml_txt, rm5_path)
    rm5 <- read_revman_data(rm5_path)
    expect_true(rm5$outcomes$ok[1L])
    expect_equal(rm5$outcomes$k_usable[1L], 3L)
    meta_rm5 <- as_gradetrige(rm5, "1.1")
    expect_s3_class(meta_rm5, "gradetrige_meta")
  }

  # 4. Adapter for metafor::rma.uni and mock `meta` object + Shadow Mode
  if (requireNamespace("metafor", quietly = TRUE)) {
    es <- metafor::escalc(measure = "RR", ai = c(10, 8, 12), bi = c(90, 82, 98),
                          ci = c(18, 14, 20), di = c(82, 76, 90))
    fit_mf <- metafor::rma.uni(yi, vi, data = es)
    gt_mf <- as_gradetrige(fit_mf, ni = c(200, 180, 220))
    expect_equal(gt_mf$measure, "RR")
    expect_equal(gt_mf$estimate, as.numeric(fit_mf$b), tolerance = 1e-6)
  }

  mock_meta <- structure(
    list(TE = c(-0.4, -0.2, -0.5), seTE = c(0.15, 0.18, 0.20),
         n.e = c(80, 90, 70), n.c = c(80, 90, 70), sm = "OR"),
    class = c("metabin", "meta")
  )
  gt_meta <- as_gradetrige(mock_meta)
  expect_equal(gt_meta$n_total, 480)

  # Shadow mode logging & evaluation
  shadow_csv <- withr::local_tempfile(fileext = ".csv")
  s1 <- surveil_outcome(gt_meta, n_new = c(600, 600),
                        profile = grade_profile("low", imprecision = -1L, baseline_risk = 0.15))
  s2 <- surveil_outcome(gt_meta, n_new = numeric(0),
                        profile = grade_profile("high", baseline_risk = 0.15))
  log_human_decision(s1, "update", review_id = "R1", log_path = shadow_csv, reviewer = "Panel A")
  log_human_decision(s2, "defer", review_id = "R2", log_path = shadow_csv, reviewer = "Panel A")
  sh_sum <- evaluate_shadow_mode(shadow_csv)
  expect_equal(sh_sum$n, 2L)
  expect_equal(sh_sum$sensitivity, 1)
  expect_equal(sh_sum$specificity, 1)

  # All bundled institutional YAML profiles validate cleanly
  for (prof_name in list_grade_profiles()) {
    r_prof <- load_grade_rules(prof_name)
    expect_s3_class(r_prof, "grade_rules")
  }
})

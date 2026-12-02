test_that("calibrate_shadow_thresholds selects highest-specificity cut-off meeting min_sensitivity", {
  log_df <- data.frame(
    review_id = paste0("R", 1:10),
    gradetrige_action = c(rep("defer", 5), rep("update", 5)),
    human_decision = c("defer", "defer", "defer", "defer", "update",
                       "defer", "update", "update", "update", "update"),
    p_statement_change = c(0.05, 0.12, 0.18, 0.24, 0.36,
                           0.32, 0.45, 0.62, 0.78, 0.91),
    stringsAsFactors = FALSE
  )

  cal <- calibrate_shadow_thresholds(log_df, min_sensitivity = 0.90)
  expect_s3_class(cal, "gradetrige_calibration")
  expect_equal(cal$n, 10L)
  expect_equal(cal$n_updates, 5L)
  expect_equal(cal$recommended_threshold, 0.35)
  expect_gte(cal$recommended_metrics$sensitivity, 0.90)
  expect_equal(cal$recommended_metrics$specificity, 1.0)
  expect_lt(cal$brier_score, 0.15)
  expect_equal(sum(cal$calibration_bins$n), 10L)

  # CSV file path round-trip
  csv_p <- tempfile(fileext = ".csv")
  on.exit(unlink(csv_p), add = TRUE)
  utils::write.csv(log_df, csv_p, row.names = FALSE)
  cal_csv <- calibrate_shadow_thresholds(csv_p, min_sensitivity = 0.80)
  expect_equal(cal_csv$n, 10L)
  expect_gte(cal_csv$recommended_metrics$sensitivity, 0.80)

  expect_error(calibrate_shadow_thresholds(log_df, min_sensitivity = 1.5), "min_sensitivity")
})

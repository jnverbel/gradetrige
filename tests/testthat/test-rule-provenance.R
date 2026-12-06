# Rules that the GRADE guidance leaves to the review team (magnitude
# thresholds, relative fallback), the Core GRADE 3 inconsistency method and
# the one-level inconsistency cap of the `who` profile.

cg3_rules <- function(profile = "default") {
  r <- load_grade_rules(profile)
  r$inconsistency$method <- "core_grade3"
  r
}

# Core GRADE 3 (BMJ 2025;389:e081905), fig 4: local infiltration analgesia and
# postoperative pain, mean differences in mm with 95% CI.
fig4_meta <- function() {
  est <- c(-6, -19, -23, -7, -18, -34, -17, 0, -36, -31, -10, -5, -8)
  lo <- c(-11, -33.27, -30.13, -14.01, -35.20, -48.97, -18.60, -2.56, -72.81, -36.41, -14.82, -8.54, -11)
  hi <- c(-1, -4.73, -15.87, 0.01, -0.80, -19.03, -15.40, 2.56, 0.81, -25.59, -5.18, -1.46, -5)
  analyse_meta(est, (hi - lo) / (2 * stats::qnorm(0.975)), measure = "MD")
}

test_that("bundled profiles carry the former hard-coded thresholds in YAML", {
  for (pf in list_grade_profiles()) {
    r <- load_grade_rules(pf)
    expect_identical(r$magnitude_mid_multipliers$moderate, 2.5)
    expect_identical(r$magnitude_mid_multipliers$large, 5.0)
    expect_identical(r$magnitude_ratio_fallback$mid_rr, 0.80)
    expect_identical(r$magnitude_ratio_fallback$large_rr, 0.50)
    expect_identical(r$inconsistency$method, "i2_pi")
    expect_null(r$legacy_defaults_filled)
  }
})

test_that("validate_grade_rules rejects malformed schema 1.1.0 keys", {
  base <- load_grade_rules("default")
  bad <- function(f) {
    x <- base
    x <- f(x)
    expect_error(validate_grade_rules(x))
  }
  bad(function(x) { x$magnitude_mid_multipliers$moderate <- 1; x })
  bad(function(x) { x$magnitude_mid_multipliers$large <- 2.5; x })
  bad(function(x) { x$magnitude_ratio_fallback$mid_rr <- 0.70; x })
  bad(function(x) { x$magnitude_ratio_fallback$large_rr <- 0.70; x })
  bad(function(x) { x$magnitude_ratio_fallback$large_rr <- 0; x })
  bad(function(x) { x$inconsistency$method <- "i2"; x })
  bad(function(x) { x$inconsistency$core_grade3$ci_level <- 1; x })
  bad(function(x) { x$inconsistency$core_grade3$min_opposite_share <- 0; x })
  bad(function(x) { x$inconsistency$core_grade3$min_opposite_share <- 1.2; x })
})

test_that("schema 1.0.0 specifications load with a warning and identical results", {
  full <- load_grade_rules("default")
  legacy <- unclass(full)
  legacy$magnitude_mid_multipliers <- NULL
  legacy$magnitude_ratio_fallback <- NULL
  legacy$inconsistency$method <- NULL
  legacy$inconsistency$core_grade3 <- NULL
  expect_warning(old <- validate_grade_rules(legacy), "no source in GRADE guidance")
  expect_setequal(old$legacy_defaults_filled,
                  c("inconsistency$method", "inconsistency$core_grade3",
                    "magnitude_mid_multipliers", "magnitude_ratio_fallback"))
  base <- analyse_meta(c(-0.42, -0.10, -0.35, 0.05, -0.28), c(0.21, 0.18, 0.30, 0.25, 0.16),
                       ni = c(180, 240, 90, 130, 310), measure = "RR")
  for (prof in list(grade_profile("moderate"),
                    grade_profile("low", baseline_risk = 0.15, mid_lower = -0.01, mid_upper = 0.01))) {
    a <- rate_grade_outcome(base, prof, rules = full)
    b <- rate_grade_outcome(base, prof, rules = old)
    expect_identical(a[c("certainty", "statement_key", "magnitude", "domains")],
                     b[c("certainty", "statement_key", "magnitude", "domains")])
  }
})

test_that("magnitude thresholds are read from the rule YAML, not hard-coded", {
  # Risk difference of -3 per 100 with MID 1 per 100: moderate under 2.5 x MID,
  # small under 4 x MID, large under 1.5 / 2.9 x MID.
  m <- analyse_meta(c(-0.031, -0.029, -0.030), c(0.004, 0.005, 0.004), measure = "RD")
  prof <- grade_profile("high", mid_lower = -0.01, mid_upper = 0.01)
  r <- load_grade_rules("default")
  expect_identical(rate_grade_outcome(m, prof, rules = r)$magnitude, "moderate")
  r4 <- r; r4$magnitude_mid_multipliers$moderate <- 4; r4$magnitude_mid_multipliers$large <- 8
  expect_identical(rate_grade_outcome(m, prof, rules = r4)$magnitude, "small")
  r2 <- r; r2$magnitude_mid_multipliers$moderate <- 1.5; r2$magnitude_mid_multipliers$large <- 2.9
  expect_identical(rate_grade_outcome(m, prof, rules = r2)$magnitude, "large")

  # Relative fallback (RR without baseline risk): RR 0.55 is moderate with
  # large_rr = 0.50 and large with large_rr = 0.60.
  mr <- analyse_meta(log(c(0.55, 0.56, 0.54)), c(0.05, 0.05, 0.05), measure = "RR")
  p0 <- grade_profile("high")
  expect_identical(rate_grade_outcome(mr, p0, rules = r)$magnitude, "moderate")
  rl <- r; rl$magnitude_ratio_fallback$large_rr <- 0.60
  expect_identical(rate_grade_outcome(mr, p0, rules = rl)$magnitude, "large")
  # The small (MID-like) relative threshold drives the forced-MID target zone.
  mm <- analyse_meta(log(c(0.85, 0.86, 0.84)), c(0.03, 0.03, 0.03), measure = "RR")
  expect_identical(rate_grade_outcome(mm, p0, rules = r, target = "mid")$target_zone,
                   "little_or_no_difference")
  rs <- r; rs$magnitude_ratio_fallback$mid_rr <- 0.90
  expect_identical(rate_grade_outcome(mm, p0, rules = rs, target = "mid")$target_zone,
                   "important_benefit")
})

test_that("grade_profile validates explicit magnitude thresholds", {
  expect_error(grade_profile(mid_lower = -0.01, mid_upper = 0.01, magnitude_moderate = 0.03),
               "both be NULL")
  expect_error(grade_profile(magnitude_moderate = 0.03, magnitude_large = 0.06), "explicit MID")
  expect_error(grade_profile(mid_lower = -0.01, mid_upper = 0.02,
                             magnitude_moderate = 0.015, magnitude_large = 0.06))
  expect_error(grade_profile(mid_lower = -0.01, mid_upper = 0.01,
                             magnitude_moderate = 0.03, magnitude_large = 0.03))
  p <- grade_profile(mid_lower = -0.01, mid_upper = 0.01,
                     magnitude_moderate = 0.03, magnitude_large = 0.06)
  expect_identical(c(p$magnitude_moderate, p$magnitude_large), c(0.03, 0.06))
  expect_output(print(p), "magnitude")
})

test_that("property: explicit thresholds equal to the defaults reproduce every rating", {
  set.seed(20261202)
  r <- load_grade_rules("default")
  for (it in seq_len(150)) {
    mid <- stats::runif(1, 0.005, 0.05)
    k <- sample(3:8, 1)
    yi <- stats::rnorm(k, stats::rnorm(1, 0, 6 * mid), 3 * mid)
    sei <- stats::runif(k, 0.2 * mid, 4 * mid)
    m <- analyse_meta(yi, sei, ni = rep(200, k), measure = "RD")
    dir <- sample(c("lower", "higher"), 1)
    p_def <- grade_profile("high", mid_lower = -mid, mid_upper = mid, desirable_direction = dir)
    p_usr <- grade_profile("high", mid_lower = -mid, mid_upper = mid, desirable_direction = dir,
                           magnitude_moderate = 2.5 * mid, magnitude_large = 5 * mid)
    a <- rate_grade_outcome(m, p_def, rules = r)
    b <- rate_grade_outcome(m, p_usr, rules = r)
    expect_identical(a[c("certainty", "statement_key", "magnitude", "target_zone", "domains",
                         "imprecision_reason")],
                     b[c("certainty", "statement_key", "magnitude", "target_zone", "domains",
                         "imprecision_reason")])
    expect_true(a$magnitude_thresholds$is_default)
    expect_false(b$magnitude_thresholds$is_default)
    expect_gt(length(a$assumption_warnings), 0L)
    expect_length(b$assumption_warnings, 0L)
  }
})

test_that("default thresholds leave a visible warning and an applicability mark", {
  base <- analyse_meta(c(-0.42, -0.10, -0.35, 0.05, -0.28), c(0.21, 0.18, 0.30, 0.25, 0.16),
                       ni = c(180, 240, 90, 130, 310), measure = "RR")
  upd <- analyse_meta(c(-0.42, -0.10, -0.35, 0.05, -0.28, -0.38), c(0.21, 0.18, 0.30, 0.25, 0.16, 0.09),
                      ni = c(180, 240, 90, 130, 310, 950), measure = "RR")
  p_def <- grade_profile("moderate", baseline_risk = 0.15, mid_lower = -0.01, mid_upper = 0.01)
  p_usr <- grade_profile("moderate", baseline_risk = 0.15, mid_lower = -0.01, mid_upper = 0.01,
                         magnitude_moderate = 0.025, magnitude_large = 0.05)
  a_def <- audit_grade_update(base, upd, p_def)
  a_usr <- audit_grade_update(base, upd, p_usr)
  expect_match(a_def$prediction$assumptions$warnings, "2.5 x MID", fixed = TRUE)
  expect_identical(a_def$prediction$assumptions$magnitude_thresholds$source, "default_mid_multipliers")
  expect_true("default_magnitude_thresholds" %in% a_def$applicability$assumption_flags)
  expect_length(a_usr$prediction$assumptions$warnings, 0L)
  expect_length(a_usr$applicability$assumption_flags, 0L)
  # The mark does not move the applicability status or the verdict.
  expect_identical(a_def$applicability$status, a_usr$applicability$status)
  expect_identical(a_def$editorial_verdict, a_usr$editorial_verdict)
  expect_output(print(a_def), "assumption")

  es <- audit_grade_update(base, upd, p_def, lang = "es")
  expect_match(es$prediction$assumptions$warnings, "Umbrales de efecto moderado", fixed = TRUE)

  s <- surveil_outcome(base, n_new = c(600, 750), profile = p_def)
  expect_match(s$prediction$assumptions$warnings, "magnitude_mid_multipliers", fixed = TRUE)
  expect_true("default_magnitude_thresholds" %in% s$applicability$assumption_flags)

  r0 <- rate_grade_outcome(base, grade_profile("moderate"))
  expect_identical(r0$magnitude_thresholds$source, "default_ratio_fallback")
  expect_match(r0$assumption_warnings, "RR 0.8 small", fixed = TRUE)
  md0 <- rate_grade_outcome(analyse_meta(c(1, 2, 3), c(0.5, 0.5, 0.5), measure = "MD"), grade_profile())
  expect_identical(md0$magnitude_thresholds$source, "null_target_fixed")
})

test_that("Core GRADE 3 method reproduces the guidance's worked example (fig 4)", {
  m <- fig4_meta()
  r <- cg3_rules()
  with_mid <- rate_grade_outcome(m, grade_profile("high", mid_lower = -10, mid_upper = 10), rules = r)
  expect_identical(with_mid$domains$inconsistency, -1L)
  expect_identical(with_mid$inconsistency_reason, "core_grade3_opposite_sides_without_overlap")
  expect_equal(with_mid$inconsistency_diagnostics$opposite_share, 5 / 13)
  null_t <- rate_grade_outcome(m, grade_profile("high"), rules = r, target = "null")
  expect_identical(null_t$domains$inconsistency, 0L)
  expect_equal(null_t$inconsistency_diagnostics$opposite_share, 1 / 13)
  expect_gt(null_t$inconsistency_diagnostics$n_pairs_nonoverlap_across_threshold, 0L)
})

test_that("Core GRADE 3 method follows the overlap and threshold criteria", {
  r <- cg3_rules()
  p <- grade_profile("high")
  # Consistent studies (fig 3, top): no rate-down although tight CIs give high I2.
  cons <- analyse_meta(log(c(0.71, 0.74, 0.76, 0.73)), c(0.01, 0.01, 0.01, 0.01), measure = "RR")
  expect_gt(cons$i2, 0.5)
  expect_identical(rate_grade_outcome(cons, p, rules = r, target = "null")$domains$inconsistency, 0L)
  # Inconsistent studies (fig 3, bottom): two clear benefits, two harms.
  inc <- analyse_meta(log(c(0.40, 0.45, 1.17, 1.25)), c(0.05, 0.05, 0.05, 0.05), measure = "RR")
  expect_identical(rate_grade_outcome(inc, p, rules = r, target = "null")$domains$inconsistency, -1L)
  # Point estimates on both sides but widely overlapping CIs: no rate-down.
  wide <- analyse_meta(log(c(0.60, 0.70, 1.20, 1.30)), c(0.6, 0.6, 0.6, 0.6), measure = "RR")
  wd <- rate_grade_outcome(wide, p, rules = r, target = "null")
  expect_identical(wd$inconsistency_diagnostics$n_pairs_nonoverlap, 0L)
  expect_identical(wd$domains$inconsistency, 0L)
  # max_downgrade = 0 disables the domain.
  r0 <- r; r0$inconsistency$max_downgrade <- 0L
  expect_identical(rate_grade_outcome(inc, p, rules = r0, target = "null")$domains$inconsistency, 0L)
})

test_that("property: Core GRADE 3 never rates down twice and is order and sign invariant", {
  set.seed(31)
  # Allow two levels so that the property tests the method's own one-level cap.
  r <- cg3_rules("oncology")
  r$inconsistency$max_downgrade <- 2L
  for (it in seq_len(200)) {
    k <- sample(3:9, 1)
    yi <- stats::rnorm(k, stats::rnorm(1, 0, 0.3), stats::runif(1, 0.01, 0.6))
    sei <- stats::runif(k, 0.02, 0.4)
    measure <- sample(c("RR", "SMD"), 1)
    m <- analyse_meta(yi, sei, measure = measure)
    prof <- if (measure == "RR") grade_profile("high", baseline_risk = 0.2) else grade_profile("high")
    a <- rate_grade_outcome(m, prof, rules = r)
    d <- a$inconsistency_diagnostics
    expect_true(a$domains$inconsistency %in% c(0L, -1L))
    expect_identical(a$domains$inconsistency == -1L,
                     d$n_pairs_nonoverlap_across_threshold >= 1L && d$opposite_share >= d$min_opposite_share)
    perm <- sample.int(k)
    b <- rate_grade_outcome(analyse_meta(yi[perm], sei[perm], measure = measure), prof, rules = r)
    expect_identical(b$domains$inconsistency, a$domains$inconsistency)
    if (measure == "SMD") {
      flip <- rate_grade_outcome(analyse_meta(-yi, sei, measure = "SMD"),
                                 grade_profile("high", desirable_direction = "higher"), rules = r)
      expect_identical(flip$domains$inconsistency, a$domains$inconsistency)
      expect_identical(flip$inconsistency_diagnostics$n_pairs_nonoverlap, d$n_pairs_nonoverlap)
    }
  }
})

test_that("Core GRADE 3 method works in audits and is refused by quadrature", {
  base <- analyse_meta(log(c(0.40, 0.45, 0.50)), c(0.05, 0.05, 0.06), ni = c(400, 380, 300), measure = "RR")
  upd <- analyse_meta(log(c(0.40, 0.45, 0.50, 1.17, 1.25)), c(0.05, 0.05, 0.06, 0.05, 0.05),
                      ni = c(400, 380, 300, 500, 450), measure = "RR")
  r <- cg3_rules()
  a <- audit_grade_update(base, upd, grade_profile("high"), rules = r, target = "null")
  expect_identical(a$domains_updated$inconsistency, -1L)
  expect_identical(a$prediction$assumptions$inconsistency_method, "core_grade3")
  expect_true(any(grepl("Core GRADE 3", a$rule_trace, fixed = TRUE)))
  a_es <- audit_grade_update(base, upd, grade_profile("high"), rules = r, target = "null", lang = "es")
  expect_true(any(grepl("criterios de Core GRADE 3", a_es$rule_trace, fixed = TRUE)))

  expect_error(surveil_outcome(base, n_new = c(300, 400), profile = grade_profile("high"), rules = r),
               "only carry pooled summaries")
  expect_error(
    gradetrige:::evaluate_grade_states(c(0, 0), c(-1, -1), c(1, 1), c(NA, NA), c(NA, NA), c(0, 0),
                                       c(100, 100), c(0, 0), "SMD", grade_profile(), r),
    "only carry pooled summaries"
  )
  expect_error(
    gradetrige:::evaluate_grade_states(0, -1, 1, NA, NA, 0, 100, 0, "SMD", grade_profile(), r),
    "study-level"
  )
})

test_that("every bundled profile caps inconsistency at one level", {
  # Core GRADE 3 (p. 5-6): rating down twice for inconsistency is
  # "sufficiently unusual that it need not concern users of Core GRADE".
  m <- analyse_meta(c(-0.9, 0.8, -1.0, 0.9, -0.1), c(0.08, 0.08, 0.08, 0.08, 0.08), measure = "SMD")
  p <- grade_profile("high")
  for (id in list_grade_profiles()) {
    r <- load_grade_rules(id)
    expect_identical(r$inconsistency$max_downgrade, 1L, info = id)
    expect_identical(rate_grade_outcome(m, p, rules = r)$domains$inconsistency, -1L, info = id)
  }
  # The two-level rule still works when a user allows it explicitly.
  custom <- load_grade_rules("oncology")
  custom$inconsistency$max_downgrade <- 2L
  expect_identical(rate_grade_outcome(m, p, rules = custom)$domains$inconsistency, -2L)
})

test_that("core_grade3 rates down a trivial pooled estimate flanked by important benefit and harm", {
  r <- load_grade_rules("default")
  r$inconsistency$method <- "core_grade3"
  prof <- grade_profile(mid_lower = -0.24, mid_upper = 0.24, desirable_direction = "higher")
  m <- analyse_meta(yi = c(-0.8, -0.7, 0.7, 0.8), sei = rep(0.05, 4), ni = rep(200, 4),
                    measure = "SMD")
  x <- rate_grade_outcome(m, profile = prof, rules = r)
  expect_true(x$inconsistency_diagnostics$rate_down)
  expect_identical(x$inconsistency_diagnostics$n_pairs_nonoverlap_across_threshold, 4L)
})

test_that("core_grade3 needs the non-overlapping pair to sit on different sides of the threshold", {
  r <- load_grade_rules("default")
  r$inconsistency$method <- "core_grade3"
  prof <- grade_profile(mid_lower = -0.24, mid_upper = 0.24, desirable_direction = "higher")
  # Non-overlapping pair entirely on the benefit side; the two harm-side
  # studies overlap everything else, so no pair crosses the threshold.
  m <- analyse_meta(yi = c(0.5, 1.5, -0.3, -0.3), sei = c(0.05, 0.05, 1, 1), ni = rep(200, 4),
                    measure = "SMD")
  x <- rate_grade_outcome(m, profile = prof, rules = r)
  expect_gt(x$inconsistency_diagnostics$n_pairs_nonoverlap, 0L)
  expect_identical(x$inconsistency_diagnostics$n_pairs_nonoverlap_across_threshold, 0L)
  expect_false(x$inconsistency_diagnostics$rate_down)
})

test_that("core_grade3 uses ci_level when comparing study intervals", {
  r <- load_grade_rules("default")
  r$inconsistency$method <- "core_grade3"
  prof <- grade_profile(mid_lower = -0.24, mid_upper = 0.24, desirable_direction = "higher")
  # Gap of 0.6 with sei 0.15: separate at 90% (z = 1.64) but overlap at 99.9% (z = 3.29).
  m <- analyse_meta(yi = c(0.5, -0.1, 0.5, -0.1), sei = rep(0.15, 4), ni = rep(200, 4),
                    measure = "SMD")
  r$inconsistency$core_grade3$ci_level <- 0.90
  lo <- rate_grade_outcome(m, profile = prof, rules = r)$inconsistency_diagnostics
  r$inconsistency$core_grade3$ci_level <- 0.999
  hi <- rate_grade_outcome(m, profile = prof, rules = r)$inconsistency_diagnostics
  expect_gt(lo$n_pairs_nonoverlap, 0L)
  expect_identical(hi$n_pairs_nonoverlap, 0L)
})

test_that("schema 1.0.0 specifications keep the i2_pi method and load whatever their large_effect_rr", {
  sp <- yaml::read_yaml(system.file("rules", "profile_default.yaml", package = "gradetrige"))
  sp$magnitude_ratio_fallback <- NULL
  sp$magnitude_mid_multipliers <- NULL
  sp$inconsistency$method <- NULL
  sp$inconsistency$core_grade3 <- NULL
  sp$schema_version <- "1.0.0"
  for (v in c(0.5, 0.8)) {
    sp$imprecision$large_effect_rr <- v
    old <- suppressWarnings(validate_grade_rules(sp))
    expect_identical(old$inconsistency$method, "i2_pi")
    expect_identical(old$magnitude_ratio_fallback$mid_rr, 0.80)
    expect_identical(old$magnitude_ratio_fallback$large_rr, 0.50)
  }
})

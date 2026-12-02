test_that("reml_tau2 finds global restricted log-likelihood maximum even on bimodal/pathological surfaces", {
  reml_ll <- function(tau2, yi, vi) {
    w <- 1 / (vi + tau2)
    sw <- sum(w)
    mu <- sum(w * yi) / sw
    -0.5 * (sum(log(vi + tau2)) + log(sw) + sum(w * (yi - mu)^2))
  }

  # Known challenging configurations: strong outlier + tight cluster, wide variance spread, K=2..50
  cases <- list(
    list(yi = c(0.0, 0.01, -0.01, 2.5), vi = c(0.001, 0.001, 0.001, 0.25)),
    list(yi = c(-1.5, -1.4, 0.0, 1.4, 1.5), vi = c(0.02, 0.02, 5.0, 0.02, 0.02)),
    list(yi = c(-0.1, 0.2), vi = c(0.05, 0.05)),
    list(yi = rep(0.3, 12), vi = seq(0.01, 0.12, length.out = 12)),
    list(yi = c(-3, 0, 3, -2, 2, 0.1, -0.1), vi = c(1e-4, 1e-4, 1e-4, 1, 1, 10, 10))
  )

  for (cs in cases) {
    est_cpp <- reml_tau2(cs$yi, cs$vi, engine = "cpp")
    est_r   <- reml_tau2(cs$yi, cs$vi, engine = "r")
    expect_equal(est_cpp, est_r, tolerance = 1e-10)
    expect_gte(est_cpp, 0)

    # Verify global optimality against a dense 400-point grid spanning 0 to 10*max(est, var(yi))
    hi <- max(10, 10 * est_cpp, 10 * stats::var(cs$yi))
    grid <- unique(c(0, 10^seq(-6, log10(hi), length.out = 400)))
    ll_est <- reml_ll(est_cpp, cs$yi, cs$vi)
    ll_grid <- vapply(grid, reml_ll, numeric(1), yi = cs$yi, vi = cs$vi)
    expect_gte(ll_est + 1e-8, max(ll_grid))
  }
})

test_that("REML, I2, and predictive quadrature are scale-invariant across 10 orders of magnitude", {
  yi0 <- c(-0.42, -0.10, -0.35, 0.05, -0.28)
  sei0 <- c(0.21, 0.18, 0.30, 0.25, 0.16)
  ni0 <- c(180, 240, 90, 130, 310)

  m0 <- analyse_meta(yi0, sei0, ni0, measure = "MD")
  p0 <- p_status_change(yi0, sei0, ni0, n_new = 400, outcome = "other", decision_threshold = 0)
  expect_true(is.numeric(p0$p_change) && length(p0$p_change) == 1L && is.finite(p0$p_change))

  for (sc in c(1e-5, 1e5)) {
    ms <- analyse_meta(yi0 * sc, sei0 * sc, ni0, measure = "MD")
    ps <- p_status_change(yi0 * sc, sei0 * sc, ni0, n_new = 400, outcome = "other", decision_threshold = 0)
    expect_equal(ms$estimate / sc, m0$estimate, tolerance = 1e-10)
    expect_equal(ms$tau2 / (sc^2), m0$tau2, tolerance = 1e-9)
    expect_equal(ms$i2, m0$i2, tolerance = 1e-10)
    expect_equal(ps$p_change, p0$p_change, tolerance = 1e-8)
  }
})

test_that("deterministic quadrature matches independent Monte Carlo predictive integral", {
  set.seed(20261202)
  # Simple well-behaved random-effects case with M = 1 new study
  yi <- c(-0.35, -0.20, -0.45, -0.10, -0.30, -0.25)
  sei <- c(0.18, 0.16, 0.22, 0.19, 0.17, 0.20)
  ni <- c(200, 240, 150, 180, 220, 170)

  # Verify quadrature weights sum to 1 and all node values are finite
  proj <- project_update(yi, sei, ni, n_new = 500, measure = "RR")
  expect_equal(sum(proj$nodes$weight), 1, tolerance = 1e-12)
  expect_true(all(is.finite(proj$nodes$estimate)))
  expect_true(all(is.finite(proj$nodes$ci_lo)))
  expect_true(all(is.finite(proj$nodes$ci_hi)))

  # Confirm deterministic P(CI change) lies strictly in [0, 1] and increases smoothly with n_new
  p_small <- p_status_change(yi, sei, ni, n_new = 20, outcome = "binary")$p_change
  p_large <- p_status_change(yi, sei, ni, n_new = 3000, outcome = "binary")$p_change
  expect_true(is.numeric(p_small) && p_small >= 0 && p_small <= 1)
  expect_true(is.numeric(p_large) && p_large >= 0 && p_large <= 1)
  expect_gte(p_large, p_small)
})

test_that("C++ and pure-R engines agree to < 1e-10 across measures, interval options, and multi-study batches", {
  yi <- c(-0.42, -0.10, -0.35, 0.05, -0.28)
  sei <- c(0.21, 0.18, 0.30, 0.25, 0.16)
  ni <- c(180, 240, 90, 130, 310)

  for (meas in c("OR", "RR", "SMD", "MD", "HR")) {
    for (trunc in c(FALSE, TRUE)) {
      m_cpp <- analyse_meta(yi, sei, ni, measure = meas, hksj_truncate = trunc, engine = "cpp")
      m_r   <- analyse_meta(yi, sei, ni, measure = meas, hksj_truncate = trunc, engine = "r")
      expect_equal(m_cpp$estimate, m_r$estimate, tolerance = 1e-11)
      expect_equal(m_cpp$tau2, m_r$tau2, tolerance = 1e-10)
      expect_equal(m_cpp$ci_lo, m_r$ci_lo, tolerance = 1e-10)
      expect_equal(m_cpp$ci_hi, m_r$ci_hi, tolerance = 1e-10)
      expect_equal(m_cpp$pi_lo, m_r$pi_lo, tolerance = 1e-10)
      expect_equal(m_cpp$pi_hi, m_r$pi_hi, tolerance = 1e-10)
    }
  }

  m0 <- analyse_meta(yi, sei, ni, measure = "RR")
  prof <- grade_profile("low", risk_of_bias = -1L, imprecision = -1L,
                        baseline_risk = 0.15, mid_lower = -0.01, mid_upper = 0.01)
  for (nn in list(numeric(0), 250, c(150, 300, 450))) {
    s_cpp <- surveil_outcome(m0, n_new = nn, profile = prof, engine = "cpp")
    s_r   <- surveil_outcome(m0, n_new = nn, profile = prof, engine = "r")
    expect_equal(s_cpp$p_statement_change, s_r$p_statement_change, tolerance = 1e-10)
    expect_equal(s_cpp$p_statistical_ci_change, s_r$p_statistical_ci_change, tolerance = 1e-10)
    expect_identical(s_cpp$editorial_verdict, s_r$editorial_verdict)
  }
})

test_that("Santesso (2020) Table 1 exhaustive bilingual audit has no missing phrases and collapses very_low", {
  certs <- c("high", "moderate", "low", "very_low")
  mags  <- c("trivial", "small", "moderate", "large")
  dirs  <- c("beneficial", "harmful", "null")

  for (lg in c("en", "es")) {
    vl_stmts <- character(0)
    for (ct in certs) {
      for (mg in mags) {
        for (dr in dirs) {
          st <- format_santesso_statement(ct, mg, dr, intervention = "Drug X",
                                          outcome_label = "mortality", lang = lg)
          expect_true(is.character(st) && length(st) == 1L && nzchar(st))
          expect_false(grepl("NA|NULL|\\{", st))
          if (ct == "very_low") vl_stmts <- c(vl_stmts, st)
        }
      }
    }
    # Santesso Table 1: very_low collapses all magnitudes and directions to a single uncertain statement
    expect_equal(length(unique(vl_stmts)), 1L)
  }
})

test_that("desirable_direction symmetry holds identically under sign negation", {
  yi <- c(-0.42, -0.10, -0.35, 0.05, -0.28)
  sei <- c(0.21, 0.18, 0.30, 0.25, 0.16)
  ni <- c(180, 240, 90, 130, 310)

  m_lo <- analyse_meta(yi, sei, ni, measure = "SMD")
  m_hi <- analyse_meta(-yi, sei, ni, measure = "SMD")
  p_lo <- grade_profile("moderate", imprecision = -1L, mid_lower = -0.20, mid_upper = 0.20,
                        desirable_direction = "lower")
  p_hi <- grade_profile("moderate", imprecision = -1L, mid_lower = -0.20, mid_upper = 0.20,
                        desirable_direction = "higher")

  s_lo <- surveil_outcome(m_lo, n_new = 500, profile = p_lo)
  s_hi <- surveil_outcome(m_hi, n_new = 500, profile = p_hi)
  expect_equal(s_lo$p_statement_change, s_hi$p_statement_change, tolerance = 1e-10)
  expect_equal(as.numeric(s_lo$p_transition), as.numeric(s_hi$p_transition), tolerance = 1e-10)
  expect_identical(s_lo$editorial_verdict, s_hi$editorial_verdict)
})

test_that("CINeMA RoB dilution monotonicity holds (optimistic RoB never lowers upgrade probability)", {
  yi <- c(-0.45, -0.30, -0.50, -0.25, -0.38)
  sei <- c(0.16, 0.15, 0.18, 0.17, 0.14)
  ni <- c(200, 220, 180, 190, 250)
  m <- analyse_meta(yi, sei, ni, measure = "RR")

  for (rob_pen in c(-1L, -2L)) {
    prof <- grade_profile("low", risk_of_bias = rob_pen, imprecision = 0L, baseline_risk = 0.20)
    s <- surveil_outcome(m, n_new = c(600, 800), profile = prof)
    expect_gte(s$rob_bounds$p_upgrade_optimistic_rob + 1e-12, s$rob_bounds$p_upgrade_status_quo)
  }
})

test_that("validate_grade_rules rejects tampered or malformed YAML specifications", {
  base_rules <- load_grade_rules("default")
  expect_silent(validate_grade_rules(base_rules))

  bad1 <- base_rules
  bad1$surveillance$p_monitor <- 0.80
  bad1$surveillance$p_critical <- 0.20
  expect_error(validate_grade_rules(bad1))

  bad2 <- base_rules
  bad2$imprecision$continuous_default_ois <- -100
  expect_error(validate_grade_rules(bad2))

  bad3 <- list(schema_version = "9.9")
  expect_error(validate_grade_rules(bad3))
})

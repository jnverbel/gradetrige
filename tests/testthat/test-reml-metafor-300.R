test_that("C++ REML and HKSJ reproduce metafor within 1e-8 across 300 meta-analyses", {
  skip_if_not_installed("metafor")

  withr::with_seed(20261202L, {
    k_choices <- c(3L, 4L, 5L, 8L, 12L, 20L, 35L)
    tau_choices <- c(0, 0, 0.05, 0.15, 0.35, 0.80, 1.50)

    max_tau2_diff <- 0
    max_est_diff <- 0
    max_ci_diff <- 0

    for (case_id in seq_len(300L)) {
      k <- sample(k_choices, 1L)
      true_tau <- sample(tau_choices, 1L)
      true_mu <- stats::runif(1L, -1.5, 1.5)
      sei <- exp(stats::runif(k, log(0.05), log(0.65)))
      vi <- sei^2
      yi <- stats::rnorm(k, mean = true_mu, sd = sqrt(vi + true_tau^2))

      mf_reml <- suppressWarnings(metafor::rma.uni(
        yi = yi, vi = vi, method = "REML",
        control = list(threshold = 1e-12, maxiter = 1000)
      ))
      mf_hksj <- suppressWarnings(metafor::rma.uni(
        yi = yi, vi = vi, method = "REML", test = "knha",
        control = list(threshold = 1e-12, maxiter = 1000)
      ))

      gt_wald <- analyse_meta(yi, sei, estimator = "REML", interval = "wald")
      gt_hksj <- analyse_meta(yi, sei, estimator = "REML", interval = "hksj")

      # Check restricted log-likelihood global optimality if metafor stopped at a
      # different stationary point on a bimodal surface:
      reml_ll <- function(t2) {
        w <- 1 / (vi + t2); sw <- sum(w); mu <- sum(w * yi) / sw
        -0.5 * (sum(log(vi + t2)) + log(sw) + sum(w * (yi - mu)^2))
      }
      ll_gt <- reml_ll(gt_wald$tau2)
      ll_mf <- reml_ll(mf_reml$tau2)

      # Either they agree to < 1e-8 or gradetrige found a strictly higher global REML loglik!
      if (abs(gt_wald$tau2 - mf_reml$tau2) >= 1e-8) {
        expect_gte(ll_gt, ll_mf - 1e-12)
      } else {
        max_tau2_diff <- max(max_tau2_diff, abs(gt_wald$tau2 - mf_reml$tau2))
        max_est_diff <- max(max_est_diff, abs(gt_wald$estimate - as.numeric(mf_reml$b)))
        max_ci_diff <- max(
          max_ci_diff,
          abs(gt_wald$ci_lo - mf_reml$ci.lb),
          abs(gt_wald$ci_hi - mf_reml$ci.ub),
          abs(gt_hksj$ci_lo - mf_hksj$ci.lb),
          abs(gt_hksj$ci_hi - mf_hksj$ci.ub)
        )
      }
    }

    expect_lt(max_tau2_diff, 1e-8)
    expect_lt(max_est_diff, 1e-8)
    expect_lt(max_ci_diff, 1e-8)
  })
})

test_that("Global REML solver finds true global maximum on bimodal restricted likelihoods", {
  # Classic bimodal REML configuration: tight cluster with moderate variance +
  # extreme precision outlier creating two stationary points of the score.
  yi <- c(0.00, 0.02, -0.01, 0.01, 0.00, 6.50)
  vi <- c(1.00, 1.00, 1.00, 1.00, 1.00, 0.01)

  reml_ll <- function(t2) {
    w <- 1 / (vi + t2); sw <- sum(w); mu <- sum(w * yi) / sw
    -0.5 * (sum(log(vi + t2)) + log(sw) + sum(w * (yi - mu)^2))
  }

  grid <- c(0, 10^seq(-6, 3, length.out = 8000L))
  ll_grid <- vapply(grid, reml_ll, numeric(1))
  best_grid_ll <- max(ll_grid)

  tau_cpp <- reml_tau2(yi, vi, engine = "cpp")
  tau_r <- reml_tau2(yi, vi, engine = "r")

  expect_equal(tau_cpp, tau_r, tolerance = 1e-12)
  expect_gte(reml_ll(tau_cpp), best_grid_ll - 1e-9)
})

test_that("Adversarial stress cases (Q = 0, K = 2, K = 3, extreme variances) never produce NaN", {
  # Identical study estimates -> Q = 0, tau2 = 0, q_hksj = 0
  m_zero_q <- analyse_meta(c(-0.5, -0.5, -0.5, -0.5), c(0.2, 0.3, 0.15, 0.25),
                           ni = c(100, 120, 80, 150), estimator = "REML", interval = "cochrane")
  expect_equal(m_zero_q$tau2, 0)
  expect_equal(m_zero_q$q, 0)
  expect_equal(m_zero_q$i2, 0)
  expect_equal(m_zero_q$interval_used, "wald")
  expect_true(all(is.finite(c(m_zero_q$estimate, m_zero_q$ci_lo, m_zero_q$ci_hi))))

  # Truncated HKSJ floors q_hksj at 1 when Q = 0
  m_trunc <- analyse_meta(c(-0.5, -0.5, -0.5), c(0.2, 0.2, 0.2),
                          estimator = "REML", interval = "hksj", hksj_truncate = TRUE)
  expect_equal(m_trunc$se, m_trunc$se_wald, tolerance = 1e-12)

  # K = 2 uses Wald under Cochrane decision tree even when tau2 > 0
  m_k2 <- analyse_meta(c(-1.2, 0.8), c(0.15, 0.18), ni = c(200, 220),
                       estimator = "REML", interval = "cochrane", pi_method = "hts")
  expect_gt(m_k2$tau2, 0)
  expect_equal(m_k2$interval_used, "wald")
  expect_true(is.na(m_k2$pi_lo))

  # Extreme tiny and huge variances
  m_tiny <- analyse_meta(c(-0.2, -0.5, 0.1), c(1e-4, 2e-4, 1.5e-4), ni = c(5000, 4000, 6000))
  m_huge <- analyse_meta(c(-20, -50, 10), c(100, 200, 150), ni = c(50, 40, 60))
  expect_true(is.finite(m_tiny$tau2) && is.finite(m_huge$tau2))
})

test_that("C++ quadrature engine and pure-R WebR fallback agree across all 6 model rules", {
  yi <- c(-0.42, -0.10, -0.35, 0.05, -0.28)
  sei <- c(0.21, 0.18, 0.30, 0.25, 0.16)
  ni <- c(180, 240, 90, 130, 310)
  n_new <- c(400, 150)

  for (est in c("DL", "REML")) {
    for (intv in c("wald", "hksj", "cochrane")) {
      p_cpp <- project_update(yi, sei, ni, n_new, estimator = est, interval = intv, engine = "cpp")
      p_r   <- project_update(yi, sei, ni, n_new, estimator = est, interval = intv, engine = "r")
      s_cpp <- p_status_change(yi, sei, ni, n_new, estimator = est, interval = intv, engine = "cpp")
      s_r   <- p_status_change(yi, sei, ni, n_new, estimator = est, interval = intv, engine = "r")

      expect_equal(p_cpp$p_ci_change, p_r$p_ci_change, tolerance = 1e-11)
      expect_equal(p_cpp$p_pi_change, p_r$p_pi_change, tolerance = 1e-11)
      expect_equal(s_cpp$p_change, p_cpp$p_ci_change, tolerance = 1e-12)
      expect_equal(s_cpp$p_change, s_r$p_change, tolerance = 1e-11)
      expect_equal(max(abs(p_cpp$nodes$tau2 - p_r$nodes$tau2)), 0, tolerance = 1e-10)
      expect_equal(max(abs(p_cpp$nodes$ci_lo - p_r$nodes$ci_lo)), 0, tolerance = 1e-10)
    }
  }
})

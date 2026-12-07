test_that("Sign-reversal symmetry holds for REML, HKSJ, quadrature, and GRADE surveillance", {
  yi <- c(-0.55, -0.12, -0.48, 0.10, -0.30)
  sei <- c(0.19, 0.15, 0.24, 0.22, 0.17)
  ni <- c(200, 260, 110, 140, 300)
  n_new <- c(450, 320)

  s_pos <- p_status_change(yi, sei, ni, n_new, decision_threshold = -0.10,
                           estimator = "REML", interval = "cochrane")
  s_neg <- p_status_change(-yi, sei, ni, n_new, decision_threshold = 0.10,
                           estimator = "REML", interval = "cochrane")

  expect_equal(s_pos$p_change, s_neg$p_change, tolerance = 1e-12)
  expect_equal(s_pos$p_pi_change, s_neg$p_pi_change, tolerance = 1e-12)
  expect_equal(s_pos$baseline$tau2, s_neg$baseline$tau2, tolerance = 1e-13)
  expect_equal(s_pos$baseline$estimate, -s_neg$baseline$estimate, tolerance = 1e-13)

  # GRADE symmetry on SMD when flipping sign + desirable_direction
  b1 <- analyse_meta(yi, sei, ni, measure = "SMD")
  b2 <- analyse_meta(-yi, sei, ni, measure = "SMD")
  p1 <- grade_profile("moderate", imprecision = -1L, desirable_direction = "lower")
  p2 <- grade_profile("moderate", imprecision = -1L, desirable_direction = "higher")

  g1 <- surveil_outcome(b1, n_new, profile = p1)
  g2 <- surveil_outcome(b2, n_new, profile = p2)
  expect_equal(g1$p_certainty, g2$p_certainty, tolerance = 1e-12)
  expect_equal(g1$p_transition, g2$p_transition, tolerance = 1e-12)
  expect_equal(g1$p_statement_change, g2$p_statement_change, tolerance = 1e-12)
})

test_that("Positive scale invariance holds across 8 orders of magnitude (strict tau2 > 0)", {
  yi <- c(-0.62, -0.15, -0.40, 0.18, -0.33)
  sei <- c(0.20, 0.16, 0.28, 0.22, 0.15)
  ni <- c(150, 210, 95, 130, 280)
  n_new <- c(500)

  ref <- p_status_change(yi, sei, ni, n_new, outcome = "other",
                         decision_threshold = -0.05,
                         estimator = "REML", interval = "cochrane")

  for (scale_c in c(1e-4, 0.037, 27.5, 1e4)) {
    scaled <- p_status_change(scale_c * yi, scale_c * sei, ni, n_new,
                              outcome = "other",
                              decision_threshold = scale_c * (-0.05),
                              estimator = "REML", interval = "cochrane")
    expect_equal(scaled$baseline$tau2, (scale_c^2) * ref$baseline$tau2, tolerance = 1e-10)
    expect_equal(scaled$baseline$i2, ref$baseline$i2, tolerance = 1e-12)
    expect_equal(scaled$baseline$interval_used, ref$baseline$interval_used)
    expect_equal(scaled$p_change, ref$p_change, tolerance = 1e-11)
    expect_equal(scaled$p_pi_change, ref$p_pi_change, tolerance = 1e-11)
  }
})

test_that("Study-order permutation invariance and probability axioms hold", {
  yi <- c(-0.42, -0.10, -0.35, 0.05, -0.28, -0.60)
  sei <- c(0.21, 0.18, 0.30, 0.25, 0.16, 0.22)
  ni <- c(180, 240, 90, 130, 310, 160)
  n_new <- c(400, 150, 280)

  perm_old <- c(4L, 1L, 6L, 2L, 5L, 3L)
  perm_new <- c(3L, 1L, 2L)

  g_orig <- surveil_outcome(
    analyse_meta(yi, sei, ni, measure = "RR"),
    n_new = n_new,
    profile = grade_profile("moderate", imprecision = -1L, baseline_risk = 0.12)
  )
  g_perm <- surveil_outcome(
    analyse_meta(yi[perm_old], sei[perm_old], ni[perm_old], measure = "RR"),
    n_new = n_new[perm_new],
    profile = grade_profile("moderate", imprecision = -1L, baseline_risk = 0.12)
  )

  expect_equal(g_orig$p_certainty, g_perm$p_certainty, tolerance = 1e-12)
  expect_equal(g_orig$p_transition, g_perm$p_transition, tolerance = 1e-12)
  expect_equal(g_orig$p_statement_change, g_perm$p_statement_change, tolerance = 1e-12)

  # Probability measure axioms
  expect_equal(sum(g_orig$projection$nodes$weight), 1, tolerance = 1e-12)
  expect_equal(sum(g_orig$p_certainty), 1, tolerance = 1e-12)
  expect_equal(sum(g_orig$p_transition), 1, tolerance = 1e-12)
  expect_true(all(g_orig$p_certainty >= 0 & g_orig$p_certainty <= 1))
  expect_true(all(g_orig$p_transition >= 0 & g_orig$p_transition <= 1))

  # Zero candidate studies -> zero change probability
  g_zero <- surveil_outcome(
    analyse_meta(yi, sei, ni, measure = "RR"),
    n_new = numeric(0),
    profile = grade_profile("moderate", imprecision = -1L, baseline_risk = 0.12)
  )
  expect_equal(g_zero$p_statistical_ci_change, 0)
  expect_equal(g_zero$p_statement_change, 0)
  expect_equal(unname(g_zero$p_transition["RETAIN"]), 1)
})

test_that("Native C++ and pure-R SHA-256 match FIPS 180-4 test vectors identically", {
  vectors <- list(
    list(input = "",
         hex = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"),
    list(input = "abc",
         hex = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"),
    list(input = "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
         hex = "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"),
    list(input = paste(rep("gradetrige-forensic-audit-block-", 10L), collapse = ""),
         hex = NULL)
  )

  for (v in vectors) {
    h_cpp <- sha256_digest(v$input)
    h_r   <- gradetrige:::sha256_raw_r(charToRaw(v$input))
    expect_equal(h_cpp, h_r)
    if (!is.null(v$hex)) {
      expect_equal(h_cpp, v$hex)
    }
  }

  tf <- withr::local_tempfile(fileext = ".txt")
  writeBin(charToRaw("abc"), tf)
  expect_equal(
    sha256_digest(tf, file = TRUE),
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
  )
})

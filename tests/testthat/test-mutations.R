# Mutation testing suite: verifies that critical mathematical and GRADE logic
# mutations are strictly detected (killed) by our verification invariants.

test_that("Mutation harness kills mathematical and GRADE logic defects", {
  yi <- c(-0.62, -0.15, -0.40, 0.18, -0.33)
  sei <- c(0.20, 0.16, 0.28, 0.22, 0.15)
  ni <- c(150, 210, 95, 130, 280)

  # Mutation 1: Replacing strict `tau2 > 0` in Cochrane's decision tree with an
  # absolute tolerance `tau2 > 1e-4` breaks positive scale invariance!
  scale_small <- 1e-4
  base_orig <- analyse_meta(yi, sei, ni, measure = "SMD")
  base_small <- analyse_meta(scale_small * yi, scale_small * sei, ni, measure = "SMD")
  expect_gt(base_orig$tau2, 0)
  expect_equal(base_orig$interval_used, base_small$interval_used)
  mutated_tree_uses_hksj <- (base_small$tau2 > 1e-4) # Mutant breaks at small scale!
  expect_false(identical(base_orig$interval_used == "hksj", mutated_tree_uses_hksj))

  # Mutation 2: Wrong HKSJ degrees of freedom / denominator (dividing by K - 2
  # or baseline k - 1 instead of K - 1) changes CI bounds beyond 1e-8 tolerance!
  K <- length(yi)
  w_re <- 1 / (sei^2 + base_orig$tau2)
  se_correct <- sqrt(sum(w_re * (yi - base_orig$estimate)^2) / ((K - 1L) * sum(w_re)))
  se_mutant  <- sqrt(sum(w_re * (yi - base_orig$estimate)^2) / ((K - 2L) * sum(w_re)))
  expect_equal(base_orig$se_hksj, se_correct, tolerance = 1e-12)
  expect_gt(abs(base_orig$se_hksj - se_mutant), 1e-3)

  # Mutation 3: Removing `require_pi_cross_threshold` in Core GRADE 3 falsely
  # downgrades consistent-direction high-I2 meta-analyses!
  consistent_dir <- analyse_meta(
    yi = c(-0.90, -1.10, -0.75, -1.25, -0.85, -1.05),
    sei = c(0.04, 0.04, 0.04, 0.04, 0.04, 0.04),
    ni = rep(600, 6),
    measure = "SMD"
  )
  rules_true <- load_grade_rules("default")
  rules_mutant <- rules_true
  rules_mutant$inconsistency$require_pi_cross_threshold <- FALSE

  aud_true <- audit_grade_update(
    consistent_dir, consistent_dir,
    profile = grade_profile("high", mid_lower = -0.20, mid_upper = 0.20),
    rules = rules_true
  )
  aud_mutant <- audit_grade_update(
    consistent_dir, consistent_dir,
    profile = grade_profile("high", mid_lower = -0.20, mid_upper = 0.20),
    rules = rules_mutant
  )
  expect_equal(aud_true$domains_updated$inconsistency, 0L)
  expect_lt(aud_mutant$domains_updated$inconsistency, 0L) # Mutant killed!

  # Mutation 4: Weakening OR CI-ratio threshold (e.g. 10.0 instead of 2.5) fails
  # Core GRADE 2 / GRADE 34 Box 5 imprecision check!
  small_large_or <- analyse_meta(
    yi = c(log(0.25), log(0.30), log(0.28)),
    sei = c(0.45, 0.50, 0.48),
    ni = c(40, 35, 45),
    measure = "OR"
  )
  rules_or_mut <- rules_true
  rules_or_mut$imprecision$or_ci_ratio_two_levels <- 50.0
  aud_or_true <- rate_grade_outcome(
    small_large_or,
    profile = grade_profile("high", baseline_risk = 0.20),
    rules = rules_true, target = "null"
  )
  aud_or_mut <- rate_grade_outcome(
    small_large_or,
    profile = grade_profile("high", baseline_risk = 0.20),
    rules = rules_or_mut, target = "null"
  )
  expect_equal(aud_or_true$domains$imprecision, -2L)
  expect_gt(aud_or_mut$domains$imprecision, -2L) # Mutant killed!

  # Mutation 5: Using raw unnormalized quadrature weights breaks probability sum = 1
  # when discordant tail mass lies outside [-4*scale*sd, +4*scale*sd]!
  proj <- project_update(yi, sei, ni, n_new = c(300, 400), measure = "OR")
  expect_equal(sum(proj$nodes$weight), 1, tolerance = 1e-14)
  expect_gt(abs(1 - sum(proj$nodes$raw_weight)), 1e-8)
})

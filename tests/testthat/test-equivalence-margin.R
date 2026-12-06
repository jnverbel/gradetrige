# Null threshold plus equivalence zone (Siemieniuk et al., BMJ 2020;370:m2980):
# "if the entire 95% credible interval was within 2% of the null effect, we
# would not rate down for imprecision".

meta_rr <- function(rr, se = 0.03, k = 4L) {
  analyse_meta(yi = rep(log(rr), k), sei = rep(se, k), ni = rep(5000, k), measure = "RR")
}

test_that("a CI inside the equivalence zone is not rated down and states little or no difference", {
  m <- meta_rr(1.00)
  ci_rd <- 0.13 * (exp(c(m$ci_lo, m$ci_hi)) - 1)
  expect_true(all(abs(ci_rd) < 0.02))

  with_zone <- rate_grade_outcome(
    m, grade_profile("high", baseline_risk = 0.13, equivalence_margin = 0.02), target = "null"
  )
  expect_identical(with_zone$domains$imprecision, 0L)
  expect_identical(with_zone$imprecision_reason, "ci_within_equivalence_zone")
  expect_identical(with_zone$target_zone, "little_or_no_difference")
  expect_identical(with_zone$certainty, "high")

  without_zone <- rate_grade_outcome(m, grade_profile("high", baseline_risk = 0.13), target = "null")
  expect_identical(without_zone$domains$imprecision, -1L)
  expect_identical(without_zone$imprecision_reason, "ci_crosses_null")
})

test_that("a CI that leaves the zone on either side is rated as under the plain null target", {
  for (rr in c(0.80, 1.25)) {
    m <- meta_rr(rr, se = 0.12)
    ci_rd <- 0.13 * (exp(c(m$ci_lo, m$ci_hi)) - 1)
    expect_true(any(abs(ci_rd) > 0.02))
    a <- rate_grade_outcome(m, grade_profile("high", baseline_risk = 0.13, equivalence_margin = 0.02),
                            target = "null")
    b <- rate_grade_outcome(m, grade_profile("high", baseline_risk = 0.13), target = "null")
    expect_identical(a$domains$imprecision, b$domains$imprecision)
    expect_identical(a$imprecision_reason, b$imprecision_reason)
    expect_identical(a$target_zone, b$target_zone)
  }
})

test_that("only one bound inside the zone is not enough", {
  m <- meta_rr(1.10, se = 0.10)
  ci_rd <- 0.13 * (exp(c(m$ci_lo, m$ci_hi)) - 1)
  expect_true(ci_rd[1] > -0.02 && ci_rd[1] < 0 && ci_rd[2] > 0.02)
  r <- rate_grade_outcome(m, grade_profile("high", baseline_risk = 0.13, equivalence_margin = 0.02),
                          target = "null")
  expect_false(identical(r$imprecision_reason, "ci_within_equivalence_zone"))
  expect_identical(r$domains$imprecision, -1L)
})

test_that("the margin is refused where it has no meaning", {
  m <- meta_rr(1.00)
  p <- grade_profile("high", baseline_risk = 0.13, equivalence_margin = 0.02)
  expect_error(rate_grade_outcome(m, p, target = "auto"), "only under the null target")
  expect_error(rate_grade_outcome(m, p, target = "mid"), "only under the null target")
  expect_error(
    rate_grade_outcome(m, grade_profile("high", equivalence_margin = 0.02), target = "null"),
    "needs `baseline_risk`"
  )
  expect_error(grade_profile("high", equivalence_margin = 0), "equivalence_margin")
  expect_error(grade_profile("high", equivalence_margin = -0.02), "equivalence_margin")
})

test_that("the Spanish audit trace explains the equivalence decision", {
  m <- meta_rr(1.00)
  a <- audit_grade_update(m, m, grade_profile("high", baseline_risk = 0.13, equivalence_margin = 0.02),
                          target = "null", lang = "es")
  expect_match(paste(a$rule_trace, collapse = " "), "zona de equivalencia")
})

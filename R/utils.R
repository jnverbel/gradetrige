RATIO_MEASURES <- c("RR", "OR", "HR", "IRR", "ROM")
DIFF_MEASURES  <- c("MD", "SMD", "RD")
SUPPORTED_MEASURES <- c(RATIO_MEASURES, DIFF_MEASURES)
BINARY_MEASURES <- c("RR", "OR", "RD")
GRADE_TIERS <- c("very_low", "low", "moderate", "high")
CERTAINTY_TIERS <- c(GRADE_TIERS, "ungraded")
INCONSISTENCY_METHODS <- c("i2_pi", "core_grade3")

# Values filled in for rule specifications written before schema 1.1.0. They
# reproduce the thresholds that were hard-coded in the engine up to 0.1.0 and
# have no source in GRADE guidance (see inst/rules/profile_default.yaml).
DEFAULT_RULE_SECTIONS <- list(
  core_grade3 = list(ci_level = 0.95, min_opposite_share = 0.3333),
  magnitude_mid_multipliers = list(moderate = 2.5, large = 5.0),
  magnitude_ratio_fallback = list(mid_rr = 0.80, large_rr = 0.50)
)

is_ratio_measure <- function(measure) {
  measure %in% RATIO_MEASURES
}

check_measure <- function(measure) {
  if (!is.character(measure) || length(measure) != 1L || is.na(measure) ||
      !(measure %in% SUPPORTED_MEASURES)) {
    stop(sprintf(
      "`measure` must be a supported comparative measure (%s).",
      paste(SUPPORTED_MEASURES, collapse = ", ")
    ), call. = FALSE)
  }
  measure
}

check_logical_scalar <- function(x, name) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    stop(sprintf("`%s` must be TRUE or FALSE.", name), call. = FALSE)
  }
  x
}

check_scalar_number <- function(x, name, lower = -Inf, upper = Inf,
                                strict_lower = FALSE, strict_upper = FALSE) {
  if (!is.numeric(x) || length(x) != 1L || is.na(x) || !is.finite(x)) {
    stop(sprintf("`%s` must be a single finite number.", name), call. = FALSE)
  }
  if (strict_lower && x <= lower) {
    stop(sprintf("`%s` must be strictly greater than %s.", name, format(lower)),
         call. = FALSE)
  }
  if (!strict_lower && x < lower) {
    stop(sprintf("`%s` must be at least %s.", name, format(lower)),
         call. = FALSE)
  }
  if (strict_upper && x >= upper) {
    stop(sprintf("`%s` must be strictly less than %s.", name, format(upper)),
         call. = FALSE)
  }
  if (!strict_upper && x > upper) {
    stop(sprintf("`%s` must be at most %s.", name, format(upper)),
         call. = FALSE)
  }
  as.double(x)
}

check_whole_number <- function(x, name, min_val = 0L, max_val = Inf) {
  val <- check_scalar_number(x, name, lower = min_val, upper = max_val)
  if (abs(val - round(val)) > 1e-8) {
    stop(sprintf("`%s` must be a whole number.", name), call. = FALSE)
  }
  as.integer(round(val))
}

check_study_vector <- function(x, name, lower = -Inf, strict_lower = FALSE) {
  if (!is.numeric(x) || length(x) == 0L || anyNA(x) || any(!is.finite(x))) {
    stop(sprintf("`%s` must be a non-empty numeric vector of finite values.", name),
         call. = FALSE)
  }
  if (strict_lower && any(x <= lower)) {
    stop(sprintf("`%s` must be strictly greater than %s.", name, format(lower)),
         call. = FALSE)
  }
  if (!strict_lower && any(x < lower)) {
    stop(sprintf("`%s` must be at least %s.", name, format(lower)), call. = FALSE)
  }
  as.double(x)
}

encode_estimator <- function(estimator) {
  switch(estimator, DL = 0L, REML = 1L)
}

encode_interval <- function(interval) {
  switch(interval, wald = 0L, hksj = 1L, cochrane = 2L)
}

encode_pi_method <- function(pi_method) {
  switch(pi_method, revman = 0L, hts = 1L)
}

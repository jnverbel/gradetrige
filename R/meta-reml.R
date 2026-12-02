#' Global Restricted Maximum Likelihood Estimate of Heterogeneity Variance
#'
#' Computes the global maximiser of the restricted log-likelihood over
#' non-negative between-study variances (`tau2 >= 0`). Because the restricted
#' likelihood can exhibit multiple local maxima when an outlying study is
#' present, the derivative is scanned across a scale-free grid of multiples of
#' the typical within-study variance, every sign change from positive to
#' negative is refined via the Illinois variant of regula falsi, and the
#' stationary point (including zero when the boundary derivative is
#' non-positive) achieving the highest restricted log-likelihood is returned.
#'
#' @param yi Numeric vector of study effect estimates on the analysis scale
#'   (at least two studies).
#' @param vi Numeric vector of strictly positive within-study sampling variances
#'   of the same length as `yi`.
#' @param engine Execution backend: `"auto"` (default: compiled C++ when loaded,
#'   pure-R fallback otherwise), `"cpp"`, or `"r"`.
#'
#' @return Single non-negative numeric value giving the global REML estimate of
#'   between-study variance.
#' @export
#'
#' @examples
#' reml_tau2(
#'   yi = c(-0.85, -0.10, -0.55, 0.25, -0.40),
#'   vi = c(0.18, 0.15, 0.22, 0.19, 0.14)^2
#' )
reml_tau2 <- function(yi, vi, engine = c("auto", "cpp", "r")) {
  yi <- check_study_vector(yi, "yi")
  vi <- check_study_vector(vi, "vi", lower = 0, strict_lower = TRUE)
  if (length(yi) < 2L) {
    stop("`yi` must contain at least two studies.", call. = FALSE)
  }
  if (length(vi) != length(yi)) {
    stop("`yi` and `vi` must have the same length.", call. = FALSE)
  }
  if (use_cpp_engine(engine)) {
    cpp_reml_tau2(yi, vi)
  } else {
    reml_tau2_r(yi, vi)
  }
}

#' Fit a Random-Effects Meta-Analysis under REML and Cochrane's Interval Rule
#'
#' Evaluates an observed random-effects meta-analysis, returning the pooled
#' estimate, confidence interval, heterogeneity metrics (`tau2`, `q`, `i2`),
#' Hartung-Knapp-Sidik-Jonkman variance factor (`q_hksj`), and prediction
#' interval needed for downstream GRADE certainty audits.
#'
#' @param yi Numeric vector of study effect estimates on the analysis scale
#'   (at least two studies).
#' @param sei Numeric vector of strictly positive study standard errors.
#' @param ni Optional numeric vector of study participant counts (`>= 2`).
#' @param measure Comparative effect measure (`"RR"`, `"OR"`, `"HR"`, `"IRR"`,
#'   `"ROM"`, `"MD"`, `"SMD"`, or `"RD"`). Defaults to `"OR"`.
#' @param decision_threshold Decision boundary on the analysis scale (`0` by
#'   default).
#' @param estimator Between-study variance estimator: `"REML"` (default) or
#'   `"DL"` (DerSimonian-Laird).
#' @param interval Confidence interval rule: `"cochrane"` (default decision
#'   tree: HKSJ when `tau2 > 0` strictly and `k > 2`, Wald otherwise), `"hksj"`,
#'   or `"wald"`.
#' @param alpha Two-sided significance level in `(0, 1)`. Defaults to `0.05`.
#' @param hksj_truncate Logical scalar (default `FALSE`): whether to truncate
#'   the HKSJ variance factor below at `1` (`max(1, q_hksj)`). RevMan does not
#'   truncate.
#' @param pi_method Prediction interval convention: `"revman"` (default: matches
#'   RevMan, applying the active interval's critical multiplier and standard
#'   error to `sqrt(tau2 + se^2)`) or `"hts"` (`t` quantile on `k - 2` degrees
#'   of freedom when `k >= 3`, `NA` for `k == 2`).
#' @param engine Execution backend: `"auto"` (default), `"cpp"`, or `"r"`.
#'
#' @return An object of class `"gradetrige_meta"`.
#' @export
#'
#' @examples
#' analyse_meta(
#'   yi = c(-0.85, -0.10, -0.55, 0.25, -0.40),
#'   sei = c(0.18, 0.15, 0.22, 0.19, 0.14),
#'   ni = c(180, 240, 90, 130, 310),
#'   measure = "OR"
#' )
analyse_meta <- function(yi,
                         sei,
                         ni = NULL,
                         measure = "OR",
                         decision_threshold = 0,
                         estimator = c("REML", "DL"),
                         interval = c("cochrane", "hksj", "wald"),
                         alpha = 0.05,
                         hksj_truncate = FALSE,
                         pi_method = c("revman", "hts"),
                         engine = c("auto", "cpp", "r")) {
  yi <- check_study_vector(yi, "yi")
  sei <- check_study_vector(sei, "sei", lower = 0, strict_lower = TRUE)
  k <- length(yi)
  if (k < 2L) {
    stop("At least two studies are required.", call. = FALSE)
  }
  if (length(sei) != k) {
    stop("`yi` and `sei` must have the same length.", call. = FALSE)
  }
  if (!is.null(ni)) {
    ni <- check_study_vector(ni, "ni", lower = 2)
    if (length(ni) != k) {
      stop("`ni` must have the same length as `yi`.", call. = FALSE)
    }
    n_total <- sum(ni)
  } else {
    n_total <- NA_real_
  }
  measure <- check_measure(measure)
  decision_threshold <- check_scalar_number(decision_threshold, "decision_threshold")
  estimator <- match.arg(estimator)
  interval <- match.arg(interval)
  alpha <- check_scalar_number(alpha, "alpha", lower = 0, upper = 1,
                               strict_lower = TRUE, strict_upper = TRUE)
  hksj_truncate <- check_logical_scalar(hksj_truncate, "hksj_truncate")
  pi_method <- match.arg(pi_method)
  engine <- match.arg(engine)

  vi <- sei^2
  if (use_cpp_engine(engine)) {
    res <- cpp_analyse_meta(
      yi = yi,
      vi = vi,
      estimator_code = encode_estimator(estimator),
      interval_code = encode_interval(interval),
      alpha = alpha,
      hksj_truncate = hksj_truncate,
      pi_mode = encode_pi_method(pi_method)
    )
  } else {
    res <- analyse_meta_r(
      yi = yi,
      vi = vi,
      estimator_code = encode_estimator(estimator),
      interval_code = encode_interval(interval),
      alpha = alpha,
      hksj_truncate = hksj_truncate,
      pi_mode = encode_pi_method(pi_method)
    )
  }

  excludes_ci <- (res$ci_lo > decision_threshold) || (res$ci_hi < decision_threshold)
  excludes_pi <- if (is.finite(res$pi_lo) && is.finite(res$pi_hi)) {
    (res$pi_lo > decision_threshold) || (res$pi_hi < decision_threshold)
  } else {
    NA
  }

  studies_df <- data.frame(
    yi = yi,
    sei = sei,
    vi = vi,
    ni = if (is.null(ni)) rep(NA_real_, k) else ni
  )

  structure(
    list(
      estimate = res$estimate,
      se = res$se,
      se_wald = res$se_wald,
      se_hksj = res$se_hksj,
      ci_lo = res$ci_lo,
      ci_hi = res$ci_hi,
      tau2 = res$tau2,
      q = res$q,
      i2 = res$i2,
      q_hksj = res$q_hksj,
      pi_lo = res$pi_lo,
      pi_hi = res$pi_hi,
      interval_used = if (res$uses_hksj) "hksj" else "wald",
      excludes_threshold = excludes_ci,
      pi_excludes_threshold = excludes_pi,
      k = k,
      n_total = n_total,
      measure = measure,
      decision_threshold = decision_threshold,
      estimator = estimator,
      interval = interval,
      alpha = alpha,
      hksj_truncate = hksj_truncate,
      pi_method = pi_method,
      studies = studies_df
    ),
    class = "gradetrige_meta"
  )
}

#' @export
print.gradetrige_meta <- function(x, ...) {
  cat(sprintf("<gradetrige_meta: %s, %s + %s (%s used)>\n",
              x$measure, x$estimator, x$interval, x$interval_used))
  cat(sprintf("  studies     : %d%s\n",
              x$k,
              if (is.finite(x$n_total)) sprintf(" (%s participants)", format(x$n_total)) else ""))
  cat(sprintf("  estimate    : %.4f [%.4f, %.4f]\n", x$estimate, x$ci_lo, x$ci_hi))
  if (is.finite(x$pi_lo) && is.finite(x$pi_hi)) {
    cat(sprintf("  pred. int.  : [%.4f, %.4f]\n", x$pi_lo, x$pi_hi))
  }
  cat(sprintf("  heterog.    : tau2 = %.4f, I2 = %.1f%%, Q = %.2f\n",
              x$tau2, 100 * x$i2, x$q))
  invisible(x)
}

#' Project an Updated Meta-Analysis Across Deterministic Quadrature Nodes
#'
#' Evaluates, without Monte Carlo simulation, the full predictive distribution
#' of an updated random-effects meta-analysis when `n_new` candidate studies
#' (known only by their participant sample sizes) are added to an existing
#' forest plot (`yi`, `sei`, `ni`). At every quadrature node, the global REML
#' estimate (or DerSimonian-Laird estimate), updated pooled effect, confidence
#' interval, prediction interval, heterogeneity metrics, and random-effects
#' weight share carried by the new studies are computed in C++.
#'
#' @inheritParams analyse_meta
#' @param ni Numeric vector of participant sample sizes (`>= 2`) of the existing
#'   studies, of the same length as `yi`.
#' @param n_new Numeric vector of participant sample sizes (`>= 2`) of the
#'   candidate new studies. An empty vector (`numeric(0)`) returns a single
#'   degenerate node equal to the baseline analysis.
#' @param outcome `"binary"` or `"other"`; selects default [surveillance_priors()].
#'   If `NULL` (default), derived from `measure` (`"binary"` for `"RR"`, `"OR"`,
#'   and `"RD"`, `"other"` otherwise).
#' @param priors Empirical hyperparameters returned by [surveillance_priors()].
#'
#' @return An object of class `"gradetrige_projection"` containing:
#'   * `baseline`: [analyse_meta()] result for the existing studies.
#'   * `nodes`: data frame of quadrature nodes with columns `weight`
#'     (normalised to sum to `1`), `raw_weight`, `estimate`, `se`, `ci_lo`,
#'     `ci_hi`, `tau2`, `q`, `i2`, `pi_lo`, `pi_hi`, `new_weight_share`, and
#'     `uses_hksj`.
#'   * `p_ci_change`, `p_pi_change`: probabilities that the confidence interval
#'     and prediction interval change exclusion status relative to
#'     `decision_threshold`.
#'   * `k_prev`, `k_new`, `n_prev`, `n_new_total`, `k_growth`, `n_growth`.
#' @export
#'
#' @examples
#' proj <- project_update(
#'   yi = c(-0.42, -0.10, -0.35, 0.05, -0.28),
#'   sei = c(0.21, 0.18, 0.30, 0.25, 0.16),
#'   ni = c(180, 240, 90, 130, 310),
#'   n_new = c(400, 150),
#'   measure = "OR"
#' )
#' proj
project_update <- function(yi,
                           sei,
                           ni,
                           n_new,
                           measure = "OR",
                           outcome = NULL,
                           decision_threshold = 0,
                           estimator = c("REML", "DL"),
                           interval = c("cochrane", "hksj", "wald"),
                           alpha = 0.05,
                           priors = NULL,
                           hksj_truncate = FALSE,
                           pi_method = c("revman", "hts"),
                           engine = c("auto", "cpp", "r")) {
  measure <- check_measure(measure)
  if (is.null(outcome)) {
    outcome <- if (measure %in% BINARY_MEASURES) "binary" else "other"
  } else {
    outcome <- match.arg(outcome, c("binary", "other"))
  }
  if (is.null(priors)) {
    priors <- surveillance_priors(outcome)
  } else {
    priors <- check_surveillance_priors(priors)
  }
  estimator <- match.arg(estimator)
  interval <- match.arg(interval)
  pi_method <- match.arg(pi_method)
  engine <- match.arg(engine)

  ni <- check_study_vector(ni, "ni", lower = 2)
  base <- analyse_meta(
    yi = yi,
    sei = sei,
    ni = ni,
    measure = measure,
    decision_threshold = decision_threshold,
    estimator = estimator,
    interval = interval,
    alpha = alpha,
    hksj_truncate = hksj_truncate,
    pi_method = pi_method,
    engine = engine
  )

  if (length(n_new) > 0L) {
    n_new <- check_study_vector(n_new, "n_new", lower = 2)
  } else {
    n_new <- numeric(0)
  }

  k_prev <- base$k
  m <- length(n_new)
  n_prev <- sum(ni)
  n_new_total <- sum(n_new)

  if (m == 0L) {
    nodes <- data.frame(
      weight = 1,
      raw_weight = 1,
      estimate = base$estimate,
      se = base$se,
      ci_lo = base$ci_lo,
      ci_hi = base$ci_hi,
      tau2 = base$tau2,
      q = base$q,
      i2 = base$i2,
      pi_lo = base$pi_lo,
      pi_hi = base$pi_hi,
      new_weight_share = 0,
      uses_hksj = identical(base$interval_used, "hksj")
    )
    return(structure(
      list(
        baseline = base,
        nodes = nodes,
        tail_mass_trimmed = 0,
        p_ci_change = 0,
        p_pi_change = 0,
        direction = if (base$excludes_threshold) "lose_exclusion" else "gain_exclusion",
        k_prev = k_prev,
        k_new = 0L,
        n_prev = n_prev,
        n_new_total = 0,
        k_growth = 0,
        n_growth = 0,
        outcome = outcome,
        priors = priors
      ),
      class = "gradetrige_projection"
    ))
  }

  if (use_cpp_engine(engine)) {
    raw <- cpp_project_nodes(
      yi = base$studies$yi,
      vi = base$studies$vi,
      ni = ni,
      n_new = n_new,
      i2_beta = priors$i2_beta,
      mix_p = priors$snr_mix$p,
      mix_s2 = priors$snr_mix$s2,
      discordant = priors$discordant,
      estimator_code = encode_estimator(estimator),
      interval_code = encode_interval(interval),
      alpha = alpha,
      hksj_truncate = hksj_truncate,
      pi_mode = encode_pi_method(pi_method)
    )
  } else {
    raw <- project_nodes_r(
      yi = base$studies$yi,
      vi = base$studies$vi,
      ni = ni,
      n_new = n_new,
      i2_beta = priors$i2_beta,
      mix_p = priors$snr_mix$p,
      mix_s2 = priors$snr_mix$s2,
      discordant = priors$discordant,
      estimator_code = encode_estimator(estimator),
      interval_code = encode_interval(interval),
      alpha = alpha,
      hksj_truncate = hksj_truncate,
      pi_mode = encode_pi_method(pi_method)
    )
  }

  wt_norm <- raw$weight / raw$weight_raw_sum
  nodes <- data.frame(
    weight = wt_norm,
    raw_weight = raw$weight,
    estimate = raw$estimate,
    se = raw$se,
    ci_lo = raw$ci_lo,
    ci_hi = raw$ci_hi,
    tau2 = raw$tau2,
    q = raw$q,
    i2 = raw$i2,
    pi_lo = raw$pi_lo,
    pi_hi = raw$pi_hi,
    new_weight_share = raw$new_weight_share,
    uses_hksj = raw$uses_hksj
  )

  excl_ci <- (nodes$ci_lo > decision_threshold) | (nodes$ci_hi < decision_threshold)
  p_ci <- sum(nodes$raw_weight * (excl_ci != base$excludes_threshold))

  if (is.na(base$pi_excludes_threshold) || anyNA(nodes$pi_lo)) {
    p_pi <- NA_real_
  } else {
    excl_pi <- (nodes$pi_lo > decision_threshold) | (nodes$pi_hi < decision_threshold)
    p_pi <- sum(nodes$raw_weight * (excl_pi != base$pi_excludes_threshold))
  }

  structure(
    list(
      baseline = base,
      nodes = nodes,
      tail_mass_trimmed = max(0, 1 - raw$weight_raw_sum),
      p_ci_change = min(1, max(0, p_ci)),
      p_pi_change = if (is.na(p_pi)) NA_real_ else min(1, max(0, p_pi)),
      direction = if (base$excludes_threshold) "lose_exclusion" else "gain_exclusion",
      k_prev = k_prev,
      k_new = m,
      n_prev = n_prev,
      n_new_total = n_new_total,
      k_growth = m / k_prev,
      n_growth = n_new_total / n_prev,
      outcome = outcome,
      priors = priors
    ),
    class = "gradetrige_projection"
  )
}

#' Fast Pre-Extraction Probability of a Threshold-Exclusion Status Change
#'
#' Computes, directly in C++ without allocating node vectors, the probability
#' that adding `n_new` candidate studies changes whether the confidence interval
#' (and prediction interval) excludes `decision_threshold`. Defaults to
#' Cochrane's current standard (`estimator = "REML"`, `interval = "cochrane"`),
#' while also supporting `"DL"`, `"hksj"`, and `"wald"`.
#'
#' @inheritParams project_update
#' @param outcome `"binary"` or `"other"`; selects default [surveillance_priors()].
#'
#' @return A list with `p_change`, `p_pi_change`, `direction`, `baseline`,
#'   `mean_tau2`, `mean_i2`, `mean_new_weight_share`, `k_growth`, and `n_growth`.
#' @export
#'
#' @examples
#' p_status_change(
#'   yi = c(-0.42, -0.10, -0.35, 0.05, -0.28),
#'   sei = c(0.21, 0.18, 0.30, 0.25, 0.16),
#'   ni = c(180, 240, 90, 130, 310),
#'   n_new = c(400, 150),
#'   outcome = "binary"
#' )
p_status_change <- function(yi,
                            sei,
                            ni,
                            n_new,
                            outcome = c("binary", "other"),
                            decision_threshold = 0,
                            alpha = 0.05,
                            priors = surveillance_priors(outcome),
                            estimator = c("REML", "DL"),
                            interval = c("cochrane", "hksj", "wald"),
                            hksj_truncate = FALSE,
                            pi_method = c("revman", "hts"),
                            engine = c("auto", "cpp", "r")) {
  outcome <- match.arg(outcome)
  estimator <- match.arg(estimator)
  interval <- match.arg(interval)
  pi_method <- match.arg(pi_method)
  engine <- match.arg(engine)
  priors <- check_surveillance_priors(priors)
  ni <- check_study_vector(ni, "ni", lower = 2)

  measure <- if (outcome == "binary") "OR" else "SMD"
  base <- analyse_meta(
    yi = yi,
    sei = sei,
    ni = ni,
    measure = measure,
    decision_threshold = decision_threshold,
    estimator = estimator,
    interval = interval,
    alpha = alpha,
    hksj_truncate = hksj_truncate,
    pi_method = pi_method,
    engine = engine
  )

  if (length(n_new) > 0L) {
    n_new <- check_study_vector(n_new, "n_new", lower = 2)
  } else {
    return(list(
      p_change = 0,
      p_pi_change = if (is.na(base$pi_excludes_threshold)) NA_real_ else 0,
      direction = if (base$excludes_threshold) "lose_exclusion" else "gain_exclusion",
      baseline = base,
      mean_tau2 = base$tau2,
      mean_i2 = base$i2,
      mean_new_weight_share = 0,
      k_growth = 0,
      n_growth = 0
    ))
  }

  if (use_cpp_engine(engine)) {
    res <- cpp_status_change(
      yi = base$studies$yi,
      vi = base$studies$vi,
      ni = ni,
      n_new = n_new,
      i2_beta = priors$i2_beta,
      mix_p = priors$snr_mix$p,
      mix_s2 = priors$snr_mix$s2,
      discordant = priors$discordant,
      threshold = decision_threshold,
      base_excludes_ci = base$excludes_threshold,
      base_excludes_pi = isTRUE(base$pi_excludes_threshold),
      estimator_code = encode_estimator(estimator),
      interval_code = encode_interval(interval),
      alpha = alpha,
      hksj_truncate = hksj_truncate,
      pi_mode = encode_pi_method(pi_method)
    )
  } else {
    proj <- project_update(
      yi = yi, sei = sei, ni = ni, n_new = n_new, measure = measure,
      outcome = outcome, decision_threshold = decision_threshold,
      estimator = estimator, interval = interval, alpha = alpha,
      priors = priors, hksj_truncate = hksj_truncate, pi_method = pi_method,
      engine = "r"
    )
    res <- list(
      p_change = proj$p_ci_change,
      p_pi_change = proj$p_pi_change,
      mean_tau2 = sum(proj$nodes$raw_weight * proj$nodes$tau2),
      mean_i2 = sum(proj$nodes$raw_weight * proj$nodes$i2),
      mean_new_weight_share = sum(proj$nodes$raw_weight * proj$nodes$new_weight_share)
    )
  }

  list(
    p_change = res$p_change,
    p_pi_change = if (is.na(base$pi_excludes_threshold)) NA_real_ else res$p_pi_change,
    direction = if (base$excludes_threshold) "lose_exclusion" else "gain_exclusion",
    baseline = base,
    mean_tau2 = res$mean_tau2,
    mean_i2 = res$mean_i2,
    mean_new_weight_share = res$mean_new_weight_share,
    k_growth = length(n_new) / base$k,
    n_growth = sum(n_new) / sum(ni)
  )
}

#' @export
print.gradetrige_projection <- function(x, ...) {
  cat(sprintf("<gradetrige_projection: %d existing + %d new studies (%s + %s)>\n",
              x$k_prev, x$k_new, x$baseline$estimator, x$baseline$interval))
  cat(sprintf("  growth      : +%.1f%% studies, +%.1f%% participants\n",
              100 * x$k_growth, 100 * x$n_growth))
  cat(sprintf("  nodes       : %s quadrature states (sum(weight) = %.6f)\n",
              format(nrow(x$nodes)), sum(x$nodes$weight)))
  cat(sprintf("  p_ci_change : %.4f (%s)\n", x$p_ci_change, x$direction))
  if (!is.na(x$p_pi_change)) {
    cat(sprintf("  p_pi_change : %.4f\n", x$p_pi_change))
  }
  invisible(x)
}

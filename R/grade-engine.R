#' Compute Optimal Information Size (OIS) for GRADE Imprecision
#'
#' Calculates the total two-arm randomised trial sample size required to detect
#' a target relative risk reduction (for binary outcomes given `baseline_risk`)
#' or minimal important difference (for continuous outcomes, defaulting to 800
#' participants when `mid_sd_ratio` is omitted), following Core GRADE 2 (Guyatt
#' et al., 2025 <doi:10.1136/bmj-2024-081904>) and GRADE Guidance 34 (Zeng et
#' al., 2022 <doi:10.1016/j.jclinepi.2022.07.014>).
#'
#' @param outcome_type `"binary"` or `"continuous"`.
#' @param baseline_risk Control-group event risk in `(0, 1)` (required when
#'   `outcome_type = "binary"`).
#' @param rrr Relative risk reduction in `(0, 1)` used for binary OIS
#'   calculation (default `0.25`).
#' @param mid_sd_ratio Standardised effect size `|MID| / SD` for continuous
#'   outcomes (`NULL` returns the GRADE rule-of-thumb `default_continuous`).
#' @param alpha Two-sided type I error rate (default `0.05`).
#' @param power Statistical power `1 - beta` (default `0.80`).
#' @param default_continuous Rule-of-thumb OIS for continuous outcomes when
#'   `mid_sd_ratio` is `NULL` (default `800`: 400 per arm).
#'
#' @return Single positive numeric value giving the required total sample size.
#' @export
#'
#' @examples
#' compute_ois("binary", baseline_risk = 0.15, rrr = 0.25)
#' compute_ois("continuous")
compute_ois <- function(outcome_type = c("binary", "continuous"),
                        baseline_risk = NULL,
                        rrr = 0.25,
                        mid_sd_ratio = NULL,
                        alpha = 0.05,
                        power = 0.80,
                        default_continuous = 800) {
  outcome_type <- match.arg(outcome_type)
  alpha <- check_scalar_number(alpha, "alpha", lower = 0, upper = 1,
                               strict_lower = TRUE, strict_upper = TRUE)
  power <- check_scalar_number(power, "power", lower = 0, upper = 1,
                               strict_lower = TRUE, strict_upper = TRUE)
  z_a <- stats::qnorm(1 - alpha / 2)
  z_b <- stats::qnorm(power)

  if (outcome_type == "continuous") {
    if (is.null(mid_sd_ratio)) {
      return(check_scalar_number(default_continuous, "default_continuous", lower = 10))
    }
    d <- check_scalar_number(mid_sd_ratio, "mid_sd_ratio", lower = 0, strict_lower = TRUE)
    return(ceiling(4 * (z_a + z_b)^2 / d^2))
  }

  if (is.null(baseline_risk) || is.na(baseline_risk)) {
    return(NA_real_)
  }
  p0 <- check_scalar_number(baseline_risk, "baseline_risk", lower = 0, upper = 1,
                            strict_lower = TRUE, strict_upper = TRUE)
  rrr <- check_scalar_number(rrr, "rrr", lower = 0, upper = 1,
                             strict_lower = TRUE, strict_upper = TRUE)
  p1 <- max(1e-8, min(1 - 1e-8, p0 * (1 - rrr)))
  p_bar <- 0.5 * (p0 + p1)
  num <- (z_a * sqrt(2 * p_bar * (1 - p_bar)) +
            z_b * sqrt(p0 * (1 - p0) + p1 * (1 - p1)))^2
  n_arm <- num / (p0 - p1)^2
  ceiling(2 * n_arm)
}

# Maps log-relative or raw estimates onto the decision scale used by Core GRADE.
transform_to_decision_scale <- function(x, measure, baseline_risk) {
  if (!is.null(baseline_risk) && !is.na(baseline_risk) && measure %in% c("RR", "OR", "HR", "IRR")) {
    p0 <- baseline_risk
    r <- exp(x)
    if (measure %in% c("RR", "IRR")) {
      return(pmin(1, p0 * r) - p0)
    }
    if (measure == "OR") {
      p1 <- (r * p0) / (1 - p0 + r * p0)
      return(p1 - p0)
    }
    if (measure == "HR") {
      p1 <- 1 - (1 - p0)^r
      return(p1 - p0)
    }
  }
  x
}

# Vectorized deterministic operationalisation of Core GRADE 2 & 3, GRADE
# Guidance 34/35 and Santesso (GRADE 26). Which rules follow the guidance
# literally and which are gradetrige decisions is tabulated in
# docs/2026-12-02-reglas-del-motor-frente-a-las-guias.md.
# Operates identically on 1 row (post-extraction audit) or 45,450 quadrature rows.
evaluate_grade_states <- function(est_vec,
                                  ci_lo_vec,
                                  ci_hi_vec,
                                  pi_lo_vec,
                                  pi_hi_vec,
                                  i2_vec,
                                  n_total_vec,
                                  new_weight_share_vec,
                                  measure,
                                  profile,
                                  rules,
                                  target = c("auto", "mid", "null"),
                                  rob_mode = c("status_quo", "optimistic_new", "pessimistic_new"),
                                  studies = NULL) {
  target <- match.arg(target)
  rob_mode <- match.arg(rob_mode)
  n <- length(est_vec)
  inc_method <- if (is.null(rules$inconsistency$method)) "i2_pi" else rules$inconsistency$method
  if (identical(inc_method, "core_grade3")) {
    if (n != 1L) {
      stop(core_grade3_quadrature_message(), call. = FALSE)
    }
    if (is.null(studies) || is.null(studies$yi) || is.null(studies$sei) ||
        length(studies$yi) != length(studies$sei) || anyNA(studies$yi) || anyNA(studies$sei)) {
      stop("`inconsistency$method = \"core_grade3\"` needs study-level `yi` and `sei`.",
           call. = FALSE)
    }
  }
  p0 <- profile$baseline_risk
  is_ratio <- is_ratio_measure(measure)
  has_abs_rd <- (measure == "RD") || (!is.null(p0) && !is.na(p0) && measure %in% c("RR", "OR", "HR", "IRR"))

  d_est <- transform_to_decision_scale(est_vec, measure, p0)
  d_ci_lo <- transform_to_decision_scale(ci_lo_vec, measure, p0)
  d_ci_hi <- transform_to_decision_scale(ci_hi_vec, measure, p0)
  d_pi_lo <- ifelse(is.na(pi_lo_vec), NA_real_, transform_to_decision_scale(pi_lo_vec, measure, p0))
  d_pi_hi <- ifelse(is.na(pi_hi_vec), NA_real_, transform_to_decision_scale(pi_hi_vec, measure, p0))

  # Orient scale so positive values ALWAYS denote desirable (beneficial) effects
  s_dir <- if (profile$desirable_direction == "higher") 1 else -1
  u_est <- s_dir * d_est
  u_ci_lo <- pmin(s_dir * d_ci_lo, s_dir * d_ci_hi)
  u_ci_hi <- pmax(s_dir * d_ci_lo, s_dir * d_ci_hi)
  u_pi_lo <- ifelse(is.na(d_pi_lo), NA_real_, pmin(s_dir * d_pi_lo, s_dir * d_pi_hi))
  u_pi_hi <- ifelse(is.na(d_pi_hi), NA_real_, pmax(s_dir * d_pi_lo, s_dir * d_pi_hi))

  # Determine threshold geometry (small=MID, moderate, large)
  has_explicit_mid <- !is.null(profile$mid_lower) && !is.null(profile$mid_upper)
  if (target == "auto") {
    use_mid <- has_explicit_mid || has_abs_rd || (measure == "SMD")
  } else {
    use_mid <- (target == "mid")
  }

  mult <- rules$magnitude_mid_multipliers
  if (is.null(mult)) mult <- DEFAULT_RULE_SECTIONS$magnitude_mid_multipliers
  rfb <- rules$magnitude_ratio_fallback
  if (is.null(rfb)) rfb <- DEFAULT_RULE_SECTIONS$magnitude_ratio_fallback
  has_user_magnitude <- has_explicit_mid && !is.null(profile$magnitude_moderate) &&
    !is.null(profile$magnitude_large)

  if (has_explicit_mid) {
    if (profile$desirable_direction == "lower") {
      t_ben <- abs(profile$mid_lower)
      t_harm <- abs(profile$mid_upper)
    } else {
      t_ben <- abs(profile$mid_upper)
      t_harm <- abs(profile$mid_lower)
    }
    if (has_user_magnitude) {
      # Thresholds agreed by the review team (Santesso et al., GRADE 26, 4.3)
      mod_ben <- mod_harm <- profile$magnitude_moderate
      lg_ben <- lg_harm <- profile$magnitude_large
      mag_source <- "user"
    } else {
      # gradetrige default without guideline source (rules YAML)
      mod_ben <- mult$moderate * t_ben; mod_harm <- mult$moderate * t_harm
      lg_ben <- mult$large * t_ben; lg_harm <- mult$large * t_harm
      mag_source <- "default_mid_multipliers"
    }
  } else if (has_abs_rd) {
    t_ben <- t_harm <- rules$magnitude_rd$small
    mod_ben <- mod_harm <- rules$magnitude_rd$moderate
    lg_ben <- lg_harm <- rules$magnitude_rd$large
    mag_source <- "default_rd_table"
  } else if (measure == "SMD") {
    t_ben <- t_harm <- rules$magnitude_smd$small
    mod_ben <- mod_harm <- rules$magnitude_smd$moderate
    lg_ben <- lg_harm <- rules$magnitude_smd$large
    mag_source <- "default_smd_table"
  } else if (is_ratio) {
    # Log-scale comparative ratio fallback when baseline_risk is absent
    # (gradetrige default without guideline source, rules YAML)
    t_ben <- t_harm <- abs(log(rfb$mid_rr))
    mod_ben <- mod_harm <- abs(log(rules$imprecision$large_effect_rr))
    lg_ben <- lg_harm <- abs(log(rfb$large_rr))
    mag_source <- "default_ratio_fallback"
  } else {
    # Raw MD without explicit MID: fall back to null unless mid supplied
    if (use_mid && !has_explicit_mid) use_mid <- FALSE
    t_ben <- t_harm <- 0
    mod_ben <- mod_harm <- Inf
    lg_ben <- lg_harm <- Inf
    mag_source <- "none"
  }
  eq_margin <- profile$equivalence_margin
  if (!is.null(eq_margin)) {
    if (use_mid) {
      stop("`equivalence_margin` applies only under the null target: call with `target = \"null\"`.",
           call. = FALSE)
    }
    if (is_ratio && !has_abs_rd) {
      stop("`equivalence_margin` with a ratio measure needs `baseline_risk` in the profile.",
           call. = FALSE)
    }
  }
  # Under the null target the magnitude category ignores the thresholds above:
  # ratio measures use the relative fallback and other measures are labelled
  # "moderate" whenever the point estimate is non-zero.
  if (!use_mid) {
    mag_source <- if (is_ratio) "default_ratio_fallback" else "null_target_fixed"
  }

  # 1. Target of certainty & Santesso magnitude/direction (from point estimate!)
  raw_dir <- ifelse(abs(d_est) < 1e-12, "trivial",
                    ifelse(d_est < 0, "decrease", "increase"))

  if (use_mid) {
    target_zone <- ifelse(u_est >= t_ben, "important_benefit",
                          ifelse(u_est <= -t_harm, "important_harm",
                                 "little_or_no_difference"))
    mag_cat <- ifelse(
      target_zone == "little_or_no_difference", "trivial",
      ifelse((u_est >= lg_ben) | (u_est <= -lg_harm), "large",
             ifelse((u_est >= mod_ben) | (u_est <= -mod_harm), "moderate", "small"))
    )
  } else {
    target_zone <- ifelse(u_est > 0, "non_null_benefit",
                          ifelse(u_est < 0, "non_null_harm", "little_or_no_difference"))
    if (is_ratio) {
      abs_log <- abs(est_vec)
      mag_cat <- ifelse(abs_log == 0, "trivial",
                        ifelse(abs_log >= abs(log(rfb$large_rr)), "large",
                               ifelse(abs_log >= abs(log(rules$imprecision$large_effect_rr)),
                                      "moderate", "small")))
    } else {
      mag_cat <- ifelse(u_est == 0, "trivial", "moderate")
    }
  }

  # 2. Optimal Information Size (OIS)
  ois_req <- if (!is.null(profile$ois) && !is.na(profile$ois)) {
    profile$ois
  } else if (measure %in% c("RR", "OR", "HR", "IRR", "RD")) {
    compute_ois("binary", baseline_risk = p0, rrr = rules$imprecision$ois_rrr,
                alpha = rules$imprecision$ois_alpha, power = rules$imprecision$ois_power)
  } else {
    compute_ois("continuous", alpha = rules$imprecision$ois_alpha,
                power = rules$imprecision$ois_power,
                default_continuous = rules$imprecision$continuous_default_ois)
  }

  # 3. Core GRADE 2 / GRADE 34-35 Imprecision Rating (0, -1, -2, -3)
  imp_pen <- integer(n)
  imp_reason <- character(n)

  if (use_mid) {
    in_ben <- (target_zone == "important_benefit")
    in_harm <- (target_zone == "important_harm")
    in_triv <- (target_zone == "little_or_no_difference")

    cross_1 <- (in_ben & (u_ci_lo < t_ben) & (u_ci_lo >= -t_harm)) |
      (in_harm & (u_ci_hi > -t_harm) & (u_ci_hi <= t_ben)) |
      (in_triv & xor(u_ci_hi > t_ben, u_ci_lo < -t_harm))

    cross_2 <- (in_ben & (u_ci_lo < -t_harm)) |
      (in_harm & (u_ci_hi > t_ben)) |
      (in_triv & ((u_ci_hi > t_ben & u_ci_lo < -t_harm) |
                    (u_ci_hi > mod_ben) | (u_ci_lo < -mod_harm)))

    cross_3 <- (rules$imprecision$max_downgrade >= 3L) & (
      (in_ben & (u_ci_lo < -lg_harm)) |
        (in_harm & (u_ci_hi > lg_ben)) |
        (in_triv & ((u_ci_hi > lg_ben & u_ci_lo < -t_harm) |
                      (u_ci_lo < -lg_harm & u_ci_hi > t_ben)))
    )

    imp_pen[cross_1] <- -1L
    imp_reason[cross_1] <- "ci_crosses_one_mid"
    imp_pen[cross_2] <- -2L
    imp_reason[cross_2] <- "ci_crosses_two_mids"
    imp_pen[cross_3] <- -3L
    imp_reason[cross_3] <- "ci_crosses_three_thresholds"

    no_cross <- !(cross_1 | cross_2 | cross_3) & !in_triv
  } else {
    cross_null <- (u_ci_lo <= 0) & (u_ci_hi >= 0)
    opp_imp <- ((u_est >= 0) & (t_harm > 0) & (u_ci_lo < -t_harm)) |
      ((u_est < 0) & (t_ben > 0) & (u_ci_hi > t_ben))

    imp_pen[cross_null & !opp_imp] <- -1L
    imp_reason[cross_null & !opp_imp] <- "ci_crosses_null"
    imp_pen[cross_null & opp_imp] <- -2L
    imp_reason[cross_null & opp_imp] <- "ci_crosses_null_and_opposite_important"

    no_cross <- !cross_null

    # Equivalence zone (minimally contextualised approach with a null threshold
    # plus a margin for certainty of little or no effect; Siemieniuk et al.,
    # BMJ 2020;370:m2980): a confidence interval entirely within the margin is
    # not rated down for imprecision and states little or no difference.
    if (!is.null(eq_margin)) {
      in_equiv <- (u_ci_lo >= -eq_margin) & (u_ci_hi <= eq_margin)
      imp_pen[in_equiv] <- 0L
      imp_reason[in_equiv] <- "ci_within_equivalence_zone"
      target_zone[in_equiv] <- "little_or_no_difference"
      mag_cat[in_equiv] <- "trivial"
      no_cross <- no_cross & !in_equiv
    }
  }

  # Large-effect OIS branch when CI does NOT cross threshold(s)
  if (any(no_cross)) {
    is_large <- if (is_ratio) {
      abs(est_vec) >= abs(log(rules$imprecision$large_effect_rr))
    } else if (has_abs_rd || measure == "SMD" || has_explicit_mid) {
      (u_est >= lg_ben) | (u_est <= -lg_harm)
    } else {
      rep(FALSE, n)
    }

    chk_ois <- no_cross & is_large
    if (any(chk_ois)) {
      if (is_ratio) {
        ci_ratio <- exp(ci_hi_vec - ci_lo_vec)
        lim_ratio <- if (measure == "OR") {
          rules$imprecision$or_ci_ratio_two_levels
        } else {
          rules$imprecision$rr_ci_ratio_two_levels
        }
        wide_ratio <- chk_ois & (ci_ratio >= lim_ratio)
        imp_pen[wide_ratio] <- -2L
        imp_reason[wide_ratio] <- "large_effect_wide_ci_ratio"

        rem_ois <- chk_ois & !wide_ratio & !is.na(ois_req) & !is.na(n_total_vec) & (n_total_vec < ois_req)
        imp_pen[rem_ois] <- -1L
        imp_reason[rem_ois] <- "large_effect_below_ois"
      } else {
        frac2 <- rules$imprecision$continuous_ois_two_levels_fraction
        if (!is.na(ois_req)) {
          very_small_n <- chk_ois & !is.na(n_total_vec) & (n_total_vec < frac2 * ois_req)
          small_n <- chk_ois & !very_small_n & !is.na(n_total_vec) & (n_total_vec < ois_req)
          imp_pen[very_small_n] <- -2L
          imp_reason[very_small_n] <- "large_effect_far_below_ois"
          imp_pen[small_n] <- -1L
          imp_reason[small_n] <- "large_effect_below_ois"
        }
      }
    }
  }
  imp_pen <- pmax(-rules$imprecision$max_downgrade, imp_pen)
  imp_reason[imp_pen == 0L & imp_reason != "ci_within_equivalence_zone"] <- "none"

  # 4. Inconsistency rating. "i2_pi": gradetrige operationalisation with fixed
  # I2 thresholds plus prediction-interval position. "core_grade3": forest-plot
  # criteria of Core GRADE 3 (CI overlap and point estimates on opposite sides
  # of the threshold of certainty rating), see core_grade3_inconsistency().
  inc_pen <- integer(n)
  inc_reason <- character(n)
  inc_diag <- NULL
  if (identical(inc_method, "core_grade3")) {
    inc_diag <- core_grade3_inconsistency(
      yi = studies$yi, sei = studies$sei, measure = measure, profile = profile,
      rules = rules, use_mid = use_mid, target_zone = target_zone,
      t_ben = t_ben, t_harm = t_harm
    )
    if (inc_diag$rate_down && rules$inconsistency$max_downgrade > 0L) {
      inc_pen[] <- -1L
      inc_reason[] <- "core_grade3_opposite_sides_without_overlap"
    }
  } else if (rules$inconsistency$max_downgrade > 0L) {
    pi_crosses <- if (!rules$inconsistency$require_pi_cross_threshold) {
      rep(TRUE, n)
    } else if (use_mid) {
      in_ben <- (target_zone == "important_benefit")
      in_harm <- (target_zone == "important_harm")
      in_triv <- (target_zone == "little_or_no_difference")
      !is.na(u_pi_lo) & (
        (in_ben & (u_pi_lo < t_ben)) |
          (in_harm & (u_pi_hi > -t_harm)) |
          (in_triv & ((u_pi_hi > t_ben) | (u_pi_lo < -t_harm)))
      )
    } else {
      !is.na(u_pi_lo) & (u_pi_lo <= 0) & (u_pi_hi >= 0)
    }

    ser_inc <- (i2_vec >= rules$inconsistency$i2_serious) & pi_crosses
    vser_inc <- (rules$inconsistency$max_downgrade >= 2L) &
      (i2_vec >= rules$inconsistency$i2_very_serious) & pi_crosses &
      (if (use_mid) (u_pi_hi > t_ben & u_pi_lo < -t_harm) else
        ((t_ben > 0) & (u_pi_hi > t_ben) & (u_pi_lo < -t_harm)))

    inc_pen[ser_inc] <- -1L
    inc_reason[ser_inc] <- "high_i2_and_pi_crosses_threshold"
    inc_pen[vser_inc] <- -2L
    inc_reason[vser_inc] <- "very_high_i2_and_pi_spans_opposites"
  }
  inc_reason[inc_pen == 0L] <- "none"

  # Combined imprecision + inconsistency cap. GRADE Guidance 35 section 4.6
  # only asks to "carefully consider whether to rate down for both"; the
  # numerical cap (`max_combined_stat_downgrade`) is a gradetrige decision.
  stat_pen <- pmax(-rules$inconsistency$max_combined_stat_downgrade, imp_pen + inc_pen)

  # 5. Risk of bias: the baseline penalty is diluted by the random-effects
  # weight share of the new studies and rounded to whole GRADE levels. The idea
  # is inspired by CINeMA, but CINeMA uses the contribution matrix of a network
  # meta-analysis; this rounding rule is a gradetrige decision.
  base_rob <- profile$domains$risk_of_bias
  rob_pen <- if (rob_mode == "status_quo") {
    rep(base_rob, n)
  } else if (rob_mode == "optimistic_new") {
    # New low-RoB studies dilute baseline RoB proportional to random-effects weight share
    as.integer(round(base_rob * (1 - new_weight_share_vec)))
  } else {
    # Worst-case: new studies have serious (-1) or very serious (-2) RoB
    as.integer(round(base_rob * (1 - new_weight_share_vec) + (-2L) * new_weight_share_vec))
  }

  total_pen <- profile$fixed_penalty + rob_pen + stat_pen
  tier_idx <- pmax(1L, pmin(4L, profile$start_index + total_pen))
  cert_vec <- GRADE_TIERS[tier_idx]
  stmt_key <- santesso_statement_key(cert_vec, mag_cat, raw_dir)

  list(
    certainty = cert_vec,
    tier_index = tier_idx,
    target_zone = target_zone,
    magnitude = mag_cat,
    direction = raw_dir,
    imprecision = imp_pen,
    imprecision_reason = imp_reason,
    inconsistency = inc_pen,
    inconsistency_reason = inc_reason,
    risk_of_bias = rob_pen,
    statement_key = stmt_key,
    decision_estimate = d_est,
    decision_ci_lo = d_ci_lo,
    decision_ci_hi = d_ci_hi,
    ois = ois_req,
    used_mid = use_mid,
    inconsistency_method = inc_method,
    inconsistency_diagnostics = inc_diag,
    magnitude_thresholds = list(
      source = mag_source,
      is_default = !identical(mag_source, "user"),
      small_benefit = t_ben, small_harm = t_harm,
      moderate_benefit = mod_ben, moderate_harm = mod_harm,
      large_benefit = lg_ben, large_harm = lg_harm
    )
  )
}

core_grade3_quadrature_message <- function() {
  paste0(
    "`inconsistency$method = \"core_grade3\"` needs the effect and standard error of ",
    "every study. Pre-extraction quadrature nodes in surveil_outcome() only carry ",
    "pooled summaries (the effects of candidate studies are not drawn per node), ",
    "so this method is available in rate_grade_outcome() and audit_grade_update() ",
    "only. Use `method: \"i2_pi\"` for surveil_outcome()."
  )
}

# Deterministic operationalisation of the Core GRADE 3 forest-plot criteria
# (Guyatt et al., BMJ 2025;389:e081905, fig 2): rate down one level when
# (a) at least one pair of studies has non-overlapping confidence intervals
# with the two point estimates on opposite sides of the threshold of certainty
# rating ("the lack of overlap of CIs is crucial"), and (b) the share of
# studies whose point estimates lie on the side opposite to the pooled
# inference reaches `min_opposite_share` ("point estimates of substantial
# proportion of studies are on opposite sides of thresholds"). Studies are
# counted, not weighted, as in the guidance's worked example (5 of 13). The
# explanation of inconsistency by credible subgroups (last step of fig 2) is
# a human judgement and is not automated.
core_grade3_inconsistency <- function(yi, sei, measure, profile, rules, use_mid,
                                      target_zone, t_ben, t_harm) {
  cfg <- rules$inconsistency$core_grade3
  if (is.null(cfg)) cfg <- DEFAULT_RULE_SECTIONS$core_grade3
  k <- length(yi)
  z <- stats::qnorm(1 - (1 - cfg$ci_level) / 2)
  p0 <- profile$baseline_risk
  s_dir <- if (profile$desirable_direction == "higher") 1 else -1
  # Monotone maps preserve overlap and threshold side, so the comparison is
  # made on the same oriented decision scale as the pooled estimate.
  to_u <- function(x) s_dir * transform_to_decision_scale(x, measure, p0)
  u <- to_u(yi)
  u_a <- to_u(yi - z * sei)
  u_b <- to_u(yi + z * sei)
  u_lo <- pmin(u_a, u_b)
  u_hi <- pmax(u_a, u_b)

  zone <- target_zone[1L]
  # Each study is placed on one side of the threshold(s) of certainty rating:
  # 1 = important benefit (or benefit against the null), -1 = important harm
  # (or harm), 0 = little or no difference. A pair crosses the threshold when
  # its two studies sit on different sides, so a trivial pooled estimate
  # flanked by studies showing important benefit and important harm counts as
  # inconsistent (Core GRADE 3, fig 3, lower half).
  if (use_mid) {
    side <- ifelse(u >= t_ben, 1L, ifelse(u <= -t_harm, -1L, 0L))
    pooled_side <- switch(zone, important_benefit = 1L, important_harm = -1L, 0L)
  } else {
    side <- as.integer(sign(u))
    pooled_side <- switch(zone,
      non_null_benefit = 1L,
      non_null_harm = -1L,
      # Pooled estimate exactly null: the larger side is taken as the inference
      if (sum(u > 0) >= sum(u < 0)) 1L else -1L
    )
  }
  supports <- side == pooled_side
  opposite_share <- if (k > 0L) mean(!supports) else 0

  n_pairs_nonoverlap <- 0L
  n_pairs_crossing <- 0L
  if (k >= 2L) {
    for (i in seq_len(k - 1L)) {
      j <- seq.int(i + 1L, k)
      sep <- (u_lo[i] > u_hi[j]) | (u_lo[j] > u_hi[i])
      n_pairs_nonoverlap <- n_pairs_nonoverlap + sum(sep)
      n_pairs_crossing <- n_pairs_crossing + sum(sep & (side[i] != side[j]))
    }
  }
  rate_down <- (n_pairs_crossing >= 1L) && (opposite_share >= cfg$min_opposite_share)

  list(
    method = "core_grade3",
    k = k,
    n_pairs_nonoverlap = as.integer(n_pairs_nonoverlap),
    n_pairs_nonoverlap_across_threshold = as.integer(n_pairs_crossing),
    opposite_share = opposite_share,
    min_opposite_share = cfg$min_opposite_share,
    ci_level = cfg$ci_level,
    rate_down = rate_down
  )
}

classify_editorial_verdict <- function(p_shift, p_down_or_inc, qual_fired, rules) {
  if (length(qual_fired) > 0L || p_shift >= rules$surveillance$p_critical) {
    return("[CRITICAL_SHIFT]")
  }
  if (p_shift >= rules$surveillance$p_prioritize || p_down_or_inc >= rules$surveillance$p_prioritize) {
    return("[PRIORITIZE_UPDATE]")
  }
  if (p_shift >= rules$surveillance$p_monitor) {
    return("[MONITOR]")
  }
  "[RETAIN]"
}

describe_imp_reason <- function(code, lang) {
  es <- (lang == "es")
  switch(code,
    none = if (es) "sin degradaci\u00f3n por imprecisi\u00f3n (IC no cruza umbrales y cumple OIS)" else "no imprecision downgrade (CI excludes thresholds and meets OIS)",
    ci_crosses_one_mid = if (es) "-1 nivel en imprecisi\u00f3n: el IC 95 % cruza un umbral MID" else "-1 level for imprecision: 95% CI crosses one MID threshold",
    ci_crosses_two_mids = if (es) "-2 niveles en imprecisi\u00f3n: el IC 95 % abarca beneficio y da\u00f1o importantes (cruza dos umbrales)" else "-2 levels for imprecision: 95% CI spans both important benefit and harm (crosses two thresholds)",
    ci_crosses_three_thresholds = if (es) "-3 niveles en imprecisi\u00f3n: el IC 95 % cruza tres o m\u00e1s umbrales contextualizados" else "-3 levels for imprecision: 95% CI crosses three or more contextualized thresholds",
    ci_within_equivalence_zone = if (es) "sin degradaci\u00f3n por imprecisi\u00f3n: todo el IC 95 % cae dentro de la zona de equivalencia (certeza de poco o ning\u00fan efecto)" else "no imprecision downgrade: the whole 95% CI lies within the equivalence zone (certainty of little or no effect)",
    ci_crosses_null = if (es) "-1 nivel en imprecisi\u00f3n: el IC 95 % cruza el efecto nulo" else "-1 level for imprecision: 95% CI crosses the null effect",
    ci_crosses_null_and_opposite_important = if (es) "-2 niveles en imprecisi\u00f3n: el IC 95 % cruza el nulo e incluye efecto importante en direcci\u00f3n opuesta" else "-2 levels for imprecision: 95% CI crosses the null and includes important opposite effect",
    large_effect_wide_ci_ratio = if (es) "-2 niveles en imprecisi\u00f3n: efecto grande con raz\u00f3n extrema entre l\u00edmites del IC (lejos del OIS)" else "-2 levels for imprecision: large effect with wide CI boundary ratio (far below OIS)",
    large_effect_far_below_ois = if (es) "-2 niveles en imprecisi\u00f3n: efecto grande con muestra muy inferior al 30 % del OIS" else "-2 levels for imprecision: large effect with sample size below 30% of OIS",
    large_effect_below_ois = if (es) "-1 nivel en imprecisi\u00f3n: efecto grande con muestra total inferior al OIS" else "-1 level for imprecision: large effect with total sample size below OIS",
    code
  )
}

describe_inc_reason <- function(code, i2_val, lang) {
  es <- (lang == "es")
  switch(code,
    none = if (es) sprintf("sin degradaci\u00f3n por inconsistencia (I2 = %.1f %%)", 100 * i2_val) else sprintf("no inconsistency downgrade (I2 = %.1f%%)", 100 * i2_val),
    high_i2_and_pi_crosses_threshold = if (es) sprintf("-1 nivel en inconsistencia: I2 = %.1f %% y el intervalo de predicci\u00f3n cruza el umbral objetivo", 100 * i2_val) else sprintf("-1 level for inconsistency: I2 = %.1f%% and prediction interval crosses target threshold", 100 * i2_val),
    very_high_i2_and_pi_spans_opposites = if (es) sprintf("-2 niveles en inconsistencia: I2 = %.1f %% y el intervalo de predicci\u00f3n abarca beneficio y da\u00f1o importantes", 100 * i2_val) else sprintf("-2 levels for inconsistency: I2 = %.1f%% and prediction interval spans opposite important effects", 100 * i2_val),
    core_grade3_opposite_sides_without_overlap = if (es) "-1 nivel en inconsistencia (criterios de Core GRADE 3): hay estudios con intervalos que no se solapan a ambos lados del umbral y una proporci\u00f3n sustancial de estimaciones puntuales queda del lado opuesto" else "-1 level for inconsistency (Core GRADE 3 criteria): studies with non-overlapping intervals lie on both sides of the threshold and a substantial proportion of point estimates falls on the opposite side",
    code
  )
}

#' Rate a Single Meta-Analysis with a Deterministic Operationalisation of GRADE
#'
#' Applies a deterministic operationalisation of Core GRADE 2 & 3 imprecision
#' and inconsistency guidance alongside non-statistical baseline penalties
#' (`risk_of_bias`, `indirectness`, `publication_bias`) to a single observed
#' meta-analysis, returning its GRADE certainty tier, domain breakdown, and
#' standardized Santesso (GRADE 26) informative statement.
#'
#' @details Several rules turn a guideline "consider" into an automatic step
#'   or add thresholds that the guidance leaves to the review team. The main
#'   ones are configurable: the inconsistency method (`inconsistency$method`
#'   in the rule YAML: `"i2_pi"`, fixed I2 thresholds plus prediction-interval
#'   position, or `"core_grade3"`, CI overlap and point estimates on opposite
#'   sides of the threshold), the moderate and large effect thresholds
#'   (`magnitude_moderate` and `magnitude_large` in [grade_profile()], or the
#'   rule defaults `magnitude_mid_multipliers`), and the relative fallback
#'   used without baseline risk (`magnitude_ratio_fallback`). When default
#'   magnitude thresholds are used, `assumption_warnings` says so.
#'
#' @param meta A `"gradetrige_meta"` object (or object coercible via
#'   [as_gradetrige()]).
#' @param profile A [grade_profile()] specifying starting certainty,
#'   non-statistical penalties, `baseline_risk`, and `mid_lower` / `mid_upper`.
#' @param rules A [load_grade_rules()] specification (defaults to `"default"`).
#' @param target Threshold target: `"auto"` (default), `"mid"`, or `"null"`.
#' @param intervention Optional intervention name for Santesso statements.
#' @param outcome_label Optional outcome label for Santesso statements.
#' @param lang Output language: `"en"` or `"es"`.
#'
#' @return A list of class `"gradetrige_rating"`.
#' @export
rate_grade_outcome <- function(meta,
                               profile = grade_profile(),
                               rules = load_grade_rules("default"),
                               target = c("auto", "mid", "null"),
                               intervention = NULL,
                               outcome_label = NULL,
                               lang = c("en", "es")) {
  target <- match.arg(target)
  lang <- match.arg(lang)
  meta <- as_gradetrige(meta)
  if (!inherits(profile, "grade_profile")) {
    stop("`profile` must be a `grade_profile` object.", call. = FALSE)
  }
  if (!inherits(rules, "grade_rules")) {
    stop("`rules` must be a `grade_rules` object.", call. = FALSE)
  }

  ev <- evaluate_grade_states(
    est_vec = meta$estimate, ci_lo_vec = meta$ci_lo, ci_hi_vec = meta$ci_hi,
    pi_lo_vec = meta$pi_lo, pi_hi_vec = meta$pi_hi, i2_vec = meta$i2,
    n_total_vec = meta$n_total, new_weight_share_vec = 0,
    measure = meta$measure, profile = profile, rules = rules, target = target,
    studies = meta$studies
  )
  stmt <- format_santesso_statement(
    ev$certainty, ev$magnitude, ev$direction,
    intervention = intervention, outcome_label = outcome_label, lang = lang
  )

  structure(
    list(
      certainty = ev$certainty,
      tier_index = ev$tier_index,
      statement = stmt,
      statement_key = ev$statement_key,
      target_zone = ev$target_zone,
      magnitude = ev$magnitude,
      direction = ev$direction,
      domains = list(
        risk_of_bias = ev$risk_of_bias,
        inconsistency = ev$inconsistency,
        indirectness = profile$domains$indirectness,
        imprecision = ev$imprecision,
        publication_bias = profile$domains$publication_bias
      ),
      imprecision_reason = ev$imprecision_reason,
      inconsistency_reason = ev$inconsistency_reason,
      inconsistency_method = ev$inconsistency_method,
      inconsistency_diagnostics = ev$inconsistency_diagnostics,
      ois = ev$ois,
      magnitude_thresholds = ev$magnitude_thresholds,
      assumption_warnings = magnitude_assumption_warning(ev$magnitude_thresholds, rules, lang)
    ),
    class = "gradetrige_rating"
  )
}

#' Post-Extraction Deterministic GRADE Audit of an Observed Update
#'
#' Evaluates a completed or candidate update for which study-level effect sizes
#' are available, comparing the baseline and updated meta-analyses under the
#' same deterministic operationalisation of Core GRADE 2 & 3, GRADE Guidance
#' 34/35, and Santesso (GRADE 26) ("comparing like with like"), with full rule
#' traceability and SHA-256 audit stamp. Both inconsistency methods
#' (`"i2_pi"` and `"core_grade3"`) are available here. Thresholds and methods
#' taken as defaults rather than supplied by the user are listed in
#' `$prediction$assumptions$warnings` and marked in `$applicability`.
#'
#' @param baseline A `"gradetrige_meta"` object (or object coercible via
#'   [as_gradetrige()]).
#' @param updated A `"gradetrige_meta"` object representing the updated
#'   meta-analysis (all baseline + new studies).
#' @param profile A [grade_profile()] describing baseline GRADE certainty and
#'   clinical thresholds.
#' @param rules A [load_grade_rules()] specification (defaults to `"default"`).
#' @param target Threshold target: `"auto"` (default: MID when available, null
#'   otherwise), `"mid"`, or `"null"`.
#' @param qualitative A [qualitative_checklist()] recording human editorial
#'   flags.
#' @param intervention Optional intervention name for Santesso statements.
#' @param outcome_label Optional outcome label for Santesso statements.
#' @param lang Output language for statements and rule traces: `"en"` or `"es"`.
#' @param input_file Optional path to source file on disk for SHA-256 stamping.
#'
#' @return An object of class `"gradetrige_audit"`.
#' @export
#'
#' @examples
#' base <- analyse_meta(
#'   yi = c(-0.42, -0.10, -0.35, 0.05),
#'   sei = c(0.21, 0.18, 0.30, 0.25),
#'   ni = c(180, 240, 90, 130),
#'   measure = "RR"
#' )
#' upd <- analyse_meta(
#'   yi = c(-0.42, -0.10, -0.35, 0.05, -0.38, -0.31),
#'   sei = c(0.21, 0.18, 0.30, 0.25, 0.09, 0.11),
#'   ni = c(180, 240, 90, 130, 950, 820),
#'   measure = "RR"
#' )
#' prof <- grade_profile("low", imprecision = -2L, baseline_risk = 0.15,
#'                       mid_lower = -0.01, mid_upper = 0.01)
#' audit_grade_update(base, upd, prof, lang = "es")
audit_grade_update <- function(baseline,
                               updated,
                               profile = grade_profile(),
                               rules = load_grade_rules("default"),
                               target = c("auto", "mid", "null"),
                               qualitative = qualitative_checklist(),
                               intervention = NULL,
                               outcome_label = NULL,
                               lang = c("en", "es"),
                               input_file = NULL) {
  target <- match.arg(target)
  lang <- match.arg(lang)
  baseline <- as_gradetrige(baseline)
  updated <- as_gradetrige(updated)
  if (!inherits(profile, "grade_profile")) {
    stop("`profile` must be a `grade_profile` object.", call. = FALSE)
  }
  if (!inherits(rules, "grade_rules")) {
    stop("`rules` must be a `grade_rules` object.", call. = FALSE)
  }
  if (!inherits(qualitative, "qualitative_checklist")) {
    stop("`qualitative` must be a `qualitative_checklist` object.", call. = FALSE)
  }
  if (baseline$measure != updated$measure) {
    stop("`baseline` and `updated` must use the same effect measure.", call. = FALSE)
  }

  b_eval <- evaluate_grade_states(
    est_vec = baseline$estimate, ci_lo_vec = baseline$ci_lo, ci_hi_vec = baseline$ci_hi,
    pi_lo_vec = baseline$pi_lo, pi_hi_vec = baseline$pi_hi, i2_vec = baseline$i2,
    n_total_vec = baseline$n_total, new_weight_share_vec = 0,
    measure = baseline$measure, profile = profile, rules = rules, target = target,
    studies = baseline$studies
  )

  # Evaluate both baseline and update with the identical GRADE rule engine so
  # zero new evidence always yields zero shift ("comparing like with like"):
  base_cert <- b_eval$certainty
  base_idx <- b_eval$tier_index
  base_key <- b_eval$statement_key
  base_stmt <- format_santesso_statement(
    base_cert, b_eval$magnitude, b_eval$direction,
    intervention = intervention, outcome_label = outcome_label, lang = lang
  )

  u_eval <- evaluate_grade_states(
    est_vec = updated$estimate, ci_lo_vec = updated$ci_lo, ci_hi_vec = updated$ci_hi,
    pi_lo_vec = updated$pi_lo, pi_hi_vec = updated$pi_hi, i2_vec = updated$i2,
    n_total_vec = updated$n_total, new_weight_share_vec = 0,
    measure = updated$measure, profile = profile, rules = rules, target = target,
    studies = updated$studies
  )

  upd_cert <- u_eval$certainty
  upd_idx <- u_eval$tier_index
  upd_stmt <- format_santesso_statement(
    upd_cert, u_eval$magnitude, u_eval$direction,
    intervention = intervention, outcome_label = outcome_label, lang = lang
  )
  stmt_changed <- !identical(base_key, u_eval$statement_key)

  grade_transition <- if (upd_idx > base_idx) {
    "[UPGRADE]"
  } else if (upd_idx < base_idx) {
    "[DOWNGRADE]"
  } else if (upd_cert == "very_low") {
    "[INCONCLUSIVE]"
  } else {
    "[RETAIN]"
  }

  app <- assess_applicability(
    meta = baseline, profile = profile, target_used_mid = u_eval$used_mid,
    n_new = numeric(0), p_very_low = as.numeric(upd_cert == "very_low"),
    tail_mass_trimmed = 0, lang = lang,
    magnitude_thresholds = u_eval$magnitude_thresholds, rules = rules
  )

  editorial_verdict <- if (length(qualitative$fired) > 0L) {
    "[CRITICAL_SHIFT]"
  } else if (!app$is_conclusive_allowed) {
    "[LIMITED_APPLICABILITY]"
  } else if (stmt_changed || upd_idx != base_idx) {
    if (abs(upd_idx - base_idx) >= 2L ||
        (b_eval$target_zone != u_eval$target_zone && upd_cert != "very_low")) {
      "[CRITICAL_SHIFT]"
    } else {
      "[PRIORITIZE_UPDATE]"
    }
  } else {
    "[RETAIN]"
  }

  es <- (lang == "es")
  trace <- c(
    if (es) {
      sprintf("1. An\u00e1lisis estad\u00edstico (%s + %s): efecto actualizado = %.4f [IC 95 %%: %.4f a %.4f], K = %d estudios.",
              updated$estimator, updated$interval_used, updated$estimate,
              updated$ci_lo, updated$ci_hi, updated$k)
    } else {
      sprintf("1. Statistical synthesis (%s + %s): updated estimate = %.4f [95%% CI: %.4f to %.4f], K = %d studies.",
              updated$estimator, updated$interval_used, updated$estimate,
              updated$ci_lo, updated$ci_hi, updated$k)
    },
    if (es) {
      sprintf("2. Dominio de imprecisi\u00f3n: %s.", describe_imp_reason(u_eval$imprecision_reason, lang))
    } else {
      sprintf("2. Imprecision domain: %s.", describe_imp_reason(u_eval$imprecision_reason, lang))
    },
    if (es) {
      sprintf("3. Dominio de inconsistencia: %s.", describe_inc_reason(u_eval$inconsistency_reason, updated$i2, lang))
    } else {
      sprintf("3. Inconsistency domain: %s.", describe_inc_reason(u_eval$inconsistency_reason, updated$i2, lang))
    },
    if (es) {
      sprintf("4. Transici\u00f3n GRADE: certeza pasa de '%s' a '%s' (%s); conclusi\u00f3n cl\u00ednica %s.",
              base_cert, upd_cert, grade_transition,
              if (stmt_changed) "CAMBIA" else "se mantiene")
    } else {
      sprintf("4. GRADE transition: certainty moves from '%s' to '%s' (%s); clinical statement %s.",
              base_cert, upd_cert, grade_transition,
              if (stmt_changed) "CHANGED" else "retained")
    }
  )
  if (length(qualitative$fired) > 0L) {
    trace <- c(trace, if (es) {
      sprintf("5. Alerta cualitativa humana activada: %s.", paste(qualitative$fired, collapse = ", "))
    } else {
      sprintf("5. Qualitative human trigger fired: %s.", paste(qualitative$fired, collapse = ", "))
    })
  }

  audit_stamp <- build_audit_trail(
    list(baseline = baseline$studies, updated = updated$studies, profile = profile),
    rules = rules, input_file = input_file
  )

  prediction_block <- list(
    certainty_baseline = base_cert,
    certainty_updated = upd_cert,
    grade_transition = grade_transition,
    statement_baseline = base_stmt,
    statement_updated = upd_stmt,
    statement_changed = stmt_changed,
    domains_updated = list(
      risk_of_bias = u_eval$risk_of_bias,
      inconsistency = u_eval$inconsistency,
      indirectness = profile$domains$indirectness,
      imprecision = u_eval$imprecision,
      publication_bias = profile$domains$publication_bias
    ),
    assumptions = list(
      estimator = updated$estimator,
      interval = updated$interval,
      target = target,
      used_mid = u_eval$used_mid,
      baseline_risk = profile$baseline_risk,
      mid_lower = profile$mid_lower,
      mid_upper = profile$mid_upper,
      ois = u_eval$ois,
      inconsistency_method = u_eval$inconsistency_method,
      inconsistency_diagnostics = u_eval$inconsistency_diagnostics,
      magnitude_thresholds = u_eval$magnitude_thresholds,
      warnings = app$assumption_messages
    )
  )

  recommendation_block <- list(
    editorial_verdict = editorial_verdict,
    is_conclusive = app$is_conclusive_allowed || length(qualitative$fired) > 0L,
    automated_clinical_decision = FALSE,
    requires_human_confirmation = TRUE,
    qualitative_fired = qualitative$fired,
    qualitative_unchecked = qualitative$unchecked,
    applicability = app
  )

  structure(
    list(
      mode = "observed_audit",
      prediction = prediction_block,
      recommendation = recommendation_block,
      applicability = app,
      grade_transition = grade_transition,
      editorial_verdict = editorial_verdict,
      certainty_baseline = base_cert,
      certainty_updated = upd_cert,
      statement_baseline = base_stmt,
      statement_updated = upd_stmt,
      statement_changed = stmt_changed,
      domains_updated = prediction_block$domains_updated,
      rule_trace = trace,
      qualitative = qualitative,
      baseline = baseline,
      updated = updated,
      profile = profile,
      rules = rules,
      audit_trail = audit_stamp,
      lang = lang
    ),
    class = "gradetrige_audit"
  )
}

#' Pre-Extraction Dual-Phase GRADE Surveillance (`surveil_outcome`)
#'
#' Unites pre-extraction REML/HKSJ deterministic quadrature ([project_update()])
#' with the deterministic operationalisation of Core GRADE 2 & 3 and Santesso
#' (GRADE 26) used by [audit_grade_update()]. Given an existing forest plot and
#' **only the participant sample sizes `n_new`** of candidate studies,
#' evaluates the rules at every quadrature node to compute the exact
#' pre-extraction probabilities of GRADE certainty shifts, Santesso
#' clinical-statement changes, and risk-of-bias bounds. The risk-of-bias
#' bounds dilute the baseline risk-of-bias penalty by the random-effects weight
#' share of the new studies and round it to whole GRADE levels; the idea is
#' inspired by CINeMA, which instead uses the contribution matrix of a network
#' meta-analysis.
#'
#' Only the `"i2_pi"` inconsistency method is available here: quadrature nodes
#' carry pooled summaries, not the effects of each candidate study, so rule
#' profiles with `inconsistency$method = "core_grade3"` raise an error.
#'
#' @param baseline A `"gradetrige_meta"` object (with study-level `ni` present)
#'   or object coercible via [as_gradetrige()].
#' @param n_new Numeric vector of participant sample sizes (`>= 2`) of candidate
#'   new studies (`numeric(0)` when no candidate trials exist).
#' @param profile A [grade_profile()] object for the baseline outcome.
#' @param rules A [load_grade_rules()] specification (defaults to `"default"`).
#' @param target Threshold target: `"auto"` (default), `"mid"`, or `"null"`.
#' @param rob_mode Assumption for Risk of Bias in unread candidate studies:
#'   `"status_quo"` (default: same RoB penalty as baseline), `"optimistic_new"`
#'   (new studies are low RoB and dilute baseline RoB by their exact random-effects
#'   weight share, rounded to whole GRADE levels), or `"pessimistic_new"`. Counterfactual bounds across modes
#'   are always returned in `rob_bounds`.
#' @param qualitative A [qualitative_checklist()] object.
#' @param intervention Optional intervention name for Santesso statements.
#' @param outcome_label Optional outcome label for Santesso statements.
#' @param lang Output language: `"en"` or `"es"`.
#' @param engine Execution backend: `"auto"` (default), `"cpp"`, or `"r"`.
#' @param input_file Optional path to source file for SHA-256 stamping.
#'
#' @return An object of class `"gradetrige_surveillance"`.
#' @export
#'
#' @examples
#' base <- analyse_meta(
#'   yi = c(-0.42, -0.10, -0.35, 0.05, -0.28),
#'   sei = c(0.21, 0.18, 0.30, 0.25, 0.16),
#'   ni = c(180, 240, 90, 130, 310),
#'   measure = "RR"
#' )
#' prof <- grade_profile("moderate", imprecision = -1L, baseline_risk = 0.15,
#'                       mid_lower = -0.01, mid_upper = 0.01)
#' surveil_outcome(base, n_new = c(600, 750), profile = prof, lang = "es")
surveil_outcome <- function(baseline,
                            n_new,
                            profile = grade_profile(),
                            rules = load_grade_rules("default"),
                            target = c("auto", "mid", "null"),
                            rob_mode = c("status_quo", "optimistic_new", "pessimistic_new"),
                            qualitative = qualitative_checklist(),
                            intervention = NULL,
                            outcome_label = NULL,
                            lang = c("en", "es"),
                            engine = c("auto", "cpp", "r"),
                            input_file = NULL) {
  target <- match.arg(target)
  rob_mode <- match.arg(rob_mode)
  lang <- match.arg(lang)
  engine <- match.arg(engine)

  baseline <- as_gradetrige(baseline, engine = engine)
  if (anyNA(baseline$studies$ni)) {
    stop("`baseline` must carry study-level sample sizes `ni` for pre-extraction surveillance.",
         call. = FALSE)
  }
  if (!inherits(profile, "grade_profile")) {
    stop("`profile` must be a `grade_profile` object.", call. = FALSE)
  }
  if (!inherits(rules, "grade_rules")) {
    stop("`rules` must be a `grade_rules` object.", call. = FALSE)
  }
  if (!inherits(qualitative, "qualitative_checklist")) {
    stop("`qualitative` must be a `qualitative_checklist` object.", call. = FALSE)
  }
  if (identical(rules$inconsistency$method, "core_grade3")) {
    stop(core_grade3_quadrature_message(), call. = FALSE)
  }

  proj <- project_update(
    yi = baseline$studies$yi,
    sei = baseline$studies$sei,
    ni = baseline$studies$ni,
    n_new = n_new,
    measure = baseline$measure,
    decision_threshold = baseline$decision_threshold,
    estimator = baseline$estimator,
    interval = baseline$interval,
    alpha = baseline$alpha,
    hksj_truncate = baseline$hksj_truncate,
    pi_method = baseline$pi_method,
    engine = engine
  )

  # Baseline GRADE & Santesso anchor evaluated under the identical rule engine
  # so that zero new studies (`n_new = numeric(0)`) always produces zero shift:
  b_eval <- evaluate_grade_states(
    est_vec = baseline$estimate, ci_lo_vec = baseline$ci_lo, ci_hi_vec = baseline$ci_hi,
    pi_lo_vec = baseline$pi_lo, pi_hi_vec = baseline$pi_hi, i2_vec = baseline$i2,
    n_total_vec = baseline$n_total, new_weight_share_vec = 0,
    measure = baseline$measure, profile = profile, rules = rules, target = target
  )
  base_cert <- b_eval$certainty
  base_idx <- b_eval$tier_index
  base_key <- b_eval$statement_key
  base_stmt <- format_santesso_statement(
    base_cert, b_eval$magnitude, b_eval$direction,
    intervention = intervention, outcome_label = outcome_label, lang = lang
  )

  nd <- proj$nodes
  n_tot_upd <- rep(proj$n_prev + proj$n_new_total, nrow(nd))

  eval_mode <- function(rmode) {
    ev <- evaluate_grade_states(
      est_vec = nd$estimate, ci_lo_vec = nd$ci_lo, ci_hi_vec = nd$ci_hi,
      pi_lo_vec = nd$pi_lo, pi_hi_vec = nd$pi_hi, i2_vec = nd$i2,
      n_total_vec = n_tot_upd, new_weight_share_vec = nd$new_weight_share,
      measure = baseline$measure, profile = profile, rules = rules,
      target = target, rob_mode = rmode
    )
    wt <- nd$weight
    p_cert <- vapply(c("high", "moderate", "low", "very_low"),
                     function(ct) sum(wt[ev$certainty == ct]), numeric(1))
    p_cert <- p_cert / sum(p_cert)

    is_up <- ev$tier_index > base_idx
    is_down <- ev$tier_index < base_idx
    is_same_inc <- (ev$tier_index == base_idx) & (ev$certainty == "very_low")
    is_ret <- (ev$tier_index == base_idx) & (ev$certainty != "very_low")

    p_trans <- c(
      RETAIN = sum(wt[is_ret]),
      UPGRADE = sum(wt[is_up]),
      DOWNGRADE = sum(wt[is_down]),
      INCONCLUSIVE = sum(wt[is_same_inc])
    )
    p_trans <- p_trans / sum(p_trans)
    p_stmt <- sum(wt[ev$statement_key != base_key])
    p_zone <- sum(wt[ev$target_zone != b_eval$target_zone])
    p_any <- sum(wt[(ev$tier_index != base_idx) | (ev$statement_key != base_key)])

    # Modal updated statement across quadrature distribution
    key_weights <- tapply(wt, ev$statement_key, sum)
    top_key <- names(key_weights)[which.max(key_weights)]
    top_row <- which(ev$statement_key == top_key)[1L]
    modal_stmt <- format_santesso_statement(
      ev$certainty[top_row], ev$magnitude[top_row], ev$direction[top_row],
      intervention = intervention, outcome_label = outcome_label, lang = lang
    )

    list(
      ev = ev, p_certainty = p_cert, p_transition = p_trans,
      p_statement_change = p_stmt, p_zone_change = p_zone,
      p_any_grade_shift = p_any, modal_statement = modal_stmt,
      modal_share = unname(max(key_weights))
    )
  }

  primary_res <- eval_mode(rob_mode)
  opt_res <- if (rob_mode == "optimistic_new") primary_res else eval_mode("optimistic_new")
  sq_res <- if (rob_mode == "status_quo") primary_res else eval_mode("status_quo")

  ceil_idx <- max(1L, min(4L, profile$start_index + profile$fixed_penalty))
  ceil_cert <- GRADE_TIERS[ceil_idx]

  app <- assess_applicability(
    meta = baseline, profile = profile, target_used_mid = b_eval$used_mid,
    n_new = if (length(n_new) > 0L) as.double(n_new) else numeric(0),
    p_very_low = unname(primary_res$p_certainty["very_low"]),
    tail_mass_trimmed = proj$tail_mass_trimmed, lang = lang,
    magnitude_thresholds = b_eval$magnitude_thresholds, rules = rules
  )

  modal_trans <- paste0("[", names(which.max(primary_res$p_transition)), "]")
  p_down_inc <- unname(primary_res$p_transition["DOWNGRADE"] + primary_res$p_transition["INCONCLUSIVE"])
  ed_verdict <- if (length(qualitative$fired) > 0L) {
    "[CRITICAL_SHIFT]"
  } else if (!app$is_conclusive_allowed) {
    "[LIMITED_APPLICABILITY]"
  } else {
    classify_editorial_verdict(
      p_shift = primary_res$p_statement_change,
      p_down_or_inc = p_down_inc,
      qual_fired = qualitative$fired,
      rules = rules
    )
  }

  es <- (lang == "es")
  mean_w_new <- sum(nd$weight * nd$new_weight_share)
  trace <- c(
    if (es) {
      sprintf("1. Proyecci\u00f3n pre-extracci\u00f3n (%s + %s): %d estudios basales (%s pac.) + %d candidatos (+%s pac., peso aleatorio medio nuevo = %.1f %%).",
              baseline$estimator, baseline$interval, proj$k_prev, format(proj$n_prev),
              proj$k_new, format(proj$n_new_total), 100 * mean_w_new)
    } else {
      sprintf("1. Pre-extraction projection (%s + %s): %d baseline studies (%s pts) + %d candidates (+%s pts, mean new RE weight = %.1f%%).",
              baseline$estimator, baseline$interval, proj$k_prev, format(proj$n_prev),
              proj$k_new, format(proj$n_new_total), 100 * mean_w_new)
    },
    if (es) {
      sprintf("2. Contraste estad\u00edstico vs. cl\u00ednico: P(cruce estad\u00edstico IC) = %.1f %% vs. P(cambio declaraci\u00f3n GRADE Santesso) = %.1f %%.",
              100 * proj$p_ci_change, 100 * primary_res$p_statement_change)
    } else {
      sprintf("2. Statistical vs. clinical contrast: P(CI threshold flip) = %.1f%% vs. P(Santesso GRADE statement shift) = %.1f%%.",
              100 * proj$p_ci_change, 100 * primary_res$p_statement_change)
    },
    if (es) {
      sprintf("3. Distribuci\u00f3n de transici\u00f3n GRADE: RETAIN = %.1f %%, UPGRADE = %.1f %%, DOWNGRADE = %.1f %%, INCONCLUSIVE = %.1f %%.",
              100 * primary_res$p_transition["RETAIN"], 100 * primary_res$p_transition["UPGRADE"],
              100 * primary_res$p_transition["DOWNGRADE"], 100 * primary_res$p_transition["INCONCLUSIVE"])
    } else {
      sprintf("3. GRADE transition probabilities: RETAIN = %.1f%%, UPGRADE = %.1f%%, DOWNGRADE = %.1f%%, INCONCLUSIVE = %.1f%%.",
              100 * primary_res$p_transition["RETAIN"], 100 * primary_res$p_transition["UPGRADE"],
              100 * primary_res$p_transition["DOWNGRADE"], 100 * primary_res$p_transition["INCONCLUSIVE"])
    },
    if (es) {
      sprintf("4. Cota de sesgo (diluci\u00f3n por el peso de los estudios nuevos, redondeada a niveles): techo m\u00e1ximo alcanzable = '%s'; P(UPGRADE) sube de %.1f %% (sesgo constante) a %.1f %% si los nuevos estudios tienen bajo riesgo de sesgo.",
              ceil_cert, 100 * sq_res$p_transition["UPGRADE"], 100 * opt_res$p_transition["UPGRADE"])
    } else {
      sprintf("4. Risk-of-bias bound (dilution by new-study weight share, rounded to levels): ceiling certainty = '%s'; P(UPGRADE) moves from %.1f%% (status-quo RoB) to %.1f%% if candidate trials have low RoB.",
              ceil_cert, 100 * sq_res$p_transition["UPGRADE"], 100 * opt_res$p_transition["UPGRADE"])
    },
    if (es) {
      sprintf("5. Veredicto ejecutivo del comit\u00e9: %s (umbrales perfil '%s': monitor >= %.0f %%, priorizar >= %.0f %%, cr\u00edtico >= %.0f %%).",
              ed_verdict, if (!is.null(rules$profile_id)) rules$profile_id else "custom",
              100 * rules$surveillance$p_monitor, 100 * rules$surveillance$p_prioritize,
              100 * rules$surveillance$p_critical)
    } else {
      sprintf("5. Editorial committee verdict: %s (profile '%s' thresholds: monitor >= %.0f%%, prioritize >= %.0f%%, critical >= %.0f%%).",
              ed_verdict, if (!is.null(rules$profile_id)) rules$profile_id else "custom",
              100 * rules$surveillance$p_monitor, 100 * rules$surveillance$p_prioritize,
              100 * rules$surveillance$p_critical)
    }
  )

  if (length(qualitative$fired) > 0L) {
    trace <- c(trace, if (es) {
      sprintf("6. Se\u00f1al cualitativa activa (%s): fuerza %s.", paste(qualitative$fired, collapse = ", "), ed_verdict)
    } else {
      sprintf("6. Active qualitative signal (%s): enforces %s.", paste(qualitative$fired, collapse = ", "), ed_verdict)
    })
  }

  audit_stamp <- build_audit_trail(
    list(studies = baseline$studies, n_new = n_new, profile = profile, rob_mode = rob_mode),
    rules = rules, input_file = input_file
  )

  prediction_block <- list(
    p_certainty = primary_res$p_certainty,
    p_transition = primary_res$p_transition,
    p_statement_change = primary_res$p_statement_change,
    p_zone_change = primary_res$p_zone_change,
    p_any_grade_shift = primary_res$p_any_grade_shift,
    p_statistical_ci_change = proj$p_ci_change,
    p_statistical_pi_change = proj$p_pi_change,
    certainty_baseline = base_cert,
    statement_baseline = base_stmt,
    modal_statement_updated = primary_res$modal_statement,
    modal_statement_share = primary_res$modal_share,
    rob_bounds = list(
      ceiling_certainty = ceil_cert,
      mean_new_weight_share = mean_w_new,
      p_upgrade_status_quo = unname(sq_res$p_transition["UPGRADE"]),
      p_upgrade_optimistic_rob = unname(opt_res$p_transition["UPGRADE"]),
      p_statement_change_optimistic_rob = opt_res$p_statement_change
    ),
    assumptions = list(
      estimator = baseline$estimator,
      interval = baseline$interval,
      outcome_priors = proj$outcome,
      target = target,
      used_mid = b_eval$used_mid,
      rob_mode = rob_mode,
      baseline_risk = profile$baseline_risk,
      mid_lower = profile$mid_lower,
      mid_upper = profile$mid_upper,
      ois = b_eval$ois,
      inconsistency_method = b_eval$inconsistency_method,
      magnitude_thresholds = b_eval$magnitude_thresholds,
      warnings = app$assumption_messages
    ),
    uncertainty = list(
      tail_mass_trimmed = proj$tail_mass_trimmed,
      candidate_size_ratio = app$candidate_size_ratio,
      n_quadrature_nodes = nrow(nd)
    )
  )

  recommendation_block <- list(
    editorial_verdict = ed_verdict,
    is_conclusive = app$is_conclusive_allowed || length(qualitative$fired) > 0L,
    automated_clinical_decision = FALSE,
    requires_human_confirmation = TRUE,
    thresholds_used = rules$surveillance,
    qualitative_fired = qualitative$fired,
    qualitative_unchecked = qualitative$unchecked,
    applicability = app
  )

  structure(
    list(
      mode = "pre_extraction_surveillance",
      prediction = prediction_block,
      recommendation = recommendation_block,
      applicability = app,
      editorial_verdict = ed_verdict,
      modal_grade_transition = modal_trans,
      certainty_baseline = base_cert,
      statement_baseline = base_stmt,
      modal_statement_updated = primary_res$modal_statement,
      modal_statement_share = primary_res$modal_share,
      p_certainty = primary_res$p_certainty,
      p_transition = primary_res$p_transition,
      p_statement_change = primary_res$p_statement_change,
      p_zone_change = primary_res$p_zone_change,
      p_any_grade_shift = primary_res$p_any_grade_shift,
      p_statistical_ci_change = proj$p_ci_change,
      p_statistical_pi_change = proj$p_pi_change,
      rob_bounds = prediction_block$rob_bounds,
      rule_trace = trace,
      qualitative = qualitative,
      projection = proj,
      profile = profile,
      rules = rules,
      audit_trail = audit_stamp,
      lang = lang
    ),
    class = "gradetrige_surveillance"
  )
}

#' @export
print.gradetrige_audit <- function(x, ...) {
  cat(sprintf("<gradetrige_audit: %s | GRADE %s -> %s %s>\n",
              x$editorial_verdict, x$certainty_baseline,
              x$certainty_updated, x$grade_transition))
  cat("  [Prediction / Assumptions]\n")
  cat("    baseline  :", x$statement_baseline, "\n")
  cat("    updated   :", x$statement_updated, "\n")
  cat("    rule trace:\n")
  for (ln in x$rule_trace) cat("     ", ln, "\n")
  cat("  [Editorial Recommendation - Non-Automatic]\n")
  cat(sprintf("    verdict   : %s | applicability: %s | human confirmation required: %s\n",
              x$recommendation$editorial_verdict,
              x$applicability$status,
              x$recommendation$requires_human_confirmation))
  if (length(x$applicability$messages) > 0L) {
    for (msg in x$applicability$messages) cat("    ! ", msg, "\n", sep = "")
  }
  if (length(x$applicability$caveats) > 0L) {
    for (cv in x$applicability$caveats) cat("    * ", cv, "\n", sep = "")
  }
  if (length(x$applicability$assumption_messages) > 0L) {
    for (am in x$applicability$assumption_messages) cat("    ~ assumption: ", am, "\n", sep = "")
  }
  cat(sprintf("  [Audit] sha256: data=%s... | rules=%s...\n",
              substr(x$audit_trail$input_data_sha256, 1L, 12L),
              substr(x$audit_trail$rules_sha256, 1L, 12L)))
  invisible(x)
}

#' @export
print.gradetrige_surveillance <- function(x, ...) {
  cat(sprintf("<gradetrige_surveillance: %s | baseline GRADE: %s>\n",
              x$editorial_verdict, x$certainty_baseline))
  cat("  [Prediction / Assumptions]\n")
  cat(sprintf("    P(Santesso statement shift) : %.3f  [vs. P(CI null flip) = %.3f]\n",
              x$p_statement_change, x$p_statistical_ci_change))
  cat(sprintf("    P(GRADE transition)         : RETAIN=%.3f | UPGRADE=%.3f | DOWNGRADE=%.3f | INCONCLUSIVE=%.3f\n",
              x$p_transition["RETAIN"], x$p_transition["UPGRADE"],
              x$p_transition["DOWNGRADE"], x$p_transition["INCONCLUSIVE"]))
  cat("    baseline statement          :", x$statement_baseline, "\n")
  cat(sprintf("    modal projected statement   : %s (%.1f%%)\n",
              x$modal_statement_updated, 100 * x$modal_statement_share))
  cat("  [Editorial Recommendation - Non-Automatic]\n")
  cat(sprintf("    verdict   : %s | applicability: %s | human confirmation required: %s\n",
              x$recommendation$editorial_verdict,
              x$applicability$status,
              x$recommendation$requires_human_confirmation))
  if (length(x$applicability$messages) > 0L) {
    for (msg in x$applicability$messages) cat("    ! ", msg, "\n", sep = "")
  }
  if (length(x$applicability$caveats) > 0L) {
    for (cv in x$applicability$caveats) cat("    * ", cv, "\n", sep = "")
  }
  if (length(x$applicability$assumption_messages) > 0L) {
    for (am in x$applicability$assumption_messages) cat("    ~ assumption: ", am, "\n", sep = "")
  }
  cat(sprintf("  [Audit] sha256: data=%s... | rules=%s...\n",
              substr(x$audit_trail$input_data_sha256, 1L, 12L),
              substr(x$audit_trail$rules_sha256, 1L, 12L)))
  invisible(x)
}

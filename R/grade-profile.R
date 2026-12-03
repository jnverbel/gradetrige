#' Construct a Validated Baseline GRADE Evidence Profile
#'
#' Records the baseline GRADE certainty assessment and clinical thresholds of a
#' systematic review outcome so that deterministic GRADE rules can evaluate
#' certainty transitions and standardized informative statements (Santesso et
#' al., 2020 <doi:10.1016/j.jclinepi.2019.10.014>).
#'
#' @param certainty Baseline GRADE certainty tier: `"high"`, `"moderate"`,
#'   `"low"`, or `"very_low"`.
#' @param start_certainty Starting certainty dictated by study design (`"high"`
#'   for randomised trials, `"low"` for observational studies).
#' @param risk_of_bias Non-positive integer downgrade (`0L`, `-1L`, or `-2L`)
#'   applied at baseline for risk of bias.
#' @param inconsistency Non-positive integer downgrade (`0L`, `-1L`, or `-2L`)
#'   applied at baseline for inconsistency.
#' @param indirectness Non-positive integer downgrade (`0L`, `-1L`, or `-2L`)
#'   applied at baseline for indirectness.
#' @param imprecision Non-positive integer downgrade (`0L`, `-1L`, `-2L`, or
#'   `-3L`) applied at baseline for imprecision.
#' @param publication_bias Non-positive integer downgrade (`0L`, `-1L`, or
#'   `-2L`) applied at baseline for publication bias.
#' @param mid_lower Optional lower minimal important difference (MID) boundary.
#'   When `baseline_risk` is supplied for ratio measures (`RR`, `OR`, `HR`),
#'   `mid_lower` and `mid_upper` are on the absolute risk-difference scale
#'   (Core GRADE 2, Guyatt et al., 2025 <doi:10.1136/bmj-2024-081904>);
#'   otherwise on the analysis scale. `NULL` selects the null threshold unless
#'   `target = "mid"` uses profile defaults.
#' @param mid_upper Optional upper MID boundary.
#' @param ois Optional pre-calculated optimal information size (`>= 2`
#'   participants). When `NULL`, [compute_ois()] derives it from `baseline_risk`
#'   or continuous rules of thumb.
#' @param baseline_risk Optional control-group event probability in `(0, 1)`
#'   used to map relative effects (`RR`, `OR`, `HR`) onto absolute risk
#'   differences.
#' @param desirable_direction Whether `"lower"` values (default: e.g. mortality,
#'   pain, hospital stay) or `"higher"` values (e.g. remission, survival,
#'   quality of life) represent a beneficial health outcome.
#' @param magnitude_moderate,magnitude_large Optional positive thresholds that
#'   separate small from moderate and moderate from large effects, on the same
#'   scale as `mid_lower` / `mid_upper` and applied symmetrically to benefit
#'   and harm. Santesso et al. (GRADE 26, section 4.3) leave these thresholds to
#'   the review team or decision makers, so supply them whenever they have been
#'   agreed. Both must be given together, require an explicit MID, and satisfy
#'   `max(abs(mid_lower), abs(mid_upper)) < magnitude_moderate <
#'   magnitude_large`. When `NULL` (default), the rule profile's
#'   `magnitude_mid_multipliers` (2.5 and 5 times the MID in the bundled
#'   profiles, a gradetrige default without guideline source) are used and the
#'   results flag the assumption.
#' @param equivalence_margin Optional positive margin on the absolute
#'   risk-difference scale (or on the analysis scale for `RD`, `SMD` and `MD`)
#'   that defines certainty of little or no effect under the null target: when
#'   the whole confidence interval lies within `+/- equivalence_margin`, the
#'   engine does not rate down for imprecision and labels the effect as little
#'   or no difference. This reproduces the minimally contextualised approach
#'   with a null threshold plus an equivalence zone, as in the BMJ living
#'   network meta-analysis of drug treatments for covid-19 (Siemieniuk et al.,
#'   BMJ 2020;370:m2980; 2 percentage points for mortality and mechanical
#'   ventilation). Only valid with `target = "null"`; ratio measures need
#'   `baseline_risk`.
#'
#' @return An object of class `"grade_profile"`.
#' @export
#'
#' @examples
#' grade_profile(
#'   certainty = "moderate",
#'   imprecision = -1L,
#'   baseline_risk = 0.15,
#'   mid_lower = -0.01,
#'   mid_upper = 0.01
#' )
#'
#' # Thresholds for moderate and large effects agreed by the review team:
#' grade_profile(
#'   certainty = "moderate",
#'   baseline_risk = 0.15,
#'   mid_lower = -0.01,
#'   mid_upper = 0.01,
#'   magnitude_moderate = 0.03,
#'   magnitude_large = 0.06
#' )
grade_profile <- function(certainty = c("high", "moderate", "low", "very_low"),
                          start_certainty = c("high", "low"),
                          risk_of_bias = 0L,
                          inconsistency = 0L,
                          indirectness = 0L,
                          imprecision = 0L,
                          publication_bias = 0L,
                          mid_lower = NULL,
                          mid_upper = NULL,
                          ois = NULL,
                          baseline_risk = NULL,
                          desirable_direction = c("lower", "higher"),
                          magnitude_moderate = NULL,
                          magnitude_large = NULL,
                          equivalence_margin = NULL) {
  certainty <- match.arg(certainty)
  start_certainty <- match.arg(start_certainty)
  desirable_direction <- match.arg(desirable_direction)
  risk_of_bias <- check_whole_number(risk_of_bias, "risk_of_bias", min_val = -2L, max_val = 0L)
  inconsistency <- check_whole_number(inconsistency, "inconsistency", min_val = -2L, max_val = 0L)
  indirectness <- check_whole_number(indirectness, "indirectness", min_val = -2L, max_val = 0L)
  imprecision <- check_whole_number(imprecision, "imprecision", min_val = -3L, max_val = 0L)
  publication_bias <- check_whole_number(publication_bias, "publication_bias", min_val = -2L, max_val = 0L)

  if (!is.null(mid_lower) || !is.null(mid_upper)) {
    if (is.null(mid_lower) || is.null(mid_upper)) {
      stop("`mid_lower` and `mid_upper` must either both be NULL or both be finite numbers.",
           call. = FALSE)
    }
    mid_lower <- check_scalar_number(mid_lower, "mid_lower")
    mid_upper <- check_scalar_number(mid_upper, "mid_upper")
    if (mid_lower >= mid_upper) {
      stop("`mid_lower` must be strictly less than `mid_upper`.", call. = FALSE)
    }
  }
  if (!is.null(magnitude_moderate) || !is.null(magnitude_large)) {
    if (is.null(magnitude_moderate) || is.null(magnitude_large)) {
      stop("`magnitude_moderate` and `magnitude_large` must either both be NULL or both be finite numbers.",
           call. = FALSE)
    }
    if (is.null(mid_lower)) {
      stop("`magnitude_moderate` and `magnitude_large` require an explicit MID (`mid_lower` and `mid_upper`).",
           call. = FALSE)
    }
    mid_max <- max(abs(mid_lower), abs(mid_upper))
    magnitude_moderate <- check_scalar_number(magnitude_moderate, "magnitude_moderate",
                                              lower = mid_max, strict_lower = TRUE)
    magnitude_large <- check_scalar_number(magnitude_large, "magnitude_large",
                                           lower = magnitude_moderate, strict_lower = TRUE)
  }
  if (!is.null(equivalence_margin)) {
    equivalence_margin <- check_scalar_number(equivalence_margin, "equivalence_margin",
                                              lower = 0, strict_lower = TRUE)
  }
  if (!is.null(ois)) {
    ois <- check_scalar_number(ois, "ois", lower = 2)
  }
  if (!is.null(baseline_risk)) {
    baseline_risk <- check_scalar_number(
      baseline_risk, "baseline_risk", lower = 0, upper = 1,
      strict_lower = TRUE, strict_upper = TRUE
    )
  }

  structure(
    list(
      certainty = certainty,
      tier_index = match(certainty, GRADE_TIERS),
      start_certainty = start_certainty,
      start_index = match(start_certainty, GRADE_TIERS),
      domains = list(
        risk_of_bias = risk_of_bias,
        inconsistency = inconsistency,
        indirectness = indirectness,
        imprecision = imprecision,
        publication_bias = publication_bias
      ),
      fixed_penalty = indirectness + publication_bias,
      non_statistical_penalty = risk_of_bias + indirectness + publication_bias,
      mid_lower = mid_lower,
      mid_upper = mid_upper,
      magnitude_moderate = magnitude_moderate,
      magnitude_large = magnitude_large,
      equivalence_margin = equivalence_margin,
      ois = ois,
      baseline_risk = baseline_risk,
      desirable_direction = desirable_direction
    ),
    class = "grade_profile"
  )
}

#' List Bundled Institutional GRADE YAML Rule Profiles
#'
#' Returns the identifiers of pre-configured YAML rule specifications shipped
#' with `gradetrige`.
#'
#' @return Character vector of profile names (`"default"`, `"who"`,
#'   `"oncology"`, `"cardiology"`).
#' @export
#'
#' @examples
#' list_grade_profiles()
list_grade_profiles <- function() {
  files <- list.files(system.file("rules", package = "gradetrige"), pattern = "^profile_.*\\.yaml$")
  sub("^profile_(.*)\\.yaml$", "\\1", sort(files))
}

#' Load and Validate a YAML GRADE Rule Specification
#'
#' Loads either a bundled institutional profile (`profile = "default"`,
#' `"who"`, `"oncology"`, or `"cardiology"`) or a custom `.yaml` file on disk,
#' validating all thresholds and recording the YAML file's SHA-256 hash.
#'
#' @param profile Name of a bundled institutional profile (ignored when `path`
#'   is supplied).
#' @param path Optional path to a custom `.yaml` file.
#'
#' @return A validated object of class `"grade_rules"`.
#' @export
#'
#' @examples
#' load_grade_rules("default")
#' load_grade_rules("cardiology")
load_grade_rules <- function(profile = c("default", "who", "oncology", "cardiology"),
                             path = NULL) {
  if (is.null(path)) {
    profile <- match.arg(profile)
    path <- system.file("rules", paste0("profile_", profile, ".yaml"), package = "gradetrige")
  }
  if (!is.character(path) || length(path) != 1L || is.na(path) || !file.exists(path)) {
    stop("`path` must point to an existing YAML rule specification file.", call. = FALSE)
  }
  spec <- yaml::read_yaml(path)
  spec$source_path <- basename(path)
  spec$source_sha256 <- sha256_digest(path, file = TRUE)
  validate_grade_rules(spec)
}

#' Validate a GRADE Rule Specification List
#'
#' Verifies structural and numerical invariants of a GRADE rule configuration
#' parsed from YAML or constructed in R via [rlang::list2()].
#'
#' @param spec List containing `schema_version`, `imprecision`, `inconsistency`,
#'   `magnitude_smd`, `magnitude_rd`, and `surveillance`, plus (schema 1.1.0)
#'   `inconsistency$method` (`"i2_pi"` or `"core_grade3"`),
#'   `inconsistency$core_grade3` (`ci_level`, `min_opposite_share`),
#'   `magnitude_mid_multipliers` (`moderate`, `large`) and
#'   `magnitude_ratio_fallback` (`mid_rr`, `large_rr`). Specifications without
#'   the schema 1.1.0 keys are completed with the values that were hard-coded
#'   up to version 0.1.0, with a warning; the filled keys are listed in
#'   `legacy_defaults_filled`.
#'
#' @return Validated object of class `"grade_rules"`.
#' @export
validate_grade_rules <- function(spec) {
  if (!is.list(spec) || is.null(spec$schema_version)) {
    stop("Rule specification must be a list containing `schema_version`.", call. = FALSE)
  }
  req_sections <- c("imprecision", "inconsistency", "magnitude_smd", "magnitude_rd", "surveillance")
  missing_sec <- setdiff(req_sections, names(spec))
  if (length(missing_sec) > 0L) {
    stop(sprintf("Rule specification is missing required section(s): %s.",
                 paste(missing_sec, collapse = ", ")), call. = FALSE)
  }

  imp <- spec$imprecision
  inc <- spec$inconsistency
  msmd <- spec$magnitude_smd
  mrd <- spec$magnitude_rd
  surv <- spec$surveillance

  imp$max_downgrade <- check_whole_number(imp$max_downgrade, "imprecision$max_downgrade", min_val = 1L, max_val = 3L)
  imp$large_effect_rr <- check_scalar_number(imp$large_effect_rr, "imprecision$large_effect_rr",
                                             lower = 0, upper = 1, strict_lower = TRUE, strict_upper = TRUE)
  imp$large_effect_smd <- check_scalar_number(imp$large_effect_smd, "imprecision$large_effect_smd",
                                              lower = 0, strict_lower = TRUE)
  imp$or_ci_ratio_two_levels <- check_scalar_number(imp$or_ci_ratio_two_levels,
                                                    "imprecision$or_ci_ratio_two_levels",
                                                    lower = 1, strict_lower = TRUE)
  imp$rr_ci_ratio_two_levels <- check_scalar_number(imp$rr_ci_ratio_two_levels,
                                                    "imprecision$rr_ci_ratio_two_levels",
                                                    lower = 1, strict_lower = TRUE)
  imp$continuous_default_ois <- check_scalar_number(imp$continuous_default_ois,
                                                    "imprecision$continuous_default_ois",
                                                    lower = 10)
  imp$continuous_ois_two_levels_fraction <- check_scalar_number(
    imp$continuous_ois_two_levels_fraction,
    "imprecision$continuous_ois_two_levels_fraction",
    lower = 0, upper = 1, strict_lower = TRUE, strict_upper = TRUE
  )
  imp$ois_alpha <- check_scalar_number(imp$ois_alpha, "imprecision$ois_alpha",
                                       lower = 0, upper = 1, strict_lower = TRUE, strict_upper = TRUE)
  imp$ois_power <- check_scalar_number(imp$ois_power, "imprecision$ois_power",
                                       lower = 0, upper = 1, strict_lower = TRUE, strict_upper = TRUE)
  imp$ois_rrr <- check_scalar_number(imp$ois_rrr, "imprecision$ois_rrr",
                                     lower = 0, upper = 1, strict_lower = TRUE, strict_upper = TRUE)

  inc$i2_floor <- check_scalar_number(inc$i2_floor, "inconsistency$i2_floor",
                                      lower = 0, upper = 1, strict_upper = TRUE)
  inc$i2_serious <- check_scalar_number(inc$i2_serious, "inconsistency$i2_serious",
                                        lower = inc$i2_floor, upper = 1, strict_upper = TRUE)
  inc$i2_very_serious <- check_scalar_number(inc$i2_very_serious, "inconsistency$i2_very_serious",
                                             lower = inc$i2_serious, upper = 1, strict_upper = TRUE)
  inc$max_downgrade <- check_whole_number(inc$max_downgrade, "inconsistency$max_downgrade",
                                          min_val = 0L, max_val = 2L)
  inc$require_pi_cross_threshold <- check_logical_scalar(
    inc$require_pi_cross_threshold, "inconsistency$require_pi_cross_threshold"
  )
  inc$max_combined_stat_downgrade <- check_whole_number(
    inc$max_combined_stat_downgrade, "inconsistency$max_combined_stat_downgrade",
    min_val = 1L, max_val = 4L
  )

  # Inconsistency method (schema 1.1.0). Specifications written for schema
  # 1.0.0 lack these keys; they keep the historical behaviour with a warning.
  legacy <- character(0)
  if (is.null(inc$method)) {
    inc$method <- "i2_pi"
    legacy <- c(legacy, "inconsistency$method")
  }
  if (!is.character(inc$method) || length(inc$method) != 1L ||
      !(inc$method %in% INCONSISTENCY_METHODS)) {
    stop(sprintf("`inconsistency$method` must be one of: %s.",
                 paste(sprintf("\"%s\"", INCONSISTENCY_METHODS), collapse = ", ")),
         call. = FALSE)
  }
  cg3 <- inc$core_grade3
  if (is.null(cg3)) {
    cg3 <- DEFAULT_RULE_SECTIONS$core_grade3
    legacy <- c(legacy, "inconsistency$core_grade3")
  }
  if (!is.list(cg3)) {
    stop("`inconsistency$core_grade3` must be a list.", call. = FALSE)
  }
  cg3$ci_level <- check_scalar_number(cg3$ci_level, "inconsistency$core_grade3$ci_level",
                                      lower = 0, upper = 1, strict_lower = TRUE, strict_upper = TRUE)
  cg3$min_opposite_share <- check_scalar_number(
    cg3$min_opposite_share, "inconsistency$core_grade3$min_opposite_share",
    lower = 0, upper = 1, strict_lower = TRUE
  )
  inc$core_grade3 <- cg3

  mmult <- spec$magnitude_mid_multipliers
  if (is.null(mmult)) {
    mmult <- DEFAULT_RULE_SECTIONS$magnitude_mid_multipliers
    legacy <- c(legacy, "magnitude_mid_multipliers")
  }
  if (!is.list(mmult)) {
    stop("`magnitude_mid_multipliers` must be a list.", call. = FALSE)
  }
  mmult$moderate <- check_scalar_number(mmult$moderate, "magnitude_mid_multipliers$moderate",
                                        lower = 1, strict_lower = TRUE)
  mmult$large <- check_scalar_number(mmult$large, "magnitude_mid_multipliers$large",
                                     lower = mmult$moderate, strict_lower = TRUE)

  mratio <- spec$magnitude_ratio_fallback
  mratio_defaulted <- is.null(mratio)
  if (mratio_defaulted) {
    mratio <- DEFAULT_RULE_SECTIONS$magnitude_ratio_fallback
    legacy <- c(legacy, "magnitude_ratio_fallback")
  }
  if (!is.list(mratio)) {
    stop("`magnitude_ratio_fallback` must be a list.", call. = FALSE)
  }
  mratio$mid_rr <- check_scalar_number(mratio$mid_rr, "magnitude_ratio_fallback$mid_rr",
                                       lower = 0, upper = 1, strict_lower = TRUE, strict_upper = TRUE)
  # Ordering on the relative scale: small (mid_rr) < moderate
  # (imprecision$large_effect_rr) < large (large_rr), i.e. decreasing RR.
  # Specifications of schema 1.0.0 get the values gradetrige 0.1.0 hard-coded
  # (0.80 and 0.50) whatever their large_effect_rr, exactly as 0.1.0 behaved,
  # so the ordering is enforced only when the user writes the section.
  if (!mratio_defaulted && !(imp$large_effect_rr < mratio$mid_rr)) {
    stop("`imprecision$large_effect_rr` must be strictly below `magnitude_ratio_fallback$mid_rr`.",
         call. = FALSE)
  }
  mratio$large_rr <- check_scalar_number(mratio$large_rr, "magnitude_ratio_fallback$large_rr",
                                         lower = 0,
                                         upper = if (mratio_defaulted) 1 else imp$large_effect_rr,
                                         strict_lower = TRUE, strict_upper = TRUE)

  if (length(legacy) > 0L) {
    warning(sprintf(paste0(
      "Rule specification lacks %s (schema >= 1.1.0); gradetrige defaults were ",
      "filled in: inconsistency method \"i2_pi\", moderate/large = 2.5/5 x MID, ",
      "relative fallback RR 0.80/0.50. These defaults have no source in GRADE guidance."),
      paste(legacy, collapse = ", ")), call. = FALSE)
  }

  msmd$small <- check_scalar_number(msmd$small, "magnitude_smd$small", lower = 0, strict_lower = TRUE)
  msmd$moderate <- check_scalar_number(msmd$moderate, "magnitude_smd$moderate", lower = msmd$small, strict_lower = TRUE)
  msmd$large <- check_scalar_number(msmd$large, "magnitude_smd$large", lower = msmd$moderate, strict_lower = TRUE)

  mrd$small <- check_scalar_number(mrd$small, "magnitude_rd$small", lower = 0, strict_lower = TRUE)
  mrd$moderate <- check_scalar_number(mrd$moderate, "magnitude_rd$moderate", lower = mrd$small, strict_lower = TRUE)
  mrd$large <- check_scalar_number(mrd$large, "magnitude_rd$large", lower = mrd$moderate, strict_lower = TRUE)

  surv$p_monitor <- check_scalar_number(surv$p_monitor, "surveillance$p_monitor",
                                        lower = 0, upper = 1, strict_lower = TRUE, strict_upper = TRUE)
  surv$p_prioritize <- check_scalar_number(surv$p_prioritize, "surveillance$p_prioritize",
                                           lower = surv$p_monitor, upper = 1, strict_upper = TRUE)
  surv$p_critical <- check_scalar_number(surv$p_critical, "surveillance$p_critical",
                                         lower = surv$p_prioritize, upper = 1, strict_upper = TRUE)

  spec$imprecision <- imp
  spec$inconsistency <- inc
  spec$magnitude_smd <- msmd
  spec$magnitude_rd <- mrd
  spec$surveillance <- surv
  spec$magnitude_mid_multipliers <- mmult
  spec$magnitude_ratio_fallback <- mratio
  spec$legacy_defaults_filled <- if (length(legacy) > 0L) legacy else NULL
  structure(spec, class = "grade_rules")
}

#' Structured Qualitative Human Surveillance Checklist
#'
#' Records qualitative clinical and regulatory signals outside mathematical
#' meta-analysis that mandate immediate human editorial action (Garner et al.,
#' 2016 <doi:10.1136/bmj.i3507>; Ottawa method, Shojania et al., 2007).
#' Unchecked items default to `NA` and are kept distinct from verified `FALSE`.
#'
#' @param new_harm Logical scalar or `NA`: emerging serious adverse event or
#'   safety signal.
#' @param regulatory_withdrawal Logical scalar or `NA`: drug/device regulatory
#'   withdrawal or black-box restriction.
#' @param comparator_obsolete Logical scalar or `NA`: control or standard of
#'   care in the baseline review is obsolete.
#' @param critical_rob Logical scalar or `NA`: fraud, retraction, or critical
#'   risk of bias uncovered in pivotal studies.
#' @param reviewer Optional name or role of the human editor signing off.
#' @param notes Optional free-text editorial note.
#'
#' @return An object of class `"qualitative_checklist"`.
#' @export
qualitative_checklist <- function(new_harm = NA,
                                  regulatory_withdrawal = NA,
                                  comparator_obsolete = NA,
                                  critical_rob = NA,
                                  reviewer = NA_character_,
                                  notes = "") {
  chk_flag <- function(v, nm) {
    if (!is.logical(v) || length(v) != 1L) {
      stop(sprintf("`%s` must be TRUE, FALSE, or NA.", nm), call. = FALSE)
    }
    v
  }
  flags <- c(
    new_harm = chk_flag(new_harm, "new_harm"),
    regulatory_withdrawal = chk_flag(regulatory_withdrawal, "regulatory_withdrawal"),
    comparator_obsolete = chk_flag(comparator_obsolete, "comparator_obsolete"),
    critical_rob = chk_flag(critical_rob, "critical_rob")
  )
  structure(
    list(
      flags = flags,
      fired = names(flags)[!is.na(flags) & flags],
      unchecked = names(flags)[is.na(flags)],
      reviewer = as.character(reviewer)[1L],
      notes = as.character(notes)[1L]
    ),
    class = "qualitative_checklist"
  )
}

#' @export
print.grade_profile <- function(x, ...) {
  cat(sprintf("<grade_profile: %s certainty (starts at %s, desirable: %s)>\n",
              x$certainty, x$start_certainty, x$desirable_direction))
  cat(sprintf("  penalties : RoB %d, Inconsistency %d, Indirectness %d, Imprecision %d, PubBias %d\n",
              x$domains$risk_of_bias, x$domains$inconsistency,
              x$domains$indirectness, x$domains$imprecision,
              x$domains$publication_bias))
  if (!is.null(x$baseline_risk)) {
    cat(sprintf("  base risk : %.1f%%\n", 100 * x$baseline_risk))
  }
  if (!is.null(x$mid_lower)) {
    cat(sprintf("  MID zone  : [%.4f, %.4f]\n", x$mid_lower, x$mid_upper))
  }
  if (!is.null(x$magnitude_moderate)) {
    cat(sprintf("  magnitude : moderate >= %.4f, large >= %.4f\n",
                x$magnitude_moderate, x$magnitude_large))
  }
  if (!is.null(x$equivalence_margin)) {
    cat(sprintf("  equivalence: +/- %.4f (null target)\n", x$equivalence_margin))
  }
  if (!is.null(x$ois)) {
    cat(sprintf("  OIS       : %s participants\n", format(x$ois)))
  }
  invisible(x)
}

#' @export
print.grade_rules <- function(x, ...) {
  cat(sprintf("<grade_rules: profile '%s' (schema %s)>\n",
              if (!is.null(x$profile_id)) x$profile_id else "custom",
              x$schema_version))
  if (!is.null(x$source_sha256)) {
    cat(sprintf("  sha256    : %s\n", x$source_sha256))
  }
  cat(sprintf("  triggers  : monitor >= %.2f, prioritize >= %.2f, critical >= %.2f\n",
              x$surveillance$p_monitor, x$surveillance$p_prioritize, x$surveillance$p_critical))
  invisible(x)
}

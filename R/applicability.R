# Explicit applicability & domain guard (Codex spec, Module 6.1):
# Limited-domain cases must never receive a conclusive editorial verdict unless
# a human qualitative safety trigger forces [CRITICAL_SHIFT].
assess_applicability <- function(meta,
                                 profile,
                                 target_used_mid,
                                 n_new = numeric(0),
                                 p_very_low = NA_real_,
                                 tail_mass_trimmed = 0,
                                 lang = c("en", "es"),
                                 magnitude_thresholds = NULL,
                                 rules = NULL) {
  lang <- match.arg(lang)
  es <- (lang == "es")

  flags <- character(0)
  messages <- character(0)
  add_flag <- function(code, en_msg, es_msg) {
    flags <<- c(flags, code)
    messages <<- c(messages, if (es) es_msg else en_msg)
  }

  if (meta$k < 3L) {
    add_flag(
      "few_studies",
      sprintf("Baseline has only K = %d studies (< 3); outside validated HKSJ/Cochrane domain.", meta$k),
      sprintf("La l\u00ednea base tiene solo K = %d estudios (< 3); fuera del dominio validado HKSJ/Cochrane.", meta$k)
    )
  }

  has_explicit_mid <- !is.null(profile$mid_lower) && !is.null(profile$mid_upper)
  has_abs_risk <- !is.null(profile$baseline_risk) && !is.na(profile$baseline_risk)
  if (meta$measure == "MD" && !has_explicit_mid) {
    add_flag(
      "missing_contextual_mid",
      "Raw mean difference (MD) lacks a contextualized MID; clinical importance cannot be judged conclusively.",
      "La diferencia de medias (MD) no tiene un MID contextualizado; no puede juzgarse la importancia cl\u00ednica de forma concluyente."
    )
  }

  if (!(meta$measure %in% c("OR", "RR", "SMD")) && length(n_new) > 0L) {
    add_flag(
      "outside_validated_measure",
      sprintf("Measure '%s' is outside the Cochrane domain (OR, RR, SMD) on which default priors were evaluated.", meta$measure),
      sprintf("La medida '%s' est\u00e1 fuera del dominio Cochrane (OR, RR, SMD) en el que se evaluaron los priors por defecto.", meta$measure)
    )
  }

  if (length(n_new) > 10L) {
    add_flag(
      "large_candidate_batch",
      sprintf("M = %d candidate studies exceeds the 1-10 study range evaluated in simulation.", length(n_new)),
      sprintf("M = %d estudios candidatos supera el rango de 1 a 10 estudios evaluado en simulaci\u00f3n.", length(n_new))
    )
  }

  size_ratio <- if (length(n_new) >= 2L) max(n_new) / min(n_new) else 1
  if (size_ratio > 15) {
    add_flag(
      "extreme_size_ratio",
      sprintf("Candidate study size ratio (%.1fx) exceeds 15x; multi-study quadrature approximation error may be elevated.", size_ratio),
      sprintf("La raz\u00f3n de tama\u00f1os entre estudios candidatos (%.1fx) supera 15x; el error de aproximaci\u00f3n de la cuadratura puede aumentar.", size_ratio)
    )
  }

  if (is.finite(tail_mass_trimmed) && tail_mass_trimmed > 0.01) {
    add_flag(
      "excessive_tail_truncation",
      sprintf("Quadrature tail truncation (%.2f%%) exceeds 1%%; predictive uncertainty is excessive.", 100 * tail_mass_trimmed),
      sprintf("La cola truncada de la cuadratura (%.2f %%) supera 1 %%; la incertidumbre predictiva es excesiva.", 100 * tail_mass_trimmed)
    )
  }

  # Advisory caveat (not blocking on its own, but surfaced visibly):
  caveats <- character(0)
  if (!has_explicit_mid && !has_abs_risk && is_ratio_measure(meta$measure) && target_used_mid) {
    caveats <- c(caveats, if (es) {
      "Sin riesgo basal ni MID expl\u00edcito: se usaron umbrales relativos por defecto en escala logar\u00edtmica."
    } else {
      "No baseline risk or explicit MID supplied: default relative log-scale thresholds were used."
    })
  }
  if (!is.na(p_very_low) && p_very_low >= 0.80) {
    caveats <- c(caveats, if (es) {
      sprintf("Incertidumbre muy alta: %.1f %% de la masa predictiva queda en certeza GRADE muy baja.", 100 * p_very_low)
    } else {
      sprintf("Excessive uncertainty: %.1f%% of projected probability mass falls in very low GRADE certainty.", 100 * p_very_low)
    })
  }

  # Assumption marks: recorded and printed, but they do not change `status`
  # nor block a conclusive verdict (that decision is left to the user).
  assumption_flags <- character(0)
  assumption_messages <- character(0)
  if (!is.null(magnitude_thresholds) && isTRUE(magnitude_thresholds$is_default)) {
    assumption_flags <- c(assumption_flags, "default_magnitude_thresholds")
    assumption_messages <- c(assumption_messages,
                             magnitude_assumption_warning(magnitude_thresholds, rules, lang))
  }

  blocking_codes <- c("few_studies", "missing_contextual_mid",
                      "extreme_size_ratio", "excessive_tail_truncation")
  is_limited <- any(flags %in% blocking_codes)

  structure(
    list(
      status = if (is_limited) "limited" else if (length(flags) > 0L || length(caveats) > 0L) "applicable_with_caveats" else "applicable",
      is_conclusive_allowed = !is_limited,
      flags = flags,
      messages = messages,
      caveats = caveats,
      assumption_flags = assumption_flags,
      assumption_messages = assumption_messages,
      candidate_size_ratio = size_ratio
    ),
    class = "gradetrige_applicability"
  )
}

# Visible warning attached to results whenever the magnitude thresholds that
# drive Santesso statements (and the trivial-zone / OIS branches of the
# imprecision rating) were not supplied by the user.
magnitude_assumption_warning <- function(mt, rules, lang = "en") {
  es <- identical(lang, "es")
  if (is.null(mt) || identical(mt$source, "user")) {
    return(character(0))
  }
  rfb <- rules$magnitude_ratio_fallback
  if (is.null(rfb)) rfb <- DEFAULT_RULE_SECTIONS$magnitude_ratio_fallback
  mult <- rules$magnitude_mid_multipliers
  if (is.null(mult)) mult <- DEFAULT_RULE_SECTIONS$magnitude_mid_multipliers
  switch(mt$source,
    default_mid_multipliers = if (es) {
      sprintf(paste0(
        "Umbrales de efecto moderado y grande por defecto: %g x MID y %g x MID ",
        "(regla `magnitude_mid_multipliers` de gradetrige, sin fuente en las gu\u00edas). ",
        "GRADE 26 deja estos umbrales al equipo de la revisi\u00f3n o a los decisores; ",
        "ind\u00edquelos con `magnitude_moderate` y `magnitude_large` en grade_profile()."),
        mult$moderate, mult$large)
    } else {
      sprintf(paste0(
        "Default moderate and large effect thresholds: %g x MID and %g x MID ",
        "(gradetrige rule `magnitude_mid_multipliers`, no guideline source). ",
        "GRADE 26 leaves these thresholds to the review team or decision makers; ",
        "supply `magnitude_moderate` and `magnitude_large` in grade_profile()."),
        mult$moderate, mult$large)
    },
    default_rd_table = if (es) {
      sprintf(paste0(
        "Sin MID expl\u00edcito: se usaron los umbrales de diferencia de riesgo del perfil ",
        "de reglas (`magnitude_rd`: peque\u00f1o %g, moderado %g, grande %g), que son ",
        "valores por defecto de gradetrige."),
        rules$magnitude_rd$small, rules$magnitude_rd$moderate, rules$magnitude_rd$large)
    } else {
      sprintf(paste0(
        "No explicit MID: the rule profile's risk-difference thresholds ",
        "(`magnitude_rd`: small %g, moderate %g, large %g) were used; they are ",
        "gradetrige defaults."),
        rules$magnitude_rd$small, rules$magnitude_rd$moderate, rules$magnitude_rd$large)
    },
    default_smd_table = if (es) {
      sprintf(paste0(
        "Sin MID expl\u00edcito: se usaron los umbrales de SMD del perfil de reglas ",
        "(`magnitude_smd`: peque\u00f1o %g, moderado %g, grande %g), convenciones ",
        "gen\u00e9ricas que no fijan las gu\u00edas GRADE."),
        rules$magnitude_smd$small, rules$magnitude_smd$moderate, rules$magnitude_smd$large)
    } else {
      sprintf(paste0(
        "No explicit MID: the rule profile's SMD thresholds (`magnitude_smd`: ",
        "small %g, moderate %g, large %g) were used; they are generic conventions ",
        "not set by GRADE guidance."),
        rules$magnitude_smd$small, rules$magnitude_smd$moderate, rules$magnitude_smd$large)
    },
    default_ratio_fallback = if (es) {
      sprintf(paste0(
        "Se usaron umbrales relativos sin fuente en las gu\u00edas (RR %g peque\u00f1o, ",
        "%g moderado, %g grande; regla `magnitude_ratio_fallback`). Core GRADE 2 ",
        "pide fijar el MID sobre efectos absolutos: indique `baseline_risk` y el MID."),
        rfb$mid_rr, rules$imprecision$large_effect_rr, rfb$large_rr)
    } else {
      sprintf(paste0(
        "Relative thresholds without guideline source were used (RR %g small, ",
        "%g moderate, %g large; rule `magnitude_ratio_fallback`). Core GRADE 2 ",
        "requires MIDs on absolute effects: supply `baseline_risk` and an MID."),
        rfb$mid_rr, rules$imprecision$large_effect_rr, rfb$large_rr)
    },
    if (es) {
      paste0(
        "Objetivo nulo en una medida no relativa: todo estimador puntual distinto de ",
        "cero se rotula como efecto moderado en el enunciado de Santesso; la magnitud ",
        "no se juzga.")
    } else {
      paste0(
        "Null target on a non-ratio measure: every non-zero point estimate is ",
        "labelled a moderate effect in the Santesso statement; magnitude is not judged.")
    }
  )
}

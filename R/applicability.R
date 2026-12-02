# Explicit applicability & domain guard (Codex spec, Module 6.1):
# Limited-domain cases must never receive a conclusive editorial verdict unless
# a human qualitative safety trigger forces [CRITICAL_SHIFT].
assess_applicability <- function(meta,
                                 profile,
                                 target_used_mid,
                                 n_new = numeric(0),
                                 p_very_low = NA_real_,
                                 tail_mass_trimmed = 0,
                                 lang = c("en", "es")) {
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
      candidate_size_ratio = size_ratio
    ),
    class = "gradetrige_applicability"
  )
}

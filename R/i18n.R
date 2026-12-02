#' Generate a Standardized GRADE Informative Statement (Santesso et al., 2020)
#'
#' Translates an outcome's GRADE certainty tier (`"high"`, `"moderate"`, `"low"`,
#' `"very_low"`), effect magnitude category (`"large"`, `"moderate"`, `"small"`,
#' `"trivial"`), and effect direction (`"decrease"`, `"increase"`, `"trivial"`)
#' into a standardized plain-language statement following Table 1 of GRADE
#' Guidelines 26 (Santesso et al., 2020 <doi:10.1016/j.jclinepi.2019.10.014>),
#' in English (`"en"`) or Spanish (`"es"`).
#'
#' @param certainty Character vector of GRADE certainty tiers (`"high"`,
#'   `"moderate"`, `"low"`, `"very_low"`).
#' @param magnitude Character vector of effect-size categories judged from the
#'   point estimate (`"large"`, `"moderate"`, `"small"`, `"trivial"`).
#' @param direction Character vector indicating direction of the point estimate
#'   on the raw outcome (`"decrease"`, `"increase"`, or `"trivial"`).
#' @param intervention Name of the intervention (`"X"` by default).
#' @param outcome_label Name of the clinical outcome (`"the outcome"` /
#'   `"el desenlace"` by default).
#' @param lang Output language: `"en"` (default) or `"es"`.
#'
#' @return Character vector of standardized GRADE informative statements.
#' @export
#'
#' @examples
#' format_santesso_statement("moderate", "moderate", "decrease",
#'                           intervention = "Corticosteroids",
#'                           outcome_label = "mortality", lang = "en")
#' format_santesso_statement("moderate", "moderate", "decrease",
#'                           intervention = "Los corticosteroides",
#'                           outcome_label = "la mortalidad", lang = "es")
format_santesso_statement <- function(certainty,
                                      magnitude,
                                      direction,
                                      intervention = NULL,
                                      outcome_label = NULL,
                                      lang = c("en", "es")) {
  lang <- match.arg(lang)
  if (is.null(intervention)) {
    intervention <- if (lang == "es") "La intervenci\u00f3n" else "The intervention"
  }
  if (is.null(outcome_label)) {
    outcome_label <- if (lang == "es") "el desenlace" else "the outcome"
  }

  n <- max(length(certainty), length(magnitude), length(direction))
  certainty <- rep_len(as.character(certainty), n)
  magnitude <- rep_len(as.character(magnitude), n)
  direction <- rep_len(as.character(direction), n)

  out <- character(n)
  for (i in seq_len(n)) {
    cert <- certainty[i]
    mag <- magnitude[i]
    dir <- direction[i]

    if (cert == "very_low") {
      out[i] <- if (lang == "es") {
        sprintf("La evidencia es muy incierta sobre el efecto de %s en %s.",
                intervention, outcome_label)
      } else {
        sprintf("The evidence is very uncertain about the effect of %s on %s.",
                intervention, outcome_label)
      }
      next
    }

    if (mag == "trivial" || dir == "trivial") {
      out[i] <- switch(cert,
        high = if (lang == "es") {
          sprintf("%s produce poca o ninguna diferencia en %s.", intervention, outcome_label)
        } else {
          sprintf("%s results in little to no difference in %s.", intervention, outcome_label)
        },
        moderate = if (lang == "es") {
          sprintf("%s probablemente produce poca o ninguna diferencia en %s.", intervention, outcome_label)
        } else {
          sprintf("%s probably results in little to no difference in %s.", intervention, outcome_label)
        },
        low = if (lang == "es") {
          sprintf("%s puede producir poca o ninguna diferencia en %s.", intervention, outcome_label)
        } else {
          sprintf("%s may result in little to no difference in %s.", intervention, outcome_label)
        }
      )
      next
    }

    if (lang == "en") {
      noun_dir <- if (dir == "decrease") "reduction" else "increase"
      verb_high <- if (dir == "decrease") "reduces" else "increases"
      verb_inf <- if (dir == "decrease") "reduce" else "increase"

      out[i] <- switch(cert,
        high = switch(mag,
          large = sprintf("%s results in a large %s in %s.", intervention, noun_dir, outcome_label),
          moderate = sprintf("%s %s %s.", intervention, verb_high, outcome_label),
          small = sprintf("%s %s %s slightly.", intervention, verb_high, outcome_label)
        ),
        moderate = switch(mag,
          large = sprintf("%s probably results in a large %s in %s.", intervention, noun_dir, outcome_label),
          moderate = sprintf("%s probably %s %s.", intervention, verb_high, outcome_label),
          small = sprintf("%s probably %s %s slightly.", intervention, verb_high, outcome_label)
        ),
        low = switch(mag,
          large = sprintf("%s may result in a large %s in %s.", intervention, noun_dir, outcome_label),
          moderate = sprintf("%s may %s %s.", intervention, verb_inf, outcome_label),
          small = sprintf("%s may %s %s slightly.", intervention, verb_inf, outcome_label)
        )
      )
    } else {
      noun_dir <- if (dir == "decrease") "reducci\u00f3n" else "aumento"
      art_noun <- if (dir == "decrease") "una gran reducci\u00f3n" else "un gran aumento"
      verb_pres <- if (dir == "decrease") "reduce" else "aumenta"
      verb_inf <- if (dir == "decrease") "reducir" else "aumentar"

      out[i] <- switch(cert,
        high = switch(mag,
          large = sprintf("%s produce %s en %s.", intervention, art_noun, outcome_label),
          moderate = sprintf("%s %s %s.", intervention, verb_pres, outcome_label),
          small = sprintf("%s %s ligeramente %s.", intervention, verb_pres, outcome_label)
        ),
        moderate = switch(mag,
          large = sprintf("%s probablemente produce %s en %s.", intervention, art_noun, outcome_label),
          moderate = sprintf("%s probablemente %s %s.", intervention, verb_pres, outcome_label),
          small = sprintf("%s probablemente %s ligeramente %s.", intervention, verb_pres, outcome_label)
        ),
        low = switch(mag,
          large = sprintf("%s puede producir %s en %s.", intervention, art_noun, outcome_label),
          moderate = sprintf("%s puede %s %s.", intervention, verb_inf, outcome_label),
          small = sprintf("%s puede %s ligeramente %s.", intervention, verb_inf, outcome_label)
        )
      )
    }
  }
  out
}

# Canonical semantic key (certainty x magnitude x direction, collapsing all
# very_low states into one class as Santesso Table 1 specifies).
santesso_statement_key <- function(certainty, magnitude, direction) {
  eff <- ifelse(magnitude == "trivial" | direction == "trivial", "trivial",
                paste0(magnitude, "_", direction))
  ifelse(certainty == "very_low", "very_low:uncertain", paste0(certainty, ":", eff))
}

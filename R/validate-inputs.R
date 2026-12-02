#' Pre-Flight Clinical Validation and Graceful Degradation Check
#'
#' Inspects study-level meta-analysis inputs before invoking numerical solvers,
#' catching zero-event cells, double-zero studies, missing or non-positive
#' standard errors, mixed effect measures, duplicate study identifiers, and
#' small study counts (`K < 3`). Emits structured, clinician-readable messages
#' in English (`"en"`) or Spanish (`"es"`) identifying the exact row or study
#' causing each issue instead of cryptic numerical failures.
#'
#' @param data A data frame of study rows or a list with `yi`, `sei`, and `ni`.
#' @param measure Optional expected comparative measure (`"OR"`, `"RR"`, `"RD"`,
#'   `"MD"`, `"SMD"`, `"HR"`, `"IRR"`, `"ROM"`).
#' @param lang Diagnostic message language: `"en"` (default) or `"es"`.
#'
#' @return An object of class `"gradetrige_validation"` with logical fields
#'   `ok` (safe to compute), `degraded` (computable with caveats, such as
#'   `K == 2` or continuity-corrected zero cells), `issues` (data frame of
#'   row-level findings with `severity`, `code`, `row`, `study`, and `message`),
#'   and `clean_data` (usable rows ready for [analyse_meta()] or
#'   [project_update()]).
#' @export
#'
#' @examples
#' df <- data.frame(
#'   study = c("Trial A", "Trial B", "Trial C"),
#'   yi = c(-0.40, -0.25, NA_real_),
#'   sei = c(0.18, 0.22, 0.15),
#'   ni = c(120, 150, 90)
#' )
#' validate_inputs(df, measure = "OR", lang = "es")
validate_inputs <- function(data, measure = NULL, lang = c("en", "es")) {
  lang <- match.arg(lang)
  tr <- function(en, es) if (lang == "es") es else en

  issues <- list()
  add_issue <- function(severity, code, row_idx, study_lbl, en, es) {
    issues[[length(issues) + 1L]] <<- data.frame(
      severity = severity,
      code = code,
      row = as.integer(row_idx),
      study = as.character(study_lbl),
      message = tr(en, es),
      stringsAsFactors = FALSE
    )
  }

  if (is.list(data) && !is.data.frame(data)) {
    if (!all(c("yi", "sei") %in% names(data))) {
      stop(tr("Input list must contain `yi` and `sei`.",
              "La lista de entrada debe contener `yi` y `sei`."), call. = FALSE)
    }
    n_len <- max(length(data$yi), length(data$sei))
    pad <- function(v) { length(v) <- n_len; v }
    data <- data.frame(
      study = if (!is.null(data$study)) pad(as.character(data$study)) else paste0("Study_", seq_len(n_len)),
      yi = as.numeric(pad(data$yi)),
      sei = as.numeric(pad(data$sei)),
      ni = if (!is.null(data$ni)) as.numeric(pad(data$ni)) else rep(NA_real_, n_len),
      stringsAsFactors = FALSE
    )
  }

  if (!is.data.frame(data) || nrow(data) == 0L) {
    add_issue("error", "empty_input", NA_integer_, NA_character_,
              "Input table contains no study rows.",
              "La tabla de entrada no contiene filas de estudios.")
    return(finalize_validation(issues, data.frame(), lang))
  }

  n_rows <- nrow(data)
  study_col <- if ("study" %in% names(data)) as.character(data$study) else paste0("Row_", seq_len(n_rows))
  study_col[is.na(study_col) | !nzchar(trimws(study_col))] <- paste0("Row_", which(is.na(study_col) | !nzchar(trimws(study_col))))

  if ("measure" %in% names(data)) {
    ms <- unique(stats::na.omit(trimws(as.character(data$measure))))
    if (length(ms) > 1L) {
      add_issue(
        "error", "mixed_measures", NA_integer_, NA_character_,
        sprintf("Mixed effect measures found in the same outcome (%s); separate outcomes before pooling.",
                paste(ms, collapse = ", ")),
        sprintf("Se encontraron medidas de efecto mezcladas en el mismo desenlace (%s); separe los desenlaces antes de agrupar.",
                paste(ms, collapse = ", "))
      )
    } else if (length(ms) == 1L && is.null(measure)) {
      measure <- ms
    }
  }

  if (!is.null(measure) && !(measure %in% SUPPORTED_MEASURES)) {
    add_issue(
      "error", "unsupported_measure", NA_integer_, NA_character_,
      sprintf("Effect measure '%s' is not supported (expected one of: %s).",
              measure, paste(SUPPORTED_MEASURES, collapse = ", ")),
      sprintf("La medida de efecto '%s' no es compatible (se esperaba una de: %s).",
              measure, paste(SUPPORTED_MEASURES, collapse = ", "))
    )
  }

  # Detect duplicate studies within the same analysis/subgroup
  dup_idx <- which(duplicated(tolower(trimws(study_col))))
  for (r in dup_idx) {
    add_issue(
      "warning", "duplicate_study", r, study_col[r],
      sprintf("Row %d ('%s'): repeated study identifier; verify subgroups or multi-arm dependence.",
              r, study_col[r]),
      sprintf("Fila %d ('%s'): identificador de estudio repetido; verifique subgrupos o dependencia multibrazo.",
              r, study_col[r])
    )
  }

  has_raw_dich <- all(c("e1", "n1", "e2", "n2") %in% names(data))
  has_raw_cont <- all(c("m1", "sd1", "n1", "m2", "sd2", "n2") %in% names(data))

  yi <- if ("yi" %in% names(data)) suppressWarnings(as.numeric(data$yi)) else rep(NA_real_, n_rows)
  sei <- if ("sei" %in% names(data)) suppressWarnings(as.numeric(data$sei)) else rep(NA_real_, n_rows)
  ni <- if ("ni" %in% names(data)) suppressWarnings(as.numeric(data$ni)) else rep(NA_real_, n_rows)

  if (has_raw_dich && any(is.na(yi) | is.na(sei))) {
    eff_m <- if (is.null(measure) || !(measure %in% c("OR", "RR", "RD"))) "OR" else measure
    e1 <- suppressWarnings(as.numeric(data$e1)); n1 <- suppressWarnings(as.numeric(data$n1))
    e2 <- suppressWarnings(as.numeric(data$e2)); n2 <- suppressWarnings(as.numeric(data$n2))
    for (r in seq_len(n_rows)) {
      if (!all(is.finite(c(e1[r], n1[r], e2[r], n2[r]))) || n1[r] <= 0 || n2[r] <= 0 ||
          e1[r] < 0 || e2[r] < 0 || e1[r] > n1[r] || e2[r] > n2[r]) {
        add_issue(
          "error", "invalid_counts", r, study_col[r],
          sprintf("Row %d ('%s'): invalid event or participant counts.", r, study_col[r]),
          sprintf("Fila %d ('%s'): conteos de eventos o participantes no v\u00e1lidos.", r, study_col[r])
        )
        next
      }
      a <- e1[r]; b <- n1[r] - e1[r]; cc <- e2[r]; d <- n2[r] - e2[r]
      ni[r] <- n1[r] + n2[r]
      if ((a == 0 && cc == 0) || (b == 0 && d == 0)) {
        if (eff_m %in% c("OR", "RR")) {
          add_issue(
            "warning", "double_zero_excluded", r, study_col[r],
            sprintf("Row %d ('%s'): zero events (or all events) in both arms; excluded for ratio measure %s.",
                    r, study_col[r], eff_m),
            sprintf("Fila %d ('%s'): cero eventos (o todos eventos) en ambos brazos; excluida para la medida de raz\u00f3n %s.",
                    r, study_col[r], eff_m)
          )
          next
        }
      }
      if (a == 0 || b == 0 || cc == 0 || d == 0) {
        add_issue(
          "info", "zero_cell_corrected", r, study_col[r],
          sprintf("Row %d ('%s'): zero cell detected; 0.5 continuity adjustment applied.",
                  r, study_col[r]),
          sprintf("Fila %d ('%s'): celda con cero detectada; se aplic\u00f3 correcci\u00f3n de continuidad de 0.5.",
                  r, study_col[r])
        )
        adj <- 0.5
      } else {
        adj <- 0.0
      }
      if (is.na(yi[r]) || is.na(sei[r])) {
        if (eff_m == "OR") {
          yi[r] <- log(((a + adj) * (d + adj)) / ((b + adj) * (cc + adj)))
          sei[r] <- sqrt(1 / (a + adj) + 1 / (b + adj) + 1 / (cc + adj) + 1 / (d + adj))
        } else if (eff_m == "RR") {
          yi[r] <- log(((a + adj) / (n1[r] + 2 * adj)) / ((cc + adj) / (n2[r] + 2 * adj)))
          sei[r] <- sqrt(1 / (a + adj) - 1 / (n1[r] + 2 * adj) + 1 / (cc + adj) - 1 / (n2[r] + 2 * adj))
        } else {
          p1 <- (a + adj) / (n1[r] + 2 * adj); p2 <- (cc + adj) / (n2[r] + 2 * adj)
          yi[r] <- p1 - p2
          sei[r] <- sqrt(p1 * (1 - p1) / (n1[r] + 2 * adj) + p2 * (1 - p2) / (n2[r] + 2 * adj))
        }
      }
    }
  } else if (has_raw_cont && any(is.na(yi) | is.na(sei))) {
    eff_m <- if (is.null(measure) || !(measure %in% c("MD", "SMD"))) "SMD" else measure
    m1 <- suppressWarnings(as.numeric(data$m1)); sd1 <- suppressWarnings(as.numeric(data$sd1))
    n1 <- suppressWarnings(as.numeric(data$n1)); m2 <- suppressWarnings(as.numeric(data$m2))
    sd2 <- suppressWarnings(as.numeric(data$sd2)); n2 <- suppressWarnings(as.numeric(data$n2))
    for (r in seq_len(n_rows)) {
      if (!all(is.finite(c(m1[r], sd1[r], n1[r], m2[r], sd2[r], n2[r]))) ||
          sd1[r] <= 0 || sd2[r] <= 0 || n1[r] < 2 || n2[r] < 2) {
        add_issue(
          "error", "invalid_continuous_sd", r, study_col[r],
          sprintf("Row %d ('%s'): missing or non-positive SD or arm size < 2.", r, study_col[r]),
          sprintf("Fila %d ('%s'): desviaci\u00f3n est\u00e1ndar faltante o no positiva, o tama\u00f1o por brazo < 2.", r, study_col[r])
        )
        next
      }
      ni[r] <- n1[r] + n2[r]
      if (is.na(yi[r]) || is.na(sei[r])) {
        if (eff_m == "MD") {
          yi[r] <- m1[r] - m2[r]
          sei[r] <- sqrt(sd1[r]^2 / n1[r] + sd2[r]^2 / n2[r])
        } else {
          df <- n1[r] + n2[r] - 2
          sp <- sqrt(((n1[r] - 1) * sd1[r]^2 + (n2[r] - 1) * sd2[r]^2) / df)
          j_corr <- exp(lgamma(df / 2) - log(sqrt(df / 2)) - lgamma((df - 1) / 2))
          yi[r] <- j_corr * (m1[r] - m2[r]) / sp
          sei[r] <- sqrt((n1[r] + n2[r]) / (n1[r] * n2[r]) + yi[r]^2 / (2 * (n1[r] + n2[r])))
        }
      }
    }
  }

  keep <- rep(TRUE, n_rows)
  for (r in seq_len(n_rows)) {
    if (!is.finite(yi[r])) {
      keep[r] <- FALSE
      # Avoid double-reporting if already reported as double_zero_excluded or invalid_counts
      already <- any(vapply(issues, function(x) identical(x$row, as.integer(r)), logical(1)))
      if (!already) {
        add_issue(
          "error", "missing_effect", r, study_col[r],
          sprintf("Row %d ('%s'): missing or non-finite effect estimate `yi`.", r, study_col[r]),
          sprintf("Fila %d ('%s'): estimaci\u00f3n de efecto `yi` faltante o no finita.", r, study_col[r])
        )
      }
      next
    }
    if (!is.finite(sei[r]) || sei[r] <= 0) {
      keep[r] <- FALSE
      add_issue(
        "error", "invalid_se", r, study_col[r],
        sprintf("Row %d ('%s'): standard error `sei` must be finite and strictly positive.", r, study_col[r]),
        sprintf("Fila %d ('%s'): el error est\u00e1ndar `sei` debe ser finito y estrictamente positivo.", r, study_col[r])
      )
      next
    }
    if (!is.na(ni[r]) && (!is.finite(ni[r]) || ni[r] < 2)) {
      keep[r] <- FALSE
      add_issue(
        "error", "invalid_ni", r, study_col[r],
        sprintf("Row %d ('%s'): participant count `ni` must be at least 2.", r, study_col[r]),
        sprintf("Fila %d ('%s'): el n\u00famero de participantes `ni` debe ser al menos 2.", r, study_col[r])
      )
    }
  }

  clean_df <- data.frame(
    study = study_col[keep],
    yi = yi[keep],
    sei = sei[keep],
    vi = sei[keep]^2,
    ni = ni[keep],
    stringsAsFactors = FALSE
  )

  k_valid <- nrow(clean_df)
  if (k_valid < 2L) {
    add_issue(
      "error", "insufficient_studies", NA_integer_, NA_character_,
      sprintf("Only %d valid study row(s) remain; at least 2 are required for meta-analysis.", k_valid),
      sprintf("Solo quedan %d fila(s) v\u00e1lidas de estudios; se requieren al menos 2 para el metaan\u00e1lisis.", k_valid)
    )
  } else if (k_valid == 2L) {
    add_issue(
      "warning", "small_k_two_studies", NA_integer_, NA_character_,
      "Only K = 2 valid studies: Cochrane's decision tree falls back to the Wald interval and prediction intervals with k - 2 degrees of freedom are undefined.",
      "Solo K = 2 estudios v\u00e1lidos: el \u00e1rbol de decisi\u00f3n de Cochrane usa el intervalo de Wald y el intervalo de predicci\u00f3n con k - 2 grados de libertad no est\u00e1 definido."
    )
  }

  finalize_validation(issues, clean_df, lang)
}

finalize_validation <- function(issues_list, clean_df, lang) {
  issues_df <- if (length(issues_list) == 0L) {
    data.frame(
      severity = character(0),
      code = character(0),
      row = integer(0),
      study = character(0),
      message = character(0),
      stringsAsFactors = FALSE
    )
  } else {
    do.call(rbind, issues_list)
  }

  has_fatal <- any(issues_df$code %in% c("empty_input", "mixed_measures",
                                         "unsupported_measure", "insufficient_studies"))
  ok <- !has_fatal && nrow(clean_df) >= 2L
  degraded <- ok && nrow(issues_df) > 0L

  structure(
    list(
      ok = ok,
      degraded = degraded,
      k_valid = nrow(clean_df),
      issues = issues_df,
      clean_data = clean_df,
      lang = lang
    ),
    class = "gradetrige_validation"
  )
}

#' @export
print.gradetrige_validation <- function(x, ...) {
  status <- if (!x$ok) "FAILED" else if (x$degraded) "VALID_WITH_WARNINGS" else "VALID"
  cat(sprintf("<gradetrige_validation: %s (%d usable studies)>\n", status, x$k_valid))
  if (nrow(x$issues) > 0L) {
    for (i in seq_len(nrow(x$issues))) {
      cat(sprintf("  [%s] %s\n", toupper(x$issues$severity[i]), x$issues$message[i]))
    }
  }
  invisible(x)
}

#' Load Public Anonymised Reference Benchmark Cases
#'
#' Returns the bundled set of anonymised historical-style meta-analysis and
#' surveillance benchmark cases (`inst/extdata/benchmark/reference-cases.json`)
#' covering the engine's operationalisation of Core GRADE 2/3 decision rules, Santesso statement transitions,
#' qualitative safety overrides, and applicability-domain boundaries.
#'
#' @return A list with `schema`, `description`, `file_sha256`, and `cases`
#'   (list of structured benchmark case definitions).
#' @export
reference_benchmark_cases <- function() {
  rlang::check_installed("jsonlite", reason = "to read the bundled reference benchmark JSON")
  path <- system.file("extdata", "benchmark", "reference-cases.json",
                      package = "gradetrige")
  if (!nzchar(path) || !file.exists(path)) {
    stop("Bundled reference benchmark file `reference-cases.json` not found.",
         call. = FALSE)
  }
  raw <- jsonlite::fromJSON(path, simplifyVector = TRUE, simplifyDataFrame = FALSE)
  raw$file_sha256 <- sha256_digest(path, file = TRUE)
  raw
}

#' Evaluate the Public Anonymised Reference Benchmark
#'
#' Runs every case in [reference_benchmark_cases()] through [audit_grade_update()]
#' or [surveil_outcome()] and verifies every expected GRADE transition,
#' applicability status, and editorial verdict. Useful for reproducible
#' regression checks after changing rules or profiles.
#'
#' @param rules A [load_grade_rules()] specification (defaults to `"default"`).
#' @param engine Execution backend: `"auto"` (default), `"cpp"`, or `"r"`.
#'
#' @return A list of class `"gradetrige_benchmark"` containing `summary`
#'   (data frame with one row per case), `all_passed` (logical scalar),
#'   `benchmark_sha256`, and `results` (named list of raw case outputs).
#' @export
evaluate_reference_benchmark <- function(rules = load_grade_rules("default"),
                                         engine = c("auto", "cpp", "r")) {
  engine <- match.arg(engine)
  bm <- reference_benchmark_cases()
  rows <- list()
  results <- list()

  for (cs in bm$cases) {
    cid <- cs$case_id
    p <- cs$profile
    prof <- grade_profile(
      certainty = p$certainty,
      start_certainty = if (is.null(p$start_certainty)) "high" else p$start_certainty,
      risk_of_bias = as.integer(p$risk_of_bias),
      inconsistency = as.integer(p$inconsistency),
      indirectness = as.integer(p$indirectness),
      imprecision = as.integer(p$imprecision),
      publication_bias = as.integer(p$publication_bias),
      mid_lower = p$mid_lower,
      mid_upper = p$mid_upper,
      ois = p$ois,
      baseline_risk = p$baseline_risk,
      desirable_direction = if (is.null(p$desirable_direction)) "lower" else p$desirable_direction
    )

    qual <- if (!is.null(cs$qualitative)) {
      do.call(qualitative_checklist, cs$qualitative)
    } else {
      qualitative_checklist()
    }

    base_meta <- analyse_meta(
      yi = as.numeric(cs$baseline$yi),
      sei = as.numeric(cs$baseline$sei),
      ni = as.numeric(cs$baseline$ni),
      measure = cs$measure,
      engine = engine
    )

    res <- if (identical(cs$mode, "observed_audit")) {
      upd_meta <- analyse_meta(
        yi = as.numeric(cs$updated$yi),
        sei = as.numeric(cs$updated$sei),
        ni = as.numeric(cs$updated$ni),
        measure = cs$measure,
        engine = engine
      )
      audit_grade_update(
        baseline = base_meta, updated = upd_meta,
        profile = prof, rules = rules, qualitative = qual
      )
    } else {
      surveil_outcome(
        baseline = base_meta,
        n_new = as.numeric(cs$n_new),
        profile = prof, rules = rules, qualitative = qual,
        engine = engine
      )
    }

    results[[cid]] <- res
    exp <- cs$expected
    checks <- logical(0)
    if (!is.null(exp$grade_transition)) {
      checks <- c(checks, identical(res$grade_transition, exp$grade_transition))
    }
    if (!is.null(exp$certainty_updated)) {
      checks <- c(checks, identical(res$certainty_updated, exp$certainty_updated))
    }
    if (!is.null(exp$inconsistency_updated)) {
      checks <- c(checks, identical(as.integer(res$domains_updated$inconsistency),
                                    as.integer(exp$inconsistency_updated)))
    }
    if (!is.null(exp$imprecision_lt_zero) && isTRUE(exp$imprecision_lt_zero)) {
      checks <- c(checks, res$domains_updated$imprecision < 0L)
    }
    if (!is.null(exp$statement_changed)) {
      checks <- c(checks, identical(isTRUE(res$statement_changed), isTRUE(exp$statement_changed)))
    }
    if (!is.null(exp$applicability_status)) {
      checks <- c(checks, identical(res$applicability$status, exp$applicability_status))
    }
    if (!is.null(exp$editorial_verdict_in)) {
      checks <- c(checks, res$editorial_verdict %in% as.character(exp$editorial_verdict_in))
    }

    rows[[length(rows) + 1L]] <- data.frame(
      case_id = cid,
      mode = cs$mode,
      measure = cs$measure,
      editorial_verdict = res$editorial_verdict,
      applicability = res$applicability$status,
      passed = length(checks) > 0L && all(checks),
      stringsAsFactors = FALSE
    )
  }

  summary_df <- do.call(rbind, rows)
  structure(
    list(
      summary = summary_df,
      all_passed = all(summary_df$passed),
      benchmark_sha256 = bm$file_sha256,
      results = results
    ),
    class = "gradetrige_benchmark"
  )
}

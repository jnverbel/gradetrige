# Machine-to-machine API payload handlers (used by inst/api/plumber.R and
# directly testable in R without a running HTTP server)

parse_api_payload <- function(body) {
  if (is.character(body) && length(body) == 1L) {
    rlang::check_installed("jsonlite", reason = "to parse JSON API requests")
    return(jsonlite::fromJSON(body, simplifyVector = TRUE, simplifyDataFrame = FALSE))
  }
  if (is.list(body)) return(body)
  stop("API request body must be a JSON string or R list.", call. = FALSE)
}

build_profile_from_list <- function(p) {
  if (is.null(p)) return(grade_profile("moderate", imprecision = -1L))
  grade_profile(
    certainty = if (is.null(p$certainty)) "moderate" else as.character(p$certainty),
    start_certainty = if (is.null(p$start_certainty)) "high" else as.character(p$start_certainty),
    risk_of_bias = if (is.null(p$risk_of_bias)) 0L else as.integer(p$risk_of_bias),
    inconsistency = if (is.null(p$inconsistency)) 0L else as.integer(p$inconsistency),
    indirectness = if (is.null(p$indirectness)) 0L else as.integer(p$indirectness),
    imprecision = if (is.null(p$imprecision)) 0L else as.integer(p$imprecision),
    publication_bias = if (is.null(p$publication_bias)) 0L else as.integer(p$publication_bias),
    mid_lower = p$mid_lower,
    mid_upper = p$mid_upper,
    ois = p$ois,
    baseline_risk = p$baseline_risk,
    desirable_direction = if (is.null(p$desirable_direction)) "lower" else as.character(p$desirable_direction)
  )
}

build_qual_from_list <- function(q) {
  if (is.null(q) || !is.list(q)) return(qualitative_checklist())
  qualitative_checklist(
    new_harm = if (is.null(q$new_harm)) NA else isTRUE(q$new_harm),
    regulatory_withdrawal = if (is.null(q$regulatory_withdrawal)) NA else isTRUE(q$regulatory_withdrawal),
    comparator_obsolete = if (is.null(q$comparator_obsolete)) NA else isTRUE(q$comparator_obsolete),
    critical_rob = if (is.null(q$critical_rob)) NA else isTRUE(q$critical_rob),
    reviewer = if (is.null(q$reviewer)) NA_character_ else as.character(q$reviewer),
    notes = if (is.null(q$notes)) "" else as.character(q$notes)
  )
}

#' Handle a Single-Outcome API Triage Request
#'
#' Processes a structured JSON string or R list matching the
#' `POST /triage/single` contract and returns a serialisable summary list with
#' separated `prediction`, `recommendation`, `rule_trace`, and `audit_trail`.
#'
#' @param body JSON string or R list containing `yi`, `sei`, `ni`, `measure`,
#'   `n_new`, and optional `profile`, `rules_profile`, `qualitative`, and
#'   `lang`.
#'
#' @return A plain R list ready for JSON serialisation.
#' @export
handle_triage_single <- function(body) {
  req <- parse_api_payload(body)
  if (is.null(req$yi) || is.null(req$sei)) {
    stop("Request must include numeric vectors `yi` and `sei`.", call. = FALSE)
  }
  meas <- if (is.null(req$measure)) "OR" else as.character(req$measure)
  ni <- if (is.null(req$ni)) NULL else as.numeric(req$ni)
  base <- analyse_meta(
    yi = as.numeric(req$yi),
    sei = as.numeric(req$sei),
    ni = ni,
    measure = meas
  )
  prof <- build_profile_from_list(req$profile)
  rules_id <- if (is.null(req$rules_profile)) "default" else as.character(req$rules_profile)
  rules <- load_grade_rules(rules_id)
  qual <- build_qual_from_list(req$qualitative)
  lang <- if (is.null(req$lang)) "en" else match.arg(as.character(req$lang), c("en", "es"))
  n_new <- if (is.null(req$n_new)) numeric(0) else as.numeric(req$n_new)

  res <- surveil_outcome(
    baseline = base,
    n_new = n_new,
    profile = prof,
    rules = rules,
    qualitative = qual,
    lang = lang
  )

  list(
    ok = TRUE,
    mode = res$mode,
    editorial_verdict = res$editorial_verdict,
    applicability_status = res$applicability$status,
    prediction = unclass(res$prediction),
    recommendation = list(
      editorial_verdict = res$recommendation$editorial_verdict,
      is_conclusive = res$recommendation$is_conclusive,
      automated_clinical_decision = res$recommendation$automated_clinical_decision,
      requires_human_confirmation = res$recommendation$requires_human_confirmation,
      applicability_flags = res$applicability$flags,
      applicability_messages = res$applicability$messages,
      applicability_caveats = res$applicability$caveats
    ),
    rule_trace = res$rule_trace,
    audit_trail = unclass(res$audit_trail)
  )
}

#' Handle a Multi-Review Portfolio API Triage Request
#'
#' Processes a structured JSON string or R list matching the
#' `POST /triage/portfolio` contract, isolating per-review errors and returning
#' a risk-prioritised table of triage verdicts.
#'
#' @param body JSON string or R list containing `items` (list of single-outcome
#'   requests, each with an optional `review_id`) and optional `rules_profile`
#'   and `lang`.
#'
#' @return A plain R list with `ok`, `n_total`, `n_failed`, and `table`
#'   (prioritised data frame).
#' @export
handle_triage_portfolio <- function(body) {
  req <- parse_api_payload(body)
  items <- req$items
  if (is.null(items) || !is.list(items) || length(items) == 0L) {
    stop("Portfolio request must include a non-empty `items` array.", call. = FALSE)
  }
  def_rules <- if (is.null(req$rules_profile)) "default" else as.character(req$rules_profile)
  def_lang <- if (is.null(req$lang)) "en" else as.character(req$lang)

  rows <- vector("list", length(items))
  for (i in seq_along(items)) {
    it <- items[[i]]
    rid <- if (!is.null(it$review_id)) as.character(it$review_id) else paste0("review_", i)
    if (is.null(it$rules_profile)) it$rules_profile <- def_rules
    if (is.null(it$lang)) it$lang <- def_lang

    out <- tryCatch(handle_triage_single(it), error = function(e) e)
    if (inherits(out, "error")) {
      rows[[i]] <- data.frame(
        review_id = rid,
        status = "error",
        editorial_verdict = "[ERROR]",
        applicability = NA_character_,
        p_statement_change = NA_real_,
        p_statistical_ci_change = NA_real_,
        error_message = conditionMessage(out),
        stringsAsFactors = FALSE
      )
    } else {
      rows[[i]] <- data.frame(
        review_id = rid,
        status = "ok",
        editorial_verdict = out$editorial_verdict,
        applicability = out$applicability_status,
        p_statement_change = round(as.numeric(out$prediction$p_statement_change), 4),
        p_statistical_ci_change = round(as.numeric(out$prediction$p_statistical_ci_change), 4),
        error_message = "",
        stringsAsFactors = FALSE
      )
    }
  }

  tbl <- do.call(rbind, rows)
  verdict_rank <- c(
    "[CRITICAL_SHIFT]" = 1L,
    "[PRIORITIZE_UPDATE]" = 2L,
    "[MONITOR]" = 3L,
    "[LIMITED_APPLICABILITY]" = 4L,
    "[RETAIN]" = 5L,
    "[ERROR]" = 6L
  )
  rk <- unname(verdict_rank[tbl$editorial_verdict])
  rk[is.na(rk)] <- 6L
  ord <- order(rk, -ifelse(is.na(tbl$p_statement_change), -1, tbl$p_statement_change))
  tbl <- tbl[ord, , drop = FALSE]
  rownames(tbl) <- NULL

  list(
    ok = TRUE,
    n_total = nrow(tbl),
    n_failed = sum(tbl$status == "error"),
    table = tbl
  )
}

#' Batch Portfolio Surveillance Across Multiple Outcomes or Reviews
#'
#' Evaluates a portfolio of outcomes (from a [read_revman_data()] object or a
#' named list of outcome bundles) with graceful error isolation: any malformed
#' or under-populated outcome (`K < 2`) is logged as `"ERROR_ISOLATED"` without
#' aborting the rest of the portfolio, and valid outcomes are ranked from
#' highest to lowest clinical conclusion-shift probability.
#'
#' @param items Either a `"gradetrige_revman"` object or a named list where each
#'   element is a list containing `baseline` (and optionally `n_new`, `profile`,
#'   `qualitative`, `outcome_name`).
#' @param n_new_map Optional named list mapping `analysis_id` to candidate
#'   sample-size vectors `n_new` (or a single numeric vector applied to all
#'   outcomes when `items` is a `"gradetrige_revman"` object).
#' @param sof Optional `"grade_sof"` object from [read_grade_sof()] supplying
#'   per-outcome GRADE profiles.
#' @param rules A [load_grade_rules()] specification (defaults to `"default"`).
#' @param lang Diagnostic and trace language: `"en"` or `"es"`.
#' @param engine Execution backend: `"auto"` (default), `"cpp"`, or `"r"`.
#'
#' @return An object of class `"gradetrige_portfolio"` containing `ranking`
#'   (prioritized summary data frame) and `results` (named list of
#'   `"gradetrige_surveillance"` or isolated error records).
#' @export
triage_portfolio <- function(items,
                             n_new_map = list(),
                             sof = NULL,
                             rules = load_grade_rules("default"),
                             lang = c("en", "es"),
                             engine = c("auto", "cpp", "r")) {
  lang <- match.arg(lang)
  engine <- match.arg(engine)

  if (inherits(items, "gradetrige_revman")) {
    rev_obj <- items
    ids <- names(rev_obj$analyses)
    bundle_list <- stats::setNames(lapply(ids, function(aid) {
      an <- rev_obj$analyses[[aid]]
      n_cand <- if (is.numeric(n_new_map)) {
        n_new_map
      } else if (is.list(n_new_map) && !is.null(n_new_map[[aid]])) {
        n_new_map[[aid]]
      } else {
        numeric(0)
      }
      prof <- if (inherits(sof, "grade_sof") && !is.null(sof$profiles[[aid]])) {
        sof$profiles[[aid]]
      } else {
        grade_profile()
      }
      list(
        analysis_id = aid,
        outcome_name = an$outcome_name,
        validation = an$validation,
        measure = an$measure,
        n_new = n_cand,
        profile = prof
      )
    }), ids)
  } else if (is.list(items) && length(items) > 0L) {
    ids <- names(items)
    if (is.null(ids)) ids <- paste0("item_", seq_along(items))
    bundle_list <- stats::setNames(items, ids)
  } else {
    stop("`items` must be a `gradetrige_revman` object or a non-empty list of outcome specifications.",
         call. = FALSE)
  }

  verdict_rank <- c(
    `[CRITICAL_SHIFT]` = 5L,
    `[PRIORITIZE_UPDATE]` = 4L,
    `[MONITOR]` = 3L,
    `[RETAIN]` = 2L,
    `[LIMITED_APPLICABILITY]` = 1L,
    `[ERROR_ISOLATED]` = 0L
  )

  results <- list()
  rows <- list()

  for (id in names(bundle_list)) {
    b <- bundle_list[[id]]
    oname <- if (!is.null(b$outcome_name)) as.character(b$outcome_name)[1L] else id

    res_one <- tryCatch({
      if (!is.null(b$validation)) {
        if (!b$validation$ok) {
          stop(paste(b$validation$issues$message, collapse = "; "), call. = FALSE)
        }
        cd <- b$validation$clean_data
        if (anyNA(cd$ni)) {
          stop("Missing participant counts `ni` required for pre-extraction projection.",
               call. = FALSE)
        }
        base_meta <- analyse_meta(cd$yi, cd$sei, cd$ni, measure = b$measure, engine = engine)
      } else {
        base_meta <- as_gradetrige(b$baseline, engine = engine)
      }

      n_cand <- if (!is.null(b$n_new)) b$n_new else numeric(0)
      prof <- if (!is.null(b$profile)) b$profile else grade_profile()
      qual <- if (!is.null(b$qualitative)) b$qualitative else qualitative_checklist()

      surveil_outcome(
        baseline = base_meta,
        n_new = n_cand,
        profile = prof,
        rules = rules,
        qualitative = qual,
        outcome_label = oname,
        lang = lang,
        engine = engine
      )
    }, error = function(e) {
      list(error = TRUE, message = conditionMessage(e))
    })

    results[[id]] <- res_one
    if (isTRUE(res_one$error)) {
      rows[[length(rows) + 1L]] <- data.frame(
        id = id,
        outcome_name = oname,
        editorial_verdict = "[ERROR_ISOLATED]",
        certainty_baseline = NA_character_,
        p_statement_change = NA_real_,
        p_any_grade_shift = NA_real_,
        p_ci_change = NA_real_,
        k_prev = NA_integer_,
        k_new = NA_integer_,
        note = res_one$message,
        stringsAsFactors = FALSE
      )
    } else {
      rows[[length(rows) + 1L]] <- data.frame(
        id = id,
        outcome_name = oname,
        editorial_verdict = res_one$editorial_verdict,
        certainty_baseline = res_one$certainty_baseline,
        p_statement_change = res_one$p_statement_change,
        p_any_grade_shift = res_one$p_any_grade_shift,
        p_ci_change = res_one$p_statistical_ci_change,
        k_prev = res_one$projection$k_prev,
        k_new = res_one$projection$k_new,
        note = if (length(res_one$qualitative$fired) > 0L) {
          paste("qualitative:", paste(res_one$qualitative$fired, collapse = ","))
        } else "",
        stringsAsFactors = FALSE
      )
    }
  }

  ranking <- do.call(rbind, rows)
  ord <- order(
    -verdict_rank[ranking$editorial_verdict],
    -ifelse(is.na(ranking$p_statement_change), -1, ranking$p_statement_change),
    -ifelse(is.na(ranking$p_any_grade_shift), -1, ranking$p_any_grade_shift)
  )
  ranking <- ranking[ord, , drop = FALSE]
  rownames(ranking) <- NULL

  structure(
    list(
      ranking = ranking,
      results = results,
      n_total = nrow(ranking),
      n_isolated_errors = sum(ranking$editorial_verdict == "[ERROR_ISOLATED]")
    ),
    class = "gradetrige_portfolio"
  )
}

#' Record Parallel Human Editorial Decisions in Shadow Mode
#'
#' Appends a paired record comparing a `gradetrige` surveillance or audit result
#' against an independent human editorial panel decision (`"update"` vs
#' `"defer"`), stamping the entry with SHA-256 hashes for prospective shadow-mode
#' calibration before active institutional deployment.
#'
#' @param result A `"gradetrige_surveillance"` or `"gradetrige_audit"` object.
#' @param human_decision Character scalar: `"update"` or `"defer"`.
#' @param review_id Identifier of the review or outcome.
#' @param log_path Optional CSV file path to append the shadow-mode record to.
#' @param reviewer Optional identifier of the human panel or editor.
#'
#' @return A one-row data frame representing the logged shadow-mode entry.
#' @export
log_human_decision <- function(result,
                               human_decision = c("update", "defer"),
                               review_id = "review_1",
                               log_path = NULL,
                               reviewer = NA_character_) {
  human_decision <- match.arg(human_decision)
  if (!inherits(result, c("gradetrige_surveillance", "gradetrige_audit"))) {
    stop("`result` must be a `gradetrige_surveillance` or `gradetrige_audit` object.",
         call. = FALSE)
  }

  p_shift <- if (inherits(result, "gradetrige_surveillance")) {
    result$p_statement_change
  } else {
    as.numeric(result$statement_changed)
  }

  gt_action <- if (result$editorial_verdict %in% c("[CRITICAL_SHIFT]", "[PRIORITIZE_UPDATE]")) {
    "update"
  } else {
    "defer"
  }

  entry <- data.frame(
    timestamp_utc = result$audit_trail$timestamp_utc,
    review_id = as.character(review_id)[1L],
    mode = result$mode,
    editorial_verdict = result$editorial_verdict,
    gradetrige_action = gt_action,
    human_decision = human_decision,
    p_statement_change = p_shift,
    reviewer = as.character(reviewer)[1L],
    input_data_sha256 = result$audit_trail$input_data_sha256,
    rules_sha256 = result$audit_trail$rules_sha256,
    stringsAsFactors = FALSE
  )

  if (!is.null(log_path)) {
    append_mode <- file.exists(log_path)
    utils::write.table(
      entry, file = log_path, sep = ",", row.names = FALSE,
      col.names = !append_mode, append = append_mode, qmethod = "double"
    )
  }
  entry
}

#' Summarise Shadow-Mode Agreement and Calibration Against Human Panels
#'
#' Computes the confusion matrix, sensitivity, specificity, positive and
#' negative predictive values, and Brier calibration score from a table of
#' [log_human_decision()] records.
#'
#' @param shadow_log Data frame of records produced by [log_human_decision()]
#'   (or path to the CSV file written by it).
#'
#' @return A list of class `"gradetrige_shadow_summary"`.
#' @export
evaluate_shadow_mode <- function(shadow_log) {
  if (is.character(shadow_log) && length(shadow_log) == 1L && file.exists(shadow_log)) {
    shadow_log <- utils::read.csv(shadow_log, stringsAsFactors = FALSE)
  }
  req <- c("gradetrige_action", "human_decision", "p_statement_change")
  if (!is.data.frame(shadow_log) || nrow(shadow_log) == 0L || !all(req %in% names(shadow_log))) {
    stop("`shadow_log` must be a non-empty shadow-mode log data frame.", call. = FALSE)
  }

  pred_pos <- shadow_log$gradetrige_action == "update"
  obs_pos <- shadow_log$human_decision == "update"

  tp <- sum(pred_pos & obs_pos)
  fp <- sum(pred_pos & !obs_pos)
  fn <- sum(!pred_pos & obs_pos)
  tn <- sum(!pred_pos & !obs_pos)

  sens <- if (tp + fn > 0L) tp / (tp + fn) else NA_real_
  spec <- if (tn + fp > 0L) tn / (tn + fp) else NA_real_
  ppv  <- if (tp + fp > 0L) tp / (tp + fp) else NA_real_
  npv  <- if (tn + fn > 0L) tn / (tn + fn) else NA_real_
  brier <- mean((shadow_log$p_statement_change - as.numeric(obs_pos))^2, na.rm = TRUE)

  structure(
    list(
      n = nrow(shadow_log),
      confusion = matrix(
        c(tp, fn, fp, tn), nrow = 2L, byrow = TRUE,
        dimnames = list(human = c("update", "defer"), gradetrige = c("update", "defer"))
      ),
      sensitivity = sens,
      specificity = spec,
      ppv = ppv,
      npv = npv,
      brier_score = brier,
      mean_predicted = mean(shadow_log$p_statement_change, na.rm = TRUE),
      observed_rate = mean(obs_pos)
    ),
    class = "gradetrige_shadow_summary"
  )
}

#' @export
print.gradetrige_portfolio <- function(x, ...) {
  cat(sprintf("<gradetrige_portfolio: %d outcomes (%d isolated errors)>\n",
              x$n_total, x$n_isolated_errors))
  print(x$ranking[, c("id", "outcome_name", "editorial_verdict", "p_statement_change", "p_ci_change")],
        row.names = FALSE)
  invisible(x)
}

#' @export
print.gradetrige_shadow_summary <- function(x, ...) {
  cat(sprintf("<gradetrige_shadow_summary: n = %d paired decisions>\n", x$n))
  cat(sprintf("  sensitivity = %.3f | specificity = %.3f | Brier = %.4f\n",
              x$sensitivity, x$specificity, x$brier_score))
  print(x$confusion)
  invisible(x)
}

#' Run Portfolio Surveillance From a Folder or Manifest File
#'
#' Accepts either a directory containing RevMan files (`.zip`, `.csv`, `.rm5`)
#' or a structured JSON/CSV manifest listing multiple reviews, candidate study
#' sample sizes (`n_new`), and optional GRADE profiles, returning a risk-ranked
#' portfolio table with per-review error isolation and SHA-256 provenance.
#'
#' @param path Path to a directory of RevMan files, or a `.json` / `.csv`
#'   manifest file.
#' @param default_n_new Default numeric vector of candidate sample sizes used
#'   when a manifest row or folder file does not specify `n_new`.
#' @param rules A [load_grade_rules()] specification (defaults to `"default"`).
#' @param lang Output language: `"en"` or `"es"`.
#' @param engine Execution backend: `"auto"` (default), `"cpp"`, or `"r"`.
#'
#' @return A `"gradetrige_portfolio"` object with `manifest_sha256` added.
#' @export
triage_portfolio_manifest <- function(path,
                                      default_n_new = 300,
                                      rules = load_grade_rules("default"),
                                      lang = c("en", "es"),
                                      engine = c("auto", "cpp", "r")) {
  lang <- match.arg(lang)
  engine <- match.arg(engine)
  if (!is.character(path) || length(path) != 1L || is.na(path) || !file.exists(path)) {
    stop("`path` must point to an existing folder or `.json`/`.csv` manifest file.",
         call. = FALSE)
  }

  items <- list()
  manifest_sha <- NA_character_

  if (dir.exists(path)) {
    files <- list.files(path, pattern = "\\.(zip|csv|rm5)$", full.names = TRUE, ignore.case = TRUE)
    if (length(files) == 0L) {
      stop("No RevMan `.zip`, `.csv`, or `.rm5` files were found in `path`.", call. = FALSE)
    }
    manifest_sha <- sha256_digest(basename(sort(files)), file = FALSE)
    for (fp in sort(files)) {
      rid <- tools::file_path_sans_ext(basename(fp))
      items[[rid]] <- tryCatch({
        rm <- read_revman_data(fp, lang = lang)
        aid <- rm$outcomes$analysis_id[1L]
        m <- as_gradetrige(rm, analysis_id = aid)
        list(
          id = rid,
          outcome_name = rm$outcomes$outcome_name[1L],
          baseline = m,
          n_new = as.numeric(default_n_new),
          profile = grade_profile("moderate", imprecision = -1L)
        )
      }, error = function(e) {
        list(
          id = rid,
          outcome_name = rid,
          baseline = structure(list(error = conditionMessage(e)), class = "gradetrige_load_error"),
          n_new = as.numeric(default_n_new),
          profile = grade_profile("moderate", imprecision = -1L)
        )
      })
    }
  } else {
    ext <- tolower(tools::file_ext(path))
    manifest_sha <- sha256_digest(path, file = TRUE)
    base_dir <- dirname(path)
    entries <- if (ext == "json") {
      rlang::check_installed("jsonlite", reason = "to read JSON portfolio manifests")
      raw <- jsonlite::fromJSON(path, simplifyVector = TRUE, simplifyDataFrame = FALSE)
      if (is.list(raw$reviews)) raw$reviews else raw
    } else if (ext == "csv") {
      df <- utils::read.csv(path, stringsAsFactors = FALSE)
      lapply(seq_len(nrow(df)), function(i) as.list(df[i, , drop = FALSE]))
    } else {
      stop("Manifest file must have `.json` or `.csv` extension.", call. = FALSE)
    }

    for (i in seq_along(entries)) {
      en <- entries[[i]]
      rid <- if (!is.null(en$review_id) && nzchar(as.character(en$review_id))) as.character(en$review_id) else paste0("review_", i)
      fp <- as.character(en$file)
      if (!file.exists(fp)) fp <- file.path(base_dir, fp)
      nn <- if (is.null(en$n_new) || (length(en$n_new) == 1L && is.na(en$n_new))) {
        as.numeric(default_n_new)
      } else if (is.character(en$n_new)) {
        as.numeric(strsplit(en$n_new, "[; ]+")[[1L]])
      } else {
        as.numeric(en$n_new)
      }
      prof <- if (!is.null(en$profile) && is.list(en$profile)) {
        build_profile_from_list(en$profile)
      } else if (!is.null(en$certainty) && !is.na(en$certainty) && nzchar(as.character(en$certainty))) {
        grade_profile(as.character(en$certainty), imprecision = -1L)
      } else {
        grade_profile("moderate", imprecision = -1L)
      }

      items[[rid]] <- tryCatch({
        rm <- read_revman_data(fp, lang = lang)
        aid <- if (!is.null(en$analysis_id) && !is.na(en$analysis_id) && nzchar(as.character(en$analysis_id))) {
          as.character(en$analysis_id)
        } else {
          rm$outcomes$analysis_id[1L]
        }
        m <- as_gradetrige(rm, analysis_id = aid)
        list(
          id = rid,
          outcome_name = rm$analyses[[aid]]$outcome_name,
          baseline = m,
          n_new = nn,
          profile = prof
        )
      }, error = function(e) {
        list(
          id = rid,
          outcome_name = rid,
          baseline = structure(list(error = conditionMessage(e)), class = "gradetrige_load_error"),
          n_new = nn,
          profile = prof
        )
      })
    }
  }

  port <- triage_portfolio(items, rules = rules, lang = lang, engine = engine)
  port$manifest_sha256 <- manifest_sha
  port
}

#' Calibrate Institutional Triage Thresholds From Shadow-Mode Logs
#'
#' Evaluates a grid of probability thresholds against paired human editorial
#' decisions recorded by [log_human_decision()], producing a sensitivity /
#' specificity curve, calibration bins (mean predicted vs. observed update
#' rate), and a recommended institutional `prioritize` threshold that achieves
#' at least `min_sensitivity` while maximising specificity.
#'
#' @param shadow_log Data frame of records produced by [log_human_decision()]
#'   (or path to its CSV file).
#' @param min_sensitivity Minimum required sensitivity for detecting human
#'   `"update"` decisions (default `0.90`).
#' @param grid Numeric vector of candidate probability thresholds in `(0, 1)`.
#' @param n_bins Number of quantile/equal-width bins for calibration summary
#'   (default `5L`).
#'
#' @return An object of class `"gradetrige_calibration"` containing
#'   `recommended_threshold`, `curve` (data frame), `calibration_bins`
#'   (data frame), `brier_score`, and `n`.
#' @export
calibrate_shadow_thresholds <- function(shadow_log,
                                        min_sensitivity = 0.90,
                                        grid = seq(0.05, 0.90, by = 0.05),
                                        n_bins = 5L) {
  if (is.character(shadow_log) && length(shadow_log) == 1L && file.exists(shadow_log)) {
    shadow_log <- utils::read.csv(shadow_log, stringsAsFactors = FALSE)
  }
  req <- c("human_decision", "p_statement_change")
  if (!is.data.frame(shadow_log) || nrow(shadow_log) == 0L || !all(req %in% names(shadow_log))) {
    stop("`shadow_log` must contain `human_decision` and `p_statement_change`.",
         call. = FALSE)
  }
  if (!is.numeric(min_sensitivity) || length(min_sensitivity) != 1L ||
      is.na(min_sensitivity) || min_sensitivity <= 0 || min_sensitivity > 1) {
    stop("`min_sensitivity` must be a numeric scalar in (0, 1].", call. = FALSE)
  }

  ok_rows <- !is.na(shadow_log$p_statement_change) & shadow_log$human_decision %in% c("update", "defer")
  df <- shadow_log[ok_rows, , drop = FALSE]
  if (nrow(df) == 0L) {
    stop("No valid rows with finite `p_statement_change` and `human_decision` in {'update', 'defer'}.",
         call. = FALSE)
  }

  p <- as.numeric(df$p_statement_change)
  y <- as.numeric(df$human_decision == "update")

  curve_rows <- lapply(grid, function(th) {
    pred <- as.numeric(p >= th)
    tp <- sum(pred == 1 & y == 1)
    fp <- sum(pred == 1 & y == 0)
    fn <- sum(pred == 0 & y == 1)
    tn <- sum(pred == 0 & y == 0)
    sens <- if (tp + fn > 0L) tp / (tp + fn) else NA_real_
    spec <- if (tn + fp > 0L) tn / (tn + fp) else NA_real_
    fpr  <- if (tn + fp > 0L) fp / (tn + fp) else NA_real_
    ppv  <- if (tp + fp > 0L) tp / (tp + fp) else NA_real_
    data.frame(
      threshold = th,
      tp = tp, fp = fp, fn = fn, tn = tn,
      sensitivity = sens,
      specificity = spec,
      false_positive_rate = fpr,
      ppv = ppv,
      stringsAsFactors = FALSE
    )
  })
  curve <- do.call(rbind, curve_rows)

  meets <- which(!is.na(curve$sensitivity) & curve$sensitivity >= min_sensitivity)
  best_idx <- if (length(meets) > 0L) {
    meets[which.max(ifelse(is.na(curve$specificity[meets]), -1, curve$specificity[meets]))]
  } else {
    which.max(ifelse(is.na(curve$sensitivity), -1, curve$sensitivity))
  }
  rec_th <- curve$threshold[best_idx]

  brks <- seq(0, 1, length.out = max(2L, as.integer(n_bins)) + 1L)
  bin_id <- cut(p, breaks = brks, include.lowest = TRUE)
  bin_levels <- levels(bin_id)
  cal_rows <- lapply(bin_levels, function(lv) {
    idx <- which(bin_id == lv)
    data.frame(
      bin = lv,
      n = length(idx),
      mean_predicted = if (length(idx) > 0L) mean(p[idx]) else NA_real_,
      observed_rate = if (length(idx) > 0L) mean(y[idx]) else NA_real_,
      stringsAsFactors = FALSE
    )
  })
  cal_bins <- do.call(rbind, cal_rows)
  brier <- mean((p - y)^2)

  structure(
    list(
      n = nrow(df),
      n_updates = sum(y == 1),
      min_sensitivity = min_sensitivity,
      recommended_threshold = rec_th,
      recommended_metrics = curve[best_idx, , drop = FALSE],
      brier_score = brier,
      curve = curve,
      calibration_bins = cal_bins
    ),
    class = "gradetrige_calibration"
  )
}

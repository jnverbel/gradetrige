# Bidirectional lossless exporters and portable editorial dossier bundle

xml_escape <- function(x) {
  x <- as.character(x)
  x[is.na(x)] <- ""
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x <- gsub("\"", "&quot;", x, fixed = TRUE)
  x <- gsub("'", "&apos;", x, fixed = TRUE)
  x
}

revman_measure_label <- function(measure) {
  m <- toupper(trimws(as.character(measure[1L])))
  switch(m,
    OR = "Odds Ratio",
    RR = "Risk Ratio",
    RD = "Risk Difference",
    MD = "Mean Difference",
    SMD = "Std. Mean Difference",
    HR = "Hazard Ratio",
    IRR = "Rate Ratio",
    ROM = "Ratio of Means",
    m
  )
}

revman_dtype_label <- function(dtype) {
  switch(toupper(as.character(dtype[1L])),
    DICH = "Dichotomous",
    CONT = "Continuous",
    IV = "Contrast level",
    IPD = "O-E and Variance",
    "Contrast level"
  )
}

extract_revman_rows <- function(x) {
  if (inherits(x, "gradetrige_revman")) {
    parts <- list()
    for (aid in names(x$analyses)) {
      a <- x$analyses[[aid]]
      st <- a$validation$cleaned
      if (is.null(st) || nrow(st) == 0L) next
      n <- nrow(st)
      get_col <- function(nm, def) if (nm %in% names(st)) st[[nm]] else rep(def, n)
      parts[[length(parts) + 1L]] <- data.frame(
        comparison = rep(as.integer(a$comparison), n),
        outcome = rep(as.integer(a$outcome), n),
        outcome_name = rep(as.character(a$outcome_name), n),
        subgroup = rep(as.integer(a$subgroup), n),
        subgroup_name = rep(as.character(a$subgroup_name), n),
        type = rep(as.character(a$type), n),
        measure = rep(as.character(a$measure), n),
        study = as.character(get_col("study", paste0("Study_", seq_len(n)))),
        year = suppressWarnings(as.numeric(get_col("year", NA_real_))),
        e1 = suppressWarnings(as.numeric(get_col("e1", NA_real_))),
        n1 = suppressWarnings(as.numeric(get_col("n1", NA_real_))),
        e2 = suppressWarnings(as.numeric(get_col("e2", NA_real_))),
        n2 = suppressWarnings(as.numeric(get_col("n2", NA_real_))),
        m1 = suppressWarnings(as.numeric(get_col("m1", NA_real_))),
        sd1 = suppressWarnings(as.numeric(get_col("sd1", NA_real_))),
        m2 = suppressWarnings(as.numeric(get_col("m2", NA_real_))),
        sd2 = suppressWarnings(as.numeric(get_col("sd2", NA_real_))),
        yi = suppressWarnings(as.numeric(get_col("yi", NA_real_))),
        sei = suppressWarnings(as.numeric(get_col("sei", NA_real_))),
        ni = suppressWarnings(as.numeric(get_col("ni", NA_real_))),
        stringsAsFactors = FALSE
      )
    }
    if (length(parts) == 0L) {
      stop("No valid study rows available to export.", call. = FALSE)
    }
    return(do.call(rbind, parts))
  }

  if (inherits(x, "gradetrige_meta")) {
    st <- x$studies
    n <- nrow(st)
    get_col <- function(nm, def) if (nm %in% names(st)) st[[nm]] else rep(def, n)
    ni <- suppressWarnings(as.numeric(get_col("ni", NA_real_)))
    n1 <- suppressWarnings(as.numeric(get_col("n1", NA_real_)))
    n2 <- suppressWarnings(as.numeric(get_col("n2", NA_real_)))
    if (all(is.na(n1)) && all(is.na(n2)) && any(!is.na(ni))) {
      n1 <- floor(ni / 2)
      n2 <- ni - n1
    }
    has_dich <- any(!is.na(suppressWarnings(as.numeric(get_col("e1", NA_real_)))))
    has_cont <- any(!is.na(suppressWarnings(as.numeric(get_col("m1", NA_real_)))))
    tp <- if (has_dich) "DICH" else if (has_cont) "CONT" else "IV"
    return(data.frame(
      comparison = rep(1L, n),
      outcome = rep(1L, n),
      outcome_name = rep("Outcome 1", n),
      subgroup = rep(0L, n),
      subgroup_name = rep("", n),
      type = rep(tp, n),
      measure = rep(x$measure, n),
      study = as.character(get_col("study", paste0("Study_", seq_len(n)))),
      year = suppressWarnings(as.numeric(get_col("year", NA_real_))),
      e1 = suppressWarnings(as.numeric(get_col("e1", NA_real_))),
      n1 = n1,
      e2 = suppressWarnings(as.numeric(get_col("e2", NA_real_))),
      n2 = n2,
      m1 = suppressWarnings(as.numeric(get_col("m1", NA_real_))),
      sd1 = suppressWarnings(as.numeric(get_col("sd1", NA_real_))),
      m2 = suppressWarnings(as.numeric(get_col("m2", NA_real_))),
      sd2 = suppressWarnings(as.numeric(get_col("sd2", NA_real_))),
      yi = suppressWarnings(as.numeric(get_col("yi", NA_real_))),
      sei = suppressWarnings(as.numeric(get_col("sei", NA_real_))),
      ni = ni,
      stringsAsFactors = FALSE
    ))
  }

  if (is.data.frame(x)) {
    meas <- if ("measure" %in% names(x)) as.character(x$measure[1L]) else "OR"
    meta <- as_gradetrige(x, measure = meas)
    return(extract_revman_rows(meta))
  }

  stop("`x` must be a `gradetrige_revman`, `gradetrige_meta`, or `data.frame` object.",
       call. = FALSE)
}

#' Export Meta-Analysis Data to RevMan Formats Without Silent Loss
#'
#' Writes study-level meta-analyses back to RevMan Web (`.zip` package or
#' standalone `.csv`) or RevMan 5 (`.rm5` XML). Before writing, inspects
#' whether every canonical field can be round-tripped in the target format; if
#' any field would be lost, either stops with an informative error
#' (`on_loss = "error"`, default) or records the exact loss in the returned
#' metadata (`on_loss = "declare"`).
#'
#' @param x A `"gradetrige_revman"`, `"gradetrige_meta"`, or `data.frame`.
#' @param path Output file path (`.zip`, `.csv`, or `.rm5`).
#' @param format Target format: `"revman_web_zip"` (default, lossless),
#'   `"revman_web_csv"`, or `"rm5_xml"`.
#' @param on_loss Policy when the target format cannot represent a field:
#'   `"error"` (default) stops before writing; `"declare"` writes the file and
#'   returns `lossless = FALSE` with `declared_losses`.
#'
#' @return Invisibly, an object of class `"gradetrige_export"` containing
#'   `path`, `format`, `sha256`, `lossless`, `declared_losses`, and `n_rows`.
#' @export
export_revman_data <- function(x,
                               path,
                               format = c("revman_web_zip", "revman_web_csv", "rm5_xml"),
                               on_loss = c("error", "declare")) {
  format <- match.arg(format)
  on_loss <- match.arg(on_loss)
  if (!is.character(path) || length(path) != 1L || is.na(path) || !nzchar(path)) {
    stop("`path` must be a non-empty file path.", call. = FALSE)
  }

  rows <- extract_revman_rows(x)
  declared_losses <- character(0)

  # Resolve effective storage type per row (use IV when raw arm counts/means are absent)
  eff_type <- rows$type
  for (i in seq_len(nrow(rows))) {
    if (eff_type[i] == "DICH" && (is.na(rows$e1[i]) || is.na(rows$n1[i]) || is.na(rows$e2[i]) || is.na(rows$n2[i]))) {
      eff_type[i] <- "IV"
    }
    if (eff_type[i] == "CONT" && (is.na(rows$m1[i]) || is.na(rows$sd1[i]) || is.na(rows$m2[i]) || is.na(rows$sd2[i]))) {
      eff_type[i] <- "IV"
    }
  }
  rows$eff_type <- eff_type

  # Check format-specific loss conditions before writing
  if (format == "revman_web_csv") {
    # Standalone RevMan Web data-rows CSV has no settings file, so measure defaults
    # to OR (DICH/IV) or SMD (CONT) when re-imported by RevMan Web CSV readers.
    default_m <- ifelse(rows$eff_type == "CONT", "SMD", "OR")
    non_def <- unique(rows$measure[rows$measure != default_m])
    if (length(non_def) > 0L) {
      declared_losses <- c(
        declared_losses,
        sprintf("measure (%s) cannot be stored in standalone revman_web_csv without overall-estimates-and-settings.csv; use format = 'revman_web_zip' for lossless round-trip.",
                paste(non_def, collapse = ", "))
      )
    }
    if (length(unique(rows$eff_type)) > 1L) {
      declared_losses <- c(
        declared_losses,
        "mixed data types (DICH/CONT/IV) cannot be distinguished in standalone revman_web_csv; use format = 'revman_web_zip'."
      )
    }
  }

  if (length(declared_losses) > 0L && on_loss == "error") {
    stop(
      paste0(
        "Export to '", format, "' would lose canonical fields (set on_loss = 'declare' to proceed with explicit loss disclosure):\n- ",
        paste(declared_losses, collapse = "\n- ")
      ),
      call. = FALSE
    )
  }

  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)

  fmt_num <- function(v) ifelse(is.na(v), "", formatC(v, digits = 12, format = "fg"))

  build_data_rows_df <- function(df) {
    n1_out <- ifelse(is.na(df$n1) & !is.na(df$ni), floor(df$ni / 2), df$n1)
    n2_out <- ifelse(is.na(df$n2) & !is.na(df$ni), df$ni - floor(df$ni / 2), df$n2)
    data.frame(
      `Analysis group` = df$comparison,
      `Analysis number` = df$outcome,
      `Analysis name` = df$outcome_name,
      `Subgroup` = df$subgroup_name,
      `Study` = df$study,
      `Study year` = fmt_num(df$year),
      `Experimental cases` = fmt_num(df$e1),
      `Experimental N` = fmt_num(n1_out),
      `Control cases` = fmt_num(df$e2),
      `Control N` = fmt_num(n2_out),
      `Experimental mean` = fmt_num(df$m1),
      `Experimental SD` = fmt_num(df$sd1),
      `Control mean` = fmt_num(df$m2),
      `Control SD` = fmt_num(df$sd2),
      `GIV Mean` = ifelse(df$eff_type == "IV", fmt_num(df$yi), ""),
      `GIV SE` = ifelse(df$eff_type == "IV", fmt_num(df$sei), ""),
      `O-E` = "",
      `Variance` = "",
      check.names = FALSE,
      stringsAsFactors = FALSE
    )
  }

  if (format == "revman_web_csv") {
    dr <- build_data_rows_df(rows)
    utils::write.csv(dr, file = path, row.names = FALSE)
  } else if (format == "revman_web_zip") {
    dr <- build_data_rows_df(rows)
    keys <- paste(rows$comparison, rows$outcome)
    first_idx <- !duplicated(keys)
    set_df <- data.frame(
      `Analysis group` = rows$comparison[first_idx],
      `Analysis number` = rows$outcome[first_idx],
      `Analysis name` = rows$outcome_name[first_idx],
      `Data type` = vapply(rows$eff_type[first_idx], revman_dtype_label, character(1)),
      `Effect measure` = vapply(rows$measure[first_idx], revman_measure_label, character(1)),
      check.names = FALSE,
      stringsAsFactors = FALSE
    )

    tmp_dir <- tempfile("gradetrige_rmzip_")
    dir.create(tmp_dir, recursive = TRUE)
    on.exit(unlink(tmp_dir, recursive = TRUE), add = TRUE)
    f_rows <- file.path(tmp_dir, "review-data-rows.csv")
    f_set <- file.path(tmp_dir, "review-overall-estimates-and-settings.csv")
    utils::write.csv(dr, file = f_rows, row.names = FALSE)
    utils::write.csv(set_df, file = f_set, row.names = FALSE)

    abs_out <- normalizePath(path, mustWork = FALSE)
    if (file.exists(abs_out)) unlink(abs_out)
    old_wd <- setwd(tmp_dir)
    on.exit(setwd(old_wd), add = TRUE)
    status <- utils::zip(
      zipfile = abs_out,
      files = c("review-data-rows.csv", "review-overall-estimates-and-settings.csv"),
      flags = "-q"
    )
    if (!identical(status, 0L) || !file.exists(abs_out)) {
      stop("Failed to create RevMan Web `.zip` archive via `utils::zip()`.", call. = FALSE)
    }
  } else if (format == "rm5_xml") {
    uniq_st <- rows[!duplicated(rows$study), c("study", "year"), drop = FALSE]
    st_ids <- paste0("STD-", seq_len(nrow(uniq_st)))
    id_map <- stats::setNames(st_ids, uniq_st$study)

    lines <- c(
      "<?xml version=\"1.0\" encoding=\"UTF-8\"?>",
      "<COCHRANE_REVIEW>",
      "  <STUDIES_AND_REFERENCES>",
      "    <STUDIES>",
      "      <INCLUDED_STUDIES>"
    )
    for (i in seq_len(nrow(uniq_st))) {
      yr <- if (is.na(uniq_st$year[i])) "" else sprintf(" YEAR=\"%s\"", xml_escape(uniq_st$year[i]))
      lines <- c(lines, sprintf("        <STUDY ID=\"%s\" NAME=\"%s\"%s/>",
                                st_ids[i], xml_escape(uniq_st$study[i]), yr))
    }
    lines <- c(lines, "      </INCLUDED_STUDIES>", "    </STUDIES>", "  </STUDIES_AND_REFERENCES>",
               "  <ANALYSES_AND_DATA>")

    comps <- unique(rows$comparison)
    for (cp in comps) {
      lines <- c(lines, sprintf("    <COMPARISON NO=\"%d\">", cp))
      c_rows <- rows[rows$comparison == cp, , drop = FALSE]
      outs <- unique(c_rows$outcome)
      for (oc in outs) {
        o_rows <- c_rows[c_rows$outcome == oc, , drop = FALSE]
        tp <- o_rows$eff_type[1L]
        tag_out <- paste0(tp, "_OUTCOME")
        tag_sub <- paste0(tp, "_SUBGROUP")
        tag_dat <- paste0(tp, "_DATA")
        mlab <- xml_escape(revman_measure_label(o_rows$measure[1L]))
        lines <- c(lines,
                   sprintf("      <%s NO=\"%d\" EFFECT_MEASURE=\"%s\">", tag_out, oc, mlab),
                   sprintf("        <NAME>%s</NAME>", xml_escape(o_rows$outcome_name[1L])))

        emit_data_node <- function(r, indent) {
          sid <- id_map[[r$study]]
          n1_v <- if (!is.na(r$n1)) r$n1 else if (!is.na(r$ni)) floor(r$ni / 2) else NA_real_
          n2_v <- if (!is.na(r$n2)) r$n2 else if (!is.na(r$ni)) r$ni - floor(r$ni / 2) else NA_real_
          if (tp == "DICH") {
            sprintf("%s<%s STUDY_ID=\"%s\" EVENTS_1=\"%s\" TOTAL_1=\"%s\" EVENTS_2=\"%s\" TOTAL_2=\"%s\"/>",
                    indent, tag_dat, sid, fmt_num(r$e1), fmt_num(n1_v), fmt_num(r$e2), fmt_num(n2_v))
          } else if (tp == "CONT") {
            sprintf("%s<%s STUDY_ID=\"%s\" MEAN_1=\"%s\" SD_1=\"%s\" TOTAL_1=\"%s\" MEAN_2=\"%s\" SD_2=\"%s\" TOTAL_2=\"%s\"/>",
                    indent, tag_dat, sid, fmt_num(r$m1), fmt_num(r$sd1), fmt_num(n1_v),
                    fmt_num(r$m2), fmt_num(r$sd2), fmt_num(n2_v))
          } else {
            sprintf("%s<%s STUDY_ID=\"%s\" ESTIMATE=\"%s\" SE=\"%s\" TOTAL_1=\"%s\" TOTAL_2=\"%s\"/>",
                    indent, tag_dat, sid, fmt_num(r$yi), fmt_num(r$sei), fmt_num(n1_v), fmt_num(n2_v))
          }
        }

        subs <- unique(o_rows$subgroup)
        for (sb in subs) {
          s_rows <- o_rows[o_rows$subgroup == sb, , drop = FALSE]
          if (sb > 0L) {
            lines <- c(lines,
                       sprintf("        <%s NO=\"%d\">", tag_sub, sb),
                       sprintf("          <NAME>%s</NAME>", xml_escape(s_rows$subgroup_name[1L])))
            for (k in seq_len(nrow(s_rows))) {
              lines <- c(lines, emit_data_node(s_rows[k, , drop = FALSE], "          "))
            }
            lines <- c(lines, sprintf("        </%s>", tag_sub))
          } else {
            for (k in seq_len(nrow(s_rows))) {
              lines <- c(lines, emit_data_node(s_rows[k, , drop = FALSE], "        "))
            }
          }
        }
        lines <- c(lines, sprintf("      </%s>", tag_out))
      }
      lines <- c(lines, "    </COMPARISON>")
    }
    lines <- c(lines, "  </ANALYSES_AND_DATA>", "</COCHRANE_REVIEW>")
    writeLines(lines, con = path, useBytes = TRUE)
  }

  invisible(structure(
    list(
      path = path,
      format = format,
      sha256 = sha256_digest(path, file = TRUE),
      lossless = length(declared_losses) == 0L,
      declared_losses = declared_losses,
      n_rows = nrow(rows)
    ),
    class = "gradetrige_export"
  ))
}

#' Export GRADE Summary-of-Findings Profiles or Triage Results (CSV / JSON)
#'
#' Writes `"grade_sof"`, `"grade_profile"`, `"gradetrige_surveillance"`, or
#' `"gradetrige_audit"` objects to GRADEpro-compatible CSV or MAGICapp-style
#' structured JSON without silent field loss.
#'
#' @param x A `"grade_sof"`, `"grade_profile"`, `"gradetrige_surveillance"`, or
#'   `"gradetrige_audit"` object.
#' @param path Output file path (`.csv` or `.json`).
#' @param format Output format: `"gradepro_csv"` or `"magicapp_json"`.
#' @param on_loss Policy when nested triage metadata cannot be represented in a
#'   flat CSV (`"error"` default, or `"declare"`).
#'
#' @return Invisibly, a `"gradetrige_export"` object.
#' @export
export_grade_sof <- function(x,
                             path,
                             format = c("gradepro_csv", "magicapp_json"),
                             on_loss = c("error", "declare")) {
  format <- match.arg(format)
  on_loss <- match.arg(on_loss)
  if (!is.character(path) || length(path) != 1L || is.na(path) || !nzchar(path)) {
    stop("`path` must be a non-empty file path.", call. = FALSE)
  }

  declared_losses <- character(0)
  extra_meta <- list()

  profile_to_row <- function(p, oid = "outcome_1", oname = "Outcome 1") {
    data.frame(
      outcome_id = oid,
      outcome_name = oname,
      certainty = p$certainty,
      start_certainty = p$start_certainty,
      risk_of_bias = p$domains$risk_of_bias,
      inconsistency = p$domains$inconsistency,
      indirectness = p$domains$indirectness,
      imprecision = p$domains$imprecision,
      publication_bias = p$domains$publication_bias,
      baseline_risk = if (is.null(p$baseline_risk)) NA_real_ else p$baseline_risk,
      mid_lower = if (is.null(p$mid_lower)) NA_real_ else p$mid_lower,
      mid_upper = if (is.null(p$mid_upper)) NA_real_ else p$mid_upper,
      ois = if (is.null(p$ois)) NA_real_ else p$ois,
      desirable_direction = p$desirable_direction,
      stringsAsFactors = FALSE
    )
  }

  if (inherits(x, "grade_sof")) {
    rows <- do.call(rbind, lapply(seq_len(nrow(x$table)), function(i) {
      oid <- x$table$outcome_id[i]
      profile_to_row(x$profiles[[oid]], oid = oid, oname = x$table$outcome_name[i])
    }))
  } else if (inherits(x, "grade_profile")) {
    rows <- profile_to_row(x)
  } else if (inherits(x, "gradetrige_surveillance") || inherits(x, "gradetrige_audit")) {
    rows <- profile_to_row(x$profile)
    rows$editorial_verdict <- x$editorial_verdict
    rows$applicability_status <- x$applicability$status
    rows$audit_data_sha256 <- x$audit_trail$input_data_sha256
    rows$audit_rules_sha256 <- x$audit_trail$rules_sha256
    if (inherits(x, "gradetrige_surveillance")) {
      rows$p_statement_change <- round(x$p_statement_change, 6)
      rows$statement_baseline <- x$statement_baseline
      rows$statement_modal_updated <- x$modal_statement_updated
    } else {
      rows$grade_transition <- x$grade_transition
      rows$statement_baseline <- x$statement_baseline
      rows$statement_updated <- x$statement_updated
    }
    extra_meta <- list(
      mode = x$mode,
      prediction = x$prediction,
      recommendation = x$recommendation,
      rule_trace = x$rule_trace,
      qualitative = x$qualitative,
      audit_trail = x$audit_trail
    )
    if (format == "gradepro_csv") {
      declared_losses <- c(
        declared_losses,
        "nested rule_trace, qualitative_checklist, and applicability details cannot be represented in flat gradepro_csv; use format = 'magicapp_json' or export_editorial_bundle()."
      )
    }
  } else {
    stop("`x` must be a `grade_sof`, `grade_profile`, `gradetrige_surveillance`, or `gradetrige_audit` object.",
         call. = FALSE)
  }

  if (length(declared_losses) > 0L && on_loss == "error") {
    stop(
      paste0(
        "Export to '", format, "' would lose structured triage fields (set on_loss = 'declare' to proceed with explicit loss disclosure):\n- ",
        paste(declared_losses, collapse = "\n- ")
      ),
      call. = FALSE
    )
  }

  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  if (format == "gradepro_csv") {
    utils::write.csv(rows, file = path, row.names = FALSE, na = "")
  } else {
    rlang::check_installed("jsonlite", reason = "to export structured MAGICapp JSON")
    payload <- list(
      schema = "gradetrige-sof-v1",
      gradetrige_version = as.character(utils::packageVersion("gradetrige")),
      exported_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
      outcomes = rows
    )
    if (length(extra_meta) > 0L) payload$triage <- extra_meta
    jsonlite::write_json(payload, path = path, auto_unbox = TRUE, pretty = TRUE,
                         na = "null", force = TRUE)
  }

  invisible(structure(
    list(
      path = path,
      format = format,
      sha256 = sha256_digest(path, file = TRUE),
      lossless = length(declared_losses) == 0L,
      declared_losses = declared_losses,
      n_rows = nrow(rows)
    ),
    class = "gradetrige_export"
  ))
}

#' Export Portable Editorial Audit Dossier (`export_editorial_bundle`)
#'
#' Generates a self-contained, auditable dossier directory for editorial
#' committees containing: (1) a structured Markdown report (`editorial-report.md`)
#' separating statistical prediction and assumptions from non-automatic
#' editorial recommendations, rule trace, applicability flags, and a printable
#' qualitative human checklist; (2) GRADEpro-compatible CSV (`gradepro-sof.csv`);
#' (3) lossless MAGICapp-style JSON (`magicapp-sof.json`); and (4) a SHA-256
#' integrity manifest (`manifest.json`) hashing every generated file.
#'
#' @param result A `"gradetrige_surveillance"` or `"gradetrige_audit"` object.
#' @param out_dir Directory path where the bundle files will be written.
#' @param lang Optional language override (`"en"` or `"es"`); defaults to
#'   `result$lang`.
#'
#' @return Invisibly, an object of class `"gradetrige_bundle"` with `out_dir`,
#'   `files`, `hashes`, and `manifest_path`.
#' @export
export_editorial_bundle <- function(result, out_dir, lang = NULL) {
  if (!inherits(result, "gradetrige_surveillance") && !inherits(result, "gradetrige_audit")) {
    stop("`result` must be a `gradetrige_surveillance` or `gradetrige_audit` object.",
         call. = FALSE)
  }
  if (!is.character(out_dir) || length(out_dir) != 1L || is.na(out_dir) || !nzchar(out_dir)) {
    stop("`out_dir` must be a non-empty directory path.", call. = FALSE)
  }
  lang <- if (is.null(lang)) result$lang else match.arg(lang, c("en", "es"))
  es <- (lang == "es")

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  md_path <- file.path(out_dir, "editorial-report.md")
  csv_path <- file.path(out_dir, "gradepro-sof.csv")
  json_path <- file.path(out_dir, "magicapp-sof.json")
  manifest_path <- file.path(out_dir, "manifest.json")

  export_grade_sof(result, csv_path, format = "gradepro_csv", on_loss = "declare")
  export_grade_sof(result, json_path, format = "magicapp_json", on_loss = "error")

  at <- result$audit_trail
  app <- result$applicability
  rec <- result$recommendation

  md <- character(0)
  md <- c(md, if (es) "# Expediente de Triaje Editorial (`gradetrige`)" else "# Editorial Triage Dossier (`gradetrige`)")
  md <- c(md, "")
  md <- c(md, if (es) "## 1. Trazabilidad y Huella Inmutable" else "## 1. Provenance and Audit Fingerprint")
  md <- c(md, "")
  md <- c(md, if (es) "| Campo | Valor |" else "| Field | Value |")
  md <- c(md, "| --- | --- |")
  md <- c(md, sprintf("| %s | `%s` |", if (es) "Modo" else "Mode", result$mode))
  md <- c(md, sprintf("| %s | `%s` |", if (es) "Versi\u00f3n de gradetrige" else "gradetrige version", at$gradetrige_version))
  md <- c(md, sprintf("| %s | `%s` (`%s`) |", if (es) "Perfil YAML" else "YAML profile", at$rules_profile, at$rules_schema_version))
  md <- c(md, sprintf("| %s | `%s` |", if (es) "Fecha UTC" else "UTC timestamp", at$timestamp_utc))
  md <- c(md, sprintf("| %s | `%s` |", if (es) "SHA-256 datos" else "Data SHA-256", at$input_data_sha256))
  md <- c(md, sprintf("| %s | `%s` |", if (es) "SHA-256 reglas" else "Rules SHA-256", at$rules_sha256))
  if (!is.null(at$input_file_sha256) && !is.na(at$input_file_sha256)) {
    md <- c(md, sprintf("| %s | `%s` |", if (es) "SHA-256 archivo origen" else "Source file SHA-256", at$input_file_sha256))
  }
  md <- c(md, "")

  md <- c(md, if (es) "## 2. Predicci\u00f3n Estad\u00edstica y Supuestos" else "## 2. Statistical Prediction and Assumptions")
  md <- c(md, "")
  if (inherits(result, "gradetrige_surveillance")) {
    md <- c(md, sprintf("- **%s**: `%s`", if (es) "Certeza basal" else "Baseline certainty", result$certainty_baseline))
    md <- c(md, sprintf("- **%s**: %s", if (es) "Enunciado basal (Santesso)" else "Baseline statement (Santesso)", result$statement_baseline))
    md <- c(md, sprintf("- **%s**: %s (%.1f%%)", if (es) "Enunciado modal proyectado" else "Modal projected statement",
                        result$modal_statement_updated, 100 * result$modal_statement_share))
    md <- c(md, sprintf("- **P(%s)**: %.3f", if (es) "cambio de enunciado cl\u00ednico" else "clinical statement shift", result$p_statement_change))
    md <- c(md, sprintf("- **P(%s)**: %.3f", if (es) "cruce estad\u00edstico del IC" else "statistical CI null flip", result$p_statistical_ci_change))
    md <- c(md, sprintf("- **P(%s)**: RETAIN=%.3f, UPGRADE=%.3f, DOWNGRADE=%.3f, INCONCLUSIVE=%.3f",
                        if (es) "transici\u00f3n GRADE" else "GRADE transition",
                        result$p_transition["RETAIN"], result$p_transition["UPGRADE"],
                        result$p_transition["DOWNGRADE"], result$p_transition["INCONCLUSIVE"]))
  } else {
    md <- c(md, sprintf("- **%s**: `%s` -> `%s` (`%s`)", if (es) "Transici\u00f3n GRADE" else "GRADE transition",
                        result$certainty_baseline, result$certainty_updated, result$grade_transition))
    md <- c(md, sprintf("- **%s**: %s", if (es) "Enunciado basal" else "Baseline statement", result$statement_baseline))
    md <- c(md, sprintf("- **%s**: %s", if (es) "Enunciado actualizado" else "Updated statement", result$statement_updated))
  }
  assump <- result$prediction$assumptions
  md <- c(md, sprintf("- **%s**: estimator=`%s`, interval=`%s`, target=`%s`, used_mid=`%s`, ois=`%s`",
                      if (es) "Supuestos expl\u00edcitos" else "Explicit assumptions",
                      assump$estimator, assump$interval, assump$target,
                      assump$used_mid, if (is.null(assump$ois)) "NA" else as.character(assump$ois)))
  md <- c(md, "")

  md <- c(md, if (es) "## 3. Recomendaci\u00f3n Editorial (No Autom\u00e1tica)" else "## 3. Editorial Recommendation (Non-Automatic)")
  md <- c(md, "")
  md <- c(md, sprintf("- **%s**: `%s`", if (es) "Veredicto de triaje" else "Triage verdict", rec$editorial_verdict))
  md <- c(md, sprintf("- **%s**: `%s`", if (es) "Estado de aplicabilidad" else "Applicability status", app$status))
  md <- c(md, sprintf("- **%s**: `%s`", if (es) "Requiere confirmaci\u00f3n humana" else "Requires human confirmation",
                      rec$requires_human_confirmation))
  if (length(app$messages) > 0L) {
    md <- c(md, "", if (es) "### Alertas de dominio de aplicabilidad" else "### Applicability domain alerts", "")
    for (m in app$messages) md <- c(md, paste0("- ", m))
  }
  if (length(app$caveats) > 0L) {
    md <- c(md, "", if (es) "### Advertencias interpretativas" else "### Interpretive caveats", "")
    for (cv in app$caveats) md <- c(md, paste0("- ", cv))
  }
  md <- c(md, "")

  md <- c(md, if (es) "## 4. Trazabilidad de Reglas" else "## 4. Deterministic Rule Trace", "")
  for (ln in result$rule_trace) md <- c(md, paste0("- ", ln))
  md <- c(md, "")

  md <- c(md, if (es) "## 5. Auditor\u00eda Cualitativa Humana (Lista de Verificaci\u00f3n)" else "## 5. Human Qualitative Audit Checklist", "")
  md <- c(md, if (es) "| Se\u00f1al cualitativa | Estado |" else "| Qualitative signal | Status |")
  md <- c(md, "| --- | --- |")
  q_items <- result$qualitative$flags
  for (nm in names(q_items)) {
    val <- q_items[[nm]]
    st_lbl <- if (is.na(val)) {
      if (es) "[ ] Pendiente de revisi\u00f3n" else "[ ] Pending review"
    } else if (isTRUE(val)) {
      if (es) "[X] ACTIVADA" else "[X] TRIGGERED"
    } else {
      if (es) "[ ] Revisada: sin hallazgos" else "[ ] Reviewed: none"
    }
    md <- c(md, sprintf("| `%s` | %s |", nm, st_lbl))
  }
  md <- c(md, "")
  md <- c(md, if (es) "Firma editor / metod\u00f3logo: ______________________  Fecha: ____________" else "Editor / Methodologist signature: ______________________  Date: ____________")

  writeLines(md, con = md_path, useBytes = TRUE)

  files_vec <- c(
    editorial_report = md_path,
    gradepro_sof_csv = csv_path,
    magicapp_sof_json = json_path
  )
  hashes <- vapply(files_vec, function(p) sha256_digest(p, file = TRUE), character(1))

  rlang::check_installed("jsonlite", reason = "to write bundle integrity manifest.json")
  manifest <- list(
    schema = "gradetrige-editorial-bundle-v1",
    gradetrige_version = at$gradetrige_version,
    created_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    editorial_verdict = result$editorial_verdict,
    applicability_status = app$status,
    source_data_sha256 = at$input_data_sha256,
    rules_sha256 = at$rules_sha256,
    files = lapply(names(files_vec), function(nm) {
      list(
        role = nm,
        filename = basename(files_vec[[nm]]),
        sha256 = unname(hashes[[nm]])
      )
    })
  )
  jsonlite::write_json(manifest, path = manifest_path, auto_unbox = TRUE, pretty = TRUE)

  invisible(structure(
    list(
      out_dir = out_dir,
      files = c(files_vec, manifest = manifest_path),
      hashes = c(hashes, manifest = sha256_digest(manifest_path, file = TRUE)),
      manifest_path = manifest_path
    ),
    class = "gradetrige_bundle"
  ))
}

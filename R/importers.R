map_revman_measure <- function(raw_m, data_type = "DICH") {
  if (is.null(raw_m) || length(raw_m) == 0L || is.na(raw_m) || !nzchar(trimws(raw_m))) {
    return(if (data_type == "CONT") "SMD" else "OR")
  }
  s <- tolower(trimws(as.character(raw_m[1L])))
  if (grepl("risk ratio|relative risk|^rr$", s)) return("RR")
  if (grepl("odds ratio|^or$|peto", s)) return("OR")
  if (grepl("risk difference|^rd$", s)) return("RD")
  if (grepl("std\\.? mean|standardised mean|standardized mean|^smd$", s)) return("SMD")
  if (grepl("mean difference|^md$", s)) return("MD")
  if (grepl("hazard ratio|^hr$", s)) return("HR")
  if (grepl("rate ratio|^irr$", s)) return("IRR")
  if (grepl("ratio of means|^rom$", s)) return("ROM")
  if (data_type == "CONT") "SMD" else "OR"
}

#' Import Study-Level Meta-Analyses from RevMan Web or RevMan 5 Files
#'
#' Reads Cochrane / RevMan data exports directly without manual re-entry:
#' RevMan Web `.zip` data packages (`*-data-rows.csv` plus
#' `*-overall-estimates-and-settings.csv`), standalone RevMan CSV tables, or
#' legacy RevMan 5 `.rm5` XML files. Automatically extracts comparisons,
#' outcomes, effect measures, subgroup indicators, participant counts, and
#' study-level effect sizes, running [validate_inputs()] on every outcome and
#' recording the input file's SHA-256 fingerprint.
#'
#' @param path Path to a `.zip`, `.csv`, or `.rm5` file.
#' @param primary_outcomes Optional character vector of outcome IDs or names to
#'   mark as primary outcomes (or a `"grade_sof"` object from [read_grade_sof()]
#'   whose outcomes are treated as primary).
#' @param include_subgroups Logical scalar (default `FALSE`): when `FALSE`,
#'   outcome-level summaries pool across unique study rows per outcome; when
#'   `TRUE`, each subgroup is also exposed as its own analysis unit.
#' @param lang Diagnostic language passed to [validate_inputs()]: `"en"` or
#'   `"es"`.
#'
#' @return An object of class `"gradetrige_revman"` containing `outcomes`
#'   (summary data frame of extracted analyses), `analyses` (named list of
#'   validated study tables and metadata), and `file_sha256`.
#' @export
read_revman_data <- function(path,
                             primary_outcomes = NULL,
                             include_subgroups = FALSE,
                             lang = c("en", "es")) {
  lang <- match.arg(lang)
  include_subgroups <- check_logical_scalar(include_subgroups, "include_subgroups")
  if (!is.character(path) || length(path) != 1L || is.na(path) || !file.exists(path)) {
    stop("`path` must point to an existing RevMan `.zip`, `.csv`, or `.rm5` file.",
         call. = FALSE)
  }

  ext <- tolower(tools::file_ext(path))
  file_hash <- sha256_digest(path, file = TRUE)

  raw_rows <- switch(ext,
    rm5 = parse_revman_rm5(path),
    xml = parse_revman_rm5(path),
    zip = parse_revman_zip(path),
    csv = parse_revman_csv(path),
    stop(sprintf("Unsupported RevMan file extension '.%s' (expected .zip, .csv, or .rm5).", ext),
         call. = FALSE)
  )

  if (is.null(raw_rows) || nrow(raw_rows) == 0L) {
    stop("No study-level analysis rows were found in the supplied RevMan file.",
         call. = FALSE)
  }

  sof_names <- character(0)
  if (inherits(primary_outcomes, "grade_sof")) {
    sof_names <- tolower(trimws(c(primary_outcomes$table$outcome_id,
                                  primary_outcomes$table$outcome_name)))
  } else if (is.character(primary_outcomes)) {
    sof_names <- tolower(trimws(primary_outcomes))
  }
  sof_names <- unique(sof_names[!is.na(sof_names) & nzchar(sof_names)])

  unit_key <- if (include_subgroups) {
    paste(raw_rows$comparison, raw_rows$outcome, raw_rows$subgroup, sep = ".")
  } else {
    paste(raw_rows$comparison, raw_rows$outcome, sep = ".")
  }
  raw_rows$analysis_id <- unit_key

  groups <- split(raw_rows, factor(raw_rows$analysis_id, levels = unique(raw_rows$analysis_id)))
  analyses <- list()
  summary_rows <- list()

  for (aid in names(groups)) {
    g <- groups[[aid]]
    if (!include_subgroups) {
      # Keep unique studies within an overall outcome if listed across subgroups
      has_overall <- any(g$subgroup == 0L)
      if (has_overall && any(g$subgroup > 0L)) {
        g <- g[g$subgroup == 0L, , drop = FALSE]
      } else if (anyDuplicated(tolower(trimws(g$study)))) {
        g <- g[!duplicated(tolower(trimws(g$study))), , drop = FALSE]
      }
    }

    meas <- g$measure[1L]
    val <- validate_inputs(g, measure = meas, lang = lang)
    oname <- g$outcome_name[1L]
    is_prim <- (tolower(aid) %in% sof_names) || (tolower(trimws(oname)) %in% sof_names)

    analyses[[aid]] <- list(
      analysis_id = aid,
      comparison = g$comparison[1L],
      outcome = g$outcome[1L],
      outcome_name = oname,
      subgroup = if (include_subgroups) g$subgroup[1L] else 0L,
      subgroup_name = if (include_subgroups) g$subgroup_name[1L] else "",
      has_subgroups = any(groups[[aid]]$subgroup > 0L),
      is_primary = is_prim,
      type = g$type[1L],
      measure = meas,
      validation = val
    )

    summary_rows[[length(summary_rows) + 1L]] <- data.frame(
      analysis_id = aid,
      comparison = g$comparison[1L],
      outcome = g$outcome[1L],
      outcome_name = oname,
      measure = meas,
      has_subgroups = any(groups[[aid]]$subgroup > 0L),
      is_primary = is_prim,
      k_usable = val$k_valid,
      ok = val$ok,
      degraded = val$degraded,
      stringsAsFactors = FALSE
    )
  }

  structure(
    list(
      source_file = basename(path),
      file_sha256 = file_hash,
      outcomes = do.call(rbind, summary_rows),
      analyses = analyses
    ),
    class = "gradetrige_revman"
  )
}

parse_revman_rm5 <- function(path) {
  rlang::check_installed("xml2", reason = "to read RevMan 5 (.rm5) XML files")
  num <- function(x) suppressWarnings(as.numeric(x))
  doc <- xml2::read_xml(path)
  st <- xml2::xml_find_all(doc, "//STUDY")
  study_map <- stats::setNames(xml2::xml_attr(st, "NAME"), xml2::xml_attr(st, "ID"))
  year_map <- stats::setNames(num(xml2::xml_attr(st, "YEAR")), xml2::xml_attr(st, "ID"))

  out <- list()
  for (type in c("DICH", "CONT", "IV", "IPD")) {
    rows <- xml2::xml_find_all(doc, sprintf("//%s_DATA", type))
    if (!length(rows)) next
    a <- function(name) xml2::xml_attr(rows, name)
    comp_node <- xml2::xml_find_first(rows, "ancestor::COMPARISON")
    out_node <- xml2::xml_find_first(rows, sprintf("ancestor::%s_OUTCOME", type))
    sub_node <- xml2::xml_find_first(rows, sprintf("parent::%s_SUBGROUP", type))

    comp_no <- num(xml2::xml_attr(comp_node, "NO"))
    out_no <- num(xml2::xml_attr(out_node, "NO"))
    out_name_node <- xml2::xml_find_first(out_node, "./NAME")
    out_name <- xml2::xml_text(out_name_node)
    out_name[is.na(out_name) | !nzchar(trimws(out_name))] <- paste0("Outcome ", out_no[is.na(out_name) | !nzchar(trimws(out_name))])

    eff_attr <- xml2::xml_attr(out_node, "EFFECT_MEASURE")
    meas <- vapply(eff_attr, map_revman_measure, character(1), data_type = type)

    sub_no <- num(xml2::xml_attr(sub_node, "NO"))
    sub_name <- xml2::xml_text(xml2::xml_find_first(sub_node, "./NAME"))
    sub_name[is.na(sub_name)] <- ""

    id <- a("STUDY_ID")
    yi <- sei <- rep(NA_real_, length(rows))
    ni <- rep(NA_real_, length(rows))
    if (type == "IV") {
      yi <- num(a("ESTIMATE"))
      sei <- num(a("SE"))
      ni <- num(a("TOTAL_1")) + num(a("TOTAL_2"))
    } else if (type == "IPD") {
      v <- num(a("VAR"))
      yi <- ifelse(!is.na(v) & v > 0, num(a("O_E")) / v, NA_real_)
      sei <- ifelse(!is.na(v) & v > 0, 1 / sqrt(v), NA_real_)
      ni <- num(a("TOTAL_1")) + num(a("TOTAL_2"))
    }

    out[[type]] <- data.frame(
      comparison = ifelse(is.na(comp_no), 1L, as.integer(comp_no)),
      outcome = ifelse(is.na(out_no), 1L, as.integer(out_no)),
      outcome_name = trimws(out_name),
      type = type,
      measure = unname(meas),
      subgroup = ifelse(is.na(sub_no), 0L, as.integer(sub_no)),
      subgroup_name = trimws(sub_name),
      study = unname(study_map[id]),
      year = unname(year_map[id]),
      e1 = num(a("EVENTS_1")), n1 = num(a("TOTAL_1")),
      e2 = num(a("EVENTS_2")), n2 = num(a("TOTAL_2")),
      m1 = num(a("MEAN_1")), sd1 = num(a("SD_1")),
      m2 = num(a("MEAN_2")), sd2 = num(a("SD_2")),
      yi = yi, sei = sei, ni = ni,
      stringsAsFactors = FALSE
    )
  }
  do.call(rbind, out)
}

parse_revman_zip <- function(path) {
  num <- function(x) suppressWarnings(as.numeric(x))
  files <- utils::unzip(path, list = TRUE)$Name
  read_member <- function(pattern) {
    f <- grep(pattern, files, value = TRUE)
    if (length(f) != 1L) return(NULL)
    con <- unz(path, f)
    on.exit(try(close(con), silent = TRUE), add = TRUE)
    utils::read.csv(con, check.names = FALSE, stringsAsFactors = FALSE,
                    fileEncoding = "UTF-8-BOM", colClasses = "character")
  }
  rows <- read_member("-data-rows\\.csv$")
  set <- read_member("-overall-estimates-and-settings\\.csv$")
  if (is.null(rows) || !nrow(rows)) return(NULL)
  parse_revman_tables(rows, set)
}

parse_revman_csv <- function(path) {
  rows <- utils::read.csv(path, check.names = FALSE, stringsAsFactors = FALSE,
                          fileEncoding = "UTF-8-BOM", colClasses = "character")
  if ("Analysis group" %in% names(rows) && "Study" %in% names(rows)) {
    return(parse_revman_tables(rows, NULL))
  }
  # Generic structured CSV (study, yi/sei/ni or e1/n1/e2/n2)
  num <- function(col) if (col %in% names(rows)) suppressWarnings(as.numeric(rows[[col]])) else rep(NA_real_, nrow(rows))
  chr <- function(col, def) if (col %in% names(rows)) as.character(rows[[col]]) else rep(def, nrow(rows))
  meas_col <- chr("measure", "OR")
  data.frame(
    comparison = as.integer(ifelse(is.na(num("comparison")), 1L, num("comparison"))),
    outcome = as.integer(ifelse(is.na(num("outcome")), 1L, num("outcome"))),
    outcome_name = chr("outcome_name", "Outcome 1"),
    type = ifelse(meas_col %in% c("MD", "SMD"), "CONT", "DICH"),
    measure = meas_col,
    subgroup = as.integer(ifelse(is.na(num("subgroup")), 0L, num("subgroup"))),
    subgroup_name = chr("subgroup_name", ""),
    study = chr("study", paste0("Study_", seq_len(nrow(rows)))),
    year = num("year"),
    e1 = num("e1"), n1 = num("n1"), e2 = num("e2"), n2 = num("n2"),
    m1 = num("m1"), sd1 = num("sd1"), m2 = num("m2"), sd2 = num("sd2"),
    yi = num("yi"), sei = num("sei"), ni = num("ni"),
    stringsAsFactors = FALSE
  )
}

parse_revman_tables <- function(rows, set) {
  num <- function(x) if (is.null(x)) rep(NA_real_, nrow(rows)) else suppressWarnings(as.numeric(x))
  key <- function(d) paste(d[["Analysis group"]], d[["Analysis number"]])

  if (!is.null(set) && nrow(set) > 0L) {
    idx <- match(key(rows), key(set))
    type_map <- c(Dichotomous = "DICH", Continuous = "CONT",
                  `Contrast level` = "IV", `O-E and Variance` = "IPD")
    dtype <- unname(type_map[set[["Data type"]][idx]])
    dtype[is.na(dtype)] <- "DICH"
    raw_meas <- if ("Effect measure" %in% names(set)) set[["Effect measure"]][idx] else rep("", nrow(rows))
    meas <- mapply(map_revman_measure, raw_meas, dtype, USE.NAMES = FALSE)
    oname <- if ("Analysis name" %in% names(set)) set[["Analysis name"]][idx] else paste("Outcome", rows[["Analysis number"]])
  } else {
    has_dich <- !all(is.na(num(rows[["Experimental cases"]])))
    has_cont <- !all(is.na(num(rows[["Experimental mean"]])))
    dtype <- rep(if (has_dich) "DICH" else if (has_cont) "CONT" else "IV", nrow(rows))
    meas <- vapply(dtype, function(tp) if (tp == "CONT") "SMD" else "OR", character(1))
    oname <- if ("Analysis name" %in% names(rows)) rows[["Analysis name"]] else paste("Outcome", rows[["Analysis number"]])
  }

  v <- num(rows[["Variance"]])
  ipd <- dtype == "IPD"
  iv <- dtype == "IV"
  yi <- ifelse(ipd & !is.na(v) & v > 0, num(rows[["O-E"]]) / v,
               ifelse(iv, num(rows[["GIV Mean"]]), NA_real_))
  sei <- ifelse(ipd & !is.na(v) & v > 0, 1 / sqrt(v),
                ifelse(iv, num(rows[["GIV SE"]]), NA_real_))
  n1 <- num(rows[["Experimental N"]]); n2 <- num(rows[["Control N"]])
  sub_str <- if ("Subgroup" %in% names(rows)) rows[["Subgroup"]] else rep("", nrow(rows))
  sub_str[is.na(sub_str)] <- ""

  data.frame(
    comparison = as.integer(ifelse(is.na(num(rows[["Analysis group"]])), 1L, num(rows[["Analysis group"]]))),
    outcome = as.integer(ifelse(is.na(num(rows[["Analysis number"]])), 1L, num(rows[["Analysis number"]]))),
    outcome_name = trimws(oname),
    type = dtype,
    measure = meas,
    subgroup = ifelse(!nzchar(trimws(sub_str)), 0L, as.integer(factor(sub_str))),
    subgroup_name = trimws(sub_str),
    study = rows[["Study"]],
    year = num(rows[["Study year"]]),
    e1 = num(rows[["Experimental cases"]]), n1 = n1,
    e2 = num(rows[["Control cases"]]), n2 = n2,
    m1 = num(rows[["Experimental mean"]]), sd1 = num(rows[["Experimental SD"]]),
    m2 = num(rows[["Control mean"]]), sd2 = num(rows[["Control SD"]]),
    yi = yi, sei = sei, ni = n1 + n2,
    stringsAsFactors = FALSE
  )
}

#' Import Baseline GRADE Summary-of-Findings Profiles (CSV or JSON)
#'
#' Reads structured GRADEpro GDT, MAGICapp, or template Summary-of-Findings
#' files (`.csv` or `.json`), constructing validated [grade_profile()] objects
#' for each outcome along with baseline control risk, clinical MID boundaries,
#' optimal information size, and input file SHA-256 fingerprint.
#'
#' @param path Path to a readable `.csv` or `.json` file.
#'
#' @return An object of class `"grade_sof"` containing `profiles` (named list of
#'   [grade_profile()] objects), `table` (normalised summary data frame), and
#'   `file_sha256`.
#' @export
read_grade_sof <- function(path) {
  if (!is.character(path) || length(path) != 1L || is.na(path) || !file.exists(path)) {
    stop("`path` must point to an existing GRADE SoF `.csv` or `.json` file.",
         call. = FALSE)
  }
  ext <- tolower(tools::file_ext(path))
  file_hash <- sha256_digest(path, file = TRUE)

  df <- if (ext == "csv") {
    utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE)
  } else if (ext == "json") {
    rlang::check_installed("jsonlite", reason = "to read JSON Summary-of-Findings exports")
    raw_j <- jsonlite::fromJSON(path, simplifyDataFrame = TRUE)
    if (is.data.frame(raw_j)) raw_j else if (is.list(raw_j) && is.data.frame(raw_j$outcomes)) {
      raw_j$outcomes
    } else {
      stop("JSON Summary-of-Findings file must contain an array of outcome objects or an `outcomes` field.",
           call. = FALSE)
    }
  } else {
    stop(sprintf("Unsupported GRADE SoF extension '.%s' (expected .csv or .json).", ext),
         call. = FALSE)
  }

  if (!is.data.frame(df) || nrow(df) == 0L) {
    stop("GRADE Summary-of-Findings table contains no outcome rows.", call. = FALSE)
  }

  nms <- tolower(gsub("[^a-z0-9]+", "_", names(df)))
  names(df) <- nms

  pick_chr <- function(cands, def = "") {
    hit <- intersect(cands, names(df))
    if (length(hit) == 0L) rep(def, nrow(df)) else as.character(df[[hit[1L]]])
  }
  pick_num <- function(cands, def = NA_real_) {
    hit <- intersect(cands, names(df))
    if (length(hit) == 0L) rep(def, nrow(df)) else suppressWarnings(as.numeric(df[[hit[1L]]]))
  }

  norm_cert <- function(x) {
    s <- tolower(trimws(x))
    s <- gsub("[ -]+", "_", s)
    s[s %in% c("alta", "high")] <- "high"
    s[s %in% c("moderada", "moderate")] <- "moderate"
    s[s %in% c("baja", "low")] <- "low"
    s[s %in% c("muy_baja", "very_low", "verylow")] <- "very_low"
    s
  }

  oid <- pick_chr(c("outcome_id", "analysis_id", "id"), paste0("outcome_", seq_len(nrow(df))))
  oname <- pick_chr(c("outcome_name", "outcome", "title"), oid)
  cert <- norm_cert(pick_chr(c("certainty", "quality", "grade_certainty"), "high"))
  start_c <- norm_cert(pick_chr(c("start_certainty", "starting_certainty"), "high"))
  start_c[!(start_c %in% c("high", "low"))] <- "high"

  rob <- as.integer(ifelse(is.na(pick_num(c("risk_of_bias", "rob"), 0)), 0, pick_num(c("risk_of_bias", "rob"), 0)))
  inc <- as.integer(ifelse(is.na(pick_num(c("inconsistency", "heterogeneity"), 0)), 0, pick_num(c("inconsistency", "heterogeneity"), 0)))
  ind <- as.integer(ifelse(is.na(pick_num(c("indirectness"), 0)), 0, pick_num(c("indirectness"), 0)))
  imp <- as.integer(ifelse(is.na(pick_num(c("imprecision"), 0)), 0, pick_num(c("imprecision"), 0)))
  pub <- as.integer(ifelse(is.na(pick_num(c("publication_bias", "reporting_bias"), 0)), 0, pick_num(c("publication_bias", "reporting_bias"), 0)))

  brisk <- pick_num(c("baseline_risk", "control_risk", "cer"), NA_real_)
  mid_sym <- pick_num(c("mid", "mid_abs"), NA_real_)
  mid_lo <- pick_num(c("mid_lower"), NA_real_)
  mid_hi <- pick_num(c("mid_upper"), NA_real_)
  ois_v <- pick_num(c("ois", "optimal_information_size"), NA_real_)
  desir <- tolower(trimws(pick_chr(c("desirable_direction", "beneficial_direction"), "lower")))
  desir[!(desir %in% c("lower", "higher"))] <- "lower"

  profiles <- list()
  for (i in seq_len(nrow(df))) {
    mlo <- if (!is.na(mid_lo[i])) mid_lo[i] else if (!is.na(mid_sym[i])) -abs(mid_sym[i]) else NULL
    mhi <- if (!is.na(mid_hi[i])) mid_hi[i] else if (!is.na(mid_sym[i])) abs(mid_sym[i]) else NULL
    prof <- grade_profile(
      certainty = cert[i],
      start_certainty = start_c[i],
      risk_of_bias = -abs(rob[i]),
      inconsistency = -abs(inc[i]),
      indirectness = -abs(ind[i]),
      imprecision = -abs(imp[i]),
      publication_bias = -abs(pub[i]),
      mid_lower = mlo,
      mid_upper = mhi,
      ois = if (is.na(ois_v[i])) NULL else ois_v[i],
      baseline_risk = if (is.na(brisk[i])) NULL else brisk[i],
      desirable_direction = desir[i]
    )
    profiles[[oid[i]]] <- prof
  }

  norm_tbl <- data.frame(
    outcome_id = oid,
    outcome_name = oname,
    certainty = cert,
    risk_of_bias = -abs(rob),
    inconsistency = -abs(inc),
    indirectness = -abs(ind),
    imprecision = -abs(imp),
    publication_bias = -abs(pub),
    baseline_risk = brisk,
    mid_lower = vapply(profiles, function(p) if (is.null(p$mid_lower)) NA_real_ else p$mid_lower, numeric(1)),
    mid_upper = vapply(profiles, function(p) if (is.null(p$mid_upper)) NA_real_ else p$mid_upper, numeric(1)),
    ois = ois_v,
    desirable_direction = desir,
    stringsAsFactors = FALSE
  )

  structure(
    list(
      source_file = basename(path),
      file_sha256 = file_hash,
      table = norm_tbl,
      profiles = profiles
    ),
    class = "grade_sof"
  )
}

#' Write a Blank GRADE Summary-of-Findings CSV Template
#'
#' Creates a documented CSV template for editorial teams that do not export
#' directly from GRADEpro GDT or MAGICapp.
#'
#' @param path Output `.csv` path.
#'
#' @return Invisibly returns `path`.
#' @export
write_grade_sof_template <- function(path) {
  tmpl <- data.frame(
    outcome_id = c("1.1", "1.2"),
    outcome_name = c("All-cause mortality at 30 days", "Length of hospital stay (days)"),
    certainty = c("moderate", "low"),
    start_certainty = c("high", "high"),
    risk_of_bias = c(0L, -1L),
    inconsistency = c(0L, 0L),
    indirectness = c(0L, 0L),
    imprecision = c(-1L, -1L),
    publication_bias = c(0L, 0L),
    baseline_risk = c(0.15, NA_real_),
    mid_lower = c(-0.01, -1.0),
    mid_upper = c(0.01, 1.0),
    ois = c(2000, 800),
    desirable_direction = c("lower", "lower"),
    stringsAsFactors = FALSE
  )
  utils::write.csv(tmpl, file = path, row.names = FALSE, na = "")
  invisible(path)
}

#' Coerce External Meta-Analysis Objects to `gradetrige` Format
#'
#' Converts fitted objects from `metafor` (`rma.uni`), `meta` (`metagen`,
#' `metabin`, `metacont`), imported [read_revman_data()] structures, or study
#' data frames into a `"gradetrige_meta"` object without manual transformation.
#'
#' @param x Object to convert (`rma.uni`, `meta`, `gradetrige_revman`, or
#'   `data.frame`).
#' @param ... Additional arguments passed to [analyse_meta()] (such as `ni`,
#'   `measure`, `estimator`, or `interval`).
#'
#' @return An object of class `"gradetrige_meta"`.
#' @export
as_gradetrige <- function(x, ...) {
  UseMethod("as_gradetrige")
}

#' @export
as_gradetrige.gradetrige_meta <- function(x, ...) {
  x
}

#' @export
as_gradetrige.rma.uni <- function(x, ni = NULL, measure = NULL, ...) {
  yi <- as.double(x$yi)
  vi <- as.double(x$vi)
  if (is.null(ni) && !is.null(x$ni) && length(x$ni) == length(yi) && !anyNA(x$ni)) {
    ni <- as.double(x$ni)
  }
  if (is.null(measure)) {
    m_attr <- attr(x$yi, "measure")
    if (is.null(m_attr) && !is.null(x$measure)) m_attr <- x$measure
    measure <- if (!is.null(m_attr) && m_attr %in% SUPPORTED_MEASURES) m_attr else "MD"
  }
  analyse_meta(yi = yi, sei = sqrt(vi), ni = ni, measure = measure, ...)
}

#' @export
as_gradetrige.meta <- function(x, measure = NULL, ...) {
  keep <- if (!is.null(x$exclude)) !as.logical(x$exclude) else rep(TRUE, length(x$TE))
  yi <- as.double(x$TE[keep])
  sei <- as.double(x$seTE[keep])
  ni <- if (!is.null(x$n.e) && !is.null(x$n.c)) {
    as.double(x$n.e[keep] + x$n.c[keep])
  } else if (!is.null(x$n)) {
    as.double(x$n[keep])
  } else {
    NULL
  }
  if (!is.null(ni) && (anyNA(ni) || any(!is.finite(ni)))) ni <- NULL
  if (is.null(measure)) {
    sm <- if (!is.null(x$sm)) toupper(trimws(x$sm)) else "MD"
    measure <- if (sm %in% SUPPORTED_MEASURES) sm else "MD"
  }
  analyse_meta(yi = yi, sei = sei, ni = ni, measure = measure, ...)
}

#' @export
as_gradetrige.gradetrige_revman <- function(x, analysis_id = NULL, ...) {
  if (is.null(analysis_id)) {
    ok_ids <- names(x$analyses)[vapply(x$analyses, function(a) a$validation$ok, logical(1))]
    if (length(ok_ids) == 0L) {
      stop("No valid outcome with >= 2 usable studies found in `gradetrige_revman` object.",
           call. = FALSE)
    }
    analysis_id <- ok_ids[1L]
  }
  if (!(analysis_id %in% names(x$analyses))) {
    stop(sprintf("`analysis_id` '%s' not found in RevMan object.", analysis_id), call. = FALSE)
  }
  an <- x$analyses[[analysis_id]]
  if (!an$validation$ok) {
    stop(sprintf("Outcome '%s' failed pre-flight validation: %s",
                 analysis_id, paste(an$validation$issues$message, collapse = "; ")),
         call. = FALSE)
  }
  cd <- an$validation$clean_data
  ni <- if (anyNA(cd$ni)) NULL else cd$ni
  analyse_meta(yi = cd$yi, sei = cd$sei, ni = ni, measure = an$measure, ...)
}

#' @export
as_gradetrige.data.frame <- function(x, measure = "OR", lang = c("en", "es"), ...) {
  lang <- match.arg(lang)
  val <- validate_inputs(x, measure = measure, lang = lang)
  if (!val$ok) {
    stop(paste(val$issues$message, collapse = "; "), call. = FALSE)
  }
  cd <- val$clean_data
  ni <- if (anyNA(cd$ni)) NULL else cd$ni
  analyse_meta(yi = cd$yi, sei = cd$sei, ni = ni, measure = measure, ...)
}

#' @export
print.gradetrige_revman <- function(x, ...) {
  cat(sprintf("<gradetrige_revman: %s (%d analyses, SHA-256: %s...)>\n",
              x$source_file, nrow(x$outcomes), substr(x$file_sha256, 1L, 12L)))
  print(x$outcomes, row.names = FALSE)
  invisible(x)
}

#' @export
print.grade_sof <- function(x, ...) {
  cat(sprintf("<grade_sof: %s (%d outcomes, SHA-256: %s...)>\n",
              x$source_file, nrow(x$table), substr(x$file_sha256, 1L, 12L)))
  print(x$table[, c("outcome_id", "outcome_name", "certainty", "imprecision", "inconsistency")],
        row.names = FALSE)
  invisible(x)
}

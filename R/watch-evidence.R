# Decoupled bibliographic surveillance satellite (OpenAlex, Crossref, ClinicalTrials.gov)

default_json_fetcher <- function(url) {
  rlang::check_installed("jsonlite", reason = "to parse open bibliographic API responses")
  con <- url(url, open = "rb")
  on.exit(try(close(con), silent = TRUE), add = TRUE)
  txt <- paste(readLines(con, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  jsonlite::fromJSON(txt, simplifyVector = TRUE, simplifyDataFrame = FALSE)
}

build_watch_url <- function(source, doi = NULL, pico = NULL, since = NULL, max_results = 20L) {
  q_parts <- character(0)
  if (!is.null(pico) && is.list(pico)) {
    q_parts <- unlist(pico[c("population", "intervention", "comparator", "outcome")], use.names = FALSE)
    q_parts <- q_parts[!is.na(q_parts) & nzchar(trimws(q_parts))]
  } else if (is.character(pico) && length(pico) >= 1L) {
    q_parts <- pico[!is.na(pico) & nzchar(trimws(pico))]
  }
  q_str <- utils::URLencode(paste(q_parts, collapse = " "), reserved = TRUE)
  doi_clean <- if (!is.null(doi) && nzchar(trimws(doi))) utils::URLencode(trimws(doi), reserved = TRUE) else ""

  if (source == "openalex") {
    base <- "https://api.openalex.org/works?"
    params <- c(paste0("per-page=", as.integer(max_results)))
    if (nzchar(doi_clean)) {
      params <- c(params, paste0("filter=cites:https://doi.org/", doi_clean))
    } else if (nzchar(q_str)) {
      params <- c(params, paste0("search=", q_str))
    }
    if (!is.null(since) && nzchar(since)) {
      params <- c(params, paste0("filter=from_publication_date:", since))
    }
    return(paste0(base, paste(params, collapse = "&")))
  }

  if (source == "crossref") {
    base <- "https://api.crossref.org/works?"
    params <- c(paste0("rows=", as.integer(max_results)))
    if (nzchar(q_str)) {
      params <- c(params, paste0("query.bibliographic=", q_str))
    } else if (nzchar(doi_clean)) {
      params <- c(params, paste0("query=", doi_clean))
    }
    if (!is.null(since) && nzchar(since)) {
      params <- c(params, paste0("filter=from-pub-date:", since))
    }
    return(paste0(base, paste(params, collapse = "&")))
  }

  if (source == "clinicaltrials") {
    base <- "https://clinicaltrials.gov/api/v2/studies?"
    params <- c(paste0("pageSize=", as.integer(max_results)))
    if (nzchar(q_str)) {
      params <- c(params, paste0("query.term=", q_str))
    } else if (nzchar(doi_clean)) {
      params <- c(params, paste0("query.term=", doi_clean))
    }
    return(paste0(base, paste(params, collapse = "&")))
  }

  stop(sprintf("Unknown bibliographic source '%s'.", source), call. = FALSE)
}

normalise_watch_records <- function(source, raw) {
  empty_df <- data.frame(
    source = character(0),
    record_id = character(0),
    title = character(0),
    published_date = character(0),
    estimated_n = numeric(0),
    status = character(0),
    url = character(0),
    stringsAsFactors = FALSE
  )
  if (is.null(raw) || !is.list(raw)) return(empty_df)

  if (source == "openalex") {
    res <- raw$results
    if (is.null(res) || length(res) == 0L) return(empty_df)
    return(do.call(rbind, lapply(res, function(r) {
      data.frame(
        source = "openalex",
        record_id = if (!is.null(r$doi)) as.character(r$doi) else as.character(r$id),
        title = if (!is.null(r$title)) as.character(r$title) else "",
        published_date = if (!is.null(r$publication_date)) as.character(r$publication_date) else "",
        estimated_n = NA_real_,
        status = "published",
        url = if (!is.null(r$id)) as.character(r$id) else "",
        stringsAsFactors = FALSE
      )
    })))
  }

  if (source == "crossref") {
    items <- if (!is.null(raw$message)) raw$message$items else NULL
    if (is.null(items) || length(items) == 0L) return(empty_df)
    return(do.call(rbind, lapply(items, function(r) {
      ttl <- if (is.list(r$title) || is.character(r$title)) as.character(unlist(r$title)[1L]) else ""
      dt <- ""
      if (!is.null(r$issued) && !is.null(r$issued[["date-parts"]])) {
        dp <- unlist(r$issued[["date-parts"]][[1L]])
        dt <- paste(dp, collapse = "-")
      }
      data.frame(
        source = "crossref",
        record_id = if (!is.null(r$DOI)) as.character(r$DOI) else "",
        title = ttl,
        published_date = dt,
        estimated_n = NA_real_,
        status = "published",
        url = if (!is.null(r$URL)) as.character(r$URL) else "",
        stringsAsFactors = FALSE
      )
    })))
  }

  if (source == "clinicaltrials") {
    studies <- raw$studies
    if (is.null(studies) || length(studies) == 0L) return(empty_df)
    return(do.call(rbind, lapply(studies, function(r) {
      ps <- if (!is.null(r$protocolSection)) r$protocolSection else list()
      idm <- if (!is.null(ps$identificationModule)) ps$identificationModule else list()
      stm <- if (!is.null(ps$statusModule)) ps$statusModule else list()
      dsm <- if (!is.null(ps$designModule)) ps$designModule else list()
      enr <- if (!is.null(dsm$enrollmentInfo) && !is.null(dsm$enrollmentInfo$count)) {
        suppressWarnings(as.numeric(dsm$enrollmentInfo$count))
      } else {
        NA_real_
      }
      nct <- if (!is.null(idm$nctId)) as.character(idm$nctId) else ""
      data.frame(
        source = "clinicaltrials",
        record_id = nct,
        title = if (!is.null(idm$briefTitle)) as.character(idm$briefTitle) else "",
        published_date = if (!is.null(stm$primaryCompletionDateStruct$date)) {
          as.character(stm$primaryCompletionDateStruct$date)
        } else {
          ""
        },
        estimated_n = enr,
        status = if (!is.null(stm$overallStatus)) as.character(stm$overallStatus) else "",
        url = if (nzchar(nct)) paste0("https://clinicaltrials.gov/study/", nct) else "",
        stringsAsFactors = FALSE
      )
    })))
  }

  empty_df
}

#' Monitor Open Bibliographic and Trial Registries for Candidate New Evidence
#'
#' Optional, decoupled satellite module that queries open APIs (`"openalex"`,
#' `"crossref"`, and `"clinicaltrials"`) using a review DOI or structured PICO
#' query to detect newly registered or published trials and extract candidate
#' enrolment sizes (`estimated_n`) for pre-extraction triage with
#' [surveil_outcome()]. Per-source network errors are isolated so a single
#' unavailable registry never aborts the watch run.
#'
#' @param doi Optional DOI of the index systematic review.
#' @param pico Optional named list (`population`, `intervention`, `comparator`,
#'   `outcome`) or character vector of search terms.
#' @param since Optional ISO date string (`"YYYY-MM-DD"`) filtering records
#'   published on or after that date.
#' @param sources Character vector of registries to query: subset of
#'   `c("openalex", "crossref", "clinicaltrials")`.
#' @param max_results Maximum records requested per source (default `20L`).
#' @param .fetcher Optional transport function `function(url)` returning parsed
#'   JSON as an R list (primarily for deterministic offline testing).
#'
#' @return An object of class `"gradetrige_watch"` containing `candidates`
#'   (normalised data frame), `candidate_n_new` (numeric vector of non-missing
#'   enrolment counts ready for [surveil_outcome()]), `urls`, `errors`, and
#'   `checked_utc`.
#' @export
watch_evidence <- function(doi = NULL,
                           pico = NULL,
                           since = NULL,
                           sources = c("openalex", "crossref", "clinicaltrials"),
                           max_results = 20L,
                           .fetcher = NULL) {
  sources <- unique(match.arg(sources, c("openalex", "crossref", "clinicaltrials"), several.ok = TRUE))
  if ((is.null(doi) || !nzchar(trimws(doi))) && is.null(pico)) {
    stop("Provide at least one of `doi` or `pico` to monitor new evidence.", call. = FALSE)
  }
  fetcher <- if (is.null(.fetcher)) default_json_fetcher else .fetcher

  urls <- stats::setNames(character(length(sources)), sources)
  tables <- list()
  errors <- list()

  for (src in sources) {
    u <- build_watch_url(src, doi = doi, pico = pico, since = since, max_results = max_results)
    urls[[src]] <- u
    res <- tryCatch(fetcher(u), error = function(e) e)
    if (inherits(res, "error")) {
      errors[[src]] <- conditionMessage(res)
    } else {
      tables[[src]] <- normalise_watch_records(src, res)
    }
  }

  cand <- if (length(tables) > 0L) {
    do.call(rbind, tables)
  } else {
    normalise_watch_records("openalex", NULL)
  }
  rownames(cand) <- NULL
  n_new_vec <- cand$estimated_n[!is.na(cand$estimated_n) & cand$estimated_n >= 2]

  structure(
    list(
      candidates = cand,
      candidate_n_new = as.numeric(n_new_vec),
      urls = urls,
      errors = errors,
      checked_utc = format(as.POSIXct(Sys.time(), tz = "UTC"), "%Y-%m-%dT%H:%M:%SZ")
    ),
    class = "gradetrige_watch"
  )
}

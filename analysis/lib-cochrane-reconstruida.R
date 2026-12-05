# Cochrane cases of the "reconstruida" origin (protocol, section 4, steps 2 and 5):
# the later version is the one in the 2019 CDSR snapshot (Schwab et al.); the
# earlier version is the previous published version of the same review, and its
# data are the snapshot studies whose year is not later than the year the
# earlier version was published. The rest are the new studies.
#
# Only publication records and study years are read here: no certainty level.
# A case enters the analysis only if its reconstructed earlier meta-analysis
# reproduces exactly one row of the earlier version's summary of findings
# table (21-cochrane-casos.R), which also checks the reconstruction.
#
# Rules fixed before any of these cases was linked (4 December 2026):
#   - binary outcomes ("DICH") with events and totals for every study;
#   - the earlier version published on or after 1 January 2009 (summary of
#     findings tables became part of Cochrane reviews from then);
#   - every study has a year; at least 2 earlier and 1 new study;
#   - the 150 feasibility reviews are excluded by the caller.

casos_reconstruidos <- function(RT, ST) {
  b <- new.env(); old <- setwd(RT); on.exit(setwd(old)); sys.source("analysis/02-build-cases.R", envir = b); setwd(old)
  e <- new.env(); load(file.path(RT, "analysis", "data", "CDSR.RData"), envir = e)
  d <- as.data.frame(unclass(e$data), stringsAsFactors = FALSE); rm(e)
  d <- d[d$outcome.flag == "DICH", ]
  fe <- utils::read.csv(file.path(RT, "analysis", "data", "review-dates.csv"), stringsAsFactors = FALSE)
  fe <- fe[fe$version >= 2 & !fe$placeholder_date, ]
  V <- jsonlite::stream_in(file(file.path(ST, "versions.jsonl")), verbose = FALSE)
  V <- V[!V$is_protocol & !is.na(V$date), c("review_id", "version", "date")]
  V$version <- as.integer(V$version)
  V <- V[V$review_id %in% fe$review_id, ]
  V <- V[V$version < fe$version[match(V$review_id, fe$review_id)], ]
  V <- V[order(V$review_id, -V$version), ]; V <- V[!duplicated(V$review_id), ]
  fe$ver_a <- V$version[match(fe$review_id, V$review_id)]
  fe$fecha_a <- V$date[match(fe$review_id, V$review_id)]
  fe <- fe[!is.na(fe$ver_a) & fe$fecha_a >= "2009-01-01", ]
  d <- d[d$id %in% fe$review_id, ]
  d$clave <- paste(d$id, d$comparison.nr, d$outcome.nr, sep = "|")
  d$anio_a <- as.integer(substr(fe$fecha_a[match(d$id, fe$review_id)], 1, 4))
  filas <- data.frame(clave = d$clave, study = d$study.name, year = d$study.year, e1 = d$events1, n1 = d$total1,
                      e2 = d$events2, n2 = d$total2, anio_a = d$anio_a, stringsAsFactors = FALSE)
  filas$nueva <- filas$year > filas$anio_a
  completa <- function(x) all(is.finite(c(x$e1, x$n1, x$e2, x$n2, x$year))) && all(x$n1 > 0 & x$n2 > 0)
  partes <- split(filas, filas$clave)
  ok <- vapply(partes, function(x) completa(x) && sum(!x$nueva) >= 2 && sum(x$nueva) >= 1, logical(1))
  partes <- partes[ok]
  rid <- sub("[|].*", "", names(partes))
  casos <- data.frame(
    case_id = paste0("rec:", names(partes)), review_id = rid, set = b$assign_set(rid),
    later_analysis = names(partes), type = "DICH",
    k_prev = vapply(partes, function(x) sum(!x$nueva), 0L), k_new = vapply(partes, function(x) sum(x$nueva), 0L),
    n_new = vapply(partes, function(x) paste(x$n1[x$nueva] + x$n2[x$nueva], collapse = ";"), ""),
    retained = 1, origen = "reconstruida",
    ver_a = fe$ver_a[match(rid, fe$review_id)], ver_b = fe$version[match(rid, fe$review_id)],
    pair = paste0(rid, "-rec"), stringsAsFactors = FALSE, row.names = NULL)
  filas <- do.call(rbind, partes)
  filas$clave <- paste0("rec:", filas$clave)
  rownames(filas) <- NULL
  list(casos = casos, filas = filas[c("clave", "study", "e1", "n1", "e2", "n2", "nueva")])
}

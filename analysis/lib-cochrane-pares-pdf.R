# Cochrane version pairs read entirely from the full-text PDFs (origin "pdf"):
# both versions' study-level data come from the "Data and analyses" tables of
# each PDF, and both certainty statements from its summary of findings table.
#
# Population fixed before any of these pairs was read (5 December 2026):
#   - consecutive published versions (protocols excluded) of the same review,
#     ordered by version number;
#   - the earlier version published on or after 1 January 2013;
#   - the set (development, validation, final) by Revtriage's assign_set();
#   - the caller excludes the 150 feasibility reviews and any pair already
#     covered by another origin.
# Only publication records are read here: no data, no certainty.

pares_pdf <- function(RT, ST) {
  b <- new.env(); old <- setwd(RT); on.exit(setwd(old)); sys.source("analysis/02-build-cases.R", envir = b); setwd(old)
  V <- jsonlite::stream_in(file(file.path(ST, "versions.jsonl")), verbose = FALSE)
  V <- V[!V$is_protocol & !is.na(V$date), c("review_id", "version", "date")]
  V$version <- as.integer(V$version)
  V <- V[!duplicated(V[c("review_id", "version")]), ]
  V <- V[order(V$review_id, V$version), ]
  n <- nrow(V); mismo <- V$review_id[-1] == V$review_id[-n]
  p <- data.frame(review_id = V$review_id[-n][mismo], ver_a = V$version[-n][mismo], ver_b = V$version[-1][mismo],
                  fecha_a = V$date[-n][mismo], fecha_b = V$date[-1][mismo], stringsAsFactors = FALSE)
  p <- p[p$fecha_a >= "2013-01-01", ]
  p$set <- b$assign_set(p$review_id)
  rownames(p) <- NULL
  p
}

# Cochrane cases of the "pdf" origin: consecutive versions from 2013 on
# (lib-cochrane-pares-pdf.R) whose binary study-level data come from the
# "Data and analyses" tables of both full-text PDFs (lib-cochrane-analisis-pdf.R).
#
# Matching rule mirrors Revtriage (lib-out-of-time.R):
#   - only verified binary analyses (RR or OR) with >= 3 studies in the earlier
#     version;
#   - matched by normalised study name to the later verified analysis (same
#     measure) that retains >= 80% of earlier studies and adds >= 1 new study;
#   - single best match (by retention share, then count of retained studies,
#     then identical analysis number; ties discarded), each later analysis used
#     at most once;
#   - pairs already covered by instantanea, pares_2019 or reconstruida are
#     excluded by the caller.
#
# Certainty levels are never read here.

source("analysis/lib-cochrane-pares-pdf.R")
source("analysis/lib-cochrane-analisis-pdf.R")

norm_estudio <- function(s) {
  s <- tolower(trimws(as.character(s)))
  gsub("[^a-z0-9]", "", s)
}

casos_pdf <- function(RT, ST, conjunto, muestra_viab, pares_existentes = character(),
                      dir_pdf = file.path("analysis", "data", "cochrane", "pdf"),
                      tiene_sof = NULL) {
  pp <- pares_pdf(RT, ST)
  pp <- if (conjunto == "desarrollo") pp[pp$set == "development", ] else
    pp[pp$set != "development" & !pp$review_id %in% muestra_viab, ]
  clave_par <- paste(pp$review_id, pp$ver_a, pp$ver_b, sep = "|")
  pp <- pp[!clave_par %in% pares_existentes, ]
  ruta_pdf <- function(r, v) file.path(dir_pdf, sprintf("%s%s.pdf", r, ifelse(v > 1L, paste0(".pub", v), "")))
  pa <- ruta_pdf(pp$review_id, pp$ver_a)
  pb <- ruta_pdf(pp$review_id, pp$ver_b)
  ok_pdf <- file.exists(pa) & file.size(pa) > 0 & file.exists(pb) & file.size(pb) > 0
  pp <- pp[ok_pdf, ]
  if (!nrow(pp)) {
    return(list(
      casos = data.frame(case_id = character(), review_id = character(), set = character(),
                         later_analysis = character(), type = character(), k_prev = integer(),
                         k_new = integer(), n_new = character(), retained = numeric(),
                         origen = character(), ver_a = integer(), ver_b = integer(),
                         pair = character(), stringsAsFactors = FALSE),
      filas = data.frame(clave = character(), version = integer(), study = character(),
                         e1 = integer(), n1 = integer(), e2 = integer(), n2 = integer(),
                         stringsAsFactors = FALSE)
    ))
  }

  an_cache <- new.env(parent = emptyenv())
  lee_an <- function(r, v) {
    k <- paste(r, v)
    if (is.null(an_cache[[k]])) {
      a <- analisis_pdf(ruta_pdf(r, v))
      tv <- a$totales[!is.na(a$totales$verificado) & a$totales$verificado &
                        a$totales$medida %in% c("RR", "OR"), , drop = FALSE]
      es <- a$estudios[a$estudios$analisis %in% tv$analisis, , drop = FALSE]
      an_cache[[k]] <- list(totales = tv, estudios = es)
    }
    an_cache[[k]]
  }

  casos_l <- list()
  filas_l <- list()
  for (i in seq_len(nrow(pp))) {
    r <- pp$review_id[i]; va <- pp$ver_a[i]; vb <- pp$ver_b[i]; st <- pp$set[i]
    if (!is.null(tiene_sof) && (!tiene_sof(r, va) || !tiene_sof(r, vb))) next
    A <- lee_an(r, va); B <- lee_an(r, vb)
    if (!nrow(A$totales) || !nrow(B$totales)) next
    es_a <- split(A$estudios, A$estudios$analisis)
    es_b <- split(B$estudios, B$estudios$analisis)
    med_a <- stats::setNames(A$totales$medida, A$totales$analisis)
    med_b <- stats::setNames(B$totales$medida, B$totales$analisis)

    cand <- list()
    for (ida in names(es_a)) {
      xa <- es_a[[ida]]
      xa <- xa[!duplicated(norm_estudio(xa$study)), , drop = FALSE]
      if (nrow(xa) < 3L) next
      na_k <- norm_estudio(xa$study)
      na_k <- na_k[nzchar(na_k)]
      if (length(na_k) < 3L) next
      mejor <- NULL
      for (idb in names(es_b)) {
        if (!identical(unname(med_a[ida]), unname(med_b[idb]))) next
        xb <- es_b[[idb]]
        xb <- xb[!duplicated(norm_estudio(xb$study)), , drop = FALSE]
        nb_k <- norm_estudio(xb$study)
        ret_n <- sum(na_k %in% nb_k)
        ret_s <- ret_n / length(na_k)
        nuevos <- !(nb_k %in% na_k) & nzchar(nb_k)
        k_new <- sum(nuevos)
        if (ret_s < 0.80 || k_new < 1L) next
        mismo_id <- as.integer(ida == idb)
        sc <- c(ret_s, ret_n, mismo_id)
        if (is.null(mejor) || sc[1] > mejor$sc[1] ||
            (sc[1] == mejor$sc[1] && sc[2] > mejor$sc[2]) ||
            (sc[1] == mejor$sc[1] && sc[2] == mejor$sc[2] && sc[3] > mejor$sc[3])) {
          mejor <- list(ida = ida, idb = idb, sc = sc, tie = FALSE,
                        xa = xa, xb = xb, k_prev = nrow(xa), k_new = k_new,
                        n_new = xb$n1[nuevos] + xb$n2[nuevos], ret_s = ret_s)
        } else if (all(sc == mejor$sc)) {
          mejor$tie <- TRUE
        }
      }
      if (!is.null(mejor) && !mejor$tie && all(is.finite(mejor$n_new) & mejor$n_new > 0)) {
        cand[[length(cand) + 1L]] <- mejor
      }
    }
    if (!length(cand)) next
    # Each later analysis used at most once (keep highest retention, drop ties).
    ord <- order(-vapply(cand, function(x) x$sc[1], 0),
                 -vapply(cand, function(x) x$sc[2], 0),
                 -vapply(cand, function(x) x$sc[3], 0))
    cand <- cand[ord]
    usados_b <- character()
    par_id <- sprintf("%s-v%d-v%d", r, va, vb)
    for (m in cand) {
      if (m$idb %in% usados_b) next
      usados_b <- c(usados_b, m$idb)
      cid <- paste("pdf", par_id, m$ida, sep = "|")
      lid <- paste("pdf", par_id, m$idb, sep = "|")
      casos_l[[length(casos_l) + 1L]] <- data.frame(
        case_id = cid, review_id = r, set = st, later_analysis = lid, type = "DICH",
        k_prev = as.integer(m$k_prev), k_new = as.integer(m$k_new),
        n_new = paste(as.integer(m$n_new), collapse = ";"),
        retained = m$ret_s, origen = "pdf", ver_a = as.integer(va), ver_b = as.integer(vb),
        pair = par_id, stringsAsFactors = FALSE
      )
      filas_l[[length(filas_l) + 1L]] <- rbind(
        data.frame(clave = cid, version = as.integer(va), study = m$xa$study,
                   e1 = m$xa$e1, n1 = m$xa$n1, e2 = m$xa$e2, n2 = m$xa$n2, stringsAsFactors = FALSE),
        data.frame(clave = lid, version = as.integer(vb), study = m$xb$study,
                   e1 = m$xb$e1, n1 = m$xb$n1, e2 = m$xb$e2, n2 = m$xb$n2, stringsAsFactors = FALSE)
      )
    }
  }
  list(
    casos = if (length(casos_l)) do.call(rbind, casos_l) else
      data.frame(case_id = character(), review_id = character(), set = character(),
                 later_analysis = character(), type = character(), k_prev = integer(),
                 k_new = integer(), n_new = character(), retained = numeric(),
                 origen = character(), ver_a = integer(), ver_b = integer(),
                 pair = character(), stringsAsFactors = FALSE),
    filas = if (length(filas_l)) do.call(rbind, filas_l) else
      data.frame(clave = character(), version = integer(), study = character(),
                 e1 = integer(), n1 = integer(), e2 = integer(), n2 = integer(),
                 stringsAsFactors = FALSE)
  )
}

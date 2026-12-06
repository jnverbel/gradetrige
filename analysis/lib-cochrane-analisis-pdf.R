# Reader for the "Data and analyses" forest plot tables of a Cochrane review PDF.
#
# For each binary analysis («Analysis c.o») it returns the study rows (events
# and totals of the first and second group columns) and the printed overall
# result (measure, method, pooled estimate and 95% CI, totals of participants
# and events). Continuous, generic inverse variance, time-to-event and risk
# difference analyses are skipped, and so are ratios of non-events («Risk Ratio
# (Non-event)»); tables printed only as images yield nothing.
#
# Method, on the text of `pdftotext -layout` (poppler):
#   - an analysis starts at a line «Analysis c.o. Comparison c[:] ..., Outcome
#     o[:] ...» (older and newer RevMan layouts) and runs until the next one or
#     the next section; table-of-contents entries (no column head) are dropped;
#   - the column head decides the data type: «n/N» (RevMan 5 PDFs, about
#     2009-2019) or «Events Total Events Total» (RevMan Web PDFs, about 2020 on);
#     measure and method come from the head («Risk Ratio» over «M-H, Fixed»);
#   - a study row is a name followed by e1/n1 e2/n2 (older) or e1 n1 e2 n2
#     (newer), then an optional weight in % and the study estimate or «Not
#     estimable»; a newer row must carry one of these so that the year at the
#     end of a study name is not read as a count;
#   - «Subtotal», «Total (95% CI)» and «Total events» lines give the printed
#     totals; numbered lines without counts name subgroups; the confidence
#     level of the pooled CI comes from the «Total (99% CI)» line and is
#     returned (95 when there is no overall line);
#   - running heads, footers, the Cochrane Library banner and forest plot axes
#     match none of the patterns and are ignored, so tables that cross pages
#     are read whole; RevMan Web repeats the last rows of a page under
#     «Analysis c.o. (Continued)», and a row identical to one already read is
#     skipped right after that mark.
#
# Verification: for each analysis with a printed overall estimate, the pooled
# estimate is recomputed with metafor from the parsed rows as RevMan computes
# it (agrupar_metodo): studies with no events in both arms are not estimable
# and left out (all events in both arms is estimable with the correction);
# a study with a zero cell gets 0.5 in every cell, also inside the
# Mantel-Haenszel estimate (metafor's rma.mh corrects only the study estimates); M-H random effects take the DerSimonian-Laird tau² from
# the heterogeneity statistic around the M-H estimate; IV uses rma EE or DL,
# Peto uses rma.peto. `verificado` is TRUE when estimate and both CI limits
# agree within TOL (0.011, ratio scale, at the printed CI level) and the summed
# totals of participants (and of events, when printed) equal the printed
# totals. NOTE: agrupados() in lib-cochrane.R uses metafor's defaults, which
# differ from RevMan when a study has a zero cell.
#
# Known limits: study names that wrap over two lines keep only the part on
# the line with the counts; tables printed as images are not read; analyses
# with only subtotals have no overall estimate and are not verified.

suppressPackageStartupMessages(library(metafor))
if (!exists("TOL")) TOL <- 0.011

RX_NUM <- "(\\d+(?:\\.\\d+)?)"
RX_EST <- paste0(RX_NUM, "\\s*\\[\\s*", RX_NUM, "\\s*,\\s*", RX_NUM, "\\s*\\]")
RX_CABECERA <- "^\\s*Analysis\\s+(\\d+)\\.(\\d+)\\.?\\s+Comparison\\s+\\d+"
RX_FIN <- paste0("^\\s*(Comparison \\d+\\.\\s|ADDITIONAL TABLES|APPENDICES|WHAT'S NEW|HISTORY|",
                 "CONTRIBUTIONS OF AUTHORS|DECLARATIONS OF INTEREST|SOURCES OF SUPPORT|FEEDBACK|",
                 "DIFFERENCES BETWEEN PROTOCOL|INDEX TERMS|Additional tables|Appendices|What's new|History)")

texto_layout <- function(pdf) {
  tmp <- tempfile(fileext = ".txt"); on.exit(unlink(tmp))
  st <- suppressWarnings(system2("pdftotext", c("-layout", "-enc", "UTF-8", shQuote(pdf), shQuote(tmp)),
                                 stdout = FALSE, stderr = FALSE))
  if (!identical(st, 0L) || !file.exists(tmp)) return(character())
  x <- readLines(tmp, warn = FALSE, encoding = "UTF-8")
  x <- gsub("\f", "", x, fixed = TRUE)
  x <- gsub("−|–", "-", x)          # minus and en dash
  gsub(" ", " ", x, fixed = TRUE)
}

vacio_estudios <- function() data.frame(analisis = character(), comparacion = character(), desenlace = character(),
                                        subgrupo = character(), study = character(), e1 = integer(), n1 = integer(),
                                        e2 = integer(), n2 = integer(), stringsAsFactors = FALSE)
vacio_totales <- function() data.frame(analisis = character(), medida = character(), metodo = character(),
                                       nivel_ic = numeric(), est = numeric(), lo = numeric(), hi = numeric(), n1 = integer(), n2 = integer(),
                                       e1 = integer(), e2 = integer(), verificado = logical(), stringsAsFactors = FALSE)

# Measure and method from the text of the column head.
medida_de <- function(h) {
  if (grepl("Non-event", h, fixed = TRUE)) return(NA_character_)   # ratio of non-events: not comparable
  if (grepl("Peto Odds Ratio", h, fixed = TRUE)) return("PETO_OR")
  if (grepl("Odds Ratio", h, fixed = TRUE)) return("OR")
  if (grepl("Risk Ratio", h, fixed = TRUE)) return("RR")
  if (grepl("Risk Difference", h, fixed = TRUE)) return("RD")
  NA_character_
}
metodo_de <- function(h) {
  h <- gsub("\\s+", "", h)
  if (grepl("Peto,Fixed", h, fixed = TRUE)) return("Peto")
  m <- regmatches(h, regexpr("(M-H|IV),(Fixed|Random)", h))
  if (!length(m)) return(NA_character_)
  paste0(ifelse(startsWith(m, "M-H"), "MH", "IV"), "_", tolower(sub(".*,", "", m)))
}

# One analysis block: lines from its header to the next header.
leer_bloque <- function(b) {
  cab <- regmatches(b[1], regexec(RX_CABECERA, b[1]))[[1]]
  id <- paste0(cab[2], ".", cab[3])
  ic <- grep("Study or [Ss]ubgroup", b)
  if (!length(ic)) return(NULL)
  ic <- ic[1]
  # Title: header lines up to the first blank line.
  fin_t <- which(!nzchar(trimws(b)))[1]
  if (is.na(fin_t) || fin_t > ic) fin_t <- ic
  titulo <- gsub("\\s+", " ", trimws(paste(b[seq_len(fin_t - 1L)], collapse = " ")))
  titulo <- sub("\\.$", "", sub("^Analysis\\s+\\d+\\.\\d+\\.?\\s+", "", titulo))
  pm <- regexpr(",\\s*Outcome\\s+\\d+:?\\s*", titulo)
  comp <- if (pm > 0) substr(titulo, 1, pm - 1) else titulo
  des <- if (pm > 0) substring(titulo, pm + attr(pm, "match.length")) else NA_character_
  comp <- sub("^Comparison\\s+\\d+:?\\s*", "", comp)
  # Column head: the line with «Study or subgroup», the group labels above it
  # and the lines below it up to the first subgroup, study or total line (the
  # method may be split over three lines: «M-», «H,Random,95%», «CI»).
  j <- ic
  while (j < min(length(b), ic + 8L) && !grepl("^\\s*(\\d|Total|Subtotal)|\\d+\\s*/\\s*\\d+", b[j + 1L])) j <- j + 1L
  h <- paste(b[max(1L, ic - 3L):j], collapse = " ")
  viejo <- grepl("n/N", h, fixed = TRUE)
  nuevo <- !viejo && grepl("Events\\s+Total\\s+Events\\s+Total", h)
  if (!viejo && !nuevo) return(NULL)
  medida <- medida_de(h); metodo <- metodo_de(h)
  nivel <- 95
  if (is.na(medida) || medida == "RD") return(NULL)

  rx_fila <- if (viejo) {
    # Greedy name: the last two n/N pairs are the counts («Name 2001/2003 12/40 10/41», an invented example).
    paste0("^\\s*(.*)\\s+(\\d+)\\s*/\\s*(\\d+)\\s+(\\d+)\\s*/\\s*(\\d+)(?:\\s|$)(.*)$")
  } else {
    paste0("^\\s*(.+?)\\s+(\\d+)\\s+(\\d+)\\s+(\\d+)\\s+(\\d+)\\s+((?:", RX_NUM, "\\s*%\\s+)?(?:Not estimable|",
           RX_EST, ").*)$")
  }
  filas <- list(); sub_g <- NA_character_; tot <- NULL; tev <- NULL; en_total <- FALSE
  claves <- character(); repetidas <- FALSE
  for (i in seq.int(ic + 1L, length(b))) {
    s <- b[i]
    t <- trimws(s)
    if (!nzchar(t)) next
    # RevMan Web repeats the last rows of the previous page under «Analysis c.o. (Continued)».
    if (grepl("^Analysis\\s+\\d+\\.\\d+\\.?\\s+\\(Continued\\)", t)) { repetidas <- TRUE; next }
    if (grepl("^Total \\((95|99)% CI\\)", t)) {
      en_total <- TRUE
      # The level of the pooled CI is the one in this line; the column head gives
      # the level of the study CIs, which RevMan lets differ.
      nivel <- as.numeric(sub("^Total \\((\\d+)% CI\\).*$", "\\1", t))
      m <- regmatches(t, regexec(paste0("^Total \\(\\d+% CI\\)\\s+(\\d+)\\s+(\\d+)(.*)$"), t))[[1]]
      tot <- list(n1 = NA_integer_, n2 = NA_integer_, est = NA_real_, lo = NA_real_, hi = NA_real_)
      if (length(m)) {
        tot$n1 <- as.integer(m[2]); tot$n2 <- as.integer(m[3])
        e <- regmatches(m[4], regexec(RX_EST, m[4]))[[1]]
        if (length(e)) { tot$est <- as.numeric(e[2]); tot$lo <- as.numeric(e[3]); tot$hi <- as.numeric(e[4]) }
      }
      next
    }
    if (grepl("^Total events:?", t)) {
      if (en_total && is.null(tev)) {
        r <- sub("^Total events:?\\s*", "", t)
        m <- if (viejo) regmatches(r, regexec("^(\\d+)\\s*\\(.*?\\),\\s*(\\d+)\\s*\\(", r))[[1]]
             else regmatches(r, regexec("^(\\d+)\\s+(\\d+)\\b", r))[[1]]
        if (length(m)) tev <- c(as.integer(m[2]), as.integer(m[3]))
      }
      next
    }
    if (grepl("^(Subtotal|Heterogeneity|Test for|Footnotes|Risk of bias|Favours)", t)) next
    m <- regmatches(s, regexec(rx_fila, s, perl = TRUE))[[1]]
    if (length(m)) {
      nm <- trimws(m[2])
      if (!nzchar(nm) || grepl("^(Total|Subtotal)", nm)) next
      cl <- paste(sub_g, nm, m[3], m[4], m[5], m[6], sep = "|")
      if (repetidas && cl %in% claves) next
      repetidas <- FALSE; claves <- c(claves, cl)
      filas[[length(filas) + 1L]] <- data.frame(
        subgrupo = sub_g, study = nm, e1 = as.integer(m[3]), n1 = as.integer(m[4]),
        e2 = as.integer(m[5]), n2 = as.integer(m[6]), stringsAsFactors = FALSE)
      next
    }
    # Subgroup heading: a number (1 or 1.1.1) then text, no counts.
    g <- regmatches(t, regexec("^(\\d+(?:\\.\\d+)*)\\s+([A-Za-z(].*)$", t))[[1]]
    if (length(g) && !grepl("\\d+\\s*/\\s*\\d+", t)) sub_g <- trimws(gsub("\\s{2,}.*$", "", g[3]))
  }
  est <- if (length(filas)) do.call(rbind, filas) else NULL
  if (is.null(est)) return(NULL)
  est <- cbind(data.frame(analisis = id, comparacion = comp, desenlace = des, stringsAsFactors = FALSE), est)
  tt <- data.frame(analisis = id, medida = medida, metodo = metodo, nivel_ic = nivel,
                   est = if (is.null(tot)) NA_real_ else tot$est, lo = if (is.null(tot)) NA_real_ else tot$lo,
                   hi = if (is.null(tot)) NA_real_ else tot$hi,
                   n1 = if (is.null(tot)) NA_integer_ else tot$n1, n2 = if (is.null(tot)) NA_integer_ else tot$n2,
                   e1 = if (is.null(tev)) NA_integer_ else tev[1], e2 = if (is.null(tev)) NA_integer_ else tev[2],
                   verificado = NA, stringsAsFactors = FALSE)
  tt$verificado <- verificar(est, tt)
  list(estudios = est, totales = tt)
}

# Pooled estimate (ratio scale) as RevMan 5 / RevMan Web compute it; NULL if
# it fails. Studies with no events in both arms are not estimable and left out. A study with a zero cell gets 0.5 added to each cell,
# and RevMan uses the corrected counts in the Mantel-Haenszel estimate too
# (metafor's rma.mh corrects only the study-level estimates). The DerSimonian-
# Laird tau² of the M-H random-effects model comes from the heterogeneity
# statistic around the M-H estimate, with inverse-variance weights.
agrupar_metodo <- function(x, medida, metodo, nivel = 95) {
  x <- x[x$n1 > 0 & x$n2 > 0 & !(x$e1 == 0 & x$e2 == 0), , drop = FALSE]
  if (!nrow(x) || is.na(metodo)) return(NULL)
  m <- if (medida == "RR") "RR" else "OR"
  if (metodo == "Peto") {
    f <- tryCatch(suppressWarnings(rma.peto(ai = e1, n1i = n1, ci = e2, n2i = n2, data = x, level = nivel)), error = function(e) NULL)
    return(if (is.null(f)) NULL else exp(c(f$b[1], f$ci.lb, f$ci.ub)))
  }
  z <- x$e1 == 0 | x$e2 == 0 | x$e1 == x$n1 | x$e2 == x$n2
  x$e1 <- x$e1 + 0.5 * z; x$e2 <- x$e2 + 0.5 * z; x$n1 <- x$n1 + z; x$n2 <- x$n2 + z
  tryCatch(suppressWarnings({
    es <- escalc(m, ai = e1, n1i = n1, ci = e2, n2i = n2, data = x, add = 0, to = "none")
    w <- 1 / es$vi
    if (metodo == "MH_fixed" || metodo == "MH_random") {
      mh <- rma.mh(ai = e1, n1i = n1, ci = e2, n2i = n2, data = x, measure = m, add = 0, to = "none", level = nivel)
      if (metodo == "MH_fixed") return(exp(c(mh$b[1], mh$ci.lb, mh$ci.ub)))
      ref <- mh$b[1]
    } else ref <- sum(w * es$yi) / sum(w)
    if (metodo == "IV_fixed") {
      f <- rma(yi, vi, data = es, method = "EE", level = nivel)
    } else {
      t2 <- if (nrow(es) > 1L) max(0, (sum(w * (es$yi - ref)^2) - (nrow(es) - 1L)) / (sum(w) - sum(w^2) / sum(w))) else 0
      f <- rma(yi, vi, data = es, tau2 = t2, method = "DL", level = nivel)
    }
    exp(c(f$b[1], f$ci.lb, f$ci.ub))
  }), error = function(e) NULL)
}

verificar <- function(est, tt) {
  if (is.na(tt$est)) return(NA)
  z <- agrupar_metodo(est, tt$medida, tt$metodo, tt$nivel_ic)
  if (is.null(z) || !all(abs(z - c(tt$est, tt$lo, tt$hi)) <= TOL)) return(FALSE)
  if (!is.na(tt$n1) && (sum(est$n1) != tt$n1 || sum(est$n2) != tt$n2)) return(FALSE)
  if (!is.na(tt$e1) && (sum(est$e1) != tt$e1 || sum(est$e2) != tt$e2)) return(FALSE)
  TRUE
}

# Split the document into analysis blocks.
bloques_analisis <- function(x) {
  ini <- grep(RX_CABECERA, x)
  ini <- ini[!grepl("\\. \\. \\.|\\.{4}", x[ini])]
  if (!length(ini)) return(list())
  fin_sec <- grep(RX_FIN, x)
  lapply(seq_along(ini), function(k) {
    a <- ini[k]
    b <- if (k < length(ini)) ini[k + 1L] - 1L else length(x)
    f <- fin_sec[fin_sec > a & fin_sec <= b]
    if (length(f)) b <- f[1] - 1L
    x[a:b]
  })
}

analisis_pdf <- function(pdf) {
  vacio <- list(estudios = vacio_estudios(), totales = vacio_totales())
  tryCatch({
    x <- texto_layout(pdf)
    if (!length(x)) return(vacio)
    r <- lapply(bloques_analisis(x), function(b) tryCatch(leer_bloque(b), error = function(e) NULL))
    r <- Filter(Negate(is.null), r)
    if (!length(r)) return(vacio)
    tt <- do.call(rbind, lapply(r, `[[`, "totales"))
    # An analysis read twice (a stray header repeat): keep the first reading.
    dup <- duplicated(tt$analisis)
    r <- r[!dup]
    list(estudios = `rownames<-`(do.call(rbind, lapply(r, `[[`, "estudios")), NULL),
         totales = `rownames<-`(tt[!dup, ], NULL))
  }, error = function(e) vacio)
}

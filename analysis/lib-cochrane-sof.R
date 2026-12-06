# Reader for the summary of findings tables of a Cochrane review PDF.
#
# For each binary relative effect in a table (RR or OR with its 95% CI) it
# returns the certainty the review team stated for that row and the number of
# levels their footnotes give for each GRADE domain. Rows without a relative
# effect (continuous outcomes, narrative rows) are skipped.
#
# Method, on word positions from `pdftotext -bbox` (poppler):
#   - rotated running heads in the page margins are dropped and words split at
#     kerned glyphs («M ODERATE») are rejoined;
#   - tables are delimited by their titles («Summary of findings 1.», «... for
#     the main comparison», or upper-case and letter-spaced headings of older
#     reviews) followed by a table head, and by each «Patient or population:»
#     line; they run until the next start or the first page without certainty
#     marks (a page holding only spilled footnotes still counts);
#   - an effect anchor is the word RR or OR followed by a number; its CI is read
#     from the words of the same column in the next lines;
#   - the certainty of the row is the nearest certainty mark to the right of
#     the anchor (symbols such as ⊕⊕⊝⊝, or the words high, moderate, low, very
#     low), or to its left when the table puts certainty first; each mark used once;
#   - footnote markers are the words chained right after the level word or the
#     symbols (or a suffix glued to it, as in LOWa,b), also on the next line of
#     the cell; footnotes are the lines of the same table that start with a marker.
# Certainty levels are returned but never printed by the scripts that build
# the eligible set.

DOMINIOS <- c(
  imprecision   = "(?i)imprecis|(wide|large|broad) (95% )?(confidence|ci\\b)|confidence intervals? (is |are |was |were )?(very )?wide|sparse|(small|low|limited) (sample|number)|few\\b[^.;]{0,20}\\b(events|participants|patients)|optimal information|cross(es|ed|ing)? (the )?(line|null|no effect|threshold)|includes? (both )?(appreciable|no effect|benefit and harm)",
  inconsistencia = "(?i)inconsisten|heterogene|differing (estimates|results|effects)|\\bi2\\b|\\bi²|\\bi\\^2",
  riesgo_sesgo  = "(?i)risk of bias|(?<!publication )(?<!reporting )(?<!small-study )\\bbias(ed)?\\b|blinding|blinded|open[- ]label|allocation|attrition|randomi[sz]ation|random sequence|sequence generation|concealment|incomplete (outcome )?data|(lost|loss) to follow|unclear risk|selective (outcome )?reporting|outcome reporting|limitations? in (study )?design|(study|design|methodological) limitations|for study design|limitations of (the )?(included )?stud",
  indirecto     = "(?i)indirect",
  publicacion   = "(?i)publication bias|funnel|small[- ]study effect|(?<!selective )(?<!outcome )reporting bias"
)
RX_NEGACION <- "(?i)\\bnot (been )?downgraded|\\bno (further )?downgrad|unable to (determine|assess|judge|evaluate)|cannot be (assessed|determined|judged)|could not be (assessed|determined|judged)|not (applicable|assessable|serious)|\\bno (serious|important|significant|substantial) (risk|inconsisten|heterogen|indirect|imprecis|publication|concern)|did not downgrade|unlikely to (have )?(changed|affected|influenced|biased)"
RX_NIVEL_PAL <- "^(?i)(high|moderate|moder-|low|very)"

leer_palabras <- function(pdf) {
  tmp <- tempfile(fileext = ".html"); on.exit(unlink(tmp))
  st <- suppressWarnings(system2("pdftotext", c("-bbox", shQuote(pdf), shQuote(tmp)), stdout = FALSE, stderr = FALSE))
  if (!identical(st, 0L) || !file.exists(tmp)) return(NULL)
  x <- readLines(tmp, warn = FALSE, encoding = "UTF-8")
  es_pag <- grepl("<page ", x, fixed = TRUE)
  pag <- cumsum(es_pag)
  ancho <- as.numeric(sub('^.*width="([0-9.]+)".*$', "\\1", x[es_pag]))
  w <- grepl("<word ", x, fixed = TRUE)
  rx <- '^.*xMin="([^"]+)" yMin="([^"]+)" xMax="([^"]+)" yMax="([^"]+)">(.*)</word>.*$'
  s <- x[w]; ok <- grepl(rx, s, perl = TRUE); s <- s[ok]
  campo <- function(i) sub(rx, paste0("\\", i), s, perl = TRUE)
  des <- function(s) { s <- gsub("&lt;", "<", s, fixed = TRUE); s <- gsub("&gt;", ">", s, fixed = TRUE)
    s <- gsub("&quot;", "\"", s, fixed = TRUE); s <- gsub("&#39;", "'", s, fixed = TRUE)
    s <- gsub("&apos;", "'", s, fixed = TRUE); s <- gsub("&amp;", "&", s, fixed = TRUE)
    chartr("⁰¹²³⁴⁵⁶⁷⁸⁹", "0123456789", s) }   # superscript digits used as footnote markers
  w <- data.frame(pag = pag[w][ok], x0 = as.numeric(campo(1)), y0 = as.numeric(campo(2)),
                  x1 = as.numeric(campo(3)), y1 = as.numeric(campo(4)), t = des(campo(5)), stringsAsFactors = FALSE)
  w <- w[!grepl("^x{20,}$", w$t), ]   # hidden filler lines of «x» in some PDFs
  # Rotated running heads in the margins of landscape pages: words taller than
  # wide. They would otherwise be read into the lines of the table. Short words
  # in the same margin strip (page numbers, «of», «&») go too.
  rot <- nchar(w$t) >= 4L & (w$y1 - w$y0) > 1.5 * (w$x1 - w$x0)
  if (any(rot)) {
    fuera <- rot
    for (p in unique(w$pag[rot])) {
      # Only strips in the outer fifth of the page: a rotated word elsewhere
      # (a vertical label) must not wipe out the text beside it.
      en <- w$pag == p
      izq <- en & rot & w$x1 < 0.2 * ancho[p]; der <- en & rot & w$x0 > 0.8 * ancho[p]
      if (any(izq)) fuera <- fuera | (en & w$x1 <= max(w$x1[izq]) + 1)
      if (any(der)) fuera <- fuera | (en & w$x0 >= min(w$x0[der]) - 1)
    }
    w <- w[!fuera, ]
  }
  unir_kerning(w)
}

# Some older PDFs split words at kerned glyphs («M ODERATE», «im precision»,
# «f or»). Rejoin letters separated by less than a normal space on the same
# baseline and at the same height; superscript markers differ in height and stay apart.
unir_kerning <- function(w) {
  w <- w[order(w$pag, w$y1, w$x0), ]
  n <- nrow(w)
  if (n < 2L) return(w)
  h <- w$y1 - w$y0
  une <- c(FALSE, w$pag[-1] == w$pag[-n] & abs(w$y1[-1] - w$y1[-n]) < 0.3 & abs(h[-1] - h[-n]) < 0.3 &
             w$x0[-1] - w$x1[-n] > -0.2 & w$x0[-1] - w$x1[-n] < 1.2 &
             grepl("[A-Za-z]$", w$t[-n]) & grepl("^[A-Za-z]", w$t[-1]))
  if (!any(une)) return(w)
  g <- cumsum(!une)
  ult <- c(!une[-1], TRUE)                       # last word of each group
  out <- w[!une, ]
  out$x1 <- w$x1[ult]
  multi <- g %in% g[une]
  if (any(multi)) {
    k <- match(unique(g[multi]), g[!une])
    out$t[k] <- vapply(split(w$t[multi], g[multi]), paste, "", collapse = "")
    out$y0[k] <- vapply(split(w$y0[multi], g[multi]), min, 0)
    out$y1[k] <- vapply(split(w$y1[multi], g[multi]), max, 0)
  }
  out
}

# Line index of each word (same grouping as lineas_de).
lineas_de_idx <- function(w) {
  o <- order(w$pag, w$y1, w$x0)
  nueva <- c(TRUE, diff(w$y1[o]) > 2.5 | diff(w$pag[o]) != 0)
  list(orden = o, linea = cumsum(nueva))
}
# Lines: words of a page grouped by baseline (within 2.5 points), left to right.
lineas_de <- function(w) {
  w <- w[order(w$pag, w$y1, w$x0), ]
  nueva <- c(TRUE, diff(w$y1) > 2.5 | diff(w$pag) != 0)
  w$linea <- cumsum(nueva)
  w <- w[order(w$linea, w$x0), ]
  txt <- tapply(w$t, w$linea, paste, collapse = " ")
  data.frame(linea = as.integer(names(txt)), pag = tapply(w$pag, w$linea, `[`, 1),
             y = tapply(w$y1, w$linea, max), x = tapply(w$x0, w$linea, min), t = as.character(txt),
             stringsAsFactors = FALSE)
}

nivel_de_palabras <- function(s) {
  s <- tolower(s)
  if (grepl("^very", s)) return(1L)
  if (grepl("^high", s)) return(4L)
  if (grepl("^moder", s)) return(3L)
  if (grepl("^low", s)) return(2L)
  NA_integer_
}
nivel_de_simbolos <- function(s) {
  if (!grepl("^[⊕⊝○◯Ο⨁]+$", s) || nchar(s) != 4L) return(NA_integer_)
  lengths(regmatches(s, gregexpr("[⊕⨁]", s)))
}

nombra_dominio <- function(x) any(vapply(DOMINIOS, grepl, logical(1), x = x, perl = TRUE))

# Levels per domain from one footnote text: domains it names, with the levels it
# states when the text names one domain; NA levels when it names several and
# does not say how they split.
niveles_nota <- function(txt) {
  if (grepl("(?i)upgrad", txt, perl = TRUE) && !grepl("(?i)downgrad", txt, perl = TRUE)) return(NULL)
  # Clauses that name a domain only to say it was not a concern («single trial,
  # thus unable to determine inconsistency», «not downgraded for indirectness»).
  cl <- strsplit(txt, "(?<=[.;])\\s+|,\\s+(?=(but|and|although|however)\\b)", perl = TRUE)[[1]]
  cl <- cl[!grepl(RX_NEGACION, cl, perl = TRUE)]
  if (!length(cl)) return(NULL)
  # The domain is named before its explanation («study limitations: high risk of
  # reporting bias», «imprecision (as only 7 events)»): when the head of a clause
  # names a domain, the explanation is not read for more domains.
  cl <- vapply(cl, function(c0) {
    c1 <- gsub("\\([^)]*\\)", "", c0)
    c2 <- sub("(:|\\s+(owing to|because|since|given that)\\s|(?<!well)\\s+as(?! well)\\s).*$", "", c1, perl = TRUE)
    if (nombra_dominio(c2)) c2 else if (nombra_dominio(c1)) c1 else c0
  }, "", USE.NAMES = FALSE)
  txt <- paste(cl, collapse = " ")
  dom <- names(DOMINIOS)[vapply(DOMINIOS, grepl, logical(1), x = txt, perl = TRUE)]
  if (!length(dom)) return(NULL)
  num <- function(s) c(one = 1L, two = 2L, three = 3L, "1" = 1L, "2" = 2L, "3" = 3L, once = 1L, twice = 2L)[tolower(s)]
  out <- stats::setNames(rep(NA_integer_, length(dom)), dom)
  if (length(dom) == 1L) {
    m <- regmatches(txt, regexpr("(?i)\\b(one|two|three|1|2|3|once|twice)\\b(?=\\s*(level|step|point|grade|time|\\)|$))|(?i)\\b(once|twice)\\b|(?<![\\w.])[−–-]\\s?[123]\\b(?![.\\d])", txt, perl = TRUE))
    out[] <- if (length(m)) num(gsub("[−–-]\\s?", "", m)) else 1L
  } else {
    # «one level for X and two for Y»: a number tied to the domain by «level(s)»
    # and a connector («for», «due to») with at most a qualifier in between.
    pos <- stats::setNames(rep(NA_integer_, length(dom)), dom)
    for (d in dom) {
      r <- regmatches(txt, re <- regexpr(paste0("(?i)(?<![\\w.])[−–-]?\\s?(one|two|three|1|2|3)\\b\\)?\\s*(levels?|points?|steps?)?\\s*",
                                          "(for|due to|because of|owing to|on|by)?\\s*(the\\s+)?((very\\s+)?serious(ly)?\\s+|high\\s+|some\\s+|unclear\\s+|possible\\s+)?(",
                                          DOMINIOS[[d]], ")"), txt, perl = TRUE))
      if (length(r)) { out[d] <- num(sub("(?i)^\\W*(one|two|three|1|2|3).*$", "\\1", r, perl = TRUE)); pos[d] <- re }
    }
    # A stated total («downgraded three levels») settles the domains left over
    # when they can only take one level each, or when one domain is left. The
    # total's own number («three levels because of imprecision, indirectness and
    # bias») belongs to the first domain only if other domains have numbers too.
    tre <- regexpr("(?i)downgraded\\s*(by\\s*)?(one|two|three|1|2|3)\\s*levels?", txt, perl = TRUE)
    tot <- regmatches(txt, tre)
    if (length(tot)) {
      lider <- which(pos >= tre & pos < tre + attr(tre, "match.length"))
      if (length(lider) && sum(!is.na(out)) == 1L) out[lider] <- NA
    }
    resto <- is.na(out)
    if (length(tot) && any(resto)) {
      queda <- num(sub("(?i)^.*?(one|two|three|1|2|3)\\s*levels?$", "\\1", tot, perl = TRUE)) - sum(out, na.rm = TRUE)
      if (queda == sum(resto)) out[resto] <- 1L else if (sum(resto) == 1L && queda > 0L) out[resto] <- queda
    }
  }
  out
}

RX_MARCA <- "^([a-z]{1,2}|\\d{1,3}|[*†‡§¶]{1,3})$"   # «123»: digits set without commas, split later
# Short English words that can follow a level word and look like letter markers.
PALABRAS_CORTAS <- c("of", "to", "in", "on", "at", "by", "as", "an", "or", "up", "is", "be", "no", "if", "it", "we", "do", "so")

# Footnote markers of a certainty cell. The cell is the reference mark plus the
# lines below it in the same column while the cell is still open: after symbols,
# after «VERY», after a hyphenated level («MODER-» / «ATE a»), or after a marker
# ending in a comma. On each line markers are the suffix glued to a level word
# (LOWa,b) and the words chained to its right with gaps under 12 points that
# overlap it vertically (same line or superscript); level words met on the way
# («LOW» after «VERY», «certainty») are passed over.
# TRUE when the words of a page hold a footnote that states a downgrade (a
# line starting with a marker, or a marker line just above it, whose sentence
# soon names a downgrade or a GRADE domain).
notas_sueltas <- function(wp) {
  if (!nrow(wp)) return(FALSE)
  t <- lineas_de(wp)$t
  suelta <- grepl(RX_MARCA, c("", t[-length(t)]))
  t <- ifelse(suelta, paste(c("", t[-length(t)]), t), t)
  any(grepl("^([a-z]{1,2}|\\d{1,2}|[*†‡§¶]{1,3})\\.? ?(?=[A-Z(]).{0,60}(?i:down-?grad|upgrad|bias|imprecis|inconsist|heterog|indirect|confidence interval)", t, perl = TRUE))
}

RX_PREF_NIVEL <- "^(?i)(very|high|moderate|moder-?|ate|low)"
marcas_de <- function(w, ref) {
  pg <- w[w$pag == ref$pag, ]
  toks <- character(0)
  piezas <- function(t) { p <- strsplit(t, "[,;]+")[[1]]; p[nzchar(p)] }
  # Markers to the right of one word; TRUE when the cell is still open.
  sigue <- function(cel) {
    abierta <- grepl("^[⊕⊝○◯⨁]+$|-$|^(?i)very$", cel$t, perl = TRUE)
    t0 <- sub(RX_PREF_NIVEL, "", cel$t, perl = TRUE)
    if (nzchar(t0) && !grepl("^[⊕⊝○◯⨁]+$|^-$", t0)) {
      p <- piezas(t0)
      if (!length(p) || !all(grepl(RX_MARCA, p))) return(FALSE)
      toks <<- c(toks, p); abierta <- grepl(",$", t0)
    }
    xend <- cel$x1
    fila <- pg[pg$y1 >= cel$y0 - 1 & pg$y0 <= cel$y1 + 1 & pg$x0 > cel$x1 - 0.5, ]
    fila <- fila[order(fila$x0), ]
    for (j in seq_len(nrow(fila))) {
      if (fila$x0[j] - xend > 12) break
      t <- fila$t[j]
      if (grepl("^(?i)(very|high|moderate|low|certainty|quality|-)$", t, perl = TRUE) || grepl("^[⊕⊝○◯⨁]+$", t)) {
        xend <- fila$x1[j]; abierta <- grepl("^(?i)very$|^[⊕⊝]", t, perl = TRUE); next
      }
      t <- sub("^(?i)(very|high|moderate|low)", "", t, perl = TRUE)
      p <- piezas(t)
      if (!length(p) || !all(grepl(RX_MARCA, p)) || t %in% PALABRAS_CORTAS) break
      toks <<- c(toks, p); xend <- fila$x1[j]; abierta <- grepl(",$", t)
    }
    abierta
  }
  cel <- ref
  for (paso in 1:3) {
    if (!sigue(cel)) break
    abajo <- pg[pg$y0 > cel$y0 + 3 & pg$y0 <= cel$y1 + 6 & abs(pg$x0 - ref$x0) < 15, ]
    if (!nrow(abajo)) break
    cel <- abajo[which.min(abajo$y0), ]
    if (!grepl(RX_PREF_NIVEL, cel$t, perl = TRUE) && !grepl(RX_MARCA, sub(",$", "", cel$t))) break
  }
  unique(toks)
}

TITULO <-"(?i)^\\s*summary of findings\\b(?! for the main comparison \\[explanation\\])"

frases_sof <- function(pdf) {
  w <- leer_palabras(pdf)
  if (is.null(w) || !nrow(w)) return(NULL)
  w <- w[order(w$pag, w$y1, w$x0), ]
  # Titles: «Summary of findings» followed by a numbered or «for the main
  # comparison» title on the same line; mentions in the text are not followed by «1.».
  n <- nrow(w); sig <- function(k) c(w$t[-seq_len(k)], rep("", k))
  mismo <- function(k) c(abs(diff(w$y1, lag = k)) <= 2.5 & diff(w$pag, lag = k) == 0, rep(FALSE, k))
  tit <- w$t == "Summary" & sig(1) == "of" & grepl("^findings", sig(2)) & mismo(3) &
    (grepl("^\\d+\\.$", sig(3)) | (sig(3) == "for" & sig(5) == "main"))
  # Older reviews head the tables with an upper-case heading, often letter-spaced
  # («S U M M A R Y  O F  F I N D I N G S», «ADDITIONAL SUMMARY OF FINDINGS»).
  resto_linea <- function(k, max = 45L) {
    j <- k:min(n, k + max); j <- j[w$pag[j] == w$pag[k] & abs(w$y1[j] - w$y1[k]) <= 2.5]
    paste(w$t[j], collapse = "")
  }
  cand <- which(w$t %in% c("SUMMARY", "S", "ADDITIONAL", "A"))
  mayus <- cand[grepl("^(ADDITIONAL)?SUMMARYOFFINDINGS", vapply(cand, resto_linea, ""))]
  tit[mayus] <- TRUE
  # Entries of the table of contents end in leader dots.
  ti <- which(tit)
  tit[ti[grepl("\\.{5,}", vapply(ti, function(k) paste(w$t[k:min(n, k + 12)], collapse = ""), ""))]] <- FALSE
  # A real title is followed, on its page or the next, by the head of a table
  # («Patient or population:», «Population:», or the «Outcomes» column header);
  # cross-references in the text («see Summary of findings 1.») are not.
  cabeza <- which((w$t == "Patient" & sig(1) == "or" & grepl("^population", sig(2))) | w$t %in% c("Population:", "People:") |
                  (w$t == "Outcomes" & mismo(1) & grepl("^(Anticipated|Illustrative|Relative|№|No\\.?|Number|Assumed|Absolute|Comparative|Effect|Risk|Impact)$", sig(1))))
  ti <- which(tit)
  tit[ti[!vapply(ti, function(k) any((w$pag[cabeza] == w$pag[k] & w$y0[cabeza] > w$y0[k]) | w$pag[cabeza] == w$pag[k] + 1), TRUE)]] <- FALSE
  if (!any(tit)) return(NULL)
  # Table of each word: number of table starts at or above it in reading order.
  asignar <- function(tp, ty) {
    v <- findInterval(w$pag * 1e4 + w$y0, sort(tp * 1e4 + ty))
    v[v == 0L] <- NA; v
  }
  w$tabla <- asignar(w$pag[tit], w$y0[tit] - 1)
  # Tables under one heading (older layouts) carry no title of their own: each
  # «Patient or population:» / «Population:» / «People:» line inside a table starts a new one,
  # so that footnote markers, numbered per table, are not mixed.
  pob <- which(!is.na(w$tabla) & ((w$t == "Patient" & sig(1) == "or" & grepl("^population", sig(2)) & mismo(2)) |
                                   (w$t %in% c("Population:", "People:") & !(c("", w$t[-n]) %in% c("or", "Patient")))))
  if (length(pob)) w$tabla <- asignar(c(w$pag[tit], w$pag[pob]), c(w$y0[tit] - 1, w$y0[pob] - 1))
  # A table ends at the first page, after its title page, without certainty marks,
  # or at a section heading of the review.
  # Marks are certainty symbols, or at least two capitalised level words (tables
  # without symbols, the GRADE legend); body text has «low» and «high» in lower case.
  marca_pag <- tapply(grepl("[⊕⊝⨁]", w$t), w$pag, any) |
    tapply(grepl("^(High|HIGH|Moderate|MODERATE|Moder-|MODER-|Low|LOW|Very|VERY)\\b", w$t), w$pag, sum) >= 2
  for (k in stats::na.omit(unique(w$tabla))) {
    p0 <- min(w$pag[w$tabla %in% k]); ps <- sort(unique(w$pag[w$tabla %in% k]))
    malas <- ps[ps > p0 & !marca_pag[as.character(ps)]]
    # Footnotes that spill onto a page of their own keep that page in the table.
    if (length(malas) && notas_sueltas(w[w$pag == malas[1], ])) malas <- malas[-1]
    if (length(malas)) w$tabla[w$tabla %in% k & w$pag >= min(malas)] <- NA
  }
  enc <- which(w$t %in% c("BACKGROUND", "REFERENCES", "DISCUSSION", "ADDITIONAL") & !is.na(w$tabla) & !tit)
  for (e in enc) { k <- w$tabla[e]; w$tabla[w$tabla %in% k & (w$pag > w$pag[e] | (w$pag == w$pag[e] & w$y0 >= w$y0[e]))] <- NA }
  w <- w[!is.na(w$tabla), ]
  if (!nrow(w)) return(NULL)
  L <- lineas_de(w)
  wl <- lineas_de_idx(w)
  L$tabla <- tapply(w$tabla[wl$orden], wl$linea, function(v) as.integer(names(which.max(table(v)))))[as.character(L$linea)]

  filas <- list(); usadas <- character(0)
  num_rx <- "^\\(?(\\d+\\.?\\d*)\\)?[,;]?$"
  for (i in which(w$t %in% c("RR", "OR", "(RR", "(OR"))) {
    a <- w[i, ]
    misma <- w[w$pag == a$pag & abs(w$y1 - a$y1) <= 2 & w$x0 > a$x1 & w$x0 < a$x1 + 200, ]
    misma <- misma[order(misma$x0), ]
    if (!nrow(misma) || misma$x0[1] >= a$x1 + 25 || !grepl(num_rx, misma$t[1])) next
    est <- as.numeric(sub(num_rx, "\\1", misma$t[1]))
    # The effect column reaches at least 60 points right of the anchor, or to the
    # end of the words chained to it on its line («RR 0.81 (95% CI 0.58 to»).
    # It stops before the next column, whose first word on the anchor line is
    # the first one not chained to it.
    borde <- a$x1; sig_col <- Inf
    for (j in seq_len(nrow(misma))) { if (misma$x0[j] - borde > 8) { sig_col <- misma$x0[j]; break }; borde <- misma$x1[j] }
    col <- w[w$pag == a$pag & w$y0 >= a$y0 - 1 & w$y0 <= a$y0 + 30 & w$x0 >= a$x0 - 3 &
             w$x0 <= min(max(a$x0 + 60, borde), sig_col - 2), ]
    col <- col[order(col$y1, col$x0), ]
    txt <- paste(col$t, collapse = " ")
    m <- regmatches(txt, regexec("^\\(?(RR|OR)\\s+(\\d+\\.?\\d*)[,;]?\\s*\\(?\\s*(?:9[059]\\s?%\\s*CI:?\\s*)?(\\d+\\.?\\d*)\\s*(?:to|-|–|,)\\s*(\\d+\\.?\\d*)\\)?", txt))[[1]]
    if (length(m) != 5L || as.numeric(m[3]) != est) next
    # Certainty mark: symbols or level word, to the right, nearest in height.
    marcas_zona <- function(en) {
      cand <- w[en, ]
      cand$sim <- vapply(cand$t, nivel_de_simbolos, 0L)
      cand$pal <- vapply(sub("[^A-Za-z].*$", "", cand$t), nivel_de_palabras, 0L)
      cand$pal[!grepl(RX_NIVEL_PAL, cand$t, perl = TRUE)] <- NA
      cand$clave <- paste(cand$pag, round(cand$x0), round(cand$y0))
      cand[(!is.na(cand$sim) | !is.na(cand$pal)) & !cand$clave %in% usadas, ]
    }
    en_tabla <- w$pag == a$pag & w$tabla %in% a$tabla
    cand <- marcas_zona(en_tabla & w$x0 > a$x1 + 40 & w$y0 >= a$y0 - 10 & w$y0 <= a$y0 + 32)
    # Some tables put the certainty column before the effect: then the nearest
    # column of marks to the left, on the anchor's own line.
    if (!nrow(cand)) {
      cand <- marcas_zona(en_tabla & w$x1 < a$x0 - 20 & abs(w$y0 - a$y0) <= 12)
      if (!nrow(cand)) next
      cand <- cand[cand$x0 >= max(cand$x0) - 45, ]
    }
    # The level column is the leftmost column holding marks for this row.
    xcol <- min(cand$x0)
    cand <- cand[cand$x0 <= xcol + 45, ]
    pals <- cand[!is.na(cand$pal), ]; sims <- cand[!is.na(cand$sim), ]
    nivel <- NA_integer_; ref <- NULL
    if (nrow(pals)) {
      ref <- pals[which.min(abs(pals$y0 - a$y0)), ]
      nivel <- ref$pal
      if (tolower(sub("[^A-Za-z].*$", "", ref$t)) == "very") nivel <- 1L
    }
    if (nrow(sims)) {
      s1 <- sims[which.min(abs(sims$y0 - a$y0)), ]
      if (is.na(nivel)) { nivel <- s1$sim; ref <- s1 } else if (s1$sim != nivel) next   # symbols and word disagree
      usadas <- c(usadas, s1$clave)
    }
    if (is.na(nivel) || !(nivel %in% 1:4)) next
    usadas <- c(usadas, ref$clave)
    marcas <- marcas_de(w, ref)
    # Markers can also follow the symbols when the level word sits below them.
    if (nrow(sims) && !identical(s1$clave, ref$clave)) marcas <- unique(c(marcas_de(w, s1), marcas))
    k_est <- regmatches(txt, regexpr("\\d+(?=\\s*(RCT|stud|trial))", paste(w$t[w$pag == a$pag & abs(w$y0 - a$y0) <= 14 &
                          w$x0 > a$x1 + 30 & w$x0 < xcol], collapse = " "), perl = TRUE))
    filas[[length(filas) + 1L]] <- data.frame(tabla = a$tabla, pag = a$pag, y = a$y0, medida = m[2],
      est = as.numeric(m[3]), lo = as.numeric(m[4]), hi = as.numeric(m[5]), nivel = nivel,
      marcas = paste(marcas, collapse = ","), stringsAsFactors = FALSE)
  }
  if (!length(filas)) return(NULL)
  fr <- do.call(rbind, filas)

  # Footnotes per table: lines starting with a marker, plus their continuations.
  Lt <- L[!is.na(L$tabla), ]
  # A footnote can start at the end of the previous one's last line («risk.dDowngraded»).
  partes <- strsplit(gsub("([.;)])\\s?([a-z]{1,2}|\\d{1,2})\\s?((Not )?([Dd]owngrad|[Uu]pgrad|We downgrad))", "\\1\n\\2\\3", Lt$t), "\n")
  Lt <- Lt[rep(seq_len(nrow(Lt)), lengths(partes)), ]
  Lt$t <- unlist(partes)
  # A superscript marker set a little above its footnote forms a line of its own:
  # join it to the text line just below and to its right.
  suelta <- which(grepl(RX_MARCA, Lt$t) & c(Lt$pag[-1] == Lt$pag[-nrow(Lt)], FALSE) &
                  c(Lt$y[-1] - Lt$y[-nrow(Lt)] < 7, FALSE) & c(Lt$x[-1] > Lt$x[-nrow(Lt)], FALSE))
  if (length(suelta)) {
    Lt$t[suelta + 1L] <- paste(Lt$t[suelta], Lt$t[suelta + 1L])
    Lt <- Lt[-suelta, ]
  }
  # Footnote: a marker (also «1.») and a capitalised text (or a percentage) that speaks of the
  # evidence, or any such line when the marker is one the rows of the table use.
  rx_nota <- "^([a-z]{1,2}|\\d{1,2}|[*†‡§¶]{1,3})\\.?\\s?([A-Z(].*|\\d+%.*)$"
  usa <- unique(unlist(Map(function(tb, m) {
    ms <- strsplit(m, ",")[[1]]
    paste(tb, c(ms, unlist(strsplit(ms[grepl("^\\d{2,3}$", ms)], ""))))   # and the digits of «12»
  }, fr$tabla, fr$marcas)))
  notas <- list(); act <- NULL
  # A numbered footnote may also start in lower case («1 few events ...») when
  # its number is a marker of the table and it speaks of a GRADE domain.
  rx_min <- "^(\\d{1,2}|[*†‡§¶]{1,3})\\.?\\s([a-z].*)$"
  for (j in seq_len(nrow(Lt))) {
    s <- Lt$t[j]
    if (grepl(rx_min, s) && paste(Lt$tabla[j], sub(rx_min, "\\1", s)) %in% usa && nombra_dominio(s))
      s <- sub(rx_min, "\\1 \\U\\2", s, perl = TRUE)
    if (grepl(rx_nota, s) && (grepl("(?i)grad|bias|imprecis|inconsist|heterog|indirect|confidence|sample|events|risk", s, perl = TRUE) ||
                               paste(Lt$tabla[j], sub(rx_nota, "\\1", s)) %in% usa)) {
      # The first footnote with a marker wins; later lines with the same marker
      # are text that the table region took in by mistake.
      act <- paste(Lt$tabla[j], sub(rx_nota, "\\1", s))
      if (!is.null(notas[[act]])) { act <- NULL; next }
      notas[[act]] <- sub(rx_nota, "\\2", s)
    } else if (!is.null(act) && grepl("^[a-z(]", s) && Lt$tabla[j] == as.integer(sub(" .*", "", act))) {
      notas[[act]] <- paste(notas[[act]], s)
    } else if (!grepl("^[a-z]", s)) act <- NULL
  }
  # «12» or «123» set without commas stands for markers 1, 2 (and 3) when the
  # table has those footnotes but none numbered 12 or 123.
  fr$marcas <- vapply(seq_len(nrow(fr)), function(r) {
    ms <- strsplit(fr$marcas[r], ",")[[1]]
    ms <- unlist(lapply(ms, function(mk) {
      d <- strsplit(mk, "")[[1]]
      if (grepl("^\\d{2,3}$", mk) && is.null(notas[[paste(fr$tabla[r], mk)]]) &&
          all(vapply(d, function(x) !is.null(notas[[paste(fr$tabla[r], x)]]), TRUE))) d else mk
    }))
    paste(unique(ms), collapse = ",")
  }, "")
  dom <- names(DOMINIOS)
  niv <- t(vapply(seq_len(nrow(fr)), function(r) {
    v <- stats::setNames(rep(0L, length(dom)), dom)
    ms <- strsplit(fr$marcas[r], ",")[[1]]
    for (mk in ms) {
      txt <- notas[[paste(fr$tabla[r], mk)]]
      if (is.null(txt)) next
      n <- niveles_nota(txt)
      for (d in names(n)) v[d] <- if (is.na(n[d]) || is.na(v[d])) NA_integer_ else v[d] + n[d]
    }
    v
  }, integer(length(dom))))
  fr <- cbind(fr, niv)
  fr$notas_halladas <- vapply(seq_len(nrow(fr)), function(r) {
    ms <- strsplit(fr$marcas[r], ",")[[1]]
    sum(vapply(ms, function(mk) !is.null(notas[[paste(fr$tabla[r], mk)]]), logical(1)))
  }, 0L)
  fr$n_marcas <- lengths(strsplit(fr$marcas, ","))
  fr$certeza <- c("very_low", "low", "moderate", "high")[fr$nivel]
  fr$pos <- seq_len(nrow(fr))
  attr(fr, "notas") <- notas   # footnote texts by «table marker», for debugging
  fr
}

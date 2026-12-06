# Helpers for the Cochrane human-truth analysis (protocol section 4).
# Statements in abstracts: a relative effect (RR or OR) with its 95% CI and,
# within the next 260 characters and before any other effect, a certainty
# level. Certainty levels are returned but never printed by the scripts that
# build the eligible set.

suppressPackageStartupMessages(library(metafor))

TOL <- 0.011   # estimate and both CI limits; abstracts report two decimals

RX_EF <- paste0(
  "(?i)\\b(RR|OR|risk ratio|odds ratio)\\s*[=:]?\\s*(\\d+\\.?\\d*)\\s*,?\\s*",
  "(?:\\(?95%\\s*(?:confidence interval|CI)\\)?\\s*[,:]?\\s*)?\\(?\\s*",
  "(\\d+\\.?\\d*)\\s*(?:to|-|–)\\s*(\\d+\\.?\\d*)"
)
RX_CERT <- "(?i)(high|moderate|low|very[- ]low)[- ](?:certainty|quality)"

nivel <- function(x) {
  x <- tolower(x)
  ifelse(grepl("^very", x), "very_low", sub("^(high|moderate|low).*$", "\\1", x))
}

frases_de <- function(texto) {
  if (is.null(texto) || length(texto) != 1L || is.na(texto) || !nzchar(texto)) return(NULL)
  texto <- gsub("<[^>]+>", " ", texto)
  m <- gregexpr(RX_EF, texto, perl = TRUE)[[1]]
  if (m[1] == -1) return(NULL)
  cs <- attr(m, "capture.start"); cl <- attr(m, "capture.length")
  cap <- function(i, j) substr(texto, cs[i, j], cs[i, j] + cl[i, j] - 1L)
  out <- vector("list", length(m))
  for (i in seq_along(m)) {
    fin <- m[i] + attr(m, "match.length")[i]
    ventana <- substr(texto, fin, fin + 259L)
    pc <- regexpr(RX_CERT, ventana, perl = TRUE)
    pe <- regexpr(RX_EF, ventana, perl = TRUE)
    if (pc == -1 || (pe != -1 && pe < pc)) next
    out[[i]] <- data.frame(
      pos = i, medida = if (toupper(cap(i, 1)) %in% c("RR", "RISK RATIO")) "RR" else "OR",
      est = as.numeric(cap(i, 2)), lo = as.numeric(cap(i, 3)), hi = as.numeric(cap(i, 4)),
      certeza = nivel(regmatches(ventana, pc)), stringsAsFactors = FALSE
    )
  }
  do.call(rbind, out)
}

# Pooled estimate and 95% CI (exponentiated) under the models RevMan 5 offers
# for binary outcomes: Mantel-Haenszel, DerSimonian-Laird random effects,
# inverse-variance fixed effect and, for odds ratios, Peto.
# `x` has columns e1, n1, e2, n2.
agrupados <- function(x, medida) {
  r <- list()
  f1 <- tryCatch(suppressWarnings(rma.mh(ai = e1, n1i = n1, ci = e2, n2i = n2, data = x, measure = medida)),
                 error = function(e) NULL)
  f2 <- tryCatch(suppressWarnings(rma(ai = e1, n1i = n1, ci = e2, n2i = n2, data = x, measure = medida,
                                      method = "DL")), error = function(e) NULL)
  f3 <- tryCatch(suppressWarnings(rma(ai = e1, n1i = n1, ci = e2, n2i = n2, data = x, measure = medida,
                                      method = "EE")), error = function(e) NULL)
  f4 <- if (medida == "OR") tryCatch(suppressWarnings(rma.peto(ai = e1, n1i = n1, ci = e2, n2i = n2, data = x)),
                                     error = function(e) NULL) else NULL
  for (f in list(f1, f2, f3, f4)) if (!is.null(f)) r[[length(r) + 1]] <- exp(c(f$b[1], f$ci.lb, f$ci.ub))
  r
}
coincide <- function(fr, lista) {
  length(lista) > 0 &&
    any(vapply(lista, function(z) all(abs(z - c(fr$est, fr$lo, fr$hi)) <= TOL), logical(1)))
}
# Index of the single statement of `fr` that reproduces the meta-analysis `x`
# under either model, or NA when none or more than one does.
frase_unica <- function(fr, x) {
  if (is.null(fr) || !nrow(fr)) return(NA_integer_)
  ag <- list(RR = agrupados(x, "RR"), OR = agrupados(x, "OR"))
  hit <- which(vapply(seq_len(nrow(fr)), function(k) coincide(fr[k, ], ag[[fr$medida[k]]]), logical(1)))
  if (length(hit) == 1L) hit else NA_integer_
}

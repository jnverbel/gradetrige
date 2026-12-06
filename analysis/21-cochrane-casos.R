# Cochrane human-truth set: link each update case to the certainty its review
# team stated in the abstract of each version (protocol section 4).
#
# Cases. The update cases of the Revtriage project, built and frozen there
# under its registered rules (lib-out-of-time.R): a meta-analysis of the
# earlier version with 3+ studies, matched by study name to the analysis of
# the later version that retains at least 80% of its studies (single best,
# each later analysis used once), with at least one new study. Two sources:
#   "instantanea": the 2019 CDSR snapshot version -> the next version, read
#                  from its RevMan file (out-of-time-cases*.rds)
#   "pares_2019":  pairs of versions both published after 2019, both read
#                  from their RevMan files (post-2019-cases-*.rds)
# Binary outcomes only.
#
# Link. A case enters when its earlier meta-analysis reproduces exactly one
# effect-plus-certainty statement of the earlier abstract, and its later
# analysis exactly one statement of the later abstract (lib-cochrane.R), and
# neither statement is claimed by another case of the same pair.
#
# Certainty levels are not printed. The earlier level (an engine input) and
# the later level (the outcome, sealed) go to separate files; their SHA-256
# go to the run log.
#
# Usage, from the repository root:
#   Rscript analysis/21-cochrane-casos.R --conjunto desarrollo|confirmatorio \
#     [--fuente resumen|tabla] [--revtriage ../Revtriage] [--staleness ../Staleness/corpus/data]
# --fuente tabla reads the statements from the summary of findings tables of the
# full-text PDFs (analysis/24-cochrane-pdf.R, lib-cochrane-sof.R) instead of the
# abstracts, and also keeps the levels each version's footnotes give per domain;
# its outputs go to <conjunto>-tabla/ and a registro with the same suffix.
# In that mode a third origin joins the two above:
#   "reconstruida": the version before the 2019 snapshot version -> the
#                   snapshot version, the earlier data rebuilt from study years
#                   (lib-cochrane-reconstruida.R, protocol section 4)
# "desarrollo" uses the Revtriage development reviews only; "confirmatorio"
# its validation and final reviews, minus the 150 feasibility reviews.

suppressPackageStartupMessages({
  library(jsonlite)
  library(digest)
})
source("analysis/lib-cochrane.R")
source("analysis/lib-cochrane-sof.R")
source("analysis/lib-cochrane-reconstruida.R")
source("analysis/lib-cochrane-casos-pdf.R")

arg <- function(flag, default) {
  a <- commandArgs(TRUE); i <- match(flag, a)
  if (is.na(i)) default else a[i + 1L]
}
CONJUNTO <- arg("--conjunto", NA)
if (!CONJUNTO %in% c("desarrollo", "confirmatorio")) stop("--conjunto desarrollo|confirmatorio", call. = FALSE)
FUENTE <- arg("--fuente", "resumen")
if (!FUENTE %in% c("resumen", "tabla")) stop("--fuente resumen|tabla", call. = FALSE)
SUFIJO <- if (FUENTE == "tabla") "-tabla" else ""
RT <- normalizePath(arg("--revtriage", "../Revtriage"))
ST <- normalizePath(arg("--staleness", "../Staleness/corpus/data"))
RAIZ_RT <- file.path("analysis", "data", "cochrane-updates")
en_rt <- function(expr) { old <- setwd(RT); on.exit(setwd(old)); force(expr) }
lib <- new.env()
en_rt(sys.source(file.path("analysis", "lib-out-of-time.R"), envir = lib))

muestra_viab <- readLines("analysis/exploratorio/muestra-viabilidad-150-revisiones.txt")
salida <- file.path("analysis", "data", "cochrane", paste0(CONJUNTO, SUFIJO))
dir.create(salida, recursive = TRUE, showWarnings = FALSE)

# ---- cases --------------------------------------------------------------------
lee <- function(f) { x <- readRDS(file.path(RT, RAIZ_RT, f)); if (is.data.frame(x)) x else x$cases }
ver_ins <- rbind(read.csv(file.path(RT, "analysis", "out-of-time-sample.csv"))[, c("review_id", "base_version", "later_version")],
                 read.csv(file.path(RT, "analysis", "out-of-time-sample-final.csv"))[, c("review_id", "base_version", "later_version")])
ins <- rbind(lee("out-of-time-cases.rds"), lee("out-of-time-cases-final.rds"))
ins$origen <- "instantanea"
ins$ver_a <- ver_ins$base_version[match(ins$review_id, ver_ins$review_id)]
ins$ver_b <- ver_ins$later_version[match(ins$review_id, ver_ins$review_id)]
ins$pair <- ins$review_id
p19 <- rbind(lee("post-2019-cases-development.rds"), lee("post-2019-cases-sealed.rds"))
p19$origen <- "pares_2019"; p19$ver_a <- p19$from_version; p19$ver_b <- p19$to_version
cols <- c("case_id", "review_id", "set", "later_analysis", "type", "k_prev", "k_new", "n_new",
          "retained", "origen", "ver_a", "ver_b", "pair")
casos <- rbind(ins[cols], p19[cols])
filas_rec <- NULL
filas_pdf <- NULL
if (FUENTE == "tabla") {
  rec <- casos_reconstruidos(RT, ST)
  casos <- rbind(casos, rec$casos[cols]); filas_rec <- rec$filas; rm(rec)
}
casos <- casos[casos$type == "DICH", ]
casos <- if (CONJUNTO == "desarrollo") casos[casos$set == "development", ] else
  casos[casos$set != "development" & !casos$review_id %in% muestra_viab, ]
if (FUENTE == "tabla") {
  cat("Leyendo pares desde tablas de análisis en PDF...\n")
  frases_pre <- new.env()
  tiene_sof_pre <- function(r, v) {
    k <- paste(r, v)
    if (is.null(frases_pre[[k]])) {
      pdf <- file.path("analysis", "data", "cochrane", "pdf", sprintf("%s%s.pdf", r, if (v > 1) paste0(".pub", v) else ""))
      frases_pre[[k]] <- list(f = if (file.exists(pdf)) frases_sof(pdf) else NULL)
    }
    !is.null(frases_pre[[k]]$f)
  }
  pares_ex <- unique(paste(casos$review_id, casos$ver_a, casos$ver_b, sep = "|"))
  cpdf <- casos_pdf(RT, ST, CONJUNTO, muestra_viab, pares_existentes = pares_ex, tiene_sof = tiene_sof_pre)
  if (nrow(cpdf$casos)) {
    casos <- rbind(casos, cpdf$casos[cols])
    filas_pdf <- cpdf$filas
  }
  rm(cpdf)
}
stopifnot(!anyDuplicated(casos$case_id), !anyNA(casos$ver_a), !anyNA(casos$ver_b))
cat(sprintf("casos binarios del conjunto %s: %d de %d revisiones\n", CONJUNTO, nrow(casos),
            length(unique(casos$review_id))))

# ---- study rows with events, for both versions --------------------------------
cat("Leyendo la instantánea de 2019...\n")
e <- new.env(); load(file.path(RT, "analysis", "data", "CDSR.RData"), envir = e)
snap <- as.data.frame(unclass(e$data), stringsAsFactors = FALSE); rm(e)
snap <- snap[snap$id %in% casos$review_id[casos$origen == "instantanea"], ]
snap <- data.frame(clave = paste(snap$id, snap$comparison.nr, snap$outcome.nr, sep = "|"),
                   study = snap$study.name, e1 = snap$events1, n1 = snap$total1,
                   e2 = snap$events2, n2 = snap$total2, stringsAsFactors = FALSE)

posteriores <- rbind(readRDS(file.path(RT, RAIZ_RT, "later-rows.rds"))$rows,
                     readRDS(file.path(RT, RAIZ_RT, "later-rows-final.rds"))$rows)
posteriores <- data.frame(clave = paste(posteriores$review_id, posteriores$type, posteriores$comparison,
                                        posteriores$outcome, sep = "|"),
                          study = posteriores$study, e1 = posteriores$e1, n1 = posteriores$n1,
                          e2 = posteriores$e2, n2 = posteriores$n2, stringsAsFactors = FALSE)

# Pairs after 2019: both versions from their files, recognised by Revtriage's rule.
cp <- casos[casos$origen == "pares_2019", ]
filas_p19 <- NULL
if (nrow(cp)) {
  versiones <- read.csv(file.path(RT, "analysis", "post-2019-versions.csv"), stringsAsFactors = FALSE)
  on_disk <- en_rt(lib$version_files(unique(cp$review_id), versiones, RAIZ_RT))
  ruta_de <- function(r, v) on_disk$files$path[match(paste(r, v), paste(on_disk$files$review_id, on_disk$files$version))]
  pares <- unique(cp[c("pair", "review_id", "ver_a", "ver_b")])
  filas_p19 <- do.call(rbind, lapply(seq_len(nrow(pares)), function(i) {
    do.call(rbind, lapply(c(pares$ver_a[i], pares$ver_b[i]), function(v) {
      ruta <- ruta_de(pares$review_id[i], v)
      if (is.na(ruta)) return(NULL)
      x <- en_rt(tryCatch(if (grepl("\\.rm5$", ruta)) lib$read_rm5(ruta) else lib$read_zip(ruta),
                          error = function(e) NULL))
      if (is.null(x) || !nrow(x)) return(NULL)
      data.frame(clave = paste(pares$pair[i], x$type, x$comparison, x$outcome, sep = "|"),
                 version = v, study = x$study, e1 = x$e1, n1 = x$n1, e2 = x$e2, n2 = x$n2,
                 stringsAsFactors = FALSE)
    }))
  }))
}
filas_de <- function(caso, cual) {
  if (caso$origen == "reconstruida") {
    x <- filas_rec[filas_rec$clave == caso$case_id, ]
    return(if (cual == "a") x[!x$nueva, ] else x)
  }
  if (caso$origen == "pdf") {
    v <- if (cual == "a") caso$ver_a else caso$ver_b
    k <- if (cual == "a") caso$case_id else caso$later_analysis
    return(filas_pdf[filas_pdf$clave == k & filas_pdf$version == v, ])
  }
  if (caso$origen == "instantanea") {
    if (cual == "a") snap[snap$clave == caso$case_id, ] else posteriores[posteriores$clave == caso$later_analysis, ]
  } else {
    v <- if (cual == "a") caso$ver_a else caso$ver_b
    k <- if (cual == "a") caso$case_id else caso$later_analysis
    filas_p19[filas_p19$clave == k & filas_p19$version == v, ]
  }
}

# ---- abstracts ----------------------------------------------------------------
cat("Leyendo resúmenes...\n")
V <- stream_in(file(file.path(ST, "versions.jsonl")), verbose = FALSE)
V <- V[!V$is_protocol & V$review_id %in% casos$review_id, c("review_id", "version", "date", "abstract")]
resumen <- function(r, v) { a <- V$abstract[V$review_id == r & as.integer(V$version) == v]; if (length(a)) a[1] else NA }
frases <- if (exists("frases_pre")) frases_pre else new.env()
frases_cache <- function(r, v) {
  k <- paste(r, v)
  if (is.null(frases[[k]])) frases[[k]] <- list(f = if (FUENTE == "resumen") frases_de(resumen(r, v)) else {
    pdf <- file.path("analysis", "data", "cochrane", "pdf", sprintf("%s%s.pdf", r, if (v > 1) paste0(".pub", v) else ""))
    if (file.exists(pdf)) frases_sof(pdf) else NULL
  })
  frases[[k]]$f
}

# ---- link ---------------------------------------------------------------------
motivo <- character(nrow(casos)); fa <- fb <- rep(NA_integer_, nrow(casos))
for (i in seq_len(nrow(casos))) {
  cs <- casos[i, ]
  A <- frases_cache(cs$review_id, cs$ver_a); B <- frases_cache(cs$review_id, cs$ver_b)
  if (is.null(A) || is.null(B)) { motivo[i] <- "sin_frase_en_algun_resumen"; next }
  xa <- filas_de(cs, "a"); xb <- filas_de(cs, "b")
  ok <- function(x) nrow(x) > 0 && all(is.finite(c(x$e1, x$n1, x$e2, x$n2)))
  if (!ok(xa) || !ok(xb)) { motivo[i] <- "sin_eventos"; next }
  fa[i] <- frase_unica(A, xa)
  if (is.na(fa[i])) { motivo[i] <- "version_anterior_sin_frase_unica"; next }
  fb[i] <- frase_unica(B, xb)
  if (is.na(fb[i])) { motivo[i] <- "version_posterior_sin_frase_unica"; next }
  if (A$medida[fa[i]] != B$medida[fb[i]]) { motivo[i] <- "medida_distinta"; next }
  motivo[i] <- "enlazado"
}
# A statement may be claimed by one case only.
enl <- motivo == "enlazado"
ka <- paste(casos$pair, casos$ver_a, fa); kb <- paste(casos$pair, casos$ver_b, fb)
compartida <- enl & (ka %in% ka[enl][duplicated(ka[enl])] | kb %in% kb[enl][duplicated(kb[enl])])
motivo[compartida] <- "frase_compartida"
enl <- motivo == "enlazado"

# ---- freeze -------------------------------------------------------------------
elegibles <- lapply(which(enl), function(i) {
  cs <- casos[i, ]; A <- frases_cache(cs$review_id, cs$ver_a)
  xa <- filas_de(cs, "a"); xb <- filas_de(cs, "b")
  list(case_id = cs$case_id, review_id = cs$review_id, set = cs$set, origen = cs$origen,
       ver_a = cs$ver_a, ver_b = cs$ver_b, medida = A$medida[fa[i]],
       base = xa[c("study", "e1", "n1", "e2", "n2")], posterior = xb[c("study", "e1", "n1", "e2", "n2")],
       k_prev = cs$k_prev, k_new = cs$k_new, n_new = as.numeric(strsplit(cs$n_new, ";")[[1]]))
})
names(elegibles) <- casos$case_id[enl]
base_cert <- data.frame(case_id = casos$case_id[enl],
                        certeza_base = vapply(which(enl), function(i) frases_cache(casos$review_id[i], casos$ver_a[i])$certeza[fa[i]], ""))
sello <- data.frame(case_id = casos$case_id[enl],
                    certeza_resultado = vapply(which(enl), function(i) frases_cache(casos$review_id[i], casos$ver_b[i])$certeza[fb[i]], ""))
if (FUENTE == "tabla") {   # levels per domain stated in each version's footnotes
  dominios <- function(v, idx) do.call(rbind, lapply(which(enl), function(i)
    frases_cache(casos$review_id[i], casos[[v]][i])[idx[i], names(DOMINIOS)]))
  if (any(enl)) {
    base_cert <- cbind(base_cert, stats::setNames(dominios("ver_a", fa), paste0("base_", names(DOMINIOS))))
    sello <- cbind(sello, stats::setNames(dominios("ver_b", fb), paste0("resultado_", names(DOMINIOS))))
  }
}
rutas <- file.path(salida, c("elegibles.rds", "certeza-base.rds", "etiquetas-selladas.rds"))
saveRDS(elegibles, rutas[1]); saveRDS(base_cert, rutas[2]); saveRDS(sello, rutas[3])

git <- function(...) tryCatch(system2("git", c(...), stdout = TRUE), error = function(e) "?")
tab <- table(factor(motivo, levels = c("enlazado", "frase_compartida", "sin_frase_en_algun_resumen", "sin_eventos",
                                        "version_anterior_sin_frase_unica", "version_posterior_sin_frase_unica",
                                        "medida_distinta")))
registro <- c(
  sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  sprintf("commit: %s", git("rev-parse", "HEAD")),
  sprintf("arbol_con_cambios: %s", length(git("status", "--porcelain", "--", "analysis", "R", "src", "inst", "':!analysis/resultados'")) > 0),
  sprintf("commit_revtriage: %s", en_rt(git("rev-parse", "HEAD"))),
  sprintf("conjunto: %s", CONJUNTO),
  sprintf("fuente: %s", FUENTE),
  sprintf("casos_binarios: %d (revisiones %d)", nrow(casos), length(unique(casos$review_id))),
  sprintf("por_origen: %s", paste(names(table(casos$origen)), table(casos$origen), sep = "=", collapse = ", ")),
  sprintf("%s: %d", names(tab), as.integer(tab)),
  sprintf("elegibles: %d de %d revisiones", sum(enl), length(unique(casos$review_id[enl]))),
  sprintf("elegibles_por_origen: %s", paste(names(table(casos$origen[enl])), table(casos$origen[enl]), sep = "=", collapse = ", ")),
  sprintf("sha256_%s: %s", sub("\\.rds$", "", basename(rutas)), vapply(rutas, function(f) digest(file = f, algo = "sha256"), ""))
)
dir.create("analysis/resultados", showWarnings = FALSE)
writeLines(registro, file.path("analysis", "resultados", sprintf("cochrane-casos-%s%s-registro.txt", CONJUNTO, SUFIJO)))
cat(registro, sep = "\n")

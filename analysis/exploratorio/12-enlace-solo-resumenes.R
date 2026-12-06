# EXPLORATORIO, descartado el 3-dic-2026: con solo los resúmenes y la instantánea de 2019 el
# rendimiento en las 150 revisiones de viabilidad fue de 1 a 3 desenlaces (ver el registro al lado).
# El diseño confirmatorio usa los archivos RevMan de versiones posteriores (analysis/2x-*).

# Cochrane: build and freeze the eligible sets (protocol section 4).
#
# Primary design ("adelante"): the 2019 snapshot version S of each review is the
# baseline, with its exact study-level data; the outcome is the certainty that
# the first later version P states for the same outcome.
# Secondary design ("atras"): the snapshot version is the update and the
# previous version N is reconstructed from study years.
#
# Certainty levels are never printed or tabulated here. Baseline levels (an
# engine input) and outcome levels (sealed) go to separate files whose SHA-256
# go to the run log; only the metrics script joins the outcome levels.
#
# Usage, from the repository root:
#   Rscript analysis/20-cochrane-enlace.R <staleness_data_dir> <CDSR.RData> [--desarrollo]
# --desarrollo runs only on the 150 feasibility reviews (excluded from the
# confirmatory sets) and writes to analysis/data/cochrane/desarrollo/.

suppressPackageStartupMessages({
  library(jsonlite)
  library(metafor)
})

args <- commandArgs(TRUE)
dir_staleness <- if (length(args) >= 1 && !startsWith(args[1], "--")) args[1] else "../Staleness/corpus/data"
ruta_cdsr <- if (length(args) >= 2 && !startsWith(args[2], "--")) args[2] else "../Revtriage/analysis/data/CDSR.RData"
desarrollo <- "--desarrollo" %in% args

FECHA_INSTANTANEA <- as.Date("2019-11-11")   # selection date of the CDSR snapshot
TOL <- 0.011                                 # estimate and both CI limits, 2-decimal reporting
CORTES_ANTERIORES <- 0:2                     # "atras": baseline = studies up to year(N) - c
J_MIN <- 0.30                                # "adelante": minimum word overlap of outcome context
CONTEXTO <- 160L                             # characters before the effect that name the outcome

muestra_viab <- readLines("analysis/exploratorio/muestra-viabilidad-150-revisiones.txt")
salida <- if (desarrollo) "analysis/data/cochrane/desarrollo" else "analysis/data/cochrane"
dir.create(salida, recursive = TRUE, showWarnings = FALSE)

# Statements ------------------------------------------------------------------
RX_EF <- paste0(
  "(?i)\\b(RR|OR|risk ratio|odds ratio)\\s*[=:]?\\s*(\\d+\\.?\\d*)\\s*,?\\s*",
  "(?:\\(?95%\\s*(?:confidence interval|CI)\\)?\\s*[,:]?\\s*)?\\(?\\s*",
  "(\\d+\\.?\\d*)\\s*(?:to|-|–)\\s*(\\d+\\.?\\d*)"
)
RX_CERT <- "(?i)(high|moderate|low|very[- ]low)[- ](?:certainty|quality)"
PALABRAS_NUM <- c(one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7,
                  eight = 8, nine = 9, ten = 10, eleven = 11, twelve = 12)
RX_K <- paste0("(?i)\\b(\\d+|", paste(names(PALABRAS_NUM), collapse = "|"),
               ")\\s+(?:randomi[sz]ed\\s+)?(?:controlled\\s+)?(?:studies|study|trials|trial|RCTs|RCT)\\b")
RX_N <- paste0("(?i)(?:\\bn\\s*=\\s*(\\d[\\d,]*)|\\b(\\d[\\d,]*)\\s+(?:randomi[sz]ed\\s+)?(?:participants|people|persons|women|men|",
               "patients|children|infants|babies|adults|neonates|newborns|pregnancies|mothers|",
               "individuals|eyes|smokers|couples|cycles)\\b)")
VACIAS <- c("the", "and", "for", "with", "was", "were", "that", "this", "from", "than", "not",
            "may", "probably", "little", "difference", "evidence", "versus", "compared",
            "risk", "ratio", "odds", "confidence", "interval", "studies", "study", "participants",
            "certainty", "quality", "low", "moderate", "high", "very", "reduce", "reduces",
            "increase", "increases", "result", "results", "effect", "effects", "group", "groups")

nivel <- function(x) {
  x <- tolower(x)
  ifelse(grepl("^very", x), "very_low", sub("^(high|moderate|low).*$", "\\1", x))
}
a_num <- function(x) {
  x <- tolower(x)
  ifelse(x %in% names(PALABRAS_NUM), PALABRAS_NUM[x], suppressWarnings(as.numeric(gsub(",", "", x))))
}
primero <- function(rx, s) {
  m <- regexpr(rx, s, perl = TRUE)
  if (m == -1) return(NA_real_)
  st <- attr(m, "capture.start"); ln <- attr(m, "capture.length")
  g <- which(ln > 0)[1]                               # first group that matched
  a_num(substr(s, st[g], st[g] + ln[g] - 1L))
}
palabras <- function(s) {
  w <- unique(strsplit(gsub("[^a-z ]", " ", tolower(s)), " +")[[1]])
  w[nchar(w) >= 3 & !w %in% VACIAS]
}
jaccard <- function(a, b) if (!length(a) || !length(b)) 0 else length(intersect(a, b)) / length(union(a, b))

frases_de <- function(texto) {
  if (is.null(texto) || is.na(texto) || !nzchar(texto)) return(NULL)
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
    # Counts may sit before or after the certainty: search up to the next effect.
    tramo <- substr(ventana, 1L, if (pe != -1) pe - 1L else 220L)
    antes <- substr(texto, max(1L, m[i] - CONTEXTO), m[i] - 1L)
    out[[i]] <- data.frame(
      pos = i, medida = if (toupper(cap(i, 1)) %in% c("RR", "RISK RATIO")) "RR" else "OR",
      est = as.numeric(cap(i, 2)), lo = as.numeric(cap(i, 3)), hi = as.numeric(cap(i, 4)),
      k = primero(RX_K, tramo), n = primero(RX_N, tramo),
      contexto = antes, certeza = nivel(regmatches(ventana, pc)),
      stringsAsFactors = FALSE
    )
  }
  do.call(rbind, out)
}

# Data ------------------------------------------------------------------------
cat("Leyendo versiones...\n")
V <- stream_in(file(file.path(dir_staleness, "versions.jsonl")), verbose = FALSE)
V <- V[!V$is_protocol & !is.na(V$date), c("review_id", "version", "date", "abstract")]
V$version <- as.integer(V$version)
V$date <- as.Date(V$date)
V <- V[order(V$review_id, V$version), ]
V <- if (desarrollo) V[V$review_id %in% muestra_viab, ] else V[!V$review_id %in% muestra_viab, ]

cat("Leyendo la instantánea de Cochrane...\n")
e <- new.env(); load(ruta_cdsr, envir = e)
d <- as.data.frame(e$data)
d <- d[d$id %in% V$review_id & d$outcome.flag == "DICH" &
         !is.na(d$events1) & !is.na(d$events2) & !is.na(d$total1) & !is.na(d$total2) &
         !is.na(d$study.year), ]
d$ma <- paste(d$id, d$comparison.nr, d$outcome.nr, sep = "|")
rm(e)

agrupados <- function(x, medida) {
  r <- list()
  f1 <- tryCatch(suppressWarnings(rma.mh(ai = events1, n1i = total1, ci = events2, n2i = total2,
                                         data = x, measure = medida)), error = function(e) NULL)
  f2 <- tryCatch(suppressWarnings(rma(ai = events1, n1i = total1, ci = events2, n2i = total2,
                                      data = x, measure = medida, method = "DL")),
                 error = function(e) NULL)
  for (f in list(f1, f2)) if (!is.null(f)) r[[length(r) + 1]] <- exp(c(f$b[1], f$ci.lb, f$ci.ub))
  r
}
coincide <- function(fr, lista) {
  any(vapply(lista, function(z) all(abs(z - c(fr$est, fr$lo, fr$hi)) <= TOL), logical(1)))
}
# Statements of the snapshot version linked to exactly one meta-analysis, and
# meta-analyses linked to exactly one statement.
enlazar_instantanea <- function(fr, dr) {
  ref <- lapply(split(dr, dr$ma), function(x) list(RR = agrupados(x, "RR"), OR = agrupados(x, "OR")))
  enl <- lapply(seq_len(nrow(fr)), function(k)
    names(ref)[vapply(ref, function(z) coincide(fr[k, ], z[[fr$medida[k]]]), logical(1))])
  ok <- which(lengths(enl) == 1L)
  ma <- unlist(enl[ok])
  keep <- !ma %in% ma[duplicated(ma)]
  data.frame(fila = ok[keep], ma = ma[keep], stringsAsFactors = FALSE)
}

motivos <- list(adelante = character(), atras = character())
anota <- function(dis, m) motivos[[dis]] <<- c(motivos[[dis]], m)
adelante <- list(); base_ad <- list(); sello_ad <- list()
atras <- list(); base_at <- list(); sello_at <- list()

for (rid in unique(V$review_id)) {
  v <- V[V$review_id == rid, ]
  idx <- which(v$date <= FECHA_INSTANTANEA)
  if (!length(idx)) next
  j <- max(idx)
  dr <- d[d$id == rid, ]
  fs <- frases_de(v$abstract[j])
  hay_post <- j < nrow(v); hay_prev <- j > 1L
  if (is.null(fs) || !nrow(dr)) {
    if (hay_post) anota("adelante", "sin_frase_o_datos_en_instantanea")
    if (hay_prev) anota("atras", "sin_frase_o_datos_en_instantanea")
    next
  }
  enl <- enlazar_instantanea(fs, dr)
  if (!nrow(enl)) {
    if (hay_post) anota("adelante", "sin_enlace_unico_instantanea")
    if (hay_prev) anota("atras", "sin_enlace_unico_instantanea")
    next
  }

  # Primary: forward to the first later version P ------------------------------
  if (hay_post) {
    fp <- frases_de(v$abstract[j + 1L])
    if (is.null(fp)) {
      anota("adelante", "sin_frase_en_version_posterior")
    } else {
      asign <- data.frame(fila_s = integer(), fila_p = integer(), j = numeric())
      for (q in seq_len(nrow(enl))) {
        s <- fs[enl$fila[q], ]
        # Counts not stated: take them from the snapshot data of the linked meta-analysis.
        x_ma <- dr[dr$ma == enl$ma[q], ]
        conteo_de_datos <- is.na(s$k) || is.na(s$n)
        if (is.na(s$k)) s$k <- length(unique(x_ma$study.name))
        if (is.na(s$n)) s$n <- sum(x_ma$total1 + x_ma$total2)
        cand <- which(fp$medida == s$medida & !is.na(fp$k) & !is.na(fp$n) &
                        fp$k >= s$k & fp$n >= s$n)
        if (!length(cand)) { anota("adelante", "sin_candidato_posterior"); next }
        js <- vapply(cand, function(c0) jaccard(palabras(s$contexto), palabras(fp$contexto[c0])), 0)
        o <- order(js, decreasing = TRUE)
        if (js[o[1]] < J_MIN) {
          anota("adelante", "contexto_distinto")
          if (nzchar(Sys.getenv("GT_DEPURAR"))) cat(sprintf("\n[J=%.2f]\n S: %s\n P: %s\n", js[o[1]],
            substring(s$contexto, 60), substring(fp$contexto[cand[o[1]]], 60)))
          next
        }
        if (length(o) > 1 && js[o[2]] == js[o[1]]) { anota("adelante", "empate_de_contexto"); next }
        asign <- rbind(asign, data.frame(fila_s = q, fila_p = cand[o[1]], j = js[o[1]]))
      }
      dup <- asign$fila_p[duplicated(asign$fila_p)]
      if (length(dup)) anota("adelante", rep("frase_posterior_compartida", sum(asign$fila_p %in% dup)))
      asign <- asign[!asign$fila_p %in% dup, ]
      for (a in seq_len(nrow(asign))) {
        s <- fs[enl$fila[asign$fila_s[a]], ]; p <- fp[asign$fila_p[a], ]
        x_ma <- dr[dr$ma == enl$ma[asign$fila_s[a]], ]
        conteo_de_datos <- is.na(s$k) || is.na(s$n)
        if (is.na(s$k)) s$k <- length(unique(x_ma$study.name))
        if (is.na(s$n)) s$n <- sum(x_ma$total1 + x_ma$total2)
        ma <- enl$ma[asign$fila_s[a]]
        clave <- paste(rid, ma, sep = "#")
        k_new <- p$k - s$k; n_new <- p$n - s$n
        adelante[[clave]] <- list(
          review_id = rid, ma = ma, medida = s$medida,
          ver_s = v$version[j], ver_p = v$version[j + 1L], fecha_s = v$date[j], fecha_p = v$date[j + 1L],
          base = dr[dr$ma == ma, ], k_s = s$k, n_s = s$n, k_p = p$k, n_p = p$n,
          k_nuevos = k_new, n_nuevos = n_new,
          principal = (k_new >= 1 && n_new > 0), conteo_base_de_datos = conteo_de_datos,
          jaccard = asign$j[a], contexto_s = s$contexto, contexto_p = p$contexto
        )
        base_ad[[clave]] <- data.frame(clave = clave, certeza_base = s$certeza)
        sello_ad[[clave]] <- data.frame(clave = clave, certeza_resultado = p$certeza)
      }
    }
  }

  # Secondary: back to the previous version N ----------------------------------
  if (hay_prev) {
    f0 <- frases_de(v$abstract[j - 1L])
    if (is.null(f0)) { anota("atras", "sin_frase_en_version_anterior"); next }
    for (q in seq_len(nrow(enl))) {
      s <- fs[enl$fila[q], ]; ma <- enl$ma[q]; x <- dr[dr$ma == ma, ]
      hecho <- FALSE
      for (c0 in CORTES_ANTERIORES) {
        corte <- as.integer(format(v$date[j - 1L], "%Y")) - c0
        base <- x[x$study.year <= corte, ]; nuevos <- x[x$study.year > corte, ]
        if (length(unique(base$study.name)) < 2 || !nrow(nuevos)) next
        ag <- agrupados(base, s$medida)
        cand <- which(f0$medida == s$medida &
                        vapply(seq_len(nrow(f0)), function(r) coincide(f0[r, ], ag), logical(1)))
        if (length(cand) != 1L) next
        clave <- paste(rid, ma, sep = "#")
        atras[[clave]] <- list(review_id = rid, ma = ma, medida = s$medida,
                               ver_n = v$version[j - 1L], ver_s = v$version[j],
                               corte = corte, base = base, nuevos = nuevos)
        base_at[[clave]] <- data.frame(clave = clave, certeza_base = f0$certeza[cand])
        sello_at[[clave]] <- data.frame(clave = clave, certeza_resultado = s$certeza)
        hecho <- TRUE
        break
      }
      if (!hecho) anota("atras", "version_anterior_no_reproducida")
    }
  }
}

# Freeze ----------------------------------------------------------------------
sha256 <- function(f) digest::digest(file = f, algo = "sha256")
guardar <- function(obj, nombre) {
  ruta <- file.path(salida, nombre)
  saveRDS(if (is.data.frame(obj[[1]])) do.call(rbind, obj) else obj, ruta)
  sprintf("sha256_%s: %s", sub("\\.rds$", "", nombre), sha256(ruta))
}
n_prin <- sum(vapply(adelante, function(z) z$principal, logical(1)))
registro <- c(
  sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  sprintf("commit: %s", system("git rev-parse HEAD", intern = TRUE)),
  sprintf("arbol_con_cambios: %s",
          length(system("git status --porcelain -- analysis R src inst", intern = TRUE)) > 0),
  sprintf("modo: %s", if (desarrollo) "desarrollo (150 revisiones de viabilidad)" else "confirmatorio"),
  "",
  "== adelante (principal)",
  sprintf("desenlaces_enlazados: %d", length(adelante)),
  sprintf("desenlaces_con_estudios_nuevos (conjunto principal): %d", n_prin),
  sprintf("revisiones: %d", length(unique(vapply(adelante, `[[`, "", "review_id")))),
  sprintf("excluidos_%s: %d", names(table(motivos$adelante)), as.integer(table(motivos$adelante))),
  if (length(adelante)) c(guardar(adelante, "adelante-elegibles.rds"),
                          guardar(base_ad, "adelante-certeza-base.rds"),
                          guardar(sello_ad, "adelante-etiquetas-selladas.rds")),
  "",
  "== atras (secundario)",
  sprintf("desenlaces_enlazados: %d", length(atras)),
  sprintf("excluidos_%s: %d", names(table(motivos$atras)), as.integer(table(motivos$atras))),
  if (length(atras)) c(guardar(atras, "atras-elegibles.rds"),
                       guardar(base_at, "atras-certeza-base.rds"),
                       guardar(sello_at, "atras-etiquetas-selladas.rds"))
)
dir.create("analysis/resultados", showWarnings = FALSE)
writeLines(registro, file.path("analysis/resultados",
  if (desarrollo) "cochrane-enlace-desarrollo-registro.txt" else "cochrane-enlace-registro.txt"))
cat(registro, sep = "\n")

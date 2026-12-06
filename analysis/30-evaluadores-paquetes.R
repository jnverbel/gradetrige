# Blinded rater study: sample and packets (protocol docs/2026-12-03-protocolo-evaluadores-humanos.md, step 1).
#
# Meta-analyses. One per comparison (condition_arm1 vs condition_arm2) of each
# Metapsy database whose repository carries the Open Data Commons Attribution
# licence (analysis/fuentes/metapsy-bases-commits.csv), and one per drug of the
# COVID-NMA 28-day mortality set (CC BY 4.0). Study rows follow
# analysis/02-olas-metapsy.R: post-treatment, Hedges' g averaged within study.
# At least 4 studies, so that a wave has 3+ baseline studies and 1+ new.
#
# Waves. Chronological, as in analysis/lib-olas.R. One wave per meta-analysis,
# drawn at random: raters never see two waves of the same meta-analysis.
#
# Calibration exercise. Ten meta-analyses are drawn first and kept apart; they
# never enter the analysis.
#
# Packets. Study names are replaced by "Study 1..k" (ordered by year) so the
# packet cannot be looked up. Each packet holds the baseline rows, the new
# rows and the pooled summaries; the engine is not run here.
#
# Panels. Panel A gets one wave per meta-analysis; panel B, another wave of
# the same meta-analyses where one exists (see below).
#
# Usage, from the repository root: Rscript analysis/30-evaluadores-paquetes.R

suppressPackageStartupMessages({
  pkgload::load_all(".", quiet = TRUE)
  library(digest)
})
source("analysis/lib-olas.R")
SEMILLA <- 20261203L
N_CALIBRACION <- 10L
salida <- file.path("analysis", "data", "evaluadores")
dir.create(file.path(salida, "paquetes"), recursive = TRUE, showWarnings = FALSE)

# ---- Metapsy ------------------------------------------------------------------
num <- function(x) suppressWarnings(as.numeric(x))
riesgo_alto <- function(rob) {
  r <- tolower(trimws(as.character(rob)))
  # Text ratings: "high", "high risk". Numeric ratings in Metapsy count the
  # low-risk domains; 0 or 1 is high risk (the rule of analysis/02-olas-metapsy.R).
  ifelse(r %in% c("", "na") | is.na(r), NA,
         ifelse(grepl("high", r), TRUE, ifelse(!is.na(num(r)), num(r) <= 1, FALSE)))
}
com <- utils::read.csv("analysis/fuentes/metapsy-bases-commits.csv", stringsAsFactors = FALSE)
com <- com[com$licencia != "sin archivo", ]
mp <- do.call(rbind, lapply(com$repo, function(r) {
  f <- file.path("analysis", "data", "metapsy-bases", paste0(r, ".csv"))
  d <- if (grepl(";", readLines(f, n = 1L))) utils::read.csv2(f, stringsAsFactors = FALSE) else
    utils::read.csv(f, stringsAsFactors = FALSE)
  if (!all(c(".g", ".g_se", "study", "condition_arm1", "condition_arm2") %in% names(d))) return(NULL)
  # Year: the column where it exists, else the four digits of the study label ("Author, 2016").
  anio_rotulo <- num(sub("^.*\\b((19|20)\\d{2})[a-z]?\\b.*$", "\\1", d$study))
  d$year <- if ("year" %in% names(d)) num(d$year) else anio_rotulo
  d$year[is.na(d$year)] <- anio_rotulo[is.na(d$year)]
  if ("time" %in% names(d)) d <- d[tolower(trimws(d$time)) %in% c("post", "") | is.na(d$time), ]
  d$.g <- num(d$.g); d$.g_se <- num(d$.g_se)
  d <- d[is.finite(d$.g) & is.finite(d$.g_se) & d$.g_se > 0, ]
  if (!nrow(d)) return(NULL)
  n <- num(d$n_arm1) + num(d$n_arm2)
  if ("rand_arm1" %in% names(d)) n[is.na(n)] <- (num(d$rand_arm1) + num(d$rand_arm2))[is.na(n)]
  d$n_est <- n
  d$rob_alto <- if ("rob" %in% names(d)) riesgo_alto(d$rob) else NA
  d$grupo <- paste(sub("^data-", "", r), "|", d$condition_arm1, "vs", d$condition_arm2)
  do.call(rbind, lapply(split(d, paste(d$grupo, d$study, sep = "||")), function(x) {
    data.frame(fuente = r, grupo = x$grupo[1], estudio = x$study[1], fecha = num(x$year[1]),
               yi = mean(x$.g), sei = sqrt(mean(x$.g_se^2)),
               ni = suppressWarnings(max(x$n_est, na.rm = TRUE)),
               alto_riesgo = if (all(is.na(x$rob_alto))) NA else any(x$rob_alto, na.rm = TRUE),
               e1 = NA_real_, n1 = NA_real_, e0 = NA_real_, n0 = NA_real_, stringsAsFactors = FALSE)
  }))
}))
mp <- mp[is.finite(mp$ni) & mp$ni >= 2 & is.finite(mp$fecha), ]
mp$medida <- "SMD"

# ---- COVID-NMA ------------------------------------------------------------------
cv <- readRDS(file.path("analysis", "data", "covid-nma-olas.rds"))$estudios
cv <- data.frame(fuente = "covid-nma", grupo = paste("covid-nma |", cv$grupo, "vs control, 28-day mortality"),
                 estudio = cv$estudio, fecha = as.numeric(format(cv$fecha, "%Y")) + as.numeric(format(cv$fecha, "%j")) / 1000,
                 yi = cv$yi, sei = cv$sei, ni = cv$ni, alto_riesgo = cv$alto_riesgo,
                 e1 = cv$e1, n1 = cv$n1, e0 = cv$e0, n0 = cv$n0, medida = "RR", stringsAsFactors = FALSE)
ens <- rbind(mp, cv)
k <- table(ens$grupo)
ens <- ens[ens$grupo %in% names(k)[k >= 4], ]
ens$orden <- ens$fecha

# ---- waves and draw ---------------------------------------------------------------
olas <- construir_olas(ens)
set.seed(SEMILLA)
grupos <- sample(sort(unique(olas$grupo)))
calibracion <- grupos[seq_len(N_CALIBRACION)]
una_ola <- function(g) { o <- olas[olas$grupo == g, ]; o[sample.int(nrow(o), 1L), ] }
elegidas <- do.call(rbind, lapply(grupos, una_ola))
elegidas$uso <- ifelse(elegidas$grupo %in% calibracion, "calibracion", "estudio")
elegidas <- elegidas[order(elegidas$uso, sample.int(nrow(elegidas))), ]
elegidas$paquete <- c(sprintf("C%02d", seq_len(sum(elegidas$uso == "calibracion"))),
                      sprintf("P%03d", seq_len(sum(elegidas$uso == "estudio"))))

# ---- packets ----------------------------------------------------------------------
UMBRAL <- c(SMD = 0.24, RR = 0.02)   # the MIDs of analysis/03-vigilancia.R (SMD; risk difference for RR)
resumen_meta <- function(x, medida) {
  m <- analyse_meta(yi = x$yi, sei = x$sei, ni = x$ni, measure = medida)
  data.frame(k = m$k, participantes = sum(x$ni), estimacion = m$estimate, ic_inf = m$ci_lo, ic_sup = m$ci_hi,
             ip_inf = m$pi_lo, ip_sup = m$pi_hi, i2 = m$i2, tau2 = m$tau2)
}
huellas <- character(0)
escribir <- function(o) {
  e <- ens[ens$grupo == o$grupo, ]
  e <- e[order(e$fecha, e$estudio), ]
  e$rotulo <- sprintf("Study %d", seq_len(nrow(e)))
  base <- e[e$estudio %in% strsplit(o$estudios_base, "|", fixed = TRUE)[[1]], ]
  nuevos <- e[e$estudio %in% strsplit(o$estudios_nuevos, "|", fixed = TRUE)[[1]], ]
  med <- e$medida[1]
  cols <- c("rotulo", "fecha", "yi", "sei", "ni", "alto_riesgo", if (med == "RR") c("e1", "n1", "e0", "n0"))
  paquete <- list(
    paquete = o$paquete, uso = o$uso, medida = med, umbral = unname(UMBRAL[med]),
    comparacion = sub("^[^|]*\\| ", "", o$grupo),
    riesgo_basal = if (med == "RR") sum(base$e0) / sum(base$n0) else NA_real_,
    base = base[cols], nuevos_tamanos = nuevos$ni, nuevos = nuevos[cols],
    resumen_base = resumen_meta(base, med), resumen_actualizado = resumen_meta(rbind(base, nuevos), med)
  )
  ruta <- file.path(salida, "paquetes", paste0(o$paquete, ".rds"))
  saveRDS(paquete, ruta)
  digest(file = ruta, algo = "sha256")
}
elegidas$panel <- "A"
for (i in seq_len(nrow(elegidas))) huellas[elegidas$paquete[i]] <- escribir(elegidas[i, ])

# Panel B: a second set of three raters gets another wave of each study
# meta-analysis that has one, drawn after panel A so panel A is unchanged.
# No rater sees two waves of the same meta-analysis; the two panels do.
otra_ola <- function(g, ya) {
  o <- olas[olas$grupo == g & olas$fecha_ola != ya, ]
  if (!nrow(o)) return(NULL)
  o[sample.int(nrow(o), 1L), ]
}
est_a <- elegidas[elegidas$uso == "estudio", ]
panel_b <- do.call(rbind, lapply(seq_len(nrow(est_a)), function(i) otra_ola(est_a$grupo[i], est_a$fecha_ola[i])))
panel_b <- panel_b[sample.int(nrow(panel_b)), ]
panel_b$uso <- "estudio"; panel_b$panel <- "B"
panel_b$paquete <- sprintf("Q%03d", seq_len(nrow(panel_b)))
for (i in seq_len(nrow(panel_b))) huellas[panel_b$paquete[i]] <- escribir(panel_b[i, ])
elegidas <- rbind(elegidas, panel_b)
# The key that links packets to their sources stays out of git with the packets.
utils::write.csv(elegidas, file.path(salida, "clave-paquetes.csv"), row.names = FALSE)

git <- function(...) tryCatch(system2("git", c(...), stdout = TRUE), error = function(e) "?")
est <- elegidas$uso == "estudio"
registro <- c(
  sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  sprintf("commit: %s", git("rev-parse", "HEAD")),
  sprintf("arbol_con_cambios: %s",
          length(git("status", "--porcelain", "--", "analysis", "R", "src", "inst", "':!analysis/resultados'")) > 0),
  sprintf("semilla: %d", SEMILLA),
  sprintf("metaanalisis_elegibles: %d (olas %d)", length(grupos), nrow(olas)),
  sprintf("paquetes_estudio: %d (panel A %d, panel B %d); paquetes_calibracion: %d", sum(est),
          sum(est & elegidas$panel == "A"), sum(elegidas$panel == "B"), sum(!est)),
  sprintf("por_fuente_estudio: %s", paste(names(table(sub(" \\|.*", "", elegidas$grupo[est]))),
                                          table(sub(" \\|.*", "", elegidas$grupo[est])), sep = "=", collapse = ", ")),
  sprintf("k_base_mediana: %s; k_nuevos_mediana: %s", stats::median(elegidas$k_base[est]), stats::median(elegidas$k_nuevos[est])),
  sprintf("sha256_clave: %s", digest(file = file.path(salida, "clave-paquetes.csv"), algo = "sha256")),
  sprintf("sha256 %s %s", names(huellas), huellas)
)
writeLines(registro, file.path("analysis", "resultados", "evaluadores-paquetes-registro.txt"))
cat(head(registro, 9), sep = "\n")

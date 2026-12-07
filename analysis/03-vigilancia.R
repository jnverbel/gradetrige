# Corre surveil_outcome() (antes de ver efectos nuevos) y audit_grade_update() (después) en cada ola.
# Reglas: analysis/README.md, «Comunes».
suppressPackageStartupMessages(pkgload::load_all(".", quiet = TRUE))
source("analysis/lib-olas.R")

commit <- system2("git", c("rev-parse", "HEAD"), stdout = TRUE)
sucio <- length(system2("git", c("status", "--porcelain", "--", "R", "src", "inst"), stdout = TRUE)) > 0L

config <- list(
  "covid-nma" = list(measure = "RR", mid = c(-0.02, 0.02), direccion = "lower", riesgo = TRUE),
  "metapsy" = list(measure = "SMD", mid = c(-0.24, 0.24), direccion = "higher", riesgo = FALSE)
)

perfil_para <- function(base, cfg) {
  share_alto <- sum(base$ni[base$alto_riesgo]) / sum(base$ni)
  riesgo <- if (cfg$riesgo) sum(base$e0) / sum(base$n0) else NULL
  grade_profile(
    certainty = if (share_alto >= 0.5) "moderate" else "high",
    start_certainty = "high",
    risk_of_bias = if (share_alto >= 0.5) -1L else 0L,
    mid_lower = cfg$mid[1], mid_upper = cfg$mid[2],
    baseline_risk = riesgo, desirable_direction = cfg$direccion
  )
}

meta_de <- function(x, measure) {
  analyse_meta(yi = x$yi, sei = x$sei, ni = x$ni, measure = measure)
}

reglas <- load_grade_rules("default")
for (fuente in names(config)) {
  cfg <- config[[fuente]]
  obj <- readRDS(file.path("analysis/data", paste0(fuente, "-olas.rds")))
  ens <- obj$estudios
  t0 <- Sys.time()
  res <- lapply(seq_len(nrow(obj$olas)), function(i) {
    o <- obj$olas[i, ]
    e <- ens[ens$grupo == o$grupo, ]
    base <- e[e$estudio %in% strsplit(o$estudios_base, "|", fixed = TRUE)[[1]], ]
    nuevos <- e[e$estudio %in% strsplit(o$estudios_nuevos, "|", fixed = TRUE)[[1]], ]
    out <- tryCatch({
      prof <- perfil_para(base, cfg)
      m0 <- meta_de(base, cfg$measure)
      s <- surveil_outcome(m0, n_new = nuevos$ni, profile = prof, rules = reglas, engine = "cpp")
      m1 <- meta_de(rbind(base, nuevos), cfg$measure)
      a <- audit_grade_update(m0, m1, profile = prof, rules = reglas)
      data.frame(
        p_shift = s$prediction$p_statement_change,
        p_ci = s$prediction$p_statistical_ci_change,
        p_mid_ci = prob_cruce_mid(s$projection, cfg$measure, cfg$mid, prof$baseline_risk),
        p_any = s$prediction$p_any_grade_shift,
        veredicto = s$recommendation$editorial_verdict,
        cambio = a$statement_changed,
        certeza_base = a$certainty_baseline, certeza_nueva = a$certainty_updated,
        cambio_ic = as.logical(m1$excludes_threshold != m0$excludes_threshold),
        error = NA_character_
      )
    }, error = function(err) {
      data.frame(p_shift = NA, p_ci = NA, p_mid_ci = NA, p_any = NA, veredicto = NA, cambio = NA,
                 certeza_base = NA, certeza_nueva = NA, cambio_ic = NA,
                 error = conditionMessage(err))
    })
    cbind(o[, c("grupo", "fecha_ola", "k_base", "k_nuevos")],
          n_base = sum(base$ni), n_nuevos = sum(nuevos$ni), out)
  })
  res <- do.call(rbind, res)
  utils::write.csv(res, file.path("analysis/resultados", paste0(fuente, "-olas-resultado.csv")),
                   row.names = FALSE)
  registro <- c(
    sprintf("fuente: %s", fuente),
    sprintf("fecha: %s", format(Sys.time(), tz = "America/Bogota", usetz = TRUE)),
    sprintf("commit: %s%s", commit, if (sucio) " (con cambios sin commitear en R/, src/ o inst/)" else ""),
    sprintf("R: %s", R.version.string),
    sprintf("olas: %d; con error: %d", nrow(res), sum(!is.na(res$error))),
    sprintf("duracion_s: %.1f", as.numeric(difftime(Sys.time(), t0, units = "secs")))
  )
  writeLines(registro, file.path("analysis/resultados", paste0(fuente, "-registro.txt")))
  cat(registro, sep = "\n"); cat("\n")
}

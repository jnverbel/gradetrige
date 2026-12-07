# Expanded external validation across additional clinical conditions, outcomes,
# and effect measures (RR benefit/harm, HR time-to-event, SMD across 18 open
# Metapsy conditions, and multi-discipline Cochrane continuous outcomes).
#
# Usage, from the repository root:
#   Rscript analysis/28-validacion-ampliada.R

suppressPackageStartupMessages({
  pkgload::load_all(".", quiet = TRUE)
  library(readxl)
  library(digest)
})
source("analysis/lib-olas.R")
source("analysis/lib-metricas.R")
set.seed(20261202)
B <- 2000L
reglas <- load_grade_rules("default")
num <- function(x) suppressWarnings(as.numeric(x))

evaluar_olas <- function(ens, olas, measure, mid, direccion, usar_riesgo = FALSE, target = "auto") {
  res <- lapply(seq_len(nrow(olas)), function(i) {
    o <- olas[i, ]
    e <- ens[ens$grupo == o$grupo, ]
    base <- e[e$estudio %in% strsplit(o$estudios_base, "|", fixed = TRUE)[[1]], ]
    nuevos <- e[e$estudio %in% strsplit(o$estudios_nuevos, "|", fixed = TRUE)[[1]], ]
    out <- tryCatch({
      share_alto <- sum(base$ni[base$alto_riesgo]) / sum(base$ni)
      riesgo <- if (usar_riesgo) sum(base$e0) / sum(base$n0) else NULL
      if (!is.null(riesgo) && (!is.finite(riesgo) || riesgo <= 0 || riesgo >= 1)) riesgo <- NULL
      prof <- grade_profile(
        certainty = if (share_alto >= 0.5) "moderate" else "high",
        start_certainty = "high",
        risk_of_bias = if (share_alto >= 0.5) -1L else 0L,
        mid_lower = if (is.null(mid)) NULL else mid[1],
        mid_upper = if (is.null(mid)) NULL else mid[2],
        baseline_risk = riesgo, desirable_direction = direccion
      )
      m0 <- analyse_meta(yi = base$yi, sei = base$sei, ni = base$ni, measure = measure)
      s <- surveil_outcome(m0, n_new = nuevos$ni, profile = prof, rules = reglas, target = target, engine = "cpp")
      m1 <- analyse_meta(yi = c(base$yi, nuevos$yi), sei = c(base$sei, nuevos$sei),
                         ni = c(base$ni, nuevos$ni), measure = measure)
      a <- audit_grade_update(m0, m1, profile = prof, rules = reglas, target = target)
      data.frame(
        grupo = o$grupo, n_base = sum(base$ni), n_nuevos = sum(nuevos$ni),
        k_base = nrow(base), k_nuevos = nrow(nuevos),
        p_shift = s$prediction$p_statement_change,
        p_mid_ci = prob_cruce_mid(s$projection, measure, mid, prof$baseline_risk),
        p_ci = s$prediction$p_statistical_ci_change,
        cambio = as.logical(a$statement_changed),
        stringsAsFactors = FALSE
      )
    }, error = function(err) NULL)
    out
  })
  do.call(rbind, Filter(Negate(is.null), res))
}

resumir_cohorte <- function(df, nombre, disciplina, medida) {
  if (is.null(df) || nrow(df) < 10 || length(unique(df$cambio)) < 2) return(NULL)
  set.seed(20261202)
  df$y <- as.logical(df$cambio)
  df$razon_n <- df$n_nuevos / df$n_base
  df$razon_k <- df$k_nuevos / df$k_base
  f <- function(z) c(
    n = nrow(z), eventos = sum(z$y), prevalencia = mean(z$y),
    auc_gradetrige = auc(z$p_shift, z$y),
    brier = mean((z$p_shift - z$y)^2),
    bss = 1 - mean((z$p_shift - z$y)^2) / (mean(z$y) * (1 - mean(z$y))),
    auc_mid_flip = auc(z$p_mid_ci, z$y),
    auc_ci_flip = auc(z$p_ci, z$y),
    auc_razon_n = auc(z$razon_n, z$y),
    auc_razon_k = auc(z$razon_k, z$y),
    dif_vs_mid_flip = auc(z$p_shift, z$y) - auc(z$p_mid_ci, z$y),
    dif_vs_ci_flip = auc(z$p_shift, z$y) - auc(z$p_ci, z$y),
    dif_vs_razon_n = auc(z$p_shift, z$y) - auc(z$razon_n, z$y)
  )
  t <- ic_cluster(df[c("grupo", "y", "p_shift", "p_mid_ci", "p_ci", "razon_n", "razon_k")], f)
  data.frame(cohorte = nombre, disciplina = disciplina, medida = medida,
             grupos = length(unique(df$grupo)), t, stringsAsFactors = FALSE)
}

tablas <- list()

# ---- A. COVID-NMA additional outcomes (RR improvement, RR adverse events, HR time-to-improvement) ----
cat("A. COVID-NMA additional outcomes...\n")
d_cov <- as.data.frame(read_excel("analysis/data/covid-nma/pharma-final-2023.xlsx", sheet = "Feuil2", guess_max = 5000))
farmacos <- c("Convalescent plasma", "Tocilizumab", "Hydroxychloroquine", "Colchicine", "Ivermectin",
              "Remdesivir", "Methylprednisolone", "Sarilumab", "Favipiravir", "Anakinra", "Molnupiravir")
controles <- c("Placebo", "SC/Placebo", "Standard care", "Standard Care")
nombre_tr <- trimws(d_cov$Treat_Name)
d_cov$fecha <- as.Date(d_cov$Date_Add)

extrae_cov_bin <- function(col_ev, col_rob) {
  d_cov$ev <- num(d_cov[[col_ev]])
  d_cov$den <- num(d_cov$n_Randomized)
  d_cov$ar <- if (col_rob %in% names(d_cov)) d_cov[[col_rob]] %in% "High" else rep(FALSE, nrow(d_cov))
  filas <- list()
  for (fz in farmacos) {
    es_fz <- startsWith(tolower(nombre_tr), tolower(fz)) & !grepl("+", nombre_tr, fixed = TRUE)
    for (id in unique(d_cov$ID_stats[es_fz])) {
      t <- d_cov[d_cov$ID_stats == id & es_fz, ]
      c <- d_cov[d_cov$ID_stats == id & nombre_tr %in% controles, ]
      if (!nrow(c)) next
      e1 <- sum(t$ev); n1 <- sum(t$den); e0 <- sum(c$ev); n0 <- sum(c$den)
      if (anyNA(c(e1, n1, e0, n0)) || n1 <= 0 || n0 <= 0 || e1 > n1 || e0 > n0) next
      if (e1 == 0 && e0 == 0) next
      filas[[length(filas) + 1L]] <- data.frame(
        grupo = fz, estudio = as.character(id), fecha = min(c(t$fecha, c$fecha)),
        e1 = e1, n1 = n1, e0 = e0, n0 = n0, alto_riesgo = any(c(t$ar, c$ar)), stringsAsFactors = FALSE)
    }
  }
  ens <- do.call(rbind, filas)
  cc <- (ens$e1 == 0 | ens$e0 == 0 | ens$e1 == ens$n1 | ens$e0 == ens$n0) * 0.5
  a <- ens$e1 + cc; b <- ens$n1 + 2 * cc; c0 <- ens$e0 + cc; d0 <- ens$n0 + 2 * cc
  ens$yi <- log((a / b) / (c0 / d0))
  ens$sei <- sqrt(1 / a - 1 / b + 1 / c0 - 1 / d0)
  ens$ni <- ens$n1 + ens$n0
  k_g <- table(ens$grupo)
  ens <- ens[ens$grupo %in% names(k_g)[k_g >= 5], ]
  ens$orden <- ens$fecha
  ens
}

ens_imp <- extrae_cov_bin("Clinical_improvement_D28_n", "ROB_6_Clinical_improvement_D28")
res_imp <- evaluar_olas(ens_imp, construir_olas(ens_imp), "RR", c(-0.05, 0.05), "higher", usar_riesgo = TRUE)
tablas[["cov_imp"]] <- resumir_cohorte(res_imp, "covid-nma-clinical-improvement", "Infectious disease (benefit)", "RR")

ens_ae <- extrae_cov_bin("Total_AE", "ROB_6_Adverse_events")
res_ae <- evaluar_olas(ens_ae, construir_olas(ens_ae), "RR", c(-0.05, 0.05), "lower", usar_riesgo = TRUE)
tablas[["cov_ae"]] <- resumir_cohorte(res_ae, "covid-nma-adverse-events", "Infectious disease (safety)", "RR")

# Time-to-clinical-improvement (HR)
d_cov$hr <- num(d_cov$Time_to_clinical_improvement_HR)
d_cov$hr_lo <- num(d_cov$Time_to_clinical_improvement_HR_CI_Lower)
d_cov$hr_hi <- num(d_cov$Time_to_clinical_improvement_HR_CI_Upper)
d_cov$ar_hr <- if ("ROB_6__Time_to_clinical_improvement" %in% names(d_cov)) d_cov$ROB_6__Time_to_clinical_improvement %in% "High" else if ("ROB_6_Time_to_clinical_improvement" %in% names(d_cov)) d_cov$ROB_6_Time_to_clinical_improvement %in% "High" else rep(FALSE, nrow(d_cov))
filas_hr <- list()
for (fz in farmacos) {
  es_fz <- startsWith(tolower(nombre_tr), tolower(fz)) & !grepl("+", nombre_tr, fixed = TRUE)
  for (id in unique(d_cov$ID_stats[es_fz])) {
    t <- d_cov[d_cov$ID_stats == id & es_fz, ]
    c <- d_cov[d_cov$ID_stats == id & nombre_tr %in% controles, ]
    if (!nrow(c)) next
    ok_r <- which(is.finite(t$hr) & is.finite(t$hr_lo) & is.finite(t$hr_hi) &
                    t$hr > 0 & t$hr_lo > 0 & t$hr_hi > t$hr_lo)
    if (!length(ok_r)) next
    r <- t[ok_r[1], ]
    ni <- sum(num(t$n_Randomized), na.rm = TRUE) + sum(num(c$n_Randomized), na.rm = TRUE)
    if (!is.finite(ni) || ni < 10) next
    filas_hr[[length(filas_hr) + 1L]] <- data.frame(
      grupo = fz, estudio = as.character(id), fecha = min(c(t$fecha, c$fecha)),
      yi = log(r$hr), sei = (log(r$hr_hi) - log(r$hr_lo)) / (2 * 1.959964),
      ni = ni, alto_riesgo = isTRUE(r$ar_hr), stringsAsFactors = FALSE)
  }
}
if (length(filas_hr)) {
  ens_hr <- do.call(rbind, filas_hr)
  k_g <- table(ens_hr$grupo)
  ens_hr <- ens_hr[ens_hr$grupo %in% names(k_g)[k_g >= 4], ]
  if (nrow(ens_hr) >= 4) {
    ens_hr$orden <- ens_hr$fecha
    olas_hr <- construir_olas(ens_hr)
    if (nrow(olas_hr) >= 10) {
      res_hr <- evaluar_olas(ens_hr, olas_hr, "HR", NULL, "higher", usar_riesgo = FALSE, target = "null")
      tablas[["cov_hr"]] <- resumir_cohorte(res_hr, "covid-nma-time-to-improvement", "Infectious disease (time-to-event)", "HR")
    }
  }
}

# ---- B. Metapsy multi-condition (18 ODC-By databases, excluding adult depression) ----
cat("B. Metapsy 18 open clinical conditions...\n")
meta_lic <- utils::read.csv("analysis/fuentes/metapsy-bases-commits.csv", stringsAsFactors = FALSE)
abiertas <- meta_lic$repo[meta_lic$licencia == "Open Data Commons Attribution License"]
filas_mp <- list()
for (repo in abiertas) {
  fp <- file.path("analysis/data/metapsy-bases", paste0(repo, ".csv"))
  if (!file.exists(fp)) next
  x <- tryCatch(utils::read.csv2(fp, stringsAsFactors = FALSE), error = function(e) NULL)
  if (is.null(x) || !all(c(".g", ".g_se", "study", "condition_arm1", "condition_arm2") %in% names(x))) next
  if ("time" %in% names(x)) x <- x[tolower(as.character(x$time)) == "post", ]
  g_v <- num(x$.g); se_v <- num(x$.g_se)
  x <- x[is.finite(g_v) & is.finite(se_v) & se_v > 0, ]
  if (!nrow(x)) next
  x$.g <- num(x$.g); x$.g_se <- num(x$.g_se)
  yr <- if ("year" %in% names(x)) num(x$year) else rep(NA_real_, nrow(x))
  falta_y <- is.na(yr)
  if (any(falta_y)) {
    m_y <- regmatches(as.character(x$study[falta_y]), regexpr("(19|20)[0-9]{2}", as.character(x$study[falta_y])))
    yr[falta_y][grepl("(19|20)[0-9]{2}", as.character(x$study[falta_y]))] <- as.numeric(m_y)
  }
  x$yr <- yr
  x <- x[is.finite(x$yr), ]
  if (!nrow(x)) next
  n1 <- if ("n_arm1" %in% names(x)) num(x$n_arm1) else rep(NA_real_, nrow(x))
  n2 <- if ("n_arm2" %in% names(x)) num(x$n_arm2) else rep(NA_real_, nrow(x))
  nt <- n1 + n2
  if (all(is.na(nt)) || anyNA(nt)) {
    r1 <- if ("rand_arm1" %in% names(x)) num(x$rand_arm1) else if ("n_randomized_arm1" %in% names(x)) num(x$n_randomized_arm1) else rep(NA_real_, nrow(x))
    r2 <- if ("rand_arm2" %in% names(x)) num(x$rand_arm2) else if ("n_randomized_arm2" %in% names(x)) num(x$n_randomized_arm2) else rep(NA_real_, nrow(x))
    nt[is.na(nt)] <- (r1 + r2)[is.na(nt)]
  }
  x$n_est <- nt
  x$grupo <- paste(repo, x$condition_arm1, "vs", x$condition_arm2, sep = "::")
  rob_col <- if ("rob" %in% names(x)) tolower(as.character(x$rob)) else rep("", nrow(x))
  x$ar <- rob_col %in% c("high", "0", "1")
  clave <- paste(x$grupo, x$study, sep = "||")
  ens_r <- do.call(rbind, lapply(split(x, clave), function(z) {
    data.frame(grupo = z$grupo[1], estudio = z$study[1], fecha = z$yr[1],
               yi = mean(z$.g), sei = sqrt(mean(z$.g_se^2)),
               ni = suppressWarnings(max(z$n_est, na.rm = TRUE)),
               alto_riesgo = any(z$ar), stringsAsFactors = FALSE)
  }))
  ens_r <- ens_r[is.finite(ens_r$ni) & ens_r$ni >= 2, ]
  k_g <- table(ens_r$grupo)
  ens_r <- ens_r[ens_r$grupo %in% names(k_g)[k_g >= 5], ]
  if (nrow(ens_r)) filas_mp[[repo]] <- ens_r
}
ens_mp_all <- do.call(rbind, filas_mp)
ens_mp_all$orden <- ens_mp_all$fecha
olas_mp_all <- construir_olas(ens_mp_all)
cat(sprintf("  Metapsy multi-condition: %d bases, %d comparisons, %d waves\n",
            length(filas_mp), length(unique(ens_mp_all$grupo)), nrow(olas_mp_all)))
res_mp_all <- evaluar_olas(ens_mp_all, olas_mp_all, "SMD", c(-0.24, 0.24), "higher", usar_riesgo = FALSE)
tablas[["metapsy_multi"]] <- resumir_cohorte(
  res_mp_all,
  sprintf("metapsy-%d-conditions", length(filas_mp)),
  "Multi-condition mental health (PTSD, GAD, OCD, insomnia, psychosis, etc.)",
  "SMD"
)

# ---- C. Cochrane multi-discipline continuous outcomes (SMD, MID +/- 0.20) ----
RT <- normalizePath("../Revtriage", mustWork = FALSE)
if (dir.exists(RT)) {
  cat("C. Cochrane out-of-sample continuous outcomes (SMD, excluding development & feasibility)...\n")
  muestra_viab <- readLines("analysis/exploratorio/muestra-viabilidad-150-revisiones.txt")
  RAIZ_RT <- file.path(RT, "analysis", "data", "cochrane-updates")
  lee <- function(f) { x <- readRDS(file.path(RAIZ_RT, f)); if (is.data.frame(x)) x else x$cases }
  ins <- rbind(lee("out-of-time-cases.rds"), lee("out-of-time-cases-final.rds"))
  ins <- ins[ins$type == "CONT" & ins$set != "development" & !ins$review_id %in% muestra_viab, ]
  e <- new.env(); load(file.path(RT, "analysis", "data", "CDSR.RData"), envir = e)
  snap <- as.data.frame(unclass(e$data), stringsAsFactors = FALSE); rm(e)
  snap <- snap[snap$outcome.flag == "CONT" & snap$id %in% ins$review_id, ]
  snap$clave <- paste(snap$id, snap$comparison.nr, snap$outcome.nr, sep = "|")
  post <- rbind(readRDS(file.path(RAIZ_RT, "later-rows.rds"))$rows,
                readRDS(file.path(RAIZ_RT, "later-rows-final.rds"))$rows)
  post <- post[post$type == "CONT", ]
  post$clave <- paste(post$review_id, post$type, post$comparison, post$outcome, sep = "|")

  smd_de <- function(m1, sd1, n1, m2, sd2, n2) {
    ok <- is.finite(m1) & is.finite(sd1) & is.finite(n1) & is.finite(m2) & is.finite(sd2) & is.finite(n2) &
      sd1 > 0 & sd2 > 0 & n1 >= 2 & n2 >= 2
    if (sum(ok) < 3L) return(NULL)
    es <- metafor::escalc(measure = "SMD", m1i = m1[ok], sd1i = sd1[ok], n1i = n1[ok],
                          m2i = m2[ok], sd2i = sd2[ok], n2i = n2[ok])
    ok2 <- is.finite(es$yi) & is.finite(es$vi) & es$vi > 0
    if (sum(ok2) < 3L) return(NULL)
    data.frame(yi = as.numeric(es$yi[ok2]), sei = sqrt(as.numeric(es$vi[ok2])), ni = (n1[ok] + n2[ok])[ok2])
  }

  res_cc <- lapply(seq_len(nrow(ins)), function(i) {
    cs <- ins[i, ]
    xa <- snap[snap$clave == cs$case_id, ]
    xb <- post[post$clave == cs$later_analysis, ]
    ea <- smd_de(xa$mean1, xa$sd1, xa$total1, xa$mean2, xa$sd2, xa$total2)
    eb <- smd_de(xb$m1, xb$sd1, xb$n1, xb$m2, xb$sd2, xb$n2)
    n_new <- suppressWarnings(as.numeric(strsplit(cs$n_new, ";")[[1]]))
    if (is.null(ea) || is.null(eb) || !length(n_new) || any(!is.finite(n_new) | n_new < 2)) return(NULL)
    tryCatch({
      prof <- grade_profile("high", mid_lower = -0.20, mid_upper = 0.20)
      m0 <- analyse_meta(ea$yi, ea$sei, ni = ea$ni, measure = "SMD")
      s <- surveil_outcome(m0, n_new = n_new, profile = prof, rules = reglas, engine = "cpp")
      m1 <- analyse_meta(eb$yi, eb$sei, ni = eb$ni, measure = "SMD")
      a <- audit_grade_update(m0, m1, profile = prof, rules = reglas)
      data.frame(grupo = cs$review_id, n_base = sum(ea$ni), n_nuevos = sum(n_new),
                 k_base = nrow(ea), k_nuevos = length(n_new),
                 p_shift = s$prediction$p_statement_change,
                 p_mid_ci = prob_cruce_mid(s$projection, "SMD", c(-0.20, 0.20), NULL),
                 p_ci = s$prediction$p_statistical_ci_change,
                 cambio = as.logical(a$statement_changed), stringsAsFactors = FALSE)
    }, error = function(err) NULL)
  })
  res_cc <- do.call(rbind, Filter(Negate(is.null), res_cc))
  cat(sprintf("  Cochrane continuous: %d outcomes from %d reviews\n", nrow(res_cc), length(unique(res_cc$grupo))))
  tablas[["cochrane_cont"]] <- resumir_cohorte(res_cc, "cochrane-continuous-multidiscipline",
                                               "Multi-discipline Cochrane reviews (surgery, cardiology, neurology, etc.)", "SMD")
}

out_tab <- do.call(rbind, Filter(Negate(is.null), tablas))
dir.create("analysis/resultados", showWarnings = FALSE)
utils::write.csv(out_tab, "analysis/resultados/validacion-ampliada-metricas.csv", row.names = FALSE)
git <- function(...) tryCatch(system2("git", c(...), stdout = TRUE), error = function(e) "?")
writeLines(c(
  sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  sprintf("commit: %s", git("rev-parse", "HEAD")),
  sprintf("cohortes: %s", paste(unique(out_tab$cohorte), collapse = ", ")),
  sprintf("sha256_resultados: %s", digest(file = "analysis/resultados/validacion-ampliada-metricas.csv", algo = "sha256"))
), "analysis/resultados/validacion-ampliada-registro.txt")

# Print concise summary
res_view <- out_tab[out_tab$metrica %in% c("n", "eventos", "auc_gradetrige", "bss", "auc_mid_flip", "auc_ci_flip", "dif_vs_mid_flip", "dif_vs_ci_flip"), ]
print(res_view, digits = 3, row.names = FALSE)

# Construye ensayos y olas cronológicas de COVID-NMA (mortalidad a 28 días, RR).
# Reglas: analysis/README.md, sección COVID-NMA.
suppressPackageStartupMessages(library(readxl))
source("analysis/lib-olas.R")

d <- read_excel("analysis/data/covid-nma/pharma-final-2023.xlsx", sheet = "Feuil2", guess_max = 5000)
d <- as.data.frame(d)

num <- function(x) suppressWarnings(as.numeric(x))
farmacos <- c(
  "Convalescent plasma", "Tocilizumab", "Hydroxychloroquine", "Colchicine", "Ivermectin",
  "Remdesivir", "Methylprednisolone", "Sarilumab", "Favipiravir", "Anakinra", "Molnupiravir"
)
controles <- c("Placebo", "SC/Placebo", "Standard care", "Standard Care")

d$eventos <- num(d$All_cause_mortality_events_D28)
d$denom <- num(d$mortality_d28_N)
d$denom[is.na(d$denom)] <- num(d$n_Randomized[is.na(d$denom)])
d$fecha <- as.Date(d$Date_Add)
d$alto_riesgo <- d$ROB_6_mortality_D28 %in% "High"
nombre <- trimws(d$Treat_Name)

filas <- list()
for (fz in farmacos) {
  es_fz <- startsWith(tolower(nombre), tolower(fz)) & !grepl("+", nombre, fixed = TRUE)
  for (id in unique(d$ID_stats[es_fz])) {
    t <- d[d$ID_stats == id & es_fz, ]
    c <- d[d$ID_stats == id & nombre %in% controles, ]
    if (nrow(c) == 0L) next
    e1 <- sum(t$eventos); n1 <- sum(t$denom)
    e0 <- sum(c$eventos); n0 <- sum(c$denom)
    if (anyNA(c(e1, n1, e0, n0)) || n1 <= 0 || n0 <= 0 || e1 > n1 || e0 > n0) next
    if (e1 == 0 && e0 == 0) next
    filas[[length(filas) + 1L]] <- data.frame(
      grupo = fz, estudio = as.character(id), fecha = min(c(t$fecha, c$fecha)),
      e1 = e1, n1 = n1, e0 = e0, n0 = n0,
      alto_riesgo = any(c(t$alto_riesgo, c$alto_riesgo))
    )
  }
}
ens <- do.call(rbind, filas)

cc <- (ens$e1 == 0 | ens$e0 == 0 | ens$e1 == ens$n1 | ens$e0 == ens$n0) * 0.5
a <- ens$e1 + cc; b <- ens$n1 + 2 * cc; c0 <- ens$e0 + cc; d0 <- ens$n0 + 2 * cc
ens$yi <- log((a / b) / (c0 / d0))
ens$sei <- sqrt(1 / a - 1 / b + 1 / c0 - 1 / d0)
ens$ni <- ens$n1 + ens$n0
ens$riesgo_control <- ens$e0 / ens$n0

k_por_grupo <- table(ens$grupo)
ens <- ens[ens$grupo %in% names(k_por_grupo)[k_por_grupo >= 5], ]
ens$orden <- ens$fecha

olas <- construir_olas(ens)
guardar_construccion(ens, olas, "covid-nma")

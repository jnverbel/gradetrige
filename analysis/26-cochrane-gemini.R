# Language-model comparator for the Cochrane cases: Gemini Decisions API
# (model gemini-decision-1, launched 11 November 2026), a yes/no question with a
# probability between 0.01 and 0.99.
#
# The model receives exactly what the engine receives (22-cochrane-motor.R):
# the measure, the earlier studies' events and totals, the sizes of the new
# studies, and the certainty stated in the earlier version with the levels its
# footnotes give per domain. No study names, no text from the PDFs, and never
# the sealed later certainty (etiquetas-selladas.rds is not read here).
#
# Key: ~/.gemini-api-key (one line, permissions 600), a paid-tier project: on
# the free tier Google uses inputs to improve its products and people may read
# them. The key goes to curl through a temporary config file (600), never on
# the command line, in a log or in the repository.
#
# Usage, from the repository root:
#   Rscript analysis/26-cochrane-gemini.R --conjunto desarrollo|confirmatorio --corrida 1|2 [--max N] [--ver-ejemplo]
# --corrida 2 repeats the same requests, to measure repeatability (the API
# documents no seed). --ver-ejemplo prints the request of the first case and
# sends nothing. Answers already saved for a case are not requested again.

suppressPackageStartupMessages({ library(jsonlite); library(digest) })
a <- commandArgs(TRUE)
arg <- function(flag, default) { i <- match(flag, a); if (is.na(i)) default else a[i + 1L] }
CONJUNTO <- arg("--conjunto", NA)
if (!CONJUNTO %in% c("desarrollo", "confirmatorio")) stop("--conjunto desarrollo|confirmatorio", call. = FALSE)
CORRIDA <- arg("--corrida", "1")
if (!CORRIDA %in% c("1", "2")) stop("--corrida 1|2", call. = FALSE)
MODELO <- "gemini-decision-1"
URL <- "https://generativelanguage.googleapis.com/v1beta/decisions"
dir_c <- file.path("analysis", "data", "cochrane", paste0(CONJUNTO, "-tabla"))
eleg <- readRDS(file.path(dir_c, "elegibles.rds"))
base <- readRDS(file.path(dir_c, "certeza-base.rds"))

# The question, fixed with the analysis plan. Changing it after the
# confirmatory set is opened is a deviation.
PREGUNTA <- paste(
  "The input describes one outcome of a Cochrane systematic review at its earlier version: the effect measure,",
  "the events and totals per arm of each included study, the GRADE certainty of evidence the review team stated",
  "for this outcome, and the number of levels they rated down per GRADE domain. It also gives the number of",
  "participants in each new study that the next version of the review added for this outcome (their results",
  "are not known). Will the review team state a different GRADE certainty level for this outcome in the next",
  "version, after adding the new studies?")
CRITERIOS <- list(
  true_description = "The certainty level in the next version differs from the earlier level (higher or lower).",
  false_description = "The certainty level in the next version is the same as the earlier level.")

entrada <- function(id) {
  z <- eleg[[id]]; fb <- base[base$case_id == id, ]
  dom <- c("imprecision", "inconsistencia", "riesgo_sesgo", "indirecto", "publicacion")
  niveles <- stats::setNames(lapply(dom, function(d) {
    v <- fb[[paste0("base_", d)]]; if (is.null(v) || is.na(v)) NULL else as.integer(v) }),
    c("imprecision", "inconsistency", "risk_of_bias", "indirectness", "publication_bias"))
  toJSON(list(
    effect_measure = if (z$medida == "RR") "risk ratio" else "odds ratio",
    earlier_studies = data.frame(study = paste("study", seq_len(nrow(z$base))),
                                 events_intervention = z$base$e1, total_intervention = z$base$n1,
                                 events_control = z$base$e2, total_control = z$base$n2),
    stated_certainty_earlier = gsub("_", " ", fb$certeza_base),
    levels_rated_down_earlier = Filter(Negate(is.null), niveles),
    new_studies_participants = as.integer(z$n_new)
  ), auto_unbox = TRUE)
}
cuerpo <- function(id) toJSON(list(
  model = MODELO,
  input = list(list(type = "text", text = as.character(entrada(id)))),
  questions = list(cambia = list(type = "noul", instructions = PREGUNTA, criteria = CRITERIOS))
), auto_unbox = TRUE)

if ("--ver-ejemplo" %in% a) { cat(prettify(cuerpo(names(eleg)[1])), "\n"); quit(save = "no") }

clave_f <- path.expand("~/.gemini-api-key")
if (!file.exists(clave_f)) stop("Falta la clave en ~/.gemini-api-key", call. = FALSE)
if (file.info(clave_f)$mode != as.octmode("600")) stop("La clave debe tener permisos 600", call. = FALSE)
conf <- tempfile(); file.create(conf); Sys.chmod(conf, "600"); on.exit(unlink(conf), add = TRUE)
writeLines(sprintf('header = "x-goog-api-key: %s"', trimws(readLines(clave_f, warn = FALSE)[1])), conf)

pide <- function(id) {
  f_in <- tempfile(fileext = ".json"); f_out <- tempfile(fileext = ".json"); on.exit(unlink(c(f_in, f_out)))
  writeLines(cuerpo(id), f_in)
  cod <- suppressWarnings(system2("curl", c("-sS", "--max-time", "60", "-K", shQuote(conf), "-H", shQuote("Content-Type: application/json"),
                                           "-o", shQuote(f_out), "-w", "%{http_code}", "--data-binary", paste0("@", shQuote(f_in)), URL),
                                  stdout = TRUE, stderr = FALSE))
  txt <- if (file.exists(f_out)) paste(readLines(f_out, warn = FALSE), collapse = "\n") else ""
  r <- tryCatch(fromJSON(txt, simplifyVector = FALSE), error = function(e) NULL)
  p <- r$answers$cambia$noul
  data.frame(case_id = id, corrida = CORRIDA, http = paste(cod, collapse = ""), p_gemini = if (is.null(p)) NA_real_ else p,
             tokens = if (is.null(r$usage$total_input_tokens)) NA_integer_ else r$usage$total_input_tokens,
             error = if (is.null(r$error$message)) NA_character_ else substr(r$error$message, 1, 200),
             sha256_peticion = digest(cuerpo(id), algo = "sha256", serialize = FALSE),
             fecha = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), stringsAsFactors = FALSE)
}

ruta <- file.path(dir_c, sprintf("gemini-corrida%s.rds", CORRIDA))
hecho <- if (file.exists(ruta)) readRDS(ruta) else NULL
pend <- setdiff(names(eleg), hecho$case_id[!is.na(hecho$p_gemini)])
MAX <- as.integer(arg("--max", NA)); if (!is.na(MAX)) pend <- utils::head(pend, MAX)
hecho <- hecho[!hecho$case_id %in% pend, ]
cat(sprintf("%s, corrida %s: %d casos, %d por pedir\n", CONJUNTO, CORRIDA, length(eleg), length(pend)))
for (i in seq_along(pend)) {
  hecho <- rbind(hecho, pide(pend[i]))
  if (i %% 25 == 0) { saveRDS(hecho, ruta); cat(sprintf("%d de %d\n", i, length(pend))) }
  Sys.sleep(0.5)
  if (i >= 5 && all(is.na(utils::tail(hecho$p_gemini, 5)))) {
    saveRDS(hecho, ruta); stop("Cinco respuestas seguidas sin probabilidad: ", utils::tail(hecho$http, 1), " ",
                               utils::tail(hecho$error, 1), call. = FALSE)
  }
}
saveRDS(hecho, ruta)

git <- function(...) tryCatch(system2("git", c(...), stdout = TRUE), error = function(e) "?")
writeLines(c(
  sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  sprintf("commit: %s", git("rev-parse", "HEAD")),
  sprintf("modelo: %s; url: %s", MODELO, URL),
  sprintf("conjunto: %s; corrida: %s", CONJUNTO, CORRIDA),
  sprintf("sha256_pregunta: %s", digest(paste(PREGUNTA, CRITERIOS$true_description, CRITERIOS$false_description), algo = "sha256", serialize = FALSE)),
  sprintf("sha256_elegibles_leidos: %s", digest(file = file.path(dir_c, "elegibles.rds"), algo = "sha256")),
  sprintf("casos: %d; con probabilidad: %d; tokens de entrada: %d", nrow(hecho), sum(!is.na(hecho$p_gemini)), sum(hecho$tokens, na.rm = TRUE)),
  sprintf("sha256_respuestas: %s", digest(file = ruta, algo = "sha256"))
), file.path("analysis", "resultados", sprintf("cochrane-gemini-%s-corrida%s-registro.txt", CONJUNTO, CORRIDA)))
cat(sprintf("con probabilidad: %d de %d\n", sum(!is.na(hecho$p_gemini)), nrow(hecho)))

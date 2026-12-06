# Cochrane full text: download the PDF of both versions of every update pair,
# through Wiley's text-and-data-mining API, for reading the authors' summary
# of findings tables (certainty and reasons per outcome).
#
# Token: ~/.wiley-tdm-token (one line, permissions 600). Never in the repository.
# PDFs go to analysis/data/cochrane/pdf/ (git-ignored) and are never redistributed.
# Pace: one request every 10 seconds, under Wiley's limit of 60 per 10 minutes.
# Nothing from the PDFs is printed here; this script only downloads.
#
# Usage, from the repository root:
#   Rscript analysis/24-cochrane-pdf.R --prueba [--doi 10.1002/14651858.CD006219.pub4]
#   Rscript analysis/24-cochrane-pdf.R --conjunto desarrollo|confirmatorio [--revtriage ../Revtriage]
#     [--reconstruida | --pares-pdf] [--staleness ../Staleness/corpus/data]
# --pares-pdf downloads both versions of the "pdf" origin pairs
# (lib-cochrane-pares-pdf.R); status file suffix -pares-pdf.
# --reconstruida also downloads both versions of the "reconstruida" cases
# (lib-cochrane-reconstruida.R); its status file gets the suffix -reconstruida.
# Already downloaded files are skipped, so a stopped run can be resumed.

a <- commandArgs(TRUE)
arg <- function(flag, default) { i <- match(flag, a); if (is.na(i)) default else a[i + 1L] }
token_f <- path.expand("~/.wiley-tdm-token")
if (!file.exists(token_f)) stop("Falta el token en ~/.wiley-tdm-token", call. = FALSE)
if (file.info(token_f)$mode != as.octmode("600")) stop("El token debe tener permisos 600", call. = FALSE)
TOKEN <- trimws(readLines(token_f, warn = FALSE)[1])
dir_pdf <- file.path("analysis", "data", "cochrane", "pdf")
dir.create(dir_pdf, recursive = TRUE, showWarnings = FALSE)

doi_de <- function(review, version) sprintf("10.1002/14651858.%s%s", review, ifelse(version > 1, paste0(".pub", version), ""))

# Returns "ok", "existe" or the failure (HTTP status or message); never the content.
baja <- function(doi) {
  destino <- file.path(dir_pdf, paste0(sub("^10\\.1002/14651858\\.", "", doi), ".pdf"))
  if (file.exists(destino) && file.size(destino) > 0) return("existe")
  url <- paste0("https://api.wiley.com/onlinelibrary/tdm/v1/articles/", utils::URLencode(doi, reserved = TRUE))
  tmp <- paste0(destino, ".parcial")
  r <- tryCatch(utils::download.file(url, tmp, method = "libcurl", mode = "wb", quiet = TRUE,
                                     headers = c("Wiley-TDM-Client-Token" = TOKEN)),
                error = function(e) e, warning = function(w) w)
  if (inherits(r, "condition")) {   # the message carries the HTTP status, never the token
    unlink(tmp); m <- regmatches(conditionMessage(r), regexpr("[0-9]{3}", conditionMessage(r)))
    return(if (length(m)) paste("HTTP", m) else "error de red")
  }
  if (file.exists(tmp) && identical(readBin(tmp, "raw", 4L), charToRaw("%PDF"))) { file.rename(tmp, destino); return("ok") }
  unlink(tmp)
  "HTTP 200 (no es PDF)"
}

if ("--prueba" %in% a) {
  doi <- arg("--doi", "10.1002/14651858.CD006219.pub4")
  cat(doi, ":", baja(doi), "\n")
  quit(save = "no")
}

CONJUNTO <- arg("--conjunto", NA)
if (!CONJUNTO %in% c("desarrollo", "confirmatorio")) stop("--conjunto desarrollo|confirmatorio", call. = FALSE)
RT <- normalizePath(arg("--revtriage", "../Revtriage"))
lee <- function(f) { x <- readRDS(file.path(RT, "analysis", "data", "cochrane-updates", f)); if (is.data.frame(x)) x else x$cases }
muestra_viab <- readLines("analysis/exploratorio/muestra-viabilidad-150-revisiones.txt")
ver_ins <- rbind(read.csv(file.path(RT, "analysis", "out-of-time-sample.csv")),
                 read.csv(file.path(RT, "analysis", "out-of-time-sample-final.csv")))
ins <- rbind(lee("out-of-time-cases.rds"), lee("out-of-time-cases-final.rds"))
ins$ver_a <- ver_ins$base_version[match(ins$review_id, ver_ins$review_id)]
ins$ver_b <- ver_ins$later_version[match(ins$review_id, ver_ins$review_id)]
p19 <- rbind(lee("post-2019-cases-development.rds"), lee("post-2019-cases-sealed.rds"))
p19$ver_a <- p19$from_version; p19$ver_b <- p19$to_version
casos <- rbind(ins[c("review_id", "set", "ver_a", "ver_b")], p19[c("review_id", "set", "ver_a", "ver_b")])
casos <- if (CONJUNTO == "desarrollo") casos[casos$set == "development", ] else
  casos[casos$set != "development" & !casos$review_id %in% muestra_viab, ]
REC <- "--reconstruida" %in% a
if (REC) {
  source("analysis/lib-cochrane-reconstruida.R")
  cr <- casos_reconstruidos(RT, normalizePath(arg("--staleness", "../Staleness/corpus/data")))$casos
  cr <- if (CONJUNTO == "desarrollo") cr[cr$set == "development", ] else
    cr[cr$set != "development" & !cr$review_id %in% muestra_viab, ]
  casos <- cr[c("review_id", "set", "ver_a", "ver_b")]
}
PP <- "--pares-pdf" %in% a
if (PP) {
  source("analysis/lib-cochrane-pares-pdf.R")
  pp <- pares_pdf(RT, normalizePath(arg("--staleness", "../Staleness/corpus/data")))
  pp <- if (CONJUNTO == "desarrollo") pp[pp$set == "development", ] else
    pp[pp$set != "development" & !pp$review_id %in% muestra_viab, ]
  casos <- pp[c("review_id", "set", "ver_a", "ver_b")]
}
v <- unique(rbind(data.frame(r = casos$review_id, v = casos$ver_a), data.frame(r = casos$review_id, v = casos$ver_b)))
dois <- sort(unique(doi_de(v$r, v$v)))
cat(sprintf("conjunto %s: %d versiones de %d revisiones\n", CONJUNTO, length(dois), length(unique(v$r))))

estado <- character(0)
for (i in seq_along(dois)) {
  estado[dois[i]] <- baja(dois[i])
  if (estado[dois[i]] != "existe") Sys.sleep(10)
  if (i %% 25 == 0) cat(sprintf("%d de %d\n", i, length(dois)))
  if (sum(grepl("^HTTP 40[13]", estado)) >= 5 && !any(estado %in% c("ok", "existe")))
    stop("Cinco rechazos seguidos sin ninguna descarga: revisar el token o el acceso", call. = FALSE)
}
utils::write.csv(data.frame(doi = names(estado), estado = unname(estado)),
                 file.path(dir_pdf, sprintf("estado-%s%s.csv", CONJUNTO, if (REC) "-reconstruida" else if (PP) "-pares-pdf" else "")), row.names = FALSE)
print(table(estado))

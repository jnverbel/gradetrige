# Descarga las fuentes abiertas a analysis/data/ (ignorada por git) y comprueba sus sumas.
dir.create("analysis/data/covid-nma", recursive = TRUE, showWarnings = FALSE)
dir.create("analysis/data/metapsy", recursive = TRUE, showWarnings = FALSE)

fuentes <- list(
  list(
    url = "https://zenodo.org/api/records/14965887/files/COVID-NMA%20Database%20-%20SR%20Pharmacological%20interventions%20Final%202023%20.xlsx/content",
    destino = "analysis/data/covid-nma/pharma-final-2023.xlsx",
    algoritmo = "md5", suma = "2613b99e40ec7cdd9cf09b6405c34d58"
  ),
  list(
    url = "https://raw.githubusercontent.com/metapsy-project/data-depression-psyctr/24.0.2/data.csv",
    destino = "analysis/data/metapsy/data.csv",
    algoritmo = "sha256", suma = "4695dcf3fb9e8852411ac53aedf592d697743b9bc081569abbe59eefd587d98d"
  )
)

suma_archivo <- function(ruta, algoritmo) {
  if (algoritmo == "md5") return(unname(tools::md5sum(ruta)))
  out <- system2("shasum", c("-a", "256", shQuote(ruta)), stdout = TRUE)
  strsplit(out, " ")[[1]][1]
}

for (f in fuentes) {
  if (!file.exists(f$destino)) {
    utils::download.file(f$url, f$destino, mode = "wb", quiet = TRUE)
  }
  obtenida <- suma_archivo(f$destino, f$algoritmo)
  if (!identical(obtenida, f$suma)) {
    stop(sprintf("La suma de %s no coincide: %s (esperada %s).", f$destino, obtenida, f$suma))
  }
  cat(sprintf("OK %s (%s %s)\n", f$destino, f$algoritmo, obtenida))
}

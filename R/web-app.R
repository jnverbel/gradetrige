#' Locate or Open the Zero-Install Local Web Interface
#'
#' Returns the file path to the bundled zero-install, browser-only web
#' application (`inst/app/index.html`) that runs completely locally in the
#' user's browser without transmitting study data to any server.
#'
#' @param open Logical scalar (default `interactive()`): when `TRUE`, opens the
#'   application in the default web browser via [utils::browseURL()].
#'
#' @return Invisibly, the normalised path to `index.html`.
#' @export
launch_web_app <- function(open = interactive()) {
  open <- check_logical_scalar(open, "open")
  path <- system.file("app", "index.html", package = "gradetrige")
  if (!nzchar(path) || !file.exists(path)) {
    stop("Bundled web application `inst/app/index.html` was not found.",
         call. = FALSE)
  }
  if (open) {
    utils::browseURL(path)
  }
  invisible(path)
}

#' Render an Auditable Editorial Triage Report via Quarto
#'
#' Renders a `"gradetrige_surveillance"` or `"gradetrige_audit"` object into a
#' committee-ready document (`HTML`, Word `.docx`, or `PDF`) using the bundled
#' parameterized Quarto template (`inst/templates/triage-report.qmd`). The
#' generated document contains the executive traffic-light verdict, separated
#' statistical prediction and non-automatic editorial recommendation,
#' applicability alerts, deterministic rule trace, printable qualitative human
#' checklist, and SHA-256 audit fingerprint. Requires the Quarto CLI and the
#' suggested packages `knitr` and `rmarkdown`, which Quarto uses to run R code.
#'
#' @param result A `"gradetrige_surveillance"` or `"gradetrige_audit"` object.
#' @param output_file Path for the rendered output file. Its extension should
#'   match `format` (`.html`, `.docx`, or `.pdf`).
#' @param format Output format: `"html"` (default), `"docx"`, or `"pdf"`.
#' @param lang Optional language override (`"en"` or `"es"`); defaults to
#'   `result$lang`.
#' @param quiet Logical scalar (default `TRUE`): suppress Quarto console output.
#'
#' @return Invisibly, a list of class `"gradetrige_report"` with `path`,
#'   `format`, `lang`, and `sha256`.
#' @export
render_triage_report <- function(result,
                                 output_file,
                                 format = c("html", "docx", "pdf"),
                                 lang = NULL,
                                 quiet = TRUE) {
  if (!inherits(result, "gradetrige_surveillance") && !inherits(result, "gradetrige_audit")) {
    stop("`result` must be a `gradetrige_surveillance` or `gradetrige_audit` object.",
         call. = FALSE)
  }
  format <- match.arg(format)
  quiet <- check_logical_scalar(quiet, "quiet")
  if (!is.character(output_file) || length(output_file) != 1L || is.na(output_file) || !nzchar(output_file)) {
    stop("`output_file` must be a non-empty file path.", call. = FALSE)
  }
  lang <- if (is.null(lang)) result$lang else match.arg(lang, c("en", "es"))

  quarto_bin <- Sys.which("quarto")
  if (!nzchar(quarto_bin)) {
    stop(
      "Quarto CLI (`quarto`) was not found on PATH. Install Quarto (https://quarto.org) or use `export_editorial_bundle()` for a zero-dependency Markdown/JSON/CSV dossier.",
      call. = FALSE
    )
  }

  missing_pkgs <- missing_report_packages()
  if (length(missing_pkgs) > 0L) {
    stop(
      sprintf("Rendering the report requires the R package(s) %s. Install them or use `export_editorial_bundle()` for a zero-dependency Markdown/JSON/CSV dossier.",
              paste0("`", missing_pkgs, "`", collapse = " and ")),
      call. = FALSE
    )
  }

  tpl <- system.file("templates", "triage-report.qmd", package = "gradetrige")
  if (!nzchar(tpl) || !file.exists(tpl)) {
    stop("Bundled Quarto template `inst/templates/triage-report.qmd` was not found.",
         call. = FALSE)
  }

  work_dir <- tempfile("gradetrige_qmd_")
  dir.create(work_dir, recursive = TRUE)
  on.exit(unlink(work_dir, recursive = TRUE), add = TRUE)

  qmd_copy <- file.path(work_dir, "triage-report.qmd")
  rds_path <- file.path(work_dir, "result.rds")
  file.copy(tpl, qmd_copy, overwrite = TRUE)
  saveRDS(result, rds_path)

  out_dir <- dirname(output_file)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_abs <- file.path(normalizePath(out_dir, mustWork = TRUE), basename(output_file))
  out_name <- basename(out_abs)
  quarto_fmt <- if (identical(format, "pdf")) "typst" else format

  args <- c(
    "render", "triage-report.qmd",
    "--to", quarto_fmt,
    "--output", out_name,
    "-P", paste0("result_rds:", rds_path),
    "-P", paste0("lang:", lang)
  )
  if (quiet) args <- c(args, "--quiet")

  old_wd <- setwd(work_dir)
  on.exit(setwd(old_wd), add = TRUE)
  old_r_tests <- Sys.getenv("R_TESTS", unset = NA_character_)
  if (!is.na(old_r_tests)) {
    Sys.unsetenv("R_TESTS")
    on.exit(Sys.setenv(R_TESTS = old_r_tests), add = TRUE)
  }
  out_log <- system2(quarto_bin, args = args, stdout = TRUE, stderr = TRUE)
  status <- attr(out_log, "status")
  if (is.null(status)) status <- 0L
  if (!quiet && length(out_log) > 0L) cat(paste(out_log, collapse = "\n"), "\n")
  rendered_tmp <- file.path(work_dir, out_name)
  if (!identical(as.integer(status), 0L) || !file.exists(rendered_tmp)) {
    tail_msg <- if (length(out_log) > 0L) paste(utils::tail(out_log, 6L), collapse = "\n") else ""
    stop(sprintf("Quarto failed to render `%s` (exit status %s).\n%s",
                 format, status, tail_msg),
         call. = FALSE)
  }

  ok_cp <- file.copy(rendered_tmp, out_abs, overwrite = TRUE)
  if (!isTRUE(ok_cp)) {
    stop(sprintf("Failed to copy rendered report to '%s'.", out_abs), call. = FALSE)
  }

  invisible(structure(
    list(
      path = out_abs,
      format = format,
      lang = lang,
      sha256 = sha256_digest(out_abs, file = TRUE)
    ),
    class = "gradetrige_report"
  ))
}

# Without `rmarkdown`, Quarto exits with status 1 and, under `--quiet`, no message.
missing_report_packages <- function() {
  pkgs <- c("knitr", "rmarkdown")
  pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
}

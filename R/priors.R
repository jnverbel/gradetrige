#' Empirical Cochrane Priors for Pre-Extraction Quadrature
#'
#' Returns the frozen empirical hyperparameters governing between-study
#' heterogeneity uncertainty, signal-to-noise shrinkage, and discordant-tail
#' inflation in [project_update()] and [p_status_change()]. These parameters
#' were estimated once on the development split of Cochrane meta-analyses
#' compiled by Schwab, Kreiliger and Held (2021) <doi:10.1136/bmjopen-2020-045942>
#' and are kept fixed with no fitting to downstream updating or GRADE outcomes:
#'
#' * `i2_beta`: shape parameters of a Beta prior on the true proportion of
#'   between-study variance, combined with the gamma approximation to Cochran's
#'   `Q` likelihood of Biggerstaff and Tweedie (1997)
#'   <doi:10.1002/(SICI)1097-0258(19970415)16:7<753::AID-SIM494>3.0.CO;2-G>.
#' * `snr_mix`: zero-mean three-component normal mixture prior (`p`, `s2`) on
#'   the pooled signal-to-noise ratio in the manner of van Zwet, Schwab and
#'   Senn (2021) <doi:10.1002/sim.9173>, shrinking future study expectations
#'   towards the null.
#' * `discordant`: mixture share and scale factor representing occasional
#'   discordant new evidence.
#'
#' @param outcome `"binary"` for binary effect measures analysed on the log
#'   scale (or risk differences) or `"other"` for continuous and generic
#'   inverse-variance outcomes.
#'
#' @return A list with components `i2_beta`, `snr_mix`, and `discordant`.
#' @export
#'
#' @examples
#' surveillance_priors("binary")
surveillance_priors <- function(outcome = c("binary", "other")) {
  outcome <- match.arg(outcome)
  discordant <- c(share = 0.02028628539, scale = 4.92833513695)
  switch(outcome,
    binary = list(
      i2_beta = c(1.102619556, 3.049364878),
      snr_mix = list(
        p = c(0.48342309746, 0.46777942357, 0.04879747896),
        s2 = c(0.4973699389, 6.6303479816, 44.7130776648)
      ),
      discordant = discordant
    ),
    other = list(
      i2_beta = c(1.225823642, 1.178202813),
      snr_mix = list(
        p = c(0.758111930609, 0.238155202439, 0.003732866952),
        s2 = c(3.768965958, 18.974195961, 252.082413556)
      ),
      discordant = discordant
    )
  )
}

check_surveillance_priors <- function(priors) {
  ok <- is.list(priors) &&
    is.numeric(priors$i2_beta) && length(priors$i2_beta) == 2L &&
    all(is.finite(priors$i2_beta)) && all(priors$i2_beta > 0) &&
    is.list(priors$snr_mix) && is.numeric(priors$snr_mix$p) &&
    is.numeric(priors$snr_mix$s2) &&
    length(priors$snr_mix$p) == length(priors$snr_mix$s2) &&
    length(priors$snr_mix$p) >= 1L &&
    all(is.finite(priors$snr_mix$p)) && all(priors$snr_mix$p >= 0) &&
    abs(sum(priors$snr_mix$p) - 1) < 1e-6 &&
    all(is.finite(priors$snr_mix$s2)) && all(priors$snr_mix$s2 > 0) &&
    is.numeric(priors$discordant) && length(priors$discordant) == 2L &&
    all(is.finite(priors$discordant)) &&
    priors$discordant[[1]] >= 0 && priors$discordant[[1]] < 1 &&
    priors$discordant[[2]] >= 1
  if (!ok) {
    stop("`priors` must have the structure returned by `surveillance_priors()`.",
         call. = FALSE)
  }
  priors
}

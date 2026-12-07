# gradetrige

<!-- badges: start -->
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Preprint](https://img.shields.io/badge/Preprint-10.5281%2Fzenodo.24933538-blue.svg)](https://doi.org/10.5281/zenodo.24933538)
<!-- badges: end -->

`gradetrige` implements **dual-phase evidence surveillance** for systematic
reviews and clinical practice guidelines, uniting pre-extraction statistical
projection under restricted maximum likelihood (REML) and Cochrane's
Hartung-Knapp-Sidik-Jonkman (HKSJ) decision tree with a deterministic
operationalisation of GRADE Working Group guidance. Some rules follow the
guidance literally; others turn a "consider" into an automatic step or add
thresholds that the guidance leaves to the review team. The table in
[`docs/2026-12-02-reglas-del-motor-frente-a-las-guias.md`](docs/2026-12-02-reglas-del-motor-frente-a-las-guias.md)
separates the three cases rule by rule.

## Why `gradetrige` exists

Prior empirical evaluations across Cochrane systematic review updates
established two findings:

1. **Statistical significance flips can be predicted before data extraction**
   from an existing forest plot and the participant sample sizes of candidate
   studies, using deterministic quadrature over REML and HKSJ without Monte
   Carlo simulation (`revtriage`).
2. **Statistical significance flips alone do not predict whether clinical
   conclusions change** (`staleness` and `revtriage`), because modern systematic
   review conclusions combine **effect magnitude** relative to a minimal
   important difference (MID) with **GRADE certainty of evidence** (`high`,
   `moderate`, `low`, `very_low`). Large new trials frequently upgrade GRADE
   certainty by resolving imprecision without crossing the null, whereas
   discordant trials can trigger inconsistency downgrades via widened prediction
   intervals while the pooled confidence interval still excludes zero.

`gradetrige` bridges both worlds with zero reliance on large language models,
guaranteeing deterministic reproducibility and a cryptographic SHA-256 audit
trail:

- **Phase 1 (C++ / Rcpp quadrature core with pure-R fallback for WebR):**
  finds the global maximiser of the restricted log-likelihood via scale-free
  bracketing and Illinois regula falsi at every quadrature node, propagating
  updated pooled estimates, HKSJ / Cochrane decision-tree confidence intervals,
  prediction intervals, $I^2$, and random-effects study weight shares.
- **Phase 2 (Deterministic GRADE & Santesso rule engine):** evaluates a
  deterministic operationalisation of Core GRADE 2 & 3 (Guyatt et al., 2025),
  GRADE Guidance 34 & 35 (Zeng et al., 2022; Schünemann et al., 2022) and
  GRADE Guidelines 26 informative statements (Santesso et al., 2020), plus
  risk-of-bias bounds that dilute the baseline risk-of-bias penalty by the
  random-effects weight share of new studies and round it to whole GRADE
  levels (inspired by CINeMA, which uses a network contribution matrix
  instead). It runs either on observed updates (`audit_grade_update()`) or
  across every quadrature node before data extraction (`surveil_outcome()`).

### Rule choices the user should review

- **Moderate and large effects.** GRADE 26 leaves these thresholds to the
  review team or decision makers. Supply them with `magnitude_moderate` and
  `magnitude_large` in `grade_profile()`; otherwise the rule profile's
  `magnitude_mid_multipliers` (2.5 and 5 times the MID) are used and the
  results list the assumption in `$prediction$assumptions$warnings` and
  `$applicability$assumption_flags`.
- **Inconsistency.** `inconsistency$method` in the rule YAML selects `"i2_pi"`
  (default: fixed I2 thresholds plus prediction-interval position) or
  `"core_grade3"` (Core GRADE 3 forest-plot criteria: non-overlapping
  intervals and point estimates on opposite sides of the threshold). The
  second needs study-level effects and is therefore available in
  `rate_grade_outcome()` and `audit_grade_update()`, not in
  `surveil_outcome()`.
- **Ratio measures without baseline risk.** The relative thresholds in
  `magnitude_ratio_fallback` (RR 0.80 and 0.50) have no source in the
  guidance; supply `baseline_risk` and an MID instead.

## Installation

### Requirements

- R (>= 4.2) and a standard C++17/C++20 toolchain (`Xcode Command Line Tools`
  on macOS, `Rtools` on Windows, or `g++`/`clang++` on Linux).
- Runtime package imports: `Rcpp`, `rlang`, `stats`, and `yaml`.
- Optional packages (`Suggests`): `xml2` (for legacy `.rm5` XML files),
  `jsonlite` (for JSON Summary-of-Findings imports), `knitr` and `rmarkdown`
  (with the Quarto CLI, for `render_triage_report()`), `metafor`, and `meta`.

```r
# Local development installation from the repository root:
# R CMD INSTALL .
```

## Usage

### 1. Pre-extraction surveillance (only sample sizes `n_new` known)

```r
library(gradetrige)

base <- analyse_meta(
  yi  = c(-0.42, -0.10, -0.35, 0.05, -0.28),
  sei = c(0.21, 0.18, 0.30, 0.25, 0.16),
  ni  = c(180, 240, 90, 130, 310),
  measure = "RR"
)

prof <- grade_profile(
  certainty = "low",
  risk_of_bias = -1L,
  imprecision = -1L,
  baseline_risk = 0.15,
  mid_lower = -0.01,
  mid_upper = 0.01
)

surveil_outcome(
  baseline = base,
  n_new = c(600, 750),
  profile = prof,
  rules = load_grade_rules("default"),
  lang = "en"
)
```

### 2. Post-extraction GRADE audit (new study effects extracted)

```r
upd <- analyse_meta(
  yi  = c(-0.42, -0.10, -0.35, 0.05, -0.28, -0.36, -0.31),
  sei = c(0.21, 0.18, 0.30, 0.25, 0.16, 0.09, 0.10),
  ni  = c(180, 240, 90, 130, 310, 600, 750),
  measure = "RR"
)

audit_grade_update(base, upd, profile = prof, lang = "en")
```

### 3. Native RevMan, GRADEpro, `metafor`, and portfolio workflows

- `validate_inputs()`: pre-flight clinical validation catching zero cells,
  double-zero studies, missing standard errors, mixed effect measures, and
  small study counts (`K < 3`) in English or Spanish.
- `read_revman_data()` and `export_revman_data()`: bidirectional RevMan Web
  (`.zip`, `.csv`) and RevMan 5 (`.rm5` XML) import/export with SHA-256
  fingerprinting and explicit field-loss guards (`on_loss = "error"` or
  `"declare"`).
- `read_grade_sof()`, `export_grade_sof()`, and `write_grade_sof_template()`:
  bidirectional GRADEpro GDT (CSV) and MAGICapp (JSON) Summary-of-Findings
  import/export.
- `export_editorial_bundle()`: writes a portable editorial dossier
  (`editorial-report.md`, `gradepro-sof.csv`, `magicapp-sof.json`, and a
  SHA-256 `manifest.json`) separating statistical predictions and assumptions
  from non-automatic editorial recommendations and the human qualitative
  checklist.
- `render_triage_report()`: renders committee-ready `HTML`, Word (`.docx`), or
  `PDF` reports using the bundled parameterized Quarto template.
- `launch_web_app()`: opens the bundled zero-install, browser-only web
  interface (`inst/app/index.html` + `inst/app/engine.js`, targeting Baseline
  Widely available browsers) running the exact 45,450-node REML/HKSJ quadrature
  and GRADE rules inside a `Web Worker` (`< 1e-8` parity with C++).
- `reference_benchmark_cases()` and `evaluate_reference_benchmark()`: public
  anonymised reference benchmark verifying Core GRADE 2/3 gates, qualitative
  overrides, and `[LIMITED_APPLICABILITY]` domain guards across both C++ and
  pure-R engines.
- `as_gradetrige()`: adapts `metafor` (`rma.uni`) and `meta` (`metagen`,
  `metabin`, `metacont`) fits directly.
- `triage_portfolio()` and `triage_portfolio_manifest()`: batch surveillance
  across multi-outcome portfolios, folders of RevMan exports, or JSON/CSV
  manifests with per-review error isolation.
- `handle_triage_single()` and `handle_triage_portfolio()`: JSON request
  handlers backing the bundled `plumber` REST API (`inst/api/plumber.R`) and
  container image (`Dockerfile`) for machine-to-machine integration.
- `watch_evidence()`: decoupled satellite connector querying open registries
  (OpenAlex, Crossref, ClinicalTrials.gov) by DOI or PICO to surface newly
  registered or published trials and enrolment sizes.
- `log_human_decision()`, `evaluate_shadow_mode()`, and
  `calibrate_shadow_thresholds()`: prospective shadow-mode logging, calibration
  curves, and threshold tuning against human editorial committees.

## Verification and Testing

Run the full verification suite from the repository root:

```bash
Rscript -e 'roxygen2::roxygenise(); sp <- spelling::spell_check_package(); stopifnot(nrow(sp) == 0)'
Rscript -e 'testthat::test_local(".", reporter = "summary", stop_on_failure = TRUE)'
R CMD build . && R CMD check --as-cran --no-manual gradetrige_*.tar.gz
```

## Repository Structure

- `R/`: R interface, deterministic Core GRADE rule engine, RevMan/GRADEpro
  importers, pure-R WebR fallback, validation, portfolio, and shadow-mode tools.
- `src/`: C++ global REML solver, deterministic quadrature kernel, and native
  FIPS 180-4 SHA-256 implementation.
- `inst/rules/`: institutional YAML GRADE threshold profiles (`default`, `who`,
  `oncology`, `cardiology`).
- `man/`: `roxygen2` reference documentation.
- `tests/testthat/`: numerical parity against `metafor`, algebraic property
  tests, adversarial edge cases, and mutation tests.
- `docs/`: architectural specifications and non-technical clinical guides.
- `analysis/`: reproducible retrospective validation on open data (COVID-NMA
  and Metapsy) and human-truth validations (Cochrane Summary-of-Findings
  tables and BMJ living network meta-analysis). Downloads are checksum-verified
  into the git-ignored `analysis/data/`; results and run logs are kept in
  `analysis/resultados/`. Run the numbered scripts from the repository root, as
  described in [`analysis/README.md`](analysis/README.md).

## Further Documentation

- [`docs/2026-12-02-borrador-manuscrito-gradetrige.md`](docs/2026-12-02-borrador-manuscrito-gradetrige.md):
  source text of the preprint (in English).
- [`docs/2026-12-02-especificacion-transicion-y-blindaje.md`](docs/2026-12-02-especificacion-transicion-y-blindaje.md):
  clinical transition specification and methodological quality protocol.
- [`docs/2026-12-02-guia-editores-3-minutos.md`](docs/2026-12-02-guia-editores-3-minutos.md):
  non-technical clinical and editorial quick-start guide (in Spanish).
- [`docs/2026-12-02-piloto-retrospectivo-covid-nma.md`](docs/2026-12-02-piloto-retrospectivo-covid-nma.md):
  initial COVID-NMA retrospective pilot note (in Spanish; superseded by the
  reproducible analysis).
- [`docs/2026-12-02-piloto-retrospectivo-metapsy-smd.md`](docs/2026-12-02-piloto-retrospectivo-metapsy-smd.md):
  initial Metapsy retrospective pilot note (in Spanish; superseded by the
  reproducible analysis).
- [`docs/2026-12-02-protocolo-piloto-clinico.md`](docs/2026-12-02-protocolo-piloto-clinico.md):
  prospective and retrospective shadow-mode clinical pilot protocol (in Spanish).
- [`docs/2026-12-02-protocolo-validacion-verdad-humana.md`](docs/2026-12-02-protocolo-validacion-verdad-humana.md):
  human-truth validation protocol for Cochrane and BMJ living NMA.
- [`docs/2026-12-02-reglas-del-motor-frente-a-las-guias.md`](docs/2026-12-02-reglas-del-motor-frente-a-las-guias.md):
  rule-by-rule comparison of the engine with the GRADE guidance, marking
  literal rules, operationalised judgements and own decisions (in Spanish).
- [`docs/2026-12-02-reproduccion-validacion-retrospectiva.md`](docs/2026-12-02-reproduccion-validacion-retrospectiva.md):
  reproduction of the retrospective validation from `analysis/` (in Spanish).
- [`docs/2026-12-03-borrador-correo-metapsy.md`](docs/2026-12-03-borrador-correo-metapsy.md):
  draft licence inquiry for seven Metapsy databases without a licence file.
- [`docs/2026-12-03-protocolo-evaluadores-humanos.md`](docs/2026-12-03-protocolo-evaluadores-humanos.md):
  blinded human-rater study protocol (prepared; not executed).
- [`docs/2026-12-04-revision-acuerdo-y-prediccion-grade.md`](docs/2026-12-04-revision-acuerdo-y-prediccion-grade.md):
  literature review of agreement between GRADE raters, automated GRADE tools
  and prediction of changes in certainty (in Spanish).
- [`docs/2026-12-05-plan-confirmatorio-cochrane-tablas.md`](docs/2026-12-05-plan-confirmatorio-cochrane-tablas.md):
  confirmatory analysis plan and Amendment 1 (four-origin PDF extension) for
  the Cochrane Summary-of-Findings validation (in Spanish).
- [`docs/2026-12-06-trabajos-competidores.md`](docs/2026-12-06-trabajos-competidores.md):
  search for competing and related work, and how the project differs (in
  Spanish).
- [`docs/2026-12-05-evaluacion-objetivo-y-aporte-gradetrige.html`](docs/2026-12-05-evaluacion-objetivo-y-aporte-gradetrige.html):
  historical self-assessment of goals versus results, superseded by the
  manuscript (in Spanish).

## Citation

The method and its evaluation are described in a preprint (not peer reviewed;
CC BY 4.0):

> Núñez, J. (2026). *Projecting GRADE Conclusion Changes Before Trial
> Extraction: Method, Internal Coherence, and Limits Against Human Ratings.*
> Zenodo. <https://doi.org/10.5281/zenodo.24933538>

The code of version 0.1.0, which accompanies the preprint, is archived at
<https://doi.org/10.5281/zenodo.24933925>. `CITATION.cff` holds the citation
metadata.

## License

MIT for the code. See `LICENSE`. The tables in `analysis/fuentes/bmj-lnma-*.csv`
are adapted from Siemieniuk et al., *BMJ* 2020;370:m2980
([doi](https://doi.org/10.1136/bmj.m2980)), and keep its licence,
[CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/).

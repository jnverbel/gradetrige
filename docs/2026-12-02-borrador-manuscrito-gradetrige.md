---
title: "gradetrige: Deterministic Dual-Phase GRADE Evidence Surveillance for Living Systematic Reviews and Clinical Practice Guidelines"
subtitle: "Methodological Paper and Software Architecture (Target Venues: Research Synthesis Methods / Journal of Clinical Epidemiology)"
author: "Javier Núñez"
date: "2026-12-06"
format:
  typst:
    toc: false
    margin:
      x: 2.0cm
      y: 2.0cm
    fontsize: 10pt
    tbl-cap-location: top
---

## Abstract

**Background:** Living systematic reviews (LSRs) and clinical practice guidelines must decide when newly registered or published randomized controlled trials (RCTs) warrant full data extraction and formal updating. Existing pre-extraction triage methods project whether a pooled confidence interval (CI) will cross the statistical null. However, modern clinical conclusions are governed by the Grading of Recommendations Assessment, Development and Evaluation (GRADE) framework, which combines effect magnitude relative to a minimal important difference (MID) with certainty of evidence across imprecision, inconsistency, and risk of bias.

**Methods:** We developed `gradetrige` (v0.1.0), an open-source R/C++ package implementing deterministic dual-phase evidence surveillance without large language models. Phase 1 combines a scale-free global restricted maximum likelihood (REML) solver, Cochrane's Hartung-Knapp-Sidik-Jonkman (HKSJ) decision tree, prediction intervals, and deterministic four-dimensional quadrature (30 × 3 × 101 × 5 = 45,450 nodes, mirrored by a pure-R fallback; empirical priors detailed in Appendix B) to project updated synthesis distributions using only baseline forest-plot data and the participant sample sizes (N_new) of arriving candidate trials. Phase 2 evaluates an auditable, YAML-configurable operationalisation of *Core GRADE 2* and *Core GRADE 3*, *GRADE Guidance 34* and *35*, weight-based Risk-of-Bias (RoB) dilution bounds, and *GRADE Guidelines 26* (Santesso) informative statements at every quadrature node (mapped rule by rule in Appendix A), protected by an applicability-domain guard, a mandatory human qualitative safety checklist, and native FIPS 180-4 SHA-256 audit fingerprinting. We evaluated `gradetrige` across three empirical layers: (i) reproducible chronological retrospective validation on open living review data (COVID-NMA binary 28-day mortality and Metapsy continuous depression psychotherapy, 255 update waves), (ii) single-version and longitudinal concordance against published human panel ratings in the *BMJ* COVID-19 living network meta-analysis (v1–v5, incorporating its ±2% equivalence zone and published non-imprecision downgrades), and (iii) development and confirmatory validation against published human GRADE certainty changes in Cochrane *Summary of Findings* tables, benchmarked against statistical comparators and a probabilistic language-model comparator (`gemini-decision-1`, specified in Appendix C).

**Results:** Across 300 benchmark meta-analyses, the C++ REML solver matched `metafor::rma.uni()` to < 1e-8 (1.13e-14 under matched convergence tolerance), achieved exact C++ versus pure-R parity (< 1e-10), passed 2,264 automated expectations (0 failures), and ran in a median of 0.34 s per outcome in C++ (0.95 s in pure R; 17.3 s for a 50-outcome portfolio). In **internal pre-extraction coherence** testing on engine-defined GRADE shifts—COVID-NMA (9 drugs, 97 unique RCTs, 65,449 participants, 62 waves, 12 shifts) and Metapsy (21 comparisons, 466 unique RCTs, 54,822 participants, 193 waves, 60 shifts)—`gradetrige` projected its own post-extraction updates coherently (AUC 0.932, Brier 0.091, Brier skill score [BSS] 0.415 in COVID-NMA; AUC 0.848, Brier 0.141, BSS 0.344 in Metapsy) and, crucially, outperformed null-crossing probability (`p_statistical_ci_change`) in continuous psychotherapy by **+0.210 AUC** (95% cluster-bootstrap CI +0.127 to +0.300; participant ratio +0.206; study ratio +0.177), retaining 83.3% leave-one-comparison-out sensitivity while deferring 51.3% of waves. Extending internal coherence across **863 additional waves and outcomes** spanning five new cohorts and three effect measures (`RR` benefit/safety, `HR` time-to-event, and `SMD`), `gradetrige` consistently beat `p_statistical_ci_change`: +0.315 AUC (+0.245 to +0.385) across 15 open Metapsy mental-health conditions (479 waves, AUC 0.858), +0.140 AUC (+0.064 to +0.216) across 282 multi-discipline Cochrane continuous outcomes (134 reviews, AUC 0.740), +0.187 AUC (+0.058 to +0.348) in COVID-NMA adverse events (`RR`, AUC 0.800), +0.228 in clinical improvement (`RR`, AUC 0.819), and +0.459 in time-to-improvement (`HR`, AUC 0.837). Sensitivity sweeps across MID thresholds (±1%–5% RD in COVID-NMA; ±0.15–0.50 SMD in Metapsy) preserved AUC ≥ 0.808 and a stable +0.178 to +0.244 advantage over null-flip, while shifting the *BMJ* equivalence margin away from its published ±2% to ±5% dropped human imprecision agreement from 95.9% to 79.7%. In **external human-truth validation** against the *BMJ* living NMA (primary set v1, v2, v4; n = 74 network comparisons), `gradetrige` reproduced binary imprecision downgrading in **95.9%** of ratings (95% CI 91.3% to 100%; Cohen's κ = 0.778) and achieved linearly weighted κ = 0.607 (95% CI 0.367 to 0.771; exact agreement 75.7%) on 4-tier certainty (sensitivity v5, n = 99: 98.0% binary imprecision agreement, κ = 0.591 on certainty; Q3 transitions, n = 18: 72.2% agreement vs. text, 83.3% vs. supplement). In **longitudinal external human-truth validation** on Cochrane *Summary of Findings* tables (four-origin confirmatory set: 138 binary outcomes from 74 reviews, 48 human certainty changes), the untuned default engine (`rd_1pct`) discriminated human certainty changes with AUC **0.611** (95% CI 0.510 to 0.712; BSS −0.140) and the development-selected relative-threshold variant (`rr_075`) reached AUC **0.648** (95% CI 0.567 to 0.732), compared with AUC **0.615** (0.513 to 0.718) for `p_statistical_ci_change`, **0.602** (0.486 to 0.704) for participant ratio, and **0.551** (0.438 to 0.657; repeatability r = 1.000) for `gemini-decision-1` (three-origin confirmatory set, n = 118, 39 changes: `rd_1pct` 0.657, `rr_075` 0.691, `p_statistical_ci_change` 0.669, `gemini-decision-1` 0.583). Across the newly added PDF-only origin (n = 20 confirmatory, n = 25 development), even post-extraction observed CI changes had AUC 0.510–0.538, confirming that nearly half of historical Cochrane certainty shifts stem from non-statistical judgements. Domain-level agreement with Cochrane authors was moderate for inconsistency (κ = 0.490 baseline, 0.525 updated) and low for imprecision (κ = 0.099 to 0.167).

**Conclusions:** Pre-extraction GRADE surveillance strongly outperforms statistical null-crossing triage in modern living-evidence ecosystems with explicit clinical MIDs (such as continuous psychotherapy outcomes) and reproduces explicit panel imprecision rules with high concordance (*BMJ* living NMA). On historical Cochrane binary updates judged against the null with implicit criteria, pre-extraction surveillance discriminates human certainty changes above chance and outperforms a probabilistic language model, though it does not exceed statistical CI-change projection because historical Cochrane imprecision judgments diverge substantially from codified rules.

---

## 1. Introduction

Living systematic reviews (LSRs) and living clinical practice guidelines represent the operational standard for keeping clinical evidence synchronized with rapid trial publication. Yet editorial teams, Cochrane review groups, and health technology assessment (HTA) agencies face a chronic triage bottleneck: continuous bibliographic surveillance identifies new randomized controlled trials (RCTs) far faster than methodologists can perform full-text extraction, Risk-of-Bias 2 (RoB 2) appraisal, meta-analytic synthesis, and GRADE panel deliberation.

Prioritising reviews for updating has a long history: survival analyses of review obsolescence [14], consensus criteria for when to update [15], sample-size and conditional-power calculations for updated meta-analyses [16–18], the extended funnel plot [19], a multicomponent decision tool [20], and models of conclusion change learned from published updates [21, 22]. In earlier work we evaluated five published statistical updating signals [23] and showed that whether an updated pooled confidence interval (CI) will change its status relative to the null can be predicted *before data extraction* from an existing forest plot and the participant sample sizes (N_new) of newly arriving trials, using deterministic numerical quadrature rather than Monte Carlo simulation, first under DerSimonian-Laird [24] and then under REML with the Hartung-Knapp-Sidik-Jonkman interval [25]. Phase 1 of `gradetrige` reuses that quadrature and its frozen empirical priors (summarized in Appendix B); what is new here is the GRADE-defined event, the rule engine that operationalises it, and its evaluation against both engine-defined chronological waves and published human GRADE judgements.

However, a statistical status change is not a change of conclusions: against the conclusion-change labels of Bashir and colleagues [22], even a change of significance that did occur was only weakly associated with a recorded change of conclusions in our exploratory analysis. Under modern GRADE methodology, conclusions synthesize **effect magnitude** relative to a contextualized minimal important difference (MID) with **certainty of evidence** (`high`, `moderate`, `low`, `very_low`). Consequently:

1. **Precision upgrades without null crossing:** When baseline certainty is *Low* or *Moderate* due to imprecision, adding one or two large concordant trials can resolve imprecision (crossing the optimal information size, OIS) and upgrade certainty—changing the clinical informative statement—even though the pooled CI never crosses the null.
2. **Inconsistency downgrades despite statistical significance:** Adding discordant trials can widen the prediction interval across clinical thresholds and trigger an inconsistency downgrade while the pooled CI still excludes zero.
3. **Failure of null-flip in non-null domains:** In clinical domains where effective interventions routinely show moderate-to-large effects far from zero (such as psychotherapy for depression), pooled CIs rarely cross zero during updates, rendering null-flip probability weak even when GRADE certainty and clinical statements shift in nearly one-third of update waves.

Simultaneously, proposals to automate evidence triage using large language models (LLMs) raise concerns regarding auditability, opaque reasoning chains unsuitable for committee minutes, and privacy risks when uploading unpublished trial data to external cloud APIs.

We developed `gradetrige` (v0.1.0; `https://github.com/javier784/gradetrige`) to unite a scale-free global REML/HKSJ quadrature engine in C++ with a deterministic, YAML-configurable rule engine that operationalises primary GRADE Working Group publications: *Core GRADE 2* [1], *Core GRADE 3* [2], *GRADE Guidance 34* [3], *GRADE Guidance 35* [4], and *GRADE Guidelines 26* [5]. Some rules follow the guidance literally, others convert a "consider" into an automatic step, and others expose thresholds that the guidance leaves to the review team (mapped rule by rule in Appendix A). Every output separates statistical predictions from non-automatic editorial recommendations, enforces an explicit applicability-domain guard, requires a human qualitative safety checklist, and stamps every run with native FIPS 180-4 SHA-256 fingerprints.

---

## 2. Dual-Phase Methodology and Algorithm

### 2.1 End-to-End Deterministic Algorithm Architecture

![End-to-end deterministic architecture of `gradetrige`, uniting pre-flight validation, Phase 1 global REML/HKSJ four-dimensional quadrature, Phase 2 Core GRADE 2/3 and Santesso evaluation, applicability guards, and mandatory human qualitative governance.](figuras/fig0-algorithm-flowchart.png)

### 2.2 Phase 1: Global REML Solver and Cochrane Decision Tree

Given K baseline studies with effect estimates y_i and known within-study sampling variances v_i = SE_i² (i = 1, ..., K), the random-effects restricted log-likelihood for between-study variance τ² ≥ 0 is:

$$\ell_R(\tau^2) = -\frac{1}{2}\left[\sum_{i=1}^{K}\log(v_i + \tau^2) + \log\left(\sum_{i=1}^{K} w_i(\tau^2)\right) + \sum_{i=1}^{K} w_i(\tau^2)\left(y_i - \hat{\mu}(\tau^2)\right)^2\right]$$

where $w_i(\tau^2) = (v_i + \tau^2)^{-1}$ and $\hat{\mu}(\tau^2) = \sum_i w_i(\tau^2) y_i / \sum_i w_i(\tau^2)$. Standard Newton-Raphson or Fisher-scoring REML implementations can become trapped at local maxima or boundary points on multimodal $\ell_R(\tau^2)$ surfaces. `gradetrige` guarantees global optimality by scanning a scale-free logarithmic grid $\tau^2 \in \{0\} \cup \{s \cdot 10^g : g \in [-4, 4] \text{ by } 0.25\}$ (scaled by median v_i, extended by up to 60 doublings when the score remains positive), bracketing every sign change of the REML score equation $S_R(\tau^2) = \partial \ell_R / \partial \tau^2 = 0$, refining every root via Illinois regula falsi to relative tolerance 1e-13, and selecting the candidate maximizing $\ell_R(\tau^2)$.

Confidence intervals follow Cochrane's Hartung-Knapp-Sidik-Jonkman (HKSJ) decision tree [8]. When $\hat{\tau}^2 > 0$ and K > 2, `gradetrige` computes the HKSJ scaling factor and optional truncated factor:

$$q_{\text{HKSJ}} = \frac{1}{K - 1}\sum_{i=1}^{K} w_i(\hat{\tau}^2)\left(y_i - \hat{\mu}(\hat{\tau}^2)\right)^2, \qquad q^* = \max(1, q_{\text{HKSJ}})$$

using $t_{K-1, 1-\alpha/2}$ quantiles; otherwise it falls back to the Wald interval. Prediction intervals (RevMan and Higgins-Thompson-Spiegelhalter modes [9], defined for K > 2) are computed as:

$$\text{PI}_{1-\alpha} = \hat{\mu} \pm t_{K-2,\, 1-\alpha/2}\sqrt{\hat{\tau}^2 + \widehat{\text{Var}}(\hat{\mu})}$$

### 2.3 Pre-Extraction Deterministic Quadrature and Weight-Based RoB Dilution

Let M newly arriving candidate trials have known participant sample sizes N_new,1, ..., N_new,M. Their expected within-study variances are scaled from the baseline information-per-participant ratio $\bar{c} = \frac{1}{K}\sum_{i=1}^K v_i N_i$, giving $v_{\text{new}, j} = \bar{c} / N_{\text{new}, j}$. Rather than drawing Monte Carlo samples, `project_update()` integrates deterministically over a four-dimensional quadrature grid (30 × 3 × 101 × 5 = 45,450 nodes) using frozen empirical priors estimated once on the development half of the 2019 Cochrane snapshot [24, 25, 26] (exact parameter values in Appendix B):

1. **Baseline heterogeneity uncertainty (30 nodes):** Empirical Beta prior over I² in (0, 1) combined with the Biggerstaff-Tweedie gamma likelihood for Cochran's Q [27], calibrated separately for binary (`OR`, `RR`) and continuous/other (`SMD`, `MD`, `HR`) outcomes via `surveillance_priors()`.
2. **Signal-to-noise mixture priors (3 components):** Zero-mean three-component normal scale mixture (p_c, s_c²) following van Zwet et al. [28], shrinking future study expectations towards the null.
3. **Arriving-study effect grid (101 nodes):** Uniformly spaced standardized quantiles z_q over the predictive distribution of the arriving trial effect $\tilde{y}_{\text{new}} \sim \mathcal{N}(\hat{\mu}_{\text{base}}, \sigma^2_{\text{pred}})$ with $\sigma^2_{\text{pred}} = \widehat{\text{Var}}(\hat{\mu}_{\text{base}}) + \tau^2 + v_{\text{new}}$, tracking any trimmed tail mass (`tail_mass_trimmed`).
4. **Discordance factor (5 nodes):** Empirical mixture allowing newly arriving trials to exhibit discordant heterogeneity relative to the baseline cluster.

At each quadrature node r with normalized probability weight $\pi_r$ ($\sum_r \pi_r = 1$), `gradetrige` re-solves the global REML/HKSJ synthesis on the augmented K + M studies, obtaining updated $(\hat{\mu}_r, \text{CI}_r, \text{PI}_r, I^2_r, \hat{\tau}^2_r)$ and the exact random-effects weight share contributed by the new trials:

$$w_{\text{new}, r} = \frac{\sum_{j=K+1}^{K+M} (\hat{\tau}^2_r + v_j)^{-1}}{\sum_{i=1}^{K+M} (\hat{\tau}^2_r + v_i)^{-1}}$$

To bound Risk-of-Bias uncertainty before full-text RoB 2 appraisal of unread candidate trials, `gradetrige` computes weight-based counterfactual dilution bounds (an own rounding rule inspired by, but distinct from, CINeMA's network contribution matrix [6]): under `status_quo`, baseline RoB penalty R_0 in {0, −1, −2} is retained; under `optimistic_new` (assuming new trials are low RoB), the effective RoB penalty is diluted by (1 − w_new,r) × R_0 and rounded to integer GRADE tiers; under `pessimistic_new`, high-RoB arriving trials with substantial weight (w_new,r ≥ 0.30) can increment RoB degradation by one level.

### 2.4 Phase 2: Deterministic Operationalisation of GRADE Rules

At every quadrature node r, `evaluate_grade_states()` applies four auditable rules encoded in institutional YAML profiles (`default`, `who`, `oncology`, `cardiology`; complete rule-by-rule provenance in Appendix A). Because GRADE guidance deliberately leaves several thresholds to review teams, `gradetrige` flags any defaulted threshold in `$prediction$assumptions$warnings`:

- **Imprecision (*Core GRADE 2* [1] & *GRADE Guidance 34* [3]):** Checks whether CI_r crosses the clinical target (contextualized MID when supplied, or null otherwise). Under `target = "null"`, an optional `equivalence_margin` (used, for example, in the *BMJ* COVID-19 living NMA [13]) prevents downgrading when the entire CI falls within ±margin on the absolute scale. When CI_r excludes the target threshold, `gradetrige` evaluates total information size N_tot against the OIS (default 800 for continuous outcomes, with −2 if N_tot < 0.30 × OIS and −1 if N_tot < OIS; power-derived binary OIS from `baseline_risk`). For large binary effects (RR ≤ 0.70 or ≥ 1/0.70 = 1.43), wide CI ratios (CI_hi / CI_lo ≥ 2.5 for `OR` or ≥ 3.0 for `RR`) trigger a −2 downgrade. Without `baseline_risk`, a configurable relative fallback (`magnitude_ratio_fallback`, default RR 0.80 / 1.25) is used and flagged as an assumption.
- **Inconsistency (*Core GRADE 3* [2]):** Two methods are available: `"i2_pi"` (default, required in `surveil_outcome()`), where high I² does not trigger a downgrade when PI_r remains wholly on the same side of the target threshold, and `"core_grade3"` (available in `rate_grade_outcome()` and `audit_grade_update()`), which evaluates non-overlapping study CIs and point estimates on opposite sides of the threshold. Following *Core GRADE 3*, all bundled profiles cap inconsistency at −1.
- **Informative Statements (*GRADE Guidelines 26* [5]):** Effect magnitude (`trivial`, `small`, `moderate`, `large`) is classified strictly from the point estimate relative to user-supplied or default MID multiples (2.5 and 5 times the MID, flagged when defaulted) and mapped with certainty tier (`high`, `moderate`, `low`, `very_low`) to standardized bilingual statements (`en`/`es`). Certainty `very_low` collapses all magnitudes and directions into a single uncertain statement.
- **Editorial Triage Probabilities:** `surveil_outcome()` returns both the probability of a GRADE informative-statement shift $P(\text{GRADE shift}) = \sum_r \pi_r \mathbb{I}[\text{stmt}_r \neq \text{stmt}_0]$ and the full posterior distribution over certainty tiers `p_certainty`, from which the certainty-change probability is 1 − P(certainty = baseline).

![Pre-extraction divergence between clinical GRADE statement shift probability and traditional statistical CI null-flip probability across candidate trial sample sizes (Panel A), and decomposition into GRADE upgrade versus downgrade probabilities (Panel B), computed directly by `gradetrige::surveil_outcome()`.](figuras/fig1-sensitivity-divergence.png)

### 2.5 Applicability-Domain Guard, Governance, and Audit Trail

To prevent overconfident extrapolation, `assess_applicability()` flags cases outside the validated HKSJ/Cochrane domain—specifically K < 3 baseline studies, raw `MD` without a contextualized MID, candidate batches M > 10, extreme candidate-to-candidate size ratios > 15×, or quadrature tail truncation > 1%—assigning `[LIMITED_APPLICABILITY]` unless a human qualitative safety trigger (`new_harm`, `regulatory_withdrawal`, `comparator_obsolete`, `critical_rob`) escalates the verdict to `[CRITICAL_SHIFT]`. Every returned object formally separates `$prediction` from `$recommendation` (`automated_clinical_decision = FALSE`, `requires_human_confirmation = TRUE`) and stamps native FIPS 180-4 SHA-256 digests of the input dataset and the active in-memory rule object.

---

## 3. Software Verification and Adversarial Audit

`gradetrige` was subjected to multi-layered numerical, methodological, and adversarial verification before empirical validation (@tbl-verify). The automated `testthat` suite passes **2,264 expectations** (0 failures, 0 warnings, 0 skipped) across C++ and pure-R engines.

| Verification Layer | Scope and Stress Test | Result |
| --- | --- | --- |
| Numerical parity vs. `metafor` | 300 diverse meta-analyses | Max diff < 1e-8 (1.13e-14 matched tol.) |
| Global REML optimality | Bimodal surfaces vs. 400-point dense grid | 100% global optimum achieved |
| Scale invariance | (y_i, SE_i) scaled 1e-5 to 1e5 | Invariant to < 1e-8 |
| Engine parity (`cpp` vs. `r`) | `OR`, `RR`, `SMD`, `MD`, `HR`; M in {0, 1, 3} | Max discrepancy < 1e-10 |
| Rule provenance & equivalence | All YAML profiles, equivalence margin, Core GRADE 3 | 1,671 expectations passed |
| Santesso Table 1 audit | Exhaustive `certainty x magnitude x direction` | 100% complete (`en`/`es`); `very_low` collapsed |
| Direction & RoB invariants | Sign negation symmetry; weight-dilution monotonicity | Exact invariance across all tests |
| Lossless bidirectional I/O | Round-trip `.zip`, `.rm5` XML, GRADEpro/MAGICapp | Zero silent loss (`on_loss = "error"`) |
| Cryptographic tamper check | Single-digit edit in `yi` or in-memory YAML | 100% detected by SHA-256 hashes |
| Public reference benchmark | 8 anonymised cases (`REF-01` to `REF-08`) | 8/8 passed in C++ and R |
| Runtime (45,450 nodes, single core) | `surveil_outcome()` C++ vs. pure R; 50-outcome batch | C++ 0.34 s vs. R 0.95 s (2.8×); 50 outcomes in 17.3 s |
| Automated test suite | `testthat::test_local()` | 2,264 passed, 0 failed, 0 warnings |

: Software verification, runtime benchmark (Apple Silicon `arm64`, R 4.6.1), and adversarial audit matrix for `gradetrige` v0.1.0. {#tbl-verify}

Computational cost is low enough for routine editorial triage: on a single Apple Silicon (`arm64`) core running R 4.6.1, a full 45,450-node pre-extraction projection (`surveil_outcome()`, K = 5 baseline studies, M = 2 candidate studies) completes in a median of **0.339 s** in C++ (range 0.316–0.503 s over 10 runs) versus **0.952 s** in the pure-R fallback (range 0.926–1.006 s; 2.8× speedup), and a sequential 50-outcome portfolio finishes in **17.30 s** (0.346 s per outcome). The package also ships with RevMan/GRADEpro/MAGICapp importers and exporters, parameterized Quarto committee reports (`render_triage_report()`), a local browser interface (`launch_web_app()`), portfolio batch surveillance (`triage_portfolio()`), and shadow-mode calibration helpers (`log_human_decision()`, `evaluate_shadow_mode()`, `calibrate_shadow_thresholds()`).

---

## 4. Empirical Validation

We evaluated `gradetrige` across three distinct validation layers with fully versioned scripts in `analysis/`: (1) reproducible chronological retrospective validation on engine-defined GRADE shifts in open living reviews, (2) external concordance against published human panel ratings in the *BMJ* COVID-19 living network meta-analysis, and (3) pre-specified development and confirmatory validation against published human certainty changes in Cochrane *Summary of Findings* tables. All confidence intervals use cluster bootstrap (2,000 replicates) by comparison, drug, or Cochrane review to account for within-review correlation.

### 4.1 Reproducible Chronological Validation on Open Living Reviews (COVID-NMA and Metapsy)

We reconstructed chronological update waves directly from openly archived datasets (checksum-verified; see Section 7), totaling **30 clinical comparisons, 563 unique RCTs, 120,271 participants, and 255 chronological update waves**:

1. **Cohort 1 — Binary Mortality (`RR`), Acute Infectious Disease (COVID-NMA):** Final pharmacological RCT database of the WHO/Cochrane COVID-NMA Initiative (`doi:10.5281/zenodo.14965887`, CC-BY-4.0 [11]). Extracting all drug-versus-standard-care/placebo comparisons with ≥ 5 informative RCTs for 28-day all-cause mortality yielded 9 drugs, 97 unique RCTs (99 study-comparison rows), N = 65,449 participants, and **62 chronological update waves** (12 observed GRADE statement shifts, prevalence 19.4%), sorted strictly by review entry date (`Date_Add`, MID ±2% absolute risk difference).
2. **Cohort 2 — Continuous Severity (`SMD`), Mental Health (Metapsy):** Open living meta-analytic database for adult depression psychotherapy (`data-depression-psyctr`, `doi:10.5281/zenodo.7254845` [12]). Extracting all 21 psychotherapy-versus-control comparisons with ≥ 6 post-treatment RCTs yielded 466 unique RCTs (513 study-comparison rows), N = 54,822 participants, and **193 chronological update waves** (60 observed shifts, prevalence 31.1%), sorted by publication year against the published clinical MID (±0.24 SMD [10]).

At every checkpoint, `surveil_outcome()` received only the baseline trials and the arriving participant sample sizes (N_new); baseline risk and baseline RoB were computed strictly from baseline trials to avoid leakage. Observed post-extraction transitions were evaluated with `audit_grade_update()`. Because this reference event is defined by the engine itself, this layer tests **internal pre-extraction coherence** rather than agreement with human panels (@tbl-dual and @tbl-cal).

| Metric (95% cluster-bootstrap CI) | Cohort 1: COVID-NMA (Binary `RR`) | Cohort 2: Metapsy (Continuous `SMD`) |
| --- | --- | --- |
| Clinical comparisons / unique RCTs | 9 drugs / 97 RCTs | 21 comparisons / 466 RCTs |
| Total randomized participants | 65,449 | 54,822 |
| Chronological waves / observed shifts | 62 / 12 (19.4%) | 193 / 60 (31.1%) |
| `gradetrige` AUC | **0.932** (0.697 to 0.996) | **0.848** (0.774 to 0.905) |
| `gradetrige` Brier / ref Brier / BSS | 0.091 / 0.156 / **0.415** (−0.208 to 0.661) | 0.141 / 0.214 / **0.344** (0.198 to 0.465) |
| Calibration intercept / slope | −0.580 / 1.675 | 0.019 / 0.860 |
| Mean `P(GRADE shift)`: shifted vs. stable | 61.7% vs. 17.7% (+44.1 pp) | 54.8% vs. 20.0% (+34.8 pp) |
| Leave-one-comparison-out sensitivity / specificity | 75.0% (50.0–95.6) / 86.0% (48.3–100) | 83.3% (80.3–87.9) / 66.9% (51.8–78.9) |
| Leave-one-comparison-out waves deferred | 74.2% (42.4–87.0) | 51.3% (39.1–61.4) |
| Comparator AUC: CI null-flip (`p_statistical_ci_change`) | 0.761 (0.552 to 0.866) | 0.639 (0.549 to 0.710) |
| Comparator AUC: participant ratio | 0.788 (0.600 to 0.938) | 0.642 (0.538 to 0.731) |
| Comparator AUC: study ratio | 0.673 (0.487 to 0.772) | 0.672 (0.584 to 0.748) |
| ΔAUC `gradetrige` minus null-flip | +0.171 (−0.034 to +0.355) | **+0.210** (+0.127 to +0.300) |
| ΔAUC `gradetrige` minus participant ratio | +0.143 (−0.114 to +0.300) | **+0.206** (+0.092 to +0.306) |
| ΔAUC `gradetrige` minus study ratio | **+0.258** (+0.115 to +0.378) | **+0.177** (+0.087 to +0.258) |

: Reproducible chronological validation across 255 update waves (engine-defined GRADE shift event). {#tbl-dual}

| Predicted `P(GRADE shift)` Bin | COVID-NMA Pred / Obs (n) | Metapsy Pred / Obs (n) |
| --- | --- | --- |
| `[0.0, 0.2]` | 5.5% / 0.0% (n = 33) | 5.5% / 4.8% (n = 83) |
| `(0.2, 0.4]` | 29.4% / 18.2% (n = 11) | 27.4% / 30.8% (n = 39) |
| `(0.4, 0.6]` | 46.3% / 16.7% (n = 6) | 50.7% / 43.6% (n = 39) |
| `(0.6, 0.8]` | 67.2% / 80.0% (n = 10) | 67.6% / 78.9% (n = 19) |
| `(0.8, 1.0]` | 85.1% / 50.0% (n = 2) | 89.6% / 92.3% (n = 13) |

: Out-of-the-box probability calibration across quintile bins. {#tbl-cal}

![Out-of-the-box calibration of pre-extraction `P(GRADE shift)` across probability quintiles with 95% Wilson confidence intervals in COVID-NMA (Panel A, Brier = 0.091, BSS = 0.415) and Metapsy (Panel B, Brier = 0.141, BSS = 0.344).](figuras/fig2-dual-calibration.png)

![Pre-extraction AUC comparison with 95% cluster-bootstrap confidence intervals for `gradetrige` against CI null-flip (`p_statistical_ci_change`), participant ratio, and study ratio in COVID-NMA (Panel A) and Metapsy (Panel B).](figuras/fig3-discrimination-comparison.png)

![Editorial decision curves showing sensitivity for catching GRADE shifts alongside the proportion of review waves deferred across triage probability thresholds in COVID-NMA (Panel A) and Metapsy (Panel B).](figuras/fig4-decision-workload-curve.png)

### 4.2 External Concordance Against Published Human Ratings: *BMJ* Living NMA (Q2 and Q3)

To evaluate whether `gradetrige` reproduces published human panel ratings when the panel's imprecision rule is explicitly stated, we extracted network odds ratios, 95% credible intervals, baseline risks, published certainty tiers, and domain downgrade reasons from the archived supplements of versions 1, 2, 4, and 5 of the *BMJ* COVID-19 drug-treatment living network meta-analysis (Siemieniuk et al., *BMJ* 2020;370:m2980 [13]; version 3 had no archived supplement). Following the pre-specified validation protocol, `rate_grade_outcome()` was configured with `target = "null"`, `equivalence_margin = 0.02` (matching the *BMJ* ±2% absolute risk-difference equivalence zone), derived baseline risks (mortality: 330 per 1,000 in v1–v2 and 130 per 1,000 in v4–v5; mechanical ventilation: 116 per 1,000), and the panel's published non-imprecision downgrades. Because version 5 combines heterogeneous severity tables (median absolute-effect discrepancies across MCMC summaries), versions 1, 2, and 4 (n = 74 network estimates) formed the primary analysis and version 5 (n = 99) a sensitivity analysis (@tbl-bmj).

| Subset (n network estimates) | Binary imprecision agreement (95% CI) | Binary imprecision κ (95% CI) | 4-tier certainty linear κ (95% CI) | Exact 4-tier agreement | Imprecision levels (0–3) linear κ |
| --- | --- | --- | --- | --- | --- |
| **Primary: v1, v2, v4** (n = 74) | **95.9%** (91.3% to 100%) | **0.778** (0.000 to 1.000) | **0.607** (0.367 to 0.771) | 75.7% (65.0% to 85.1%) | 0.571 (0.194 to 0.764) |
| Sensitivity: v5 (n = 99) | 98.0% (94.7% to 100%) | 0.823 (0.260 to 1.000) | 0.591 (0.389 to 0.746) | 73.7% (63.7% to 83.2%) | 0.327 (0.038 to 0.531) |
| Combined: v1, v2, v4, v5 (n = 173) | 97.1% (94.4% to 99.4%) | 0.799 (0.469 to 0.944) | 0.598 (0.419 to 0.738) | 74.6% (65.8% to 82.9%) | 0.434 (0.139 to 0.627) |

: Concordance between `gradetrige` (with ±2% equivalence margin) and published *BMJ* living NMA human ratings (Q2; cluster bootstrap by drug). {#tbl-bmj}

In the primary set, sensitivity for binary imprecision downgrading was 97.0% (95% CI 93.0% to 100%) and specificity was 85.7% (50.0% to 100%); the wide lower bound on binary κ reflects high prevalence of imprecision (67/74, 90.5%). For longitudinal transitions (Q3, descriptive), 18 consecutive drug-outcome pairs had archived supplements in both versions (5 from v1 to v2; 13 from v4 to v5): the engine's certainty-change indicator agreed with the published text transition in **13/18 (72.2%)** pairs and with the supplement table transition in **15/18 (83.3%)** pairs.

### 4.3 Longitudinal Human-Truth Validation in Cochrane *Summary of Findings* Tables

To test pre-extraction anticipation against longitudinal human GRADE decisions without circularity, we linked consecutive versions of binary Cochrane meta-analyses (RR or OR) from four origins—the 2019 CDSR snapshot to its next RevMan update (`snapshot`), post-2019 RevMan version pairs (`post_2019`), pre-2019 versions reconstructed by study publication year (`reconstructed`), and consecutive full-text PDF pairs from 2013 onward whose study-level counts were parsed and verified against RevMan pooled estimates (`pdf`, added under Amendment 1 of the confirmatory plan)—directly to the certainty levels and domain-level downgrade footnotes printed in full-text *Summary of Findings* tables. Reviews were partitioned strictly into development (`development` split of `revtriage`) and confirmatory (`validation` + `final` splits, excluding the 150 feasibility reviews).

In the **development set** (147 eligible outcomes from 88 reviews; 146 analysed, 63 human certainty changes; 44 two-domain changes among 127 outcomes with complete footnotes), we evaluated eight candidate engine configurations (crossing three imprecision rules with `i2_pi` and `core_grade3` inconsistency, plus two minimally contextualized `target = "mid"` variants). **Configuration selection rule:** before opening the confirmatory set, we pre-specified a composite development criterion equal to the unweighted mean of two-domain anticipation AUC and baseline imprecision weighted kappa, (AUC_two_domains + κ_imprecision_baseline) / 2. Under that criterion, `rr_075` with `i2_pi` (no baseline risk; relative fallback RR 0.75 / 1.33, mirroring the historical GRADE handbook ±25% rule) achieved the highest composite score (**0.395** = [0.637 + 0.153] / 2 across 4 origins; 0.385 across 3 origins) compared with the untuned default `rd_1pct` with `i2_pi` (**0.382** = [0.677 + 0.088] / 2), because `rr_075` substantially improved baseline imprecision agreement with historical Cochrane authors (κ = 0.153 vs. 0.088; exact agreement 38.5% vs. 28.1%) even though `rd_1pct` had higher development AUC (0.631 vs. 0.589 overall; 0.677 vs. 0.637 on two domains). Accordingly, the confirmatory plan fixed **both** configurations without further tuning: `rd_1pct` as primary (the untuned default engine) and `rr_075` as secondary (the development-selected variant). We also benchmarked against a probabilistic language-model comparator (`gemini-decision-1`; exact prompt, JSON input schema, and API parameters in Appendix C) given the exact same inputs as the engine and never the sealed outcome, run twice to measure repeatability (@tbl-cochrane).

| Set and Predictor | Outcomes / Events | Overall Certainty Change AUC (95% CI) | ΔAUC vs. `rd_1pct` (95% CI) | Two-Domain Change AUC (95% CI) | Brier / BSS |
| --- | --- | --- | --- | --- | --- |
| **Development, 4 origins** (`rd_1pct`, default) | 146 / 63 | **0.631** (0.537 to 0.720) | — | **0.672** (0.563 to 0.768) | 0.284 / −0.157 |
| Development, 4 origins (`rr_075`, selected) | 145 / 63 | 0.589 | — | 0.637 | — |
| Development, 4 origins (`p_statistical_ci_change`) | 146 / 63 | 0.579 (0.474 to 0.667) | +0.052 (−0.014 to +0.128) | 0.632 (0.516 to 0.742) | — |
| Development, 4 origins (participant ratio) | 146 / 63 | 0.593 (0.495 to 0.689) | +0.038 (−0.071 to +0.149) | 0.664 (0.530 to 0.773) | — |
| Development, 4 origins (`gemini-decision-1`) | 146 / 63 | 0.561 (0.459 to 0.661) | +0.070 (−0.034 to +0.182) | 0.638 (0.515 to 0.746) | 0.267 / −0.086 |
| **Confirmatory, 4 origins** (`rd_1pct`, primary) | 138 / 48 | **0.611** (0.510 to 0.712) | — | 0.559 (0.458 to 0.663) | 0.259 / −0.140 |
| **Confirmatory, 4 origins** (`rr_075`, secondary) | 138 / 48 | **0.648** (0.567 to 0.732) | — | 0.574 (0.466 to 0.676) | — |
| Confirmatory, 4 origins (`p_statistical_ci_change`) | 138 / 48 | 0.615 (0.513 to 0.718) | −0.004 (−0.082 to +0.075) | 0.598 (0.496 to 0.699) | — |
| Confirmatory, 4 origins (participant ratio) | 138 / 48 | 0.602 (0.486 to 0.704) | +0.010 (−0.108 to +0.128) | 0.630 (0.509 to 0.741) | — |
| Confirmatory, 4 origins (study ratio) | 138 / 48 | 0.593 (0.481 to 0.697) | +0.018 (−0.071 to +0.118) | — | — |
| Confirmatory, 4 origins (`gemini-decision-1`) | 138 / 48 | 0.551 (0.438 to 0.657) | +0.060 (−0.059 to +0.185) | 0.604 (0.480 to 0.726) | 0.236 / −0.039 |

: Pre-extraction anticipation of human GRADE certainty changes in Cochrane *Summary of Findings* tables across all four origins (ΔAUC positive favours `rd_1pct`). {#tbl-cochrane}

![Confirmatory Cochrane *Summary of Findings* validation across four origins (n = 138, 48 human certainty changes): Panel A compares `gradetrige` (`rr_075` and `rd_1pct`) against statistical comparators and `gemini-decision-1`; Panel B disaggregates `rd_1pct` AUC by case origin.](figuras/fig5-cochrane-confirmatory.png)

In the **four-origin confirmatory set** (138 outcomes from 74 reviews: 71 `snapshot`, 25 `post_2019`, 22 `reconstructed`, 20 `pdf`; 48 human certainty changes, two events below the 50-event threshold pre-specified for formal confirmatory hypothesis testing and therefore reported with that caveat):

- **Discrimination (H1):** Both fixed engine configurations discriminated human certainty changes above chance (`rd_1pct` AUC 0.611, 95% CI 0.510 to 0.712; `rr_075` AUC 0.648, 95% CI 0.567 to 0.732), though neither lower confidence bound exceeded 0.60 in the four-origin pool (in the pre-extension three-origin confirmatory set of 118 outcomes and 39 events, `rd_1pct` had AUC 0.657 [0.562 to 0.761] and `rr_075` had AUC 0.691 [0.603 to 0.781]).
- **Comparators (H2):** No paired AUC difference against `rd_1pct` excluded zero. `rd_1pct` outperformed `gemini-decision-1` by +0.060 AUC (+0.070 in development), while `gemini-decision-1` showed nearly flat separation (27.1% vs. 26.4%, +0.7 pp, 95% CI −1.9 to +3.2 pp) despite exact repeatability across two independent runs (r = 1.000, max difference 0.000 in both development and confirmatory sets). On these binary null-target reviews, `rd_1pct` matched `p_statistical_ci_change` (−0.004 AUC).
- **Origin disaggregation and structural ceiling:** In the newly added `pdf` origin alone (n = 20 confirmatory, 9 events; n = 25 development, 13 events), every quantitative predictor performed near or below chance (`rd_1pct` AUC 0.394 confirmatory / 0.474 development; `p_statistical_ci_change` 0.404 / 0.487), and even the **post-extraction observed CI change** had AUC 0.510 (confirmatory) and 0.538 (development). This confirms that the performance ceiling in historical Cochrane updates is structural—driven by frequent non-statistical certainty revisions—rather than a sample-size or quadrature artefact.
- **Domain-level agreement:** On the 132 confirmatory outcomes with complete footnotes, engine-versus-author agreement was moderate for inconsistency (linear κ = 0.490 baseline, 87.1% exact agreement; κ = 0.525 updated) and low for imprecision (κ = 0.099 baseline and 0.119 updated under `rd_1pct`, improving to κ = 0.136 and 0.167 under `rr_075`). Calibration was negative (BSS −0.140) for the same reason: non-statistical domain changes cannot be observed from arriving sample sizes.

### 4.4 Expanded Multi-Discipline Validation and Clinical MID Sensitivity

To test generalizability beyond adult depression and 28-day COVID-19 mortality, we evaluated **863 additional chronological waves and update pairs** across five independent cohorts spanning three effect measures (`RR` benefit and safety, `HR` time-to-event, and `SMD` continuous outcomes; `analysis/28-validacion-ampliada.R`): (i) COVID-NMA 28-day clinical improvement (`RR`, desirable higher, MID ±5%), (ii) COVID-NMA total adverse events (`RR`, desirable lower, MID ±5%), (iii) COVID-NMA time to clinical improvement (`HR`, time-to-event), (iv) 15 open-licence Metapsy clinical conditions excluding adult depression (PTSD, GAD, OCD, social anxiety, insomnia, psychosis, ADHD, eating disorders, grief, bodily distress, perinatal depression, gambling, suicide prevention, and self-guided depression; 80 comparisons, 479 waves, `SMD`, MID ±0.24), and (v) 282 multi-discipline Cochrane continuous outcomes across 134 reviews (`SMD`, MID ±0.20, spanning surgery, cardiology, neurology, obstetrics, and paediatrics). Across all five cohorts, `gradetrige` achieved positive BSS (0.155 to 0.347) and outperformed `p_statistical_ci_change`, with cluster-bootstrap 95% CIs excluding zero in the three largest cohorts (@tbl-expanded and Figure 6A).

| Expanded Cohort (Measure) | Groups / Waves (Shifts) | `gradetrige` AUC (95% CI) | BSS (95% CI) | `p_statistical_ci_change` AUC | ΔAUC vs. null-flip (95% CI) |
| --- | --- | --- | --- | --- | --- |
| Metapsy 15 open conditions (`SMD`) | 80 / 479 (138) | **0.858** (0.822 to 0.890) | 0.347 (0.274 to 0.414) | 0.543 (0.480 to 0.605) | **+0.315** (+0.245 to +0.385) |
| Cochrane multi-discipline (`SMD`) | 134 / 282 (143) | **0.740** (0.677 to 0.799) | 0.155 (0.036 to 0.264) | 0.600 (0.527 to 0.670) | **+0.140** (+0.064 to +0.216) |
| COVID-NMA adverse events (`RR`) | 9 / 55 (14) | **0.800** (0.660 to 0.923) | 0.200 (−0.113 to 0.483) | 0.612 (0.456 to 0.749) | **+0.187** (+0.058 to +0.348) |
| COVID-NMA clinical improvement (`RR`) | 6 / 33 (7) | **0.819** (0.742 to 0.935) | 0.205 (−0.462 to 0.531) | 0.591 (0.197 to 0.844) | +0.228 (−0.082 to +0.706) |
| COVID-NMA time-to-improvement (`HR`) | 6 / 14 (7) | **0.837** (0.417 to 1.000) | 0.321 (−1.408 to 0.689) | 0.378 (0.091 to 0.769) | +0.459 (−0.060 to +0.750) |

: Expanded multi-discipline and multi-outcome pre-extraction coherence across 863 additional waves/outcomes (`analysis/resultados/validacion-ampliada-metricas.csv`). {#tbl-expanded}

Second, because GRADE conclusions depend directly on the chosen clinical threshold, we ran systematic MID sensitivity sweeps (`analysis/29-sensibilidad-mid.R`) across COVID-NMA (±1%, ±2%, ±3%, ±5% RD), Metapsy (±0.15, ±0.20, ±0.24, ±0.30, ±0.50 SMD), and the *BMJ* living NMA human-truth primary set (`equivalence_margin` = none, ±1%, ±2%, ±3%, ±5%; @tbl-mid and Figure 6B). In COVID-NMA and Metapsy, event counts shifted with the MID (e.g., from 65 shifts at ±0.15 SMD to 49 at ±0.50 SMD in Metapsy), confirming that MID choice materially alters operational workload, yet `gradetrige` maintained high discrimination (AUC 0.808–0.932), positive BSS (0.245–0.434), and a consistent +0.171 to +0.244 AUC advantage over `p_statistical_ci_change` at every threshold (excluding zero at all five Metapsy thresholds). On *BMJ* human ratings, binary imprecision agreement remained 95.9% (κ = 0.778) up to the panel's published ±2% margin (where the 95% CI on κ was tightest: 0.301 to 1.000) but dropped sharply when the margin was misspecified to ±3% (91.9%, κ = 0.623) or ±5% (79.7%, κ = 0.396), demonstrating directly why matching the panel's clinical threshold is essential.

| Cohort & Threshold | Shifts / n | `gradetrige` AUC or Agreement (95% CI) | BSS or κ (95% CI) | ΔAUC vs. null-flip (95% CI) |
| --- | --- | --- | --- | --- |
| COVID-NMA (`RR`) MID ±1% | 16 / 62 | AUC 0.876 (0.667 to 0.931) | BSS 0.376 (−0.062 to 0.539) | **+0.173** (+0.041 to +0.375) |
| COVID-NMA (`RR`) MID ±2% (base) | 12 / 62 | AUC 0.932 (0.697 to 1.000) | BSS 0.415 (−0.198 to 0.660) | +0.171 (−0.056 to +0.353) |
| COVID-NMA (`RR`) MID ±3% | 15 / 62 | AUC 0.874 (0.658 to 0.942) | BSS 0.327 (−0.054 to 0.493) | **+0.244** (+0.083 to +0.402) |
| COVID-NMA (`RR`) MID ±5% | 13 / 62 | AUC 0.896 (0.670 to 0.953) | BSS 0.378 (−0.230 to 0.511) | **+0.233** (+0.101 to +0.512) |
| Metapsy (`SMD`) MID ±0.15 | 65 / 193 | AUC 0.902 (0.842 to 0.944) | BSS 0.434 (0.302 to 0.534) | **+0.178** (+0.109 to +0.257) |
| Metapsy (`SMD`) MID ±0.20 | 58 / 193 | AUC 0.861 (0.780 to 0.919) | BSS 0.363 (0.214 to 0.485) | **+0.179** (+0.103 to +0.271) |
| Metapsy (`SMD`) MID ±0.24 (base) | 60 / 193 | AUC 0.848 (0.778 to 0.902) | BSS 0.344 (0.205 to 0.456) | **+0.210** (+0.125 to +0.290) |
| Metapsy (`SMD`) MID ±0.30 | 52 / 193 | AUC 0.873 (0.820 to 0.907) | BSS 0.396 (0.301 to 0.471) | **+0.198** (+0.111 to +0.314) |
| Metapsy (`SMD`) MID ±0.50 | 49 / 193 | AUC 0.808 (0.728 to 0.882) | BSS 0.245 (0.110 to 0.383) | **+0.207** (+0.126 to +0.314) |
| *BMJ* human (n = 74) margin: none / ±1% | — | Agreement 95.9% (91.2% to 100%) | κ 0.778 (0.000 to 1.000) | — |
| *BMJ* human (n = 74) margin: ±2% (published) | — | Agreement 95.9% (90.9% to 100%) | κ **0.778** (0.301 to 1.000) | — |
| *BMJ* human (n = 74) margin: ±3% | — | Agreement 91.9% (86.1% to 97.1%) | κ 0.623 (0.000 to 0.858) | — |
| *BMJ* human (n = 74) margin: ±5% | — | Agreement 79.7% (67.1% to 92.8%) | κ 0.396 (0.000 to 0.732) | — |

: Sensitivity of pre-extraction discrimination (COVID-NMA, Metapsy) and human imprecision concordance (*BMJ* living NMA) to clinical MID and equivalence-margin thresholds (`analysis/resultados/sensibilidad-mid-*.csv`). {#tbl-mid}

![Expanded multi-discipline validation across 863 additional waves/outcomes in `RR`, `HR`, and `SMD` (Panel A) and sensitivity of AUC to clinical MID thresholds in Metapsy and COVID-NMA (Panel B). Generated by `analysis/05-figuras.R`.](figuras/fig6-mid-sensitivity-and-expanded.png)

---

## 5. Discussion and Limitations

### 5.1 Positioning: Where GRADE-Aware Surveillance Adds Value Over Null-Flip Triage

Evaluating `gradetrige` across engine-defined chronological waves and two independent human-truth benchmarks clarifies its exact operational niche:

1. **Modern living-evidence ecosystems with explicit clinical thresholds (Metapsy):** In continuous depression psychotherapy, effective interventions lie far from zero, so statistical null-crossing probability provides weak discrimination (AUC 0.639, BSS −0.148). Propagating MID, OIS, and prediction-interval gates through deterministic quadrature increased AUC by **+0.210** (to 0.848) and improved BSS to 0.344, deferring over half of update waves out-of-sample at 83.3% sensitivity.
2. **Guideline panels with explicit imprecision rules (*BMJ* living NMA):** When a panel publishes an explicit quantitative imprecision rule (null plus ±2% equivalence margin), `gradetrige` reproduced binary imprecision downgrading in 95.9%–98.0% of ratings and 4-tier certainty with κ ≈ 0.60—matching the upper range of inter-rater GRADE agreement reported in the methodological literature.
3. **Historical binary Cochrane reviews with implicit criteria:** When reviews are judged against the null without a shared explicit MID, statistical CI-change projection (`p_statistical_ci_change`, AUC 0.615 across 4 origins) captures virtually the same statistical signal as `rd_1pct` (0.611), while `rr_075` reaches 0.648. Both deterministic engines consistently outperformed `gemini-decision-1` (AUC 0.551 confirmatory, 0.561 development) given identical pre-extraction inputs, supporting transparent deterministic synthesis over black-box LLM probability queries for quantitative triage.

Taken together, these findings define what `gradetrige` is—and is not—designed to do: **`gradetrige` does not replace human judgement in historical reviews governed by implicit or shifting criteria; rather, it is the appropriate pre-extraction surveillance tool for modern living systematic reviews and living guidelines that specify explicit clinical MIDs or codified imprecision rules**, precisely where classical null-flip triage fails.

### 5.2 Limitations

1. **Non-statistical certainty changes and imprecision disagreement in Cochrane:** Historical Cochrane teams applied heterogeneous, often implicit imprecision criteria and revised risk-of-bias or indirectness judgements between updates. The fourth origin (`pdf`) confirmed this directly: even the post-extraction observed CI change had AUC 0.510–0.538 on those pairs, capping both pre-extraction AUC and calibration (BSS −0.140).
2. **Event count in the confirmatory Cochrane set:** Screening 1,629 binary update cases across four origins yielded 138 strictly linked confirmatory outcomes with 48 events—two events short of the 50-event threshold pre-specified for formal confirmatory hypothesis testing.
3. **Gap between internal coherence and prospective human pre-extraction validation:** Taken together, our empirical layers establish two complementary results separately—strong pre-extraction coherence in ecosystems with explicit MIDs (Section 4.1) and high post-extraction reproduction of explicit human panel rules (Section 4.2)—whereas in the only longitudinal pre-extraction test against human decisions (Cochrane, Section 4.3), `rd_1pct` matched `p_statistical_ci_change` (AUC 0.611 vs. 0.615) with negative BSS (−0.140). A blinded human-rater study protocol with 170 anonymised packets and fixed analysis scripts was prepared, but rater recruitment was not feasible for this study. Prospective **shadow-mode** evaluation alongside living-guideline teams applying Core GRADE 2/3 in real time (`log_human_decision()`, `evaluate_shadow_mode()`) therefore remains the essential next step before operational deployment.
4. **Scope of the LLM comparator:** `gemini-decision-1` tests a direct probabilistic decision query given the exact structured inputs of the deterministic engine, without free-text chain-of-thought reasoning or full-text GRADE guidance in context. Reasoning-oriented LLMs with structured prompting and access to full-text trial reports could behave differently and remain to be benchmarked in future work.
5. **MID sensitivity and domain boundaries:** Triage probabilities depend directly on the specified clinical MID. `gradetrige` surfaces all defaulted thresholds in `$prediction$assumptions$warnings`, flags raw `MD` without a contextualized MID as `[LIMITED_APPLICABILITY]`, and leaves qualitative signals (new harms, regulatory withdrawals, critical bias) to the mandatory human checklist.

---

## 6. Declarations

**Use of generative AI.** Generative AI coding assistants (Claude, Anthropic; Gemini, Google) were used in November and December 2026 to write and test code, run the analyses under the author's direction, and draft and edit the text. In addition, `gemini-decision-1` (Google) was evaluated empirically as a language-model comparator in Section 4.3 (Appendix C). The author directed the work, verified all code, data, results, and text, and takes full responsibility for them.

**Related work by the author.** Phase 1 reuses the deterministic quadrature method and frozen empirical priors of references [24] and [25] (summarized in Appendix B); this manuscript makes no claim about that method beyond what those preprints report.

---

## 7. Software Availability and Reproducibility

`gradetrige` v0.1.0 is open-source (MIT license) at `https://github.com/javier784/gradetrige`. All empirical tables and Figures 2–5 are reproduced from versioned R scripts in `analysis/` (note: script filenames in the repository retain their original Spanish development names, documented in `analysis/README.md`):

- Chronological retrospective validation (COVID-NMA and Metapsy) and Figures 2–6: `analysis/00-descargar.R` to `analysis/05-figuras.R`.
- *BMJ* living NMA concordance and transitions (Q2 and Q3): `analysis/27-bmj-lnma.R`.
- Expanded multi-discipline validation (`RR`, `HR`, `SMD`) and clinical MID sensitivity sweeps: `analysis/28-validacion-ampliada.R` and `analysis/29-sensibilidad-mid.R`.
- Cochrane *Summary of Findings* validation (development and confirmatory, including `gemini-decision-1`): `analysis/21-cochrane-casos.R` to `analysis/26-cochrane-gemini.R` (Cochrane full-text PDFs are downloaded via the Wiley TDM API and not redistributed).

---

## Appendix A: Rule-by-Rule Provenance Against Primary GRADE Guidance

`gradetrige` is a deterministic operationalisation of five primary GRADE Working Group publications—Core GRADE 2 (CG2 [1]), Core GRADE 3 (CG3 [2]), GRADE Guidance 34 (G34 [3]), GRADE Guidance 35 (G35 [4]), and GRADE Guidelines 26 (G26 [5])—using default profile `inst/rules/profile_default.yaml`. Every rule falls into one of three classes: **Literal** (matches guidance and threshold), **Operationalisation** (converts a guidance "consider" or range into an automatic rule), or **Own decision** (configurable parameter not specified in the guidance, flagged in `$prediction$assumptions$warnings`).

| Domain / Rule | Primary Guidance Source | `gradetrige` Default Implementation | Provenance Class |
| --- | --- | --- | --- |
| Target selection (`target = "auto"`) | CG2: null target permitted; focus on absolute effects | Uses MID when supplied, baseline risk present, or SMD; otherwise null | Operationalisation (auto-selection is own decision) |
| CI crosses 1 threshold | CG2 Fig. 4: rate down 1 level | Imprecision −1 | Literal |
| CI spans important benefit and harm | CG2 p. 1 / Fig. 4: usually / consider −2 | Automatic −2 when CI crosses both MID thresholds | Operationalisation |
| Equivalence margin under null target | *BMJ* m2980 [13] rule | No imprecision downgrade when entire CI lies within ±`equivalence_margin` | Literal (when enabled) |
| Large effect OIS trigger | CG2 p. 6 (>30%–40% RRR); G34 (>30% change) | Triggers OIS check at RR ≤ 0.70 or ≥ 1/0.70 = 1.43 (symmetric on log scale) | Operationalisation (1.43 upper bound is own decision) |
| Wide CI ratio on large binary effect | CG2 Fig. 4 & G34 Box 5: OR ≥ 2.5, RR ≥ 3.0 (consider −2) | Automatic −2 at OR ≥ 2.5 or RR ≥ 3.0 | Operationalisation |
| Binary and continuous OIS | CG2 p. 6: α = 0.05, β = 0.20, RRR 25%; continuous N = 800 | Power-based binary OIS (`ois_rrr = 0.25`); default 800 for continuous; N < OIS → −1 | Literal |
| Severe OIS deficit (< 30% OIS) | G34 §4.2 (30%–50% range); CG2 Fig. 4 (consider −2) | Automatic −2 when N_tot < 0.30 × OIS | Operationalisation |
| Ratio fallback without baseline risk | CG2 requires absolute MID | Configurable relative fallback RR 0.80 / 1.25 (flagged) | Own decision |
| Inconsistency (`i2_pi`, default) | CG3 discourages fixed I² cut-offs | −1 only when I² ≥ 0.50 AND prediction interval crosses target | Own decision (required in pre-extraction) |
| Inconsistency (`core_grade3`, audit) | CG3 Fig. 2 & 4: non-overlapping CIs on opposite sides | −1 when ≥ 1 non-overlapping pair spans target AND ≥ 1/3 of studies lie on opposite side | Operationalisation (`min_opposite_share = 1/3` own decision) |
| Inconsistency maximum downgrade | CG3 p. 5–6: rarely justify −2 | Capped at −1 across all bundled profiles | Literal |
| Pre-extraction RoB bounds | Outside the five GRADE guides (inspired by CINeMA [6]) | `optimistic_new`: round((1 − w_new) × R_0); `pessimistic_new`: adds −1 if w_new ≥ 0.30 | Own decision |
| Magnitude & Santesso statements | G26 Table 1 & Box 1 (point estimate; thresholds left to team) | Point estimate vs. user MID or default 2.5× / 5× MID multiples (flagged); `very_low` collapsed | Literal (mapping); own decision (default multiples) |

: Rule-by-rule mapping of `gradetrige` against primary GRADE guidance. {#tbl-appa}

---

## Appendix B: Phase 1 Frozen Empirical Priors (`surveillance_priors()`)

The four-dimensional quadrature in `project_update()` uses frozen empirical priors estimated once on the development half of the 2019 Cochrane Database of Systematic Reviews snapshot (Schwab, Kreiliger, and Held, 2021 [26]) and never refitted to COVID-NMA, Metapsy, BMJ, or confirmatory Cochrane outcomes:

| Prior Component | Mathematical Role | Binary Outcomes (`OR`, `RR`, `RD`) | Continuous / Other (`SMD`, `MD`, `HR`) |
| --- | --- | --- | --- |
| `i2_beta` (a, b) | Beta(a, b) prior on true I² combined with Biggerstaff-Tweedie Q likelihood [27] | (1.1026, 3.0494) | (1.2258, 1.1782) |
| `snr_mix` weights p | Zero-mean 3-component normal mixture on pooled SNR [28] | (0.4834, 0.4678, 0.0488) | (0.7581, 0.2382, 0.0037) |
| `snr_mix` variances s² | Component variances of pooled SNR shrinkage prior | (0.4974, 6.6303, 44.7131) | (3.7690, 18.9742, 252.0824) |
| `discordant` (share, scale) | Mixture weight and variance inflation factor for discordant new trials | (0.0203, 4.9283) | (0.0203, 4.9283) |

: Exact frozen hyperparameters returned by `surveillance_priors()` in `R/priors.R`. {#tbl-appb}

---

## Appendix C: Probabilistic LLM Comparator (`gemini-decision-1`) Specification

To benchmark deterministic quadrature against a dedicated probabilistic language-model endpoint under strictly matched inputs (`analysis/26-cochrane-gemini.R`), we queried Google's Gemini Decisions API (`https://generativelanguage.googleapis.com/v1beta/decisions`, model `gemini-decision-1`, paid tier) using a single binary probability question (`type = "noul"`, the API's native binary-probability question type). Unlike free-text chat completions, the Decisions API returns a native calibrated scalar probability in [0.01, 0.99] directly from the model's decision head without free-text sampling, post-hoc calibration, or a user-configurable temperature/seed parameter; consequently, it does not represent a reasoning-oriented LLM using chain-of-thought prompting or full-text GRADE manuals in context. Repeatability was verified empirically by issuing two independent runs over all 147 development cases and all 138 confirmatory cases (Pearson r = 1.000, mean and maximum absolute difference 0.0000 in both sets).

- **Exact question prompt (SHA-256 `b24244f44697bb0a05d17ac6cc71d3acfda337e1e58a3871d2fae6ba67dad58c`):**
  > *"The input describes one outcome of a Cochrane systematic review at its earlier version: the effect measure, the events and totals per arm of each included study, the GRADE certainty of evidence the review team stated for this outcome, and the number of levels they rated down per GRADE domain. It also gives the number of participants in each new study that the next version of the review added for this outcome (their results are not known). Will the review team state a different GRADE certainty level for this outcome in the next version, after adding the new studies?"*
- **Decision criteria:**
  - `true_description`: *"The certainty level in the next version differs from the earlier level (higher or lower)."*
  - `false_description`: *"The certainty level in the next version is the same as the earlier level."*
- **Matched JSON input schema:** Each request contains only `effect_measure` (`"risk ratio"` or `"odds ratio"`), `earlier_studies` (anonymised `"study 1"`, ..., `"study k"` with `events_intervention`, `total_intervention`, `events_control`, `total_control`), `stated_certainty_earlier`, `levels_rated_down_earlier` (for the five GRADE domains when reported in footnotes), and `new_studies_participants` (integer vector N_new). No review IDs, study names, PDF text, or later-version outcomes are ever sent.

---

## References

1. Guyatt G, Zeng L, Brignardello-Petersen R, et al. Core GRADE 2: choosing the target of certainty rating and assessing imprecision. *BMJ*. 2025;389:e081904.
2. Guyatt G, Schandelmaier S, Brignardello-Petersen R, et al. Core GRADE 3: rating certainty of evidence—assessing inconsistency. *BMJ*. 2025;389:e081905.
3. Zeng L, Brignardello-Petersen R, Hultcrantz M, et al. GRADE Guidance 34: update on rating imprecision using a minimally contextualized approach. *J Clin Epidemiol*. 2022;150:216-224.
4. Schünemann HJ, Neumann I, Hultcrantz M, et al. GRADE Guidance 35: update on rating imprecision for assessing contextualized certainty of evidence and making decisions. *J Clin Epidemiol*. 2022;150:225-242.
5. Santesso N, Glenton C, Dahm P, et al. GRADE Guidelines 26: informative statements to communicate the findings of systematic reviews of interventions. *J Clin Epidemiol*. 2020;119:126-135.
6. Nikolakopoulou A, Higgins JPT, Papakonstantinou T, et al. CINeMA: An approach for assessing confidence in the results of a network meta-analysis. *PLoS Med*. 2020;17(4):e1003082.
7. Viechtbauer W. Conducting meta-analyses in R with the metafor package. *J Stat Softw*. 2010;36(3):1-48.
8. Hartung J, Knapp G. A refined method for the meta-analysis of controlled clinical trials with binary outcome. *Stat Med*. 2001;20(24):3875-3889.
9. Higgins JPT, Thompson SG, Spiegelhalter DJ. A re-evaluation of random-effects meta-analysis. *J R Stat Soc Ser A*. 2009;172(1):137-159.
10. Cuijpers P, Turner EH, Koole SL, van Dijke A, Smit F. What is the threshold for a clinically relevant effect? The case of major depressive disorders. *Depress Anxiety*. 2014;31(5):374-378.
11. COVID-NMA Initiative. Living systematic review on COVID-19 treatments and vaccines. Zenodo. 2023. doi:10.5281/zenodo.14965887.
12. Metapsy Project. Psychotherapy for Adult Depression (`data-depression-psyctr`). Zenodo. doi:10.5281/zenodo.7254845.
13. Siemieniuk RAC, Bartoszko JJ, Ge L, et al. Drug treatments for covid-19: living systematic review and network meta-analysis. *BMJ*. 2020;370:m2980 (PMC7390912).
14. Shojania KG, Sampson M, Ansari MT, Ji J, Doucette S, Moher D. How quickly do systematic reviews go out of date? A survival analysis. *Ann Intern Med*. 2007;147:224-233. doi:10.7326/0003-4819-147-4-200708210-00179
15. Garner P, Hopewell S, Chandler J, et al. When and how to update systematic reviews: consensus and checklist. *BMJ*. 2016;354:i3507. doi:10.1136/bmj.i3507
16. Sutton AJ, Cooper NJ, Jones DR, Lambert PC, Thompson JR, Abrams KR. Evidence-based sample size calculations based upon updated meta-analysis. *Stat Med*. 2007;26:2479-2500.
17. Sutton AJ, Donegan S, Takwoingi Y, Garner P, Gamble C, Donald A. An encouraging assessment of methods to inform priorities for updating systematic reviews. *J Clin Epidemiol*. 2009;62:241-251. doi:10.1016/j.jclinepi.2008.04.005
18. Roloff V, Higgins JPT, Sutton AJ. Planning future studies based on the conditional power of a meta-analysis. *Stat Med*. 2013;32:11-24. doi:10.1002/sim.5524
19. Langan D, Higgins JPT, Gregory W, Sutton AJ. Graphical augmentations to the funnel plot assess the impact of additional evidence on a meta-analysis. *J Clin Epidemiol*. 2012;65:511-519. doi:10.1016/j.jclinepi.2011.10.009
20. Takwoingi Y, Hopewell S, Tovey D, Sutton AJ. A multicomponent decision tool for prioritising the updating of systematic reviews. *BMJ*. 2013;347:f7191. doi:10.1136/bmj.f7191
21. Bashir R, Surian D, Dunn AG. The risk of conclusion change in systematic review updates can be estimated by learning from a database of published examples. *J Clin Epidemiol*. 2019;110:42-49. doi:10.1016/j.jclinepi.2019.02.015
22. Bashir R, Dunn AG, Surian D. A rule-based approach for automatically extracting data from systematic reviews and their updates to model the risk of conclusion change. *Res Synth Methods*. 2021;12:216-225. doi:10.1002/jrsm.1473
23. Núñez J. Five published signals for updating meta-analyses, applied and evaluated: an exploratory and confirmatory study of when they work and when they can be used at all. Preprint. Zenodo; 2026. doi:10.5281/zenodo.22050351
24. Núñez J. Predicting whether an update will change the statistical significance of a meta-analysis: development and registered validation in Cochrane reviews. Preprint. Zenodo; 2026. doi:10.5281/zenodo.24684314
25. Núñez J. Predicting a change of statistical significance when meta-analyses are updated under restricted maximum likelihood and the Hartung-Knapp-Sidik-Jonkman interval: a registered evaluation in Cochrane reviews. Preprint. Zenodo; 2026. doi:10.5281/zenodo.24763824
26. Schwab S, Kreiliger G, Held L. Assessing treatment effects and publication bias across different specialties in medicine: a meta-epidemiological study using the Cochrane Database of Systematic Reviews. *BMJ Open*. 2021;11:e045942. doi:10.1136/bmjopen-2020-045942
27. Biggerstaff BJ, Tweedie RL. Incorporating variability in estimates of heterogeneity in the random effects model in meta-analysis. *Stat Med*. 1997;16:753-768.
28. van Zwet E, Schwab S, Senn S. The statistical properties of RCTs and a proposal for shrinkage. *Stat Med*. 2021;40:6107-6117. doi:10.1002/sim.9173

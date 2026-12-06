---
title: "gradetrige: Deterministic Dual-Phase GRADE Evidence Surveillance for Living Systematic Reviews and Clinical Practice Guidelines"
subtitle: "Methodological Paper and Software Architecture (Target Venues: Research Synthesis Methods / Journal of Clinical Epidemiology)"
author: "Javier Núñez"
date: "2026-12-05"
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

**Methods:** We developed `gradetrige` (v0.1.0), an open-source R/C++ package implementing deterministic dual-phase evidence surveillance without large language models. Phase 1 reuses a scale-free global restricted maximum likelihood (REML) solver, Cochrane's Hartung-Knapp-Sidik-Jonkman (HKSJ) decision tree, prediction intervals, and deterministic four-dimensional quadrature ($30 \times 3 \times 101 \times 5 = 45{,}450$ nodes, mirrored by a pure-R fallback) to project updated synthesis distributions using only baseline forest-plot data and the participant sample sizes ($N_{\text{new}}$) of arriving candidate trials. Phase 2 evaluates an auditable, YAML-configurable operationalisation of *Core GRADE 2* and *Core GRADE 3*, *GRADE Guidance 34* and *35*, weight-based Risk-of-Bias (RoB) dilution bounds, and *GRADE Guidelines 26* (Santesso) informative statements at every quadrature node, protected by an applicability-domain guard, a mandatory human qualitative safety checklist, and native FIPS 180-4 SHA-256 audit fingerprinting. We evaluated `gradetrige` across three empirical layers: (i) reproducible chronological retrospective validation on open living review data (COVID-NMA binary 28-day mortality and Metapsy continuous depression psychotherapy, 255 update waves), (ii) single-version and longitudinal concordance against published human panel ratings in the *BMJ* COVID-19 living network meta-analysis (v1–v5, incorporating its $\pm 2\%$ equivalence zone and published non-imprecision downgrades), and (iii) development and sealed confirmatory validation against published human GRADE certainty changes in Cochrane *Summary of Findings* tables, benchmarked against statistical comparators and a probabilistic language-model comparator (`gemini-decision-1`).

**Results:** Across 300 benchmark meta-analyses, the C++ REML solver matched `metafor::rma.uni()` to $< 10^{-8}$ ($1.13 \times 10^{-14}$ under matched convergence tolerance), achieved exact C++ versus pure-R parity ($< 10^{-10}$), and passed 2,264 automated expectations (0 failures). In reproducible chronological validation on engine-defined GRADE shifts—COVID-NMA (9 drugs, 97 unique RCTs, 65,449 participants, 62 waves, 12 shifts) and Metapsy (21 comparisons, 466 unique RCTs, 54,822 participants, 193 waves, 60 shifts)—`gradetrige` achieved AUC **0.932** (95% cluster-bootstrap CI 0.697 to 0.996; Brier 0.091, Brier skill score [BSS] 0.415) in COVID-NMA and AUC **0.848** (95% CI 0.774 to 0.905; Brier 0.141, BSS 0.344) in Metapsy. In Metapsy, `gradetrige` outperformed null-crossing probability by **+0.210 AUC** (95% CI +0.127 to +0.300), participant ratio by **+0.206** (+0.092 to +0.306), and study ratio by **+0.177** (+0.087 to +0.258), retaining 83.3% leave-one-comparison-out sensitivity while deferring 51.3% of waves. Against human panel ratings in the *BMJ* living NMA (primary set v1, v2, v4; $n = 74$ network comparisons), `gradetrige` agreed on binary imprecision downgrading in **95.9%** of ratings (95% CI 91.3% to 100%; Cohen's $\kappa = 0.778$) and achieved linearly weighted $\kappa = 0.607$ (95% CI 0.367 to 0.771; exact agreement 75.7%) on 4-tier certainty (sensitivity v5, $n = 99$: 98.0% binary imprecision agreement, $\kappa = 0.591$ on certainty; Q3 transitions, $n = 18$: 72.2% agreement vs. text, 83.3% vs. supplement). In Cochrane *Summary of Findings* tables, across the sealed confirmatory set (118 binary outcomes from 64 reviews, 39 human certainty changes), the untuned default engine (`rd_1pct`) discriminated human certainty changes with AUC **0.657** (95% CI 0.562 to 0.761; BSS $-0.069$) and the development-selected relative-threshold variant (`rr_075`) reached AUC **0.691** (95% CI 0.603 to 0.781), compared with AUC **0.669** (0.568 to 0.767) for statistical CI change, **0.648** (0.530 to 0.756) for participant ratio, and **0.583** (0.444 to 0.715; repeatability $r = 1.000$) for `gemini-decision-1`. Domain-level agreement with Cochrane authors was moderate for inconsistency ($\kappa = 0.539$ baseline, $0.534$ updated) and low for imprecision ($\kappa = 0.103$ to $0.194$).

**Conclusions:** Pre-extraction GRADE surveillance strongly outperforms statistical null-crossing triage when clinical decisions depend on non-null MIDs (such as continuous psychotherapy outcomes) and reproduces explicit panel imprecision rules with high concordance (*BMJ* living NMA). On historical Cochrane binary updates judged against the null, pre-extraction surveillance discriminates human certainty changes above chance and outperforms a probabilistic language model, though it does not exceed statistical CI-change projection because historical Cochrane imprecision judgments diverge substantially from codified rules.

---

## 1. Introduction

Living systematic reviews (LSRs) and living clinical practice guidelines represent the operational standard for keeping clinical evidence synchronized with rapid trial publication. Yet editorial teams, Cochrane review groups, and health technology assessment (HTA) agencies face a chronic triage bottleneck: continuous bibliographic surveillance identifies new randomized controlled trials (RCTs) far faster than methodologists can perform full-text extraction, Risk-of-Bias 2 (RoB 2) appraisal, meta-analytic synthesis, and GRADE panel deliberation.

Prioritising reviews for updating has a long history: survival analyses of review obsolescence [14], consensus criteria for when to update [15], sample-size and conditional-power calculations for updated meta-analyses [16–18], the extended funnel plot [19], a multicomponent decision tool [20], and models of conclusion change learned from published updates [21, 22]. In earlier work we evaluated five published statistical updating signals [23] and showed that whether an updated pooled confidence interval (CI) will change its status relative to the null can be predicted *before data extraction* from an existing forest plot and the participant sample sizes ($N_{\text{new}}$) of newly arriving trials, using deterministic numerical quadrature rather than Monte Carlo simulation, first under DerSimonian-Laird [24] and then under REML with the Hartung-Knapp-Sidik-Jonkman interval [25]. Phase 1 of `gradetrige` reuses that quadrature and its hyperparameters unchanged; what is new here is the GRADE-defined event, the rule engine that operationalises it, and its evaluation against both engine-defined chronological waves and published human GRADE judgements.

However, a statistical status change is not a change of conclusions: against the conclusion-change labels of Bashir and colleagues [22], even a change of significance that did occur was only weakly associated with a recorded change of conclusions in our exploratory analysis. Under modern GRADE methodology, conclusions synthesize **effect magnitude** relative to a contextualized minimal important difference (MID) with **certainty of evidence** (`high`, `moderate`, `low`, `very_low`). Consequently:

1. **Precision upgrades without null crossing:** When baseline certainty is *Low* or *Moderate* due to imprecision, adding one or two large concordant trials can resolve imprecision (crossing the optimal information size, OIS) and upgrade certainty—changing the clinical informative statement—even though the pooled CI never crosses the null.
2. **Inconsistency downgrades despite statistical significance:** Adding discordant trials can widen the prediction interval across clinical thresholds and trigger an inconsistency downgrade while the pooled CI still excludes zero.
3. **Failure of null-flip in non-null domains:** In clinical domains where effective interventions routinely show moderate-to-large effects far from zero (such as psychotherapy for depression), pooled CIs rarely cross zero during updates, rendering null-flip probability weak even when GRADE certainty and clinical statements shift in nearly one-third of update waves.

Simultaneously, proposals to automate evidence triage using large language models (LLMs) raise concerns regarding auditability, opaque reasoning chains unsuitable for committee minutes, and privacy risks when uploading unpublished trial data to external cloud APIs.

We developed `gradetrige` (v0.1.0; `https://github.com/javier784/gradetrige`) to unite a scale-free global REML/HKSJ quadrature engine in C++ with a deterministic, YAML-configurable rule engine that operationalises primary GRADE Working Group publications: *Core GRADE 2* [1], *Core GRADE 3* [2], *GRADE Guidance 34* [3], *GRADE Guidance 35* [4], and *GRADE Guidelines 26* [5]. Some rules follow the guidance literally, others convert a "consider" into an automatic step, and others expose thresholds that the guidance leaves to the review team (documented rule by rule in `docs/2026-12-02-reglas-del-motor-frente-a-las-guias.md`). Every output separates statistical predictions from non-automatic editorial recommendations, enforces an explicit applicability-domain guard, requires a human qualitative safety checklist, and stamps every run with native FIPS 180-4 SHA-256 fingerprints.

---

## 2. Dual-Phase Methodology and Algorithm

### 2.1 End-to-End Deterministic Algorithm Architecture

![End-to-end deterministic architecture of `gradetrige`, uniting pre-flight validation, Phase 1 global REML/HKSJ four-dimensional quadrature, Phase 2 Core GRADE 2/3 and Santesso evaluation, applicability guards, and mandatory human qualitative governance.](figuras/fig0-algorithm-flowchart.png)

### 2.2 Phase 1: Global REML Solver and Cochrane Decision Tree

Given $K$ baseline studies with effect estimates $y_i$ and known within-study sampling variances $v_i = \text{SE}_i^2$ ($i = 1, \dots, K$), the random-effects restricted log-likelihood for between-study variance $\tau^2 \ge 0$ is:

$$\ell_R(\tau^2) = -\frac{1}{2}\left[\sum_{i=1}^{K}\log(v_i + \tau^2) + \log\left(\sum_{i=1}^{K} w_i(\tau^2)\right) + \sum_{i=1}^{K} w_i(\tau^2)\left(y_i - \hat{\mu}(\tau^2)\right)^2\right]$$

where $w_i(\tau^2) = (v_i + \tau^2)^{-1}$ and $\hat{\mu}(\tau^2) = \sum_i w_i(\tau^2) y_i / \sum_i w_i(\tau^2)$. Standard Newton-Raphson or Fisher-scoring REML implementations can become trapped at local maxima or boundary points on multimodal $\ell_R(\tau^2)$ surfaces. `gradetrige` guarantees global optimality by scanning a scale-free logarithmic grid $\tau^2 \in \{0\} \cup \{s \cdot 10^g : g \in [-4, 4] \text{ by } 0.25\}$ (scaled by median $v_i$, extended by up to 60 doublings when the score remains positive), bracketing every sign change of the REML score equation $S_R(\tau^2) = \partial \ell_R / \partial \tau^2 = 0$, refining every root via Illinois regula falsi to relative tolerance $10^{-13}$, and selecting the candidate maximizing $\ell_R(\tau^2)$.

Confidence intervals follow Cochrane's Hartung-Knapp-Sidik-Jonkman (HKSJ) decision tree [8]. When $\hat{\tau}^2 > 0$ and $K > 2$, `gradetrige` computes the HKSJ scaling factor and optional truncated factor:

$$q_{\text{HKSJ}} = \frac{1}{K - 1}\sum_{i=1}^{K} w_i(\hat{\tau}^2)\left(y_i - \hat{\mu}(\hat{\tau}^2)\right)^2, \qquad q^* = \max(1, q_{\text{HKSJ}})$$

using $t_{K-1, 1-\alpha/2}$ quantiles; otherwise it falls back to the Wald interval. Prediction intervals (RevMan and Higgins-Thompson-Spiegelhalter modes [9], defined for $K > 2$) are computed as:

$$\text{PI}_{1-\alpha} = \hat{\mu} \pm t_{K-2,\, 1-\alpha/2}\sqrt{\hat{\tau}^2 + \widehat{\text{Var}}(\hat{\mu})}$$

### 2.3 Pre-Extraction Deterministic Quadrature and Weight-Based RoB Dilution

Let $M$ newly arriving candidate trials have known participant sample sizes $N_{\text{new}, 1}, \dots, N_{\text{new}, M}$. Their expected within-study variances are scaled from the baseline information-per-participant ratio $\bar{c} = \frac{1}{K}\sum_{i=1}^K v_i N_i$, giving $v_{\text{new}, j} = \bar{c} / N_{\text{new}, j}$. Rather than drawing Monte Carlo samples, `project_update()` integrates deterministically over a four-dimensional quadrature grid ($30 \times 3 \times 101 \times 5 = 45{,}450$ nodes) reusing the empirical priors estimated on the development half of the 2019 Cochrane snapshot [24, 25]:

1. **Baseline heterogeneity uncertainty (30 nodes):** Empirical Beta prior over $I^2 \in (0, 1)$ calibrated separately for binary (`OR`, `RR`) and continuous/other (`SMD`, `MD`, `HR`) outcomes via `surveillance_priors()`.
2. **Signal-to-noise mixture priors (3 components):** Three-component scale mixture $(p_c, s_c^2)$ capturing small, moderate, and large underlying true effects.
3. **Arriving-study effect grid (101 nodes):** Uniformly spaced standardized quantiles $z_q$ over the predictive distribution of the arriving trial effect $\tilde{y}_{\text{new}} \sim \mathcal{N}(\hat{\mu}_{\text{base}}, \sigma^2_{\text{pred}})$ with $\sigma^2_{\text{pred}} = \widehat{\text{Var}}(\hat{\mu}_{\text{base}}) + \tau^2 + v_{\text{new}}$, tracking any trimmed tail mass (`tail_mass_trimmed`).
4. **Discordance factor (5 nodes):** Empirical mixture allowing newly arriving trials to exhibit discordant heterogeneity relative to the baseline cluster.

At each quadrature node $r$ with normalized probability weight $\pi_r$ ($\sum_r \pi_r = 1$), `gradetrige` re-solves the global REML/HKSJ synthesis on the augmented $K + M$ studies, obtaining updated $(\hat{\mu}_r, \text{CI}_r, \text{PI}_r, I^2_r, \hat{\tau}^2_r)$ and the exact random-effects weight share contributed by the new trials:

$$w_{\text{new}, r} = \frac{\sum_{j=K+1}^{K+M} (\hat{\tau}^2_r + v_j)^{-1}}{\sum_{i=1}^{K+M} (\hat{\tau}^2_r + v_i)^{-1}}$$

To bound Risk-of-Bias uncertainty before full-text RoB 2 appraisal of unread candidate trials, `gradetrige` computes weight-based counterfactual dilution bounds (an own rounding rule inspired by, but distinct from, CINeMA's network contribution matrix [6]): under `status_quo`, baseline RoB penalty $R_0 \in \{0, -1, -2\}$ is retained; under `optimistic_new` (assuming new trials are low RoB), the effective RoB penalty is diluted by $(1 - w_{\text{new}, r}) R_0$ and rounded to integer GRADE tiers; under `pessimistic_new`, high-RoB arriving trials with substantial weight ($w_{\text{new}, r} \ge 0.30$) can increment RoB degradation by one level.

### 2.4 Phase 2: Deterministic Operationalisation of GRADE Rules

At every quadrature node $r$, `evaluate_grade_states()` applies four auditable rules encoded in institutional YAML profiles (`default`, `who`, `oncology`, `cardiology`). Because GRADE guidance deliberately leaves several thresholds to review teams, `gradetrige` flags any defaulted threshold in `$prediction$assumptions$warnings`:

- **Imprecision (*Core GRADE 2* [1] & *GRADE Guidance 34* [3]):** Checks whether $\text{CI}_r$ crosses the clinical target (contextualized MID when supplied, or null otherwise). Under `target = "null"`, an optional `equivalence_margin` (used, for example, in the *BMJ* COVID-19 living NMA [13]) prevents downgrading when the entire CI falls within $\pm \text{margin}$ on the absolute scale. When $\text{CI}_r$ excludes the target threshold, `gradetrige` evaluates total information size $N_{\text{tot}}$ against the OIS (default 800 for continuous outcomes, with `-2` if $N_{\text{tot}} < 0.30 \times \text{OIS}$ and `-1` if $N_{\text{tot}} < \text{OIS}$; power-derived binary OIS from `baseline_risk`). For large binary effects ($\text{RR} \le 0.70$ or $\ge 1/0.70$), wide CI ratios ($\text{CI}_{\text{hi}}/\text{CI}_{\text{lo}} \ge 2.5$ for `OR` or $\ge 3.0$ for `RR`) trigger a `-2` downgrade. Without `baseline_risk`, a configurable relative fallback (`magnitude_ratio_fallback`, default RR 0.80 / 1.25) is used and flagged as an assumption.
- **Inconsistency (*Core GRADE 3* [2]):** Two methods are available: `"i2_pi"` (default, required in `surveil_outcome()`), where high $I^2_r$ does not trigger a downgrade when $\text{PI}_r$ remains wholly on the same side of the target threshold, and `"core_grade3"` (available in `rate_grade_outcome()` and `audit_grade_update()`), which evaluates non-overlapping study CIs and point estimates on opposite sides of the threshold. Following *Core GRADE 3*, all bundled profiles cap inconsistency at `-1`.
- **Informative Statements (*GRADE Guidelines 26* [5]):** Effect magnitude (`trivial`, `small`, `moderate`, `large`) is classified strictly from the point estimate $\hat{\mu}_r$ relative to user-supplied or default MID multiples (`2.5` and `5` times the MID, flagged when defaulted) and mapped with certainty tier (`high`, `moderate`, `low`, `very_low`) to standardized bilingual statements (`en`/`es`). Certainty `very_low` collapses all magnitudes and directions into a single uncertain statement.
- **Editorial Triage Probabilities:** `surveil_outcome()` returns both the probability of a GRADE informative-statement shift $P(\text{GRADE shift}) = \sum_r \pi_r \mathbb{I}[\text{stmt}_r \neq \text{stmt}_0]$ and the full posterior distribution over certainty tiers `p_certainty`, from which the certainty-change probability is $1 - P(\text{certainty} = \text{baseline})$.

![Pre-extraction divergence between clinical GRADE statement shift probability and traditional statistical CI null-flip probability across candidate trial sample sizes (Panel A), and decomposition into GRADE upgrade versus downgrade probabilities (Panel B), computed directly by `gradetrige::surveil_outcome()`.](figuras/fig1-sensitivity-divergence.png)

### 2.5 Applicability-Domain Guard, Governance, and Audit Trail

To prevent overconfident extrapolation, `assess_applicability()` flags cases outside the validated HKSJ/Cochrane domain—specifically $K < 3$ baseline studies, raw `MD` without a contextualized MID, candidate batches $M > 10$, extreme candidate-to-candidate size ratios $> 15\times$, or quadrature tail truncation $> 1\%$—assigning `[LIMITED_APPLICABILITY]` unless a human qualitative safety trigger (`new_harm`, `regulatory_withdrawal`, `comparator_obsolete`, `critical_rob`) escalates the verdict to `[CRITICAL_SHIFT]`. Every returned object formally separates `$prediction` from `$recommendation` (`automated_clinical_decision = FALSE`, `requires_human_confirmation = TRUE`) and stamps native FIPS 180-4 SHA-256 digests of the input dataset and the active in-memory rule object.

---

## 3. Software Verification and Adversarial Audit

`gradetrige` was subjected to multi-layered numerical, methodological, and adversarial verification before empirical validation (@tbl-verify). The automated `testthat` suite passes **2,264 expectations** (0 failures, 0 warnings, 0 skipped) across C++ and pure-R engines.

| Verification Layer | Scope and Stress Test | Result |
| --- | --- | --- |
| Numerical parity vs. `metafor` | 300 diverse meta-analyses | Max diff $< 10^{-8}$ ($1.13 \times 10^{-14}$ matched tol.) |
| Global REML optimality | Bimodal surfaces vs. 400-point dense grid | 100% global optimum achieved |
| Scale invariance | $(y_i, \text{SE}_i)$ scaled $10^{-5}$ to $10^{5}$ | Invariant to $< 10^{-8}$ |
| Engine parity (`cpp` vs. `r`) | `OR`, `RR`, `SMD`, `MD`, `HR`; $M \in \{0, 1, 3\}$ | Max discrepancy $< 10^{-10}$ |
| Rule provenance & equivalence | All YAML profiles, equivalence margin, Core GRADE 3 | 1,671 expectations passed |
| Santesso Table 1 audit | Exhaustive `certainty x magnitude x direction` | 100% complete (`en`/`es`); `very_low` collapsed |
| Direction & RoB invariants | Sign negation symmetry; weight-dilution monotonicity | Exact invariance across all tests |
| Lossless bidirectional I/O | Round-trip `.zip`, `.rm5` XML, GRADEpro/MAGICapp | Zero silent loss (`on_loss = "error"`) |
| Cryptographic tamper check | Single-digit edit in `yi` or in-memory YAML | 100% detected by SHA-256 hashes |
| Public reference benchmark | 8 anonymised cases (`REF-01` to `REF-08`) | 8/8 passed in C++ and R |
| Automated test suite | `testthat::test_local()` | 2,264 passed, 0 failed, 0 warnings |

: Software verification and adversarial audit matrix for `gradetrige` v0.1.0. {#tbl-verify}

The package also ships with RevMan/GRADEpro/MAGICapp importers and exporters, parameterized Quarto committee reports (`render_triage_report()`), a local browser interface (`launch_web_app()`), portfolio batch surveillance (`triage_portfolio()`), and shadow-mode calibration helpers (`log_human_decision()`, `evaluate_shadow_mode()`, `calibrate_shadow_thresholds()`).

---

## 4. Empirical Validation

We evaluated `gradetrige` across three distinct validation layers with fully versioned scripts in `analysis/`: (1) reproducible chronological retrospective validation on engine-defined GRADE shifts in open living reviews, (2) external concordance against published human panel ratings in the *BMJ* COVID-19 living network meta-analysis, and (3) pre-specified development and sealed confirmatory validation against published human certainty changes in Cochrane *Summary of Findings* tables. All confidence intervals use cluster bootstrap (2,000 replicates) by comparison, drug, or Cochrane review to account for within-review correlation.

### 4.1 Reproducible Chronological Validation on Open Living Reviews (COVID-NMA and Metapsy)

We reconstructed chronological update waves directly from openly archived datasets (`analysis/00-descargar.R` to `04-metricas.R`, checksum-verified; full reproduction report in `docs/2026-12-02-reproduccion-validacion-retrospectiva.md`), totaling **30 clinical comparisons, 563 unique RCTs, 120,271 participants, and 255 chronological update waves**:

1. **Cohort 1 — Binary Mortality (`RR`), Acute Infectious Disease (COVID-NMA):** Final pharmacological RCT database of the WHO/Cochrane COVID-NMA Initiative (`doi:10.5281/zenodo.14965887`, CC-BY-4.0 [11]). Extracting all drug-versus-standard-care/placebo comparisons with $\ge 5$ informative RCTs for 28-day all-cause mortality yielded 9 drugs, 97 unique RCTs (99 study-comparison rows), $N = 65{,}449$ participants, and **62 chronological update waves** (12 observed GRADE statement shifts, prevalence 19.4%), sorted strictly by review entry date (`Date_Add`, MID $\pm 2\%$ absolute risk difference).
2. **Cohort 2 — Continuous Severity (`SMD`), Mental Health (Metapsy):** Open living meta-analytic database for adult depression psychotherapy (`data-depression-psyctr`, `doi:10.5281/zenodo.7254845` [12]). Extracting all 21 psychotherapy-versus-control comparisons with $\ge 6$ post-treatment RCTs yielded 466 unique RCTs (513 study-comparison rows), $N = 54{,}822$ participants, and **193 chronological update waves** (60 observed shifts, prevalence 31.1%), sorted by publication year against the published clinical MID ($\pm 0.24$ SMD [10]).

At every checkpoint, `surveil_outcome()` received only the baseline trials and the arriving participant sample sizes ($N_{\text{new}}$); baseline risk and baseline RoB were computed strictly from baseline trials to avoid leakage. Observed post-extraction transitions were evaluated with `audit_grade_update()`. Because this reference event is defined by the engine itself, this layer tests **internal pre-extraction coherence** rather than agreement with human panels (@tbl-dual and @tbl-cal).

| Metric (95% cluster-bootstrap CI) | Cohort 1: COVID-NMA (Binary `RR`) | Cohort 2: Metapsy (Continuous `SMD`) |
| --- | --- | --- |
| Clinical comparisons / unique RCTs | 9 drugs / 97 RCTs | 21 comparisons / 466 RCTs |
| Total randomized participants | 65,449 | 54,822 |
| Chronological waves / observed shifts | 62 / 12 (19.4%) | 193 / 60 (31.1%) |
| `gradetrige` AUC | **0.932** (0.697 to 0.996) | **0.848** (0.774 to 0.905) |
| `gradetrige` Brier / ref Brier / BSS | 0.091 / 0.156 / **0.415** ($-0.208$ to 0.661) | 0.141 / 0.214 / **0.344** (0.198 to 0.465) |
| Calibration intercept / slope | $-0.580$ / 1.675 | 0.019 / 0.860 |
| Mean `P(GRADE shift)`: shifted vs. stable | 61.7% vs. 17.7% (+44.1 pp) | 54.8% vs. 20.0% (+34.8 pp) |
| Leave-one-comparison-out sensitivity / specificity | 75.0% (50.0–95.6) / 86.0% (48.3–100) | 83.3% (80.3–87.9) / 66.9% (51.8–78.9) |
| Leave-one-comparison-out waves deferred | 74.2% (42.4–87.0) | 51.3% (39.1–61.4) |
| Comparator AUC: CI null-flip (`p_cambio_ic`) | 0.761 (0.552 to 0.866) | 0.639 (0.549 to 0.710) |
| Comparator AUC: participant ratio | 0.788 (0.600 to 0.938) | 0.642 (0.538 to 0.731) |
| Comparator AUC: study ratio | 0.673 (0.487 to 0.772) | 0.672 (0.584 to 0.748) |
| $\Delta$AUC `gradetrige` minus null-flip | +0.171 ($-0.034$ to +0.355) | **+0.210** (+0.127 to +0.300) |
| $\Delta$AUC `gradetrige` minus participant ratio | +0.143 ($-0.114$ to +0.300) | **+0.206** (+0.092 to +0.306) |
| $\Delta$AUC `gradetrige` minus study ratio | **+0.258** (+0.115 to +0.378) | **+0.177** (+0.087 to +0.258) |

: Reproducible chronological validation across 255 update waves (engine-defined GRADE shift event; `analysis/resultados/metricas.csv`). {#tbl-dual}

| Predicted `P(GRADE shift)` Bin | COVID-NMA Pred / Obs ($n$) | Metapsy Pred / Obs ($n$) |
| --- | --- | --- |
| `[0.0, 0.2]` | 5.5% / 0.0% ($n=33$) | 5.5% / 4.8% ($n=83$) |
| `(0.2, 0.4]` | 29.4% / 18.2% ($n=11$) | 27.4% / 30.8% ($n=39$) |
| `(0.4, 0.6]` | 46.3% / 16.7% ($n=6$) | 50.7% / 43.6% ($n=39$) |
| `(0.6, 0.8]` | 67.2% / 80.0% ($n=10$) | 67.6% / 78.9% ($n=19$) |
| `(0.8, 1.0]` | 85.1% / 50.0% ($n=2$) | 89.6% / 92.3% ($n=13$) |

: Out-of-the-box probability calibration across quintile bins (`analysis/resultados/*-calibracion-tramos.csv`). {#tbl-cal}

### 4.2 External Concordance Against Published Human Ratings: *BMJ* Living NMA (Q2 and Q3)

To evaluate whether `gradetrige` reproduces published human panel ratings when the panel's imprecision rule is explicitly stated, we extracted network odds ratios, 95% credible intervals, baseline risks, published certainty tiers, and domain downgrade reasons from the archived supplements of versions 1, 2, 4, and 5 of the *BMJ* COVID-19 drug-treatment living network meta-analysis (Siemieniuk et al., *BMJ* 2020;370:m2980 [13]; version 3 had no archived supplement; script `analysis/27-bmj-lnma.R`). Following the protocol (`docs/2026-12-02-protocolo-validacion-verdad-humana.md`), `rate_grade_outcome()` was configured with `target = "null"`, `equivalence_margin = 0.02` (matching the *BMJ* $\pm 2\%$ absolute risk-difference equivalence zone), derived baseline risks (mortality: 330 per 1,000 in v1–v2 and 130 per 1,000 in v4–v5; mechanical ventilation: 116 per 1,000), and the panel's published non-imprecision downgrades. Because version 5 combines heterogeneous severity tables (median absolute-effect discrepancies across MCMC summaries), versions 1, 2, and 4 ($n = 74$ network estimates) formed the primary analysis and version 5 ($n = 99$) a sensitivity analysis (@tbl-bmj).

| Subset ($n$ network estimates) | Binary imprecision agreement (95% CI) | Binary imprecision $\kappa$ (95% CI) | 4-tier certainty linear $\kappa$ (95% CI) | Exact 4-tier agreement | Imprecision levels (0–3) linear $\kappa$ |
| --- | --- | --- | --- | --- | --- |
| **Primary: v1, v2, v4** ($n = 74$) | **95.9%** (91.3% to 100%) | **0.778** (0.000 to 1.000) | **0.607** (0.367 to 0.771) | 75.7% (65.0% to 85.1%) | 0.571 (0.194 to 0.764) |
| Sensitivity: v5 ($n = 99$) | 98.0% (94.7% to 100%) | 0.823 (0.260 to 1.000) | 0.591 (0.389 to 0.746) | 73.7% (63.7% to 83.2%) | 0.327 (0.038 to 0.531) |
| Combined: v1, v2, v4, v5 ($n = 173$) | 97.1% (94.4% to 99.4%) | 0.799 (0.469 to 0.944) | 0.598 (0.419 to 0.738) | 74.6% (65.8% to 82.9%) | 0.434 (0.139 to 0.627) |

: Concordance between `gradetrige` (with $\pm 2\%$ equivalence margin) and published *BMJ* living NMA human ratings (Q2; cluster bootstrap by drug; `analysis/resultados/bmj-lnma-q2-concordancia.csv`). {#tbl-bmj}

In the primary set, sensitivity for binary imprecision downgrading was 97.0% (95% CI 93.0% to 100%) and specificity was 85.7% (50.0% to 100%); the wide lower bound on binary $\kappa$ reflects high prevalence of imprecision (67/74, 90.5%). For longitudinal transitions (Q3, descriptive), 18 consecutive drug-outcome pairs had archived supplements in both versions (5 from v1 to v2; 13 from v4 to v5): the engine's certainty-change indicator agreed with the published text transition in **13/18 (72.2%)** pairs and with the supplement table transition in **15/18 (83.3%)** pairs (`analysis/resultados/bmj-lnma-q3-transiciones.csv`).

### 4.3 Longitudinal Human-Truth Validation in Cochrane *Summary of Findings* Tables

To test pre-extraction anticipation against longitudinal human GRADE decisions without circularity, we linked consecutive versions of binary Cochrane meta-analyses (RR or OR) from three origins—the 2019 CDSR snapshot to its next RevMan update (`instantanea`), post-2019 RevMan version pairs (`pares_2019`), and pre-2019 versions reconstructed by study publication year (`reconstruida`)—directly to the certainty levels and domain-level downgrade footnotes printed in the full-text *Summary of Findings* tables (`analysis/21-cochrane-casos.R` to `26-cochrane-gemini.R`). Reviews were partitioned strictly into development (`development` split of `revtriage`) and a sealed confirmatory set (`validation` + `final` splits, excluding the 150 feasibility reviews).

In the **development set** (121 binary outcomes from 75 reviews; 50 human certainty changes; 35 two-domain changes among 102 outcomes with complete footnotes), we evaluated eight engine variants (`analysis/25-cochrane-ajuste.R`) and fixed two configurations for confirmatory testing before opening the confirmatory set (`docs/2026-12-05-plan-confirmatorio-cochrane-tablas.md`): the untuned default engine (`rd_1pct`: `target = "null"`, pooled control baseline risk, `i2_pi`) as primary, and the development-selected relative-threshold variant (`rr_075`: no baseline risk, fallback RR 0.75/1.33, `i2_pi`) as secondary. We also benchmarked against a probabilistic language-model comparator (`gemini-decision-1`, `analysis/26-cochrane-gemini.R`) given the exact same inputs as the engine (effect measure, earlier study counts, earlier stated certainty and domain downgrades, and arriving sample sizes $N_{\text{new}}$) and never the sealed outcome, run twice to measure repeatability (@tbl-cochrane).

| Set and Predictor | Outcomes / Events | Overall Certainty Change AUC (95% CI) | $\Delta$AUC vs. `rd_1pct` (95% CI) | Two-Domain Change AUC (95% CI) | Brier / BSS |
| --- | --- | --- | --- | --- | --- |
| **Development** (`rd_1pct`, default) | 121 / 50 | **0.663** (0.558 to 0.764) | — | **0.677** (0.551 to 0.784) | 0.265 / $-0.093$ |
| Development (`rr_075`, selected) | 121 / 50 | 0.615 | — | 0.626 | — |
| Development (`p_cambio_ic`) | 121 / 50 | 0.592 (0.468 to 0.697) | +0.071 ($-0.005$ to +0.156) | 0.647 (0.508 to 0.773) | — |
| Development (participant ratio) | 121 / 50 | 0.640 (0.540 to 0.732) | +0.023 ($-0.089$ to +0.145) | 0.644 (0.485 to 0.766) | — |
| Development (`gemini-decision-1`) | 121 / 50 | 0.582 (0.462 to 0.688) | +0.081 ($-0.039$ to +0.209) | 0.613 (0.470 to 0.738) | 0.256 / $-0.055$ |
| **Confirmatory** (`rd_1pct`, primary) | 118 / 39 | **0.657** (0.562 to 0.761) | — | 0.546 (0.431 to 0.663) | 0.236 / $-0.069$ |
| **Confirmatory** (`rr_075`, secondary) | 118 / 39 | **0.691** (0.603 to 0.781) | — | 0.542 (0.424 to 0.660) | — |
| Confirmatory (`p_cambio_ic`) | 118 / 39 | 0.669 (0.568 to 0.767) | $-0.012$ ($-0.093$ to +0.077) | 0.579 (0.465 to 0.686) | — |
| Confirmatory (participant ratio) | 118 / 39 | 0.648 (0.530 to 0.756) | +0.009 ($-0.112$ to +0.137) | 0.617 (0.480 to 0.737) | — |
| Confirmatory (study ratio) | 118 / 39 | 0.638 (0.508 to 0.766) | +0.019 ($-0.083$ to +0.121) | — | — |
| Confirmatory (`gemini-decision-1`) | 118 / 39 | 0.583 (0.444 to 0.715) | +0.074 ($-0.067$ to +0.212) | 0.561 (0.440 to 0.692) | 0.224 / $-0.012$ |

: Pre-extraction anticipation of human GRADE certainty changes in Cochrane *Summary of Findings* tables (`analysis/resultados/cochrane-*-tabla-metricas.csv` and `cochrane-confirmatorio-variantes.csv`; $\Delta$AUC positive favours `rd_1pct`). {#tbl-cochrane}

In the **sealed confirmatory set** (118 outcomes from 64 reviews: 71 `instantanea`, 25 `pares_2019`, 22 `reconstruida`; 39 human certainty changes, below the pre-specified 50-event threshold for formal confirmatory hypothesis testing and therefore reported with that caveat):

- **Discrimination (H1):** The primary untuned engine (`rd_1pct`) discriminated human certainty changes above chance (AUC 0.657, 95% CI 0.562 to 0.761; mean predicted probability 33.1% when certainty changed vs. 21.2% when stable, difference +11.9 pp, 95% CI +2.8 to +22.7 pp), though its lower confidence bound fell below the 0.60 target. The secondary variant (`rr_075`), which mirrors the historical GRADE handbook 25% relative-change rule used by most Cochrane teams of this period, exceeded 0.60 across the entire interval (AUC 0.691, 95% CI 0.603 to 0.781).
- **Comparators (H2):** No paired AUC difference against `rd_1pct` excluded zero. `rd_1pct` outperformed `gemini-decision-1` by +0.074 AUC (+0.081 in development), while `gemini-decision-1` showed virtually flat separation (28.0% vs. 26.7%, +1.4 pp, 95% CI $-1.8$ to +4.4 pp) despite exact repeatability across two independent runs ($r = 1.000$, max difference 0.000 in both development and confirmatory sets). On these binary null-target reviews, `rd_1pct` did not outperform `p_cambio_ic` ($-0.012$ AUC).
- **Domain-level agreement:** On the 113 confirmatory outcomes with complete footnotes, engine-versus-author agreement was moderate for inconsistency (linear $\kappa = 0.539$ baseline, 88.5% exact agreement; $\kappa = 0.534$ updated) and low for imprecision ($\kappa = 0.103$ baseline and $0.130$ updated under `rd_1pct`, improving to $\kappa = 0.144$ and $0.194$ under `rr_075`). Calibration was poor (BSS $-0.069$) because human review teams frequently changed certainty due to non-statistical domains (risk of bias, indirectness, or re-interpretation of existing trials) that pre-extraction sample sizes cannot observe.

---

## 5. Discussion and Limitations

### 5.1 When GRADE-Aware Surveillance Adds Value Over Null-Flip Triage

Evaluating `gradetrige` across both engine-defined chronological waves and published human GRADE judgements clarifies where GRADE-aware surveillance delivers concrete gains and where it reaches structural limits:

1. **Non-null clinical thresholds (Metapsy):** In continuous depression psychotherapy, effective interventions lie far from zero, so statistical null-crossing probability provides weak discrimination (AUC 0.639, BSS $-0.148$). Propagating MID, OIS, and prediction-interval gates through quadrature increased AUC by **+0.210** (to 0.848) and improved BSS to 0.344, deferring over half of update waves out-of-sample at 83.3% sensitivity.
2. **Explicit panel imprecision rules (*BMJ* living NMA):** When a guideline panel publishes an explicit quantitative imprecision rule (null plus $\pm 2\%$ equivalence margin), `gradetrige` reproduced binary imprecision downgrading in 95.9%–98.0% of ratings and 4-tier certainty with $\kappa \approx 0.60$—matching the upper range of inter-rater GRADE agreement reported in the literature (`docs/2026-12-04-revision-acuerdo-y-prediccion-grade.md`).
3. **Historical binary Cochrane reviews:** When reviews are judged against the null without a shared explicit MID, statistical CI-change projection (`p_cambio_ic`, AUC 0.669) already captures most of the predictable statistical signal, matching `rd_1pct` (0.657) and approaching `rr_075` (0.691). Both deterministic engines outperformed `gemini-decision-1` (AUC 0.583) when given identical pre-extraction inputs, supporting deterministic synthesis over black-box LLM probability queries for quantitative triage.

### 5.2 Limitations

1. **Non-statistical certainty changes and imprecision disagreement in Cochrane:** Historical Cochrane teams applied heterogeneous, often implicit imprecision criteria and revised risk-of-bias or indirectness judgements between updates. This caps both pre-extraction AUC and calibration (BSS $-0.069$) on observational Cochrane pairs.
2. **Event count in the confirmatory Cochrane set:** Although 1,537 binary update cases were screened, strict unique-row linkage to *Summary of Findings* tables yielded 118 confirmatory outcomes with 39 events—below the 50-event threshold pre-specified for formal confirmatory hypothesis testing.
3. **Engine-defined truth in COVID-NMA and Metapsy:** The 255 chronological waves in Section 4.1 evaluate internal coherence against `audit_grade_update()`, not human panel decisions. A blinded human-rater study protocol (`docs/2026-12-03-protocolo-evaluadores-humanos.md`) with 170 anonymised packets and fixed analysis scripts was prepared, but rater recruitment was not feasible for this study. Prospective shadow-mode calibration alongside editorial teams (`log_human_decision()`, `evaluate_shadow_mode()`) remains the appropriate next step before operational deployment.
4. **MID sensitivity and domain boundaries:** Triage probabilities depend directly on the specified clinical MID. `gradetrige` surfaces all defaulted thresholds in `$prediction$assumptions$warnings`, flags raw `MD` without a contextualized MID as `[LIMITED_APPLICABILITY]`, and leaves qualitative signals (new harms, regulatory withdrawals, critical bias) to the mandatory human checklist.

---

## 6. Declarations

**Use of generative AI.** Generative AI coding assistants (Claude, Anthropic; Gemini, Google) were used in November and December 2026 to write and test code, run the analyses under the author's direction, and draft and edit the text. In addition, `gemini-decision-1` (Google) was evaluated empirically as a language-model comparator in Section 4.3 (`analysis/26-cochrane-gemini.R`). The author directed the work, verified all code, data, results, and text, and takes full responsibility for them.

**Related work by the author.** Phase 1 reuses the deterministic quadrature method and empirical priors of references [24] and [25], which are available as preprints; this manuscript makes no claim about that method beyond what those papers report.

---

## 7. Software Availability and Reproducibility

`gradetrige` v0.1.0 is open-source (MIT license) at `https://github.com/javier784/gradetrige`. All empirical results in Section 4 are reproduced from versioned scripts in `analysis/`:

- Chronological retrospective validation (COVID-NMA and Metapsy): `analysis/00-descargar.R` to `analysis/04-metricas.R` (outputs in `analysis/resultados/metricas.csv` and `*-calibracion-tramos.csv`).
- *BMJ* living NMA concordance and transitions (Q2 and Q3): `analysis/27-bmj-lnma.R` (outputs in `analysis/resultados/bmj-lnma-q2-concordancia.csv` and `bmj-lnma-q3-transiciones.csv`).
- Cochrane *Summary of Findings* validation (development and confirmatory): `analysis/21-cochrane-casos.R` to `analysis/26-cochrane-gemini.R` (outputs in `analysis/resultados/cochrane-*-tabla-metricas.csv` and `cochrane-confirmatorio-variantes.csv`; Cochrane full-text PDFs are downloaded via the Wiley TDM API and not redistributed).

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

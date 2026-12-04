# Blinded rater study of gradetrige: protocol draft

Status: draft, not registered. To be registered on OSF before any rater is recruited.
Date: 3 December 2026.
Engine under test: the gradetrige commit named at registration; no rule may change after it.

## 1. Why this study

The retrospective validations (COVID-NMA, Metapsy) define a certainty change with the engine's own rules, so they show the engine is internally coherent, not that it agrees with people. The Cochrane abstract linkage gives human labels but too few of them: 33 development outcomes, with no record of why the certainty moved (see `analysis/resultados/cochrane-*-desarrollo-*`). This study produces human labels on demand, for the domains the engine claims to model, with the reasons written down.

## 2. Questions

- **Q-A, agreement.** Does the engine rate imprecision and inconsistency as GRADE methodologists do, about as well as the methodologists agree with each other?
- **Q-B, anticipation.** Given only the baseline evidence and the sizes of the new studies, does the engine's probability of a certainty change discriminate the changes the methodologists later rate as well as the methodologists' own forecasts do?

## 3. Materials

- **Source.** Open data only, so packets can go to external raters:
  - every Metapsy database whose repository carries the Open Data Commons Attribution licence, each pinned to a commit (`analysis/fuentes/metapsy-bases-commits.csv`);
  - COVID-NMA, 28-day mortality (CC BY 4.0).
  Seven Metapsy databases without a licence file, including adult depression, are left out unless Metapsy confirms their terms.
- **Meta-analyses.** One per comparison, with at least 4 studies. Study rows follow `analysis/02-olas-metapsy.R`; the year comes from the year column, or else from the study label.
- **Sample.** One chronological wave per meta-analysis, drawn at random with seed 20261203 (`analysis/30-evaluadores-paquetes.R`). No rater sees two waves of the same evidence, so nothing is remembered from one packet to the next. The draw gave 105 eligible meta-analyses: 10 go to the calibration exercise and 95 to the study.
- **Two panels.** Panel A gets one wave of each of the 95 study meta-analyses (packets P001 to P095). Panel B gets another wave of the same meta-analyses where one exists (75 packets, Q001 to Q075), drawn after panel A so panel A is unchanged. A rater belongs to one panel only, so no rater sees two waves of the same evidence. In all: 170 study packets. The SHA-256 of every packet is in `analysis/resultados/evaluadores-paquetes-registro.txt`.
- **Packet per wave.** Every packet is built by script from the same data the engine reads, and stored with its SHA-256. Study labels are replaced by «Study 1..k» in year order, so a rater cannot look up the published update. Each packet contains:
  - the forest plot and the pooled estimate with its 95% CI and prediction interval;
  - I², tau², k and the total number of participants;
  - the baseline risk (binary outcomes only), and the decision threshold (null, or the minimal important difference where the source defines one).
- **Fixed domains.** Risk of bias, indirectness and publication bias are stated in the packet and are not rated. The raters judge only imprecision and inconsistency, so the comparison isolates what the engine computes.
- **Disclosure.** The engine's rules were written with the retrospective results in view. That does not contaminate the truth here, because the truth is the raters' judgment, but it is reported.

## 4. Raters and procedure

- **Raters.** Six methodologists, three per panel, who have built at least five GRADE evidence profiles or have formal GRADE Working Group training. Recruited and paid by the study lead. None of them has seen the engine's output or code.
- **Session 1, baseline only.** For each wave, in random order:
  - the level (0, -1, -2) for imprecision and for inconsistency, with a one-line reason;
  - a forecast from 0 to 100: «How likely is the certainty of this outcome to change once studies with these sample sizes are added?».
  The forecast is shown only the number and size of the new studies, the same information the engine gets.
- **Session 2, at least two weeks later, update only.** The same ratings on the updated evidence, in a new random order, without the session 1 answers at hand.
- **Independence.** Raters work alone. Disagreements are resolved by discussion only after all independent ratings are locked. The independent ratings serve Q-A; the consensus serves as the truth for Q-B.
- **Calibration exercise.** Before session 1, the ten calibration packets (C01 to C10, from meta-analyses outside the study sample) are rated and discussed. They are excluded from the analysis.

## 5. Outcomes and analysis

**Q-A, agreement (primary):**
- **Two-domain certainty.** For raters and engine alike: high (4) plus the imprecision and inconsistency levels, floored at very low (1). Risk of bias is printed for context and enters neither side, so no rater can translate it differently.
- **Statistic.** Linear-weighted kappa between the engine and each rater on two-domain certainty, averaged over raters, minus the mean pairwise kappa among raters. Updated evidence (session 2).
- **Hypothesis.** Non-inferiority: the lower bound of the 95% CI of the difference is above -0.10.
- **CI.** Bootstrap with B = 2000, resampling meta-analyses (clusters) and, within each replicate, the rater set.
- **Secondary.** The same statistic per domain and at baseline (session 1); per-rater kappas; and how often the engine's reason matches the rater's reason when both downgrade.

**Q-B, anticipation (primary):**
- **Event.** The consensus two-domain certainty of the update differs from that of the baseline.
- **Predictors.**
  - The engine, from the baseline: `1 - p_certainty[baseline]` from `surveil_outcome()`, starting from its own two-domain baseline (both sides rate the same two domains, so no calibration to the raters is needed).
  - The raters' mean forecast.
  - Each rater's forecast.
  - The comparators of the retrospective analysis: the probability the CI crosses the threshold, and the ratio of new to existing participants and of new to existing studies.
- **Hypothesis.** The engine anticipates better than chance: the lower bound of the 95% CI of its AUC is above 0.60.
- **Head-to-head against the raters (secondary, estimation only).** The difference in AUC between the engine and the raters' mean forecast, with its 95% CI. No test: the simulation shows that no feasible sample has power for a non-inferiority margin of -0.05.
- **Secondary.** Calibration (intercept and slope), Brier skill score, and sensitivity and specificity at the threshold fixed in the retrospective protocol.

**Analysis rules:**
- **Engine configuration.** Default rules, `target = "mid"`, with the thresholds printed in each packet: an SMD of 0.24 (Metapsy) and a risk difference of 0.02 at the pooled control-arm risk (COVID-NMA), as in `analysis/03-vigilancia.R`. No other setting.
- **Resampling.** The two panels share meta-analyses, so the primary bootstrap resamples meta-analyses (each with its one or two packets), with seed 20261203. As a sensitivity analysis, it resamples source databases instead, since meta-analyses from one database share a population.
- **Q-A across panels.** Kappas are computed within each panel (engine against that panel's raters, and among them) and averaged with weights equal to the number of packets.
- **Missing data.** None is imputed. A wave that a rater leaves unrated drops from that rater's pairs only.

## 6. Size

- **Basis.** In Metapsy, 60 of 193 engine-defined waves changed (31%); the simulation assumes that rate. The rate under human ratings is unknown.
- **Simulation.** `analysis/31-evaluadores-tamano.R`, 400 data sets by 400 bootstrap replicates, results in `analysis/resultados/evaluadores-tamano-{95,170,200}.csv`. Power with 170 packets:

| Question | Scenario | Power |
|---|---|---|
| Q-A, kappa difference above -0.10 | engine as good as a rater | 0.90 |
| Q-A | engine somewhat worse | 0.55 |
| Q-B, engine AUC above 0.60 | engine AUC 0.75 | 0.95 |
| Q-B | engine AUC 0.70 | 0.59 |
| Q-B head-to-head, non-inferiority -0.05 | engine and raters both 0.75 | 0.22 |

- **Limit of the simulation.** It treats packets as independent; panels A and B share meta-analyses, so the real precision is somewhat lower. The seven Metapsy databases without a licence file would add about 40 meta-analyses if Metapsy confirms their terms; that decision is made before registration, and no packet is added after it.
- **Fallback with three raters.** If only three raters are found, panel A alone runs (95 packets). Power then falls to 0.67 for Q-A and 0.71 for Q-B, and the report says so.

## 7. Order of work

1. Write the sample and packet script; commit; publish the SHA-256 of the packets. Done: panel A in commit 2d05f62, panel B in 716ef70, record 8dccdcf.
2. Write the size simulation; commit. Done: commits 7fa9613, 716ef70, 74e0efa.
3. Fix the analysis and the booklets. Done: `analysis/32-evaluadores-cuadernillos.R` and `analysis/33-evaluadores-analisis.R` (commit 91bfa8d), booklets recorded in 82c1af3. A rehearsal on simulated responses runs end to end; a control in which the consensus equals the engine gives AUC 0.82 with 49 of 170 changes, so the code measures what it claims.
4. Register this protocol on OSF with the engine commit, the packet hashes and the booklet hashes.
5. Recruit the raters and run the calibration exercise.
6. Run session 1, then session 2 after two weeks, then the consensus.
7. Run the engine once on the 170 packets from the registered commit; run the registered analysis.

## 8. Decisions for the study lead

- Who the six raters are (or three, with the fallback), how they are recruited, and their payment.
- Whether the forms run on a shared spreadsheet or on a small form page. The data must stay identical either way.
- Whether to write to Metapsy about the terms of the seven databases without a licence file (draft: `docs/2026-12-03-borrador-correo-metapsy.md`).
- Whether to add BMJ LNMA waves as a second source. It has published human ratings for each version, which allows a check of the panel against the raters.

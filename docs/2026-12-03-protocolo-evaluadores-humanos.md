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

- **Source.** Update waves from the COVID-NMA and Metapsy pipelines (`analysis/01-olas-covid-nma.R`, `analysis/02-olas-metapsy.R`). Each wave has study-level data for the baseline and for the update.
- **Sample.** 150 waves, drawn with seed 20261203, at most 6 per meta-analysis. The draw is stratified by source and by tertile of the engine's predicted probability, so that low, middle and high predictions are all represented.
- **Packet per wave.** Every packet is built by script from the same data the engine reads, and stored with its SHA-256. It contains:
  - the forest plot and the pooled estimate with its 95% CI and prediction interval;
  - I², tau², k and the total number of participants;
  - the baseline risk (binary outcomes only), and the decision threshold (null, or the minimal important difference where the source defines one).
- **Fixed domains.** Risk of bias, indirectness and publication bias are stated in the packet and are not rated. The raters judge only imprecision and inconsistency, so the comparison isolates what the engine computes.
- **Disclosure.** The engine's rules were written with the retrospective results in view. That does not contaminate the truth here, because the truth is the raters' judgment, but it is reported.

## 4. Raters and procedure

- **Raters.** Three methodologists who have built at least five GRADE evidence profiles or have formal GRADE Working Group training. Recruited and paid by the study lead. None of them has seen the engine's output or code.
- **Session 1, baseline only.** For each wave, in random order:
  - the level (0, -1, -2) for imprecision and for inconsistency, with a one-line reason;
  - the resulting certainty, starting from high for randomised evidence;
  - a forecast from 0 to 100: «How likely is the certainty of this outcome to change once studies with these sample sizes are added?».
  The forecast is shown only the number and size of the new studies, the same information the engine gets.
- **Session 2, at least two weeks later, update only.** The same ratings on the updated evidence, in a new random order, without the session 1 answers at hand.
- **Independence.** Raters work alone. Disagreements are resolved by discussion only after all independent ratings are locked. The independent ratings serve Q-A; the consensus serves as the truth for Q-B.
- **Calibration exercise.** Before session 1, ten waves outside the sample are rated and discussed. They are excluded from the analysis.

## 5. Outcomes and analysis

**Q-A, agreement (primary):**
- **Statistic.** Linear-weighted kappa between the engine and each rater on certainty from the two domains, averaged over raters, minus the mean pairwise kappa among raters. Updated evidence (session 2).
- **Hypothesis.** Non-inferiority: the lower bound of the 95% CI of the difference is above -0.10.
- **CI.** Bootstrap with B = 2000, resampling meta-analyses (clusters) and, within each replicate, the rater set.
- **Secondary.** The same statistic per domain and at baseline (session 1); per-rater kappas; and how often the engine's reason matches the rater's reason when both downgrade.

**Q-B, anticipation (primary):**
- **Event.** The consensus certainty of the update differs from the consensus certainty of the baseline.
- **Predictors.**
  - The engine, from the baseline: `1 - p_certainty[baseline]`, with the profile fixed to the consensus baseline certainty, as in `analysis/22-cochrane-motor.R`.
  - The raters' mean forecast.
  - Each rater's forecast.
  - The comparators of the retrospective analysis: the probability the CI crosses the threshold, and the ratio of new to existing participants and of new to existing studies.
- **Hypothesis.** Non-inferiority of the engine's AUC against the raters' mean forecast, margin -0.05. If it holds, superiority is tested next (lower bound above 0), with no alpha spent before.
- **Secondary.** Calibration (intercept and slope), Brier skill score, and sensitivity and specificity at the threshold fixed in the retrospective protocol.

**Analysis rules:**
- **Clustering.** Every interval is a cluster bootstrap by meta-analysis with seed 20261203.
- **Missing data.** None is imputed. A wave that a rater leaves unrated drops from that rater's pairs only.

## 6. Size

- **Basis.** In Metapsy, 60 of 193 waves changed (31%). With 150 waves, about 45 events are expected.
- **Precision.**
  - An AUC near 0.75 with 45 events has a 95% CI half-width of about 0.08.
  - A kappa near 0.6 among three raters has a standard error of about 0.05.
  - The kappa difference in Q-A has an expected half-width of about 0.08, enough to test the -0.10 margin.
- **Before registration.** A simulation script that reproduces these figures under the same bootstrap is committed and cited in the registration. Writing it is still pending.

## 7. Order of work

1. Write the sample and packet script; commit; publish the SHA-256 of the 150 packets.
2. Write the size simulation; commit.
3. Register this protocol on OSF with the engine commit and the packet hashes.
4. Recruit the raters and run the calibration exercise.
5. Run session 1, then session 2 after two weeks, then the consensus.
6. Run the engine once on the 150 packets from the registered commit; run the registered analysis.

## 8. Decisions for the study lead

- Who the three raters are, how they are recruited, and their payment.
- Whether the forms run on a shared spreadsheet or on a small form page. The data must stay identical either way.
- Whether to add BMJ LNMA waves as a second source. It has published human ratings for each version, which allows a check of the panel against the raters.

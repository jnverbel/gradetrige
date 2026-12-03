# Guía de revisión (`REVIEW.md`) — `gradetrige`

Verificar únicamente los puntos cuyo disparador aparezca en el `git diff`.

- **Si el diff toca `src/reml_quadrature.cpp` o `R/fallback-r.R`:**
  - Los hiperparámetros de `surveillance_priors()` y la rejilla `30 x 3 x 101 x 5` son parte congelada del modelo generativo: no modificarlos sin validación empírica expresa.
  - `reml_tau2()` debe hallar el máximo global de la verosimilitud restringida (no un máximo local de Fisher scoring): comprobar contra `metafor::rma.uni(..., method = "REML", control = list(threshold = 1e-12))` con tolerancia `< 1e-8` en los 300 casos de referencia y contra búsqueda por fuerza bruta en casos bimodales.
  - El motor C++ (`engine = "cpp"`) y el respaldo en R puro (`engine = "r"`) deben coincidir dentro de `1e-11` en `reml_tau2()`, `analyse_meta()` y `project_update()`.
  - La condición del árbol de decisión de Cochrane (`tau2 > 0` y `k > 2`) debe usar desigualdad estricta `> 0` sin tolerancia absoluta para conservar invarianza exacta de escala.
  - Repetir al menos estas mutaciones y comprobar que alguna prueba falla: grados de libertad HKSJ (`K - 1`), desigualdad `tau2 > 0`, encogimiento mezcla-normal (`shrink`) y razón de desviaciones esperadas (`dev`).
- **Si el diff toca `R/grade-engine.R`, `R/grade-profile.R`, `R/i18n.R` o `inst/rules/*.yaml`:**
  - El objetivo de calificación (`target_zone`) y la categoría de magnitud de Santesso (`Table 1`, GRADE 26) dependen del **estimador puntual**, nunca de los extremos del intervalo de confianza.
  - Cuando la certeza resultante es `very_low`, todas las magnitudes deben colapsar en la declaración de incertidumbre de Santesso (`very_low:uncertain`).
  - La suma de `p_certainty` y la suma de `p_transition` en `surveil_outcome()` deben ser exactamente `1` (tolerancia `1e-12`).
  - Ninguna bandera cualitativa `NA` (no verificada) en `qualitative_checklist()` puede tratarse en silencio como `FALSE` verificado.
  - Repetir mutaciones sobre las compuertas de imprecisión (`or_ci_ratio_two_levels`, `rr_ci_ratio_two_levels`, cruce de 1 vs. 2 umbrales MID) e inconsistencia (`require_pi_cross_threshold`, `i2_serious`) comprobando que las pruebas de mutación fallan.
- **Si el diff toca `src/sha256.cpp` o `R/audit-trail.R`:**
  - `sha256_digest()` en C++ y `sha256_raw_r()` en R puro deben coincidir exactamente en los 64 caracteres hexadecimales sobre vectores de prueba FIPS 180-4 (cadena vacía, `"abc"` y entradas multibloque `> 64` bytes).
- **Si el diff toca `R/importers.R` o `R/validate-inputs.R`:**
  - `validate_inputs()` nunca debe dejar pasar errores estándar `<= 0`, valores `NA`/`Inf`, medidas mezcladas ni `K < 2` hacia C++.
  - `triage_portfolio()` debe aislar cualquier desenlace defectuoso como `[ERROR_ISOLATED]` sin abortar el resto del portafolio.
- **Si el diff añade archivos en la raíz o cambia dependencias en `DESCRIPTION`:**
  - Actualizar `.Rbuildignore` y `README.md`, comprobar `nrow(spelling::spell_check_package()) == 0` y verificar `0 errors | 0 warnings | 0 notes` en `R CMD check --no-manual`.
- **Si el diff toca `analysis/` o un documento de `docs/` que cite cifras empíricas:**
  - Toda cifra citada debe salir de un archivo de `analysis/resultados/`; comprobarla fila por fila.
  - Las reglas de `analysis/README.md` deben estar escritas antes de la corrida; un cambio posterior se marca como tal y no se presenta como prefijado.
  - `surveil_outcome()` solo puede recibir la línea base y `n_new`: comprobar que el riesgo basal, el sesgo y cualquier umbral salen de la línea base y no de los estudios nuevos ni de la base final.
  - Los nombres de las medidas deben decir lo que el código calcula (por ejemplo, «tramos fijos» y no «quintiles»).
- **Si el diff toca `inconsistency$method: core_grade3`:** probar un estimador agrupado en la zona trivial flanqueado por estudios de beneficio y de daño importantes (defecto corregido el 2-dic: los dos lados contaban como «no apoyan»).

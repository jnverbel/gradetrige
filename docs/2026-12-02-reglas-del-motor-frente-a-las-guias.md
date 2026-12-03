# Reglas del motor GRADE frente a las guías

Fecha: 2 de diciembre de 2026. Responde al punto 7 de la evaluación frente a revisores y al
apartado P4 de su plan de blindaje.

## Para qué sirve este documento

`gradetrige` no aplica las guías GRADE al pie de la letra: las convierte en reglas automáticas
(una **operacionalización determinista**). En ese paso hay tres clases de reglas:

- **Literal**: el motor hace lo que la guía dice, con el mismo umbral.
- **Operacionalización de un «considerar»**: la guía pide un juicio («consider rating down»,
  «usually», un rango de valores) y el motor lo vuelve automático o escoge un valor del rango.
- **Decisión propia**: la regla o el número no aparecen en las guías revisadas. Es de
  `gradetrige` y así debe declararse.

## Fuentes leídas

Se leyó el texto primario de los cinco PDF de `referencias/` (fuera del repositorio). Las
páginas son las de la revista.

| Clave | Referencia |
|---|---|
| CG2 | Guyatt G et al. Core GRADE 2: choosing the target of certainty rating and assessing imprecision. BMJ 2025;389:e081904 |
| CG3 | Guyatt G et al. Core GRADE 3: rating certainty of evidence, assessing inconsistency. BMJ 2025;389:e081905 |
| G34 | Zeng L et al. GRADE Guidance 34: update on rating imprecision using a minimally contextualized approach. J Clin Epidemiol 2022;150:216-224 |
| G35 | Schünemann HJ et al. GRADE Guidance 35: update on rating imprecision for assessing contextualized certainty of evidence and making decisions. J Clin Epidemiol 2022;150:225-242 |
| G26 | Santesso N et al. GRADE guidelines 26: informative statements to communicate the findings of systematic reviews of interventions. J Clin Epidemiol 2020;119:126-135 |

Ninguno de los cinco trata el riesgo de sesgo ni CINeMA; las filas de sesgo lo dicen.

Las líneas de código remiten al commit que acompaña este documento: `R/grade-engine.R` salvo que
se indique otro archivo, y los valores entre paréntesis son los del perfil `default`
(`inst/rules/profile_default.yaml`).

## Tabla regla por regla

### Objetivo de certeza

| Regla | Qué dice la guía | Qué hace el motor | Clase |
|---|---|---|---|
| Umbral contra el que se califica | CG2, p. 1: «Core GRADE users may use the null threshold [...] when wanting to minimise value judgments». CG2, p. 3: los usuarios «must focus on absolute (ie, risk differences) rather than relative effects». | Líneas 138-143: con `target = "auto"` usa el MID si hay MID explícito, riesgo basal o la medida es SMD; si no, el nulo. Con SMD sin MID toma 0,2 de `magnitude_smd` como MID. | Operacionalización. Elegir el objetivo sin preguntar, y tomar 0,2 DE como MID para SMD, son decisiones propias. |

### Imprecisión

| Regla | Qué dice la guía | Qué hace el motor | Clase |
|---|---|---|---|
| El IC cruza un umbral: bajar uno | CG2, fig 4, p. 4: «Does CI cross threshold? [...] Rate down one level». | Líneas 251-253 (MID) y 276 (nulo): −1. | Literal. |
| El IC incluye beneficio y daño importantes: bajar dos | CG2, p. 1: «will usually rate down two levels if the CI includes both an important benefit and an important harm». CG2, fig 4: «Consider rating down two levels if: CI crosses two thresholds». | Líneas 255-256: −2 siempre que ocurre. | Operacionalización de un «considerar» («usually»). |
| Estimador en la zona trivial cuyo IC llega a un efecto moderado: bajar dos | CG2, fig 4, segundo criterio: bajar dos si el enunciado adecuado es «may» y no «likely». No hay umbral numérico. | Líneas 257-258: −2 si el IC supera el umbral moderado (2,5 × MID por defecto). | Decisión propia: usa el umbral moderado, que no es parte de Core GRADE (CG2, p. 2). |
| Bajar tres niveles | G34, §5, p. 223-224: «Exactly how wide a CI should be when one can make such decision is a matter of value judgement»; ejemplo: «the CI includes both large benefit and large harm». G35, fig 2, p. 231: bajar dos o tres cuando el IC cruza dos o tres de los umbrales de magnitud. | Líneas 260-265, solo si `imprecision$max_downgrade >= 3` (perfiles `who` y `oncology`): con estimador de beneficio importante basta que el IC llegue a daño grande (5 × MID); en la zona trivial, efecto grande de un lado e importante del otro. | Decisión propia. Difiere del ejemplo de G34, que pide efecto grande en ambos extremos. |
| Objetivo nulo: el IC cruza el nulo e incluye un efecto opuesto importante: bajar dos | CG2, fig 4: dos umbrales cruzados, «consider». | Líneas 276-283: −2. Sin MID ni riesgo basal, el efecto importante es RR 0,80 / 1,25 (ver «Umbral por defecto sin MID»). | Operacionalización; con razones sin riesgo basal, decisión propia. |
| Cuándo mirar el OIS: efecto grande con un IC que no cruza el umbral | CG2, p. 6: «implausibly large (certainly relative risk reduction >40%, possibly >30%)». G34, §4.1, p. 223: «RR reduction or an RR increase over 30%». | Líneas 288-296: con razones, RR ≤ 0,70 o ≥ 1/0,70 = 1,43 (`large_effect_rr` 0,70, simétrico en escala logarítmica). Con otras medidas, «grande» es el umbral grande del perfil (5 × MID, `magnitude_rd$large` o `magnitude_smd$large`). | Operacionalización (toma el «possibly >30%»). Dos decisiones propias: el aumento usa 1,43 y no 1,30 como G34, y para medidas no relativas el umbral «grande» no tiene fuente. |
| Razón de los límites del IC 2,5 (OR) y 3 (RR): bajar dos | CG2, fig 4, p. 4: «Relative risk CI ratio ≥3 or Odds ratio CI ratio ≥2.5 — Consider rating down two levels». G34, Box 5, p. 223: «more than 2.5 for odds ratio or three for risk ratio». | Líneas 300-309: −2 automático con `>=`. HR, IRR y ROM usan el límite del RR. | Operacionalización de un «considerar». El `>=` sigue a CG2; aplicar el límite del RR a HR es decisión propia. |
| OIS binario | CG2, p. 6: «α (typically 0.05) and β (typically 0.20) [...] a modest relative risk reduction, typically 20% or 25%»; «if the total sample size proves less that the OIS, one rates down». | `compute_ois()` (líneas 28-64) con `ois_alpha` 0,05, `ois_power` 0,80, `ois_rrr` 0,25 (0,20 en `cardiology` y `oncology`); líneas 311-313: N < OIS → −1. | Literal. |
| OIS continuo | CG2, p. 6: «would require 400 patients per group (total sample size 800)». | `compute_ois()`: 800 si no hay OIS en el perfil (`continuous_default_ois`). No usa MID ni DE aunque existan. | Literal (regla práctica). No calcular el OIS con el MID es una simplificación propia. |
| 30 % del OIS: bajar dos | G34, §4.2, p. 223: «rating down two levels [...] smaller than arbitrary threshold of 30–50% of OIS [...] if they choose to be less conservative, they could use 30% of OIS». CG2, fig 4: «N<30% of OIS — Consider rating down two levels». | Líneas 315-321: −2 automático con `continuous_ois_two_levels_fraction` 0,30 (0,40 en `oncology`); también para diferencias de riesgo. | Operacionalización: toma el extremo menos conservador del rango de G34. Aplicarlo a diferencias de riesgo (G34 lo da para continuas) es decisión propia. |
| Tope de la imprecisión | G35, resumen, p. 226: guía para bajar la certeza «down by up to three levels». | Línea 327: `imprecision$max_downgrade` 2 (`default`, `cardiology`) o 3 (`who`, `oncology`). | Operacionalización (el tope por perfil lo fija `gradetrige`). |

### Inconsistencia

| Regla | Qué dice la guía | Qué hace el motor | Clase |
|---|---|---|---|
| Método `i2_pi` (por defecto) | CG3, p. 5: «The limitations of the statistic make such rules problematic. The best we can do is suggest that one will seldom see serious inconsistency with I2 values <30%». Ninguna de las cinco guías menciona el intervalo de predicción. | Líneas 347-372: −1 si I² ≥ 0,50 y el intervalo de predicción cruza el umbral; −2 si I² ≥ 0,75 y el intervalo de predicción abarca beneficio y daño importantes (solo si el tope lo permite). `i2_floor` (0,30) se valida pero solo sirve de piso para `i2_serious`. | Decisión propia. Es justo la clase de regla fija que CG3 desaconseja. |
| Método `core_grade3` (nuevo, opcional) | CG3, fig 2, p. 4: «Are there important differences in point estimates of studies and limited overlap of their CIs?» y «Point estimates of substantial proportion of studies are on opposite sides of thresholds». CG3, p. 5: «the lack of overlap of CIs is crucial». CG3, p. 7: «the greater the extent to which, in the presence of minimally overlapping CIs, point estimates fall on opposite sides of the threshold, the more likely there is problematic inconsistency». | Líneas 334-345 y función `core_grade3_inconsistency()` (líneas 451-506): −1 si (a) al menos un par de estudios tiene IC 95 % que no se solapan y sus estimaciones quedan a lados opuestos del umbral, y (b) al menos 1/3 de los estudios (`min_opposite_share`) queda del lado opuesto a la inferencia. Reproduce los dos juicios del ejemplo de CG3 (fig 4, p. 5): bajar con MID de 10 mm (5 de 13 del otro lado) y no bajar frente al nulo (1 de 13). | Operacionalización. Decisiones propias: «solapamiento limitado» = al menos un par sin solapamiento; «proporción sustancial» = 1/3, contando estudios sin ponderar; el paso de subgrupos creíbles no se automatiza. |
| Bajar dos niveles por inconsistencia | CG3, p. 5-6: «we have found compelling reason to rate down twice for inconsistency sufficiently unusual that it need not concern users of Core GRADE». | `core_grade3` nunca baja más de uno (línea 344). Tope `inconsistency$max_downgrade`: 1 en todos los perfiles incluidos (`who` y `oncology` bajaron de 2 a 1 el 2-dic). | Literal. |
| Tope combinado imprecisión + inconsistencia | G35, §4.6, p. 239: «rating down for both domains may not be necessary [...] one has to carefully consider whether to rate down for both imprecision and inconsistency». G34, p. 224: «stay alert to the possibility of double counting». | Línea 379: la suma de las dos penalizaciones no baja de −`max_combined_stat_downgrade` (3). En `default` el tope casi nunca actúa (imprecisión ≤ 2 + inconsistencia ≤ 1). | Decisión propia: la guía pide un juicio, no un tope numérico. |

### Riesgo de sesgo

| Regla | Qué dice la guía | Qué hace el motor | Clase |
|---|---|---|---|
| Sesgo en la auditoría y en la calificación puntual | Fuera de las cinco guías revisadas. | La penalización del perfil (`risk_of_bias`) se aplica tal cual. | Dato de entrada; no hay regla. |
| Cotas de sesgo en la vigilancia previa a la extracción | Fuera de las cinco guías revisadas. CINeMA reparte el sesgo con la matriz de contribución de un metanálisis en red. | Líneas 385-394: `optimistic_new` diluye la penalización basal por el peso aleatorio de los estudios nuevos y redondea a niveles enteros (`round()` de R redondea los medios al par); `pessimistic_new` añade −2 × peso nuevo. | Decisión propia, inspirada en CINeMA. No usa matriz de contribución. |

### Magnitud y enunciados de Santesso

| Regla | Qué dice la guía | Qué hace el motor | Clase |
|---|---|---|---|
| La magnitud sale del estimador puntual | G26, Box 1, p. 132: «The statements communicate the size of the effect based on the point estimate». | Líneas 207-227. | Literal. |
| Umbrales moderado y grande con MID | G26, §4.3, p. 132: «These decisions can be based on research into minimal important differences, discussions within the systematic review team, or consultation with decision-makers, and should be transparent». CG2, p. 2: los juicios de efecto pequeño, moderado y grande «are not part of Core GRADE». G35, fig 3, p. 233: un panel fijó 1 %, 2,5 % y 5 %. | Líneas 160-170: valores del usuario (`magnitude_moderate`, `magnitude_large` en `grade_profile()`) o, si faltan, 2,5 × MID y 5 × MID (`magnitude_mid_multipliers` del YAML), con advertencia en `$prediction$assumptions$warnings` y marca `default_magnitude_thresholds` en `$applicability$assumption_flags`. | Decisión propia (generaliza el ejemplo de un panel de G35). Ahora configurable y advertida. |
| Umbrales sin MID explícito: diferencia de riesgo y SMD | G34, §4.2, p. 223: «an effect size of 0.2 SDs that represents a small effect». Para RD, solo el ejemplo de G35, fig 3. | Líneas 171-180: `magnitude_rd` 0,01 / 0,025 / 0,05 y `magnitude_smd` 0,2 / 0,5 / 0,8, con advertencia. | Pequeño en SMD: literal. El resto: decisión propia (RD copia el ejemplo de G35; SMD 0,5 y 0,8 son las convenciones de Cohen). |
| Umbral por defecto sin MID ni riesgo basal (razones) | CG2, p. 3: el MID se fija sobre efectos absolutos. Ninguna guía da un umbral relativo. | Líneas 181-186 y 219-224: pequeño RR 0,80 (`magnitude_ratio_fallback$mid_rr`), moderado RR 0,70 (reusa `imprecision$large_effect_rr`), grande RR 0,50 (`large_rr`), con advertencia. | Decisión propia sin fuente. Ahora configurable y advertida. |
| Objetivo nulo con medidas no relativas | No aplica: las guías no rotulan magnitud sin umbral. | Línea 226: todo estimador distinto de cero se rotula «moderado» para el enunciado. | Decisión propia (advertida como `null_target_fixed`). |
| Texto de los enunciados | G26, tabla 1, p. 131: por ejemplo «X results in a large reduction/increase in outcome»; con certeza muy baja, «The evidence is very uncertain». | `R/i18n.R`, líneas 140-143 y `format_santesso_statement()`: una opción de redacción por celda; muy baja → `very_low:uncertain`. | Literal en inglés. La versión en español es traducción propia. |

## Decisiones propias introducidas en este cambio

Cada una está marcada en la tabla y en los comentarios del YAML. Conviene revisarlas:

1. **`min_opposite_share` = 1/3** en `core_grade3`. CG3 dice «substantial proportion» sin número.
   Su ejemplo (texto en la p. 5, figura 4 en la p. 6) baja con 5 de 13 (0,38) y no con 1 de 13 (0,08); 1/3 cae en ese rango.
2. **Solapamiento limitado = al menos un par de IC 95 % sin solapamiento con estimaciones a lados
   opuestos del umbral.** Es lo más cercano a la figura 3 de CG3 («completely non-overlapping»).
3. **Contar estudios, no ponderarlos**, como en el ejemplo de CG3.
4. **`core_grade3` no está disponible en `surveil_outcome()`**: los nodos de cuadratura solo
   guardan el resumen agrupado, no el efecto de cada estudio candidato. Pedirlo da un error que
   lo explica. Hacerlo posible exigiría rehacer el núcleo C++.
5. **La marca de umbrales por defecto no cambia `applicability$status` ni el veredicto.** Si se
   quisiera que bloqueara o degradara el estado, es una decisión de producto.
6. **Especificaciones del esquema 1.0.0** (sin las claves nuevas) se completan con los valores de
   antes y emiten una advertencia, en vez de fallar.
7. **Validación nueva**: `imprecision$large_effect_rr` debe quedar por debajo de
   `magnitude_ratio_fallback$mid_rr`, y `large_rr` por debajo de `large_effect_rr`, para que
   pequeño < moderado < grande en escala relativa.
8. **`oncology` también baja a `inconsistency$max_downgrade` = 1** (decisión de Javier, 2-dic,
   después de esta revisión). Ningún perfil incluido baja dos niveles por inconsistencia.

## Lo que no cambió

El método por defecto sigue siendo `i2_pi` y los resultados por defecto no cambian en ningún perfil
salvo `who`: en una malla de 288 combinaciones (4 perfiles × 6 medidas × 4 perfiles clínicos × 3
objetivos, 400 estados cada una) más una vigilancia y una auditoría de ejemplo, todas las salidas
son idénticas antes y después, excepto 66 combinaciones del perfil `who` donde los estados que
bajaban dos niveles por inconsistencia ahora bajan uno. Esa malla se corrió antes de bajar también `oncology` a un nivel; ese cambio mueve, de la misma
forma, los estados de `oncology` que bajaban dos niveles por inconsistencia.

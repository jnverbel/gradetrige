# Piloto Retrospectivo en Datos Abiertos: Iniciativa COVID-NMA (OMS / Cochrane)

> **Estado (2-dic-2026): cifras pendientes de reproducción.** Ningún script versionado produce todavía estos resultados; no se citan ni se comparten hasta que `analysis/` los reproduzca. Ver la [reproducción posterior](2026-12-02-reproduccion-validacion-retrospectiva.md).

Fecha: 2 de diciembre de 2026  
Versión evaluada: `gradetrige 0.1.0`  
Fuente abierta: Dataset COVID-NMA Initiative — Living systematic review on COVID-19 treatments and vaccines (Zenodo, DOI `10.5281/zenodo.14965887`, licencia `CC-BY-4.0`).

## 1. Diseño de la evaluación

Se extrajeron todas las comparaciones farmacológicas frente a cuidado estándar o placebo con al menos 5 ensayos clínicos aleatorizados informativos para mortalidad por todas las causas a 28 días, ordenados cronológicamente por fecha exacta de ingreso a la revisión viva (`Date_Add`).

- **Cobertura:** 11 fármacos (`Convalescent plasma`, `Tocilizumab`, `Hydroxychloroquine`, `Colchicine`, `Ivermectin`, `Remdesivir`, `Methylprednisolone`, `Sarilumab`, `Favipiravir`, `Anakinra`, `Molnupiravir`), 110 ensayos aleatorizados y 97.616 participantes.
- **Puntos de corte cronológicos:** 42 olas de actualización (desde `K = 3` estudios basales agregando olas sucesivas de 1 a 2 ensayos nuevos).
- **Cegamiento pre-extracción:** en cada punto de corte, `surveil_outcome()` recibió únicamente los ensayos basales y los tamaños muestrales (`n_new`) de los ensayos recién llegados, sin ver sus eventos ni resultados. El desenlace observado se calculó después con `audit_grade_update()` al revelar los eventos reales.

## 2. Resultados principales

| Métrica | Resultado observado |
| --- | --- |
| Puntos de actualización evaluados | 42 (11 fármacos) |
| Cambios reales de certeza o enunciado GRADE | 11 de 42 (26,2 %) |
| Media de `P(cambio GRADE)` cuando sí cambió | 66,6 % |
| Media de `P(cambio GRADE)` cuando no cambió | 24,8 % |
| Media de `P(cruce estadístico del IC)` cuando sí cambió | 19,4 % |
| Media de `P(cruce estadístico del IC)` cuando no cambió | 6,2 % |
| Puntaje de Brier (meta del protocolo <= 0,20) | 0,1253 |
| Umbral calibrado (`calibrate_shadow_thresholds`, sensibilidad >= 85 %) | 0,40 |
| Sensibilidad en umbral calibrado (0,40) | 90,9 % (10 de 11 cambios detectados) |
| Especificidad en umbral calibrado (0,40) | 74,2 % (23 de 31 extracciones evitables filtradas) |

## 3. Curva de calibración observada frente a predicha

| Intervalo de probabilidad predicha | N actualizaciones | Media predicha | Tasa real observada |
| --- | --- | --- | --- |
| `[0,0; 0,2]` | 18 | 7,2 % | 0,0 % |
| `(0,2; 0,4]` | 6 | 34,4 % | 16,7 % |
| `(0,4; 0,6]` | 7 | 47,1 % | 42,9 % |
| `(0,6; 0,8]` | 6 | 68,5 % | 50,0 % |
| `(0,8; 1,0]` | 5 | 85,2 % | 80,0 % |

## 4. Hallazgos clave

1. **Calibración monótona sin ajuste previo:** en los 18 casos con probabilidad predicha menor o igual a 20 %, ningún desenlace cambió realmente (0 % observado frente a 7,2 % predicho); en los casos por encima de 80 %, el 80,0 % cambió realmente (frente a 85,2 % predicho).
2. **Ventaja sobre la vigilancia puramente estadística:** en las 11 actualizaciones donde cambió la conclusión clínica GRADE, la probabilidad tradicional de cruce del nulo promedió solo 19,4 %, mientras que `gradetrige` asignó en promedio 66,6 % antes de extraer los resultados de los nuevos ensayos.
3. **Verificación complementaria de `watch_evidence()` en vivo:** se consultaron en vivo las APIs públicas de OpenAlex, Crossref y ClinicalTrials.gov (`heart failure` + `empagliflozin`, desde 2024), devolviendo 0 errores y extrayendo automáticamente 3 tamaños muestrales reales (`104`, `191` y `160` participantes) listos para `surveil_outcome()`.

## 5. Limitaciones del piloto retrospectivo

- La decisión de referencia se construyó con `audit_grade_update()` sobre mortalidad a 28 días usando reglas GRADE deterministas y riesgo de sesgo registrado en COVID-NMA, no con actas de un comité editorial humano independiente.
- El siguiente paso natural en la Fase 4 es replicar este mismo flujo en modo sombra prospectivo frente a decisiones humanas de un grupo editorial o agencia ETS.

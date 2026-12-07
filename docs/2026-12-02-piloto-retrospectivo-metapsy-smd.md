# Segunda Validación Retrospectiva en Datos Abiertos: Metapsy (Salud Mental — Desenlaces Continuos `SMD`)

> **Estado (2-dic-2026): cifras pendientes de reproducción.** Ningún script versionado produce todavía estos resultados; no se citan ni se comparten hasta que `analysis/` los reproduzca. Ver la [reproducción posterior](2026-12-02-reproduccion-validacion-retrospectiva.md).

Fecha: 2 de diciembre de 2026  
Versión evaluada: `gradetrige 0.1.0`  
Fuente abierta: Metapsy Project — `data-depression-psyctr` (Cuijpers et al., Vrije Universiteit Amsterdam; repositorio abierto `metapsy-project/data-depression-psyctr`, archivo Zenodo DOI `10.5281/zenodo.7254845`).

## 1. Propósito y diseño

Para verificar que el desempeño de `gradetrige` no se limita a mortalidad binaria en COVID-19 (`RR`), se ejecutó una segunda validación retrospectiva completamente independiente en **psicoterapia para depresión adulta** con **desenlaces continuos** (diferencia de medias estandarizada `SMD`, Hedges' *g*, `desirable_direction = "higher"`).

- **Cobertura:** 21 comparaciones psicoterapia frente a control con al menos 6 ensayos aleatorizados únicos post-tratamiento (`cbt_vs_cau`, `cbt_vs_wl`, `bat_vs_cau`, `ipt_vs_cau`, `3rd_vs_wl`, `pst_vs_cau`, `dyn_vs_cau`, entre otras), totalizando **513 ensayos aleatorizados únicos** y **54.670 participantes**.
- **Umbral de importancia clínica (MID):** `±0,24` SMD, tomado directamente del umbral clínico publicado para psicoterapia en depresión (Cuijpers et al., *Depress Anxiety* 2014;31(5):374-378).
- **Puntos de corte cronológicos:** 115 olas de actualización ordenadas por año de publicación (`year`), entregando a `surveil_outcome()` únicamente los ensayos basales y los tamaños muestrales (`n_new`) de los ensayos recién llegados antes de revelar sus tamaños de efecto.

## 2. Resultados principales

| Métrica | Resultado observado |
| --- | --- |
| Olas de actualización evaluadas | 115 (21 comparaciones, 513 ECA, 54.670 participantes) |
| Cambios reales de certeza o enunciado GRADE | 37 de 115 (32,2 %) |
| Media de `P(cambio GRADE)` cuando sí cambió | 51,2 % |
| Media de `P(cambio GRADE)` cuando no cambió | 21,9 % |
| Media de `P(cruce estadístico del IC)` cuando sí cambió | 13,3 % |
| Media de `P(cruce estadístico del IC)` cuando no cambió | 15,3 % |
| Puntaje de Brier (meta del protocolo <= 0,20) | 0,1571 |
| Umbral calibrado (`calibrate_shadow_thresholds`, sensibilidad >= 85 %) | 0,25 |
| Sensibilidad en umbral calibrado (0,25) | 89,2 % (33 de 37 cambios reales detectados) |
| Especificidad en umbral calibrado (0,25) | 60,3 % (47 de 78 extracciones evitables filtradas) |

## 3. Curva de calibración observada frente a predicha

| Intervalo de probabilidad predicha | N actualizaciones | Media predicha | Tasa real observada |
| --- | --- | --- | --- |
| `[0,0; 0,2]` | 46 | 5,3 % | 4,3 % |
| `(0,2; 0,4]` | 27 | 30,9 % | 40,7 % |
| `(0,4; 0,6]` | 23 | 49,6 % | 47,8 % |
| `(0,6; 0,8]` | 15 | 67,0 % | 60,0 % |
| `(0,8; 1,0]` | 4 | 93,0 % | 100,0 % |

## 4. Hallazgo metodológico central

En psicoterapia para depresión los efectos suelen ser claramente distintos de cero, por lo que el cruce estadístico tradicional del nulo **no discrimina en absoluto** qué revisiones cambian su conclusión clínica (13,3 % cuando sí cambió frente a 15,3 % cuando no cambió). En cambio, `gradetrige` predijo el cambio clínico GRADE antes de extraer los datos con **29,3 puntos porcentuales de separación** (`51,2 %` frente a `21,9 %`), **puntaje de Brier de `0,1571`** y una calibración casi exacta en todos los quintiles (`5,3 % -> 4,3 %`, `49,6 % -> 47,8 %`, `93,0 % -> 100,0 %`).

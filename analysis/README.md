# Análisis reproducible de `gradetrige`

Esta carpeta reconstruye desde cero, con datos abiertos, las validaciones retrospectivas que el
borrador del manuscrito (`docs/2026-12-02-borrador-manuscrito-gradetrige.md`) reportaba sin código.
Regla: **una cifra entra al manuscrito solo si sale de un script de esta carpeta**, con su registro de
corrida en `resultados/`.

Escrito el 2 de diciembre de 2026, **antes de correr cualquier evaluación**. No es un protocolo
registrado: las cifras del borrador ya existían, así que esto es un intento de reproducción con
reglas fijadas por escrito. La evaluación confirmatoria con verdad humana irá en un protocolo aparte,
registrado en OSF antes de abrir los datos.

## Cómo correrlo

Desde la raíz del repositorio:

```
Rscript analysis/00-descargar.R
Rscript analysis/01-olas-covid-nma.R
Rscript analysis/02-olas-metapsy.R
Rscript analysis/03-vigilancia.R
Rscript analysis/04-metricas.R
```

Requisitos: R 4.2 o superior, los paquetes `readxl`, `pkgload` y `jsonlite`, y las dependencias del
paquete. `03-vigilancia.R` carga el paquete desde el árbol de trabajo con `pkgload::load_all()` y
anota el commit en el registro; si el árbol tiene cambios sin commitear, el registro lo dice.

Los datos descargados van a `analysis/data/`, ignorada por git: no se redistribuyen. Los resultados
(tablas pequeñas y registros) van a `analysis/resultados/` y sí se versionan.

## Fuentes

| Fuente | Versión fijada | Comprobación | Licencia |
|---|---|---|---|
| COVID-NMA, intervenciones farmacológicas, actualización final 2023 (Boutron et al., Zenodo `10.5281/zenodo.14965887`) | archivo `COVID-NMA Database - SR Pharmacological interventions Final 2023 .xlsx` | MD5 `2613b99e40ec7cdd9cf09b6405c34d58` | CC BY 4.0 |
| Metapsy, psicoterapia para depresión en adultos (`metapsy-project/data-depression-psyctr`, Zenodo `10.5281/zenodo.7254845`) | etiqueta `24.0.2` (29-ago-2025), `data.csv` | SHA-256 `4695dcf3fb9e8852411ac53aedf592d697743b9bc081569abbe59eefd587d98d` | según el repositorio de Metapsy |

## Reglas fijadas antes de correr

### Comunes
- Olas cronológicas: la línea base son los estudios hasta la primera fecha en que se acumulan al menos
  3. Cada fecha posterior con estudios nuevos es una ola; su línea base son todos los estudios
  anteriores a esa fecha.
- A `surveil_outcome()` solo entran la línea base completa y los tamaños `n_new` de la ola. El efecto
  de los estudios nuevos solo se usa después, en `audit_grade_update()`.
- Evento («cambio GRADE»): `statement_changed` de `audit_grade_update()` entre la línea base y la
  línea base más la ola. Predicción: `p_statement_change` de `surveil_outcome()`. Comparador
  estadístico: `p_statistical_ci_change`.
- Reglas `default`, `target = "auto"`, `rob_mode = "status_quo"`, motor C++.
- Perfil: certeza inicial alta. Sesgo: `-1` si al menos la mitad de los participantes de la línea base
  está en estudios de alto riesgo, `0` en otro caso. Se recalcula con cada línea base, usando solo
  información de la línea base.
- Estos valores no son los del borrador, que no los documentaba. Si los resultados difieren, se
  reporta la diferencia; no se ajustan las reglas para acercarse.

### COVID-NMA (mortalidad a 28 días, `RR`)
- Fármacos: los 11 del borrador (plasma de convalecientes, tocilizumab, hidroxicloroquina, colchicina,
  ivermectina, remdesivir, metilprednisolona, sarilumab, favipiravir, anakinra, molnupiravir). Un brazo
  cuenta si su nombre empieza por el fármaco y no es una combinación (sin «+»). Brazos de dosis
  distintas del mismo fármaco en un ensayo se suman.
- Control: brazos `Placebo`, `SC/Placebo`, `Standard care`, `Standard Care`. Si hay varios, se suman.
- Eventos: `All_cause_mortality_events_D28`. Denominador: `mortality_d28_N`; si falta, `n_Randomized`.
  Se excluyen ensayos sin eventos o denominador numérico, y los de doble cero (sin información para
  `RR`). Corrección de 0,5 en todas las celdas cuando un brazo tiene cero eventos o todos sus participantes con el evento.
- Fecha: `Date_Add`. Sesgo: `ROB_6_mortality_D28` (`High` cuenta como alto riesgo).
- Se incluye el fármaco si tiene al menos 5 ensayos informativos.
- MID: ±2 % de diferencia absoluta de riesgo (`mid_lower = -0.02`, `mid_upper = 0.02`), con el riesgo
  basal igual al riesgo agrupado del grupo control de la línea base. Dirección deseable: menor.

### Metapsy (síntomas de depresión al final del tratamiento, `SMD`)
- Filas con `time == "post"` y `.g`, `.g_se` disponibles. Comparación = `condition_arm1` contra
  `condition_arm2`; se incluyen las que tienen al menos 6 estudios únicos.
- Un estudio con varias filas en la misma comparación (varios instrumentos o brazos) se reduce a una:
  media de `.g` y error estándar `sqrt(mean(.g_se^2))`. Tamaño: máximo de `n_arm1 + n_arm2`; si falta,
  `rand_arm1 + rand_arm2`.
- Fecha: `year`. Los estudios del mismo año entran en la misma ola, así que no hay orden arbitrario
  dentro del año.
- Sesgo: `rob` es la suma de criterios cumplidos (0 a 4); se considera alto riesgo si `rob <= 1`.
- MID: ±0,24 (Cuijpers et al., *Depress Anxiety* 2014;31(5):374-378). Dirección deseable: mayor.

### Métricas (`04-metricas.R`)
- Prevalencia del evento, Brier, Brier de referencia (prevalencia), Brier skill score, AUC, intercepto
  y pendiente de calibración (regresión logística sobre el logit de la predicción), calibración por
  tramos fijos de 0,2 de la probabilidad predicha (no son quintiles: los tramos no tienen igual tamaño), y diferencia de medias de la predicción entre olas con y sin cambio.
- Todo con IC 95 % por remuestreo de conglomerados (fármaco o comparación), 2000 réplicas, semilla 20261202.
- Sensibilidad y especificidad en el umbral fijo del perfil (`p_prioritize = 0.20`). El umbral
  «calibrado» se elige solo con validación cruzada dejando fuera un conglomerado, nunca con todos los
  datos: es el mayor umbral que conserva sensibilidad de al menos 0,85 en los demás conglomerados
  (valor fijado en `04-metricas.R` antes de la primera corrida; esta línea se añadió el 2-dic tras la
  revisión, sin cambiar el código).
- Diferencias pareadas de AUC entre `gradetrige` y cada comparador, con el mismo remuestreo
  (añadidas el 2-dic tras la revisión, después de ver los resultados: análisis no prefijado).
- Comparadores con la misma tabla: `p_statistical_ci_change`, razón de participantes nuevos y razón de
  estudios nuevos.

### Certeza de partida en Cochrane (`34-cochrane-certeza-base.R`)
- Análisis no prefijado: se agregó el 7 de diciembre, con los resultados confirmatorios ya conocidos.
- Predictor: la certeza que los autores dieron en la versión anterior. La dirección (menor certeza, más
  cambio) viene de Djulbegovic et al. 2022, no de estos datos. No se ajusta ningún modelo ni se prueba
  otra codificación.
- Mismo remuestreo por revisión, 2000 réplicas y semilla 20261202. Necesita las salidas de
  `22-cochrane-motor.R` y las etiquetas ya abiertas.

## Commits citados en los registros

El historial público es una copia del repositorio de trabajo, sin un documento interno de planeación y con
un correo del autor unificado. Las fechas y el resto del contenido no cambian, pero sí los identificadores
de commit. Los registros de `resultados/` y `exploratorio/` conservan el identificador original de cada corrida;
[`commits-equivalencias.csv`](commits-equivalencias.csv) da el correspondiente en este repositorio.

# Plan confirmatorio: validación en tablas de resumen de hallazgos de Cochrane

Estado: fijado antes de abrir el conjunto confirmatorio (5 de diciembre de 2026). Este documento complementa `docs/2026-12-02-protocolo-validacion-verdad-humana.md` para la fuente de texto completo (tablas *Summary of Findings*, `--fuente tabla`), cuya puesta a punto se realizó únicamente en el conjunto de desarrollo (`desarrollo-tabla`).

## 1. Qué se vio antes de fijar este plan

- El conjunto de desarrollo (`desarrollo-tabla`, 121 desenlaces de 75 revisiones de la partición `development` de Revtriage; 50 cambios de certeza global y 35 cambios en imprecisión + inconsistencia entre los 102 desenlaces con notas al pie completas) se analizó con el motor por defecto (`rd_1pct`, AUC 0,663 en certeza global y 0,677 en dos dominios), con las ocho variantes de `analysis/25-cochrane-ajuste.R` (eligiendo `rr_075` con `i2_pi` por el criterio preespecificado) y con el comparador de lenguaje `gemini-decision-1` (dos corridas, AUC 0,582 en certeza global y 0,613 en dos dominios; repetibilidad exacta, r = 1,000).
- **El conjunto confirmatorio no se ha abierto:** no se ha ejecutado `21-cochrane-casos.R`, `22-cochrane-motor.R`, `23-cochrane-metricas.R`, `25-cochrane-ajuste.R` ni `26-cochrane-gemini.R` sobre `confirmatorio`. Solo se descargaron los PDF necesarios mediante `24-cochrane-pdf.R`.

## 2. Población y orígenes de casos

Se usan las revisiones de las particiones `validation` y `final` de Revtriage, excluyendo las 150 revisiones de la muestra de viabilidad (`analysis/exploratorio/muestra-viabilidad-150-revisiones.txt`), con desenlaces binarios (RR u OR) enlazados mediante `analysis/21-cochrane-casos.R --conjunto confirmatorio --fuente tabla` a partir de tres orígenes:

1. `instantanea`: versión de la instantánea CDSR 2019 hacia la siguiente versión (RevMan).
2. `pares_2019`: pares de versiones posteriores a 2019 (ambas desde RevMan).
3. `reconstruida`: versión anterior a la instantánea 2019 reconstruida por año de publicación hacia la instantánea 2019, enlazada solo cuando reproduce una fila única de su tabla *Summary of Findings*.

El cuarto origen (`pares-pdf`, `analysis/lib-cochrane-pares-pdf.R`) queda fuera de esta ejecución confirmatoria porque requiere descargar más de mil PDF adicionales bajo el límite de tasa de la API de Wiley; si se ejecuta más adelante, se informará por separado como extensión.

## 3. Configuraciones fijas del motor

No se selecciona ninguna configuración en el conjunto confirmatorio. Se evalúan exactamente dos configuraciones fijas (implementadas en `analysis/22-cochrane-motor.R` y `analysis/25-cochrane-ajuste.R --conjunto confirmatorio`):

- **Primaria (`rd_1pct`, motor por defecto sin ajuste):** reglas `default`, `target = "null"`, riesgo basal igual al riesgo combinado del grupo control de la versión anterior, `inconsistency$method = "i2_pi"`, y penalizaciones no estadísticas tomadas de las notas al pie de la versión anterior (con respaldo a calibración exacta cuando una nota no especifica el nivel).
- **Secundaria (`rr_075`, elegida en desarrollo):** misma configuración, sin riesgo basal (respaldo relativo `mid_rr = 0.75` / 1,33) y `inconsistency$method = "i2_pi"`.

## 4. Desenlaces, hipótesis y comparadores

- **Desenlace primario de anticipación (certeza global):** cambio del nivel de certeza publicado entre la versión anterior y la posterior (`y = certeza_resultado != certeza_base`).
- **Desenlace co-primario de anticipación (dos dominios):** cambio en la suma de niveles bajados por imprecisión e inconsistencia según las notas al pie (`y_dos`).
- **Hipótesis H1 (discriminación):** AUC de `p_cambio_certeza` del motor primario superior a 0,50; criterio de éxito: límite inferior del IC 95 % por remuestreo de conglomerados (revisión, B = 2.000, semilla 20261202) superior a 0,60, siempre que haya al menos 50 eventos (con menos de 50 eventos se informa como descriptivo).
- **Hipótesis H2 (frente a comparadores):** diferencia pareada de AUC del motor primario frente a cada comparador con IC 95 % por conglomerados que excluya el cero:
  1. Probabilidad de cambio de conclusión estadística (`p_cambio_ic`).
  2. Razón de participantes nuevos sobre basales (`razon_participantes`).
  3. Razón de estudios nuevos sobre basales (`razon_estudios`).
  4. Modelo de lenguaje `gemini-decision-1` (`analysis/26-cochrane-gemini.R`, corrida 1 para discriminación y corrida 2 para repetibilidad), recibiendo exactamente las mismas entradas del motor y nunca la etiqueta posterior.
- **Medidas secundarias (sin prueba de hipótesis):** calibración (intercepto, pendiente, Brier y *Brier skill score*), acuerdo por dominio (kappa lineal ponderado en imprecisión e inconsistencia en versión basal y posterior), acuerdo de certeza posterior y resultados de la variante secundaria `rr_075`.

## 5. Orden de ejecución y sellado

1. `Rscript analysis/21-cochrane-casos.R --conjunto confirmatorio --fuente tabla` (genera `elegibles.rds`, `certeza-base.rds` y `etiquetas-selladas.rds` con sus SHA-256).
2. `Rscript analysis/22-cochrane-motor.R --conjunto confirmatorio --fuente tabla` (predicciones del motor primario sin leer `etiquetas-selladas.rds`).
3. `Rscript analysis/26-cochrane-gemini.R --conjunto confirmatorio --corrida 1` y `--corrida 2` (predicciones del comparador Gemini sin leer `etiquetas-selladas.rds`).
4. `Rscript analysis/23-cochrane-metricas.R --conjunto confirmatorio --fuente tabla` (única apertura de etiquetas para métricas primarias y comparadores).
5. `Rscript analysis/25-cochrane-ajuste.R --conjunto confirmatorio` (evaluación confirmatoria con IC por conglomerados de las dos variantes fijas `rd_1pct` y `rr_075`).

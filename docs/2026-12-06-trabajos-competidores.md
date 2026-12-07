# Trabajos competidores y cercanos a gradetrige

Fecha: 6 de diciembre de 2026. Complementa la [revisión del 4 de diciembre](2026-12-04-revision-acuerdo-y-prediccion-grade.md), centrada en el acuerdo entre evaluadores.

## Conclusión

- **No apareció ningún método publicado que haga lo mismo:** proyectar el cambio de certeza o de enunciado GRADE usando solo el tamaño de los ensayos nuevos, antes de extraer sus resultados.
- **El hueco es angosto y tiene vecinos fuertes por los dos lados:** modelos que predicen si cambiará la conclusión de una revisión, y herramientas que califican GRADE con reglas.
- **El riesgo principal es GRADErater**, la herramienta oficial en desarrollo del GRADE Working Group. Como calificador, gradetrige no puede competir con un estándar oficial. Su aporte defendible es la proyección anticipada, que podría correr sobre las reglas oficiales cuando se publiquen.

## Los más cercanos

| Trabajo | Qué hace | Resultado | Diferencia con gradetrige |
|---|---|---|---|
| Alharbi y Stevenson, BioNLP 2026 ([doi](https://doi.org/10.18653/v1/2026.bionlp-1.68)) | Predice si cambia la conclusión de una revisión Cochrane con modelos de lenguaje ajustados | AUC 0,704 en 678 pares de prueba, de un total de 3.326 | Lee los resúmenes de los ensayos nuevos, con sus resultados. No predice certeza GRADE. Su muestra es mucho mayor |
| Bashir et al., 2019 y 2021 ([2019](https://doi.org/10.1016/j.jclinepi.2019.02.015), [2021](https://doi.org/10.1002/jrsm.1473)) | Predice el cambio de conclusión con datos de la revisión y de los ensayos nuevos | AUC 0,71 en 63 pares (2019); 0,636 al reimplementar el de 2021 en la base de Alharbi | No usa reglas GRADE ni un modelo estadístico de la síntesis |
| GRADErater, Sousa-Pinto et al., 2026 ([doi](https://doi.org/10.1016/j.jclinepi.2026.112411)) | Herramienta oficial con reglas de decisión para cada dominio GRADE | Primera versión en evaluación; pendiente de aprobación formal | Según el resumen, califica evidencia; no menciona anticipar cambios |
| Kamso et al., 2026 ([parte 1](https://doi.org/10.1016/j.jclinepi.2025.112109), [parte 2](https://doi.org/10.1016/j.jclinepi.2025.112110)) | Reglas semiautomáticas en metaanálisis en red vivos | Acuerdo de 96 a 100 % en comparaciones directas, con revisores que veían la sugerencia | Califica evidencia ya extraída |
| Robinson et al., 2025 ([doi](https://doi.org/10.1017/rsm.2025.10011)) | Muestra qué ensayo adicional cambiaría una decisión económica | Método con un ejemplo aplicado | La decisión es de costo-efectividad, no GRADE |
| MetaImpact, Nevill et al., 2026 ([doi](https://doi.org/10.1136/bmjebm-2025-113694)) | Tamaño de muestra de ensayos futuros a partir de la evidencia existente | Sin resumen disponible; solo se leyó el título | Parece orientado a planear ensayos, no a priorizar actualizaciones |

## Contexto que ayuda a ubicar el resultado

- **La certeza casi no cambia al actualizar.** No cambió en el 68,2 % de 151 revisiones ([Howick 2020](https://doi.org/10.1016/j.jclinepi.2020.08.005)) ni en el 71 % de 7.461 preguntas ([Starck 2025, preprint](https://doi.org/10.64898/2025.12.19.25342674)).
- **La certeza de partida informa.** La baja o muy baja tuvo 2,1 veces más posibilidades (odds) de cambiar ([Djulbegovic 2022](https://doi.org/10.1111/jep.13657)). Se agregó como comparador el 7 de diciembre, después de conocer los resultados: en el conjunto reservado de Cochrane tuvo un AUC de 0,529, frente a 0,611 del motor, con una diferencia que incluye el cero (`analysis/resultados/cochrane-certeza-base.csv`).
- **El uso de umbrales aún es parcial.** El 59 % de 200 revisiones Cochrane usó umbrales, y cerca de la mitad de las que permitían identificarlo usó el MID ([Movahed 2026](https://doi.org/10.1016/j.jclinepi.2026.112459)). Ese es el terreno donde gradetrige tiene sentido.
- **Otra forma de separar imprecisión e inconsistencia.** El equipo de GRADErater propone contar los umbrales que cruzan los intervalos de efectos fijos y aleatorios ([Sousa-Pinto 2026](https://doi.org/10.1002/cesm.70102)). Conviene compararla con la regla `i2_pi`.

## Qué implica para el artículo

1. Presentar gradetrige como método de proyección, no como calificador GRADE.
2. Citar y comparar con Alharbi y Stevenson, sin ordenar los AUC: miden desenlaces distintos con entradas distintas.
3. Presentar la comparación con la certeza de partida como análisis posterior a los resultados.

## Cómo se buscó

- Búsqueda web, Europe PMC y arXiv, con términos sobre GRADE automatizado, predicción de cambios, revisiones vivas y potencia condicional.
- En OpenAlex, artículos desde 2021 que citan a 14 trabajos clave, entre ellos Sutton 2009, Takwoingi 2013, Bashir 2019 y 2021, y Gartlehner 2016. Se filtraron por palabras del título.
- De Alharbi y Stevenson se leyó el artículo, hasta los resultados principales. De los demás, solo el resumen original.
- No es una revisión sistemática. No se consultaron Embase, Scopus ni Web of Science, y puede haber trabajos que no aparecieron.

# Reproducción de la validación retrospectiva (COVID-NMA y Metapsy)

Fecha: 2 de diciembre de 2026. Código: `analysis/` (ver su `README.md`, escrito antes de correr).
Resultados: `analysis/resultados/`. La corrida se hizo sobre `a235364` con los cambios del motor de la
rama `blindaje-revisores` ya aplicados sin commitear; un revisor repitió la corrida con el motor
original y los resultados salen idénticos byte a byte, porque con las reglas `default` los cambios no
mueven ninguna cifra.

## Qué se hizo

Las cifras del borrador no tenían código. Se reconstruyó la validación desde los datos abiertos, con
reglas fijadas por escrito antes de correr y sin ajustarlas después para acercarse al borrador. El
evento sigue siendo el que define el propio motor (cambio del enunciado GRADE según
`audit_grade_update()`): **la circularidad sigue presente** y esta reproducción no la resuelve.

## Construcción de los datos

| | Borrador | Reproducción |
|---|---|---|
| COVID-NMA: fármacos / ensayos / participantes | 11 / 110 / 97.616 | 9 / 99 (97 únicos) / 65.449 |
| COVID-NMA: olas | 42 | 62 |
| Metapsy: comparaciones / estudios / participantes | 21 / «513 únicos» / 54.670 | 21 / 513 por comparación (**466 únicos**) / 54.822 |
| Metapsy: olas | 115 | 193 |

- Metapsy coincide casi exacto, salvo que los 513 no son estudios únicos: 45 estudios aparecen en más
  de una comparación. El borrador debe decir «513 estudios-comparación, 466 estudios únicos».
- En COVID-NMA, molnupiravir y favipiravir no llegan a 5 ensayos informativos con la regla fijada:
  muchos ensayos no reportan mortalidad a 28 días, tienen doble cero o se comparan con otro fármaco.
- Las olas difieren porque aquí cada fecha con estudios nuevos es una ola; el borrador no documentaba
  su regla.

## Resultados (IC 95 % por remuestreo de conglomerados, 2000 réplicas)

| Métrica | COVID-NMA | Metapsy |
|---|---|---|
| Olas / cambios | 62 / 12 (19,4 %) | 193 / 60 (31,1 %) |
| AUC `gradetrige` | 0,93 (0,70 a 1,00) | 0,85 (0,77 a 0,90) |
| AUC cruce del nulo | 0,76 (0,55 a 0,87) | 0,64 (0,55 a 0,71) |
| AUC razón de participantes nuevos | 0,79 (0,60 a 0,94) | 0,64 (0,54 a 0,73) |
| AUC razón de estudios nuevos | 0,67 (0,49 a 0,77) | 0,67 (0,58 a 0,75) |
| Diferencia de AUC frente al cruce del nulo | 0,17 (−0,03 a 0,35) | 0,21 (0,13 a 0,30) |
| Diferencia de AUC frente a la razón de participantes | 0,14 (−0,11 a 0,30) | 0,21 (0,09 a 0,31) |
| Diferencia de AUC frente a la razón de estudios | 0,26 (0,12 a 0,38) | 0,18 (0,09 a 0,26) |
| Brier / Brier de referencia | 0,091 / 0,156 | 0,141 / 0,214 |
| Brier skill score | 0,42 (−0,21 a 0,66) | 0,34 (0,20 a 0,47) |
| Intercepto de calibración | −0,58 (−1,15 a −0,28) | 0,02 (−0,34 a 0,38) |
| Pendiente de calibración | 1,68 (0,55 a 4,73) | 0,86 (0,59 a 1,19) |
| `P(cambio)` media: con cambio / sin cambio | 61,7 % / 17,7 % | 54,8 % / 20,0 % |
| `P(cruce del nulo)` media: con cambio / sin cambio | 15,6 % / 4,0 % | 17,6 % / 5,1 % |
| Umbral fijo 0,20: sensibilidad / especificidad | 100 % / 66 % | 93 % / 59 % |
| Umbral elegido sin el conglomerado evaluado: sensibilidad / especificidad / olas diferidas | 75 % / 86 % / 74 % | 83 % / 67 % / 51 % |

Calibración por tramos fijos de 0,2 (no son quintiles; en COVID-NMA el último tramo tiene 2 olas):
`analysis/resultados/*-calibracion-tramos.csv`.

## Lectura

1. **Metapsy se sostiene y mejora en rigor.** Discriminación buena, calibración casi perfecta, y
   supera a los tres comparadores con diferencias pareadas cuyo intervalo excluye cero (las
   diferencias pareadas se añadieron tras la revisión: no estaban prefijadas). Es el resultado más fuerte que tiene hoy el proyecto.
2. **El titular sobre el cruce del nulo no se reproduce.** El borrador decía que en Metapsy no
   discriminaba nada (13,3 % frente a 15,3 %). Aquí sí discrimina algo (AUC 0,64). La conclusión
   cualitativa se mantiene (`gradetrige` es mucho mejor), pero la frase «zero discrimination» hay que
   retirarla.
3. **COVID-NMA no permite conclusiones firmes.** 12 eventos dan intervalos de 0,70 a 1,00. El modelo
   sobreestima (intercepto −0,58) y la simple razón de participantes nuevos logra AUC 0,79. Con este
   tamaño no se puede decir que `gradetrige` le gane.
4. **La sensibilidad honesta es menor.** Con el umbral elegido sin ver el conglomerado evaluado, la
   sensibilidad cae a 75 % y 83 %, frente a 90,9 % y 89,2 % del borrador. Ese es el número que un
   revisor aceptaría.
5. **Ninguna cifra del borrador coincide exactamente.** No se puede saber si el análisis original usó
   otras reglas o si las cifras no salieron de un análisis. A partir de aquí, el manuscrito usa solo
   cifras de `analysis/`.

## Lo que falta

- Romper la circularidad con verdad humana (versiones sucesivas de la revisión viva de la BMJ, en
  curso; versiones de Cochrane; etiqueta de Bashir et al.).
- Análisis de sensibilidad: MID, multiplicadores de magnitud, método de inconsistencia, modo de sesgo,
  definición de ola.
- Con las reglas `default` el motor corregido da las mismas cifras; solo cambiarían con
  `core_grade3`, con umbrales de magnitud del usuario o con el perfil `who`.
- COVID-NMA tiene solo 9 conglomerados (plasma de convalecientes aporta 26 de las 62 olas): el
  remuestreo por conglomerados es poco fiable con tan pocos grupos.

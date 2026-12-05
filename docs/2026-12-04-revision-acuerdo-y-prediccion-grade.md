# Acuerdo entre evaluadores GRADE y predicción de cambios de certeza: revisión de la literatura

Fecha: 4 de diciembre de 2026.

Propósito: saber contra qué techo medir a gradetrige. Si los propios expertos no coinciden entre sí, ninguna herramienta puede coincidir con todos ellos; y si la certeza que asignan los expertos predice mal la estabilidad futura, el listón para el motor es ese, no la perfección.

## Cómo se hizo

- Búsqueda web y en Europe PMC (API abierta) el 4-dic-2026.
- Las cifras citadas se tomaron del resumen original de cada estudio, obtenido de Europe PMC, o del texto completo en PMC cuando está indicado. Ninguna viene de un resumen hecho por terceros.
- No se pudo leer el texto completo de Hartling 2012, Mustafa 2013, Kamso 2026 ni Oliveira dos Santos 2026: los sitios rechazan lectores automáticos. Para esos cuatro se usaron solo sus resúmenes.
- No es una revisión sistemática: puede haber estudios relevantes que no aparecieron.

## 1. Cuánto coinciden los humanos al aplicar GRADE

**Mustafa et al. 2013** (J Clin Epidemiol 66:736-742; doi:10.1016/j.jclinepi.2013.02.004).
- Diseño: evaluadores entrenados calificaron 16 desenlaces.
- Fiabilidad entre dos evaluadores de la certeza global:
  - con GRADE: 0,66 (estudiantes de metodología) y 0,72 (miembros del GRADE Working Group);
  - sin GRADE: 0,31 y 0,27.
- Con tres o cuatro evaluadores sube a 0,74-0,84. El consenso por pares no la mejoró.
- No informa la fiabilidad por dominio.

**Hartling et al. 2012** (PLoS One 7:e34697; doi:10.1371/journal.pone.0034697).
- Diseño: dos revisores aplicaron GRADE a tres revisiones sistemáticas.
- Kappa por dominio:
  - precisión: 0,18, 0,19 y 0,21;
  - consistencia: 0,84, 0,37 y 0,79;
  - riesgo de sesgo: 0,41 y 0,06;
  - certeza global: 0,44 y 0,18.
- Según los autores, la precisión fue el dominio que más incertidumbre creó, por la dificultad de definir el tamaño óptimo de información y el umbral de decisión clínica.

**Castellini et al. 2018** (Syst Rev 7:110; doi:10.1186/s13643-018-0770-1; texto completo en PMC6064621).
- Muestra: 100 revisiones Cochrane de 2016-2017, un desenlace binario por revisión.
- Criterios de imprecisión: solo el 13 % de las revisiones dijo qué criterios usó.
- Desenlaces bajados por imprecisión:
  - por los autores: 48 %;
  - por los investigadores siguiendo el manual GRADE: 64 %.
- Acuerdo autores-manual: kappa de 0,43, «moderado».
- Conclusión de los autores: los autores Cochrane son más indulgentes que el manual en imprecisión.

**Lectura conjunta.**
- La certeza global alcanza una fiabilidad de 0,66-0,72 entre dos expertos entrenados en condiciones controladas.
- La imprecisión es el dominio menos reproducible: kappa de 0,18-0,21 entre dos revisores.
- Los autores Cochrane, en la práctica, bajan por imprecisión menos de lo que pide el manual.

## 2. Herramientas que automatizan GRADE

**Oliveira dos Santos et al. 2026, URSE** (BMJ Evid Based Med; doi:10.1136/bmjebm-2024-113123).
- Qué es: un algoritmo de reglas, comparado con evaluadores humanos en 115 revisiones Cochrane.
- Acuerdo en la certeza global: 63,2 %, con kappa de 0,44.
- En imprecisión informa una exactitud de 0,97, pero ese dominio lo operacionaliza solo como «número de participantes».
- Los autores concluyen que la automatización completa no es oportuna.

**Šuster et al. 2023** (J Med Internet Res 25:e35568; texto completo en PMC10131699).
- Datos: aprendizaje automático sobre 13.440 cuerpos de evidencia de 2.252 revisiones Cochrane. Las etiquetas salen de las tablas de resumen de hallazgos y sus notas, la misma fuente que usamos nosotros.
- Resultados:
  - la certeza en 4 niveles se predice con un F1 de 0,5;
  - imprecisión: F1 de 0,75;
  - riesgo de sesgo: F1 de 0,78;
  - inconsistencia, evidencia indirecta y sesgo de publicación: F1 de 0,3 a 0,4.
- Ojo: quitaron los casos en que el número de bajadas no cuadraba con la certeza declarada.

**Kamso et al. 2026, partes 1 y 2** (J Clin Epidemiol; doi:10.1016/j.jclinepi.2025.112109 y .112110).
- Qué es: reglas de decisión para limitaciones de los estudios, evidencia indirecta e inconsistencia en dos metaanálisis en red vivos.
- Acuerdo con el consenso de los revisores: 96-100 %.
- Ojo:
  - Los revisores veían la sugerencia automática y podían confirmarla, lo que favorece el acuerdo por anclaje.
  - En la parte 1, la imprecisión no se automatizó. En la parte 2 se evaluó con una herramienta en línea.

**Lectura conjunta.**
- Contra juicios humanos independientes, las herramientas reportan un acuerdo moderado en la certeza global: kappa de 0,44, o F1 de 0,5.
- El acuerdo casi perfecto solo aparece cuando los humanos revisan la sugerencia de la herramienta.

## 3. Predecir si la evidencia cambiará

**Gartlehner et al. 2016** (J Clin Epidemiol; doi:10.1016/j.jclinepi.2015.08.018).
- Diseño: revisores profesionales calificaron la certeza de 160 cuerpos de evidencia truncados en el tiempo, tomados de revisiones Cochrane.
- Resultado: la certeza que asignaron predijo mal si el efecto se mantendría estable al llegar estudios nuevos, con un índice C de 0,56 a 0,58.
- La evidencia calificada «alta» cambió más de lo esperado, y la «baja» menos.

**Djulbegovic et al. 2022** (J Eval Clin Pract 28:353-362; doi:10.1111/jep.13657; texto completo en PMC9305903).
- Diseño: comparación de pares de revisiones Cochrane, la original con su actualización.
- Resultado: la certeza baja o muy baja tuvo 2,1 veces más probabilidad de cambiar que la moderada o alta.

**Lectura conjunta.**
- La certeza que asignan los expertos discrimina poco qué evidencia va a cambiar: alrededor de 0,56-0,58 de concordancia.
- Este es el antecedente más cercano a lo que intenta gradetrige. Allí se midió la estabilidad del efecto, no el cambio de la certeza, así que la comparación es aproximada.

## 4. Qué significa para gradetrige

Resultados propios en el conjunto de desarrollo Cochrane: 83 casos de 51 revisiones, leídos de las tablas de resumen de hallazgos. Son exploratorios, porque el conjunto confirmatorio aún no se abre.

| Medida | gradetrige (desarrollo) | Referencia en la literatura |
|---|---|---|
| Acuerdo en imprecisión | kappa 0,07-0,16 según la variante | Entre dos revisores: 0,18-0,21 (Hartling). Autores Cochrane frente al manual: 0,43 (Castellini). |
| Acuerdo en inconsistencia | 83 % exacto, kappa 0,29-0,46 | Entre dos revisores: 0,37-0,84 (Hartling). |
| Anticipar cambios | AUC 0,68 (IC 0,52-0,83) para el cambio en los dos dominios del motor; 0,61 para la certeza total | La certeza humana predice la estabilidad del efecto con índice C de 0,56-0,58 (Gartlehner). |

Conclusiones:

1. **El techo es bajo para cualquiera, también para los humanos.**
   - En imprecisión, dos revisores coinciden con un kappa cercano a 0,2.
   - Los autores Cochrane bajan menos de lo que pide el manual y casi nunca dicen con qué criterio.
   - Que el motor coincida poco con ellos en imprecisión es esperable. No es evidencia de que el motor esté mal; tampoco de que esté bien.
2. **La comparación justa es motor-humano frente a humano-humano, con las mismas fichas.** Ninguno de los estudios de herramientas automáticas lo hizo con evaluadores independientes y a ciegas. El estudio con evaluadores de gradetrige está diseñado para eso (`docs/2026-12-03-protocolo-evaluadores-humanos.md`), y llenaría ese hueco.
3. **En anticipación, el antecedente es débil.** Los expertos apenas superan el azar al predecir la estabilidad. Un AUC del motor por encima de 0,60 que se confirme en datos no vistos sería un aporte, aunque esté lejos de 1.
4. **No hay que vender lo que no se mide.** Las herramientas con acuerdo casi perfecto lo obtuvieron con humanos que veían la sugerencia, o sobre dominios fáciles (número de participantes, I²). Un revisor exigente lo sabe.

## Pendiente

- Leer el texto completo de Mustafa 2013 y Hartling 2012 para ver si informan acuerdo por dominio con más detalle.
- Buscar el estudio de Gartlehner con el desglose por dominio, si existe, y cualquier estudio posterior de predicción de cambios de certeza.
- Buscar estudios de modelos de lenguaje que califiquen GRADE frente a autores. No apareció ninguno con resultados publicados, solo protocolos.

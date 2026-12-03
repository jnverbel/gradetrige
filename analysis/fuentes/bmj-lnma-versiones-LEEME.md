# Versiones de la revisión viva BMJ (m2980): fuentes y alcance

Resultado: solo se pudo leer UNA versión (la quinta). No hay transiciones GRADE medibles con lo recuperado.

## Versiones

| Versión | Fecha | Identificador | Estado |
|---|---|---|---|
| v1 | 2020-07-30 | doi 10.1136/bmj.m2980 | No abierta (bmj.com devuelve 403) |
| v2 | 2020-09-11 | doi 10.1136/bmj.m3536 (nota de actualización) | No abierta (403); Europe PMC solo da la referencia |
| v3 | 2020-12-17 | doi 10.1136/bmj.m4852 | No abierta (403) |
| v4 | 2021-03-31 (y 2021-04-13, n967, corrección de la anterior) | doi 10.1136/bmj.n858 y n967 | No abiertas (403) |
| v5 | 2022 (fecha exacta no leída; el texto dice «As of 23 March 2022») | PMC7390912, mismo doi m2980 | LEÍDA, texto completo JATS por Europe PMC |
| posteriores | 2022-07-13 | doi 10.1136/bmj.o1717 (nota de actualización) | No abierta; no se sabe si corresponde a una sexta versión |

La correspondencia nota-versión (m3536=v2, m4852=v3, n858=v4) es una inferencia por el orden de fechas y por el texto «fifth version»; no la confirma ninguna fuente leída. Las fechas de las notas salen de los metadatos de Europe PMC y de los `related-article` del XML de PMC7390912.

v5: corte de búsqueda 3-dic-2021 (base de datos de la OMS) y 20-feb-2021 (seis bases chinas); estudios identificados hasta el 1-dic-2021; 463 ensayos, 265 en los análisis; 267 en la red de mortalidad y 140 en la de ventilación mecánica. El número de ensayos de las demás versiones no se obtuvo.

## Qué no se pudo abrir

- bmj.com (artículos, notas y archivos adjuntos con las versiones previas «como suplementos»): 403 a curl y WebFetch. Un intento de usar copias de archivo web fue bloqueado por el sistema de permisos y no se insistió.
- Suplementos de PMC (sier059724_4.w1.pdf y wf1.pdf): PMC exige una comprobación de navegador (prueba de trabajo) para descargar; Europe PMC da 403/500. No se evadió.
- Notas de actualización en Europe PMC: sin resumen ni texto completo (no son de acceso abierto).
- covid19lnma.com: el registro de cambios y la página de publicaciones son PDF; WebFetch no pudo leer su texto. Solo se obtuvieron enlaces (adjuntos de bmj.m3379 con las actualizaciones 5 y 6 de la guía de la OMS), sin abrirlos.
- Guía de la OMS (m3379): Europe PMC lista 14 notas de actualización entre 2020-11-19 y 2023-11-09 (m4475, m4779, n860, n1703, n2219, n2936, o80, o534, o1005, o1045, o1713, o2224, p57, p2622), ninguna de acceso abierto ni leída. MAGICapp (app.magicapp.org) carga una página vacía de aplicación de una sola página; sin acceso a los datos por API.
- Figura 2 de v5 (gráfico resumen) es imagen; no se leyó. Solo se tomaron las cifras del texto.

## Cómo se extrajo

Descarga de `https://www.ebi.ac.uk/europepmc/webservices/rest/PMC7390912/fullTextXML`, conversión a texto y copia literal de las frases de las secciones Resultados (mortalidad, ventilación mecánica) y del Resumen (diferencias de riesgo por 1000). 22 filas, todas `verificado = si` (leídas en el texto, no en un resumen generado). Los intervalos son creíbles bayesianos del 95 %. `motivos_baja` queda vacío: el texto de v5 no da el motivo por fármaco (están en los suplementos, no accesibles); solo describe la regla general (riesgo de sesgo por falta de cegamiento, imprecisión con umbral nulo). La fila de colchicina es cualitativa: el Recuadro 2 dice que la iteración previa sugería que «might» tenía beneficio, sin dar un nivel GRADE previo.

## Licencia

- v5 / m2980 en PMC: CC BY-NC 4.0 (declarado en el XML). Reutilización no comercial con atribución.
- Notas de actualización y guía de la OMS en bmj.com: no se pudo comprobar la licencia; no reutilizar sin revisarla.

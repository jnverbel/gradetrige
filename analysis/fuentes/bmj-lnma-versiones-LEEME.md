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

## Versiones 1 a 4 desde web.archive.org

Esta sección corrige lo dicho arriba («solo se pudo leer UNA versión»): las versiones 1 a 4 sí se leyeron, a partir de capturas HTML de web.archive.org guardadas en `analysis/data/bmj/archivo/`. Las notas de la correspondencia nota-versión de la tabla inicial (m3536, m4852, n858) siguen sin comprobarse; lo que sí se comprobó es la versión de cada captura, con el texto de la propia página.

### URL exactas y versión confirmada

| Versión | Archivo | URL | Cómo se confirmó |
|---|---|---|---|
| 1 | `m2980-20200803203657.html` | `https://web.archive.org/web/20200803203657id_/https://www.bmj.com/content/370/bmj.m2980` | Sin nota de versión; «Accepted 23 July 2020»; búsqueda hasta 20-jul-2020; 23 ensayos |
| 2 | `m2980-20201001055059.html` | `https://web.archive.org/web/20201001055059id_/https://www.bmj.com/content/370/bmj.m2980` | «This version is update 1 of the original article published on 30 July 2020»; búsqueda hasta 10-ago-2020 |
| 3 | `m2980-20210101032534.html` | `https://web.archive.org/web/20210101032534id_/https://www.bmj.com/content/370/bmj.m2980` | «This version is the second update of the original article»; búsqueda hasta 3-dic-2020 |
| 4 | `m2980-20210502043657.html` | `https://web.archive.org/web/20210502043657id_/https://www.bmj.com/content/370/bmj.m2980` | «This is the fourth version of the original article»; búsqueda hasta 1-mar-2021 |
| 4 (control) | `m2980-20220504161721.html` | `https://web.archive.org/web/20220504161721id_/https://www.bmj.com/content/370/bmj.m2980` | Mismo texto de resumen y de resultados de mortalidad y ventilación que la anterior; solo se usó para confirmar |
| 5 | `m2980-20220901060325.html` | `https://web.archive.org/web/20220901060325id_/https://www.bmj.com/content/370/bmj.m2980` | «This is the fifth version»; búsqueda hasta 3-dic-2021. Coincide con el XML de PMC7390912 |

La asignación de archivos a versiones del encargo quedó confirmada sin cambios.

### Cómo se extrajo

1. Cada HTML se convirtió a texto (sin scripts ni estilos) y se localizaron el resumen, las secciones de resultados de mortalidad y de ventilación mecánica, el recuadro 2 («Summary of changes») y la discusión.
2. Cada fila se escribió a mano a partir de una frase de esas secciones; un guion comprueba que la cita sea un fragmento literal del texto de la captura y que no pase de 300 caracteres. La certeza solo se registra si la frase trae la palabra de certeza.
3. Archivos: `bmj-lnma-certezas-por-version.csv` (una fila por fármaco, desenlace y medida; cuando el texto da OR y diferencia de riesgo por 1000 hay dos filas con la misma certeza) y `bmj-lnma-transiciones.csv` (pares de versiones consecutivas con el mismo fármaco normalizado y desenlace).
4. Las filas con `certeza_inferida_de_verbo = si` son solo las dos de la v5 donde el texto dice «may» sin palabra de certeza (molnupiravir y nirmatrelvir/ritonavir, mortalidad, enfermedad no grave). Nada más se infirió.

### Decisiones de lectura

- Versión 1: para corticosteroides la certeza moderada es la de la estimación directa (dos ensayos); la de red es muy baja. Las transiciones usan la directa, que es la que el resumen presenta.
- Versión 3: rhG-CSF aparece como muy baja en Resultados y como baja en la Discusión («low certainty»); la fila de la discusión se conserva en el archivo de certezas pero no entra en las transiciones. El resumen dice que azitromicina y tocilizumab «may not reduce risk of death», mientras que Resultados los califica de muy baja; se usó Resultados y no se creó fila del verbo.
- Versión 4: no hay certeza escrita para azitromicina en ventilación mecánica («azithromycin (odds ratio 0.95, 0.69 to 1.28)» sin palabra de certeza); no hay fila.
- Versión 4: los bloqueadores de IL-6 no se separan por corticosteroides; en la v5 sí. Se normalizaron como nombres distintos y por eso no forman par entre v4 y v5.
- Versión 5: la fila de hidroxicloroquina en ventilación mecánica sale solo del resumen («probably increases the risk of mechanical ventilation (moderate certainty)») y es un efecto dañino, no un beneficio. Su par con la v4 compara certezas de direcciones de efecto distintas.
- Colchicina v3 (muy baja, sin dato de enfermedad no grave) y v4 (baja, solo desde el resumen y de pacientes con enfermedad no grave) comparan poblaciones distintas.
- v1 a v3 dicen explícitamente que algunos ítems son «all very low certainty» para varios fármacos a la vez; esa frase se repite como cita en cada fármaco nombrado.

### Límites

- Las tablas de resumen de hallazgos son imágenes y no se leyeron; solo hay lo que está en el texto. Por eso faltan fármacos que estaban en esas tablas y no en el texto, y casi todos los motivos de baja de certeza (`motivo_baja` está vacío salvo cuando el texto lo da: riesgo de sesgo, imprecisión, pocos eventos).
- Los intervalos son creíbles bayesianos del 95 %. La v2 reporta como principal el análisis de efectos fijos (lo dice su texto de resultados; no se verificó cuál usó la v1); desde la v3, efectos aleatorios (lo dice el recuadro 2 de la v3). Un cambio de certeza entre v2 y v3 puede ser en parte un cambio de modelo.
- Se extrajo una captura por versión; no se miró si hubo correcciones posteriores (por ejemplo, la nota n967 de la v4).
- Un fármaco sin fila en una versión puede estar en la red pero sin certeza escrita en el texto.

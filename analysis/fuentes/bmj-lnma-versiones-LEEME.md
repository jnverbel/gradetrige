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

## Suplementos

Fuente: PDF descargados de web.archive.org en `analysis/data/bmj/suplementos/` (texto con `pdftotext -layout`; los PDF se leyeron como datos, sin ejecutar nada). Salidas: `bmj-lnma-grade-dominios.csv` (357 filas) y `bmj-lnma-riesgos-basales.csv` (18 filas).

### Qué versión es cada PDF

| PDF | Versión | Evidencia |
|---|---|---|
| `sier059724_1.w1.pdf` (72 p.) | 1 | Tabla GRADE solo con estimación de red: dexametasona RR 0,84 (0,52 a 1,36), igual que el texto de v1 para glucocorticoides en la red; remdesivir en baja; el protocolo cita «As of 27 May 2020». Sin directas ni indirectas en la tabla |
| `sier059724_1.w2.pdf` (71 p.) | 2 | Glucocorticoides OR 0,87 (0,77 a 0,98) y -31 por 1000, igual que el texto de v2; añade las secciones «Outcome data from individual trials» y «Sensitivity analysis» |
| `sier059724_3.w1.pdf` (195 p.) | 4 | Corticosteroides OR 0,83 (0,69 a 0,98) y -20 por 1000, colchicina 0,37 (0,13 a 0,92) e ivermectina, igual que el texto de v4. No es la v3 aunque su tabla de contenido repita «Search strategy as of 05 January 2021» |
| `sier059724_4.w1.pdf` (467 p.) | 5 | Corticosteroides OR 0,80 (0,65 a 0,94) y -23 por 1000, inhibidores JAK en certeza alta, y secciones de covid no grave con nirmatrelvir/ritonavir y molnupiravir, igual que el texto de v5 |
| `sier059724_u1.pdf` (16 p.) | 2 (artículo) | «This version is update 1 of the original article» |
| `sier059724_3.pdf` (18 p.) | 4 (artículo) | «This is the fourth version of the original article» |
| `v-dic2020-…`, `v-may2021-…`, `v-ago2022-bmj.m2980.pdf` | 1 (artículo), los tres iguales | Los tres tienen el mismo MD5 (2b87e34d…): son el mismo archivo, la v1 («evidence published as of 20 July 2020»). Los nombres con fechas posteriores no corresponden a versiones distintas: el archivo web devolvió la misma copia |
| `sier059724_4.wf1.pdf` (1 p.) | 5 (figura) | Una imagen del gráfico de red, sin texto extraíble; no se leyó |

Faltan: el suplemento de la v3 (no está entre los archivos) y el PDF del artículo de la v5. Por eso la v3 no tiene filas de dominios, y el riesgo basal declarado de v3 y v5 sale de las capturas HTML de `analysis/data/bmj/archivo/`.

### Cómo se leyeron las tablas

- Ningún suplemento trae una columna por dominio. Todos traen la certeza final de la estimación de red y una columna «Reasons» con los dominios que bajaron nivel («RoB», «Imprecision x2», «Inconsistency», «Publication bias»). Los niveles por dominio del CSV salen de esa columna: lo que figura vale su multiplicador (`x2` = 2 niveles) y lo que no figura vale 0. Los cinco dominios de la regla (riesgo de sesgo, inconsistencia, indirectness, imprecisión, sesgo de publicación) quedan así rellenos en todas las filas de red, pero ninguno está leído como celda propia.
- Excepción: la tabla de ventilación mecánica de v5 trae columnas propias «Starting rating», «Incoherence» e «Imprecision» («Not serious», «Serious», «Very serious», «Extremely serious»). Se usaron para `imprecision` e `incoherencia` en esas 43 filas; `incoherencia` queda vacía en 16 por celda `#N/A` (sin estimaciones directa e indirecta). En las demás filas `incoherencia` es 0 por no figurar en «Reasons».
- Sin indirectness en ninguna fila (nunca aparece en «Reasons»). Sin sesgo de publicación salvo remdesivir en v2. Inconsistencia solo en remdesivir v2 (mortalidad), bloqueadores de IL-6 v4 (mortalidad) y remdesivir v4 (ventilación).
- Filas por estimador: `red` lleva certeza final y motivos. `directo` e `indirecto` llevan OR y efecto absoluto cuando la tabla los da; v2 y v5 califican cada estimador (la certeza queda en la fila) pero sin motivos por estimador, y v4 califica solo la red (certeza vacía en `directo` e `indirecto`). v1 no trae estimaciones directas ni indirectas.
- Filas con la nota «NO CUADRA» (5): la suma de niveles de «Reasons» no explica la certeza final (una certeza no puede ser menor que muy baja, por eso no cuentan los casos que suman 3 o más con muy baja). Son remdesivir mortalidad v1 y v2 (el texto dice baja y muy baja), hidroxicloroquina ventilación v2 (moderada con «RoB, Imprecision»), interferón beta ventilación v4 (muy baja con «RoB, Imprecision») y anticoagulante intermedio mortalidad v5 (baja con «RoB, Imprecisionx2»). Es lo que dice la tabla; no se corrigió.
- Nombres: los de `farmaco_normalizado` siguen los del CSV de certezas del texto. «Dexamethasone» (v1) y «Glucocorticoids» (v2) se normalizaron a corticosteroides sistémicos; «IL6 receptor antagonists» sin más (mortalidad v5) a bloqueadores de IL-6 sin corticosteroides, porque su OR y su IC coinciden con los de esa fila del texto. Los fármacos sin nombre en el CSV de certezas (por ejemplo vitamina D, estatinas, azitromicina con AINE) conservan el nombre en inglés de la tabla. Se escribe «proxalutamida» aunque la tabla de v4 diga «proxalutimide».
- Las cifras se copian tal cual están en la tabla (por ejemplo `1.36E-01`, `>100`).

### Filas

| Versión | Mortalidad (red) | Ventilación (red) | Filas directas | Filas indirectas |
|---|---|---|---|---|
| 1 | 13 | 8 | 0 | 0 |
| 2 | 7 | 4 | 11 | 2 |
| 3 | sin suplemento | sin suplemento | sin suplemento | sin suplemento |
| 4 | 22 | 20 | 42 | 10 |
| 5 | 56 | 43 | 93 | 26 |

### Riesgos basales

Ningún PDF escribe la cifra. Los artículos solo dicen la fuente (v1 y v2: base de datos ISARIC para mortalidad y ventilación; desde v3: datos de los CDC de EE. UU. para mortalidad e ISARIC para ventilación). La cifra se derivó de las tablas de los suplementos: con razón de momios cercana a 0 el efecto absoluto por 1000 es el riesgo basal en negativo, y con razón de momios muy grande es 1000 menos el riesgo basal; las filas con esas cotas dan:

| Versión | Mortalidad | Ventilación mecánica |
|---|---|---|
| 1 | 330 por 1000 | 116 por 1000 |
| 2 | 330 por 1000 | 116 por 1000 (ajustado a partir de cuatro filas, sin cotas escritas) |
| 3 | declarado (CDC), sin suplemento | declarado (ISARIC), sin suplemento |
| 4 | 130 por 1000 | 116 por 1000 |
| 5 | 130 por 1000 | 116 por 1000 |

Es una derivación mía, no una cifra leída. El cambio de 330 a 130 por 1000 en mortalidad entre v2 y v4 coincide con el cambio de fuente declarado (de ISARIC a datos de los CDC). Las citas del CSV son la fila de la tabla que contiene las cotas, y las de «declarado» la frase del artículo.

### Diferencias de certeza entre suplemento y texto (red del suplemento frente a certeza del texto de la versión)

De 58 pares fármaco-desenlace comparables (sin v3), 50 coinciden. Difieren:

| Versión | Desenlace | Fármaco | Texto | Suplemento (red) | Nota |
|---|---|---|---|---|---|
| 1 | mortalidad y ventilación | corticosteroides | moderada (estimación directa) | muy baja | No es contradicción: v1 solo trae la red en el suplemento (muy baja, igual que el texto de red) |
| 2 | mortalidad | remdesivir | muy baja | baja (directa: muy baja) | La tabla lista tres motivos («Imprecision, inconsistency, Publication bias») y aun así da baja |
| 2 | ventilación | hidroxicloroquina + azitromicina | baja | muy baja | «RoB, Imprecision x 2» |
| 4 | mortalidad | hidroxicloroquina | moderada | baja | «RoB, Imprecision» |
| 4 | ventilación | ivermectina | muy baja | baja | «Imprecision x2» |
| 5 | mortalidad | molnupiravir | baja (inferida del verbo «may») | muy baja | «RoB, Imprecisionx3» |
| 5 | mortalidad | nirmatrelvir-ritonavir | baja (inferida del verbo «may») | muy baja | «Imprecisionx3» |

Las cifras de OR e IC del texto y las del suplemento coinciden en todas las filas comparadas.

### Comprobación

`/private/tmp/…/scratchpad/check.py` (temporal; se borró al terminar) comprobó que cada cita es un fragmento literal de la página indicada (espacios normalizados), que las cifras de cada fila aparecen en su cita y en el orden de la tabla, y que la certeza aparece en la cita. Resultado: 357 de 357 citas literales, 1947 de 1947 cifras en su cita, 0 fallos de orden; 18 de 18 citas de riesgos basales literales. El mismo chequeo con tres alteraciones deliberadas (cita, cifra, orden) las detectó.

### Qué no se pudo leer

- Suplemento de la v3 y artículo en PDF de la v5.
- Motivos de baja por estimador directo e indirecto (las tablas solo los dan para la red) y certeza de directo e indirecto en v4.
- Dominios como celdas propias: solo existen «Incoherence» e «Imprecision» en la tabla de ventilación de v5.
- Filas contra otros fármacos (no solo cuidado estándar): fuera de alcance, no se extrajeron.
- La figura `sier059724_4.wf1.pdf` (gráfico de red, sin texto).

### Verificación independiente (2-dic-2026)

- Las 357 citas de `bmj-lnma-grade-dominios.csv` se buscaron de nuevo en el texto de su página
  (`pdftotext -layout`, espacios normalizados): todas aparecen.
- Con los riesgos basales derivados (330 y 130 por 1000 para mortalidad; 116 para ventilación), el
  efecto absoluto recalculado desde la razón de momios coincide con el publicado con error mediano
  menor de 0,5 por 1000 en v1, v2 y v4, y en las filas directas e indirectas de v5.
- **v5 no es homogénea.** Solo 33 de las 99 filas de red cuadran con 130 por 1000 (mortalidad) y 116
  por 1000 (ventilación). Las demás implican otros riesgos basales (cerca de 100 y de 145 por 1000).
  Probablemente el suplemento de v5 reúne tablas de distintas poblaciones (gravedad) o de
  actualizaciones intermedias. Antes de usar v5 hay que identificar, tabla por tabla, a qué población
  y fecha corresponde cada fila. Hasta entonces, las transiciones v4 a v5 quedan como provisionales.

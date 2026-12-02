# Especificación de Transición y Protocolo de Blindaje Metodológico (`gradetrige`)

Fecha: 2026-12-02

## Objetivo rector

Eliminar la fricción técnica para que editores de revisiones sistemáticas, metodólogos GRADE y agencias de evaluación de tecnologías sanitarias (ETS) operen `gradetrige` en flujos reales sin escribir código en R, manteniendo trazabilidad determinista, exactitud numérica verificable y cero dependencia de modelos de lenguaje (LLMs).

---

## Parte I. Especificación de transición hacia herramienta clínica y editorial

### Módulo 1: Ingesta e interoperabilidad nativa (cero redigitación)

El sistema debe consumir directamente los archivos que ya producen los equipos editoriales:

- **Importador RevMan (`read_revman_data()`):**
  - Soportar paquetes de datos exportados de RevMan Web (ZIP/CSV) y archivos heredados `.rm5` (XML).
  - Extraer automáticamente desenlaces, comparaciones, medidas de efecto (`OR`, `RR`, `RD`, `MD`, `SMD`, `HR`), tamaños muestrales y varianzas/errores estándar.
  - Detectar automáticamente subgrupos y permitir cruzar o declarar desenlaces primarios frente a secundarios (dado que los archivos crudos de análisis de RevMan no siempre incluyen una bandera explícita de desenlace primario, se infiere al cruzar con tablas Summary of Findings o por declaración explícita).
- **Importador de perfiles GRADE (`read_grade_sof()`):**
  - Leer exportaciones estructuradas (CSV/JSON) de GRADEpro GDT y MAGICapp para capturar la certeza basal (`high`, `moderate`, `low`, `very_low`) y los dominios ya degradados (riesgo de sesgo, inconsistencia, evidencia indirecta, imprecisión, sesgo de publicación).
  - Incluir una plantilla estructurada descargable (`.csv` / `.xlsx`) con reglas de validación para equipos que no usen GRADEpro.
- **Interoperabilidad bidireccional sin pérdida:**
  - Exportar resultados de triaje, perfiles GRADE, trazas de reglas y metadatos de auditoría a formatos que RevMan, GRADEpro GDT y MAGICapp puedan incorporar o adjuntar directamente al expediente editorial, sin redigitación.
  - Conservar en la representación canónica y en cada conversión los campos semánticamente compatibles: identificadores, comparaciones, desenlaces, subgrupos, estimaciones, errores estándar, tamaños muestrales, medida de efecto, certeza y dominios GRADE, umbrales MID, decisiones y huellas de auditoría.
  - Probar conversiones de ida y vuelta por versión de formato. Toda diferencia debe bloquear la exportación o quedar declarada de forma estructurada antes de entregar el archivo; ningún campo puede descartarse en silencio.
- **Adaptadores nativos de R (`as_gradetrige()`):**
  - Aceptar objetos `rma.uni` (`metafor`) y `metagen` / `metabin` / `metacont` (`meta`) mediante métodos S3 sin requerir estas librerías como dependencias obligatorias de instalación (`Suggests`).

### Módulo 2: Interfaz web sin instalación (`Shinylive` / `WebR`)

Permitir la ejecución completa desde el navegador para eliminar barreras de instalación y permisos de TI en hospitales o ministerios:

- **Arquitectura en el cliente (`Shinylive` / `WebR`):**
  - Soportar tanto el motor C++/Rcpp compilado a WebAssembly (vía `r-universe` / binarios WebR) como un motor equivalente vectorizado en R puro (`engine = c("auto", "cpp", "r")`) que garantice funcionamiento inmediato en el navegador sin servidor.
  - **Garantía de privacidad y cero persistencia:** los archivos con datos de ensayos no publicados nunca salen del equipo del usuario; no existe servidor central ni base de datos.
- **Flujo de experiencia de usuario en 3 pasos (mobile-first, 375-430 px):**
  1. **Cargar:** arrastrar archivo RevMan/CSV o elegir uno de 3 ejemplos precargados en 1 clic.
  2. **Simular nueva evidencia:** ingresar el número de nuevos estudios candidatos ($M$), sus tamaños muestrales previstos y los umbrales de diferencia clínicamente importante (MID).
  3. **Auditar y exportar:** visualizar el semáforo de triaje, el gráfico de sensibilidad y descargar el reporte editorial.
- **Panel de sensibilidad interactivo:** controles deslizantes para modificar el MID o el tamaño muestral proyectado y observar en tiempo real en qué punto cambia el veredicto GRADE.
- **Interfaz para editores:** el flujo debe permitir cargar datos, entender la interpretación, corregir entradas, comparar escenarios y exportar el informe sin escribir código. Debe preservar las decisiones humanas y distinguir con claridad los datos importados, los supuestos editables y los resultados calculados.

### Módulo 3: Conectividad para vigilancia continua (*Living Systematic Reviews*)

Habilitar la operación por lotes para portafolios de decenas o cientos de revisiones, desacoplada del núcleo CRAN:

- **API REST + Contenedor Docker (`inst/plumber/` y `docker/`):**
  - Exponer el motor de `gradetrige` mediante `plumber` en un contenedor Docker ligero basado en `rocker` con rutas `POST /triage/single` y `POST /triage/portfolio`.
  - Facilitar la integración máquina a máquina con plataformas como Epistemonikos, Covidence o sistemas internos de agencias ETS.
- **Conectores de monitoreo bibliográfico (opcional / desacoplado):**
  - Función `watch_evidence()` apoyada en paquetes opcionales (`Suggests: httr2, jsonlite`) para consultar APIs abiertas (OpenAlex, Crossref, ClinicalTrials.gov) a partir de DOI o estrategia estructurada y encolar el recálculo de triaje.
- **Modo portafolio (`triage_portfolio()`):**
  - Recibir una carpeta o manifiesto con $N$ revisiones y devolver una tabla priorizada de mayor a menor riesgo de cambio en la conclusión clínica.

### Módulo 4: Reportes auditables para comités editoriales

Traducir las salidas matemáticas en documentos listos para actas de comité y toma de decisiones:

- **Generador de reportes (`render_triage_report()`):**
  - Plantillas parametrizadas en Quarto (`inst/quarto/`) con exportación a HTML, PDF y Word (`.docx`).
- **Dos niveles complementarios de veredicto (sin mezclar evidencia con acción editorial):**
  1. **Transición GRADE del desenlace (`grade_transition`):** `retain`, `upgrade`, `downgrade`, `inconclusive` (más la declaración informativa estandarizada de Santesso et al., 2020).
  2. **Veredicto ejecutivo de comité (`editorial_verdict`):** `[RETAIN]`, `[MONITOR]`, `[PRIORITIZE_UPDATE]` o `[CRITICAL_SHIFT]`.
- **Separación entre predicción y recomendación:** presentar por separado la probabilidad calculada de cambio, sus supuestos y su incertidumbre, y la recomendación editorial derivada de los umbrales. El comité debe poder inspeccionar y modificar los supuestos institucionales sin que la herramienta presente la recomendación como una decisión clínica automática.
- **Trazabilidad de reglas (*Rule Trace*):**
  - Explicación determinista en lenguaje natural (`es` / `en`) de cada compuerta activada.
- **Informe editorial portable:** generar un archivo breve, adjuntable al expediente de una revisión, con fuente de datos, versiones de las reglas y del paquete, supuestos, probabilidades, veredicto, alertas, trazabilidad y confirmación humana. Debe poder exportarse junto con los formatos interoperables del Módulo 1.
- **Bloque de auditoría cualitativa (lista de chequeo humana):**
  - Formulario editable/imprimible para señales fuera del alcance matemático: eventos adversos graves emergentes, retiro regulatorio, obsolescencia del comparador o sesgos críticos detectados en texto completo.

### Módulo 5: Validación institucional y distribución confiable

- **Publicación y revisión de código:** cumplir estrictamente políticas de CRAN (`R CMD check --as-cran` con `0 errors | 0 warnings | 0 notes`) y preparar envío a revisión por pares de software en rOpenSci.
- **Protocolo de piloto en flujo real:** diseño prospectivo/retrospectivo con socio institucional documentando tiempo ahorrado, falsos positivos y sensibilidad frente a decisiones del panel humano.
- **Conjunto público de casos de referencia:** mantener revisiones históricas anonimizadas con desenlaces, decisiones editoriales y actualizaciones ya conocidas. Cada versión debe evaluarse sobre este conjunto, que permitirá reproducir resultados y auditar cambios en reglas, priors o implementación.

### Módulo 6: Blindaje operativo y adopción

1. **Validación prevuelo y degradación controlada (`validate_inputs()`):** detectar antes de entrar a C++ celdas en cero, desviaciones estándar faltantes, medidas mezcladas o $K < 3$, devolviendo diagnósticos claros por fila/estudio y aislando fallos en modo portafolio sin abortar el lote completo.
   - Declarar de manera visible cuándo el resultado no es aplicable o su interpretación es limitada: pocos estudios, medidas mezcladas, datos incompletos, ausencia de un MID contextualizado, proyecciones fuera del dominio validado o incertidumbre excesiva. Esos casos no pueden recibir un veredicto editorial concluyente.
2. **Huella de auditoría inmutable (*Audit Trail*):** estampar versión exacta de `gradetrige`, versión y hash del esquema YAML de reglas, fecha/hora UTC y hash **SHA-256** del archivo de entrada y de los parámetros del modelo.
3. **Perfiles institucionales en YAML (`inst/rules/`):** perfiles preconfigurados y auditables (`profile_default.yaml`, `profile_who.yaml`, `profile_oncology.yaml`, `profile_cardiology.yaml`).
4. **Internacionalización nativa (`i18n`):** diccionarios de mensajes y trazas en español (`es`) e inglés (`en`) desde el lanzamiento.
5. **Modo sombra (`log_human_decision()` / `evaluate_shadow_mode()`):** registro paralelo de decisiones humanas frente a `gradetrige` para construir matrices de confusión y curvas de calibración institucionales.
6. **Documentación segmentada por rol:** referencia técnica (`pkgdown`) para estadísticos/desarrolladores y guía operativa breve sin jerga matemática para editores clínicos.

---

## Parte II. Protocolo de blindaje metodológico y de calidad global

1. **Verificación matemática y cómputo:**
   - Auditoría nodo a nodo de la cuadratura con guardas ante divisiones por cero o no finitud.
   - Paridad numérica dentro de $10^{-8}$ frente a `metafor::rma.uni(..., control = list(threshold = 1e-12))` en 300 casos unimodales y verificación contra maximización global por fuerza bruta en verosimilitudes bimodales.
   - Pruebas de estrés con datos extremos (outliers masivos, varianzas minúsculas, $Q = 0$, $K = 3$).
2. **Rigor en la lógica GRADE:**
   - Parametrización estricta de umbrales (MID, OIS, $I^2$, intervalo de predicción) vía esquemas YAML inmutables y auditables basados en las guías oficiales del GRADE Working Group (Santesso 2020, Zeng 2022, Murad 2024, Guyatt 2025).
   - Trazabilidad algorítmica paso a paso de cada cambio de dominio.
3. **Calidad de software e ingeniería:**
   - Cobertura de pruebas superior al 90 % con `testthat`.
   - Arnés determinista de **pruebas de mutación** sobre el código matemático y las compuertas lógicas GRADE (nota técnica: `styler` es un formateador de código en R, por lo que la mutación se implementa con un arnés dedicado de mutaciones dirigidas al estilo del proyecto `revtriage`).
  - Pruebas de compatibilidad por cada formato soportado de RevMan, GRADEpro GDT y MAGICapp: importación, exportación e igualdad semántica tras una conversión de ida y vuelta.
   - Gestión limpia de memoria en C++ (`std::vector` RAII sin fugas) para ejecución masiva de portafolios.
4. **Seguridad y privacidad:**
   - Hash criptográfico SHA-256 nativo de entradas y parámetros.
   - Ejecución estrictamente local en el navegador bajo `Shinylive` / `WebR`.
5. **Hoja de ruta en cuatro fases:**
   - **Fase Alpha (Núcleo + Ingesta):** núcleo C++/Rcpp + fallback R puro + motor YAML GRADE + importadores y exportadores interoperables de RevMan, GRADEpro GDT y MAGICapp con pruebas de ida y vuelta + `as_gradetrige()` + `validate_inputs()` + SHA-256 + i18n base (`es`/`en`).
   - **Fase Beta (Usabilidad):** reporte auditable en Quarto (`render_triage_report()`) + interfaz `Shinylive` mobile-first con 3 casos precargados y panel de sensibilidad.
   - **Fase Producción (Escala):** API `plumber` + Docker + `triage_portfolio()` + `watch_evidence()` + chequeo CRAN/rOpenSci completo.
   - **Fase Clínica (Impacto):** funciones de *Shadow Mode* (`log_human_decision()`) + protocolo de piloto institucional y manuscrito/preprint.

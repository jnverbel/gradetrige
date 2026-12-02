# Protocolo de Piloto Clínico y Calibración en Modo Sombra (`gradetrige`)

Fecha: 2 de diciembre de 2026  
Versión del paquete: `0.1.0`

## 1. Propósito

Evaluar el desempeño operativo y la seguridad editorial de `gradetrige` en un flujo real de mantenimiento de revisiones sistemáticas o guías de práctica clínica (agencia de evaluación de tecnologías en salud, red GRADE regional o grupo Cochrane), antes de delegar cualquier priorización activa.

## 2. Diseño del piloto

Se contemplan dos modalidades complementarias:

1. **Estudio retrospectivo (semanas 1 a 4):**
   - Selección de 30 a 80 revisiones ya actualizadas por el socio institucional que cuenten con versión basal, lista de estudios nuevos candidatos (con tamaños muestrales), versión actualizada y decisión real del panel editorial (`update` frente a `defer`).
   - Ejecución ciega de `gradetrige` sobre los datos basales y únicamente los tamaños muestrales de los estudios nuevos, sin exponer resultados extraídos ni decisiones humanas.

2. **Modo sombra prospectivo (meses 1 a 6):**
   - Durante 6 meses, cada revisión en vigilancia se evalúa en paralelo con `gradetrige` (`surveil_outcome()` o `triage_portfolio_manifest()`) y con el comité editorial habitual.
   - El comité humano decide de forma independiente sin ver el semáforo de `gradetrige` para evitar sesgo de anclaje.
   - Cada decisión pareada se registra con `log_human_decision()` dejando huella SHA-256 de datos y reglas.

## 3. Criterios de inclusión y dominio de aplicabilidad

- Revisiones sistemáticas con desenlaces principales cuantitativos (`OR`, `RR`, `SMD` o `MD` con umbral clínico MID definido) y perfil GRADE basal documentado.
- Los desenlaces con menos de 3 estudios basales (`K < 3`), `MD` sin MID contextualizado o razón extrema entre estudios candidatos (`> 15x`) se etiquetan automáticamente como `[LIMITED_APPLICABILITY]` y se analizan por separado como casos de derivación humana directa.
- Ninguna recomendación clínica es automática: toda decisión requiere confirmación humana y diligenciamiento de la lista de verificación cualitativa (eventos adversos graves, alertas regulatorias, comparador obsoleto y sesgo crítico en lectura completa).

## 4. Métricas primarias y secundarias

| Dimensión | Métrica | Criterio objetivo |
| --- | --- | --- |
| Seguridad editorial | Sensibilidad para detectar cambios reales de conclusión o recomendación | >= 90 % |
| Eficiencia operativa | Tasa de falsos positivos frente al comité humano | Documentada y reducida tras calibración |
| Calibración probabilística | Puntaje de Brier y curva observada frente a predicha por deciles/quintiles | Brier <= 0,20 |
| Ahorro de tiempo | Minutos ahorrados por revisión al priorizar extracciones completas | Medición pareada antes/después |
| Reproducibilidad | Coincidencia exacta de huellas SHA-256 en re-ejecución independiente | 100 % |

## 5. Recalibración de umbrales institucionales

Al completar el periodo en modo sombra (mínimo 40 decisiones pareadas):

1. Ejecutar `evaluate_shadow_mode()` para obtener la matriz de confusión y el puntaje de Brier basal.
2. Ejecutar `calibrate_shadow_thresholds(shadow_log, min_sensitivity = 0.90)` para identificar el umbral `prioritize` de mayor especificidad que conserve una sensibilidad mínima del 90 %.
3. Registrar el nuevo perfil YAML institucional (por ejemplo `profile_institucion.yaml`) con control de versiones y fecha de aprobación por el comité metodológico.
4. Congelar la configuración y pasar a uso asistido con auditoría trimestral continua.

## 6. Criterios de parada y gobernanza

- Si en el análisis intermedio (a los 3 meses o 20 revisiones) la sensibilidad para cambios críticos cae por debajo de 80 % o aparece un falso negativo de seguridad que no fue capturado por la lista cualitativa, se detiene el paso a uso asistido y se revisan los umbrales y reglas antes de continuar.
- Todos los archivos de ensayos no publicados se procesan de forma local (paquete R o aplicación web en el navegador) sin salir del entorno institucional del socio.

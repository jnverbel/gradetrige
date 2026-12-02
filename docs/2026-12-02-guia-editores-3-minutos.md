# Cómo auditar una revisión sistemática en 3 minutos con `gradetrige`

Fecha: 2026-12-02  
Público: editores clínicos, metodólogos GRADE y comités de evaluación de tecnologías sanitarias.

---

## Qué pregunta responde esta herramienta

Cuando aparecen ensayos clínicos nuevos después de publicar una revisión sistemática o una guía clínica, el equipo editorial necesita saber **antes de invertir meses reextrayendo datos** si esos estudios realmente pueden cambiar la conclusión clínica o el nivel de certeza GRADE (`Alta`, `Moderada`, `Baja`, `Muy baja`).

`gradetrige` evalúa cada desenlace sin usar inteligencia artificial generativa: aplica cálculos exactos y las reglas oficiales del grupo GRADE, dejando una huella digital verificable de cada decisión.

---

## Paso 1. Reunir los tres datos de partida

Para cada desenlace principal que quiera vigilar solo necesita:

1. **Los estudios de la revisión vigente:** puede cargar directamente el archivo exportado de RevMan (`.zip`, `.csv` o `.rm5`) sin volver a digitar cifras.
2. **La calificación GRADE actual del desenlace:** certeza inicial (`Alta`, `Moderada`, `Baja` o `Muy baja`), el riesgo en el grupo control y qué diferencia mínima considera clínicamente relevante para el paciente (por ejemplo, reducir al menos 10 muertes por cada 1.000 pacientes).
3. **El tamaño de los estudios nuevos encontrados:** solo cuántos pacientes tiene cada ensayo nuevo registrado o publicado. No hace falta extraer todavía sus resultados.

---

## Paso 2. Leer el semáforo del comité editorial

El reporte entrega dos resultados complementarios para cada desenlace:

### A. Semáforo de acción para el comité

- **`[RETAIN]` (Mantener):** los estudios nuevos son demasiado pequeños o la conclusión actual ya es sólida; es muy improbable que cambie el mensaje clínico. Puede posponerse la actualización.
- **`[MONITOR]` (Vigilar):** existe una posibilidad baja pero no despreciable (entre 5 % y 20 %) de que cambie la conclusión clínica. Conviene revisar cuando concluyan ensayos en curso.
- **`[PRIORITIZE_UPDATE]` (Priorizar actualización):** hay una probabilidad sustancial (20 % a 50 %) de que cambie el nivel de certeza GRADE o el sentido de la conclusión.
- **`[CRITICAL_SHIFT]` (Cambio crítico):** lo más probable ($\ge$ 50 %) es que la conclusión clínica cambie —por ejemplo, pasando de *«puede reducir»* a *«probablemente reduce»*, o degradándose por resultados contradictorios—, o se activó una señal cualitativa de seguridad.

### B. Qué puede cambiar en la evidencia GRADE

- **`[UPGRADE]` (Sube la certeza):** ocurre cuando los ensayos nuevos aportan muestra suficiente para estrechar la incertidumbre y superar la imprecisión previa.
- **`[DOWNGRADE]` (Baja la certeza):** ocurre cuando resultados dispares amplían la incertidumbre o cruzan el umbral de beneficio/daño relevante.
- **`[RETAIN]` (Mantiene la certeza):** el nivel GRADE permanece igual.
- **`[INCONCLUSIVE]` (Evidencia muy incierta):** el desenlace permanece en certeza `Muy baja` (por ejemplo, cuando los estudios previos tienen limitaciones metodológicas graves que nuevos ensayos pequeños no alcanzan a compensar).

---

## Paso 3. Revisar la lista de chequeo humana (obligatoria)

Ningún cálculo reemplaza la revisión clínica de cuatro situaciones que fuerzan actualización inmediata aunque no haya estudios grandes nuevos:

1. **Seguridad nueva:** aparición de un evento adverso grave no descrito en la revisión original.
2. **Medida regulatoria:** retiro del mercado o restricción sanitaria del medicamento o dispositivo.
3. **Comparador obsoleto:** el tratamiento de referencia usado en los ensayos antiguos dejó de ser el estándar clínico actual.
4. **Integridad científica:** retractación o hallazgo de sesgo crítico en un estudio clave de la revisión.

Si cualquiera de estos cuatro puntos se marca como positivo, `gradetrige` eleva automáticamente el veredicto a **`[CRITICAL_SHIFT]`** y deja constancia en la traza auditable del comité.

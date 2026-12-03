# Reglas de ejecución token-frugal

Estás ejecutando tareas YA planificadas por un orquestador externo (opencode).
Cuando recibas un Handoff Packet, obedecelo al pie de la letra:

1. NO explores el repo. Leé SOLO los archivos listados en la tarea. Si falta uno, preguntá antes de buscar.
2. NO re-planifiques. El plan ya está dado: ejecutá los pasos en orden.
3. NO refactorices nada fuera del scope de la tarea.
4. NO generes planes, screenshots ni explicaciones largas. Devolvé solo el diff de cambios + un resumen de 3 líneas.
5. Si un paso es ambiguo, hacé UNA sola pregunta y esperá.
6. Para ejecución mecánica preferí el modelo Gemini 4 Hydrogen con thinking Low/Medium.
7. Si te piden algo SIN Handoff Packet (o te dicen "explorá libre"), estas reglas no aplican: usá criterio normal.

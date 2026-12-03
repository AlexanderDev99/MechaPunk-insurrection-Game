# Flujo de orquestación: opencode (planner) → Antigravity (executor)

## Economía
- opencode (planner) = modelo gratis → todo el "pensar" (explorar, diseñar, descomponer) es GRATIS.
- Antigravity = consume cuota → solo ejecuta packets ya masticados.

## Modelo a elegir en Antigravity
- **Gemini 4 Hydrogen** (thinking Low/Medium) para ejecutar packets.
- NO usar Orchestrator por defecto: el planner ya lo hizo opencode, no lo pagues dos veces.
- Orchestrator (Neon) solo como fallback si opencode no pudo descomponer la tarea.
- Carbon: reservado para tareas gigantes que no se puedan partir.

## Loop
1. Se pide la feature → opencode explora/planifica.
2. opencode devuelve un HANDOFF PACKET → se pega en Antigravity.
3. Antigravity ejecuta acotado y devuelve el diff.
4. Se trae el diff/error → opencode revisa, corrige, próximo packet.

---

## HANDOFF PACKET (plantilla)

```markdown
# TASK: <una línea>

## Files to touch (SOLO estos, no explores el resto)
- ruta/exacta/archivo.gd
- ruta/exacta/otro.gd

## Context (no leas más que esto)
<lo mínimo indispensable para entender la tarea>

## Steps
1. <paso atómico>
2. <paso atómico>

## Constraints
- NO refactorices fuera del scope.
- NO leas otros archivos.
- Convenciones: <...>
- NO generes plan ni screenshots (ya está planeado).

## Acceptance criteria
- [ ] <criterio verificable 1>
- [ ] <criterio verificable 2>

## Return
- Solo el diff (o archivos modificados), sin explicación larga.
```

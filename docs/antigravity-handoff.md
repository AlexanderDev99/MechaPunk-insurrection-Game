# Flujo de orquestación: opencode (planner) → Antigravity (executor)

## Economía
- opencode (yo) = modelo gratis → todo el "pensar" (explorar, diseñar, descomponer) es GRATIS.
- Antigravity = consume tu cuota → solo ejecuta packets ya masticados.

## Modelo a elegir en Antigravity
- **Hydrogen** (thinking Low/Medium) para ejecutar packets. NO usar Orchestrator por defecto:
  el planner ya lo hizo opencode, no lo pagues dos veces.
- **Orchestrator (Neon)** solo como fallback si opencode no pudo descomponer la tarea.

## Loop
1. Vos pedís la feature acá → yo exploro/planifico.
2. Te devuelvo un HANDOFF PACKET → lo pegás en Antigravity.
3. Antigravity ejecuta acotado y devuelve el diff.
4. Traés el diff/error → reviso, corrijo, próximo packet.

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
```
```

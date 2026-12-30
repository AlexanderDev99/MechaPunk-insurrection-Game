# MechaPunk Insurrection

**Universidad Central del Ecuador** · Facultad de Ingeniería y Ciencias Aplicadas · Carrera de Computación  
**Asignatura:** Proyecto de Videojuegos  
**Motor:** Godot Engine 4.7 (`Forward Plus` / `GodotPhysics3D`) + Blender (modelos 3D `.glb`)  
**Plataforma Objetivo:** PC (Windows 10/11, 64 bits)

---

## Descripción General

**MechaPunk Insurrection** es un *platform brawler* 2.5D de extracción táctica estilo *Super Smash Bros.* en el que dos bandos —**Rebeldes** (Azul) y **Guardias** (Rojo)— se enfrentan en partidas **1v1**, **2v2** y **3v3** (**VS IA** y **Multijugador Local** con teclado y mandos *hot-plug*) para disputar, proteger y retener la **Tarjeta Maestra** antes de que finalice el reloj (o durante 3.0 segundos continuos en **Tiempo Extra**).

---

## Estado Actual de las Fases

- **✅ Fase 1 — Selección de Personajes + Modos con IA:**
  - Grilla pixel-art escalable con **15 luchadores jugables** (3 Rebeldes, 3 Guardias y 9 Especiales) y **20 arenas 2.5D** (estándar, temáticas, móviles y transformables).
  - Pedestales animados en orden fijo (`P1 → P6`) con colores únicos por jugador y soporte flexible para humanos + IA (`VS IA` con 4 dificultades y `Local` hasta `3v3`).
- **✅ Fase 2 — Sistema de Combos, Combate Profundo y Sprites:**
  - Combos en tierra (`Jab → Dash Strike / Hook → Finisher`), ataques direccionales (`Uppercut`, `Low Sweep`, `Air Spike`, `Dash Strike`), Parry Perfecto (`0.16s`), *hitstop* escalado y tarjetas HUD `SmashFighterCard`.
  - Intro narrativa, pantalla de victoria en cámara lenta, diagramas dinámicos Xbox/PlayStation/Teclado y 11+ pistas OST integradas.
- **✅ Fase 3 — Armamento Aleatorio en Escenarios (Pixel Art):**
  - `WeaponSpawner3D` y cajas estilo *Metal Slug* (`SupplyCrate3D`) con caída vertical, recogida solo al aterrizar y anclaje en plataformas móviles (`AnimatableBody3D`).
  - 3 armas jugables (**Rifle de Plasma**, **Martillo Hidráulico** y **Granada**), 26 animaciones integradas en los 15 personajes, badge de arma en HUD e IA táctica (`SEEK_WEAPON`).
- **⏳ Fase 4 — Multijugador en Red Local (LAN):**
  - Pendiente (arquitectura Host autoritativo en red local con `ENetMultiplayerPeer`).

---

## Arquitectura y Sistemas Principales

- **Gameplay y Físicas 2.5D (`scripts_3d/player_3d.gd`, `arena_3d.gd`, `keycard_3d.gd`):** salto variable, doble salto, *fast-fall*, *coyote time*, *jump buffer*, *Slide Dash*, escudo rompible, inestabilidad porcentual (`0%–300%`) y cámara dinámica con paralaje 2.5D.
- **Armamento (`scripts_3d/weapons/`):** `WeaponSpawner3D`, `SupplyCrate3D`, `PlasmaProjectile3D` y `PlantedGrenade3D`.
- **Inteligencia Artificial (`scripts_3d/ai/`):** `FighterAIController` (FSM con percepción visual/auditiva y uso táctico de armas) y `AIPerception`.
- **Sistemas Core (`scripts_3d/systems/`):** `EventManager` (bus global desacoplado), `ObjectPool3D` / `VFXPoolManager3D` y `SaveManager` (persistencia JSON en `user://mechapunk_save.json`).

---

## Cómo Ejecutar el Proyecto

1. Abrir **Godot Engine 4.7**.
2. Importar el archivo `project.godot` de esta carpeta (`MechaPunk-Insurrection`).
3. Pulsar **F5** para iniciar desde `scenes_3d/menus/intro_sequence.tscn`.
4. Controles base: `A/D` mover, `W/Espacio` salto, `S` bajar / barrida, `J` combo / arma rápida, `I/E` patada voladora, `K` ataque cargado / arma cargada, `Shift/L` *Slide Dash*, `C/Ctrl` escudo / parry, `Tab` ubicar personaje, `F3` FPS, `H` ayuda, `Esc` pausa, `F11` pantalla completa. Soporta mandos Xbox, PlayStation y Switch con detección *hot-plug*.

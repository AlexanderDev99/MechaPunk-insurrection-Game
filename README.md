# MechaPunk Insurrection — Versión Alfa (`v0.9-alpha`)

**Universidad Central del Ecuador** · Facultad de Ingeniería y Ciencias Aplicadas · Carrera de Computación  
**Asignatura:** Proyecto de Videojuegos — Evaluación Sumativa I (Versión Alfa)  
**Motor:** Godot Engine 4.7 (`Forward Plus` / `GodotPhysics3D`) + Blender 5.3 (79 activos 3D `.glb`)  
**Plataforma Objetivo:** PC (Windows 10/11, 64 bits)

---

## Descripción General

**MechaPunk Insurrection** (título previo: *Mecha Escape*) es un *platform brawler* 2.5D de extracción táctica estilo *Super Smash Bros.* en el que dos bandos asimétricos —**Rebeldes** (Equipo Azul) y **Guardias** (Equipo Rojo)— se enfrentan en partidas **1v1** y **2v2** (**VS IA** y **Multijugador Local** con teclado y mandos *hot-plug*) para disputar, proteger y retener la **Tarjeta Maestra** antes de que finalice el reloj (o durante 3.0 segundos continuos en **Tiempo Extra**).

---

## Sistemas Implementados en la Versión Alfa (`v0.9-alpha`)

- **Gameplay y Físicas 2.5D (`player_3d.gd`, `arena_3d.gd`, `keycard_3d.gd`):**
  - Controlador `CharacterBody3D` a 60 Hz con **salto variable**, doble salto, *fast-fall*, ***coyote time*** (`0.10 s`), ***jump buffer*** (`0.14 s`), plataformas *one-way*, *Slide Dash*, escudo rompible y sistema de inestabilidad porcentual (`0%–300%`) con *knockback*.
  - Cámara dinámica unificada (`Z = 24.5 m`) con suavizado `lerp` y **paralaje 2.5D**.
  - **18 arenas 2.5D** cimentadas (6 estándar, 4 temáticas, 4 con plataformas móviles sincronizadas y 4 transformables con *Arena Tetris* de 6 planos deterministas y *Dimensión Cuántica* con portal espiral).
- **Inteligencia Artificial Formal (`scripts_3d/ai/`):**
  - `FighterAIController` con **Máquina de Estados Finitos (FSM)** de 7 estados (`PATROL`, `RECOVER`, `SEEK_KEYCARD`, `EVADE_CARRIER`, `CHASE_ENEMY`, `ATTACK`, `DEFEND`) y ciclo explícito `sense() -> think() -> act()`.
  - `AIPerception` con rangos explícitos de **visión** (`22.0 m`) y **oído reactivo** (`14.0 m`) conectado a `EventManager.sound_stimulus_emitted`.
- **Arquitectura Desacoplada, Object Pooling y Persistencia (`scripts_3d/systems/`):**
  - **`EventManager` (Autoload):** Bus central desacoplado de 16 eventos globales con telemetría (`get_telemetry()`).
  - **`ObjectPool3D` & `VFXPoolManager3D`:** Reciclaje sin `queue_free()` en combate para `HitSparks` (20) y `DashGhosts` (18), sumado al pool de 12 canales SFX en `AudioManager`.
  - **`SaveManager` (Autoload):** Guardado y carga JSON en `user://mechapunk_save.json` para ajustes y estadísticas del piloto, con interfaz **PERFIL Y GUARDADO** en el Menú Principal y botón de guardado en Pausa.

---

## Estructura de Ramas Git

- `main`: Rama principal estable (etiquetada con **`v0.9-alpha`**).
- `develop`: Rama de integración continua del equipo.
- `feature/arte-arenas-3d`: Activos 2D/3D (79 modelos `.glb`, sprites, audio, shaders y 18 arenas).
- `feature/gameplay-fisicas-dinamicas`: Controlador 2.5D, combate, Tarjeta Maestra, menús y mecánicas dinámicas.
- `feature/arquitectura-alfa-ia`: `EventManager`, `ObjectPool3D`, `VFXPoolManager3D`, `SaveManager`, `FighterAIController` y `AIPerception`.

---

## Cómo Ejecutar el Proyecto

1. Abrir **Godot Engine 4.7**.
2. Importar el archivo `project.godot` de este repositorio.
3. Pulsar **F5** para iniciar desde `scenes_3d/menus/main_menu.tscn`.
4. Controles base: `A/D` mover, `W/Espacio` salto, `S` bajar plataforma, `J` *Lead Jab*, `I/E` *Flying Kick*, `K` *Cross Punch* (mantener para cargar), `Shift/L` *Slide Dash*, `C/Ctrl` Escudo, `Tab` ubicar personaje, `F3` contador de FPS, `H` ayuda, `Esc` pausa, `F11` pantalla completa. También soporta mandos Xbox, PlayStation y Switch con detección *hot-plug*.

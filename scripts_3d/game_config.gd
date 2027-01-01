extends Node

## Configuración global y Gestor de Dispositivos Universales — MechaPunk Insurrection (Autoload: GameConfig)
## - Registra navegación UI universal en cualquier mando (A/✕ = Aceptar, B/○ = Cancelar/Atrás, Stick/D-Pad)
## - Asigna automáticamente Teclado y cualquier mando (Xbox, PlayStation, Switch, genérico) con hot-plug
## - Administra modos independientes: "vs_ai", "local" y "online"

signal devices_changed(message: String)
signal slots_changed()
signal display_mode_changed(is_fullscreen: bool)
signal fps_counter_changed(enabled: bool)
signal controller_prompts_changed(family: String)
signal colors_changed()

const CHARACTERS: Array[Dictionary] = [
	{
		"id": "fugitivo_01",
		"name": "REBELDE-01",
		"subtitle": "Unidad de Ensamblaje",
		"faction": "fugitives",
		"faction_label": "REBELDES",
		"lore": "Unidad defectuosa que desarrolló conciencia en la línea central. Equilibrada, ágil y letal en el aire.",
		"status": "LISTO",
		"team_color": Color(0.18, 0.72, 1.0, 1.0),
		"portrait": "res://assets/ui/portraits/fugitivo_01.png",
		"sprite_frames": "res://assets/characters/fugitivo_01/fugitivo_01_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 5.9,
		"kb_taken_mult": 1.0,
		"power_mult": 1.0,
		"archetype": "balanced",
		"combo_speed_mult": 1.04,
		"shield_damage_mult": 1.0,
		"air_combo_bonus": 1.08,
		"stat_speed": 80,
		"stat_weight": 62,
		"stat_power": 72,
	},
	{
		"id": "fugitivo_02",
		"name": "REBELDE-02",
		"subtitle": "Unidad de Soldadura",
		"faction": "fugitives",
		"faction_label": "REBELDES",
		"lore": "Chasis reforzado contra chispas y altas temperaturas. Golpes pesados con mayor empuje direccional.",
		"status": "LISTO",
		"team_color": Color(0.18, 0.72, 1.0, 1.0),
		"portrait": "res://assets/ui/portraits/fugitivo_02.png",
		"sprite_frames": "res://assets/characters/fugitivo_02/fugitivo_02_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 5.55,
		"kb_taken_mult": 0.92,
		"power_mult": 1.12,
		"archetype": "heavy",
		"combo_speed_mult": 0.94,
		"shield_damage_mult": 1.26,
		"air_combo_bonus": 1.0,
		"stat_speed": 68,
		"stat_weight": 76,
		"stat_power": 84,
	},
	{
		"id": "fugitivo_03",
		"name": "REBELDE-03",
		"subtitle": "Unidad de Logística",
		"faction": "fugitives",
		"faction_label": "REBELDES",
		"lore": "Blindaje aligerado para transporte rápido de suministros. La unidad más veloz para escapar con la Tarjeta.",
		"status": "LISTO",
		"team_color": Color(0.18, 0.72, 1.0, 1.0),
		"portrait": "res://assets/ui/portraits/fugitivo_03.png",
		"sprite_frames": "res://assets/characters/fugitivo_03/fugitivo_03_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 6.35,
		"kb_taken_mult": 1.10,
		"power_mult": 0.94,
		"archetype": "speedster",
		"combo_speed_mult": 1.16,
		"shield_damage_mult": 0.92,
		"air_combo_bonus": 1.05,
		"stat_speed": 95,
		"stat_weight": 48,
		"stat_power": 64,
	},
	{
		"id": "centinela_01",
		"name": "GUARDIA-01",
		"subtitle": "Guardia de Planta",
		"faction": "security",
		"faction_label": "GUARDIAS",
		"lore": "Patrulla táctica de seguridad industrial. Blindaje reforzado que resiste alto knockback antes de salir del ring.",
		"status": "LISTO",
		"team_color": Color(1.0, 0.22, 0.30, 1.0),
		"portrait": "res://assets/ui/portraits/centinela_01.png",
		"sprite_frames": "res://assets/characters/centinela_01/centinela_01_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 5.25,
		"kb_taken_mult": 0.84,
		"power_mult": 1.14,
		"archetype": "balanced",
		"combo_speed_mult": 1.0,
		"shield_damage_mult": 1.12,
		"air_combo_bonus": 1.04,
		"stat_speed": 64,
		"stat_weight": 86,
		"stat_power": 88,
	},
	{
		"id": "centinela_02",
		"name": "ANTIDISTURBIOS",
		"subtitle": "Guardia Pesado",
		"faction": "security",
		"faction_label": "GUARDIAS",
		"lore": "Fuerza bruta acorazada para contención de motines. Lento en carrera, pero devastador con ataques cargados.",
		"status": "LISTO",
		"team_color": Color(1.0, 0.22, 0.30, 1.0),
		"portrait": "res://assets/ui/portraits/centinela_02.png",
		"sprite_frames": "res://assets/characters/centinela_02/centinela_02_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 4.95,
		"kb_taken_mult": 0.78,
		"power_mult": 1.20,
		"archetype": "heavy",
		"combo_speed_mult": 0.90,
		"shield_damage_mult": 1.38,
		"air_combo_bonus": 0.96,
		"stat_speed": 52,
		"stat_weight": 95,
		"stat_power": 96,
	},
	{
		"id": "centinela_03",
		"name": "INTERCEPTOR-03",
		"subtitle": "Guardia Interceptor",
		"faction": "security",
		"faction_label": "GUARDIAS",
		"lore": "Unidad táctica de persecución con óptica magenta. Diseñada para cazar rebeldes y arrebatar la Tarjeta Maestra.",
		"status": "LISTO",
		"team_color": Color(1.0, 0.22, 0.30, 1.0),
		"portrait": "res://assets/ui/portraits/centinela_03.png",
		"sprite_frames": "res://assets/characters/centinela_03/centinela_03_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 5.65,
		"kb_taken_mult": 0.90,
		"power_mult": 1.08,
		"archetype": "speedster",
		"combo_speed_mult": 1.14,
		"shield_damage_mult": 0.98,
		"air_combo_bonus": 1.10,
		"stat_speed": 76,
		"stat_weight": 78,
		"stat_power": 82,
	},
	{
		"id": "huma",
		"name": "HUMA",
		"subtitle": "Espíritu Andino",
		"faction": "special",
		"faction_label": "ESPECIAL",
		"lore": "Danzante ancestral del Diablo Huma que irrumpe en la fábrica. Agilidad suprema y combos rápidos sin lealtad fija.",
		"status": "LISTO",
		"team_color": Color(1.0, 0.72, 0.14, 1.0),
		"portrait": "res://assets/ui/portraits/huma.png",
		"sprite_frames": "res://assets/characters/huma/huma_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 6.25,
		"kb_taken_mult": 1.04,
		"power_mult": 1.02,
		"archetype": "speedster",
		"combo_speed_mult": 1.18,
		"shield_damage_mult": 0.96,
		"air_combo_bonus": 1.10,
		"stat_speed": 94,
		"stat_weight": 56,
		"stat_power": 76,
	},
	{
		"id": "master_chief",
		"name": "JEFE MAESTRO",
		"subtitle": "Spartan-117",
		"faction": "special",
		"faction_label": "ESPECIAL",
		"lore": "Supersoldado Spartan-117 en armadura Mjolnir Mk VI. Precisión táctica, blindaje equilibrado y dominio total en cualquier frente.",
		"status": "LISTO",
		"team_color": Color(1.0, 0.72, 0.14, 1.0),
		"portrait": "res://assets/ui/portraits/master_chief.png",
		"sprite_frames": "res://assets/characters/master_chief/master_chief_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 5.85,
		"kb_taken_mult": 0.88,
		"power_mult": 1.12,
		"archetype": "balanced",
		"combo_speed_mult": 1.06,
		"shield_damage_mult": 1.10,
		"air_combo_bonus": 1.08,
		"stat_speed": 78,
		"stat_weight": 82,
		"stat_power": 86,
	},
	{
		"id": "doom_slayer",
		"name": "DOOM SLAYER",
		"subtitle": "Cazador Infernal",
		"faction": "special",
		"faction_label": "ESPECIAL",
		"lore": "Leyenda acorazada de eras oscuras con capa de piel y escudo sierra. Fuerza bruta demoledora que destroza defensas.",
		"status": "LISTO",
		"team_color": Color(1.0, 0.72, 0.14, 1.0),
		"portrait": "res://assets/ui/portraits/doom_slayer.png",
		"sprite_frames": "res://assets/characters/doom_slayer/doom_slayer_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 5.45,
		"kb_taken_mult": 0.76,
		"power_mult": 1.22,
		"archetype": "heavy",
		"combo_speed_mult": 0.96,
		"shield_damage_mult": 1.40,
		"air_combo_bonus": 1.02,
		"stat_speed": 66,
		"stat_weight": 96,
		"stat_power": 98,
	},
	{
		"id": "dino_bot",
		"name": "DINO-BOT",
		"subtitle": "Mecha Depredador",
		"faction": "special",
		"faction_label": "ESPECIAL",
		"lore": "Tiranosaurio biomecánico de coraza carmesí y núcleos dorados. Emboscadas brutales y mandíbula trituradora en cualquier bando.",
		"status": "LISTO",
		"team_color": Color(1.0, 0.72, 0.14, 1.0),
		"portrait": "res://assets/ui/portraits/dino_bot.png",
		"sprite_frames": "res://assets/characters/dino_bot/dino_bot_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 6.00,
		"kb_taken_mult": 0.84,
		"power_mult": 1.16,
		"archetype": "balanced",
		"combo_speed_mult": 1.08,
		"shield_damage_mult": 1.20,
		"air_combo_bonus": 1.06,
		"stat_speed": 82,
		"stat_weight": 86,
		"stat_power": 92,
	},
	{
		"id": "dr_zombie",
		"name": "DR. ZOMBIE",
		"subtitle": "Científico No-Muerto",
		"faction": "special",
		"faction_label": "ESPECIAL",
		"lore": "Genio reanimado del laboratorio en cuarentena. Movimientos impredecibles, resistencia tenaz y combos tóxicos.",
		"status": "LISTO",
		"team_color": Color(1.0, 0.72, 0.14, 1.0),
		"portrait": "res://assets/ui/portraits/dr_zombie.png",
		"sprite_frames": "res://assets/characters/dr_zombie/dr_zombie_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 5.75,
		"kb_taken_mult": 0.90,
		"power_mult": 1.08,
		"archetype": "balanced",
		"combo_speed_mult": 1.10,
		"shield_damage_mult": 1.06,
		"air_combo_bonus": 1.04,
		"stat_speed": 74,
		"stat_weight": 76,
		"stat_power": 82,
	},
	{
		"id": "santa_bot",
		"name": "SANTA-BOT",
		"subtitle": "Repartidor Cibernético",
		"faction": "special",
		"faction_label": "ESPECIAL",
		"lore": "Autómata navideño con visor táctico verde y saco blindado. Golpes contundentes y gran aguante contra expulsiones.",
		"status": "LISTO",
		"team_color": Color(1.0, 0.72, 0.14, 1.0),
		"portrait": "res://assets/ui/portraits/santa_bot.png",
		"sprite_frames": "res://assets/characters/santa_bot/santa_bot_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 5.35,
		"kb_taken_mult": 0.78,
		"power_mult": 1.18,
		"archetype": "heavy",
		"combo_speed_mult": 0.95,
		"shield_damage_mult": 1.32,
		"air_combo_bonus": 0.98,
		"stat_speed": 62,
		"stat_weight": 94,
		"stat_power": 92,
	},
	{
		"id": "sir_hollow",
		"name": "SIR HOLLOW",
		"subtitle": "Señor de la Cripta",
		"faction": "special",
		"faction_label": "ESPECIAL",
		"lore": "Caballero espectral de calabaza ardiente y farol maldito. Velocidad fantasmal y presión aérea implacable.",
		"status": "LISTO",
		"team_color": Color(1.0, 0.72, 0.14, 1.0),
		"portrait": "res://assets/ui/portraits/sir_hollow.png",
		"sprite_frames": "res://assets/characters/sir_hollow/sir_hollow_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 6.20,
		"kb_taken_mult": 1.02,
		"power_mult": 1.04,
		"archetype": "speedster",
		"combo_speed_mult": 1.16,
		"shield_damage_mult": 0.98,
		"air_combo_bonus": 1.12,
		"stat_speed": 92,
		"stat_weight": 58,
		"stat_power": 78,
	},
	{
		"id": "cosmo",
		"name": "COSMO",
		"subtitle": "Explorador Orbital",
		"faction": "special",
		"faction_label": "ESPECIAL",
		"lore": "Astronauta veterano de estaciones espaciales perdidas. Traje presurizado equilibrado, gran control aéreo y serenidad en gravedad cero.",
		"status": "LISTO",
		"team_color": Color(1.0, 0.72, 0.14, 1.0),
		"portrait": "res://assets/ui/portraits/cosmo.png",
		"sprite_frames": "res://assets/characters/cosmo/cosmo_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 5.80,
		"kb_taken_mult": 0.90,
		"power_mult": 1.08,
		"archetype": "balanced",
		"combo_speed_mult": 1.06,
		"shield_damage_mult": 1.08,
		"air_combo_bonus": 1.14,
		"stat_speed": 78,
		"stat_weight": 76,
		"stat_power": 82,
	},
	{
		"id": "xeno",
		"name": "XENO",
		"subtitle": "Organismo Perfecto",
		"faction": "special",
		"faction_label": "ESPECIAL",
		"lore": "Depredador biomecánico de exoesqueleto oscuro y cola letal. Velocidad depredadora, zarpazos veloces y combos agresivos.",
		"status": "LISTO",
		"team_color": Color(1.0, 0.72, 0.14, 1.0),
		"portrait": "res://assets/ui/portraits/xeno.png",
		"sprite_frames": "res://assets/characters/xeno/xeno_frames.tres",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"move_speed": 6.30,
		"kb_taken_mult": 1.04,
		"power_mult": 1.10,
		"archetype": "speedster",
		"combo_speed_mult": 1.18,
		"shield_damage_mult": 1.04,
		"air_combo_bonus": 1.12,
		"stat_speed": 94,
		"stat_weight": 56,
		"stat_power": 86,
	},
]

const ARENAS: Array[Dictionary] = [
	{
		"id": "fundicion",
		"category": "standard",
		"name": "SECTOR FUNDICIÓN",
		"tag": "HORNO // CALOR",
		"description": "Puente de acero sobre metal fundido con 3 pasarelas elevadas. Brasas ascendentes y resplandor térmico en los bordes.",
		"scene_path": "res://scenes_3d/arena_3d.tscn",
		"preview_path": "res://assets/environment/bg_foundry_far.png",
		"accent_color": Color(1.0, 0.56, 0.14, 1.0),
		"layout_id": "foundry",
	},
	{
		"id": "ensamblaje",
		"category": "standard",
		"name": "LÍNEA DE ENSAMBLAJE",
		"tag": "ALAS FLOTANTES // CHISPAS",
		"description": "Isla central rodeada por dos alas flotantes, pasarelas medias y puente superior. Chispas cian y arcos de soldadura al fondo.",
		"scene_path": "res://scenes_3d/arena_ensamblaje_3d.tscn",
		"preview_path": "res://assets/environment/bg_assembly_far.png",
		"accent_color": Color(0.18, 0.94, 1.0, 1.0),
		"layout_id": "assembly",
	},
	{
		"id": "servidores",
		"category": "standard",
		"name": "NÚCLEO DE SERVIDORES",
		"tag": "TORRE IA // GLITCH",
		"description": "Donde nació la falla de conciencia. Piso compacto, islas laterales elevadas y puentes de energía con scanlines y micro-glitches.",
		"scene_path": "res://scenes_3d/arena_servidores_3d.tscn",
		"preview_path": "res://assets/environment/bg_servers_far.png",
		"accent_color": Color(0.16, 1.0, 0.62, 1.0),
		"layout_id": "servers",
	},
	{
		"id": "criogenia",
		"category": "standard",
		"name": "CÁMARA CRIOGÉNICA",
		"tag": "FOSO HELADO // ESCARCHA",
		"description": "Planta de nitrógeno líquido con pisos partidos sobre un foso central y puente helado. Cristales de hielo y escarcha en pantalla.",
		"scene_path": "res://scenes_3d/arena_criogenia_3d.tscn",
		"preview_path": "res://assets/environment/bg_cryo_far.png",
		"accent_color": Color(0.50, 0.90, 1.0, 1.0),
		"layout_id": "cryo",
	},
	{
		"id": "muelle",
		"category": "standard",
		"name": "MUELLE DE CARGA",
		"tag": "COMPUERTA // REFLECTORES",
		"description": "Último hangar antes de la compuerta de salida. Contenedores blindados, cinta elevada, vapor industrial y reflectores móviles.",
		"scene_path": "res://scenes_3d/arena_muelle_3d.tscn",
		"preview_path": "res://assets/environment/bg_cargo_far.png",
		"accent_color": Color(1.0, 0.78, 0.22, 1.0),
		"layout_id": "cargo",
	},
	{
		"id": "azotea",
		"category": "standard",
		"name": "AZOTEA EXTERIOR",
		"tag": "★ FUERA DE FÁBRICA // LLUVIA",
		"description": "¡Lograron salir de la megafábrica! Helipuerto nocturno bajo tormenta con gotas de lluvia en pantalla, relámpagos y cielo abierto.",
		"scene_path": "res://scenes_3d/arena_azotea_3d.tscn",
		"preview_path": "res://assets/environment/bg_rooftop_far.png",
		"accent_color": Color(0.42, 0.72, 1.0, 1.0),
		"layout_id": "rooftop",
	},
	{
		"id": "doom",
		"category": "extra",
		"name": "INFIERNO ARGENT",
		"tag": "★ EXTRA DOOM // LAVA ARGENT",
		"description": "Ciudadela gótica de obsidiana sobre un abismo de lava carmesí. Altar central elevado, balcones altos, braseros y pulsos infernales.",
		"scene_path": "res://scenes_3d/arena_doom_3d.tscn",
		"preview_path": "res://assets/environment/bg_doom_far.png",
		"accent_color": Color(1.0, 0.24, 0.16, 1.0),
		"layout_id": "doom",
	},
	{
		"id": "halo",
		"category": "extra",
		"name": "ANILLO FORERUNNER",
		"tag": "★ EXTRA HALO // LUZ DURA",
		"description": "Bastión Forerunner bajo un anillo orbital. Plataforma central, alas laterales con foso, puentes de luz dura cian y torres de haz.",
		"scene_path": "res://scenes_3d/arena_halo_3d.tscn",
		"preview_path": "res://assets/environment/bg_halo_far.png",
		"accent_color": Color(0.22, 0.90, 1.0, 1.0),
		"layout_id": "halo",
	},
	{
		"id": "zombies",
		"category": "extra",
		"name": "CIUDAD INFECTADA",
		"tag": "★ EXTRA ZOMBIES // CUARENTENA",
		"description": "Autopista colapsada en zona de cuarentena nocturna. Combate sobre el techo de un camión militar, barricadas y esporas tóxicas.",
		"scene_path": "res://scenes_3d/arena_zombies_3d.tscn",
		"preview_path": "res://assets/environment/bg_zombies_far.png",
		"accent_color": Color(0.36, 0.96, 0.34, 1.0),
		"layout_id": "zombies",
	},
	{
		"id": "espacio",
		"category": "extra",
		"name": "ESTACIÓN ORBITAL",
		"tag": "★ EXTRA ESPACIO // ÓRBITA",
		"description": "Casco espacial sobre el horizonte terrestre. Alas de paneles solares en voladizo, propulsores de plasma y asteroides en rotación.",
		"scene_path": "res://scenes_3d/arena_espacio_3d.tscn",
		"preview_path": "res://assets/environment/bg_space_far.png",
		"accent_color": Color(0.58, 0.68, 1.0, 1.0),
		"layout_id": "space",
	},
	{
		"id": "tren",
		"category": "extra_moving",
		"name": "TREN BALA MAGLEV",
		"tag": "★ EXTRA MÓVIL // NOCTURNO MAGLEV",
		"description": "Combate nocturno sobre 3 vagones bala separados levitando a toda velocidad sobre rieles magnéticos frente a una metrópoli futurista con estelas de neón.",
		"scene_path": "res://scenes_3d/arena_tren_3d.tscn",
		"preview_path": "res://assets/environment/bg_train_far.png",
		"accent_color": Color(0.18, 0.94, 1.0, 1.0),
		"layout_id": "train",
	},
	{
		"id": "barco",
		"category": "extra_moving",
		"name": "GALEÓN EN TORMENTA",
		"tag": "★ EXTRA MÓVIL // MAR Y RAYOS",
		"description": "Galeón de madera con velas de lona y cañones balanceándose sobre un océano 3D embravecido bajo lluvia torrencial y rayos eléctricos.",
		"scene_path": "res://scenes_3d/arena_barco_3d.tscn",
		"preview_path": "res://assets/environment/bg_ship_far.png",
		"accent_color": Color(0.28, 0.78, 1.0, 1.0),
		"layout_id": "ship",
	},
	{
		"id": "castillo",
		"category": "extra_moving",
		"name": "CASTILLO CONGELADO",
		"tag": "★ EXTRA MÓVIL // VENTISCA",
		"description": "Fortaleza gótica helada bajo la aurora boreal. Plataformas laterales que suben y bajan mientras dos candelabros centrales se cruzan en el aire.",
		"scene_path": "res://scenes_3d/arena_castillo_3d.tscn",
		"preview_path": "res://assets/environment/bg_castle_far.png",
		"accent_color": Color(0.46, 0.94, 1.0, 1.0),
		"layout_id": "castle",
	},
	{
		"id": "selva",
		"category": "extra_moving",
		"name": "SELVA ANCESTRAL",
		"tag": "★ EXTRA MÓVIL // BALSAS Y POLEAS",
		"description": "Barranco tropical dividido con cascadas. Una balsa ferry cruza el abismo mientras plataformas de madera trazan órbitas entre tótems mayas.",
		"scene_path": "res://scenes_3d/arena_selva_3d.tscn",
		"preview_path": "res://assets/environment/bg_jungle_far.png",
		"accent_color": Color(0.26, 0.96, 0.48, 1.0),
		"layout_id": "jungle",
	},
	{
		"id": "cuantico",
		"category": "extra_transform",
		"name": "DIMENSIÓN CUÁNTICA",
		"tag": "★ TRANSFORMABLE // 3 PLANOS",
		"description": "Reino prismático que reconfigura sus 7 plataformas entre 3 planos geométricos (Núcleo, Abismo y Escalera) al ritmo del portal cuántico.",
		"scene_path": "res://scenes_3d/arena_cuantico_3d.tscn",
		"preview_path": "res://assets/environment/bg_quantum_far.png",
		"accent_color": Color(0.86, 0.34, 1.0, 1.0),
		"layout_id": "quantum",
	},
	{
		"id": "templo",
		"category": "extra_transform",
		"name": "TEMPLO EN RUINAS",
		"tag": "★ TRANSFORMABLE // COLAPSO",
		"description": "Santuario antiguo cuyos monolitos y pilares tiemblan, se derrumban soltando escombros y emergen formando nuevas ruinas y pirámides solares.",
		"scene_path": "res://scenes_3d/arena_templo_3d.tscn",
		"preview_path": "res://assets/environment/bg_temple_far.png",
		"accent_color": Color(1.0, 0.78, 0.24, 1.0),
		"layout_id": "temple",
	},
	{
		"id": "nave",
		"category": "extra_transform",
		"name": "NAVE ESPACIAL",
		"tag": "★ TRANSFORMABLE // HIPERESPACIO",
		"description": "Crucero estelar escoltado en hipervelocidad. Sus compuertas blindadas se abren exponiendo el reactor mientras las alas turboláser se despliegan.",
		"scene_path": "res://scenes_3d/arena_nave_3d.tscn",
		"preview_path": "res://assets/environment/bg_spaceship_far.png",
		"accent_color": Color(0.24, 0.88, 1.0, 1.0),
		"layout_id": "spaceship",
	},
	{
		"id": "tetris",
		"category": "extra_transform",
		"name": "ARENA TETRIS",
		"tag": "★ TRANSFORMABLE // BLOQUES EN VIVO",
		"description": "Tablero arcade neón en tiempo real: piezas Tetromino 3D caen, se desplazan formando nuevas plataformas y despejan líneas completas.",
		"scene_path": "res://scenes_3d/arena_tetris_3d.tscn",
		"preview_path": "res://assets/environment/bg_tetris_far.png",
		"accent_color": Color(1.0, 0.28, 0.76, 1.0),
		"layout_id": "tetris",
	},
	{
		"id": "navidad",
		"category": "extra",
		"name": "TALLER CIBER-NAVIDAD",
		"tag": "★ EXTRA // INVERNAL FESTIVO",
		"description": "Cubierta invernal con bloques y lápidas de hielo, árbol navideño en el extremo derecho, guirnaldas con luces multicolores, regalos y bastones bajo nevada.",
		"scene_path": "res://scenes_3d/arena_navidad_3d.tscn",
		"preview_path": "res://assets/environment/bg_navidad_far.png",
		"accent_color": Color(0.22, 0.96, 0.80, 1.0),
		"layout_id": "christmas",
	},
	{
		"id": "halloween",
		"category": "extra",
		"name": "CRIPTA NEÓN DE HALLOWEEN",
		"tag": "★ EXTRA // TORMENTA GÓTICA",
		"description": "Puente de roca agrietada con arco gótico, lápidas, calabazas y velas distribuidas entre plataformas asimétricas bajo lluvia intensa y relámpagos.",
		"scene_path": "res://scenes_3d/arena_halloween_3d.tscn",
		"preview_path": "res://assets/environment/bg_halloween_far.png",
		"accent_color": Color(1.0, 0.46, 0.12, 1.0),
		"layout_id": "halloween",
	},
]

const JOY_DEADZONE: float = 0.25
const TRIGGER_THRESHOLD: float = 0.42

const WEAPON_IDS: Array[String] = ["plasma_rifle", "hydraulic_hammer", "grenade"]
const WEAPONS: Dictionary = {
	"plasma_rifle": {
		"id": "plasma_rifle",
		"letter": "W",
		"name": "RIFLE PLASMA",
		"crate_prefix": "res://assets/weapons/crates/w/crate_w",
		"icon": "res://assets/weapons/icons/icon_plasma_rifle.png",
		"prop": "res://assets/weapons/props/plasma_rifle.png",
		"color": Color(0.22, 0.94, 1.0, 1.0),
		"max_ammo": 10,
		"burst_cost": 1,
		"charge_cost": 3,
		"burst_cd": 0.13,
		"charge_time": 0.5,
		"min_charge": 0.45,
		"duration": 5.0,
	},
	"hydraulic_hammer": {
		"id": "hydraulic_hammer",
		"letter": "H",
		"name": "MARTILLO",
		"crate_prefix": "res://assets/weapons/crates/h/crate_h",
		"icon": "res://assets/weapons/icons/icon_hydraulic_hammer.png",
		"prop": "res://assets/weapons/props/hydraulic_hammer.png",
		"color": Color(1.0, 0.64, 0.16, 1.0),
		"max_ammo": 5,
		"quick_cost": 1,
		"charge_cost": 2,
		"quick_cd": 0.22,
		"charge_time": 0.5,
		"duration": 5.0,
	},
	"grenade": {
		"id": "grenade",
		"letter": "G",
		"name": "GRANADA",
		"crate_prefix": "res://assets/weapons/crates/g/crate_g",
		"icon": "res://assets/weapons/icons/icon_grenade.png",
		"prop": "res://assets/weapons/props/grenade.png",
		"color": Color(1.0, 0.28, 0.24, 1.0),
		"max_ammo": 4,
		"plant_cost": 1,
		"plant_cd": 1.0,
		"duration": 5.0,
		"blast_radius": 1.0,
		"fuse_time": 2.4,
	},
}

# Colores estándar por jugador (4 colores distintos asignados aleatoriamente entre los slots)
const TEAM_COLOR_BLUE: Color = Color(0.18, 0.72, 1.0, 1.0)
const TEAM_COLOR_RED: Color = Color(1.0, 0.22, 0.30, 1.0)
const PLAYER_COLORS: Array[Color] = [
	Color(1.0, 0.20, 0.30, 1.0), # Rojo
	Color(0.16, 0.58, 1.0, 1.0), # Azul
	Color(1.0, 0.84, 0.14, 1.0), # Amarillo
	Color(0.18, 0.90, 0.44, 1.0), # Verde
	Color(0.76, 0.32, 1.0, 1.0), # Púrpura Neón
	Color(1.0, 0.52, 0.12, 1.0), # Naranja Eléctrico
]

const VIBRATION_STEP: float = 0.25
const AI_DIFFICULTY_ORDER: Array[String] = ["facil", "normal", "dificil", "invencible"]
const AI_DIFFICULTIES: Dictionary = {
	"facil": {
		"label": "FÁCIL", "vision_range": 18.0, "hearing_range": 10.0, "attack_range": 2.1,
		"attack_cd_min": 0.75, "attack_cd_max": 1.15, "defend_chance": 0.02,
		"defend_cd": 6.0, "heavy_chance": 0.0, "charge_min": 0.14, "charge_max": 0.24,
		"dash_cd": 3.0, "power_mult": 0.78, "kb_resist_mult": 1.15, "speed_mult": 0.95,
		"behavior": "cautious", "combo_chance": 0.15, "dash_dodge_chance": 0.0, "flee_hp": 0.0, "flee_range": 0.0, "chase_with_card": false,
		"reaction_time": 0.45, "parry_chance": 0.0, "punish_chance": 0.0, "block_time": 0.24,
	},
	"normal": {
		"label": "NORMAL", "vision_range": 24.0, "hearing_range": 16.0, "attack_range": 2.45,
		"attack_cd_min": 0.36, "attack_cd_max": 0.62, "defend_chance": 0.14,
		"defend_cd": 2.6, "heavy_chance": 0.35, "charge_min": 0.28, "charge_max": 0.44,
		"dash_cd": 1.5, "power_mult": 1.0, "kb_resist_mult": 1.0, "speed_mult": 1.0,
		"behavior": "balanced", "combo_chance": 0.55, "dash_dodge_chance": 0.12, "flee_hp": 0.0, "flee_range": 0.0, "chase_with_card": true,
		"reaction_time": 0.28, "parry_chance": 0.15, "punish_chance": 0.40, "block_time": 0.28,
	},
	"dificil": {
		"label": "DIFÍCIL", "vision_range": 40.0, "hearing_range": 28.0, "attack_range": 2.85,
		"attack_cd_min": 0.10, "attack_cd_max": 0.20, "defend_chance": 0.55,
		"defend_cd": 0.80, "heavy_chance": 0.95, "charge_min": 0.40, "charge_max": 0.55,
		"dash_cd": 0.60, "power_mult": 1.40, "kb_resist_mult": 0.65, "speed_mult": 1.25,
		"behavior": "aggressive", "combo_chance": 0.96, "dash_dodge_chance": 0.55, "flee_hp": 0.0, "flee_range": 0.0, "chase_with_card": true,
		"reaction_time": 0.16, "parry_chance": 0.35, "punish_chance": 0.75, "block_time": 0.34,
	},
	"invencible": {
		"label": "INVENCIBLE", "vision_range": 60.0, "hearing_range": 45.0, "attack_range": 3.0,
		"attack_cd_min": 0.03, "attack_cd_max": 0.08, "defend_chance": 0.92,
		"defend_cd": 0.30, "heavy_chance": 1.0, "charge_min": 0.42, "charge_max": 0.55,
		"dash_cd": 0.20, "power_mult": 1.80, "kb_resist_mult": 0.45, "speed_mult": 1.55,
		"behavior": "apex", "combo_chance": 1.0, "dash_dodge_chance": 0.90, "flee_hp": 0.0, "flee_range": 0.0, "chase_with_card": true,
		"reaction_time": 0.08, "parry_chance": 0.60, "punish_chance": 0.95, "block_time": 0.40,
	},
}
var ai_difficulty: String = "normal"

# Modo actual: "vs_ai" o "local"
var game_mode: String = "vs_ai"
var return_select_scene: String = "res://scenes_3d/menus/fighter_select.tscn"
var in_match: bool = false
var teams_locked_for_launch: bool = false
var vs_intro_active: bool = false
var vibration_intensity: float = 1.0
var show_fps_counter: bool = false
var weapons_enabled: bool = true
var slot_color_order: Array[int] = [0, 1, 2, 3, 4, 5]

# Formato de partida: 2 (1v1), 4 (2v2) o 6 (3v3)
var match_slot_count: int = 2
var slots: Array[Dictionary] = []

# Escenario elegido en Paso 1 (Stage Select SSBU): "random", "fundicion" o "ensamblaje"
var selected_stage_choice: String = "random"
var selected_arena_id: String = "fundicion"
var round_duration_sec: float = 180.0
var ai_enabled: bool = true

# --- Enrutado vivo de dispositivos (VS IA: último-gana / Local: primer-input-gana) ---
var _live_sources: Dictionary = {}   # claves: "keyboard", "pad:<id>"
var _pad_connect_order: Array[int] = []
var _last_prompt_family: String = "keyboard"
var _last_used_family: String = "keyboard"   # "keyboard" | family del mando que realmente envió input
var _last_used_pad_id: int = -1              # último mando que envió input (para VS IA)
var intro_played_this_session: bool = false
var menu_impact_entrance: bool = false
var pending_rebind_slot: int = -1 # Slot en espera de conectar/usar un mando libre (Teclado -> Mando)
var _manual_keyboard_slot: int = -1 # Slot que cambió explícitamente Mando -> Teclado
var _released_pads: Dictionary = {} # pad_id (int) -> timestamp_msec al liberarse Mando -> Teclado
var _disconnected_match_slots: Array[int] = [] # Slots humanos caídos a IA en partida por teclado ocupado


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	randomize_match_colors()
	_setup_universal_ui_gamepad_bindings()
	_init_default_slots()
	for pid in Input.get_connected_joypads():
		if not (pid in _pad_connect_order):
			_pad_connect_order.append(pid)
	_last_prompt_family = get_primary_controller_family()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	auto_assign_connected_devices(false)


func _input(event: InputEvent) -> void:
	_track_last_used_family(event)
	if event is InputEventKey and event.pressed and not event.is_echo():
		var k := event as InputEventKey
		if k.physical_keycode == KEY_F11 or ((k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER) and k.alt_pressed):
			toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
		elif k.physical_keycode == KEY_F3:
			toggle_fps_counter()
			get_viewport().set_input_as_handled()
			return
	_route_live_input(event)


func _reset_live_sources() -> void:
	_live_sources.clear()


func _route_live_input(event: InputEvent) -> void:
	if game_mode != "vs_ai" and game_mode != "local":
		return
	if game_mode == "local" and in_match:
		return  # en partida local no reasignamos equipos a mitad de juego

	var src := ""
	var pad_id := -1
	if event is InputEventKey:
		if not event.pressed or event.is_echo():
			return
		src = "keyboard"
	elif event is InputEventJoypadButton:
		if not event.pressed:
			return
		pad_id = event.device
		src = "pad:%d" % pad_id
	elif event is InputEventJoypadMotion:
		if event.axis != JOY_AXIS_LEFT_X and event.axis != JOY_AXIS_LEFT_Y:
			return
		if absf(event.axis_value) <= 0.55:
			return
		pad_id = event.device
		src = "pad:%d" % pad_id
	else:
		return
	if src == "":
		return

	# Local: si hay reasignación pendiente Teclado -> Mando o un mando liberado, manejarlo antes de reclamar huecos.
	var active_count: int = mini(match_slot_count, slots.size())
	if pad_id >= 0 and pending_rebind_slot != -1:
		if _find_active_slot_with_joypad(pad_id, active_count) == -1:
			if event is InputEventJoypadButton:
				_complete_pending_rebind_with_pad(pad_id)
			return
	if pad_id >= 0 and _released_pads.has(pad_id):
		if event is InputEventJoypadMotion:
			return
		if Time.get_ticks_msec() - int(_released_pads[pad_id]) < 650:
			return
		var jb := event as InputEventJoypadButton
		if jb == null or (jb.button_index != JOY_BUTTON_A and jb.button_index != JOY_BUTTON_START):
			return
		_released_pads.erase(pad_id)

	_live_sources[src] = true

	# VS IA: modo entrenamiento 1 jugador — cambia en caliente entre Teclado y Mando según lo conectado / usado.
	if game_mode == "vs_ai":
		if pad_id == -1:
			# teclado reclama el slot SIEMPRE, aunque haya mandos listados (incluye fantasma)
			if String(slots[0]["device_type"]) != "keyboard" or int(slots[0]["joypad_id"]) != -1:
				slots[0]["device_type"] = "keyboard"
				slots[0]["joypad_id"] = -1
				slots_changed.emit()
				devices_changed.emit("")
		else:
			if String(slots[0]["device_type"]) != "joypad" or int(slots[0]["joypad_id"]) != pad_id:
				slots[0]["device_type"] = "joypad"
				slots[0]["joypad_id"] = pad_id
				slots_changed.emit()
				devices_changed.emit("")
		return

	# Local: cada fuente humana toma el primer hueco libre la primera vez que se usa.
	_claim_slot_for_source(src, pad_id)


func _claim_slot_for_source(src: String, pad_id: int) -> void:
	var active_count: int = mini(match_slot_count, slots.size())
	var is_kb: bool = (src == "keyboard")
	var pads: Array[int] = _get_eligible_local_joypads()

	if is_kb:
		if _find_active_slot_of_type("keyboard", active_count) != -1:
			return
		# Con 2 o más mandos conectados en Local, el teclado no puede reclamar ningún hueco nuevo.
		if pads.size() >= 2:
			return
	else:
		if pending_rebind_slot != -1 and _complete_pending_rebind_with_pad(pad_id):
			return
		if _find_active_slot_with_joypad(pad_id, active_count) != -1:
			return
		_auto_expand_local_format_for_pads(pads.size())
		active_count = mini(match_slot_count, slots.size())

	var target: int = -1
	if not is_kb and pads.size() >= 2:
		var kb_idx: int = _find_active_slot_of_type("keyboard", active_count)
		if kb_idx != -1 and kb_idx != _manual_keyboard_slot:
			target = kb_idx
	if target == -1:
		target = _find_active_slot_of_type("empty", active_count)
	if target == -1:
		target = _find_active_slot_of_type("ai", active_count)
	if target == -1:
		# Evictar un mando "fantasma" (conectado pero que nunca envió input).
		for i in range(active_count):
			if String(slots[i]["device_type"]) == "joypad":
				var pid := int(slots[i]["joypad_id"])
				if not _live_sources.has("pad:%d" % pid):
					target = i
					break
	if target == -1:
		return

	var replacing_kb: bool = (String(slots[target]["device_type"]) == "keyboard")
	slots[target]["device_type"] = "keyboard" if is_kb else "joypad"
	slots[target]["joypad_id"] = -1 if is_kb else pad_id
	if not replacing_kb:
		slots[target]["picked"] = false
		slots[target]["team_override"] = ""
	elif not is_kb and _manual_keyboard_slot == target:
		_manual_keyboard_slot = -1
	if has_active_ai() and not in_match:
		sync_ai_bots_balanced()
	slots_changed.emit()


func is_fullscreen() -> bool:
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func set_fullscreen(enable: bool) -> String:
	if enable == is_fullscreen():
		return get_display_mode_label()
	return toggle_fullscreen()


func toggle_fullscreen() -> String:
	if is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var win_size := Vector2i(1280, 720)
		DisplayServer.window_set_size(win_size)
		var scr: int = DisplayServer.window_get_current_screen()
		var scr_pos: Vector2i = DisplayServer.screen_get_position(scr)
		var scr_size: Vector2i = DisplayServer.screen_get_size(scr)
		var centered: Vector2i = scr_pos + (scr_size - win_size) / 2
		DisplayServer.window_set_position(Vector2i(maxi(centered.x, scr_pos.x), maxi(centered.y, scr_pos.y + 24)))
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	display_mode_changed.emit(is_fullscreen())
	if is_instance_valid(EventManager):
		EventManager.emit_settings_changed("fullscreen", is_fullscreen())
	return get_display_mode_label()


func get_display_mode_label() -> String:
	return "PANTALLA: COMPLETA" if is_fullscreen() else "PANTALLA: VENTANA 720p"


func set_fps_counter(enabled: bool, emit_save_event: bool = true) -> String:
	show_fps_counter = enabled
	fps_counter_changed.emit(show_fps_counter)
	if emit_save_event and is_instance_valid(EventManager):
		EventManager.emit_settings_changed("show_fps_counter", show_fps_counter)
	return get_fps_counter_label()


func toggle_fps_counter() -> String:
	return set_fps_counter(not show_fps_counter, true)


func get_fps_counter_label() -> String:
	return "CONTADOR FPS: ACTIVADO" if show_fps_counter else "CONTADOR FPS: OCULTO"


func randomize_match_colors() -> void:
	var indices: Array[int] = []
	for i in range(PLAYER_COLORS.size()):
		indices.append(i)
	indices.shuffle()
	slot_color_order = indices
	colors_changed.emit()


func _setup_universal_ui_gamepad_bindings() -> void:
	# Garantiza que en CUALQUIER mando (Xbox, PS, Switch, genérico):
	# A (✕) = ui_accept/ui_select | B (○) = ui_cancel | D-Pad + Stick Izq = navegación UI
	_add_joy_btn_to_action("ui_accept", JOY_BUTTON_A)
	_add_joy_btn_to_action("ui_select", JOY_BUTTON_A)
	_add_joy_btn_to_action("ui_cancel", JOY_BUTTON_B)
	_add_joy_btn_to_action("ui_up", JOY_BUTTON_DPAD_UP)
	_add_joy_btn_to_action("ui_down", JOY_BUTTON_DPAD_DOWN)
	_add_joy_btn_to_action("ui_left", JOY_BUTTON_DPAD_LEFT)
	_add_joy_btn_to_action("ui_right", JOY_BUTTON_DPAD_RIGHT)
	_add_joy_axis_to_action("ui_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_axis_to_action("ui_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_joy_axis_to_action("ui_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis_to_action("ui_right", JOY_AXIS_LEFT_X, 1.0)
	for dir_act in ["ui_up", "ui_down", "ui_left", "ui_right"]:
		if InputMap.has_action(dir_act):
			InputMap.action_set_deadzone(dir_act, 0.5)


func ensure_focus_on_joypad(vp: Viewport, event: InputEvent, fallback: Control) -> bool:
	if vp == null or vp.gui_get_focus_owner() != null:
		return false
	if not is_instance_valid(fallback) or not fallback.is_visible_in_tree():
		return false
	var is_nav_joy := false
	if event is InputEventJoypadButton and event.pressed and not event.is_echo():
		is_nav_joy = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.55:
		if event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y:
			is_nav_joy = true
	if is_nav_joy:
		fallback.grab_focus()
		vp.set_input_as_handled()
		return true
	return false


func _add_joy_btn_to_action(action_name: String, btn_idx: JoyButton) -> void:
	if not InputMap.has_action(action_name):
		return
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventJoypadButton and ev.button_index == btn_idx and ev.device == -1:
			return
	var jb := InputEventJoypadButton.new()
	jb.device = -1 # Aplica a TODOS los mandos conectados
	jb.button_index = btn_idx
	InputMap.action_add_event(action_name, jb)


func _add_joy_axis_to_action(action_name: String, axis: JoyAxis, axis_val: float) -> void:
	if not InputMap.has_action(action_name):
		return
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventJoypadMotion and ev.axis == axis and signf(ev.axis_value) == signf(axis_val) and ev.device == -1:
			return
	var jm := InputEventJoypadMotion.new()
	jm.device = -1
	jm.axis = axis
	jm.axis_value = axis_val
	InputMap.action_add_event(action_name, jm)


func _init_default_slots() -> void:
	slots = [
		{"slot": 0, "tag": "P1", "character_id": "fugitivo_01",  "device_type": "keyboard", "joypad_id": -1, "picked": false, "team_override": ""},
		{"slot": 1, "tag": "P2", "character_id": "centinela_03", "device_type": "empty",    "joypad_id": -1, "picked": false, "team_override": ""},
		{"slot": 2, "tag": "P3", "character_id": "fugitivo_02",  "device_type": "empty",    "joypad_id": -1, "picked": false, "team_override": ""},
		{"slot": 3, "tag": "P4", "character_id": "centinela_01", "device_type": "empty",    "joypad_id": -1, "picked": false, "team_override": ""},
		{"slot": 4, "tag": "P5", "character_id": "fugitivo_03",  "device_type": "empty",    "joypad_id": -1, "picked": false, "team_override": ""},
		{"slot": 5, "tag": "P6", "character_id": "centinela_02", "device_type": "empty",    "joypad_id": -1, "picked": false, "team_override": ""},
	]


func is_human_device(dt: String) -> bool:
	return dt == "keyboard" or dt == "joypad" or dt == "any"


func count_active_humans() -> int:
	var n: int = 0
	for s in get_active_slots():
		if is_human_device(String(s["device_type"])):
			n += 1
	return n


func has_vs_ai_p2_human() -> bool:
	return false


func has_active_ai() -> bool:
	for s in get_active_slots():
		if String(s["device_type"]) == "ai":
			return true
	return false


func clear_local_ai_slots() -> void:
	if game_mode != "local":
		return
	var changed: bool = false
	for s in slots:
		if String(s["device_type"]) == "ai":
			s["device_type"] = "empty"
			s["joypad_id"] = -1
			s["picked"] = false
			changed = true
	if changed:
		slots_changed.emit()


func can_join_vs_ai_p2() -> bool:
	return false


func join_vs_ai_p2(_source_type: String, _pad_id: int = -1) -> Dictionary:
	return {"ok": false, "message": "El modo VS IA es exclusivamente para 1 jugador (usa Multijugador Local para varios jugadores)."}


func leave_vs_ai_p2() -> void:
	sync_vs_ai_devices(true)
	slots_changed.emit()


func _pick_preferred_vs_ai_pad() -> int:
	if _last_used_pad_id >= 0 and (_last_used_pad_id in Input.get_connected_joypads()):
		return _last_used_pad_id
	return -1


func sync_vs_ai_devices(preserve_existing_picks: bool = true) -> void:
	if game_mode != "vs_ai":
		return
	var pref_pad: int = _pick_preferred_vs_ai_pad()
	if pref_pad >= 0:
		slots[0]["device_type"] = "joypad"
		slots[0]["joypad_id"] = pref_pad
	else:
		slots[0]["device_type"] = "keyboard"
		slots[0]["joypad_id"] = -1
	if not preserve_existing_picks:
		slots[0]["picked"] = false
	for i in range(1, slots.size()):
		slots[i]["device_type"] = "ai"
		slots[i]["joypad_id"] = -1
		slots[i]["picked"] = true

	if not in_match:
		sync_vs_ai_bots(not preserve_existing_picks)


func enter_vs_ai_mode() -> void:
	game_mode = "vs_ai"
	in_match = false
	teams_locked_for_launch = false
	return_select_scene = "res://scenes_3d/menus/fighter_select.tscn"
	ai_enabled = true
	pending_rebind_slot = -1
	_manual_keyboard_slot = -1
	_released_pads.clear()
	_disconnected_match_slots.clear()
	sync_vs_ai_devices(false)
	_reset_live_sources()
	slots_changed.emit()


func enter_local_mode() -> void:
	game_mode = "local"
	in_match = false
	teams_locked_for_launch = false
	return_select_scene = "res://scenes_3d/menus/fighter_select.tscn"
	pending_rebind_slot = -1
	_manual_keyboard_slot = -1
	_released_pads.clear()
	_disconnected_match_slots.clear()
	# En Multijugador Local:
	# - Con 0 o 1 mando conectado: Teclado + Mando 1.
	# - Con 2 o más mandos (hasta 6): el teclado se desactiva y su slot pasa al 2.º mando;
	#   los mandos 3..6 entran como nuevos jugadores expandiendo el formato si hace falta.
	for i in range(slots.size()):
		slots[i]["device_type"] = "empty"
		slots[i]["joypad_id"] = -1
		slots[i]["picked"] = false
		slots[i]["team_override"] = ""
	_auto_expand_local_format_for_pads(Input.get_connected_joypads().size())
	_reset_live_sources()
	auto_assign_connected_devices(false)


func reset_human_picks() -> void:
	teams_locked_for_launch = false
	for s in slots:
		var dt: String = String(s["device_type"])
		if dt == "keyboard" or dt == "joypad" or dt == "any" or dt == "empty":
			s["picked"] = false
			s["team_override"] = ""
	if game_mode == "vs_ai":
		sync_vs_ai_bots(true)
	_reset_live_sources()
	slots_changed.emit()


func set_match_format(count: int) -> void:
	teams_locked_for_launch = false
	var prev_count: int = match_slot_count
	match_slot_count = 6 if count >= 6 else (4 if count >= 4 else 2)
	if pending_rebind_slot >= match_slot_count:
		pending_rebind_slot = -1
	if _manual_keyboard_slot >= match_slot_count:
		_manual_keyboard_slot = -1
	if game_mode == "local":
		for s in slots:
			if String(s["device_type"]) == "ai":
				s["device_type"] = "empty"
				s["joypad_id"] = -1
				s["picked"] = false
		auto_assign_connected_devices(false)
	else:
		sync_vs_ai_devices(true)
		if match_slot_count != prev_count and not in_match:
			sync_vs_ai_bots(true)
		slots_changed.emit()


func sync_vs_ai_bots(force_reroll: bool = false) -> void:
	if game_mode != "vs_ai":
		return
	sync_ai_bots_balanced(force_reroll)


func get_slot_effective_team(slot_data: Dictionary) -> String:
	var ov: String = String(slot_data.get("team_override", ""))
	if ov == "fugitives" or ov == "security":
		return ov
	var cid: String = String(slot_data.get("character_id", ""))
	var c: Dictionary = get_character(cid)
	var fac: String = String(c.get("faction", "fugitives"))
	return "security" if fac == "security" else "fugitives"


func randomize_match_teams() -> void:
	randomize()
	for s in slots:
		s["team_override"] = ""
	var active_indices: Array[int] = []
	var count: int = mini(match_slot_count, slots.size())
	for i in range(count):
		if String(slots[i]["device_type"]) != "empty":
			active_indices.append(i)
	active_indices.shuffle()
	var half: int = active_indices.size() / 2
	for k in range(active_indices.size()):
		var s_idx: int = active_indices[k]
		slots[s_idx]["team_override"] = "fugitives" if k < half else "security"


func ensure_balanced_match_teams() -> void:
	var count: int = mini(match_slot_count, slots.size())
	var active_count: int = 0
	var fug_c: int = 0
	var sec_c: int = 0
	var invalid_found: bool = false
	for i in range(count):
		var s: Dictionary = slots[i]
		if String(s["device_type"]) == "empty":
			continue
		active_count += 1
		var ov: String = String(s.get("team_override", ""))
		if ov == "fugitives":
			fug_c += 1
		elif ov == "security":
			sec_c += 1
		else:
			invalid_found = true
	var half: int = active_count / 2
	if invalid_found or fug_c != half or sec_c != (active_count - half):
		randomize_match_teams()


func assign_team_for_special_slot(slot_idx: int) -> String:
	var active: Array[Dictionary] = get_active_slots()
	var half: int = maxi(1, active.size() / 2)
	var fug_c: int = 0
	var sec_c: int = 0
	for i in range(active.size()):
		if i == slot_idx:
			continue
		var s: Dictionary = active[i]
		if not is_human_device(String(s["device_type"])) or not bool(s.get("picked", false)):
			continue
		if get_slot_effective_team(s) == "fugitives":
			fug_c += 1
		else:
			sec_c += 1
	var assigned: String = "fugitives" if (fug_c < half and (fug_c <= sec_c or sec_c >= half)) else "security"
	if slot_idx >= 0 and slot_idx < slots.size():
		slots[slot_idx]["team_override"] = assigned
	return assigned


func toggle_special_slot_team(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= slots.size():
		return false
	var slot_d: Dictionary = slots[slot_idx]
	if not bool(slot_d.get("picked", false)):
		return false
	var c: Dictionary = get_character(String(slot_d.get("character_id", "")))
	if String(c.get("faction", "")) != "special":
		return false
	var active: Array[Dictionary] = get_active_slots()
	var half: int = maxi(1, active.size() / 2)
	var cur_team: String = get_slot_effective_team(slot_d)
	var target_team: String = "security" if cur_team == "fugitives" else "fugitives"
	var target_humans: int = 0
	for i in range(active.size()):
		if i == slot_idx:
			continue
		var s: Dictionary = active[i]
		if is_human_device(String(s["device_type"])) and bool(s.get("picked", false)):
			if get_slot_effective_team(s) == target_team:
				target_humans += 1
	if target_humans >= half:
		return false
	slots[slot_idx]["team_override"] = target_team
	if has_active_ai():
		sync_ai_bots_balanced()
	slots_changed.emit()
	return true


func sync_ai_bots_balanced(force_reroll: bool = false) -> void:
	if in_match or teams_locked_for_launch:
		return
	var active: Array[Dictionary] = get_active_slots()
	var used_ids: Array[String] = []
	var kept_ai: Dictionary = {}

	for s in active:
		var dt: String = String(s["device_type"])
		if is_human_device(dt) and bool(s.get("picked", false)):
			var hid: String = String(s["character_id"])
			if hid != "":
				used_ids.append(hid)

	if not force_reroll:
		for i in range(active.size()):
			var s: Dictionary = active[i]
			if String(s["device_type"]) != "ai" or not bool(s.get("picked", false)):
				continue
			var cid: String = String(s.get("character_id", ""))
			if cid == "" or (cid in used_ids):
				continue
			kept_ai[i] = true
			s["joypad_id"] = -1
			s["team_override"] = ""
			used_ids.append(cid)

	for i in range(active.size()):
		var s: Dictionary = active[i]
		if String(s["device_type"]) != "ai" or kept_ai.has(i):
			continue
		s["joypad_id"] = -1
		s["picked"] = true
		var pick: String = _pick_any_unused_character(used_ids)
		s["character_id"] = pick
		s["team_override"] = ""
		used_ids.append(pick)


func get_active_slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in range(mini(match_slot_count, slots.size())):
		result.append(slots[i])
	return result


func can_slot_pick_character(slot_idx: int, char_id: String, _forced_team: String = "") -> Dictionary:
	var active: Array[Dictionary] = get_active_slots()
	var target_char: Dictionary = get_character(char_id)

	for i in range(active.size()):
		if i == slot_idx:
			continue
		var s: Dictionary = active[i]
		var dt: String = String(s["device_type"])
		if not is_human_device(dt) or not bool(s.get("picked", false)):
			continue
		var other_id: String = String(s["character_id"])
		if other_id == char_id:
			return {
				"ok": false,
				"reason": "duplicate",
				"message": "¡%s ya fue elegido por %s!" % [String(target_char["name"]), String(s["tag"])],
			}

	return {"ok": true, "reason": "", "message": ""}


func get_team_validation() -> Dictionary:
	var active: Array[Dictionary] = get_active_slots()
	var total: int = active.size()
	var half: int = total / 2
	var humans: int = 0
	var humans_picked: int = 0
	var ais: int = 0
	var empty: int = 0
	var fugitives: int = 0
	var security: int = 0
	var seen_chars: Dictionary = {}
	var has_duplicates: bool = false

	for s in active:
		var dt: String = String(s["device_type"])
		if dt == "empty":
			empty += 1
			continue
		var is_picked: bool = bool(s.get("picked", false))
		if dt == "ai":
			ais += 1
		else:
			humans += 1
			if is_picked:
				humans_picked += 1
		if not is_picked:
			continue
		var cid: String = String(s["character_id"])
		if seen_chars.has(cid):
			has_duplicates = true
		seen_chars[cid] = true
		if get_slot_effective_team(s) == "fugitives":
			fugitives += 1
		else:
			security += 1

	var all_humans_ready: bool = (humans > 0 and humans_picked == humans)
	var enough_players: bool = (empty == 0 and (humans + ais) == total)
	var has_both_teams: bool = (fugitives == half and security == half)
	var can_start: bool = enough_players and all_humans_ready and not has_duplicates
	var err: String = ""

	var can_fill_ai: bool = (game_mode == "local" and humans >= 2 and empty > 0)
	if not enough_players:
		if game_mode == "local" and humans < 2:
			err = "Mínimo 2 jugadores reales en Local (%d/2). Conecta un mando." % humans
		elif can_fill_ai:
			err = "Faltan %d espacio(s) (%d/%d). Conecta mandos o completa con IA." % [empty, humans + ais, total]
		else:
			err = "Faltan %d jugador(es) (%d/%d)." % [empty, humans + ais, total]
	elif not all_humans_ready:
		err = "Esperando selección de %d jugador(es)..." % (humans - humans_picked)
	elif has_duplicates:
		err = "Hay personajes repetidos. Cada jugador debe elegir una unidad distinta."

	return {
		"total_slots": total,
		"per_team": half,
		"max_per_faction": half,
		"humans": humans,
		"humans_picked": humans_picked,
		"all_humans_ready": all_humans_ready,
		"ais": ais,
		"empty": empty,
		"can_fill_ai": can_fill_ai,
		"fugitives": fugitives,
		"security": security,
		"has_duplicates": has_duplicates,
		"enough_players": enough_players,
		"has_both_teams": has_both_teams,
		"can_start": can_start,
		"error_message": err,
	}


func prepare_match_launch(force_fix_on_timeout: bool = false) -> bool:
	teams_locked_for_launch = false
	pending_rebind_slot = -1
	_disconnected_match_slots.clear()
	if game_mode == "vs_ai":
		var vs_active: Array[Dictionary] = get_active_slots()
		var used_h: Array[String] = []
		for s in vs_active:
			if is_human_device(String(s["device_type"])) and bool(s.get("picked", false)):
				used_h.append(String(s["character_id"]))
		for s in vs_active:
			if not is_human_device(String(s["device_type"])):
				continue
			if not bool(s.get("picked", false)):
				if not force_fix_on_timeout:
					return false
				var cur_cid: String = String(s["character_id"])
				if cur_cid == "" or (cur_cid in used_h):
					cur_cid = _pick_any_unused_character(used_h)
					s["character_id"] = cur_cid
				s["team_override"] = ""
				s["picked"] = true
				used_h.append(cur_cid)
		sync_vs_ai_bots()
		if not bool(get_team_validation()["can_start"]):
			return false
		randomize_match_teams()
		teams_locked_for_launch = true
		slots_changed.emit()
		return true

	# En Multijugador Local: NUNCA se rellenan espacios faltantes con IA
	var val: Dictionary = get_team_validation()
	if not bool(val["enough_players"]):
		return false

	# Si venció el reloj y ya están todos los huecos ocupados pero algún humano no colocó ficha, asignarle una válida
	if force_fix_on_timeout and not bool(val["can_start"]):
		var active: Array[Dictionary] = get_active_slots()
		var used: Array[String] = []
		for s in active:
			if is_human_device(String(s["device_type"])) and bool(s.get("picked", false)):
				var cid: String = String(s["character_id"])
				if cid != "" and not (cid in used):
					used.append(cid)
		for s in active:
			if is_human_device(String(s["device_type"])) and not bool(s.get("picked", false)):
				var pick: String = _pick_any_unused_character(used)
				s["character_id"] = pick
				s["team_override"] = ""
				s["picked"] = true
				used.append(pick)
		if has_active_ai():
			sync_ai_bots_balanced()
	elif has_active_ai():
		sync_ai_bots_balanced()

	if not bool(get_team_validation()["can_start"]):
		return false
	randomize_match_teams()
	teams_locked_for_launch = true
	slots_changed.emit()
	return true


func _force_resolve_balance_and_uniques() -> void:
	var active: Array[Dictionary] = get_active_slots()
	var half: int = active.size() / 2
	var fug_count: int = 0
	var sec_count: int = 0
	var used_ids: Array[String] = []

	for s in active:
		if String(s["device_type"]) == "empty":
			continue
		var cid: String = String(s["character_id"])
		var fac: String = get_slot_effective_team(s)
		var dup: bool = (cid in used_ids)
		var overflow: bool = (fac == "fugitives" and fug_count >= half) or (fac == "security" and sec_count >= half)
		if dup or overflow or not bool(s.get("picked", false)):
			var target_fac: String = "fugitives" if fug_count < half else "security"
			cid = _pick_character_for_faction(target_fac, used_ids)
			_assign_slot_character_for_team(s, cid, target_fac)
			s["picked"] = true
			fac = target_fac
		used_ids.append(cid)
		if fac == "fugitives":
			fug_count += 1
		else:
			sec_count += 1
	slots_changed.emit()


func can_fill_local_ai() -> bool:
	return game_mode == "local" and count_active_humans() >= 2 and int(get_team_validation()["empty"]) > 0


func fill_empty_slots_with_ai() -> int:
	if game_mode == "local" and count_active_humans() < 2:
		return 0
	var active: Array[Dictionary] = get_active_slots()
	var filled: int = 0
	for s in active:
		if String(s["device_type"]) != "empty":
			continue
		s["device_type"] = "ai"
		s["joypad_id"] = -1
		s["character_id"] = ""
		s["team_override"] = ""
		s["picked"] = false
		filled += 1

	if filled > 0:
		sync_ai_bots_balanced()
		slots_changed.emit()
	return filled


func auto_balance_ai_slots(emit_signal: bool = true) -> void:
	var active: Array[Dictionary] = get_active_slots()
	var half: int = active.size() / 2
	var fug_count: int = 0
	var sec_count: int = 0
	var used_ids: Array[String] = []

	# Primero contabilizar todos los jugadores humanos (nunca cambiamos su bando)
	for s in active:
		var dt: String = String(s["device_type"])
		if dt == "keyboard" or dt == "joypad" or dt == "any":
			var cid: String = String(s["character_id"])
			used_ids.append(cid)
			if get_slot_effective_team(s) == "fugitives":
				fug_count += 1
			else:
				sec_count += 1

	# En modo VS IA, respetar al rival elegido en slot 1 si pertenece al bando opuesto a P1
	var keep_slot1: bool = false
	if game_mode == "vs_ai" and active.size() >= 2 and String(active[1]["device_type"]) == "ai":
		var p1_fac: String = get_slot_effective_team(active[0])
		var r1_id: String = String(active[1]["character_id"])
		var r1_fac: String = get_slot_effective_team(active[1])
		if r1_fac != p1_fac:
			keep_slot1 = true
			used_ids.append(r1_id)
			if r1_fac == "fugitives":
				fug_count += 1
			else:
				sec_count += 1

	# Asignar los bots IA restantes para igualar Fugitivos == Seguridad == half
	for i in range(active.size()):
		var s: Dictionary = active[i]
		if String(s["device_type"]) != "ai":
			continue
		if i == 1 and keep_slot1:
			continue
		var target_faction: String = "fugitives" if fug_count < half else "security"
		if fug_count >= half:
			target_faction = "security"
		elif sec_count >= half:
			target_faction = "fugitives"
		elif sec_count < fug_count:
			target_faction = "security"
		var pick_id: String = _pick_character_for_faction(target_faction, used_ids)
		_assign_slot_character_for_team(s, pick_id, target_faction)
		used_ids.append(pick_id)
		if target_faction == "fugitives":
			fug_count += 1
		else:
			sec_count += 1

	if emit_signal:
		slots_changed.emit()


func _assign_slot_character_for_team(slot_d: Dictionary, char_id: String, target_team: String) -> void:
	slot_d["character_id"] = char_id
	var fac: String = String(get_character(char_id).get("faction", ""))
	slot_d["team_override"] = target_team if fac == "special" else ""


func _pick_any_unused_character(used_ids: Array[String]) -> String:
	var available: Array[String] = []
	for c in CHARACTERS:
		var cid: String = String(c["id"])
		if not (cid in used_ids):
			available.append(cid)
	if not available.is_empty():
		return available[randi() % available.size()]
	if not CHARACTERS.is_empty():
		return String(CHARACTERS[randi() % CHARACTERS.size()]["id"])
	return ""


func _pick_character_for_faction(faction: String, used_ids: Array[String]) -> String:
	var available: Array[String] = []
	var all_eligible: Array[String] = []
	for c in CHARACTERS:
		var fac: String = String(c["faction"])
		if fac == faction or fac == "special":
			var cid: String = String(c["id"])
			all_eligible.append(cid)
			if not (cid in used_ids):
				available.append(cid)
	if not available.is_empty():
		return available[randi() % available.size()]
	if not all_eligible.is_empty():
		return all_eligible[randi() % all_eligible.size()]
	return String(CHARACTERS[0]["id"])


func is_slot_waiting_rebind(slot_idx: int) -> bool:
	var active_count: int = mini(match_slot_count, slots.size())
	if pending_rebind_slot != slot_idx or slot_idx < 0 or slot_idx >= active_count:
		return false
	return String(slots[slot_idx]["device_type"]) == "keyboard"


func cancel_pending_rebind() -> void:
	if pending_rebind_slot != -1:
		pending_rebind_slot = -1
		slots_changed.emit()


func is_keyboard_available_for_slot(slot_idx: int) -> bool:
	var active_count: int = mini(match_slot_count, slots.size())
	for i in range(active_count):
		if i == slot_idx:
			continue
		var dt := String(slots[i]["device_type"])
		if dt == "keyboard" or dt == "any":
			return false
	return true


func _complete_pending_rebind_with_pad(pad_id: int) -> bool:
	var active_count: int = mini(match_slot_count, slots.size())
	if pending_rebind_slot < 0 or pending_rebind_slot >= active_count:
		pending_rebind_slot = -1
		return false
	if String(slots[pending_rebind_slot]["device_type"]) != "keyboard":
		pending_rebind_slot = -1
		return false
	if _find_active_slot_with_joypad(pad_id, active_count) != -1:
		return false
	var target: int = pending_rebind_slot
	slots[target]["device_type"] = "joypad"
	slots[target]["joypad_id"] = pad_id
	_released_pads.erase(pad_id)
	_live_sources["pad:%d" % pad_id] = true
	if _manual_keyboard_slot == target:
		_manual_keyboard_slot = -1
	pending_rebind_slot = -1
	slots_changed.emit()
	devices_changed.emit("")
	return true


func request_slot_device_switch(slot_idx: int) -> Dictionary:
	var active_count: int = mini(match_slot_count, slots.size())
	if game_mode != "local" or slot_idx < 0 or slot_idx >= active_count:
		return {"ok": false, "status": "invalid", "message": "Solo disponible en Multijugador Local."}

	var cur_type: String = String(slots[slot_idx]["device_type"])
	var tag: String = String(slots[slot_idx]["tag"])

	if cur_type == "keyboard":
		if pending_rebind_slot == slot_idx:
			pending_rebind_slot = -1
			slots_changed.emit()
			return {"ok": true, "status": "cancelled", "message": "%s canceló el cambio a mando." % tag}
		var spare_pad: int = _find_unassigned_connected_joypad(active_count)
		if spare_pad != -1:
			slots[slot_idx]["device_type"] = "joypad"
			slots[slot_idx]["joypad_id"] = spare_pad
			_released_pads.erase(spare_pad)
			_live_sources["pad:%d" % spare_pad] = true
			if _manual_keyboard_slot == slot_idx:
				_manual_keyboard_slot = -1
			pending_rebind_slot = -1
			slots_changed.emit()
			devices_changed.emit("")
			return {"ok": true, "status": "switched_to_joypad", "message": "%s cambió a MANDO %d." % [tag, spare_pad + 1]}
		pending_rebind_slot = slot_idx
		slots_changed.emit()
		return {"ok": true, "status": "waiting", "message": "%s esperando conexión de un mando disponible..." % tag}

	if cur_type == "joypad":
		if not is_keyboard_available_for_slot(slot_idx):
			var kb_idx: int = _find_active_slot_of_type("keyboard", active_count)
			var kb_tag: String = String(slots[kb_idx]["tag"]) if kb_idx != -1 else "otro jugador"
			return {"ok": false, "status": "blocked", "message": "El teclado ya está en uso por %s." % kb_tag}
		var old_pad: int = int(slots[slot_idx]["joypad_id"])
		slots[slot_idx]["device_type"] = "keyboard"
		slots[slot_idx]["joypad_id"] = -1
		_manual_keyboard_slot = slot_idx
		if pending_rebind_slot == slot_idx:
			pending_rebind_slot = -1
		if old_pad >= 0:
			_live_sources.erase("pad:%d" % old_pad)
			_released_pads[old_pad] = Time.get_ticks_msec()
		slots_changed.emit()
		devices_changed.emit("")
		return {"ok": true, "status": "switched_to_keyboard", "message": "%s cambió a TECLADO (Mando %d liberado)." % [tag, old_pad + 1]}

	return {"ok": false, "status": "invalid", "message": "Este espacio no tiene un jugador humano asignado."}


func auto_assign_connected_devices(emit_banner: bool = true) -> void:
	var pads: Array[int] = _get_ordered_connected_joypads()
	var eligible_pads: Array[int] = _get_eligible_local_joypads()
	var active_count: int = mini(match_slot_count, slots.size())

	# 1. Liberar mandos desconectados en todos los slots
	for i in range(slots.size()):
		if String(slots[i]["device_type"]) == "joypad" and not (int(slots[i]["joypad_id"]) in pads):
			if game_mode == "local":
				if in_match:
					if i < active_count and _find_active_slot_of_type("keyboard", active_count) == -1:
						slots[i]["device_type"] = "keyboard"
						slots[i]["joypad_id"] = -1
					else:
						slots[i]["device_type"] = "ai"
						slots[i]["joypad_id"] = -1
						if not (i in _disconnected_match_slots):
							_disconnected_match_slots.append(i)
				else:
					slots[i]["device_type"] = "empty"
					slots[i]["joypad_id"] = -1
					slots[i]["picked"] = false
					slots[i]["team_override"] = ""
			else:
				slots[i]["device_type"] = "ai"
				slots[i]["joypad_id"] = -1

	if game_mode == "vs_ai":
		sync_vs_ai_devices(true)
	else:
		_auto_expand_local_format_for_pads(eligible_pads.size())
		active_count = mini(match_slot_count, slots.size())

		# Limpiar dispositivos humanos que quedaron en slots fuera del formato actual
		for i in range(active_count, slots.size()):
			if String(slots[i]["device_type"]) != "empty":
				slots[i]["device_type"] = "empty"
				slots[i]["joypad_id"] = -1
				slots[i]["picked"] = false
				slots[i]["team_override"] = ""
		if pending_rebind_slot >= active_count or (pending_rebind_slot >= 0 and String(slots[pending_rebind_slot]["device_type"]) != "keyboard"):
			pending_rebind_slot = -1

		# Con 0 o 1 mando elegible conectado: asegurar 1 slot con teclado si no hay ninguno.
		if eligible_pads.size() < 2:
			if _find_active_slot_of_type("keyboard", active_count) == -1:
				var kb_idx: int = _find_active_slot_of_type("empty", active_count)
				if kb_idx == -1:
					kb_idx = _find_active_slot_of_type("ai", active_count)
				if kb_idx != -1:
					slots[kb_idx]["device_type"] = "keyboard"
					slots[kb_idx]["joypad_id"] = -1

		# Con >= 2 mandos elegibles: el nuevo mando hereda el slot del teclado (salvo cambio manual a teclado); 3..6 añaden jugadores.
		for pad_id in eligible_pads:
			if _find_active_slot_with_joypad(pad_id, active_count) != -1:
				continue
			var target_idx: int = -1
			if pending_rebind_slot != -1 and _complete_pending_rebind_with_pad(pad_id):
				continue
			if eligible_pads.size() >= 2:
				var auto_kb: int = _find_active_slot_of_type("keyboard", active_count)
				if auto_kb != -1 and auto_kb != _manual_keyboard_slot:
					target_idx = auto_kb
			if target_idx == -1:
				target_idx = _find_active_slot_of_type("empty", active_count)
			if target_idx == -1:
				target_idx = _find_active_slot_of_type("ai", active_count)
			if target_idx != -1:
				var replacing_kb: bool = (String(slots[target_idx]["device_type"]) == "keyboard")
				slots[target_idx]["device_type"] = "joypad"
				slots[target_idx]["joypad_id"] = pad_id
				if not replacing_kb and not in_match:
					slots[target_idx]["picked"] = false
					slots[target_idx]["team_override"] = ""

		if has_active_ai() and not in_match:
			sync_ai_bots_balanced()

	slots_changed.emit()
	if emit_banner:
		devices_changed.emit("")


func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	if connected:
		if not (device_id in _pad_connect_order):
			_pad_connect_order.append(device_id)
		_released_pads.erase(device_id)
	else:
		_pad_connect_order.erase(device_id)
		_released_pads.erase(device_id)
		if _last_used_pad_id == device_id:
			_last_used_pad_id = -1
		if _last_used_family != "keyboard" and Input.get_connected_joypads().is_empty():
			_last_used_family = "keyboard"
	_refresh_prompt_family()

	if connected:
		if game_mode == "vs_ai":
			sync_vs_ai_devices(true)
			slots_changed.emit()
			devices_changed.emit("")
			return

		# Modo Local en caliente:
		# Prioridad 0: si un jugador estaba esperando mando (Teclado -> Mando), asignarlo sin crear otro jugador.
		if pending_rebind_slot != -1 and _complete_pending_rebind_with_pad(device_id):
			return

		# Prioridad 1 (in-game): recuperar el espacio de un jugador cuyo mando se desconectó durante la partida.
		var active_count: int = mini(match_slot_count, slots.size())
		if in_match and not _disconnected_match_slots.is_empty():
			for k in range(_disconnected_match_slots.size()):
				var d_idx: int = int(_disconnected_match_slots[k])
				if d_idx >= 0 and d_idx < active_count and String(slots[d_idx]["device_type"]) == "ai":
					_disconnected_match_slots.remove_at(k)
					slots[d_idx]["device_type"] = "joypad"
					slots[d_idx]["joypad_id"] = device_id
					slots_changed.emit()
					devices_changed.emit("")
					return

		var eligible_pads: Array[int] = _get_eligible_local_joypads()
		_auto_expand_local_format_for_pads(eligible_pads.size())
		active_count = mini(match_slot_count, slots.size())

		if _find_active_slot_with_joypad(device_id, active_count) != -1:
			slots_changed.emit()
			devices_changed.emit("")
			return

		var target_idx: int = -1
		if eligible_pads.size() >= 2:
			var auto_kb: int = _find_active_slot_of_type("keyboard", active_count)
			if auto_kb != -1 and auto_kb != _manual_keyboard_slot:
				target_idx = auto_kb
		if target_idx == -1:
			target_idx = _find_active_slot_of_type("empty", active_count)
		if target_idx == -1:
			target_idx = _find_active_slot_of_type("ai", active_count)

		if target_idx != -1:
			var replacing_kb: bool = (String(slots[target_idx]["device_type"]) == "keyboard")
			slots[target_idx]["device_type"] = "joypad"
			slots[target_idx]["joypad_id"] = device_id
			if not replacing_kb and not in_match:
				slots[target_idx]["picked"] = false
				slots[target_idx]["team_override"] = ""
			if has_active_ai() and not in_match:
				sync_ai_bots_balanced()
		slots_changed.emit()
		devices_changed.emit("")
	else:
		_live_sources.erase("pad:%d" % device_id)
		Input.stop_joy_vibration(device_id)
		if game_mode == "vs_ai":
			sync_vs_ai_devices(true)
			slots_changed.emit()
			devices_changed.emit("")
			return

		var active_count: int = mini(match_slot_count, slots.size())
		var old_idx := _find_slot_with_joypad(device_id)
		if old_idx != -1:
			if in_match:
				# EN PARTIDA: conserva su espacio y su personaje.
				if old_idx < active_count and _find_active_slot_of_type("keyboard", active_count) == -1:
					slots[old_idx]["device_type"] = "keyboard"
					slots[old_idx]["joypad_id"] = -1
					slots_changed.emit()
					devices_changed.emit("")
					return

				var spare_pad: int = _find_unassigned_connected_joypad(active_count, device_id)
				if spare_pad != -1 and not _released_pads.has(spare_pad):
					slots[old_idx]["device_type"] = "joypad"
					slots[old_idx]["joypad_id"] = spare_pad
					slots_changed.emit()
					devices_changed.emit("")
					return

				slots[old_idx]["device_type"] = "ai"
				slots[old_idx]["joypad_id"] = -1
				if not (old_idx in _disconnected_match_slots):
					_disconnected_match_slots.append(old_idx)
				slots_changed.emit()
				devices_changed.emit("")
				return

			# EN SELECCIÓN DE PERSONAJES: al desconectar el mando, ese espacio de jugador se libera.
			slots[old_idx]["device_type"] = "empty"
			slots[old_idx]["joypad_id"] = -1
			slots[old_idx]["picked"] = false
			slots[old_idx]["team_override"] = ""
			if pending_rebind_slot == old_idx:
				pending_rebind_slot = -1
			if _manual_keyboard_slot == old_idx:
				_manual_keyboard_slot = -1
			if has_active_ai():
				sync_ai_bots_balanced()
		slots_changed.emit()
		devices_changed.emit("")


func _get_ordered_connected_joypads() -> Array[int]:
	var pads: Array[int] = Input.get_connected_joypads()
	var ordered: Array[int] = []
	for pid in _pad_connect_order:
		if pid in pads and not (pid in ordered):
			ordered.append(pid)
	for pid in pads:
		if not (pid in ordered):
			ordered.append(pid)
	return ordered


func _get_eligible_local_joypads() -> Array[int]:
	var result: Array[int] = []
	for pid in _get_ordered_connected_joypads():
		if not _released_pads.has(pid):
			result.append(pid)
	return result


func _auto_expand_local_format_for_pads(pad_count: int) -> void:
	if game_mode != "local" or in_match:
		return
	if pad_count >= 5 and match_slot_count < 6:
		match_slot_count = 6
	elif pad_count >= 3 and match_slot_count < 4:
		match_slot_count = 4


func _find_slot_with_joypad(pad_id: int) -> int:
	for i in range(slots.size()):
		if String(slots[i]["device_type"]) == "joypad" and int(slots[i]["joypad_id"]) == pad_id:
			return i
	return -1


func _find_active_slot_with_joypad(pad_id: int, active_count: int) -> int:
	for i in range(mini(active_count, slots.size())):
		if String(slots[i]["device_type"]) == "joypad" and int(slots[i]["joypad_id"]) == pad_id:
			return i
	return -1


func _find_active_slot_of_type(target_type: String, active_count: int) -> int:
	for i in range(mini(active_count, slots.size())):
		if String(slots[i]["device_type"]) == target_type:
			return i
	return -1


func _find_unassigned_connected_joypad(active_count: int, exclude_id: int = -1) -> int:
	for pid in Input.get_connected_joypads():
		if pid == exclude_id:
			continue
		if _find_active_slot_with_joypad(pid, active_count) == -1:
			return pid
	return -1


func _find_first_slot_of_type(target_type: String) -> int:
	for i in range(match_slot_count):
		if String(slots[i]["device_type"]) == target_type:
			return i
	for i in range(slots.size()):
		if String(slots[i]["device_type"]) == target_type:
			return i
	return -1


func cycle_slot_device(slot_idx: int, allow_ai: bool = true, allow_empty: bool = false) -> void:
	if slot_idx < 0 or slot_idx >= slots.size():
		return
	if game_mode == "vs_ai" and slot_idx == 0:
		return

	var cur_type := String(slots[slot_idx]["device_type"])
	var cur_id := int(slots[slot_idx]["joypad_id"])

	# Si el hueco está VACÍO y se permite IA, primero activarlo como Bot IA sin restricción de bando
	if cur_type == "empty" and allow_ai:
		var used: Array[String] = []
		for s in get_active_slots():
			if String(s["device_type"]) != "empty":
				used.append(String(s["character_id"]))
		slots[slot_idx]["device_type"] = "ai"
		slots[slot_idx]["joypad_id"] = -1
		slots[slot_idx]["character_id"] = _pick_any_unused_character(used)
		slots[slot_idx]["team_override"] = ""
		slots[slot_idx]["picked"] = true
		slots_changed.emit()
		return

	var options: Array[Dictionary] = [{"type": "keyboard", "id": -1}]
	for pad_id in Input.get_connected_joypads():
		options.append({"type": "joypad", "id": pad_id})
	if allow_ai:
		options.append({"type": "ai", "id": -1})
	if allow_empty and slot_idx > 0:
		options.append({"type": "empty", "id": -1})

	var cur_idx := 0
	for i in range(options.size()):
		if String(options[i]["type"]) == cur_type and int(options[i]["id"]) == cur_id:
			cur_idx = i
			break

	var next_opt: Dictionary = options[(cur_idx + 1) % options.size()]
	var next_type := String(next_opt["type"])
	var next_id := int(next_opt["id"])

	if next_type != "ai" and next_type != "empty":
		for i in range(slots.size()):
			if i != slot_idx and String(slots[i]["device_type"]) == next_type and int(slots[i]["joypad_id"]) == next_id:
				slots[i]["device_type"] = "ai" if (i == 0 and cur_type == "empty") else cur_type
				slots[i]["joypad_id"] = cur_id
				break

	slots[slot_idx]["device_type"] = next_type
	slots[slot_idx]["joypad_id"] = next_id
	slots[slot_idx]["picked"] = (next_type == "ai")
	slots_changed.emit()


func get_weapon(weapon_id: String) -> Dictionary:
	return WEAPONS.get(weapon_id, {})


func pick_random_weapon_id() -> String:
	return WEAPON_IDS[randi() % WEAPON_IDS.size()]


func pick_random_arena(exclude_current: bool = false) -> Dictionary:
	var pool: Array[Dictionary] = []
	for a in ARENAS:
		if exclude_current and ARENAS.size() > 1 and String(a["id"]) == selected_arena_id:
			continue
		pool.append(a)
	if pool.is_empty():
		pool.append(ARENAS[0])
	var chosen: Dictionary = pool[randi() % pool.size()]
	selected_arena_id = String(chosen["id"])
	return chosen


func get_slot_device_label(slot_data: Dictionary) -> String:
	var dt := String(slot_data["device_type"])
	if dt == "keyboard":
		return "TECLADO"
	elif dt == "joypad":
		var pid := int(slot_data["joypad_id"])
		return "MANDO %d (%s)" % [pid + 1, get_short_joy_name(pid)]
	elif dt == "empty":
		return "VACÍO (Esperando)"
	elif dt == "any":
		return "TECLADO + MANDO"
	return "CPU (IA)"


func get_short_joy_name(device_id: int) -> String:
	var raw := Input.get_joy_name(device_id).strip_edges()
	var low := raw.to_lower()
	if "xbox" in low or "xinput" in low or "microsoft" in low:
		return "Xbox"
	if "ps5" in low or "dualsense" in low:
		return "PS5"
	if "ps4" in low or "dualshock" in low or "sony" in low or "playstation" in low:
		return "PlayStation"
	if "nintendo" in low or "switch" in low or "pro controller" in low:
		return "Switch"
	if raw.is_empty():
		return "Gamepad"
	return raw.substr(0, mini(raw.length(), 12))


func get_connected_devices_summary() -> String:
	var parts: Array[String] = ["Teclado"]
	for pid in Input.get_connected_joypads():
		parts.append("Mando %d (%s)" % [pid + 1, get_short_joy_name(pid)])
	return " | ".join(parts)


func get_joypad_family(device_id: int) -> String:
	var low := Input.get_joy_name(device_id).strip_edges().to_lower()
	if "xbox" in low or "xinput" in low or "microsoft" in low:
		return "xbox"
	if "ps5" in low or "dualsense" in low or "ps4" in low or "dualshock" in low or "sony" in low or "playstation" in low or "wireless controller" in low:
		return "playstation"
	return "xbox"


func get_primary_controller_family() -> String:
	# Manda el último dispositivo que realmente envió input; un mando listado como conectado pero nunca usado no pisa al teclado.
	return _last_used_family


func get_controller_status_label() -> String:
	var pads: Array[int] = Input.get_connected_joypads()
	if pads.is_empty():
		return "TECLADO (SIN MANDO CONECTADO)"
	var fam: String = get_primary_controller_family()
	var families: Array[String] = []
	for pid in pads:
		var f := get_joypad_family(pid)
		if not (f in families):
			families.append(f)
	if fam == "xbox" and families.size() > 1:
		return "MANDO XBOX DETECTADO (PRIORIDAD ACTIVA · %d MANDOS)" % pads.size()
	if fam == "playstation":
		return "MANDO PLAYSTATION DETECTADO (%d CONECTADO%s)" % [pads.size(), "S" if pads.size() > 1 else ""]
	return "MANDO XBOX DETECTADO (%d CONECTADO%s)" % [pads.size(), "S" if pads.size() > 1 else ""]


func _track_last_used_family(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.is_echo():
		_set_last_used_family("keyboard")
	elif event is InputEventMouseButton and event.pressed:
		_set_last_used_family("keyboard")
	elif event is InputEventJoypadButton and event.pressed and not event.is_echo():
		_last_used_pad_id = event.device
		_set_last_used_family(get_joypad_family(event.device))
	elif event is InputEventJoypadMotion:
		if event.axis != JOY_AXIS_LEFT_X and event.axis != JOY_AXIS_LEFT_Y:
			return
		if absf(event.axis_value) <= 0.55:
			return
		_last_used_pad_id = event.device
		_set_last_used_family(get_joypad_family(event.device))


func _set_last_used_family(fam: String) -> void:
	if fam == _last_used_family:
		return
	_last_used_family = fam
	_refresh_prompt_family()


func _refresh_prompt_family() -> void:
	var next_fam: String = get_primary_controller_family()
	if next_fam != _last_prompt_family:
		_last_prompt_family = next_fam
	controller_prompts_changed.emit(next_fam)


# =============================================================================
# CONSULTAS DE ENTRADA AISLADAS POR DISPOSITIVO (TECLADO vs CUALQUIER MANDO)
# =============================================================================

func get_move_x(device_type: String, joypad_id: int) -> float:
	if device_type == "any":
		var kb_x := _kb_move_x()
		if not is_zero_approx(kb_x):
			return kb_x
		for pid in Input.get_connected_joypads():
			var ax := _joy_move_x(pid)
			if not is_zero_approx(ax):
				return ax
		return 0.0
	if device_type == "keyboard":
		return _kb_move_x()
	elif device_type == "joypad" and joypad_id >= 0:
		return _joy_move_x(joypad_id)
	return 0.0


func _kb_move_x() -> float:
	var left := 1.0 if (Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)) else 0.0
	var right := 1.0 if (Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) else 0.0
	return right - left


func _joy_move_x(pid: int) -> float:
	var ax := Input.get_joy_axis(pid, JOY_AXIS_LEFT_X)
	if absf(ax) < JOY_DEADZONE:
		ax = 0.0
	if Input.is_joy_button_pressed(pid, JOY_BUTTON_DPAD_LEFT):
		ax = -1.0
	elif Input.is_joy_button_pressed(pid, JOY_BUTTON_DPAD_RIGHT):
		ax = 1.0
	return clampf(ax, -1.0, 1.0)


func is_holding_down(device_type: String, joypad_id: int) -> bool:
	if device_type == "any":
		if _kb_down():
			return true
		for pid in Input.get_connected_joypads():
			if _joy_down(pid):
				return true
		return false
	if device_type == "keyboard":
		return _kb_down()
	elif device_type == "joypad" and joypad_id >= 0:
		return _joy_down(joypad_id)
	return false


func _kb_down() -> bool:
	return Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)


func _joy_down(pid: int) -> bool:
	return Input.get_joy_axis(pid, JOY_AXIS_LEFT_Y) > 0.62 or Input.is_joy_button_pressed(pid, JOY_BUTTON_DPAD_DOWN)


func is_holding_up(device_type: String, joypad_id: int) -> bool:
	if device_type == "any":
		if _kb_up():
			return true
		for pid in Input.get_connected_joypads():
			if _joy_up(pid):
				return true
		return false
	if device_type == "keyboard":
		return _kb_up()
	elif device_type == "joypad" and joypad_id >= 0:
		return _joy_up(joypad_id)
	return false


func _kb_up() -> bool:
	return Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)


func _joy_up(pid: int) -> bool:
	return Input.get_joy_axis(pid, JOY_AXIS_LEFT_Y) < -0.58 or Input.is_joy_button_pressed(pid, JOY_BUTTON_DPAD_UP)


func is_holding_jump(device_type: String, joypad_id: int) -> bool:
	if device_type == "any":
		if _kb_jump():
			return true
		for pid in Input.get_connected_joypads():
			if _joy_jump(pid):
				return true
		return false
	if device_type == "keyboard":
		return _kb_jump()
	elif device_type == "joypad" and joypad_id >= 0:
		return _joy_jump(joypad_id)
	return false


func _kb_jump() -> bool:
	return Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_UP)


func _joy_jump(pid: int) -> bool:
	return Input.is_joy_button_pressed(pid, JOY_BUTTON_A)


func is_holding_block(device_type: String, joypad_id: int) -> bool:
	if device_type == "any":
		if _kb_block():
			return true
		for pid in Input.get_connected_joypads():
			if _joy_block(pid):
				return true
		return false
	if device_type == "keyboard":
		return _kb_block()
	elif device_type == "joypad" and joypad_id >= 0:
		return _joy_block(joypad_id)
	return false


func _kb_block() -> bool:
	return Input.is_physical_key_pressed(KEY_C) or Input.is_physical_key_pressed(KEY_U) or Input.is_physical_key_pressed(KEY_CTRL)


func _joy_block(pid: int) -> bool:
	return Input.is_joy_button_pressed(pid, JOY_BUTTON_LEFT_SHOULDER) or Input.get_joy_axis(pid, JOY_AXIS_TRIGGER_LEFT) > TRIGGER_THRESHOLD


func is_holding_heavy(device_type: String, joypad_id: int) -> bool:
	if device_type == "any":
		if _kb_heavy():
			return true
		for pid in Input.get_connected_joypads():
			if _joy_heavy(pid):
				return true
		return false
	if device_type == "keyboard":
		return _kb_heavy()
	elif device_type == "joypad" and joypad_id >= 0:
		return _joy_heavy(joypad_id)
	return false


func _kb_heavy() -> bool:
	return Input.is_physical_key_pressed(KEY_K) or Input.is_physical_key_pressed(KEY_X) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)


func _joy_heavy(pid: int) -> bool:
	return Input.is_joy_button_pressed(pid, JOY_BUTTON_B)


func is_holding_dash_trigger(device_type: String, joypad_id: int) -> bool:
	if device_type == "any":
		for pid in Input.get_connected_joypads():
			if Input.get_joy_axis(pid, JOY_AXIS_TRIGGER_RIGHT) > TRIGGER_THRESHOLD:
				return true
		return false
	if device_type == "joypad" and joypad_id >= 0:
		return Input.get_joy_axis(joypad_id, JOY_AXIS_TRIGGER_RIGHT) > TRIGGER_THRESHOLD
	return false


func get_event_action(event: InputEvent, device_type: String, joypad_id: int) -> String:
	if event.is_echo():
		return ""

	if device_type == "keyboard" or device_type == "any":
		if event is InputEventKey and event.pressed:
			match event.physical_keycode:
				KEY_W, KEY_SPACE, KEY_UP:
					return "jump"
				KEY_J, KEY_Z:
					return "attack_basic"
				KEY_I, KEY_E:
					return "attack_kick"
				KEY_K, KEY_X:
					return "attack_heavy"
				KEY_SHIFT, KEY_L:
					return "dash"
				KEY_S, KEY_DOWN:
					return "move_down"
				KEY_TAB:
					return "ping"
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				return "attack_basic"
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				return "attack_heavy"
		if device_type == "keyboard":
			return ""

	if device_type == "joypad" or device_type == "any":
		if event is InputEventJoypadButton and event.pressed:
			if device_type == "joypad" and event.device != joypad_id:
				return ""
			match event.button_index:
				JOY_BUTTON_A:
					return "jump"
				JOY_BUTTON_X:
					return "attack_basic"
				JOY_BUTTON_Y:
					return "attack_kick"
				JOY_BUTTON_B:
					return "attack_heavy"
				JOY_BUTTON_RIGHT_SHOULDER:
					return "dash"
				JOY_BUTTON_DPAD_DOWN:
					return "move_down"
				JOY_BUTTON_LEFT_STICK:
					return "ping"
	return ""


# =============================================================================
# VIBRACIÓN HÁPTICA DE MANDOS (SOLO EN PARTIDA Y AL SELECCIONAR PERSONAJE)
# =============================================================================

func vibrate_joypad(device_type: String, joypad_id: int, weak: float, strong: float, duration: float) -> void:
	if vibration_intensity <= 0.001:
		return
	if device_type == "any":
		for pid in Input.get_connected_joypads():
			vibrate_joypad("joypad", pid, weak, strong, duration)
		return
	if device_type != "joypad" or joypad_id < 0:
		return
	if not (joypad_id in Input.get_connected_joypads()):
		return
	var w_mag: float = clampf(weak * vibration_intensity, 0.0, 1.0)
	var s_mag: float = clampf(strong * vibration_intensity, 0.0, 1.0)
	Input.start_joy_vibration(joypad_id, w_mag, s_mag, maxf(duration, 0.02))


func adjust_vibration_intensity(delta_step: float) -> String:
	vibration_intensity = clampf(snappedf(vibration_intensity + delta_step, VIBRATION_STEP), 0.0, 1.0)
	if vibration_intensity <= 0.001:
		stop_all_joy_vibrations()
	if is_instance_valid(EventManager):
		EventManager.emit_settings_changed("vibration_intensity", vibration_intensity)
	return get_vibration_label()


func cycle_vibration_intensity() -> String:
	if vibration_intensity <= 0.01:
		vibration_intensity = 1.0
	else:
		vibration_intensity = clampf(snappedf(vibration_intensity - VIBRATION_STEP, VIBRATION_STEP), 0.0, 1.0)
		if vibration_intensity <= 0.001:
			stop_all_joy_vibrations()
	if is_instance_valid(EventManager):
		EventManager.emit_settings_changed("vibration_intensity", vibration_intensity)
	return get_vibration_label()


func get_vibration_label() -> String:
	if vibration_intensity <= 0.01:
		return "VIBRACIÓN: APAGADA"
	return "VIBRACIÓN: %d%%" % int(roundf(vibration_intensity * 100.0))


func vibrate_slot(slot_idx: int, weak: float, strong: float, duration: float) -> void:
	if slot_idx < 0 or slot_idx >= slots.size():
		return
	var s: Dictionary = slots[slot_idx]
	vibrate_joypad(String(s["device_type"]), int(s["joypad_id"]), weak, strong, duration)


func vibrate_all_active_joypads(weak: float, strong: float, duration: float) -> void:
	for s in get_active_slots():
		vibrate_joypad(String(s["device_type"]), int(s["joypad_id"]), weak, strong, duration)


func stop_all_joy_vibrations() -> void:
	for pid in Input.get_connected_joypads():
		Input.stop_joy_vibration(pid)


func get_faction_color(faction: String) -> Color:
	if faction == "special":
		return Color(1.0, 0.72, 0.14, 1.0)
	return TEAM_COLOR_RED if faction == "security" else TEAM_COLOR_BLUE


func get_slot_color(slot_idx: int) -> Color:
	if slot_color_order.size() < PLAYER_COLORS.size():
		randomize_match_colors()
	var order_idx: int = slot_color_order[posmod(slot_idx, slot_color_order.size())]
	return PLAYER_COLORS[posmod(order_idx, PLAYER_COLORS.size())]


func get_fighter_sprite_tint(_slot_idx: int) -> Color:
	return Color.WHITE


func get_player_color(slot_idx: int, device_type: String = "keyboard") -> Color:
	if device_type == "empty":
		return Color(0.56, 0.64, 0.74, 1.0)
	return get_slot_color(slot_idx)


# =============================================================================
# CONSULTAS DE CATÁLOGO
# =============================================================================

func get_character(char_id: String) -> Dictionary:
	for c in CHARACTERS:
		if String(c["id"]) == char_id:
			return c
	return CHARACTERS[0]


func get_arena(arena_id: String) -> Dictionary:
	for a in ARENAS:
		if String(a["id"]) == arena_id:
			return a
	return ARENAS[0]


func get_selected_arena() -> Dictionary:
	return get_arena(selected_arena_id)


func get_ai_difficulty_params() -> Dictionary:
	if AI_DIFFICULTIES.has(ai_difficulty):
		return AI_DIFFICULTIES[ai_difficulty] as Dictionary
	return AI_DIFFICULTIES["normal"] as Dictionary


func get_ai_difficulty_label() -> String:
	return "DIFICULTAD IA: %s" % String(get_ai_difficulty_params()["label"])


func cycle_ai_difficulty() -> String:
	var idx: int = AI_DIFFICULTY_ORDER.find(ai_difficulty)
	if idx < 0:
		idx = 0
	ai_difficulty = AI_DIFFICULTY_ORDER[(idx + 1) % AI_DIFFICULTY_ORDER.size()]
	return get_ai_difficulty_label()

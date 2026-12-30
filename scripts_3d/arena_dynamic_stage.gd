extends Node
class_name ArenaDynamicStage

## Motor de Escenarios Dinámicos (Móviles y Transformables — v4 Ampliado) — MECHAPUNK INSURRECTION
## - Tren Bala Maglev: 3 vagones bala amplios levitando sobre rieles magnéticos de alta velocidad.
## - Galeón en Tormenta: casco ampliado + velas y cañones solidarios + océano 3D embravecido de gran escala.
## - Castillo Congelado: plataformas laterales amplias subiendo/bajando + plataformas centrales que se cruzan cada 20s.
## - Selva Ancestral: 4 plataformas móviles girando como Rueda de la Fortuna alrededor de las 2 plataformas estáticas centrales.
## - Dimensión Cuántica, Templo en Ruinas y Nave Espacial: arenas ampliadas sin sobreposiciones en sus 3 fases.
## - Arena Tetris 3D: caída lenta anticipable, hitbox sólida completa (con empuje anti-aplastamiento) y 6 planos predefinidos coherentes.

const OCEAN_SHADER_CODE: String = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float u_time = 0.0;
uniform float u_flash = 0.0;

varying float v_crest;

void vertex() {
	vec3 p = VERTEX;
	float w1 = sin(p.x * 0.42 + u_time * 2.3 + p.z * 0.22) * 0.58;
	float w2 = cos(p.x * 0.78 - u_time * 2.8 + p.z * 0.44) * 0.34;
	float w3 = sin(p.x * 1.50 + p.z * 0.85 + u_time * 4.0) * 0.14;
	float h = w1 + w2 + w3;
	p.y += h;
	VERTEX = p;
	v_crest = clamp((h + 0.65) / 1.65, 0.0, 1.0);

	float dx = 0.42 * cos(p.x * 0.42 + u_time * 2.3 + p.z * 0.22) * 0.58
	         - 0.78 * sin(p.x * 0.78 - u_time * 2.8 + p.z * 0.44) * 0.34;
	float dz = 0.22 * cos(p.x * 0.42 + u_time * 2.3 + p.z * 0.22) * 0.58
	         - 0.44 * sin(p.x * 0.78 - u_time * 2.8 + p.z * 0.44) * 0.34;
	NORMAL = normalize(vec3(-dx, 1.0, -dz));
}

void fragment() {
	vec3 deep_sea = vec3(0.015, 0.06, 0.13);
	vec3 mid_sea = vec3(0.04, 0.19, 0.32);
	vec3 foam_col = vec3(0.80, 0.93, 1.0);
	float foam = smoothstep(0.66, 0.94, v_crest + 0.10 * sin(UV.x * 54.0 + u_time * 3.8) * cos(UV.y * 38.0 - u_time * 3.1));
	vec3 col = mix(deep_sea, mid_sea, v_crest);
	col = mix(col, foam_col, foam * 0.78);
	ALBEDO = col;
	ROUGHNESS = mix(0.24, 0.64, foam);
	METALLIC = 0.16;
	EMISSION = mix(vec3(0.01, 0.05, 0.11), vec3(0.48, 0.76, 0.96), foam * 0.50) * (0.42 + u_flash * 1.4);
}
"""

var theme_id: String = ""
var _arena: Node3D = null
var _geom: Node3D = null
var _t: float = 0.0

# --- TREN BALA MAGLEV ---
var _train_cars: Array = []
var _maglev_rails: Array = []

# --- BARCO EN TORMENTA ---
var _ship_hull: AnimatableBody3D = null
var _ship_base_y: float = 0.0
var _ship_platforms: Array = []
var _ocean_mat: ShaderMaterial = null
var _ocean_flash: float = 0.0

# --- CASTILLO CONGELADO (CRUCE CADA 20 SEGUNDOS) ---
const CASTLE_SWAP_INTERVAL: float = 20.0
const CASTLE_SWAP_DURATION: float = 2.6
const CASTLE_CENTER_SPAN_X: float = 4.2
var _castle_lifts: Array = []
var _castle_mid: AnimatableBody3D = null
var _castle_high: AnimatableBody3D = null
var _castle_mid_y: float = 2.55
var _castle_high_y: float = 4.65
var _castle_flipped: bool = false
var _castle_swap_timer: float = CASTLE_SWAP_INTERVAL
var _castle_swapping: bool = false
var _castle_swap_t: float = 0.0

# --- SELVA ANCESTRAL (RUEDA DE LA FORTUNA CIRCULAR ALINEADA 1:1 CON LAS ESFERAS) ---
const JUNGLE_WHEEL_CENTER := Vector3(0.0, 2.0, 0.0)
const JUNGLE_WHEEL_RADIUS: float = 5.75
const JUNGLE_WHEEL_OMEGA: float = 0.36
var _jungle_wheel_plats: Array = []
var _jungle_bg_wheel: Node3D = null

# --- MAPAS TRANSFORMABLES (CUÁNTICO, TEMPLO, NAVE) ---
var _morph_nodes: Array = []
var _morph_phase: int = 0
var _morph_phase_count: int = 3
var _morph_timer: float = 5.0
var _morph_cycle_sec: float = 9.5
var _morph_warn_sec: float = 1.8
var _morph_warned: bool = false
var _morph_transitioning: bool = false
var _morph_trans_t: float = 0.0
var _morph_trans_dur: float = 1.65
var _morph_phase_names: Array = []
var _morph_phase_color: Color = Color(0.24, 0.94, 1.0, 1.0)
var _spin_props: Array = []
var _escort_ships: Array = []

# --- PORTAL ESPIRAL GIRATORIO E ILUMINACIÓN DE SALA (DIMENSIÓN CUÁNTICA) ---
var _quantum_portal_ring: Node3D = null
var _quantum_portal_base_scale: Vector3 = Vector3.ONE
var _quantum_vortex_mesh: MeshInstance3D = null
var _quantum_vortex_mat: ShaderMaterial = null
var _quantum_shock_mesh: MeshInstance3D = null
var _quantum_shock_mat: ShaderMaterial = null
var _quantum_portal_light: OmniLight3D = null
var _quantum_room_light: OmniLight3D = null
var _quantum_env: Environment = null
var _quantum_base_amb_energy: float = 0.82
var _quantum_base_amb_color: Color = Color(0.34, 0.30, 0.64, 1.0)
var _quantum_base_fog_emission: Color = Color(0.008, 0.006, 0.022, 1.0)
var _quantum_portal_open: float = 0.0
var _quantum_portal_spin_vel: float = 0.48
var _quantum_portal_spin_phase: float = 0.0
var _quantum_shock_t: float = 1.0

# Escombros 3D para derrumbes del Templo en Ruinas
var _rubble_scene: PackedScene = null
var _rubble_chunks: Array = []

# --- ARENA TETRIS 3D (CAÍDA LENTA, HITBOX SÓLIDA COMPLETA Y 6 PLANOS COHERENTES) ---
const TETRIS_COLS: int = 12
const TETRIS_ROWS: int = 6
const TETRIS_CELL: float = 1.24
const TETRIS_ORIGIN_X: float = -6.82 # 12 columnas: -6.82 .. +6.82 (14.88m)
const TETRIS_TOP_Y_BASE: float = 1.24 # Cara superior jugable de fila 0
const TETRIS_FALL_SPEED: float = 1.48 # Caída lenta para que el jugador anticipe cada bloque

const C_CYAN := Color(0.14, 0.92, 1.0, 1.0)
const C_GOLD := Color(1.0, 0.86, 0.18, 1.0)
const C_PURPLE := Color(0.76, 0.28, 1.0, 1.0)
const C_ORANGE := Color(1.0, 0.54, 0.14, 1.0)
const C_BLUE := Color(0.22, 0.56, 1.0, 1.0)
const C_GREEN := Color(0.22, 0.94, 0.44, 1.0)
const C_RED := Color(1.0, 0.24, 0.34, 1.0)

# 6 planos predefinidos de arenas coherentes construidas pieza por pieza de abajo hacia arriba
const TETRIS_ARENA_BLUEPRINTS: Array = [
	{
		"name": "COLISEO NEÓN",
		"pieces": [
			{"color": C_CYAN,   "cells": [[0, 0], [1, 0], [2, 0], [3, 0]]},
			{"color": C_PURPLE, "cells": [[8, 0], [9, 0], [10, 0], [11, 0]]},
			{"color": C_ORANGE, "cells": [[0, 1], [1, 1], [2, 1], [0, 2]]},
			{"color": C_BLUE,   "cells": [[9, 1], [10, 1], [11, 1], [11, 2]]},
			{"color": C_GOLD,   "cells": [[5, 0], [6, 0], [5, 1], [6, 1]]},
		],
	},
	{
		"name": "PIRÁMIDE CENTRAL",
		"pieces": [
			{"color": C_RED,    "cells": [[0, 0], [1, 0], [0, 1], [1, 1]]},
			{"color": C_BLUE,   "cells": [[10, 0], [11, 0], [10, 1], [11, 1]]},
			{"color": C_CYAN,   "cells": [[3, 0], [4, 0], [5, 0], [6, 0]]},
			{"color": C_GREEN,  "cells": [[7, 0], [8, 0], [7, 1], [8, 1]]},
			{"color": C_PURPLE, "cells": [[4, 1], [5, 1], [6, 1], [5, 2]]},
			{"color": C_GOLD,   "cells": [[6, 2], [7, 2], [6, 3], [5, 3]]},
		],
	},
	{
		"name": "TORRES GEMELAS",
		"pieces": [
			{"color": C_BLUE,   "cells": [[1, 0], [2, 0], [3, 0], [4, 0]]},
			{"color": C_RED,    "cells": [[7, 0], [8, 0], [9, 0], [10, 0]]},
			{"color": C_CYAN,   "cells": [[1, 1], [2, 1], [3, 1], [2, 2]]},
			{"color": C_PURPLE, "cells": [[8, 1], [9, 1], [10, 1], [9, 2]]},
			{"color": C_ORANGE, "cells": [[0, 0], [0, 1], [0, 2], [1, 2]]},
			{"color": C_GREEN,  "cells": [[11, 0], [11, 1], [11, 2], [10, 2]]},
		],
	},
	{
		"name": "BASTIÓN TRIPLE",
		"pieces": [
			{"color": C_CYAN,   "cells": [[0, 0], [1, 0], [0, 1], [1, 1]]},
			{"color": C_RED,    "cells": [[10, 0], [11, 0], [10, 1], [11, 1]]},
			{"color": C_GOLD,   "cells": [[4, 0], [5, 0], [6, 0], [7, 0]]},
			{"color": C_PURPLE, "cells": [[4, 1], [5, 1], [6, 1], [5, 2]]},
			{"color": C_GREEN,  "cells": [[2, 0], [2, 1], [1, 2], [2, 2]]},
			{"color": C_ORANGE, "cells": [[9, 0], [9, 1], [9, 2], [10, 2]]},
		],
	},
	{
		"name": "VALLE ESPEJO",
		"pieces": [
			{"color": C_GREEN,  "cells": [[0, 0], [1, 0], [2, 0], [3, 0]]},
			{"color": C_ORANGE, "cells": [[8, 0], [9, 0], [10, 0], [11, 0]]},
			{"color": C_CYAN,   "cells": [[0, 1], [1, 1], [2, 1], [3, 1]]},
			{"color": C_PURPLE, "cells": [[8, 1], [9, 1], [10, 1], [11, 1]]},
			{"color": C_GOLD,   "cells": [[4, 0], [5, 0], [6, 0], [5, 1]]},
		],
	},
	{
		"name": "FORTALEZA ESCALONADA",
		"pieces": [
			{"color": C_PURPLE, "cells": [[0, 0], [1, 0], [2, 0], [0, 1]]},
			{"color": C_BLUE,   "cells": [[9, 0], [10, 0], [11, 0], [11, 1]]},
			{"color": C_CYAN,   "cells": [[3, 0], [4, 0], [5, 0], [4, 1]]},
			{"color": C_ORANGE, "cells": [[6, 0], [7, 0], [8, 0], [7, 1]]},
			{"color": C_GOLD,   "cells": [[5, 1], [6, 1], [5, 2], [6, 2]]},
		],
	},
]

var _tetris_root: Node3D = null
var _tetris_block_scene: PackedScene = null
var _tetris_grid: Array = [] # [row][col] -> AnimatableBody3D or null
var _tetris_falling: Array = []
var _tetris_ghost_nodes: Array = []
var _tetris_blueprint_idx: int = -1
var _tetris_piece_cursor: int = 0
var _tetris_spawn_cd: float = 1.2
var _tetris_hold_timer: float = 0.0
var _tetris_holding_complete: bool = false
var _tetris_clearing: bool = false
var _tetris_clear_timer: float = 0.0
var _fighters_cache: Array = []


func set_fighters_cache(fighters_list: Array) -> void:
	_fighters_cache = fighters_list


static func is_dynamic_theme(tid: String) -> bool:
	return tid in ["train", "ship", "castle", "jungle", "quantum", "temple", "spaceship", "tetris"]


func setup(arena_root: Node3D, map_theme: String) -> void:
	process_physics_priority = -10
	_arena = arena_root
	theme_id = map_theme
	_geom = _arena.get_node_or_null("ArenaGeometry") as Node3D
	if not _geom:
		return

	match theme_id:
		"train":
			_init_train_stage()
		"ship":
			_init_ship_stage()
		"castle":
			_init_castle_stage()
		"jungle":
			_init_jungle_stage()
		"quantum":
			_init_quantum_stage()
		"temple":
			_init_temple_stage()
		"spaceship":
			_init_spaceship_stage()
		"tetris":
			_init_tetris_stage()


func reset_round() -> void:
	_clear_rubble()
	if theme_id == "tetris":
		_reset_tetris_board()
	elif theme_id == "castle":
		_castle_flipped = false
		_castle_swap_timer = CASTLE_SWAP_INTERVAL
		_castle_swapping = false
		_castle_swap_t = 0.0
		if is_instance_valid(_castle_mid):
			_castle_mid.transform = Transform3D(Basis.IDENTITY, Vector3(-CASTLE_CENTER_SPAN_X, _castle_mid_y, 0.0))
			_castle_mid.set_meta("prev_global_xform", _castle_mid.global_transform)
		if is_instance_valid(_castle_high):
			_castle_high.transform = Transform3D(Basis.IDENTITY, Vector3(CASTLE_CENTER_SPAN_X, _castle_high_y, 0.0))
			_castle_high.set_meta("prev_global_xform", _castle_high.global_transform)
	elif theme_id in ["quantum", "temple", "spaceship"]:
		_morph_phase = 0
		_morph_timer = 5.0
		_morph_warned = false
		_morph_transitioning = false
		_morph_trans_t = 0.0
		if theme_id == "quantum":
			_quantum_portal_open = 0.0
			_quantum_portal_spin_vel = 0.48
			_quantum_shock_t = 1.0
			if is_instance_valid(_quantum_shock_mesh):
				_quantum_shock_mesh.visible = false
			if is_instance_valid(_quantum_portal_ring):
				_quantum_portal_ring.scale = _quantum_portal_base_scale
			if is_instance_valid(_quantum_portal_light):
				_quantum_portal_light.light_energy = 1.4
			if is_instance_valid(_quantum_room_light):
				_quantum_room_light.light_energy = 0.0
			if _quantum_env:
				_quantum_env.ambient_light_energy = _quantum_base_amb_energy
				_quantum_env.ambient_light_color = _quantum_base_amb_color
				_quantum_env.volumetric_fog_emission = _quantum_base_fog_emission
		for item in _morph_nodes:
			var body: AnimatableBody3D = item["body"]
			var targets: Array = item["targets"]
			if is_instance_valid(body) and targets.size() > 0:
				var p0: Vector3 = targets[0]
				body.transform = Transform3D(Basis.IDENTITY, p0)
				body.set_meta("prev_global_xform", body.global_transform)
				item["from_pos"] = p0
				item["base_pos"] = p0


func get_preferred_keycard_platform() -> Dictionary:
	if not _geom:
		return {}
	match theme_id:
		"train":
			var car_mid := _geom.get_node_or_null("CarMid") as CollisionObject3D
			if is_instance_valid(car_mid):
				return {"body": car_mid, "local_surface": Vector3.ZERO}
		"ship":
			if is_instance_valid(_ship_hull):
				return {"body": _ship_hull, "local_surface": Vector3.ZERO}
		"jungle":
			var ferry := _geom.get_node_or_null("JungleFerryCenter") as CollisionObject3D
			if is_instance_valid(ferry):
				return {"body": ferry, "local_surface": Vector3.ZERO}
	return {}


func _prepare_dynamic_body(body: AnimatableBody3D) -> void:
	if not is_instance_valid(body):
		return
	body.sync_to_physics = false
	body.constant_linear_velocity = Vector3.ZERO
	body.constant_angular_velocity = Vector3.ZERO
	body.set_meta("prev_global_xform", body.global_transform)
	body.set_meta("step_physics_frame", -1)


func _move_body(body: AnimatableBody3D, new_pos: Vector3, new_rot_z: float = 0.0) -> void:
	if not is_instance_valid(body):
		return
	var prev_global: Transform3D = body.global_transform
	var basis := Basis(Vector3(0.0, 0.0, 1.0), new_rot_z) if absf(new_rot_z) > 0.00001 else Basis.IDENTITY
	body.transform = Transform3D(basis, new_pos)
	body.set_meta("prev_global_xform", prev_global)
	body.set_meta("step_physics_frame", Engine.get_physics_frames())


func _physics_process(delta: float) -> void:
	_t += delta
	_tick_rubble(delta)
	match theme_id:
		"train":
			_tick_train(delta)
		"ship":
			_tick_ship(delta)
		"castle":
			_tick_castle(delta)
		"jungle":
			_tick_jungle_wheel(delta)
		"quantum", "temple", "spaceship":
			_tick_morph_stage(delta)
		"tetris":
			_tick_tetris(delta)


# =============================================================================
# 1. TREN BALA FUTURISTA SOBRE RIELES DE LEVITACIÓN (3 VAGONES SEPARADOS)
# =============================================================================

func _init_train_stage() -> void:
	for car_name in ["CarRear", "CarMid", "CarFront"]:
		var b := _geom.get_node_or_null(car_name) as AnimatableBody3D
		if b:
			var base_pos: Vector3 = b.position
			_prepare_dynamic_body(b)
			_train_cars.append({
				"body": b,
				"base": base_pos,
				"phase": float(_train_cars.size()) * 1.45,
			})

	var track_root := _arena.get_node_or_null("ArenaGeometry/MaglevTrackLoop")
	if track_root:
		for ch in track_root.get_children():
			if ch is Node3D:
				_maglev_rails.append(ch as Node3D)


func _tick_train(delta: float) -> void:
	for rail in _maglev_rails:
		if is_instance_valid(rail):
			rail.position.x -= delta * 34.0
			if rail.position.x < -48.0:
				rail.position.x += 96.0

	var global_surge_x: float = sin(_t * 0.85) * 1.35
	for item in _train_cars:
		var b: AnimatableBody3D = item["body"]
		var base: Vector3 = item["base"]
		var ph: float = float(item["phase"])
		var hover_y: float = sin(_t * 3.2 + ph) * 0.16 + sin(_t * 7.8 + ph) * 0.025
		var gap_breathe_x: float = sin(_t * 1.4 + ph) * 0.30
		var pitch: float = cos(_t * 3.2 + ph) * 0.014
		_move_body(b, base + Vector3(global_surge_x + gap_breathe_x, hover_y, 0.0), pitch)


# =============================================================================
# 2. BARCO EN TORMENTA (VELAS Y CAÑONES RÍGIDOS AL CASCO + MAR 3D AMPLIADO)
# =============================================================================

func _init_ship_stage() -> void:
	_ship_hull = _geom.get_node_or_null("GalleonHull") as AnimatableBody3D
	if _ship_hull:
		_ship_base_y = _ship_hull.position.y
		_prepare_dynamic_body(_ship_hull)

	for pname in ["YardarmLeft", "YardarmRight", "CrowsNestTop"]:
		var p := _geom.get_node_or_null(pname) as AnimatableBody3D
		if p:
			var orig_pos: Vector3 = p.position
			_prepare_dynamic_body(p)
			_ship_platforms.append({
				"body": p,
				"local_offset": orig_pos - Vector3(0.0, _ship_base_y, 0.0),
				"sway_amp": 0.56 if pname != "CrowsNestTop" else 0.85,
				"phase": float(_ship_platforms.size()) * 1.8,
			})

	_spawn_storm_ocean_3d()


func _spawn_storm_ocean_3d() -> void:
	var ocean := MeshInstance3D.new()
	ocean.name = "StormOcean3D"
	var plane := PlaneMesh.new()
	plane.size = Vector2(96.0, 46.0)
	plane.subdivide_width = 72
	plane.subdivide_depth = 34
	ocean.mesh = plane
	ocean.position = Vector3(0.0, -2.15, -5.0)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh := Shader.new()
	sh.code = OCEAN_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	ocean.material_override = mat
	_ocean_mat = mat
	_arena.add_child(ocean)


func _tick_ship(_delta: float) -> void:
	var heave: float = sin(_t * 1.25) * 0.50 + cos(_t * 0.70) * 0.24
	var roll: float = sin(_t * 0.92) * 0.075 + sin(_t * 1.75) * 0.018

	var hull_pos := Vector3(0.0, _ship_base_y + heave, 0.0)
	if _ship_hull:
		_move_body(_ship_hull, hull_pos, roll)

	for item in _ship_platforms:
		var b: AnimatableBody3D = item["body"]
		var lo: Vector3 = item["local_offset"]
		var sway: float = sin(_t * 1.05 + float(item["phase"])) * float(item["sway_amp"])
		var px: float = (lo.x + sway) * cos(roll) - lo.y * sin(roll)
		var py: float = (lo.x + sway) * sin(roll) + lo.y * cos(roll)
		_move_body(b, hull_pos + Vector3(px, py, lo.z), roll * 0.65)

	if _ocean_mat:
		_ocean_mat.set_shader_parameter("u_time", _t)
		var ambient := _arena.get_node_or_null("ArenaAmbientFX")
		if ambient:
			_ocean_flash = float(ambient.get("_flash_val"))
		_ocean_mat.set_shader_parameter("u_flash", _ocean_flash)


# =============================================================================
# 3. CASTILLO CONGELADO (LATERALES VERTICALES + CENTRALES CRUZÁNDOSE CADA 20s)
# =============================================================================

func _init_castle_stage() -> void:
	for i in range(2):
		var lname: String = "IceLiftLeft" if i == 0 else "IceLiftRight"
		var lb := _geom.get_node_or_null(lname) as AnimatableBody3D
		if lb:
			var orig_p: Vector3 = lb.position
			_prepare_dynamic_body(lb)
			_castle_lifts.append({
				"body": lb,
				"origin": orig_p,
				"amp_y": 2.35,
				"speed": 0.90,
				"phase": 0.0 if i == 0 else PI,
			})

	_castle_mid = _geom.get_node_or_null("ChandelierMid") as AnimatableBody3D
	if _castle_mid:
		_castle_mid_y = _castle_mid.position.y
		_castle_mid.transform = Transform3D(Basis.IDENTITY, Vector3(-CASTLE_CENTER_SPAN_X, _castle_mid_y, 0.0))
		_prepare_dynamic_body(_castle_mid)

	_castle_high = _geom.get_node_or_null("ChandelierHigh") as AnimatableBody3D
	if _castle_high:
		_castle_high_y = _castle_high.position.y
		_castle_high.transform = Transform3D(Basis.IDENTITY, Vector3(CASTLE_CENTER_SPAN_X, _castle_high_y, 0.0))
		_prepare_dynamic_body(_castle_high)

	_castle_flipped = false
	_castle_swap_timer = CASTLE_SWAP_INTERVAL
	_castle_swapping = false
	_castle_swap_t = 0.0


func _tick_castle(delta: float) -> void:
	# 1. Plataformas de los costados: suben y bajan suavemente sin acercarse a las centrales
	for lift in _castle_lifts:
		var b: AnimatableBody3D = lift["body"]
		var o: Vector3 = lift["origin"]
		var ang: float = _t * float(lift["speed"]) + float(lift["phase"])
		_move_body(b, o + Vector3(0.0, sin(ang) * float(lift["amp_y"]), 0.0), 0.0)

	# 2. Plataformas centrales: intercambian su posición contraria en el eje X cada 20 segundos
	var in_deploy: bool = (_arena != null and int(_arena.get("phase")) == 0)
	if not in_deploy:
		if _castle_swapping:
			_castle_swap_t += delta / CASTLE_SWAP_DURATION
			if _castle_swap_t >= 1.0:
				_castle_swap_t = 0.0
				_castle_swapping = false
				_castle_flipped = not _castle_flipped
				_castle_swap_timer = CASTLE_SWAP_INTERVAL
		else:
			_castle_swap_timer -= delta
			if _castle_swap_timer <= 0.0:
				_castle_swapping = true
				_castle_swap_t = 0.0
				AudioManager.play_sfx("dash", -4.0, 0.04)
				if is_instance_valid(EventManager):
					EventManager.emit_stage_phase_changed("castle", "swap_20s")
				if _arena and _arena.has_method("_show_event_banner"):
					_arena.call("_show_event_banner", "« ¡CRUCE DE PLATAFORMAS CENTRALES! »", Color(0.46, 0.94, 1.0, 1.0), 1.5)

	var from_mid_x: float = CASTLE_CENTER_SPAN_X if _castle_flipped else -CASTLE_CENTER_SPAN_X
	var to_mid_x: float = -from_mid_x
	var cur_mid_x: float = from_mid_x
	if _castle_swapping:
		var u: float = clampf(_castle_swap_t, 0.0, 1.0)
		var ease_u: float = u * u * (3.0 - 2.0 * u)
		cur_mid_x = lerpf(from_mid_x, to_mid_x, ease_u)
	var cur_high_x: float = -cur_mid_x

	var bob_mid: float = sin(_t * 2.1) * 0.05
	var bob_high: float = cos(_t * 2.1) * 0.05
	if is_instance_valid(_castle_mid):
		_move_body(_castle_mid, Vector3(cur_mid_x, _castle_mid_y + bob_mid, 0.0), 0.0)
	if is_instance_valid(_castle_high):
		_move_body(_castle_high, Vector3(cur_high_x, _castle_high_y + bob_high, 0.0), 0.0)


# =============================================================================
# 4. SELVA ANCESTRAL (RUEDA DE LA FORTUNA ALREDEDOR DE 2 PLATAFORMAS CENTRALES)
# =============================================================================

func _init_jungle_stage() -> void:
	# Las 4 plataformas móviles orbitan en círculo exacto R=5.75m alineadas 1:1 con las 4 esferas de la rueda
	var wheel_specs: Array = [
		{"name": "JungleFerryCenter", "phase": -PI * 0.5}, # Inicia abajo (270 deg)
		{"name": "CanopyRaftRight",   "phase": 0.0},       # Inicia a la derecha (0 deg)
		{"name": "HighVineShuttle",   "phase": PI * 0.5},  # Inicia arriba (90 deg)
		{"name": "CanopyRaftLeft",    "phase": PI},        # Inicia a la izquierda (180 deg)
	]
	for spec in wheel_specs:
		var b := _geom.get_node_or_null(String(spec["name"])) as AnimatableBody3D
		if b:
			var ph: float = float(spec["phase"])
			var init_pos := JUNGLE_WHEEL_CENTER + Vector3(cos(ph) * JUNGLE_WHEEL_RADIUS, sin(ph) * JUNGLE_WHEEL_RADIUS, 0.0)
			b.transform = Transform3D(Basis.IDENTITY, init_pos)
			_prepare_dynamic_body(b)
			_jungle_wheel_plats.append({
				"body": b,
				"phase": ph,
			})

	var bg := _arena.get_node_or_null("BackgroundFactory")
	if bg:
		_jungle_bg_wheel = bg.get_node_or_null("JungleFerrisWheel3D") as Node3D
		if is_instance_valid(_jungle_bg_wheel):
			# El centro físico de cada balsa está en top - 0.20m; centrar la rueda allí mantiene el eje 1:1 exacto
			_jungle_bg_wheel.position = JUNGLE_WHEEL_CENTER + Vector3(0.0, -0.20, 0.0)
			_jungle_bg_wheel.scale = Vector3.ONE
			_jungle_bg_wheel.rotation = Vector3.ZERO


func _tick_jungle_wheel(_delta: float) -> void:
	var base_ang: float = _t * JUNGLE_WHEEL_OMEGA
	for item in _jungle_wheel_plats:
		var b: AnimatableBody3D = item["body"]
		var ang: float = base_ang + float(item["phase"])
		var pos := JUNGLE_WHEEL_CENTER + Vector3(cos(ang) * JUNGLE_WHEEL_RADIUS, sin(ang) * JUNGLE_WHEEL_RADIUS, 0.0)
		_move_body(b, pos, 0.0)

	if is_instance_valid(_jungle_bg_wheel):
		_jungle_bg_wheel.rotation.z = base_ang


# =============================================================================
# 5, 6 & 7. MAPAS TRANSFORMABLES AMPLIADOS (CUÁNTICO, TEMPLO, NAVE ESPACIAL)
# =============================================================================

func _init_quantum_stage() -> void:
	_morph_cycle_sec = 9.5
	_morph_warn_sec = 1.8
	_morph_trans_dur = 1.55
	_morph_timer = 5.0
	_morph_phase_names = [
		"PLANO ALFA — TRÍADA EXPANDIDA",
		"PLANO BETA — ABISMO CUÁNTICO",
		"PLANO GAMMA — ESCALERA DIMENSIONAL",
	]
	_morph_phase_color = Color(0.76, 0.42, 1.0, 1.0)

	_register_morph("QFloorLeft", [
		Vector3(-6.80, 0.0, 0.0),
		Vector3(-9.60, 0.45, 0.0),
		Vector3(-9.20, -0.55, 0.0),
	])
	_register_morph("QFloorCenter", [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 3.35, 0.0),
		Vector3(-2.40, 1.25, 0.0),
	])
	_register_morph("QFloorRight", [
		Vector3(6.80, 0.0, 0.0),
		Vector3(9.60, 0.45, 0.0),
		Vector3(4.80, 3.05, 0.0),
	])
	_register_morph("QPrismMidL", [
		Vector3(-5.80, 2.85, 0.0),
		Vector3(-4.90, 1.85, 0.0),
		Vector3(-6.80, 2.95, 0.0),
	])
	_register_morph("QPrismMidR", [
		Vector3(5.80, 2.85, 0.0),
		Vector3(4.90, 1.85, 0.0),
		Vector3(9.80, 4.85, 0.0),
	])
	_register_morph("QPrismHighL", [
		Vector3(-3.20, 5.35, 0.0),
		Vector3(-8.20, 4.45, 0.0),
		Vector3(-0.80, 5.15, 0.0),
	])
	_register_morph("QPrismHighR", [
		Vector3(3.20, 5.35, 0.0),
		Vector3(8.20, 4.45, 0.0),
		Vector3(4.60, -0.45, 0.0),
	])

	var bg := _arena.get_node_or_null("BackgroundFactory")
	if bg:
		for ch in bg.get_children():
			if ch is Node3D:
				if "Portal" in ch.name:
					_quantum_portal_ring = ch as Node3D
					_quantum_portal_base_scale = _quantum_portal_ring.scale
				elif "Prisma" in ch.name:
					_spin_props.append({"node": ch as Node3D, "speed": 0.42, "axis": "y"})
	_init_quantum_portal_fx()


func _init_quantum_portal_fx() -> void:
	if not _arena or not is_instance_valid(_quantum_portal_ring):
		return
	var bg := _arena.get_node_or_null("BackgroundFactory") as Node3D
	if not bg:
		return

	# 1. Vórtice espiral luminoso dentro del octágono del portal
	var vortex_shader := Shader.new()
	vortex_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform float u_open = 0.0;
uniform float u_spin = 0.0;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float ang = atan(uv.y, uv.x);

	float max_r = mix(0.24, 0.98, u_open);
	float rn = r / max(max_r, 0.001);

	float sw1 = max(0.5 + 0.5 * sin(ang * 5.0 - rn * 13.5 + u_spin * 2.4), 0.0001);
	float sw2 = max(0.5 + 0.5 * sin(ang * 3.0 + rn * 18.0 - u_spin * 3.2), 0.0001);
	float arms = pow(sw1, 2.0) * 0.78 + pow(sw2, 2.4) * 0.52;

	float ray_base = max(0.5 + 0.5 * sin(ang * 8.0 + u_spin * 1.9), 0.0001);
	float rays = pow(ray_base, 3.0) * smoothstep(0.96, 0.12, rn);

	float d_rim = (rn - 0.76) * 6.4;
	float rim = exp(-d_rim * d_rim) * (0.40 + 1.05 * u_open);
	float core = exp(-rn * rn * 7.2) * (0.32 + 1.25 * u_open);
	float mask = smoothstep(1.0, 0.70, rn) * smoothstep(1.0, 0.85, r);

	vec3 c_cyan = vec3(0.18, 0.96, 1.0);
	vec3 c_violet = vec3(0.68, 0.24, 1.0);
	vec3 c_magenta = vec3(1.0, 0.26, 0.88);
	vec3 c_white = vec3(0.92, 0.98, 1.0);

	vec3 col = mix(c_violet, c_cyan, sw1);
	col = mix(col, c_magenta, sw2 * sw2 * 0.55);
	col = col * (0.36 + arms * 1.45 + rays * 0.65 * u_open);
	col += c_cyan * rim * 1.25;
	col += c_white * core * 1.40;

	float vis = mix(0.16, 1.0, u_open);
	float alpha = clamp((arms * 0.65 + rim * 0.88 + core * 0.95 + rays * 0.36 * u_open) * mask * vis, 0.0, 1.0);

	ALBEDO = col * (1.25 + 1.65 * u_open);
	ALPHA = alpha;
}
"""
	_quantum_vortex_mat = ShaderMaterial.new()
	_quantum_vortex_mat.shader = vortex_shader
	_quantum_vortex_mat.set_shader_parameter("u_open", 0.0)
	_quantum_vortex_mat.set_shader_parameter("u_spin", 0.0)

	var vquad := QuadMesh.new()
	vquad.size = Vector2(12.8, 12.8)
	_quantum_vortex_mesh = MeshInstance3D.new()
	_quantum_vortex_mesh.name = "QuantumPortalVortex"
	_quantum_vortex_mesh.mesh = vquad
	_quantum_vortex_mesh.material_override = _quantum_vortex_mat
	_quantum_vortex_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quantum_vortex_mesh.position = _quantum_portal_ring.position + Vector3(0.0, 0.0, 0.35)
	bg.add_child(_quantum_vortex_mesh)

	# 2. Onda expansiva espiral que emerge del portal al cambiar la dimensión
	var shock_shader := Shader.new()
	shock_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform float u_progress = 0.0;
uniform float u_spin = 0.0;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float ang = atan(uv.y, uv.x);
	float ring_r = mix(0.14, 0.96, u_progress);
	float dr = (r - ring_r) * 13.5;
	float ring = exp(-dr * dr);
	float twist = 0.65 + 0.35 * sin(ang * 8.0 + u_spin * 2.6 - r * 10.0);
	float fade = sin(clamp(u_progress, 0.0, 1.0) * 3.14159265) * smoothstep(1.0, 0.85, r);
	vec3 col = mix(vec3(0.22, 0.96, 1.0), vec3(0.84, 0.34, 1.0), 0.5 + 0.5 * sin(ang * 4.0 + u_spin));
	ALBEDO = col * 2.2 * twist;
	ALPHA = clamp(ring * fade * twist, 0.0, 1.0);
}
"""
	_quantum_shock_mat = ShaderMaterial.new()
	_quantum_shock_mat.shader = shock_shader
	_quantum_shock_mat.set_shader_parameter("u_progress", 0.0)
	_quantum_shock_mat.set_shader_parameter("u_spin", 0.0)

	var squad := QuadMesh.new()
	squad.size = Vector2(18.5, 18.5)
	_quantum_shock_mesh = MeshInstance3D.new()
	_quantum_shock_mesh.name = "QuantumPortalShockwave"
	_quantum_shock_mesh.mesh = squad
	_quantum_shock_mesh.material_override = _quantum_shock_mat
	_quantum_shock_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quantum_shock_mesh.position = _quantum_portal_ring.position + Vector3(0.0, 0.0, 0.65)
	_quantum_shock_mesh.visible = false
	bg.add_child(_quantum_shock_mesh)

	# 3. Luces dinámicas que iluminan toda la sala al abrirse el portal cuántico
	_quantum_portal_light = OmniLight3D.new()
	_quantum_portal_light.name = "QuantumPortalLight"
	_quantum_portal_light.position = _quantum_portal_ring.position + Vector3(0.0, 0.0, 6.2)
	_quantum_portal_light.light_color = Color(0.28, 0.90, 1.0, 1.0)
	_quantum_portal_light.light_energy = 1.4
	_quantum_portal_light.light_volumetric_fog_energy = 2.4
	_quantum_portal_light.omni_range = 44.0
	_quantum_portal_light.omni_attenuation = 0.65
	bg.add_child(_quantum_portal_light)

	_quantum_room_light = OmniLight3D.new()
	_quantum_room_light.name = "QuantumRoomWashLight"
	_quantum_room_light.position = Vector3(0.0, 4.4, 7.2)
	_quantum_room_light.light_color = Color(0.56, 0.74, 1.0, 1.0)
	_quantum_room_light.light_energy = 0.0
	_quantum_room_light.light_volumetric_fog_energy = 0.95
	_quantum_room_light.omni_range = 40.0
	_quantum_room_light.omni_attenuation = 0.72
	bg.add_child(_quantum_room_light)

	var we := _arena.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we and we.environment:
		we.environment = we.environment.duplicate() as Environment
		_quantum_env = we.environment
		_quantum_base_amb_energy = _quantum_env.ambient_light_energy
		_quantum_base_amb_color = _quantum_env.ambient_light_color
		_quantum_base_fog_emission = _quantum_env.volumetric_fog_emission


func _tick_quantum_portal_fx(delta: float) -> void:
	if not is_instance_valid(_quantum_portal_ring):
		return

	var target_open: float = 0.0
	var target_spin: float = 0.50
	var flash_peak: float = 0.0

	if _morph_transitioning:
		target_open = 1.0
		target_spin = 13.5
		flash_peak = sin(clampf(_morph_trans_t, 0.0, 1.0) * PI)
	elif _morph_warned:
		var warn_frac: float = clampf(1.0 - (_morph_timer / maxf(_morph_warn_sec, 0.1)), 0.0, 1.0)
		target_open = lerpf(0.28, 0.90, warn_frac)
		target_spin = lerpf(2.8, 9.2, warn_frac)

	var open_rate: float = 4.2 if target_open > _quantum_portal_open else 1.65
	_quantum_portal_open = move_toward(_quantum_portal_open, target_open, open_rate * delta)
	var spin_rate: float = 9.0 if target_spin > _quantum_portal_spin_vel else 3.4
	_quantum_portal_spin_vel = move_toward(_quantum_portal_spin_vel, target_spin, spin_rate * delta)
	_quantum_portal_spin_phase += delta * _quantum_portal_spin_vel

	# Acelerar el giro del octágono trasero y expandirlo suavemente al abrirse el portal
	_quantum_portal_ring.rotate_z(delta * _quantum_portal_spin_vel)
	var ring_pulse: float = 1.0 + _quantum_portal_open * 0.14 + flash_peak * 0.08
	_quantum_portal_ring.scale = _quantum_portal_base_scale * ring_pulse

	if _quantum_vortex_mat:
		_quantum_vortex_mat.set_shader_parameter("u_open", clampf(_quantum_portal_open + flash_peak * 0.18, 0.0, 1.15))
		_quantum_vortex_mat.set_shader_parameter("u_spin", _quantum_portal_spin_phase)

	if is_instance_valid(_quantum_shock_mesh) and _quantum_shock_mat:
		if _quantum_shock_t < 1.0:
			_quantum_shock_t = minf(1.0, _quantum_shock_t + delta * 0.92)
			_quantum_shock_mesh.visible = true
			_quantum_shock_mesh.position = _quantum_portal_ring.position + Vector3(0.0, 0.0, 0.65 + _quantum_shock_t * 6.5)
			_quantum_shock_mat.set_shader_parameter("u_progress", _quantum_shock_t)
			_quantum_shock_mat.set_shader_parameter("u_spin", _quantum_portal_spin_phase)
		else:
			_quantum_shock_mesh.visible = false

	# Iluminar progresivamente toda la sala y la neblina cuántica creando una clara sensación de cambio
	var glow_lvl: float = clampf(_quantum_portal_open + flash_peak * 0.42, 0.0, 1.35)
	if is_instance_valid(_quantum_portal_light):
		_quantum_portal_light.light_energy = 1.4 + glow_lvl * 12.5
		_quantum_portal_light.light_color = Color(0.58, 0.34, 1.0, 1.0).lerp(Color(0.32, 0.96, 1.0, 1.0), clampf(glow_lvl * 0.85, 0.0, 1.0))
	if is_instance_valid(_quantum_room_light):
		_quantum_room_light.light_energy = glow_lvl * 5.8
		_quantum_room_light.light_color = Color(0.62, 0.46, 1.0, 1.0).lerp(Color(0.48, 0.92, 1.0, 1.0), clampf(glow_lvl * 0.78, 0.0, 1.0))
	if _quantum_env:
		_quantum_env.ambient_light_energy = _quantum_base_amb_energy + glow_lvl * 0.36
		_quantum_env.ambient_light_color = _quantum_base_amb_color.lerp(Color(0.54, 0.82, 1.0, 1.0), clampf(glow_lvl * 0.45, 0.0, 0.60))
		_quantum_env.volumetric_fog_emission = _quantum_base_fog_emission.lerp(Color(0.07, 0.14, 0.24, 1.0), clampf(glow_lvl * 0.68, 0.0, 0.85))


func _init_temple_stage() -> void:
	_rubble_scene = load("res://assets/models/roca_escombro.glb") as PackedScene
	_morph_cycle_sec = 9.8
	_morph_warn_sec = 1.9
	_morph_trans_dur = 1.70
	_morph_timer = 5.0
	_morph_phase_names = [
		"SANTUARIO RECONSTRUIDO",
		"¡COLAPSO CENTRAL! PILARES EMERGEN",
		"¡PIRÁMIDE DE LOS ANTIGUOS!",
	]
	_morph_phase_color = Color(1.0, 0.78, 0.22, 1.0)

	_register_morph("SlabLeft", [
		Vector3(-5.50, 0.0, 0.0),
		Vector3(-6.80, 0.35, 0.0),
		Vector3(-5.80, 0.0, 0.0),
	])
	_register_morph("SlabCenter", [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, -9.80, 0.0),
		Vector3(0.0, 2.35, 0.0),
	])
	_register_morph("SlabRight", [
		Vector3(5.50, 0.0, 0.0),
		Vector3(6.80, 0.35, 0.0),
		Vector3(5.80, 0.0, 0.0),
	])
	_register_morph("RuinPillarL", [
		Vector3(-10.80, 1.35, 0.0),
		Vector3(-10.80, 3.45, 0.0),
		Vector3(-11.20, -9.80, 0.0),
	])
	_register_morph("RuinPillarR", [
		Vector3(10.80, 1.35, 0.0),
		Vector3(10.80, 3.45, 0.0),
		Vector3(11.20, -9.80, 0.0),
	])
	_register_morph("SunAltarL", [
		Vector3(-4.90, 3.15, 0.0),
		Vector3(0.0, 2.45, 0.0),
		Vector3(-5.90, 4.15, 0.0),
	])
	_register_morph("SunAltarR", [
		Vector3(4.90, 3.15, 0.0),
		Vector3(0.0, 5.15, 0.0),
		Vector3(5.90, 4.15, 0.0),
	])


func _init_spaceship_stage() -> void:
	_morph_cycle_sec = 9.5
	_morph_warn_sec = 1.8
	_morph_trans_dur = 1.55
	_morph_timer = 5.0
	_morph_phase_names = [
		"MODO CRUCERO — CUBIERTA SELLADA",
		"¡COMPUERTA DE REACTOR ABIERTA!",
		"MODO ASALTO — ALAS DESPLEGADAS",
	]
	_morph_phase_color = Color(0.24, 0.88, 1.0, 1.0)

	_register_morph("HullWingL", [
		Vector3(-5.55, 0.0, 0.0),
		Vector3(-8.80, 0.35, 0.0),
		Vector3(-6.90, -0.35, 0.0),
	])
	_register_morph("HullWingR", [
		Vector3(5.55, 0.0, 0.0),
		Vector3(8.80, 0.35, 0.0),
		Vector3(6.90, -0.35, 0.0),
	])
	_register_morph("BlastDoorLow", [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 2.15, 0.0),
		Vector3(0.0, -0.35, 0.0),
	])
	_register_morph("BlastDoorHigh", [
		Vector3(0.0, 5.25, 0.0),
		Vector3(0.0, 5.45, 0.0),
		Vector3(0.0, 5.15, 0.0),
	])
	_register_morph("LaserWingL", [
		Vector3(-6.80, 2.75, 0.0),
		Vector3(-5.20, 3.45, 0.0),
		Vector3(-9.40, 2.45, 0.0),
	])
	_register_morph("LaserWingC", [
		Vector3(0.0, 2.65, 0.0),
		Vector3(0.0, -8.40, 0.0),
		Vector3(0.0, 2.55, 0.0),
	])
	_register_morph("LaserWingR", [
		Vector3(6.80, 2.75, 0.0),
		Vector3(5.20, 3.45, 0.0),
		Vector3(9.40, 2.45, 0.0),
	])

	var bg := _arena.get_node_or_null("BackgroundFactory")
	if bg:
		for sname in ["EscortShipMain", "EscortShipWing"]:
			var sh := bg.get_node_or_null(sname) as Node3D
			if sh:
				_escort_ships.append({
					"node": sh,
					"origin": sh.position,
					"phase": float(_escort_ships.size()) * 2.1,
					"speed": 0.46 + float(_escort_ships.size()) * 0.22,
				})


func _register_morph(node_name: String, targets: Array) -> void:
	var b := _geom.get_node_or_null(node_name) as AnimatableBody3D
	if not b or targets.is_empty():
		return
	var p0: Vector3 = targets[0]
	b.transform = Transform3D(Basis.IDENTITY, p0)
	_prepare_dynamic_body(b)
	_morph_nodes.append({
		"body": b,
		"targets": targets,
		"from_pos": p0,
		"base_pos": p0,
		"hover_phase": float(_morph_nodes.size()) * 1.15,
	})


func _spawn_rubble_burst(origin: Vector3, count: int) -> void:
	if not _geom:
		return
	for _i in range(count):
		var chunk: Node3D = null
		if _rubble_scene:
			chunk = _rubble_scene.instantiate() as Node3D
		else:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.45, 0.40, 0.42)
			mi.mesh = bm
			chunk = mi
		var sc: float = randf_range(0.45, 1.0)
		chunk.scale = Vector3(sc, sc, sc)
		chunk.position = origin + Vector3(randf_range(-1.8, 1.8), randf_range(-0.4, 0.5), randf_range(-0.6, 0.6))
		_geom.add_child(chunk)
		_rubble_chunks.append({
			"node": chunk,
			"vel": Vector3(randf_range(-3.6, 3.6), randf_range(2.8, 7.2), randf_range(-1.4, 1.4)),
			"rot_vel": Vector3(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0), randf_range(-5.0, 5.0)),
			"life": 0.0,
			"max_life": randf_range(1.1, 1.7),
		})


func _tick_rubble(delta: float) -> void:
	for i in range(_rubble_chunks.size() - 1, -1, -1):
		var rc: Dictionary = _rubble_chunks[i]
		var n: Node3D = rc["node"]
		rc["life"] = float(rc["life"]) + delta
		if not is_instance_valid(n) or float(rc["life"]) >= float(rc["max_life"]):
			if is_instance_valid(n):
				n.queue_free()
			_rubble_chunks.remove_at(i)
			continue
		var v: Vector3 = rc["vel"]
		v.y -= 18.0 * delta
		rc["vel"] = v
		n.position += v * delta
		var rv: Vector3 = rc["rot_vel"]
		n.rotation += rv * delta


func _clear_rubble() -> void:
	for rc in _rubble_chunks:
		var n: Node3D = rc["node"]
		if is_instance_valid(n):
			n.queue_free()
	_rubble_chunks.clear()


func _tick_morph_stage(delta: float) -> void:
	if theme_id == "quantum":
		_tick_quantum_portal_fx(delta)

	var spin_mult: float = 3.2 if _morph_transitioning else (1.8 if _morph_warned else 1.0)
	for sp in _spin_props:
		var n: Node3D = sp["node"]
		if is_instance_valid(n):
			if String(sp["axis"]) == "z":
				n.rotate_z(delta * float(sp["speed"]) * spin_mult)
			else:
				n.rotate_y(delta * float(sp["speed"]) * spin_mult)

	for es in _escort_ships:
		var sh: Node3D = es["node"]
		if is_instance_valid(sh):
			var o: Vector3 = es["origin"]
			var ph: float = float(es["phase"])
			var spd: float = float(es["speed"])
			sh.position = o + Vector3(sin(_t * spd * 0.75 + ph) * 5.2, sin(_t * spd * 1.4 + ph) * 1.0, cos(_t * spd * 0.55 + ph) * 1.2)
			sh.rotation.x = cos(_t * spd * 1.4 + ph) * 0.12
			sh.rotation.z = sin(_t * spd * 0.75 + ph) * 0.07

	if _arena and int(_arena.get("phase")) == 0:
		if theme_id in ["quantum", "spaceship"]:
			for item in _morph_nodes:
				var b: AnimatableBody3D = item["body"]
				var bp: Vector3 = item["base_pos"]
				var hp: float = float(item["hover_phase"])
				_move_body(b, bp + Vector3(0.0, sin(_t * 2.1 + hp) * 0.06, 0.0), 0.0)
		return

	if _morph_transitioning:
		_morph_trans_t += delta / maxf(_morph_trans_dur, 0.2)
		var u: float = clampf(_morph_trans_t, 0.0, 1.0)
		var ease_u: float = u * u * (3.0 - 2.0 * u)
		for item in _morph_nodes:
			var b: AnimatableBody3D = item["body"]
			var from_p: Vector3 = item["from_pos"]
			var to_p: Vector3 = (item["targets"] as Array)[_morph_phase]
			var next_p: Vector3 = from_p.lerp(to_p, ease_u)
			var tilt_z: float = 0.0
			if theme_id == "temple" and u < 0.92 and from_p.distance_to(to_p) > 2.0:
				next_p.x += randf_range(-0.05, 0.05)
				if to_p.y < from_p.y - 2.0:
					tilt_z = sin(u * PI) * 0.22
			_move_body(b, next_p, tilt_z)
		if u >= 1.0:
			_morph_transitioning = false
			_morph_warned = false
			_morph_timer = _morph_cycle_sec
			for item in _morph_nodes:
				var final_p: Vector3 = (item["targets"] as Array)[_morph_phase]
				_move_body(item["body"] as AnimatableBody3D, final_p, 0.0)
				item["base_pos"] = final_p
		return

	_morph_timer -= delta
	if _morph_timer <= _morph_warn_sec and not _morph_warned:
		_morph_warned = true
		var next_ph: int = (_morph_phase + 1) % _morph_phase_count
		var next_label: String = String(_morph_phase_names[next_ph]) if next_ph < _morph_phase_names.size() else "TRANSFORMACIÓN"
		AudioManager.play_sfx("charge_start", -2.0, 0.04)
		if _arena and _arena.has_method("_show_event_banner"):
			_arena.call("_show_event_banner", "⚠ TRANSFORMANDO: %s" % next_label, _morph_phase_color, 2.0)

	if _morph_warned:
		var next_ph: int = (_morph_phase + 1) % _morph_phase_count
		for item in _morph_nodes:
			var b: AnimatableBody3D = item["body"]
			var base_p: Vector3 = item["base_pos"]
			var target_p: Vector3 = (item["targets"] as Array)[next_ph]
			if base_p.distance_squared_to(target_p) > 0.08:
				var jitter := Vector3(randf_range(-0.07, 0.07), randf_range(-0.04, 0.04), 0.0)
				_move_body(b, base_p + jitter, 0.0)
		if _arena:
			_arena.set("shake_strength", maxf(float(_arena.get("shake_strength")), 0.06))
	elif theme_id in ["quantum", "spaceship"]:
		for item in _morph_nodes:
			var b: AnimatableBody3D = item["body"]
			var bp: Vector3 = item["base_pos"]
			var hp: float = float(item["hover_phase"])
			_move_body(b, bp + Vector3(0.0, sin(_t * 2.1 + hp) * 0.06, 0.0), 0.0)

	if _morph_timer <= 0.0:
		_morph_phase = (_morph_phase + 1) % _morph_phase_count
		_morph_transitioning = true
		_morph_trans_t = 0.0
		if is_instance_valid(EventManager):
			EventManager.emit_stage_phase_changed(theme_id, "phase_%d" % (_morph_phase + 1))
		if theme_id == "quantum":
			_quantum_shock_t = 0.0
		for item in _morph_nodes:
			var base_p: Vector3 = item["base_pos"]
			item["from_pos"] = base_p
			var to_p: Vector3 = (item["targets"] as Array)[_morph_phase]
			if theme_id == "temple" and base_p.distance_to(to_p) > 1.8:
				_spawn_rubble_burst(Vector3(base_p.x, maxf(base_p.y, 0.2), 0.0), 8)
		AudioManager.play_sfx("ko_blast" if theme_id == "temple" else "dash", -3.0, 0.06)
		if _arena:
			_arena.set("shake_strength", maxf(float(_arena.get("shake_strength")), 0.20))


# =============================================================================
# 8. ARENA TETRIS 3D (CAÍDA LENTA + HITBOX SÓLIDA COMPLETA + 6 PLANOS COHERENTES)
# =============================================================================

func _init_tetris_stage() -> void:
	_tetris_block_scene = load("res://assets/models/bloque_tetromino.glb") as PackedScene
	_tetris_root = Node3D.new()
	_tetris_root.name = "TetrisDynamicBoard"
	_geom.add_child(_tetris_root)
	_reset_tetris_board()


func _pick_next_tetris_blueprint() -> void:
	var count: int = TETRIS_ARENA_BLUEPRINTS.size()
	var nxt: int = randi() % count
	if nxt == _tetris_blueprint_idx and count > 1:
		nxt = (nxt + 1 + (randi() % (count - 1))) % count
	_tetris_blueprint_idx = nxt
	_tetris_piece_cursor = 0
	_tetris_holding_complete = false
	_tetris_hold_timer = 0.0


func _reset_tetris_board() -> void:
	if _tetris_root:
		for ch in _tetris_root.get_children():
			ch.queue_free()
	_tetris_grid.clear()
	for _r in range(TETRIS_ROWS):
		var row: Array = []
		for _c in range(TETRIS_COLS):
			row.append(null)
		_tetris_grid.append(row)
	_tetris_falling.clear()
	_tetris_ghost_nodes.clear()
	_tetris_clearing = false
	_tetris_clear_timer = 0.0
	_pick_next_tetris_blueprint()

	# Iniciar el tablero limpio para que ningún plano invada los spawns y el jugador vea armarse toda la arena pieza por pieza
	_tetris_piece_cursor = 0
	_tetris_spawn_cd = 0.25


func _tetris_cell_top_pos(col: int, row: int) -> Vector3:
	return Vector3(TETRIS_ORIGIN_X + float(col) * TETRIS_CELL, TETRIS_TOP_Y_BASE + float(row) * TETRIS_CELL, 0.0)


func _create_tetris_cell(col_color: Color, initial_pos: Vector3) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	# Hitbox sólida completa (capa 1): los jugadores chocan contra sus paredes laterales, base y superficie superior
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = Transform3D(Basis.IDENTITY, initial_pos)
	body.set_meta("tetris_color", col_color)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(TETRIS_CELL * 0.96, TETRIS_CELL * 0.96, 1.85)
	shape.shape = box
	shape.position = Vector3(0.0, -TETRIS_CELL * 0.5, 0.0)
	body.add_child(shape)

	if _tetris_block_scene:
		var vis := _tetris_block_scene.instantiate() as Node3D
		vis.scale = Vector3(1.08, 1.08, 1.0)
		vis.position = Vector3(0.0, -TETRIS_CELL * 0.5, 0.0)
		body.add_child(vis)
		_tint_tetris_mesh(vis, col_color, 1.85)
	else:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(TETRIS_CELL * 0.94, TETRIS_CELL * 0.94, 1.75)
		mi.mesh = bm
		mi.position = Vector3(0.0, -TETRIS_CELL * 0.5, 0.0)
		body.add_child(mi)
		_tint_tetris_mesh(mi, col_color, 1.85)

	_tetris_root.add_child(body)
	_prepare_dynamic_body(body)
	return body


func _tint_tetris_mesh(node: Node, col: Color, emission_energy: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			var m := StandardMaterial3D.new()
			m.albedo_color = col.lerp(Color.WHITE, 0.14)
			m.roughness = 0.28
			m.metallic = 0.24
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = emission_energy
			for i in range(mi.mesh.get_surface_count()):
				mi.set_surface_override_material(i, m)
	for ch in node.get_children():
		_tint_tetris_mesh(ch, col, emission_energy)


func _clear_ghost_preview() -> void:
	for g in _tetris_ghost_nodes:
		if is_instance_valid(g):
			g.queue_free()
	_tetris_ghost_nodes.clear()


func _spawn_next_blueprint_tetromino() -> void:
	_clear_ghost_preview()
	var bp: Dictionary = TETRIS_ARENA_BLUEPRINTS[_tetris_blueprint_idx]
	var pieces: Array = bp["pieces"]
	if _tetris_piece_cursor >= pieces.size():
		_tetris_holding_complete = true
		_tetris_hold_timer = 15.0
		if _arena and _arena.has_method("_show_event_banner"):
			_arena.call("_show_event_banner", "★ ARENA ARMADA: %s ★" % String(bp["name"]), C_CYAN, 1.6)
		return

	var p_def: Dictionary = pieces[_tetris_piece_cursor]
	_tetris_piece_cursor += 1
	var cells: Array = p_def["cells"]
	var col_color: Color = p_def["color"]

	var min_target_y: float = 999.0
	for cell_pair in cells:
		var ty: float = _tetris_cell_top_pos(int(cell_pair[0]), int(cell_pair[1])).y
		min_target_y = minf(min_target_y, ty)

	var drop_offset_y: float = maxf(6.8, 10.2 - min_target_y)
	var piece_cells: Array = []

	for cell_pair in cells:
		var gx: int = int(cell_pair[0])
		var gy: int = int(cell_pair[1])
		var target_pos: Vector3 = _tetris_cell_top_pos(gx, gy)
		var spawn_pos: Vector3 = target_pos + Vector3(0.0, drop_offset_y, 0.0)
		var body := _create_tetris_cell(col_color, spawn_pos)
		piece_cells.append({
			"body": body,
			"gx": gx,
			"gy": gy,
			"target_pos": target_pos,
		})

		# Silueta guía translúcida en el punto exacto donde aterrizará la pieza para anticipar su caída
		var ghost := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(TETRIS_CELL * 0.92, TETRIS_CELL * 0.92, 1.65)
		var gmat := StandardMaterial3D.new()
		gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.albedo_color = Color(col_color.r, col_color.g, col_color.b, 0.18)
		gmat.emission_enabled = true
		gmat.emission = col_color
		gmat.emission_energy_multiplier = 1.35
		gm.material = gmat
		ghost.mesh = gm
		ghost.position = target_pos + Vector3(0.0, -TETRIS_CELL * 0.5, 0.0)
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tetris_root.add_child(ghost)
		_tetris_ghost_nodes.append(ghost)

	_tetris_falling.append({
		"cells": piece_cells,
		"offset_y": drop_offset_y,
		"fall_speed": TETRIS_FALL_SPEED,
		"color": col_color,
	})


func _push_fighters_clear_of_falling_piece(piece_cells: Array, delta: float) -> void:
	if not get_tree():
		return
	var min_x: float = 999.0
	var max_x: float = -999.0
	for cell in piece_cells:
		var b: AnimatableBody3D = cell["body"]
		if is_instance_valid(b):
			min_x = minf(min_x, b.global_position.x - TETRIS_CELL * 0.5)
			max_x = maxf(max_x, b.global_position.x + TETRIS_CELL * 0.5)
	if min_x > max_x:
		return

	var fighters_list: Array = _fighters_cache if not _fighters_cache.is_empty() else get_tree().get_nodes_in_group("fighters")
	for fn in fighters_list:
		if not is_instance_valid(fn) or not (fn is CharacterBody3D) or not fn.visible:
			continue
		var f := fn as CharacterBody3D
		var fx: float = f.global_position.x
		var fy: float = f.global_position.y
		for cell in piece_cells:
			var b: AnimatableBody3D = cell["body"]
			if not is_instance_valid(b):
				continue
			var bx: float = b.global_position.x
			var by_top: float = b.global_position.y
			var by_bot: float = by_top - TETRIS_CELL
			# Si la base del bloque sólido desciende sobre la cabeza del luchador, deslizarlo hacia el borde libre
			if absf(fx - bx) < (TETRIS_CELL * 0.48 + 0.34) and fy < by_bot + 0.15 and (fy + 1.28) > (by_bot - 0.14):
				var left_exit: float = min_x - 0.38
				var right_exit: float = max_x + 0.38
				var choose_right: bool = (absf(right_exit - fx) < absf(left_exit - fx))
				if left_exit < -8.0:
					choose_right = true
				elif right_exit > 8.0:
					choose_right = false
				var target_x: float = right_exit if choose_right else left_exit
				var dir_s: float = 1.0 if choose_right else -1.0
				f.global_position.x = move_toward(fx, target_x, maxf(10.5 * delta, 0.16))
				f.velocity.x = dir_s * maxf(absf(f.velocity.x), 4.2)
				break


func _tick_tetris(delta: float) -> void:
	if _arena and int(_arena.get("phase")) == 0:
		return

	# 1. Limpieza completa del tablero antes de armar el siguiente plano de arena
	if _tetris_clearing:
		_tetris_clear_timer -= delta
		var flash_white: bool = int(_tetris_clear_timer * 14.0) % 2 == 0
		for r in range(TETRIS_ROWS):
			for c in range(TETRIS_COLS):
				var b = _tetris_grid[r][c]
				if is_instance_valid(b):
					var base_c: Color = (b as Node).get_meta("tetris_color", C_CYAN)
					_tint_tetris_mesh(b, Color.WHITE if flash_white else base_c, 3.6 if flash_white else 1.85)
		if _tetris_clear_timer <= 0.0:
			_finish_blueprint_reset()
		return

	# 2. Pieza descendiendo lentamente con hitbox sólida completa
	if not _tetris_falling.is_empty():
		var piece: Dictionary = _tetris_falling[0]
		var spd: float = float(piece["fall_speed"])
		var next_offset: float = maxf(0.0, float(piece["offset_y"]) - spd * delta)
		piece["offset_y"] = next_offset
		for cell in piece["cells"]:
			var b: AnimatableBody3D = cell["body"]
			var tgt: Vector3 = cell["target_pos"]
			_move_body(b, tgt + Vector3(0.0, next_offset, 0.0), 0.0)

		_push_fighters_clear_of_falling_piece(piece["cells"], delta)

		if next_offset <= 0.002:
			_clear_ghost_preview()
			for cell in piece["cells"]:
				var b: AnimatableBody3D = cell["body"]
				var gx: int = int(cell["gx"])
				var gy: int = int(cell["gy"])
				_move_body(b, cell["target_pos"], 0.0)
				if gy >= 0 and gy < TETRIS_ROWS and gx >= 0 and gx < TETRIS_COLS:
					if is_instance_valid(_tetris_grid[gy][gx]):
						(_tetris_grid[gy][gx] as Node).queue_free()
					_tetris_grid[gy][gx] = b
				else:
					b.queue_free()
			_tetris_falling.clear()
			AudioManager.play_sfx("hit_light", -3.5, 0.05)
			if _arena:
				_arena.set("shake_strength", maxf(float(_arena.get("shake_strength")), 0.06))
			_tetris_spawn_cd = 1.65
		_rescue_keycard_from_tetris_blocks()
		return

	# 3. Cuando el plano coherente ya quedó armado, mantener la arena estable 15s antes de cambiar a otro plano
	if _tetris_holding_complete:
		_tetris_hold_timer -= delta
		if _tetris_hold_timer <= 0.0:
			_tetris_holding_complete = false
			_tetris_clearing = true
			_tetris_clear_timer = 0.75
			AudioManager.play_sfx("keycard_pickup", -1.5, 0.04)
			if _arena and _arena.has_method("_show_event_banner"):
				_arena.call("_show_event_banner", "★ ¡TETRIS: NUEVA ARENA EN CONSTRUCCIÓN! ★", C_GOLD, 1.6)
		return

	# 4. Soltar la siguiente pieza del plano actual
	_tetris_spawn_cd -= delta
	if _tetris_spawn_cd <= 0.0:
		_spawn_next_blueprint_tetromino()


func _finish_blueprint_reset() -> void:
	_clear_ghost_preview()
	for r in range(TETRIS_ROWS):
		for c in range(TETRIS_COLS):
			var b = _tetris_grid[r][c]
			if is_instance_valid(b):
				(b as Node).queue_free()
			_tetris_grid[r][c] = null
	_tetris_clearing = false
	_pick_next_tetris_blueprint()
	_tetris_spawn_cd = 0.70
	AudioManager.play_sfx("ko_blast", -6.0, 0.06)


func _rescue_keycard_from_tetris_blocks() -> void:
	if not _arena or not _tetris_root:
		return
	var kc := _arena.get_node_or_null("MasterKeycard3D") as MasterKeycard3D
	if not is_instance_valid(kc) or kc.state != MasterKeycard3D.CardState.LOOSE:
		return

	var kx: float = kc.global_position.x
	var ky: float = kc.global_position.y
	var buried: bool = false
	var highest_block: AnimatableBody3D = null
	var highest_top_y: float = -999.0

	for ch in _tetris_root.get_children():
		if not (ch is AnimatableBody3D) or not is_instance_valid(ch):
			continue
		var b := ch as AnimatableBody3D
		var bx: float = b.global_position.x
		var by: float = b.global_position.y
		if absf(kx - bx) <= TETRIS_CELL * 0.54:
			if by > highest_top_y:
				highest_top_y = by
				highest_block = b
			if ky > by - TETRIS_CELL + 0.04 and ky < by + 0.14:
				buried = true

	if buried and is_instance_valid(highest_block):
		var safe_x: float = clampf(kx, highest_block.global_position.x - 0.36, highest_block.global_position.x + 0.36)
		kc.attach_to_platform_surface(highest_block, Vector3(safe_x, highest_top_y, 0.0))

extends Node3D
class_name VFXPoolManager3D

## VFXPoolManager3D — Gestor de Object Pooling para Partículas de Impacto y Estelas de Slide Dash.
## Suscrito de forma desacoplada a EventManager para disparar VFX reciclados sin instanciar/destruir nodos
## en caliente (cero queue_free durante el combate a 60 FPS).

var spark_pool: ObjectPool3D
var ghost_pool: ObjectPool3D

var _spark_states: Dictionary = {}   # instance_id -> {node, age, dur, base_scale, vel}
var _ghost_states: Dictionary = {}   # instance_id -> {node, age, dur, base_alpha}


func setup() -> void:
	name = "VFXPoolManager3D"

	spark_pool = ObjectPool3D.new()
	add_child(spark_pool)
	spark_pool.initialize("HitSparks", 20, _build_spark_node, 36, true)

	ghost_pool = ObjectPool3D.new()
	add_child(ghost_pool)
	ghost_pool.initialize("DashGhosts", 18, _build_ghost_node, 30, true)

	_connect_events()


func _connect_events() -> void:
	if not is_instance_valid(EventManager):
		return
	if not EventManager.fighter_hit.is_connected(_on_fighter_hit):
		EventManager.fighter_hit.connect(_on_fighter_hit)
	if not EventManager.fighter_parried.is_connected(_on_fighter_parried):
		EventManager.fighter_parried.connect(_on_fighter_parried)
	if not EventManager.fighter_shield_broken.is_connected(_on_shield_broken):
		EventManager.fighter_shield_broken.connect(_on_shield_broken)
	if not EventManager.fighter_ko.is_connected(_on_fighter_ko):
		EventManager.fighter_ko.connect(_on_fighter_ko)


func _exit_tree() -> void:
	if not is_instance_valid(EventManager):
		return
	if EventManager.fighter_hit.is_connected(_on_fighter_hit):
		EventManager.fighter_hit.disconnect(_on_fighter_hit)
	if EventManager.fighter_parried.is_connected(_on_fighter_parried):
		EventManager.fighter_parried.disconnect(_on_fighter_parried)
	if EventManager.fighter_shield_broken.is_connected(_on_shield_broken):
		EventManager.fighter_shield_broken.disconnect(_on_shield_broken)
	if EventManager.fighter_ko.is_connected(_on_fighter_ko):
		EventManager.fighter_ko.disconnect(_on_fighter_ko)


# =============================================================================
# FÁBRICAS DE NODOS DEL POOL (EJECUTADAS UNA SOLA VEZ AL INICIAR LA ARENA)
# =============================================================================

func _build_spark_node() -> Node3D:
	var mi := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.14
	sphere.height = 0.28
	sphere.radial_segments = 8
	sphere.rings = 4
	mi.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.92, 0.45, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.30, 1.0)
	mat.emission_energy_multiplier = 2.6
	mi.material_override = mat
	return mi


func _build_ghost_node() -> Node3D:
	var sp := Sprite3D.new()
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = false
	return sp


# =============================================================================
# APIS PÚBLICAS DE DISPARO DESDE EL POOL
# =============================================================================

func spawn_hit_burst(world_pos: Vector3, tint: Color, count: int = 4, heavy: bool = false) -> void:
	if not is_instance_valid(spark_pool):
		return
	for i in range(count):
		var node := spark_pool.acquire() as MeshInstance3D
		if node == null:
			break
		node.global_position = Vector3(world_pos.x, world_pos.y, 0.18)
		var base_s := randf_range(0.85, 1.45) if heavy else randf_range(0.55, 0.95)
		node.scale = Vector3.ONE * base_s
		var mat := node.material_override as StandardMaterial3D
		if mat:
			mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.95)
			mat.emission = tint
		var angle := (TAU / float(maxi(count, 1))) * float(i) + randf_range(-0.35, 0.35)
		var spd := randf_range(4.2, 7.8) if heavy else randf_range(2.6, 5.2)
		_spark_states[node.get_instance_id()] = {
			"node": node,
			"age": 0.0,
			"dur": randf_range(0.18, 0.28),
			"base_scale": base_s,
			"vel": Vector3(cos(angle) * spd, sin(angle) * spd, 0.0),
		}


func spawn_dash_ghost(tex: Texture2D, pixel_size: float, flip_h: bool, tint: Color, world_pos: Vector3) -> void:
	if not is_instance_valid(ghost_pool) or tex == null:
		return
	var ghost := ghost_pool.acquire() as Sprite3D
	if ghost == null:
		return
	ghost.texture = tex
	ghost.pixel_size = pixel_size
	ghost.flip_h = flip_h
	ghost.modulate = Color(tint.r, tint.g, tint.b, 0.65)
	ghost.global_position = Vector3(world_pos.x, world_pos.y, -0.05)
	_ghost_states[ghost.get_instance_id()] = {
		"node": ghost,
		"age": 0.0,
		"dur": 0.18,
		"base_alpha": 0.65,
	}


func reset_all_pools() -> void:
	_spark_states.clear()
	_ghost_states.clear()
	if is_instance_valid(spark_pool):
		spark_pool.release_all()
	if is_instance_valid(ghost_pool):
		ghost_pool.release_all()


func get_all_pool_metrics() -> Dictionary:
	return {
		"hit_sparks": spark_pool.get_metrics() if is_instance_valid(spark_pool) else {},
		"dash_ghosts": ghost_pool.get_metrics() if is_instance_valid(ghost_pool) else {},
	}


# =============================================================================
# ACTUALIZACIÓN FRAME A FRAME (SIN INSTANCIAR NI LIBERAR MEMORIA)
# =============================================================================

func _process(delta: float) -> void:
	# 1. Chispas de impacto
	var done_sparks: Array = []
	for id in _spark_states.keys():
		var st: Dictionary = _spark_states[id]
		var node := st["node"] as MeshInstance3D
		st["age"] = float(st["age"]) + delta
		var t: float = clampf(float(st["age"]) / float(st["dur"]), 0.0, 1.0)
		if t >= 1.0 or not is_instance_valid(node):
			done_sparks.append(id)
			if is_instance_valid(node):
				spark_pool.release(node)
			continue
		node.global_position += (st["vel"] as Vector3) * delta
		st["vel"] = (st["vel"] as Vector3) * maxf(0.0, 1.0 - delta * 6.5)
		var sc: float = lerpf(float(st["base_scale"]), 0.08, t)
		node.scale = Vector3.ONE * sc
		var mat := node.material_override as StandardMaterial3D
		if mat:
			mat.albedo_color.a = 1.0 - t
	for id in done_sparks:
		_spark_states.erase(id)

	# 2. Estelas fantasma de Slide Dash
	var done_ghosts: Array = []
	for id in _ghost_states.keys():
		var st: Dictionary = _ghost_states[id]
		var node := st["node"] as Sprite3D
		st["age"] = float(st["age"]) + delta
		var t: float = clampf(float(st["age"]) / float(st["dur"]), 0.0, 1.0)
		if t >= 1.0 or not is_instance_valid(node):
			done_ghosts.append(id)
			if is_instance_valid(node):
				ghost_pool.release(node)
			continue
		node.modulate.a = lerpf(float(st["base_alpha"]), 0.0, t)
	for id in done_ghosts:
		_ghost_states.erase(id)


# =============================================================================
# RECEPTORES DE EVENTOS DESACOPLADOS (EVENTMANAGER)
# =============================================================================

func _on_fighter_hit(_attacker: Node, _target: Node, _damage_pct: float, is_heavy: bool, _charge_ratio: float, world_pos: Vector3) -> void:
	var tint := Color(1.0, 0.78, 0.16, 1.0) if is_heavy else Color(0.28, 0.95, 1.0, 1.0)
	spawn_hit_burst(world_pos + Vector3(0.0, 0.65, 0.0), tint, 6 if is_heavy else 3, is_heavy)


func _on_fighter_parried(_defender: Node, _attacker: Node, world_pos: Vector3) -> void:
	# Triple estallido cian + dorado + núcleo blanco para feedback impactante de Parry Perfecto
	spawn_hit_burst(world_pos, Color(0.32, 0.98, 1.0, 1.0), 12, true)
	spawn_hit_burst(world_pos + Vector3(0.0, 0.06, 0.0), Color(1.0, 0.92, 0.35, 1.0), 9, true)
	spawn_hit_burst(world_pos + Vector3(0.0, 0.35, 0.0), Color(1.0, 1.0, 1.0, 1.0), 5, true)


func _on_shield_broken(_fighter: Node, world_pos: Vector3) -> void:
	spawn_hit_burst(world_pos + Vector3(0.0, 0.75, 0.0), Color(1.0, 0.45, 0.12, 1.0), 8, true)


func _on_fighter_ko(fighter: Node, world_pos: Vector3) -> void:
	var col := Color(1.0, 0.35, 0.25, 1.0)
	if is_instance_valid(fighter):
		var tc: Variant = fighter.get("team_color")
		if tc is Color:
			col = tc
	spawn_hit_burst(world_pos, col, 6, true)

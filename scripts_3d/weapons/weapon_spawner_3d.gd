extends Node3D
class_name WeaponSpawner3D

## Controlador de generación aleatoria de armamento en arenas (Fase 3):
## - Cada 10s (primer drop a los 6s) busca una plataforma válida con raycast vertical.
## - Garantiza caída sobre plataforma real (incluidas plataformas móviles AnimatableBody3D).
## - Administra cajas activas (máx. 2), proyectiles de plasma y granadas plantadas.

var _initial_delay: float = float(CombatTuning.WEAPONS["spawner"]["initial_delay"])
var _spawn_interval: float = float(CombatTuning.WEAPONS["spawner"]["spawn_interval"])
var _max_active_crates: int = int(CombatTuning.WEAPONS["spawner"]["max_active_crates"])

var spawning_enabled: bool = false
var _spawn_timer: float = float(CombatTuning.WEAPONS["spawner"]["initial_delay"])
var _ko_min: Vector2 = Vector2(-16.0, -4.0)
var _ko_max: Vector2 = Vector2(16.0, 14.0)
var _drop_top_y: float = 9.5

var _crates_root: Node3D = null
var _projectiles_root: Node3D = null
var _grenades_root: Node3D = null
var active_crates: Array[Node] = []
var _fighters_cache: Array = []


func _ready() -> void:
	_crates_root = Node3D.new()
	_crates_root.name = "Crates"
	add_child(_crates_root)

	_projectiles_root = Node3D.new()
	_projectiles_root.name = "Projectiles"
	add_child(_projectiles_root)

	_grenades_root = Node3D.new()
	_grenades_root.name = "Grenades"
	add_child(_grenades_root)


func configure_bounds(ko_min: Vector2, ko_max: Vector2, drop_y: float) -> void:
	_ko_min = ko_min
	_ko_max = ko_max
	_drop_top_y = drop_y


func set_spawning_active(active: bool) -> void:
	spawning_enabled = active


func set_fighters_cache(fighters_list: Array) -> void:
	_fighters_cache = fighters_list


func clear_all() -> void:
	_spawn_timer = _initial_delay
	active_crates.clear()
	for root in [_crates_root, _projectiles_root, _grenades_root]:
		if not is_instance_valid(root):
			continue
		for ch in root.get_children():
			ch.queue_free()


func _physics_process(delta: float) -> void:
	if not spawning_enabled or not GameConfig.weapons_enabled:
		return
	var active_count: int = 0
	for i in range(active_crates.size() - 1, -1, -1):
		var c: Node = active_crates[i]
		if not is_instance_valid(c) or c.is_queued_for_deletion():
			active_crates.remove_at(i)
		else:
			active_count += 1
	if active_count >= _max_active_crates:
		return

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		if _try_spawn_random_crate():
			_spawn_timer = _spawn_interval
		else:
			_spawn_timer = 1.5


func _try_spawn_random_crate() -> bool:
	var target: Dictionary = _find_valid_platform_spot()
	if not bool(target.get("ok", false)):
		return false

	var wid: String = GameConfig.pick_random_weapon_id()
	var crate := SupplyCrate3D.new()
	_crates_root.add_child(crate)
	active_crates.append(crate)
	crate.tree_exiting.connect(func() -> void: active_crates.erase(crate))
	var surf: Vector3 = target["surface_pos"]
	var start_pos := Vector3(surf.x, _drop_top_y, 0.0)
	var body: CollisionObject3D = target.get("body", null) as CollisionObject3D
	var local_surf: Vector3 = target.get("local_surface", Vector3.ZERO)
	crate.setup(wid, start_pos, body, local_surf, _ko_min.y + 1.2)
	if is_instance_valid(EventManager):
		EventManager.emit_weapon_crate_spawned(crate, wid, surf)
	return true


func _find_valid_platform_spot() -> Dictionary:
	var world := get_world_3d()
	if not world:
		return {"ok": false}
	var space := world.direct_space_state
	if not space:
		return {"ok": false}

	var x_min: float = _ko_min.x + 2.8
	var x_max: float = _ko_max.x - 2.8
	var min_safe_y: float = _ko_min.y + 1.4
	var candidates: Array[Dictionary] = []

	for _i in range(28):
		var rx: float = randf_range(x_min, x_max)
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(rx, _drop_top_y - 0.5, 0.0),
			Vector3(rx, min_safe_y, 0.0)
		)
		q.collision_mask = 3 # Plataformas estáticas (1) y pasarelas/móviles (2)
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit.get("normal", Vector3.ZERO)
		if normal.y < 0.72:
			continue
		var pos: Vector3 = hit.get("position", Vector3.ZERO)
		if pos.y < min_safe_y or pos.y > _drop_top_y - 2.0:
			continue
		# Verificar margen horizontal mínimo sobre la misma plataforma para no caer en borde extremo
		var q_left := PhysicsRayQueryParameters3D.create(Vector3(pos.x - 0.42, pos.y + 0.5, 0.0), Vector3(pos.x - 0.42, pos.y - 0.45, 0.0))
		q_left.collision_mask = 3
		var q_right := PhysicsRayQueryParameters3D.create(Vector3(pos.x + 0.42, pos.y + 0.5, 0.0), Vector3(pos.x + 0.42, pos.y - 0.45, 0.0))
		q_right.collision_mask = 3
		if space.intersect_ray(q_left).is_empty() or space.intersect_ray(q_right).is_empty():
			continue

		# Evitar amontonamiento sobre cajas existentes
		var too_close: bool = false
		if is_instance_valid(_crates_root):
			for ch in _crates_root.get_children():
				if ch is Node3D and not ch.is_queued_for_deletion():
					if absf((ch as Node3D).global_position.x - pos.x) < 2.2:
						too_close = true
						break
		if too_close:
			continue

		var collider: Object = hit.get("collider", null)
		var col_body: CollisionObject3D = collider as CollisionObject3D
		var local_surf: Vector3 = col_body.to_local(pos) if is_instance_valid(col_body) else Vector3.ZERO
		candidates.append({
			"ok": true,
			"surface_pos": Vector3(pos.x, pos.y, 0.0),
			"body": col_body,
			"local_surface": local_surf,
		})

	if candidates.is_empty():
		return {"ok": false}
	return candidates[randi() % candidates.size()]


func spawn_plasma_projectile(owner_fighter: Node, owner_team: String, muzzle_pos: Vector3, dir_x: int, mode_id: String) -> void:
	if not is_instance_valid(_projectiles_root):
		return
	var proj := PlasmaProjectile3D.new()
	_projectiles_root.add_child(proj)
	proj.setup(owner_fighter, owner_team, muzzle_pos, dir_x, mode_id)


func spawn_planted_grenade(owner_fighter: Node, owner_team: String, drop_origin: Vector3) -> void:
	if not is_instance_valid(_grenades_root):
		return
	var world := get_world_3d()
	var hit: Dictionary = {}
	if world and world.direct_space_state:
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(drop_origin.x, drop_origin.y + 0.75, 0.0),
			Vector3(drop_origin.x, drop_origin.y - 2.4, 0.0)
		)
		q.collision_mask = 3
		hit = world.direct_space_state.intersect_ray(q)

	var place_pos := Vector3(drop_origin.x, drop_origin.y, 0.0)
	var col_body: CollisionObject3D = null
	if not hit.is_empty():
		place_pos = Vector3(hit["position"].x, hit["position"].y, 0.0)
		col_body = hit.get("collider", null) as CollisionObject3D

	var g_cfg: Dictionary = GameConfig.get_weapon("grenade")
	var gren := PlantedGrenade3D.new()
	_grenades_root.add_child(gren)
	gren.set_fighters_cache(_fighters_cache)
	gren.setup(
		owner_fighter,
		owner_team,
		place_pos,
		col_body,
		float(g_cfg.get("blast_radius", 1.0)),
		float(g_cfg.get("fuse_time", 2.4))
	)

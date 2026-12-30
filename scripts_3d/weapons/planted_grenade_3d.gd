extends Node3D
class_name PlantedGrenade3D

## Granada plantada en plataforma (Fase 3):
## - Se adhiere a la plataforma donde se planta (incluso plataformas móviles AnimatableBody3D).
## - Rango de explosión de 1.0 metro; si alcanza a un rival lo lanza a una distancia media.
## - Muestra animación de bomba armada/alerta y explosión pixel art de 4 cuadros estilo Metal Slug.

enum GrenadeState { ARMED, EXPLODING }

var owner_fighter: Node = null
var owner_team: String = ""
var blast_radius: float = float(CombatTuning.WEAPONS["grenade"]["blast_radius"])
var fuse_duration: float = float(CombatTuning.WEAPONS["grenade"]["fuse_duration"])

var _state: GrenadeState = GrenadeState.ARMED
var _elapsed: float = 0.0
var _arm_delay: float = float(CombatTuning.WEAPONS["grenade"]["arm_delay"])
var _riding_platform: AnimatableBody3D = null
var _riding_local_pos: Vector3 = Vector3.ZERO

var _sprite: AnimatedSprite3D = null
var _ring_mesh: MeshInstance3D = null
var _light: OmniLight3D = null
var _fighters_cache: Array = []


func set_fighters_cache(fighters_list: Array) -> void:
	_fighters_cache = fighters_list


func _get_fighters() -> Array:
	if not _fighters_cache.is_empty():
		return _fighters_cache
	if get_tree():
		return get_tree().get_nodes_in_group("fighters")
	return []


func setup(p_owner: Node, p_team: String, p_world_pos: Vector3, p_platform: CollisionObject3D, p_radius: float = 1.0, p_fuse: float = 2.4) -> void:
	owner_fighter = p_owner
	owner_team = p_team
	blast_radius = p_radius
	fuse_duration = p_fuse
	global_position = Vector3(p_world_pos.x, p_world_pos.y, 0.0)
	if is_instance_valid(p_platform) and p_platform is AnimatableBody3D:
		_riding_platform = p_platform as AnimatableBody3D
		_riding_local_pos = _riding_platform.to_local(global_position)
	_build_visuals()


func _ready() -> void:
	pass


func _build_visuals() -> void:
	if _sprite != null:
		return

	_sprite = AnimatedSprite3D.new()
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.shaded = false
	_sprite.pixel_size = 0.013
	_sprite.position = Vector3(0.0, 0.36, 0.04)

	var sf := SpriteFrames.new()
	sf.add_animation(&"idle")
	sf.set_animation_loop(&"idle", true)
	sf.set_animation_speed(&"idle", 4.0)
	var t0 := load("res://assets/weapons/vfx/grenade_planted_0.png") as Texture2D
	var t1 := load("res://assets/weapons/vfx/grenade_planted_1.png") as Texture2D
	if t0:
		sf.add_frame(&"idle", t0)
	if t1:
		sf.add_frame(&"idle", t1)

	sf.add_animation(&"explode")
	sf.set_animation_loop(&"explode", false)
	sf.set_animation_speed(&"explode", 14.0)
	for i in range(4):
		var ex := load("res://assets/weapons/vfx/grenade_explosion_%d.png" % i) as Texture2D
		if ex:
			sf.add_frame(&"explode", ex)

	_sprite.sprite_frames = sf
	_sprite.animation_finished.connect(_on_anim_finished)
	_sprite.play(&"idle")
	add_child(_sprite)

	# Indicador sutil en el suelo del radio real de explosión (1.0 m)
	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(blast_radius - 0.05, 0.5)
	torus.outer_radius = blast_radius
	torus.rings = 18
	torus.ring_segments = 6
	_ring_mesh.mesh = torus
	_ring_mesh.scale = Vector3(1.0, 0.12, 1.0)
	_ring_mesh.position = Vector3(0.0, 0.03, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(1.0, 0.34, 0.18, 0.42)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.28, 0.14, 1.0)
	rmat.emission_energy_multiplier = 2.0
	_ring_mesh.material_override = rmat
	add_child(_ring_mesh)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 0.36, 0.35)
	_light.light_color = Color(1.0, 0.32, 0.18, 1.0)
	_light.light_energy = 1.4
	_light.omni_range = 2.6
	add_child(_light)


func _physics_process(delta: float) -> void:
	if is_instance_valid(_riding_platform):
		var p := _riding_platform.to_global(_riding_local_pos)
		global_position = Vector3(p.x, p.y, 0.0)

	if _state == GrenadeState.EXPLODING:
		_elapsed += delta
		if _light:
			_light.light_energy = lerpf(4.8, 0.0, clampf(_elapsed / 0.30, 0.0, 1.0))
		if _elapsed >= 0.42:
			queue_free()
		return

	_elapsed += delta
	# Acelerar parpadeo conforme se acerca a detonar
	if _sprite:
		_sprite.speed_scale = 1.0 + clampf(_elapsed / fuse_duration, 0.0, 1.0) * 2.5
	if _ring_mesh and _ring_mesh.material_override is StandardMaterial3D:
		var m := _ring_mesh.material_override as StandardMaterial3D
		m.albedo_color.a = 0.28 + 0.30 * absf(sin(_elapsed * 10.0))

	if _elapsed >= fuse_duration:
		_detonate()
		return

	if _elapsed >= _arm_delay:
		for body in _get_fighters():
			if not is_instance_valid(body) or not (body is PlayerFighter3D):
				continue
			var f := body as PlayerFighter3D
			if not f.visible or f.is_ko_waiting or f.team == owner_team:
				continue
			var dist := (f.global_position + Vector3(0.0, 0.55, 0.0)).distance_to(global_position + Vector3(0.0, 0.25, 0.0))
			if dist <= blast_radius * float(CombatTuning.WEAPONS["grenade"]["trigger_radius_mult"]):
				_detonate()
				return


func _detonate() -> void:
	if _state == GrenadeState.EXPLODING:
		return
	_state = GrenadeState.EXPLODING
	_elapsed = 0.0

	if _ring_mesh:
		_ring_mesh.visible = false
	if _sprite:
		_sprite.speed_scale = 1.0
		_sprite.pixel_size = 0.023
		_sprite.position = Vector3(0.0, 0.85, 0.08)
		_sprite.play(&"explode")
	if _light:
		_light.light_color = Color(1.0, 0.68, 0.22, 1.0)
		_light.light_energy = 4.8
		_light.omni_range = 4.2

	AudioManager.play_sfx("ko_blast", -3.5, 0.10)
	if is_instance_valid(EventManager):
		EventManager.emit_grenade_detonated(owner_fighter, global_position, blast_radius)

	var g_tun: Dictionary = CombatTuning.WEAPONS["grenade"]
	var g_tol: float = float(g_tun["hit_capsule_tolerance"])
	var g_dmg: float = float(g_tun["damage"])
	var g_base_kb: float = float(g_tun["base_kb"])
	var g_kb_scale: float = float(g_tun["kb_scaling"])
	var g_kb_y: float = float(g_tun["kb_angle_y"])
	var g_shield_mult: float = float(g_tun["shield_mult"])
	for body in _get_fighters():
		if not is_instance_valid(body) or not (body is PlayerFighter3D):
			continue
		var target := body as PlayerFighter3D
		if not target.visible or target.is_ko_waiting or target.team == owner_team:
			continue
		var center := target.global_position + Vector3(0.0, 0.55, 0.0)
		var delta_vec := center - (global_position + Vector3(0.0, 0.25, 0.0))
		delta_vec.z = 0.0
		# Chequeo estricto de radio de explosión de 1.0 m (+ tolerancia de cápsula del luchador)
		if delta_vec.length() <= blast_radius + g_tol:
			var push_x: float = signf(delta_vec.x)
			if absf(delta_vec.x) < 0.12:
				push_x = 1.0 if randf() >= 0.5 else -1.0
			var kb_dir := Vector3(push_x, g_kb_y, 0.0).normalized()
			var mult: float = float(owner_fighter.power_mult) if is_instance_valid(owner_fighter) and "power_mult" in owner_fighter else 1.0
			var connected: bool = target.apply_hit(
				g_dmg * mult,
				kb_dir,
				g_base_kb * mult,
				g_kb_scale * mult,
				true,
				owner_fighter,
				g_shield_mult
			)
			if connected and is_instance_valid(EventManager):
				EventManager.emit_fighter_hit(owner_fighter, target, g_dmg * mult, true, 0.6, target.global_position)


func _on_anim_finished() -> void:
	if _state == GrenadeState.EXPLODING:
		queue_free()

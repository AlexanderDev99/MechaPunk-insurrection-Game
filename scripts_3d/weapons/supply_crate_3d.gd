extends CharacterBody3D
class_name SupplyCrate3D

## Caja de suministros estilo Metal Slug (W: Rifle Plasma, H: Martillo, G: Granada)
## - Cae desde el cielo con partículas de velocidad hacia abajo sobre una plataforma válida.
## - Solo se puede recoger al aterrizar sobre una superficie (PickupArea apagada durante la caída).
## - Si cae sobre plataforma móvil (AnimatableBody3D), se ancla a ella y se mueve con el escenario.

enum CrateState { FALLING, LANDED, OPENING }

var weapon_id: String = "plasma_rifle"
var state: CrateState = CrateState.FALLING

var _target_body: CollisionObject3D = null
var _target_local_surface: Vector3 = Vector3.ZERO
var _riding_platform: AnimatableBody3D = null
var _riding_local_pos: Vector3 = Vector3.ZERO
var _min_safe_y: float = -3.0
var _fall_speed: float = float(CombatTuning.WEAPONS["spawner"]["crate_fall_speed"])
var _idle_lifetime: float = float(CombatTuning.WEAPONS["spawner"]["crate_idle_lifetime"])
var _open_timer: float = 0.0
var _time: float = 0.0
var _accent_color: Color = Color(0.22, 0.94, 1.0, 1.0)

var _sprite: AnimatedSprite3D = null
var _light: OmniLight3D = null
var _fall_particles: CPUParticles3D = null
var _pickup_area: Area3D = null
var _body_shape: CollisionShape3D = null


func _ready() -> void:
	add_to_group("supply_crates")
	collision_layer = 16
	collision_mask = 3
	_build_nodes()
	_apply_weapon_visuals()


func setup(p_weapon_id: String, start_pos: Vector3, target_body: CollisionObject3D, target_local_surface: Vector3, min_safe_y: float) -> void:
	weapon_id = p_weapon_id
	_target_body = target_body
	_target_local_surface = target_local_surface
	_min_safe_y = min_safe_y
	global_position = Vector3(start_pos.x, start_pos.y, 0.0)
	state = CrateState.FALLING
	if is_inside_tree():
		_apply_weapon_visuals()


func _build_nodes() -> void:
	if _sprite != null:
		return

	_body_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.70, 0.70, 0.50)
	_body_shape.shape = box
	_body_shape.position = Vector3(0.0, 0.35, 0.0)
	add_child(_body_shape)

	_sprite = AnimatedSprite3D.new()
	_sprite.pixel_size = 0.016
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.shaded = false
	_sprite.position = Vector3(0.0, 0.448, 0.02)
	_sprite.animation_finished.connect(_on_sprite_anim_finished)
	add_child(_sprite)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 0.42, 0.45)
	_light.light_energy = 1.55
	_light.omni_range = 3.0
	add_child(_light)

	_fall_particles = CPUParticles3D.new()
	_fall_particles.position = Vector3(0.0, 0.76, -0.05)
	_fall_particles.amount = 18
	_fall_particles.lifetime = 0.34
	_fall_particles.one_shot = false
	_fall_particles.emitting = true
	_fall_particles.direction = Vector3(0.0, 1.0, 0.0)
	_fall_particles.spread = 12.0
	_fall_particles.gravity = Vector3.ZERO
	_fall_particles.initial_velocity_min = 4.8
	_fall_particles.initial_velocity_max = 8.4
	_fall_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fall_particles.emission_box_extents = Vector3(0.36, 0.10, 0.05)
	var pmesh := BoxMesh.new()
	pmesh.size = Vector3(0.05, 0.44, 0.03)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.vertex_color_use_as_albedo = true
	pmesh.material = pmat
	_fall_particles.mesh = pmesh
	add_child(_fall_particles)

	_pickup_area = Area3D.new()
	_pickup_area.collision_layer = 16
	_pickup_area.collision_mask = 4
	_pickup_area.monitoring = false
	_pickup_area.monitorable = false
	var pshape := CollisionShape3D.new()
	var sph := BoxShape3D.new()
	sph.size = Vector3(1.06, 0.96, 0.90)
	pshape.shape = sph
	pshape.position = Vector3(0.0, 0.46, 0.0)
	_pickup_area.add_child(pshape)
	_pickup_area.body_entered.connect(_on_pickup_body_entered)
	add_child(_pickup_area)


func _apply_weapon_visuals() -> void:
	var cfg: Dictionary = GameConfig.get_weapon(weapon_id)
	var prefix: String = String(cfg.get("crate_prefix", "res://assets/weapons/crates/w/crate_w"))
	_accent_color = cfg.get("color", Color(0.22, 0.94, 1.0, 1.0))

	if _light:
		_light.light_color = _accent_color
	if _fall_particles:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
		grad.colors = PackedColorArray([
			Color(1.0, 1.0, 1.0, 0.95),
			Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.72),
			Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.0),
		])
		_fall_particles.color_ramp = grad

	if not _sprite:
		return
	var sf := SpriteFrames.new()
	sf.add_animation(&"idle")
	sf.set_animation_loop(&"idle", true)
	sf.set_animation_speed(&"idle", 4.5)
	for suffix in ["_idle_0.png", "_idle_1.png"]:
		var tex := load(prefix + suffix) as Texture2D
		if tex:
			sf.add_frame(&"idle", tex)

	sf.add_animation(&"land")
	sf.set_animation_loop(&"land", false)
	sf.set_animation_speed(&"land", 12.0)
	var land_tex := load(prefix + "_land.png") as Texture2D
	if land_tex:
		sf.add_frame(&"land", land_tex)
	var idle0 := load(prefix + "_idle_0.png") as Texture2D
	if idle0:
		sf.add_frame(&"land", idle0)

	sf.add_animation(&"open")
	sf.set_animation_loop(&"open", false)
	sf.set_animation_speed(&"open", 14.0)
	for i in range(3):
		var otex := load("%s_open_%d.png" % [prefix, i]) as Texture2D
		if otex:
			sf.add_frame(&"open", otex)

	_sprite.sprite_frames = sf
	_sprite.play(&"idle")


func _physics_process(delta: float) -> void:
	_time += delta

	match state:
		CrateState.FALLING:
			# Acompañar suavemente la X de la plataforma objetivo mientras cae
			if is_instance_valid(_target_body):
				var world_tgt: Vector3 = _target_body.to_global(_target_local_surface)
				if world_tgt.y >= _min_safe_y:
					global_position.x = lerpf(global_position.x, world_tgt.x, clampf(delta * 10.0, 0.0, 1.0))

			velocity = Vector3(0.0, -_fall_speed, 0.0)
			var col := move_and_collide(velocity * delta)
			if col and col.get_normal().y > 0.50:
				_land_on_surface(col.get_collider())
				return

			if global_position.y < _min_safe_y - 1.5:
				queue_free()

		CrateState.LANDED:
			_idle_lifetime -= delta
			if _idle_lifetime <= 0.0:
				queue_free()
				return
			if _idle_lifetime < 4.0 and _sprite:
				_sprite.visible = int(_time * 12.0) % 2 == 0

			if is_instance_valid(_riding_platform):
				var attached: Vector3 = _riding_platform.to_global(_riding_local_pos)
				global_position = Vector3(attached.x, attached.y, 0.0)
				velocity = Vector3.ZERO
			else:
				velocity.y = maxf(velocity.y - 24.0 * delta, -12.0)
				var col := move_and_collide(velocity * delta)
				if col and col.get_normal().y > 0.50:
					velocity.y = 0.0
					if col.get_collider() is AnimatableBody3D:
						_riding_platform = col.get_collider() as AnimatableBody3D
						_riding_local_pos = _riding_platform.to_local(global_position)

			if global_position.y < _min_safe_y - 1.5:
				queue_free()
				return

			_check_pickup_overlap()

		CrateState.OPENING:
			_open_timer += delta
			if _light:
				_light.light_energy = lerpf(2.8, 0.0, clampf(_open_timer / 0.28, 0.0, 1.0))
			if _open_timer >= 0.36:
				queue_free()


func _land_on_surface(collider: Object) -> void:
	state = CrateState.LANDED
	velocity = Vector3.ZERO
	if _fall_particles:
		_fall_particles.emitting = false
	if collider is AnimatableBody3D:
		_riding_platform = collider as AnimatableBody3D
		_riding_local_pos = _riding_platform.to_local(global_position)
	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation(&"land"):
		_sprite.play(&"land")
	AudioManager.play_sfx("shield_block", -6.0, 0.14)
	if _pickup_area:
		_pickup_area.monitoring = true
		_pickup_area.monitorable = true
	_check_pickup_overlap()


func _on_pickup_body_entered(body: Node) -> void:
	if state != CrateState.LANDED:
		return
	_try_give_weapon(body)


func _check_pickup_overlap() -> void:
	if state != CrateState.LANDED or not _pickup_area or not _pickup_area.monitoring:
		return
	for body in _pickup_area.get_overlapping_bodies():
		if _try_give_weapon(body):
			return


func _try_give_weapon(body: Node) -> bool:
	if not is_instance_valid(body) or not body.visible:
		return false
	if not body.has_method("can_pick_weapon") or not body.can_pick_weapon():
		return false
	if not body.has_method("equip_weapon"):
		return false
	if not body.equip_weapon(weapon_id):
		return false

	state = CrateState.OPENING
	_open_timer = 0.0
	if _pickup_area:
		_pickup_area.set_deferred("monitoring", false)
		_pickup_area.set_deferred("monitorable", false)
	if _body_shape:
		_body_shape.set_deferred("disabled", true)
	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation(&"open"):
		_sprite.visible = true
		_sprite.play(&"open")
	AudioManager.play_sfx("keycard_pickup", -2.5, 0.08)
	if is_instance_valid(EventManager):
		EventManager.emit_weapon_picked_up(body, weapon_id, global_position)
	return true


func _on_sprite_anim_finished() -> void:
	if not _sprite:
		return
	if state == CrateState.LANDED and _sprite.animation == &"land":
		_sprite.play(&"idle")
	elif state == CrateState.OPENING and _sprite.animation == &"open":
		queue_free()

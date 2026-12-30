extends Area3D
class_name PlasmaProjectile3D

## Proyectil del Rifle de Plasma (Fase 3):
## - Modo "burst" (X / Cuadrado): disparo rápido con daño y empuje equilibrado.
## - Modo "orb" (B / Círculo): bola de plasma media velocidad que saca de la arena si impacta.

var owner_fighter: Node = null
var owner_team: String = ""
var dir_x: int = 1
var mode_id: String = "burst" # "burst" | "orb"

var _speed: float = 22.0
var _max_distance: float = 7.8
var _traveled: float = 0.0
var _damage_pct: float = 8.0
var _base_kb: float = 4.6
var _kb_scaling: float = 3.4
var _is_heavy: bool = false
var _kb_angle_y: float = 0.16
var _hit_done: bool = false

var _sprite: AnimatedSprite3D = null
var _light: OmniLight3D = null
var _built: bool = false


func setup(p_owner: Node, p_team: String, p_pos: Vector3, p_dir: int, p_mode: String) -> void:
	owner_fighter = p_owner
	owner_team = p_team
	dir_x = 1 if p_dir >= 0 else -1
	mode_id = p_mode
	global_position = Vector3(p_pos.x, p_pos.y, 0.0)
	_build_projectile()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 5 # Capa 1: paredes sólidas + Capa 4: luchadores (ignora plataformas layer 2)
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)


func _build_projectile() -> void:
	if _built:
		return
	_built = true

	var cfg: Dictionary = CombatTuning.WEAPONS["plasma_orb" if mode_id == "orb" else "plasma_burst"]
	_speed = float(cfg["speed"])
	_max_distance = float(cfg["max_distance"])
	_damage_pct = float(cfg["damage"])
	_base_kb = float(cfg["base_kb"])
	_kb_scaling = float(cfg["kb_scaling"])
	_is_heavy = bool(cfg["is_heavy"])
	_kb_angle_y = float(cfg["kb_angle_y"])

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = float(cfg["hitbox_radius"])
	col.shape = sph
	add_child(col)

	_sprite = AnimatedSprite3D.new()
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.shaded = false
	_sprite.flip_h = (dir_x < 0)
	_sprite.pixel_size = 0.022 if mode_id == "orb" else 0.016

	var sf := SpriteFrames.new()
	sf.add_animation(&"fly")
	sf.set_animation_loop(&"fly", true)
	sf.set_animation_speed(&"fly", 12.0 if mode_id == "orb" else 15.0)
	var fcount: int = 4 if mode_id == "orb" else 2
	var prefix: String = "res://assets/weapons/vfx/plasma_orb_" if mode_id == "orb" else "res://assets/weapons/vfx/plasma_burst_"
	for i in range(fcount):
		var tex := load("%s%d.png" % [prefix, i]) as Texture2D
		if tex:
			sf.add_frame(&"fly", tex)
	_sprite.sprite_frames = sf
	_sprite.play(&"fly")
	add_child(_sprite)

	_light = OmniLight3D.new()
	_light.light_color = Color(0.24, 0.94, 1.0, 1.0)
	_light.light_energy = 2.4 if mode_id == "orb" else 1.3
	_light.omni_range = 3.2 if mode_id == "orb" else 1.9
	add_child(_light)


func _physics_process(delta: float) -> void:
	if _hit_done:
		return
	var step: float = _speed * delta
	global_position.x += dir_x * step
	_traveled += step
	if _traveled >= _max_distance:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if _hit_done or not is_instance_valid(body):
		return
	if body == owner_fighter:
		return

	if body is PlayerFighter3D:
		var target := body as PlayerFighter3D
		if target.team == owner_team:
			return
		_hit_done = true
		var mult: float = float(owner_fighter.power_mult) if is_instance_valid(owner_fighter) and "power_mult" in owner_fighter else 1.0
		var kb_dir := Vector3(dir_x, _kb_angle_y, 0.0).normalized()
		var cfg_hit: Dictionary = CombatTuning.WEAPONS["plasma_orb" if _is_heavy else "plasma_burst"]
		var connected: bool = target.apply_hit(
			_damage_pct * mult,
			kb_dir,
			_base_kb * mult,
			_kb_scaling * mult,
			_is_heavy,
			owner_fighter,
			float(cfg_hit["shield_mult"])
		)
		if connected and is_instance_valid(EventManager):
			EventManager.emit_fighter_hit(owner_fighter, target, _damage_pct * mult, _is_heavy, 1.0 if _is_heavy else 0.0, target.global_position)
		queue_free()
		return

	# Pared u obstáculo sólido (capa 1)
	if body is StaticBody3D or body is AnimatableBody3D:
		_hit_done = true
		if is_instance_valid(EventManager):
			EventManager.emit_fighter_hit(owner_fighter, null, 0.0, false, 0.0, global_position)
		queue_free()

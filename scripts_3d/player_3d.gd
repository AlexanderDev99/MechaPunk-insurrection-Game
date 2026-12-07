extends CharacterBody3D
class_name PlayerFighter3D

## Luchador Unificado 2.5D Real (Godot 3D Forward+ — Soporta Teclado, cualquier Mando e IA Táctica)
## - Permite multijugador local de 2 a 6 jugadores (1v1, 2v2, 3v3) sin interferencia entre dispositivos
## - Compatible con Xbox, PlayStation, Switch y mandos genéricos (SDL GameControllerDB)
## - Permite conexión/desconexión de mandos en caliente (hot-plug) cambiando entre Humano e IA al vuelo

signal instability_changed(new_percent: float)
signal shield_changed(current: float, max_val: float)
signal dash_cooldown_changed(remaining: float, total: float)
signal landed_hit(target: Node, is_heavy: bool, charge_ratio: float)
signal keycard_drop_requested(fighter: Node, launch_velocity: Vector3)
signal shield_broken(fighter: Node)
signal ping_requested(fighter: Node)

enum AttackKind { NONE, JAB, KICK, HEAVY }

@export var slot_index: int = 0
@export var player_tag: String = "P1"
@export var team: String = "fugitives"
@export var device_type: String = "keyboard" # "keyboard", "joypad", "ai"
@export var joypad_id: int = -1

@export_group("Movimiento (metros / segundo)")
@export var move_speed: float = 5.8
@export var carrier_speed_multiplier: float = 0.90
@export var ground_accel: float = 48.0
@export var ground_friction: float = 42.0
@export var air_accel: float = 38.0
@export var air_drag: float = 7.0

@export_group("Salto y Gravedad")
@export var jump_velocity: float = 10.3
@export var double_jump_velocity: float = 9.6
@export var gravity: float = 25.0
@export var fast_fall_gravity: float = 46.0
@export var max_fall_speed: float = 13.5
@export var max_fast_fall_speed: float = 19.0
@export var max_jumps: int = 2
@export var coyote_time: float = 0.10
@export var jump_buffer_time: float = 0.14

@export_group("Dash (GDD: 1.5s enfriamiento)")
@export var dash_speed: float = 12.2
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 1.5

@export_group("Escudo y Combate")
@export var max_charge_time: float = 0.75
@export var max_shield: float = 100.0
@export var shield_drain_rate: float = 14.0
@export var shield_regen_rate: float = 22.0
@export var shield_regen_delay: float = 0.65
@export var shield_break_stun: float = 1.2

@onready var sprite: AnimatedSprite3D = $AnimatedSprite3D
@onready var attack_hitbox: Area3D = $AttackHitbox
@onready var fighter_light: OmniLight3D = $FighterLight
@onready var shield_mesh: MeshInstance3D = $VisualFX/ShieldMesh
@onready var carrier_ring: MeshInstance3D = $VisualFX/CarrierRing
@onready var stun_halo: MeshInstance3D = $VisualFX/StunHalo
@onready var charge_ring: MeshInstance3D = $VisualFX/ChargeRing
@onready var tag_label: Label3D = $TagLabel
@onready var status_label: Label3D = $StatusLabel

var facing_dir: int = 1
var jumps_left: int = 2
var coyote_timer: float = 0.0
var was_on_floor: bool = false

# Buffers de entrada por dispositivo
var jump_buffer_timer: float = 0.0
var attack_basic_buffer: float = 0.0
var attack_kick_buffer: float = 0.0
var attack_heavy_buffer: float = 0.0
var dash_buffer_timer: float = 0.0
var drop_buffer_timer: float = 0.0
var combo_chain_window: float = 0.0
var queued_kick_followup: bool = false

# Detección de flanco para gatillos analógicos y stick de mando
var _prev_jump_held: bool = false
var _prev_rt_held: bool = false
var _prev_down_held: bool = false

var is_double_jumping: bool = false
var is_landing: bool = false
var air_stall_used: bool = false
var controls_locked: bool = false
var is_ko_waiting: bool = false
var ai_passive_dummy: bool = false

# Dash
var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_cd_timer: float = 0.0
var dash_ghost_timer: float = 0.0
var is_invulnerable: bool = false

# Plataformas atravesables
var drop_through_timer: float = 0.0

# Combate y Escudo
var current_attack: AttackKind = AttackKind.NONE
var attack_failsafe_timer: float = 0.0
var is_charging_heavy: bool = false
var charge_time: float = 0.0
var last_charge_ratio: float = 0.0
var active_hit_phase: int = 0
var hit_targets: Array[Node] = []

var shield_hp: float = 100.0
var is_blocking: bool = false
var shield_regen_wait: float = 0.0
var stun_timer: float = 0.0

var instability: float = 0.0
var hitstun_timer: float = 0.0
var flash_timer: float = 0.0
var has_keycard: bool = false

var base_tint: Color = Color.WHITE
var team_color: Color = Color(0.18, 0.94, 1.0, 1.0)
var player_color: Color = Color(1.0, 0.24, 0.32, 1.0)
var use_2d_hud_tracker: bool = false
var ping_timer: float = 0.0
var kb_taken_mult: float = 1.0
var power_mult: float = 1.0

# Referencias y temporizadores para IA Táctica (FSM + Percepción Reactiva)
var keycard_ref: MasterKeycard3D = null
var ai_controller: FighterAIController = null
var vfx_pool_ref: VFXPoolManager3D = null
var ai_attack_cd: float = 0.65
var ai_jump_cd: float = 0.0
var ai_block_timer: float = 0.0
var ai_charge_goal: float = 0.45
var ai_power_mult: float = 1.0
var ai_kb_resist_mult: float = 1.0
var ai_speed_mult: float = 1.0

const CARRIER_YELLOW_TINT: Color = Color(1.0, 0.90, 0.24, 1.0)
const CARRIER_GOLD_LIGHT: Color = Color(1.0, 0.86, 0.22, 1.0)
const NEUTRAL_FIGHTER_LIGHT: Color = Color(0.94, 0.96, 1.0, 1.0)
const OUTLINE_SHADER: Shader = preload("res://shaders/fighter_outline_3d.gdshader")

var _fx_time: float = 0.0
var _carrier_sparks: CPUParticles3D = null
var _charge_peak_vibrated: bool = false
var _outline_mat: ShaderMaterial = null
var _last_outline_tex: Texture2D = null
var _last_outline_tint: Color = Color(-1.0, -1.0, -1.0, -1.0)


func _ready() -> void:
	platform_floor_layers = 0
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	floor_snap_length = 0.24
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.frame_changed.connect(_sync_outline_shader)
	sprite.animation_changed.connect(_sync_outline_shader)
	sprite.play("idle")
	status_label.visible = false
	_ensure_carrier_fx()
	_ensure_outline_material()
	_update_facing(1 if team == "fugitives" else -1)
	_update_tag_label()
	_sync_visual_fx(0.0)
	_sync_outline_shader()
	shield_changed.emit(shield_hp, max_shield)


func _process(_delta: float) -> void:
	_sync_outline_shader()


func _ensure_outline_material() -> void:
	if _outline_mat != null or not sprite:
		return
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = OUTLINE_SHADER
	_outline_mat.set_shader_parameter("outline_color", player_color)
	_outline_mat.set_shader_parameter("sprite_tint", _get_active_sprite_tint())
	_outline_mat.set_shader_parameter("outline_width", 1.5)
	_outline_mat.set_shader_parameter("outline_enabled", 1.0)
	sprite.material_override = _outline_mat


func _sync_outline_shader() -> void:
	if not sprite or not sprite.sprite_frames:
		return
	_ensure_outline_material()
	if _outline_mat == null:
		return
	var anim: StringName = sprite.animation
	if not sprite.sprite_frames.has_animation(anim):
		return
	var f_count: int = sprite.sprite_frames.get_frame_count(anim)
	if f_count <= 0:
		return
	var safe_f: int = clampi(sprite.frame, 0, f_count - 1)
	var cur_tex: Texture2D = sprite.sprite_frames.get_frame_texture(anim, safe_f)
	if cur_tex != null and cur_tex != _last_outline_tex:
		_last_outline_tex = cur_tex
		_outline_mat.set_shader_parameter("albedo_tex", cur_tex)
	var cur_tint: Color = sprite.modulate
	if not cur_tint.is_equal_approx(_last_outline_tint):
		_last_outline_tint = cur_tint
		_outline_mat.set_shader_parameter("sprite_tint", cur_tint)


func _get_active_sprite_tint() -> Color:
	return CARRIER_YELLOW_TINT if has_keycard else Color.WHITE


func _ensure_carrier_fx() -> void:
	if _carrier_sparks != null:
		return
	var visual_fx := get_node_or_null("VisualFX") as Node3D
	if not visual_fx:
		return

	# Estela limpia de partículas doradas alrededor del portador de la Tarjeta Maestra (sin haz de luz)
	var sparks := CPUParticles3D.new()
	sparks.name = "CarrierGoldSparks"
	sparks.position = Vector3(0.0, 0.82, 0.0)
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.local_coords = false
	sparks.emitting = false
	sparks.amount = 28
	sparks.lifetime = 0.65
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.44
	sparks.direction = Vector3(0.0, 1.0, 0.0)
	sparks.spread = 42.0
	sparks.gravity = Vector3(0.0, 1.4, 0.0)
	sparks.initial_velocity_min = 0.65
	sparks.initial_velocity_max = 1.65

	var sp_mesh := BoxMesh.new()
	sp_mesh.size = Vector3(0.065, 0.065, 0.065)
	var sp_mat := StandardMaterial3D.new()
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.albedo_color = Color(1.0, 0.94, 0.42, 1.0)
	sp_mat.emission_enabled = true
	sp_mat.emission = Color(1.0, 0.82, 0.16, 1.0)
	sp_mat.emission_energy_multiplier = 3.8
	sp_mesh.material = sp_mat
	sparks.mesh = sp_mesh

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.98, 0.65, 0.0),
		Color(1.0, 0.88, 0.25, 1.0),
		Color(1.0, 0.55, 0.05, 0.0),
	])
	sparks.color_ramp = grad
	visual_fx.add_child(sparks)
	_carrier_sparks = sparks


func _update_player_identity_visuals() -> void:
	team_color = GameConfig.get_faction_color(team)
	player_color = GameConfig.get_slot_color(slot_index)
	base_tint = Color.WHITE
	if sprite and flash_timer <= 0.0 and stun_timer <= 0.0 and not is_dashing and not is_charging_heavy:
		sprite.modulate = _get_active_sprite_tint()
	if fighter_light:
		fighter_light.light_color = CARRIER_GOLD_LIGHT if has_keycard else NEUTRAL_FIGHTER_LIGHT
		fighter_light.light_energy = 2.6 if has_keycard else 1.5
	# El color de equipo (Azul / Rojo) se aplica únicamente al escudo, aro de carga y tarjetas
	_tint_mesh_material(shield_mesh, Color(team_color.r, team_color.g, team_color.b, 0.28), team_color, 2.2)
	_tint_mesh_material(charge_ring, Color(team_color.r, team_color.g, team_color.b, 0.78), team_color, 3.0)
	_ensure_outline_material()
	if _outline_mat != null:
		_outline_mat.set_shader_parameter("outline_color", player_color)
	_sync_outline_shader()


func configure_slot(slot_data: Dictionary, char_cfg: Dictionary, card_ref: MasterKeycard3D) -> void:
	slot_index = int(slot_data["slot"])
	player_tag = String(slot_data["tag"])
	device_type = String(slot_data["device_type"])
	joypad_id = int(slot_data["joypad_id"])
	keycard_ref = card_ref
	apply_character_config(char_cfg)
	_update_facing(1 if team == "fugitives" else -1)
	_update_player_identity_visuals()
	_update_tag_label()


func set_device(new_type: String, new_joypad_id: int) -> void:
	device_type = new_type
	joypad_id = new_joypad_id
	_clear_input_buffers()
	_prev_jump_held = false
	_prev_rt_held = false
	_prev_down_held = false
	_update_player_identity_visuals()
	_update_tag_label()


func apply_character_config(cfg: Dictionary) -> void:
	team = String(cfg["faction"])
	move_speed = float(cfg["move_speed"])
	kb_taken_mult = float(cfg["kb_taken_mult"])
	power_mult = float(cfg["power_mult"])
	base_tint = cfg["tint"]
	team_color = cfg["team_color"]
	var sf := load(String(cfg["sprite_frames"])) as SpriteFrames
	if sf and sprite:
		sprite.sprite_frames = sf
		sprite.play("idle")
		_last_outline_tex = null
	if sprite:
		sprite.modulate = base_tint
	_update_player_identity_visuals()
	_update_tag_label()
	_sync_outline_shader()


func _tint_mesh_material(mi: MeshInstance3D, albedo: Color, emis: Color, energy: float) -> void:
	if not mi or not mi.mesh:
		return
	var orig := mi.get_active_material(0)
	if orig is StandardMaterial3D:
		var m := orig.duplicate() as StandardMaterial3D
		m.albedo_color = albedo
		m.emission = emis
		m.emission_energy_multiplier = energy
		mi.set_surface_override_material(0, m)


func _update_tag_label() -> void:
	if not tag_label:
		return
	tag_label.visible = not use_2d_hud_tracker
	if device_type == "ai":
		tag_label.text = "CPU"
		tag_label.modulate = Color(team_color.r, team_color.g, team_color.b, 0.85)
	elif device_type == "joypad":
		tag_label.text = "%s [M%d]" % [player_tag, joypad_id + 1]
		tag_label.modulate = player_color
	else:
		tag_label.text = player_tag
		tag_label.modulate = player_color


func _input(event: InputEvent) -> void:
	if is_ko_waiting or device_type == "ai":
		return
	var act := GameConfig.get_event_action(event, device_type, joypad_id)
	if act == "" and GameConfig.game_mode == "vs_ai" and device_type != "any" and GameConfig.count_active_humans() <= 1:
		if device_type != "keyboard":
			act = GameConfig.get_event_action(event, "keyboard", -1)
		elif not Input.get_connected_joypads().is_empty():
			act = GameConfig.get_event_action(event, "joypad", Input.get_connected_joypads()[0])
	if act == "ping":
		ping_timer = 1.0
		ping_requested.emit(self)
		GameConfig.vibrate_joypad(device_type, joypad_id, 0.50, 0.32, 0.12)
		return
	if controls_locked:
		return
	match act:
		"jump":
			jump_buffer_timer = jump_buffer_time
		"attack_basic":
			attack_basic_buffer = 0.14
		"attack_kick":
			if current_attack == AttackKind.JAB:
				queued_kick_followup = true
			else:
				attack_kick_buffer = 0.14
		"attack_heavy":
			attack_heavy_buffer = 0.14
		"dash":
			dash_buffer_timer = 0.12
		"move_down":
			drop_buffer_timer = 0.12


func set_vfx_pool(vfx_pool: VFXPoolManager3D) -> void:
	vfx_pool_ref = vfx_pool


func _apply_moving_platform_carry() -> void:
	if not is_on_floor() or drop_through_timer > 0.0:
		return
	var cur_frame: int = Engine.get_physics_frames()
	var col_count: int = get_slide_collision_count()
	for ci in range(col_count):
		var sc := get_slide_collision(ci)
		if sc and sc.get_normal().y > 0.50:
			var plat := sc.get_collider()
			if plat is Node3D and int(plat.get_meta("step_physics_frame", -1)) == cur_frame and plat.has_meta("prev_global_xform"):
				var p3d := plat as Node3D
				var prev_xf: Transform3D = p3d.get_meta("prev_global_xform")
				var local_pt: Vector3 = prev_xf.affine_inverse() * global_position
				var next_world: Vector3 = p3d.global_transform * local_pt
				global_position = Vector3(next_world.x, next_world.y, 0.0)
				break


func _physics_process(delta: float) -> void:
	if is_ko_waiting:
		return

	_fx_time += delta
	_update_timers(delta)
	_apply_moving_platform_carry()
	_update_oneway_platform_mask()

	global_position.z = 0.0
	velocity.z = 0.0

	if controls_locked:
		is_blocking = false
		_cancel_attack()
		_clear_input_buffers()
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
		_apply_gravity(delta, false)
		move_and_slide()
		if is_on_floor() and sprite.animation != "idle":
			sprite.play("idle")
		_sync_visual_fx(delta)
		return

	if is_on_floor():
		if not was_on_floor and velocity.y <= 0.0 and current_attack == AttackKind.NONE and not is_dashing and stun_timer <= 0.0:
			is_landing = true
		jumps_left = max_jumps
		coyote_timer = coyote_time
		is_double_jumping = false
		air_stall_used = false
	else:
		is_landing = false
	was_on_floor = is_on_floor()

	# Estado: Aturdido (1.2s por rotura de escudo)
	if stun_timer > 0.0:
		is_blocking = false
		_cancel_attack()
		_clear_input_buffers()
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * 0.6 * delta)
		_apply_gravity(delta, false)
		move_and_slide()
		sprite.position = Vector3(0.0, 0.638, 0.0)
		sprite.modulate = Color(1.0, 0.88, 0.55, 1.0)
		if sprite.animation != "stunned":
			sprite.play("stunned")
		status_label.text = "ATURDIDO"
		status_label.modulate = Color(1.0, 0.85, 0.2, 1.0)
		status_label.visible = true
		_sync_visual_fx(delta)
		return
	else:
		status_label.visible = false

	# Estado: Hitstun (knockback con animación Taking_Punch)
	if hitstun_timer > 0.0:
		is_blocking = false
		sprite.speed_scale = 1.0
		_apply_gravity(delta, false)
		if is_on_floor():
			velocity.x = move_toward(velocity.x, 0.0, ground_friction * 0.45 * delta)
		move_and_slide()
		if is_on_wall() and absf(velocity.x) > 3.5:
			velocity.x = -velocity.x * 0.4
		if sprite.animation != "hurt":
			sprite.play("hurt")
		_sync_visual_fx(delta)
		return

	if device_type == "ai":
		_process_ai_control(delta)
	else:
		_process_human_control(delta)


func _process_human_control(delta: float) -> void:
	var input_x := GameConfig.get_move_x(device_type, joypad_id)
	var holding_down := GameConfig.is_holding_down(device_type, joypad_id)
	var holding_block := GameConfig.is_holding_block(device_type, joypad_id)
	var holding_jump := GameConfig.is_holding_jump(device_type, joypad_id)
	var holding_rt := GameConfig.is_holding_dash_trigger(device_type, joypad_id)
	var joy_drop_eligible := (device_type == "joypad" or device_type == "any")
	if GameConfig.game_mode == "vs_ai" and device_type != "any" and GameConfig.count_active_humans() <= 1:
		var kb_x := GameConfig.get_move_x("keyboard", -1)
		var pad_id := joypad_id if joypad_id >= 0 else (Input.get_connected_joypads()[0] if not Input.get_connected_joypads().is_empty() else -1)
		var pad_x := GameConfig.get_move_x("joypad", pad_id) if pad_id >= 0 else 0.0
		input_x = pad_x if absf(pad_x) > absf(kb_x) else kb_x
		holding_down = GameConfig.is_holding_down("keyboard", -1) or (pad_id >= 0 and GameConfig.is_holding_down("joypad", pad_id))
		holding_block = GameConfig.is_holding_block("keyboard", -1) or (pad_id >= 0 and GameConfig.is_holding_block("joypad", pad_id))
		holding_jump = GameConfig.is_holding_jump("keyboard", -1) or (pad_id >= 0 and GameConfig.is_holding_jump("joypad", pad_id))
		holding_rt = pad_id >= 0 and GameConfig.is_holding_dash_trigger("joypad", pad_id)
		joy_drop_eligible = pad_id >= 0 and GameConfig.is_holding_down("joypad", pad_id)
	var effective_speed := move_speed * (carrier_speed_multiplier if has_keycard else 1.0)

	# Flancos para gatillo RT (dash) y stick abajo (bajar plataforma) en mando
	if holding_rt and not _prev_rt_held:
		dash_buffer_timer = 0.12
	if holding_down and not _prev_down_held and joy_drop_eligible:
		drop_buffer_timer = 0.12
	var jump_just_released := _prev_jump_held and not holding_jump
	_prev_rt_held = holding_rt
	_prev_down_held = holding_down
	_prev_jump_held = holding_jump

	# Dash direccional
	if dash_buffer_timer > 0.0 and dash_cd_timer <= 0.0 and not is_dashing:
		dash_buffer_timer = 0.0
		_start_dash(input_x)

	if is_dashing:
		_process_dash(delta)
		move_and_slide()
		_update_animation(input_x)
		_sync_visual_fx(delta)
		return

	# Escudo / Bloqueo defensivo (con animación Defensive Guard real)
	if holding_block and is_on_floor() and current_attack == AttackKind.NONE and not is_charging_heavy and shield_hp > 0.0:
		is_blocking = true
		shield_regen_wait = shield_regen_delay
		shield_hp = maxf(0.0, shield_hp - shield_drain_rate * delta)
		shield_changed.emit(shield_hp, max_shield)
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * 1.4 * delta)
		if shield_hp <= 0.0:
			_trigger_shield_break(Vector3(-facing_dir, 0.3, 0.0))
		move_and_slide()
		if sprite.animation != "block":
			sprite.play("block")
		_sync_visual_fx(delta)
		return
	else:
		is_blocking = false

	if shield_regen_wait <= 0.0 and shield_hp < max_shield:
		shield_hp = minf(max_shield, shield_hp + shield_regen_rate * delta)
		shield_changed.emit(shield_hp, max_shield)

	# Bajar a través de pasarelas elevadas
	if is_on_floor() and drop_buffer_timer > 0.0 and not is_charging_heavy and global_position.y > 0.4:
		drop_buffer_timer = 0.0
		_start_drop_through()

	# Salto parabólico y Doble Salto (Front Flip)
	var can_cancel_for_jump := (current_attack == AttackKind.NONE) \
		or (not is_on_floor() and jumps_left > 0) \
		or (current_attack == AttackKind.JAB and sprite.frame >= 2) \
		or (current_attack == AttackKind.KICK and sprite.frame >= 4)

	if jump_buffer_timer > 0.0 and not is_charging_heavy and can_cancel_for_jump:
		if coyote_timer > 0.0:
			_cancel_attack()
			velocity.y = jump_velocity
			if absf(input_x) > 0.05:
				_update_facing(int(sign(input_x)))
				velocity.x = input_x * maxf(absf(velocity.x), effective_speed * 0.90)
			jumps_left = max_jumps - 1
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			is_double_jumping = false
			is_landing = false
			sprite.play("jump_up")
			AudioManager.play_sfx("jump", -5.5, 0.08)
		elif jumps_left > 0:
			_cancel_attack()
			velocity.y = double_jump_velocity
			if absf(input_x) > 0.05:
				_update_facing(int(sign(input_x)))
				velocity.x = input_x * maxf(absf(velocity.x), effective_speed * 0.90)
			jumps_left -= 1
			jump_buffer_timer = 0.0
			is_double_jumping = true
			is_landing = false
			sprite.play("front_flip")
			AudioManager.play_sfx("double_jump", -4.5, 0.08)
			GameConfig.vibrate_joypad(device_type, joypad_id, 0.46, 0.30, 0.11)

	# Salto de altura variable
	if jump_just_released and velocity.y > 3.0:
		velocity.y *= 0.58

	# Combate terrestre y aéreo
	_handle_combat_input(delta, input_x)

	# Movimiento horizontal
	if is_charging_heavy:
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
		var charge_ratio := clampf(charge_time / max_charge_time, 0.0, 1.0)
		sprite.position = Vector3(randf_range(-0.04, 0.04) * charge_ratio, 0.638, 0.0)
		sprite.modulate = _get_active_sprite_tint().lerp(Color(1.45, 1.45, 1.45, 1.0), charge_ratio)
	else:
		if flash_timer <= 0.0:
			sprite.position = Vector3(0.0, 0.638, 0.0)
			if not is_invulnerable:
				sprite.modulate = _get_active_sprite_tint()

		var speed_mult := 0.40 if (current_attack != AttackKind.NONE and is_on_floor()) else 1.0
		if absf(input_x) > 0.05:
			if current_attack == AttackKind.NONE:
				_update_facing(int(sign(input_x)))
				is_landing = false
			var accel := ground_accel if is_on_floor() else air_accel
			velocity.x = move_toward(velocity.x, input_x * effective_speed * speed_mult, accel * delta)
		else:
			var decel := ground_friction if is_on_floor() else air_drag
			velocity.x = move_toward(velocity.x, 0.0, decel * delta)

	var is_fast_falling := (not is_on_floor()) and holding_down and velocity.y < 1.0
	_apply_gravity(delta, is_fast_falling)
	move_and_slide()

	if current_attack != AttackKind.NONE:
		_check_attack_hitbox()

	_update_animation(input_x)
	_sync_visual_fx(delta)


func _process_ai_control(delta: float) -> void:
	if ai_passive_dummy:
		is_blocking = false
		_cancel_attack()
		velocity.x = move_toward(velocity.x, 0.0, (ground_friction if is_on_floor() else air_drag) * delta)
		_apply_gravity(delta, false)
		move_and_slide()
		if sprite.animation != "idle":
			sprite.play("idle")
		_sync_visual_fx(delta)
		return

	if is_dashing:
		_process_dash(delta)
		move_and_slide()
		_sync_visual_fx(delta)
		return

	if ai_block_timer <= 0.0:
		is_blocking = false
		if shield_regen_wait <= 0.0 and shield_hp < max_shield:
			shield_hp = minf(max_shield, shield_hp + shield_regen_rate * delta)
			shield_changed.emit(shield_hp, max_shield)

	var desired_dir := _run_tactical_ai(delta)

	if is_blocking:
		shield_regen_wait = 0.7
		shield_hp = maxf(0.0, shield_hp - 12.0 * delta)
		shield_changed.emit(shield_hp, max_shield)
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * 1.4 * delta)
		if sprite.animation != "block":
			sprite.play("block")
		if shield_hp <= 0.0:
			_trigger_shield_break(Vector3(-facing_dir, 0.3, 0.0))
	elif is_charging_heavy:
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
		var cr := clampf(charge_time / 0.65, 0.0, 1.0)
		sprite.position = Vector3(randf_range(-0.04, 0.04) * cr, 0.638, 0.0)
		sprite.modulate = _get_active_sprite_tint().lerp(Color(1.45, 1.45, 1.45, 1.0), cr)
	else:
		if flash_timer <= 0.0 and not is_invulnerable:
			sprite.position = Vector3(0.0, 0.638, 0.0)
			sprite.modulate = _get_active_sprite_tint()
		var effective_speed := move_speed * ai_speed_mult * (carrier_speed_multiplier if has_keycard else 1.0)
		var speed_mult := 0.35 if (current_attack != AttackKind.NONE and is_on_floor()) else 1.0
		if absf(desired_dir) > 0.05:
			if current_attack == AttackKind.NONE:
				_update_facing(int(sign(desired_dir)))
			var accel := ground_accel * 0.90 if is_on_floor() else air_accel * 0.85
			velocity.x = move_toward(velocity.x, desired_dir * effective_speed * speed_mult, accel * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, (ground_friction if is_on_floor() else air_drag) * delta)

	_apply_gravity(delta, false)
	move_and_slide()

	if current_attack != AttackKind.NONE:
		_check_attack_hitbox()

	_update_animation(desired_dir)
	_sync_visual_fx(delta)


func _ensure_ai_controller() -> FighterAIController:
	if not is_instance_valid(ai_controller):
		ai_controller = FighterAIController.new()
		add_child(ai_controller)
		ai_controller.setup(self)
	return ai_controller


func _run_tactical_ai(delta: float) -> float:
	# Delegación completa a la FSM modular (ciclo Sensar -> Pensar -> Actuar)
	return _ensure_ai_controller().step(delta)


func _find_nearest_enemy() -> PlayerFighter3D:
	var best: PlayerFighter3D = null
	var best_d := 99999.0
	for n in get_tree().get_nodes_in_group("fighters"):
		if n is PlayerFighter3D and n != self and n.visible and not n.is_ko_waiting:
			var other := n as PlayerFighter3D
			if other.team == team:
				continue
			var d := global_position.distance_squared_to(other.global_position)
			if d < best_d:
				best_d = d
				best = other
	return best


func _ai_jump(dir_x: float) -> void:
	ai_jump_cd = 0.34
	if is_on_floor():
		velocity.y = jump_velocity * 0.97
		jumps_left = 1
		is_double_jumping = false
		sprite.play("jump_up")
		AudioManager.play_sfx("jump", -9.0, 0.08)
	elif jumps_left > 0:
		velocity.y = double_jump_velocity * 0.97
		jumps_left -= 1
		is_double_jumping = true
		if absf(dir_x) > 0.1:
			_update_facing(int(sign(dir_x)))
		sprite.play("front_flip")
		AudioManager.play_sfx("double_jump", -8.0, 0.08)


func _update_oneway_platform_mask() -> void:
	var inside_underside := false
	var top_tol: float = 0.32 if is_on_floor() else 0.08
	for p in get_tree().get_nodes_in_group("oneway_platforms"):
		if p is Node3D:
			var half_w: float = float(p.get_meta("half_width", 1.85))
			if absf(global_position.x - p.global_position.x) < (half_w + 0.32):
				if global_position.y < p.global_position.y - top_tol and global_position.y > p.global_position.y - 1.45:
					inside_underside = true
					break
	var enable_oneway := (drop_through_timer <= 0.0) and (velocity.y <= 0.15) and (not inside_underside)
	set_collision_mask_value(2, enable_oneway)


func _update_timers(delta: float) -> void:
	if coyote_timer > 0.0:
		coyote_timer -= delta
	if jump_buffer_timer > 0.0:
		jump_buffer_timer -= delta
	if attack_basic_buffer > 0.0:
		attack_basic_buffer -= delta
	if attack_kick_buffer > 0.0:
		attack_kick_buffer -= delta
	if attack_heavy_buffer > 0.0:
		attack_heavy_buffer -= delta
	if combo_chain_window > 0.0:
		combo_chain_window -= delta
	if dash_buffer_timer > 0.0:
		dash_buffer_timer -= delta
	if drop_buffer_timer > 0.0:
		drop_buffer_timer -= delta
	if hitstun_timer > 0.0:
		hitstun_timer -= delta
	if shield_regen_wait > 0.0:
		shield_regen_wait -= delta
	if drop_through_timer > 0.0:
		drop_through_timer -= delta
	if ai_attack_cd > 0.0:
		ai_attack_cd -= delta
	if ai_jump_cd > 0.0:
		ai_jump_cd -= delta
	if ai_block_timer > 0.0:
		ai_block_timer -= delta
	if ping_timer > 0.0:
		ping_timer = maxf(0.0, ping_timer - delta)

	if current_attack != AttackKind.NONE:
		attack_failsafe_timer -= delta
		if attack_failsafe_timer <= 0.0:
			_cancel_attack()

	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		if stun_timer <= 0.0:
			shield_hp = max_shield * 0.5
			shield_changed.emit(shield_hp, max_shield)
			sprite.position = Vector3(0.0, 0.638, 0.0)
			sprite.modulate = _get_active_sprite_tint()

	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0 and not is_invulnerable and stun_timer <= 0.0:
			sprite.modulate = _get_active_sprite_tint()
			sprite.position = Vector3(0.0, 0.638, 0.0)
		else:
			sprite.position = Vector3(randf_range(-0.05, 0.05), 0.638 + randf_range(-0.04, 0.04), 0.0)

	if dash_cd_timer > 0.0:
		dash_cd_timer = maxf(0.0, dash_cd_timer - delta)
		dash_cooldown_changed.emit(dash_cd_timer, dash_cooldown)


func _clear_input_buffers() -> void:
	jump_buffer_timer = 0.0
	attack_basic_buffer = 0.0
	attack_kick_buffer = 0.0
	attack_heavy_buffer = 0.0
	dash_buffer_timer = 0.0
	drop_buffer_timer = 0.0
	queued_kick_followup = false


func _cancel_attack() -> void:
	current_attack = AttackKind.NONE
	attack_failsafe_timer = 0.0
	is_charging_heavy = false
	queued_kick_followup = false
	active_hit_phase = 0
	hit_targets.clear()
	sprite.speed_scale = 1.0
	attack_hitbox.position.x = 0.65 * facing_dir


func _apply_gravity(delta: float, fast_fall: bool) -> void:
	if is_on_floor():
		return
	var g := fast_fall_gravity if fast_fall else gravity
	var max_v := max_fast_fall_speed if fast_fall else max_fall_speed
	velocity.y = maxf(velocity.y - g * delta, -max_v)


func _start_drop_through() -> void:
	drop_through_timer = 0.24
	set_collision_mask_value(2, false)
	global_position.y -= 0.09
	velocity.y = minf(velocity.y, -2.5)


func _start_dash(input_x: float) -> void:
	if absf(input_x) > 0.05:
		_update_facing(int(sign(input_x)))
	_cancel_attack()
	is_dashing = true
	is_invulnerable = true
	is_blocking = false
	is_landing = false
	is_double_jumping = false
	dash_timer = dash_duration
	dash_cd_timer = dash_cooldown
	dash_ghost_timer = 0.0
	dash_cooldown_changed.emit(dash_cd_timer, dash_cooldown)
	velocity = Vector3(facing_dir * dash_speed, 0.0, 0.0)
	var dash_base: Color = _get_active_sprite_tint()
	sprite.modulate = Color(dash_base.r * 1.22, dash_base.g * 1.22, dash_base.b * 1.22, 0.90)
	sprite.play("dash")
	AudioManager.play_sfx("dash", -3.5, 0.07)
	GameConfig.vibrate_joypad(device_type, joypad_id, 0.65, 0.48, 0.14)
	if is_instance_valid(EventManager):
		EventManager.emit_fighter_dashed(self, global_position, facing_dir)


func _process_dash(delta: float) -> void:
	dash_timer -= delta
	dash_ghost_timer -= delta
	velocity = Vector3(facing_dir * dash_speed, 0.0, 0.0)

	if dash_ghost_timer <= 0.0:
		dash_ghost_timer = 0.035
		_spawn_dash_ghost()

	if dash_timer <= 0.0:
		is_dashing = false
		is_invulnerable = false
		sprite.modulate = _get_active_sprite_tint()
		velocity.x *= 0.45


func _spawn_dash_ghost() -> void:
	if not sprite.sprite_frames:
		return
	var tex := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if not tex:
		return
	# Usar ObjectPool3D (VFXPoolManager3D) para evitar instanciación/queue_free en combate
	if is_instance_valid(vfx_pool_ref):
		vfx_pool_ref.spawn_dash_ghost(tex, sprite.pixel_size, sprite.flip_h, team_color, sprite.global_position)
		return
	var ghost := Sprite3D.new()
	ghost.texture = tex
	ghost.pixel_size = sprite.pixel_size
	ghost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ghost.shaded = false
	ghost.flip_h = sprite.flip_h
	ghost.modulate = Color(team_color.r, team_color.g, team_color.b, 0.65)
	ghost.global_position = sprite.global_position + Vector3(0.0, 0.0, -0.05)
	get_parent().add_child(ghost)
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.18)
	tween.tween_callback(ghost.queue_free)


func _handle_combat_input(delta: float, input_x: float) -> void:
	if is_charging_heavy:
		charge_time += delta
		if not _charge_peak_vibrated and charge_time >= max_charge_time * 0.90:
			_charge_peak_vibrated = true
			GameConfig.vibrate_joypad(device_type, joypad_id, 0.78, 0.66, 0.18)
		if (not GameConfig.is_holding_heavy(device_type, joypad_id)) or (not is_on_floor()) or charge_time >= max_charge_time:
			last_charge_ratio = clampf(charge_time / max_charge_time, 0.0, 1.0)
			is_charging_heavy = false
			_charge_peak_vibrated = false
			_start_attack(AttackKind.HEAVY, not is_on_floor())
		return

	if attack_heavy_buffer > 0.0 and current_attack == AttackKind.NONE:
		attack_heavy_buffer = 0.0
		if absf(input_x) > 0.05:
			_update_facing(int(sign(input_x)))
		if not is_on_floor():
			last_charge_ratio = 0.45
			_start_attack(AttackKind.HEAVY, true)
		else:
			is_charging_heavy = true
			charge_time = 0.0
			_charge_peak_vibrated = false
			is_landing = false
			sprite.speed_scale = 1.0
			sprite.play("attack_heavy")
			sprite.pause()
			sprite.frame = 2
			AudioManager.play_sfx("charge_start", -6.0, 0.05)
			GameConfig.vibrate_joypad(device_type, joypad_id, 0.46, 0.32, 0.12)
		return

	if attack_kick_buffer > 0.0 and current_attack == AttackKind.NONE:
		attack_kick_buffer = 0.0
		if absf(input_x) > 0.05:
			_update_facing(int(sign(input_x)))
		_start_attack(AttackKind.KICK, not is_on_floor())
		return

	if attack_basic_buffer > 0.0 and current_attack == AttackKind.NONE:
		attack_basic_buffer = 0.0
		if absf(input_x) > 0.05:
			_update_facing(int(sign(input_x)))
		if (device_type == "keyboard" or device_type == "any") and GameConfig.is_holding_down(device_type, joypad_id):
			_start_attack(AttackKind.KICK, not is_on_floor())
		else:
			_start_attack(AttackKind.JAB, not is_on_floor())


func _start_attack(kind: AttackKind, is_aerial: bool = false) -> void:
	current_attack = kind
	active_hit_phase = 0
	hit_targets.clear()
	is_landing = false
	is_double_jumping = false
	if kind != AttackKind.JAB:
		queued_kick_followup = false
	sprite.position = Vector3(0.0, 0.638, 0.0)
	sprite.modulate = _get_active_sprite_tint()

	if is_aerial and not air_stall_used:
		air_stall_used = true
		velocity.y = maxf(velocity.y, 2.2 if kind == AttackKind.KICK else 1.8)

	if kind == AttackKind.JAB:
		sprite.speed_scale = 1.2 if is_aerial else 1.0
		attack_failsafe_timer = 0.32
		attack_hitbox.position.x = 0.68 * facing_dir
		sprite.play("attack_jab")
		AudioManager.play_sfx("punch_swing", -5.5 if device_type != "ai" else -9.0, 0.12)
		velocity.x += facing_dir * (0.9 if is_aerial else 1.35)
	elif kind == AttackKind.KICK:
		sprite.speed_scale = 1.15 if is_aerial else 1.0
		attack_failsafe_timer = 0.52
		attack_hitbox.position.x = 0.80 * facing_dir
		sprite.play("attack_kick")
		AudioManager.play_sfx("dash", -5.0 if device_type != "ai" else -8.5, 0.10)
		AudioManager.play_sfx("punch_swing", -3.8 if device_type != "ai" else -7.5, 0.08)
		velocity.x = facing_dir * maxf(absf(velocity.x), 4.6 if is_aerial else 4.2)
		if not is_aerial:
			velocity.y = maxf(velocity.y, 2.0)
	elif kind == AttackKind.HEAVY:
		sprite.speed_scale = 1.15 if is_aerial else 1.0
		attack_failsafe_timer = 0.55
		attack_hitbox.position.x = 0.72 * facing_dir
		sprite.play("attack_heavy")
		sprite.frame = 2 if is_aerial else 3
		AudioManager.play_sfx("punch_swing", -3.5 if device_type != "ai" else -7.5, 0.08)
		velocity.x += facing_dir * (2.2 if is_aerial else (2.8 + 2.2 * last_charge_ratio))


func _check_attack_hitbox() -> void:
	var frame := sprite.frame
	var hit_phase := 0
	var damage_pct := 0.0
	var base_kb := 0.0
	var kb_scaling := 0.0
	var kb_dir := Vector3(facing_dir, 0.38, 0.0)
	var is_heavy := false

	if current_attack == AttackKind.JAB:
		if frame >= 1 and frame <= 2:
			hit_phase = 1
			damage_pct = 7.5
			base_kb = 3.4
			kb_scaling = 2.2
			kb_dir = Vector3(facing_dir, 0.25, 0.0)
	elif current_attack == AttackKind.KICK:
		if frame >= 2 and frame <= 4:
			hit_phase = 1
			damage_pct = 12.0
			base_kb = 6.0
			kb_scaling = 4.4
			kb_dir = Vector3(facing_dir, 0.44, 0.0)
	elif current_attack == AttackKind.HEAVY:
		if frame >= 4 and frame <= 5:
			hit_phase = 1
			is_heavy = true
			damage_pct = lerpf(16.0, 28.0, last_charge_ratio)
			base_kb = lerpf(7.4, 11.0, last_charge_ratio)
			kb_scaling = lerpf(6.2, 9.8, last_charge_ratio)
			kb_dir = Vector3(facing_dir, 0.58, 0.0)

	if hit_phase == 0:
		return

	if hit_phase != active_hit_phase:
		active_hit_phase = hit_phase
		hit_targets.clear()

	for body in attack_hitbox.get_overlapping_bodies():
		if body == self or body in hit_targets:
			continue
		# Sin fuego amigo entre compañeros del mismo bando (2v2 / 3v3)
		if body is PlayerFighter3D and (body as PlayerFighter3D).team == team:
			continue
		if body.has_method("apply_hit"):
			hit_targets.append(body)
			var atk_mult := power_mult
			if device_type == "ai":
				atk_mult *= ai_power_mult
			var connected: bool = body.apply_hit(damage_pct * atk_mult, kb_dir, base_kb * atk_mult, kb_scaling * atk_mult, is_heavy)
			if connected:
				if is_heavy:
					GameConfig.vibrate_joypad(device_type, joypad_id, 0.96, 0.85 + 0.15 * last_charge_ratio, 0.25)
				elif current_attack == AttackKind.KICK:
					GameConfig.vibrate_joypad(device_type, joypad_id, 0.86, 0.75, 0.18)
				else:
					GameConfig.vibrate_joypad(device_type, joypad_id, 0.72, 0.56, 0.14)
				landed_hit.emit(body, is_heavy, last_charge_ratio if is_heavy else 0.0)
				if is_instance_valid(EventManager):
					EventManager.emit_fighter_hit(self, body, damage_pct * power_mult, is_heavy, last_charge_ratio if is_heavy else 0.0, (body as Node3D).global_position)


func _update_facing(dir: int) -> void:
	facing_dir = dir
	sprite.flip_h = (facing_dir < 0)
	attack_hitbox.position.x = 0.65 * facing_dir


func _update_animation(input_x: float) -> void:
	if is_dashing or is_charging_heavy or current_attack != AttackKind.NONE or is_blocking:
		return

	sprite.speed_scale = 1.0

	if not is_on_floor():
		if is_double_jumping:
			if sprite.animation != "front_flip":
				sprite.play("front_flip")
		elif velocity.y > 0.0:
			if sprite.animation != "jump_up":
				sprite.play("jump_up")
		else:
			if sprite.animation != "fall":
				sprite.play("fall")
		return

	if is_landing:
		if sprite.animation != "land":
			sprite.play("land")
		return

	if absf(input_x) > 0.05:
		if sprite.animation != "run":
			sprite.play("run")
	else:
		if sprite.animation != "idle":
			sprite.play("idle")


func _on_animation_finished() -> void:
	match sprite.animation:
		"front_flip":
			is_double_jumping = false
			if not is_on_floor() and velocity.y <= 0.0:
				sprite.play("fall")
		"land":
			is_landing = false
		"attack_jab":
			var chain_kick: bool = queued_kick_followup or attack_kick_buffer > 0.0
			_cancel_attack()
			if chain_kick:
				attack_kick_buffer = 0.0
				combo_chain_window = 0.0
				_start_attack(AttackKind.KICK, not is_on_floor())
			else:
				combo_chain_window = 0.42
		"attack_kick", "attack_heavy":
			combo_chain_window = 0.0
			_cancel_attack()


func _sync_visual_fx(delta: float) -> void:
	shield_mesh.visible = is_blocking and shield_hp > 0.0
	if shield_mesh.visible:
		var ratio := clampf(shield_hp / max_shield, 0.0, 1.0)
		var sc := lerpf(0.55, 1.05, ratio)
		shield_mesh.scale = Vector3(sc, sc, sc)

	# El anillo plano y el haz vertical se retiran: el portador destaca con tinte amarillo + partículas doradas
	carrier_ring.visible = false
	_ensure_carrier_fx()
	if _carrier_sparks:
		_carrier_sparks.emitting = has_keycard and visible and not is_ko_waiting

	stun_halo.visible = stun_timer > 0.0
	if stun_halo.visible:
		stun_halo.rotate_y(delta * 6.5)

	charge_ring.visible = is_charging_heavy
	if is_charging_heavy:
		var cr := clampf(charge_time / max_charge_time, 0.0, 1.0)
		var s := lerpf(1.35, 0.6, cr)
		charge_ring.scale = Vector3(s, s, s)
		charge_ring.rotate_z(delta * 5.0)
	_sync_outline_shader()


func can_pick_keycard() -> bool:
	return visible and not is_ko_waiting and not controls_locked and stun_timer <= 0.0 and hitstun_timer <= 0.0


func set_has_keycard(carried: bool) -> void:
	var gained: bool = carried and not has_keycard
	has_keycard = carried
	fighter_light.light_energy = 2.6 if carried else 1.5
	fighter_light.omni_range = 5.2 if carried else 4.0
	fighter_light.light_color = CARRIER_GOLD_LIGHT if carried else NEUTRAL_FIGHTER_LIGHT
	if sprite and flash_timer <= 0.0 and stun_timer <= 0.0 and not is_dashing and not is_charging_heavy:
		sprite.modulate = _get_active_sprite_tint()
	if gained:
		GameConfig.vibrate_joypad(device_type, joypad_id, 0.82, 0.68, 0.20)
	_sync_visual_fx(0.0)


func apply_hit(damage_pct: float, direction: Vector3, base_force: float, kb_scaling: float, force_drop_keycard: bool = false) -> bool:
	if is_invulnerable or controls_locked or is_ko_waiting:
		return false

	if is_blocking and shield_hp > 0.0:
		var shield_damage := damage_pct * (2.6 if force_drop_keycard else 1.8)
		shield_hp = maxf(0.0, shield_hp - shield_damage)
		shield_regen_wait = shield_regen_delay
		shield_changed.emit(shield_hp, max_shield)
		velocity.x = signf(direction.x) * 2.6
		if shield_hp <= 0.0:
			_trigger_shield_break(direction)
		else:
			AudioManager.play_sfx("shield_block", -2.5, 0.06)
			GameConfig.vibrate_joypad(device_type, joypad_id, 0.72, 0.78, 0.16)
		return true

	instability = clampf(instability + damage_pct, 0.0, 300.0)
	instability_changed.emit(instability)

	var force_mult := kb_taken_mult
	if device_type == "ai":
		force_mult *= ai_kb_resist_mult
	var total_force := (base_force + (instability / 100.0) * kb_scaling) * force_mult
	var dir_2d := Vector3(direction.x, direction.y, 0.0).normalized()
	velocity = dir_2d * total_force
	hitstun_timer = clampf(0.16 + (instability / 300.0) * 0.36, 0.16, 0.52)
	flash_timer = 0.14
	sprite.modulate = Color(2.3, 2.3, 2.3, 1.0)
	_cancel_attack()
	sprite.play("hurt")
	if force_drop_keycard:
		GameConfig.vibrate_joypad(device_type, joypad_id, 1.0, 0.95, 0.28)
	else:
		GameConfig.vibrate_joypad(device_type, joypad_id, 0.85, 0.72, 0.18)

	if force_drop_keycard and has_keycard:
		var launch_x := (signf(direction.x) if absf(direction.x) > 0.1 else float(-facing_dir)) * 4.5
		keycard_drop_requested.emit(self, Vector3(launch_x, 6.6, 0.0))

	return true


func _trigger_shield_break(direction: Vector3) -> void:
	is_blocking = false
	ai_block_timer = 0.0
	_cancel_attack()
	stun_timer = shield_break_stun
	velocity = Vector3(signf(direction.x) * 3.4, 4.0, 0.0)
	GameConfig.vibrate_joypad(device_type, joypad_id, 1.0, 1.0, 0.42)
	shield_broken.emit(self)
	if is_instance_valid(EventManager):
		EventManager.emit_fighter_shield_broken(self, global_position)
	if has_keycard:
		keycard_drop_requested.emit(self, Vector3(-facing_dir * 4.0, 6.8, 0.0))


func set_ko_state(waiting: bool) -> void:
	is_ko_waiting = waiting
	visible = not waiting
	set_physics_process(not waiting)
	$CollisionShape3D.set_deferred("disabled", waiting)


func respawn_at(pos: Vector3, with_invuln: bool = true) -> void:
	global_position = Vector3(pos.x, pos.y, 0.0)
	velocity = Vector3.ZERO
	instability = 0.0
	instability_changed.emit(instability)
	shield_hp = max_shield
	shield_changed.emit(shield_hp, max_shield)
	jumps_left = max_jumps
	is_double_jumping = false
	air_stall_used = false
	is_dashing = false
	is_blocking = false
	_cancel_attack()
	_clear_input_buffers()
	hitstun_timer = 0.0
	stun_timer = 0.0
	flash_timer = 0.0
	dash_cd_timer = 0.0
	dash_cooldown_changed.emit(0.0, dash_cooldown)
	sprite.position = Vector3(0.0, 0.638, 0.0)
	sprite.modulate = _get_active_sprite_tint()
	status_label.visible = false
	set_ko_state(false)
	sprite.play("idle" if is_on_floor() else "fall")
	_sync_visual_fx(0.0)
	if is_instance_valid(EventManager):
		EventManager.emit_fighter_respawned(self, global_position)

	if with_invuln:
		is_invulnerable = true
		var tween := create_tween()
		for i in range(6):
			tween.tween_property(sprite, "modulate:a", 0.35, 0.08)
			tween.tween_property(sprite, "modulate:a", 1.0, 0.08)
		tween.tween_callback(func() -> void:
			is_invulnerable = false
			sprite.modulate = _get_active_sprite_tint()
		)

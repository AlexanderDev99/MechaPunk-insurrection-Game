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
signal parried_hit(attacker: Node)
signal combo_updated(combo_count: int, move_label: String)
signal keycard_drop_requested(fighter: Node, launch_velocity: Vector3)
signal shield_broken(fighter: Node)
signal ping_requested(fighter: Node)
signal weapon_state_changed(weapon_id: String, ammo: int, max_ammo: int, time_left: float, max_time: float)

enum AttackKind {
	NONE,
	JAB,
	KICK,
	HEAVY,
	COMBO_2,
	COMBO_FINISHER,
	UPPERCUT,
	LOW_SWEEP,
	AIR_SPIKE,
	DASH_STRIKE,
	PLASMA_BURST,
	PLASMA_ORB,
	HAMMER_QUICK,
	HAMMER_CHARGE_SLAM,
	GRENADE_PLANT,
}

@export var slot_index: int = 0
@export var player_tag: String = "P1"
@export var team: String = "fugitives"
@export var device_type: String = "keyboard" # "keyboard", "joypad", "ai"
@export var joypad_id: int = -1

@export_group("Movimiento (metros / segundo)")
@export var move_speed: float = float(CombatTuning.MOVEMENT["move_speed"])
@export var carrier_speed_multiplier: float = float(CombatTuning.MOVEMENT["carrier_speed_multiplier"])
@export var ground_accel: float = float(CombatTuning.MOVEMENT["ground_accel"])
@export var ground_friction: float = float(CombatTuning.MOVEMENT["ground_friction"])
@export var air_accel: float = float(CombatTuning.MOVEMENT["air_accel"])
@export var air_drag: float = float(CombatTuning.MOVEMENT["air_drag"])

@export_group("Salto y Gravedad")
@export var jump_velocity: float = float(CombatTuning.MOVEMENT["jump_velocity"])
@export var double_jump_velocity: float = float(CombatTuning.MOVEMENT["double_jump_velocity"])
@export var gravity: float = float(CombatTuning.MOVEMENT["gravity"])
@export var fast_fall_gravity: float = float(CombatTuning.MOVEMENT["fast_fall_gravity"])
@export var max_fall_speed: float = float(CombatTuning.MOVEMENT["max_fall_speed"])
@export var max_fast_fall_speed: float = float(CombatTuning.MOVEMENT["max_fast_fall_speed"])
@export var max_jumps: int = int(CombatTuning.MOVEMENT["max_jumps"])
@export var coyote_time: float = float(CombatTuning.MOVEMENT["coyote_time"])
@export var jump_buffer_time: float = float(CombatTuning.MOVEMENT["jump_buffer_time"])

@export_group("Dash (GDD: 1.5s enfriamiento)")
@export var dash_speed: float = float(CombatTuning.MOVEMENT["dash_speed"])
@export var dash_duration: float = float(CombatTuning.MOVEMENT["dash_duration"])
@export var dash_cooldown: float = float(CombatTuning.MOVEMENT["dash_cooldown"])

@export_group("Escudo y Combate")
@export var max_charge_time: float = float(CombatTuning.DEFENSE["max_charge_time"])
@export var max_shield: float = float(CombatTuning.DEFENSE["max_shield"])
@export var shield_drain_rate: float = float(CombatTuning.DEFENSE["shield_drain_rate"])
@export var shield_regen_rate: float = float(CombatTuning.DEFENSE["shield_regen_rate"])
@export var shield_regen_delay: float = float(CombatTuning.DEFENSE["shield_regen_delay"])
@export var shield_break_stun: float = float(CombatTuning.DEFENSE["shield_break_stun"])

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
var combo_step: int = 0
var queued_kick_followup: bool = false
var queued_followup_kind: AttackKind = AttackKind.NONE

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
var _hit_connected_this_attack: bool = false
var _attack_elapsed: float = 0.0
var _hit_cancel_ready: bool = false
var _using_custom_attack_anim: bool = false

var shield_hp: float = 100.0
var is_blocking: bool = false
var _was_blocking: bool = false
var parry_window_timer: float = 0.0
var parry_cooldown_timer: float = 0.0
var shield_regen_wait: float = 0.0
var stun_timer: float = 0.0
var last_hit_was_blocked: bool = false

var combo_count: int = 0
var combo_reset_timer: float = 0.0
var combo_last_move: String = ""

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
var archetype: String = "balanced"
var combo_speed_mult: float = 1.0
var shield_damage_mult: float = 1.0
var air_combo_bonus: float = 1.0

const PARRY_WINDOW: float = 0.16
const PARRY_COOLDOWN: float = 0.38
const COMBO_RESET_TIME: float = 1.75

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

# Armamento aleatorio en arena (Fase 3)
var active_weapon_id: String = ""
var weapon_ammo: int = 0
var weapon_max_ammo: int = 0
var weapon_time_left: float = 0.0
var weapon_max_time: float = 0.0
var weapon_cd_timer: float = 0.0
var _charge_weapon_mode: String = "" # "", "plasma", "hammer"
var _weapon_hud_sync_accum: float = 0.0
var _pending_clear_weapon: bool = false
var weapon_spawner_ref: Node = null
var _weapon_fallback_sprite: Sprite3D = null

# Caches de escena inyectados por Arena3D (evita get_nodes_in_group() por frame)
var _cached_fighters: Array = []
var _cached_oneway_platforms: Array[Node3D] = []
var _cached_supply_crates: Array = []
var _has_arena_caches: bool = false


func set_arena_caches(fighters_list: Array, oneway_list: Array[Node3D], crates_list: Array) -> void:
	_cached_fighters = fighters_list
	_cached_oneway_platforms = oneway_list
	_cached_supply_crates = crates_list
	_has_arena_caches = true


func get_cached_fighters() -> Array:
	if _has_arena_caches:
		return _cached_fighters
	return get_tree().get_nodes_in_group("fighters") if get_tree() else []


func get_cached_oneway_platforms() -> Array[Node3D]:
	if _has_arena_caches:
		return _cached_oneway_platforms
	var out: Array[Node3D] = []
	if get_tree():
		for p in get_tree().get_nodes_in_group("oneway_platforms"):
			if p is Node3D:
				out.append(p as Node3D)
	return out


func get_cached_supply_crates() -> Array:
	if _has_arena_caches:
		return _cached_supply_crates
	return get_tree().get_nodes_in_group("supply_crates") if get_tree() else []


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
	_ensure_weapon_fallback_sprite()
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
	# El color asignado al jugador se aplica al contorno, escudo y aro de ataque cargado
	_tint_mesh_material(shield_mesh, Color(player_color.r, player_color.g, player_color.b, 0.28), player_color, 2.2)
	_tint_mesh_material(charge_ring, Color(player_color.r, player_color.g, player_color.b, 0.78), player_color, 3.0)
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
	team = GameConfig.get_slot_effective_team(slot_data)
	team_color = GameConfig.get_faction_color(team)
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
	archetype = String(cfg.get("archetype", "balanced"))
	combo_speed_mult = float(cfg.get("combo_speed_mult", 1.0))
	shield_damage_mult = float(cfg.get("shield_damage_mult", 1.0))
	air_combo_bonus = float(cfg.get("air_combo_bonus", 1.0))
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
			attack_basic_buffer = 0.16
		"attack_kick":
			if current_attack in [AttackKind.JAB, AttackKind.DASH_STRIKE, AttackKind.COMBO_2]:
				queued_kick_followup = true
				queued_followup_kind = AttackKind.COMBO_FINISHER
			else:
				attack_kick_buffer = 0.16
		"attack_heavy":
			attack_heavy_buffer = 0.14
		"dash":
			dash_buffer_timer = 0.12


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
	var holding_up := GameConfig.is_holding_up(device_type, joypad_id)
	var holding_block := GameConfig.is_holding_block(device_type, joypad_id)
	var holding_jump := GameConfig.is_holding_jump(device_type, joypad_id)
	var holding_rt := GameConfig.is_holding_dash_trigger(device_type, joypad_id)
	var effective_speed := move_speed * (carrier_speed_multiplier if has_keycard else 1.0)

	# Flanco para gatillo RT (dash) en mando
	if holding_rt and not _prev_rt_held:
		dash_buffer_timer = 0.12
	var jump_just_released := _prev_jump_held and not holding_jump
	_prev_rt_held = holding_rt
	_prev_down_held = holding_down
	_prev_jump_held = holding_jump

	var weapon_charge_locked: bool = is_charging_heavy and (_charge_weapon_mode == "hammer" or _charge_weapon_mode == "plasma")

	# Dash direccional (bloqueado mientras carga el arma o el martillo 0.5s)
	if not weapon_charge_locked and dash_buffer_timer > 0.0 and dash_cd_timer <= 0.0 and not is_dashing:
		dash_buffer_timer = 0.0
		_start_dash(input_x)

	if is_dashing:
		# Dash + Ataque cancela el dash en un Dash Strike limpio que abre combo (solo sin arma activa)
		if active_weapon_id == "" and (attack_basic_buffer > 0.0 or attack_kick_buffer > 0.0) and dash_timer < dash_duration - 0.025:
			attack_basic_buffer = 0.0
			attack_kick_buffer = 0.0
			is_dashing = false
			is_invulnerable = false
			sprite.modulate = _get_active_sprite_tint()
			if absf(input_x) > 0.05:
				_update_facing(int(sign(input_x)))
			_start_attack(AttackKind.DASH_STRIKE, not is_on_floor())
		else:
			_process_dash(delta)
			move_and_slide()
			_update_animation(input_x)
			_sync_visual_fx(delta)
			return

	# Escudo / Bloqueo defensivo (con ventana inicial de Parry Perfecto de 0.16s)
	if not weapon_charge_locked and holding_block and is_on_floor() and current_attack == AttackKind.NONE and not is_charging_heavy and shield_hp > 0.0:
		if not _was_blocking and parry_cooldown_timer <= 0.0:
			parry_window_timer = PARRY_WINDOW
			parry_cooldown_timer = PARRY_COOLDOWN
		is_blocking = true
		_was_blocking = true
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
		_was_blocking = false
		parry_window_timer = 0.0

	if shield_regen_wait <= 0.0 and shield_hp < max_shield:
		shield_hp = minf(max_shield, shield_hp + shield_regen_rate * delta)
		shield_changed.emit(shield_hp, max_shield)

	# Si el jugador presiona Arriba + Ataque a la vez en el suelo (teclado W+J), priorizar Uppercut sin saltar accidentalmente
	var want_grounded_uppercut := is_on_floor() and holding_up and current_attack == AttackKind.NONE and (attack_basic_buffer > 0.0 or attack_kick_buffer > 0.0)
	if want_grounded_uppercut:
		jump_buffer_timer = 0.0

	# Salto parabólico y Doble Salto (Front Flip) + Jump-Cancel tras Uppercut/Barrida que conectan
	var can_cancel_for_jump := (current_attack == AttackKind.NONE) \
		or (not is_on_floor() and jumps_left > 0) \
		or (_hit_cancel_ready and current_attack in [AttackKind.UPPERCUT, AttackKind.LOW_SWEEP, AttackKind.JAB, AttackKind.COMBO_2]) \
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

	# Combate terrestre, direccional y aéreo
	_handle_combat_input(delta, input_x, holding_up, holding_down)

	# Movimiento horizontal
	if is_charging_heavy:
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
		var charge_ratio := clampf(charge_time / _get_active_charge_max(), 0.0, 1.0)
		sprite.position = Vector3(randf_range(-0.04, 0.04) * charge_ratio, 0.638, 0.0)
		if flash_timer <= 0.0:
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
		if is_blocking:
			is_blocking = false
			_was_blocking = false
			parry_window_timer = 0.0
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
		var cr := clampf(charge_time / maxf(_get_active_charge_max(), 0.1), 0.0, 1.0)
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
	for n in get_cached_fighters():
		if is_instance_valid(n) and n is PlayerFighter3D and n != self and n.visible and not n.is_ko_waiting:
			var other := n as PlayerFighter3D
			if other.team == team:
				continue
			var d := global_position.distance_squared_to(other.global_position)
			if d < best_d:
				best_d = d
				best = other
	return best


func ai_start_block(duration: float = 0.28) -> void:
	if not is_on_floor() or current_attack != AttackKind.NONE or is_charging_heavy or shield_hp <= 0.0:
		return
	if not _was_blocking and parry_cooldown_timer <= 0.0:
		parry_window_timer = PARRY_WINDOW
		parry_cooldown_timer = PARRY_COOLDOWN
	is_blocking = true
	_was_blocking = true
	ai_block_timer = maxf(ai_block_timer, duration)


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
	for p in get_cached_oneway_platforms():
		if is_instance_valid(p):
			var half_w: float = float(p.get_meta("half_width", 1.85))
			if absf(global_position.x - p.global_position.x) < (half_w + 0.32):
				if global_position.y < p.global_position.y - top_tol and global_position.y > p.global_position.y - 1.45:
					inside_underside = true
					break
	var enable_oneway := (velocity.y <= 0.15) and (not inside_underside)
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
		if combo_chain_window <= 0.0:
			combo_step = 0
	if parry_window_timer > 0.0:
		parry_window_timer = maxf(0.0, parry_window_timer - delta)
	if parry_cooldown_timer > 0.0:
		parry_cooldown_timer = maxf(0.0, parry_cooldown_timer - delta)
	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0 and combo_count > 0:
			_reset_combo()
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
		_attack_elapsed += delta
		if _hit_connected_this_attack and _attack_elapsed >= 0.085:
			_hit_cancel_ready = true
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
	if weapon_cd_timer > 0.0:
		weapon_cd_timer = maxf(0.0, weapon_cd_timer - delta)
	if active_weapon_id != "" and weapon_max_time > 0.0:
		weapon_time_left = maxf(0.0, weapon_time_left - delta)
		_weapon_hud_sync_accum += delta
		if _weapon_hud_sync_accum >= 0.10:
			_weapon_hud_sync_accum = 0.0
			_emit_weapon_state()
		if weapon_time_left <= 0.0:
			_pending_clear_weapon = true
	if _pending_clear_weapon and current_attack == AttackKind.NONE and not is_charging_heavy:
		clear_weapon()


func _clear_input_buffers() -> void:
	jump_buffer_timer = 0.0
	attack_basic_buffer = 0.0
	attack_kick_buffer = 0.0
	attack_heavy_buffer = 0.0
	dash_buffer_timer = 0.0
	drop_buffer_timer = 0.0
	queued_kick_followup = false
	queued_followup_kind = AttackKind.NONE


func _cancel_attack() -> void:
	current_attack = AttackKind.NONE
	attack_failsafe_timer = 0.0
	_attack_elapsed = 0.0
	_hit_connected_this_attack = false
	_hit_cancel_ready = false
	_using_custom_attack_anim = false
	is_charging_heavy = false
	_charge_weapon_mode = ""
	charge_time = 0.0
	_charge_peak_vibrated = false
	queued_kick_followup = false
	queued_followup_kind = AttackKind.NONE
	active_hit_phase = 0
	hit_targets.clear()
	sprite.speed_scale = 1.0
	attack_hitbox.position.x = 0.65 * facing_dir
	attack_hitbox.position.y = 0.72
	attack_hitbox.scale = Vector3.ONE


func _reset_combo() -> void:
	combo_count = 0
	combo_reset_timer = 0.0
	combo_last_move = ""
	combo_updated.emit(0, "")


func _apply_gravity(delta: float, fast_fall: bool) -> void:
	if is_on_floor():
		return
	var g := fast_fall_gravity if fast_fall else gravity
	var max_v := max_fast_fall_speed if fast_fall else max_fall_speed
	velocity.y = maxf(velocity.y - g * delta, -max_v)


func _start_drop_through() -> void:
	# Las plataformas elevadas no son atravesables hacia abajo; se mantiene método vacío por compatibilidad.
	drop_through_timer = 0.0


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


func _handle_combat_input(delta: float, input_x: float, holding_up: bool = false, holding_down: bool = false) -> void:
	if is_charging_heavy:
		charge_time += delta
		var c_max: float = _get_active_charge_max()
		if not _charge_peak_vibrated and charge_time >= c_max * 0.90:
			_charge_peak_vibrated = true
			GameConfig.vibrate_joypad(device_type, joypad_id, 0.78, 0.66, 0.18)

		if _charge_weapon_mode == "hammer":
			if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"hammer_charge"):
				if sprite.animation != &"hammer_charge":
					sprite.play(&"hammer_charge")
					sprite.pause()
				var ratio_h: float = clampf(charge_time / c_max, 0.0, 0.999)
				sprite.frame = clampi(int(ratio_h * 3.0), 0, 2)
			if (not is_on_floor()) or (device_type != "ai" and not GameConfig.is_holding_heavy(device_type, joypad_id)):
				_cancel_attack()
				return
			if charge_time >= c_max:
				last_charge_ratio = 1.0
				is_charging_heavy = false
				_charge_peak_vibrated = false
				_charge_weapon_mode = ""
				_consume_weapon_ammo(2)
				_start_attack(AttackKind.HAMMER_CHARGE_SLAM, false)
			return

		if _charge_weapon_mode == "plasma":
			if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"plasma_charge"):
				if sprite.animation != &"plasma_charge":
					sprite.play(&"plasma_charge")
					sprite.pause()
				var ratio_p: float = clampf(charge_time / c_max, 0.0, 0.999)
				sprite.frame = clampi(int(ratio_p * 3.0), 0, 2)
			if device_type != "ai" and not GameConfig.is_holding_heavy(device_type, joypad_id):
				_cancel_attack()
				return
			if charge_time >= c_max:
				is_charging_heavy = false
				_charge_peak_vibrated = false
				_charge_weapon_mode = ""
				_consume_weapon_ammo(3)
				_start_attack(AttackKind.PLASMA_ORB, not is_on_floor())
			return

		if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"attack_heavy"):
			if sprite.animation != &"attack_heavy":
				sprite.play(&"attack_heavy")
				sprite.pause()
			var ratio_u: float = clampf(charge_time / max_charge_time, 0.0, 0.999)
			sprite.set_frame_and_progress(clampi(int(ratio_u * 3.0), 0, 2), 0.0)
		if (not GameConfig.is_holding_heavy(device_type, joypad_id)) or (not is_on_floor()) or charge_time >= max_charge_time:
			last_charge_ratio = clampf(charge_time / max_charge_time, 0.0, 1.0)
			is_charging_heavy = false
			_charge_peak_vibrated = false
			_start_attack(AttackKind.HEAVY, not is_on_floor())
		return

	if active_weapon_id != "" and current_attack == AttackKind.NONE:
		if _handle_weapon_combat_input(input_x):
			return

	# Hit-cancel fluido y buffer de cadena durante golpes de combo (Golpe 1 -> Golpe 2 -> Finisher / Direccionales)
	if current_attack in [AttackKind.JAB, AttackKind.DASH_STRIKE, AttackKind.COMBO_2]:
		if attack_basic_buffer > 0.0:
			attack_basic_buffer = 0.0
			if holding_up:
				queued_followup_kind = AttackKind.UPPERCUT
			elif holding_down:
				queued_followup_kind = AttackKind.AIR_SPIKE if not is_on_floor() else AttackKind.LOW_SWEEP
			elif current_attack == AttackKind.COMBO_2:
				queued_followup_kind = AttackKind.COMBO_FINISHER
			else:
				queued_followup_kind = AttackKind.COMBO_2
		elif attack_kick_buffer > 0.0 or queued_kick_followup:
			attack_kick_buffer = 0.0
			queued_kick_followup = false
			queued_followup_kind = AttackKind.COMBO_FINISHER

		if _hit_cancel_ready and queued_followup_kind != AttackKind.NONE:
			var next_kind: AttackKind = queued_followup_kind
			_cancel_attack()
			if absf(input_x) > 0.05:
				_update_facing(int(sign(input_x)))
			combo_chain_window = 0.0
			_start_attack(next_kind, not is_on_floor())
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
			attack_kick_buffer = 0.0
			is_landing = false
			sprite.speed_scale = 1.0
			sprite.play(&"attack_heavy")
			sprite.pause()
			sprite.set_frame_and_progress(0, 0.0)
			AudioManager.play_sfx("charge_start", -6.0, 0.05)
			GameConfig.vibrate_joypad(device_type, joypad_id, 0.46, 0.32, 0.12)
		return

	if attack_kick_buffer > 0.0 and current_attack == AttackKind.NONE:
		attack_kick_buffer = 0.0
		if absf(input_x) > 0.05:
			_update_facing(int(sign(input_x)))
		if holding_up:
			_start_attack(AttackKind.UPPERCUT, not is_on_floor())
		elif holding_down and not is_on_floor():
			_start_attack(AttackKind.AIR_SPIKE, true)
		elif holding_down and is_on_floor():
			_start_attack(AttackKind.LOW_SWEEP, false)
		elif combo_chain_window > 0.0 and combo_step >= 1:
			combo_chain_window = 0.0
			combo_step = 0
			_start_attack(AttackKind.COMBO_FINISHER, not is_on_floor())
		else:
			_start_attack(AttackKind.KICK, not is_on_floor())
		return

	if attack_basic_buffer > 0.0 and current_attack == AttackKind.NONE:
		attack_basic_buffer = 0.0
		if absf(input_x) > 0.05:
			_update_facing(int(sign(input_x)))
		if holding_up:
			_start_attack(AttackKind.UPPERCUT, not is_on_floor())
		elif holding_down:
			_start_attack(AttackKind.AIR_SPIKE if not is_on_floor() else AttackKind.LOW_SWEEP, not is_on_floor())
		elif combo_chain_window > 0.0 and combo_step == 1:
			combo_chain_window = 0.0
			_start_attack(AttackKind.COMBO_2, not is_on_floor())
		elif combo_chain_window > 0.0 and combo_step == 2:
			combo_chain_window = 0.0
			combo_step = 0
			_start_attack(AttackKind.COMBO_FINISHER, not is_on_floor())
		else:
			_start_attack(AttackKind.JAB, not is_on_floor())


func _play_attack_anim(preferred_anim: StringName, fallback_anim: StringName, base_speed: float, fallback_start_frame: int = 0, custom_start_frame: int = 0) -> void:
	var has_custom: bool = sprite.sprite_frames != null and sprite.sprite_frames.has_animation(preferred_anim)
	_using_custom_attack_anim = has_custom
	sprite.speed_scale = base_speed * combo_speed_mult
	var target_anim: StringName = preferred_anim if has_custom else fallback_anim
	var start_f: int = custom_start_frame if has_custom else fallback_start_frame
	sprite.play(target_anim)
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(target_anim):
		var fc: int = sprite.sprite_frames.get_frame_count(target_anim)
		sprite.set_frame_and_progress(clampi(start_f, 0, maxi(fc - 1, 0)), 0.0)


func _get_attack_move_label(kind: AttackKind) -> String:
	match kind:
		AttackKind.JAB:
			return "JAB"
		AttackKind.COMBO_2:
			return "GANCHO"
		AttackKind.COMBO_FINISHER:
			return "FINISHER"
		AttackKind.KICK:
			return "PATADA"
		AttackKind.HEAVY:
			return "CARGADO"
		AttackKind.UPPERCUT:
			return "UPPERCUT"
		AttackKind.LOW_SWEEP:
			return "BARRIDA"
		AttackKind.AIR_SPIKE:
			return "METEORO"
		AttackKind.DASH_STRIKE:
			return "DASH STRIKE"
		AttackKind.PLASMA_BURST:
			return "RÁFAGA PLASMA"
		AttackKind.PLASMA_ORB:
			return "BOLA PLASMA"
		AttackKind.HAMMER_QUICK:
			return "MARTILLO"
		AttackKind.HAMMER_CHARGE_SLAM:
			return "IMPACTO MARTILLO"
		AttackKind.GRENADE_PLANT:
			return "GRANADA"
	return "GOLPE"


func _start_attack(kind: AttackKind, is_aerial: bool = false) -> void:
	current_attack = kind
	active_hit_phase = 0
	_attack_elapsed = 0.0
	_hit_connected_this_attack = false
	_hit_cancel_ready = false
	_using_custom_attack_anim = false
	hit_targets.clear()
	is_landing = false
	is_double_jumping = false
	if not (kind in [AttackKind.JAB, AttackKind.DASH_STRIKE, AttackKind.COMBO_2]):
		queued_kick_followup = false
		queued_followup_kind = AttackKind.NONE
	sprite.position = Vector3(0.0, 0.638, 0.0)
	sprite.modulate = _get_active_sprite_tint()
	attack_hitbox.position.y = 0.72

	if is_aerial and not air_stall_used and kind != AttackKind.AIR_SPIKE:
		air_stall_used = true
		velocity.y = maxf(velocity.y, 2.3 if kind in [AttackKind.KICK, AttackKind.COMBO_FINISHER] else 1.8)

	var ai_vol_offset: float = 0.0 if device_type != "ai" else -3.5

	match kind:
		AttackKind.JAB:
			var t_jab: Dictionary = CombatTuning.ATTACKS["jab"]
			attack_failsafe_timer = float(t_jab["failsafe"]) / combo_speed_mult
			attack_hitbox.position.x = float(t_jab["hitbox_x"]) * facing_dir
			_play_attack_anim(&"attack_jab", &"attack_jab", 1.24 if is_aerial else 1.08, 0)
			AudioManager.play_sfx("punch_swing", -5.5 + ai_vol_offset, 0.12)
			velocity.x += facing_dir * (0.95 if is_aerial else 1.55)
		AttackKind.COMBO_2:
			var t_c2: Dictionary = CombatTuning.ATTACKS["combo_2"]
			attack_failsafe_timer = float(t_c2["failsafe"]) / combo_speed_mult
			attack_hitbox.position.x = float(t_c2["hitbox_x"]) * facing_dir
			_play_attack_anim(&"attack_dash_strike", &"attack_heavy", 1.48 if is_aerial else 1.38, 2)
			AudioManager.play_sfx("punch_swing", -4.2 + ai_vol_offset, 0.09)
			velocity.x = facing_dir * maxf(absf(velocity.x), 3.4 if is_aerial else 3.9)
		AttackKind.COMBO_FINISHER:
			var t_cf: Dictionary = CombatTuning.ATTACKS["combo_finisher"]
			attack_failsafe_timer = float(t_cf["failsafe"]) / combo_speed_mult
			attack_hitbox.position.x = float(t_cf["hitbox_x"]) * facing_dir
			_play_attack_anim(&"attack_kick", &"attack_kick", 1.22 if is_aerial else 1.12, 0)
			AudioManager.play_sfx("dash", -4.6 + ai_vol_offset, 0.09)
			AudioManager.play_sfx("punch_swing", -3.2 + ai_vol_offset, 0.06)
			velocity.x = facing_dir * maxf(absf(velocity.x), 5.1 if is_aerial else 4.8)
			if not is_aerial:
				velocity.y = maxf(velocity.y, 2.3)
		AttackKind.KICK:
			var t_k: Dictionary = CombatTuning.ATTACKS["kick"]
			attack_failsafe_timer = float(t_k["failsafe"]) / combo_speed_mult
			attack_hitbox.position.x = float(t_k["hitbox_x"]) * facing_dir
			_play_attack_anim(&"attack_kick", &"attack_kick", 1.15 if is_aerial else 1.0, 0)
			AudioManager.play_sfx("dash", -5.0 + ai_vol_offset, 0.10)
			AudioManager.play_sfx("punch_swing", -3.8 + ai_vol_offset, 0.08)
			velocity.x = facing_dir * maxf(absf(velocity.x), 4.6 if is_aerial else 4.2)
			if not is_aerial:
				velocity.y = maxf(velocity.y, 2.0)
		AttackKind.HEAVY:
			var t_h: Dictionary = CombatTuning.ATTACKS["heavy"]
			attack_failsafe_timer = float(t_h["failsafe"]) / combo_speed_mult
			attack_hitbox.position.x = float(t_h["hitbox_x"]) * facing_dir
			var heavy_start: int = 2 if is_aerial else 3
			_play_attack_anim(&"attack_heavy", &"attack_heavy", 1.15 if is_aerial else 1.0, heavy_start, heavy_start)
			AudioManager.play_sfx("punch_swing", -3.5 + ai_vol_offset, 0.08)
			velocity.x += facing_dir * (2.2 if is_aerial else (2.8 + 2.2 * last_charge_ratio))
		AttackKind.UPPERCUT:
			var t_up: Dictionary = CombatTuning.ATTACKS["uppercut"]
			attack_failsafe_timer = float(t_up["failsafe"]) / combo_speed_mult
			attack_hitbox.position.x = float(t_up["hitbox_x"]) * facing_dir
			attack_hitbox.position.y = float(t_up["hitbox_y"])
			_play_attack_anim(&"attack_uppercut", &"attack_heavy", 1.38, 2)
			AudioManager.play_sfx("dash", -4.5 + ai_vol_offset, 0.14)
			AudioManager.play_sfx("punch_swing", -3.8 + ai_vol_offset, 0.12)
			velocity.x = facing_dir * 2.2
			velocity.y = maxf(velocity.y, 5.2 if not is_aerial else 4.2)
		AttackKind.LOW_SWEEP:
			var t_sw: Dictionary = CombatTuning.ATTACKS["low_sweep"]
			attack_failsafe_timer = float(t_sw["failsafe"]) / combo_speed_mult
			attack_hitbox.position.x = float(t_sw["hitbox_x"]) * facing_dir
			attack_hitbox.position.y = float(t_sw["hitbox_y"])
			_play_attack_anim(&"attack_low_sweep", &"attack_kick", 1.32, 1)
			AudioManager.play_sfx("dash", -4.8 + ai_vol_offset, 0.06)
			velocity.x = facing_dir * maxf(absf(velocity.x), 5.6)
		AttackKind.AIR_SPIKE:
			var t_sp: Dictionary = CombatTuning.ATTACKS["air_spike"]
			attack_failsafe_timer = float(t_sp["failsafe"]) / combo_speed_mult
			attack_hitbox.position.x = float(t_sp["hitbox_x"]) * facing_dir
			attack_hitbox.position.y = float(t_sp["hitbox_y"])
			_play_attack_anim(&"attack_air_spike", &"attack_heavy", 1.30, 2)
			AudioManager.play_sfx("punch_swing", -3.0 + ai_vol_offset, 0.04)
			velocity.y = minf(velocity.y, 1.4)
			velocity.x += facing_dir * 1.4
		AttackKind.DASH_STRIKE:
			var t_ds: Dictionary = CombatTuning.ATTACKS["dash_strike"]
			attack_failsafe_timer = float(t_ds["failsafe"]) / combo_speed_mult
			attack_hitbox.position.x = float(t_ds["hitbox_x"]) * facing_dir
			_play_attack_anim(&"attack_dash_strike", &"attack_kick", 1.38, 1)
			AudioManager.play_sfx("dash", -4.2 + ai_vol_offset, 0.10)
			AudioManager.play_sfx("punch_swing", -4.0 + ai_vol_offset, 0.08)
			velocity.x = facing_dir * maxf(absf(velocity.x), 7.6)
			if not is_aerial:
				velocity.y = maxf(velocity.y, 0.8)
		AttackKind.PLASMA_BURST:
			var t_pb: Dictionary = CombatTuning.ATTACKS["plasma_burst"]
			attack_failsafe_timer = float(t_pb["failsafe"])
			_play_attack_anim(&"plasma_burst", &"attack_jab", 2.35, 1)
			AudioManager.play_sfx("dash", -3.8 + ai_vol_offset, 0.24)
			if is_instance_valid(weapon_spawner_ref):
				var muzzle_b := global_position + Vector3(float(t_pb["muzzle_x"]) * facing_dir, float(t_pb["muzzle_y"]), 0.0)
				weapon_spawner_ref.call("spawn_plasma_projectile", self, team, muzzle_b, facing_dir, "burst")
			if is_instance_valid(EventManager):
				EventManager.emit_weapon_used(self, "plasma_rifle", "burst", global_position)
		AttackKind.PLASMA_ORB:
			var t_po: Dictionary = CombatTuning.ATTACKS["plasma_orb"]
			attack_failsafe_timer = float(t_po["failsafe"])
			_play_attack_anim(&"plasma_charge", &"attack_heavy", 1.25, 3, 3)
			AudioManager.play_sfx("hit_heavy", -2.5 + ai_vol_offset, 0.18)
			GameConfig.vibrate_joypad(device_type, joypad_id, 0.85, 0.78, 0.20)
			if is_instance_valid(weapon_spawner_ref):
				var muzzle_o := global_position + Vector3(float(t_po["muzzle_x"]) * facing_dir, float(t_po["muzzle_y"]), 0.0)
				weapon_spawner_ref.call("spawn_plasma_projectile", self, team, muzzle_o, facing_dir, "orb")
			velocity.x = -facing_dir * float(t_po["recoil_x"])
			if is_instance_valid(EventManager):
				EventManager.emit_weapon_used(self, "plasma_rifle", "orb", global_position)
		AttackKind.HAMMER_QUICK:
			var t_hq: Dictionary = CombatTuning.ATTACKS["hammer_quick"]
			attack_failsafe_timer = float(t_hq["failsafe"])
			attack_hitbox.position.x = float(t_hq["hitbox_x"]) * facing_dir
			attack_hitbox.scale = t_hq["hitbox_scale"] as Vector3
			_play_attack_anim(&"hammer_quick", &"attack_heavy", 2.05, 2)
			AudioManager.play_sfx("punch_swing", -2.0 + ai_vol_offset, -0.18)
			velocity.x = facing_dir * maxf(absf(velocity.x), 4.6)
			if is_instance_valid(EventManager):
				EventManager.emit_weapon_used(self, "hydraulic_hammer", "quick", global_position)
		AttackKind.HAMMER_CHARGE_SLAM:
			var t_hs: Dictionary = CombatTuning.ATTACKS["hammer_charge_slam"]
			attack_failsafe_timer = float(t_hs["failsafe"])
			attack_hitbox.position.x = float(t_hs["hitbox_x"]) * facing_dir
			attack_hitbox.scale = t_hs["hitbox_scale"] as Vector3
			_play_attack_anim(&"hammer_charge", &"attack_heavy", 1.15, 3, 3)
			AudioManager.play_sfx("hit_heavy", 0.5 + ai_vol_offset, -0.14)
			GameConfig.vibrate_joypad(device_type, joypad_id, 1.0, 0.95, 0.30)
			if is_instance_valid(EventManager):
				EventManager.emit_weapon_used(self, "hydraulic_hammer", "charge", global_position)
		AttackKind.GRENADE_PLANT:
			var t_gp: Dictionary = CombatTuning.ATTACKS["grenade_plant"]
			attack_failsafe_timer = float(t_gp["failsafe"])
			_play_attack_anim(&"grenade_plant", &"attack_low_sweep", 1.35, 1)
			AudioManager.play_sfx("ui_accept", -3.0 + ai_vol_offset, -0.12)
			if is_instance_valid(weapon_spawner_ref):
				var drop_p := global_position + Vector3(float(t_gp["drop_x"]) * facing_dir, float(t_gp["drop_y"]), 0.0)
				weapon_spawner_ref.call("spawn_planted_grenade", self, team, drop_p)
			if is_instance_valid(EventManager):
				EventManager.emit_weapon_used(self, "grenade", "plant", global_position)


func _check_attack_hitbox() -> void:
	var frame := sprite.frame
	var hit_phase := 0
	var damage_pct := 0.0
	var base_kb := 0.0
	var kb_scaling := 0.0
	var kb_dir := Vector3(facing_dir, 0.38, 0.0)
	var is_heavy := false
	var extra_shield_mult := 1.0

	match current_attack:
		AttackKind.JAB:
			if frame >= 1 and frame <= 2:
				var d: Dictionary = CombatTuning.ATTACKS["jab"]
				hit_phase = 1
				damage_pct = float(d["damage"])
				base_kb = float(d["base_kb"])
				kb_scaling = float(d["kb_scaling"])
				kb_dir = Vector3(facing_dir * float(d["kb_dir_x"]), float(d["kb_dir_y"]), 0.0)
		AttackKind.COMBO_2:
			var c2_active: bool = (frame >= 1 and frame <= 3) if _using_custom_attack_anim else (frame >= 3 and frame <= 5)
			if c2_active:
				var d: Dictionary = CombatTuning.ATTACKS["combo_2"]
				hit_phase = 1
				damage_pct = float(d["damage"])
				base_kb = float(d["base_kb"])
				kb_scaling = float(d["kb_scaling"])
				kb_dir = Vector3(facing_dir * float(d["kb_dir_x"]), float(d["kb_dir_y"]), 0.0)
		AttackKind.COMBO_FINISHER:
			if frame >= 2 and frame <= 4:
				var d: Dictionary = CombatTuning.ATTACKS["combo_finisher"]
				hit_phase = 1
				is_heavy = bool(d["is_heavy"])
				damage_pct = float(d["damage"])
				base_kb = float(d["base_kb"])
				kb_scaling = float(d["kb_scaling"])
				kb_dir = Vector3(facing_dir * float(d["kb_dir_x"]), float(d["kb_dir_y"]), 0.0)
				extra_shield_mult = float(d["extra_shield_mult"])
		AttackKind.KICK:
			if frame >= 2 and frame <= 4:
				var d: Dictionary = CombatTuning.ATTACKS["kick"]
				hit_phase = 1
				damage_pct = float(d["damage"])
				base_kb = float(d["base_kb"])
				kb_scaling = float(d["kb_scaling"])
				kb_dir = Vector3(facing_dir * float(d["kb_dir_x"]), float(d["kb_dir_y"]), 0.0)
		AttackKind.HEAVY:
			if frame >= 3 and frame <= 5:
				var d: Dictionary = CombatTuning.ATTACKS["heavy"]
				hit_phase = 1
				is_heavy = bool(d["is_heavy"])
				damage_pct = lerpf(float(d["damage_min"]), float(d["damage_max"]), last_charge_ratio)
				base_kb = lerpf(float(d["base_kb_min"]), float(d["base_kb_max"]), last_charge_ratio)
				kb_scaling = lerpf(float(d["kb_scaling_min"]), float(d["kb_scaling_max"]), last_charge_ratio)
				kb_dir = Vector3(facing_dir * float(d["kb_dir_x"]), float(d["kb_dir_y"]), 0.0)
				extra_shield_mult = float(d["extra_shield_mult"])
		AttackKind.UPPERCUT:
			var up_active: bool = (frame >= 1 and frame <= 3) if _using_custom_attack_anim else (frame >= 3 and frame <= 5)
			if up_active:
				var d: Dictionary = CombatTuning.ATTACKS["uppercut"]
				hit_phase = 1
				damage_pct = float(d["damage"])
				base_kb = float(d["base_kb"])
				kb_scaling = float(d["kb_scaling"])
				kb_dir = Vector3(facing_dir * float(d["kb_dir_x"]), float(d["kb_dir_y"]), 0.0)
		AttackKind.LOW_SWEEP:
			var sw_active: bool = (frame >= 1 and frame <= 3) if _using_custom_attack_anim else (frame >= 2 and frame <= 4)
			if sw_active:
				var d: Dictionary = CombatTuning.ATTACKS["low_sweep"]
				hit_phase = 1
				damage_pct = float(d["damage"])
				base_kb = float(d["base_kb"])
				kb_scaling = float(d["kb_scaling"])
				kb_dir = Vector3(facing_dir * float(d["kb_dir_x"]), float(d["kb_dir_y"]), 0.0)
				extra_shield_mult = float(d["extra_shield_mult"])
		AttackKind.AIR_SPIKE:
			var sp_active: bool = (frame >= 1 and frame <= 3) if _using_custom_attack_anim else (frame >= 3 and frame <= 5)
			if sp_active:
				var d: Dictionary = CombatTuning.ATTACKS["air_spike"]
				hit_phase = 1
				is_heavy = bool(d["is_heavy"])
				damage_pct = float(d["damage"])
				base_kb = float(d["base_kb"])
				kb_scaling = float(d["kb_scaling"])
				kb_dir = Vector3(facing_dir * float(d["kb_dir_x"]), float(d["kb_dir_y"]), 0.0)
		AttackKind.DASH_STRIKE:
			var ds_active: bool = (frame >= 1 and frame <= 3) if _using_custom_attack_anim else (frame >= 2 and frame <= 4)
			if ds_active:
				var d: Dictionary = CombatTuning.ATTACKS["dash_strike"]
				hit_phase = 1
				damage_pct = float(d["damage"])
				base_kb = float(d["base_kb"])
				kb_scaling = float(d["kb_scaling"])
				kb_dir = Vector3(facing_dir * float(d["kb_dir_x"]), float(d["kb_dir_y"]), 0.0)
		AttackKind.HAMMER_QUICK:
			var hq_active: bool = (frame >= 1 and frame <= 3) if _using_custom_attack_anim else (frame >= 3 and frame <= 5)
			if hq_active:
				var d: Dictionary = CombatTuning.ATTACKS["hammer_quick"]
				hit_phase = 1
				is_heavy = bool(d["is_heavy"])
				damage_pct = float(d["damage"])
				base_kb = float(d["base_kb"])
				kb_scaling = float(d["kb_scaling"])
				kb_dir = Vector3(facing_dir * float(d["kb_dir_x"]), float(d["kb_dir_y"]), 0.0)
				extra_shield_mult = float(d["extra_shield_mult"])
		AttackKind.HAMMER_CHARGE_SLAM:
			var hs_active: bool = (frame >= 3 and frame <= 5) if _using_custom_attack_anim else (frame >= 3 and frame <= 5)
			if hs_active:
				var d: Dictionary = CombatTuning.ATTACKS["hammer_charge_slam"]
				hit_phase = 1
				is_heavy = bool(d["is_heavy"])
				damage_pct = float(d["damage"])
				base_kb = float(d["base_kb"])
				kb_scaling = float(d["kb_scaling"])
				kb_dir = Vector3(facing_dir * float(d["kb_dir_x"]), float(d["kb_dir_y"]), 0.0)
				extra_shield_mult = float(d["extra_shield_mult"])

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
			if not is_on_floor():
				atk_mult *= air_combo_bonus
			if device_type == "ai":
				atk_mult *= ai_power_mult
			# Escalado suave de daño en combos largos (evita bucles infinitos 0-a-KO)
			var combo_dmg_scale := clampf(1.0 - float(maxi(combo_count - 1, 0)) * float(CombatTuning.DEFENSE["combo_decay_step"]), float(CombatTuning.DEFENSE["combo_decay_min"]), 1.0)
			var final_dmg := damage_pct * atk_mult * combo_dmg_scale
			var total_shield_mult := shield_damage_mult * extra_shield_mult
			var connected: bool = false
			if body is PlayerFighter3D:
				connected = (body as PlayerFighter3D).apply_hit(final_dmg, kb_dir, base_kb * atk_mult, kb_scaling * atk_mult, is_heavy, self, total_shield_mult)
			else:
				connected = body.apply_hit(final_dmg, kb_dir, base_kb * atk_mult, kb_scaling * atk_mult, is_heavy)
			if connected:
				var was_blocked: bool = bool(body.get("last_hit_was_blocked"))
				if not was_blocked:
					_hit_connected_this_attack = true
					combo_count += 1
					combo_reset_timer = COMBO_RESET_TIME
					combo_last_move = _get_attack_move_label(current_attack)
					combo_updated.emit(combo_count, combo_last_move)
					if is_instance_valid(EventManager):
						EventManager.emit_fighter_combo_updated(self, combo_count, combo_last_move, (body as Node3D).global_position)
				if is_heavy:
					GameConfig.vibrate_joypad(device_type, joypad_id, 0.96, 0.85 + 0.15 * last_charge_ratio, 0.25)
				elif current_attack in [AttackKind.KICK, AttackKind.UPPERCUT, AttackKind.LOW_SWEEP, AttackKind.DASH_STRIKE]:
					GameConfig.vibrate_joypad(device_type, joypad_id, 0.86, 0.75, 0.18)
				else:
					GameConfig.vibrate_joypad(device_type, joypad_id, 0.72, 0.56, 0.14)
				landed_hit.emit(body, is_heavy, last_charge_ratio if current_attack == AttackKind.HEAVY else (0.55 if is_heavy else 0.0))
				if is_instance_valid(EventManager):
					EventManager.emit_fighter_hit(self, body, final_dmg, is_heavy, last_charge_ratio if current_attack == AttackKind.HEAVY else (0.55 if is_heavy else 0.0), (body as Node3D).global_position)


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

	var idle_anim: StringName = &"idle"
	var run_anim: StringName = &"run"
	if active_weapon_id == "plasma_rifle":
		if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"plasma_idle"):
			idle_anim = &"plasma_idle"
		if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"plasma_run"):
			run_anim = &"plasma_run"
	elif active_weapon_id == "hydraulic_hammer":
		if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"hammer_idle"):
			idle_anim = &"hammer_idle"
		if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"hammer_run"):
			run_anim = &"hammer_run"

	if absf(input_x) > 0.05:
		if sprite.animation != run_anim:
			sprite.play(run_anim)
	else:
		if sprite.animation != idle_anim:
			sprite.play(idle_anim)


func _on_animation_finished() -> void:
	var anim_name := String(sprite.animation)
	if anim_name == "front_flip":
		is_double_jumping = false
		if not is_on_floor() and velocity.y <= 0.0:
			sprite.play("fall")
		return
	if anim_name == "land":
		is_landing = false
		return

	var is_weapon_anim: bool = anim_name in ["plasma_burst", "plasma_charge", "hammer_quick", "hammer_charge", "grenade_plant"]
	if (anim_name.begins_with("attack_") or is_weapon_anim) and current_attack != AttackKind.NONE:
		var finished_kind: AttackKind = current_attack
		var next_kind: AttackKind = queued_followup_kind
		var chain_kick: bool = queued_kick_followup or attack_kick_buffer > 0.0
		_cancel_attack()
		if next_kind != AttackKind.NONE:
			combo_chain_window = 0.0
			_start_attack(next_kind, not is_on_floor())
		elif chain_kick and finished_kind in [AttackKind.JAB, AttackKind.DASH_STRIKE, AttackKind.COMBO_2]:
			attack_kick_buffer = 0.0
			combo_chain_window = 0.0
			combo_step = 0
			_start_attack(AttackKind.COMBO_FINISHER, not is_on_floor())
		elif finished_kind in [AttackKind.JAB, AttackKind.DASH_STRIKE]:
			combo_step = 1
			combo_chain_window = 0.48
		elif finished_kind == AttackKind.COMBO_2:
			combo_step = 2
			combo_chain_window = 0.48
		else:
			combo_step = 0
			combo_chain_window = 0.0


func _sync_visual_fx(delta: float) -> void:
	shield_mesh.visible = is_blocking and shield_hp > 0.0
	if shield_mesh.visible:
		var ratio := clampf(shield_hp / max_shield, 0.0, 1.0)
		var sc := lerpf(0.55, 1.05, ratio)
		if parry_window_timer > 0.0:
			sc *= 1.16
		shield_mesh.scale = Vector3(sc, sc, sc)
		var smat := shield_mesh.get_surface_override_material(0) as StandardMaterial3D
		if smat:
			if parry_window_timer > 0.0:
				smat.albedo_color = Color(player_color.r, player_color.g, player_color.b, 0.34)
				smat.emission = player_color
				smat.emission_energy_multiplier = 3.6
			else:
				smat.albedo_color = Color(player_color.r, player_color.g, player_color.b, 0.28)
				smat.emission = player_color
				smat.emission_energy_multiplier = 2.2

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
		var cr := clampf(charge_time / _get_active_charge_max(), 0.0, 1.0)
		var s := lerpf(1.35, 0.6, cr)
		charge_ring.scale = Vector3(s, s, s)
		charge_ring.rotate_z(delta * 5.0)
	_sync_weapon_fallback_visual()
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


func apply_hit(damage_pct: float, direction: Vector3, base_force: float, kb_scaling: float, force_drop_keycard: bool = false, attacker: Node = null, shield_dmg_mult: float = 1.0) -> bool:
	if is_invulnerable or controls_locked or is_ko_waiting:
		return false

	if is_blocking and shield_hp > 0.0:
		# PARRY PERFECTO: bloquear justo al impacto (primeros 0.16s) anula el daño y abre al atacante
		if parry_window_timer > 0.0:
			parry_window_timer = 0.0
			last_hit_was_blocked = true
			shield_hp = minf(max_shield, shield_hp + float(CombatTuning.DEFENSE["parry_shield_heal"]))
			shield_changed.emit(shield_hp, max_shield)
			is_blocking = false
			_was_blocking = false
			flash_timer = 0.14
			sprite.modulate = Color(1.5, 2.3, 2.6, 1.0)
			AudioManager.play_sfx("keycard_pickup", 0.6, 0.04)
			AudioManager.play_sfx("shield_block", -1.2, 0.04)
			GameConfig.vibrate_joypad(device_type, joypad_id, 0.92, 0.82, 0.18)
			if is_instance_valid(attacker) and attacker.has_method("apply_parry_recoil"):
				attacker.apply_parry_recoil(self, float(CombatTuning.DEFENSE["parry_attacker_recoil"]))
			parried_hit.emit(attacker)
			if is_instance_valid(EventManager):
				EventManager.emit_fighter_parried(self, attacker, global_position + Vector3(0.0, 0.78, 0.0))
			return false

		last_hit_was_blocked = true
		var block_mult: float = float(CombatTuning.DEFENSE["shield_block_mult_heavy"]) if force_drop_keycard else float(CombatTuning.DEFENSE["shield_block_mult_normal"])
		var shield_damage := damage_pct * block_mult * shield_dmg_mult
		shield_hp = maxf(0.0, shield_hp - shield_damage)
		shield_regen_wait = shield_regen_delay
		shield_changed.emit(shield_hp, max_shield)
		velocity.x = signf(direction.x) * float(CombatTuning.DEFENSE["shield_block_pushback"])
		if shield_hp <= 0.0:
			_trigger_shield_break(direction)
		else:
			AudioManager.play_sfx("shield_block", -2.5, 0.06)
			GameConfig.vibrate_joypad(device_type, joypad_id, 0.72, 0.78, 0.16)
		return true

	last_hit_was_blocked = false
	if combo_count > 0:
		_reset_combo()
	var max_inst: float = float(CombatTuning.DEFENSE["max_instability"])
	instability = clampf(instability + damage_pct, 0.0, max_inst)
	instability_changed.emit(instability)

	var has_weapon_charge_armor: bool = is_charging_heavy and (_charge_weapon_mode == "hammer" or _charge_weapon_mode == "plasma")
	if has_weapon_charge_armor:
		flash_timer = 0.12
		sprite.modulate = Color(1.2, 1.85, 2.2, 1.0) if _charge_weapon_mode == "plasma" else Color(2.0, 1.45, 0.75, 1.0)
		AudioManager.play_sfx("shield_block", -4.5, 0.12)
		GameConfig.vibrate_joypad(device_type, joypad_id, 0.55, 0.45, 0.12)
		if force_drop_keycard and has_keycard:
			var armor_launch_x := (signf(direction.x) if absf(direction.x) > 0.1 else float(-facing_dir)) * 4.5
			keycard_drop_requested.emit(self, Vector3(armor_launch_x, 6.6, 0.0))
		return true

	var force_mult := kb_taken_mult
	if device_type == "ai":
		force_mult *= ai_kb_resist_mult
	var total_force := (base_force + (instability / 100.0) * kb_scaling) * force_mult
	var dir_2d := Vector3(direction.x, direction.y, 0.0).normalized()
	velocity = dir_2d * total_force
	var hs_min: float = float(CombatTuning.DEFENSE["hitstun_min"])
	var hs_max: float = float(CombatTuning.DEFENSE["hitstun_max"])
	var hs_scale: float = float(CombatTuning.DEFENSE["hitstun_scale"])
	hitstun_timer = clampf(hs_min + (instability / max_inst) * hs_scale, hs_min, hs_max)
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


func apply_parry_recoil(defender: Node, duration: float = 0.55) -> void:
	if is_ko_waiting or controls_locked:
		return
	_cancel_attack()
	_clear_input_buffers()
	if combo_count > 0:
		_reset_combo()
	var push_dir := -facing_dir
	if is_instance_valid(defender) and defender is Node3D:
		var dx := global_position.x - (defender as Node3D).global_position.x
		if absf(dx) > 0.05:
			push_dir = int(sign(dx))
	velocity = Vector3(float(push_dir) * 4.2, 2.0, 0.0)
	hitstun_timer = maxf(hitstun_timer, duration)
	flash_timer = 0.18
	sprite.modulate = Color(1.4, 0.95, 0.32, 1.0)
	sprite.play("hurt")
	GameConfig.vibrate_joypad(device_type, joypad_id, 0.90, 0.88, 0.22)


func _trigger_shield_break(direction: Vector3) -> void:
	is_blocking = false
	_was_blocking = false
	parry_window_timer = 0.0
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
	if waiting:
		clear_weapon()
		if combo_count > 0:
			_reset_combo()
	visible = not waiting
	set_physics_process(not waiting)
	$CollisionShape3D.set_deferred("disabled", waiting)


func respawn_at(pos: Vector3, with_invuln: bool = true) -> void:
	clear_weapon()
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
	_was_blocking = false
	parry_window_timer = 0.0
	parry_cooldown_timer = 0.0
	combo_step = 0
	combo_chain_window = 0.0
	_reset_combo()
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


# =============================================================================
# ARMAMENTO ALEATORIO EN ARENA (FASE 3)
# =============================================================================

func can_pick_weapon() -> bool:
	return visible and not is_ko_waiting and not controls_locked and stun_timer <= 0.0 and hitstun_timer <= 0.0 and active_weapon_id == ""


func equip_weapon(weapon_id: String) -> bool:
	var cfg: Dictionary = GameConfig.get_weapon(weapon_id)
	if cfg.is_empty():
		return false
	active_weapon_id = weapon_id
	weapon_max_ammo = int(cfg.get("max_ammo", 1))
	weapon_ammo = weapon_max_ammo
	var raw_dur: float = float(cfg.get("duration", 5.0))
	weapon_max_time = clampf(raw_dur if raw_dur > 0.0 else 5.0, 0.1, 5.0)
	weapon_time_left = weapon_max_time
	weapon_cd_timer = 0.0
	_pending_clear_weapon = false
	_weapon_hud_sync_accum = 0.0
	_emit_weapon_state()
	_sync_weapon_fallback_visual()
	return true


func clear_weapon() -> void:
	if active_weapon_id == "" and weapon_ammo <= 0:
		return
	active_weapon_id = ""
	weapon_ammo = 0
	weapon_max_ammo = 0
	weapon_time_left = 0.0
	weapon_max_time = 0.0
	weapon_cd_timer = 0.0
	_charge_weapon_mode = ""
	_pending_clear_weapon = false
	_emit_weapon_state()
	_sync_weapon_fallback_visual()


func _emit_weapon_state() -> void:
	weapon_state_changed.emit(active_weapon_id, weapon_ammo, weapon_max_ammo, weapon_time_left, weapon_max_time)


func _consume_weapon_ammo(amount: int) -> void:
	weapon_ammo = maxi(0, weapon_ammo - amount)
	_emit_weapon_state()
	if weapon_ammo <= 0:
		_pending_clear_weapon = true


func _get_active_charge_max() -> float:
	if _charge_weapon_mode == "hammer":
		return 0.5
	if _charge_weapon_mode == "plasma":
		return 0.5
	return max_charge_time


func _handle_weapon_combat_input(input_x: float) -> bool:
	var wcfg: Dictionary = GameConfig.get_weapon(active_weapon_id)
	if wcfg.is_empty() or _pending_clear_weapon:
		return false

	match active_weapon_id:
		"plasma_rifle":
			if attack_heavy_buffer > 0.0:
				attack_heavy_buffer = 0.0
				if device_type != "ai" and not GameConfig.is_holding_heavy(device_type, joypad_id):
					return true
				if absf(input_x) > 0.05:
					_update_facing(int(sign(input_x)))
				is_charging_heavy = true
				_charge_weapon_mode = "plasma"
				charge_time = 0.0
				_charge_peak_vibrated = false
				is_landing = false
				AudioManager.play_sfx("charge_start", -5.5, 0.14)
				GameConfig.vibrate_joypad(device_type, joypad_id, 0.42, 0.30, 0.12)
				return true
			if attack_basic_buffer > 0.0:
				attack_basic_buffer = 0.0
				if weapon_cd_timer > 0.0:
					return true
				if absf(input_x) > 0.05:
					_update_facing(int(sign(input_x)))
				weapon_cd_timer = float(wcfg.get("burst_cd", 0.13))
				_consume_weapon_ammo(int(wcfg.get("burst_cost", 1)))
				_start_attack(AttackKind.PLASMA_BURST, not is_on_floor())
				return true

		"hydraulic_hammer":
			if attack_heavy_buffer > 0.0:
				attack_heavy_buffer = 0.0
				if not is_on_floor():
					return true
				if device_type != "ai" and not GameConfig.is_holding_heavy(device_type, joypad_id):
					return true
				if absf(input_x) > 0.05:
					_update_facing(int(sign(input_x)))
				is_charging_heavy = true
				_charge_weapon_mode = "hammer"
				charge_time = 0.0
				_charge_peak_vibrated = false
				is_landing = false
				AudioManager.play_sfx("charge_start", -4.0, -0.15)
				GameConfig.vibrate_joypad(device_type, joypad_id, 0.55, 0.40, 0.15)
				return true
			if attack_basic_buffer > 0.0:
				attack_basic_buffer = 0.0
				if weapon_cd_timer > 0.0:
					return true
				if absf(input_x) > 0.05:
					_update_facing(int(sign(input_x)))
				weapon_cd_timer = float(wcfg.get("quick_cd", 0.22))
				_consume_weapon_ammo(int(wcfg.get("quick_cost", 1)))
				_start_attack(AttackKind.HAMMER_QUICK, not is_on_floor())
				return true

		"grenade":
			if attack_basic_buffer > 0.0 or attack_heavy_buffer > 0.0:
				attack_basic_buffer = 0.0
				attack_heavy_buffer = 0.0
				if not is_on_floor() or weapon_cd_timer > 0.0:
					return true
				if absf(input_x) > 0.05:
					_update_facing(int(sign(input_x)))
				weapon_cd_timer = float(wcfg.get("plant_cd", 1.0))
				_consume_weapon_ammo(int(wcfg.get("plant_cost", 1)))
				_start_attack(AttackKind.GRENADE_PLANT, false)
				return true

	return false


func ai_fire_plasma_burst() -> bool:
	if active_weapon_id != "plasma_rifle" or _pending_clear_weapon or weapon_cd_timer > 0.0 or weapon_ammo <= 0:
		return false
	if current_attack != AttackKind.NONE or is_charging_heavy:
		return false
	var wcfg: Dictionary = GameConfig.get_weapon("plasma_rifle")
	weapon_cd_timer = float(wcfg.get("burst_cd", 0.13))
	_consume_weapon_ammo(int(wcfg.get("burst_cost", 1)))
	_start_attack(AttackKind.PLASMA_BURST, not is_on_floor())
	return true


func ai_start_plasma_charge(goal_time: float = 0.5) -> bool:
	if active_weapon_id != "plasma_rifle" or _pending_clear_weapon or current_attack != AttackKind.NONE or is_charging_heavy:
		return false
	var wcfg: Dictionary = GameConfig.get_weapon("plasma_rifle")
	if weapon_ammo < int(wcfg.get("charge_cost", 3)):
		return false
	is_charging_heavy = true
	_charge_weapon_mode = "plasma"
	charge_time = 0.0
	ai_charge_goal = float(wcfg.get("charge_time", 0.5))
	_charge_peak_vibrated = false
	is_landing = false
	AudioManager.play_sfx("charge_start", -7.5, 0.14)
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(&"plasma_charge"):
		sprite.play(&"plasma_charge")
		sprite.pause()
		sprite.frame = 0
	return true


func ai_hammer_quick() -> bool:
	if active_weapon_id != "hydraulic_hammer" or _pending_clear_weapon or weapon_cd_timer > 0.0 or weapon_ammo <= 0:
		return false
	if current_attack != AttackKind.NONE or is_charging_heavy:
		return false
	var wcfg: Dictionary = GameConfig.get_weapon("hydraulic_hammer")
	weapon_cd_timer = float(wcfg.get("quick_cd", 0.22))
	_consume_weapon_ammo(int(wcfg.get("quick_cost", 1)))
	_start_attack(AttackKind.HAMMER_QUICK, not is_on_floor())
	return true


func ai_start_hammer_charge() -> bool:
	if active_weapon_id != "hydraulic_hammer" or _pending_clear_weapon or not is_on_floor():
		return false
	if current_attack != AttackKind.NONE or is_charging_heavy:
		return false
	var wcfg: Dictionary = GameConfig.get_weapon("hydraulic_hammer")
	if weapon_ammo < int(wcfg.get("charge_cost", 2)):
		return false
	is_charging_heavy = true
	_charge_weapon_mode = "hammer"
	charge_time = 0.0
	ai_charge_goal = float(wcfg.get("charge_time", 0.5))
	_charge_peak_vibrated = false
	is_landing = false
	AudioManager.play_sfx("charge_start", -6.5, -0.15)
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(&"hammer_charge"):
		sprite.play(&"hammer_charge")
		sprite.pause()
		sprite.frame = 0
	return true


func ai_plant_grenade() -> bool:
	if active_weapon_id != "grenade" or _pending_clear_weapon or not is_on_floor() or weapon_cd_timer > 0.0 or weapon_ammo <= 0:
		return false
	if current_attack != AttackKind.NONE or is_charging_heavy:
		return false
	var wcfg: Dictionary = GameConfig.get_weapon("grenade")
	weapon_cd_timer = float(wcfg.get("plant_cd", 1.0))
	_consume_weapon_ammo(int(wcfg.get("plant_cost", 1)))
	_start_attack(AttackKind.GRENADE_PLANT, false)
	return true


func ai_step_weapon_charge(delta: float, should_cancel: bool = false, force_release: bool = false) -> void:
	if not is_charging_heavy:
		return
	charge_time += delta
	var c_max: float = _get_active_charge_max()

	if _charge_weapon_mode == "hammer":
		if (not is_on_floor()) or should_cancel:
			_cancel_attack()
			return
		if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(&"hammer_charge"):
			if sprite.animation != &"hammer_charge":
				sprite.play(&"hammer_charge")
				sprite.pause()
			var ratio_h: float = clampf(charge_time / c_max, 0.0, 0.999)
			sprite.frame = clampi(int(ratio_h * 3.0), 0, 2)
		if charge_time >= c_max:
			last_charge_ratio = 1.0
			is_charging_heavy = false
			_charge_peak_vibrated = false
			_charge_weapon_mode = ""
			_consume_weapon_ammo(2)
			_start_attack(AttackKind.HAMMER_CHARGE_SLAM, false)
		return

	if _charge_weapon_mode == "plasma":
		if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(&"plasma_charge"):
			if sprite.animation != &"plasma_charge":
				sprite.play(&"plasma_charge")
				sprite.pause()
			var ratio_p: float = clampf(charge_time / c_max, 0.0, 0.999)
			sprite.frame = clampi(int(ratio_p * 3.0), 0, 2)
		if should_cancel:
			_cancel_attack()
			return
		if force_release or charge_time >= c_max:
			is_charging_heavy = false
			_charge_peak_vibrated = false
			_charge_weapon_mode = ""
			_consume_weapon_ammo(3)
			_start_attack(AttackKind.PLASMA_ORB, not is_on_floor())
		return

	if (not is_on_floor()) or should_cancel:
		_cancel_attack()
		return
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(&"attack_heavy"):
		if sprite.animation != &"attack_heavy":
			sprite.play(&"attack_heavy")
			sprite.pause()
		var ratio_ai: float = clampf(charge_time / maxf(ai_charge_goal, 0.1), 0.0, 0.999)
		sprite.set_frame_and_progress(clampi(int(ratio_ai * 3.0), 0, 2), 0.0)
	if charge_time >= ai_charge_goal or charge_time >= max_charge_time:
		last_charge_ratio = clampf(charge_time / max_charge_time, 0.0, 1.0)
		is_charging_heavy = false
		_charge_peak_vibrated = false
		_start_attack(AttackKind.HEAVY, not is_on_floor())


func _ensure_weapon_fallback_sprite() -> void:
	if _weapon_fallback_sprite != null:
		return
	_weapon_fallback_sprite = Sprite3D.new()
	_weapon_fallback_sprite.name = "WeaponFallbackProp"
	_weapon_fallback_sprite.pixel_size = 0.015
	_weapon_fallback_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_weapon_fallback_sprite.shaded = false
	_weapon_fallback_sprite.visible = false
	add_child(_weapon_fallback_sprite)


func _sync_weapon_fallback_visual() -> void:
	if not is_instance_valid(_weapon_fallback_sprite):
		return
	if active_weapon_id == "" or is_ko_waiting or not visible:
		_weapon_fallback_sprite.visible = false
		return

	# Si el personaje ya tiene animaciones nativas del arma equipada (ej. fugitivo_01), ocultar el prop genérico
	var native_check: StringName = &"plasma_idle"
	if active_weapon_id == "hydraulic_hammer":
		native_check = &"hammer_idle"
	elif active_weapon_id == "grenade":
		native_check = &"grenade_plant"
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(native_check):
		_weapon_fallback_sprite.visible = false
		return

	var cfg: Dictionary = GameConfig.get_weapon(active_weapon_id)
	var prop_path: String = String(cfg.get("prop", ""))
	if prop_path.is_empty():
		_weapon_fallback_sprite.visible = false
		return
	var tex := load(prop_path) as Texture2D
	if not tex:
		_weapon_fallback_sprite.visible = false
		return
	_weapon_fallback_sprite.texture = tex
	_weapon_fallback_sprite.flip_h = (facing_dir < 0)
	_weapon_fallback_sprite.position = Vector3(0.42 * facing_dir, 0.58, 0.06)
	_weapon_fallback_sprite.visible = true


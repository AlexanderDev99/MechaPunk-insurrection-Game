extends CharacterBody3D
class_name SentinelBot3D

## Centinela de Seguridad en 2.5D Real (Godot 3D Forward+ — Eje Z bloqueado en 0.0)
## Incluye IA táctica completa (recuperación de borde, captura de Tarjeta, ataques cargados,
## evasión y escudo) + modo Dummy con [B].

signal instability_changed(new_percent: float)
signal shield_changed(current: float, max_val: float)
signal landed_hit(target: Node, is_heavy: bool, charge_ratio: float)
signal keycard_drop_requested(fighter: Node, launch_velocity: Vector3)
signal shield_broken(fighter: Node)

enum AttackKind { NONE, JAB, KICK, HEAVY }

@export var team: String = "security"
@export var ai_enabled: bool = true

@export_group("Movimiento Táctico (Unidad Pesada)")
@export var move_speed: float = 5.2
@export var carrier_speed_multiplier: float = 0.90
@export var ground_accel: float = 38.0
@export var ground_friction: float = 28.0
@export var air_accel: float = 25.0
@export var air_drag: float = 4.0
@export var jump_velocity: float = 10.0
@export var double_jump_velocity: float = 9.3
@export var gravity: float = 25.0
@export var max_fall_speed: float = 15.0

@export_group("Escudo y Combate")
@export var max_shield: float = 100.0
@export var shield_regen_rate: float = 20.0
@export var shield_break_stun: float = 1.2

@onready var sprite: AnimatedSprite3D = $AnimatedSprite3D
@onready var attack_hitbox: Area3D = $AttackHitbox
@onready var fighter_light: OmniLight3D = $FighterLight
@onready var shield_mesh: MeshInstance3D = $VisualFX/ShieldMesh
@onready var carrier_ring: MeshInstance3D = $VisualFX/CarrierRing
@onready var stun_halo: MeshInstance3D = $VisualFX/StunHalo
@onready var charge_ring: MeshInstance3D = $VisualFX/ChargeRing
@onready var pct_label: Label3D = $PctLabel
@onready var status_label: Label3D = $StatusLabel

var base_tint: Color = Color.WHITE
var team_color: Color = Color(1.0, 0.24, 0.55, 1.0)
var kb_taken_mult: float = 0.90
var power_mult: float = 1.0

var player_ref: Node3D = null
var keycard_ref: MasterKeycard3D = null

var facing_dir: int = -1
var jumps_left: int = 2
var is_double_jumping: bool = false
var controls_locked: bool = false
var is_ko_waiting: bool = false

var instability: float = 0.0
var hitstun_timer: float = 0.0
var flash_timer: float = 0.0
var stun_timer: float = 0.0
var drop_through_timer: float = 0.0

var shield_hp: float = 100.0
var is_blocking: bool = false
var shield_regen_wait: float = 0.0
var has_keycard: bool = false

var current_attack: AttackKind = AttackKind.NONE
var attack_failsafe_timer: float = 0.0
var is_charging_heavy: bool = false
var charge_time: float = 0.0
var charge_goal: float = 0.45
var last_charge_ratio: float = 0.0
var active_hit_phase: int = 0
var hit_targets: Array[Node] = []

var ai_attack_cd: float = 0.6
var ai_jump_cd: float = 0.0
var ai_block_timer: float = 0.0
var _fx_time: float = 0.0


func _ready() -> void:
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.modulate = base_tint
	sprite.play("idle")
	status_label.visible = false
	_update_facing(-1)
	_update_label()
	_sync_visual_fx(0.0)
	shield_changed.emit(shield_hp, max_shield)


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
	if sprite:
		sprite.modulate = base_tint
	if fighter_light:
		fighter_light.light_color = team_color
	_tint_mesh_material(shield_mesh, Color(team_color.r, team_color.g, team_color.b, 0.28), team_color, 2.2)
	_tint_mesh_material(carrier_ring, team_color, team_color, 3.2)
	_tint_mesh_material(charge_ring, Color(team_color.r, team_color.g, team_color.b, 0.75), team_color, 3.0)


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


func set_arena_refs(target_player: Node3D, target_keycard: MasterKeycard3D) -> void:
	player_ref = target_player
	keycard_ref = target_keycard


func _physics_process(delta: float) -> void:
	if is_ko_waiting:
		return

	_fx_time += delta
	_update_timers(delta)
	_update_oneway_platform_mask()
	global_position.z = 0.0
	velocity.z = 0.0

	if is_on_floor():
		jumps_left = 2
		is_double_jumping = false

	if controls_locked:
		is_blocking = false
		_cancel_attack()
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
		_apply_gravity(delta)
		move_and_slide()
		if is_on_floor() and sprite.animation != "idle":
			sprite.play("idle")
		_sync_visual_fx(delta)
		return

	if stun_timer > 0.0:
		is_blocking = false
		_cancel_attack()
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * 0.6 * delta)
		_apply_gravity(delta)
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

	if hitstun_timer > 0.0:
		is_blocking = false
		_apply_gravity(delta)
		if is_on_floor():
			velocity.x = move_toward(velocity.x, 0.0, ground_friction * 0.45 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, air_drag * delta)
		move_and_slide()
		if is_on_wall() and absf(velocity.x) > 3.5:
			velocity.x = -velocity.x * 0.4
		_sync_visual_fx(delta)
		return

	if not ai_enabled:
		is_blocking = false
		_cancel_attack()
		if not is_on_floor():
			_apply_gravity(delta)
			velocity.x = move_toward(velocity.x, 0.0, air_drag * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
		move_and_slide()
		if sprite.animation != "idle":
			sprite.play("idle")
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
		var charge_ratio := clampf(charge_time / 0.65, 0.0, 1.0)
		sprite.position = Vector3(randf_range(-0.04, 0.04) * charge_ratio, 0.638, 0.0)
		sprite.modulate = base_tint.lerp(Color(1.35, 0.45, 0.85, 1.0), charge_ratio)
	else:
		var effective_speed := move_speed * (carrier_speed_multiplier if has_keycard else 1.0)
		var speed_mult := 0.35 if (current_attack != AttackKind.NONE and is_on_floor()) else 1.0
		if absf(desired_dir) > 0.05:
			if current_attack == AttackKind.NONE:
				_update_facing(int(sign(desired_dir)))
			var accel := ground_accel if is_on_floor() else air_accel
			velocity.x = move_toward(velocity.x, desired_dir * effective_speed * speed_mult, accel * delta)
		else:
			var decel := ground_friction if is_on_floor() else air_drag
			velocity.x = move_toward(velocity.x, 0.0, decel * delta)

	_apply_gravity(delta)
	move_and_slide()

	if current_attack != AttackKind.NONE:
		_check_attack_hitbox()

	_update_animation(desired_dir)
	_sync_visual_fx(delta)


func _update_oneway_platform_mask() -> void:
	var inside_underside := false
	for p in get_tree().get_nodes_in_group("oneway_platforms"):
		if p is Node3D:
			var half_w: float = float(p.get_meta("half_width", 1.85))
			if absf(global_position.x - p.global_position.x) < (half_w + 0.32):
				if global_position.y < p.global_position.y - 0.08 and global_position.y > p.global_position.y - 1.45:
					inside_underside = true
					break
	var enable_oneway := (drop_through_timer <= 0.0) and (velocity.y <= 0.15) and (not inside_underside)
	set_collision_mask_value(2, enable_oneway)


func _run_tactical_ai(delta: float) -> float:
	if is_charging_heavy:
		charge_time += delta
		if charge_time >= charge_goal:
			last_charge_ratio = clampf(charge_time / 0.65, 0.0, 1.0)
			is_charging_heavy = false
			_start_attack(AttackKind.HEAVY)
		return 0.0

	if current_attack != AttackKind.NONE or is_blocking:
		return 0.0

	# 1. Recuperación si cae por debajo del nivel principal o en el aire lejos del borde
	if (not is_on_floor()) and (absf(global_position.x) > 8.8 or global_position.y < -0.25):
		var center_dir := signf(-global_position.x)
		if velocity.y < -0.4 and jumps_left > 0 and ai_jump_cd <= 0.0:
			_ai_jump(center_dir)
		return center_dir

	var target_pos := Vector3.ZERO
	var should_attack_player := false

	if is_instance_valid(keycard_ref) and keycard_ref.state == MasterKeycard3D.CardState.LOOSE:
		target_pos = keycard_ref.global_position
	elif has_keycard and is_instance_valid(player_ref):
		var away_dir := signf(global_position.x - player_ref.global_position.x)
		if absf(away_dir) < 0.1:
			away_dir = 1.0
		var evade_x := clampf(global_position.x + away_dir * 4.0, -5.5, 5.5)
		if absf(global_position.x) > 5.0 and signf(global_position.x) == away_dir:
			target_pos = Vector3(0.0, 3.8, 0.0)
		else:
			target_pos = Vector3(evade_x, 2.0 if absf(global_position.x - player_ref.global_position.x) < 2.8 else 0.0, 0.0)

		var dist_to_player := global_position.distance_to(player_ref.global_position)
		if dist_to_player < 1.35 and is_on_floor():
			if shield_hp > 35.0 and randf() < 0.06:
				is_blocking = true
				ai_block_timer = 0.42
				return 0.0
			elif ai_attack_cd <= 0.0:
				should_attack_player = true
	elif is_instance_valid(player_ref):
		target_pos = player_ref.global_position
		should_attack_player = true

	var dx := target_pos.x - global_position.x
	var dy := target_pos.y - global_position.y

	if should_attack_player and is_instance_valid(player_ref):
		var pdx := player_ref.global_position.x - global_position.x
		var pdy := player_ref.global_position.y - global_position.y
		if absf(pdx) < 1.25 and absf(pdy) < 0.95 and ai_attack_cd <= 0.0:
			_update_facing(int(sign(pdx)) if absf(pdx) > 0.05 else facing_dir)
			ai_attack_cd = randf_range(0.75, 1.25)
			var prefer_heavy: bool = bool(player_ref.get("has_keycard"))
			if prefer_heavy and randf() < 0.58:
				is_charging_heavy = true
				charge_time = 0.0
				charge_goal = randf_range(0.32, 0.55)
				sprite.play("attack_heavy")
				sprite.pause()
				sprite.frame = 2
			elif absf(pdx) >= 1.15:
				_start_attack(AttackKind.KICK)
			else:
				_start_attack(AttackKind.JAB)
			return 0.0

	# Navegación vertical (en 3D +Y es arriba)
	if dy > 1.0 and ai_jump_cd <= 0.0 and jumps_left > 0:
		if is_on_floor() or velocity.y < -0.5:
			_ai_jump(signf(dx))
	elif dy < -1.2 and is_on_floor() and global_position.y > 0.4:
		drop_through_timer = 0.24
		set_collision_mask_value(2, false)
		global_position.y -= 0.09

	if absf(dx) < 0.3:
		return 0.0
	return signf(dx)


func _ai_jump(dir_x: float) -> void:
	ai_jump_cd = 0.34
	if is_on_floor():
		velocity.y = jump_velocity
		jumps_left = 1
		is_double_jumping = false
		sprite.play("jump_up")
	elif jumps_left > 0:
		velocity.y = double_jump_velocity
		jumps_left -= 1
		is_double_jumping = true
		if absf(dir_x) > 0.1:
			_update_facing(int(sign(dir_x)))
		sprite.play("front_flip")


func _start_attack(kind: AttackKind) -> void:
	current_attack = kind
	active_hit_phase = 0
	hit_targets.clear()
	sprite.position = Vector3(0.0, 0.638, 0.0)
	sprite.modulate = base_tint

	if kind == AttackKind.JAB:
		attack_failsafe_timer = 0.35
		sprite.play("attack_jab")
		velocity.x += facing_dir * 1.1
	elif kind == AttackKind.KICK:
		attack_failsafe_timer = 0.52
		sprite.play("attack_kick")
		velocity.x += facing_dir * 3.6
	elif kind == AttackKind.HEAVY:
		attack_failsafe_timer = 0.55
		sprite.play("attack_heavy")
		sprite.frame = 3
		velocity.x += facing_dir * (2.4 + 1.8 * last_charge_ratio)


func _cancel_attack() -> void:
	current_attack = AttackKind.NONE
	attack_failsafe_timer = 0.0
	is_charging_heavy = false
	active_hit_phase = 0
	hit_targets.clear()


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
			damage_pct = 7.0
			base_kb = 3.4
			kb_scaling = 2.2
			kb_dir = Vector3(facing_dir, 0.28, 0.0)
	elif current_attack == AttackKind.KICK:
		if frame >= 2 and frame <= 4:
			hit_phase = 1
			damage_pct = 11.0
			base_kb = 5.4
			kb_scaling = 3.8
			kb_dir = Vector3(facing_dir, 0.44, 0.0)
	elif current_attack == AttackKind.HEAVY:
		if frame >= 4 and frame <= 5:
			hit_phase = 1
			is_heavy = true
			damage_pct = lerpf(14.0, 24.0, last_charge_ratio)
			base_kb = lerpf(6.6, 9.6, last_charge_ratio)
			kb_scaling = lerpf(5.2, 8.5, last_charge_ratio)
			kb_dir = Vector3(facing_dir, 0.55, 0.0)

	if hit_phase == 0:
		return

	if hit_phase != active_hit_phase:
		active_hit_phase = hit_phase
		hit_targets.clear()

	for body in attack_hitbox.get_overlapping_bodies():
		if body == self or body in hit_targets:
			continue
		if body.has_method("apply_hit"):
			hit_targets.append(body)
			var connected: bool = body.apply_hit(damage_pct * power_mult, kb_dir, base_kb * power_mult, kb_scaling * power_mult, is_heavy)
			if connected:
				landed_hit.emit(body, is_heavy, last_charge_ratio if is_heavy else 0.0)


func _update_timers(delta: float) -> void:
	if hitstun_timer > 0.0:
		hitstun_timer -= delta
	if ai_attack_cd > 0.0:
		ai_attack_cd -= delta
	if ai_jump_cd > 0.0:
		ai_jump_cd -= delta
	if ai_block_timer > 0.0:
		ai_block_timer -= delta
	if shield_regen_wait > 0.0:
		shield_regen_wait -= delta
	if drop_through_timer > 0.0:
		drop_through_timer -= delta

	if current_attack != AttackKind.NONE:
		attack_failsafe_timer -= delta
		if attack_failsafe_timer <= 0.0:
			_cancel_attack()

	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		if stun_timer <= 0.0:
			shield_hp = max_shield * 0.5
			shield_changed.emit(shield_hp, max_shield)
			sprite.modulate = base_tint
			sprite.position = Vector3(0.0, 0.638, 0.0)

	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0 and stun_timer <= 0.0:
			sprite.modulate = base_tint
			sprite.position = Vector3(0.0, 0.638, 0.0)
		else:
			sprite.position = Vector3(randf_range(-0.06, 0.06), 0.638 + randf_range(-0.05, 0.05), 0.0)


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = maxf(velocity.y - gravity * delta, -max_fall_speed)


func _update_facing(dir: int) -> void:
	facing_dir = dir
	sprite.flip_h = (facing_dir < 0)
	attack_hitbox.position.x = 0.65 * facing_dir


func _update_animation(move_dir: float) -> void:
	if is_charging_heavy or current_attack != AttackKind.NONE or is_blocking:
		return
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

	if absf(move_dir) > 0.05:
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
		"attack_jab", "attack_kick", "attack_heavy":
			_cancel_attack()


func _sync_visual_fx(delta: float) -> void:
	shield_mesh.visible = is_blocking and shield_hp > 0.0
	if shield_mesh.visible:
		var ratio := clampf(shield_hp / max_shield, 0.0, 1.0)
		var sc := lerpf(0.55, 1.05, ratio)
		shield_mesh.scale = Vector3(sc, sc, sc)

	carrier_ring.visible = has_keycard
	if has_keycard:
		carrier_ring.rotate_y(delta * 3.5)
		var pulse := 1.0 + 0.08 * sin(_fx_time * 7.5)
		carrier_ring.scale = Vector3(pulse, 1.0, pulse)

	stun_halo.visible = stun_timer > 0.0
	if stun_halo.visible:
		stun_halo.rotate_y(delta * 6.5)

	charge_ring.visible = is_charging_heavy
	if is_charging_heavy:
		var cr := clampf(charge_time / 0.65, 0.0, 1.0)
		var s := lerpf(1.35, 0.6, cr)
		charge_ring.scale = Vector3(s, s, s)
		charge_ring.rotate_z(delta * 5.0)


func can_pick_keycard() -> bool:
	return visible and not is_ko_waiting and not controls_locked and stun_timer <= 0.0 and hitstun_timer <= 0.0


func set_has_keycard(carried: bool) -> void:
	has_keycard = carried
	fighter_light.light_energy = 3.8 if carried else 1.6
	fighter_light.omni_range = 6.2 if carried else 3.8
	_sync_visual_fx(0.0)


func apply_hit(damage_pct: float, direction: Vector3, base_force: float, kb_scaling: float, force_drop_keycard: bool = false) -> bool:
	if is_ko_waiting or controls_locked:
		return false

	if is_blocking and shield_hp > 0.0:
		var shield_damage := damage_pct * (2.6 if force_drop_keycard else 1.8)
		shield_hp = maxf(0.0, shield_hp - shield_damage)
		shield_regen_wait = 0.7
		shield_changed.emit(shield_hp, max_shield)
		velocity.x = signf(direction.x) * 2.6
		if shield_hp <= 0.0:
			_trigger_shield_break(direction)
		return true

	instability = clampf(instability + damage_pct, 0.0, 300.0)
	instability_changed.emit(instability)
	_update_label()

	var total_force := (base_force + (instability / 100.0) * kb_scaling) * kb_taken_mult
	var dir_2d := Vector3(direction.x, direction.y, 0.0).normalized()
	velocity = dir_2d * total_force
	hitstun_timer = clampf(0.18 + (instability / 300.0) * 0.45, 0.18, 0.65)
	flash_timer = 0.14
	_cancel_attack()
	sprite.modulate = Color(2.4, 2.4, 2.4, 1.0)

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
	shield_broken.emit(self)
	if has_keycard:
		keycard_drop_requested.emit(self, Vector3(-facing_dir * 4.0, 6.8, 0.0))


func _update_label() -> void:
	pct_label.text = "%d%%" % int(round(instability))
	if instability < 60.0:
		pct_label.modulate = Color(0.95, 0.98, 1.0)
	elif instability < 130.0:
		pct_label.modulate = Color(1.0, 0.85, 0.25)
	elif instability < 200.0:
		pct_label.modulate = Color(1.0, 0.48, 0.15)
	else:
		pct_label.modulate = Color(1.0, 0.18, 0.35)


func set_ko_state(waiting: bool) -> void:
	is_ko_waiting = waiting
	visible = not waiting
	set_physics_process(not waiting)
	$CollisionShape3D.set_deferred("disabled", waiting)


func respawn_at(pos: Vector3) -> void:
	global_position = Vector3(pos.x, pos.y, 0.0)
	velocity = Vector3.ZERO
	instability = 0.0
	hitstun_timer = 0.0
	flash_timer = 0.0
	stun_timer = 0.0
	is_blocking = false
	_cancel_attack()
	shield_hp = max_shield
	shield_changed.emit(shield_hp, max_shield)
	sprite.modulate = base_tint
	sprite.position = Vector3(0.0, 0.638, 0.0)
	status_label.visible = false
	_update_label()
	instability_changed.emit(instability)
	set_ko_state(false)
	_sync_visual_fx(0.0)

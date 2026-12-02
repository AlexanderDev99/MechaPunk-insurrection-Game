extends CharacterBody2D
class_name DummyTarget

## Centinela de Seguridad (Protocolo Fuga: Arena 2.5D - Fase 1)
## - Modo IA Táctica ON (por defecto): persigue la Tarjeta Maestra, intenta robártela con
##   ataques cargados, huye si la consigue, se recupera del borde y usa escudo defensivo.
## - Modo Dummy OFF (pulsa [B]): queda estático para practicar combos y knockback.

signal instability_changed(new_percent: float)
signal shield_changed(current: float, max_val: float)
signal landed_hit(target: Node, is_heavy: bool, charge_ratio: float)
signal keycard_drop_requested(fighter: Node, launch_velocity: Vector2)
signal shield_broken(fighter: Node)

enum AttackKind { NONE, JAB, KICK, HEAVY }

@export var team: String = "security"
@export var ai_enabled: bool = true

@export_group("Movimiento Táctico (Unidad Pesada)")
@export var move_speed: float = 212.0
@export var carrier_speed_multiplier: float = 0.90 # GDD: -10% al portar tarjeta
@export var ground_accel: float = 1600.0
@export var ground_friction: float = 1100.0
@export var air_accel: float = 1050.0
@export var air_drag: float = 160.0
@export var jump_velocity: float = -390.0
@export var double_jump_velocity: float = -360.0
@export var gravity: float = 1050.0
@export var max_fall_speed: float = 640.0

@export_group("Escudo y Combate")
@export var max_shield: float = 100.0
@export var shield_regen_rate: float = 20.0
@export var shield_break_stun: float = 1.2

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var visuals: FighterVisuals = $FighterVisuals
@onready var pct_label: Label = $PctLabel
@onready var status_label: Label = $StatusLabel

const BASE_TINT := Color(0.68, 0.30, 0.56, 1.0) # Tintado Centinela Seguridad (oscuro/magenta)

var player_ref: Node2D = null
var keycard_ref: MasterKeycard = null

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
var is_charging_heavy: bool = false
var charge_time: float = 0.0
var charge_goal: float = 0.45
var last_charge_ratio: float = 0.0
var active_hit_phase: int = 0
var hit_targets: Array[Node] = []

# Temporizadores IA
var ai_attack_cd: float = 0.6
var ai_jump_cd: float = 0.0
var ai_block_timer: float = 0.0


func _ready() -> void:
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.modulate = BASE_TINT
	sprite.play("idle")
	status_label.visible = false
	_update_facing(-1)
	_update_label()
	_sync_visuals()
	shield_changed.emit(shield_hp, max_shield)


func set_arena_refs(target_player: Node2D, target_keycard: MasterKeycard) -> void:
	player_ref = target_player
	keycard_ref = target_keycard


func _physics_process(delta: float) -> void:
	if is_ko_waiting:
		return

	_update_timers(delta)

	if is_on_floor():
		jumps_left = 2
		is_double_jumping = false

	if controls_locked:
		is_blocking = false
		is_charging_heavy = false
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
		_apply_gravity(delta)
		move_and_slide()
		if is_on_floor() and sprite.animation != "idle":
			sprite.play("idle")
		_sync_visuals()
		return

	# Aturdido (1.2s por rotura de escudo)
	if stun_timer > 0.0:
		is_blocking = false
		is_charging_heavy = false
		current_attack = AttackKind.NONE
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * 0.6 * delta)
		_apply_gravity(delta)
		move_and_slide()
		sprite.position = Vector2(sin(Time.get_ticks_msec() * 0.04) * 2.5, -29.0)
		sprite.modulate = Color(1.0, 0.72, 0.4, 1.0)
		if sprite.animation != "idle":
			sprite.play("idle")
		status_label.text = "ATURDIDO"
		status_label.modulate = Color(1.0, 0.85, 0.2, 1.0)
		status_label.visible = true
		_sync_visuals()
		return
	else:
		status_label.visible = false

	# Hitstun por knockback
	if hitstun_timer > 0.0:
		is_blocking = false
		_apply_gravity(delta)
		if is_on_floor():
			velocity.x = move_toward(velocity.x, 0.0, ground_friction * 0.45 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, air_drag * delta)
		move_and_slide()
		if is_on_wall() and absf(velocity.x) > 150.0:
			velocity.x = -velocity.x * 0.4
		_sync_visuals()
		return

	# Modo Dummy estático (cuando el usuario apaga la IA con [B])
	if not ai_enabled:
		is_blocking = false
		is_charging_heavy = false
		current_attack = AttackKind.NONE
		if not is_on_floor():
			_apply_gravity(delta)
			velocity.x = move_toward(velocity.x, 0.0, air_drag * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
		move_and_slide()
		if sprite.animation != "idle":
			sprite.play("idle")
		_sync_visuals()
		return

	# Regenerar escudo si no bloquea
	if ai_block_timer <= 0.0:
		is_blocking = false
		if shield_regen_wait <= 0.0 and shield_hp < max_shield:
			shield_hp = minf(max_shield, shield_hp + shield_regen_rate * delta)
			shield_changed.emit(shield_hp, max_shield)

	# Ejecutar decisiones de IA táctica
	var desired_dir := _run_tactical_ai(delta)

	if is_blocking:
		shield_regen_wait = 0.7
		shield_hp = maxf(0.0, shield_hp - 12.0 * delta)
		shield_changed.emit(shield_hp, max_shield)
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * 1.4 * delta)
		if shield_hp <= 0.0:
			_trigger_shield_break(Vector2(-facing_dir, -0.3))
	elif is_charging_heavy:
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
		var charge_ratio := clampf(charge_time / 0.65, 0.0, 1.0)
		sprite.position = Vector2(randf_range(-1.5, 1.5) * charge_ratio, -29.0)
		sprite.modulate = BASE_TINT.lerp(Color(1.35, 0.45, 0.85, 1.0), charge_ratio)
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
	_sync_visuals()


func _run_tactical_ai(delta: float) -> float:
	# Si está cargando golpe pesado, continuar hasta soltarlo
	if is_charging_heavy:
		charge_time += delta
		if charge_time >= charge_goal:
			last_charge_ratio = clampf(charge_time / 0.65, 0.0, 1.0)
			is_charging_heavy = false
			_start_attack(AttackKind.HEAVY)
		return 0.0

	if current_attack != AttackKind.NONE or is_blocking:
		return 0.0

	# 1. Prioridad máxima: recuperarse si fue lanzado fuera del piso principal
	if absf(global_position.x) > 240.0 or global_position.y > 116.0:
		var center_dir := signf(-global_position.x)
		if (not is_on_floor()) and velocity.y > 10.0 and jumps_left > 0 and ai_jump_cd <= 0.0:
			_ai_jump(center_dir)
		return center_dir

	# 2. Definir objetivo según el estado de la Tarjeta Maestra
	var target_pos := Vector2.ZERO
	var should_attack_player := false

	if is_instance_valid(keycard_ref) and keycard_ref.state == MasterKeycard.CardState.LOOSE:
		target_pos = keycard_ref.global_position
	elif has_keycard and is_instance_valid(player_ref):
		# Huir manteniendo distancia y evitando caerse por los bordes
		var away_dir := signf(global_position.x - player_ref.global_position.x)
		if absf(away_dir) < 0.1:
			away_dir = 1.0
		var evade_x := clampf(global_position.x + away_dir * 160.0, -210.0, 210.0)
		# Si está acorralado en un borde, salta hacia el centro superior
		if absf(global_position.x) > 195.0 and signf(global_position.x) == away_dir:
			evade_x = 0.0
			target_pos = Vector2(0.0, -30.0)
		else:
			target_pos = Vector2(evade_x, 40.0 if absf(global_position.x - player_ref.global_position.x) < 110.0 else 108.0)

		var dist_to_player := global_position.distance_to(player_ref.global_position)
		if dist_to_player < 54.0 and is_on_floor():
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

	# 3. Decidir ataque cuando está cerca del jugador
	if should_attack_player and is_instance_valid(player_ref):
		var pdx := player_ref.global_position.x - global_position.x
		var pdy := player_ref.global_position.y - global_position.y
		if absf(pdx) < 48.0 and absf(pdy) < 38.0 and ai_attack_cd <= 0.0:
			_update_facing(int(sign(pdx)) if absf(pdx) > 1.0 else facing_dir)
			ai_attack_cd = randf_range(0.75, 1.25)
			var prefer_heavy: bool = bool(player_ref.get("has_keycard"))
			if prefer_heavy and randf() < 0.58:
				is_charging_heavy = true
				charge_time = 0.0
				charge_goal = randf_range(0.32, 0.55)
				sprite.play("attack_heavy")
				sprite.pause()
				sprite.frame = 2
			elif absf(pdx) >= 34.0:
				_start_attack(AttackKind.KICK)
			else:
				_start_attack(AttackKind.JAB)
			return 0.0

	# 4. Navegación vertical por plataformas
	if dy < -40.0 and ai_jump_cd <= 0.0 and jumps_left > 0:
		if is_on_floor() or velocity.y > 20.0:
			_ai_jump(signf(dx))
	elif dy > 48.0 and is_on_floor() and global_position.y < 100.0:
		# Bajar por plataforma semitransparente
		set_collision_mask_value(2, false)
		drop_through_timer = 0.18
		position.y += 2.0

	if absf(dx) < 12.0:
		return 0.0
	return signf(dx)


func _ai_jump(dir_x: float) -> void:
	ai_jump_cd = 0.32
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
	sprite.position = Vector2(0.0, -29.0)
	sprite.modulate = BASE_TINT

	if kind == AttackKind.JAB:
		sprite.play("attack_jab")
		velocity.x += facing_dir * 40.0
	elif kind == AttackKind.KICK:
		sprite.play("attack_kick")
		velocity.x += facing_dir * 95.0
	elif kind == AttackKind.HEAVY:
		sprite.play("attack_heavy")
		sprite.frame = 3
		velocity.x += facing_dir * (95.0 + 75.0 * last_charge_ratio)


func _check_attack_hitbox() -> void:
	var frame := sprite.frame
	var hit_phase := 0
	var damage_pct := 0.0
	var base_kb := 0.0
	var kb_scaling := 0.0
	var kb_dir := Vector2(facing_dir, -0.35)
	var is_heavy := false

	if current_attack == AttackKind.JAB:
		if frame >= 1 and frame <= 2:
			hit_phase = 1
			damage_pct = 6.5
			base_kb = 135.0
			kb_scaling = 85.0
			kb_dir = Vector2(facing_dir, -0.25)
	elif current_attack == AttackKind.KICK:
		if frame >= 2 and frame <= 4:
			hit_phase = 1
			damage_pct = 11.0
			base_kb = 205.0
			kb_scaling = 145.0
			kb_dir = Vector2(facing_dir, -0.42)
	elif current_attack == AttackKind.HEAVY:
		if frame >= 4 and frame <= 5:
			hit_phase = 1
			is_heavy = true
			damage_pct = lerpf(14.0, 24.0, last_charge_ratio)
			base_kb = lerpf(260.0, 380.0, last_charge_ratio)
			kb_scaling = lerpf(210.0, 340.0, last_charge_ratio)
			kb_dir = Vector2(facing_dir, -0.52)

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
			var connected: bool = body.apply_hit(damage_pct, kb_dir, base_kb, kb_scaling, is_heavy)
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

	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		if stun_timer <= 0.0:
			shield_hp = max_shield * 0.5
			shield_changed.emit(shield_hp, max_shield)
			sprite.modulate = BASE_TINT
			sprite.position = Vector2(0.0, -29.0)

	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0 and stun_timer <= 0.0:
			sprite.modulate = BASE_TINT
			sprite.position = Vector2(0.0, -29.0)
		else:
			sprite.position = Vector2(randf_range(-2.5, 2.5), -29.0 + randf_range(-2.0, 2.0))

	if drop_through_timer > 0.0:
		drop_through_timer -= delta
		if drop_through_timer <= 0.0:
			set_collision_mask_value(2, true)


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)


func _update_facing(dir: int) -> void:
	facing_dir = dir
	sprite.flip_h = (facing_dir < 0)
	attack_hitbox.position.x = 26.0 * facing_dir


func _update_animation(move_dir: float) -> void:
	if is_charging_heavy or current_attack != AttackKind.NONE or is_blocking:
		return
	if not is_on_floor():
		if is_double_jumping:
			if sprite.animation != "front_flip":
				sprite.play("front_flip")
		elif velocity.y < 0.0:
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
			if not is_on_floor() and velocity.y >= 0.0:
				sprite.play("fall")
		"attack_jab", "attack_kick", "attack_heavy":
			current_attack = AttackKind.NONE
			active_hit_phase = 0
			hit_targets.clear()


func _sync_visuals() -> void:
	visuals.has_keycard = has_keycard
	visuals.is_blocking = is_blocking
	visuals.shield_ratio = clampf(shield_hp / max_shield, 0.0, 1.0)
	visuals.is_stunned = stun_timer > 0.0
	visuals.charge_ratio = clampf(charge_time / 0.65, 0.0, 1.0) if is_charging_heavy else 0.0
	visuals.refresh()


func can_pick_keycard() -> bool:
	return visible and not is_ko_waiting and not controls_locked and stun_timer <= 0.0 and hitstun_timer <= 0.0


func set_has_keycard(carried: bool) -> void:
	has_keycard = carried
	if has_node("FighterLight"):
		$FighterLight.energy = 1.55 if carried else 0.85
		$FighterLight.texture_scale = 1.75 if carried else 1.15
	_sync_visuals()


func apply_hit(damage_pct: float, direction: Vector2, base_force: float, kb_scaling: float, force_drop_keycard: bool = false) -> bool:
	if is_ko_waiting or controls_locked:
		return false

	if is_blocking and shield_hp > 0.0:
		var shield_damage := damage_pct * (2.6 if force_drop_keycard else 1.8)
		shield_hp = maxf(0.0, shield_hp - shield_damage)
		shield_regen_wait = 0.7
		shield_changed.emit(shield_hp, max_shield)
		velocity.x = signf(direction.x) * 100.0
		if shield_hp <= 0.0:
			_trigger_shield_break(direction)
		_sync_visuals()
		return true

	instability = clampf(instability + damage_pct, 0.0, 300.0)
	instability_changed.emit(instability)
	_update_label()

	var total_force := base_force + (instability / 100.0) * kb_scaling
	velocity = direction.normalized() * total_force
	hitstun_timer = clampf(0.18 + (instability / 300.0) * 0.45, 0.18, 0.65)
	flash_timer = 0.14
	is_charging_heavy = false
	current_attack = AttackKind.NONE
	sprite.modulate = Color(2.2, 2.2, 2.2, 1.0)
	_spawn_hit_sparks()

	if force_drop_keycard and has_keycard:
		var launch_x := (signf(direction.x) if absf(direction.x) > 0.1 else float(-facing_dir)) * 185.0
		keycard_drop_requested.emit(self, Vector2(launch_x, -265.0))

	_sync_visuals()
	return true


func _trigger_shield_break(direction: Vector2) -> void:
	is_blocking = false
	ai_block_timer = 0.0
	stun_timer = shield_break_stun # 1.2s según GDD
	velocity = Vector2(signf(direction.x) * 140.0, -160.0)
	shield_broken.emit(self)
	if has_keycard:
		keycard_drop_requested.emit(self, Vector2(-facing_dir * 160.0, -270.0))


func _spawn_hit_sparks() -> void:
	for i in range(6):
		var spark := ColorRect.new()
		spark.size = Vector2(4, 4)
		spark.color = Color(1.0, 0.78, 0.25, 1.0) if i % 2 == 0 else Color(0.2, 0.95, 1.0, 1.0)
		spark.global_position = global_position + Vector2(0, -28)
		spark.z_index = 20
		get_parent().add_child(spark)
		var angle := randf() * TAU
		var dist := randf_range(18.0, 44.0)
		var target_pos := spark.global_position + Vector2(cos(angle), sin(angle)) * dist
		var tween := spark.create_tween()
		tween.set_parallel(true)
		tween.tween_property(spark, "global_position", target_pos, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(spark, "modulate:a", 0.0, 0.2)
		tween.chain().tween_callback(spark.queue_free)


func _update_label() -> void:
	pct_label.text = "%d%%" % int(round(instability))
	if instability < 60.0:
		pct_label.modulate = Color(0.95, 0.95, 1.0)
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
	$CollisionShape2D.set_deferred("disabled", waiting)


func respawn_at(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	instability = 0.0
	hitstun_timer = 0.0
	flash_timer = 0.0
	stun_timer = 0.0
	is_blocking = false
	is_charging_heavy = false
	current_attack = AttackKind.NONE
	shield_hp = max_shield
	shield_changed.emit(shield_hp, max_shield)
	set_collision_mask_value(2, true)
	sprite.modulate = BASE_TINT
	sprite.position = Vector2(0.0, -29.0)
	status_label.visible = false
	_update_label()
	instability_changed.emit(instability)
	set_ko_state(false)
	_sync_visuals()

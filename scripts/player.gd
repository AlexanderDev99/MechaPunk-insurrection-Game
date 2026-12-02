extends CharacterBody2D
class_name PlayerFighter

## Controlador del Fugitivo-01 (Protocolo Fuga: Arena 2.5D - Fase 1 Completa)
## - Movimiento 2.5D con salto parabólico inmediato (W+D / W+A), doble salto (front_flip),
##   bajar plataformas, caída rápida y dash direccional (1.5s CD)
## - Combate terrestre y aéreo (combo básico en el aire + golpe pesado aéreo instantáneo)
## - Escudo/bloqueo con aturdimiento de 1.2s al romperse + Aura de Portador (-10% vel)

signal instability_changed(new_percent: float)
signal shield_changed(current: float, max_val: float)
signal dash_cooldown_changed(remaining: float, total: float)
signal landed_hit(target: Node, is_heavy: bool, charge_ratio: float)
signal keycard_drop_requested(fighter: Node, launch_velocity: Vector2)
signal shield_broken(fighter: Node)

enum AttackKind { NONE, JAB, KICK, HEAVY }

@export var team: String = "fugitives"

@export_group("Movimiento")
@export var move_speed: float = 235.0
@export var carrier_speed_multiplier: float = 0.90 # GDD: penalización del 10% al portar la tarjeta
@export var ground_accel: float = 2000.0
@export var ground_friction: float = 1750.0
@export var air_accel: float = 1650.0
@export var air_drag: float = 280.0

@export_group("Salto y Gravedad")
@export var jump_velocity: float = -405.0
@export var double_jump_velocity: float = -375.0
@export var gravity: float = 1050.0
@export var fast_fall_gravity: float = 1950.0
@export var max_fall_speed: float = 520.0
@export var max_fast_fall_speed: float = 760.0
@export var max_jumps: int = 2
@export var coyote_time: float = 0.10
@export var jump_buffer_time: float = 0.14

@export_group("Dash (GDD: 1.5s enfriamiento)")
@export var dash_speed: float = 490.0
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 1.5

@export_group("Escudo y Combate (GDD: rotura = 1.2s aturdimiento)")
@export var max_charge_time: float = 0.75
@export var max_shield: float = 100.0
@export var shield_drain_rate: float = 14.0
@export var shield_regen_rate: float = 22.0
@export var shield_regen_delay: float = 0.65
@export var shield_break_stun: float = 1.2

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var visuals: FighterVisuals = $FighterVisuals
@onready var status_label: Label = $StatusLabel

var facing_dir: int = 1
var jumps_left: int = 2
var coyote_timer: float = 0.0
var was_on_floor: bool = false

# Buffers de entrada capturados en _input() para no perder pulsaciones simultáneas (W+D, W+A, golpes aéreos)
var jump_buffer_timer: float = 0.0
var attack_basic_buffer: float = 0.0
var attack_heavy_buffer: float = 0.0
var dash_buffer_timer: float = 0.0
var drop_buffer_timer: float = 0.0

var is_double_jumping: bool = false
var is_landing: bool = false
var air_stall_used: bool = false
var controls_locked: bool = false

# Dash
var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_cd_timer: float = 0.0
var dash_ghost_timer: float = 0.0
var is_invulnerable: bool = false

# Plataformas semitransparentes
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

# Inestabilidad estructural (0% a 300% según GDD) & Tarjeta
var instability: float = 0.0
var hitstun_timer: float = 0.0
var flash_timer: float = 0.0
var has_keycard: bool = false


func _ready() -> void:
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.play("idle")
	status_label.visible = false
	_update_facing(1)
	_sync_visuals()
	shield_changed.emit(shield_hp, max_shield)


func _input(event: InputEvent) -> void:
	if controls_locked:
		return
	if event.is_echo():
		return
	if event.is_action_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	if event.is_action_pressed("attack_basic"):
		attack_basic_buffer = 0.14
	if event.is_action_pressed("attack_heavy"):
		attack_heavy_buffer = 0.14
	if event.is_action_pressed("dash"):
		dash_buffer_timer = 0.12
	if event.is_action_pressed("move_down"):
		drop_buffer_timer = 0.12


func _physics_process(delta: float) -> void:
	_update_timers(delta)

	if controls_locked:
		is_blocking = false
		is_charging_heavy = false
		current_attack = AttackKind.NONE
		sprite.speed_scale = 1.0
		_clear_input_buffers()
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
		_apply_gravity(delta, false)
		move_and_slide()
		if is_on_floor() and sprite.animation != "idle":
			sprite.play("idle")
		_sync_visuals()
		return

	# Recarga de saltos, air-stall y coyote time
	if is_on_floor():
		if not was_on_floor and velocity.y >= 0.0 and current_attack == AttackKind.NONE and not is_dashing and stun_timer <= 0.0:
			is_landing = true
		jumps_left = max_jumps
		coyote_timer = coyote_time
		is_double_jumping = false
		air_stall_used = false
	else:
		is_landing = false
	was_on_floor = is_on_floor()

	# Estado: Aturdido (1.2s por rotura de escudo o PEM)
	if stun_timer > 0.0:
		is_blocking = false
		is_charging_heavy = false
		current_attack = AttackKind.NONE
		sprite.speed_scale = 1.0
		_clear_input_buffers()
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * 0.6 * delta)
		_apply_gravity(delta, false)
		move_and_slide()
		sprite.position = Vector2(sin(Time.get_ticks_msec() * 0.04) * 2.5, -29.0)
		sprite.modulate = Color(1.0, 0.82, 0.45, 1.0)
		if sprite.animation != "idle":
			sprite.play("idle")
		status_label.text = "ATURDIDO"
		status_label.modulate = Color(1.0, 0.85, 0.2, 1.0)
		status_label.visible = true
		_sync_visuals()
		return
	else:
		status_label.visible = false

	# Estado: Hitstun (recibiendo knockback)
	if hitstun_timer > 0.0:
		is_blocking = false
		sprite.speed_scale = 1.0
		_apply_gravity(delta, false)
		move_and_slide()
		_update_animation(0.0)
		_sync_visuals()
		return

	var input_x := Input.get_axis("move_left", "move_right")
	var holding_down := Input.is_action_pressed("move_down")
	var holding_block := Input.is_action_pressed("block")
	var effective_speed := move_speed * (carrier_speed_multiplier if has_keycard else 1.0)

	# Dash direccional (cancela bloqueo, carga, ataque o aterrizaje)
	if dash_buffer_timer > 0.0 and dash_cd_timer <= 0.0 and not is_dashing:
		dash_buffer_timer = 0.0
		_start_dash(input_x)

	if is_dashing:
		_process_dash(delta)
		move_and_slide()
		_update_animation(input_x)
		_sync_visuals()
		return

	# Escudo / Bloqueo defensivo (en el suelo cuando no ataca ni carga)
	if holding_block and is_on_floor() and current_attack == AttackKind.NONE and not is_charging_heavy and shield_hp > 0.0:
		is_blocking = true
		shield_regen_wait = shield_regen_delay
		shield_hp = maxf(0.0, shield_hp - shield_drain_rate * delta)
		shield_changed.emit(shield_hp, max_shield)
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * 1.4 * delta)
		if shield_hp <= 0.0:
			_trigger_shield_break(Vector2(-facing_dir, -0.3))
		move_and_slide()
		if sprite.animation != "idle":
			sprite.play("idle")
		_sync_visuals()
		return
	else:
		is_blocking = false

	# Regeneración gradual del escudo cuando no se usa
	if shield_regen_wait <= 0.0 and shield_hp < max_shield:
		shield_hp = minf(max_shield, shield_hp + shield_regen_rate * delta)
		shield_changed.emit(shield_hp, max_shield)

	# Bajar a través de plataformas semitransparentes (capa 2)
	if is_on_floor() and drop_buffer_timer > 0.0 and not is_charging_heavy:
		drop_buffer_timer = 0.0
		_start_drop_through()

	# Salto parabólico y Doble Salto (Front Flip) — se evalúa antes del combate para respuesta inmediata
	# También permite cancelar la recuperación final de un ataque o hacer doble salto en el aire
	var can_cancel_for_jump := (current_attack == AttackKind.NONE) \
		or (not is_on_floor() and jumps_left > 0) \
		or (current_attack == AttackKind.JAB and sprite.frame >= 2) \
		or (current_attack == AttackKind.KICK and sprite.frame >= 4)

	if jump_buffer_timer > 0.0 and not is_charging_heavy and can_cancel_for_jump:
		if coyote_timer > 0.0:
			# Primer salto (parábola inmediata si se pulsa A/D junto a W/Espacio)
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
		elif jumps_left > 0:
			# Doble salto en el aire -> Front Flip directo con impulso parabólico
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

	# Salto de altura variable al soltar temprano
	if Input.is_action_just_released("jump") and velocity.y < -120.0:
		velocity.y *= 0.58

	# Gestión de ataques (terrestres y aéreos)
	_handle_combat_input(delta, input_x)

	# Movimiento horizontal
	if is_charging_heavy:
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
		var charge_ratio := clampf(charge_time / max_charge_time, 0.0, 1.0)
		sprite.position = Vector2(randf_range(-1.5, 1.5) * charge_ratio, -29.0)
		sprite.modulate = Color(1.0 - 0.35 * charge_ratio, 1.0 + 0.35 * charge_ratio, 1.0 + 0.65 * charge_ratio, 1.0)
	else:
		if flash_timer <= 0.0:
			sprite.position = Vector2(0.0, -29.0)
			if not is_invulnerable:
				sprite.modulate = Color.WHITE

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

	# Gravedad + Caída rápida
	var is_fast_falling := (not is_on_floor()) and holding_down and velocity.y > -40.0
	_apply_gravity(delta, is_fast_falling)

	move_and_slide()

	if current_attack != AttackKind.NONE:
		_check_attack_hitbox()

	_update_animation(input_x)
	_sync_visuals()


func _update_timers(delta: float) -> void:
	if coyote_timer > 0.0:
		coyote_timer -= delta
	if jump_buffer_timer > 0.0:
		jump_buffer_timer -= delta
	if attack_basic_buffer > 0.0:
		attack_basic_buffer -= delta
	if attack_heavy_buffer > 0.0:
		attack_heavy_buffer -= delta
	if dash_buffer_timer > 0.0:
		dash_buffer_timer -= delta
	if drop_buffer_timer > 0.0:
		drop_buffer_timer -= delta
	if hitstun_timer > 0.0:
		hitstun_timer -= delta
	if shield_regen_wait > 0.0:
		shield_regen_wait -= delta

	# Seguridad: evita que un ataque quede trabado si una animación se interrumpe
	if current_attack != AttackKind.NONE:
		attack_failsafe_timer -= delta
		if attack_failsafe_timer <= 0.0:
			_cancel_attack()

	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		if stun_timer <= 0.0:
			shield_hp = max_shield * 0.5
			shield_changed.emit(shield_hp, max_shield)
			sprite.position = Vector2(0.0, -29.0)
			sprite.modulate = Color.WHITE

	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0 and not is_invulnerable and stun_timer <= 0.0:
			sprite.modulate = Color.WHITE
			sprite.position = Vector2(0.0, -29.0)
		else:
			sprite.position = Vector2(randf_range(-2.0, 2.0), -29.0 + randf_range(-1.5, 1.5))

	if dash_cd_timer > 0.0:
		dash_cd_timer = maxf(0.0, dash_cd_timer - delta)
		dash_cooldown_changed.emit(dash_cd_timer, dash_cooldown)

	if drop_through_timer > 0.0:
		drop_through_timer -= delta
		if drop_through_timer <= 0.0:
			set_collision_mask_value(2, true)


func _clear_input_buffers() -> void:
	jump_buffer_timer = 0.0
	attack_basic_buffer = 0.0
	attack_heavy_buffer = 0.0
	dash_buffer_timer = 0.0
	drop_buffer_timer = 0.0


func _cancel_attack() -> void:
	current_attack = AttackKind.NONE
	attack_failsafe_timer = 0.0
	is_charging_heavy = false
	active_hit_phase = 0
	hit_targets.clear()
	sprite.speed_scale = 1.0


func _apply_gravity(delta: float, fast_fall: bool) -> void:
	if is_on_floor():
		return
	var g := fast_fall_gravity if fast_fall else gravity
	var max_v := max_fast_fall_speed if fast_fall else max_fall_speed
	velocity.y = minf(velocity.y + g * delta, max_v)


func _start_drop_through() -> void:
	set_collision_mask_value(2, false)
	drop_through_timer = 0.18
	position.y += 2.0
	velocity.y = maxf(velocity.y, 120.0)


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
	velocity = Vector2(facing_dir * dash_speed, 0.0)
	sprite.modulate = Color(0.55, 1.25, 1.4, 0.9)
	sprite.play("run")


func _process_dash(delta: float) -> void:
	dash_timer -= delta
	dash_ghost_timer -= delta
	velocity = Vector2(facing_dir * dash_speed, 0.0)

	if dash_ghost_timer <= 0.0:
		dash_ghost_timer = 0.035
		_spawn_dash_ghost()

	if dash_timer <= 0.0:
		is_dashing = false
		is_invulnerable = false
		sprite.modulate = Color.WHITE
		velocity.x *= 0.45


func _spawn_dash_ghost() -> void:
	if not sprite.sprite_frames:
		return
	var tex := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if not tex:
		return
	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.flip_h = sprite.flip_h
	ghost.global_position = sprite.global_position
	ghost.modulate = Color(0.2, 0.95, 1.0, 0.55)
	ghost.z_index = z_index - 1
	get_parent().add_child(ghost)
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.18)
	tween.tween_callback(ghost.queue_free)


func _handle_combat_input(delta: float, input_x: float) -> void:
	# Si está cargando golpe pesado en el suelo
	if is_charging_heavy:
		charge_time += delta
		# Comprobar is_action_pressed (no just_released) para que los toques rápidos nunca se queden pegados
		if (not Input.is_action_pressed("attack_heavy")) or (not is_on_floor()) or charge_time >= max_charge_time:
			last_charge_ratio = clampf(charge_time / max_charge_time, 0.0, 1.0)
			is_charging_heavy = false
			_start_attack(AttackKind.HEAVY, not is_on_floor())
		return

	# Ataque Pesado (K / X / Clic Der)
	if attack_heavy_buffer > 0.0 and current_attack == AttackKind.NONE:
		attack_heavy_buffer = 0.0
		if absf(input_x) > 0.05:
			_update_facing(int(sign(input_x)))
		if not is_on_floor():
			# En el aire: golpe pesado aéreo inmediato (sin quedarse congelado cargando)
			last_charge_ratio = 0.45
			_start_attack(AttackKind.HEAVY, true)
		else:
			# En el suelo: permite mantener para cargar
			is_charging_heavy = true
			charge_time = 0.0
			is_landing = false
			sprite.speed_scale = 1.0
			sprite.play("attack_heavy")
			sprite.pause()
			sprite.frame = 2
		return

	# Ataque Básico (J / Z / Clic Izq -> funciona tanto en suelo como en el aire)
	if attack_basic_buffer > 0.0 and current_attack == AttackKind.NONE:
		attack_basic_buffer = 0.0
		if absf(input_x) > 0.05:
			_update_facing(int(sign(input_x)))
		if Input.is_action_pressed("move_down"):
			_start_attack(AttackKind.KICK, not is_on_floor())
		else:
			_start_attack(AttackKind.JAB, not is_on_floor())


func _start_attack(kind: AttackKind, is_aerial: bool = false) -> void:
	current_attack = kind
	active_hit_phase = 0
	hit_targets.clear()
	is_landing = false
	is_double_jumping = false # Evita que front_flip sobrescriba el golpe aéreo
	sprite.position = Vector2(0.0, -29.0)
	sprite.modulate = Color.WHITE

	# Pequeña suspensión aérea (air-stall) en el primer ataque en el aire para conectar golpes con precisión
	if is_aerial and not air_stall_used:
		air_stall_used = true
		velocity.y = minf(velocity.y, -70.0)

	if kind == AttackKind.JAB:
		sprite.speed_scale = 1.2 if is_aerial else 1.0
		attack_failsafe_timer = 0.35
		sprite.play("attack_jab")
		velocity.x += facing_dir * (30.0 if is_aerial else 45.0)
	elif kind == AttackKind.KICK:
		sprite.speed_scale = 1.15 if is_aerial else 1.0
		attack_failsafe_timer = 0.52
		sprite.play("attack_kick")
		velocity.x += facing_dir * (85.0 if is_aerial else 105.0)
	elif kind == AttackKind.HEAVY:
		sprite.speed_scale = 1.15 if is_aerial else 1.0
		attack_failsafe_timer = 0.55
		sprite.play("attack_heavy")
		sprite.frame = 2 if is_aerial else 3
		velocity.x += facing_dir * (85.0 if is_aerial else (110.0 + 90.0 * last_charge_ratio))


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
			damage_pct = 7.5
			base_kb = 145.0
			kb_scaling = 95.0
			kb_dir = Vector2(facing_dir, -0.25)
	elif current_attack == AttackKind.KICK:
		if frame >= 2 and frame <= 4:
			hit_phase = 1
			damage_pct = 12.0
			base_kb = 225.0
			kb_scaling = 165.0
			kb_dir = Vector2(facing_dir, -0.45)
	elif current_attack == AttackKind.HEAVY:
		if frame >= 4 and frame <= 5:
			hit_phase = 1
			is_heavy = true
			damage_pct = lerpf(15.0, 28.0, last_charge_ratio)
			base_kb = lerpf(280.0, 420.0, last_charge_ratio)
			kb_scaling = lerpf(240.0, 390.0, last_charge_ratio)
			kb_dir = Vector2(facing_dir, -0.55)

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
			# El ataque cargado / pesado aéreo (is_heavy = true) obliga al portador a soltar la tarjeta
			var connected: bool = body.apply_hit(damage_pct, kb_dir, base_kb, kb_scaling, is_heavy)
			if connected:
				landed_hit.emit(body, is_heavy, last_charge_ratio if is_heavy else 0.0)


func _update_facing(dir: int) -> void:
	facing_dir = dir
	sprite.flip_h = (facing_dir < 0)
	attack_hitbox.position.x = 26.0 * facing_dir


func _update_animation(input_x: float) -> void:
	if is_dashing or is_charging_heavy or current_attack != AttackKind.NONE:
		return

	sprite.speed_scale = 1.0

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
			if not is_on_floor() and velocity.y >= 0.0:
				sprite.play("fall")
		"land":
			is_landing = false
		"attack_jab", "attack_kick", "attack_heavy":
			_cancel_attack()


func _sync_visuals() -> void:
	visuals.has_keycard = has_keycard
	visuals.is_blocking = is_blocking
	visuals.shield_ratio = clampf(shield_hp / max_shield, 0.0, 1.0)
	visuals.is_stunned = stun_timer > 0.0
	visuals.charge_ratio = clampf(charge_time / max_charge_time, 0.0, 1.0) if is_charging_heavy else 0.0
	visuals.refresh()


func can_pick_keycard() -> bool:
	return visible and not controls_locked and stun_timer <= 0.0 and hitstun_timer <= 0.0


func set_has_keycard(carried: bool) -> void:
	has_keycard = carried
	if has_node("FighterLight"):
		$FighterLight.energy = 1.55 if carried else 0.85
		$FighterLight.texture_scale = 1.75 if carried else 1.15
	_sync_visuals()


func apply_hit(damage_pct: float, direction: Vector2, base_force: float, kb_scaling: float, force_drop_keycard: bool = false) -> bool:
	if is_invulnerable or controls_locked:
		return false

	# Bloqueo activo: absorbe impacto y reduce el escudo (GDD)
	if is_blocking and shield_hp > 0.0:
		var shield_damage := damage_pct * (2.6 if force_drop_keycard else 1.8)
		shield_hp = maxf(0.0, shield_hp - shield_damage)
		shield_regen_wait = shield_regen_delay
		shield_changed.emit(shield_hp, max_shield)
		velocity.x = signf(direction.x) * 105.0
		if shield_hp <= 0.0:
			_trigger_shield_break(direction)
		_sync_visuals()
		return true

	instability = clampf(instability + damage_pct, 0.0, 300.0)
	instability_changed.emit(instability)

	var total_force := base_force + (instability / 100.0) * kb_scaling
	velocity = direction.normalized() * total_force
	hitstun_timer = clampf(0.15 + (instability / 300.0) * 0.30, 0.15, 0.45)
	flash_timer = 0.14
	sprite.modulate = Color(2.1, 2.1, 2.1, 1.0)
	_cancel_attack()

	if force_drop_keycard and has_keycard:
		var launch_x := (signf(direction.x) if absf(direction.x) > 0.1 else float(-facing_dir)) * 185.0
		keycard_drop_requested.emit(self, Vector2(launch_x, -265.0))

	_sync_visuals()
	return true


func _trigger_shield_break(direction: Vector2) -> void:
	is_blocking = false
	_cancel_attack()
	stun_timer = shield_break_stun # Exactamente 1.2 segundos según el GDD
	velocity = Vector2(signf(direction.x) * 140.0, -160.0)
	shield_broken.emit(self)
	if has_keycard:
		keycard_drop_requested.emit(self, Vector2(-facing_dir * 160.0, -270.0))


func respawn_at(pos: Vector2, with_invuln: bool = true) -> void:
	global_position = pos
	velocity = Vector2.ZERO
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
	set_collision_mask_value(2, true)
	sprite.position = Vector2(0.0, -29.0)
	sprite.modulate = Color.WHITE
	status_label.visible = false
	sprite.play("idle" if is_on_floor() else "fall")
	_sync_visuals()

	if with_invuln:
		is_invulnerable = true
		var tween := create_tween()
		for i in range(6):
			tween.tween_property(sprite, "modulate:a", 0.35, 0.08)
			tween.tween_property(sprite, "modulate:a", 1.0, 0.08)
		tween.tween_callback(func() -> void:
			is_invulnerable = false
			sprite.modulate = Color.WHITE
		)

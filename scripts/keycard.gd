extends CharacterBody2D
class_name MasterKeycard

## Tarjeta Maestra de Acceso (Protocolo Fuga: Arena 2.5D - GDD Sección 3)
## - Desciende en el punto central durante el Despliegue Inicial (0:00 - 0:03).
## - Al tocarla, el robot pasa a ser el Portador (aura + penalización -10% velocidad).
## - Se suelta con física propia y rebote al recibir ataque cargado, KO o PEM; interceptable en el aire.

signal carrier_changed(new_carrier: Node)

enum CardState { DESCENDING, LOOSE, CARRIED }

@export var gravity: float = 760.0
@export var max_fall_speed: float = 480.0
@export var bounce_restitution: float = 0.58
@export var ground_friction: float = 340.0
@export var air_drag: float = 60.0

@onready var visual_root: Node2D = $VisualRoot
@onready var pickup_area: Area2D = $PickupArea

var state: CardState = CardState.DESCENDING
var carrier: Node = null
var pickup_lock_fighter: Node = null
var pickup_lock_timer: float = 0.0

var _descend_start: Vector2 = Vector2.ZERO
var _descend_target: Vector2 = Vector2.ZERO
var _descend_elapsed: float = 0.0
var _descend_duration: float = 3.0
var _time: float = 0.0


func _ready() -> void:
	pickup_area.body_entered.connect(_on_pickup_body_entered)


func start_descent(from_pos: Vector2, to_pos: Vector2, duration: float = 3.0) -> void:
	_clear_carrier(false)
	state = CardState.DESCENDING
	global_position = from_pos
	velocity = Vector2.ZERO
	_descend_start = from_pos
	_descend_target = to_pos
	_descend_elapsed = 0.0
	_descend_duration = maxf(duration, 0.1)
	pickup_lock_fighter = null
	pickup_lock_timer = 0.0
	$CollisionShape2D.set_deferred("disabled", true)
	queue_redraw()


func _physics_process(delta: float) -> void:
	_time += delta

	if pickup_lock_timer > 0.0:
		pickup_lock_timer -= delta
		if pickup_lock_timer <= 0.0:
			pickup_lock_fighter = null

	match state:
		CardState.DESCENDING:
			_descend_elapsed += delta
			var t := clampf(_descend_elapsed / _descend_duration, 0.0, 1.0)
			# Descenso suave con desaceleración al llegar al centro
			var eased := 1.0 - pow(1.0 - t, 3.0)
			global_position = _descend_start.lerp(_descend_target, eased)
			visual_root.position.y = sin(_time * 8.0) * 2.5
			if t >= 1.0:
				state = CardState.LOOSE
				velocity = Vector2.ZERO
				$CollisionShape2D.set_deferred("disabled", false)
				_try_pickup_overlapping()

		CardState.LOOSE:
			velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
			var motion := velocity * delta
			var col := move_and_collide(motion)
			if col:
				var normal := col.get_normal()
				# Rebote físico realista en suelo, plataformas y muros
				if normal.y < -0.5:
					if absf(velocity.y) > 75.0:
						velocity.y = -velocity.y * bounce_restitution
					else:
						velocity.y = 0.0
					velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
				else:
					velocity = velocity.bounce(normal) * 0.72
			else:
				velocity.x = move_toward(velocity.x, 0.0, air_drag * delta)

			visual_root.position.y = sin(_time * 6.5) * 3.0
			_try_pickup_overlapping()

		CardState.CARRIED:
			if not is_instance_valid(carrier) or not carrier.visible:
				drop_at(global_position, Vector2(0, -180), null)
				return
			var target_pos: Vector2 = carrier.global_position + Vector2(0.0, -68.0 + sin(_time * 7.0) * 3.0)
			global_position = global_position.lerp(target_pos, clampf(18.0 * delta, 0.0, 1.0))
			visual_root.position = Vector2.ZERO

	queue_redraw()


func _draw() -> void:
	# Haz de luz vertical cuando desciende o está suelta para localizarla al instante
	if state == CardState.DESCENDING:
		draw_rect(Rect2(-12, -260, 24, 265), Color(1.0, 0.85, 0.25, 0.14))
		draw_rect(Rect2(-3, -260, 6, 265), Color(1.0, 0.95, 0.55, 0.28))
	elif state == CardState.LOOSE:
		var pulse := 0.5 + 0.5 * sin(_time * 7.0)
		draw_circle(Vector2.ZERO, 16.0 + pulse * 4.0, Color(1.0, 0.82, 0.2, 0.16 + pulse * 0.08))
		draw_arc(Vector2.ZERO, 16.0 + pulse * 4.0, 0.0, TAU, 24, Color(1.0, 0.88, 0.35, 0.75), 1.8)
	elif state == CardState.CARRIED and is_instance_valid(carrier):
		var col := _get_team_color(carrier)
		draw_circle(Vector2.ZERO, 14.0, Color(col.r, col.g, col.b, 0.22))
		draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.85), 1.6)


func _on_pickup_body_entered(body: Node) -> void:
	if state != CardState.LOOSE:
		return
	_try_assign_carrier(body)


func _try_pickup_overlapping() -> void:
	if state != CardState.LOOSE:
		return
	for body in pickup_area.get_overlapping_bodies():
		if _try_assign_carrier(body):
			return


func _try_assign_carrier(body: Node) -> bool:
	if not is_instance_valid(body) or not body.visible:
		return false
	if body == pickup_lock_fighter and pickup_lock_timer > 0.0:
		return false
	if not body.has_method("can_pick_keycard") or not body.can_pick_keycard():
		return false

	carrier = body
	state = CardState.CARRIED
	velocity = Vector2.ZERO
	$CollisionShape2D.set_deferred("disabled", true)
	if carrier.has_method("set_has_keycard"):
		carrier.set_has_keycard(true)
	carrier_changed.emit(carrier)
	return true


func drop_at(pos: Vector2, launch_velocity: Vector2, previous_carrier: Node) -> void:
	_clear_carrier(false)
	state = CardState.LOOSE
	global_position = pos
	velocity = launch_velocity
	pickup_lock_fighter = previous_carrier
	pickup_lock_timer = 0.55 # Evita que el golpeado la vuelva a agarrar en el mismo frame
	$CollisionShape2D.set_deferred("disabled", false)
	carrier_changed.emit(null)


func _clear_carrier(emit_signal: bool = true) -> void:
	if is_instance_valid(carrier) and carrier.has_method("set_has_keycard"):
		carrier.set_has_keycard(false)
	carrier = null
	if emit_signal:
		carrier_changed.emit(null)


func get_carrier_team() -> String:
	if is_instance_valid(carrier) and "team" in carrier:
		return String(carrier.team)
	return ""


func _get_team_color(fighter: Node) -> Color:
	if "team" in fighter and String(fighter.team) == "security":
		return Color(1.0, 0.25, 0.55, 1.0)
	return Color(0.18, 0.94, 1.0, 1.0)

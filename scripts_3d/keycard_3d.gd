extends CharacterBody3D
class_name MasterKeycard3D

## Tarjeta Maestra 3D (Protocolo Fuga: Arena 2.5D Real)
## - Desciende en un haz de luz dorado durante el despliegue (0:00 - 0:03).
## - Rebota físicamente sobre los pisos 3D de Blender y puede interceptarse en el aire.
## - Emite luz dorada real (OmniLight3D) que ilumina el acero y la niebla volumétrica.

signal carrier_changed(new_carrier: Node)

enum CardState { DESCENDING, LOOSE, CARRIED }

@export var gravity: float = 18.5
@export var max_fall_speed: float = 12.0
@export var bounce_restitution: float = 0.58
@export var ground_friction: float = 8.5
@export var air_drag: float = 1.6

@onready var visual_root: Node3D = $VisualRoot
@onready var descent_beam: MeshInstance3D = $DescentBeam
@onready var card_light: OmniLight3D = $CardLight
@onready var pickup_area: Area3D = $PickupArea

var state: CardState = CardState.DESCENDING
var carrier: Node = null
var pickup_lock_fighter: Node = null
var pickup_lock_timer: float = 0.0

const SURFACE_HOVER_OFFSET: float = 0.20

var _descend_start: Vector3 = Vector3.ZERO
var _descend_target: Vector3 = Vector3.ZERO
var _descend_elapsed: float = 0.0
var _descend_duration: float = 3.0
var _time: float = 0.0
var _riding_platform: AnimatableBody3D = null
var _riding_local_pos: Vector3 = Vector3.ZERO
var _target_body: CollisionObject3D = null
var _target_local_pos: Vector3 = Vector3.ZERO
var _has_explicit_target: bool = false
var _needs_raycast_refresh: bool = false
var _preferred_center_x: float = 0.0
var _preferred_surface_y: float = 0.0
var _fallback_top_y: float = 8.0
var _min_safe_y: float = -2.4


func _ready() -> void:
	pickup_area.body_entered.connect(_on_pickup_body_entered)


func hold_at_top(top_pos: Vector3) -> void:
	_clear_carrier(false)
	_riding_platform = null
	_target_body = null
	_has_explicit_target = false
	_needs_raycast_refresh = false
	state = CardState.DESCENDING
	global_position = Vector3(top_pos.x, top_pos.y, 0.0)
	velocity = Vector3.ZERO
	_descend_start = global_position
	_descend_target = global_position
	_descend_elapsed = 0.0
	_descend_duration = 999.0
	pickup_lock_fighter = null
	pickup_lock_timer = 0.0
	descent_beam.visible = false
	descent_beam.scale = Vector3.ONE
	visual_root.visible = false
	$CollisionShape3D.set_deferred("disabled", true)


func start_descent(from_pos: Vector3, to_pos: Vector3, duration: float = 3.0) -> void:
	start_smart_descent(from_pos, to_pos, duration, null, Vector3.ZERO, -2.4)


func start_smart_descent(
	from_pos: Vector3,
	preferred_pos: Vector3,
	duration: float = 3.0,
	explicit_platform: CollisionObject3D = null,
	explicit_local_surface: Vector3 = Vector3.ZERO,
	min_safe_y: float = -2.4
) -> void:
	_clear_carrier(false)
	_riding_platform = null
	state = CardState.DESCENDING
	velocity = Vector3.ZERO
	_descend_elapsed = 0.0
	_descend_duration = maxf(duration, 0.1)
	pickup_lock_fighter = null
	pickup_lock_timer = 0.0
	_preferred_center_x = preferred_pos.x
	_preferred_surface_y = preferred_pos.y - 0.60
	_fallback_top_y = maxf(from_pos.y, preferred_pos.y + 4.5)
	_min_safe_y = min_safe_y

	if is_instance_valid(explicit_platform):
		_target_body = explicit_platform
		_target_local_pos = explicit_local_surface + Vector3(0.0, SURFACE_HOVER_OFFSET, 0.0)
		_has_explicit_target = true
		_needs_raycast_refresh = false
		_descend_target = _compute_current_descent_target()
	else:
		_target_body = null
		_has_explicit_target = false
		_needs_raycast_refresh = true
		_descend_target = Vector3(preferred_pos.x, maxf(_preferred_surface_y, 0.0) + SURFACE_HOVER_OFFSET, 0.0)
		_acquire_safe_surface_target(_preferred_center_x, _preferred_surface_y)

	global_position = Vector3(_descend_target.x, from_pos.y, 0.0)
	_descend_start = global_position
	visual_root.visible = true
	descent_beam.visible = true
	descent_beam.scale = Vector3.ONE
	card_light.light_color = Color(1.0, 0.82, 0.22, 1.0)
	$CollisionShape3D.set_deferred("disabled", true)


func attach_to_platform_surface(plat: AnimatableBody3D, world_surface_pos: Vector3) -> void:
	if not is_instance_valid(plat) or state == CardState.CARRIED:
		return
	state = CardState.LOOSE
	descent_beam.visible = false
	descent_beam.scale = Vector3.ONE
	visual_root.visible = true
	global_position = Vector3(world_surface_pos.x, world_surface_pos.y + SURFACE_HOVER_OFFSET, 0.0)
	velocity = Vector3.ZERO
	_riding_platform = plat
	_riding_local_pos = plat.to_local(global_position)
	$CollisionShape3D.set_deferred("disabled", false)


func _compute_current_descent_target() -> Vector3:
	if is_instance_valid(_target_body):
		var wp: Vector3 = _target_body.to_global(_target_local_pos)
		return Vector3(wp.x, wp.y, 0.0)
	return _descend_target


func _has_safe_ledge_margin(space: PhysicsDirectSpaceState3D, cx: float, hit_y: float, expected: CollisionObject3D, half_span: float) -> bool:
	for sx in [cx - half_span, cx + half_span]:
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(sx, hit_y + 0.38, 0.0),
			Vector3(sx, hit_y - 0.38, 0.0),
			3
		)
		var r: Dictionary = space.intersect_ray(q)
		if r.is_empty() or r.get("collider") != expected:
			return false
	return true


func _is_headroom_clear(space: PhysicsDirectSpaceState3D, surface_pt: Vector3) -> bool:
	# Evita elegir una superficie que esté incrustada dentro de un bloque sólido encima
	var q_up := PhysicsRayQueryParameters3D.create(
		surface_pt + Vector3(0.0, 0.04, 0.0),
		surface_pt + Vector3(0.0, 0.46, 0.0),
		1
	)
	if not space.intersect_ray(q_up).is_empty():
		return false
	var q_dn := PhysicsRayQueryParameters3D.create(
		surface_pt + Vector3(0.0, 0.46, 0.0),
		surface_pt + Vector3(0.0, 0.05, 0.0),
		1
	)
	return space.intersect_ray(q_dn).is_empty()


func _acquire_safe_surface_target(center_x: float, preferred_y: float) -> void:
	var w3d := get_world_3d()
	if not w3d or not w3d.direct_space_state:
		return
	var space := w3d.direct_space_state
	var candidate_offsets: Array[float] = [0.0, -0.85, 0.85, -1.7, 1.7, -2.6, 2.6, -3.6, 3.6, -4.6, 4.6, -5.6, 5.6]
	var scan_top_y: float = maxf(_fallback_top_y, 9.0)

	for margin in [0.30, 0.10]:
		var best_body: CollisionObject3D = null
		var best_hit := Vector3.ZERO
		var best_score: float = 999999.0

		for dx in candidate_offsets:
			var cx: float = center_x + dx
			var cur_y: float = scan_top_y
			var excluded: Array[RID] = [get_rid()]

			for _step in range(6):
				if cur_y <= _min_safe_y + 0.15:
					break
				var q := PhysicsRayQueryParameters3D.create(
					Vector3(cx, cur_y, 0.0),
					Vector3(cx, _min_safe_y, 0.0),
					3,
					excluded
				)
				var hit: Dictionary = space.intersect_ray(q)
				if hit.is_empty():
					break
				var col_obj := hit.get("collider") as CollisionObject3D
				var hit_pos: Vector3 = hit["position"]
				var hit_nrm: Vector3 = hit["normal"]
				if not is_instance_valid(col_obj):
					break
				excluded.append(col_obj.get_rid())

				var is_solid_or_opaque: bool = ((col_obj.collision_layer & 1) != 0) or col_obj.has_meta("tetris_color")
				if hit_nrm.y > 0.65 and hit_pos.y > _min_safe_y + 0.25:
					var cand_pt := Vector3(cx, hit_pos.y, 0.0)
					if _is_headroom_clear(space, cand_pt) and _has_safe_ledge_margin(space, cx, hit_pos.y, col_obj, margin):
						var score: float = absf(dx) * 1.35 + absf(hit_pos.y - preferred_y) * 0.55
						if score < best_score:
							best_score = score
							best_body = col_obj
							best_hit = cand_pt

				# Nunca atravesar pisos sólidos ni cubos opacos de Tetris para buscar debajo
				if is_solid_or_opaque:
					break
				cur_y = hit_pos.y - 0.12

		if is_instance_valid(best_body):
			_target_body = best_body
			_target_local_pos = best_body.to_local(best_hit + Vector3(0.0, SURFACE_HOVER_OFFSET, 0.0))
			_descend_target = _compute_current_descent_target()
			_needs_raycast_refresh = false
			return


func _physics_process(delta: float) -> void:
	_time += delta
	global_position.z = 0.0
	velocity.z = 0.0

	if pickup_lock_timer > 0.0:
		pickup_lock_timer -= delta
		if pickup_lock_timer <= 0.0:
			pickup_lock_fighter = null

	# Giro constante 3D de la Tarjeta Maestra
	visual_root.rotate_y(delta * 2.8)

	match state:
		CardState.DESCENDING:
			if _descend_duration >= 500.0:
				global_position = _descend_start
				return

			if _needs_raycast_refresh:
				_acquire_safe_surface_target(_preferred_center_x, _preferred_surface_y)
				if is_instance_valid(_target_body):
					_descend_start.x = _descend_target.x

			# Si la plataforma objetivo desapareció o colapsó al vacío durante el descenso, reubicar al instante
			if not _has_explicit_target:
				var cur_tgt: Vector3 = _compute_current_descent_target()
				if not is_instance_valid(_target_body) or cur_tgt.y < _min_safe_y + 0.25:
					_acquire_safe_surface_target(_preferred_center_x, _preferred_surface_y)

			_descend_target = _compute_current_descent_target()
			_descend_start.x = lerpf(_descend_start.x, _descend_target.x, clampf(delta * 8.0, 0.0, 1.0))

			_descend_elapsed += delta
			var t := clampf(_descend_elapsed / _descend_duration, 0.0, 1.0)
			var eased := 1.0 - pow(1.0 - t, 3.0)
			global_position = Vector3(
				lerpf(_descend_start.x, _descend_target.x, eased),
				lerpf(_descend_start.y, _descend_target.y, eased),
				0.0
			)
			visual_root.position.y = sin(_time * 8.0) * 0.06 * (1.0 - t * 0.5)
			var beam_w: float = clampf((1.0 - t) / 0.25, 0.06, 1.0) if t > 0.75 else 1.0
			descent_beam.scale = Vector3(beam_w, 1.0, beam_w)

			if t >= 1.0:
				global_position = _descend_target
				state = CardState.LOOSE
				velocity = Vector3.ZERO
				descent_beam.visible = false
				descent_beam.scale = Vector3.ONE
				$CollisionShape3D.set_deferred("disabled", false)
				if is_instance_valid(_target_body) and _target_body is AnimatableBody3D:
					_riding_platform = _target_body as AnimatableBody3D
					_riding_local_pos = _riding_platform.to_local(global_position)
				_try_pickup_overlapping()

		CardState.LOOSE:
			descent_beam.visible = false
			if is_instance_valid(_riding_platform):
				# Fijada a la plataforma móvil (tren, barco balanceándose, elevador o bloque móvil): nunca resbala
				var attached_pos: Vector3 = _riding_platform.to_global(_riding_local_pos)
				global_position = Vector3(attached_pos.x, attached_pos.y, 0.0)
				velocity = Vector3.ZERO
				if absf(_riding_platform.rotation.z) > 0.65:
					_riding_platform = null
				visual_root.position.y = sin(_time * 6.5) * 0.08
				_try_pickup_overlapping()
				return

			velocity.y = maxf(velocity.y - gravity * delta, -max_fall_speed)
			var col := move_and_collide(velocity * delta)
			if col:
				var normal := col.get_normal()
				var collider := col.get_collider()
				if normal.y > 0.45:
					if collider is AnimatableBody3D:
						if absf(velocity.y) > 4.4:
							velocity.y = -velocity.y * 0.35
							velocity.x *= 0.25
						else:
							velocity = Vector3.ZERO
							_riding_platform = collider as AnimatableBody3D
							_riding_local_pos = _riding_platform.to_local(global_position)
					else:
						if absf(velocity.y) > 2.2:
							velocity.y = -velocity.y * bounce_restitution
						else:
							velocity.y = 0.0
						velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
				else:
					velocity = velocity.bounce(normal) * 0.72
					velocity.z = 0.0
			else:
				velocity.x = move_toward(velocity.x, 0.0, air_drag * delta)

			visual_root.position.y = sin(_time * 6.5) * 0.08
			_try_pickup_overlapping()

		CardState.CARRIED:
			descent_beam.visible = false
			if not is_instance_valid(carrier) or not carrier.visible:
				drop_at(global_position, Vector3(0.0, 4.5, 0.0), null)
				return
			var target_pos: Vector3 = carrier.global_position + Vector3(0.0, 1.72 + sin(_time * 7.0) * 0.08, 0.0)
			global_position = global_position.lerp(target_pos, clampf(18.0 * delta, 0.0, 1.0))
			visual_root.position = Vector3.ZERO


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
	_riding_platform = null
	_target_body = null
	state = CardState.CARRIED
	velocity = Vector3.ZERO
	visual_root.visible = true
	descent_beam.visible = false
	$CollisionShape3D.set_deferred("disabled", true)
	if carrier.has_method("set_has_keycard"):
		carrier.set_has_keycard(true)
	card_light.light_color = Color(1.0, 0.86, 0.22, 1.0)
	carrier_changed.emit(carrier)
	return true


func drop_at(pos: Vector3, launch_velocity: Vector3, previous_carrier: Node) -> void:
	_clear_carrier(false)
	_riding_platform = null
	_target_body = null
	state = CardState.LOOSE
	visual_root.visible = true
	descent_beam.visible = false
	global_position = Vector3(pos.x, pos.y, 0.0)
	velocity = Vector3(launch_velocity.x, launch_velocity.y, 0.0)
	pickup_lock_fighter = previous_carrier
	pickup_lock_timer = 0.55
	card_light.light_color = Color(1.0, 0.85, 0.25, 1.0)
	$CollisionShape3D.set_deferred("disabled", false)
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
		return Color(1.0, 0.24, 0.55, 1.0)
	return Color(0.18, 0.94, 1.0, 1.0)

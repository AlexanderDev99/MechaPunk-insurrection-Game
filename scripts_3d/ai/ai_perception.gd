extends RefCounted
class_name AIPerception

## AIPerception — Módulo Sensorial de Percepción Reactiva (Visión + Oído + Conciencia Espacial).
## Alimenta la fase SENSAR del ciclo autónomo Sensar -> Pensar -> Actuar en FighterAIController.

# Parámetros de rango perceptivo configurables (calibrados para arenas ampliadas)
var vision_range: float = 22.0
var hearing_range: float = 14.0
var attack_range: float = 2.45
var edge_danger_x: float = 8.6
var pit_danger_y: float = -0.25

# Lecturas sensoriales del frame actual
var in_edge_danger: bool = false
var enemy_in_vision: bool = false
var visible_enemy: Node3D = null
var enemy_distance: float = 999.0
var enemy_is_charging: bool = false
var enemy_is_attacking: bool = false
var enemy_has_keycard: bool = false

var keycard_loose: bool = false
var keycard_visible: bool = false
var keycard_pos: Vector3 = Vector3.ZERO
var ally_has_keycard: bool = false

var crate_available: bool = false
var nearest_crate: Node3D = null
var crate_pos: Vector3 = Vector3.ZERO
var crate_distance: float = 999.0
var crate_weapon_id: String = ""

# Memoria auditiva reactiva (estímulos sonoros recibidos vía EventManager)
var has_heard_stimulus: bool = false
var last_heard_pos: Vector3 = Vector3.ZERO
var last_heard_type: String = ""
var hearing_memory_timer: float = 0.0


func register_sound_stimulus(listener_pos: Vector3, source_pos: Vector3, loudness_radius: float, stimulus_type: String) -> void:
	var effective_range := maxf(hearing_range, loudness_radius)
	if listener_pos.distance_to(source_pos) <= effective_range:
		has_heard_stimulus = true
		last_heard_pos = Vector3(source_pos.x, source_pos.y, 0.0)
		last_heard_type = stimulus_type
		hearing_memory_timer = 2.6


func decay_memory(delta: float) -> void:
	if hearing_memory_timer > 0.0:
		hearing_memory_timer -= delta
		if hearing_memory_timer <= 0.0:
			has_heard_stimulus = false
			last_heard_type = ""


func update_sensors(owner_fighter: Node3D, all_fighters: Array, keycard_ref: Node, is_on_floor: bool, team_id: String, all_crates: Array = []) -> void:
	var my_pos: Vector3 = owner_fighter.global_position
	in_edge_danger = (not is_on_floor) and (absf(my_pos.x) > edge_danger_x or my_pos.y < pit_danger_y)

	# 1. Sensor de visión sobre luchadores enemigos (priorizando al portador rival dentro de vision_range)
	enemy_in_vision = false
	visible_enemy = null
	enemy_distance = 999.0
	enemy_is_charging = false
	enemy_is_attacking = false

	var best_carrier: Node3D = null
	var best_carrier_dist: float = 999.0
	var best_other: Node3D = null
	var best_other_dist: float = 999.0

	for f in all_fighters:
		if not is_instance_valid(f) or f == owner_fighter:
			continue
		if not (f is Node3D):
			continue
		var fn := f as Node3D
		if not fn.visible:
			continue
		if bool(fn.get("is_ko_waiting")):
			continue
		if String(fn.get("team")) == team_id:
			continue
		var dist := my_pos.distance_to(fn.global_position)
		if dist <= vision_range:
			var is_enemy_carrier: bool = bool(fn.get("has_keycard"))
			if is_enemy_carrier and dist < best_carrier_dist:
				best_carrier = fn
				best_carrier_dist = dist
			elif dist < best_other_dist:
				best_other = fn
				best_other_dist = dist

	if best_carrier != null:
		visible_enemy = best_carrier
		enemy_distance = best_carrier_dist
		enemy_in_vision = true
	elif best_other != null:
		visible_enemy = best_other
		enemy_distance = best_other_dist
		enemy_in_vision = true

	enemy_has_keycard = false
	if visible_enemy != null:
		enemy_is_charging = bool(visible_enemy.get("is_charging_heavy"))
		enemy_is_attacking = bool(visible_enemy.get("is_charging_heavy")) or int(visible_enemy.get("current_attack")) != 0
		enemy_has_keycard = bool(visible_enemy.get("has_keycard"))

	# 2. Sensor de Tarjeta Maestra (prioridad absoluta y visibilidad global cuando está suelta)
	keycard_loose = false
	keycard_visible = false
	ally_has_keycard = false
	if is_instance_valid(keycard_ref):
		if int(keycard_ref.get("state")) == 1: # MasterKeycard3D.CardState.LOOSE
			keycard_loose = true
			keycard_pos = (keycard_ref as Node3D).global_position
			keycard_visible = true
		else:
			var carrier_v: Variant = keycard_ref.get("carrier")
			if carrier_v is Node and is_instance_valid(carrier_v):
				var carrier := carrier_v as Node
				if carrier != owner_fighter and String(carrier.get("team")) == team_id:
					ally_has_keycard = true

	# 3. Sensor de Cajas de Suministros (Fase 3)
	crate_available = false
	nearest_crate = null
	crate_distance = 999.0
	crate_weapon_id = ""
	if owner_fighter.has_method("can_pick_weapon") and owner_fighter.can_pick_weapon():
		var max_crate_range: float = maxf(vision_range * 1.15, 22.0)
		var best_score: float = 9999.0
		for c in all_crates:
			if not is_instance_valid(c) or c.is_queued_for_deletion() or not (c is Node3D):
				continue
			if int(c.get("state")) != 1: # SupplyCrate3D.CrateState.LANDED
				continue
			var cn := c as Node3D
			var cpos := cn.global_position
			if absf(cpos.x) > edge_danger_x - 0.35 or cpos.y < pit_danger_y:
				continue
			var dist := my_pos.distance_to(cpos)
			if dist > max_crate_range:
				continue
			var wid: String = String(c.get("weapon_id"))
			var score: float = dist - (1.0 if wid in ["plasma_rifle", "hydraulic_hammer"] else 0.0)
			if score < best_score:
				best_score = score
				crate_available = true
				nearest_crate = cn
				crate_pos = cpos
				crate_distance = dist
				crate_weapon_id = wid

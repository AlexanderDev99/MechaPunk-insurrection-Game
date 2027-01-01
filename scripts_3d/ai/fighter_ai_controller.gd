extends Node
class_name FighterAIController

## FighterAIController — Máquina de Estados Finitos (FSM) + Ciclo Autónomo Sensar-Pensar-Actuar.
## Balanceado para combates frenéticos, dinámicos y justos:
## - Ciclo explícito: sense(delta) -> think(delta) -> act(delta)
## - Percepción reactiva mediante AIPerception (visión + oído por EventManager)
## - 7 estados tácticos con ventanas claras de contra-juego para quitar la Tarjeta Maestra.

enum AIState {
	PATROL,
	RECOVER,
	SEEK_KEYCARD,
	SEEK_WEAPON,
	EVADE_CARRIER,
	CHASE_ENEMY,
	ATTACK,
	DEFEND,
	FLEE,
	DODGE,
}

const STATE_NAMES: Dictionary = {
	AIState.PATROL: "PATROL",
	AIState.RECOVER: "RECOVER",
	AIState.SEEK_KEYCARD: "SEEK_KEYCARD",
	AIState.SEEK_WEAPON: "SEEK_WEAPON",
	AIState.EVADE_CARRIER: "EVADE_CARRIER",
	AIState.CHASE_ENEMY: "CHASE_ENEMY",
	AIState.ATTACK: "ATTACK",
	AIState.DEFEND: "DEFEND",
	AIState.FLEE: "FLEE",
	AIState.DODGE: "DODGE",
}

const PATROL_WAYPOINTS: Array[Vector3] = [
	Vector3(-4.2, 0.5, 0.0),
	Vector3(0.0, 2.0, 0.0),
	Vector3(4.2, 0.5, 0.0),
]

const WHIFF_PUNISH_WINDOW: float = 0.50
const PUNISH_RANGE: float = 3.2
const PUNISH_DASH_MIN_DISTANCE: float = 1.35
const PUNISH_CD_GRACE: float = 0.45
const PARRY_LEAD: float = 0.12
const THREAT_RANGE: float = 3.0
const CHARGE_RUSH_RANGE: float = 5.5

var fighter: CharacterBody3D = null
var perception: AIPerception = AIPerception.new()
var current_state: AIState = AIState.PATROL
var state_elapsed: float = 0.0

var _patrol_index: int = 0
var _patrol_pause_timer: float = 0.0
var _defend_cd: float = 0.0
var _ai_dash_decision_cd: float = 0.0
var _vision_range: float = 22.0
var _hearing_range: float = 14.0
var _attack_cd_min: float = 0.45
var _attack_cd_max: float = 0.76
var _defend_chance: float = 0.035
var _defend_cd_time: float = 3.2
var _heavy_chance: float = 0.62
var _charge_min: float = 0.30
var _charge_max: float = 0.48
var _dash_cd_time: float = 1.8
var _behavior: String = "balanced"
var _combo_chance: float = 0.72
var _dash_dodge_chance: float = 0.0
var _flee_hp: float = 0.0
var _flee_range: float = 0.0
var _chase_with_card: bool = false
var _ai_combo_remaining: int = 0
var _ai_want_air_followup: bool = false
var _reaction_time: float = 0.28
var _parry_chance: float = 0.15
var _punish_chance: float = 0.40
var _block_time: float = 0.28
var _enemy_pressure_age: float = 0.0
var _enemy_attack_ended_age: float = 999.0
var _enemy_was_attacking: bool = false
var _enemy_was_charging: bool = false
var _punish_armed: bool = false
var _parry_armed: bool = false


func setup(owner_fighter: CharacterBody3D) -> void:
	name = "FighterAIController"
	fighter = owner_fighter
	var p: Dictionary = GameConfig.get_ai_difficulty_params()
	_vision_range = float(p["vision_range"])
	_hearing_range = float(p["hearing_range"])
	_attack_cd_min = float(p["attack_cd_min"])
	_attack_cd_max = float(p["attack_cd_max"])
	_defend_chance = float(p["defend_chance"])
	_defend_cd_time = float(p["defend_cd"])
	_heavy_chance = float(p["heavy_chance"])
	_charge_min = float(p["charge_min"])
	_charge_max = float(p["charge_max"])
	_dash_cd_time = float(p["dash_cd"])
	perception.vision_range = _vision_range
	perception.hearing_range = _hearing_range
	perception.attack_range = float(p["attack_range"])
	fighter.set("ai_power_mult", float(p["power_mult"]))
	fighter.set("ai_kb_resist_mult", float(p["kb_resist_mult"]))
	fighter.set("ai_speed_mult", float(p["speed_mult"]))
	_behavior = String(p.get("behavior", "balanced"))
	_combo_chance = float(p.get("combo_chance", 0.72))
	_dash_dodge_chance = float(p.get("dash_dodge_chance", 0.0))
	_flee_hp = float(p.get("flee_hp", 0.0))
	_flee_range = float(p.get("flee_range", 0.0))
	_chase_with_card = bool(p.get("chase_with_card", false))
	_reaction_time = float(p.get("reaction_time", 0.28))
	_parry_chance = float(p.get("parry_chance", 0.15))
	_punish_chance = float(p.get("punish_chance", 0.40))
	_block_time = float(p.get("block_time", 0.28))
	_patrol_index = 0 if (owner_fighter.global_position.x < 0.0) else 2
	if is_instance_valid(EventManager) and not EventManager.sound_stimulus_emitted.is_connected(_on_sound_stimulus):
		EventManager.sound_stimulus_emitted.connect(_on_sound_stimulus)


func _exit_tree() -> void:
	if is_instance_valid(EventManager) and EventManager.sound_stimulus_emitted.is_connected(_on_sound_stimulus):
		EventManager.sound_stimulus_emitted.disconnect(_on_sound_stimulus)


func get_state_name() -> String:
	return String(STATE_NAMES.get(current_state, "PATROL"))


static func can_react(pressure_age: float, reaction_time: float) -> bool:
	return pressure_age >= reaction_time


static func is_whiff_punishable(ended_age: float, enemy_distance: float, window: float = WHIFF_PUNISH_WINDOW, max_range: float = PUNISH_RANGE) -> bool:
	return ended_age <= window and enemy_distance <= max_range


static func punish_attack_for_distance(enemy_distance: float) -> int:
	return 9 if enemy_distance > PUNISH_DASH_MIN_DISTANCE else 1


static func is_parry_lead(enemy_is_charging: bool, charge_time: float, expected_release: float, lead: float = PARRY_LEAD) -> bool:
	if not enemy_is_charging:
		return false
	if expected_release <= 0.0:
		return false
	return charge_time >= expected_release - lead


# Esquiva solo si el ataque enemigo es una amenaza real dentro de THREAT_RANGE (no huye de cargas lejanas)
static func should_dodge(enemy_in_vision: bool, enemy_is_attacking: bool, enemy_distance: float, parry_waiting: bool, can_react_now: bool, dash_cd_ready: bool, roll: float, chance: float) -> bool:
	if not enemy_in_vision or not enemy_is_attacking:
		return false
	if enemy_distance > THREAT_RANGE:
		return false
	if parry_waiting:
		return false
	if not can_react_now or not dash_cd_ready:
		return false
	return roll < chance


# Rival cargando un ataque a distancia media = oportunidad de cerrar y castigar antes de que libere
static func should_rush_charge(enemy_in_vision: bool, enemy_is_charging: bool, enemy_distance: float, rush_range: float = CHARGE_RUSH_RANGE) -> bool:
	return enemy_in_vision and enemy_is_charging and enemy_distance <= rush_range


func _update_reactivity(delta: float) -> void:
	if not perception.enemy_in_vision:
		_enemy_pressure_age = 0.0
		_enemy_attack_ended_age = 999.0
		_enemy_was_attacking = false
		_enemy_was_charging = false
		_punish_armed = false
		_parry_armed = false
		return
	if perception.enemy_is_charging and not _enemy_was_charging:
		_parry_armed = randf() < _parry_chance
	_enemy_was_charging = perception.enemy_is_charging
	if perception.enemy_is_attacking:
		_enemy_pressure_age += delta
		_enemy_was_attacking = true
		_enemy_attack_ended_age = 0.0
		_punish_armed = false
	else:
		_enemy_pressure_age = 0.0
		if _enemy_was_attacking:
			_enemy_was_attacking = false
			_enemy_attack_ended_age = 0.0
			_punish_armed = randf() < _punish_chance
		elif _enemy_attack_ended_age < 99.0:
			_enemy_attack_ended_age += delta
		if _enemy_attack_ended_age > WHIFF_PUNISH_WINDOW:
			_punish_armed = false
	if not perception.enemy_is_charging and not perception.enemy_is_attacking:
		_parry_armed = false


func _should_punish() -> bool:
	if not _punish_armed:
		return false
	if bool(fighter.get("is_charging_heavy")) or int(fighter.get("current_attack")) != 0:
		return false
	if float(fighter.get("ai_attack_cd")) > PUNISH_CD_GRACE:
		return false
	if not fighter.is_on_floor():
		return false
	return is_whiff_punishable(_enemy_attack_ended_age, perception.enemy_distance)


func _enemy_expected_charge_release() -> float:
	var e: Node3D = perception.visible_enemy
	if e == null:
		return 0.0
	if String(e.get("device_type")) == "ai":
		var goal: float = float(e.get("ai_charge_goal"))
		if goal > 0.0:
			return goal
	if e.has_method("_get_active_charge_max"):
		return float(e.call("_get_active_charge_max"))
	return 0.0


func _is_parry_lead() -> bool:
	if perception.visible_enemy == null:
		return false
	return is_parry_lead(perception.enemy_is_charging, float(perception.visible_enemy.get("charge_time")), _enemy_expected_charge_release())


func _on_sound_stimulus(source: Node, world_pos: Vector3, loudness_radius: float, stimulus_type: String) -> void:
	if not is_instance_valid(fighter) or source == fighter:
		return
	if source != null and String(source.get("team")) == String(fighter.get("team")):
		return
	perception.register_sound_stimulus(fighter.global_position, world_pos, loudness_radius, stimulus_type)


# =============================================================================
# CICLO AUTÓNOMO COMPLETO: SENSAR -> PENSAR -> ACTUAR
# =============================================================================

func step(delta: float) -> float:
	if not is_instance_valid(fighter):
		return 0.0
	_update_reactivity(delta)
	state_elapsed += delta
	if _defend_cd > 0.0:
		_defend_cd -= delta
	if _ai_dash_decision_cd > 0.0:
		_ai_dash_decision_cd -= delta

	if bool(fighter.get("is_charging_heavy")):
		sense(delta)
		var charge_mode: String = String(fighter.get("_charge_weapon_mode"))
		var c_time: float = float(fighter.get("charge_time"))
		if charge_mode == "hammer":
			var enemy_far: bool = perception.visible_enemy == null or perception.enemy_distance > 4.2 or absf(perception.visible_enemy.global_position.y - fighter.global_position.y) > 2.2
			var enemy_behind: bool = false
			if perception.visible_enemy != null:
				var hx: float = perception.visible_enemy.global_position.x - fighter.global_position.x
				if absf(hx) > 0.45 and int(sign(hx)) != int(fighter.get("facing_dir")):
					enemy_behind = true
			var cancel_hammer: bool = (not fighter.is_on_floor()) or perception.keycard_loose or (c_time > 0.22 and enemy_far) or (c_time > 0.28 and enemy_behind)
			fighter.call("ai_step_weapon_charge", delta, cancel_hammer, false)
		elif charge_mode == "plasma":
			var pdx_p: float = 0.0
			var pdy_p: float = 0.0
			if perception.visible_enemy != null:
				pdx_p = perception.visible_enemy.global_position.x - fighter.global_position.x
				pdy_p = perception.visible_enemy.global_position.y - fighter.global_position.y
				if c_time < 0.18 and absf(pdx_p) > 0.25:
					fighter.call("_update_facing", int(sign(pdx_p)))
			var plasma_bad_shot: bool = c_time > 0.24 and (perception.visible_enemy == null or absf(pdy_p) > 2.35 or absf(pdx_p) > 11.5)
			var cancel_plasma: bool = perception.keycard_loose or plasma_bad_shot
			fighter.call("ai_step_weapon_charge", delta, cancel_plasma, false)
		else:
			fighter.call("ai_step_weapon_charge", delta, perception.keycard_loose, false)
		return 0.0

	if bool(fighter.get("is_dashing")):
		return 0.0

	var cur_atk: int = int(fighter.get("current_attack"))
	if cur_atk != 0:
		# Hit-cancel de IA para encadenar combos de 2-3 golpes o persecución aérea tras Uppercut
		if bool(fighter.get("_hit_cancel_ready")):
			if cur_atk == 6 and _ai_want_air_followup and int(fighter.get("jumps_left")) > 0:
				_ai_want_air_followup = false
				fighter.call("_cancel_attack")
				fighter.call("_ai_jump", float(int(fighter.get("facing_dir"))))
				return float(int(fighter.get("facing_dir")))
			elif _ai_combo_remaining > 0 and cur_atk in [1, 9, 4]:
				_ai_combo_remaining -= 1
				var next_atk: int = 5 # AttackKind.COMBO_FINISHER
				if cur_atk == 1 or cur_atk == 9:
					next_atk = 6 if (randf() < 0.22 and _behavior in ["aggressive", "apex"]) else 4 # UPPERCUT o COMBO_2
				elif cur_atk == 4:
					if randf() < 0.25 and _behavior in ["aggressive", "apex"]:
						next_atk = 6 # UPPERCUT
						_ai_want_air_followup = true
					else:
						next_atk = 5 # COMBO_FINISHER
				fighter.call("_cancel_attack")
				fighter.call("_start_attack", next_atk, not fighter.is_on_floor())
		return 0.0

	if bool(fighter.get("is_blocking")):
		return 0.0

	sense(delta)
	think(delta)
	return act(delta)


# 1. FASE SENSAR: actualización de sensores visuales, auditivos y espaciales
func sense(delta: float) -> void:
	perception.decay_memory(delta)
	var all_fighters: Array = fighter.call("get_cached_fighters") if fighter.has_method("get_cached_fighters") else []
	var all_crates: Array = fighter.call("get_cached_supply_crates") if fighter.has_method("get_cached_supply_crates") else []
	var kc_node := fighter.get("keycard_ref") as Node
	perception.update_sensors(
		fighter,
		all_fighters,
		kc_node,
		fighter.is_on_floor(),
		String(fighter.get("team")),
		all_crates
	)


# 2. FASE PENSAR: transiciones balanceadas de la Máquina de Estados Finitos (FSM)
func think(_delta: float) -> void:
	var next_state := AIState.PATROL
	var has_card: bool = bool(fighter.get("has_keycard"))
	var cur_shield: float = float(fighter.get("shield_hp"))
	var cur_attack_cd: float = float(fighter.get("ai_attack_cd"))
	var active_weapon: String = String(fighter.get("active_weapon_id"))
	var weapon_ready: bool = active_weapon != "" and not bool(fighter.get("_pending_clear_weapon")) and int(fighter.get("weapon_ammo")) > 0
	var weapon_cd: float = float(fighter.get("weapon_cd_timer"))
	var enemy_dx: float = 999.0
	var enemy_dy: float = 999.0
	if perception.visible_enemy != null:
		enemy_dx = perception.visible_enemy.global_position.x - fighter.global_position.x
		enemy_dy = perception.visible_enemy.global_position.y - fighter.global_position.y

	# Prioridad 1: Supervivencia ante bordes/abismo
	if perception.in_edge_danger:
		next_state = AIState.RECOVER
	# Prioridad 2: Capturar Tarjeta Maestra suelta de inmediato (siempre por encima de las armas)
	elif perception.keycard_loose and perception.keycard_visible:
		next_state = AIState.SEEK_KEYCARD
	# Prioridad 2.5: Castigo de whiff armado (footsies) — solo cuerpo a cuerpo
	elif not weapon_ready and perception.enemy_in_vision and _should_punish():
		next_state = AIState.ATTACK
	# Prioridad 3: Esquiva con dash solo ante amenaza real cercana
	elif fighter.is_on_floor() and should_dodge(perception.enemy_in_vision, perception.enemy_is_attacking, perception.enemy_distance, _parry_armed and perception.enemy_is_charging and perception.enemy_distance < 1.8, can_react(_enemy_pressure_age, _reaction_time), _ai_dash_decision_cd <= 0.0, randf(), _dash_dodge_chance):
		next_state = AIState.DODGE
	# Prioridad 4: Huir solo si está mal de vida
	elif _flee_hp > 0.0 and cur_shield <= _flee_hp and perception.enemy_in_vision and perception.enemy_distance < _flee_range:
		next_state = AIState.FLEE
	# Prioridad 5: Si porta la tarjeta (puede usar armas de forma defensiva o recoger una caja muy cercana sin riesgo)
	elif has_card:
		if perception.enemy_in_vision:
			if weapon_ready and weapon_cd <= 0.0 and cur_attack_cd <= 0.0 and _can_fire_weapon_now(active_weapon, enemy_dx, enemy_dy, true):
				next_state = AIState.ATTACK
			elif perception.enemy_distance < 1.35 and fighter.is_on_floor():
				if cur_shield > 45.0 and _defend_cd <= 0.0 and can_react(_enemy_pressure_age, _reaction_time) and randf() < _defend_chance:
					next_state = AIState.DEFEND
				elif cur_attack_cd <= 0.0:
					next_state = AIState.ATTACK
				else:
					next_state = AIState.EVADE_CARRIER
			elif not weapon_ready and perception.crate_available and perception.crate_distance <= 3.8 and perception.enemy_distance > 3.2:
				next_state = AIState.SEEK_WEAPON
			elif _chase_with_card and active_weapon != "plasma_rifle":
				next_state = AIState.CHASE_ENEMY
			else:
				next_state = AIState.EVADE_CARRIER
		else:
			if not weapon_ready and perception.crate_available and perception.crate_distance <= 5.5:
				next_state = AIState.SEEK_WEAPON
			else:
				next_state = AIState.EVADE_CARRIER
	# Prioridad 5.5: Parry anticipado — bloquea cuando la carga del rival está por liberarse (la ventana de parry coincide con el golpe)
	elif perception.enemy_in_vision and perception.enemy_distance < 1.8 and _parry_armed and perception.enemy_is_charging and fighter.is_on_floor() and cur_shield > 45.0 and _defend_cd <= 0.0 and _is_parry_lead():
		next_state = AIState.DEFEND
	# Prioridad 6: Defensa ocasional (nunca bloqueo perfecto contra ataques cargados del jugador)
	elif perception.enemy_in_vision and perception.enemy_distance < 1.8 and perception.enemy_is_charging and fighter.is_on_floor() and cur_shield > 45.0 and _defend_cd <= 0.0 and can_react(_enemy_pressure_age, _reaction_time) and not _parry_armed and randf() < _defend_chance:
		next_state = AIState.DEFEND
	# Prioridad 7: Combate con arma equipada o cuerpo a cuerpo
	elif weapon_ready and perception.enemy_in_vision and weapon_cd <= 0.0 and cur_attack_cd <= 0.0 and _can_fire_weapon_now(active_weapon, enemy_dx, enemy_dy, false):
		next_state = AIState.ATTACK
	elif not weapon_ready and perception.enemy_in_vision and perception.enemy_distance <= perception.attack_range and cur_attack_cd <= 0.0:
		next_state = AIState.ATTACK
	# Prioridad 7.5: Rival cargando un ataque a distancia media = cerrar y castigar antes de que libere
	elif should_rush_charge(perception.enemy_in_vision, perception.enemy_is_charging, perception.enemy_distance):
		next_state = AIState.CHASE_ENEMY
	# Prioridad 8: Buscar caja de armas cercana si la tarjeta no está suelta ni se debe interceptar al portador encima
	elif not weapon_ready and perception.crate_available:
		var crate_seek_max: float = 8.5 if _behavior == "cautious" else (12.5 if _behavior == "balanced" else 16.0)
		if perception.ally_has_keycard or not perception.enemy_in_vision:
			crate_seek_max += 3.5
		var carrier_urgent: bool = perception.enemy_has_keycard and perception.enemy_distance <= 3.6 and perception.crate_distance > 2.2
		if not carrier_urgent and perception.crate_distance <= crate_seek_max:
			next_state = AIState.SEEK_WEAPON
		elif perception.enemy_in_vision or perception.has_heard_stimulus:
			next_state = AIState.CHASE_ENEMY
		else:
			next_state = AIState.PATROL
	# Prioridad 9: Perseguir enemigo detectado o investigar estímulo sonoro
	elif perception.enemy_in_vision or perception.has_heard_stimulus:
		next_state = AIState.CHASE_ENEMY
	# Prioridad 10: Patrullaje rápido entre waypoints cuando no hay rivales en arena
	else:
		next_state = AIState.PATROL

	_transition_to(next_state)


func _can_fire_weapon_now(weapon_id: String, pdx: float, pdy: float, is_carrier: bool) -> bool:
	match weapon_id:
		"plasma_rifle":
			return absf(pdy) <= 1.25 and absf(pdx) <= (7.6 if is_carrier else 9.6)
		"hydraulic_hammer":
			return absf(pdy) <= 1.20 and absf(pdx) <= 2.35
		"grenade":
			return fighter.is_on_floor() and absf(pdy) <= 1.30 and absf(pdx) <= (3.8 if is_carrier else 3.2)
	return false


func _transition_to(new_state: AIState) -> void:
	if new_state == current_state:
		return
	var prev_name := get_state_name()
	current_state = new_state
	state_elapsed = 0.0
	if is_instance_valid(EventManager):
		EventManager.emit_ai_state_changed(fighter, prev_name, get_state_name())


func _try_ai_dash(dir_x: float) -> bool:
	if absf(dir_x) < 0.1 or _ai_dash_decision_cd > 0.0:
		return false
	if float(fighter.get("dash_cd_timer")) > 0.0 or bool(fighter.get("is_dashing")):
		return false
	if bool(fighter.get("is_charging_heavy")) or int(fighter.get("current_attack")) != 0:
		return false
	_ai_dash_decision_cd = _dash_cd_time
	fighter.call("_start_dash", signf(dir_x))
	return true


# 3. FASE ACTUAR: ejecución motora equilibrada y frenética
func act(delta: float) -> float:
	match current_state:
		AIState.RECOVER:
			var center_dir := signf(-fighter.global_position.x)
			if absf(center_dir) < 0.1:
				center_dir = 1.0
			if fighter.velocity.y < -0.4 and int(fighter.get("jumps_left")) > 0 and float(fighter.get("ai_jump_cd")) <= 0.0:
				fighter.call("_ai_jump", center_dir)
			return center_dir

		AIState.DEFEND:
			fighter.call("ai_start_block", _block_time)
			_defend_cd = _defend_cd_time
			_parry_armed = false
			return 0.0

		AIState.FLEE:
			if perception.visible_enemy == null:
				return 0.0
			var flee_dir := signf(fighter.global_position.x - perception.visible_enemy.global_position.x)
			if absf(flee_dir) < 0.1:
				flee_dir = 1.0
			var target_x := clampf(fighter.global_position.x + flee_dir * 3.0, -7.5, 7.5)
			return _navigate_toward(Vector3(target_x, fighter.global_position.y, 0.0))

		AIState.DODGE:
			if perception.visible_enemy == null:
				return 0.0
			var ddx := fighter.global_position.x - perception.visible_enemy.global_position.x
			if absf(ddx) < 0.4:
				ddx = -1.0
			if not _try_ai_dash(ddx):
				return _navigate_toward(Vector3(clampf(fighter.global_position.x + signf(ddx) * 3.0, -7.5, 7.5), fighter.global_position.y, 0.0))
			return 0.0

		AIState.SEEK_KEYCARD:
			var kdx: float = perception.keycard_pos.x - fighter.global_position.x
			var kdy: float = absf(perception.keycard_pos.y - fighter.global_position.y)
			if absf(kdx) > 3.2 and kdy < 1.5:
				_try_ai_dash(kdx)
			return _navigate_toward(perception.keycard_pos)

		AIState.SEEK_WEAPON:
			if not perception.crate_available:
				return _execute_patrol(delta)
			var cdx: float = perception.crate_pos.x - fighter.global_position.x
			var cdy: float = absf(perception.crate_pos.y - fighter.global_position.y)
			if absf(cdx) > 4.2 and cdy < 1.3:
				_try_ai_dash(cdx)
			return _navigate_toward(perception.crate_pos)

		AIState.EVADE_CARRIER:
			# Mantiene la pelea activa en el centro de la arena sin escapar con dash invulnerable
			if perception.visible_enemy != null:
				var away_dir := signf(fighter.global_position.x - perception.visible_enemy.global_position.x)
				if absf(away_dir) < 0.1:
					away_dir = 1.0
				var evade_x := clampf(fighter.global_position.x + away_dir * 3.4, -5.2, 5.2)
				var target_pos: Vector3
				if absf(fighter.global_position.x) > 4.6 and signf(fighter.global_position.x) == away_dir:
					target_pos = Vector3(0.0, 3.0, 0.0)
				else:
					var high_y: float = 1.8 if absf(fighter.global_position.x - perception.visible_enemy.global_position.x) < 2.6 else 0.0
					target_pos = Vector3(evade_x, high_y, 0.0)
				return _navigate_toward(target_pos)
			return _execute_patrol(delta)

		AIState.ATTACK:
			if perception.visible_enemy == null:
				return 0.0
			var pdx: float = perception.visible_enemy.global_position.x - fighter.global_position.x
			var pdy: float = perception.visible_enemy.global_position.y - fighter.global_position.y
			var dir_face: int = int(sign(pdx)) if absf(pdx) > 0.05 else int(fighter.get("facing_dir"))
			fighter.call("_update_facing", dir_face)

			var active_weapon: String = String(fighter.get("active_weapon_id"))
			var weapon_ready: bool = active_weapon != "" and not bool(fighter.get("_pending_clear_weapon")) and int(fighter.get("weapon_ammo")) > 0
			if weapon_ready and float(fighter.get("ai_attack_cd")) <= 0.0 and float(fighter.get("weapon_cd_timer")) <= 0.0:
				return _act_weapon_attack(active_weapon, pdx, pdy)

			# 0. Castigo de whiff armado (footsies): se ejecuta aunque quede cooldown residual de ataque
			if _should_punish() and absf(pdy) < 1.15:
				_punish_armed = false
				fighter.set("ai_attack_cd", randf_range(_attack_cd_min, _attack_cd_max))
				var punish_atk: int = punish_attack_for_distance(absf(pdx))
				_ai_combo_remaining = 1 if randf() < _combo_chance else 0
				fighter.call("_start_attack", punish_atk, false)
				return 0.0

			if float(fighter.get("ai_attack_cd")) <= 0.0:
				# 1. Air Spike (Meteoro) si la IA está en el aire justo encima del rival
				if (not fighter.is_on_floor()) and pdy < -0.45 and pdy > -2.1 and absf(pdx) < 1.35:
					fighter.set("ai_attack_cd", randf_range(_attack_cd_min, _attack_cd_max))
					_ai_combo_remaining = 0
					fighter.call("_start_attack", 8, true) # AttackKind.AIR_SPIKE = 8
					return 0.0

				# 2. Uppercut antiaéreo si el rival está encima al alcance
				if pdy > 0.65 and pdy < 2.15 and absf(pdx) < 1.40 and randf() < maxf(0.35, _combo_chance * 0.8):
					fighter.set("ai_attack_cd", randf_range(_attack_cd_min, _attack_cd_max))
					_ai_combo_remaining = 0
					_ai_want_air_followup = (_behavior == "apex") or (randf() < _combo_chance * 0.6)
					fighter.call("_start_attack", 6, not fighter.is_on_floor()) # AttackKind.UPPERCUT = 6
					return 0.0

				# 3. Combate frontal (combos de 3 golpes, Barrida, Dash Strike, Patada, Cargado)
				if absf(pdx) < 2.25 and absf(pdy) < 1.15:
					fighter.set("ai_attack_cd", randf_range(_attack_cd_min, _attack_cd_max))
					var target_has_card: bool = bool(perception.visible_enemy.get("has_keycard"))
					var target_pct: float = float(perception.visible_enemy.get("instability"))
					var want_heavy: bool = (target_has_card and absf(pdx) < 1.40 and randf() < _heavy_chance) \
						or (target_pct >= 105.0 and absf(pdx) < 1.45 and randf() < _heavy_chance * 0.4) \
						or (_behavior == "aggressive" and absf(pdx) < 1.45 and randf() < 0.35) \
						or (_behavior == "apex" and absf(pdx) < 1.50 and randf() < 0.32)
					if want_heavy and fighter.is_on_floor():
						_ai_combo_remaining = 0
						fighter.set("is_charging_heavy", true)
						fighter.set("charge_time", 0.0)
						fighter.set("ai_charge_goal", randf_range(_charge_min, _charge_max))
						var sp := fighter.get("sprite") as AnimatedSprite3D
						if is_instance_valid(sp):
							sp.play(&"attack_heavy")
							sp.pause()
							sp.set_frame_and_progress(0, 0.0)
					elif absf(pdx) >= 1.25:
						var mid_roll := randf()
						if fighter.is_on_floor() and mid_roll < 0.38:
							# Dash Strike con posible continuación de combo
							_ai_combo_remaining = 2 if (randf() < _combo_chance * 0.75) else (1 if randf() < _combo_chance else 0)
							fighter.call("_start_attack", 9, false) # AttackKind.DASH_STRIKE = 9
						elif fighter.is_on_floor() and mid_roll < 0.68:
							_ai_combo_remaining = 0
							fighter.call("_start_attack", 7, false) # AttackKind.LOW_SWEEP = 7
						else:
							_ai_combo_remaining = 0
							fighter.call("_start_attack", 2, not fighter.is_on_floor()) # AttackKind.KICK = 2
					else:
						# Corta distancia: abrir cadena de 2 o 3 golpes según dificultad, o Barrida baja
						if fighter.is_on_floor() and randf() < 0.22:
							_ai_combo_remaining = 0
							fighter.call("_start_attack", 7, false) # AttackKind.LOW_SWEEP = 7
						else:
							var chain_hits := 0
							if _behavior == "apex":
								chain_hits = 2
							elif randf() < _combo_chance:
								chain_hits = 2 if randf() < _combo_chance * 0.75 else 1
							_ai_combo_remaining = chain_hits
							fighter.set("queued_kick_followup", false)
							fighter.call("_start_attack", 1, not fighter.is_on_floor()) # AttackKind.JAB = 1
					return 0.0
			return _navigate_toward(perception.visible_enemy.global_position)

		AIState.CHASE_ENEMY:
			if perception.visible_enemy != null:
				var epos: Vector3 = perception.visible_enemy.global_position
				var edx: float = epos.x - fighter.global_position.x
				var edy: float = absf(epos.y - fighter.global_position.y)
				var ch_weapon: String = String(fighter.get("active_weapon_id"))
				var ch_ready: bool = ch_weapon != "" and not bool(fighter.get("_pending_clear_weapon")) and int(fighter.get("weapon_ammo")) > 0
				if ch_ready and ch_weapon == "plasma_rifle" and absf(edx) >= 2.8 and absf(edx) <= 7.8 and edy > 1.2:
					var plasma_x: float = clampf(epos.x - signf(edx) * 4.5, -6.8, 6.8)
					return _navigate_toward(Vector3(plasma_x, epos.y, 0.0))
				if ch_ready and ch_weapon == "grenade" and float(fighter.get("weapon_cd_timer")) > 0.0 and absf(edx) < 2.6:
					var away_sign: float = -signf(edx) if absf(edx) > 0.1 else float(-int(fighter.get("facing_dir")))
					var kite_x: float = clampf(fighter.global_position.x + away_sign * 2.8, -6.5, 6.5)
					return _navigate_toward(Vector3(kite_x, fighter.global_position.y, 0.0))
				if (_behavior == "apex" and absf(edx) > 2.0) or (_behavior == "aggressive" and absf(edx) > 2.8) or (absf(edx) > 4.8 and edy < 1.4):
					_try_ai_dash(edx)
				return _navigate_toward(epos)
			if perception.has_heard_stimulus:
				if fighter.global_position.distance_to(perception.last_heard_pos) < 1.4:
					perception.has_heard_stimulus = false
					return 0.0
				return _navigate_toward(perception.last_heard_pos)
			return _execute_patrol(delta)

		AIState.PATROL:
			return _execute_patrol(delta)

	return 0.0


func _act_weapon_attack(weapon_id: String, pdx: float, pdy: float) -> float:
	if perception.visible_enemy == null:
		return 0.0
	var enemy_pos: Vector3 = perception.visible_enemy.global_position
	var target_has_card: bool = bool(perception.visible_enemy.get("has_keycard"))
	var target_pct: float = float(perception.visible_enemy.get("instability"))
	var has_card: bool = bool(fighter.get("has_keycard"))
	var ammo: int = int(fighter.get("weapon_ammo"))

	match weapon_id:
		"plasma_rifle":
			if (not has_card) and ammo >= 3 and fighter.is_on_floor() and _heavy_chance > 0.0 and absf(pdx) >= 3.2 and absf(pdx) <= 9.6 and absf(pdy) <= 1.15:
				var want_orb: bool = (target_has_card or target_pct >= 85.0 or absf(enemy_pos.x) > 4.8) \
					and randf() < clampf(_heavy_chance * 0.35, 0.0, 0.35)
				if want_orb and bool(fighter.call("ai_start_plasma_charge", 0.5)):
					fighter.set("ai_attack_cd", clampf(randf_range(_attack_cd_min * 0.65, _attack_cd_max * 0.75), 0.14, 0.42))
					return 0.0
			if absf(pdx) <= 7.6 and absf(pdy) <= 1.25:
				if bool(fighter.call("ai_fire_plasma_burst")):
					fighter.set("ai_attack_cd", clampf(randf_range(_attack_cd_min * 0.38, _attack_cd_max * 0.48), 0.10, 0.28))
					return 0.0
			var spacing_sign: float = signf(pdx) if absf(pdx) > 0.1 else float(int(fighter.get("facing_dir")))
			var align_x: float = clampf(enemy_pos.x - spacing_sign * 4.8, -6.8, 6.8)
			return _navigate_toward(Vector3(align_x, enemy_pos.y, 0.0))

		"hydraulic_hammer":
			if absf(pdx) <= 2.35 and absf(pdy) <= 1.20:
				var want_slam: bool = (not has_card) and fighter.is_on_floor() and ammo >= 2 and _heavy_chance > 0.0 \
					and absf(pdx) <= 2.15 and absf(pdy) <= 1.0 \
					and (target_has_card or target_pct >= 90.0 or absf(enemy_pos.x) > 4.8) \
					and randf() < clampf(_heavy_chance * 0.30, 0.0, 0.30)
				if want_slam and bool(fighter.call("ai_start_hammer_charge")):
					fighter.set("ai_attack_cd", randf_range(_attack_cd_min, _attack_cd_max))
					return 0.0
				if bool(fighter.call("ai_hammer_quick")):
					fighter.set("ai_attack_cd", clampf(randf_range(_attack_cd_min * 0.55, _attack_cd_max * 0.65), 0.12, 0.34))
					return 0.0
			return _navigate_toward(enemy_pos)

		"grenade":
			if fighter.is_on_floor() and absf(pdx) <= 3.8 and absf(pdy) <= 1.30:
				if bool(fighter.call("ai_plant_grenade")):
					fighter.set("ai_attack_cd", 0.25)
					return 0.0
			return _navigate_toward(enemy_pos)

	return _navigate_toward(enemy_pos)


func _execute_patrol(delta: float) -> float:
	if _patrol_pause_timer > 0.0:
		_patrol_pause_timer -= delta
		return 0.0
	var wp: Vector3 = PATROL_WAYPOINTS[_patrol_index]
	if absf(fighter.global_position.x - wp.x) < 0.85:
		_patrol_index = (_patrol_index + 1) % PATROL_WAYPOINTS.size()
		_patrol_pause_timer = 0.0 if _behavior == "apex" else 0.08
		return 0.0
	return _navigate_toward(wp)


func _navigate_toward(target_pos: Vector3) -> float:
	var dx: float = target_pos.x - fighter.global_position.x
	var dy: float = target_pos.y - fighter.global_position.y

	var jump_dy_thresh: float = 0.72 if absf(dx) < 1.25 else 1.0
	if dy > jump_dy_thresh and float(fighter.get("ai_jump_cd")) <= 0.0 and int(fighter.get("jumps_left")) > 0:
		if fighter.is_on_floor() or fighter.velocity.y < -0.45:
			fighter.call("_ai_jump", signf(dx))
	elif dy < -1.2 and fighter.is_on_floor() and fighter.global_position.y > 0.4:
		var fx: float = fighter.global_position.x
		var fy: float = fighter.global_position.y
		var best_edge_x: float = 0.0
		var found_plat: bool = false
		var platforms: Array = fighter.call("get_cached_oneway_platforms") if fighter.has_method("get_cached_oneway_platforms") else []
		for p in platforms:
			if is_instance_valid(p) and p is Node3D:
				var pn := p as Node3D
				var half_w: float = float(pn.get_meta("half_width", 1.85))
				if absf(fx - pn.global_position.x) < (half_w + 0.35) and absf(fy - pn.global_position.y) < 0.70:
					var left_x: float = pn.global_position.x - half_w - 0.55
					var right_x: float = pn.global_position.x + half_w + 0.55
					var left_safe: bool = absf(left_x) < 7.2
					var right_safe: bool = absf(right_x) < 7.2
					if left_safe and right_safe:
						var left_cost: float = absf(left_x - fx) + absf(target_pos.x - left_x)
						var right_cost: float = absf(right_x - fx) + absf(target_pos.x - right_x)
						best_edge_x = left_x if left_cost <= right_cost else right_x
					elif left_safe:
						best_edge_x = left_x
					elif right_safe:
						best_edge_x = right_x
					else:
						best_edge_x = left_x if absf(left_x) <= absf(right_x) else right_x
					found_plat = true
					break
		if found_plat:
			var edge_dir: float = signf(best_edge_x - fx)
			return edge_dir if absf(edge_dir) > 0.1 else signf(-fx)

	if absf(dx) < 0.28:
		return 0.0
	return signf(dx)

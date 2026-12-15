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
	_patrol_index = 0 if (owner_fighter.global_position.x < 0.0) else 2
	if is_instance_valid(EventManager) and not EventManager.sound_stimulus_emitted.is_connected(_on_sound_stimulus):
		EventManager.sound_stimulus_emitted.connect(_on_sound_stimulus)


func _exit_tree() -> void:
	if is_instance_valid(EventManager) and EventManager.sound_stimulus_emitted.is_connected(_on_sound_stimulus):
		EventManager.sound_stimulus_emitted.disconnect(_on_sound_stimulus)


func get_state_name() -> String:
	return String(STATE_NAMES.get(current_state, "PATROL"))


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
	state_elapsed += delta
	if _defend_cd > 0.0:
		_defend_cd -= delta
	if _ai_dash_decision_cd > 0.0:
		_ai_dash_decision_cd -= delta

	if bool(fighter.get("is_charging_heavy")):
		var c_time: float = float(fighter.get("charge_time")) + delta
		fighter.set("charge_time", c_time)
		if c_time >= float(fighter.get("ai_charge_goal")):
			fighter.set("last_charge_ratio", clampf(c_time / 0.65, 0.0, 1.0))
			fighter.set("is_charging_heavy", false)
			fighter.call("_start_attack", 3, not fighter.is_on_floor()) # AttackKind.HEAVY = 3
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
	var all_fighters := fighter.get_tree().get_nodes_in_group("fighters")
	var kc_node := fighter.get("keycard_ref") as Node
	perception.update_sensors(
		fighter,
		all_fighters,
		kc_node,
		fighter.is_on_floor(),
		String(fighter.get("team"))
	)


# 2. FASE PENSAR: transiciones balanceadas de la Máquina de Estados Finitos (FSM)
func think(_delta: float) -> void:
	var next_state := AIState.PATROL
	var has_card: bool = bool(fighter.get("has_keycard"))
	var cur_shield: float = float(fighter.get("shield_hp"))
	var cur_attack_cd: float = float(fighter.get("ai_attack_cd"))

	# Prioridad 1: Supervivencia ante bordes/abismo
	if perception.in_edge_danger:
		next_state = AIState.RECOVER
	# Prioridad 2: Capturar Tarjeta Maestra suelta de inmediato
	elif perception.keycard_loose and perception.keycard_visible:
		next_state = AIState.SEEK_KEYCARD
	# Prioridad 3: Esquiva con dash ante ataque enemigo
	elif perception.enemy_in_vision and perception.enemy_is_attacking and fighter.is_on_floor() and _dash_dodge_chance > 0.0 and _ai_dash_decision_cd <= 0.0 and randf() < _dash_dodge_chance:
		next_state = AIState.DODGE
	# Prioridad 4: Huir solo si está mal de vida
	elif _flee_hp > 0.0 and cur_shield <= _flee_hp and perception.enemy_in_vision and perception.enemy_distance < _flee_range:
		next_state = AIState.FLEE
	# Prioridad 5: Si porta la tarjeta
	elif has_card:
		if perception.enemy_in_vision:
			if perception.enemy_distance < 1.35 and fighter.is_on_floor():
				if cur_shield > 45.0 and _defend_cd <= 0.0 and randf() < _defend_chance:
					next_state = AIState.DEFEND
				elif cur_attack_cd <= 0.0:
					next_state = AIState.ATTACK
				else:
					next_state = AIState.EVADE_CARRIER
			elif _chase_with_card:
				next_state = AIState.CHASE_ENEMY
			else:
				next_state = AIState.EVADE_CARRIER
		else:
			next_state = AIState.EVADE_CARRIER
	# Prioridad 6: Defensa ocasional (nunca bloqueo perfecto contra ataques cargados del jugador)
	elif perception.enemy_in_vision and perception.enemy_distance < 1.8 and perception.enemy_is_charging and fighter.is_on_floor() and cur_shield > 45.0 and _defend_cd <= 0.0 and randf() < _defend_chance:
		next_state = AIState.DEFEND
	# Prioridad 7: Combate cuerpo a cuerpo en rango
	elif perception.enemy_in_vision and perception.enemy_distance <= perception.attack_range and cur_attack_cd <= 0.0:
		next_state = AIState.ATTACK
	# Prioridad 8: Perseguir enemigo detectado o investigar estímulo sonoro
	elif perception.enemy_in_vision or perception.has_heard_stimulus:
		next_state = AIState.CHASE_ENEMY
	# Prioridad 7: Patrullaje rápido entre waypoints cuando no hay rivales en arena
	else:
		next_state = AIState.PATROL

	_transition_to(next_state)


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
			fighter.set("is_blocking", true)
			fighter.set("ai_block_timer", 0.28)
			_defend_cd = _defend_cd_time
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
			if absf(kdx) > 4.6 and kdy < 1.4:
				_try_ai_dash(kdx)
			return _navigate_toward(perception.keycard_pos)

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
							sp.play("attack_heavy")
							sp.pause()
							sp.frame = 2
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
				var edx: float = perception.visible_enemy.global_position.x - fighter.global_position.x
				var edy: float = absf(perception.visible_enemy.global_position.y - fighter.global_position.y)
				if (_behavior == "apex" and absf(edx) > 2.0) or (_behavior == "aggressive" and absf(edx) > 2.8) or (absf(edx) > 4.8 and edy < 1.4):
					_try_ai_dash(edx)
				return _navigate_toward(perception.visible_enemy.global_position)
			if perception.has_heard_stimulus:
				if fighter.global_position.distance_to(perception.last_heard_pos) < 1.4:
					perception.has_heard_stimulus = false
					return 0.0
				return _navigate_toward(perception.last_heard_pos)
			return _execute_patrol(delta)

		AIState.PATROL:
			return _execute_patrol(delta)

	return 0.0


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

	if dy > 1.0 and float(fighter.get("ai_jump_cd")) <= 0.0 and int(fighter.get("jumps_left")) > 0:
		if fighter.is_on_floor() or fighter.velocity.y < -0.45:
			fighter.call("_ai_jump", signf(dx))
	elif dy < -1.2 and fighter.is_on_floor() and fighter.global_position.y > 0.4:
		fighter.call("_start_drop_through")

	if absf(dx) < 0.28:
		return 0.0
	return signf(dx)

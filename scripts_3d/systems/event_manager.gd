extends Node

## EventManager — Bus Global Desacoplado de Eventos (Autoload: EventManager)
## Arquitectura orientada a eventos para MechaPunk Insurrection (Evaluación Sumativa I — Versión Alfa).
## Desacopla emisores (PlayerFighter3D, MasterKeycard3D, Arena3D, ArenaDynamicStage, GameConfig, AudioManager)
## de suscriptores (SaveManager, VFXPoolManager3D, FighterAIController, HUD).

# --- Eventos de Combate ---
signal fighter_hit(attacker: Node, target: Node, damage_pct: float, is_heavy: bool, charge_ratio: float, world_pos: Vector3)
signal fighter_parried(defender: Node, attacker: Node, world_pos: Vector3)
signal fighter_combo_updated(attacker: Node, combo_count: int, move_label: String, world_pos: Vector3)
signal fighter_ko(fighter: Node, world_pos: Vector3)
signal fighter_respawned(fighter: Node, world_pos: Vector3)
signal fighter_shield_broken(fighter: Node, world_pos: Vector3)
signal fighter_dashed(fighter: Node, world_pos: Vector3, direction: int)

# --- Eventos del Objetivo Central (Tarjeta Maestra) ---
signal keycard_carrier_changed(new_carrier: Node, team_id: String)
signal keycard_dropped(previous_carrier: Node, world_pos: Vector3)
signal keycard_rescued(world_pos: Vector3)

# --- Eventos de Ciclo de Ronda y Escenario ---
signal round_started(arena_id: String, match_format: String, round_duration: float)
signal round_final_alert_triggered(seconds_left: float)
signal round_overtime_started()
signal round_finished(winner_team: String, arena_id: String, elapsed_sec: float)
signal stage_phase_changed(arena_id: String, phase_name: String)

# --- Eventos de Armamento Aleatorio (Fase 3) ---
signal weapon_crate_spawned(crate: Node, weapon_id: String, world_pos: Vector3)
signal weapon_picked_up(fighter: Node, weapon_id: String, world_pos: Vector3)
signal weapon_used(fighter: Node, weapon_id: String, mode_id: String, world_pos: Vector3)
signal grenade_detonated(owner_fighter: Node, world_pos: Vector3, blast_radius: float)

# --- Eventos de Inteligencia Artificial y Percepción Auditiva (Semanas 7-8) ---
signal ai_state_changed(fighter: Node, previous_state: String, new_state: String)
signal sound_stimulus_emitted(source: Node, world_pos: Vector3, loudness_radius: float, stimulus_type: String)

# --- Eventos de Persistencia y Configuración (Semana 9) ---
signal settings_changed(setting_key: String, new_value: Variant)
signal save_completed(save_path: String, success: bool)
signal load_completed(save_path: String, success: bool)
signal profile_stats_updated(profile_data: Dictionary)

const MAX_EVENT_LOG: int = 40

var _event_counts: Dictionary = {}
var _recent_events: Array[Dictionary] = []
var _total_events_dispatched: int = 0


func _record(event_name: String, detail: String = "") -> void:
	_total_events_dispatched += 1
	_event_counts[event_name] = int(_event_counts.get(event_name, 0)) + 1
	_recent_events.append({
		"time_ms": Time.get_ticks_msec(),
		"event": event_name,
		"detail": detail,
	})
	if _recent_events.size() > MAX_EVENT_LOG:
		_recent_events.pop_front()


func emit_fighter_hit(attacker: Node, target: Node, damage_pct: float, is_heavy: bool, charge_ratio: float, world_pos: Vector3) -> void:
	_record("fighter_hit", "%.1f%% (%s)" % [damage_pct, "HEAVY" if is_heavy else "LIGHT"])
	fighter_hit.emit(attacker, target, damage_pct, is_heavy, charge_ratio, world_pos)
	emit_sound_stimulus(attacker, world_pos, 10.5 if is_heavy else 6.5, "impact_heavy" if is_heavy else "impact_light")


func emit_fighter_parried(defender: Node, attacker: Node, world_pos: Vector3) -> void:
	_record("fighter_parried", defender.name if is_instance_valid(defender) else "unknown")
	fighter_parried.emit(defender, attacker, world_pos)
	emit_sound_stimulus(defender, world_pos, 11.0, "parry")


func emit_fighter_combo_updated(attacker: Node, combo_count: int, move_label: String, world_pos: Vector3) -> void:
	if combo_count >= 2:
		_record("fighter_combo", "%dx %s" % [combo_count, move_label])
	fighter_combo_updated.emit(attacker, combo_count, move_label, world_pos)


func emit_fighter_ko(fighter: Node, world_pos: Vector3) -> void:
	_record("fighter_ko", fighter.name if is_instance_valid(fighter) else "unknown")
	fighter_ko.emit(fighter, world_pos)
	emit_sound_stimulus(fighter, world_pos, 18.0, "ko_blast")


func emit_fighter_respawned(fighter: Node, world_pos: Vector3) -> void:
	_record("fighter_respawned", fighter.name if is_instance_valid(fighter) else "unknown")
	fighter_respawned.emit(fighter, world_pos)


func emit_fighter_shield_broken(fighter: Node, world_pos: Vector3) -> void:
	_record("fighter_shield_broken", fighter.name if is_instance_valid(fighter) else "unknown")
	fighter_shield_broken.emit(fighter, world_pos)
	emit_sound_stimulus(fighter, world_pos, 12.0, "shield_break")


func emit_fighter_dashed(fighter: Node, world_pos: Vector3, direction: int) -> void:
	_record("fighter_dashed", "dir=%d" % direction)
	fighter_dashed.emit(fighter, world_pos, direction)
	emit_sound_stimulus(fighter, world_pos, 7.0, "dash")


func emit_keycard_carrier_changed(new_carrier: Node, team_id: String) -> void:
	_record("keycard_carrier_changed", team_id if not team_id.is_empty() else "loose")
	keycard_carrier_changed.emit(new_carrier, team_id)


func emit_keycard_dropped(previous_carrier: Node, world_pos: Vector3) -> void:
	_record("keycard_dropped", "(%.1f, %.1f)" % [world_pos.x, world_pos.y])
	keycard_dropped.emit(previous_carrier, world_pos)
	emit_sound_stimulus(previous_carrier, world_pos, 14.0, "keycard_drop")


func emit_keycard_rescued(world_pos: Vector3) -> void:
	_record("keycard_rescued", "(%.1f, %.1f)" % [world_pos.x, world_pos.y])
	keycard_rescued.emit(world_pos)


func emit_round_started(arena_id: String, match_format: String, round_duration: float) -> void:
	_record("round_started", "%s (%s)" % [arena_id, match_format])
	round_started.emit(arena_id, match_format, round_duration)


func emit_round_final_alert(seconds_left: float) -> void:
	_record("round_final_alert_triggered", "%.1fs" % seconds_left)
	round_final_alert_triggered.emit(seconds_left)


func emit_round_overtime() -> void:
	_record("round_overtime_started", "3.0s hold")
	round_overtime_started.emit()


func emit_round_finished(winner_team: String, arena_id: String, elapsed_sec: float) -> void:
	_record("round_finished", "winner=%s arena=%s" % [winner_team, arena_id])
	round_finished.emit(winner_team, arena_id, elapsed_sec)


func emit_stage_phase_changed(arena_id: String, phase_name: String) -> void:
	_record("stage_phase_changed", "%s -> %s" % [arena_id, phase_name])
	stage_phase_changed.emit(arena_id, phase_name)


func emit_weapon_crate_spawned(crate: Node, weapon_id: String, world_pos: Vector3) -> void:
	_record("weapon_crate_spawned", "%s@(%.1f,%.1f)" % [weapon_id, world_pos.x, world_pos.y])
	weapon_crate_spawned.emit(crate, weapon_id, world_pos)


func emit_weapon_picked_up(fighter: Node, weapon_id: String, world_pos: Vector3) -> void:
	_record("weapon_picked_up", "%s -> %s" % [fighter.name if is_instance_valid(fighter) else "?", weapon_id])
	weapon_picked_up.emit(fighter, weapon_id, world_pos)


func emit_weapon_used(fighter: Node, weapon_id: String, mode_id: String, world_pos: Vector3) -> void:
	_record("weapon_used", "%s:%s" % [weapon_id, mode_id])
	weapon_used.emit(fighter, weapon_id, mode_id, world_pos)


func emit_grenade_detonated(owner_fighter: Node, world_pos: Vector3, blast_radius: float) -> void:
	_record("grenade_detonated", "(%.1f,%.1f) r=%.1fm" % [world_pos.x, world_pos.y, blast_radius])
	grenade_detonated.emit(owner_fighter, world_pos, blast_radius)


func emit_ai_state_changed(fighter: Node, previous_state: String, new_state: String) -> void:
	_record("ai_state_changed", "%s -> %s" % [previous_state, new_state])
	ai_state_changed.emit(fighter, previous_state, new_state)


func emit_sound_stimulus(source: Node, world_pos: Vector3, loudness_radius: float, stimulus_type: String) -> void:
	sound_stimulus_emitted.emit(source, world_pos, loudness_radius, stimulus_type)


func emit_settings_changed(setting_key: String, new_value: Variant) -> void:
	_record("settings_changed", "%s=%s" % [setting_key, str(new_value)])
	settings_changed.emit(setting_key, new_value)


func get_telemetry() -> Dictionary:
	return {
		"total_dispatched": _total_events_dispatched,
		"counts_by_type": _event_counts.duplicate(),
		"recent": _recent_events.duplicate(),
	}


func clear_telemetry() -> void:
	_event_counts.clear()
	_recent_events.clear()
	_total_events_dispatched = 0

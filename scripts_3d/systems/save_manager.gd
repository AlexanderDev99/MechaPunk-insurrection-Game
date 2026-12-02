extends Node

## SaveManager — Sistema de Persistencia Save/Load JSON (Autoload: SaveManager)
## Guarda y carga en user://mechapunk_save.json:
## 1. Configuración del jugador (volúmenes Music/SFX, vibración, pantalla completa, arena/personaje/reloj)
## 2. Estado y estadísticas persistentes del piloto (partidas, victorias Rebeldes/Guardias, KOs, golpes,
##    tarjetas capturadas, cajas recogidas, mejor racha y arena favorita).
## Suscrito de forma desacoplada a EventManager para auto-actualizar y persistir progreso.

const SAVE_PATH: String = "user://mechapunk_save.json"
const SCHEMA_VERSION: int = 1

var settings: Dictionary = {}
var profile: Dictionary = {}
var last_saved_iso: String = ""
var has_save_file: bool = false


func _ready() -> void:
	_init_defaults()
	_connect_event_bus()
	load_game()


func _init_defaults() -> void:
	settings = {
		"music_volume": 0.75,
		"sfx_volume": 1.0,
		"vibration_intensity": 1.0,
		"fullscreen": true,
		"show_fps_counter": false,
		"round_duration_sec": 180.0,
		"match_format": "1v1",
		"selected_arena_id": "fundicion",
		"last_character_id": "fugitivo_01",
	}
	profile = {
		"pilot_name": "Piloto-01",
		"matches_played": 0,
		"wins_rebeldes": 0,
		"wins_guardias": 0,
		"total_kos": 0,
		"total_hits_landed": 0,
		"total_heavy_hits": 0,
		"keycards_captured": 0,
		"current_win_streak": 0,
		"best_win_streak": 0,
		"last_winner_team": "",
		"last_arena_played": "fundicion",
		"arena_play_counts": {},
	}
	last_saved_iso = ""


func _connect_event_bus() -> void:
	if not is_instance_valid(EventManager):
		return
	if not EventManager.fighter_hit.is_connected(_on_fighter_hit):
		EventManager.fighter_hit.connect(_on_fighter_hit)
	if not EventManager.fighter_ko.is_connected(_on_fighter_ko):
		EventManager.fighter_ko.connect(_on_fighter_ko)
	if not EventManager.keycard_carrier_changed.is_connected(_on_keycard_carrier_changed):
		EventManager.keycard_carrier_changed.connect(_on_keycard_carrier_changed)
	if not EventManager.round_finished.is_connected(_on_round_finished):
		EventManager.round_finished.connect(_on_round_finished)
	if not EventManager.settings_changed.is_connected(_on_settings_changed):
		EventManager.settings_changed.connect(_on_settings_changed)


func _capture_live_settings() -> void:
	if is_instance_valid(AudioManager):
		settings["music_volume"] = AudioManager.music_volume
		settings["sfx_volume"] = AudioManager.sfx_volume
	if is_instance_valid(GameConfig):
		settings["vibration_intensity"] = GameConfig.vibration_intensity
		settings["fullscreen"] = GameConfig.is_fullscreen()
		settings["show_fps_counter"] = GameConfig.show_fps_counter
		settings["round_duration_sec"] = GameConfig.round_duration_sec
		settings["match_format"] = "2v2" if GameConfig.match_slot_count >= 4 else "1v1"
		settings["selected_arena_id"] = GameConfig.selected_arena_id
		if GameConfig.slots.size() > 0:
			settings["last_character_id"] = String(GameConfig.slots[0].get("character_id", "fugitivo_01"))


func _apply_loaded_settings() -> void:
	if is_instance_valid(AudioManager):
		AudioManager.music_volume = clampf(float(settings.get("music_volume", 0.75)), 0.0, 1.0)
		AudioManager.sfx_volume = clampf(float(settings.get("sfx_volume", 1.0)), 0.0, 1.0)
		if AudioManager.has_method("_apply_bus_volumes"):
			AudioManager.call("_apply_bus_volumes")
	if is_instance_valid(GameConfig):
		GameConfig.vibration_intensity = clampf(float(settings.get("vibration_intensity", 1.0)), 0.0, 1.0)
		GameConfig.set_fps_counter(bool(settings.get("show_fps_counter", false)), false)
		var saved_dur: float = float(settings.get("round_duration_sec", 180.0))
		if saved_dur >= 30.0 and saved_dur <= 600.0:
			GameConfig.round_duration_sec = saved_dur
		var saved_fmt: String = String(settings.get("match_format", "1v1"))
		if saved_fmt in ["1v1", "2v2"]:
			GameConfig.match_slot_count = 4 if saved_fmt == "2v2" else 2
		var saved_arena: String = String(settings.get("selected_arena_id", "fundicion"))
		if not saved_arena.is_empty():
			GameConfig.selected_arena_id = saved_arena
		var saved_char: String = String(settings.get("last_character_id", "fugitivo_01"))
		if GameConfig.slots.size() > 0 and not saved_char.is_empty():
			GameConfig.slots[0]["character_id"] = saved_char
		var want_fs: bool = bool(settings.get("fullscreen", true))
		if GameConfig.has_method("set_fullscreen") and not DisplayServer.get_name().to_lower().contains("headless"):
			GameConfig.call("set_fullscreen", want_fs)


func save_game(custom_path: String = SAVE_PATH) -> bool:
	_capture_live_settings()
	last_saved_iso = Time.get_datetime_string_from_system(false, true)
	var payload := {
		"schema_version": SCHEMA_VERSION,
		"game": "MechaPunk Insurrection",
		"last_saved_iso": last_saved_iso,
		"settings": settings.duplicate(true),
		"profile": profile.duplicate(true),
	}
	var json_str := JSON.stringify(payload, "\t")
	var file := FileAccess.open(custom_path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveManager: No se pudo abrir %s para escritura (err=%d)" % [custom_path, FileAccess.get_open_error()])
		if is_instance_valid(EventManager):
			EventManager.save_completed.emit(custom_path, false)
		return false
	file.store_string(json_str)
	file.flush()
	file.close()
	has_save_file = true
	if is_instance_valid(EventManager):
		EventManager.save_completed.emit(custom_path, true)
	return true


func load_game(custom_path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(custom_path):
		has_save_file = false
		_capture_live_settings()
		if is_instance_valid(EventManager):
			EventManager.load_completed.emit(custom_path, false)
		return false

	var file := FileAccess.open(custom_path, FileAccess.READ)
	if file == null:
		has_save_file = false
		if is_instance_valid(EventManager):
			EventManager.load_completed.emit(custom_path, false)
		return false

	var raw_text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("SaveManager: Archivo de guardado corrupto en %s, restaurando valores base." % custom_path)
		has_save_file = false
		if is_instance_valid(EventManager):
			EventManager.load_completed.emit(custom_path, false)
		return false

	var data: Dictionary = parsed
	last_saved_iso = String(data.get("last_saved_iso", ""))
	if data.has("settings") and typeof(data["settings"]) == TYPE_DICTIONARY:
		for k in (data["settings"] as Dictionary).keys():
			settings[k] = (data["settings"] as Dictionary)[k]
	if data.has("profile") and typeof(data["profile"]) == TYPE_DICTIONARY:
		for k in (data["profile"] as Dictionary).keys():
			profile[k] = (data["profile"] as Dictionary)[k]

	has_save_file = true
	_apply_loaded_settings()
	if is_instance_valid(EventManager):
		EventManager.load_completed.emit(custom_path, true)
		EventManager.profile_stats_updated.emit(profile.duplicate(true))
	return true


func reset_profile_stats(custom_path: String = SAVE_PATH) -> bool:
	var saved_name := String(profile.get("pilot_name", "Piloto-01"))
	profile = {
		"pilot_name": saved_name,
		"matches_played": 0,
		"wins_rebeldes": 0,
		"wins_guardias": 0,
		"total_kos": 0,
		"total_hits_landed": 0,
		"total_heavy_hits": 0,
		"keycards_captured": 0,
		"current_win_streak": 0,
		"best_win_streak": 0,
		"last_winner_team": "",
		"last_arena_played": String(settings.get("selected_arena_id", "fundicion")),
		"arena_play_counts": {},
	}
	var ok := save_game(custom_path)
	if is_instance_valid(EventManager):
		EventManager.profile_stats_updated.emit(profile.duplicate(true))
	return ok


func get_favorite_arena_id() -> String:
	var counts: Dictionary = profile.get("arena_play_counts", {})
	var best_id := String(profile.get("last_arena_played", "fundicion"))
	var best_count := -1
	for k in counts.keys():
		var c := int(counts[k])
		if c > best_count:
			best_count = c
			best_id = String(k)
	return best_id


func get_absolute_save_path() -> String:
	return ProjectSettings.globalize_path(SAVE_PATH)


func get_profile_summary_lines() -> Array[String]:
	var fav_id := get_favorite_arena_id()
	var fav_name := fav_id.to_upper()
	if is_instance_valid(GameConfig):
		fav_name = String(GameConfig.get_arena(fav_id).get("name", fav_id.to_upper()))
	var last_win := String(profile.get("last_winner_team", ""))
	var last_win_label := "Ninguna"
	if last_win == "fugitives":
		last_win_label = "REBELDES"
	elif last_win == "security":
		last_win_label = "GUARDIAS"

	return [
		"PILOTO: %s   |   PARTIDAS: %d" % [String(profile.get("pilot_name", "Piloto-01")), int(profile.get("matches_played", 0))],
		"VICTORIAS REBELDES: %d   |   VICTORIAS GUARDIAS: %d" % [int(profile.get("wins_rebeldes", 0)), int(profile.get("wins_guardias", 0))],
		"KOs TOTALES: %d   |   GOLPES CONECTADOS: %d (%d Pesados)" % [int(profile.get("total_kos", 0)), int(profile.get("total_hits_landed", 0)), int(profile.get("total_heavy_hits", 0))],
		"TARJETAS CAPTURADAS: %d   |   MEJOR RACHA: %d" % [int(profile.get("keycards_captured", 0)), int(profile.get("best_win_streak", 0))],
		"ÚLTIMO GANADOR: %s   |   ARENA FAVORITA: %s" % [last_win_label, fav_name],
		"ÚLTIMO GUARDADO: %s" % (last_saved_iso if not last_saved_iso.is_empty() else "Sin guardar aún"),
		"ARCHIVO: %s" % SAVE_PATH,
	]


# =============================================================================
# SUSCRIPTORES DESACOPLADOS A EVENTMANAGER
# =============================================================================

func _on_fighter_hit(_attacker: Node, _target: Node, _damage_pct: float, is_heavy: bool, _charge_ratio: float, _world_pos: Vector3) -> void:
	profile["total_hits_landed"] = int(profile.get("total_hits_landed", 0)) + 1
	if is_heavy:
		profile["total_heavy_hits"] = int(profile.get("total_heavy_hits", 0)) + 1


func _on_fighter_ko(_fighter: Node, _world_pos: Vector3) -> void:
	profile["total_kos"] = int(profile.get("total_kos", 0)) + 1


func _on_keycard_carrier_changed(new_carrier: Node, _team_id: String) -> void:
	if new_carrier != null:
		profile["keycards_captured"] = int(profile.get("keycards_captured", 0)) + 1


func _on_round_finished(winner_team: String, arena_id: String, _elapsed_sec: float) -> void:
	profile["matches_played"] = int(profile.get("matches_played", 0)) + 1
	profile["last_winner_team"] = winner_team
	profile["last_arena_played"] = arena_id
	if winner_team == "fugitives":
		profile["wins_rebeldes"] = int(profile.get("wins_rebeldes", 0)) + 1
	else:
		profile["wins_guardias"] = int(profile.get("wins_guardias", 0)) + 1

	var counts: Dictionary = profile.get("arena_play_counts", {})
	counts[arena_id] = int(counts.get(arena_id, 0)) + 1
	profile["arena_play_counts"] = counts

	# Racha del jugador principal (slot 0)
	var p1_won := false
	if is_instance_valid(GameConfig) and GameConfig.slots.size() > 0:
		var p1_char := GameConfig.get_character(String(GameConfig.slots[0].get("character_id", "fugitivo_01")))
		p1_won = (String(p1_char.get("faction", "fugitives")) == winner_team)
	if p1_won:
		var streak := int(profile.get("current_win_streak", 0)) + 1
		profile["current_win_streak"] = streak
		profile["best_win_streak"] = maxi(int(profile.get("best_win_streak", 0)), streak)
	else:
		profile["current_win_streak"] = 0

	save_game()
	if is_instance_valid(EventManager):
		EventManager.profile_stats_updated.emit(profile.duplicate(true))


func _on_settings_changed(_setting_key: String, _new_value: Variant) -> void:
	save_game()

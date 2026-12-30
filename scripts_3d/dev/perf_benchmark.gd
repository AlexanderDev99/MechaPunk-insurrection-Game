extends Node
class_name PerfBenchmark

## Benchmark reproducible de rendimiento (P1 — MechaPunk Insurrection)
## Corre N segundos en 3 arenas representativas con 4 luchadores (2v2 IA) y armas activas.
## Registra FPS promedio/mínimo/1% low, tiempo de _physics_process/_process, nodos activos y draw calls.
## Imprime resumen en consola y guarda JSON en user://perf_benchmark_<timestamp>.json y user://perf_latest.json.
##
## Cómo ejecutar:
##   - Desde el Editor de Godot: abrir res://scenes_3d/dev/perf_benchmark.tscn y presionar F6.
##   - Desde CLI: godot --path . res://scenes_3d/dev/perf_benchmark.tscn

@export var seconds_per_arena: float = 15.0
@export var warmup_seconds: float = 1.5
@export var arena_ids: PackedStringArray = PackedStringArray(["fundicion", "barco", "tetris"])
@export var exit_when_done_if_headless: bool = true

var _arena_index: int = 0
var _phase: String = "idle" # "loading" | "wait_playing" | "warmup" | "sampling" | "done"
var _phase_elapsed: float = 0.0

var _fps_samples: PackedFloat32Array = PackedFloat32Array()
var _phys_ms_samples: PackedFloat32Array = PackedFloat32Array()
var _proc_ms_samples: PackedFloat32Array = PackedFloat32Array()
var _node_count_samples: PackedInt32Array = PackedInt32Array()
var _draw_call_samples: PackedInt32Array = PackedInt32Array()

var _results: Array[Dictionary] = []
var _saved_state: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Si se ejecutó como escena principal (F6), reparentar al root para sobrevivir change_scene_to_file()
	if get_parent() != get_tree().root:
		call_deferred("_reparent_and_start")
	else:
		call_deferred("_start_benchmark")


func _reparent_and_start() -> void:
	var root := get_tree().root
	if get_parent() != root:
		reparent(root)
	_start_benchmark()


func _start_benchmark() -> void:
	_saved_state = {
		"game_mode": GameConfig.game_mode,
		"match_slot_count": GameConfig.match_slot_count,
		"weapons_enabled": GameConfig.weapons_enabled,
		"ai_enabled": GameConfig.ai_enabled,
		"round_duration_sec": GameConfig.round_duration_sec,
		"selected_arena_id": GameConfig.selected_arena_id,
	}

	GameConfig.enter_vs_ai_mode()
	GameConfig.set_match_format(4)
	GameConfig.weapons_enabled = true
	GameConfig.ai_enabled = true
	GameConfig.round_duration_sec = maxf(180.0, seconds_per_arena + 30.0)
	GameConfig.vs_intro_active = false

	# Poner los 4 slots como IA para que el combate 2v2 sea 100% autónomo y reproducible
	for i in range(4):
		GameConfig.slots[i]["device_type"] = "ai"
		GameConfig.slots[i]["joypad_id"] = -1
		GameConfig.slots[i]["picked"] = true
	GameConfig.slots[0]["character_id"] = "fugitivo_01"
	GameConfig.slots[1]["character_id"] = "centinela_01"
	GameConfig.slots[2]["character_id"] = "fugitivo_02"
	GameConfig.slots[3]["character_id"] = "centinela_02"
	GameConfig.ensure_balanced_match_teams()

	print("=================================================================")
	print("[PerfBenchmark] Iniciando benchmark (%d arenas x %.1fs, 4 IA, armas ON)" % [arena_ids.size(), seconds_per_arena])
	print("=================================================================")

	# change_scene_to_file() libera current_scene; si el benchmark ES la escena
	# actual (F6/CLI), desacoplarlo primero para que no se auto-libere.
	if get_tree().current_scene == self:
		get_tree().current_scene = null

	_arena_index = 0
	_results.clear()
	_load_next_arena()


func _load_next_arena() -> void:
	if _arena_index >= arena_ids.size():
		_finish_benchmark()
		return

	var aid: String = arena_ids[_arena_index]
	var cfg: Dictionary = GameConfig.get_arena(aid)
	var scene_path: String = String(cfg.get("scene_path", ""))
	if scene_path.is_empty():
		push_warning("[PerfBenchmark] Arena sin scene_path: %s" % aid)
		_arena_index += 1
		_load_next_arena()
		return

	GameConfig.selected_arena_id = aid
	GameConfig.vs_intro_active = false
	_clear_samples()
	_phase = "loading"
	_phase_elapsed = 0.0

	print("[PerfBenchmark] Cargando arena %d/%d: %s (%s)..." % [_arena_index + 1, arena_ids.size(), aid, scene_path])
	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("[PerfBenchmark] Error cargando %s (err=%d)" % [scene_path, err])
		_arena_index += 1
		_load_next_arena()


func _clear_samples() -> void:
	_fps_samples.clear()
	_phys_ms_samples.clear()
	_proc_ms_samples.clear()
	_node_count_samples.clear()
	_draw_call_samples.clear()


func _process(delta: float) -> void:
	if _phase == "idle" or _phase == "done":
		return

	_phase_elapsed += delta

	match _phase:
		"loading":
			if _phase_elapsed >= 0.35 and get_tree().current_scene != null:
				_phase = "wait_playing"
				_phase_elapsed = 0.0
		"wait_playing":
			var cur := get_tree().current_scene
			var arena_phase: int = int(cur.get("phase")) if cur and cur.get("phase") != null else 1
			# Esperar a que termine DEPLOY (phase == 0) o timeout de 5s
			if arena_phase != 0 or _phase_elapsed >= 5.0:
				_phase = "warmup"
				_phase_elapsed = 0.0
		"warmup":
			if _phase_elapsed >= warmup_seconds:
				_clear_samples()
				_phase = "sampling"
				_phase_elapsed = 0.0
		"sampling":
			_record_frame_sample()
			if _phase_elapsed >= seconds_per_arena:
				_finalize_current_arena()
				_arena_index += 1
				_load_next_arena()


func _record_frame_sample() -> void:
	var fps: float = Performance.get_monitor(Performance.TIME_FPS)
	var phys_ms: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var proc_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

	_fps_samples.append(fps)
	_phys_ms_samples.append(phys_ms)
	_proc_ms_samples.append(proc_ms)
	_node_count_samples.append(nodes)
	_draw_call_samples.append(draw_calls)


func _finalize_current_arena() -> void:
	var aid: String = arena_ids[_arena_index]
	var n: int = _fps_samples.size()
	if n == 0:
		return

	var fps_sum: float = 0.0
	var fps_min: float = 99999.0
	var sorted_fps: Array[float] = []
	sorted_fps.resize(n)
	for i in range(n):
		var v: float = _fps_samples[i]
		fps_sum += v
		fps_min = minf(fps_min, v)
		sorted_fps[i] = v
	sorted_fps.sort()
	var p1_idx: int = clampi(int(floorf(float(n) * 0.01)), 0, n - 1)
	var fps_p1_low: float = sorted_fps[p1_idx]

	var phys_sum: float = 0.0
	var phys_max: float = 0.0
	var proc_sum: float = 0.0
	for i in range(n):
		phys_sum += _phys_ms_samples[i]
		phys_max = maxf(phys_max, _phys_ms_samples[i])
		proc_sum += _proc_ms_samples[i]

	var nodes_sum: int = 0
	var nodes_max: int = 0
	var dc_sum: int = 0
	var dc_max: int = 0
	for i in range(n):
		nodes_sum += _node_count_samples[i]
		nodes_max = maxi(nodes_max, _node_count_samples[i])
		dc_sum += _draw_call_samples[i]
		dc_max = maxi(dc_max, _draw_call_samples[i])

	var entry: Dictionary = {
		"arena_id": aid,
		"samples": n,
		"duration_sec": snappedf(_phase_elapsed, 0.01),
		"fps_avg": snappedf(fps_sum / float(n), 0.1),
		"fps_min": snappedf(fps_min, 0.1),
		"fps_p1_low": snappedf(fps_p1_low, 0.1),
		"physics_ms_avg": snappedf(phys_sum / float(n), 0.01),
		"physics_ms_max": snappedf(phys_max, 0.01),
		"process_ms_avg": snappedf(proc_sum / float(n), 0.01),
		"nodes_avg": int(roundf(float(nodes_sum) / float(n))),
		"nodes_max": nodes_max,
		"draw_calls_avg": int(roundf(float(dc_sum) / float(n))),
		"draw_calls_max": dc_max,
	}
	_results.append(entry)

	print("[PerfBenchmark] %-10s | FPS avg: %5.1f min: %5.1f 1%%: %5.1f | phys: %5.2fms (max %5.2fms) | nodes: %d (max %d) | draws: %d (max %d)" % [
		aid,
		entry["fps_avg"],
		entry["fps_min"],
		entry["fps_p1_low"],
		entry["physics_ms_avg"],
		entry["physics_ms_max"],
		entry["nodes_avg"],
		entry["nodes_max"],
		entry["draw_calls_avg"],
		entry["draw_calls_max"],
	])


func _finish_benchmark() -> void:
	_phase = "done"

	var payload: Dictionary = {
		"timestamp_iso": Time.get_datetime_string_from_system(false, true),
		"engine_version": Engine.get_version_info().get("string", ""),
		"renderer": RenderingServer.get_current_rendering_method(),
		"seconds_per_arena": seconds_per_arena,
		"fighters": 4,
		"weapons_enabled": true,
		"arenas": _results,
	}

	var ts_safe: String = String(payload["timestamp_iso"]).replace(":", "-").replace("T", "_")
	var out_path: String = "user://perf_benchmark_%s.json" % ts_safe
	var latest_path: String = "user://perf_latest.json"
	var json_str: String = JSON.stringify(payload, "\t")

	for path in [out_path, latest_path]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_string(json_str)
			f.close()

	print("=================================================================")
	print("[PerfBenchmark] COMPLETADO. Guardado en:")
	print("  - %s" % ProjectSettings.globalize_path(out_path))
	print("  - %s" % ProjectSettings.globalize_path(latest_path))
	print("=================================================================")

	# Restaurar estado previo de GameConfig
	GameConfig.weapons_enabled = bool(_saved_state.get("weapons_enabled", true))
	GameConfig.ai_enabled = bool(_saved_state.get("ai_enabled", true))
	GameConfig.round_duration_sec = float(_saved_state.get("round_duration_sec", 180.0))
	GameConfig.selected_arena_id = String(_saved_state.get("selected_arena_id", "fundicion"))
	if String(_saved_state.get("game_mode", "vs_ai")) == "local":
		GameConfig.enter_local_mode()
	else:
		GameConfig.enter_vs_ai_mode()
	GameConfig.set_match_format(int(_saved_state.get("match_slot_count", 2)))

	if exit_when_done_if_headless and DisplayServer.get_name() == "headless":
		get_tree().quit(0)
	else:
		get_tree().change_scene_to_file("res://scenes_3d/menus/main_menu.tscn")
		queue_free()

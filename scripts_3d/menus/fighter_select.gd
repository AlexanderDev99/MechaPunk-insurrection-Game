extends Control

## Paso 2 — SELECCIÓN DE LUCHADORES ESTILO BRAWLHALLA MEJORADA (MECHA ESCAPE)
## - Dock superior táctico con tarjetas biseladas (Equipo Azul: 3 Fugitivos | [?] Azar | Equipo Rojo: 3 Seguridad)
## - Iluminación ambiental lateral Azul vs Rojo + fondo panorámico del escenario elegido
## - Pedestales holográficos 3D-estilizados con sprites EN VIVO sin tintar y animación de combate al seleccionar
## - Soporta 1v1 y 2v2, teclado/ratón y múltiples mandos con hot-plug en tiempo real

const SELECT_TIME_LIMIT: float = 45.0
const MAP_CAROUSEL_SCRIPT: GDScript = preload("res://scripts_3d/menus/map_carousel_overlay.gd")
const TEX_BTN_STEEL: Texture2D = preload("res://assets/ui/pixel/ui_btn_steel.png")
const TEX_BTN_GOLD: Texture2D = preload("res://assets/ui/pixel/ui_btn_gold.png")

const ROSTER_ORDER: Array[String] = [
	"fugitivo_01",
	"fugitivo_02",
	"fugitivo_03",
	"random",
	"centinela_01",
	"centinela_02",
	"centinela_03",
]

const ROLE_BADGES: Dictionary = {
	"fugitivo_01": "EQUILIBRADO",
	"fugitivo_02": "ASALTO PESADO",
	"fugitivo_03": "ÁGIL VELOZ",
	"centinela_01": "GUARDIA TÁCTICA",
	"centinela_02": "CAZADOR VELOZ",
	"centinela_03": "BLINDAJE TOTAL",
}

@onready var bg_tex: TextureRect = $BgTex
@onready var back_btn: Button = $MainMargin/VBox/Header/BackBtn
@onready var title_lbl: Label = $MainMargin/VBox/Header/TitleLbl
@onready var stage_pill: Button = $MainMargin/VBox/Header/StagePill
@onready var btn_1v1: Button = $MainMargin/VBox/Header/Btn1v1
@onready var btn_2v2: Button = $MainMargin/VBox/Header/Btn2v2
@onready var timer_lbl: Label = $MainMargin/VBox/Header/TimerBox/TimerLbl

@onready var fug_count_lbl: Label = $MainMargin/VBox/RosterWrap/FactionHeaders/FugBanner/FugHeader/CountLbl
@onready var sec_count_lbl: Label = $MainMargin/VBox/RosterWrap/FactionHeaders/SecBanner/SecHeader/CountLbl
@onready var roster_grid: HBoxContainer = $MainMargin/VBox/RosterWrap/RosterGrid

@onready var status_bar: PanelContainer = $MainMargin/VBox/MidAtmosphere/StatusBar
@onready var summary_lbl: Label = $MainMargin/VBox/MidAtmosphere/StatusBar/HBox/SummaryLbl
@onready var status_msg: Label = $MainMargin/VBox/MidAtmosphere/StatusBar/HBox/StatusMsg
@onready var slots_row: HBoxContainer = $MainMargin/VBox/SlotsRow
@onready var ready_banner_btn: Button = $ReadyBannerBtn

var _backdrop_fx: Control = null
var _tile_buttons: Dictionary = {}       # entry_id -> Button
var _tile_coin_rows: Dictionary = {}     # entry_id -> HBoxContainer
var _tile_lock_overlays: Dictionary = {} # entry_id -> ColorRect
var _tile_top_bars: Dictionary = {}      # entry_id -> ColorRect
var _tile_shake_tweens: Dictionary = {}  # entry_id -> Tween
var _pedestals: Array[BrawlhallaPedestal] = []
var _last_pedestal_count: int = -1

var _slot_cursor: Dictionary = {}        # slot_idx -> index in ROSTER_ORDER
var _joy_nav_cooldown: Dictionary = {}
var _select_timer: float = SELECT_TIME_LIMIT
var _last_tick_sec: int = -1
var _launching: bool = false
var _banner_was_visible: bool = false
var _warn_override_timer: float = 0.0
var _warn_tween: Tween = null
var _bg_time: float = 0.0


class TacticalSelectBackdrop extends Control:
	var anim_t: float = 0.0

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 100.0 or h < 100.0:
			return

		var pulse: float = 0.5 + 0.5 * sin(anim_t * 2.0)
		var blue_a: float = 0.16 + 0.04 * pulse
		var red_a: float = 0.16 + 0.04 * (1.0 - pulse)

		# Resplandor lateral estilo portada MechaPunk: Cian-Azul (izquierda) y Carmesí-Magenta (derecha)
		draw_polygon(
			PackedVector2Array([Vector2(0, 0), Vector2(w * 0.36, 0), Vector2(w * 0.24, h), Vector2(0, h)]),
			PackedColorArray([
				Color(0.0, 0.86, 1.0, blue_a),
				Color(0.0, 0.86, 1.0, 0.0),
				Color(0.0, 0.86, 1.0, 0.0),
				Color(0.04, 0.42, 1.0, blue_a * 0.90),
			])
		)
		draw_polygon(
			PackedVector2Array([Vector2(w * 0.64, 0), Vector2(w, 0), Vector2(w, h), Vector2(w * 0.76, h)]),
			PackedColorArray([
				Color(1.0, 0.10, 0.38, 0.0),
				Color(1.0, 0.10, 0.38, red_a),
				Color(0.84, 0.04, 0.32, red_a * 0.90),
				Color(1.0, 0.10, 0.38, 0.0),
			])
		)

		# Barra superior tinta negra + láser Cian -> Magenta
		var c_ink := Color(0.025, 0.018, 0.06, 0.96)
		var c_cyan := Color(0.0, 0.94, 1.0, 0.88)
		var c_mag := Color(1.0, 0.10, 0.40, 0.88)
		var c_yel := Color(1.0, 0.74, 0.0, 1.0)
		draw_rect(Rect2(0.0, 0.0, w, 5.0), c_ink)
		draw_rect(Rect2(0.0, 3.0, w * 0.5, 2.5), c_cyan)
		draw_rect(Rect2(w * 0.5, 3.0, w * 0.5, 2.5), c_mag)

		# Líneas tácticas horizontales separando el dock del roster y el escenario de pedestales
		var line_y: float = 216.0
		draw_line(Vector2(24.0, line_y), Vector2(w * 0.44, line_y), Color(0.0, 0.92, 1.0, 0.48), 2.0)
		draw_line(Vector2(w * 0.56, line_y), Vector2(w - 24.0, line_y), Color(1.0, 0.12, 0.42, 0.48), 2.0)

		# Franja industrial de advertencia amarillo/negro en la parte inferior
		var rail_h: float = 6.0
		var rail_y: float = h - rail_h
		draw_rect(Rect2(0.0, rail_y - 2.0, w, rail_h + 2.0), c_ink)
		var step: float = 28.0
		var scroll_x: float = fmod(anim_t * 14.0, step)
		var x_pos: float = -step + scroll_x
		while x_pos < w + step:
			draw_polygon(
				PackedVector2Array([
					Vector2(x_pos, h),
					Vector2(x_pos + 13.0, h),
					Vector2(x_pos + 20.0, rail_y),
					Vector2(x_pos + 7.0, rail_y),
				]),
				PackedColorArray([c_yel, c_yel, c_yel, c_yel])
			)
			x_pos += step

		# Escuadras HUD estilo cómic-tinta en las 4 esquinas exteriores
		draw_polyline(PackedVector2Array([Vector2(10, 38), Vector2(10, 8), Vector2(44, 8)]), c_cyan, 2.5)
		draw_polyline(PackedVector2Array([Vector2(10, h - 42), Vector2(10, h - 12), Vector2(44, h - 12)]), c_cyan, 2.5)
		draw_polyline(PackedVector2Array([Vector2(w - 44, 8), Vector2(w - 10, 8), Vector2(w - 10, 38)]), c_mag, 2.5)
		draw_polyline(PackedVector2Array([Vector2(w - 44, h - 12), Vector2(w - 10, h - 12), Vector2(w - 10, h - 42)]), c_mag, 2.5)


func _ready() -> void:
	GameConfig.in_match = false

	_backdrop_fx = TacticalSelectBackdrop.new()
	_backdrop_fx.name = "TacticalSelectBackdrop"
	_backdrop_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop_fx)
	move_child(_backdrop_fx, $MainMargin.get_index())

	back_btn.pressed.connect(_go_back_to_stage)
	stage_pill.pressed.connect(_go_back_to_stage)
	ready_banner_btn.pressed.connect(func() -> void: _launch_match(false))

	btn_1v1.pressed.connect(func() -> void: _change_format(2))
	btn_2v2.pressed.connect(func() -> void: _change_format(4))

	GameConfig.slots_changed.connect(_refresh_all)
	GameConfig.devices_changed.connect(func(_m: String) -> void: _refresh_all())

	var mode_txt: String = "VS IA" if GameConfig.game_mode == "vs_ai" else "MULTIJUGADOR LOCAL"
	title_lbl.text = "MECHAPUNK INSURRECTION — %s" % mode_txt

	_apply_stage_backdrop()
	_init_cursors()
	_build_roster_tiles()
	_refresh_stage_pill()
	_refresh_all()
	_update_timer_ui()
	AudioManager.play_music("select", 0.65)
	AudioManager.attach_ui_sounds(self, [back_btn])


func _apply_stage_backdrop() -> void:
	var bg_path: String = "res://assets/ui/portada_mechapunk.png"
	var use_smooth: bool = true
	if GameConfig.selected_stage_choice != "random":
		var ar: Dictionary = GameConfig.get_arena(GameConfig.selected_stage_choice)
		var p: String = String(ar.get("preview_path", ""))
		if p != "":
			bg_path = p
			use_smooth = false
	var tex := load(bg_path) as Texture2D
	if tex and bg_tex:
		bg_tex.texture = tex
		bg_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if use_smooth else CanvasItem.TEXTURE_FILTER_NEAREST


func _init_cursors() -> void:
	var default_indices: Array[int] = [0, 4, 1, 5]
	for i in range(GameConfig.slots.size()):
		_slot_cursor[i] = default_indices[i % default_indices.size()]


func _find_roster_index(entry_id: String) -> int:
	var idx: int = ROSTER_ORDER.find(entry_id)
	return idx if idx >= 0 else 0


func _refresh_stage_pill() -> void:
	if GameConfig.selected_stage_choice == "random":
		stage_pill.text = "[?] MAPA ALEATORIO"
	else:
		var ar: Dictionary = GameConfig.get_arena(GameConfig.selected_stage_choice)
		stage_pill.text = "★ %s" % String(ar["name"])


func _change_format(count: int) -> void:
	if _launching:
		return
	_select_timer = SELECT_TIME_LIMIT
	_last_tick_sec = -1
	GameConfig.set_match_format(count)


func _go_back_to_stage() -> void:
	if _launching:
		return
	get_tree().change_scene_to_file("res://scenes_3d/menus/stage_select.tscn")


func _get_keyboard_slot() -> int:
	for s in GameConfig.get_active_slots():
		var dt := String(s["device_type"])
		if dt == "keyboard" or dt == "any":
			return int(s["slot"])
	if GameConfig.game_mode == "vs_ai" and not GameConfig.get_active_slots().is_empty():
		return int(GameConfig.get_active_slots()[0]["slot"])
	return -1


func _get_slot_for_joypad(pad_id: int) -> int:
	for s in GameConfig.get_active_slots():
		var dt := String(s["device_type"])
		if dt == "any":
			return int(s["slot"])
		if dt == "joypad" and int(s["joypad_id"]) == pad_id:
			return int(s["slot"])
	return -1


func _count_active_humans() -> int:
	var n: int = 0
	for s in GameConfig.get_active_slots():
		var dt: String = String(s["device_type"])
		if dt == "keyboard" or dt == "joypad" or dt == "any":
			n += 1
	return n


func _first_unpicked_human_slot() -> int:
	for s in GameConfig.get_active_slots():
		var dt: String = String(s["device_type"])
		if (dt == "keyboard" or dt == "joypad" or dt == "any") and not bool(s.get("picked", false)):
			return int(s["slot"])
	return -1


func _resolve_keyboard_slot() -> int:
	var kb: int = _get_keyboard_slot()
	if kb != -1:
		return kb
	if _count_active_humans() == 1:
		return _first_unpicked_human_slot()
	return -1


func _resolve_joypad_slot(pad_id: int) -> int:
	var j: int = _get_slot_for_joypad(pad_id)
	if j != -1:
		return j
	if _count_active_humans() == 1:
		return _first_unpicked_human_slot()
	return -1


func _process(delta: float) -> void:
	_bg_time += delta
	if bg_tex:
		var sc: float = 1.04 + 0.015 * sin(_bg_time * 0.32)
		bg_tex.pivot_offset = bg_tex.size * 0.5
		bg_tex.scale = Vector2(sc, sc)
	if is_instance_valid(_backdrop_fx):
		_backdrop_fx.set("anim_t", _bg_time)
		_backdrop_fx.queue_redraw()

	if _launching:
		return

	if _warn_override_timer > 0.0:
		_warn_override_timer -= delta
		if _warn_override_timer <= 0.0:
			_refresh_all()

	var val: Dictionary = GameConfig.get_team_validation()
	if bool(val["enough_players"]):
		_select_timer = maxf(0.0, _select_timer - delta)
		_update_timer_ui()
		var sec_left: int = ceili(_select_timer)
		if sec_left <= 5 and sec_left > 0 and sec_left != _last_tick_sec:
			_last_tick_sec = sec_left
			AudioManager.play_sfx("countdown_tick", -3.0, 0.0)
		if _select_timer <= 0.0:
			_launch_match(true)
			return
	else:
		_select_timer = SELECT_TIME_LIMIT
		_last_tick_sec = -1
		timer_lbl.text = "ESPERA"
		timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.62, 0.26, 1.0))

	for pad_id in Input.get_connected_joypads():
		var cd: float = float(_joy_nav_cooldown.get(pad_id, 0.0))
		if cd > 0.0:
			_joy_nav_cooldown[pad_id] = maxf(0.0, cd - delta)
			continue
		var slot_idx: int = _resolve_joypad_slot(pad_id)
		if slot_idx == -1 or bool(GameConfig.slots[slot_idx].get("picked", false)):
			continue
		var ax: float = Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_X)
		if absf(ax) > 0.55:
			_joy_nav_cooldown[pad_id] = 0.19
			_move_slot_cursor(slot_idx, 1 if ax > 0.0 else -1)


func _update_timer_ui() -> void:
	var secs: int = ceili(_select_timer)
	timer_lbl.text = "%02d:%02d" % [secs / 60, secs % 60]
	if secs <= 5:
		timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.28, 0.3, 1.0))
	elif secs <= 15:
		timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.22, 1.0))
	else:
		timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3, 1.0))


func _move_slot_cursor(slot_idx: int, step: int) -> void:
	if slot_idx < 0 or slot_idx >= GameConfig.slots.size():
		return
	var cur: int = int(_slot_cursor.get(slot_idx, 0))
	var nxt: int = (cur + step + ROSTER_ORDER.size()) % ROSTER_ORDER.size()
	_slot_cursor[slot_idx] = nxt
	AudioManager.play_sfx("ui_move", -5.0, 0.04)
	_refresh_all()


func _resolve_random_character_for_slot(slot_idx: int) -> String:
	var valid_ids: Array[String] = []
	for c in GameConfig.CHARACTERS:
		var cid: String = String(c["id"])
		if bool(GameConfig.can_slot_pick_character(slot_idx, cid)["ok"]):
			valid_ids.append(cid)
	if valid_ids.is_empty():
		return String(GameConfig.CHARACTERS[0]["id"])
	return valid_ids[randi() % valid_ids.size()]


func _try_drop_token(slot_idx: int, entry_id: String) -> bool:
	var active: Array[Dictionary] = GameConfig.get_active_slots()
	if slot_idx < 0 or slot_idx >= active.size():
		return false

	var cid: String = entry_id
	if entry_id == "random":
		cid = _resolve_random_character_for_slot(slot_idx)

	var check: Dictionary = GameConfig.can_slot_pick_character(slot_idx, cid)
	if not bool(check["ok"]):
		GameConfig.vibrate_slot(slot_idx, 0.55, 0.40, 0.14)
		_shake_character_tile(entry_id, String(check["message"]))
		return false

	var prev_ai_ids: Dictionary = {}
	if GameConfig.game_mode == "vs_ai":
		for k in range(1, active.size()):
			prev_ai_ids[k] = String(active[k]["character_id"])

	active[slot_idx]["character_id"] = cid
	active[slot_idx]["picked"] = true
	_slot_cursor[slot_idx] = _find_roster_index(cid)
	if GameConfig.game_mode == "vs_ai":
		GameConfig.sync_vs_ai_bots()

	AudioManager.play_sfx("ui_accept", -2.0, 0.03)
	GameConfig.vibrate_slot(slot_idx, 0.88, 0.76, 0.22)
	_warn_override_timer = 0.0
	_refresh_all()

	if slot_idx >= 0 and slot_idx < _pedestals.size() and is_instance_valid(_pedestals[slot_idx]):
		_pedestals[slot_idx].play_lock_in_animation()

	if GameConfig.game_mode == "vs_ai":
		for k in range(1, mini(active.size(), _pedestals.size())):
			var ped: BrawlhallaPedestal = _pedestals[k]
			if is_instance_valid(ped) and String(active[k]["character_id"]) != String(prev_ai_ids.get(k, "")):
				var delay: float = 0.12 * float(k)
				get_tree().create_timer(delay).timeout.connect(func() -> void:
					if is_instance_valid(ped) and not _launching:
						ped.play_lock_in_animation()
				)
	return true


func _pick_up_token(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= GameConfig.slots.size():
		return
	GameConfig.slots[slot_idx]["picked"] = false
	_slot_cursor[slot_idx] = _find_roster_index(String(GameConfig.slots[slot_idx]["character_id"]))
	AudioManager.play_sfx("ui_cancel", -3.0, 0.03)
	_refresh_all()


func _input(event: InputEvent) -> void:
	if _launching or event.is_echo():
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var kb_slot: int = _resolve_keyboard_slot()
		if kb_slot != -1 and bool(GameConfig.slots[kb_slot].get("picked", false)):
			_pick_up_token(kb_slot)
			get_viewport().set_input_as_handled()
			return

	if event is InputEventKey and event.pressed:
		var kb_slot: int = _resolve_keyboard_slot()
		match event.physical_keycode:
			KEY_ESCAPE, KEY_BACKSPACE:
				get_viewport().set_input_as_handled()
				if kb_slot != -1 and bool(GameConfig.slots[kb_slot].get("picked", false)):
					_pick_up_token(kb_slot)
				else:
					AudioManager.play_sfx("ui_cancel", -3.0, 0.03)
					_go_back_to_stage()
				return
			KEY_A, KEY_LEFT:
				if kb_slot != -1 and not bool(GameConfig.slots[kb_slot].get("picked", false)):
					_move_slot_cursor(kb_slot, -1)
					get_viewport().set_input_as_handled()
				return
			KEY_D, KEY_RIGHT:
				if kb_slot != -1 and not bool(GameConfig.slots[kb_slot].get("picked", false)):
					_move_slot_cursor(kb_slot, 1)
					get_viewport().set_input_as_handled()
				return
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				get_viewport().set_input_as_handled()
				if ready_banner_btn.visible:
					_launch_match(false)
				elif kb_slot != -1 and not bool(GameConfig.slots[kb_slot].get("picked", false)):
					var r_idx: int = int(_slot_cursor.get(kb_slot, 0))
					_try_drop_token(kb_slot, ROSTER_ORDER[r_idx])
				return

	if event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y:
			get_viewport().set_input_as_handled()
			return

	if event is InputEventJoypadButton and event.pressed:
		var pad_id: int = event.device
		var slot_idx: int = _resolve_joypad_slot(pad_id)
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT:
				get_viewport().set_input_as_handled()
				if slot_idx != -1 and not bool(GameConfig.slots[slot_idx].get("picked", false)):
					_move_slot_cursor(slot_idx, -1)
			JOY_BUTTON_DPAD_RIGHT:
				get_viewport().set_input_as_handled()
				if slot_idx != -1 and not bool(GameConfig.slots[slot_idx].get("picked", false)):
					_move_slot_cursor(slot_idx, 1)
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
				get_viewport().set_input_as_handled()
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
				AudioManager.play_sfx("ui_move", -4.0, 0.04)
				get_viewport().set_input_as_handled()
				var next_fmt: int = 4 if GameConfig.match_slot_count == 2 else 2
				_change_format(next_fmt)
			JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				if ready_banner_btn.visible:
					_launch_match(false)
				elif slot_idx != -1 and not bool(GameConfig.slots[slot_idx].get("picked", false)):
					var cur_idx: int = int(_slot_cursor.get(slot_idx, 0))
					_try_drop_token(slot_idx, ROSTER_ORDER[cur_idx])
			JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				if slot_idx != -1 and bool(GameConfig.slots[slot_idx].get("picked", false)):
					_pick_up_token(slot_idx)
				else:
					AudioManager.play_sfx("ui_cancel", -3.0, 0.03)
					_go_back_to_stage()
			JOY_BUTTON_START:
				get_viewport().set_input_as_handled()
				if ready_banner_btn.visible:
					_launch_match(false)
				else:
					var val: Dictionary = GameConfig.get_team_validation()
					_show_temp_warning(String(val["error_message"]))
					AudioManager.play_sfx("ui_cancel", -2.0, 0.03)


func _launch_match(from_timeout: bool) -> void:
	if _launching:
		return
	if not GameConfig.prepare_match_launch(from_timeout):
		AudioManager.play_sfx("ui_cancel", -1.5, 0.03)
		_show_temp_warning(String(GameConfig.get_team_validation()["error_message"]))
		return

	_launching = true
	ready_banner_btn.visible = false
	_refresh_all()

	var fv: Dictionary = GameConfig.get_team_validation()
	var mode_tag: String = "VS IA" if GameConfig.game_mode == "vs_ai" else "LOCAL"
	var summary := "%s — FUGITIVOS %d vs SEGURIDAD %d" % [mode_tag, int(fv["fugitives"]), int(fv["security"])]

	if GameConfig.selected_stage_choice == "random":
		var carousel: Control = MAP_CAROUSEL_SCRIPT.new()
		add_child(carousel)
		carousel.call("start_random_spin", summary)
	else:
		AudioManager.play_sfx("countdown_go", -1.0, 0.0)
		var ar: Dictionary = GameConfig.get_arena(GameConfig.selected_stage_choice)
		GameConfig.selected_arena_id = String(ar["id"])
		VsTransitionOverlay.launch_to_arena(get_tree(), ar)


func _show_temp_warning(msg: String) -> void:
	if msg == "":
		return
	_warn_override_timer = 2.4
	status_msg.text = "⚠ " + msg
	if _warn_tween and _warn_tween.is_valid():
		_warn_tween.kill()
	status_msg.modulate = Color(1.0, 0.25, 0.25, 1.0)
	_warn_tween = create_tween()
	_warn_tween.tween_property(status_msg, "modulate", Color(1.0, 0.85, 0.3, 1.0), 0.14)
	_warn_tween.tween_property(status_msg, "modulate", Color(1.0, 0.3, 0.3, 1.0), 0.14)
	_warn_tween.tween_property(status_msg, "modulate", Color(1.0, 0.68, 0.28, 1.0), 0.2)


func _shake_character_tile(entry_id: String, reason_msg: String = "") -> void:
	AudioManager.play_sfx("ui_cancel", -1.5, 0.04)
	if reason_msg != "":
		_show_temp_warning(reason_msg)
	if not _tile_buttons.has(entry_id):
		return
	var btn: Button = _tile_buttons[entry_id]
	if _tile_shake_tweens.has(entry_id):
		var old_tw: Tween = _tile_shake_tweens[entry_id]
		if old_tw and old_tw.is_valid():
			old_tw.kill()
	btn.position = Vector2.ZERO
	btn.modulate = Color(1.5, 0.38, 0.38, 1.0)
	var tw := create_tween()
	tw.tween_property(btn, "position:x", -8.0, 0.04)
	tw.tween_property(btn, "position:x", 8.0, 0.045)
	tw.tween_property(btn, "position:x", -6.0, 0.045)
	tw.tween_property(btn, "position:x", 6.0, 0.045)
	tw.tween_property(btn, "position:x", -3.0, 0.04)
	tw.tween_property(btn, "position:x", 0.0, 0.04)
	tw.parallel().tween_property(btn, "modulate", Color.WHITE, 0.24)
	_tile_shake_tweens[entry_id] = tw


func _build_roster_tiles() -> void:
	for ch in roster_grid.get_children():
		ch.queue_free()
	_tile_buttons.clear()
	_tile_coin_rows.clear()
	_tile_lock_overlays.clear()
	_tile_top_bars.clear()

	for i in range(ROSTER_ORDER.size()):
		var entry_id: String = ROSTER_ORDER[i]
		var is_random: bool = (entry_id == "random")

		if i == 3 or i == 4:
			var sep := ColorRect.new()
			sep.custom_minimum_size = Vector2(2, 92)
			sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sep.color = Color(0.95, 0.82, 0.28, 0.45)
			roster_grid.add_child(sep)

		var holder := Control.new()
		holder.custom_minimum_size = Vector2(120, 114)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		roster_grid.add_child(holder)

		var btn := Button.new()
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn.clip_contents = true
		btn.focus_mode = Control.FOCUS_NONE
		holder.add_child(btn)

		var accent_col: Color = Color(1.0, 0.84, 0.24, 1.0)
		var short_name: String = "ALEATORIO"
		var role_tag: String = "SORPRESA"
		var portrait_tex: Texture2D = null
		if not is_random:
			var c: Dictionary = GameConfig.get_character(entry_id)
			accent_col = GameConfig.get_faction_color(String(c["faction"]))
			short_name = String(c["name"])
			role_tag = String(ROLE_BADGES.get(entry_id, ""))
			portrait_tex = load(String(c["portrait"])) as Texture2D

		# Barra luminosa superior de equipo
		var top_bar := ColorRect.new()
		top_bar.anchor_left = 0.0
		top_bar.anchor_right = 1.0
		top_bar.anchor_top = 0.0
		top_bar.anchor_bottom = 0.0
		top_bar.offset_bottom = 3.0
		top_bar.color = Color(accent_col.r, accent_col.g, accent_col.b, 0.72)
		top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(top_bar)

		# Retrato grande pixel-art 100% sin tintar
		if is_random:
			var q_lbl := Label.new()
			q_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
			q_lbl.offset_bottom = -28.0
			q_lbl.text = "?"
			q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			q_lbl.add_theme_font_size_override("font_size", 42)
			q_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.34, 1.0))
			q_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
			q_lbl.add_theme_constant_override("outline_size", 5)
			q_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(q_lbl)
		else:
			var tex_rect := TextureRect.new()
			tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
			tex_rect.offset_left = 8.0
			tex_rect.offset_top = 5.0
			tex_rect.offset_right = -8.0
			tex_rect.offset_bottom = -30.0
			tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex_rect.texture = portrait_tex
			tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(tex_rect)

		var lock_ov := ColorRect.new()
		lock_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
		lock_ov.color = Color(0.02, 0.03, 0.06, 0.36)
		lock_ov.visible = false
		lock_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(lock_ov)

		# Placa inferior doble: rol táctico + nombre de unidad + franja de equipo
		var name_bg := ColorRect.new()
		name_bg.anchor_left = 0.0
		name_bg.anchor_right = 1.0
		name_bg.anchor_top = 1.0
		name_bg.anchor_bottom = 1.0
		name_bg.offset_top = -30.0
		name_bg.color = Color(0.025, 0.038, 0.068, 0.94)
		name_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(name_bg)

		var fac_line := ColorRect.new()
		fac_line.anchor_left = 0.0
		fac_line.anchor_right = 1.0
		fac_line.anchor_top = 1.0
		fac_line.anchor_bottom = 1.0
		fac_line.offset_top = -3.0
		fac_line.color = accent_col
		fac_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(fac_line)

		var role_lbl := Label.new()
		role_lbl.anchor_left = 0.0
		role_lbl.anchor_right = 1.0
		role_lbl.anchor_top = 1.0
		role_lbl.anchor_bottom = 1.0
		role_lbl.offset_left = 3.0
		role_lbl.offset_right = -3.0
		role_lbl.offset_top = -29.0
		role_lbl.offset_bottom = -16.0
		role_lbl.text = role_tag
		role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		role_lbl.clip_text = true
		role_lbl.add_theme_font_size_override("font_size", 7)
		role_lbl.add_theme_color_override("font_color", Color(accent_col.r, accent_col.g, accent_col.b, 0.92).lerp(Color.WHITE, 0.25))
		role_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(role_lbl)

		var name_lbl := Label.new()
		name_lbl.anchor_left = 0.0
		name_lbl.anchor_right = 1.0
		name_lbl.anchor_top = 1.0
		name_lbl.anchor_bottom = 1.0
		name_lbl.offset_left = 3.0
		name_lbl.offset_right = -3.0
		name_lbl.offset_top = -17.0
		name_lbl.offset_bottom = -3.0
		name_lbl.text = short_name
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.add_theme_font_size_override("font_size", 9)
		name_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 1.0))
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(name_lbl)

		var coin_row := HBoxContainer.new()
		coin_row.anchor_left = 0.0
		coin_row.anchor_right = 1.0
		coin_row.anchor_top = 0.0
		coin_row.anchor_bottom = 0.0
		coin_row.offset_left = 4.0
		coin_row.offset_right = -4.0
		coin_row.offset_top = 5.0
		coin_row.offset_bottom = 25.0
		coin_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		coin_row.add_theme_constant_override("separation", 3)
		coin_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(coin_row)

		btn.set_meta("_mecha_skip_pressed_sfx", true)
		btn.mouse_entered.connect(_on_tile_mouse_entered.bind(entry_id))
		btn.pressed.connect(_on_tile_clicked.bind(entry_id))

		_tile_buttons[entry_id] = btn
		_tile_coin_rows[entry_id] = coin_row
		_tile_lock_overlays[entry_id] = lock_ov
		_tile_top_bars[entry_id] = top_bar


func _ensure_pedestals(count: int) -> void:
	if _last_pedestal_count == count and _pedestals.size() == count:
		return
	_last_pedestal_count = count
	for ch in slots_row.get_children():
		slots_row.remove_child(ch)
		ch.queue_free()
	_pedestals.clear()

	slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slots_row.add_theme_constant_override("separation", 92 if count == 2 else 14)

	for i in range(count):
		var ped := BrawlhallaPedestal.new()
		if count == 2:
			ped.custom_minimum_size = Vector2(370, 0)
			ped.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		else:
			ped.custom_minimum_size = Vector2(0, 0)
			ped.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ped.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slots_row.add_child(ped)
		_pedestals.append(ped)


func _on_tile_mouse_entered(entry_id: String) -> void:
	if _launching:
		return
	var kb_slot: int = _resolve_keyboard_slot()
	if kb_slot != -1 and not bool(GameConfig.slots[kb_slot].get("picked", false)):
		var idx: int = _find_roster_index(entry_id)
		if int(_slot_cursor.get(kb_slot, -1)) != idx:
			_slot_cursor[kb_slot] = idx
			AudioManager.play_sfx("ui_move", -7.0, 0.04)
			_refresh_all()


func _on_tile_clicked(entry_id: String) -> void:
	if _launching:
		return
	var kb_slot: int = _resolve_keyboard_slot()
	if kb_slot == -1:
		return
	if bool(GameConfig.slots[kb_slot].get("picked", false)):
		if String(GameConfig.slots[kb_slot]["character_id"]) == entry_id:
			_pick_up_token(kb_slot)
			return
		_try_drop_token(kb_slot, entry_id)
		return
	_try_drop_token(kb_slot, entry_id)


func _make_player_badge(label_text: String, col: Color, is_placed: bool) -> PanelContainer:
	var coin := PanelContainer.new()
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	if is_placed:
		sb.bg_color = col
		sb.border_color = Color(1.0, 1.0, 1.0, 0.96)
	else:
		sb.bg_color = Color(0.03, 0.05, 0.09, 0.94)
		sb.border_color = col
	coin.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", Color.WHITE if is_placed else col)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	lbl.add_theme_constant_override("outline_size", 2 if is_placed else 1)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.add_child(lbl)
	return coin


func _update_faction_badge(lbl: Label, count: int, max_fac: int, base_col: Color) -> void:
	if count == 0:
		lbl.text = "0 JUG. (MIN 1)"
		lbl.add_theme_color_override("font_color", Color(1.0, 0.65, 0.25, 1.0))
	elif count >= max_fac:
		lbl.text = "%d JUG. ✓" % count
		lbl.add_theme_color_override("font_color", Color(0.28, 0.98, 0.6, 1.0))
	else:
		lbl.text = "%d JUG. ✓" % count
		lbl.add_theme_color_override("font_color", base_col)


func _refresh_all() -> void:
	var active: Array[Dictionary] = GameConfig.get_active_slots()
	var val: Dictionary = GameConfig.get_team_validation()
	var total: int = int(val["total_slots"])
	var max_fac: int = int(val["max_per_faction"])
	var humans: int = int(val["humans"])
	var ais: int = int(val["ais"])
	var fug: int = int(val["fugitives"])
	var sec: int = int(val["security"])
	var can_start: bool = bool(val["can_start"])

	_style_format_btn(btn_1v1, GameConfig.match_slot_count == 2)
	_style_format_btn(btn_2v2, GameConfig.match_slot_count == 4)

	_update_faction_badge(fug_count_lbl, fug, max_fac, Color(0.32, 0.74, 1.0, 1.0))
	_update_faction_badge(sec_count_lbl, sec, max_fac, Color(1.0, 0.36, 0.40, 1.0))

	if GameConfig.game_mode == "vs_ai":
		summary_lbl.text = "REAL: %d · IA: %d" % [humans, ais]
	else:
		summary_lbl.text = "JUGADORES: %d / %d" % [humans, total]

	if _warn_override_timer <= 0.0:
		if can_start:
			status_msg.text = "✓ FUGITIVOS %d vs SEGURIDAD %d — PULSA [A] / [START]" % [fug, sec]
			status_msg.modulate = Color(0.32, 0.98, 0.62, 1.0)
		else:
			status_msg.text = String(val["error_message"])
			status_msg.modulate = Color(1.0, 0.80, 0.30, 1.0)

	var show_banner: bool = can_start and not _launching
	ready_banner_btn.visible = show_banner
	status_bar.visible = not show_banner
	if show_banner:
		ready_banner_btn.text = "⚡ ¡LISTO PARA COMBATIR! (%d vs %d) — PULSA [A] / [START] ⚡" % [fug, sec]
		if not _banner_was_visible:
			AudioManager.play_sfx("keycard_pickup", -2.0, 0.0)
			ready_banner_btn.pivot_offset = ready_banner_btn.size * 0.5
			ready_banner_btn.scale = Vector2(1.0, 0.12)
			var tw := create_tween()
			tw.tween_property(ready_banner_btn, "scale:y", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_was_visible = show_banner

	# 1. Actualizar casillas superiores del roster
	for entry_id in ROSTER_ORDER:
		if not _tile_buttons.has(entry_id):
			continue
		var btn: Button = _tile_buttons[entry_id]
		var coin_row: HBoxContainer = _tile_coin_rows[entry_id]
		var lock_ov: ColorRect = _tile_lock_overlays[entry_id]
		var top_bar: ColorRect = _tile_top_bars[entry_id]
		for child in coin_row.get_children():
			child.queue_free()

		var r_idx: int = _find_roster_index(entry_id)
		var has_placed: bool = false
		var has_cursor: bool = false
		var highlight_col: Color = Color(0.28, 0.36, 0.48, 0.90)

		for i in range(active.size()):
			var s: Dictionary = active[i]
			var dt: String = String(s["device_type"])
			if dt == "empty":
				continue
			var tag: String = "IA" if dt == "ai" else String(s["tag"])
			var is_picked: bool = bool(s.get("picked", false))

			if is_picked:
				if entry_id != "random" and String(s["character_id"]) == entry_id:
					var pcol_p: Color = GameConfig.get_faction_color(String(GameConfig.get_character(entry_id)["faction"]))
					has_placed = true
					highlight_col = pcol_p
					coin_row.add_child(_make_player_badge(tag, pcol_p, true))
			else:
				if int(_slot_cursor.get(i, -1)) == r_idx:
					var pcol_h: Color = Color(1.0, 0.84, 0.24, 1.0) if entry_id == "random" else GameConfig.get_faction_color(String(GameConfig.get_character(entry_id)["faction"]))
					has_cursor = true
					if not has_placed:
						highlight_col = pcol_h
					coin_row.add_child(_make_player_badge(tag, pcol_h, false))

		lock_ov.visible = has_placed and GameConfig.game_mode == "local"

		var base_col: Color = Color(1.0, 0.84, 0.24, 1.0) if entry_id == "random" else GameConfig.get_faction_color(String(GameConfig.get_character(entry_id)["faction"]))
		top_bar.color = Color(1.0, 0.94, 0.45, 1.0) if has_cursor else (base_col if has_placed else Color(base_col.r, base_col.g, base_col.b, 0.65))

		var sb := StyleBoxFlat.new()
		if has_placed:
			sb.bg_color = Color(base_col.r * 0.24 + 0.04, base_col.g * 0.24 + 0.06, base_col.b * 0.26 + 0.10, 0.95)
			sb.border_width_left = 3
			sb.border_width_right = 3
			sb.border_width_top = 3
			sb.border_width_bottom = 3
			sb.border_color = highlight_col
		elif has_cursor:
			sb.bg_color = Color(base_col.r * 0.18 + 0.06, base_col.g * 0.18 + 0.08, base_col.b * 0.20 + 0.12, 0.95)
			sb.border_width_left = 3
			sb.border_width_right = 3
			sb.border_width_top = 3
			sb.border_width_bottom = 3
			sb.border_color = Color(1.0, 0.92, 0.34, 1.0)
		else:
			sb.bg_color = Color(0.045, 0.065, 0.105, 0.88)
			sb.border_width_left = 2
			sb.border_width_right = 2
			sb.border_width_top = 2
			sb.border_width_bottom = 2
			sb.border_color = Color(base_col.r * 0.45 + 0.14, base_col.g * 0.45 + 0.18, base_col.b * 0.45 + 0.26, 0.82)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)

	# 2. Actualizar los pedestales animados inferiores
	_ensure_pedestals(active.size())
	var half: int = active.size() / 2
	for i in range(active.size()):
		var s: Dictionary = active[i]
		var dt: String = String(s["device_type"])
		var is_picked: bool = bool(s.get("picked", false))
		var cur_entry: String = ROSTER_ORDER[int(_slot_cursor.get(i, 0))]
		var is_rnd_hover: bool = (not is_picked) and (cur_entry == "random") and (dt != "empty")
		var display_cid: String = String(s["character_id"]) if is_picked else ("" if is_rnd_hover else cur_entry)
		var pcol: Color = Color(0.56, 0.64, 0.74, 1.0)
		if dt != "empty":
			if display_cid.is_empty():
				pcol = Color(1.0, 0.84, 0.24, 1.0)
			else:
				pcol = GameConfig.get_faction_color(String(GameConfig.get_character(display_cid)["faction"]))
		var dev_lbl: String = "TECLADO"
		if dt == "joypad":
			var pid: int = int(s["joypad_id"])
			dev_lbl = "MANDO %d (%s)" % [pid + 1, GameConfig.get_short_joy_name(pid)]
		elif dt == "any":
			dev_lbl = "TECLADO + MANDO"
		elif dt == "ai":
			dev_lbl = "CPU IA"
		elif dt == "empty":
			dev_lbl = "LIBRE"

		var face_left: bool = (i >= half)
		_pedestals[i].update_state(
			i,
			String(s["tag"]),
			dt,
			dev_lbl,
			display_cid,
			is_picked,
			is_rnd_hover,
			face_left,
			pcol
		)


func _style_format_btn(btn: Button, selected: bool) -> void:
	var sb := StyleBoxTexture.new()
	sb.texture = TEX_BTN_GOLD if selected else TEX_BTN_STEEL
	sb.texture_margin_left = 12 if selected else 10
	sb.texture_margin_right = 12 if selected else 10
	sb.texture_margin_top = 10
	sb.texture_margin_bottom = 10
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)

extends Control

## Paso 2 — SELECCIÓN DE LUCHADORES PIXEL-ART ESCALABLE (MECHAPUNK INSURRECTION)
## - Grillas escalables 4 columnas con scroll vertical para agregar luchadores sin límite
## - Tarjetas limpias (solo retrato + borde suave de color de jugador al seleccionar)
## - Pedestales en orden fijo P1 -> P4 sin desplazarse al seleccionar
## - Acceso completo con teclado y mando a grilla y botones centrales (1v1, 2v2, IA)

const SELECT_TIME_LIMIT: float = 45.0
const COLS_PER_FACTION: int = 4
const BTN_1V1_ID: String = "__btn_1v1"
const BTN_2V2_ID: String = "__btn_2v2"
const BTN_3V3_ID: String = "__btn_3v3"
const BTN_FILL_AI_ID: String = "__btn_fill_ai"
const BTN_IA_DIFF_ID: String = "__btn_ia_diff"

const MAP_CAROUSEL_SCRIPT: GDScript = preload("res://scripts_3d/menus/map_carousel_overlay.gd")
const TEX_BTN_STEEL: Texture2D = preload("res://assets/ui/pixel/ui_btn_steel.png")
const TEX_BTN_GOLD: Texture2D = preload("res://assets/ui/pixel/ui_btn_gold.png")

@onready var bg_tex: TextureRect = $BgTex
@onready var back_btn: Button = $MainMargin/VBox/BottomBar/BackBtn
@onready var controls_hint: Label = $MainMargin/VBox/BottomBar/ControlsHint
@onready var stage_pill: Button = $MainMargin/VBox/BottomBar/StagePill
@onready var mode_lbl: Label = $MainMargin/VBox/RosterWrap/FactionHeaders/CenterHeader/HBox/ModeLbl
@onready var timer_lbl: Label = $MainMargin/VBox/RosterWrap/FactionHeaders/CenterHeader/HBox/TimerLbl

@onready var fug_count_lbl: Label = $MainMargin/VBox/RosterWrap/FactionHeaders/FugBanner/FugHeader/CountLbl
@onready var sec_count_lbl: Label = $MainMargin/VBox/RosterWrap/FactionHeaders/SecBanner/SecHeader/CountLbl
@onready var roster_grid: HBoxContainer = $MainMargin/VBox/RosterWrap/RosterGrid
@onready var fug_panel: PanelContainer = $MainMargin/VBox/RosterWrap/RosterGrid/FugPanel
@onready var fug_scroll: ScrollContainer = $MainMargin/VBox/RosterWrap/RosterGrid/FugPanel/FugScroll
@onready var fug_grid: GridContainer = $MainMargin/VBox/RosterWrap/RosterGrid/FugPanel/FugScroll/FugGrid
@onready var random_holder: Control = $MainMargin/VBox/RosterWrap/RosterGrid/CenterCol/RandomHolder
@onready var btn_1v1: Button = $MainMargin/VBox/RosterWrap/RosterGrid/CenterCol/TeamControls/FmtRow/Btn1v1
@onready var btn_2v2: Button = $MainMargin/VBox/RosterWrap/RosterGrid/CenterCol/TeamControls/FmtRow/Btn2v2
@onready var btn_3v3: Button = $MainMargin/VBox/RosterWrap/RosterGrid/CenterCol/TeamControls/FmtRow/Btn3v3
@onready var fill_ai_btn: Button = $MainMargin/VBox/RosterWrap/RosterGrid/CenterCol/TeamControls/FillAiBtn
@onready var ia_diff_btn: Button = $MainMargin/VBox/RosterWrap/RosterGrid/CenterCol/TeamControls/IaDiffBtn
@onready var sec_panel: PanelContainer = $MainMargin/VBox/RosterWrap/RosterGrid/SecPanel
@onready var sec_scroll: ScrollContainer = $MainMargin/VBox/RosterWrap/RosterGrid/SecPanel/SecScroll
@onready var sec_grid: GridContainer = $MainMargin/VBox/RosterWrap/RosterGrid/SecPanel/SecScroll/SecGrid

@onready var status_bar: PanelContainer = $MainMargin/VBox/MidAtmosphere/StatusBar
@onready var summary_lbl: Label = $MainMargin/VBox/MidAtmosphere/StatusBar/HBox/SummaryLbl
@onready var status_msg: Label = $MainMargin/VBox/MidAtmosphere/StatusBar/HBox/StatusMsg
@onready var ready_banner_btn: Button = $MainMargin/VBox/MidAtmosphere/ReadyBannerBtn
@onready var slots_row: HBoxContainer = $MainMargin/VBox/SlotsRow

var _backdrop_fx: Control = null
var _tile_buttons: Dictionary = {}       # entry_id -> Button
var _tile_coin_rows: Dictionary = {}     # entry_id -> HBoxContainer
var _tile_lock_overlays: Dictionary = {} # entry_id -> ColorRect
var _tile_sel_frames: Dictionary = {}    # entry_id -> Panel (marco suave encima de la tarjeta)
var _tile_holders: Dictionary = {}       # entry_id -> Control (para auto-scroll)
var _tile_factions: Dictionary = {}      # entry_id -> String ("fugitives" / "security")
var _tile_portraits: Dictionary = {}     # entry_id -> TextureRect
var _tile_shake_tweens: Dictionary = {}  # entry_id -> Tween
var _fug_tile_keys: Array[String] = []
var _sec_tile_keys: Array[String] = []
var _btn_sel_frames: Dictionary = {}     # btn_id -> Panel (foco teclado/mando en botones centrales)
var _pedestals: Array[BrawlhallaPedestal] = []
var _last_pedestal_count: int = -1

var _nav_grid: Array = []                # N rows x 9 cols of entry_id Strings

var _slot_cursor: Dictionary = {}        # slot_idx -> entry_id String
var _slot_last_char: Dictionary = {}     # slot_idx -> último character_id válido para preview del pedestal
var _slot_to_pedestal: Dictionary = {}   # slot_idx -> índice visual en _pedestals
var _joy_nav_cooldown: Dictionary = {}
var _select_timer: float = SELECT_TIME_LIMIT
var _last_tick_sec: int = -1
var _launching: bool = false
var _banner_was_visible: bool = false
var _warn_override_timer: float = 0.0
var _warn_tween: Tween = null
var _bg_time: float = 0.0
var _status_prompt_box: HBoxContainer = null
var _dyn_controls_bar: HBoxContainer = null
var _ready_banner_row: HBoxContainer = null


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
		draw_rect(Rect2(0.0, 0.0, w, 5.0), c_ink)
		draw_rect(Rect2(0.0, 3.0, w * 0.5, 2.5), c_cyan)
		draw_rect(Rect2(w * 0.5, 3.0, w * 0.5, 2.5), c_mag)

		# Líneas tácticas horizontales separando las grillas superiores del banner central
		var line_y: float = 204.0
		draw_line(Vector2(24.0, line_y), Vector2(w * 0.44, line_y), Color(0.0, 0.92, 1.0, 0.48), 2.0)
		draw_line(Vector2(w * 0.56, line_y), Vector2(w - 24.0, line_y), Color(1.0, 0.12, 0.42, 0.48), 2.0)

		# Escuadras HUD estilo pixel-tinta en las 4 esquinas exteriores
		draw_polyline(PackedVector2Array([Vector2(10, 38), Vector2(10, 8), Vector2(44, 8)]), c_cyan, 2.5)
		draw_polyline(PackedVector2Array([Vector2(10, h - 40), Vector2(10, h - 10), Vector2(44, h - 10)]), c_cyan, 2.5)
		draw_polyline(PackedVector2Array([Vector2(w - 44, 8), Vector2(w - 10, 8), Vector2(w - 10, 38)]), c_mag, 2.5)
		draw_polyline(PackedVector2Array([Vector2(w - 44, h - 10), Vector2(w - 10, h - 10), Vector2(w - 10, h - 40)]), c_mag, 2.5)


func _ready() -> void:
	GameConfig.in_match = false
	GameConfig.randomize_match_colors()
	if GameConfig.game_mode == "vs_ai":
		GameConfig.sync_vs_ai_devices(true)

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
	btn_3v3.pressed.connect(func() -> void: _change_format(6))
	fill_ai_btn.pressed.connect(_on_fill_ai_pressed)
	ia_diff_btn.pressed.connect(_on_ia_diff_pressed)
	for top_btn in [btn_1v1, btn_2v2, btn_3v3, fill_ai_btn, ia_diff_btn]:
		if is_instance_valid(top_btn):
			top_btn.focus_mode = Control.FOCUS_NONE
	_setup_center_btn_overlays()

	GameConfig.slots_changed.connect(_on_slots_or_devices_changed)
	GameConfig.devices_changed.connect(_on_devices_changed_signal)
	GameConfig.controller_prompts_changed.connect(_on_controller_prompts_changed)

	var mode_txt: String = "VS IA" if GameConfig.game_mode == "vs_ai" else "LOCAL"
	mode_lbl.text = mode_txt

	fug_panel.add_theme_stylebox_override("panel", _make_pixel_panel_style(Color(0.035, 0.098, 0.20, 0.56), Color(0.0, 0.90, 1.0, 0.85), 2))
	sec_panel.add_theme_stylebox_override("panel", _make_pixel_panel_style(Color(0.169, 0.039, 0.106, 0.56), Color(1.0, 0.12, 0.35, 0.85), 2))
	_style_scroll_bar(fug_scroll, Color(0.0, 0.90, 1.0, 0.95))
	_style_scroll_bar(sec_scroll, Color(1.0, 0.12, 0.35, 0.95))

	_apply_stage_backdrop()
	_init_cursors()
	_build_roster_tiles()
	_refresh_stage_pill()
	_refresh_ia_diff_btn()
	_refresh_all()
	_update_timer_ui()

	if is_instance_valid(back_btn):
		back_btn.visible = false
	if is_instance_valid(ready_banner_btn):
		ready_banner_btn.text = ""
		_ready_banner_row = HBoxContainer.new()
		_ready_banner_row.name = "ReadyBannerPromptRow"
		_ready_banner_row.set_anchors_preset(Control.PRESET_FULL_RECT)
		_ready_banner_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_ready_banner_row.add_theme_constant_override("separation", 10)
		_ready_banner_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ready_banner_btn.add_child(_ready_banner_row)
	var status_hbox := status_msg.get_parent() as HBoxContainer
	if status_hbox:
		_status_prompt_box = HBoxContainer.new()
		_status_prompt_box.name = "StatusPromptBox"
		_status_prompt_box.alignment = BoxContainer.ALIGNMENT_CENTER
		status_hbox.add_child(_status_prompt_box)
	if is_instance_valid(controls_hint):
		controls_hint.visible = false
		var bbar := back_btn.get_parent() as HBoxContainer
		var dyn_bar := HBoxContainer.new()
		dyn_bar.name = "DynamicControlsBar"
		dyn_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dyn_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		bbar.add_child(dyn_bar)
		bbar.move_child(dyn_bar, controls_hint.get_index() + 1)
		_dyn_controls_bar = dyn_bar
		_refresh_bottom_prompt_bar()

	AudioManager.play_music("select", 0.65)
	AudioManager.attach_ui_sounds(self)


func _exit_tree() -> void:
	if GameConfig.slots_changed.is_connected(_on_slots_or_devices_changed):
		GameConfig.slots_changed.disconnect(_on_slots_or_devices_changed)
	if GameConfig.devices_changed.is_connected(_on_devices_changed_signal):
		GameConfig.devices_changed.disconnect(_on_devices_changed_signal)
	if GameConfig.controller_prompts_changed.is_connected(_on_controller_prompts_changed):
		GameConfig.controller_prompts_changed.disconnect(_on_controller_prompts_changed)


func _on_devices_changed_signal(_m: String) -> void:
	_refresh_bottom_prompt_bar()
	_on_slots_or_devices_changed()


func _on_controller_prompts_changed(_fam: String) -> void:
	_refresh_bottom_prompt_bar()
	_refresh_all()


func _refresh_bottom_prompt_bar() -> void:
	if not is_instance_valid(_dyn_controls_bar):
		return
	var fam: String = GameConfig.get_primary_controller_family()
	var items: Array = []
	if fam == "keyboard":
		items = [
			{"action": "move", "label": "Mover"},
			{"action": "confirm", "label": "Elegir"},
			{"action": "cancel", "label": "Soltar / Atrás"},
			{"key": "TAB", "label": "1v1/2v2/3v3"},
		]
		if GameConfig.game_mode == "local":
			items.append({"key": "C", "label": "Completar IA"})
			items.append({"key": "H", "label": "Cambiar Disp."})
		items.append({"key": "F", "label": "Dif. IA"})
		items.append({"key": "ENTER", "label": "Combatir"})
	else:
		items = [
			{"action": "move", "label": "Mover"},
			{"action": "confirm", "label": "Elegir"},
			{"action": "cancel", "label": "Soltar / Atrás"},
			{"actions": ["block", "dash"], "joiner": "/", "label": "1v1/2v2/3v3"},
		]
		if GameConfig.game_mode == "local":
			items.append({"action": "attack_basic", "label": "Completar IA"})
			items.append({"action": "view", "label": "Cambiar Disp."})
		items.append({"action": "attack_kick", "label": "Dif. IA"})
		items.append({"action": "pause", "label": "Combatir"})
	ControllerPrompts.populate_prompt_bar(_dyn_controls_bar, items, 18, 10, fam)


func _on_slots_or_devices_changed() -> void:
	_ensure_valid_cursors()
	_refresh_all()


func _on_ia_diff_pressed() -> void:
	if _launching or (GameConfig.game_mode != "vs_ai" and not GameConfig.has_active_ai()):
		return
	GameConfig.cycle_ai_difficulty()
	AudioManager.play_sfx("ui_move", -4.0, 0.04)
	_refresh_ia_diff_btn()
	_refresh_all()


func _set_guided_button_content(btn: Button, glyph_action: String, kb_key: String, label_text: String, show_glyph: bool) -> void:
	if not is_instance_valid(btn):
		return
	btn.text = ""
	var row := btn.get_node_or_null("GuideRow") as HBoxContainer
	if row == null:
		row = HBoxContainer.new()
		row.name = "GuideRow"
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(row)
	for ch in row.get_children():
		row.remove_child(ch)
		ch.queue_free()

	if show_glyph:
		var fam: String = GameConfig.get_primary_controller_family()
		var glyph: Control = ControllerPrompts.create_keycap(kb_key, 17) if fam == "keyboard" else ControllerPrompts.create_action_glyph(glyph_action, 17, fam)
		row.add_child(glyph)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	lbl.add_theme_constant_override("outline_size", 3)
	row.add_child(lbl)


func _refresh_ia_diff_btn() -> void:
	var is_ai: bool = (GameConfig.game_mode == "vs_ai" or GameConfig.has_active_ai())
	ia_diff_btn.visible = is_ai
	if is_ai:
		var lbl: String = String(GameConfig.get_ai_difficulty_params().get("label", "NORMAL"))
		_set_guided_button_content(ia_diff_btn, "attack_kick", "F", "IA: %s" % lbl, true)


func _setup_center_btn_overlays() -> void:
	_btn_sel_frames.clear()


func _is_center_btn_id(entry_id: String) -> bool:
	return entry_id == BTN_1V1_ID or entry_id == BTN_2V2_ID or entry_id == BTN_3V3_ID or entry_id == BTN_FILL_AI_ID or entry_id == BTN_IA_DIFF_ID


func _get_center_nav_column() -> Array[String]:
	return ["random"]


func _activate_center_btn(entry_id: String) -> bool:
	match entry_id:
		BTN_1V1_ID:
			_change_format(2)
			AudioManager.play_sfx("ui_accept", -3.0, 0.04)
			return true
		BTN_2V2_ID:
			_change_format(4)
			AudioManager.play_sfx("ui_accept", -3.0, 0.04)
			return true
		BTN_3V3_ID:
			_change_format(6)
			AudioManager.play_sfx("ui_accept", -3.0, 0.04)
			return true
		BTN_FILL_AI_ID:
			if is_instance_valid(fill_ai_btn) and fill_ai_btn.visible:
				_on_fill_ai_pressed()
				return true
		BTN_IA_DIFF_ID:
			if is_instance_valid(ia_diff_btn) and ia_diff_btn.visible:
				_on_ia_diff_pressed()
				return true
	return false


func _on_fill_ai_pressed() -> void:
	if _launching or GameConfig.game_mode != "local":
		return
	if GameConfig.has_active_ai():
		GameConfig.clear_local_ai_slots()
		AudioManager.play_sfx("ui_cancel", -3.0, 0.03)
		_refresh_all()
		return

	var val_local: Dictionary = GameConfig.get_team_validation()
	if int(val_local["humans"]) < 2:
		_show_temp_warning("Se necesitan al menos 2 jugadores reales para completar con IA.")
		AudioManager.play_sfx("ui_cancel", -2.0, 0.04)
		return
	var empty_count: int = int(val_local["empty"])
	if empty_count <= 0:
		_show_temp_warning("Todos los espacios ya tienen jugadores reales.")
		AudioManager.play_sfx("ui_cancel", -2.0, 0.04)
		return

	var filled: int = GameConfig.fill_empty_slots_with_ai()
	if filled > 0:
		AudioManager.play_sfx("ui_accept", -2.0, 0.04)
		_refresh_all()
		var active: Array[Dictionary] = GameConfig.get_active_slots()
		for k in range(active.size()):
			if String(active[k]["device_type"]) == "ai":
				var ped_idx: int = int(_slot_to_pedestal.get(k, k))
				if ped_idx >= 0 and ped_idx < _pedestals.size():
					var ped: BrawlhallaPedestal = _pedestals[ped_idx]
					if is_instance_valid(ped):
						var delay: float = 0.08 * float(k)
						get_tree().create_timer(delay).timeout.connect(func() -> void:
							if is_instance_valid(ped) and not _launching:
								ped.play_lock_in_animation()
						)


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
	var defaults: Array[String] = ["fugitivo_01", "centinela_01", "fugitivo_02", "centinela_02"]
	for i in range(GameConfig.slots.size()):
		var def_id: String = defaults[i % defaults.size()]
		_slot_cursor[i] = def_id
		_slot_last_char[i] = def_id


func _ensure_valid_cursors() -> void:
	for i in range(GameConfig.slots.size()):
		var cur_id: String = String(_slot_cursor.get(i, ""))
		if _is_center_btn_id(cur_id):
			_slot_cursor[i] = "random"
		elif cur_id == "" or (cur_id != "random" and not _tile_buttons.has(cur_id)):
			_slot_cursor[i] = _get_first_valid_entry()

		var last_c: String = String(_slot_last_char.get(i, ""))
		if last_c == "" or not _tile_buttons.has(last_c) or last_c == "random" or _is_center_btn_id(last_c):
			_slot_last_char[i] = _get_first_valid_entry()


func _get_first_valid_entry() -> String:
	for row in _nav_grid:
		for cell in row:
			var cid := String(cell)
			if cid != "" and cid != "random":
				return cid
	return String(GameConfig.CHARACTERS[0]["id"]) if not GameConfig.CHARACTERS.is_empty() else "random"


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
	return -1


func _get_slot_for_joypad(pad_id: int) -> int:
	for s in GameConfig.get_active_slots():
		var dt := String(s["device_type"])
		if dt == "any":
			return int(s["slot"])
		if dt == "joypad" and int(s["joypad_id"]) == pad_id:
			return int(s["slot"])
	return -1


func _resolve_keyboard_slot() -> int:
	var kb: int = _get_keyboard_slot()
	if kb != -1:
		return kb
	if GameConfig.game_mode == "vs_ai" and GameConfig.count_active_humans() == 1:
		return 0
	return -1


func _resolve_joypad_slot(pad_id: int) -> int:
	return _get_slot_for_joypad(pad_id)


func _style_scroll_bar(scroll: ScrollContainer, accent_col: Color) -> void:
	var vbar := scroll.get_v_scroll_bar()
	if not vbar:
		return
	vbar.custom_minimum_size = Vector2(8, 0)
	var track_sb := StyleBoxFlat.new()
	track_sb.bg_color = Color(0.02, 0.03, 0.07, 0.88)
	track_sb.border_width_left = 1
	track_sb.border_width_right = 1
	track_sb.border_width_top = 1
	track_sb.border_width_bottom = 1
	track_sb.border_color = Color(0.16, 0.22, 0.34, 0.85)
	var grab_sb := StyleBoxFlat.new()
	grab_sb.bg_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.78)
	grab_sb.border_width_left = 1
	grab_sb.border_width_right = 1
	grab_sb.border_width_top = 1
	grab_sb.border_width_bottom = 1
	grab_sb.border_color = accent_col
	var grab_hi := grab_sb.duplicate() as StyleBoxFlat
	grab_hi.bg_color = accent_col
	vbar.add_theme_stylebox_override("scroll", track_sb)
	vbar.add_theme_stylebox_override("grabber", grab_sb)
	vbar.add_theme_stylebox_override("grabber_highlight", grab_hi)
	vbar.add_theme_stylebox_override("grabber_pressed", grab_hi)


func _scroll_tile_into_view(entry_id: String) -> void:
	if not _tile_holders.has(entry_id):
		return
	var holder := _tile_holders[entry_id] as Control
	if not is_instance_valid(holder):
		return
	var fac: String = String(_tile_factions.get(entry_id, ""))
	if fac == "fugitives" and is_instance_valid(fug_scroll):
		fug_scroll.call_deferred("ensure_control_visible", holder)
	elif fac == "security" and is_instance_valid(sec_scroll):
		sec_scroll.call_deferred("ensure_control_visible", holder)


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
		var ay: float = Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_Y)
		if absf(ax) > 0.55 or absf(ay) > 0.55:
			_joy_nav_cooldown[pad_id] = 0.19
			if absf(ax) >= absf(ay):
				_move_slot_cursor_2d(slot_idx, 1 if ax > 0.0 else -1, 0)
			else:
				_move_slot_cursor_2d(slot_idx, 0, 1 if ay > 0.0 else -1)


func _update_timer_ui() -> void:
	var secs: int = ceili(_select_timer)
	timer_lbl.text = "%02d:%02d" % [secs / 60, secs % 60]
	if secs <= 5:
		timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.28, 0.3, 1.0))
	elif secs <= 15:
		timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.22, 1.0))
	else:
		timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3, 1.0))


func _find_cell_in_nav_grid(entry_id: String) -> Vector2i:
	for r in range(_nav_grid.size()):
		var row: Array = _nav_grid[r]
		for c in range(row.size()):
			if String(row[c]) == entry_id:
				return Vector2i(c, r)
	return Vector2i(-1, -1)


func _move_slot_cursor_2d(slot_idx: int, dx: int, dy: int) -> void:
	if slot_idx < 0 or slot_idx >= GameConfig.slots.size() or _nav_grid.is_empty():
		return
	var cur_id: String = String(_slot_cursor.get(slot_idx, ""))
	var num_rows: int = _nav_grid.size()
	var num_cols: int = (_nav_grid[0] as Array).size()
	var next_id: String = cur_id

	if cur_id == "random" or _is_center_btn_id(cur_id):
		if dy != 0:
			var center_col: Array[String] = _get_center_nav_column()
			var eff_id: String = BTN_1V1_ID if (cur_id == BTN_2V2_ID or cur_id == BTN_3V3_ID) else cur_id
			var c_idx: int = center_col.find(eff_id)
			if c_idx == -1:
				c_idx = 0
			next_id = center_col[posmod(c_idx + dy, center_col.size())]
		elif dx != 0:
			if cur_id == BTN_1V1_ID and dx > 0:
				next_id = BTN_2V2_ID
			elif cur_id == BTN_2V2_ID and dx > 0:
				next_id = BTN_3V3_ID
			elif cur_id == BTN_3V3_ID and dx < 0:
				next_id = BTN_2V2_ID
			elif cur_id == BTN_2V2_ID and dx < 0:
				next_id = BTN_1V1_ID
			elif dx < 0:
				for c_i in range(COLS_PER_FACTION - 1, -1, -1):
					if String(_nav_grid[0][c_i]) != "":
						next_id = String(_nav_grid[0][c_i])
						break
			else:
				for c_i in range(COLS_PER_FACTION + 1, num_cols):
					if String(_nav_grid[0][c_i]) != "":
						next_id = String(_nav_grid[0][c_i])
						break
		if next_id != cur_id:
			_slot_cursor[slot_idx] = next_id
			if next_id != "random" and not _is_center_btn_id(next_id):
				_slot_last_char[slot_idx] = next_id
			AudioManager.play_sfx("ui_move", -5.0, 0.04)
			_scroll_tile_into_view(next_id)
			_refresh_all()
		return

	var pos: Vector2i = _find_cell_in_nav_grid(cur_id)
	if pos.x == -1:
		var first_v: String = _get_first_valid_entry()
		_slot_cursor[slot_idx] = first_v
		_slot_last_char[slot_idx] = first_v
		AudioManager.play_sfx("ui_move", -5.0, 0.04)
		_refresh_all()
		return

	if dy != 0:
		for step_r in range(1, num_rows + 1):
			var target_r: int = posmod(pos.y + dy * step_r, num_rows)
			var cand: String = String(_nav_grid[target_r][pos.x])
			if cand != "":
				next_id = cand
				break
			for dist in range(1, num_cols):
				var left_c: int = pos.x - dist
				var right_c: int = pos.x + dist
				if left_c >= 0 and String(_nav_grid[target_r][left_c]) != "":
					next_id = String(_nav_grid[target_r][left_c])
					break
				if right_c < num_cols and String(_nav_grid[target_r][right_c]) != "":
					next_id = String(_nav_grid[target_r][right_c])
					break
			if next_id != cur_id:
				break
	elif dx != 0:
		for step_i in range(1, num_cols + 1):
			var c_try: int = posmod(pos.x + dx * step_i, num_cols)
			var cand_same: String = String(_nav_grid[pos.y][c_try])
			if cand_same != "":
				next_id = cand_same
				break
			for r_try in range(num_rows):
				var cand_other: String = String(_nav_grid[r_try][c_try])
				if cand_other != "":
					next_id = cand_other
					break
			if next_id != cur_id:
				break

	if next_id != cur_id:
		_slot_cursor[slot_idx] = next_id
		if next_id != "random" and not _is_center_btn_id(next_id):
			_slot_last_char[slot_idx] = next_id
		AudioManager.play_sfx("ui_move", -5.0, 0.04)
		_scroll_tile_into_view(next_id)
		_refresh_all()


func _tile_char_id(tile_key: String) -> String:
	if tile_key.begins_with("fugitives:"):
		return tile_key.substr(10)
	if tile_key.begins_with("security:"):
		return tile_key.substr(9)
	return tile_key


func _tile_forced_team(tile_key: String) -> String:
	if tile_key.begins_with("fugitives:"):
		return "fugitives"
	if tile_key.begins_with("security:"):
		return "security"
	return ""


func _slot_picked_tile_key(slot_data: Dictionary) -> String:
	var cid: String = String(slot_data.get("character_id", ""))
	if cid == "":
		return ""
	var c: Dictionary = GameConfig.get_character(cid)
	if String(c.get("faction", "")) == "special":
		return "%s:%s" % [GameConfig.get_slot_effective_team(slot_data), cid]
	return cid


func _is_char_taken_in_opposite_team(cid: String, target_team: String, active: Array[Dictionary]) -> Dictionary:
	if target_team == "":
		return {"taken": false, "by_tag": "", "slot_idx": -1}
	for i in range(active.size()):
		var s: Dictionary = active[i]
		var dt: String = String(s["device_type"])
		if not GameConfig.is_human_device(dt) or not bool(s.get("picked", false)):
			continue
		if String(s["character_id"]) == cid:
			if GameConfig.get_slot_effective_team(s) != target_team:
				return {"taken": true, "by_tag": String(s["tag"]), "slot_idx": i}
	return {"taken": false, "by_tag": "", "slot_idx": -1}


func _resolve_random_character_for_slot(slot_idx: int) -> String:
	var active: Array[Dictionary] = GameConfig.get_active_slots()
	var valid_keys: Array[String] = []
	var all_keys: Array[String] = []
	all_keys.append_array(_fug_tile_keys)
	all_keys.append_array(_sec_tile_keys)
	for k in all_keys:
		var cid: String = _tile_char_id(k)
		var f_team: String = _tile_forced_team(k)
		if f_team != "" and bool(_is_char_taken_in_opposite_team(cid, f_team, active)["taken"]):
			continue
		if bool(GameConfig.can_slot_pick_character(slot_idx, cid, f_team)["ok"]):
			valid_keys.append(k)
	if valid_keys.is_empty():
		return _get_first_valid_entry()
	return valid_keys[randi() % valid_keys.size()]


func _try_drop_token(slot_idx: int, entry_id: String) -> bool:
	if _is_center_btn_id(entry_id):
		return _activate_center_btn(entry_id)

	var active: Array[Dictionary] = GameConfig.get_active_slots()
	if slot_idx < 0 or slot_idx >= active.size():
		return false

	var resolved_key: String = entry_id
	if entry_id == "random":
		resolved_key = _resolve_random_character_for_slot(slot_idx)

	var cid: String = _tile_char_id(resolved_key)
	var forced_team: String = _tile_forced_team(resolved_key)

	if forced_team != "":
		var opp_info: Dictionary = _is_char_taken_in_opposite_team(cid, forced_team, active)
		if bool(opp_info["taken"]):
			var char_name: String = String(GameConfig.get_character(cid)["name"])
			GameConfig.vibrate_slot(slot_idx, 0.55, 0.40, 0.14)
			_shake_character_tile(entry_id, "¡%s ya está en el bando contrario (%s)!" % [char_name, String(opp_info["by_tag"])])
			return false

	var check: Dictionary = GameConfig.can_slot_pick_character(slot_idx, cid, forced_team)
	if not bool(check["ok"]):
		GameConfig.vibrate_slot(slot_idx, 0.55, 0.40, 0.14)
		_shake_character_tile(entry_id, String(check["message"]))
		return false

	var prev_ai_ids: Dictionary = {}
	var has_ai: bool = GameConfig.has_active_ai()
	if has_ai:
		for k in range(active.size()):
			if String(active[k]["device_type"]) == "ai":
				prev_ai_ids[k] = String(active[k]["character_id"])

	active[slot_idx]["character_id"] = cid
	active[slot_idx]["picked"] = true
	active[slot_idx]["team_override"] = forced_team
	_slot_cursor[slot_idx] = resolved_key
	_slot_last_char[slot_idx] = resolved_key
	if has_ai:
		GameConfig.sync_ai_bots_balanced()

	AudioManager.play_sfx("ui_accept", -2.0, 0.03)
	GameConfig.vibrate_slot(slot_idx, 0.88, 0.76, 0.22)
	_warn_override_timer = 0.0
	_refresh_all()

	var self_ped_idx: int = int(_slot_to_pedestal.get(slot_idx, slot_idx))
	if self_ped_idx >= 0 and self_ped_idx < _pedestals.size() and is_instance_valid(_pedestals[self_ped_idx]):
		_pedestals[self_ped_idx].play_lock_in_animation()

	if has_ai:
		for k in range(active.size()):
			if String(active[k]["device_type"]) != "ai":
				continue
			var ai_ped_idx: int = int(_slot_to_pedestal.get(k, k))
			if ai_ped_idx < 0 or ai_ped_idx >= _pedestals.size():
				continue
			var ped: BrawlhallaPedestal = _pedestals[ai_ped_idx]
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
	var prev_key: String = _slot_picked_tile_key(GameConfig.slots[slot_idx])
	GameConfig.slots[slot_idx]["picked"] = false
	GameConfig.slots[slot_idx]["team_override"] = ""
	if prev_key != "" and _tile_buttons.has(prev_key):
		_slot_cursor[slot_idx] = prev_key
		_slot_last_char[slot_idx] = prev_key
	if GameConfig.has_active_ai():
		GameConfig.sync_ai_bots_balanced()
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
			KEY_TAB:
				get_viewport().set_input_as_handled()
				AudioManager.play_sfx("ui_move", -4.0, 0.04)
				var nxt_t: int = 4 if GameConfig.match_slot_count == 2 else (6 if GameConfig.match_slot_count == 4 else 2)
				_change_format(nxt_t)
				return
			KEY_1:
				get_viewport().set_input_as_handled()
				AudioManager.play_sfx("ui_move", -4.0, 0.04)
				_change_format(2)
				return
			KEY_2:
				get_viewport().set_input_as_handled()
				AudioManager.play_sfx("ui_move", -4.0, 0.04)
				_change_format(4)
				return
			KEY_3:
				get_viewport().set_input_as_handled()
				AudioManager.play_sfx("ui_move", -4.0, 0.04)
				_change_format(6)
				return
			KEY_F:
				get_viewport().set_input_as_handled()
				_on_ia_diff_pressed()
				return
			KEY_H:
				if GameConfig.game_mode == "local":
					get_viewport().set_input_as_handled()
					if GameConfig.pending_rebind_slot != -1:
						_on_pedestal_device_switch_requested(GameConfig.pending_rebind_slot)
					elif kb_slot != -1:
						_on_pedestal_device_switch_requested(kb_slot)
					return
			KEY_C:
				if GameConfig.game_mode == "local":
					get_viewport().set_input_as_handled()
					_on_fill_ai_pressed()
					return
			KEY_ESCAPE, KEY_BACKSPACE:
				get_viewport().set_input_as_handled()
				if GameConfig.pending_rebind_slot != -1:
					GameConfig.cancel_pending_rebind()
					AudioManager.play_sfx("ui_cancel", -3.0, 0.03)
					_refresh_all()
					return
				if kb_slot != -1 and bool(GameConfig.slots[kb_slot].get("picked", false)):
					_pick_up_token(kb_slot)
				else:
					AudioManager.play_sfx("ui_cancel", -3.0, 0.03)
					_go_back_to_stage()
				return
			KEY_A, KEY_LEFT:
				if kb_slot != -1 and not bool(GameConfig.slots[kb_slot].get("picked", false)):
					_move_slot_cursor_2d(kb_slot, -1, 0)
					get_viewport().set_input_as_handled()
				return
			KEY_D, KEY_RIGHT:
				if kb_slot != -1 and not bool(GameConfig.slots[kb_slot].get("picked", false)):
					_move_slot_cursor_2d(kb_slot, 1, 0)
					get_viewport().set_input_as_handled()
				return
			KEY_W, KEY_UP:
				if kb_slot != -1 and not bool(GameConfig.slots[kb_slot].get("picked", false)):
					_move_slot_cursor_2d(kb_slot, 0, -1)
					get_viewport().set_input_as_handled()
				return
			KEY_S, KEY_DOWN:
				if kb_slot != -1 and not bool(GameConfig.slots[kb_slot].get("picked", false)):
					_move_slot_cursor_2d(kb_slot, 0, 1)
					get_viewport().set_input_as_handled()
				return
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				get_viewport().set_input_as_handled()
				if kb_slot != -1 and not bool(GameConfig.slots[kb_slot].get("picked", false)):
					var cur_id: String = String(_slot_cursor.get(kb_slot, _get_first_valid_entry()))
					if _is_center_btn_id(cur_id):
						_activate_center_btn(cur_id)
					else:
						_try_drop_token(kb_slot, cur_id)
				elif ready_banner_btn.visible:
					_launch_match(false)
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
					_move_slot_cursor_2d(slot_idx, -1, 0)
			JOY_BUTTON_DPAD_RIGHT:
				get_viewport().set_input_as_handled()
				if slot_idx != -1 and not bool(GameConfig.slots[slot_idx].get("picked", false)):
					_move_slot_cursor_2d(slot_idx, 1, 0)
			JOY_BUTTON_DPAD_UP:
				get_viewport().set_input_as_handled()
				if slot_idx != -1 and not bool(GameConfig.slots[slot_idx].get("picked", false)):
					_move_slot_cursor_2d(slot_idx, 0, -1)
			JOY_BUTTON_DPAD_DOWN:
				get_viewport().set_input_as_handled()
				if slot_idx != -1 and not bool(GameConfig.slots[slot_idx].get("picked", false)):
					_move_slot_cursor_2d(slot_idx, 0, 1)
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
				AudioManager.play_sfx("ui_move", -4.0, 0.04)
				get_viewport().set_input_as_handled()
				var step_f: int = -1 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 1
				var fmts: Array[int] = [2, 4, 6]
				var fi: int = fmts.find(GameConfig.match_slot_count)
				if fi == -1:
					fi = 0
				_change_format(fmts[posmod(fi + step_f, fmts.size())])
			JOY_BUTTON_Y:
				get_viewport().set_input_as_handled()
				_on_ia_diff_pressed()
			JOY_BUTTON_X:
				if GameConfig.game_mode == "local":
					get_viewport().set_input_as_handled()
					_on_fill_ai_pressed()
			JOY_BUTTON_BACK:
				if GameConfig.game_mode == "local" and slot_idx != -1:
					get_viewport().set_input_as_handled()
					_on_pedestal_device_switch_requested(slot_idx)
			JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				if slot_idx != -1 and not bool(GameConfig.slots[slot_idx].get("picked", false)):
					var cur_id: String = String(_slot_cursor.get(slot_idx, _get_first_valid_entry()))
					if _is_center_btn_id(cur_id):
						_activate_center_btn(cur_id)
					else:
						_try_drop_token(slot_idx, cur_id)
				elif ready_banner_btn.visible:
					_launch_match(false)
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
				elif slot_idx != -1 and not bool(GameConfig.slots[slot_idx].get("picked", false)):
					var cur_start_id: String = String(_slot_cursor.get(slot_idx, _get_first_valid_entry()))
					if _is_center_btn_id(cur_start_id):
						_activate_center_btn(cur_start_id)
					else:
						_try_drop_token(slot_idx, cur_start_id)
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


func _on_pedestal_device_switch_requested(slot_idx: int) -> void:
	if _launching or GameConfig.game_mode != "local":
		return
	var res: Dictionary = GameConfig.request_slot_device_switch(slot_idx)
	var st: String = String(res.get("status", ""))
	var msg: String = String(res.get("message", ""))
	if bool(res.get("ok", false)):
		AudioManager.play_sfx("ui_cancel" if st == "cancelled" else "ui_accept", -3.0, 0.04)
		_show_temp_info(msg, Color(1.0, 0.86, 0.28, 1.0) if st == "waiting" else Color(0.28, 0.96, 1.0, 1.0))
	else:
		AudioManager.play_sfx("ui_cancel", -2.0, 0.03)
		_show_temp_warning(msg)
	_refresh_all()


func _show_temp_info(msg: String, tint: Color) -> void:
	if msg == "":
		return
	_warn_override_timer = 2.2
	if _warn_tween and _warn_tween.is_valid():
		_warn_tween.kill()
	status_msg.text = msg
	status_msg.modulate = tint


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


func _make_pixel_panel_style(bg_col: Color, border_col: Color, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.border_color = border_col
	sb.shadow_color = Color(0.02, 0.015, 0.05, 0.95)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(3, 3)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _build_roster_tiles() -> void:
	for ch in fug_grid.get_children():
		ch.queue_free()
	for ch in sec_grid.get_children():
		ch.queue_free()
	for ch in random_holder.get_children():
		ch.queue_free()

	_tile_buttons.clear()
	_tile_coin_rows.clear()
	_tile_lock_overlays.clear()
	_tile_sel_frames.clear()
	_tile_holders.clear()
	_tile_factions.clear()
	_tile_portraits.clear()
	_fug_tile_keys.clear()
	_sec_tile_keys.clear()

	var fug_native: Array[String] = []
	var sec_native: Array[String] = []
	var special_ids: Array[String] = []
	for c in GameConfig.CHARACTERS:
		var cid: String = String(c["id"])
		var fac: String = String(c.get("faction", "fugitives"))
		if fac == "fugitives":
			fug_native.append(cid)
		elif fac == "security":
			sec_native.append(cid)
		else:
			special_ids.append(cid)

	for cid in fug_native:
		_fug_tile_keys.append(cid)
	for sp_id in special_ids:
		_fug_tile_keys.append("fugitives:" + sp_id)

	for cid in sec_native:
		_sec_tile_keys.append(cid)
	for sp_id in special_ids:
		_sec_tile_keys.append("security:" + sp_id)

	var fug_rows: int = maxi(2, ceili(float(_fug_tile_keys.size()) / float(COLS_PER_FACTION)))
	var sec_rows: int = maxi(2, ceili(float(_sec_tile_keys.size()) / float(COLS_PER_FACTION)))
	var num_rows: int = maxi(fug_rows, sec_rows)

	var fug_cells: int = fug_rows * COLS_PER_FACTION
	var sec_cells: int = sec_rows * COLS_PER_FACTION

	for k in range(fug_cells):
		var entry_id: String = _fug_tile_keys[k] if k < _fug_tile_keys.size() else ""
		fug_grid.add_child(_create_character_tile(entry_id, Color(0.0, 0.90, 1.0, 1.0), "fugitives"))

	for k in range(sec_cells):
		var entry_id: String = _sec_tile_keys[k] if k < _sec_tile_keys.size() else ""
		sec_grid.add_child(_create_character_tile(entry_id, Color(1.0, 0.12, 0.35, 1.0), "security"))

	_build_random_tile_into(random_holder)

	# Grilla de navegación 2D escalable (num_rows filas x 9 columnas: 4 Rebeldes | Azar | 4 Guardias)
	_nav_grid = []
	for r in range(num_rows):
		var row_arr: Array[String] = []
		for c_i in range(COLS_PER_FACTION):
			var f_idx: int = r * COLS_PER_FACTION + c_i
			row_arr.append(_fug_tile_keys[f_idx] if f_idx < _fug_tile_keys.size() else "")
		row_arr.append("random")
		for c_i in range(COLS_PER_FACTION):
			var s_idx: int = r * COLS_PER_FACTION + c_i
			row_arr.append(_sec_tile_keys[s_idx] if s_idx < _sec_tile_keys.size() else "")
		_nav_grid.append(row_arr)


func _build_random_tile_into(holder: Control) -> void:
	var btn := Button.new()
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.clip_contents = true
	btn.focus_mode = Control.FOCUS_NONE
	holder.add_child(btn)

	var accent_col := Color(1.0, 0.84, 0.24, 1.0)
	var q_lbl := Label.new()
	q_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	q_lbl.offset_bottom = -14.0
	q_lbl.text = "?"
	q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q_lbl.add_theme_font_size_override("font_size", 26)
	q_lbl.add_theme_color_override("font_color", accent_col)
	q_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	q_lbl.add_theme_constant_override("outline_size", 4)
	q_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(q_lbl)

	var lock_ov := ColorRect.new()
	lock_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	lock_ov.color = Color(0.02, 0.03, 0.06, 0.36)
	lock_ov.visible = false
	lock_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(lock_ov)

	var name_lbl := Label.new()
	name_lbl.anchor_left = 0.0
	name_lbl.anchor_right = 1.0
	name_lbl.anchor_top = 1.0
	name_lbl.anchor_bottom = 1.0
	name_lbl.offset_top = -15.0
	name_lbl.offset_bottom = -2.0
	name_lbl.text = "AZAR"
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 9)
	name_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 1.0))
	name_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	name_lbl.add_theme_constant_override("outline_size", 3)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(name_lbl)

	var coin_row := HBoxContainer.new()
	coin_row.anchor_left = 0.0
	coin_row.anchor_right = 1.0
	coin_row.anchor_top = 0.0
	coin_row.anchor_bottom = 0.0
	coin_row.offset_left = 4.0
	coin_row.offset_right = -4.0
	coin_row.offset_top = 4.0
	coin_row.offset_bottom = 19.0
	coin_row.alignment = BoxContainer.ALIGNMENT_CENTER
	coin_row.add_theme_constant_override("separation", 3)
	coin_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(coin_row)

	var sel_frame := Panel.new()
	sel_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	sel_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sel_frame.visible = false
	btn.add_child(sel_frame)

	btn.set_meta("_mecha_skip_pressed_sfx", true)
	btn.mouse_entered.connect(_on_tile_mouse_entered.bind("random"))
	btn.pressed.connect(_on_tile_clicked.bind("random"))

	_tile_buttons["random"] = btn
	_tile_coin_rows["random"] = coin_row
	_tile_lock_overlays["random"] = lock_ov
	_tile_sel_frames["random"] = sel_frame


func _create_character_tile(entry_id: String, fac_col: Color, side_faction: String = "fugitives") -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(114, 70)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if entry_id == "":
		var empty_panel := PanelContainer.new()
		empty_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		empty_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var esb := StyleBoxFlat.new()
		esb.bg_color = Color(0.025, 0.032, 0.068, 0.42)
		esb.border_width_left = 1
		esb.border_width_right = 1
		esb.border_width_top = 1
		esb.border_width_bottom = 1
		esb.border_color = Color(fac_col.r, fac_col.g, fac_col.b, 0.24)
		empty_panel.add_theme_stylebox_override("panel", esb)
		holder.add_child(empty_panel)

		var elbl := Label.new()
		elbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		elbl.text = "+\nPRÓXIMO"
		elbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		elbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		elbl.add_theme_font_size_override("font_size", 8)
		elbl.add_theme_color_override("font_color", Color(0.54, 0.64, 0.78, 0.45))
		elbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty_panel.add_child(elbl)
		return holder

	var btn := Button.new()
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.clip_contents = true
	btn.focus_mode = Control.FOCUS_NONE
	holder.add_child(btn)

	var cid: String = _tile_char_id(entry_id)
	var c: Dictionary = GameConfig.get_character(cid)
	var portrait_tex: Texture2D = load(String(c["portrait"])) as Texture2D

	var tex_rect := TextureRect.new()
	tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	tex_rect.offset_left = 5.0
	tex_rect.offset_top = 4.0
	tex_rect.offset_right = -5.0
	tex_rect.offset_bottom = -4.0
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.texture = portrait_tex
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(tex_rect)

	if String(c.get("faction", "")) == "special":
		var star_lbl := Label.new()
		star_lbl.anchor_left = 1.0
		star_lbl.anchor_right = 1.0
		star_lbl.anchor_top = 1.0
		star_lbl.anchor_bottom = 1.0
		star_lbl.offset_left = -18.0
		star_lbl.offset_top = -17.0
		star_lbl.offset_right = -4.0
		star_lbl.offset_bottom = -2.0
		star_lbl.text = "★"
		star_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		star_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		star_lbl.add_theme_font_size_override("font_size", 10)
		star_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24, 1.0))
		star_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		star_lbl.add_theme_constant_override("outline_size", 3)
		star_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(star_lbl)

	var lock_ov := ColorRect.new()
	lock_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	lock_ov.color = Color(0.02, 0.03, 0.06, 0.28)
	lock_ov.visible = false
	lock_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(lock_ov)

	var coin_row := HBoxContainer.new()
	coin_row.anchor_left = 0.0
	coin_row.anchor_right = 1.0
	coin_row.anchor_top = 0.0
	coin_row.anchor_bottom = 0.0
	coin_row.offset_left = 5.0
	coin_row.offset_right = -5.0
	coin_row.offset_top = 4.0
	coin_row.offset_bottom = 20.0
	coin_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	coin_row.add_theme_constant_override("separation", 3)
	coin_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(coin_row)

	# Marco suave de selección encima de toda la tarjeta
	var sel_frame := Panel.new()
	sel_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	sel_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sel_frame.visible = false
	btn.add_child(sel_frame)

	btn.set_meta("_mecha_skip_pressed_sfx", true)
	btn.mouse_entered.connect(_on_tile_mouse_entered.bind(entry_id))
	btn.pressed.connect(_on_tile_clicked.bind(entry_id))

	_tile_buttons[entry_id] = btn
	_tile_coin_rows[entry_id] = coin_row
	_tile_lock_overlays[entry_id] = lock_ov
	_tile_sel_frames[entry_id] = sel_frame
	_tile_holders[entry_id] = holder
	_tile_factions[entry_id] = side_faction
	_tile_portraits[entry_id] = tex_rect
	return holder


func _ensure_pedestals(count: int) -> void:
	if _last_pedestal_count == count and _pedestals.size() == count:
		return
	_last_pedestal_count = count
	for ch in slots_row.get_children():
		slots_row.remove_child(ch)
		ch.queue_free()
	_pedestals.clear()

	slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slots_row.add_theme_constant_override("separation", 92 if count == 2 else (12 if count == 4 else 6))

	for i in range(count):
		var ped := BrawlhallaPedestal.new()
		ped.set_compact_mode(count >= 6)
		if count == 2:
			ped.custom_minimum_size = Vector2(360, 0)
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
		if String(_slot_cursor.get(kb_slot, "")) != entry_id:
			_slot_cursor[kb_slot] = entry_id
			if entry_id != "random" and not _is_center_btn_id(entry_id):
				_slot_last_char[kb_slot] = entry_id
			AudioManager.play_sfx("ui_move", -7.0, 0.04)
			_refresh_all()


func _on_tile_clicked(entry_id: String) -> void:
	if _launching:
		return
	var kb_slot: int = _resolve_keyboard_slot()
	if kb_slot == -1:
		return
	if bool(GameConfig.slots[kb_slot].get("picked", false)):
		if _slot_picked_tile_key(GameConfig.slots[kb_slot]) == entry_id:
			_pick_up_token(kb_slot)
			return
		_try_drop_token(kb_slot, entry_id)
		return
	_try_drop_token(kb_slot, entry_id)


func _make_player_badge(label_text: String, col: Color, is_placed: bool, is_locked_cross: bool = false) -> PanelContainer:
	var coin := PanelContainer.new()
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	if is_locked_cross:
		sb.bg_color = Color(0.18, 0.04, 0.08, 0.94)
		sb.border_color = Color(1.0, 0.34, 0.42, 0.92)
	elif is_placed:
		sb.bg_color = col
		sb.border_color = Color(0.03, 0.03, 0.06, 0.98)
	else:
		sb.bg_color = Color(0.03, 0.05, 0.09, 0.96)
		sb.border_color = col
	coin.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.76, 1.0) if is_locked_cross else (Color.WHITE if is_placed else col))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	lbl.add_theme_constant_override("outline_size", 3 if (is_placed or is_locked_cross) else 2)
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
	_style_format_btn(btn_3v3, GameConfig.match_slot_count == 6)

	var is_local: bool = (GameConfig.game_mode == "local")
	fill_ai_btn.visible = is_local
	if is_local:
		var empty_slots: int = int(val["empty"])
		if GameConfig.has_active_ai():
			fill_ai_btn.disabled = false
			_set_guided_button_content(fill_ai_btn, "attack_basic", "C", "✕ QUITAR IAs", true)
			_style_format_btn(fill_ai_btn, true)
		elif empty_slots > 0 and humans >= 2:
			fill_ai_btn.disabled = false
			_set_guided_button_content(fill_ai_btn, "attack_basic", "C", "+ COMPLETAR IA", true)
			_style_format_btn(fill_ai_btn, false)
		elif empty_slots > 0:
			fill_ai_btn.disabled = true
			_set_guided_button_content(fill_ai_btn, "attack_basic", "C", "MÍN. 2 JUGADORES", false)
			_style_format_btn(fill_ai_btn, false)
		else:
			fill_ai_btn.disabled = true
			_set_guided_button_content(fill_ai_btn, "attack_basic", "C", "EQUIPO COMPLETO", false)
			_style_format_btn(fill_ai_btn, false)

	_refresh_ia_diff_btn()
	_ensure_valid_cursors()

	_update_faction_badge(fug_count_lbl, fug, max_fac, Color(0.32, 0.74, 1.0, 1.0))
	_update_faction_badge(sec_count_lbl, sec, max_fac, Color(1.0, 0.36, 0.40, 1.0))

	if GameConfig.game_mode == "vs_ai" or ais > 0:
		summary_lbl.text = "HUMANOS: %d · IA: %d" % [humans, ais]
	else:
		summary_lbl.text = "JUGADORES: %d / %d" % [humans, total]

	if _warn_override_timer <= 0.0:
		if can_start:
			status_msg.text = "✓ FUGITIVOS %d vs SEGURIDAD %d" % [fug, sec]
			status_msg.modulate = Color(0.32, 0.98, 0.62, 1.0)
			if is_instance_valid(_status_prompt_box):
				_status_prompt_box.visible = true
				ControllerPrompts.populate_prompt_bar(_status_prompt_box, [
					{"action": "confirm", "label": "Iniciar"},
				], 18, 12)
		else:
			status_msg.text = String(val["error_message"])
			status_msg.modulate = Color(1.0, 0.80, 0.30, 1.0)
			if is_instance_valid(_status_prompt_box):
				if bool(val.get("can_fill_ai", false)):
					_status_prompt_box.visible = true
					var fam_fill: String = GameConfig.get_primary_controller_family()
					var fill_item: Dictionary = {"key": "C", "label": "Completar IA"} if fam_fill == "keyboard" else {"action": "attack_basic", "label": "Completar IA"}
					ControllerPrompts.populate_prompt_bar(_status_prompt_box, [fill_item], 18, 12, fam_fill)
				else:
					_status_prompt_box.visible = false
	elif is_instance_valid(_status_prompt_box):
		_status_prompt_box.visible = false

	var show_banner: bool = can_start and not _launching
	ready_banner_btn.visible = show_banner
	status_bar.visible = not show_banner
	if show_banner:
		_refresh_ready_banner_prompts(fug, sec)
		if not _banner_was_visible:
			AudioManager.play_sfx("keycard_pickup", -2.0, 0.0)
			ready_banner_btn.pivot_offset = ready_banner_btn.size * 0.5
			ready_banner_btn.scale = Vector2(1.0, 0.12)
			var tw := create_tween()
			tw.tween_property(ready_banner_btn, "scale:y", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_was_visible = show_banner

	# Resaltado suave de botones centrales cuando el cursor teclado/mando está encima
	for bid in _btn_sel_frames.keys():
		var bf := _btn_sel_frames[bid] as Panel
		if not is_instance_valid(bf):
			continue
		var btn_hover_col: Color = Color.TRANSPARENT
		for i in range(active.size()):
			var s: Dictionary = active[i]
			var dt: String = String(s["device_type"])
			if dt == "empty" or dt == "ai" or bool(s.get("picked", false)):
				continue
			if String(_slot_cursor.get(i, "")) == String(bid):
				btn_hover_col = GameConfig.get_slot_color(i)
				break
		if btn_hover_col != Color.TRANSPARENT:
			var bsb := StyleBoxFlat.new()
			bsb.draw_center = false
			bsb.border_width_left = 2
			bsb.border_width_right = 2
			bsb.border_width_top = 2
			bsb.border_width_bottom = 2
			bsb.border_color = Color(btn_hover_col.r, btn_hover_col.g, btn_hover_col.b, 0.90)
			bsb.shadow_color = Color(btn_hover_col.r, btn_hover_col.g, btn_hover_col.b, 0.32)
			bsb.shadow_size = 3
			bsb.shadow_offset = Vector2.ZERO
			bf.add_theme_stylebox_override("panel", bsb)
			bf.visible = true
		else:
			bf.visible = false

	# Etiquetas claras para los bots según cuántos haya
	var slot_badges: Dictionary = {}
	var cpu_idx: int = 0
	for i in range(active.size()):
		var s: Dictionary = active[i]
		if String(s["device_type"]) == "ai":
			cpu_idx += 1
			slot_badges[i] = ("CPU" if ais == 1 else "CPU%d" % cpu_idx)
		else:
			slot_badges[i] = String(s["tag"])

	# 1. Actualizar casillas limpias de la grilla con borde suave de color por jugador/IA
	for entry_id in _tile_buttons.keys():
		var btn: Button = _tile_buttons[entry_id]
		var coin_row: HBoxContainer = _tile_coin_rows[entry_id]
		var lock_ov: ColorRect = _tile_lock_overlays[entry_id]
		var sel_frame: Panel = _tile_sel_frames.get(entry_id) as Panel
		var portrait := _tile_portraits.get(entry_id, null) as TextureRect
		for child in coin_row.get_children():
			child.queue_free()

		var cid: String = _tile_char_id(entry_id)
		var forced_team: String = _tile_forced_team(entry_id)

		var has_placed: bool = false
		var has_cursor: bool = false
		var locked_by_other_team: bool = false
		var placed_human_col: Color = Color.TRANSPARENT
		var placed_ai_col: Color = Color.TRANSPARENT
		var cursor_col: Color = Color.TRANSPARENT

		for i in range(active.size()):
			var s: Dictionary = active[i]
			var dt: String = String(s["device_type"])
			if dt == "empty":
				continue
			var slot_col: Color = GameConfig.get_slot_color(i)
			var tag: String = String(slot_badges.get(i, String(s["tag"])))
			var is_picked: bool = bool(s.get("picked", false))
			var picked_key: String = _slot_picked_tile_key(s)

			if is_picked:
				if entry_id != "random" and picked_key == entry_id:
					has_placed = true
					if dt != "ai" and placed_human_col == Color.TRANSPARENT:
						placed_human_col = slot_col
					elif dt == "ai" and placed_ai_col == Color.TRANSPARENT:
						placed_ai_col = slot_col
					coin_row.add_child(_make_player_badge(tag, slot_col, true))
				elif forced_team != "" and GameConfig.is_human_device(dt) and String(s["character_id"]) == cid and picked_key != entry_id:
					locked_by_other_team = true
					coin_row.add_child(_make_player_badge("✕ " + tag, slot_col, false, true))
			else:
				if String(_slot_cursor.get(i, "")) == entry_id:
					has_cursor = true
					if cursor_col == Color.TRANSPARENT:
						cursor_col = slot_col
					coin_row.add_child(_make_player_badge(tag, slot_col, false))

		var highlight_col: Color = Color(0.28, 0.36, 0.48, 0.90)
		if placed_human_col != Color.TRANSPARENT:
			highlight_col = placed_human_col
		elif cursor_col != Color.TRANSPARENT:
			highlight_col = cursor_col
		elif placed_ai_col != Color.TRANSPARENT:
			highlight_col = placed_ai_col

		if locked_by_other_team:
			lock_ov.color = Color(0.02, 0.02, 0.05, 0.66)
			lock_ov.visible = true
			if is_instance_valid(portrait):
				portrait.modulate = Color(0.42, 0.44, 0.50, 0.85)
		else:
			lock_ov.color = Color(0.02, 0.03, 0.06, 0.28)
			lock_ov.visible = has_placed and GameConfig.game_mode == "local"
			if is_instance_valid(portrait):
				portrait.modulate = Color.WHITE

		var base_col: Color = Color(1.0, 0.84, 0.24, 1.0) if entry_id == "random" else GameConfig.get_faction_color(String(_tile_factions.get(entry_id, "fugitives")))

		var sb := StyleBoxFlat.new()
		sb.shadow_color = Color(0.02, 0.015, 0.05, 0.88)
		sb.shadow_size = 1
		sb.shadow_offset = Vector2(2, 2)
		if has_placed or has_cursor:
			sb.bg_color = Color(highlight_col.r * 0.14 + 0.03, highlight_col.g * 0.14 + 0.04, highlight_col.b * 0.14 + 0.07, 0.94)
			sb.border_width_left = 0
			sb.border_width_right = 0
			sb.border_width_top = 0
			sb.border_width_bottom = 0
			if is_instance_valid(sel_frame):
				var fsb := StyleBoxFlat.new()
				fsb.draw_center = false
				fsb.border_width_left = 3 if has_placed else 2
				fsb.border_width_right = 3 if has_placed else 2
				fsb.border_width_top = 3 if has_placed else 2
				fsb.border_width_bottom = 3 if has_placed else 2
				fsb.corner_radius_top_left = 0
				fsb.corner_radius_top_right = 0
				fsb.corner_radius_bottom_left = 0
				fsb.corner_radius_bottom_right = 0
				fsb.border_color = Color(highlight_col.r, highlight_col.g, highlight_col.b, 0.90 if has_placed else 0.78)
				fsb.shadow_color = Color(highlight_col.r, highlight_col.g, highlight_col.b, 0.34)
				fsb.shadow_size = 4
				fsb.shadow_offset = Vector2.ZERO
				sel_frame.add_theme_stylebox_override("panel", fsb)
				sel_frame.visible = true
		elif locked_by_other_team:
			sb.bg_color = Color(0.04, 0.03, 0.05, 0.92)
			sb.border_width_left = 1
			sb.border_width_right = 1
			sb.border_width_top = 1
			sb.border_width_bottom = 1
			sb.border_color = Color(0.95, 0.24, 0.34, 0.45)
			if is_instance_valid(sel_frame):
				sel_frame.visible = false
		else:
			sb.bg_color = Color(0.035, 0.052, 0.098, 0.90)
			sb.border_width_left = 1
			sb.border_width_right = 1
			sb.border_width_top = 1
			sb.border_width_bottom = 1
			sb.border_color = Color(base_col.r, base_col.g, base_col.b, 0.28)
			if is_instance_valid(sel_frame):
				sel_frame.visible = false
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)

	# 2. Actualizar los pedestales en orden fijo (P1 -> P4) sin reordenar al elegir
	_ensure_pedestals(active.size())
	var half: int = active.size() / 2
	_slot_to_pedestal.clear()
	for i in range(mini(active.size(), _pedestals.size())):
		_slot_to_pedestal[i] = i
		var s: Dictionary = active[i]
		var dt: String = String(s["device_type"])
		var is_picked: bool = bool(s.get("picked", false))
		var cur_entry: String = String(_slot_cursor.get(i, _get_first_valid_entry()))
		if _is_center_btn_id(cur_entry):
			cur_entry = String(_slot_last_char.get(i, _get_first_valid_entry()))
		var is_rnd_hover: bool = (not is_picked) and (cur_entry == "random") and (dt != "empty")
		var display_cid: String = String(s["character_id"]) if is_picked else ("" if is_rnd_hover else _tile_char_id(cur_entry))
		var pcol: Color = GameConfig.get_player_color(i, dt)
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
		var eff_team: String = GameConfig.get_slot_effective_team(s) if is_picked else _tile_forced_team(cur_entry)
		_pedestals[i].update_state(
			i,
			String(s["tag"]),
			dt,
			dev_lbl,
			display_cid,
			is_picked,
			is_rnd_hover,
			face_left,
			pcol,
			eff_team,
			GameConfig.is_slot_waiting_rebind(i)
		)


func _refresh_ready_banner_prompts(fug: int, sec: int) -> void:
	if not is_instance_valid(_ready_banner_row):
		return
	for ch in _ready_banner_row.get_children():
		ch.queue_free()

	var l1 := Label.new()
	l1.text = "⚡ ¡LISTO PARA COMBATIR! (%d vs %d) — PULSA" % [fug, sec]
	l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l1.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l1.add_theme_font_size_override("font_size", 15)
	l1.add_theme_color_override("font_color", Color(1.0, 0.98, 0.88, 1.0))
	l1.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	l1.add_theme_constant_override("outline_size", 6)
	_ready_banner_row.add_child(l1)

	var fam: String = GameConfig.get_primary_controller_family()
	_ready_banner_row.add_child(ControllerPrompts.create_action_glyph("confirm", 24, fam))
	if fam != "keyboard":
		var slash := Label.new()
		slash.text = "/"
		slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slash.add_theme_font_size_override("font_size", 15)
		slash.add_theme_color_override("font_color", Color(1.0, 0.90, 0.45, 1.0))
		slash.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
		slash.add_theme_constant_override("outline_size", 5)
		_ready_banner_row.add_child(slash)
		_ready_banner_row.add_child(ControllerPrompts.create_action_glyph("pause", 24, fam))

	var l2 := Label.new()
	l2.text = "⚡"
	l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l2.add_theme_font_size_override("font_size", 15)
	l2.add_theme_color_override("font_color", Color(1.0, 0.98, 0.88, 1.0))
	l2.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	l2.add_theme_constant_override("outline_size", 6)
	_ready_banner_row.add_child(l2)


func _style_format_btn(btn: Button, selected: bool) -> void:
	var sb := StyleBoxTexture.new()
	sb.texture = TEX_BTN_GOLD if selected else TEX_BTN_STEEL
	sb.texture_margin_left = 8
	sb.texture_margin_right = 8
	sb.texture_margin_top = 8
	sb.texture_margin_bottom = 8
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)

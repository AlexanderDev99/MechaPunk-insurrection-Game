extends Control

## Paso 1 (Flujo Super Smash Bros. Ultimate): SELECCIÓN DE ESCENARIO — MechaPunk Insurrection
## Primero eliges el Escenario (Aleatorio, Sector Fundición o Línea de Ensamblaje) y las reglas,
## y al pulsar [A] o clic pasas directo a la pantalla de Selección de Luchadores.

const MINIMAP_SCRIPT: GDScript = preload("res://scripts_3d/menus/arena_minimap_preview.gd")
const TEX_BTN_STEEL: Texture2D = preload("res://assets/ui/pixel/ui_btn_steel.png")
const TEX_BTN_GOLD: Texture2D = preload("res://assets/ui/pixel/ui_btn_gold.png")
const ROUND_PRESETS: Array[float] = [180.0, 90.0, 60.0]

@onready var mode_tag: Label = $MainMargin/VBox/Header/TitleBox/ModeTag
@onready var format_btn: Button = $MainMargin/VBox/Header/FormatBtn
@onready var time_btn: Button = $MainMargin/VBox/Header/TimeBtn
@onready var preview_img: TextureRect = $MainMargin/VBox/Body/PreviewPanel/VBox/PreviewBox/PreviewImg
@onready var random_mark: Label = $MainMargin/VBox/Body/PreviewPanel/VBox/PreviewBox/RandomMark
@onready var minimap_slot: Control = $MainMargin/VBox/Body/PreviewPanel/VBox/PreviewBox/MinimapSlot
@onready var stage_tag: Label = $MainMargin/VBox/Body/PreviewPanel/VBox/StageTag
@onready var stage_name: Label = $MainMargin/VBox/Body/PreviewPanel/VBox/StageName
@onready var stage_desc: Label = $MainMargin/VBox/Body/PreviewPanel/VBox/StageDesc
@onready var stages_scroll: ScrollContainer = $MainMargin/VBox/Body/StagesScroll
@onready var stages_col: VBoxContainer = $MainMargin/VBox/Body/StagesScroll/StagesCol
@onready var back_btn: Button = $MainMargin/VBox/Footer/BackBtn
@onready var hint_lbl: Label = $MainMargin/VBox/Footer/HintLbl

var _stage_buttons: Dictionary = {} # stage_id -> Button
var _difficulty_btn: Button = null
var _footer_prompt_bar: HBoxContainer = null


func _ready() -> void:
	GameConfig.in_match = false
	back_btn.pressed.connect(_go_back)
	format_btn.pressed.connect(_on_cycle_format)
	time_btn.pressed.connect(_on_cycle_time)
	_difficulty_btn = time_btn.duplicate() as Button
	_difficulty_btn.name = "DifficultyBtn"
	time_btn.get_parent().add_child(_difficulty_btn)
	time_btn.get_parent().move_child(_difficulty_btn, time_btn.get_index() + 1)
	_difficulty_btn.pressed.connect(_on_cycle_difficulty)

	var mode_lbl: String = "JUGAR CON LA IA" if GameConfig.game_mode == "vs_ai" else "MULTIJUGADOR LOCAL"
	mode_tag.text = "PASO 1 DE 2  //  %s  —  ESCENARIO → LUCHADORES → ¡COMBATE!" % mode_lbl

	_build_stage_tiles()
	_refresh_rules_ui()
	_update_preview(GameConfig.selected_stage_choice)

	if is_instance_valid(back_btn):
		back_btn.visible = false
	if is_instance_valid(hint_lbl):
		hint_lbl.visible = false
		var footer := back_btn.get_parent() as HBoxContainer
		_footer_prompt_bar = HBoxContainer.new()
		_footer_prompt_bar.name = "FooterPromptBar"
		_footer_prompt_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_footer_prompt_bar.alignment = BoxContainer.ALIGNMENT_END
		footer.add_child(_footer_prompt_bar)
		ControllerPrompts.attach_dynamic_prompt_bar(self, _footer_prompt_bar, [
			{"action": "move", "label": "Elegir"},
			{"action": "confirm", "label": "Confirmar"},
			{"action": "cancel", "label": "Atrás"},
		], 20, 11)

	AudioManager.play_music("select", 0.65)
	AudioManager.attach_ui_sounds(self, [back_btn])

	if _stage_buttons.has(GameConfig.selected_stage_choice):
		(_stage_buttons[GameConfig.selected_stage_choice] as Button).grab_focus()
	elif _stage_buttons.has("random"):
		(_stage_buttons["random"] as Button).grab_focus()


func _input(event: InputEvent) -> void:
	var fallback: Control = _stage_buttons.get("random", back_btn) as Control
	GameConfig.ensure_focus_on_joypad(get_viewport(), event, fallback)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		AudioManager.play_sfx("ui_cancel", -3.0, 0.03)
		get_viewport().set_input_as_handled()
		_go_back()


func _go_back() -> void:
	get_tree().change_scene_to_file("res://scenes_3d/menus/main_menu.tscn")


func _on_cycle_format() -> void:
	var next_fmt: int = 4 if GameConfig.match_slot_count == 2 else (6 if GameConfig.match_slot_count == 4 else 2)
	GameConfig.set_match_format(next_fmt)
	_refresh_rules_ui()


func _on_cycle_time() -> void:
	var idx: int = ROUND_PRESETS.find(GameConfig.round_duration_sec)
	GameConfig.round_duration_sec = ROUND_PRESETS[(idx + 1) % ROUND_PRESETS.size()]
	_refresh_rules_ui()


func _on_cycle_difficulty() -> void:
	GameConfig.cycle_ai_difficulty()
	_refresh_rules_ui()


func _refresh_rules_ui() -> void:
	var half: int = GameConfig.match_slot_count / 2
	format_btn.text = "FORMATO: %dv%d (%d)" % [half, half, GameConfig.match_slot_count]
	var mins: int = int(GameConfig.round_duration_sec) / 60
	var secs: int = int(GameConfig.round_duration_sec) % 60
	time_btn.text = "RELOJ: %02d:%02d" % [mins, secs]
	if is_instance_valid(_difficulty_btn):
		_difficulty_btn.text = GameConfig.get_ai_difficulty_label()


func _build_stage_tiles() -> void:
	for ch in stages_col.get_children():
		ch.queue_free()
	_stage_buttons.clear()
	stages_col.alignment = BoxContainer.ALIGNMENT_BEGIN
	stages_col.add_theme_constant_override("separation", 6)

	var std_arenas: Array[Dictionary] = []
	var extra_theme_arenas: Array[Dictionary] = []
	var extra_moving_arenas: Array[Dictionary] = []
	var extra_transform_arenas: Array[Dictionary] = []
	for a in GameConfig.ARENAS:
		var cat: String = String(a.get("category", "standard"))
		match cat:
			"extra":
				extra_theme_arenas.append(a)
			"extra_moving":
				extra_moving_arenas.append(a)
			"extra_transform":
				extra_transform_arenas.append(a)
			_:
				std_arenas.append(a)

	var total_extra: int = extra_theme_arenas.size() + extra_moving_arenas.size() + extra_transform_arenas.size()

	# 1. Tarjeta ALEATORIO compacta arriba (ruleta de todas las arenas: estándar + extra)
	var total_count: int = GameConfig.ARENAS.size()
	var random_entry: Dictionary = {
		"id": "random",
		"name": "ALEATORIO (RANDOM)",
		"tag": "RULETA DE %d ARENAS // ESTÁNDAR + EXTRA" % total_count,
		"description": "Al iniciar el combate gira un carrusel con las %d arenas (%d estándar + %d extra) y selecciona una al azar." % [total_count, std_arenas.size(), total_extra],
		"preview_path": "res://assets/environment/bg_rooftop_far.png",
		"accent_color": Color(1.0, 0.84, 0.22, 1.0),
		"layout_id": "",
	}
	var rnd_btn: Button = _create_random_banner_button(random_entry)
	stages_col.add_child(rnd_btn)

	# 2. Encabezado + Cuadrícula 3x2 con los 6 escenarios estándar del lore
	stages_col.add_child(_create_section_header("ESCENARIOS ESTÁNDAR (%d)" % std_arenas.size(), Color(0.0, 0.94, 1.0, 0.98)))

	var std_grid := GridContainer.new()
	std_grid.columns = 3
	std_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	std_grid.add_theme_constant_override("h_separation", 8)
	std_grid.add_theme_constant_override("v_separation", 8)
	stages_col.add_child(std_grid)

	for a in std_arenas:
		var tile: Button = _create_stage_grid_tile(a, false)
		std_grid.add_child(tile)

	# 3. Mapas Extra — Temáticos Clásicos (4)
	if not extra_theme_arenas.is_empty():
		stages_col.add_child(_create_section_header("★ MAPAS EXTRA — TEMÁTICOS (%d)" % extra_theme_arenas.size(), Color(1.0, 0.78, 0.08, 1.0)))
		var g1 := _create_extra_grid()
		stages_col.add_child(g1)
		for a in extra_theme_arenas:
			g1.add_child(_create_stage_grid_tile(a, true))

	# 4. Mapas Extra — Con Movimiento (4)
	if not extra_moving_arenas.is_empty():
		stages_col.add_child(_create_section_header("★ MAPAS EXTRA — CON MOVIMIENTO (%d)" % extra_moving_arenas.size(), Color(0.0, 0.94, 1.0, 1.0)))
		var g2 := _create_extra_grid()
		stages_col.add_child(g2)
		for a in extra_moving_arenas:
			g2.add_child(_create_stage_grid_tile(a, true))

	# 5. Mapas Extra — Transformables (4)
	if not extra_transform_arenas.is_empty():
		stages_col.add_child(_create_section_header("★ MAPAS EXTRA — TRANSFORMABLES (%d)" % extra_transform_arenas.size(), Color(1.0, 0.14, 0.48, 1.0)))
		var g3 := _create_extra_grid()
		stages_col.add_child(g3)
		for a in extra_transform_arenas:
			g3.add_child(_create_stage_grid_tile(a, true))


func _create_extra_grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	return g


func _create_section_header(title_text: String, accent: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var lbl := Label.new()
	lbl.text = title_text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", accent)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)

	var line := ColorRect.new()
	line.color = Color(accent.r, accent.g, accent.b, 0.35)
	line.custom_minimum_size = Vector2(0, 2)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	return row


func _make_stage_btn_style(focused: bool, is_extra: bool = false) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = TEX_BTN_GOLD if focused else TEX_BTN_STEEL
	sb.texture_margin_left = 14 if focused else 10
	sb.texture_margin_right = 14 if focused else 10
	sb.texture_margin_top = 12 if focused else 10
	sb.texture_margin_bottom = 12 if focused else 10
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	if is_extra and not focused:
		sb.modulate_color = Color(1.06, 0.96, 1.14, 1.0)
	return sb


func _create_random_banner_button(entry: Dictionary) -> Button:
	var sid: String = String(entry["id"])
	var col: Color = entry["accent_color"]

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 46)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_contents = true
	var sb_n: StyleBoxTexture = _make_stage_btn_style(false, false)
	var sb_f: StyleBoxTexture = _make_stage_btn_style(true, false)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_f)
	btn.add_theme_stylebox_override("focus", sb_f)
	btn.add_theme_stylebox_override("pressed", sb_f)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 12
	hb.offset_top = 5
	hb.offset_right = -12
	hb.offset_bottom = -5

	var q_lbl := Label.new()
	q_lbl.text = "[ ? ]"
	q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q_lbl.add_theme_font_size_override("font_size", 18)
	q_lbl.modulate = col
	q_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(q_lbl)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 1)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(info)

	var t_lbl := Label.new()
	t_lbl.text = String(entry["tag"])
	t_lbl.modulate = col
	t_lbl.add_theme_font_size_override("font_size", 9)
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(t_lbl)

	var n_lbl := Label.new()
	n_lbl.text = String(entry["name"])
	n_lbl.add_theme_font_size_override("font_size", 14)
	n_lbl.clip_text = true
	n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(n_lbl)

	var arrow := Label.new()
	arrow.text = "▶"
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow.add_theme_font_size_override("font_size", 16)
	arrow.modulate = col
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(arrow)

	btn.focus_entered.connect(_update_preview.bind(sid))
	btn.mouse_entered.connect(_update_preview.bind(sid))
	btn.pressed.connect(_select_stage_and_continue.bind(sid))
	_stage_buttons[sid] = btn
	return btn


func _create_stage_grid_tile(entry: Dictionary, is_extra: bool = false) -> Button:
	var sid: String = String(entry["id"])
	var col: Color = entry["accent_color"]

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 102 if is_extra else 104)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.clip_contents = true

	var sb_n: StyleBoxTexture = _make_stage_btn_style(false, is_extra)
	var sb_f: StyleBoxTexture = _make_stage_btn_style(true, is_extra)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_f)
	btn.add_theme_stylebox_override("focus", sb_f)
	btn.add_theme_stylebox_override("pressed", sb_f)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 8
	vb.offset_top = 7
	vb.offset_right = -8
	vb.offset_bottom = -7

	var thumb := TextureRect.new()
	thumb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thumb.custom_minimum_size = Vector2(0, 50)
	thumb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := load(String(entry["preview_path"])) as Texture2D
	if tex:
		thumb.texture = tex
	vb.add_child(thumb)

	var t_lbl := Label.new()
	t_lbl.text = String(entry["tag"])
	t_lbl.modulate = col
	t_lbl.add_theme_font_size_override("font_size", 8)
	t_lbl.clip_text = true
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t_lbl)

	var n_lbl := Label.new()
	n_lbl.text = String(entry["name"])
	n_lbl.add_theme_font_size_override("font_size", 12 if is_extra else 11)
	n_lbl.clip_text = true
	n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(n_lbl)

	btn.focus_entered.connect(_update_preview.bind(sid))
	btn.mouse_entered.connect(_update_preview.bind(sid))
	btn.pressed.connect(_select_stage_and_continue.bind(sid))

	_stage_buttons[sid] = btn
	return btn


func _update_preview(sid: String) -> void:
	for child in minimap_slot.get_children():
		child.queue_free()

	if sid == "random":
		var tex := load("res://assets/ui/portada_mechapunk.png") as Texture2D
		preview_img.texture = tex
		preview_img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		preview_img.modulate = Color(0.45, 0.40, 0.65, 0.68)
		random_mark.visible = true
		stage_tag.text = "RULETA DE %d ARENAS // ALEATORIO" % GameConfig.ARENAS.size()
		stage_tag.modulate = Color(1.0, 0.78, 0.08, 1.0)
		stage_name.text = "[?] ESCENARIO ALEATORIO"
		stage_desc.text = "Al comenzar la partida girará el carrusel con las %d arenas (6 estándar + %d mapas extra) y elegirá una al azar." % [GameConfig.ARENAS.size(), GameConfig.ARENAS.size() - 6]
		return

	var a: Dictionary = GameConfig.get_arena(sid)
	var tex := load(String(a["preview_path"])) as Texture2D
	preview_img.texture = tex
	preview_img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview_img.modulate = Color.WHITE
	random_mark.visible = false
	stage_tag.text = String(a["tag"])
	stage_tag.modulate = a["accent_color"]
	stage_name.text = String(a["name"])
	stage_desc.text = String(a["description"])

	var minimap: Control = MINIMAP_SCRIPT.new()
	minimap.set("layout_id", String(a["layout_id"]))
	minimap.set("accent_color", a["accent_color"])
	minimap_slot.add_child(minimap)
	minimap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _select_stage_and_continue(sid: String) -> void:
	GameConfig.selected_stage_choice = sid
	if sid != "random":
		GameConfig.selected_arena_id = sid
	GameConfig.reset_human_picks()
	get_tree().change_scene_to_file("res://scenes_3d/menus/fighter_select.tscn")

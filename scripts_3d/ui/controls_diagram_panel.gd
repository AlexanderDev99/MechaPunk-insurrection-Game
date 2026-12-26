extends Control
class_name ControlsDiagramPanel

## ControlsDiagramPanel — Diagrama visual reutilizable de mapeo para Xbox, PlayStation y Teclado.
## Muestra las imágenes pre-renderizadas de mapeo Xbox/PS (con líneas y puntos exactos sin cruces)
## y keycaps pixel-art para Teclado, adaptándose en vivo al primer mando (priorizando Xbox).

const TEX_BTN_STEEL: Texture2D = preload("res://assets/ui/pixel/ui_btn_steel.png")
const TEX_BTN_GOLD: Texture2D = preload("res://assets/ui/pixel/ui_btn_gold.png")
const TEX_PANEL_CYAN: Texture2D = preload("res://assets/ui/pixel/ui_panel_cyan.png")
const TEX_XBOX_MAP: Texture2D = preload("res://assets/ui/controllers/xbox_mapping_diagram.png")
const TEX_PS_MAP: Texture2D = preload("res://assets/ui/controllers/ps_mapping_diagram.png")

var _mode: String = "auto" # "auto", "xbox", "playstation", "keyboard"
var _tab_buttons: Dictionary = {}
var _status_lbl: Label = null
var _gamepad_view: Control = null
var _keyboard_view: Control = null
var _mapping_tex_rect: TextureRect = null
var _techniques_bar: HBoxContainer = null
var _kb_left_col: VBoxContainer = null
var _kb_right_col: VBoxContainer = null


class GridBackdrop extends Control:
	func _draw() -> void:
		var rect := size
		if rect.x < 100.0 or rect.y < 100.0:
			return
		var grid_c := Color(0.0, 0.92, 1.0, 0.06)
		var gx: float = 36.0
		while gx < rect.x:
			draw_line(Vector2(gx, 0.0), Vector2(gx, rect.y), grid_c, 1.0)
			gx += 36.0
		var gy: float = 36.0
		while gy < rect.y:
			draw_line(Vector2(0.0, gy), Vector2(rect.x, gy), grid_c, 1.0)
			gy += 36.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_ui()
	_refresh_view()
	GameConfig.controller_prompts_changed.connect(_on_prompts_changed)


func _exit_tree() -> void:
	if GameConfig.controller_prompts_changed.is_connected(_on_prompts_changed):
		GameConfig.controller_prompts_changed.disconnect(_on_prompts_changed)


func _on_prompts_changed(_fam: String) -> void:
	if _mode == "auto":
		_refresh_view()
	else:
		_refresh_status_only()


func set_mode(new_mode: String) -> void:
	_mode = new_mode
	_refresh_view()


func cycle_mode(step_dir: int = 1) -> void:
	var order: Array[String] = ["auto", "xbox", "playstation", "keyboard"]
	var idx: int = order.find(_mode)
	if idx == -1:
		idx = 0
	set_mode(order[posmod(idx + step_dir, order.size())])


func grab_default_focus() -> void:
	if _tab_buttons.has("auto"):
		(_tab_buttons["auto"] as Button).grab_focus()


func _resolved_family() -> String:
	if _mode == "auto":
		return GameConfig.get_primary_controller_family()
	return _mode


func _build_ui() -> void:
	var root_vb := VBoxContainer.new()
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.add_theme_constant_override("separation", 10)
	add_child(root_vb)

	# --- Fila superior: Selector de vista + Estado detectado ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root_vb.add_child(top_bar)

	var tabs := [
		{"id": "auto", "text": "AUTO (DETECTADO)"},
		{"id": "xbox", "text": "XBOX"},
		{"id": "playstation", "text": "PLAYSTATION"},
		{"id": "keyboard", "text": "TECLADO"},
	]
	for t in tabs:
		var btn := Button.new()
		btn.text = String(t["text"])
		btn.custom_minimum_size = Vector2(124, 34)
		btn.add_theme_font_size_override("font_size", 11)
		_apply_tab_style(btn, false)
		var tid := String(t["id"])
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click", -3.0, 0.03)
			set_mode(tid)
		)
		top_bar.add_child(btn)
		_tab_buttons[tid] = btn

	var tab_list: Array[Button] = [
		_tab_buttons["auto"],
		_tab_buttons["xbox"],
		_tab_buttons["playstation"],
		_tab_buttons["keyboard"],
	]
	for i in range(tab_list.size()):
		tab_list[i].focus_neighbor_left = tab_list[(i - 1 + tab_list.size()) % tab_list.size()].get_path()
		tab_list[i].focus_neighbor_right = tab_list[(i + 1) % tab_list.size()].get_path()

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)

	var status_pill := PanelContainer.new()
	var sb_st := StyleBoxFlat.new()
	sb_st.bg_color = Color(0.04, 0.05, 0.14, 0.92)
	sb_st.border_width_left = 3
	sb_st.border_width_right = 2
	sb_st.border_width_top = 2
	sb_st.border_width_bottom = 2
	sb_st.border_color = Color(0.0, 0.92, 1.0, 0.85)
	sb_st.content_margin_left = 10.0
	sb_st.content_margin_right = 10.0
	sb_st.content_margin_top = 4.0
	sb_st.content_margin_bottom = 4.0
	status_pill.add_theme_stylebox_override("panel", sb_st)
	top_bar.add_child(status_pill)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24, 1.0))
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_pill.add_child(_status_lbl)

	# --- Contenedor central del diagrama ---
	var stage_panel := PanelContainer.new()
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb_stage := StyleBoxTexture.new()
	sb_stage.texture = TEX_PANEL_CYAN
	sb_stage.texture_margin_left = 24
	sb_stage.texture_margin_right = 24
	sb_stage.texture_margin_top = 22
	sb_stage.texture_margin_bottom = 22
	sb_stage.content_margin_left = 14
	sb_stage.content_margin_right = 14
	sb_stage.content_margin_top = 12
	sb_stage.content_margin_bottom = 12
	stage_panel.add_theme_stylebox_override("panel", sb_stage)
	root_vb.add_child(stage_panel)

	var stage_inner := Control.new()
	stage_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_inner.clip_contents = true
	stage_panel.add_child(stage_inner)

	var bg_grid := GridBackdrop.new()
	bg_grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_inner.add_child(bg_grid)

	# Vista Mando (Imagen compuesta sin cruces ni desalineaciones)
	_gamepad_view = Control.new()
	_gamepad_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage_inner.add_child(_gamepad_view)

	_mapping_tex_rect = TextureRect.new()
	_mapping_tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mapping_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mapping_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_mapping_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_mapping_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gamepad_view.add_child(_mapping_tex_rect)

	# Vista Teclado
	_keyboard_view = HBoxContainer.new()
	_keyboard_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_keyboard_view.add_theme_constant_override("separation", 24)
	_keyboard_view.visible = false
	stage_inner.add_child(_keyboard_view)

	_kb_left_col = VBoxContainer.new()
	_kb_left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kb_left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_kb_left_col.add_theme_constant_override("separation", 8)
	_keyboard_view.add_child(_kb_left_col)

	_kb_right_col = VBoxContainer.new()
	_kb_right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kb_right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_kb_right_col.add_theme_constant_override("separation", 8)
	_keyboard_view.add_child(_kb_right_col)

	# --- Franja inferior: Combos ---
	var tech_panel := PanelContainer.new()
	var sb_tech := StyleBoxFlat.new()
	sb_tech.bg_color = Color(0.05, 0.04, 0.13, 0.94)
	sb_tech.border_width_left = 4
	sb_tech.border_width_right = 4
	sb_tech.border_width_top = 2
	sb_tech.border_width_bottom = 2
	sb_tech.border_color = Color(1.0, 0.78, 0.12, 0.92)
	sb_tech.content_margin_left = 12.0
	sb_tech.content_margin_right = 12.0
	sb_tech.content_margin_top = 7.0
	sb_tech.content_margin_bottom = 7.0
	tech_panel.add_theme_stylebox_override("panel", sb_tech)
	root_vb.add_child(tech_panel)

	var tech_vb := VBoxContainer.new()
	tech_vb.add_theme_constant_override("separation", 4)
	tech_panel.add_child(tech_vb)

	var tech_title := Label.new()
	tech_title.text = "COMBOS"
	tech_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tech_title.add_theme_font_size_override("font_size", 11)
	tech_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24, 1.0))
	tech_vb.add_child(tech_title)

	_techniques_bar = HBoxContainer.new()
	_techniques_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	tech_vb.add_child(_techniques_bar)


func _apply_tab_style(btn: Button, active: bool) -> void:
	var sb_n := StyleBoxTexture.new()
	sb_n.texture = TEX_BTN_GOLD if active else TEX_BTN_STEEL
	sb_n.texture_margin_left = 12
	sb_n.texture_margin_right = 12
	sb_n.texture_margin_top = 10
	sb_n.texture_margin_bottom = 10
	sb_n.content_margin_left = 12
	sb_n.content_margin_right = 12
	sb_n.content_margin_top = 6
	sb_n.content_margin_bottom = 6

	var sb_f := StyleBoxTexture.new()
	sb_f.texture = TEX_BTN_GOLD
	sb_f.texture_margin_left = 16
	sb_f.texture_margin_right = 16
	sb_f.texture_margin_top = 12
	sb_f.texture_margin_bottom = 12
	sb_f.content_margin_left = 12
	sb_f.content_margin_right = 12
	sb_f.content_margin_top = 6
	sb_f.content_margin_bottom = 6

	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_f)
	btn.add_theme_stylebox_override("focus", sb_f)
	btn.add_theme_stylebox_override("pressed", sb_f)
	btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.45, 1.0) if active else Color(0.88, 0.95, 1.0, 1.0))


func _refresh_status_only() -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = GameConfig.get_controller_status_label()


func _refresh_view() -> void:
	_refresh_status_only()
	for tid in _tab_buttons.keys():
		_apply_tab_style(_tab_buttons[tid] as Button, String(tid) == _mode)

	var fam: String = _resolved_family()
	var is_kb: bool = (fam == "keyboard")
	_gamepad_view.visible = not is_kb
	_keyboard_view.visible = is_kb

	if is_kb:
		_populate_keyboard_view()
	else:
		_mapping_tex_rect.texture = TEX_PS_MAP if fam == "playstation" else TEX_XBOX_MAP

	ControllerPrompts.populate_prompt_bar(_techniques_bar, [
		{"actions": ["move_up", "attack_basic"], "label": "Uppercut"},
		{"actions": ["move_down", "attack_basic"], "label": "Barrida / Meteoro"},
		{"actions": ["dash", "attack_basic"], "label": "Dash Strike"},
		{"action": "block", "label": "Parry Perfecto (0.16s)"},
	], 20, 11, fam)


func _populate_keyboard_view() -> void:
	for ch in _kb_left_col.get_children():
		ch.queue_free()
	for ch in _kb_right_col.get_children():
		ch.queue_free()

	var h1 := Label.new()
	h1.text = "MOVIMIENTO, SALTO Y DEFENSA (TECLADO)"
	h1.add_theme_font_size_override("font_size", 13)
	h1.add_theme_color_override("font_color", Color(0.0, 0.94, 1.0, 1.0))
	_kb_left_col.add_child(h1)

	_kb_left_col.add_child(_make_kb_card("A / D  o  ← / →", "MOVERSE", "Desplazamiento lateral y carrera"))
	_kb_left_col.add_child(_make_kb_card("W / ESPACIO / ARR", "SALTO / DOBLE SALTO", "Salto parabólico y Front Flip"))
	_kb_left_col.add_child(_make_kb_card("S / ABJ", "CAÍDA RÁPIDA / BARRIDA", "Acelera caída aérea · +Golpe = Barrida"))
	_kb_left_col.add_child(_make_kb_card("SHIFT / L", "SLIDE DASH", "Esquiva invulnerable (+ Golpe = Dash Strike)"))
	_kb_left_col.add_child(_make_kb_card("C / CTRL / U", "ESCUDO · +IA (MENÚ)", "Bloqueo / Parry · Local: Completar con IA"))
	_kb_left_col.add_child(_make_kb_card("TAB", "UBICAR · 1v1/2v2/3v3", "Baliza en pelea · Cambia formato en selección"))

	var h2 := Label.new()
	h2.text = "COMBATE, ARMAS Y MENÚS (TECLADO / RATÓN)"
	h2.add_theme_font_size_override("font_size", 13)
	h2.add_theme_color_override("font_color", Color(1.0, 0.24, 0.56, 1.0))
	_kb_right_col.add_child(h2)

	_kb_right_col.add_child(_make_kb_card("J / Z / CLIC IZQ", "COMBO x3 · ARMA (X)", "Jab → Gancho → Finisher · Ráfaga / Martillo / Granada"))
	_kb_right_col.add_child(_make_kb_card("I / E", "PATADA VOLADORA", "Alcance medio y remate aéreo"))
	_kb_right_col.add_child(_make_kb_card("K / X / CLIC DER", "CARGADO · ARMA (B)", "Mantén: Bola Plasma / Martillo Cargado / Roba Tarjeta"))
	_kb_right_col.add_child(_make_kb_card("H", "CAMBIAR DISP. / AYUDA", "Local: Mando ↔ Teclado · Pelea: Controles"))
	_kb_right_col.add_child(_make_kb_card("ENTER / ESC / F", "ACEPTAR / PAUSA / IA", "Confirmar · Pausa / Atrás · Dif. IA (F) · FPS (F3)"))


func _make_kb_card(key_label: String, title_txt: String, sub_txt: String) -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.055, 0.14, 0.92)
	sb.border_width_left = 4
	sb.border_width_right = 2
	sb.border_width_top = 1
	sb.border_width_bottom = 2
	sb.border_color = Color(0.0, 0.88, 1.0, 0.85)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	panel.add_child(hb)

	var cap := ControllerPrompts.create_keycap(key_label, 26, Color(1.0, 0.82, 0.16, 0.95))
	cap.custom_minimum_size.x = 134.0
	hb.add_child(cap)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 1)
	hb.add_child(vb)

	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.add_theme_font_size_override("font_size", 11)
	t_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 1.0))
	vb.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = sub_txt
	s_lbl.add_theme_font_size_override("font_size", 10)
	s_lbl.add_theme_color_override("font_color", Color(0.72, 0.84, 0.96, 0.92))
	s_lbl.clip_text = true
	vb.add_child(s_lbl)

	return panel

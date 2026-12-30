extends Control
class_name MapCarouselOverlay

## Carrusel Aleatorio de Arenas — MECHAPUNK INSURRECTION
## Se despliega sobre la pantalla de selección de personajes oscurecida, gira todas las arenas
## con desaceleración estilo ruleta arcade, resalta la elegida aleatoriamente y lanza la partida.

const CARD_W: float = 310.0
const MINIMAP_SCRIPT: GDScript = preload("res://scripts_3d/menus/arena_minimap_preview.gd")
const TEX_PANEL_CYAN: Texture2D = preload("res://assets/ui/pixel/ui_panel_cyan.png")
const CARD_H: float = 248.0
const CARD_GAP: float = 18.0
const STRIDE: float = CARD_W + CARD_GAP
const TOTAL_CARDS: int = 26
const WIN_INDEX: int = 19
const SPIN_DURATION: float = 2.75

var _backdrop: ColorRect = null
var _viewport_box: Control = null
var _strip: Control = null
var _result_lbl: Label = null
var _summary_lbl: Label = null
var _card_panels: Array[PanelContainer] = []
var _card_arenas: Array[Dictionary] = []

var _chosen_arena: Dictionary = {}
var _spinning: bool = false
var _spin_elapsed: float = 0.0
var _start_x: float = 0.0
var _target_x: float = 0.0
var _last_center_idx: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 60
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func _input(event: InputEvent) -> void:
	# Bloquea entradas al menú subyacente mientras la ruleta está en curso
	if visible:
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.025, 0.015, 0.068, 0.0)
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(980, 430)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	center.add_child(vbox)

	var title := Label.new()
	title.text = "⚡  SELECCIÓN ALEATORIA DE ARENA  ⚡"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3, 1.0))
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 6)
	vbox.add_child(title)

	_summary_lbl = Label.new()
	_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_lbl.add_theme_font_size_override("font_size", 13)
	_summary_lbl.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0, 0.95))
	vbox.add_child(_summary_lbl)

	var top_arrow := Label.new()
	top_arrow.text = "▼"
	top_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_arrow.add_theme_font_size_override("font_size", 22)
	top_arrow.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25, 1.0))
	vbox.add_child(top_arrow)

	var frame_panel := PanelContainer.new()
	frame_panel.custom_minimum_size = Vector2(960, CARD_H + 34)
	frame_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb_frame := StyleBoxTexture.new()
	sb_frame.texture = TEX_PANEL_CYAN
	sb_frame.texture_margin_left = 24
	sb_frame.texture_margin_right = 24
	sb_frame.texture_margin_top = 22
	sb_frame.texture_margin_bottom = 22
	sb_frame.content_margin_left = 14
	sb_frame.content_margin_right = 14
	sb_frame.content_margin_top = 16
	sb_frame.content_margin_bottom = 16
	frame_panel.add_theme_stylebox_override("panel", sb_frame)
	vbox.add_child(frame_panel)

	_viewport_box = Control.new()
	_viewport_box.clip_contents = true
	_viewport_box.custom_minimum_size = Vector2(932, CARD_H + 6)
	frame_panel.add_child(_viewport_box)

	_strip = Control.new()
	_strip.position = Vector2.ZERO
	_viewport_box.add_child(_strip)

	# Guía luminosa central fija sobre el carrusel
	var center_guide := ColorRect.new()
	center_guide.color = Color(1.0, 0.88, 0.25, 0.55)
	center_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport_box.add_child(center_guide)
	center_guide.anchor_left = 0.5
	center_guide.anchor_right = 0.5
	center_guide.anchor_top = 0.0
	center_guide.anchor_bottom = 1.0
	center_guide.offset_left = -2.0
	center_guide.offset_right = 2.0
	center_guide.offset_top = 0.0
	center_guide.offset_bottom = 0.0

	var bot_arrow := Label.new()
	bot_arrow.text = "▲"
	bot_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bot_arrow.add_theme_font_size_override("font_size", 22)
	bot_arrow.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25, 1.0))
	vbox.add_child(bot_arrow)

	_result_lbl = Label.new()
	_result_lbl.text = "GIRANDO RULETA DE ARENAS..."
	_result_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_lbl.add_theme_font_size_override("font_size", 20)
	_result_lbl.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0, 1.0))
	_result_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_result_lbl.add_theme_constant_override("outline_size", 5)
	vbox.add_child(_result_lbl)


func start_random_spin(summary_text: String = "") -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_summary_lbl.text = summary_text
	_chosen_arena = GameConfig.pick_random_arena(false)
	_populate_cards()

	var bg_tw := create_tween()
	bg_tw.tween_property(_backdrop, "color:a", 0.86, 0.25)

	# Esperar dos fotogramas para garantizar que el contenedor tome su tamaño real centrado
	await get_tree().process_frame
	await get_tree().process_frame
	var vp_w: float = maxf(_viewport_box.size.x, 932.0)
	_start_x = (vp_w * 0.5) - (1.0 * STRIDE + CARD_W * 0.5)
	_target_x = (vp_w * 0.5) - (float(WIN_INDEX) * STRIDE + CARD_W * 0.5)
	_strip.position = Vector2(_start_x, 3.0)
	_spin_elapsed = 0.0
	_last_center_idx = -1
	_spinning = true


func _populate_cards() -> void:
	for child in _strip.get_children():
		child.queue_free()
	_card_panels.clear()
	_card_arenas.clear()

	var arenas: Array[Dictionary] = GameConfig.ARENAS
	var offset: int = randi() % maxi(arenas.size(), 1)

	for i in range(TOTAL_CARDS):
		var a: Dictionary = _chosen_arena if i == WIN_INDEX else arenas[(i + offset) % arenas.size()]
		_card_arenas.append(a)
		var card := _make_arena_card(a, false)
		card.position = Vector2(float(i) * STRIDE, 0.0)
		card.size = Vector2(CARD_W, CARD_H)
		_strip.add_child(card)
		_card_panels.append(card)


func _make_arena_card(a: Dictionary, highlighted: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(CARD_W, CARD_H)
	panel.clip_contents = true
	_apply_card_style(panel, a["accent_color"], highlighted)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 152)
	holder.clip_contents = true
	vb.add_child(holder)

	var img := TextureRect.new()
	img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var tex := load(String(a["preview_path"])) as Texture2D
	if tex:
		img.texture = tex
	holder.add_child(img)
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var minimap: Control = MINIMAP_SCRIPT.new()
	minimap.set("layout_id", String(a["layout_id"]))
	minimap.set("accent_color", a["accent_color"])
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	minimap.offset_left = -124
	minimap.offset_top = -70
	minimap.offset_right = -6
	minimap.offset_bottom = -6
	holder.add_child(minimap)

	var tag := Label.new()
	tag.text = String(a["tag"])
	tag.modulate = a["accent_color"]
	tag.add_theme_font_size_override("font_size", 10)
	vb.add_child(tag)

	var name_lbl := Label.new()
	name_lbl.text = String(a["name"])
	name_lbl.add_theme_font_size_override("font_size", 19)
	vb.add_child(name_lbl)

	return panel


func _apply_card_style(panel: PanelContainer, col: Color, highlighted: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.corner_radius_top_left = 8
	sb.corner_radius_bottom_right = 8
	sb.corner_detail = 1
	if highlighted:
		sb.bg_color = Color(0.11, 0.06, 0.24, 0.98)
		sb.border_width_left = 5
		sb.border_width_right = 5
		sb.border_width_top = 5
		sb.border_width_bottom = 5
		sb.border_color = Color(1.0, 0.80, 0.08, 1.0)
		sb.shadow_color = Color(0.0, 0.94, 1.0, 0.55)
		sb.shadow_size = 3
		sb.shadow_offset = Vector2(4, 4)
	else:
		sb.bg_color = Color(0.045, 0.035, 0.11, 0.95)
		sb.border_width_left = 3
		sb.border_width_right = 3
		sb.border_width_top = 3
		sb.border_width_bottom = 3
		sb.border_color = Color(col.r, col.g, col.b, 0.82)
	panel.add_theme_stylebox_override("panel", sb)


func _process(delta: float) -> void:
	if not _spinning:
		return

	_spin_elapsed += delta
	var t: float = clampf(_spin_elapsed / SPIN_DURATION, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - t, 4.2)
	_strip.position.x = lerpf(_start_x, _target_x, eased)

	var vp_w: float = maxf(_viewport_box.size.x, 932.0)
	var center_idx: int = clampi(int(roundf(((vp_w * 0.5) - _strip.position.x - CARD_W * 0.5) / STRIDE)), 0, TOTAL_CARDS - 1)
	if center_idx != _last_center_idx:
		if _last_center_idx >= 0 and _last_center_idx < _card_panels.size():
			_apply_card_style(_card_panels[_last_center_idx], _card_arenas[_last_center_idx]["accent_color"], false)
		_last_center_idx = center_idx
		if center_idx < _card_panels.size():
			_apply_card_style(_card_panels[center_idx], _card_arenas[center_idx]["accent_color"], true)
			_result_lbl.text = "»  %s  «" % String(_card_arenas[center_idx]["name"])
			AudioManager.play_sfx("ui_move", -4.0, 0.02)

	if t >= 1.0:
		_spinning = false
		_strip.position.x = _target_x
		_on_spin_finished()


func _on_spin_finished() -> void:
	AudioManager.play_sfx("countdown_go", -0.5, 0.0)
	AudioManager.play_sfx("keycard_pickup", -2.5, 0.0)

	for i in range(_card_panels.size()):
		var p: PanelContainer = _card_panels[i]
		if i == WIN_INDEX:
			_apply_card_style(p, _chosen_arena["accent_color"], true)
			p.pivot_offset = p.size * 0.5
			var pop := create_tween()
			pop.tween_property(p, "scale", Vector2(1.08, 1.08), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pop.tween_property(p, "scale", Vector2(1.04, 1.04), 0.25)
		else:
			p.modulate = Color(0.4, 0.44, 0.52, 0.65)

	_result_lbl.text = "★  ARENA SELECCIONADA: %s  —  ¡A COMBATIR!  ★" % String(_chosen_arena["name"])
	_result_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.3, 1.0))

	await get_tree().create_timer(1.10).timeout
	VsTransitionOverlay.launch_to_arena(get_tree(), _chosen_arena)

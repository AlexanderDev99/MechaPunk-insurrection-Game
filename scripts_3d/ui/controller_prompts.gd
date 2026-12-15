extends RefCounted
class_name ControllerPrompts

## ControllerPrompts — Biblioteca centralizada de iconos dinámicos Xbox / PlayStation / Teclado.
## Selecciona automáticamente el set de iconos según GameConfig.get_primary_controller_family()
## (primer control conectado; prioridad Xbox si hay varios controles distintos conectados).

const XBOX_ROOT := "res://assets/ui/controllers/xbox/"
const PS_ROOT := "res://assets/ui/controllers/playstation/"

const XBOX_ICONS: Dictionary = {
	"confirm": XBOX_ROOT + "Button A.png",
	"jump": XBOX_ROOT + "Button A.png",
	"cancel": XBOX_ROOT + "Button B.png",
	"attack_heavy": XBOX_ROOT + "Button B.png",
	"attack_basic": XBOX_ROOT + "Button X.png",
	"attack_kick": XBOX_ROOT + "Button Y.png",
	"block": XBOX_ROOT + "left-bumper.png",
	"block_alt": XBOX_ROOT + "left-trigger.png",
	"dash": XBOX_ROOT + "right-bumper.png",
	"dash_alt": XBOX_ROOT + "right-trigger.png",
	"move": XBOX_ROOT + "left-joystick-all.png",
	"move_up": XBOX_ROOT + "left-joystick-up.png",
	"move_down": XBOX_ROOT + "left-joystick-down.png",
	"dpad": XBOX_ROOT + "dpad.png",
	"ping": XBOX_ROOT + "left-joystick-press.png",
	"pause": XBOX_ROOT + "menu.png",
	"view": XBOX_ROOT + "view.png",
	"diagram": XBOX_ROOT + "XboxOne_Diagram.png",
}

const PS_ICONS: Dictionary = {
	"confirm": PS_ROOT + "plain-cross.png",
	"jump": PS_ROOT + "plain-cross.png",
	"cancel": PS_ROOT + "plain-circle.png",
	"attack_heavy": PS_ROOT + "plain-circle.png",
	"attack_basic": PS_ROOT + "plain-square.png",
	"attack_kick": PS_ROOT + "plain-triangle.png",
	"block": PS_ROOT + "plain-L1.png",
	"block_alt": PS_ROOT + "plain-L2.png",
	"dash": PS_ROOT + "plain-R1.png",
	"dash_alt": PS_ROOT + "plain-R2.png",
	"move": PS_ROOT + "plain-L.png",
	"move_up": PS_ROOT + "plain-top.png",
	"move_down": PS_ROOT + "plain-bottom.png",
	"dpad": PS_ROOT + "plain-top.png",
	"ping": PS_ROOT + "press-L3.png",
	"pause": PS_ROOT + "plain-big-option.png",
	"view": PS_ROOT + "plain-small-PS.png",
	"diagram": PS_ROOT + "ps_diagram.png",
}

const PS_TINTS: Dictionary = {
	"confirm": Color(0.58, 0.84, 1.0, 1.0),
	"jump": Color(0.58, 0.84, 1.0, 1.0),
	"cancel": Color(1.0, 0.52, 0.56, 1.0),
	"attack_heavy": Color(1.0, 0.52, 0.56, 1.0),
	"attack_basic": Color(0.92, 0.62, 1.0, 1.0),
	"attack_kick": Color(0.54, 1.0, 0.78, 1.0),
}

const KB_KEYS: Dictionary = {
	"confirm": "ENTER",
	"cancel": "ESC",
	"jump": "W / ESPACIO",
	"attack_basic": "J",
	"attack_kick": "I / E",
	"attack_heavy": "K",
	"block": "C / CTRL",
	"block_alt": "U",
	"dash": "SHIFT",
	"dash_alt": "L",
	"move": "A / D",
	"move_up": "W / ARR",
	"move_down": "S / ABJ",
	"dpad": "WASD",
	"ping": "TAB",
	"pause": "ESC",
	"view": "H",
	"fullscreen": "F11",
	"rematch": "R",
}

static var _tex_cache: Dictionary = {}


static func get_icon_texture(action_id: String, family: String = "") -> Texture2D:
	var fam: String = family if not family.is_empty() else GameConfig.get_primary_controller_family()
	var table: Dictionary = PS_ICONS if fam == "playstation" else XBOX_ICONS
	if not table.has(action_id):
		return null
	var path: String = String(table[action_id])
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex := load(path) as Texture2D
	if tex:
		_tex_cache[path] = tex
	return tex


static func get_diagram_texture(family: String = "") -> Texture2D:
	var fam: String = family if not family.is_empty() else GameConfig.get_primary_controller_family()
	if fam == "keyboard":
		return null
	return get_icon_texture("diagram", fam)


static func create_keycap(key_text: String, height_px: int = 22, accent: Color = Color(0.0, 0.92, 1.0, 0.95)) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size = Vector2(maxf(float(height_px), 22.0), float(height_px))

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.16, 0.96)
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 3
	sb.border_color = accent
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	p.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = key_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", maxi(9, int(roundf(float(height_px) * 0.46))))
	lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05, 1.0))
	lbl.add_theme_constant_override("outline_size", 3)
	p.add_child(lbl)
	return p


static func create_action_glyph(action_id: String, icon_size: int = 22, family: String = "") -> Control:
	var fam: String = family if not family.is_empty() else GameConfig.get_primary_controller_family()
	if fam == "keyboard" or action_id in ["fullscreen", "rematch"]:
		var key_str: String = String(KB_KEYS.get(action_id, action_id.to_upper()))
		return create_keycap(key_str, icon_size)

	var tex: Texture2D = get_icon_texture(action_id, fam)
	if tex == null:
		return create_keycap(String(KB_KEYS.get(action_id, action_id.to_upper())), icon_size)

	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = tex
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var is_wide: bool = action_id in ["block", "dash", "block_alt", "dash_alt", "pause"]
	tr.custom_minimum_size = Vector2(float(icon_size) * (1.28 if is_wide else 1.0), float(icon_size))
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if fam == "playstation" and PS_TINTS.has(action_id):
		tr.modulate = PS_TINTS[action_id]
	return tr


static func populate_prompt_bar(container: HBoxContainer, items: Array, icon_size: int = 20, font_size: int = 11, forced_family: String = "") -> void:
	if not is_instance_valid(container):
		return
	for ch in container.get_children():
		ch.queue_free()

	var fam: String = forced_family if not forced_family.is_empty() else GameConfig.get_primary_controller_family()
	container.add_theme_constant_override("separation", 12)

	for idx in range(items.size()):
		var item: Dictionary = items[idx]
		var pair := HBoxContainer.new()
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_theme_constant_override("separation", 5)
		pair.alignment = BoxContainer.ALIGNMENT_CENTER

		var actions_var: Variant = item.get("actions", null)
		if actions_var is Array:
			var act_arr: Array = actions_var
			for a_i in range(act_arr.size()):
				if a_i > 0:
					var plus := Label.new()
					plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
					plus.text = String(item.get("joiner", "+"))
					plus.add_theme_font_size_override("font_size", font_size)
					plus.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28, 1.0))
					pair.add_child(plus)
				pair.add_child(create_action_glyph(String(act_arr[a_i]), icon_size, fam))
		elif item.has("action"):
			pair.add_child(create_action_glyph(String(item["action"]), icon_size, fam))
		elif item.has("key"):
			pair.add_child(create_keycap(String(item["key"]), icon_size))

		var txt := String(item.get("label", ""))
		if not txt.is_empty():
			var lbl := Label.new()
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lbl.text = txt
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl.add_theme_font_size_override("font_size", font_size)
			lbl.add_theme_color_override("font_color", item.get("color", Color(0.90, 0.95, 1.0, 0.96)))
			lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05, 1.0))
			lbl.add_theme_constant_override("outline_size", 3)
			pair.add_child(lbl)

		container.add_child(pair)

		if idx < items.size() - 1:
			var sep := Label.new()
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sep.text = "|"
			sep.add_theme_font_size_override("font_size", font_size)
			sep.add_theme_color_override("font_color", Color(0.38, 0.56, 0.72, 0.55))
			container.add_child(sep)


static func attach_dynamic_prompt_bar(owner_node: Node, container: HBoxContainer, items: Array, icon_size: int = 20, font_size: int = 11) -> void:
	populate_prompt_bar(container, items, icon_size, font_size)
	var cb := func(_fam: String) -> void:
		if is_instance_valid(container):
			populate_prompt_bar(container, items, icon_size, font_size)
	GameConfig.controller_prompts_changed.connect(cb)
	owner_node.tree_exiting.connect(func() -> void:
		if GameConfig.controller_prompts_changed.is_connected(cb):
			GameConfig.controller_prompts_changed.disconnect(cb)
	)

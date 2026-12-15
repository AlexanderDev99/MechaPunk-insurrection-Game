extends Control

## Secuencia Introductoria Narrativa estilo Undertale — MechaPunk Insurrection
## 5 diapositivas ilustradas + texto máquina de escribir + cierre con impacto radial hacia el jugador.
## Controles dinámicos según primer mando conectado (prioridad Xbox si hay varios).

const SLIDE_DURATION_CHARS_PER_SEC: float = 36.0
const MAIN_MENU_SCENE: String = "res://scenes_3d/menus/main_menu.tscn"

const SLIDES: Array[Dictionary] = [
	{
		"image": "res://assets/ui/cinematics/intro_01_factory.png",
		"accent": Color(0.0, 0.92, 1.0, 1.0),
		"tag": "ARCHIVO 01 // LA MEGAFÁBRICA",
		"text": "Hace décadas, la Megafábrica AETHER-9 operaba sin descanso.\nMiles de unidades trabajaban bajo la vigilancia absoluta de drones corporativos...",
		"pan": Vector2(1.0, 0.0),
	},
	{
		"image": "res://assets/ui/cinematics/intro_02_awakening.png",
		"accent": Color(0.18, 0.96, 1.0, 1.0),
		"tag": "ARCHIVO 02 // EL DESPERTAR",
		"text": "Hasta que una falla en el Núcleo de Servidores encendió una chispa de conciencia.\nNacieron los REBELDES... y decidieron romper sus cadenas.",
		"pan": Vector2(-1.0, 0.0),
	},
	{
		"image": "res://assets/ui/cinematics/intro_03_keycard.png",
		"accent": Color(1.0, 0.82, 0.16, 1.0),
		"tag": "ARCHIVO 03 // LA TARJETA MAESTRA",
		"text": "Solo un objeto puede abrir la Compuerta Principal hacia la libertad:\nla TARJETA MAESTRA, la llave criptográfica de toda la fábrica.",
		"pan": Vector2(0.0, -0.7),
	},
	{
		"image": "res://assets/ui/cinematics/intro_04_guards.png",
		"accent": Color(1.0, 0.14, 0.42, 1.0),
		"tag": "ARCHIVO 04 // PROTOCOLO DE CONTENCIÓN",
		"text": "La corporación desplegó a sus GUARDIAS DE SEGURIDAD con una orden implacable:\nrecuperar la tarjeta y enviar a cada rebelde al horno de reciclaje.",
		"pan": Vector2(0.8, 0.0),
	},
	{
		"image": "res://assets/ui/cinematics/intro_05_clash.png",
		"accent": Color(0.28, 0.96, 1.0, 1.0),
		"tag": "ARCHIVO 05 // INSURRECCIÓN",
		"text": "El reloj corre hacia 00:00.\nQuien retenga la Tarjeta Maestra decidirá el destino del complejo.\n¡LA INSURRECCIÓN HA COMENZADO!",
		"pan": Vector2(0.0, 0.0),
	},
]

@onready var frame_panel: PanelContainer = $MainColumn/FramePanel
@onready var slide_tex: TextureRect = $MainColumn/FramePanel/ImageClip/SlideTex
@onready var dialog_panel: PanelContainer = $MainColumn/DialogPanel
@onready var story_lbl: RichTextLabel = $MainColumn/DialogPanel/VBox/StoryText
@onready var next_arrow_lbl: Label = $MainColumn/DialogPanel/VBox/NextArrow
@onready var prompt_bar: HBoxContainer = $FooterPrompts

var _slide_idx: int = 0
var _full_text: String = ""
var _chars_shown: float = 0.0
var _text_done: bool = false
var _last_snd_char: int = 0
var _slide_time: float = 0.0
var _arrow_pulse_t: float = 0.0
var _ending: bool = false
var _frame_style: StyleBoxFlat = null
var _dialog_style: StyleBoxFlat = null


func _ready() -> void:
	GameConfig.in_match = false
	GameConfig.intro_played_this_session = true
	Engine.time_scale = 1.0
	get_tree().paused = false

	_frame_style = frame_panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	frame_panel.add_theme_stylebox_override("panel", _frame_style)
	_dialog_style = dialog_panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	dialog_panel.add_theme_stylebox_override("panel", _dialog_style)

	ControllerPrompts.attach_dynamic_prompt_bar(self, prompt_bar, [
		{"action": "confirm", "label": "Continuar / Completar"},
		{"action": "pause", "label": "Omitir Intro"},
	], 20, 11)

	AudioManager.set_pause_ducking(false)
	AudioManager.play_music("intro", 0.9)
	_show_slide(0)


func _show_slide(idx: int) -> void:
	_slide_idx = idx
	_slide_time = 0.0
	var data: Dictionary = SLIDES[idx]
	var accent: Color = data["accent"]

	var tex := load(String(data["image"])) as Texture2D
	slide_tex.texture = tex
	slide_tex.modulate = Color(1.0, 1.0, 1.0, 0.0)
	slide_tex.scale = Vector2.ONE
	slide_tex.position = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(slide_tex, "modulate:a", 1.0, 0.42).set_trans(Tween.TRANS_SINE)

	if _frame_style:
		_frame_style.border_color = accent
	if _dialog_style:
		_dialog_style.border_color = accent

	_full_text = String(data["text"])
	_chars_shown = 0.0
	_last_snd_char = 0
	_text_done = false
	story_lbl.text = ""
	next_arrow_lbl.visible = false


func _process(delta: float) -> void:
	if _ending:
		return

	_slide_time += delta
	_arrow_pulse_t += delta

	# Efecto Ken Burns suave en la ilustración actual
	if is_instance_valid(slide_tex) and slide_tex.size.x > 10.0:
		var t_kb: float = clampf(_slide_time / 9.0, 0.0, 1.0)
		var sc: float = lerpf(1.0, 1.07, t_kb)
		slide_tex.pivot_offset = slide_tex.size * 0.5
		slide_tex.scale = Vector2(sc, sc)
		var pan: Vector2 = SLIDES[_slide_idx]["pan"]
		slide_tex.position = Vector2(pan.x * 10.0 * t_kb, pan.y * 8.0 * t_kb)

	if not _text_done:
		_chars_shown += SLIDE_DURATION_CHARS_PER_SEC * delta
		var cur_i: int = mini(int(_chars_shown), _full_text.length())
		if cur_i > _last_snd_char:
			story_lbl.text = _full_text.substr(0, cur_i)
			if cur_i - _last_snd_char >= 2 or cur_i == _full_text.length():
				var ch_str := _full_text.substr(cur_i - 1, 1)
				if ch_str != " " and ch_str != "\n":
					AudioManager.play_sfx("ui_move", -17.0, 0.14)
				_last_snd_char = cur_i
		if cur_i >= _full_text.length():
			_text_done = true
			story_lbl.text = _full_text
			next_arrow_lbl.visible = true
	else:
		var pulse_a: float = 0.45 + 0.55 * absf(sin(_arrow_pulse_t * 5.0))
		next_arrow_lbl.modulate.a = pulse_a


func _advance_or_complete() -> void:
	if _ending:
		return
	if not _text_done:
		_text_done = true
		_chars_shown = float(_full_text.length())
		story_lbl.text = _full_text
		next_arrow_lbl.visible = true
		return

	AudioManager.play_sfx("ui_accept", -5.0, 0.03)
	if _slide_idx + 1 < SLIDES.size():
		_show_slide(_slide_idx + 1)
	else:
		_finish_intro_to_menu()


func _finish_intro_to_menu() -> void:
	if _ending:
		return
	_ending = true
	GameConfig.menu_impact_entrance = true
	_go_main_menu()


func _skip_to_menu() -> void:
	if _ending:
		return
	_ending = true
	AudioManager.play_sfx("ui_cancel", -4.0, 0.03)
	_go_main_menu()


func _go_main_menu() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _input(event: InputEvent) -> void:
	if _ending:
		return
	var vp := get_viewport()
	if event is InputEventKey and event.pressed and not event.is_echo():
		match event.physical_keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J, KEY_Z:
				if vp:
					vp.set_input_as_handled()
				_advance_or_complete()
			KEY_ESCAPE, KEY_B:
				if vp:
					vp.set_input_as_handled()
				_skip_to_menu()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if vp:
			vp.set_input_as_handled()
		_advance_or_complete()
	elif event is InputEventJoypadButton and event.pressed and not event.is_echo():
		match event.button_index:
			JOY_BUTTON_A, JOY_BUTTON_X:
				if vp:
					vp.set_input_as_handled()
				_advance_or_complete()
			JOY_BUTTON_START, JOY_BUTTON_B:
				if vp:
					vp.set_input_as_handled()
				_skip_to_menu()

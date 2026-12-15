extends Control

## Menú Independiente: ESQUEMA Y DIAGRAMA DE CONTROLES — MechaPunk Insurrection
## Muestra el mapeo visual para Xbox, PlayStation (priorizando Xbox si hay varios) y Teclado.

const DIAGRAM_SCRIPT: GDScript = preload("res://scripts_3d/ui/controls_diagram_panel.gd")

@onready var diagram_host: Control = $MainMargin/VBox/DiagramHost
@onready var hint_row: HBoxContainer = $MainMargin/VBox/Footer/HintRow

var _diagram: ControlsDiagramPanel = null


func _ready() -> void:
	GameConfig.in_match = false

	_diagram = DIAGRAM_SCRIPT.new() as ControlsDiagramPanel
	_diagram.set_anchors_preset(Control.PRESET_FULL_RECT)
	diagram_host.add_child(_diagram)

	ControllerPrompts.attach_dynamic_prompt_bar(self, hint_row, [
		{"actions": ["block", "dash"], "joiner": "/", "label": "Cambiar Vista"},
		{"action": "confirm", "label": "Seleccionar"},
		{"action": "cancel", "label": "Volver"},
	], 20, 11)

	AudioManager.play_music("select", 0.65)
	AudioManager.attach_ui_sounds(self)
	_diagram.grab_default_focus()


func _input(event: InputEvent) -> void:
	GameConfig.ensure_focus_on_joypad(get_viewport(), event, _diagram)
	if event is InputEventJoypadButton and event.pressed and not event.is_echo():
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			_diagram.cycle_mode(-1)
			AudioManager.play_sfx("ui_move", -3.0, 0.03)
			get_viewport().set_input_as_handled()
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_diagram.cycle_mode(1)
			AudioManager.play_sfx("ui_move", -3.0, 0.03)
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		AudioManager.play_sfx("ui_cancel", -3.0, 0.03)
		get_viewport().set_input_as_handled()
		_go_back()


func _go_back() -> void:
	get_tree().change_scene_to_file("res://scenes_3d/menus/main_menu.tscn")

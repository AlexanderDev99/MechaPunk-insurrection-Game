extends Control

## Menú Independiente: MULTIJUGADOR EN RED LOCAL (LAN) — MechaPunk Insurrection (Solo UI / Interfaz)
## Permite visualizar las opciones de Crear Sala (Host) y Unirse a una Sala (Cliente).
## La lógica de red (ENetMultiplayerPeer) se conectará en la Fase 4 (LAN).

@onready var create_room_btn: Button = $MainMargin/VBox/Columns/HostPanel/VBox/CreateBtn
@onready var format_btn: Button = $MainMargin/VBox/Columns/HostPanel/VBox/FormatRow/FormatBtn
@onready var join_room_btn: Button = $MainMargin/VBox/Columns/JoinPanel/VBox/JoinBtn
@onready var status_banner: Label = $MainMargin/VBox/StatusBanner
@onready var footer_row: HBoxContainer = $MainMargin/VBox/Footer

const ONLINE_FORMATS := ["1v1 (2 Jugadores)", "2v2 (4 Jugadores)"]
var _fmt_idx: int = 0


func _ready() -> void:
	GameConfig.in_match = false
	format_btn.pressed.connect(_cycle_format)
	create_room_btn.pressed.connect(func() -> void:
		status_banner.text = "Crear Sala (Host): la conexión en red ENet se implementará en la Fase 4 (LAN)."
		status_banner.modulate = Color(0.25, 0.96, 1.0, 1.0)
	)
	join_room_btn.pressed.connect(func() -> void:
		status_banner.text = "Unirse a Sala (Cliente): la conexión en red ENet se implementará en la Fase 4 (LAN)."
		status_banner.modulate = Color(1.0, 0.78, 0.25, 1.0)
	)
	format_btn.text = ONLINE_FORMATS[_fmt_idx]
	var dyn_bar := HBoxContainer.new()
	dyn_bar.name = "FooterPromptBar"
	dyn_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dyn_bar.alignment = BoxContainer.ALIGNMENT_END
	footer_row.add_child(dyn_bar)
	ControllerPrompts.attach_dynamic_prompt_bar(self, dyn_bar, [
		{"action": "move", "label": "Navegar"},
		{"action": "confirm", "label": "Aceptar"},
		{"action": "cancel", "label": "Volver"},
	], 20, 11)
	AudioManager.play_music("select", 0.65)
	AudioManager.attach_ui_sounds(self)
	create_room_btn.grab_focus()


func _input(event: InputEvent) -> void:
	GameConfig.ensure_focus_on_joypad(get_viewport(), event, create_room_btn)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		AudioManager.play_sfx("ui_cancel", -3.0, 0.03)
		get_viewport().set_input_as_handled()
		_go_back()


func _cycle_format() -> void:
	_fmt_idx = (_fmt_idx + 1) % ONLINE_FORMATS.size()
	format_btn.text = ONLINE_FORMATS[_fmt_idx]


func _go_back() -> void:
	get_tree().change_scene_to_file("res://scenes_3d/menus/main_menu.tscn")

extends Control

## Menú Principal Oficial — MECHAPUNK INSURRECTION
## Portada panorámica protagonista + logotipo superior flotante + barra de comandos MechaPunk inferior.
## Navegación completa con Teclado, Ratón y cualquier Mando (Stick/D-Pad + A aceptar + B atrás/cerrar).

@onready var cover_art: TextureRect = $CoverArt
@onready var title_glow: TextureRect = $TopTitleDock/TitleLogo
@onready var vs_ai_btn: Button = $BottomCommandDock/PrimaryButtons/VsAiButton
@onready var local_btn: Button = $BottomCommandDock/PrimaryButtons/LocalButton
@onready var online_btn: Button = $BottomCommandDock/PrimaryButtons/OnlineButton
@onready var controls_btn: Button = $BottomCommandDock/SecondaryButtons/ControlsButton
@onready var quit_btn: Button = $BottomCommandDock/SecondaryButtons/QuitButton
@onready var devices_label: Label = $BottomCommandDock/DevicesNote
@onready var controls_modal: PanelContainer = $ControlsModal
@onready var vib_minus_btn: Button = $ControlsModal/VBox/VibRow/VibMinusBtn
@onready var vib_val_btn: Button = $ControlsModal/VBox/VibRow/VibValBtn
@onready var vib_plus_btn: Button = $ControlsModal/VBox/VibRow/VibPlusBtn
@onready var fullscreen_btn: Button = $ControlsModal/VBox/FullscreenBtn
@onready var close_controls_btn: Button = $ControlsModal/VBox/CloseBtn

var _t: float = 0.0
var _logo_base_y: float = 0.0
var _profile_btn: Button = null
var _profile_modal: PanelContainer = null
var _profile_body_lbl: Label = null
var _profile_status_lbl: Label = null
var _profile_save_btn: Button = null
var _profile_load_btn: Button = null
var _profile_reset_btn: Button = null
var _profile_close_btn: Button = null
var _fps_toggle_btn: Button = null
var _music_toggle_btn: Button = null
var _sfx_toggle_btn: Button = null


func _ready() -> void:
	GameConfig.in_match = false
	GameConfig.stop_all_joy_vibrations()
	Engine.time_scale = 1.0
	get_tree().paused = false
	controls_modal.visible = false
	_logo_base_y = title_glow.position.y

	_build_profile_save_ui()

	# Navegación bidireccional intuitiva entre fila primaria (3 botones) y fila secundaria (3 botones)
	vs_ai_btn.focus_neighbor_right = local_btn.get_path()
	vs_ai_btn.focus_neighbor_left = online_btn.get_path()
	vs_ai_btn.focus_neighbor_bottom = controls_btn.get_path()
	vs_ai_btn.focus_neighbor_top = controls_btn.get_path()

	local_btn.focus_neighbor_left = vs_ai_btn.get_path()
	local_btn.focus_neighbor_right = online_btn.get_path()
	local_btn.focus_neighbor_bottom = _profile_btn.get_path()
	local_btn.focus_neighbor_top = _profile_btn.get_path()

	online_btn.focus_neighbor_left = local_btn.get_path()
	online_btn.focus_neighbor_right = vs_ai_btn.get_path()
	online_btn.focus_neighbor_bottom = quit_btn.get_path()
	online_btn.focus_neighbor_top = quit_btn.get_path()

	controls_btn.focus_neighbor_right = _profile_btn.get_path()
	controls_btn.focus_neighbor_left = quit_btn.get_path()
	controls_btn.focus_neighbor_top = vs_ai_btn.get_path()
	controls_btn.focus_neighbor_bottom = vs_ai_btn.get_path()

	_profile_btn.focus_neighbor_left = controls_btn.get_path()
	_profile_btn.focus_neighbor_right = quit_btn.get_path()
	_profile_btn.focus_neighbor_top = local_btn.get_path()
	_profile_btn.focus_neighbor_bottom = local_btn.get_path()

	quit_btn.focus_neighbor_left = _profile_btn.get_path()
	quit_btn.focus_neighbor_right = controls_btn.get_path()
	quit_btn.focus_neighbor_top = online_btn.get_path()
	quit_btn.focus_neighbor_bottom = online_btn.get_path()

	vs_ai_btn.pressed.connect(_on_vs_ai_pressed)
	local_btn.pressed.connect(_on_local_pressed)
	online_btn.pressed.connect(_on_online_pressed)
	controls_btn.pressed.connect(_on_open_controls)
	_profile_btn.pressed.connect(_on_open_profile)
	close_controls_btn.pressed.connect(_on_close_controls)
	quit_btn.pressed.connect(func() -> void:
		if is_instance_valid(SaveManager):
			SaveManager.save_game()
		get_tree().quit()
	)

	vib_minus_btn.pressed.connect(func() -> void:
		vib_val_btn.text = GameConfig.adjust_vibration_intensity(-GameConfig.VIBRATION_STEP)
	)
	vib_val_btn.pressed.connect(func() -> void:
		vib_val_btn.text = GameConfig.cycle_vibration_intensity()
	)
	vib_plus_btn.pressed.connect(func() -> void:
		vib_val_btn.text = GameConfig.adjust_vibration_intensity(GameConfig.VIBRATION_STEP)
	)
	fullscreen_btn.pressed.connect(func() -> void:
		fullscreen_btn.text = GameConfig.toggle_fullscreen()
	)
	GameConfig.display_mode_changed.connect(func(_fs: bool) -> void:
		if is_instance_valid(fullscreen_btn):
			fullscreen_btn.text = GameConfig.get_display_mode_label()
	)

	# Botón para activar / desactivar el contador de FPS desde Opciones/Controles
	var ctrl_vb := fullscreen_btn.get_parent() as VBoxContainer
	_fps_toggle_btn = fullscreen_btn.duplicate() as Button
	_fps_toggle_btn.name = "FpsToggleBtn"
	_fps_toggle_btn.text = GameConfig.get_fps_counter_label()
	_fps_toggle_btn.pressed.connect(func() -> void:
		_fps_toggle_btn.text = GameConfig.toggle_fps_counter()
	)
	ctrl_vb.add_child(_fps_toggle_btn)
	ctrl_vb.move_child(_fps_toggle_btn, fullscreen_btn.get_index() + 1)
	GameConfig.fps_counter_changed.connect(func(_en: bool) -> void:
		if is_instance_valid(_fps_toggle_btn):
			_fps_toggle_btn.text = GameConfig.get_fps_counter_label()
	)

	# Botones de volumen Música / SFX en Opciones
	_music_toggle_btn = fullscreen_btn.duplicate() as Button
	_music_toggle_btn.name = "MusicVolumeBtn"
	_music_toggle_btn.text = AudioManager.get_music_volume_label()
	_music_toggle_btn.pressed.connect(func() -> void:
		_music_toggle_btn.text = AudioManager.cycle_music_volume()
	)
	ctrl_vb.add_child(_music_toggle_btn)
	ctrl_vb.move_child(_music_toggle_btn, _fps_toggle_btn.get_index() + 1)

	_sfx_toggle_btn = fullscreen_btn.duplicate() as Button
	_sfx_toggle_btn.name = "SfxVolumeBtn"
	_sfx_toggle_btn.text = AudioManager.get_sfx_volume_label()
	_sfx_toggle_btn.pressed.connect(func() -> void:
		_sfx_toggle_btn.text = AudioManager.cycle_sfx_volume()
	)
	ctrl_vb.add_child(_sfx_toggle_btn)
	ctrl_vb.move_child(_sfx_toggle_btn, _music_toggle_btn.get_index() + 1)

	devices_label.text = "MECHAPUNK INSURRECTION  //  [A] Aceptar  |  [B] Atrás  |  [F11] Pantalla"
	vib_val_btn.text = GameConfig.get_vibration_label()
	fullscreen_btn.text = GameConfig.get_display_mode_label()
	AudioManager.set_pause_ducking(false)
	AudioManager.play_music("menu", 0.7)
	AudioManager.attach_ui_sounds(self, [quit_btn, close_controls_btn, _profile_close_btn])
	vs_ai_btn.grab_focus()
	_setup_modal_focus_chains()


func _build_profile_save_ui() -> void:
	# Botón PERFIL / SAVE en la barra secundaria heredando el estilo oficial cómic-cyberpunk
	var sec_row := controls_btn.get_parent() as HBoxContainer
	_profile_btn = controls_btn.duplicate() as Button
	_profile_btn.name = "ProfileSaveButton"
	_profile_btn.text = "PERFIL Y GUARDADO"
	_profile_btn.custom_minimum_size = Vector2(235, 40)
	sec_row.add_child(_profile_btn)
	sec_row.move_child(_profile_btn, sec_row.get_child_count() - 2)

	# Modal de Perfil y Persistencia Save/Load (clona el panel cómic-cyberpunk de ControlsModal)
	_profile_modal = PanelContainer.new()
	_profile_modal.name = "ProfileSaveModal"
	_profile_modal.visible = false
	_profile_modal.z_index = 45
	_profile_modal.set_anchors_preset(Control.PRESET_CENTER)
	_profile_modal.offset_left = -335
	_profile_modal.offset_top = -205
	_profile_modal.offset_right = 335
	_profile_modal.offset_bottom = 205
	var base_style := controls_modal.get_theme_stylebox("panel")
	if base_style:
		_profile_modal.add_theme_stylebox_override("panel", base_style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_profile_modal.add_child(vb)

	var title := Label.new()
	title.text = "PERFIL DEL PILOTO — SISTEMA SAVE / LOAD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.0, 0.90, 1.0, 1.0))
	vb.add_child(title)

	_profile_body_lbl = Label.new()
	_profile_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_profile_body_lbl.add_theme_font_size_override("font_size", 13)
	_profile_body_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))
	vb.add_child(_profile_body_lbl)

	_profile_status_lbl = Label.new()
	_profile_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_profile_status_lbl.add_theme_font_size_override("font_size", 12)
	_profile_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25, 1.0))
	_profile_status_lbl.text = "Persistencia JSON activa en user://mechapunk_save.json"
	vb.add_child(_profile_status_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)

	_profile_save_btn = close_controls_btn.duplicate() as Button
	_profile_save_btn.text = "GUARDAR AHORA"
	_profile_save_btn.custom_minimum_size = Vector2(165, 38)
	_profile_save_btn.pressed.connect(func() -> void:
		if is_instance_valid(SaveManager):
			var ok: bool = SaveManager.save_game()
			_refresh_profile_modal_text("[OK] Datos guardados correctamente en disco." if ok else "[ERROR] No se pudo guardar el archivo.")
	)

	var b_load := close_controls_btn.duplicate() as Button
	_profile_load_btn = b_load
	b_load.text = "CARGAR DATOS"
	b_load.custom_minimum_size = Vector2(155, 38)
	b_load.pressed.connect(func() -> void:
		if is_instance_valid(SaveManager):
			var ok: bool = SaveManager.load_game()
			vib_val_btn.text = GameConfig.get_vibration_label()
			fullscreen_btn.text = GameConfig.get_display_mode_label()
			_refresh_profile_modal_text("[OK] Perfil y ajustes cargados desde disco." if ok else "[AVISO] Aún no existe archivo; pulsa GUARDAR.")
	)

	var b_reset := close_controls_btn.duplicate() as Button
	_profile_reset_btn = b_reset
	b_reset.text = "REINICIAR STATS"
	b_reset.custom_minimum_size = Vector2(165, 38)
	b_reset.pressed.connect(func() -> void:
		if is_instance_valid(SaveManager):
			SaveManager.reset_profile_stats()
			_refresh_profile_modal_text("[OK] Estadísticas reiniciadas y guardadas.")
	)

	btn_row.add_child(_profile_save_btn)
	btn_row.add_child(b_load)
	btn_row.add_child(b_reset)
	vb.add_child(btn_row)

	_profile_close_btn = close_controls_btn.duplicate() as Button
	_profile_close_btn.text = "CERRAR [B / ESC]"
	_profile_close_btn.pressed.connect(_on_close_profile)
	vb.add_child(_profile_close_btn)

	add_child(_profile_modal)


func _refresh_profile_modal_text(status_msg: String = "") -> void:
	if is_instance_valid(_profile_body_lbl) and is_instance_valid(SaveManager):
		_profile_body_lbl.text = "\n".join(SaveManager.get_profile_summary_lines())
	if is_instance_valid(_profile_status_lbl) and not status_msg.is_empty():
		_profile_status_lbl.text = status_msg


func _process(delta: float) -> void:
	_t += delta
	var s: float = 1.025 + 0.018 * sin(_t * 0.38)
	cover_art.pivot_offset = cover_art.size * 0.5
	cover_art.scale = Vector2(s, s)

	# Flotación sutil y brillo vivo del logotipo MechaPunk Insurrection
	title_glow.pivot_offset = title_glow.size * 0.5
	var ls: float = 1.0 + 0.016 * sin(_t * 1.9)
	title_glow.scale = Vector2(ls, ls)
	title_glow.modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(Color(1.08, 1.04, 1.12, 1.0), 0.35 + 0.35 * sin(_t * 2.4))


func _input(event: InputEvent) -> void:
	var fallback := vs_ai_btn
	if controls_modal.visible:
		fallback = close_controls_btn
	elif is_instance_valid(_profile_modal) and _profile_modal.visible:
		fallback = _profile_close_btn
	GameConfig.ensure_focus_on_joypad(get_viewport(), event, fallback)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if controls_modal.visible:
			AudioManager.play_sfx("ui_cancel", -3.0, 0.03)
			_on_close_controls()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(_profile_modal) and _profile_modal.visible:
			AudioManager.play_sfx("ui_cancel", -3.0, 0.03)
			_on_close_profile()
			get_viewport().set_input_as_handled()


func _on_vs_ai_pressed() -> void:
	GameConfig.enter_vs_ai_mode()
	get_tree().change_scene_to_file("res://scenes_3d/menus/stage_select.tscn")


func _on_local_pressed() -> void:
	GameConfig.enter_local_mode()
	get_tree().change_scene_to_file("res://scenes_3d/menus/stage_select.tscn")


func _on_online_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes_3d/menus/online_menu.tscn")


func _on_open_controls() -> void:
	vib_val_btn.text = GameConfig.get_vibration_label()
	fullscreen_btn.text = GameConfig.get_display_mode_label()
	if is_instance_valid(_fps_toggle_btn):
		_fps_toggle_btn.text = GameConfig.get_fps_counter_label()
	if is_instance_valid(_music_toggle_btn):
		_music_toggle_btn.text = AudioManager.get_music_volume_label()
	if is_instance_valid(_sfx_toggle_btn):
		_sfx_toggle_btn.text = AudioManager.get_sfx_volume_label()
	controls_modal.visible = true
	vib_val_btn.grab_focus()


func _on_close_controls() -> void:
	controls_modal.visible = false
	controls_btn.grab_focus()


func _on_open_profile() -> void:
	_refresh_profile_modal_text("Persistencia JSON activa en user://mechapunk_save.json")
	_profile_modal.visible = true
	if is_instance_valid(_profile_save_btn):
		_profile_save_btn.grab_focus()


func _on_close_profile() -> void:
	if is_instance_valid(_profile_modal):
		_profile_modal.visible = false
	if is_instance_valid(_profile_btn):
		_profile_btn.grab_focus()


func _setup_modal_focus_chains() -> void:
	# --- Modal CONTROLES: vibración + pantalla + FPS + Música + SFX + cerrar ---
	var chain: Array[Button] = [vib_minus_btn, vib_val_btn, vib_plus_btn]
	for i in range(chain.size()):
		var b := chain[i]
		b.focus_neighbor_left = chain[(i - 1 + chain.size()) % chain.size()].get_path()
		b.focus_neighbor_right = chain[(i + 1) % chain.size()].get_path()
		b.focus_neighbor_top = close_controls_btn.get_path()
		b.focus_neighbor_bottom = fullscreen_btn.get_path()
		b.focus_next = fullscreen_btn.get_path()

	var vrows: Array[Button] = [fullscreen_btn]
	if is_instance_valid(_fps_toggle_btn):
		vrows.append(_fps_toggle_btn)
	if is_instance_valid(_music_toggle_btn):
		vrows.append(_music_toggle_btn)
	if is_instance_valid(_sfx_toggle_btn):
		vrows.append(_sfx_toggle_btn)
	vrows.append(close_controls_btn)

	for i in range(vrows.size()):
		var cur := vrows[i]
		var prev_path: NodePath = vib_minus_btn.get_path() if i == 0 else vrows[i - 1].get_path()
		var next_path: NodePath = vib_minus_btn.get_path() if i == vrows.size() - 1 else vrows[i + 1].get_path()
		cur.focus_neighbor_top = prev_path
		cur.focus_neighbor_bottom = next_path
		cur.focus_neighbor_left = vib_minus_btn.get_path()
		cur.focus_neighbor_right = vib_plus_btn.get_path()
		cur.focus_next = next_path

	# --- Modal PERFIL Y GUARDADO: guardar, cargar, reiniciar + cerrar ---
	if is_instance_valid(_profile_save_btn) and is_instance_valid(_profile_load_btn) \
		and is_instance_valid(_profile_reset_btn) and is_instance_valid(_profile_close_btn):
		var prow: Array[Button] = [_profile_save_btn, _profile_load_btn, _profile_reset_btn]
		for i in range(prow.size()):
			var b2 := prow[i]
			b2.focus_neighbor_left = prow[(i - 1 + prow.size()) % prow.size()].get_path()
			b2.focus_neighbor_right = prow[(i + 1) % prow.size()].get_path()
			b2.focus_neighbor_top = _profile_close_btn.get_path()
			b2.focus_neighbor_bottom = _profile_close_btn.get_path()
			b2.focus_next = prow[(i + 1) % prow.size()].get_path()
		_profile_close_btn.focus_neighbor_top = _profile_save_btn.get_path()
		_profile_close_btn.focus_neighbor_bottom = _profile_save_btn.get_path()
		_profile_close_btn.focus_neighbor_left = _profile_save_btn.get_path()
		_profile_close_btn.focus_neighbor_right = _profile_reset_btn.get_path()
		_profile_close_btn.focus_next = _profile_save_btn.get_path()

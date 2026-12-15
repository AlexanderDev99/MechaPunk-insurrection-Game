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
var _impact_shake: float = 0.0
var _impact_cover_boost: float = 0.0
var _impact_logo_boost: float = 0.0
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
var _diagram_controls_btn: Button = null
var _intro_replay_btn: Button = null
var _devices_prompt_bar: HBoxContainer = null


func _ready() -> void:
	GameConfig.in_match = false
	GameConfig.stop_all_joy_vibrations()
	Engine.time_scale = 1.0
	get_tree().paused = false
	controls_modal.visible = false
	_logo_base_y = title_glow.position.y

	_build_profile_save_ui()
	_build_secondary_nav_extras()

	# Navegación bidireccional intuitiva entre fila primaria y secundaria
	vs_ai_btn.focus_neighbor_right = local_btn.get_path()
	vs_ai_btn.focus_neighbor_left = online_btn.get_path()
	vs_ai_btn.focus_neighbor_bottom = _diagram_controls_btn.get_path()
	vs_ai_btn.focus_neighbor_top = _diagram_controls_btn.get_path()

	local_btn.focus_neighbor_left = vs_ai_btn.get_path()
	local_btn.focus_neighbor_right = online_btn.get_path()
	local_btn.focus_neighbor_bottom = _profile_btn.get_path()
	local_btn.focus_neighbor_top = _profile_btn.get_path()

	online_btn.focus_neighbor_left = local_btn.get_path()
	online_btn.focus_neighbor_right = vs_ai_btn.get_path()
	online_btn.focus_neighbor_bottom = _intro_replay_btn.get_path()
	online_btn.focus_neighbor_top = _intro_replay_btn.get_path()

	controls_btn.text = "⚙  OPCIONES"
	var sec_chain: Array[Button] = [_diagram_controls_btn, controls_btn, _profile_btn, _intro_replay_btn, quit_btn]
	for i in range(sec_chain.size()):
		var sb := sec_chain[i]
		sb.focus_neighbor_left = sec_chain[(i - 1 + sec_chain.size()) % sec_chain.size()].get_path()
		sb.focus_neighbor_right = sec_chain[(i + 1) % sec_chain.size()].get_path()
		var up_target: Button = vs_ai_btn if i <= 1 else (local_btn if i == 2 else online_btn)
		sb.focus_neighbor_top = up_target.get_path()
		sb.focus_neighbor_bottom = up_target.get_path()

	vs_ai_btn.pressed.connect(_on_vs_ai_pressed)
	local_btn.pressed.connect(_on_local_pressed)
	online_btn.pressed.connect(_on_online_pressed)
	controls_btn.pressed.connect(_on_open_controls)
	_diagram_controls_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes_3d/menus/controls_menu.tscn")
	)
	_intro_replay_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes_3d/menus/intro_sequence.tscn")
	)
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

	devices_label.visible = false
	var dock := devices_label.get_parent() as VBoxContainer
	_devices_prompt_bar = HBoxContainer.new()
	_devices_prompt_bar.name = "DevicesPromptBar"
	_devices_prompt_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	dock.add_child(_devices_prompt_bar)
	ControllerPrompts.attach_dynamic_prompt_bar(self, _devices_prompt_bar, [
		{"action": "move", "label": "Navegar"},
		{"action": "confirm", "label": "Aceptar"},
		{"action": "cancel", "label": "Atrás"},
		{"action": "fullscreen", "label": "Pantalla"},
	], 20, 11)
	var modal_hdr := controls_modal.get_node_or_null("VBox/Header") as Label
	if modal_hdr:
		modal_hdr.text = "MECHAPUNK INSURRECTION — OPCIONES Y AJUSTES"
	var modal_body := controls_modal.get_node_or_null("VBox/Body") as Label
	if modal_body:
		modal_body.text = "OBJETIVO:\nRetén la Tarjeta Maestra cuando el reloj llegue a 00:00.\n• Portar la tarjeta emite un aura y reduce 10% tu velocidad.\n• Un Ataque Cargado, rotura de escudo o KO obliga a soltarla.\n• Si queda suelta al llegar a 00:00, se activa TIEMPO EXTRA (3.0s)."
	close_controls_btn.text = "CERRAR"
	var modal_vb := controls_modal.get_node_or_null("VBox") as VBoxContainer
	if modal_vb:
		var opt_hint := HBoxContainer.new()
		opt_hint.alignment = BoxContainer.ALIGNMENT_CENTER
		modal_vb.add_child(opt_hint)
		ControllerPrompts.attach_dynamic_prompt_bar(self, opt_hint, [
			{"action": "confirm", "label": "Aceptar"},
			{"action": "cancel", "label": "Cerrar"},
		], 18, 11)
	vib_val_btn.text = GameConfig.get_vibration_label()
	fullscreen_btn.text = GameConfig.get_display_mode_label()
	AudioManager.set_pause_ducking(false)
	AudioManager.play_music("menu", 0.7)
	AudioManager.attach_ui_sounds(self, [quit_btn, close_controls_btn, _profile_close_btn])
	vs_ai_btn.grab_focus()
	_setup_modal_focus_chains()
	if GameConfig.menu_impact_entrance:
		GameConfig.menu_impact_entrance = false
		_play_impact_entrance()


func _play_impact_entrance() -> void:
	AudioManager.play_sfx("hit_heavy", 1.0, 0.0)
	GameConfig.vibrate_joypad("any", -1, 0.85, 0.92, 0.25)
	_impact_shake = 18.0
	_impact_cover_boost = 0.22
	_impact_logo_boost = 0.42

	var flash := ColorRect.new()
	flash.name = "ImpactEntranceFlash"
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.z_index = 60
	flash.color = Color(0.85, 0.98, 1.0, 0.85)
	add_child(flash)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(flash, "color:a", 0.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_impact_cover_boost", 0.0, 0.34).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_impact_logo_boost", 0.0, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var dock := get_node_or_null("BottomCommandDock") as Control
	if dock:
		var base_top: float = dock.offset_top
		var base_bot: float = dock.offset_bottom
		dock.offset_top = base_top + 44.0
		dock.offset_bottom = base_bot + 44.0
		dock.modulate.a = 0.0
		tw.tween_property(dock, "offset_top", base_top, 0.30).set_delay(0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(dock, "offset_bottom", base_bot, 0.30).set_delay(0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(dock, "modulate:a", 1.0, 0.24).set_delay(0.06)

	tw.chain().tween_callback(flash.queue_free)


func _build_secondary_nav_extras() -> void:
	var sec_row := controls_btn.get_parent() as HBoxContainer
	controls_btn.custom_minimum_size = Vector2(180, 40)
	_profile_btn.custom_minimum_size = Vector2(198, 40)
	quit_btn.custom_minimum_size = Vector2(126, 40)

	_diagram_controls_btn = controls_btn.duplicate() as Button
	_diagram_controls_btn.name = "ControlsDiagramButton"
	_diagram_controls_btn.text = "CONTROLES"
	_diagram_controls_btn.custom_minimum_size = Vector2(168, 40)
	sec_row.add_child(_diagram_controls_btn)
	sec_row.move_child(_diagram_controls_btn, 0)

	_intro_replay_btn = controls_btn.duplicate() as Button
	_intro_replay_btn.name = "ReplayIntroButton"
	_intro_replay_btn.text = "▶ VER INTRO"
	_intro_replay_btn.custom_minimum_size = Vector2(156, 40)
	sec_row.add_child(_intro_replay_btn)
	sec_row.move_child(_intro_replay_btn, sec_row.get_child_count() - 2)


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
	_profile_close_btn.text = "CERRAR"
	_profile_close_btn.pressed.connect(_on_close_profile)
	vb.add_child(_profile_close_btn)

	var prof_hint := HBoxContainer.new()
	prof_hint.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(prof_hint)
	ControllerPrompts.attach_dynamic_prompt_bar(self, prof_hint, [
		{"action": "confirm", "label": "Aceptar"},
		{"action": "cancel", "label": "Cerrar"},
	], 18, 11)

	add_child(_profile_modal)


func _refresh_profile_modal_text(status_msg: String = "") -> void:
	if is_instance_valid(_profile_body_lbl) and is_instance_valid(SaveManager):
		_profile_body_lbl.text = "\n".join(SaveManager.get_profile_summary_lines())
	if is_instance_valid(_profile_status_lbl) and not status_msg.is_empty():
		_profile_status_lbl.text = status_msg


func _process(delta: float) -> void:
	_t += delta
	var s: float = 1.025 + 0.018 * sin(_t * 0.38) + _impact_cover_boost
	cover_art.pivot_offset = cover_art.size * 0.5
	cover_art.scale = Vector2(s, s)

	# Flotación sutil y brillo vivo del logotipo MechaPunk Insurrection
	title_glow.pivot_offset = title_glow.size * 0.5
	var ls: float = 1.0 + 0.016 * sin(_t * 1.9) + _impact_logo_boost
	title_glow.scale = Vector2(ls, ls)
	title_glow.modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(Color(1.08, 1.04, 1.12, 1.0), 0.35 + 0.35 * sin(_t * 2.4))

	if _impact_shake > 0.2:
		_impact_shake = lerpf(_impact_shake, 0.0, clampf(11.0 * delta, 0.0, 1.0))
		position = Vector2(randf_range(-_impact_shake, _impact_shake), randf_range(-_impact_shake, _impact_shake))
	elif position != Vector2.ZERO:
		position = Vector2.ZERO
		_impact_shake = 0.0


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

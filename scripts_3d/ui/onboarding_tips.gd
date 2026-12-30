extends CanvasLayer
class_name OnboardingTips

## Onboarding Spotlight pausante (solo primera partida VS IA).
## Oscurece y desenfoca la escena dejando un círculo nítido con aro cian sobre el objeto
## señalado (jugador, enemigo, tarjeta, primera caja de arma) + tarjeta con título y keycaps.

const SPOTLIGHT_SHADER: Shader = preload("res://shaders/onboarding_spotlight.gdshader")
const TIP_SECONDS: float = 5.0
const WEAPON_CARD_SECONDS: float = 4.0
const WEAPON_WAIT_MAX: float = 25.0
const WEAPON_LAND_TOLERANCE: float = 0.9
const WEAPON_APPEAR_TIMEOUT: float = 2.5
const CARD_MIN_WIDTH: float = 640.0
const STEPS: Array[String] = ["move", "attack", "defense", "card"]

var _human: Node = null
var _camera: Camera3D = null
var _keycard: Node3D = null
var _enemy_provider: Callable = Callable()
var _device_type: String = "keyboard"
var _joypad_id: int = -1
var _family: String = "keyboard"

var _backdrop: ColorRect = null
var _shader_mat: ShaderMaterial = null
var _card: PanelContainer = null
var _counter_lbl: Label = null
var _title_lbl: Label = null
var _prompt_box: HBoxContainer = null
var _hint_lbl: Label = null

var _started: bool = false
var _frozen: bool = false
var _done: bool = false
var _completed_saved: bool = false
var _step_index: int = 0
var _active_step: String = ""
var _elapsed: float = 0.0
var _anim_t: float = 0.0
var _current_target: Node3D = null
var _hole_radius: float = 135.0

var _awaiting_weapon: bool = false
var _weapon_card_shown: bool = false
var _weapon_watch_t: float = 0.0
var _pending_crate: Node3D = null
var _pending_landing: Vector3 = Vector3.ZERO
var _weapon_wait_t: float = 0.0


func setup(human_fighter: Node, camera: Camera3D, keycard_node: Node3D, enemy_provider: Callable) -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	_human = human_fighter
	_camera = camera
	_keycard = keycard_node
	_enemy_provider = enemy_provider
	_device_type = String(human_fighter.device_type) if is_instance_valid(human_fighter) else "keyboard"
	_joypad_id = int(human_fighter.joypad_id) if is_instance_valid(human_fighter) else -1
	_family = GameConfig.get_joypad_family(_joypad_id) if _device_type == "joypad" else "keyboard"

	_build_ui()
	set_process(false)

	if is_instance_valid(EventManager):
		if not EventManager.weapon_crate_spawned.is_connected(_on_weapon_crate_spawned):
			EventManager.weapon_crate_spawned.connect(_on_weapon_crate_spawned)
		if not EventManager.weapon_picked_up.is_connected(_on_weapon_picked_up):
			EventManager.weapon_picked_up.connect(_on_weapon_picked_up)


func _build_ui() -> void:
	if _backdrop != null:
		return

	_backdrop = ColorRect.new()
	_backdrop.name = "SpotlightBackdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = SPOTLIGHT_SHADER
	_backdrop.material = _shader_mat
	_backdrop.visible = false
	add_child(_backdrop)

	_card = PanelContainer.new()
	_card.name = "OnboardingCard"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size = Vector2(CARD_MIN_WIDTH, 0.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.03, 0.09, 0.96)
	sb.border_width_left = 3
	sb.border_width_top = 3
	sb.border_width_right = 3
	sb.border_width_bottom = 3
	sb.border_color = Color(0.0, 0.90, 1.0, 0.95)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 22.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 16.0
	sb.content_margin_bottom = 14.0
	_card.add_theme_stylebox_override("panel", sb)
	_card.visible = false
	add_child(_card)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 12)
	_card.add_child(vb)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 16)
	vb.add_child(header)

	_counter_lbl = Label.new()
	_counter_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter_lbl.add_theme_font_size_override("font_size", 15)
	_counter_lbl.add_theme_color_override("font_color", Color(0.70, 0.88, 0.96, 0.95))
	header.add_child(_counter_lbl)

	_title_lbl = Label.new()
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.add_theme_font_size_override("font_size", 30)
	_title_lbl.add_theme_color_override("font_color", Color(0.0, 0.90, 1.0, 1.0))
	_title_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.14, 0.22, 1.0))
	_title_lbl.add_theme_constant_override("outline_size", 6)
	header.add_child(_title_lbl)

	_prompt_box = HBoxContainer.new()
	_prompt_box.name = "PromptBox"
	_prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_box.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(_prompt_box)

	_hint_lbl = Label.new()
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.add_theme_font_size_override("font_size", 14)
	_hint_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92, 0.95))
	_hint_lbl.text = "Presiona las teclas o espera · ESC = saltar"
	vb.add_child(_hint_lbl)


func start() -> void:
	if not is_instance_valid(_human) or _started or _done:
		return
	_started = true
	visible = true
	_step_index = 0
	set_process(true)
	_begin_step(STEPS[0])


func stop() -> void:
	_done = true
	_awaiting_weapon = false
	_pending_crate = null
	_active_step = ""
	_current_target = null
	_unfreeze()
	if is_instance_valid(_backdrop):
		_backdrop.visible = false
	if is_instance_valid(_card):
		_card.visible = false
	visible = false
	set_process(false)
	_disconnect_events()


func is_blocking() -> bool:
	return _frozen


func _exit_tree() -> void:
	_disconnect_events()


func _disconnect_events() -> void:
	if not is_instance_valid(EventManager):
		return
	if EventManager.weapon_crate_spawned.is_connected(_on_weapon_crate_spawned):
		EventManager.weapon_crate_spawned.disconnect(_on_weapon_crate_spawned)
	if EventManager.weapon_picked_up.is_connected(_on_weapon_picked_up):
		EventManager.weapon_picked_up.disconnect(_on_weapon_picked_up)


func _freeze() -> void:
	if _frozen:
		return
	_frozen = true
	if is_inside_tree() and get_tree():
		get_tree().paused = true


func _unfreeze() -> void:
	if not _frozen:
		return
	_frozen = false
	if is_inside_tree() and get_tree():
		get_tree().paused = false


func _begin_step(id: String, explicit_target: Node3D = null) -> void:
	_active_step = id
	_elapsed = 0.0
	_anim_t = 0.0

	var title_txt: String = ""
	var counter_txt: String = ""
	var items: Array = []

	match id:
		"move":
			counter_txt = "PASO 1/4"
			title_txt = "MUÉVETE"
			items = [
				{"action": "move", "label": "Muévete"},
				{"action": "jump", "label": "Salta (doble salto)"},
			]
			_current_target = _human as Node3D
			_hole_radius = 135.0
		"attack":
			counter_txt = "PASO 2/4"
			title_txt = "ATACA"
			items = [
				{"action": "attack_basic", "label": "Básico"},
				{"action": "attack_kick", "label": "Patada"},
				{"action": "attack_heavy", "label": "Fuerte (mantén = carga)"},
			]
			var enemy_node: Variant = _enemy_provider.call() if _enemy_provider.is_valid() else null
			if enemy_node is Node3D and is_instance_valid(enemy_node):
				_current_target = enemy_node as Node3D
			else:
				_current_target = _human as Node3D
			_hole_radius = 135.0
		"defense":
			counter_txt = "PASO 3/4"
			title_txt = "DEFIÉNDETE"
			items = [
				{"action": "block", "label": "Bloquea"},
				{"action": "dash", "label": "Dash"},
				{"label": "Suelta justo antes del golpe = PARRY"},
			]
			_current_target = _human as Node3D
			_hole_radius = 135.0
		"card":
			counter_txt = "PASO 4/4"
			title_txt = "LA TARJETA"
			items = [
				{"action": "move", "label": "Agarra la tarjeta y llévala a tu zona"},
			]
			_current_target = _keycard
			_hole_radius = 95.0
		"weapon":
			counter_txt = "EXTRA"
			title_txt = "EL ARMA"
			items = [
				{"action": "move", "label": "Pisa la caja para agarrar un arma"},
			]
			_current_target = explicit_target
			_hole_radius = 110.0

	_counter_lbl.text = counter_txt
	_title_lbl.text = title_txt
	ControllerPrompts.populate_prompt_bar(_prompt_box, items, 28, 17, _family)
	_backdrop.visible = true
	_card.visible = true
	visible = true
	_freeze()
	_update_spotlight()


func _advance_step() -> void:
	if _active_step == "weapon":
		_unfreeze()
		_finish_cleanup()
		return

	_step_index += 1
	if _step_index < STEPS.size():
		_begin_step(STEPS[_step_index])
		return

	# Al terminar "card": persistir, descongelar y quedar atento a la primera caja de arma
	_persist_completed()
	_unfreeze()
	_backdrop.visible = false
	_card.visible = false
	_active_step = ""
	_current_target = null
	_awaiting_weapon = true
	_weapon_watch_t = 0.0


func _persist_completed() -> void:
	if _completed_saved:
		return
	_completed_saved = true
	if is_instance_valid(SaveManager):
		SaveManager.settings["onboarding_completed"] = true
		SaveManager.save_game()


func _finish_cleanup() -> void:
	_done = true
	_awaiting_weapon = false
	_pending_crate = null
	_active_step = ""
	_current_target = null
	_unfreeze()
	if is_instance_valid(_backdrop):
		_backdrop.visible = false
	if is_instance_valid(_card):
		_card.visible = false
	visible = false
	set_process(false)
	_disconnect_events()


func _skip_all() -> void:
	if _active_step != "" and not _completed_saved:
		_persist_completed()
	_unfreeze()
	_finish_cleanup()


func _process(delta: float) -> void:
	if _done:
		return

	if _frozen:
		_anim_t += delta
		_update_spotlight()
		_elapsed += delta
		var limit: float = WEAPON_CARD_SECONDS if _active_step == "weapon" else TIP_SECONDS
		if _elapsed >= limit:
			_advance_step()
	elif _awaiting_weapon:
		if get_tree() and get_tree().paused:
			return
		if _pending_crate != null:
			_weapon_wait_t += delta
			if not is_instance_valid(_pending_crate):
				_finish_cleanup()
			elif _pending_crate.global_position.y <= _pending_landing.y + WEAPON_LAND_TOLERANCE or _weapon_wait_t >= WEAPON_APPEAR_TIMEOUT:
				_begin_weapon_card(_pending_crate)
		else:
			_weapon_watch_t += delta
			if _weapon_watch_t >= WEAPON_WAIT_MAX:
				_finish_cleanup()


func _on_weapon_crate_spawned(crate: Node, _weapon_id: String, world_pos: Vector3) -> void:
	if _done or _weapon_card_shown or not _awaiting_weapon or _pending_crate != null:
		return
	if crate is Node3D:
		_pending_crate = crate as Node3D
		_pending_landing = world_pos
		_weapon_wait_t = 0.0


func _on_weapon_picked_up(fighter: Node, _wid: String, _wpos: Vector3) -> void:
	if fighter == _human and not _done:
		if _frozen and _active_step == "weapon":
			_unfreeze()
			_finish_cleanup()
		elif _awaiting_weapon:
			_finish_cleanup()


func _begin_weapon_card(crate: Node3D) -> void:
	_weapon_card_shown = true
	_pending_crate = null
	_begin_step("weapon", crate)


func _update_spotlight() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var px: Vector2 = vp * 0.5
	if is_instance_valid(_current_target) and is_instance_valid(_camera):
		var h_off: float = 0.85
		if _active_step == "card":
			h_off = 0.1
		elif _active_step == "weapon":
			h_off = 0.0
		var world: Vector3 = _current_target.global_position + Vector3(0.0, h_off, 0.0)
		if not _camera.is_position_behind(world):
			px = _camera.unproject_position(world)

	var r: float = _hole_radius
	px.x = clampf(px.x, r + 8.0, maxf(r + 8.0, vp.x - r - 8.0))
	px.y = clampf(px.y, r + 8.0, maxf(r + 8.0, vp.y - r - 8.0))

	var pulse: float = 0.5 + 0.5 * sin(_anim_t * 6.0)
	if _shader_mat:
		_shader_mat.set_shader_parameter("viewport_size", vp)
		_shader_mat.set_shader_parameter("hole_center_px", px)
		_shader_mat.set_shader_parameter("hole_radius_px", r)
		_shader_mat.set_shader_parameter("pulse", pulse)

	if is_instance_valid(_card):
		_card.reset_size()
		var cw: float = maxf(_card.size.x, CARD_MIN_WIDTH)
		var ch: float = _card.size.y
		var x: float = clampf(px.x - cw * 0.5, 16.0, maxf(16.0, vp.x - cw - 16.0))
		var y: float = px.y + r + 26.0
		if y + ch > vp.y - 16.0:
			y = px.y - r - ch - 26.0
		y = clampf(y, 16.0, maxf(16.0, vp.y - ch - 16.0))
		_card.position = Vector2(x, y)


func handle_always_input(event: InputEvent) -> bool:
	if not _frozen:
		return false

	if (event is InputEventKey and event.pressed and not event.is_echo() and event.physical_keycode == KEY_ESCAPE) \
		or (event is InputEventJoypadButton and event.pressed and not event.is_echo() and event.button_index == JOY_BUTTON_START):
		_skip_all()
		get_viewport().set_input_as_handled()
		return true

	if _active_step != "" and accepts_event(_active_step, event, _device_type, _joypad_id):
		_advance_step()
		get_viewport().set_input_as_handled()
		return true

	get_viewport().set_input_as_handled()
	return true


func _joy_matches_device(event: InputEvent, device_type: String, joypad_id: int) -> bool:
	if device_type == "any":
		return true
	if device_type != "joypad" or joypad_id < 0:
		return false
	return event.device == joypad_id


func accepts_event(step_id: String, event: InputEvent, device_type: String, joypad_id: int) -> bool:
	if event == null or event.is_echo():
		return false

	var is_key_pressed: bool = (event is InputEventKey) and event.pressed
	var is_joy_btn_pressed: bool = (event is InputEventJoypadButton) and event.pressed
	var is_joy_motion: bool = (event is InputEventJoypadMotion)

	if is_joy_btn_pressed or is_joy_motion:
		if not _joy_matches_device(event, device_type, joypad_id):
			return false
	elif is_key_pressed:
		if device_type != "keyboard" and device_type != "any":
			return false

	match step_id:
		"move", "card", "weapon":
			if GameConfig.get_event_action(event, device_type, joypad_id) == "jump":
				return true
			if is_key_pressed:
				var kc: Key = (event as InputEventKey).physical_keycode
				return kc == KEY_A or kc == KEY_D or kc == KEY_LEFT or kc == KEY_RIGHT
			if is_joy_btn_pressed:
				var btn: JoyButton = (event as InputEventJoypadButton).button_index
				return btn == JOY_BUTTON_DPAD_LEFT or btn == JOY_BUTTON_DPAD_RIGHT
			if is_joy_motion:
				var jm := event as InputEventJoypadMotion
				return jm.axis == JOY_AXIS_LEFT_X and absf(jm.axis_value) > 0.55
			return false

		"attack":
			var act: String = GameConfig.get_event_action(event, device_type, joypad_id)
			return act == "attack_basic" or act == "attack_kick" or act == "attack_heavy"

		"defense":
			if GameConfig.get_event_action(event, device_type, joypad_id) == "dash":
				return true
			if is_key_pressed:
				var kc: Key = (event as InputEventKey).physical_keycode
				return kc == KEY_C or kc == KEY_U or kc == KEY_CTRL
			if is_joy_btn_pressed:
				return (event as InputEventJoypadButton).button_index == JOY_BUTTON_LEFT_SHOULDER
			if is_joy_motion:
				var jm := event as InputEventJoypadMotion
				return jm.axis == JOY_AXIS_TRIGGER_LEFT and jm.axis_value > 0.5
			return false

	return false

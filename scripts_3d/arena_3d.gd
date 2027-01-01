extends Node3D

## Arena 2.5D Real Multijugador Local (2 a 6 jugadores: 1v1, 2v2, 3v3)
## - Spawnea dinámicamente todos los slots configurados en GameConfig (Teclado, Mandos Xbox/PS/Switch e IA)
## - Soporta conexión/desconexión de mandos en vivo durante la partida (hot-plug)
## - HUD escalable estilo Super Smash Bros. Ultimate + Cámara 3D compartida + Pausa con ESC / Start

enum MatchPhase { DEPLOY, PLAYING, OVERTIME, FINISHED }


class PauseRelay extends Node:
	var arena: Node = null

	func _process(delta: float) -> void:
		if is_instance_valid(arena):
			arena.call("_update_fps_counter", delta)

	func _input(event: InputEvent) -> void:
		if is_instance_valid(arena):
			arena.call("_handle_always_input", event)

	func _unhandled_input(event: InputEvent) -> void:
		if is_instance_valid(arena):
			arena.call("_handle_always_unhandled_input", event)

const FIGHTER_SCENE: PackedScene = preload("res://scenes_3d/player_3d.tscn")
const SMASH_CARD_SCENE: PackedScene = preload("res://scenes_3d/smash_fighter_card.tscn")
const AMBIENT_FX_SCRIPT: GDScript = preload("res://scripts_3d/arena_ambient_fx.gd")
const DYNAMIC_STAGE_SCRIPT: GDScript = preload("res://scripts_3d/arena_dynamic_stage.gd")
const DIAGRAM_SCRIPT: GDScript = preload("res://scripts_3d/ui/controls_diagram_panel.gd")
const TEX_VICTORY_FUGITIVES: Texture2D = preload("res://assets/ui/victory_logo_fugitives.png")
const TEX_VICTORY_GUARDS: Texture2D = preload("res://assets/ui/victory_logo_guards.png")
const TEX_PANEL_CYAN: Texture2D = preload("res://assets/ui/pixel/ui_panel_cyan.png")
const TEX_BTN_STEEL: Texture2D = preload("res://assets/ui/pixel/ui_btn_steel.png")
const TEX_BTN_GOLD: Texture2D = preload("res://assets/ui/pixel/ui_btn_gold.png")
const TEX_BANNER_HAZARD: Texture2D = preload("res://assets/ui/pixel/ui_banner_hazard.png")
const FINAL_ALERT_THRESHOLD: float = 10.0

@export var arena_theme: String = ""
@export var deploy_duration: float = 3.0
@export var round_duration: float = 180.0
@export var overtime_hold_goal: float = 3.0
@export var ko_respawn_delay: float = 3.0

const UNIFIED_CAMERA_Z: float = 24.5

@export var ko_min := Vector2(-20.5, -5.8)
@export var ko_max := Vector2(20.5, 14.0)
@export var min_cam_z: float = 24.5
@export var max_cam_z: float = 24.5
@export var camera_smooth: float = 5.5

@onready var keycard: MasterKeycard3D = $MasterKeycard3D
@onready var camera: Camera3D = $DynamicCamera3D

@onready var left_spawn: Marker3D = $Spawns/PlayerSpawn
@onready var right_spawn: Marker3D = $Spawns/SentinelSpawn
@onready var capsule_spawn: Marker3D = $Spawns/CapsuleRespawn
@onready var keycard_drop_top: Marker3D = $Spawns/KeycardDropTop
@onready var keycard_center: Marker3D = $Spawns/KeycardCenter

# HUD Superior
@onready var timer_label: Label = $HUD/TopMatchBar/VBox/TimerLabel
@onready var holder_label: Label = $HUD/TopMatchBar/VBox/HolderLabel
@onready var overtime_bar: ProgressBar = $HUD/TopMatchBar/VBox/OvertimeBar
@onready var event_banner: Label = $HUD/EventBanner

# HUD Victoria
@onready var victory_overlay: PanelContainer = $HUD/VictoryOverlay
@onready var victory_title: Label = $HUD/VictoryOverlay/VBox/VictoryTitle
@onready var victory_lore: Label = $HUD/VictoryOverlay/VBox/VictoryLore

# HUD Inferior
@onready var bottom_bar: HBoxContainer = $HUD/BottomBar
@onready var controls_panel: PanelContainer = $HUD/ControlsPanel
@onready var help_pill: Label = $HUD/HelpPill

var fighters: Array[PlayerFighter3D] = []
var fighter_cards: Dictionary = {} # slot_index -> SmashFighterCard

var phase: MatchPhase = MatchPhase.DEPLOY
var deploy_timer: float = 3.0
var round_timer: float = 180.0
var overtime_hold_timer: float = 0.0
var overtime_holder_team: String = ""

var shake_strength: float = 0.0
var hitstop_active: bool = false
var _hitstop_token: int = 0
var _parry_flash_rect: ColorRect = null
var _parry_flash_tween: Tween = null
var _round_id: int = 0
var _banner_tween: Tween = null
var _pause_overlay: PanelContainer = null
var _pause_resume_btn: Button = null
var _pause_music_btn: Button = null
var _pause_sfx_btn: Button = null
var _pause_vib_btn: Button = null
var _pause_screen_btn: Button = null
var _pause_fps_btn: Button = null
var _victory_rematch_btn: Button = null
var _fps_panel: PanelContainer = null
var _fps_label: Label = null
var _fps_update_accum: float = 0.0
var _is_paused: bool = false
var _ai_bots_active: bool = true
var _overtime_music_started: bool = false
var _last_deploy_sec: int = -1
var _deploy_descent_started: bool = false
var _deploy_intro_guard: float = 0.0

# Sistema de Alerta Roja en los últimos 10 segundos
var _final_alert_active: bool = false
var _alert_intensity: float = 0.0
var _alert_pulse_time: float = 0.0
var _last_final_countdown_sec: int = -1
var _world_env: WorldEnvironment = null
var _env_runtime: Environment = null
var _foundry_lights: FoundryLights3D = null
var _far_backdrop: Sprite3D = null
var _base_bg_color: Color = Color(0.016, 0.025, 0.042, 1.0)
var _base_ambient_color: Color = Color(0.16, 0.25, 0.36, 1.0)
var _base_ambient_energy: float = 0.58
var _base_fog_albedo: Color = Color(0.26, 0.42, 0.56, 1.0)
var _base_fog_emission: Color = Color(0.02, 0.032, 0.052, 1.0)
var _base_fog_density: float = 0.024
var _base_backdrop_modulate: Color = Color(0.6, 0.72, 0.85, 1.0)
var _alert_vignette: ColorRect = null
var _alert_vignette_mat: ShaderMaterial = null
var _alert_strip_root: Control = null
var _alert_left_lbl: Label = null
var _alert_right_lbl: Label = null
var _alert_slam_panel: PanelContainer = null
var _alert_slam_title: Label = null
var _alert_slam_sub: Label = null
var _alert_slam_tween: Tween = null
var _top_bar_base_style: StyleBox = null
var _top_bar_alert_style: StyleBoxFlat = null

# Sistema de Identificación Visual de Jugadores 2v2 / 3v3 (Balizas 2D sobre cabeza + haz de ubicación)
var _trackers_layer: Control = null
var _fighter_trackers: Dictionary = {} # slot_index -> Dictionary
var _tracker_pulse_t: float = 0.0
var _dynamic_stage: Node = null

# Sistemas de arquitectura Alfa (Object Pooling y Paralaje 2.5D)
var _vfx_pool_manager: VFXPoolManager3D = null
var _weapon_spawner: WeaponSpawner3D = null
var cached_oneway_platforms: Array[Node3D] = []
var _backdrop_base_pos: Vector3 = Vector3.ZERO
var _backdrop_has_base_pos: bool = false
var _round_elapsed_sec: float = 0.0
var _help_prompt_panel: PanelContainer = null
var _controls_overlay: PanelContainer = null
var _controls_diagram: ControlsDiagramPanel = null
var _controls_close_btn: Button = null
var _victory_backdrop: ColorRect = null
var _victory_flash_rect: ColorRect = null
var _victory_logo_tex: TextureRect = null
var _victory_action_row: HBoxContainer = null
var _victory_hint_bar: HBoxContainer = null
var _last_winner_team: String = ""
var _onboarding: OnboardingTips = null


func _ready() -> void:
	GameConfig.in_match = true
	get_tree().paused = false
	_is_paused = false
	if GameConfig.vs_intro_active and get_tree().root.get_node_or_null("VsTransitionOverlay") == null:
		GameConfig.vs_intro_active = false
	_stabilize_glb_materials($ArenaGeometry, false)
	_stabilize_glb_materials($BackgroundFactory, true)
	if has_node("ForegroundFraming"):
		_stabilize_glb_materials($ForegroundFraming, true)

	# Eliminar instancias estáticas de plantilla de la escena para instanciar los slots dinámicos
	if GameConfig.game_mode == "vs_ai":
		GameConfig.sync_vs_ai_devices(true)
	if has_node("Player3D"):
		$Player3D.queue_free()
	for child in bottom_bar.get_children():
		child.queue_free()
	bottom_bar.offset_top = -126.0
	bottom_bar.offset_bottom = -10.0

	round_duration = GameConfig.round_duration_sec
	_ai_bots_active = GameConfig.ai_enabled

	_spawn_match_fighters()

	keycard.carrier_changed.connect(_on_keycard_carrier_changed)
	GameConfig.devices_changed.connect(_on_devices_changed)
	GameConfig.slots_changed.connect(_sync_fighter_devices_live)

	controls_panel.visible = false
	help_pill.visible = false
	_update_controls_help_text()
	_setup_dynamic_controls_hud()

	_setup_final_alert_system()
	_setup_arena_ambient_fx()
	_setup_alpha_systems()
	_setup_fps_counter_hud()
	_setup_player_trackers()
	_build_pause_and_victory_buttons()
	_start_new_round()


func _exit_tree() -> void:
	if is_instance_valid(_onboarding):
		_onboarding.stop()
	if is_inside_tree() and get_tree():
		get_tree().paused = false
	if is_instance_valid(GameConfig) and GameConfig.fps_counter_changed.is_connected(_on_fps_counter_changed):
		GameConfig.fps_counter_changed.disconnect(_on_fps_counter_changed)


func _maybe_start_onboarding() -> void:
	if is_instance_valid(_onboarding):
		return
	if GameConfig.game_mode != "vs_ai":
		return
	if bool(SaveManager.settings.get("onboarding_completed", false)):
		return
	var human: Node = null
	for f in fighters:
		if is_instance_valid(f) and GameConfig.is_human_device(String(f.device_type)):
			human = f
			break
	if human == null:
		return
	_onboarding = OnboardingTips.new()
	_onboarding.name = "OnboardingTips"
	add_child(_onboarding)
	_onboarding.setup(human, camera, keycard, _onboarding_enemy_target)
	_onboarding.start()


func _onboarding_enemy_target() -> Node3D:
	var human: Node3D = null
	for f in fighters:
		if is_instance_valid(f) and GameConfig.is_human_device(String(f.device_type)):
			human = f
			break
	if human == null:
		return null
	var best: Node3D = null
	var best_d: float = INF
	for f in fighters:
		if not is_instance_valid(f) or f == human or not f.visible or f.is_ko_waiting:
			continue
		var d: float = f.global_position.distance_squared_to(human.global_position)
		if d < best_d:
			best_d = d
			best = f
	return best


func _setup_fps_counter_hud() -> void:
	var hud := get_node_or_null("HUD") as CanvasLayer
	if not hud:
		return
	var panel := PanelContainer.new()
	panel.name = "FpsCounterOverlay"
	panel.z_index = 55
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -168.0
	panel.offset_top = 12.0
	panel.offset_right = -14.0
	panel.offset_bottom = 44.0

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.14, 0.84)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(0.0, 0.90, 1.0, 0.92)
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	panel.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.name = "FpsLabel"
	lbl.text = "FPS: 60"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)

	hud.add_child(panel)
	_fps_panel = panel
	_fps_label = lbl
	_fps_panel.visible = GameConfig.show_fps_counter
	if not GameConfig.fps_counter_changed.is_connected(_on_fps_counter_changed):
		GameConfig.fps_counter_changed.connect(_on_fps_counter_changed)


func _on_fps_counter_changed(enabled: bool) -> void:
	if is_instance_valid(_fps_panel):
		_fps_panel.visible = enabled
	if is_instance_valid(_pause_fps_btn):
		_pause_fps_btn.text = GameConfig.get_fps_counter_label()


func _update_fps_counter(delta: float) -> void:
	if not is_instance_valid(_fps_panel) or not _fps_panel.visible or not is_instance_valid(_fps_label):
		return
	_fps_update_accum += delta
	if _fps_update_accum < 0.20:
		return
	_fps_update_accum = 0.0
	var fps: int = int(roundf(Engine.get_frames_per_second()))
	var frame_ms: float = (1000.0 / float(maxi(fps, 1)))
	_fps_label.text = "%d FPS  (%.1f ms)" % [fps, frame_ms]
	if fps >= 55:
		_fps_label.add_theme_color_override("font_color", Color(0.18, 0.96, 0.62, 1.0))
	elif fps >= 35:
		_fps_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.20, 1.0))
	else:
		_fps_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.36, 1.0))


func _setup_alpha_systems() -> void:
	_vfx_pool_manager = VFXPoolManager3D.new()
	add_child(_vfx_pool_manager)
	_vfx_pool_manager.setup()

	_weapon_spawner = WeaponSpawner3D.new()
	add_child(_weapon_spawner)
	_weapon_spawner.configure_bounds(ko_min, ko_max, keycard_drop_top.global_position.y)
	_weapon_spawner.set_fighters_cache(fighters)

	cached_oneway_platforms.clear()
	for p in get_tree().get_nodes_in_group("oneway_platforms"):
		if p is Node3D:
			cached_oneway_platforms.append(p as Node3D)

	if is_instance_valid(_dynamic_stage) and _dynamic_stage.has_method("set_fighters_cache"):
		_dynamic_stage.call("set_fighters_cache", fighters)

	for f in fighters:
		if is_instance_valid(f):
			f.set_vfx_pool(_vfx_pool_manager)
			f.weapon_spawner_ref = _weapon_spawner
			f.set_arena_caches(fighters, cached_oneway_platforms, _weapon_spawner.active_crates)


func _spawn_match_fighters() -> void:
	fighters.clear()
	fighter_cards.clear()

	# Respaldo defensivo si se ejecuta la escena de arena directamente con F6 en el editor
	if int(GameConfig.get_team_validation()["empty"]) > 0:
		GameConfig.fill_empty_slots_with_ai()
	GameConfig.ensure_balanced_match_teams()

	var active_slots := GameConfig.get_active_slots()
	var count := active_slots.size()
	bottom_bar.add_theme_constant_override("separation", 28 if count <= 2 else (14 if count <= 4 else 6))

	for s_data in active_slots:
		var slot_idx := int(s_data["slot"])
		var char_cfg := GameConfig.get_character(String(s_data["character_id"]))

		var f := FIGHTER_SCENE.instantiate() as PlayerFighter3D
		f.name = "Fighter_%s" % String(s_data["tag"])
		add_child(f)
		f.configure_slot(s_data, char_cfg, keycard)
		f.ai_passive_dummy = not _ai_bots_active
		fighters.append(f)

		# Tarjeta HUD estilo Super Smash Bros. Ultimate (escala limpia para 2, 4 o 6 jugadores)
		var card := SMASH_CARD_SCENE.instantiate() as SmashFighterCard
		bottom_bar.add_child(card)
		var card_scale := 1.0 if count <= 2 else (0.86 if count <= 4 else 0.67)
		card.set_compact_scale(card_scale)
		card.configure_from_slot(s_data, char_cfg)
		fighter_cards[slot_idx] = card

		f.instability_changed.connect(func(v: float) -> void: card.set_instability(v, true))
		f.shield_changed.connect(func(cur: float, mx: float) -> void: card.set_shield(cur, mx))
		f.dash_cooldown_changed.connect(func(rem: float, tot: float) -> void: card.set_dash_cooldown(rem, tot))
		f.combo_updated.connect(func(cnt: int, move_lbl: String) -> void: card.set_combo(cnt, move_lbl))
		f.weapon_state_changed.connect(func(wid: String, ammo: int, max_ammo: int, tleft: float, tmax: float) -> void: card.set_weapon_state(wid, ammo, max_ammo, tleft, tmax))
		f.parried_hit.connect(func(atk: Node) -> void: _on_fighter_parried(f, atk))
		f.landed_hit.connect(_on_fighter_landed_hit)
		f.keycard_drop_requested.connect(_on_keycard_drop_requested)
		f.shield_broken.connect(_on_shield_broken)


func _sync_fighter_devices_live() -> void:
	var active_slots := GameConfig.get_active_slots()
	for i in range(mini(fighters.size(), active_slots.size())):
		var f := fighters[i]
		var s_data := active_slots[i]
		var char_cfg := GameConfig.get_character(String(s_data["character_id"]))
		f.set_device(String(s_data["device_type"]), int(s_data["joypad_id"]))
		if fighter_cards.has(f.slot_index):
			var card: SmashFighterCard = fighter_cards[f.slot_index]
			card.configure_from_slot(s_data, char_cfg)
			card.set_instability(f.instability, false)
		_refresh_single_tracker_style(f)


func _on_devices_changed(_msg: String) -> void:
	_sync_fighter_devices_live()


func _get_spawn_for_fighter(f: PlayerFighter3D, team_order: int, team_total: int) -> Vector3:
	var base_pos := left_spawn.global_position if f.team == "fugitives" else right_spawn.global_position
	var spread := (float(team_order) - (float(team_total - 1) * 0.5)) * 1.15
	return base_pos + Vector3(spread, 0.0, 0.0)


func _stabilize_glb_materials(node: Node, is_background: bool = false) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for i in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(i)
				if mat is BaseMaterial3D:
					var m := mat.duplicate() as BaseMaterial3D
					m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
					if m.emission_enabled:
						# Neón saturado estilo REPLACED: halo limpio sin quemarse a blanco plano
						m.albedo_color = Color(m.emission.r * 0.45, m.emission.g * 0.45, m.emission.b * 0.45, 1.0)
						m.emission_energy_multiplier = minf(m.emission_energy_multiplier, 1.55 if is_background else 2.45)
					else:
						# Separación de planos estilo REPLACED: fondo más tenue/profundo para que los personajes destaquen
						m.metallic = minf(m.metallic, 0.46)
						m.roughness = maxf(m.roughness, 0.58)
						m.normal_scale = minf(m.normal_scale, 0.65)
						if is_background:
							m.albedo_color = Color(m.albedo_color.r * 0.48, m.albedo_color.g * 0.50, m.albedo_color.b * 0.56, m.albedo_color.a)
						else:
							m.albedo_color = Color(m.albedo_color.r * 0.86, m.albedo_color.g * 0.88, m.albedo_color.b * 0.92, m.albedo_color.a)
					mi.set_surface_override_material(i, m)
	for child in node.get_children():
		_stabilize_glb_materials(child, is_background)


func _update_controls_help_text() -> void:
	var lbl := controls_panel.get_node_or_null("ControlsLabel") as Label
	if lbl:
		lbl.text = "MECHAPUNK INSURRECTION — CONTROLES Y COMBOS (TECLADO / MANDO)\n" \
			+ "TECLADO: [A/D] Mover | [W/Espacio] Salto/Doble | [S] Caída rápida | [Shift/L] Dash\n" \
			+ "         [J/Clic Izq] x3 Combo | [I/E] Patada | [K/Clic Der] Cargado | [C/Ctrl] Escudo\n" \
			+ "MANDO:   [Stick/D-Pad] Mover | [A] Salto | [X] x3 Combo | [Y] Patada | [B] Cargado\n" \
			+ "         [RB/RT] Dash | [LB/LT] Escudo | [L3/Tab] Ubicar | [Start] Pausa\n" \
			+ "TÉCNICAS: [Arriba + Golpe] Uppercut (lanza al aire) | [Abajo + Golpe] Barrida / Meteoro aéreo\n" \
			+ "         [Dash + Golpe] Dash Strike | [Escudo justo al impacto] ★ Parry Perfecto"


func _style_overlay_btn(btn: Button, primary: bool = false) -> void:
	var sb_n := StyleBoxTexture.new()
	sb_n.texture = TEX_BTN_STEEL
	sb_n.texture_margin_left = 10
	sb_n.texture_margin_right = 10
	sb_n.texture_margin_top = 10
	sb_n.texture_margin_bottom = 10
	sb_n.content_margin_left = 14
	sb_n.content_margin_right = 14
	sb_n.content_margin_top = 8
	sb_n.content_margin_bottom = 8
	if primary:
		sb_n.modulate_color = Color(0.85, 1.0, 1.05, 1.0)

	var sb_f := StyleBoxTexture.new()
	sb_f.texture = TEX_BTN_GOLD
	sb_f.texture_margin_left = 16
	sb_f.texture_margin_right = 16
	sb_f.texture_margin_top = 14
	sb_f.texture_margin_bottom = 14
	sb_f.content_margin_left = 14
	sb_f.content_margin_right = 14
	sb_f.content_margin_top = 8
	sb_f.content_margin_bottom = 8

	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_f)
	btn.add_theme_stylebox_override("focus", sb_f)
	btn.add_theme_stylebox_override("pressed", sb_f)


func _build_pause_and_victory_buttons() -> void:
	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud:
		_victory_backdrop = ColorRect.new()
		_victory_backdrop.name = "VictoryBackdrop"
		_victory_backdrop.visible = false
		_victory_backdrop.z_index = 58
		_victory_backdrop.process_mode = Node.PROCESS_MODE_ALWAYS
		_victory_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
		_victory_backdrop.color = Color(0.02, 0.015, 0.055, 0.72)
		_victory_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(_victory_backdrop)

		_victory_flash_rect = ColorRect.new()
		_victory_flash_rect.name = "VictoryFlash"
		_victory_flash_rect.visible = false
		_victory_flash_rect.z_index = 62
		_victory_flash_rect.process_mode = Node.PROCESS_MODE_ALWAYS
		_victory_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_victory_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
		_victory_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(_victory_flash_rect)

		_parry_flash_rect = ColorRect.new()
		_parry_flash_rect.name = "ParryFlash"
		_parry_flash_rect.visible = false
		_parry_flash_rect.z_index = 61
		_parry_flash_rect.process_mode = Node.PROCESS_MODE_ALWAYS
		_parry_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_parry_flash_rect.color = Color(0.45, 0.98, 1.0, 0.0)
		_parry_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(_parry_flash_rect)

	victory_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	victory_overlay.z_index = 60
	victory_overlay.offset_left = -380.0
	victory_overlay.offset_top = -235.0
	victory_overlay.offset_right = 380.0
	victory_overlay.offset_bottom = 235.0
	var transparent_sb := StyleBoxEmpty.new()
	victory_overlay.add_theme_stylebox_override("panel", transparent_sb)

	var v_vbox := victory_overlay.get_node("VBox") as VBoxContainer
	if v_vbox:
		v_vbox.add_theme_constant_override("separation", 14)
		victory_title.visible = false
		if not v_vbox.has_node("VictoryLogoTex"):
			var logo_tr := TextureRect.new()
			logo_tr.name = "VictoryLogoTex"
			logo_tr.custom_minimum_size = Vector2(680, 260)
			logo_tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			logo_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			logo_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			logo_tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			logo_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v_vbox.add_child(logo_tr)
			v_vbox.move_child(logo_tr, 0)
			_victory_logo_tex = logo_tr
		var hint_lbl := v_vbox.get_node_or_null("RestartHint") as Label
		if hint_lbl:
			hint_lbl.visible = false
			if not v_vbox.has_node("VictoryPromptBar"):
				var vbar := HBoxContainer.new()
				vbar.name = "VictoryPromptBar"
				vbar.alignment = BoxContainer.ALIGNMENT_CENTER
				v_vbox.add_child(vbar)
				v_vbox.move_child(vbar, hint_lbl.get_index() + 1)
				_victory_hint_bar = vbar
				ControllerPrompts.attach_dynamic_prompt_bar(self, vbar, [
					{"action": "move", "label": "Elegir"},
					{"action": "confirm", "label": "Aceptar"},
					{"action": "rematch", "label": "Revancha"},
				], 20, 12)
		if not v_vbox.has_node("ActionRow"):
			var row := HBoxContainer.new()
			row.name = "ActionRow"
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 14)
			var b_rematch := Button.new()
			b_rematch.text = "↻ REVANCHA"
			b_rematch.custom_minimum_size = Vector2(180, 44)
			b_rematch.pressed.connect(_start_new_round)
			_style_overlay_btn(b_rematch, true)
			_victory_rematch_btn = b_rematch

			var b_chars := Button.new()
			b_chars.text = "VOLVER A ELEGIR"
			b_chars.custom_minimum_size = Vector2(210, 44)
			b_chars.pressed.connect(func() -> void:
				GameConfig.reset_human_picks()
				_goto_scene("res://scenes_3d/menus/fighter_select.tscn")
			)
			_style_overlay_btn(b_chars, false)

			var b_arena := Button.new()
			b_arena.text = "CAMBIAR ESCENARIO"
			b_arena.custom_minimum_size = Vector2(210, 44)
			b_arena.pressed.connect(func() -> void: _goto_scene("res://scenes_3d/menus/stage_select.tscn"))
			_style_overlay_btn(b_arena, false)

			b_rematch.focus_neighbor_right = b_chars.get_path()
			b_rematch.focus_neighbor_left = b_arena.get_path()
			b_chars.focus_neighbor_left = b_rematch.get_path()
			b_chars.focus_neighbor_right = b_arena.get_path()
			b_arena.focus_neighbor_left = b_chars.get_path()
			b_arena.focus_neighbor_right = b_rematch.get_path()

			row.add_child(b_rematch)
			row.add_child(b_chars)
			row.add_child(b_arena)
			v_vbox.add_child(row)
			_victory_action_row = row
			AudioManager.attach_ui_sounds(victory_overlay)

	var panel := PanelContainer.new()
	panel.name = "PauseOverlay"
	panel.visible = false
	panel.z_index = 60
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -245
	panel.offset_top = -315
	panel.offset_right = 245
	panel.offset_bottom = 315
	var sb := StyleBoxTexture.new()
	sb.texture = TEX_PANEL_CYAN
	sb.texture_margin_left = 24
	sb.texture_margin_right = 24
	sb.texture_margin_top = 22
	sb.texture_margin_bottom = 22
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vb)

	var title := Label.new()
	title.text = "MECHAPUNK INSURRECTION — PAUSA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.modulate = Color(0.22, 0.94, 1.0, 1.0)
	vb.add_child(title)

	var dev_lbl := Label.new()
	dev_lbl.name = "DevSummary"
	dev_lbl.visible = false
	vb.add_child(dev_lbl)

	var pause_hint_bar := HBoxContainer.new()
	pause_hint_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(pause_hint_bar)
	ControllerPrompts.attach_dynamic_prompt_bar(self, pause_hint_bar, [
		{"action": "confirm", "label": "Aceptar"},
		{"action": "cancel", "label": "Continuar"},
	], 18, 11)

	var b_resume := Button.new()
	b_resume.text = "▶ CONTINUAR"
	b_resume.set_meta("_mecha_skip_pressed_sfx", true)
	b_resume.pressed.connect(func() -> void: _set_paused(false))
	_style_overlay_btn(b_resume, true)
	_pause_resume_btn = b_resume
	vb.add_child(b_resume)

	var b_restart := Button.new()
	b_restart.text = "↻ REINICIAR RONDA"
	b_restart.pressed.connect(func() -> void:
		_set_paused(false)
		_start_new_round()
	)
	_style_overlay_btn(b_restart, false)
	vb.add_child(b_restart)

	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 8)
	var b_music := Button.new()
	b_music.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_music.text = AudioManager.get_music_volume_label()
	b_music.pressed.connect(func() -> void:
		b_music.text = AudioManager.cycle_music_volume()
	)
	_style_overlay_btn(b_music, false)
	_pause_music_btn = b_music
	var b_sfx := Button.new()
	b_sfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_sfx.text = AudioManager.get_sfx_volume_label()
	b_sfx.pressed.connect(func() -> void:
		b_sfx.text = AudioManager.cycle_sfx_volume()
	)
	_style_overlay_btn(b_sfx, false)
	_pause_sfx_btn = b_sfx
	vol_row.add_child(b_music)
	vol_row.add_child(b_sfx)
	vb.add_child(vol_row)

	# Control dedicado para subir y bajar intensidad de vibración (0% a 100%)
	var vib_row := HBoxContainer.new()
	vib_row.add_theme_constant_override("separation", 6)
	var b_vib_minus := Button.new()
	b_vib_minus.custom_minimum_size = Vector2(54, 0)
	b_vib_minus.text = "-"
	_style_overlay_btn(b_vib_minus, false)
	var b_vib_mid := Button.new()
	b_vib_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_vib_mid.text = GameConfig.get_vibration_label()
	_style_overlay_btn(b_vib_mid, false)
	_pause_vib_btn = b_vib_mid
	var b_vib_plus := Button.new()
	b_vib_plus.custom_minimum_size = Vector2(54, 0)
	b_vib_plus.text = "+"
	_style_overlay_btn(b_vib_plus, false)
	b_vib_minus.pressed.connect(func() -> void:
		b_vib_mid.text = GameConfig.adjust_vibration_intensity(-GameConfig.VIBRATION_STEP)
	)
	b_vib_mid.pressed.connect(func() -> void:
		b_vib_mid.text = GameConfig.cycle_vibration_intensity()
	)
	b_vib_plus.pressed.connect(func() -> void:
		b_vib_mid.text = GameConfig.adjust_vibration_intensity(GameConfig.VIBRATION_STEP)
	)
	vib_row.add_child(b_vib_minus)
	vib_row.add_child(b_vib_mid)
	vib_row.add_child(b_vib_plus)
	vb.add_child(vib_row)

	var b_screen := Button.new()
	b_screen.text = GameConfig.get_display_mode_label()
	b_screen.pressed.connect(func() -> void:
		b_screen.text = GameConfig.toggle_fullscreen()
	)
	_style_overlay_btn(b_screen, false)
	_pause_screen_btn = b_screen
	vb.add_child(b_screen)
	GameConfig.display_mode_changed.connect(func(_fs: bool) -> void:
		if is_instance_valid(_pause_screen_btn):
			_pause_screen_btn.text = GameConfig.get_display_mode_label()
	)

	var b_fps := Button.new()
	b_fps.text = GameConfig.get_fps_counter_label()
	b_fps.pressed.connect(func() -> void:
		b_fps.text = GameConfig.toggle_fps_counter()
	)
	_style_overlay_btn(b_fps, false)
	_pause_fps_btn = b_fps
	vb.add_child(b_fps)

	var b_ctrl := Button.new()
	b_ctrl.text = "VER CONTROLES"
	b_ctrl.pressed.connect(func() -> void:
		_toggle_controls_overlay(true)
	)
	_style_overlay_btn(b_ctrl, false)
	vb.add_child(b_ctrl)

	var b_save := Button.new()
	b_save.text = "GUARDAR PROGRESO [SAVE]"
	b_save.pressed.connect(func() -> void:
		if is_instance_valid(SaveManager):
			var ok: bool = SaveManager.save_game()
			b_save.text = "[OK] DATOS GUARDADOS EN DISCO" if ok else "[ERROR] NO SE PUDO GUARDAR"
	)
	_style_overlay_btn(b_save, false)
	vb.add_child(b_save)

	var b_chars := Button.new()
	b_chars.text = "CAMBIAR LUCHADORES"
	b_chars.pressed.connect(func() -> void:
		GameConfig.reset_human_picks()
		_goto_scene("res://scenes_3d/menus/fighter_select.tscn")
	)
	_style_overlay_btn(b_chars, false)
	vb.add_child(b_chars)

	var b_arenas := Button.new()
	b_arenas.text = "CAMBIAR ESCENARIO"
	b_arenas.pressed.connect(func() -> void: _goto_scene("res://scenes_3d/menus/stage_select.tscn"))
	_style_overlay_btn(b_arenas, false)
	vb.add_child(b_arenas)

	$HUD.add_child(panel)
	AudioManager.attach_ui_sounds(panel, [b_resume])
	_pause_overlay = panel
	# La arena y sus hijos deben ser pausables (PROCESS_MODE_PAUSABLE) para congelar reloj, luchadores, cajas y física;
	# solo PauseRelay, los overlays de menú y AudioManager siguen corriendo durante get_tree().paused = true.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var relay := PauseRelay.new()
	relay.name = "PauseRelay"
	relay.process_mode = Node.PROCESS_MODE_ALWAYS
	relay.arena = self
	add_child(relay)


func _set_paused(paused: bool) -> void:
	_is_paused = paused
	get_tree().paused = paused
	if is_instance_valid(_trackers_layer):
		_trackers_layer.visible = not paused and phase != MatchPhase.FINISHED
	if paused:
		GameConfig.stop_all_joy_vibrations()
	AudioManager.set_pause_ducking(paused)
	AudioManager.play_sfx("ui_accept" if paused else "ui_cancel", -3.5, 0.02)
	if _pause_overlay:
		_pause_overlay.visible = paused
		if paused:
			if is_instance_valid(_pause_music_btn):
				_pause_music_btn.text = AudioManager.get_music_volume_label()
			if is_instance_valid(_pause_sfx_btn):
				_pause_sfx_btn.text = AudioManager.get_sfx_volume_label()
			if is_instance_valid(_pause_vib_btn):
				_pause_vib_btn.text = GameConfig.get_vibration_label()
			if is_instance_valid(_pause_screen_btn):
				_pause_screen_btn.text = GameConfig.get_display_mode_label()
			if is_instance_valid(_pause_resume_btn):
				_pause_resume_btn.grab_focus()
		else:
			var fo := get_viewport().gui_get_focus_owner()
			if fo:
				fo.release_focus()


func _goto_scene(path: String) -> void:
	_is_paused = false
	get_tree().paused = false
	GameConfig.stop_all_joy_vibrations()
	GameConfig.vs_intro_active = false
	AudioManager.set_pause_ducking(false)
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(path)


func _resolve_arena_theme() -> String:
	if not arena_theme.is_empty():
		return arena_theme
	var low: String = name.to_lower()
	if "tren" in low or "train" in low:
		return "train"
	if "barco" in low or "ship" in low:
		return "ship"
	if "castillo" in low or "castle" in low:
		return "castle"
	if "selva" in low or "jungle" in low:
		return "jungle"
	if "cuantic" in low or "quantum" in low:
		return "quantum"
	if "templo" in low or "temple" in low:
		return "temple"
	if "nave" in low or "spaceship" in low:
		return "spaceship"
	if "tetris" in low:
		return "tetris"
	if "navidad" in low or "christmas" in low or "xmas" in low:
		return "christmas"
	if "halloween" in low or "cripta" in low or "calabaza" in low:
		return "halloween"
	if "doom" in low or "infierno" in low:
		return "doom"
	if "halo" in low or "anillo" in low:
		return "halo"
	if "zombie" in low or "infect" in low or "ciudad" in low:
		return "zombies"
	if "espacio" in low or "space" in low or "orbital" in low:
		return "space"
	if "azotea" in low or "rooftop" in low:
		return "rooftop"
	if "servidor" in low or "server" in low:
		return "servers"
	if "crio" in low or "cryo" in low:
		return "cryo"
	if "muelle" in low or "cargo" in low:
		return "cargo"
	if "ensamblaje" in low or "assembly" in low:
		return "assembly"
	return "foundry"


func _setup_arena_ambient_fx() -> void:
	var th: String = _resolve_arena_theme()
	if DYNAMIC_STAGE_SCRIPT.is_dynamic_theme(th):
		var dyn_node: Node = DYNAMIC_STAGE_SCRIPT.new()
		dyn_node.name = "ArenaDynamicStage"
		dyn_node.process_physics_priority = -10
		add_child(dyn_node)
		dyn_node.call("setup", self, th)
		_dynamic_stage = dyn_node

	var hud := get_node_or_null("HUD") as CanvasLayer
	if not hud:
		return
	var fx_node: Node = AMBIENT_FX_SCRIPT.new()
	fx_node.name = "ArenaAmbientFX"
	add_child(fx_node)
	fx_node.call("setup", self, hud, th)


func _get_arena_music_id() -> String:
	var th: String = _resolve_arena_theme()
	if AudioManager.MUSIC_PATHS.has(th):
		return th
	return "foundry"


func _start_new_round() -> void:
	_round_id += 1
	_overtime_music_started = false
	_last_deploy_sec = -1
	_deploy_intro_guard = 0.0
	_reset_final_alert_state()
	if is_instance_valid(_dynamic_stage) and _dynamic_stage.has_method("reset_round"):
		_dynamic_stage.call("reset_round")
	_hitstop_token += 1
	Engine.time_scale = 1.0
	hitstop_active = false
	if is_instance_valid(_parry_flash_rect):
		_parry_flash_rect.visible = false
	AudioManager.set_pause_ducking(false)
	AudioManager.play_music(_get_arena_music_id(), 0.55)
	phase = MatchPhase.DEPLOY
	deploy_timer = deploy_duration
	round_timer = round_duration
	_round_elapsed_sec = 0.0
	overtime_hold_timer = 0.0
	overtime_holder_team = ""
	victory_overlay.visible = false
	overtime_bar.visible = false
	if is_instance_valid(_victory_backdrop):
		_victory_backdrop.visible = false
	if is_instance_valid(_victory_flash_rect):
		_victory_flash_rect.visible = false
	if is_instance_valid(_controls_overlay):
		_controls_overlay.visible = false
	if is_instance_valid(_help_prompt_panel):
		_help_prompt_panel.visible = true
	if is_instance_valid(EventManager):
		var fmt_str := "3v3" if GameConfig.match_slot_count >= 6 else ("2v2" if GameConfig.match_slot_count >= 4 else "1v1")
		EventManager.emit_round_started(GameConfig.selected_arena_id, fmt_str, round_duration)
	var fo := get_viewport().gui_get_focus_owner()
	if fo:
		fo.release_focus()

	var fug_list: Array[PlayerFighter3D] = []
	var sec_list: Array[PlayerFighter3D] = []
	for f in fighters:
		if f.team == "fugitives":
			fug_list.append(f)
		else:
			sec_list.append(f)

	for i in range(fug_list.size()):
		var f := fug_list[i]
		f.respawn_at(_get_spawn_for_fighter(f, i, fug_list.size()), false)
		f.controls_locked = true
	for i in range(sec_list.size()):
		var f := sec_list[i]
		f.respawn_at(_get_spawn_for_fighter(f, i, sec_list.size()), false)
		f.controls_locked = true

	for slot_idx in fighter_cards.keys():
		var card: SmashFighterCard = fighter_cards[slot_idx]
		card.set_instability(0.0, false)
		card.set_carrier(false)
		card.clear_combat_badges()
	if is_instance_valid(_weapon_spawner):
		_weapon_spawner.clear_all()
		_weapon_spawner.set_spawning_active(false)

	if GameConfig.vs_intro_active:
		_deploy_descent_started = false
		keycard.hold_at_top(keycard_drop_top.global_position)
	else:
		_deploy_descent_started = true
		_begin_keycard_spawn(deploy_duration)
	_update_clock_ui()
	_update_holder_ui(null)


func _begin_keycard_spawn(duration: float) -> void:
	var explicit_body: CollisionObject3D = null
	var explicit_local := Vector3.ZERO
	if is_instance_valid(_dynamic_stage) and _dynamic_stage.has_method("get_preferred_keycard_platform"):
		var pref: Dictionary = _dynamic_stage.call("get_preferred_keycard_platform")
		if pref.has("body") and is_instance_valid(pref["body"]):
			explicit_body = pref["body"] as CollisionObject3D
			explicit_local = pref.get("local_surface", Vector3.ZERO)
	keycard.start_smart_descent(
		keycard_drop_top.global_position,
		keycard_center.global_position,
		duration,
		explicit_body,
		explicit_local,
		ko_min.y + 1.35
	)


func _process(delta: float) -> void:
	if _is_paused:
		return

	if Input.is_action_just_pressed("reset_demo"):
		_start_new_round()
		return

	if Input.is_action_just_pressed("toggle_bot"):
		_ai_bots_active = not _ai_bots_active
		for f in fighters:
			f.ai_passive_dummy = not _ai_bots_active
			if f.device_type == "ai" and fighter_cards.has(f.slot_index):
				var card: SmashFighterCard = fighter_cards[f.slot_index]
				card.set_meta_text("IA ACTIVA" if _ai_bots_active else "MODO DUMMY", Color(0.85, 0.9, 0.96))
		_show_event_banner("BOTS CPU: %s" % ("ACTIVOS" if _ai_bots_active else "MODO DUMMY"), Color(1.0, 0.75, 0.3), 1.0)

	if Input.is_action_just_pressed("debug_fast_clock") and phase == MatchPhase.PLAYING:
		round_timer = minf(round_timer, 10.0)
		if not _final_alert_active:
			_trigger_final_10s_alert()

	_update_match_flow(delta)
	_update_final_alert_fx(delta)
	_update_dynamic_camera_3d(delta)
	_update_player_trackers(delta)
	if phase == MatchPhase.PLAYING or phase == MatchPhase.OVERTIME:
		_check_ko_bounds()


func _handle_always_input(event: InputEvent) -> void:
	if is_instance_valid(_onboarding) and _onboarding.is_blocking():
		_onboarding.handle_always_input(event)
		return
	if is_instance_valid(_controls_overlay) and _controls_overlay.visible:
		GameConfig.ensure_focus_on_joypad(get_viewport(), event, _controls_close_btn)
		if event is InputEventJoypadButton and event.pressed and not event.is_echo():
			if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
				_controls_diagram.cycle_mode(-1)
				get_viewport().set_input_as_handled()
			elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				_controls_diagram.cycle_mode(1)
				get_viewport().set_input_as_handled()
		return
	if _is_paused:
		GameConfig.ensure_focus_on_joypad(get_viewport(), event, _pause_resume_btn)
		if event is InputEventJoypadButton and event.pressed and not event.is_echo():
			if event.button_index == JOY_BUTTON_START:
				_set_paused(false)
				get_viewport().set_input_as_handled()
	elif phase == MatchPhase.FINISHED:
		GameConfig.ensure_focus_on_joypad(get_viewport(), event, _victory_rematch_btn)


func _handle_always_unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_onboarding) and _onboarding.is_blocking():
		return
	if is_instance_valid(_controls_overlay) and _controls_overlay.visible:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.is_echo() and event.physical_keycode == KEY_H):
			_toggle_controls_overlay(false)
			get_viewport().set_input_as_handled()
		return
	if _is_paused:
		if event.is_action_pressed("ui_cancel"):
			_set_paused(false)
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE and phase != MatchPhase.FINISHED:
			_set_paused(true)
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_H:
			_toggle_controls_overlay(true)
			get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed and not event.is_echo():
		if event.button_index == JOY_BUTTON_START and phase != MatchPhase.FINISHED:
			_set_paused(true)
			get_viewport().set_input_as_handled()


func _update_match_flow(delta: float) -> void:
	match phase:
		MatchPhase.DEPLOY:
			if GameConfig.vs_intro_active:
				_deploy_intro_guard += delta
				var overlay_present := get_tree().root.get_node_or_null("VsTransitionOverlay") != null
				if overlay_present and _deploy_intro_guard < 8.0:
					event_banner.visible = false
					return
				GameConfig.vs_intro_active = false
			if not _deploy_descent_started:
				_deploy_descent_started = true
				_begin_keycard_spawn(deploy_duration)
			deploy_timer -= delta
			var sec_left := ceili(maxf(deploy_timer, 0.0))
			if sec_left != _last_deploy_sec and sec_left > 0:
				_last_deploy_sec = sec_left
				AudioManager.play_sfx("countdown_tick", -2.0, 0.0)
			event_banner.text = "DESPLIEGUE INICIAL — %d" % sec_left
			event_banner.modulate = Color(1.0, 0.88, 0.3, 1.0)
			event_banner.visible = true
			if deploy_timer <= 0.0:
				phase = MatchPhase.PLAYING
				for f in fighters:
					f.controls_locked = false
				if is_instance_valid(_weapon_spawner):
					_weapon_spawner.set_spawning_active(true)
				AudioManager.play_sfx("countdown_go", -1.0, 0.0)
				_maybe_start_onboarding()
				_show_event_banner("¡DISPUTA ACTIVA! ¡A POR LA TARJETA!", Color(0.22, 0.95, 1.0), 1.4)

		MatchPhase.PLAYING:
			for f in fighters:
				if is_instance_valid(f) and f.device_type != "ai" and f.controls_locked:
					f.controls_locked = false
			round_timer = maxf(0.0, round_timer - delta)
			_round_elapsed_sec += delta
			_update_clock_ui()
			if round_timer <= FINAL_ALERT_THRESHOLD:
				if not _final_alert_active:
					_trigger_final_10s_alert()
					if is_instance_valid(EventManager):
						EventManager.emit_round_final_alert(round_timer)
				var sec_rem: int = ceili(maxf(round_timer, 0.0))
				if sec_rem != _last_final_countdown_sec and sec_rem > 0 and sec_rem <= 10:
					_last_final_countdown_sec = sec_rem
					if sec_rem < 10:
						AudioManager.play_sfx("countdown_tick", -3.0 if sec_rem > 3 else -0.5, 0.0)
			if round_timer <= 0.0:
				var winner_team := keycard.get_carrier_team()
				if winner_team != "":
					_finish_match(winner_team)
				else:
					phase = MatchPhase.OVERTIME
					overtime_hold_timer = 0.0
					overtime_holder_team = ""
					overtime_bar.visible = true
					overtime_bar.value = 0.0
					if not _overtime_music_started:
						_overtime_music_started = true
						AudioManager.play_music("overtime", 0.30, true, 12.5)
					_update_clock_ui()
					_show_event_banner("¡TIEMPO EXTRA! SOSTÉN LA TARJETA 3.0s", Color(1.0, 0.72, 0.15), 2.2)
					if is_instance_valid(EventManager):
						EventManager.emit_round_overtime()

		MatchPhase.OVERTIME:
			_round_elapsed_sec += delta
			var holder_team := keycard.get_carrier_team()
			if holder_team != "":
				if holder_team != overtime_holder_team:
					overtime_holder_team = holder_team
					overtime_hold_timer = 0.0
				overtime_hold_timer += delta
				overtime_bar.value = clampf((overtime_hold_timer / overtime_hold_goal) * 100.0, 0.0, 100.0)
				timer_label.text = "EXTRA %.1fs" % maxf(0.0, overtime_hold_goal - overtime_hold_timer)
				if overtime_hold_timer >= overtime_hold_goal:
					_finish_match(holder_team)
			else:
				overtime_holder_team = ""
				overtime_hold_timer = 0.0
				overtime_bar.value = 0.0
				timer_label.text = "TIEMPO EXTRA"

		MatchPhase.FINISHED:
			pass


func _finish_match(winner_team: String) -> void:
	if is_instance_valid(_onboarding):
		_onboarding.stop()
	phase = MatchPhase.FINISHED
	if is_instance_valid(_weapon_spawner):
		_weapon_spawner.set_spawning_active(false)
	_last_winner_team = winner_team
	var captured_round := _round_id
	for f in fighters:
		f.controls_locked = true
	overtime_bar.visible = false
	event_banner.visible = false
	controls_panel.visible = false
	if is_instance_valid(_controls_overlay):
		_controls_overlay.visible = false
	if is_instance_valid(_trackers_layer):
		_trackers_layer.visible = false
	if is_instance_valid(_help_prompt_panel):
		_help_prompt_panel.visible = false

	_hide_final_alert_banners()

	var is_fug := (winner_team == "fugitives")
	if is_instance_valid(_victory_logo_tex):
		_victory_logo_tex.texture = TEX_VICTORY_FUGITIVES if is_fug else TEX_VICTORY_GUARDS
	if is_fug:
		victory_lore.text = "Compuerta principal desbloqueada a tiempo. Los Rebeldes toman la libertad."
		victory_lore.modulate = Color(0.75, 0.96, 1.0, 1.0)
	else:
		victory_lore.text = "Tarjeta Maestra asegurada. El sector queda sellado bajo control de Seguridad."
		victory_lore.modulate = Color(1.0, 0.78, 0.86, 1.0)

	if is_instance_valid(EventManager):
		EventManager.emit_round_finished(winner_team, GameConfig.selected_arena_id, _round_elapsed_sec)

	# 1. Ralentización dramática (Slow-Motion) justo al finalizar la partida
	hitstop_active = false
	_hitstop_token += 1
	Engine.time_scale = 0.16
	shake_strength = 0.24
	AudioManager.duck_music_briefly(2.0)
	AudioManager.play_sfx("hit_heavy", 1.0, 0.0)
	GameConfig.vibrate_joypad("any", -1, 0.92, 0.96, 0.30)

	await get_tree().create_timer(0.95, true, false, true).timeout
	if captured_round != _round_id or phase != MatchPhase.FINISHED:
		Engine.time_scale = 1.0
		return

	# 2. Recuperar tiempo normal + entrada brusca e impactante del Logo de Victoria
	Engine.time_scale = 1.0
	shake_strength = 0.36
	AudioManager.play_sfx("victory", 0.6, 0.0)
	_reveal_victory_impact(is_fug)


func _reveal_victory_impact(is_fugitives: bool) -> void:
	if phase != MatchPhase.FINISHED:
		return

	var accent := Color(0.0, 0.95, 1.0, 0.78) if is_fugitives else Color(1.0, 0.16, 0.44, 0.78)
	if is_instance_valid(_victory_backdrop):
		_victory_backdrop.visible = true
		_victory_backdrop.modulate.a = 0.0
		var btw := create_tween()
		btw.tween_property(_victory_backdrop, "modulate:a", 1.0, 0.22)

	if is_instance_valid(_victory_flash_rect):
		_victory_flash_rect.visible = true
		_victory_flash_rect.color = accent
		var ftw := create_tween()
		ftw.tween_property(_victory_flash_rect, "color:a", 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	victory_overlay.visible = true
	victory_overlay.modulate.a = 1.0

	if is_instance_valid(_victory_logo_tex):
		_victory_logo_tex.pivot_offset = _victory_logo_tex.custom_minimum_size * 0.5
		_victory_logo_tex.scale = Vector2(2.75, 2.75)
		_victory_logo_tex.modulate = Color(1.0, 1.0, 1.0, 0.0)
		var ltw := create_tween()
		ltw.set_parallel(true)
		ltw.tween_property(_victory_logo_tex, "modulate:a", 1.0, 0.10)
		ltw.tween_property(_victory_logo_tex, "scale", Vector2(0.94, 0.94), 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		ltw.chain().tween_property(_victory_logo_tex, "scale", Vector2(1.05, 1.05), 0.09).set_trans(Tween.TRANS_SINE)
		ltw.chain().tween_property(_victory_logo_tex, "scale", Vector2(1.0, 1.0), 0.11).set_trans(Tween.TRANS_QUAD)

	victory_lore.modulate.a = 0.0
	if is_instance_valid(_victory_action_row):
		_victory_action_row.modulate.a = 0.0
		_victory_action_row.scale = Vector2(0.86, 0.86)
		_victory_action_row.pivot_offset = _victory_action_row.size * 0.5
	if is_instance_valid(_victory_hint_bar):
		_victory_hint_bar.modulate.a = 0.0

	var ui_tw := create_tween()
	ui_tw.tween_interval(0.20)
	ui_tw.set_parallel(true)
	ui_tw.tween_property(victory_lore, "modulate:a", 1.0, 0.22)
	if is_instance_valid(_victory_action_row):
		ui_tw.tween_property(_victory_action_row, "modulate:a", 1.0, 0.22)
		ui_tw.tween_property(_victory_action_row, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(_victory_hint_bar):
		ui_tw.tween_property(_victory_hint_bar, "modulate:a", 1.0, 0.25)

	if is_instance_valid(_victory_rematch_btn):
		_victory_rematch_btn.grab_focus()


func _setup_dynamic_controls_hud() -> void:
	var hud := get_node_or_null("HUD") as CanvasLayer
	if not hud:
		return

	# Barra compacta superior izquierda con íconos reales (Xbox / PS / Teclado)
	var pill := PanelContainer.new()
	pill.name = "DynamicHelpPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.offset_left = 14.0
	pill.offset_top = 12.0
	var sb_p := StyleBoxFlat.new()
	sb_p.bg_color = Color(0.035, 0.03, 0.09, 0.86)
	sb_p.border_width_left = 3
	sb_p.border_width_right = 2
	sb_p.border_width_top = 1
	sb_p.border_width_bottom = 2
	sb_p.border_color = Color(0.0, 0.90, 1.0, 0.80)
	sb_p.content_margin_left = 8.0
	sb_p.content_margin_right = 8.0
	sb_p.content_margin_top = 4.0
	sb_p.content_margin_bottom = 4.0
	pill.add_theme_stylebox_override("panel", sb_p)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(hbox)
	hud.add_child(pill)
	_help_prompt_panel = pill
	ControllerPrompts.attach_dynamic_prompt_bar(self, hbox, [
		{"action": "pause", "label": "Pausa"},
		{"key": "H", "label": "Controles"},
		{"action": "ping", "label": "Ubicar"},
		{"key": "F3", "label": "FPS"},
	], 18, 10)

	# Overlay completo con diagrama de controles dentro de la arena
	var ov := PanelContainer.new()
	ov.name = "ArenaControlsOverlay"
	ov.visible = false
	ov.z_index = 65
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.offset_left = 44.0
	ov.offset_top = 28.0
	ov.offset_right = -44.0
	ov.offset_bottom = -28.0
	var sb_ov := StyleBoxFlat.new()
	sb_ov.bg_color = Color(0.025, 0.02, 0.065, 0.96)
	sb_ov.border_width_left = 4
	sb_ov.border_width_right = 4
	sb_ov.border_width_top = 4
	sb_ov.border_width_bottom = 4
	sb_ov.border_color = Color(0.0, 0.94, 1.0, 0.95)
	sb_ov.content_margin_left = 18.0
	sb_ov.content_margin_right = 18.0
	sb_ov.content_margin_top = 14.0
	sb_ov.content_margin_bottom = 14.0
	ov.add_theme_stylebox_override("panel", sb_ov)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	ov.add_child(vb)

	var hdr := Label.new()
	hdr.text = "MECHAPUNK INSURRECTION — DIAGRAMA DE CONTROLES"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Color(0.0, 0.94, 1.0, 1.0))
	vb.add_child(hdr)

	var diag := DIAGRAM_SCRIPT.new() as ControlsDiagramPanel
	diag.size_flags_vertical = Control.SIZE_EXPAND_FILL
	diag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(diag)
	_controls_diagram = diag

	var close_btn := Button.new()
	close_btn.text = "CERRAR"
	close_btn.custom_minimum_size = Vector2(200, 38)
	_style_overlay_btn(close_btn, true)
	close_btn.pressed.connect(func() -> void:
		_toggle_controls_overlay(false)
	)
	var ov_footer := HBoxContainer.new()
	ov_footer.alignment = BoxContainer.ALIGNMENT_CENTER
	ov_footer.add_theme_constant_override("separation", 18)
	ov_footer.add_child(close_btn)
	var ov_hint := HBoxContainer.new()
	ov_hint.alignment = BoxContainer.ALIGNMENT_CENTER
	ov_footer.add_child(ov_hint)
	ControllerPrompts.attach_dynamic_prompt_bar(self, ov_hint, [
		{"actions": ["block", "dash"], "joiner": "/", "label": "Cambiar Vista"},
		{"action": "cancel", "label": "Cerrar"},
	], 18, 11)
	vb.add_child(ov_footer)
	_controls_close_btn = close_btn

	hud.add_child(ov)
	AudioManager.attach_ui_sounds(ov, [close_btn])
	_controls_overlay = ov


func _toggle_controls_overlay(show_ov: bool) -> void:
	if not is_instance_valid(_controls_overlay):
		return
	_controls_overlay.visible = show_ov
	if show_ov:
		get_tree().paused = true
		if is_instance_valid(_controls_diagram):
			_controls_diagram.grab_default_focus()
	else:
		get_tree().paused = _is_paused
		if _is_paused and is_instance_valid(_pause_resume_btn):
			_pause_resume_btn.grab_focus()
		else:
			var fo := get_viewport().gui_get_focus_owner()
			if fo:
				fo.release_focus()


func _update_clock_ui() -> void:
	if phase == MatchPhase.OVERTIME:
		timer_label.modulate = Color(1.0, 0.75, 0.2, 1.0)
		return
	var total_sec := ceili(round_timer)
	var mins := total_sec / 60
	var secs := total_sec % 60
	timer_label.text = "%02d:%02d" % [mins, secs]
	timer_label.modulate = Color(1.0, 0.35, 0.3, 1.0) if round_timer <= 15.0 else Color(0.96, 0.98, 1.0, 1.0)


func _update_holder_ui(new_carrier: Node) -> void:
	for f in fighters:
		if fighter_cards.has(f.slot_index):
			var card: SmashFighterCard = fighter_cards[f.slot_index]
			card.set_carrier(new_carrier == f)

	if not is_instance_valid(new_carrier):
		holder_label.text = "TARJETA SUELTA" if phase != MatchPhase.DEPLOY else "DESPLEGANDO TARJETA..."
		holder_label.modulate = Color(1.0, 0.85, 0.3, 1.0)
	elif new_carrier is PlayerFighter3D:
		var cf := new_carrier as PlayerFighter3D
		var team_txt := "REBELDES" if cf.team == "fugitives" else "GUARDIAS"
		holder_label.text = "PORTADOR: %s (%s)" % [cf.player_tag, team_txt]
		holder_label.modulate = cf.team_color


func _update_dynamic_camera_3d(delta: float) -> void:
	var points: Array[Vector2] = []
	for f in fighters:
		if is_instance_valid(f) and f.visible and not f.is_ko_waiting:
			points.append(Vector2(f.global_position.x, f.global_position.y + 0.7))
	if keycard.state != MasterKeycard3D.CardState.CARRIED:
		points.append(Vector2(keycard.global_position.x, keycard.global_position.y))
	if points.is_empty():
		points.append(Vector2(0.0, 1.4))

	var min_pt := points[0]
	var max_pt := points[0]
	for p in points:
		min_pt.x = minf(min_pt.x, p.x)
		min_pt.y = minf(min_pt.y, p.y)
		max_pt.x = maxf(max_pt.x, p.x)
		max_pt.y = maxf(max_pt.y, p.y)

	var mid := (min_pt + max_pt) * 0.5

	# Distancia de cámara unificada y alejada idéntica en los 18 escenarios del juego
	var desired_z: float = UNIFIED_CAMERA_Z
	var target_cam_pos := Vector3(
		clampf(mid.x * 0.30, -3.4, 3.4),
		clampf(mid.y * 0.30 + 2.45, 2.1, 4.3),
		desired_z
	)

	camera.global_position = camera.global_position.lerp(target_cam_pos, clampf(camera_smooth * delta, 0.0, 1.0))

	# Efecto de paralaje 2.5D natural sobre el plano lejano (el horizonte acompaña sutilmente a la cámara)
	if is_instance_valid(_far_backdrop) and _backdrop_has_base_pos:
		var parallax_offset := Vector3(camera.global_position.x * 0.14, (camera.global_position.y - 2.45) * 0.08, 0.0)
		_far_backdrop.position = _backdrop_base_pos + parallax_offset

	if shake_strength > 0.005:
		camera.h_offset = randf_range(-shake_strength, shake_strength)
		camera.v_offset = randf_range(-shake_strength, shake_strength)
		shake_strength = lerpf(shake_strength, 0.0, clampf(14.0 * delta, 0.0, 1.0))
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		shake_strength = 0.0


func _is_outside_ko(pos: Vector3) -> bool:
	return pos.x < ko_min.x or pos.x > ko_max.x or pos.y < ko_min.y or pos.y > ko_max.y


func _check_ko_bounds() -> void:
	for f in fighters:
		if is_instance_valid(f) and not f.is_ko_waiting and _is_outside_ko(f.global_position):
			shake_strength = maxf(shake_strength, 0.28)
			AudioManager.play_sfx("ko_blast", 0.5, 0.06)
			GameConfig.vibrate_joypad(f.device_type, f.joypad_id, 1.0, 1.0, 0.48)
			if keycard.carrier == f:
				_begin_keycard_spawn(1.05)
			_show_event_banner("¡KO! %s FUERA DE RING — 3s" % f.player_tag, f.player_color, 1.6)
			if is_instance_valid(EventManager):
				EventManager.emit_fighter_ko(f, f.global_position)
			f.set_ko_state(true)
			_respawn_fighter_after_delay(f, _round_id)

	if keycard.state == MasterKeycard3D.CardState.LOOSE and _is_outside_ko(keycard.global_position):
		_begin_keycard_spawn(1.15)
		_show_event_banner("TARJETA RECUPERADA EN PLATAFORMA SEGURA", Color(1.0, 0.85, 0.25), 1.3)
		if is_instance_valid(EventManager):
			EventManager.emit_keycard_rescued(keycard.global_position)


func _find_safe_fighter_respawn_pos() -> Vector3:
	var base := capsule_spawn.global_position
	var w3d := get_world_3d()
	if not w3d or not w3d.direct_space_state:
		return base + Vector3(randf_range(-1.2, 1.2), 0.0, 0.0)
	var space := w3d.direct_space_state
	var min_y: float = ko_min.y + 1.35
	var jitter: float = randf_range(-1.1, 1.1)
	var candidates: Array[float] = [jitter, 0.0, -jitter, -2.2, 2.2, -3.8, 3.8, -5.2, 5.2]
	for cx in candidates:
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(base.x + cx, maxf(base.y, 7.2), 0.0),
			Vector3(base.x + cx, min_y, 0.0),
			3
		)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.65:
			return Vector3(base.x + cx, base.y, 0.0)
	return base


func _respawn_fighter_after_delay(f: PlayerFighter3D, captured_round: int) -> void:
	await get_tree().create_timer(ko_respawn_delay).timeout
	if captured_round != _round_id or not is_instance_valid(f):
		return
	f.respawn_at(_find_safe_fighter_respawn_pos(), true)
	f.controls_locked = (phase == MatchPhase.FINISHED)


func _on_keycard_carrier_changed(new_carrier: Node) -> void:
	_update_holder_ui(new_carrier)
	var team_id := ""
	if new_carrier is PlayerFighter3D:
		team_id = (new_carrier as PlayerFighter3D).team
	if is_instance_valid(EventManager):
		EventManager.emit_keycard_carrier_changed(new_carrier, team_id)
	if (phase == MatchPhase.PLAYING or phase == MatchPhase.OVERTIME) and new_carrier is PlayerFighter3D:
		var cf := new_carrier as PlayerFighter3D
		AudioManager.play_sfx("keycard_pickup", -1.5, 0.03)
		_show_event_banner("¡%s TOMÓ LA TARJETA MAESTRA!" % cf.player_tag, cf.team_color, 1.1)


func _on_keycard_drop_requested(fighter: Node, launch_velocity: Vector3) -> void:
	if keycard.carrier == fighter:
		AudioManager.play_sfx("keycard_drop", -1.5, 0.05)
		var drop_pos: Vector3 = fighter.global_position + Vector3(0.0, 1.2, 0.0)
		keycard.drop_at(drop_pos, launch_velocity, fighter)
		_show_event_banner("¡TARJETA SUELTA! ¡INTERCÉPTALA!", Color(1.0, 0.88, 0.25), 1.1)
		if is_instance_valid(EventManager):
			EventManager.emit_keycard_dropped(fighter, drop_pos)


func _on_shield_broken(fighter: Node) -> void:
	shake_strength = maxf(shake_strength, 0.22)
	AudioManager.play_sfx("shield_break", 0.0, 0.04)
	var tag := (fighter as PlayerFighter3D).player_tag if fighter is PlayerFighter3D else "ROBOT"
	_show_event_banner("¡ESCUDO ROTO! %s ATURDIDO (1.2s)" % tag, Color(1.0, 0.72, 0.15), 1.3)


func _on_fighter_parried(defender: PlayerFighter3D, _attacker: Node) -> void:
	shake_strength = maxf(shake_strength, 0.30)
	_flash_parry_screen()
	_trigger_parry_freeze(float(CombatTuning.DEFENSE.get("parry_freeze_duration", 1.0)))
	if is_instance_valid(defender):
		if fighter_cards.has(defender.slot_index):
			var card: SmashFighterCard = fighter_cards[defender.slot_index]
			card.flash_parry_badge()
		_show_event_banner("★ ¡PARRY PERFECTO! %s CONTRAATACA" % defender.player_tag, Color(0.32, 0.98, 1.0, 1.0), 1.15)


func _on_fighter_landed_hit(_target: Node, is_heavy: bool, charge_ratio: float) -> void:
	shake_strength = maxf(shake_strength, (0.16 + 0.16 * charge_ratio) if is_heavy else 0.08)
	AudioManager.play_sfx("hit_heavy" if is_heavy else "hit_light", 0.5 if is_heavy else -1.5, 0.07)
	var stop_time := (0.055 + 0.045 * charge_ratio) if is_heavy else 0.025
	_trigger_hitstop(stop_time)


func _trigger_hitstop(duration: float) -> void:
	if hitstop_active:
		return
	_run_hitstop(duration, 0.08)


func _trigger_parry_freeze(duration: float) -> void:
	_run_hitstop(duration, 0.0)


func _run_hitstop(duration: float, scale: float) -> void:
	_hitstop_token += 1
	var my_token: int = _hitstop_token
	hitstop_active = true
	Engine.time_scale = scale
	await get_tree().create_timer(duration, true, false, true).timeout
	if my_token != _hitstop_token:
		return
	Engine.time_scale = 1.0
	hitstop_active = false


func _flash_parry_screen() -> void:
	if not is_instance_valid(_parry_flash_rect):
		return
	if _parry_flash_tween and _parry_flash_tween.is_valid():
		_parry_flash_tween.kill()
	_parry_flash_rect.visible = true
	_parry_flash_rect.color = Color(0.45, 0.98, 1.0, 0.60)
	_parry_flash_tween = create_tween()
	_parry_flash_tween.set_ignore_time_scale(true)
	_parry_flash_tween.tween_interval(0.10)
	_parry_flash_tween.tween_property(_parry_flash_rect, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_parry_flash_tween.tween_callback(func() -> void:
		if is_instance_valid(_parry_flash_rect):
			_parry_flash_rect.visible = false
	)


func _show_event_banner(text: String, tint: Color, duration: float = 1.3) -> void:
	if phase == MatchPhase.FINISHED:
		return
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	event_banner.text = text
	event_banner.modulate = tint
	event_banner.visible = true
	_banner_tween = create_tween()
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_callback(func() -> void:
		if phase != MatchPhase.DEPLOY:
			event_banner.visible = false
	)


# =============================================================================
# SISTEMA DE ALERTA ROJA — ÚLTIMOS 10 SEGUNDOS (BANNER PANTALLA COMPLETA + AMBIENTE)
# =============================================================================

func _setup_final_alert_system() -> void:
	_world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if _world_env and _world_env.environment:
		_env_runtime = _world_env.environment.duplicate() as Environment
		_world_env.environment = _env_runtime
		_base_bg_color = _env_runtime.background_color
		_base_ambient_color = _env_runtime.ambient_light_color
		_base_ambient_energy = _env_runtime.ambient_light_energy
		_base_fog_albedo = _env_runtime.volumetric_fog_albedo
		_base_fog_emission = _env_runtime.volumetric_fog_emission
		_base_fog_density = _env_runtime.volumetric_fog_density

	_foundry_lights = get_node_or_null("FoundryLights3D") as FoundryLights3D
	_far_backdrop = get_node_or_null("BackgroundFactory/FarBackdropSprite") as Sprite3D
	if _far_backdrop:
		_base_backdrop_modulate = _far_backdrop.modulate
		_backdrop_base_pos = _far_backdrop.position
		_backdrop_has_base_pos = true

	var top_bar := get_node_or_null("HUD/TopMatchBar") as PanelContainer
	if top_bar:
		_top_bar_base_style = top_bar.get_theme_stylebox("panel")
		_top_bar_alert_style = StyleBoxFlat.new()
		_top_bar_alert_style.bg_color = Color(0.16, 0.02, 0.03, 0.92)
		_top_bar_alert_style.border_width_left = 3
		_top_bar_alert_style.border_width_right = 3
		_top_bar_alert_style.border_width_top = 3
		_top_bar_alert_style.border_width_bottom = 3
		_top_bar_alert_style.border_color = Color(1.0, 0.16, 0.16, 1.0)
		_top_bar_alert_style.content_margin_left = 14.0
		_top_bar_alert_style.content_margin_right = 14.0
		_top_bar_alert_style.content_margin_top = 10.0
		_top_bar_alert_style.content_margin_bottom = 10.0

	var hud := get_node_or_null("HUD") as CanvasLayer
	if not hud:
		return

	# 1. Viñeta roja pulsante a pantalla completa (detrás del HUD para no tapar controles)
	var vignette := ColorRect.new()
	vignette.name = "RedAlertVignette"
	vignette.visible = false
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	vec2 uv = UV;
	vec2 centered = (uv - vec2(0.5)) * vec2(1.0, 1.08);
	float dist = length(centered);
	float edge = smoothstep(0.50, 0.88, dist);
	float top_bot = max(smoothstep(0.09, 0.0, uv.y), smoothstep(0.91, 1.0, uv.y));
	float alpha = (edge * (0.14 + 0.10 * pulse) + top_bot * (0.08 + 0.06 * pulse)) * intensity;
	vec3 col = mix(vec3(0.75, 0.06, 0.08), vec3(1.0, 0.18, 0.14), pulse);
	COLOR = vec4(col, clamp(alpha, 0.0, 0.28));
}
"""
	var smat := ShaderMaterial.new()
	smat.shader = sh
	vignette.material = smat
	hud.add_child(vignette)
	hud.move_child(vignette, 0)
	_alert_vignette = vignette
	_alert_vignette_mat = smat

	# 2. Franjas de alerta persistentes a todo lo ancho (borde superior e inferior + avisos laterales)
	var strip_root := Control.new()
	strip_root.name = "RedAlertStrips"
	strip_root.visible = false
	strip_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(strip_root)
	hud.move_child(strip_root, 1)
	_alert_strip_root = strip_root

	var top_bar_strip := PanelContainer.new()
	top_bar_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar_strip.anchor_left = 0.0
	top_bar_strip.anchor_right = 1.0
	top_bar_strip.anchor_top = 0.0
	top_bar_strip.anchor_bottom = 0.0
	top_bar_strip.offset_top = 0.0
	top_bar_strip.offset_bottom = 44.0
	var sb_strip := StyleBoxTexture.new()
	sb_strip.texture = TEX_BANNER_HAZARD
	sb_strip.texture_margin_left = 18
	sb_strip.texture_margin_right = 18
	sb_strip.texture_margin_top = 12
	sb_strip.texture_margin_bottom = 12
	sb_strip.content_margin_left = 16
	sb_strip.content_margin_right = 16
	sb_strip.content_margin_top = 6
	sb_strip.content_margin_bottom = 6
	sb_strip.modulate_color = Color(1.0, 0.92, 0.92, 0.90)
	top_bar_strip.add_theme_stylebox_override("panel", sb_strip)
	strip_root.add_child(top_bar_strip)

	var strip_hbox := HBoxContainer.new()
	strip_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar_strip.add_child(strip_hbox)

	var l_lbl := Label.new()
	l_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l_lbl.text = "⚠ ALERTA CRÍTICA // EL TIEMPO SE ACABA"
	l_lbl.add_theme_font_size_override("font_size", 13)
	l_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35, 1.0))
	l_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	l_lbl.add_theme_constant_override("outline_size", 4)
	strip_hbox.add_child(l_lbl)
	_alert_left_lbl = l_lbl

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(290, 0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_hbox.add_child(spacer)

	var r_lbl := Label.new()
	r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r_lbl.text = "¡ÚLTIMOS 10s! ¡ASEGURA LA TARJETA! ⚠"
	r_lbl.add_theme_font_size_override("font_size", 13)
	r_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35, 1.0))
	r_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	r_lbl.add_theme_constant_override("outline_size", 4)
	strip_hbox.add_child(r_lbl)
	_alert_right_lbl = r_lbl

	var bot_hazard := ColorRect.new()
	bot_hazard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_hazard.anchor_left = 0.0
	bot_hazard.anchor_right = 1.0
	bot_hazard.anchor_top = 1.0
	bot_hazard.anchor_bottom = 1.0
	bot_hazard.offset_top = -10.0
	bot_hazard.offset_bottom = 0.0
	bot_hazard.color = Color(0.95, 0.10, 0.12, 0.85)
	strip_root.add_child(bot_hazard)

	# 3. Gran banner dramático a TODO LO ANCHO DE LA PANTALLA al entrar a los últimos 10s
	var slam := PanelContainer.new()
	slam.name = "Final10sFullBanner"
	slam.visible = false
	slam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slam.anchor_left = 0.0
	slam.anchor_right = 1.0
	slam.anchor_top = 0.5
	slam.anchor_bottom = 0.5
	slam.offset_left = 0.0
	slam.offset_right = 0.0
	slam.offset_top = -78.0
	slam.offset_bottom = 78.0
	var sb_slam := StyleBoxTexture.new()
	sb_slam.texture = TEX_BANNER_HAZARD
	sb_slam.texture_margin_left = 22
	sb_slam.texture_margin_right = 22
	sb_slam.texture_margin_top = 20
	sb_slam.texture_margin_bottom = 20
	sb_slam.content_margin_left = 24
	sb_slam.content_margin_right = 24
	sb_slam.content_margin_top = 18
	sb_slam.content_margin_bottom = 18
	sb_slam.modulate_color = Color(1.0, 0.96, 0.96, 0.94)
	slam.add_theme_stylebox_override("panel", sb_slam)

	var slam_vb := VBoxContainer.new()
	slam_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slam_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	slam_vb.add_theme_constant_override("separation", 8)
	slam.add_child(slam_vb)

	var st := Label.new()
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.text = "⚠  ¡ALERTA!  ÚLTIMOS 10 SEGUNDOS  ⚠"
	st.add_theme_font_size_override("font_size", 32)
	st.add_theme_color_override("font_color", Color(1.0, 0.94, 0.32, 1.0))
	st.add_theme_color_override("font_outline_color", Color(0.18, 0.0, 0.0, 1.0))
	st.add_theme_constant_override("outline_size", 8)
	slam_vb.add_child(st)
	_alert_slam_title = st

	var sub := Label.new()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.text = "EL TIEMPO SE ACABA — ¡ASEGURA LA TARJETA MAESTRA AHORA!"
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(1.0, 0.84, 0.82, 1.0))
	sub.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	sub.add_theme_constant_override("outline_size", 5)
	slam_vb.add_child(sub)
	_alert_slam_sub = sub

	hud.add_child(slam)
	_alert_slam_panel = slam


func _trigger_final_10s_alert() -> void:
	_final_alert_active = true
	_last_final_countdown_sec = 10
	shake_strength = maxf(shake_strength, 0.24)
	AudioManager.play_sfx("countdown_go", 1.0, 0.0)
	GameConfig.vibrate_all_active_joypads(0.84, 0.80, 0.34)
	if not _overtime_music_started:
		_overtime_music_started = true
		AudioManager.play_music("overtime", 0.30, true, 12.5)

	if is_instance_valid(_alert_vignette):
		_alert_vignette.visible = true
	if is_instance_valid(_alert_strip_root):
		_alert_strip_root.visible = true
	if is_instance_valid(help_pill):
		help_pill.visible = false

	var top_bar := get_node_or_null("HUD/TopMatchBar") as PanelContainer
	if top_bar and _top_bar_alert_style:
		top_bar.add_theme_stylebox_override("panel", _top_bar_alert_style)

	if is_instance_valid(_alert_slam_panel):
		if _alert_slam_tween and _alert_slam_tween.is_valid():
			_alert_slam_tween.kill()
		_alert_slam_panel.visible = true
		_alert_slam_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_alert_slam_panel.pivot_offset = Vector2(get_viewport().get_visible_rect().size.x * 0.5, 78.0)
		_alert_slam_panel.scale = Vector2(1.0, 0.15)
		_alert_slam_tween = create_tween()
		_alert_slam_tween.set_parallel(true)
		_alert_slam_tween.tween_property(_alert_slam_panel, "scale:y", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_alert_slam_tween.tween_property(_alert_slam_panel, "modulate:a", 0.94, 0.18)
		_alert_slam_tween.chain().tween_interval(2.05)
		_alert_slam_tween.chain().set_parallel(true)
		_alert_slam_tween.tween_property(_alert_slam_panel, "scale:y", 0.05, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_alert_slam_tween.tween_property(_alert_slam_panel, "modulate:a", 0.0, 0.24)
		_alert_slam_tween.chain().tween_callback(func() -> void:
			if is_instance_valid(_alert_slam_panel):
				_alert_slam_panel.visible = false
		)


func _hide_final_alert_banners() -> void:
	if _alert_slam_tween and _alert_slam_tween.is_valid():
		_alert_slam_tween.kill()
	if is_instance_valid(_alert_slam_panel):
		_alert_slam_panel.visible = false
	if is_instance_valid(_alert_strip_root):
		_alert_strip_root.visible = false


func _reset_final_alert_state() -> void:
	_final_alert_active = false
	_alert_intensity = 0.0
	_alert_pulse_time = 0.0
	_last_final_countdown_sec = -1
	_hide_final_alert_banners()
	if is_instance_valid(_alert_vignette):
		_alert_vignette.visible = false
	if is_instance_valid(help_pill) and is_instance_valid(controls_panel):
		help_pill.visible = not controls_panel.visible
	var top_bar := get_node_or_null("HUD/TopMatchBar") as PanelContainer
	if top_bar and _top_bar_base_style:
		top_bar.add_theme_stylebox_override("panel", _top_bar_base_style)
	_apply_arena_red_alert_atmosphere(0.0, 0.0)


func _update_final_alert_fx(delta: float) -> void:
	var target: float = 0.0
	if _final_alert_active and (phase == MatchPhase.PLAYING or phase == MatchPhase.OVERTIME):
		target = 1.0
	elif _final_alert_active and phase == MatchPhase.FINISHED:
		target = 0.35

	if _alert_intensity <= 0.001 and target <= 0.001:
		return

	_alert_pulse_time += delta
	_alert_intensity = move_toward(_alert_intensity, target, delta * 1.15)
	var pulse: float = 0.5 + 0.5 * sin(_alert_pulse_time * 7.2)

	_apply_arena_red_alert_atmosphere(_alert_intensity, pulse)

	if is_instance_valid(_alert_vignette_mat):
		_alert_vignette_mat.set_shader_parameter("intensity", _alert_intensity)
		_alert_vignette_mat.set_shader_parameter("pulse", pulse)

	if is_instance_valid(_alert_strip_root) and _alert_strip_root.visible:
		var text_col := Color(1.0, lerpf(0.75, 0.98, pulse), lerpf(0.22, 0.55, pulse), 1.0)
		if is_instance_valid(_alert_left_lbl):
			_alert_left_lbl.add_theme_color_override("font_color", text_col)
			_alert_left_lbl.text = "⚠ ¡TIEMPO EXTRA! ALERTA MÁXIMA" if phase == MatchPhase.OVERTIME else "⚠ ALERTA CRÍTICA // EL TIEMPO SE ACABA"
		if is_instance_valid(_alert_right_lbl):
			_alert_right_lbl.add_theme_color_override("font_color", text_col)
			if phase == MatchPhase.OVERTIME:
				_alert_right_lbl.text = "¡SOSTÉN LA TARJETA 3.0s! ⚠"
			else:
				var sec_rem: int = maxi(0, ceili(round_timer))
				_alert_right_lbl.text = "¡QUEDAN %02d SEGUNDOS! ¡ATACA! ⚠" % sec_rem

	if is_instance_valid(_alert_slam_panel) and _alert_slam_panel.visible and is_instance_valid(_alert_slam_title):
		_alert_slam_title.add_theme_color_override("font_color", Color(1.0, lerpf(0.76, 1.0, pulse), lerpf(0.20, 0.55, pulse), 1.0))

	if _top_bar_alert_style and _final_alert_active and (phase == MatchPhase.PLAYING or phase == MatchPhase.OVERTIME):
		_top_bar_alert_style.border_color = Color(1.0, lerpf(0.12, 0.42, pulse), lerpf(0.12, 0.18, pulse), 1.0)


func _apply_arena_red_alert_atmosphere(amount: float, pulse: float) -> void:
	if _foundry_lights:
		_foundry_lights.set_alert_intensity(amount)

	if _env_runtime:
		var red_bg := Color(0.065 + 0.015 * pulse, 0.014, 0.018, 1.0)
		var red_amb := Color(0.42 + 0.06 * pulse, 0.17, 0.19, 1.0)
		var red_fog_alb := Color(0.56 + 0.06 * pulse, 0.20, 0.22, 1.0)
		var red_fog_emi := Color(0.042 + 0.014 * pulse, 0.010, 0.014, 1.0)

		_env_runtime.background_color = _base_bg_color.lerp(red_bg, amount * 0.78)
		_env_runtime.ambient_light_color = _base_ambient_color.lerp(red_amb, amount * 0.60)
		_env_runtime.ambient_light_energy = _base_ambient_energy
		_env_runtime.volumetric_fog_albedo = _base_fog_albedo.lerp(red_fog_alb, amount * 0.55)
		_env_runtime.volumetric_fog_emission = _base_fog_emission.lerp(red_fog_emi, amount * 0.65)
		_env_runtime.volumetric_fog_density = _base_fog_density

	if _far_backdrop:
		var red_backdrop := Color(0.88 + 0.06 * pulse, 0.44, 0.42, 1.0)
		_far_backdrop.modulate = _base_backdrop_modulate.lerp(red_backdrop, amount * 0.65)


# =============================================================================
# IDENTIFICACIÓN VISUAL DE JUGADORES EN 2v2 / 3v3 (BALIZAS 2D + FLECHA + PING)
# =============================================================================

func _setup_player_trackers() -> void:
	var hud := get_node_or_null("HUD") as CanvasLayer
	if not hud:
		return

	if is_instance_valid(_trackers_layer):
		_trackers_layer.queue_free()
	_fighter_trackers.clear()

	var layer_ctrl := Control.new()
	layer_ctrl.name = "PlayerTrackersLayer"
	layer_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(layer_ctrl)
	layer_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Colocar justo detrás de la barra superior y popups, pero encima de FX ambientales
	var target_idx: int = clampi(2, 0, hud.get_child_count() - 1)
	hud.move_child(layer_ctrl, target_idx)
	_trackers_layer = layer_ctrl

	for f in fighters:
		f.use_2d_hud_tracker = true
		f._update_tag_label()

		var root := Control.new()
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer_ctrl.add_child(root)

		# Haz luminoso vertical para ubicar al instante a cada jugador humano al inicio o con [Tab/L3]
		var beam := ColorRect.new()
		beam.size = Vector2(24.0, 175.0)
		beam.position = Vector2(-12.0, -178.0)
		beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
		beam.visible = false
		root.add_child(beam)

		# Píldora nítida 2D con color Smash único (P1..P6) + franja de bando (Fugitivos/Seguridad)
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(pill)

		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 2)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(row)

		var team_dot := ColorRect.new()
		team_dot.custom_minimum_size = Vector2(3.0, 8.0)
		team_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(team_dot)

		var lbl := Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)

		var arrow := Label.new()
		arrow.text = "▼"
		arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		arrow.add_theme_font_size_override("font_size", 9)
		arrow.add_theme_color_override("font_outline_color", Color.BLACK)
		arrow.add_theme_constant_override("outline_size", 2)
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(arrow)

		# Corona pixel-art dorada (Polygon2D, sin depender de glifos Unicode de la fuente) para el portador
		var crown := Control.new()
		crown.visible = false
		crown.scale = Vector2(0.78, 0.78)
		crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var crown_outline := Polygon2D.new()
		crown_outline.color = Color(0.12, 0.05, 0.0, 1.0)
		crown_outline.polygon = PackedVector2Array([
			Vector2(-11, 2), Vector2(-13, -10), Vector2(-5, -4),
			Vector2(0, -13), Vector2(5, -4), Vector2(13, -10), Vector2(11, 2)
		])
		crown.add_child(crown_outline)
		var crown_fill := Polygon2D.new()
		crown_fill.color = Color(1.0, 0.90, 0.22, 1.0)
		crown_fill.polygon = PackedVector2Array([
			Vector2(-9, 0), Vector2(-10, -8), Vector2(-4, -3),
			Vector2(0, -10), Vector2(4, -3), Vector2(10, -8), Vector2(9, 0)
		])
		crown.add_child(crown_fill)
		root.add_child(crown)

		_fighter_trackers[f.slot_index] = {
			"root": root,
			"beam": beam,
			"pill": pill,
			"team_dot": team_dot,
			"lbl": lbl,
			"arrow": arrow,
			"crown": crown,
		}
		_refresh_single_tracker_style(f)


func _refresh_single_tracker_style(f: PlayerFighter3D) -> void:
	if not _fighter_trackers.has(f.slot_index):
		return
	var tr: Dictionary = _fighter_trackers[f.slot_index]
	var root := tr["root"] as Control
	var pill := tr["pill"] as PanelContainer
	var team_dot := tr["team_dot"] as ColorRect
	var lbl := tr["lbl"] as Label
	var arrow := tr["arrow"] as Label
	var beam := tr["beam"] as ColorRect

	var is_human: bool = (f.device_type != "ai")
	var pcol: Color = f.player_color
	var tcol: Color = f.team_color
	# Los jugadores humanos siempre se dibujan por encima de cualquier etiqueta CPU cercana
	root.z_index = 10 if is_human else 2

	var sb := StyleBoxFlat.new()
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 0
	sb.corner_radius_top_right = 0
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.shadow_color = Color(0.02, 0.015, 0.05, 0.92)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(1, 1)
	if is_human:
		sb.bg_color = Color(pcol.r, pcol.g, pcol.b, 0.94)
		sb.border_color = Color(0.03, 0.03, 0.06, 0.98)
		sb.content_margin_left = 4.0
		sb.content_margin_right = 4.0
		sb.content_margin_top = 1.0
		sb.content_margin_bottom = 1.0
		lbl.add_theme_font_size_override("font_size", 9)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		arrow.add_theme_font_size_override("font_size", 9)
		arrow.add_theme_color_override("font_color", pcol)
		beam.color = Color(pcol.r, pcol.g, pcol.b, 0.24)
	else:
		# El recuadro de la IA también toma su color aleatorio asignado en la selección
		sb.bg_color = Color(pcol.r, pcol.g, pcol.b, 0.86)
		sb.border_color = Color(0.03, 0.03, 0.06, 0.96)
		sb.content_margin_left = 3.0
		sb.content_margin_right = 3.0
		sb.content_margin_top = 0.0
		sb.content_margin_bottom = 0.0
		lbl.add_theme_font_size_override("font_size", 8)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		arrow.add_theme_font_size_override("font_size", 8)
		arrow.add_theme_color_override("font_color", pcol)
		beam.visible = false

	pill.add_theme_stylebox_override("panel", sb)
	team_dot.color = tcol


func _update_player_trackers(delta: float) -> void:
	if not is_instance_valid(_trackers_layer) or not is_instance_valid(camera):
		return
	if _is_paused or phase == MatchPhase.FINISHED:
		_trackers_layer.visible = false
		return
	_trackers_layer.visible = true
	_tracker_pulse_t += delta
	var vp_size: Vector2 = get_viewport().get_visible_rect().size

	for f in fighters:
		if not is_instance_valid(f) or not _fighter_trackers.has(f.slot_index):
			continue
		var tr: Dictionary = _fighter_trackers[f.slot_index]
		var root := tr["root"] as Control
		var beam := tr["beam"] as ColorRect
		var pill := tr["pill"] as PanelContainer
		var lbl := tr["lbl"] as Label
		var arrow := tr["arrow"] as Label
		var crown := tr["crown"] as Control

		if not f.visible or f.is_ko_waiting or GameConfig.vs_intro_active:
			root.visible = false
			continue

		var head_world: Vector3 = f.global_position + Vector3(0.0, 1.46, 0.0)
		if camera.is_position_behind(head_world):
			root.visible = false
			continue

		root.visible = true
		var is_human: bool = (f.device_type != "ai")
		# Sin animación automática de identificación al inicio: solo ping manual [Tab / L3] si el jugador lo pide
		var is_beacon: bool = is_human and (f.ping_timer > 0.0)
		root.z_index = 16 if f.has_keycard else (10 if is_human else 2)

		var desired_txt: String = f.player_tag if is_human else "CPU"
		if lbl.text != desired_txt:
			lbl.text = desired_txt
			pill.reset_size()

		var screen_pos: Vector2 = camera.unproject_position(head_world)
		var off_l: bool = screen_pos.x < 34.0
		var off_r: bool = screen_pos.x > vp_size.x - 34.0
		var off_t: bool = screen_pos.y < 92.0
		var off_b: bool = screen_pos.y > vp_size.y - 134.0

		var clamped := Vector2(
			clampf(screen_pos.x, 42.0, vp_size.x - 42.0),
			clampf(screen_pos.y, 96.0, vp_size.y - 138.0)
		)
		var bounce_y: float = (sin(_tracker_pulse_t * 10.0 + float(f.slot_index)) * 5.0) if is_beacon else 0.0
		root.position = clamped + Vector2(0.0, bounce_y)

		var sc: float = (1.32 + 0.14 * sin(_tracker_pulse_t * 14.0)) if is_beacon else 1.0
		root.scale = Vector2(sc, sc)

		var pw: float = maxf(pill.size.x, 22.0)
		var ph: float = maxf(pill.size.y, 13.0)
		pill.position = Vector2(-pw * 0.5, -ph - 6.0)

		# Corona pixel-art dorada pulsante sobre el recuadro del portador de la Tarjeta Maestra
		crown.visible = f.has_keycard
		if f.has_keycard:
			var cbob: float = sin(_tracker_pulse_t * 7.5) * 2.0
			crown.position = Vector2(0.0, -ph - 11.0 + cbob)
			var gp: float = 0.88 + 0.12 * sin(_tracker_pulse_t * 10.0)
			crown.modulate = Color(1.0, gp, 0.35 + 0.3 * gp, 1.0)

		# Flecha inteligente: apunta hacia abajo normalmente o hacia el borde si salió de pantalla
		if off_t:
			arrow.text = "▲"
			arrow.position = Vector2(-5.0, -ph - 17.0)
		elif off_l:
			arrow.text = "←"
			arrow.position = Vector2(-pw * 0.5 - 11.0, -ph * 0.5 - 10.0)
		elif off_r:
			arrow.text = "→"
			arrow.position = Vector2(pw * 0.5 + 2.0, -ph * 0.5 - 10.0)
		elif off_b:
			arrow.text = "▼"
			arrow.position = Vector2(-5.0, -7.0)
		else:
			arrow.text = "▼"
			arrow.position = Vector2(-5.0, -9.0)

		beam.visible = is_beacon and not (off_l or off_r or off_t or off_b)
		if beam.visible:
			var a_pulse: float = 0.22 + 0.14 * sin(_tracker_pulse_t * 12.0)
			beam.color = Color(f.player_color.r, f.player_color.g, f.player_color.b, a_pulse)

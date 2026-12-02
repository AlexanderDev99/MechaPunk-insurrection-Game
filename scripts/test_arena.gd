extends Node2D

## Arena de Pruebas 2.5D — Bucle Completo de Partida (Protocolo Fuga: Arena 2.5D)
## - Despliegue Inicial (0:00 - 0:03): Tarjeta Maestra desciende al centro.
## - Disputa, Posesión, Robo y Pases aéreos con física propia.
## - Reloj de 3:00 min + Tiempo Extra (3.0s continuos de posesión) + Resolución por equipo.
## - KOs por bordes o pozo de metal fundido con reaparición tras 3.0s desde cápsula superior.

enum MatchPhase { DEPLOY, PLAYING, OVERTIME, FINISHED }

@export var deploy_duration: float = 3.0
@export var round_duration: float = 180.0 # 3 minutos (GDD)
@export var overtime_hold_goal: float = 3.0 # 3 segundos continuos (GDD)
@export var ko_respawn_delay: float = 3.0 # 3 segundos desde cápsula superior (GDD)

@export var ko_bounds: Rect2 = Rect2(-520, -340, 1040, 620)
@export var min_zoom: float = 0.85
@export var max_zoom: float = 1.22
@export var camera_smooth: float = 5.5

@onready var player: PlayerFighter = $Player
@onready var dummy: DummyTarget = $DummyTarget
@onready var keycard: MasterKeycard = $MasterKeycard
@onready var camera: Camera2D = $DynamicCamera

@onready var player_spawn: Marker2D = $Spawns/PlayerSpawn
@onready var dummy_spawn: Marker2D = $Spawns/DummySpawn
@onready var capsule_spawn: Marker2D = $Spawns/CapsuleRespawn
@onready var keycard_drop_top: Marker2D = $Spawns/KeycardDropTop
@onready var keycard_center: Marker2D = $Spawns/KeycardCenter

# HUD Superior (Reloj, Portador y Tiempo Extra)
@onready var timer_label: Label = $HUD/TopMatchBar/VBox/TimerLabel
@onready var holder_label: Label = $HUD/TopMatchBar/VBox/HolderLabel
@onready var overtime_bar: ProgressBar = $HUD/TopMatchBar/VBox/OvertimeBar
@onready var event_banner: Label = $HUD/EventBanner

# HUD Victoria
@onready var victory_overlay: PanelContainer = $HUD/VictoryOverlay
@onready var victory_title: Label = $HUD/VictoryOverlay/VBox/VictoryTitle
@onready var victory_lore: Label = $HUD/VictoryOverlay/VBox/VictoryLore

# HUD Inferior (Jugador y Centinela)
@onready var player_pct_label: Label = $HUD/BottomBar/PlayerCard/VBox/PctValue
@onready var player_shield_bar: ProgressBar = $HUD/BottomBar/PlayerCard/VBox/ShieldBar
@onready var dash_bar: ProgressBar = $HUD/BottomBar/PlayerCard/VBox/DashBar
@onready var dash_status_label: Label = $HUD/BottomBar/PlayerCard/VBox/DashLabel

@onready var dummy_pct_label: Label = $HUD/BottomBar/DummyCard/VBox/PctValue
@onready var dummy_shield_bar: ProgressBar = $HUD/BottomBar/DummyCard/VBox/ShieldBar
@onready var ai_status_label: Label = $HUD/BottomBar/DummyCard/VBox/AiLabel
@onready var ko_counter_label: Label = $HUD/BottomBar/DummyCard/VBox/KoLabel
@onready var controls_panel: PanelContainer = $HUD/ControlsPanel

var phase: MatchPhase = MatchPhase.DEPLOY
var deploy_timer: float = 3.0
var round_timer: float = 180.0
var overtime_hold_timer: float = 0.0
var overtime_holder_team: String = ""

var dummy_kos: int = 0
var player_ko_waiting: bool = false
var shake_strength: float = 0.0
var hitstop_active: bool = false
var _round_id: int = 0
var _banner_tween: Tween = null


func _ready() -> void:
	dummy.set_arena_refs(player, keycard)

	player.instability_changed.connect(_on_player_instability_changed)
	player.shield_changed.connect(_on_player_shield_changed)
	player.dash_cooldown_changed.connect(_on_dash_cooldown_changed)
	player.landed_hit.connect(_on_fighter_landed_hit)
	player.keycard_drop_requested.connect(_on_keycard_drop_requested)
	player.shield_broken.connect(_on_shield_broken)

	dummy.instability_changed.connect(_on_dummy_instability_changed)
	dummy.shield_changed.connect(_on_dummy_shield_changed)
	dummy.landed_hit.connect(_on_fighter_landed_hit)
	dummy.keycard_drop_requested.connect(_on_keycard_drop_requested)
	dummy.shield_broken.connect(_on_shield_broken)

	keycard.carrier_changed.connect(_on_keycard_carrier_changed)

	_update_ai_label()
	_start_new_round()


func _start_new_round() -> void:
	_round_id += 1
	Engine.time_scale = 1.0
	hitstop_active = false
	phase = MatchPhase.DEPLOY
	deploy_timer = deploy_duration
	round_timer = round_duration
	overtime_hold_timer = 0.0
	overtime_holder_team = ""
	dummy_kos = 0
	player_ko_waiting = false
	victory_overlay.visible = false
	overtime_bar.visible = false

	# Reubicar ambos bandos en extremos opuestos bloqueados durante el despliegue (0:00 - 0:03)
	player.visible = true
	player.set_physics_process(true)
	player.get_node("CollisionShape2D").set_deferred("disabled", false)
	player.respawn_at(player_spawn.global_position, false)
	player.controls_locked = true

	dummy.respawn_at(dummy_spawn.global_position)
	dummy.controls_locked = true

	# Tarjeta Maestra desciende al centro durante 3 segundos
	keycard.start_descent(keycard_drop_top.global_position, keycard_center.global_position, deploy_duration)

	_update_ko_label()
	_update_clock_ui()
	_update_holder_ui(null)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("reset_demo"):
		_start_new_round()
		return

	if Input.is_action_just_pressed("toggle_bot"):
		dummy.ai_enabled = not dummy.ai_enabled
		_update_ai_label()
		_show_event_banner("CENTINELA IA: %s" % ("ACTIVA" if dummy.ai_enabled else "MODO DUMMY"), Color(1.0, 0.75, 0.3), 1.0)

	if Input.is_action_just_pressed("debug_fast_clock") and phase == MatchPhase.PLAYING:
		round_timer = minf(round_timer, 10.0)
		_show_event_banner("RELOJ AJUSTADO A 00:10", Color(1.0, 0.85, 0.35), 1.0)

	_update_match_flow(delta)
	_update_dynamic_camera(delta)
	if phase == MatchPhase.PLAYING or phase == MatchPhase.OVERTIME:
		_check_ko_bounds()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_H:
			controls_panel.visible = not controls_panel.visible


func _update_match_flow(delta: float) -> void:
	match phase:
		MatchPhase.DEPLOY:
			deploy_timer -= delta
			var sec_left := ceili(maxf(deploy_timer, 0.0))
			event_banner.text = "DESPLIEGUE INICIAL — %d" % sec_left
			event_banner.modulate = Color(1.0, 0.88, 0.3, 1.0)
			event_banner.visible = true
			if deploy_timer <= 0.0:
				phase = MatchPhase.PLAYING
				player.controls_locked = false
				dummy.controls_locked = false
				_show_event_banner("¡DISPUTA ACTIVA! ¡A POR LA TARJETA!", Color(0.22, 0.95, 1.0), 1.4)

		MatchPhase.PLAYING:
			round_timer = maxf(0.0, round_timer - delta)
			_update_clock_ui()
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
					_update_clock_ui()
					_show_event_banner("¡TIEMPO EXTRA! SOSTÉN LA TARJETA 3.0s", Color(1.0, 0.72, 0.15), 2.2)

		MatchPhase.OVERTIME:
			var holder_team := keycard.get_carrier_team()
			if holder_team != "":
				if holder_team != overtime_holder_team:
					overtime_holder_team = holder_team
					overtime_hold_timer = 0.0
				overtime_hold_timer += delta
				overtime_bar.value = clampf((overtime_hold_timer / overtime_hold_goal) * 100.0, 0.0, 100.0)
				timer_label.text = "TIEMPO EXTRA — %.1fs" % maxf(0.0, overtime_hold_goal - overtime_hold_timer)
				if overtime_hold_timer >= overtime_hold_goal:
					_finish_match(holder_team)
			else:
				overtime_holder_team = ""
				overtime_hold_timer = 0.0
				overtime_bar.value = 0.0
				timer_label.text = "TIEMPO EXTRA — TARJETA SUELTA"

		MatchPhase.FINISHED:
			pass


func _finish_match(winner_team: String) -> void:
	phase = MatchPhase.FINISHED
	player.controls_locked = true
	dummy.controls_locked = true
	overtime_bar.visible = false
	event_banner.visible = false

	if winner_team == "fugitives":
		victory_title.text = "¡FUGA EXITOSA! GANAN LOS FUGITIVOS"
		victory_title.modulate = Color(0.22, 0.95, 1.0, 1.0)
		victory_lore.text = "Compuerta principal desbloqueada a tiempo.\nLos fugitivos escapan de la megafábrica y los centinelas son desmantelados por negligencia."
	else:
		victory_title.text = "¡SECTOR BLOQUEADO! GANA SEGURIDAD"
		victory_title.modulate = Color(1.0, 0.28, 0.55, 1.0)
		victory_lore.text = "Los Centinelas de Planta aseguraron la Tarjeta Maestra.\nLas unidades defectuosas son enviadas directamente al horno de reciclaje."

	victory_overlay.visible = true


func _update_clock_ui() -> void:
	if phase == MatchPhase.OVERTIME:
		timer_label.modulate = Color(1.0, 0.75, 0.2, 1.0)
		return
	var total_sec := ceili(round_timer)
	var mins := total_sec / 60
	var secs := total_sec % 60
	timer_label.text = "%02d:%02d" % [mins, secs]
	if round_timer <= 15.0:
		timer_label.modulate = Color(1.0, 0.35, 0.3, 1.0)
	else:
		timer_label.modulate = Color(0.95, 0.98, 1.0, 1.0)


func _update_holder_ui(new_carrier: Node) -> void:
	if not is_instance_valid(new_carrier):
		holder_label.text = "TARJETA MAESTRA: SUELTA" if phase != MatchPhase.DEPLOY else "TARJETA MAESTRA: DESPLEGANDO..."
		holder_label.modulate = Color(1.0, 0.85, 0.3, 1.0)
	elif new_carrier == player:
		holder_label.text = "PORTADOR: FUGITIVOS (-10% VEL)"
		holder_label.modulate = Color(0.22, 0.95, 1.0, 1.0)
	else:
		holder_label.text = "PORTADOR: SEGURIDAD (-10% VEL)"
		holder_label.modulate = Color(1.0, 0.32, 0.6, 1.0)


func _update_dynamic_camera(delta: float) -> void:
	var points: Array[Vector2] = []
	var grouped_fighters := get_tree().get_nodes_in_group("fighters")
	if not grouped_fighters.is_empty():
		for f in grouped_fighters:
			if f is Node2D and f.visible:
				points.append(f.global_position + Vector2(0, -28))
	else:
		if player.visible:
			points.append(player.global_position + Vector2(0, -28))
		if dummy.visible:
			points.append(dummy.global_position + Vector2(0, -28))

	if keycard.state != MasterKeycard.CardState.CARRIED:
		points.append(keycard.global_position)
	if points.is_empty():
		points.append(Vector2.ZERO)

	var min_pt := points[0]
	var max_pt := points[0]
	for p in points:
		min_pt.x = minf(min_pt.x, p.x)
		min_pt.y = minf(min_pt.y, p.y)
		max_pt.x = maxf(max_pt.x, p.x)
		max_pt.y = maxf(max_pt.y, p.y)

	var target_pos := (min_pt + max_pt) * 0.5
	target_pos.x = clampf(target_pos.x, -160.0, 160.0)
	target_pos.y = clampf(target_pos.y, -90.0, 35.0)

	var span := max_pt - min_pt
	var viewport_size := get_viewport_rect().size
	# Encuadre amplio pensado para hasta 6 jugadores (3v3) viendo toda la arena y los bordes
	var zoom_x := viewport_size.x / maxf(span.x + 500.0, 920.0)
	var zoom_y := viewport_size.y / maxf(span.y + 340.0, 520.0)
	var target_zoom_val := clampf(minf(zoom_x, zoom_y), min_zoom, max_zoom)

	camera.global_position = camera.global_position.lerp(target_pos, clampf(camera_smooth * delta, 0.0, 1.0))
	var current_z := lerpf(camera.zoom.x, target_zoom_val, clampf(camera_smooth * delta, 0.0, 1.0))
	camera.zoom = Vector2(current_z, current_z)

	if shake_strength > 0.1:
		camera.offset = Vector2(randf_range(-shake_strength, shake_strength), randf_range(-shake_strength, shake_strength))
		shake_strength = lerpf(shake_strength, 0.0, clampf(14.0 * delta, 0.0, 1.0))
	else:
		camera.offset = Vector2.ZERO
		shake_strength = 0.0


func _check_ko_bounds() -> void:
	# KO del jugador
	if not player_ko_waiting and not ko_bounds.has_point(player.global_position):
		player_ko_waiting = true
		shake_strength = 10.0
		if keycard.carrier == player:
			keycard.start_descent(keycard_drop_top.global_position, keycard_center.global_position, 1.0)
		_show_event_banner("¡FUGITIVO FUERA DE RING! Reaparición en 3s...", Color(0.2, 0.95, 1.0), 1.8)
		player.visible = false
		player.set_physics_process(false)
		player.get_node("CollisionShape2D").set_deferred("disabled", true)
		_respawn_player_after_delay(_round_id)

	# KO del Centinela
	if dummy.visible and not ko_bounds.has_point(dummy.global_position):
		dummy_kos += 1
		_update_ko_label()
		shake_strength = 13.0
		if keycard.carrier == dummy:
			keycard.start_descent(keycard_drop_top.global_position, keycard_center.global_position, 1.0)
		_show_event_banner("¡KO! CENTINELA AL HORNO — Reaparición en 3s", Color(1.0, 0.35, 0.65), 1.8)
		dummy.set_ko_state(true)
		_respawn_dummy_after_delay(_round_id)

	# Recuperar Tarjeta Maestra si cayó al pozo de metal fundido estando suelta
	if keycard.state == MasterKeycard.CardState.LOOSE and not ko_bounds.has_point(keycard.global_position):
		keycard.start_descent(keycard_drop_top.global_position, keycard_center.global_position, 1.2)
		_show_event_banner("TARJETA RECUPERADA EN EL CENTRO", Color(1.0, 0.85, 0.25), 1.3)


func _respawn_player_after_delay(captured_round: int) -> void:
	await get_tree().create_timer(ko_respawn_delay).timeout
	if captured_round != _round_id:
		return
	player_ko_waiting = false
	player.visible = true
	player.set_physics_process(true)
	player.get_node("CollisionShape2D").set_deferred("disabled", false)
	player.respawn_at(capsule_spawn.global_position, true)
	player.controls_locked = (phase == MatchPhase.FINISHED)


func _respawn_dummy_after_delay(captured_round: int) -> void:
	await get_tree().create_timer(ko_respawn_delay).timeout
	if captured_round != _round_id:
		return
	dummy.respawn_at(capsule_spawn.global_position + Vector2(45, 0))
	dummy.controls_locked = (phase == MatchPhase.FINISHED)


func _on_keycard_carrier_changed(new_carrier: Node) -> void:
	_update_holder_ui(new_carrier)
	if phase == MatchPhase.PLAYING or phase == MatchPhase.OVERTIME:
		if new_carrier == player:
			_show_event_banner("¡TIENES LA TARJETA MAESTRA!", Color(0.22, 0.95, 1.0), 1.1)
		elif new_carrier == dummy:
			_show_event_banner("¡SEGURIDAD TOMÓ LA TARJETA!", Color(1.0, 0.32, 0.6), 1.1)


func _on_keycard_drop_requested(fighter: Node, launch_velocity: Vector2) -> void:
	if keycard.carrier == fighter:
		keycard.drop_at(fighter.global_position + Vector2(0, -48), launch_velocity, fighter)
		_show_event_banner("¡TARJETA SUELTA! ¡INTERCÉPTALA!", Color(1.0, 0.88, 0.25), 1.1)


func _on_shield_broken(fighter: Node) -> void:
	shake_strength = maxf(shake_strength, 8.5)
	var label_name := "FUGITIVO" if fighter == player else "CENTINELA"
	_show_event_banner("¡ESCUDO ROTO! %s ATURDIDO (1.2s)" % label_name, Color(1.0, 0.72, 0.15), 1.3)


func _on_fighter_landed_hit(_target: Node, is_heavy: bool, charge_ratio: float) -> void:
	shake_strength = maxf(shake_strength, (6.5 + 5.5 * charge_ratio) if is_heavy else 3.0)
	var stop_time := (0.055 + 0.045 * charge_ratio) if is_heavy else 0.025
	_trigger_hitstop(stop_time)


func _trigger_hitstop(duration: float) -> void:
	if hitstop_active:
		return
	hitstop_active = true
	Engine.time_scale = 0.08
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	hitstop_active = false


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


func _on_player_instability_changed(val: float) -> void:
	player_pct_label.text = "%d%%" % int(round(val))
	player_pct_label.modulate = _get_pct_color(val)


func _on_dummy_instability_changed(val: float) -> void:
	dummy_pct_label.text = "%d%%" % int(round(val))
	dummy_pct_label.modulate = _get_pct_color(val)


func _get_pct_color(val: float) -> Color:
	if val < 60.0:
		return Color(0.95, 0.98, 1.0)
	elif val < 130.0:
		return Color(1.0, 0.85, 0.25)
	elif val < 200.0:
		return Color(1.0, 0.45, 0.15)
	return Color(1.0, 0.2, 0.4)


func _on_player_shield_changed(current: float, max_val: float) -> void:
	player_shield_bar.value = (current / maxf(max_val, 1.0)) * 100.0


func _on_dummy_shield_changed(current: float, max_val: float) -> void:
	dummy_shield_bar.value = (current / maxf(max_val, 1.0)) * 100.0


func _on_dash_cooldown_changed(remaining: float, total: float) -> void:
	var ready_ratio := 1.0 - clampf(remaining / maxf(total, 0.01), 0.0, 1.0)
	dash_bar.value = ready_ratio * 100.0
	if remaining <= 0.01:
		dash_status_label.text = "DASH: LISTO"
		dash_status_label.modulate = Color(0.25, 0.95, 1.0)
	else:
		dash_status_label.text = "DASH: %.1fs" % remaining
		dash_status_label.modulate = Color(0.75, 0.8, 0.85)


func _update_ai_label() -> void:
	if dummy.ai_enabled:
		ai_status_label.text = "IA TÁCTICA: ACTIVA [B]"
		ai_status_label.modulate = Color(1.0, 0.45, 0.7)
	else:
		ai_status_label.text = "MODO DUMMY: PASIVO [B]"
		ai_status_label.modulate = Color(0.75, 0.8, 0.85)


func _update_ko_label() -> void:
	ko_counter_label.text = "KOs: %d" % dummy_kos

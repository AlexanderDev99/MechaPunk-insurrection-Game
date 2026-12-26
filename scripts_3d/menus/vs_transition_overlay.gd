extends CanvasLayer
class_name VsTransitionOverlay

## Pantalla VS Frenética Estilo Juegos de Lucha + Apertura Dividida hacia la Arena 3D
## - Vive en get_tree().root (layer = 110) para sobrevivir a change_scene_to_file()
## - Fase 1 (0.00s - 0.22s): Choque violento de bandos (Fugitivos Izq / Seguridad Der) + sacudida + chispas
## - Fase 2 (0.22s - 1.48s): Tensión con líneas de velocidad cinéticas mientras carga la arena 3D detrás
## - Fase 3 (1.48s - 1.98s): Explosión del emblema VS y apertura rápida de ambos paneles hacia los costados revelando la arena viva

const WING_SHADER_CODE: String = """
shader_type canvas_item;
uniform float u_time = 0.0;
uniform float u_side = 0.0; // 0.0 = izquierda (Fugitivos), 1.0 = derecha (Seguridad)
uniform vec3 u_col_dark = vec3(0.03, 0.08, 0.14);
uniform vec3 u_col_mid = vec3(0.06, 0.26, 0.38);
uniform vec3 u_col_edge = vec3(0.18, 0.96, 1.0);

float hash11(float p) {
	return fract(sin(p * 127.1 + 31.7) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float seam_x = mix(0.555, 0.445, uv.y);
	float signed_d = (u_side < 0.5) ? (seam_x - uv.x) : (uv.x - seam_x);
	if (signed_d < 0.0) {
		discard;
	}

	// Líneas de velocidad frenéticas en diagonal apuntando al choque central
	float dir = (u_side < 0.5) ? -1.0 : 1.0;
	float streak_y = floor((uv.y + uv.x * 0.14 * dir) * 44.0);
	float rnd = hash11(streak_y);
	float speed = 2.8 + rnd * 4.5;
	float scroll = fract(uv.x * (1.8 + rnd * 2.2) + u_time * speed * dir + rnd * 10.0);
	float streak = smoothstep(0.55, 0.96, scroll) * step(0.56, rnd) * (0.35 + 0.65 * rnd);

	// Trama metálica sutil + degradado de energía hacia el borde diagonal
	float scan = step(0.5, fract(uv.y * 160.0)) * 0.05;
	float edge_glow = smoothstep(0.16, 0.0, signed_d);
	float core_blade = smoothstep(0.015, 0.002, signed_d);

	vec3 col = mix(u_col_dark, u_col_mid, edge_glow * 0.85 + 0.15);
	col += u_col_edge * streak * 0.42;
	col += u_col_edge * edge_glow * 0.48;
	col = mix(col, vec3(1.0, 0.98, 0.92), core_blade * 0.95);
	col -= vec3(scan);

	COLOR = vec4(col, 0.99);
}
"""

var _root_ctrl: Control = null
var _left_wing: Control = null
var _right_wing: Control = null
var _left_mat: ShaderMaterial = null
var _right_mat: ShaderMaterial = null
var _left_portraits_box: Control = null
var _right_portraits_box: Control = null
var _vs_holder: Control = null
var _vs_label: Label = null
var _top_bar: PanelContainer = null
var _bot_bar: PanelContainer = null
var _flash_rect: ColorRect = null
var _sparks: Array[Dictionary] = []

var _vp_size: Vector2 = Vector2(1280.0, 720.0)
var _time: float = 0.0
var _shake_mag: float = 0.0
var _tension_active: bool = false
var _input_locked: bool = true
var _unlock_watchdog: float = 0.0


static func launch_to_arena(tree: SceneTree, arena_data: Dictionary) -> void:
	if tree == null or tree.root == null:
		return
	# Evitar instancias duplicadas si ya hay una transición corriendo
	if tree.root.has_node("VsTransitionOverlay"):
		return
	var overlay := VsTransitionOverlay.new()
	overlay.name = "VsTransitionOverlay"
	tree.root.add_child(overlay)
	overlay.play_sequence(arena_data)


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp_size = get_viewport().get_visible_rect().size
	if _vp_size.x < 320.0 or _vp_size.y < 200.0:
		_vp_size = Vector2(1280.0, 720.0)


func _input(event: InputEvent) -> void:
	if not _input_locked:
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_time += delta
	if _input_locked:
		_unlock_watchdog += delta
		if _unlock_watchdog > 8.0:
			print("[VsIntro] Watchdog: secuencia no terminó, liberando input.")
			_input_locked = false
			GameConfig.vs_intro_active = false
	if _left_mat:
		_left_mat.set_shader_parameter("u_time", _time)
	if _right_mat:
		_right_mat.set_shader_parameter("u_time", _time)

	# Sacudida brusca de impacto + micro-vibración tensa del emblema VS
	if _root_ctrl:
		if _shake_mag > 0.25:
			_root_ctrl.position = Vector2(randf_range(-_shake_mag, _shake_mag), randf_range(-_shake_mag, _shake_mag))
			_shake_mag = lerpf(_shake_mag, 0.0, clampf(delta * 11.5, 0.0, 1.0))
		else:
			_root_ctrl.position = Vector2.ZERO
			_shake_mag = 0.0

	if _tension_active and is_instance_valid(_vs_holder):
		_vs_holder.position = Vector2(
			_vp_size.x * 0.5 + randf_range(-3.0, 3.0),
			_vp_size.y * 0.49 + randf_range(-2.5, 2.5)
		)

	# Animar chispas balísticas que salen del choque central
	for i in range(_sparks.size() - 1, -1, -1):
		var sp: Dictionary = _sparks[i]
		var node: ColorRect = sp["node"] as ColorRect
		if not is_instance_valid(node):
			_sparks.remove_at(i)
			continue
		sp["life"] = float(sp["life"]) - delta
		var vel: Vector2 = sp["vel"]
		node.position += vel * delta
		vel *= pow(0.18, delta)
		sp["vel"] = vel
		var max_l: float = maxf(float(sp["max_life"]), 0.01)
		node.modulate.a = clampf(float(sp["life"]) / max_l, 0.0, 1.0)
		if float(sp["life"]) <= 0.0:
			node.queue_free()
			_sparks.remove_at(i)


func play_sequence(arena_data: Dictionary) -> void:
	GameConfig.vs_intro_active = true
	_build_visuals(arena_data)

	var w: float = _vp_size.x
	var h: float = _vp_size.y
	var scene_path: String = String(arena_data["scene_path"])

	# Posiciones iniciales fuera de pantalla
	_left_wing.position = Vector2(-w * 0.92, 0.0)
	_right_wing.position = Vector2(w * 0.92, 0.0)
	_top_bar.position = Vector2(0.0, -76.0)
	_bot_bar.position = Vector2(0.0, h + 16.0)
	_vs_holder.scale = Vector2(3.6, 3.6)
	_vs_holder.modulate.a = 0.0

	# FASE 1: SLAM VIOLENTO HACIA EL CENTRO (0.22s)
	AudioManager.play_sfx("dash", 0.5, 0.0)
	var slam_tw := create_tween()
	slam_tw.set_parallel(true)
	slam_tw.tween_property(_left_wing, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	slam_tw.tween_property(_right_wing, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	slam_tw.tween_property(_top_bar, "position:y", 0.0, 0.20).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	slam_tw.tween_property(_bot_bar, "position:y", h - 46.0, 0.20).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await slam_tw.finished

	# IMPACTO CENTRAL!
	_shake_mag = 24.0
	_tension_active = true
	AudioManager.play_sfx("hit_heavy", 1.8, 0.0)
	AudioManager.play_sfx("ko_blast", -2.5, 0.05)
	GameConfig.vibrate_all_active_joypads(0.95, 0.95, 0.26)
	_trigger_flash(Color(1.0, 0.95, 0.80, 0.85), 0.16)
	_spawn_clash_sparks(24)

	var vs_tw := create_tween()
	vs_tw.set_parallel(true)
	vs_tw.tween_property(_vs_holder, "modulate:a", 1.0, 0.07)
	vs_tw.tween_property(_vs_holder, "scale", Vector2(1.0, 1.0), 0.19).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Los retratos se acercan con agresividad durante el careo extendido
	vs_tw.tween_property(_left_portraits_box, "position:x", 16.0, 3.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	vs_tw.tween_property(_right_portraits_box, "position:x", -16.0, 3.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Esperar 0.30s con cortina 100% cerrada y cargar la arena 3D en segundo plano (sin pantallazo negro!)
	await get_tree().create_timer(0.30, true, false, true).timeout
	get_tree().change_scene_to_file(scene_path)

	# Mantener la pantalla VS para que todos los jugadores vean claramente en qué bando les tocó
	await get_tree().create_timer(3.10, true, false, true).timeout
	await get_tree().process_frame
	await get_tree().process_frame

	# FASE 3: APERTURA FRENÉTICA — CADA BANDO SALE DISPARADO HACIA SU LADO REVELANDO LA ARENA!
	_tension_active = false
	_input_locked = false
	GameConfig.vs_intro_active = false
	_shake_mag = 12.0
	AudioManager.play_sfx("countdown_go", 0.5, 0.0)
	AudioManager.play_sfx("dash", 0.8, 0.0)
	GameConfig.vibrate_all_active_joypads(0.80, 0.72, 0.20)
	_trigger_flash(Color(0.85, 0.98, 1.0, 0.62), 0.14)
	_spawn_clash_sparks(18)

	var open_tw := create_tween()
	open_tw.set_parallel(true)
	open_tw.tween_property(_vs_holder, "scale", Vector2(2.7, 2.7), 0.24).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	open_tw.tween_property(_vs_holder, "modulate:a", 0.0, 0.22)
	open_tw.tween_property(_left_wing, "position:x", -w * 1.15, 0.48).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	open_tw.tween_property(_right_wing, "position:x", w * 1.15, 0.48).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	open_tw.tween_property(_top_bar, "position:y", -80.0, 0.36).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	open_tw.tween_property(_bot_bar, "position:y", h + 20.0, 0.36).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	await open_tw.finished

	queue_free()


func _build_visuals(arena_data: Dictionary) -> void:
	var w: float = _vp_size.x
	var h: float = _vp_size.y

	_root_ctrl = Control.new()
	_root_ctrl.size = _vp_size
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	GameConfig.ensure_balanced_match_teams()
	var fug_list: Array[Dictionary] = []
	var sec_list: Array[Dictionary] = []
	for s in GameConfig.get_active_slots():
		var dt: String = String(s["device_type"])
		if dt == "empty":
			continue
		var cfg: Dictionary = GameConfig.get_character(String(s["character_id"]))
		var eff_team: String = GameConfig.get_slot_effective_team(s)
		var entry: Dictionary = {
			"slot": int(s["slot"]),
			"tag": "IA" if dt == "ai" else String(s["tag"]),
			"device_label": GameConfig.get_slot_device_label(s),
			"player_color": GameConfig.get_slot_color(int(s["slot"])),
			"cfg": cfg,
		}
		if eff_team == "fugitives":
			fug_list.append(entry)
		else:
			sec_list.append(entry)

	var sh := Shader.new()
	sh.code = WING_SHADER_CODE

	# ---- PANEL IZQUIERDO: FUGITIVOS (CIAN ELÉCTRICO) ----
	_left_wing = Control.new()
	_left_wing.size = _vp_size
	_left_wing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_left_wing)

	var l_bg := ColorRect.new()
	l_bg.size = _vp_size
	l_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_mat = ShaderMaterial.new()
	_left_mat.shader = sh
	_left_mat.set_shader_parameter("u_side", 0.0)
	_left_mat.set_shader_parameter("u_col_dark", Vector3(0.028, 0.032, 0.12))
	_left_mat.set_shader_parameter("u_col_mid", Vector3(0.02, 0.26, 0.56))
	_left_mat.set_shader_parameter("u_col_edge", Vector3(0.0, 0.94, 1.0))
	l_bg.material = _left_mat
	_left_wing.add_child(l_bg)

	var l_wm := Label.new()
	l_wm.text = "FUGITIVOS"
	l_wm.position = Vector2(22.0, 74.0)
	l_wm.rotation = -0.05
	l_wm.add_theme_font_size_override("font_size", 58)
	l_wm.add_theme_color_override("font_color", Color(0.24, 0.94, 1.0, 0.16))
	l_wm.add_theme_color_override("font_outline_color", Color(0.0, 0.18, 0.28, 0.25))
	l_wm.add_theme_constant_override("outline_size", 6)
	l_wm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_wing.add_child(l_wm)

	_left_portraits_box = Control.new()
	_left_portraits_box.size = _vp_size
	_left_portraits_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_wing.add_child(_left_portraits_box)
	_populate_squad_portraits(_left_portraits_box, fug_list, false)

	# ---- PANEL DERECHO: SEGURIDAD (CARMESÍ / MAGENTA) ----
	_right_wing = Control.new()
	_right_wing.size = _vp_size
	_right_wing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_right_wing)

	var r_bg := ColorRect.new()
	r_bg.size = _vp_size
	r_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_mat = ShaderMaterial.new()
	_right_mat.shader = sh
	_right_mat.set_shader_parameter("u_side", 1.0)
	_right_mat.set_shader_parameter("u_col_dark", Vector3(0.12, 0.018, 0.08))
	_right_mat.set_shader_parameter("u_col_mid", Vector3(0.46, 0.04, 0.24))
	_right_mat.set_shader_parameter("u_col_edge", Vector3(1.0, 0.10, 0.42))
	r_bg.material = _right_mat
	_right_wing.add_child(r_bg)

	var r_wm := Label.new()
	r_wm.text = "SEGURIDAD"
	r_wm.position = Vector2(w * 0.56, 74.0)
	r_wm.rotation = 0.05
	r_wm.add_theme_font_size_override("font_size", 58)
	r_wm.add_theme_color_override("font_color", Color(1.0, 0.28, 0.50, 0.18))
	r_wm.add_theme_color_override("font_outline_color", Color(0.28, 0.0, 0.08, 0.25))
	r_wm.add_theme_constant_override("outline_size", 6)
	r_wm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_wing.add_child(r_wm)

	_right_portraits_box = Control.new()
	_right_portraits_box.size = _vp_size
	_right_portraits_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_wing.add_child(_right_portraits_box)
	_populate_squad_portraits(_right_portraits_box, sec_list, true)

	# ---- BARRAS INDUSTRIALES SUPERIOR E INFERIOR ----
	var fmt_half: int = GameConfig.match_slot_count / 2
	var arena_name: String = String(arena_data.get("name", "ARENA")).to_upper()
	var arena_accent: Color = arena_data.get("accent_color", Color(1.0, 0.82, 0.22, 1.0))

	_top_bar = _make_hazard_bar(w, 54.0, arena_accent, true)
	_root_ctrl.add_child(_top_bar)
	var top_lbl := Label.new()
	top_lbl.text = "⚡  %s   //   COMBATE %dv%d  ⚡" % [arena_name, fmt_half, fmt_half]
	top_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_lbl.add_theme_font_size_override("font_size", 22)
	top_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.42, 1.0))
	top_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	top_lbl.add_theme_constant_override("outline_size", 6)
	_top_bar.add_child(top_lbl)

	_bot_bar = _make_hazard_bar(w, 46.0, Color(1.0, 0.28, 0.24, 1.0), false)
	_root_ctrl.add_child(_bot_bar)
	var bot_lbl := Label.new()
	bot_lbl.text = "BANDOS ASIGNADOS  //  FUGITIVOS (%d)   VS   SEGURIDAD (%d)   //   ¡ASEGURA LA TARJETA!" % [fug_list.size(), sec_list.size()]
	bot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bot_lbl.add_theme_font_size_override("font_size", 15)
	bot_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
	bot_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	bot_lbl.add_theme_constant_override("outline_size", 5)
	_bot_bar.add_child(bot_lbl)

	# ---- EMBLEMA GIGANTE "VS" EN EL CENTRO ----
	_vs_holder = Control.new()
	_vs_holder.position = Vector2(w * 0.5, h * 0.49)
	_vs_holder.rotation = -0.10
	_vs_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_vs_holder)

	var vs_plate := Polygon2D.new()
	vs_plate.color = Color(0.05, 0.04, 0.07, 0.94)
	vs_plate.polygon = PackedVector2Array([
		Vector2(-118, -74), Vector2(126, -86), Vector2(104, 78), Vector2(-130, 88)
	])
	_vs_holder.add_child(vs_plate)

	var vs_border := Polygon2D.new()
	vs_border.color = Color(1.0, 0.78, 0.14, 1.0)
	vs_border.polygon = PackedVector2Array([
		Vector2(-126, -82), Vector2(134, -94), Vector2(130, -82), Vector2(-114, -70)
	])
	_vs_holder.add_child(vs_border)

	var vs_border_b := Polygon2D.new()
	vs_border_b.color = Color(1.0, 0.24, 0.18, 1.0)
	vs_border_b.polygon = PackedVector2Array([
		Vector2(-136, 94), Vector2(110, 84), Vector2(106, 72), Vector2(-124, 82)
	])
	_vs_holder.add_child(vs_border_b)

	_vs_label = Label.new()
	_vs_label.text = "VS"
	_vs_label.position = Vector2(-130.0, -86.0)
	_vs_label.size = Vector2(260.0, 172.0)
	_vs_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vs_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vs_label.add_theme_font_size_override("font_size", 118)
	_vs_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.22, 1.0))
	_vs_label.add_theme_color_override("font_outline_color", Color(0.12, 0.02, 0.02, 1.0))
	_vs_label.add_theme_color_override("font_shadow_color", Color(0.95, 0.16, 0.08, 0.95))
	_vs_label.add_theme_constant_override("outline_size", 16)
	_vs_label.add_theme_constant_override("shadow_offset_x", 7)
	_vs_label.add_theme_constant_override("shadow_offset_y", 7)
	_vs_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vs_holder.add_child(_vs_label)

	# ---- DESTELLO DE IMPACTO ----
	_flash_rect = ColorRect.new()
	_flash_rect.size = _vp_size
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_flash_rect)


func _populate_squad_portraits(parent_box: Control, squad: Array[Dictionary], is_right: bool) -> void:
	var w: float = _vp_size.x
	var h: float = _vp_size.y
	var count: int = squad.size()
	if count == 0:
		return

	# Posiciones dramáticas según tamaño del escuadrón (1, 2 o 3 luchadores por bando)
	var coords: Array[Vector2] = []
	var port_sz: float = 340.0
	if count == 1:
		port_sz = 350.0
		coords = [Vector2(w * (0.76 if is_right else 0.24), h * 0.48)]
	elif count == 2:
		port_sz = 250.0
		if is_right:
			coords = [Vector2(w * 0.83, h * 0.36), Vector2(w * 0.67, h * 0.61)]
		else:
			coords = [Vector2(w * 0.17, h * 0.36), Vector2(w * 0.33, h * 0.61)]
	else:
		port_sz = 205.0
		if is_right:
			coords = [Vector2(w * 0.86, h * 0.28), Vector2(w * 0.68, h * 0.49), Vector2(w * 0.83, h * 0.70)]
		else:
			coords = [Vector2(w * 0.14, h * 0.28), Vector2(w * 0.32, h * 0.49), Vector2(w * 0.17, h * 0.70)]

	for i in range(mini(count, coords.size())):
		var e: Dictionary = squad[i]
		var cfg: Dictionary = e["cfg"]
		var pcol: Color = e["player_color"]
		var cpos: Vector2 = coords[i]
		var tex := load(String(cfg["portrait"])) as Texture2D

		# Sombra ruda desplazada estilo cómic / fighting game
		if tex:
			var shadow := TextureRect.new()
			shadow.texture = tex
			shadow.flip_h = is_right
			shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			shadow.size = Vector2(port_sz, port_sz)
			shadow.position = cpos - Vector2(port_sz * 0.5, port_sz * 0.5) + Vector2(14.0 if is_right else -14.0, 12.0)
			shadow.modulate = Color(0.02, 0.02, 0.04, 0.72)
			shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			parent_box.add_child(shadow)

			var img := TextureRect.new()
			img.texture = tex
			img.flip_h = is_right
			img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			img.size = Vector2(port_sz, port_sz)
			img.position = cpos - Vector2(port_sz * 0.5, port_sz * 0.5)
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			parent_box.add_child(img)

		# Placa ruda con color Smash único del jugador (P1..P6) + nombre del robot
		var plate := PanelContainer.new()
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var plate_w: float = 248.0 if count == 1 else (218.0 if count == 2 else 198.0)
		var plate_h: float = 44.0 if count == 1 else 36.0
		plate.size = Vector2(plate_w, plate_h)
		plate.position = Vector2(
			clampf(cpos.x - plate_w * 0.5, 18.0, w - plate_w - 18.0),
			clampf(cpos.y + port_sz * 0.34, 72.0, h - 98.0)
		)

		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.05, 0.08, 0.92)
		sb.border_width_left = 6 if not is_right else 2
		sb.border_width_right = 6 if is_right else 2
		sb.border_width_top = 2
		sb.border_width_bottom = 2
		sb.border_color = pcol
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		plate.add_theme_stylebox_override("panel", sb)
		parent_box.add_child(plate)

		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(row)

		var tag_pill := Label.new()
		tag_pill.text = "[%s]" % String(e["tag"])
		tag_pill.add_theme_font_size_override("font_size", 16 if count == 1 else 13)
		tag_pill.add_theme_color_override("font_color", pcol)
		tag_pill.add_theme_color_override("font_outline_color", Color.BLACK)
		tag_pill.add_theme_constant_override("outline_size", 4)
		row.add_child(tag_pill)

		var name_lbl := Label.new()
		name_lbl.text = String(cfg["name"])
		name_lbl.clip_text = true
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 16 if count == 1 else 13)
		name_lbl.add_theme_color_override("font_color", Color.WHITE)
		name_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		name_lbl.add_theme_constant_override("outline_size", 4)
		row.add_child(name_lbl)


func _make_hazard_bar(w: float, bar_h: float, accent: Color, is_top: bool) -> PanelContainer:
	var bar := PanelContainer.new()
	bar.size = Vector2(w, bar_h)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.045, 0.07, 0.96)
	sb.border_width_bottom = 4 if is_top else 0
	sb.border_width_top = 0 if is_top else 4
	sb.border_color = accent
	bar.add_theme_stylebox_override("panel", sb)
	return bar


func _trigger_flash(col: Color, duration: float) -> void:
	if not is_instance_valid(_flash_rect):
		return
	_flash_rect.color = col
	var tw := create_tween()
	tw.tween_property(_flash_rect, "color:a", 0.0, duration)


func _spawn_clash_sparks(amount: int) -> void:
	var cx: float = _vp_size.x * 0.5
	var cy: float = _vp_size.y * 0.5
	for i in range(amount):
		var sp := ColorRect.new()
		var is_gold: bool = (i % 3 == 0)
		var is_cyan: bool = (i % 3 == 1)
		sp.color = Color(1.0, 0.92, 0.35, 1.0) if is_gold else (Color(0.28, 0.96, 1.0, 1.0) if is_cyan else Color(1.0, 0.32, 0.44, 1.0))
		var slen: float = randf_range(18.0, 56.0)
		var sthick: float = randf_range(3.0, 6.5)
		sp.size = Vector2(slen, sthick)
		var y_off: float = randf_range(-_vp_size.y * 0.42, _vp_size.y * 0.42)
		sp.position = Vector2(cx - y_off * 0.14, cy + y_off)
		var ang: float = randf_range(-0.65, 0.65) + (0.0 if (i % 2 == 0) else PI)
		sp.rotation = ang
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root_ctrl.add_child(sp)
		var spd: float = randf_range(680.0, 1550.0)
		var life: float = randf_range(0.22, 0.44)
		_sparks.append({
			"node": sp,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": life,
			"max_life": life,
		})

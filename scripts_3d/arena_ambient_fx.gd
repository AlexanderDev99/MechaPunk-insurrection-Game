extends Node
class_name ArenaAmbientFX

## Efectos Ambientales y de Pantalla Sutiles por Escenario — MECHAPUNK INSURRECTION
## Todos los efectos mantienen el centro de la pantalla limpio y nítido (como en el mapa del Tren),
## concentrando la atmósfera únicamente en los bordes exteriores con opacidad muy sutil.

var theme_id: String = "foundry"

var _t: float = 0.0
var _hud: CanvasLayer = null
var _arena_root: Node3D = null
var _overlay: ColorRect = null
var _overlay_mat: ShaderMaterial = null

# Referencias opcionales del escenario para flashes / animaciones 3D
var _key_light: DirectionalLight3D = null
var _base_key_energy: float = 0.6
var _far_backdrop: Sprite3D = null
var _base_backdrop_mod: Color = Color.WHITE
var _searchlight_l: SpotLight3D = null
var _searchlight_r: SpotLight3D = null
var _fan_nodes: Array[Node3D] = []
var _asteroid_nodes: Array[Node3D] = []
var _xmas_bulbs: Array = []
var _xmas_star: Node3D = null

# Temporizadores de eventos aleatorios ambientales
var _event_timer: float = 3.2
var _flash_val: float = 0.0
var _double_flash_pending: bool = false
var _double_flash_delay: float = 0.0


func setup(arena: Node3D, hud_layer: CanvasLayer, map_theme: String) -> void:
	_arena_root = arena
	_hud = hud_layer
	theme_id = map_theme

	if _arena_root:
		_key_light = _arena_root.get_node_or_null("FoundryLights3D/KeyRimLight") as DirectionalLight3D
		if _key_light:
			_base_key_energy = _key_light.light_energy
		_far_backdrop = _arena_root.get_node_or_null("BackgroundFactory/FarBackdropSprite") as Sprite3D
		if _far_backdrop:
			_base_backdrop_mod = _far_backdrop.modulate
		_searchlight_l = _arena_root.get_node_or_null("FoundryLights3D/CyanVolumetricSpot") as SpotLight3D
		_searchlight_r = _arena_root.get_node_or_null("FoundryLights3D/SecurityVolumetricSpot") as SpotLight3D
		_collect_spinning_fans(_arena_root)

	_build_screen_overlay()

	match theme_id:
		"rooftop":
			_event_timer = randf_range(5.0, 8.5)
		"ship":
			_event_timer = randf_range(3.6, 6.2)
		"servers", "quantum":
			_event_timer = randf_range(4.0, 7.0)
		"assembly", "spaceship":
			_event_timer = randf_range(3.5, 6.5)
		"doom", "temple":
			_event_timer = randf_range(4.2, 7.5)
		"halloween":
			_event_timer = randf_range(3.2, 6.0)
		"christmas":
			_build_christmas_lights()
			_event_timer = 4.5
		"zombies":
			_event_timer = randf_range(3.5, 6.8)
		_:
			_event_timer = 4.5


func _collect_spinning_fans(node: Node) -> void:
	if node is Node3D:
		var low: String = node.name.to_lower()
		if "ventilador" in low or "fan" in low:
			_fan_nodes.append(node as Node3D)
		elif "asteroide" in low or "asteroid" in low:
			_asteroid_nodes.append(node as Node3D)
	for child in node.get_children():
		_collect_spinning_fans(child)


func _build_screen_overlay() -> void:
	if not _hud:
		return

	var shader_code: String = _get_shader_for_theme(theme_id)
	if shader_code.is_empty():
		return

	var rect := ColorRect.new()
	rect.name = "ArenaAmbientScreenFX"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sh := Shader.new()
	sh.code = shader_code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat

	_hud.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.move_child(rect, 0)
	_overlay = rect
	_overlay_mat = mat


func _process(delta: float) -> void:
	_t += delta

	for fan in _fan_nodes:
		if is_instance_valid(fan):
			fan.rotate_z(delta * 1.35)

	for idx in range(_asteroid_nodes.size()):
		var ast: Node3D = _asteroid_nodes[idx]
		if is_instance_valid(ast):
			var spd: float = 0.12 + float(idx % 3) * 0.05
			var dir: float = 1.0 if (idx % 2 == 0) else -1.0
			ast.rotate_y(delta * spd * dir)
			ast.rotate_x(delta * spd * 0.42)

	if _overlay_mat:
		_overlay_mat.set_shader_parameter("u_time", _t)

	match theme_id:
		"rooftop", "ship", "halloween":
			_process_rooftop_storm(delta)
		"servers", "quantum":
			_process_servers_glitch(delta)
		"cargo":
			_process_cargo_searchlights(delta)
		"assembly", "spaceship":
			_process_assembly_welding(delta)
		"doom", "temple":
			_process_doom_surge(delta)
		"christmas":
			_tick_christmas_lights(delta)
		"zombies":
			_process_zombies_flicker(delta)


func _process_rooftop_storm(delta: float) -> void:
	_event_timer -= delta
	if _event_timer <= 0.0:
		_event_timer = randf_range(4.2, 7.2) if theme_id == "ship" else randf_range(7.0, 12.5)
		_flash_val = 1.0
		_double_flash_pending = true
		_double_flash_delay = 0.14
		AudioManager.play_sfx("ko_blast", -12.5 if theme_id == "ship" else -16.0, 0.25)

	if _double_flash_pending:
		_double_flash_delay -= delta
		if _double_flash_delay <= 0.0:
			_double_flash_pending = false
			_flash_val = maxf(_flash_val, 0.85)

	_flash_val = maxf(0.0, _flash_val - delta * (2.8 if theme_id == "ship" else 3.8))
	if _overlay_mat:
		_overlay_mat.set_shader_parameter("u_flash", _flash_val)

	var in_red_alert: bool = _arena_root != null and bool(_arena_root.get("_final_alert_active"))
	if not in_red_alert:
		var boost: float = 1.35 if theme_id == "ship" else 0.85
		if is_instance_valid(_key_light) and _flash_val > 0.01:
			_key_light.light_energy = _base_key_energy + _flash_val * boost
		elif is_instance_valid(_key_light) and _flash_val <= 0.01 and absf(_key_light.light_energy - _base_key_energy) > 0.02:
			_key_light.light_energy = lerpf(_key_light.light_energy, _base_key_energy, clampf(delta * 10.0, 0.0, 1.0))

		if is_instance_valid(_far_backdrop) and _flash_val > 0.01:
			_far_backdrop.modulate = _base_backdrop_mod.lerp(Color(1.28, 1.38, 1.58, 1.0), _flash_val * (0.50 if theme_id == "ship" else 0.35))
		elif is_instance_valid(_far_backdrop) and _flash_val <= 0.01:
			_far_backdrop.modulate = _far_backdrop.modulate.lerp(_base_backdrop_mod, clampf(delta * 8.0, 0.0, 1.0))


func _process_servers_glitch(delta: float) -> void:
	_event_timer -= delta
	if _event_timer <= 0.0:
		_event_timer = randf_range(5.0, 8.8)
		_flash_val = 1.0
	_flash_val = maxf(0.0, _flash_val - delta * 4.8)
	if _overlay_mat:
		_overlay_mat.set_shader_parameter("u_glitch", _flash_val)


func _process_cargo_searchlights(_delta: float) -> void:
	if is_instance_valid(_searchlight_l):
		_searchlight_l.rotation_degrees.z = -18.0 + sin(_t * 0.62) * 12.0
	if is_instance_valid(_searchlight_r):
		_searchlight_r.rotation_degrees.z = 18.0 + cos(_t * 0.56) * 12.0


func _process_assembly_welding(delta: float) -> void:
	_event_timer -= delta
	if _event_timer <= 0.0:
		_event_timer = randf_range(4.5, 8.2)
		_flash_val = 1.0
		_double_flash_pending = true
		_double_flash_delay = 0.09
	if _double_flash_pending:
		_double_flash_delay -= delta
		if _double_flash_delay <= 0.0:
			_double_flash_pending = false
			_flash_val = 0.78
	_flash_val = maxf(0.0, _flash_val - delta * 7.5)
	if _overlay_mat:
		_overlay_mat.set_shader_parameter("u_flash", _flash_val)


func _process_doom_surge(delta: float) -> void:
	_event_timer -= delta
	if _event_timer <= 0.0:
		_event_timer = randf_range(5.0, 8.8)
		_flash_val = 1.0
	_flash_val = maxf(0.0, _flash_val - delta * 1.8)
	if _overlay_mat:
		_overlay_mat.set_shader_parameter("u_flash", _flash_val)


func _process_zombies_flicker(delta: float) -> void:
	_event_timer -= delta
	if _event_timer <= 0.0:
		_event_timer = randf_range(4.0, 7.5)
		_flash_val = 1.0
		_double_flash_pending = true
		_double_flash_delay = 0.11
	if _double_flash_pending:
		_double_flash_delay -= delta
		if _double_flash_delay <= 0.0:
			_double_flash_pending = false
			_flash_val = 0.65
	_flash_val = maxf(0.0, _flash_val - delta * 6.0)
	if _overlay_mat:
		_overlay_mat.set_shader_parameter("u_flash", _flash_val)


func _get_shader_for_theme(tid: String) -> String:
	match tid:
		"rooftop":
			# Lluvia sutil en bordes exteriores + leve reflejo superior de relámpago (centro limpio)
			return """
shader_type canvas_item;
uniform float u_time = 0.0;
uniform float u_flash : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float rain_streak_layer(vec2 uv, float cols, float speed, float slant) {
	vec2 p = uv;
	p.x += p.y * slant;
	vec2 grid = vec2(cols, 7.5);
	vec2 id = floor(p * grid);
	float rnd = hash21(id);
	vec2 gv = fract(p * grid);
	float y_scroll = fract(gv.y - u_time * speed - rnd * 6.0);
	float x_center = 0.25 + 0.5 * hash21(id + 17.3);
	float dx = abs(gv.x - x_center);
	float streak = smoothstep(0.045, 0.0, dx) * smoothstep(0.0, 0.22, y_scroll) * smoothstep(0.70, 0.12, y_scroll);
	return streak * step(0.58, rnd);
}

void fragment() {
	vec2 uv = UV;
	float edge_mask = smoothstep(0.36, 0.86, length(uv - vec2(0.5)));
	float r1 = rain_streak_layer(uv, 48.0, 2.2, 0.15);
	float rain_alpha = r1 * edge_mask * 0.065;
	float sky_flash = smoothstep(0.42, 0.0, uv.y) * u_flash * 0.08;
	vec3 col = mix(vec3(0.58, 0.82, 0.98), vec3(0.86, 0.94, 1.0), u_flash * 0.5);
	float out_a = clamp(rain_alpha + sky_flash, 0.0, 0.09);
	COLOR = vec4(col, out_a);
}
"""
		"cryo":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	float dist = length((uv - vec2(0.5)) * vec2(1.0, 1.1));
	float grain = hash21(floor(uv * vec2(160.0, 90.0)));
	float frost_edge = smoothstep(0.60, 0.94, dist) * (0.72 + 0.28 * grain);
	float low_mist = smoothstep(0.88, 1.0, uv.y) * 0.035;
	vec3 col = mix(vec3(0.62, 0.90, 1.0), vec3(0.88, 0.97, 1.0), frost_edge);
	float a = clamp(frost_edge * 0.075 + low_mist, 0.0, 0.08);
	COLOR = vec4(col, a);
}
"""
		"servers":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;
uniform float u_glitch : hint_range(0.0, 1.0) = 0.0;

float hash11(float p) {
	return fract(sin(p * 127.1) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float edge = smoothstep(0.58, 0.94, length(uv - vec2(0.5)));
	float scan = step(0.5, fract(uv.y * 180.0)) * 0.015 * edge;
	float band_id = floor(uv.y * 28.0 + floor(u_time * 18.0));
	float band_rnd = hash11(band_id);
	float glitch_band = step(0.88, band_rnd) * u_glitch * 0.06 * edge;
	vec3 col = mix(vec3(0.14, 0.92, 0.56), vec3(0.24, 0.90, 0.98), step(0.5, band_rnd));
	float a = clamp(scan + glitch_band, 0.0, 0.075);
	COLOR = vec4(col, a);
}
"""
		"cargo":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;

void fragment() {
	vec2 uv = UV;
	float edge = smoothstep(0.38, 0.88, abs(uv.x - 0.5) * 2.0);
	float beam_a_x = 0.14 + sin(u_time * 0.50) * 0.08 + uv.y * 0.18;
	float beam_b_x = 0.86 + cos(u_time * 0.45) * 0.08 - uv.y * 0.18;
	float beam_a = smoothstep(0.09, 0.0, abs(uv.x - beam_a_x)) * smoothstep(0.85, 0.0, uv.y) * 0.032 * edge;
	float beam_b = smoothstep(0.09, 0.0, abs(uv.x - beam_b_x)) * smoothstep(0.85, 0.0, uv.y) * 0.032 * edge;
	float steam = smoothstep(0.88, 1.0, uv.y) * 0.03;
	vec3 col = vec3(0.96, 0.90, 0.74);
	COLOR = vec4(col, clamp(beam_a + beam_b + steam, 0.0, 0.065));
}
"""
		"foundry":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;

void fragment() {
	vec2 uv = UV;
	float wave = 0.5 + 0.5 * sin(uv.x * 20.0 + u_time * 3.2);
	float low_heat = smoothstep(0.85, 1.0, uv.y) * (0.035 + 0.025 * wave);
	vec3 col = mix(vec3(1.0, 0.38, 0.08), vec3(1.0, 0.72, 0.18), wave * 0.5);
	COLOR = vec4(col, clamp(low_heat, 0.0, 0.065));
}
"""
		"assembly":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;
uniform float u_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	float edge = smoothstep(0.55, 0.92, length(uv - vec2(0.5)));
	float arc = edge * u_flash * 0.065;
	COLOR = vec4(vec3(0.42, 0.92, 1.0), clamp(arc, 0.0, 0.065));
}
"""
		"doom":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;
uniform float u_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	float wave = 0.5 + 0.5 * sin(uv.x * 18.0 + u_time * 3.0);
	float low_hell = smoothstep(0.84, 1.0, uv.y) * (0.04 + 0.025 * wave);
	float edge = smoothstep(0.62, 0.95, length(uv - vec2(0.5))) * (0.03 + 0.025 * u_flash);
	vec3 col = mix(vec3(0.95, 0.18, 0.06), vec3(1.0, 0.52, 0.12), wave * 0.5);
	COLOR = vec4(col, clamp(low_hell + edge, 0.0, 0.075));
}
"""
		"halo":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;

void fragment() {
	vec2 uv = UV;
	float pulse_l = 0.75 + 0.25 * sin(u_time * 1.6);
	float pulse_r = 0.75 + 0.25 * cos(u_time * 1.4 + 1.1);
	float beam_l = smoothstep(0.065, 0.0, abs(uv.x - 0.08)) * smoothstep(0.78, 0.0, uv.y) * 0.035 * pulse_l;
	float beam_r = smoothstep(0.065, 0.0, abs(uv.x - 0.92)) * smoothstep(0.78, 0.0, uv.y) * 0.035 * pulse_r;
	float top_glow = smoothstep(0.18, 0.0, uv.y) * 0.025;
	vec3 col = vec3(0.36, 0.90, 1.0);
	COLOR = vec4(col, clamp(beam_l + beam_r + top_glow, 0.0, 0.065));
}
"""
		"zombies":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;
uniform float u_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	float drift = 0.5 + 0.5 * sin(uv.x * 8.0 + u_time * 0.8);
	float toxic_mist = smoothstep(0.84, 1.0, uv.y) * (0.035 + 0.025 * drift);
	float edge = smoothstep(0.62, 0.95, length(uv - vec2(0.5))) * (0.025 + 0.02 * u_flash);
	vec3 col = mix(vec3(0.20, 0.85, 0.36), vec3(0.46, 0.95, 0.32), drift);
	COLOR = vec4(col, clamp(toxic_mist + edge, 0.0, 0.075));
}
"""
		"space":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;

void fragment() {
	vec2 uv = UV;
	float corner = smoothstep(0.64, 0.96, length(uv - vec2(0.5))) * 0.055;
	vec3 col = vec3(0.38, 0.66, 1.0);
	COLOR = vec4(col, clamp(corner, 0.0, 0.065));
}
"""
		"train":
			# Estelas de viento nocturno muy sutiles solo en los bordes laterales (centro 100% limpio)
			return """
shader_type canvas_item;
uniform float u_time = 0.0;

float hash11(float p) {
	return fract(sin(p * 127.1 + 19.3) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float y_scaled = uv.y * 68.0;
	float row = floor(y_scaled);
	float fy = abs(fract(y_scaled) - 0.5);
	float thin_line = smoothstep(0.24, 0.0, fy);
	float r = hash11(row);
	float spd = 2.4 + r * 2.6;
	float scroll = fract(uv.x * (1.1 + r * 1.4) + u_time * spd + r * 11.0);
	float streak = smoothstep(0.76, 0.96, scroll) * smoothstep(1.0, 0.97, scroll) * thin_line * step(0.84, r);
	float edge_only = smoothstep(0.42, 0.94, abs(uv.x - 0.5) * 2.0);
	vec3 col = mix(vec3(0.42, 0.88, 1.0), vec3(0.76, 0.92, 1.0), step(0.92, r));
	float a = clamp(streak * edge_only * 0.07, 0.0, 0.07);
	COLOR = vec4(col, a);
}
"""
		"ship":
			# Tormenta marina limpia: lluvia sutil en márgenes + rayos nítidos en la parte alta del cielo
			return """
shader_type canvas_item;
uniform float u_time = 0.0;
uniform float u_flash : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float storm_rain(vec2 uv, float cols, float speed, float slant) {
	vec2 p = uv;
	p.x += p.y * slant;
	vec2 grid = vec2(cols, 7.0);
	vec2 id = floor(p * grid);
	float rnd = hash21(id);
	vec2 gv = fract(p * grid);
	float y_s = fract(gv.y - u_time * speed - rnd * 6.0);
	float xc = 0.25 + 0.5 * hash21(id + 13.7);
	float st = smoothstep(0.05, 0.0, abs(gv.x - xc)) * smoothstep(0.0, 0.2, y_s) * smoothstep(0.76, 0.12, y_s);
	return st * step(0.52, rnd);
}

float lightning_bolt(vec2 uv, float base_x, float seed) {
	float zigzag = sin(uv.y * 28.0 + seed) * 0.026 + sin(uv.y * 62.0 - seed * 2.1) * 0.012;
	float x_pos = base_x + uv.y * 0.12 + zigzag;
	float dist = abs(uv.x - x_pos);
	float mask_y = smoothstep(0.46, 0.18, uv.y);
	float core = smoothstep(0.006, 0.001, dist) * mask_y;
	float halo = smoothstep(0.038, 0.003, dist) * mask_y * 0.35;
	float bx = x_pos - max(0.0, uv.y - 0.14) * 0.32 + sin(uv.y * 44.0 + seed) * 0.010;
	float branch = smoothstep(0.004, 0.001, abs(uv.x - bx)) * step(0.14, uv.y) * smoothstep(0.40, 0.20, uv.y) * 0.7;
	return core + halo + branch;
}

void fragment() {
	vec2 uv = UV;
	float edge_mask = smoothstep(0.36, 0.88, length(uv - vec2(0.5)));
	float r1 = storm_rain(uv, 52.0, 2.5, 0.22);
	float rain_a = r1 * edge_mask * 0.065;

	float bolt_seed = floor(u_time * 0.5) * 7.3;
	float bolt_x = 0.18 + fract(sin(bolt_seed) * 437.5) * 0.64;
	float bolt1 = lightning_bolt(uv, bolt_x, bolt_seed) * smoothstep(0.22, 0.88, u_flash);
	float bolts = clamp(bolt1, 0.0, 1.0);

	float sky_fl = smoothstep(0.45, 0.0, uv.y) * u_flash * 0.10;
	vec3 rain_col = vec3(0.62, 0.86, 1.0);
	vec3 bolt_col = vec3(0.88, 0.96, 1.0);

	vec3 col = rain_col * rain_a + bolt_col * (bolts * 0.55 + sky_fl);
	float a = clamp(rain_a + sky_fl + bolts * 0.45, 0.0, 0.48);
	COLOR = vec4(col / max(a, 0.001), a);
}
"""
		"castle":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;

void fragment() {
	vec2 uv = UV;
	float frost = smoothstep(0.60, 0.94, length(uv - vec2(0.5))) * 0.065;
	float aurora = smoothstep(0.20, 0.0, uv.y) * (0.025 + 0.018 * sin(uv.x * 8.0 + u_time * 0.9));
	vec3 col = mix(vec3(0.42, 0.95, 0.86), vec3(0.86, 0.96, 1.0), 0.55);
	COLOR = vec4(col, clamp(frost + aurora, 0.0, 0.075));
}
"""
		"jungle":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;

void fragment() {
	vec2 uv = UV;
	float edge = smoothstep(0.58, 0.94, length(uv - vec2(0.5)));
	float mist = smoothstep(0.86, 1.0, uv.y) * (0.035 + 0.02 * sin(uv.x * 10.0 + u_time * 1.0));
	float canopy = smoothstep(0.18, 0.0, uv.y) * edge * 0.04;
	vec3 col = mix(vec3(0.45, 0.92, 0.76), vec3(1.0, 0.90, 0.50), 0.45);
	COLOR = vec4(col, clamp(mist + canopy, 0.0, 0.065));
}
"""
		"quantum":
			# Viñeta oscura sutil en bordes sin anillos brillantes en el centro
			return """
shader_type canvas_item;
uniform float u_time = 0.0;
uniform float u_glitch : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - vec2(0.5);
	float edge = smoothstep(0.62, 0.95, length(c)) * (0.045 + 0.035 * u_glitch);
	float blend = 0.5 + 0.5 * sin(atan(c.y, c.x) * 3.0 + u_time * 1.1);
	vec3 col = mix(vec3(0.16, 0.86, 1.0), vec3(0.82, 0.28, 0.92), blend);
	COLOR = vec4(col, clamp(edge, 0.0, 0.075));
}
"""
		"temple":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;
uniform float u_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	float dust = smoothstep(0.86, 1.0, uv.y) * (0.035 + 0.02 * u_flash);
	float edge = smoothstep(0.62, 0.95, length(uv - vec2(0.5))) * 0.04;
	vec3 col = mix(vec3(0.98, 0.78, 0.34), vec3(0.28, 0.94, 0.76), 0.35);
	COLOR = vec4(col, clamp(dust + edge, 0.0, 0.07));
}
"""
		"spaceship":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;
uniform float u_flash : hint_range(0.0, 1.0) = 0.0;

float hash11(float p) {
	return fract(sin(p * 127.1 + 43.7) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float y_scaled = uv.y * 62.0;
	float row = floor(y_scaled);
	float thin = smoothstep(0.24, 0.0, abs(fract(y_scaled) - 0.5));
	float r = hash11(row);
	float scroll = fract(uv.x * (1.1 + r * 1.5) + u_time * (2.5 + r * 2.8) + r * 14.0);
	float streak = smoothstep(0.76, 0.96, scroll) * smoothstep(1.0, 0.97, scroll) * thin * step(0.84, r);
	float edge_only = smoothstep(0.44, 0.94, abs(uv.x - 0.5) * 2.0);
	vec3 col = mix(vec3(0.26, 0.86, 1.0), vec3(0.72, 0.42, 1.0), step(0.86, r));
	float a = clamp(streak * edge_only * 0.065 + edge_only * u_flash * 0.02, 0.0, 0.075);
	COLOR = vec4(col, a);
}
"""
		"tetris":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;

void fragment() {
	vec2 uv = UV;
	float edge = smoothstep(0.62, 0.95, length(uv - vec2(0.5)));
	float scan = step(0.5, fract(uv.y * 180.0)) * 0.015 * edge;
	float pulse = 0.5 + 0.5 * sin(u_time * 2.2 + uv.x * 4.0);
	vec3 col = mix(vec3(0.98, 0.24, 0.78), vec3(0.16, 0.94, 1.0), pulse);
	COLOR = vec4(col, clamp(scan + edge * 0.05, 0.0, 0.07));
}
"""
		"christmas":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;

void fragment() {
	vec2 uv = UV;
	float frost = smoothstep(0.62, 0.95, length(uv - vec2(0.5))) * 0.06;
	float wave = 0.5 + 0.5 * sin(uv.x * 7.5 + u_time * 0.95);
	float aurora = smoothstep(0.22, 0.0, uv.y) * (0.028 + 0.022 * wave);
	vec3 col = mix(vec3(0.18, 0.96, 0.72), vec3(0.32, 0.88, 1.0), wave);
	col = mix(col, vec3(0.92, 0.98, 1.0), frost * 4.0);
	COLOR = vec4(col, clamp(frost + aurora, 0.0, 0.075));
}
"""
		"halloween":
			return """
shader_type canvas_item;
uniform float u_time = 0.0;
uniform float u_flash : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float rain_streak(vec2 uv, float cols, float speed, float slant) {
	vec2 p = uv;
	p.x += p.y * slant;
	vec2 grid = vec2(cols, 7.5);
	vec2 id = floor(p * grid);
	float rnd = hash21(id);
	vec2 gv = fract(p * grid);
	float y_scroll = fract(gv.y - u_time * speed - rnd * 6.0);
	float x_center = 0.25 + 0.5 * hash21(id + 17.3);
	float dx = abs(gv.x - x_center);
	return smoothstep(0.045, 0.0, dx) * smoothstep(0.0, 0.22, y_scroll) * smoothstep(0.70, 0.12, y_scroll) * step(0.54, rnd);
}

void fragment() {
	vec2 uv = UV;
	float edge_mask = smoothstep(0.34, 0.88, length(uv - vec2(0.5)));
	float r1 = rain_streak(uv, 52.0, 2.5, 0.20);
	float rain_a = r1 * edge_mask * 0.075;
	float sky_flash = smoothstep(0.45, 0.0, uv.y) * u_flash * 0.11;
	vec3 col = mix(vec3(0.66, 0.58, 0.96), vec3(0.95, 0.88, 1.0), u_flash * 0.65);
	float out_a = clamp(rain_a + sky_flash, 0.0, 0.12);
	COLOR = vec4(col, out_a);
}
"""
	return ""


func _build_christmas_lights() -> void:
	if not _arena_root:
		return
	_xmas_star = _arena_root.get_node_or_null("ArenaGeometry/PropsNavidad/ChristmasStarRight") as Node3D
	var container := _arena_root.get_node_or_null("ArenaGeometry/ChristmasLights") as Node3D
	if not container:
		return
	var palette: Array[Color] = [
		Color(1.0, 0.14, 0.22, 1.0),
		Color(0.14, 0.98, 0.42, 1.0),
		Color(0.18, 0.72, 1.0, 1.0),
		Color(1.0, 0.84, 0.16, 1.0),
		Color(0.96, 0.24, 0.88, 1.0),
	]
	var positions: Array[Vector3] = []
	for cx in [-4.2, 1.6]:
		for i in range(5):
			var t: float = float(i) / 4.0
			var bx: float = cx - 1.25 + t * 2.50
			var sag: float = sin(t * PI) * 0.28
			positions.append(Vector3(bx, 2.42 - sag, 1.03))
	for i in range(9):
		var bx2: float = -6.2 + float(i) * 1.25
		positions.append(Vector3(bx2, -0.22, 1.29))
	for i in range(6):
		var ang: float = float(i) * 1.05
		var rad: float = 0.95 - float(i) * 0.12
		positions.append(Vector3(8.75 + cos(ang) * rad, 1.35 + float(i) * 0.52, -0.92 + sin(ang) * rad * 0.45))

	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.085
	bulb_mesh.height = 0.17
	bulb_mesh.radial_segments = 8
	bulb_mesh.rings = 4

	for idx in range(positions.size()):
		var col: Color = palette[idx % palette.size()]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 3.2
		var mi := MeshInstance3D.new()
		mi.mesh = bulb_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = positions[idx]
		container.add_child(mi)
		_xmas_bulbs.append({"mat": mat, "col": col, "phase": float(idx) * 0.75})


func _tick_christmas_lights(delta: float) -> void:
	if is_instance_valid(_xmas_star):
		_xmas_star.rotate_z(delta * 0.75)
	for item in _xmas_bulbs:
		var mat: StandardMaterial3D = item["mat"]
		var col: Color = item["col"]
		var ph: float = float(item["phase"])
		var pulse: float = sin(_t * 3.4 + ph)
		var is_on: bool = pulse > -0.15
		mat.emission_energy_multiplier = 4.0 if is_on else 0.15
		mat.albedo_color = col if is_on else col * 0.25

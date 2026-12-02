shader_type spatial;
render_mode cull_back;

// Pozo de metal fundido 3D con emisión HDR para Glow/Bloom real en Forward+ (estilo REPLACED)

uniform vec3 color_core : source_color = vec3(1.0, 0.92, 0.45);
uniform vec3 color_mid : source_color = vec3(1.0, 0.38, 0.04);
uniform vec3 color_crust : source_color = vec3(0.14, 0.03, 0.015);
uniform float emission_boost : hint_range(0.5, 8.0) = 3.2;
uniform float flow_speed : hint_range(0.05, 1.5) = 0.22;
uniform float pixel_density : hint_range(32.0, 512.0) = 192.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.04;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 px_uv = floor(UV * pixel_density) / pixel_density;
	float t = TIME * flow_speed;

	float n1 = fbm(vec2(px_uv.x * 10.0 + t, px_uv.y * 8.0 - t * 0.45));
	float n2 = fbm(vec2(px_uv.x * 18.0 - t * 0.6, px_uv.y * 14.0 + n1 * 1.5));
	float heat = clamp(n1 * 0.52 + n2 * 0.58, 0.0, 1.0);

	vec3 col = mix(color_crust, color_mid, smoothstep(0.32, 0.66, heat));
	col = mix(col, color_core, smoothstep(0.70, 0.94, heat));

	float pulse = 0.92 + 0.12 * sin(TIME * 2.8 + px_uv.x * 12.0);
	ALBEDO = col * 0.35;
	ROUGHNESS = mix(0.85, 0.18, heat);
	METALLIC = 0.15;
	EMISSION = col * smoothstep(0.28, 0.95, heat) * emission_boost * pulse;
}

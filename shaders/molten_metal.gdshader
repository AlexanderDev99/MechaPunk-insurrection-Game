shader_type canvas_item;
render_mode unshaded;

// Shader de pozo de metal fundido (estilo megafábrica REPLACED)
// Mezcla metal incandescente naranja-dorado con costras oscuras de escoria en movimiento.

uniform vec4 color_core : source_color = vec4(1.0, 0.92, 0.48, 1.0);
uniform vec4 color_mid : source_color = vec4(1.0, 0.42, 0.06, 1.0);
uniform vec4 color_crust : source_color = vec4(0.24, 0.05, 0.02, 1.0);
uniform float flow_speed : hint_range(0.05, 2.0) = 0.28;
uniform float pixel_scale : hint_range(32.0, 512.0) = 180.0;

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
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// Cuantización ligera para encajar con estética pixel art
	vec2 px_uv = floor(UV * vec2(pixel_scale, pixel_scale * 0.28)) / vec2(pixel_scale, pixel_scale * 0.28);

	float t = TIME * flow_speed;
	float n1 = fbm(vec2(px_uv.x * 9.0 + t, px_uv.y * 5.0 - t * 0.4));
	float n2 = fbm(vec2(px_uv.x * 16.0 - t * 0.65, px_uv.y * 8.0 + n1 * 1.4));
	float heat = clamp(n1 * 0.55 + n2 * 0.55, 0.0, 1.0);

	// Superficie superior más brillante (borde incandescente del pozo)
	float surface_glow = smoothstep(0.24, 0.0, px_uv.y);
	heat = clamp(heat + surface_glow * 0.52, 0.0, 1.0);

	vec3 col = mix(color_crust.rgb, color_mid.rgb, smoothstep(0.28, 0.62, heat));
	col = mix(col, color_core.rgb, smoothstep(0.66, 0.92, heat));

	// Pulso térmico sutil
	col *= 0.94 + 0.08 * sin(TIME * 3.2 + px_uv.x * 14.0);

	// Línea superior incandescente ondulante
	float wave = 0.025 + 0.014 * sin(TIME * 2.6 + px_uv.x * 28.0);
	float top_alpha = smoothstep(0.0, wave, UV.y);

	COLOR = vec4(col, top_alpha);
}

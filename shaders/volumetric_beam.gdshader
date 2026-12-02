shader_type canvas_item;
render_mode blend_add, unshaded;

// Haz de luz volumétrico diagonal cortando el humo de la megafábrica (estilo REPLACED)

uniform vec4 beam_color : source_color = vec4(0.22, 0.85, 0.95, 0.24);
uniform float slant : hint_range(-0.6, 0.6) = 0.22;
uniform float softness : hint_range(0.05, 0.5) = 0.28;
uniform float fog_speed : hint_range(0.02, 1.0) = 0.14;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	// Cono diagonal que se ensancha hacia abajo
	float center_x = 0.5 + (UV.y - 0.5) * slant;
	float half_width = mix(0.14, 0.44, UV.y);
	float dist = abs(UV.x - center_x);
	float edge = 1.0 - smoothstep(half_width - softness, half_width, dist);

	// Atenuación suave arriba y abajo
	float vertical = smoothstep(0.0, 0.14, UV.y) * smoothstep(1.0, 0.08, UV.y);

	// Humo/polvo flotando dentro del rayo de luz
	float smoke1 = noise(vec2(UV.x * 5.0 + TIME * fog_speed, UV.y * 4.0 - TIME * fog_speed * 0.6));
	float smoke2 = noise(vec2(UV.x * 11.0 - TIME * fog_speed * 0.7, UV.y * 9.0 - TIME * fog_speed * 0.4));
	float dust = 0.62 + 0.38 * (smoke1 * 0.6 + smoke2 * 0.4);

	float alpha = edge * vertical * dust * beam_color.a;
	COLOR = vec4(beam_color.rgb, alpha);
}

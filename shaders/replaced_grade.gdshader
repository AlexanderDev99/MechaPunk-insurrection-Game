shader_type canvas_item;
render_mode unshaded;

// Postprocesado estilo REPLACED compatible al 100% con GL Compatibility:
// - Bloom selectivo en brillos intensos (visores cian/magenta, metal fundido, tarjeta)
// - Gradación cinematográfica noir (sombras azul petróleo, luces cálidas)
// - Viñeta sutil y grano fílmico ligero

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float bloom_threshold : hint_range(0.4, 1.0) = 0.66;
uniform float bloom_intensity : hint_range(0.0, 1.5) = 0.48;
uniform float bloom_radius : hint_range(1.0, 8.0) = 3.2;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.34;
uniform float grain_amount : hint_range(0.0, 0.08) = 0.018;

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 bright_pass(vec3 c) {
	float b = max(max(c.r, c.g), c.b);
	float factor = smoothstep(bloom_threshold, bloom_threshold + 0.32, b);
	return c * factor;
}

float rand(vec2 co) {
	return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE * bloom_radius;

	vec3 base_col = texture(screen_texture, uv).rgb;

	// Bloom selectivo de 8 muestras en anillo (ligero y compatible con OpenGL 3)
	vec3 bloom = vec3(0.0);
	bloom += bright_pass(texture(screen_texture, uv + vec2(px.x, 0.0)).rgb);
	bloom += bright_pass(texture(screen_texture, uv + vec2(-px.x, 0.0)).rgb);
	bloom += bright_pass(texture(screen_texture, uv + vec2(0.0, px.y)).rgb);
	bloom += bright_pass(texture(screen_texture, uv + vec2(0.0, -px.y)).rgb);
	bloom += bright_pass(texture(screen_texture, uv + vec2(px.x, px.y) * 0.72).rgb);
	bloom += bright_pass(texture(screen_texture, uv + vec2(-px.x, px.y) * 0.72).rgb);
	bloom += bright_pass(texture(screen_texture, uv + vec2(px.x, -px.y) * 0.72).rgb);
	bloom += bright_pass(texture(screen_texture, uv + vec2(-px.x, -px.y) * 0.72).rgb);
	bloom /= 8.0;

	vec3 col = base_col + bloom * bloom_intensity;

	// Gradación estilo REPLACED: sombras frías azul-teal, contraste marcado
	float lum = luma(col);
	vec3 shadow_tint = vec3(0.92, 0.99, 1.06);
	vec3 high_tint = vec3(1.04, 1.00, 0.96);
	col *= mix(shadow_tint, high_tint, smoothstep(0.18, 0.78, lum));
	col = clamp((col - 0.02) * 1.06, 0.0, 1.0);

	// Viñeta cinematográfica suave
	vec2 centered = uv - 0.5;
	float vig = 1.0 - dot(centered, centered) * vignette_strength * 2.2;
	col *= clamp(vig, 0.42, 1.0);

	// Grano fílmico ultra sutil
	float grain = (rand(uv * 512.0 + fract(TIME)) - 0.5) * grain_amount;
	col = clamp(col + grain, 0.0, 1.0);

	COLOR = vec4(col, 1.0);
}

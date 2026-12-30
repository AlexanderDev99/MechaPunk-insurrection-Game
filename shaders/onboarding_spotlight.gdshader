shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 viewport_size = vec2(1280.0, 720.0);
uniform vec2 hole_center_px = vec2(640.0, 360.0);
uniform float hole_radius_px = 130.0;
uniform float ring_width_px = 8.0;
uniform vec4 ring_color : source_color = vec4(0.0, 0.90, 1.0, 1.0);
uniform float blur_radius_px = 5.0;
uniform float dim_strength = 0.62;
uniform float pulse = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = uv * viewport_size;
	vec3 crisp = texture(screen_texture, uv).rgb;
	vec3 acc = crisp;
	float total = 1.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7853982 + 0.3926991;
		vec2 off = vec2(cos(a), sin(a)) * blur_radius_px;
		acc += texture(screen_texture, uv + off / viewport_size).rgb;
		total += 1.0;
		if (i < 4) {
			acc += texture(screen_texture, uv + off * 2.0 / viewport_size).rgb;
			total += 1.0;
		}
	}
	vec3 blurred = acc / total;
	float lum = dot(blurred, vec3(0.299, 0.587, 0.114));
	vec3 gray_bg = mix(blurred, vec3(lum), 0.80) * (1.0 - dim_strength);

	float d = distance(px, hole_center_px);
	float hole_mask = 1.0 - smoothstep(hole_radius_px - 2.0, hole_radius_px, d);
	vec3 col = mix(gray_bg, crisp, hole_mask);

	float ring_in = max(hole_radius_px - ring_width_px, 0.0);
	float ring_mask = smoothstep(ring_in - 1.5, ring_in, d) * (1.0 - smoothstep(hole_radius_px, hole_radius_px + 1.5, d));
	float glow = (1.0 - smoothstep(hole_radius_px, hole_radius_px + 26.0, d)) * (1.0 - hole_mask) * 0.35 * (0.75 + 0.25 * pulse);
	col = mix(col, ring_color.rgb, glow);
	col = mix(col, ring_color.rgb * (0.82 + 0.18 * pulse), ring_mask);

	COLOR = vec4(col, 1.0);
}

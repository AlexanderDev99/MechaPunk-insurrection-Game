shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 outline_color : source_color = vec4(1.0, 0.2, 0.25, 1.0);
uniform vec4 sprite_tint = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 3.0) = 1.5;
uniform float outline_enabled : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a > 0.1) {
		ALBEDO = tex.rgb * sprite_tint.rgb;
		ALPHA = tex.a * sprite_tint.a;
	} else if (outline_enabled > 0.5 && outline_width > 0.05) {
		vec2 texel = 1.0 / vec2(textureSize(albedo_tex, 0));
		float max_a = 0.0;
		for (int x = -1; x <= 1; x++) {
			for (int y = -1; y <= 1; y++) {
				if (x == 0 && y == 0) {
					continue;
				}
				vec2 offset = vec2(float(x), float(y)) * texel;
				max_a = max(max_a, texture(albedo_tex, UV + offset).a);
			}
		}
		if (outline_width >= 1.5) {
			vec2 step2 = texel * 2.0;
			max_a = max(max_a, texture(albedo_tex, UV + vec2(step2.x, 0.0)).a);
			max_a = max(max_a, texture(albedo_tex, UV + vec2(-step2.x, 0.0)).a);
			max_a = max(max_a, texture(albedo_tex, UV + vec2(0.0, step2.y)).a);
			max_a = max(max_a, texture(albedo_tex, UV + vec2(0.0, -step2.y)).a);
		}
		if (max_a > 0.1) {
			ALBEDO = outline_color.rgb * 1.15;
			ALPHA = outline_color.a * sprite_tint.a;
		} else {
			discard;
		}
	} else {
		discard;
	}
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_alpha_prepass, shadows_disabled;

uniform sampler2D source_glass : hint_albedo;
uniform bool textured_glass = false;
varying vec3 glass_pos;
varying vec3 glass_normal;

void vertex() {
	glass_pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
	glass_normal = abs(normalize(mat3(WORLD_MATRIX)*NORMAL));
}

void fragment() {
	// The green panes on the old exit sign share this surface with the glass.
	bool sign = COLOR.r < 0.25 && COLOR.g > 0.3;
	ALBEDO = sign ? vec3(0.013, 0.28, 0.099) : vec3(0.025, 0.046, 0.065);
	ALPHA = sign ? 1.0 : 0.035;
	if (textured_glass && !sign) {
		vec2 uv = glass_normal.z > 0.6 ? glass_pos.xy : glass_pos.zy;
		vec3 stain = texture(source_glass, vec2(0.09,0.12) + fract(uv / 1.2) * vec2(0.16,0.29)).rgb;
		ALBEDO = mix(ALBEDO, stain, 0.42);
		ALPHA = 0.055;
	}
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_alpha_prepass, shadows_disabled;

void fragment() {
	// The green panes on the old exit sign share this surface with the glass.
	bool sign = COLOR.r < 0.25 && COLOR.g > 0.3;
	ALBEDO = sign ? vec3(0.013, 0.28, 0.099) : vec3(0.025, 0.046, 0.065);
	ALPHA = sign ? 1.0 : 0.035;
}

shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform float focus = 0.0;

void fragment() {
	vec3 room = textureLod(SCREEN_TEXTURE, SCREEN_UV, focus * 3.2).rgb;
	float vignette = smoothstep(0.1, 0.72, length(SCREEN_UV - 0.5));
	COLOR = vec4(room * (1.0 - focus * (0.32 + vignette * 0.46)), 1.0);
}

shader_type spatial;
render_mode cull_disabled, depth_draw_alpha_prepass, shadows_disabled;

uniform sampler2D source_bark : hint_albedo;
uniform sampler2D source_leaves : hint_albedo;
uniform float wind_strength = 0.32;
varying float foliage;

void vertex() {
	// The supplied atlas has branch cards on the left and bark on the right.
	foliage = 1.0 - step(0.52, UV.x);
	vec3 origin = WORLD_MATRIX[3].xyz;
	vec2 direction = normalize(vec2(0.83, 0.56));
	vec3 world_wind = vec3(direction.x, 0.0, direction.y);
	vec3 local_wind = vec3(
		dot(normalize(WORLD_MATRIX[0].xyz), world_wind),
		0.0,
		dot(normalize(WORLD_MATRIX[2].xyz), world_wind)
	);
	vec3 cross_wind = vec3(-local_wind.z, 0.0, local_wind.x);
	float height = smoothstep(0.45, 6.0, VERTEX.y);
	float tip = smoothstep(0.12, 2.45, length(VERTEX.xz));
	float flex = foliage * height * tip;
	float phase = TIME * 1.75 + origin.x * 0.10 + origin.z * 0.08;
	float gust = 0.35 + sin(phase) * 0.65 + sin(phase * 0.57 + 1.4) * 0.30;
	float flutter = sin(TIME * 4.1 + VERTEX.y * 1.55 + VERTEX.x * 1.7 + origin.x * 0.21);
	VERTEX += flex * wind_strength * (local_wind * gust + cross_wind * flutter * 0.24);
	VERTEX.y += flex * wind_strength * 0.12 * flutter;
}

void fragment() {
	vec2 bark_uv = vec2((UV.x - 0.535156) / 0.242188, UV.y * 3.0);
	vec3 bark = texture(source_bark, bark_uv).rgb;

	// Each foliage card is a half of the old atlas. Map it to a branch
	// in the HL2 atlas, keeping the base of the branch against the trunk.
	vec2 card_uv = vec2(UV.x * 2.0, UV.y * 2.0);
	float upper = 1.0 - step(0.5, UV.y);
	float card_y = card_uv.y - (1.0 - upper);
	float branch_y = mix(0.505 + card_y * 0.49, 0.495 - card_y * 0.49, upper);
	vec2 branch_uv = vec2(clamp(card_uv.x, 0.0, 1.0) * 0.49, branch_y);
	vec4 branch = texture(source_leaves, branch_uv);

	ALBEDO = mix(bark, branch.rgb, foliage);
	EMISSION = ALBEDO * mix(0.08, 0.10, foliage);
	ROUGHNESS = 0.94;
	SPECULAR = 0.14;
	ALPHA = mix(1.0, branch.a, foliage);
	ALPHA_SCISSOR = 0.4;
}

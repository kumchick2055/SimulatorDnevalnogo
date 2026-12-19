shader_type canvas_item;
render_mode unshaded;

uniform float fade : hint_range(0.0, 1.0) = 0.0;

float noise(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 offset = uv - 0.5;
	vec2 aberration = offset * 0.003;
	vec3 image = vec3(
		textureLod(SCREEN_TEXTURE, uv + aberration, 0.0).r,
		textureLod(SCREEN_TEXTURE, uv, 0.0).g,
		textureLod(SCREEN_TEXTURE, uv - aberration, 0.0).b
	);
	float luma = dot(image, vec3(0.299, 0.587, 0.114));
	image = mix(vec3(luma), image, 0.78);
	image *= vec3(0.94, 0.94, 0.85);
	float vignette = 1.0 - 0.46 * smoothstep(0.24, 0.76, length(offset));
	float left_shade = mix(0.24, 0.94, smoothstep(0.12, 0.65, uv.x));
	float bottom_shade = 1.0 - 0.28 * smoothstep(0.57, 1.0, uv.y);
	image *= vignette * left_shade * bottom_shade;
	float grain = noise(floor(FRAGCOORD.xy) + floor(TIME * 24.0) * 13.0) - 0.5;
	image += grain * (0.036 + luma * 0.024);
	image *= 0.985 + 0.015 * sin(FRAGCOORD.y * 1.57);
	COLOR = vec4(max(image, vec3(0.0)) * (1.0 - fade), 1.0);
}

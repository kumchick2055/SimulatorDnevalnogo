shader_type spatial;

uniform sampler2D wear;
uniform vec4 tint : hint_color = vec4(0.45,0.43,0.39,1.0);
uniform int masonry = 0;
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = abs(normalize((WORLD_MATRIX * vec4(NORMAL, 0.0)).xyz));
}

void fragment() {
	vec2 uv = world_normal.y > 0.6 ? world_pos.xz : (world_normal.z > 0.6 ? world_pos.xy : world_pos.zy);
	vec3 aging = texture(wear, uv / 3.2).rgb;
	float broad = texture(wear, uv / 8.0).r;
	vec3 color = tint.rgb * (0.62 + 0.51 * aging.r + 0.25 * broad);
	if (masonry == 1) {
		vec2 grid = vec2(uv.x / 0.38 + 0.5 * mod(floor(uv.y / 0.16),2.0), uv.y / 0.16);
		vec2 edges = min(fract(grid), 1.0-fract(grid));
		vec2 aa = max(fwidth(grid),vec2(0.001));
		float brick = smoothstep(0.022-aa.x,0.022+aa.x,edges.x) * smoothstep(0.04-aa.y,0.04+aa.y,edges.y);
		color *= mix(0.74,1.0,brick);
	}
	ALBEDO = color;
	EMISSION = color * 0.035;
	ROUGHNESS = 0.88;
}

shader_type spatial;

uniform sampler2D albedo_texture : hint_albedo;
uniform vec4 tint : hint_color = vec4(1.0);
uniform vec2 texture_period = vec2(2.0);
uniform vec4 uv_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float texture_strength : hint_range(0.0, 1.0) = 1.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float emission_strength = 0.06;
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = abs(normalize((WORLD_MATRIX * vec4(NORMAL, 0.0)).xyz));
}

void fragment() {
	vec2 uv = world_normal.y > 0.6 ? world_pos.xz : (world_normal.z > 0.6 ? world_pos.xy : world_pos.zy);
	// Mapping in metres keeps the texture scale consistent across differently sized meshes.
	uv.y = -uv.y;
	uv /= texture_period;
	vec2 sample_uv = uv;
	if (uv_region.z < 1.0 || uv_region.w < 1.0) {
		sample_uv = uv_region.xy + fract(uv) * uv_region.zw;
	}
	vec3 detail = textureGrad(albedo_texture, sample_uv, dFdx(uv) * uv_region.zw, dFdy(uv) * uv_region.zw).rgb;
	vec3 color = tint.rgb * mix(vec3(1.0), detail, texture_strength);
	ALBEDO = color;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	EMISSION = color * emission_strength;
}

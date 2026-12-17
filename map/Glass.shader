shader_type spatial;
render_mode unshaded;
uniform sampler2D reflection;
uniform vec3 center;
uniform vec3 tangent;
uniform vec2 extent;
varying vec3 world;

void vertex() {
    world = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 uv = vec2(0.5) + vec2(dot(world - center, tangent), center.y - world.y) / extent;
    vec3 col = pow(texture(reflection, uv).rgb, vec3(2.2));
    float rim = min(min(UV.x,1.0-UV.x), min(UV.y,1.0-UV.y));
    ALBEDO = col * vec3(0.92,0.97,1.0) + vec3(0.003,0.005,0.006) + 0.024*(1.0-smoothstep(0.0,0.012,rim));
}

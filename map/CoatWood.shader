shader_type spatial;
uniform sampler2D timber;
varying vec3 pos;
varying vec3 face;

void vertex() {
    pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
    face = abs(normalize(mat3(WORLD_MATRIX)*NORMAL));
}

void fragment() {
    vec2 uv = face.y > 0.6 ? pos.xz : (face.z > 0.6 ? pos.xy : pos.zy);
    vec3 grain = texture(timber, uv*vec2(0.67,0.31)).rgb;
    float shade = 0.49 + 0.81*grain.r + 0.24*grain.g;
    // Darken the recessed back panels and the ends of the shelves.
    float depth = smoothstep(1.37, 2.08, pos.x);
    ALBEDO = vec3(0.55,0.258,0.13)*shade*mix(0.48,1.0,depth);
    ROUGHNESS = 0.56 + 0.18*grain.b;
}

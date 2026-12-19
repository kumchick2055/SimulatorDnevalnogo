shader_type spatial;

uniform sampler2D speckle;
uniform sampler2D roof_texture : hint_albedo;
varying vec2 world_xz;
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
    world_pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_xz = world_pos.xz;
    world_normal = normalize(mat3(WORLD_MATRIX)*NORMAL);
}

void fragment() {
    // Six tiles per four-metre bay, aligned with the corridor lights.
    vec2 grid = (world_xz - vec2(0.016667, 0.0)) * 1.5 + 0.5;
    vec2 tile = floor(grid);
    vec2 edge = 0.5 - abs(fract(grid) - 0.5);
    vec2 aa = max(fwidth(grid)*0.55, vec2(0.0001));
    vec2 face = smoothstep(vec2(0.015)-aa, vec2(0.015)+aa, edge);
    vec2 trim = smoothstep(vec2(0.009)-aa, vec2(0.009)+aa, edge);
    float variation = fract(sin(dot(mod(tile,101.0), vec2(71.1,39.7)))*43758.54);
    vec3 grain = texture(speckle, world_xz*0.29).rgb;
    float pores = 1.0-smoothstep(0.29,0.41,grain.g);
    float value = 0.54 + 0.1*grain.r + 0.24*grain.g + 0.047*variation - 0.44*pores;
    float rail = trim.x*trim.y;
    float panel = face.x*face.y;
    float fade = smoothstep(0.04,0.35,max(aa.x,aa.y));
    float brightness = mix(mix(0.425,0.115,rail),value,panel);
    ALBEDO = vec3(1.0,0.998,0.96)*mix(brightness,0.65,fade);
    ROUGHNESS = mix(0.48,0.94,panel);
    SPECULAR = 0.17;
    if (world_normal.y > -0.5) {
        vec2 uv = world_normal.y > 0.6 ? world_xz : (abs(world_normal.z) > 0.6 ? world_pos.xy : world_pos.zy);
        ALBEDO = texture(roof_texture, uv / 3.2).rgb;
        ROUGHNESS = 0.8;
        METALLIC = 0.2;
        EMISSION = ALBEDO * 0.08;
    }
}

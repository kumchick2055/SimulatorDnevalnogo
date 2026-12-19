shader_type spatial;
uniform sampler2D wear;
uniform sampler2D outer_concrete : hint_albedo;
uniform bool exterior_slab = false;
varying vec3 world_pos;
varying vec3 world_normal;
void vertex() {
    world_pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize(mat3(WORLD_MATRIX)*NORMAL);
}
void fragment() {
    vec2 grid = world_pos.xz / 0.6;
    vec2 tile = floor(grid);
    float variation = fract(sin(dot(mod(tile, 113.0), vec2(12.9898,78.233))) * 43758.5453);
    vec2 edge = 0.5 - abs(fract(grid) - 0.5);
    vec2 aa = max(fwidth(grid), vec2(0.001));
    vec2 seam = smoothstep(vec2(0.006) - aa * 0.5, vec2(0.006) + aa * 0.5, edge);
    float cover = mix(seam.x * seam.y, 0.977, smoothstep(0.09,0.5,max(aa.x,aa.y)));
    bool border = abs(tile.y + 0.5) == 2.5;
    vec3 base = border ? vec3(0.105,0.18,0.16) : vec3(0.47,0.49,0.44);
    vec3 stone = texture(wear,world_pos.xz/2.5).rgb;
    vec3 grit = texture(wear,world_pos.zx/1.1).rgb;
    float dirt = smoothstep(0.54,0.84,stone.r+0.26*(grit.g-0.5));
    float fracture = stone.b * smoothstep(0.53,0.9,variation);
    float mottling = 0.46+0.39*stone.r+0.32*stone.g+0.2*grit.r+0.16*variation;
    base *= mottling*mix(vec3(1.0),vec3(0.67,0.59,0.46),dirt);
    base *= 1.0-0.68*fracture;
    ALBEDO = mix(vec3(0.082,0.085,0.067),base,cover);
    ROUGHNESS = 0.46+0.16*dirt+0.14*grit.r;
    SPECULAR = 0.23;
    if (exterior_slab && world_normal.y < 0.5) {
        vec2 uv = abs(world_normal.y) > 0.6 ? world_pos.xz : (abs(world_normal.z) > 0.6 ? world_pos.xy : world_pos.zy);
        ALBEDO = texture(outer_concrete, uv / 2.8).rgb;
        ROUGHNESS = 0.93;
        EMISSION = ALBEDO * 0.06;
    }
}

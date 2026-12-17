shader_type spatial;
uniform sampler2D timber;
uniform sampler2D wear;
varying vec3 local_pos;
void vertex() {
    local_pos = VERTEX;
}
void fragment() {
    vec2 p = local_pos.xy;
    vec3 grain = texture(timber,p*vec2(0.82,0.41)).rgb;
    vec3 age = texture(wear,p*0.55).rgb;
    float tone = 0.08 + 0.62*grain.r + 0.24*grain.g + 0.12*age.r;
    tone -= 0.22*exp(-abs(p.y+1.16)*6.0);
    tone += 0.24*age.b;
    vec2 panel = abs(vec2(p.x, abs(p.y)-0.55))-vec2(0.38,0.425);
    float edge = max(panel.x,panel.y);
    tone -= 0.29*(1.0-smoothstep(0.004,0.011,abs(edge)));
    tone += 0.12*(1.0-smoothstep(0.002,0.007,abs(edge+0.016)));
    ALBEDO = vec3(0.55,0.218,0.064)*tone;
    ROUGHNESS = 0.58;
}

shader_type spatial;
uniform sampler2D wear;
uniform sampler2D linen : hint_albedo;
varying vec3 cloth_pos;

void vertex() {
    cloth_pos = VERTEX;
    vec3 bed = WORLD_MATRIX[3].xyz;
    float phase = dot(bed.xz, vec2(3.12,1.58));
    float chest = exp(-12.0*VERTEX.x*VERTEX.x - 16.0*pow(abs(VERTEX.z+0.32),2.0));
    VERTEX.y += chest * (0.008 + 0.008*sin(TIME*(1.36+0.14*cos(phase))+phase));
}

void fragment() {
    vec2 uv = cloth_pos.xz;
    float weave = sin(uv.x*360.0)*sin(uv.y*310.0);
    float grain = texture(wear,uv*1.1).r;
    vec3 fabric = pow(COLOR.rgb,vec3(2.2));
    if (COLOR.r > 0.6) {
        vec2 tile = uv / 0.39;
        vec2 sample_uv = vec2(0.25,0.08) + mat2(vec2(0.682,0.028),vec2(0.0,0.607))*fract(tile);
        fabric = textureGrad(linen, sample_uv, dFdx(tile)*0.65, dFdy(tile)*0.65).rgb;
    }
    ALBEDO = fabric * (0.78+0.39*grain+0.045*weave);
    ROUGHNESS = 0.96;
}

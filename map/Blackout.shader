shader_type spatial;

uniform sampler2D wear;
varying vec2 cloth_pos;
varying float phase;

void vertex() {
    cloth_pos = vec2(VERTEX.x, -VERTEX.z);
    phase = WORLD_MATRIX[3].x * 3.17 + WORLD_MATRIX[3].z;
    float x = VERTEX.x;
    float y = -VERTEX.z;
    float u = x * 17.0 + phase + 0.6 * sin(y * 3.0 + x * 4.0);
    float fall = smoothstep(0.0,0.42,1.0-abs(y));
    float fold = sin(u) + 0.35*sin(2.4*u + y);
    VERTEX.y += 0.009 * fold * fall;
    NORMAL = normalize(vec3(-fall * 0.15*(cos(u)+0.84*cos(2.4*u+y)),1.0,0.0));
}

void fragment() {
    vec2 p = cloth_pos;
    vec3 grain = texture(wear, p * vec2(0.72,0.44) + phase).rgb;
    float weave = sin(p.x*385.0)*sin(p.y*362.0);
    float seam = min(abs(abs(p.x)-1.23),abs(p.y+0.97));
    float stitching = 1.0-smoothstep(0.0007,0.0025,seam);
    float shade = 0.72 + grain.r*0.36 + grain.g*0.14 + 0.038*weave;
    shade *= 0.66 + 0.34*smoothstep(0.0,0.083,1.26-abs(p.x));
    ALBEDO = vec3(0.038,0.043,0.039)*shade + vec3(0.024)*stitching;
    ROUGHNESS = 0.96;
}

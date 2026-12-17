shader_type spatial;
varying vec3 pos;

void vertex() {
    pos = VERTEX;
}

void fragment() {
    float y = pos.y / 0.079;
    float x = sin(atan(pos.x, pos.z) * 2.0);
    vec3 lime = vec3(0.53, 0.93, 0.016);
    vec3 ink = vec3(0.013, 0.022, 0.03);
    vec3 paint = ink;
    if (abs(y) > 0.78 || abs(abs(y)-0.69) < 0.024) {
        paint = lime;
    } else if (abs(x) < 0.94 && abs(y) < 0.63) {
        float edge = x - y * 1.2;
        bool bolt = y > -0.07 && y < 0.58 && edge > -0.72 && edge < 0.06;
        bolt = bolt || (y < 0.07 && edge < 0.72 && edge > 0.06 - y);
        if (bolt) paint = lime;
    } else if (abs(y) < 0.61 && fract(y * 10.0 + x) < 0.42) {
        paint = vec3(0.19, 0.23, 0.22);
    }
    ALBEDO = paint;
    METALLIC = 0.24;
    ROUGHNESS = 0.32;
    EMISSION = paint * 0.023;
}

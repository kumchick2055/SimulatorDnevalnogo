shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform vec2 sweep;
uniform float fatigue : hint_range(0.0, 1.0) = 0.0;

void fragment() {
    vec2 aspect = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0);
    vec2 step_uv = vec2(sweep.x, -sweep.y) * aspect / 8.0;
    float lod = fatigue * (3.0 + 1.8 * length(SCREEN_UV - 0.5));
    vec3 result = textureLod(SCREEN_TEXTURE, SCREEN_UV, lod).rgb;
    if (dot(sweep, sweep) > 0.000002) {
        result *= 5.0;
        for (int i = 1; i <= 4; i++) {
            vec2 shift = step_uv * float(i);
            result += (textureLod(SCREEN_TEXTURE, SCREEN_UV + shift, lod).rgb
                     + textureLod(SCREEN_TEXTURE, SCREEN_UV - shift, lod).rgb) * float(5-i);
        }
        result /= 25.0;
    }
    COLOR = vec4(result, 1.0);
}

shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform vec2 sweep;

void fragment() {
    vec2 aspect = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0);
    vec2 step_uv = vec2(sweep.x, -sweep.y) * aspect / 8.0;
    vec3 result = textureLod(SCREEN_TEXTURE, SCREEN_UV, 0.0).rgb * 5.0;
    for (int i = 1; i <= 4; i++) {
        vec2 shift = step_uv * float(i);
        result += (textureLod(SCREEN_TEXTURE, SCREEN_UV + shift, 0.0).rgb
                 + textureLod(SCREEN_TEXTURE, SCREEN_UV - shift, 0.0).rgb) * float(5-i);
    }
    COLOR = vec4(result / 25.0, 1.0);
}

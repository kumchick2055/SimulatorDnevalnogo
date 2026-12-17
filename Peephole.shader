shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform float fade = 0.0;
uniform bool looking = false;

void fragment() {
    vec2 aspect = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0);
    vec2 p = (SCREEN_UV-0.5) / aspect * 2.12;
    float r = length(p);
    vec3 col = vec3(0.0);
    if (!looking) {
        col = textureLod(SCREEN_TEXTURE,SCREEN_UV,0.0).rgb;
    } else if (r < 1.0) {
        // Equidistant lens over a 126 degree perspective camera.
        float scale = tan(1.095*r) / (max(r,0.0001)*tan(1.09956));
        vec2 uv = 0.5 + 0.5*p*aspect*scale;
        col = textureLod(SCREEN_TEXTURE,uv,0.0).rgb;
        col *= 1.0-0.8*smoothstep(0.67,1.0,r);
        col += vec3(0.07,0.082,0.09)*exp(-abs(r-0.97)*110.0);
        col *= 1.0-smoothstep(0.975,1.0,r);
    }
    COLOR = vec4(col*(1.0-fade),1.0);
}

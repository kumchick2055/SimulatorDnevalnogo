shader_type canvas_item;
render_mode unshaded;

uniform float closure : hint_range(0.0, 1.0) = 0.0;
uniform float droop : hint_range(0.0, 1.0) = 0.0;

void fragment() {
    float x = 2.0 * UV.x - 1.0;
    float seam = 0.58 - 0.065 * x * x;
    float upper = mix(-0.18, 0.41, droop) + 0.11 * x * x;
    float lower = mix(1.16, 0.60, droop) - 0.09 * x * x;
    upper = mix(upper, seam + 0.075, closure);
    lower = mix(lower, seam - 0.075, closure);
    float gap = min(UV.y - upper, lower - UV.y);
    COLOR = vec4(0.0, 0.0, 0.0, 1.0 - smoothstep(-0.065, 0.065, gap));
}

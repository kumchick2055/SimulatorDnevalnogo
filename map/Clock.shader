shader_type spatial;
render_mode unshaded;
uniform vec3 clock_time = vec3(1.0,0.0,0.0);

// Taper the ends so each segment stays distinct at close range.
float segment(vec2 p, float half_length) {
    return max(abs(p.y)-0.055, abs(p.x)+abs(p.y)-half_length+0.013);
}

float digit(vec2 p, int n) {
    float dist = 2.0;
    if (n != 1 && n != 4) dist = min(dist,segment(p-vec2(0,0.5),0.25));
    if (n != 0 && n != 1 && n != 7) dist = min(dist,segment(p,0.25));
    if (n != 1 && n != 4 && n != 7) dist = min(dist,segment(p+vec2(0,0.5),0.25));
    if (n != 1 && n != 2 && n != 3 && n != 7) dist = min(dist,segment(p.yx-vec2(0.25,-0.25),0.25));
    if (n != 5 && n != 6) dist = min(dist,segment(p.yx-vec2(0.25,0.25),0.25));
    if (n==0 || n==2 || n==6 || n==8) dist = min(dist,segment(p.yx+vec2(0.25,0.25),0.25));
    if (n != 2) dist = min(dist,segment(p.yx-vec2(-0.25,0.25),0.25));
    return dist;
}

float pair_digits(vec2 p, float value) {
    return min(digit(p+vec2(0.36,0),int(value)/10),digit(p-vec2(0.36,0),int(mod(value,10.0))));
}

void fragment() {
    vec2 p = (UV-0.5)*vec2(4.5,-1.47);
    float d = pair_digits(p+vec2(1.38,0),clock_time.x);
    d = min(d,pair_digits(p-vec2(0.36,0),clock_time.y));
    d = min(d,pair_digits((p-vec2(1.66,0.18))/0.59,clock_time.z)*0.59);
    d = min(d,length(vec2(p.x+0.51,abs(p.y)-0.21))-0.052);
    float aa = max(fwidth(p.x),fwidth(p.y))*0.55;
    float led = 1.0-smoothstep(-aa,aa,d);
    ALBEDO = vec3(0.0016,0.0019,0.0024) + vec3(1.0,0.012,0.027)*(led+0.22*exp(-max(d,0.0)*22.0));
}

shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 moon_direction = vec3(-0.25, 0.43, -1.0);
uniform float moon_radius = 0.067;
varying vec3 world_pos;

void vertex() {
    world_pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float noise2d(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}

float layers(vec2 p) {
    float sum = 0.0;
    float weight = 0.53;
    for (int i=0; i<5; i++) {
        sum += weight * noise2d(p);
        p = mat2(vec2(1.71,1.14),vec2(-1.14,1.71)) * p + 17.0;
        weight *= 0.5;
    }
    return sum;
}

float stars(vec2 p, float radius) {
    vec2 cell = floor(p);
    vec2 center = vec2(hash(cell+11.0),hash(cell+83.0))*0.74+0.13;
    vec2 d = fract(p)-center;
    float power = hash(cell);
    float core = exp(-dot(d,d)/(radius*radius));
    return (core + 0.055*exp(-dot(d,d)*28.0))*pow(power, 7.0);
}

// Slender trunks and irregular, rounded crowns in the distant tree line.
float birches(vec2 uv, float seed) {
    float id = floor(uv.x);
    float h = 0.42 + hash(vec2(id,seed))*0.61;
    float y = uv.y / h;
    float x = fract(uv.x)-0.5;
    float offset = (hash(vec2(id,seed+7.0))-0.5)*0.20;
    float ragged = 0.06*(noise2d(vec2(uv.x*21.0,y*28.0))-0.5);
    float main_crown = length(vec2((x-offset)/0.31,(y-0.72)/0.30));
    float side_crown = length(vec2((x+0.13-offset)/0.22,(y-0.55)/0.22));
    float foliage = 1.0 - smoothstep(0.94+ragged,1.02+ragged,min(main_crown,side_crown));
    float trunk = (1.0-smoothstep(0.026,0.042,abs(x-offset*y)))*step(y,0.78)*step(-0.15,y);
    return max(foliage,trunk);
}

void fragment() {
    vec3 ray = normalize(world_pos - CAMERA_MATRIX[3].xyz);
    float az = atan(ray.x,-ray.z);
    float h = ray.y;
    vec2 uv = vec2(az,h);
    vec3 sky = mix(vec3(0.002,0.004,0.023),vec3(0.048,0.106,0.26),exp(-max(h,0.0)*7.0));
    float specks = stars(uv*35.0,0.045)*0.7 + stars(uv*83.0,0.065)*0.28;
    sky += vec3(0.74,0.87,1.0)*specks;

    vec3 moon = normalize(moon_direction);
    float r = length(ray-moon)/moon_radius;
    vec3 glow = vec3(0.31,0.54,1.0);
    sky += glow*(0.23*exp(-r*0.65)+0.4*exp(-abs(r-1.0)*5.0));
    if (r < 1.04) {
        vec2 face = (ray.xy-moon.xy)/moon_radius;
        float maria = layers(face*3.1+12.0);
        float dust = layers(face*17.0);
        float shade = 0.99-0.29*smoothstep(0.42,0.65,maria)+0.22*(dust-0.5)-0.13*r*r;
        sky = mix(sky,vec3(0.91,0.965,1.0)*shade,1.0-smoothstep(0.982,1.018,r));
    }

    vec2 cloud_uv = vec2(az*3.4,h*14.0+sin(az*4.0));
    float cloud = smoothstep(0.5,0.79,layers(cloud_uv+vec2(4.0,13.0)));
    sky = mix(sky,vec3(0.036,0.054,0.132)+glow*0.12*exp(-r*0.46),cloud*0.76);
    if (h < 0.13) {
        float ridge = 0.018 + layers(vec2(az*6.0,16.0))*0.095;
        sky = mix(sky,vec3(0.018,0.034,0.088),1.0-smoothstep(ridge,ridge+0.003,h));
        vec2 forest = vec2(az*28.0,(h+0.022)*8.0);
        float trees = max(birches(forest,8.0),birches(forest+vec2(0.47,0.18),4.0));
        sky = mix(sky,vec3(0.004,0.009,0.025),trees);
        vec2 lights = vec2(az*18.0,h*19.0);
        vec2 delta = fract(lights)-0.5;
        float lamp = step(0.63,hash(floor(lights)))*step(-1.0,lights.y)*step(lights.y,0.0);
        if(h < -0.02) {
            vec3 ground = CAMERA_MATRIX[3].xyz - ray * (CAMERA_MATRIX[3].y / h);
            float snow = layers(ground.xz*vec2(0.28,1.3));
            float sheen = exp(-abs(az-atan(moon.x,-moon.z))*6.0);
            sky = vec3(0.009,0.017,0.043)*(0.4+snow);
            sky += glow*sheen*(0.012+0.094*smoothstep(0.34,0.84,snow));
            sky += lamp*vec3(0.066,0.034,0.012)*exp(-delta.x*delta.x*30.0)*smoothstep(-1.0,-0.5,lights.y);
        }
        sky += lamp*vec3(1.0,0.51,0.16)*(exp(-dot(delta,delta)*440.0)+0.1*exp(-dot(delta,delta)*30.0));
    }
    // The exit sign shares a mesh surface with its two panes.
    ALBEDO = COLOR.r < 0.25 && COLOR.g > 0.3 ? vec3(0.013,0.28,0.099) : sky;
}

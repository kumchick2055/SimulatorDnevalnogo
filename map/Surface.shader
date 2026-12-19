shader_type spatial;

// Wear channels: broad staining, fine pits, hairline cracks.
uniform sampler2D wear;
uniform sampler2D timber;
uniform sampler2D linen : hint_albedo;
uniform sampler2D exterior_plaster : hint_albedo;
uniform vec3 exterior_normal = vec3(0.0);
uniform vec3 tint = vec3(1.0);
uniform int surface = 0; // 0 masonry, 1 furniture, 2 steel, 3 bedding
varying vec3 world_pos;
varying vec3 local_pos;
varying vec3 face;
varying vec3 signed_world_normal;

void vertex() {
    world_pos = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
    local_pos = VERTEX;
    signed_world_normal = normalize(mat3(WORLD_MATRIX)*NORMAL);
    face = surface == 0 ? abs(signed_world_normal) : abs(NORMAL);
}

void fragment() {
    vec3 p = surface == 0 ? world_pos : local_pos;
    vec2 uv = face.y > 0.6 ? p.xz : (face.z > 0.6 ? p.xy : p.zy);
    vec3 raw = COLOR.rgb * tint;
    vec3 base = pow(raw,vec3(2.2));
    vec2 weather_uv = uv/2.75;
    if (surface == 0) {
        weather_uv += 0.065*(texture(wear,uv/8.9).rg-0.5);
    }
    vec3 tex = texture(wear,weather_uv).rgb;
    float broad = texture(wear,uv/6.1+0.36).r;
    float dust = 0.48 + 0.66*tex.r + 0.35*tex.g;
    float grooves = tex.b;
    float bump = 0.0;
    float rough = 0.79;
    bool wood = raw.r > raw.g*1.22 && raw.r > 0.35;
    if (surface == 2) {
        base = vec3(0.117,0.148,0.157);
    }
    if (surface == 2 || (surface > 0 && raw.r < 0.29) || (surface == 1 && raw.g > raw.r)) {
        float rust = smoothstep(0.69,0.84,tex.r + 0.25*(tex.g-0.5) + 0.13*grooves);
        base = mix(base*dust,vec3(0.22,0.079,0.028),rust);
        base += vec3(0.14)*grooves;
        rough = 0.42 + tex.g*0.24;
        METALLIC = 0.37;
    } else if (wood) {
        vec2 grain_uv = surface == 0 && p.y < 2.35 ? uv : uv.yx;
        vec3 grain = texture(timber,grain_uv*vec2(0.83,0.56)).rgb;
        base *= 0.43 + grain.r*0.92 + grain.g*0.23;
        base += grooves * vec3(0.15,0.09,0.05);
        rough = 0.55 + 0.22*grain.b;
    } else if (surface == 3) {
        if (raw.r > 0.6) {
            // Repeat one full diamond pair from the photo, compensating for its skew.
            vec2 tile = uv / 0.39;
            vec2 sample_uv = vec2(0.25,0.08) + mat2(vec2(0.682,0.028),vec2(0.0,0.607))*fract(tile);
            base = textureGrad(linen, sample_uv, dFdx(tile)*0.65, dFdy(tile)*0.65).rgb;
        }
        vec2 weave = sin(uv*380.0);
        base *= (0.72+0.27*tex.r+0.19*tex.g+0.045*weave.x*weave.y);
        rough = 0.94;
    } else {
        float y = world_pos.y;
        float grime = exp(-max(y-0.1,0.0)*3.7) + 0.44*exp(-abs(3.45-y)*5.0);
        float runoff = texture(wear,uv*vec2(1.33,0.16)).r;
        float age = 0.6*(broad-0.5) + 0.37*(runoff-0.5);
        float worn = tex.r + 0.19*(tex.g-0.5) + age*0.38 + grime*0.115;
        if (face.y > 0.6 && y > 3.3) {
            worn -= 0.10;
        }
        float chip = smoothstep(0.752,0.806,worn+grooves*0.13);
        vec3 substrate = mix(vec3(0.35,0.296,0.217),vec3(0.14,0.104,0.073),smoothstep(0.8,0.88,worn));
        base = mix(base,substrate,chip);
        base *= max(0.23,dust + age - grime*(0.2+0.34*runoff) - grooves*0.52);
        base *= mix(vec3(1.0),vec3(0.86,0.75,0.59),smoothstep(0.56,0.79,worn));
        rough = y < 1.28 ? 0.52 : 0.87;
        bump = 0.00072*(tex.g-chip*1.9-grooves);
    }
    vec3 dx = dFdx(VERTEX);
    vec3 dy = dFdy(VERTEX);
    vec3 across = cross(dy,NORMAL);
    vec3 along = cross(NORMAL,dx);
    float det = dot(dx,across);
    vec3 gradient = dFdx(bump)*across + dFdy(bump)*along;
    NORMAL = normalize(NORMAL - sign(det)*gradient/max(abs(det),0.000001));
    ALBEDO = base;
    ROUGHNESS = rough;
    if (surface == 0 && dot(signed_world_normal, exterior_normal) > 0.6) {
        vec2 facade_uv = vec2(uv.x, -uv.y) / 3.45;
        vec3 facade = texture(exterior_plaster, facade_uv).rgb;
        ALBEDO = facade;
        ROUGHNESS = 0.91;
        METALLIC = 0.0;
        EMISSION = facade * 0.08;
    }
}

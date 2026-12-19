shader_type canvas_item;
render_mode unshaded;

uniform sampler2D previous;
uniform sampler2D current;
uniform sampler2D wear;
uniform float turn = 1.0;
uniform float direction = 1.0;

float noise(vec2 p) {
	return fract(52.982 * fract(dot(p, vec2(0.06711, 0.005838))));
}

void fragment() {
	vec2 uv = UV;
	float x = (uv.x - 0.5) * 2.0 * direction;
	float angle = turn * 3.14159265;
	float edge = cos(angle);
	vec2 surface = uv;
	float light = 1.0;
	bool next = x >= 0.0;
	if (turn >= 1.0) {
		next = true;
	} else {
		// Project the curling sheet onto the open spread. Its reverse carries
		// the facing page of the destination spread after crossing the spine.
		float curl = sin(angle);
		float span = edge + curl * 0.09 * (uv.y - 0.5);
		float t = x / (abs(span)<0.001 ? 0.001 : span);
		float lift = curl * (0.12 + 0.88 * abs(x));
		light -= 0.32*curl*exp(-abs(x-span)*11.0);
		if (t >= 0.0 && t <= 1.0) {
			float bow = sin(t*3.14159265) * curl;
			float s = t + 0.08*bow;
			next = span < 0.0;
			surface.x = 0.5 + 0.5 * (next ? -s : s) * direction;
			surface.y = (uv.y-0.5)/(1.0+lift*0.12)+0.5+0.016*bow;
			light = 1.0 + 0.16*bow - 0.29*curl*t;
		}
	}
	vec3 ink = next ? texture(current,surface).rgb : texture(previous,surface).rgb;
	vec3 flecks = texture(wear,surface*vec2(1.75,1.08)).rgb;
	float paper = 0.955 + 0.10*flecks.r + 0.044*(noise(surface*vec2(1840.0,1088.0))-0.5);
	float spine = abs(uv.x-0.5);
	float margin = min(min(uv.x,1.0-uv.x)*1.7,min(uv.y,1.0-uv.y));
	light *= 1.0 - 0.31*exp(-spine*66.0) - 0.19*exp(-spine*450.0)
		+ 0.046*exp(-abs(spine-0.052)*32.0) - 0.095*exp(-margin*65.0);
	if (spine < 0.00085 && fract(uv.y*24.0)<0.51) {
		ink = vec3(0.58,0.42,0.29);
	}
	COLOR = vec4(ink*paper*light,1.0);
}

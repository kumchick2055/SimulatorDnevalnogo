shader_type canvas_item;
render_mode unshaded;

uniform sampler2D previous;
uniform sampler2D current;
uniform sampler2D wear;
uniform float turn = 1.0;
uniform float direction = 1.0;
uniform float glyph_tick = 0.0;
uniform bool current_identity = false;
uniform bool previous_identity = false;

float noise(vec2 p) {
	return fract(52.982 * fract(dot(p, vec2(0.06711, 0.005838))));
}

// Original angular, five-by-seven marks drawn as small ink pixels on the page.
// Each number packs four or three rows of five bits.
float cipher_glyph(int symbol, vec2 pixel) {
	float upper = 0.0;
	float lower = 0.0;
	if (symbol == 0) { upper = 162436.0; lower = 1412.0; }
	else if (symbol == 1) { upper = 1002012.0; lower = 20546.0; }
	else if (symbol == 2) { upper = 807505.0; lower = 2768.0; }
	else if (symbol == 3) { upper = 137294.0; lower = 18308.0; }
	else if (symbol == 4) { upper = 234388.0; lower = 4261.0; }
	else if (symbol == 5) { upper = 684167.0; lower = 18964.0; }
	else if (symbol == 6) { upper = 209680.0; lower = 20611.0; }
	else if (symbol == 7) { upper = 470284.0; lower = 31298.0; }
	else if (symbol == 8) { upper = 555602.0; lower = 8504.0; }
	else if (symbol == 9) { upper = 338014.0; lower = 1416.0; }
	else if (symbol == 10) { upper = 40069.0; lower = 8463.0; }
	else if (symbol == 11) { upper = 143640.0; lower = 16919.0; }
	else if (symbol == 12) { upper = 68042.0; lower = 1566.0; }
	else if (symbol == 13) { upper = 921750.0; lower = 29328.0; }
	else if (symbol == 14) { upper = 710193.0; lower = 10628.0; }
	else if (symbol == 15) { upper = 921767.0; lower = 16978.0; }
	float row = floor(pixel.y);
	float packed = row < 4.0 ? upper : lower;
	float row_bits = mod(floor(packed / exp2(5.0 * mod(row, 4.0))), 32.0);
	return mod(floor(row_bits / exp2(4.0 - floor(pixel.x))), 2.0);
}

float service_number(vec2 position) {
	vec2 p = position - vec2(355.0, 356.5);
	if (p.x < 0.0 || p.x >= 60.0 || p.y < 0.0 || p.y >= 17.0) {
		return 0.0;
	}
	float slot = floor(p.x / 15.0);
	vec2 pixel = vec2((mod(p.x, 15.0) - 1.3) / 2.4, (p.y - 0.8) / 2.2);
	if (pixel.x < 0.0 || pixel.x >= 5.0 || pixel.y < 0.0 || pixel.y >= 7.0) {
		return 0.0;
	}
	int symbol = int(floor(noise(vec2(glyph_tick + 3.0, slot * 17.0 + 1.0)) * 16.0));
	return cipher_glyph(symbol, pixel);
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
	if (next ? current_identity : previous_identity) {
		float mark = service_number(surface * vec2(920.0, 544.0));
		ink = mix(ink, vec3(0.196, 0.165, 0.138), mark);
	}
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

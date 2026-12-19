shader_type canvas_item;
render_mode unshaded;
uniform sampler2D wear;
void fragment() {
	vec2 p = (UV-0.5)*vec2(1020.0,644.0);
	vec2 q = abs(p) - vec2(466.0,278.0);
	float d = length(max(q,0.0))+min(max(q.x,q.y),0.0)-11.0;
	float grain = texture(wear,UV*vec2(3.0,2.0)).g;
	vec3 leather = vec3(0.38,0.047,0.063) * (0.61+grain*0.82);
	leather += 0.13*exp(-abs(d+2.7)*1.3);
	leather *= 1.0-0.36*exp(-abs(d+6.0)*2.0);
	if (abs(d+8.0)<0.65 && fract((p.x+p.y)/6.0)<0.62) leather += vec3(0.19,0.13,0.084);
	float paper = max(abs(p.x)-460.0, abs(p.y-1.0)-272.0);
	if (paper<5.0) leather=vec3(0.78,0.68,0.54)*(0.86+0.12*cos(paper*3.5));
	if (d>0.0) COLOR = vec4(0.01,0.006,0.005,0.82*exp(-d*0.105));
	else COLOR = vec4(leather,1.0);
}

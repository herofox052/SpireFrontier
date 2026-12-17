shader_type canvas_item;

varying vec2 local;
uniform vec3 glow_color : source_color = vec3(1.,.54,.24);
uniform vec2 glow_center = vec2(180.,210.);

void vertex() {
	local = VERTEX;
}

float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * .1031);
	q += dot(q,q.yzx + 33.33);
	return fract((q.x + q.y)*q.z);
}

void fragment() {
	vec2 p = local;
	float paper = (grain(floor(p*1.9)) - .5)*.085 + (grain(floor(p*.5)) - .5)*.041;
	float shade = .91 + .20*cos(p.x*.015-2.1) + .07*cos(p.y*.021) + paper;
	float light = exp(-distance(p,glow_center)*.009);
	float pulse = .84 + .10*sin(TIME*4.3)+.06*sin(TIME*7.7);
	COLOR.rgb *= shade + light * glow_color * .52 * pulse;
	COLOR.rgb += glow_color * light * light * .09 * pulse;
}

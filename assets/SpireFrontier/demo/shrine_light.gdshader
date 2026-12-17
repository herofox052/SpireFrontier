shader_type canvas_item;
uniform vec4 tint : source_color;
uniform float phase;
void fragment() {
	vec2 p = (UV-vec2(.5,.83))*vec2(2.,2.);
	float t = TIME*1.55+phase;
	float water = length(p*vec2(1.25,8.0));
	float haze = max(0., 1.-length(p*vec2(1.11,.72)));
	float streaks = .5+.5*sin(29.*p.x + 3.*sin(16.*p.x+t) + p.y*p.y);
	float a = haze*haze*(.4+.25*streaks)*smoothstep(-.02,.20,-p.y);
	a += .28*max(0.,1.-water);
	a += (.25+.21*sin(9.*p.x+t))*(1.-smoothstep(.012,.058,abs(water-.84-.04*sin(t))));
	COLOR = vec4(tint.rgb, a * COLOR.a);
}

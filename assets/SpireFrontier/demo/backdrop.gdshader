shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 offset = vec2(.0018,.0032);
	vec4 sum = texture(TEXTURE,UV)*4.;
	for(int i=0;i<8;i++){
		float a = float(i)*.785398;
		vec2 d = vec2(cos(a),sin(a))*offset;
		sum += texture(TEXTURE,UV+d)*2. + texture(TEXTURE,UV+d*2.);
	}
	vec2 edge = UV-.5;
	COLOR = vec4((sum.rgb/28.)*(1.-dot(edge,edge)*1.2), 1.);
}

shader_type canvas_item;
uniform int area;
uniform sampler2D occupied : source_color, filter_linear;
uniform int resident = 0;
float halo(vec2 p, vec2 origin, vec2 size) {
	vec2 d = (p-origin)/size;
	return max(0.,1.-dot(d,d));
}
void fragment() {
	vec4 c = texture(TEXTURE,UV);
	if (resident != 0) {
		float side = smoothstep(.56, .645, UV.x);
		c = mix(c, texture(occupied, UV), resident == 1 ? 1. - side : side);
	}
	float flame = .042 + .03*sin(TIME*5.9)+.018*sin(TIME*13.7);
	float pulse = .045 + .04*sin(TIME*1.6);
	float heat = 0.;
	float cool = 0.;
	if (area == 4) {
		heat = halo(UV,vec2(.682,.783),vec2(.102,.15))+halo(UV,vec2(.242,.539),vec2(.093,.13));
		cool = halo(UV,vec2(.65,.201),vec2(.053,.086));
	} else if (area == 0) {
		heat = halo(UV,vec2(.185,.385),vec2(.28,.41));
		cool = halo(UV,vec2(.84,.33),vec2(.058,.11));
		c.rgb += vec3(.06,1.,.79)*halo(UV,vec2(.204,.665),vec2(.068,.117))*pulse*1.7;
	} else if (area == 1) {
		heat = halo(UV,vec2(.158,.798),vec2(.094,.10))+halo(UV,vec2(.792,.705),vec2(.055,.079));
		cool = halo(UV,vec2(.114,.31),vec2(.125,.23));
	} else if (area == 2) {
		heat = halo(UV,vec2(.594,.593),vec2(.247,.313))+halo(UV,vec2(.157,.37),vec2(.115,.15));
	} else {
		cool = halo(UV,vec2(.52,.66),vec2(.205,.084))+halo(UV,vec2(.30,.267),vec2(.14,.22));
	}
	c.rgb += vec3(1.0,.58,.13)*heat*flame+vec3(.32,.82,1.)*cool*pulse;
	c.rgb *= 1.-.63*smoothstep(.824,1.04,UV.y);
	COLOR = vec4(c.rgb,c.a)*COLOR.a;
}

shader_type canvas_item;
uniform bool solar=false;
uniform bool stardust=false;
uniform bool toxin = false;
uniform bool water = false;
uniform bool doom = false;
uniform bool gale = false;
uniform bool shadow = false;
void fragment(){
	vec4 s=texture(TEXTURE,UV);
	float l=dot(s.rgb,vec3(.52,.34,.14));
	vec3 dark=toxin?vec3(.14,.055,.18):vec3(.023,.09,.21);
	vec3 bright=toxin?vec3(.61,1.,.085):vec3(.10,.91,1.);
	if (solar){dark=vec3(.38,.14,.02);bright=vec3(1.,.82,.19);}
	if (stardust){dark=vec3(.09,.03,.42);bright=mix(vec3(.51,.39,1.),vec3(.29,.92,1.),smoothstep(.18,.56,l));}
	if (solar && stardust) {
		dark=vec3(.17,.055,.36);
		bright=mix(vec3(.36,.57,1.),vec3(1.,.78,.13),smoothstep(.28,.51,l));
	}
	if (water){dark=vec3(.015,.06,.34);bright=vec3(.22,.49,1.);}
	if (shadow){dark=vec3(.14,.015,.22);bright=vec3(.76,.29,1.);}
	if (doom) {
		dark=shadow?vec3(.33,.02,.46):vec3(.29,.015,.055);
		bright=mix(gale?vec3(.10,.91,1.):(shadow?vec3(.70,.28,1.):vec3(1.,.24,.37)),vec3(1.,.24,.37),smoothstep(.26,.52,l));
	}
	vec3 c=mix(dark,bright,smoothstep(.09,.62,l));
	c=mix(c,vec3(1.,1.,.90),.85*smoothstep(.64,.95,l));
	COLOR=vec4(c,COLOR.a);
}

shader_type canvas_item;
uniform bool toxin = false;
uniform bool water = false;
uniform bool shadow = false;
void fragment(){
	vec4 s=texture(TEXTURE,UV);
	float l=dot(s.rgb,vec3(.52,.34,.14));
	vec3 dark=toxin?vec3(.14,.055,.18):vec3(.023,.09,.21);
	vec3 bright=toxin?vec3(.61,1.,.085):vec3(.10,.91,1.);
	if (water){dark=vec3(.015,.06,.34);bright=vec3(.22,.49,1.);}
	if (shadow){dark=vec3(.14,.015,.22);bright=vec3(.76,.29,1.);}
	vec3 c=mix(dark,bright,smoothstep(.09,.62,l));
	c=mix(c,vec3(1.,1.,.90),.85*smoothstep(.64,.95,l));
	COLOR=vec4(c,COLOR.a);
}

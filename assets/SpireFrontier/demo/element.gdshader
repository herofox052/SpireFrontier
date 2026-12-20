shader_type canvas_item;
uniform bool ice=false;
uniform bool volt=false;
uniform bool earth=false;
uniform bool fire=false;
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
	if(earth){dark=vec3(.25,.09,.025);bright=vec3(.95,.66,.22);}
	if(fire){dark=vec3(.43,.015,.02);bright=vec3(1.,.27,.025);}
	if(earth && (fire||shadow||water||toxin)){
		vec3 other=fire?vec3(1.,.15,.02):(shadow?vec3(.7,.27,1.):(water?vec3(.15,.55,1.):vec3(.42,1.,.07)));
		bright=mix(other,vec3(.97,.68,.24),smoothstep(.23,.54,l));
	}else if(toxin && (water||gale)){
		bright=mix(water?vec3(.13,.39,1.):vec3(.12,.91,1.),vec3(.63,1.,.09),smoothstep(.22,.55,l));
	}else if(water && gale){bright=mix(vec3(.06,.32,1.),vec3(.32,1.,.89),smoothstep(.21,.54,l));}
	if (ice||volt) {
		vec3 accent=ice?vec3(.57,.95,1.):vec3(1.,.86,.12);
		if(ice&&volt) accent=mix(accent,vec3(1.,.83,.10),step(.5,UV.x));
		if(!(fire||water||earth||shadow||gale||toxin)||UV.y>.42) {
			dark=ice?vec3(.08,.34,.57):vec3(.52,.21,.02);
			bright=accent;
		}
	}
	vec3 c=mix(dark,bright,smoothstep(.09,.62,l));
	c=mix(c,vec3(1.,1.,.90),.85*smoothstep(.64,.95,l));
	COLOR=vec4(c,COLOR.a);
}

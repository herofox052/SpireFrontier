shader_type canvas_item;
render_mode unshaded;

uniform vec2 tile;
uniform sampler2D relic_sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 region;
uniform vec4 tint : source_color;
uniform int tier;
uniform float level;
uniform float padding = 1.48;
varying vec4 fade;

void vertex() {
	fade = COLOR;
}

// Sample only this relic's cell, including when a neighbour fills its tile.
vec4 art(vec2 p) {
	vec2 edge = min(p, 1.-p);
	vec2 uv = (tile + clamp(p,vec2(.009),vec2(.991))) / vec2(6.,3.);
	if (region.z>0.) {
		vec2 q=(p-.5)*max(region.z,region.w)/region.zw+.5;
		edge=min(q,1.-q);
		uv=(region.xy+region.zw*clamp(q,vec2(.008),vec2(.992)))/vec2(textureSize(relic_sheet,0));
	}
	vec4 c = textureLod(relic_sheet,uv,level);
	c.a *= smoothstep(0.,.012,min(edge.x,edge.y));
	return c;
}

void fragment() {
	// Extra transparent space lets light follow the actual silhouette.
	vec2 p = (UV-.5)*padding+.5;
	vec4 ink = art(p);
	float rim=0.;
	float mist=0.;
	float beat=.5+.5*sin(TIME*2.6+tile.x+tile.y*1.7);
	if (ink.a < .998) {
		for (int i=0;i<12;i++) {
			float angle=float(i)*.5235988;
			vec2 d=vec2(cos(angle),sin(angle));
			rim+=art(p+d*.033).a;
			mist+=art(p+d*.084).a*.67+art(p+d*.144).a*.33;
		}
	}
	float light=clamp((rim*.105+mist*.088)*(.87+.23*beat),0.,.96);
	vec3 hue=tint.rgb;
	if(tier==0) {
		hue=vec3(.65,.77,.81);
		light*=.32;
	} else if(tier==2) {
		hue=mix(vec3(1.,.48,.075),hue,.15+rim*.12);
	} else if(tier==3) {
		hue=mix(vec3(.65,.28,1.),hue,.17+rim*.12);
		float glint=smoothstep(.83,1.,sin(TIME*2.1+atan(p.y-.5,p.x-.5)*3.));
		hue=mix(hue,vec3(1.,.83,.4),glint*.91);
	}
	float a=ink.a+light*(1.-ink.a);
	COLOR=vec4((ink.rgb*ink.a+hue*light*(1.-ink.a))/max(.0001,a),a)*fade;
}

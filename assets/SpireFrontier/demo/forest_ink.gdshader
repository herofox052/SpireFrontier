shader_type canvas_item;
uniform float impact=0.;
// Atlas rectangles for a few long spears and robes share empty corners.
uniform vec4 omit;
void fragment() {
	vec2 at=UV*vec2(textureSize(TEXTURE,0));
	if (at.x>omit.x && at.x<omit.z && at.y>omit.y && at.y<omit.w) discard;
	vec4 pixel=texture(TEXTURE,UV);
	float l=dot(pixel.rgb, vec3(.28,.58,.14));
	// Keep small painted details from sparkling at gameplay scale. Compress
	// midtones into broad paint planes while preserving the brightest facets.
	float tone = l*6.;
	float steps = (floor(tone)+smoothstep(.31,.74,fract(tone)))/6.;
	vec3 shaded=mix(vec3(l),pixel.rgb,.89)+vec3((steps-l)*.52);
	// Dense violet shadows and a warm key light like the nearby forest floor.
	shaded = (shaded-.46)*1.055+.46;
	shaded+=vec3(.017,.01,.048)*max(0.,1.-l*1.9);
	shaded*=vec3(.972,.95,.87);
	shaded=mix(shaded,vec3(1.,.84,.67),impact*.74);
	COLOR=vec4(shaded,COLOR.a*smoothstep(.06,.19,pixel.a));
}

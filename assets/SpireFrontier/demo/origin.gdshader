shader_type canvas_item;

// The native frame and energy gem keep their relief, including the highlights.
// Only their pigments change. Rarity is drawn by the game's separate banner.
uniform bool beast = false;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec4 px = texture(TEXTURE, UV);
	float light = dot(px.rgb, vec3(.32,.53,.15));
	vec3 dark = beast ? vec3(.20,.042,.018) : vec3(.034,.052,.19);
	vec3 mid = beast ? vec3(.91,.38,.064) : vec3(.175,.40,.83);
	vec3 bright = beast ? vec3(1.,.83,.45) : vec3(.54,.83,1.);
	vec3 pigment = mix(dark,mid,smoothstep(.03,.70,light));
	pigment = mix(pigment,bright,smoothstep(.70,1.,light));
	COLOR = vec4(pigment,px.a) * tint;
}

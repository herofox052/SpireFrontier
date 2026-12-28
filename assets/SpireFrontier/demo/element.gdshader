shader_type canvas_item;

// Native intent frames share an atlas, so UV.x is not the icon's x coordinate.
// Use the sprite's local space to keep the colour boundaries fixed as it bobs.
uniform vec4 tone_a : source_color;
uniform vec4 tone_b : source_color;
uniform vec4 tone_c : source_color;
uniform int channels = 1;
varying float across;

void vertex() {
	across = VERTEX.x;
}

void fragment() {
	vec4 s = texture(TEXTURE, UV);
	float l = dot(s.rgb, vec3(.52, .34, .14));
	vec3 tone = tone_a.rgb;
	if (channels == 2) {
		tone = mix(tone, tone_b.rgb, smoothstep(-1., 1., across));
	} else if (channels == 3) {
		tone = mix(tone, tone_b.rgb, smoothstep(-8., -6., across));
		tone = mix(tone, tone_c.rgb, smoothstep(6., 8., across));
	}
	vec3 c = mix(tone * .19, tone, smoothstep(.075, .55, l));
	c = mix(c, vec3(1., 1., .92), .78 * smoothstep(.63, .97, l));
	COLOR = vec4(c, COLOR.a);
}

shader_type canvas_item;
render_mode unshaded;

// Reveal the ink at charted sites only. Local coordinates keep the illustration
// anchored while panning, and discovering more terrain never rescales it.
uniform vec2 span;
uniform vec2 tile;
uniform float columns = 4.0;
uniform int count;
uniform vec2 spots[32];
uniform float opacity = 0.56;

void fragment() {
	vec2 pixel = UV*span;
	vec2 d = (pixel-spots[0])/vec2(194.0,140.0);
	float nearest = dot(d,d);
	for(int k=1; k<count; k++){
		d=(pixel-spots[k])/vec2(194.0,140.0);
		nearest = min(nearest,dot(d,d));
	}
	vec2 uv=(tile+clamp(UV,vec2(0.008),vec2(0.992)))/vec2(columns,2.0);
	vec3 color=texture(TEXTURE,uv).rgb;
	float ink = smoothstep(0.025,0.36,length(max(vec3(.97,.85,.69)-color,vec3(0.))));
	vec2 edge = min(UV,1.0-UV);
	float fade=smoothstep(.006,.10,min(edge.x,edge.y));
	float mask=1.0-smoothstep(.21,1.0,nearest);
	COLOR=vec4(color,opacity*ink*fade*mask);
}

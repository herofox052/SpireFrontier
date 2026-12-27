shader_type canvas_item;
render_mode unshaded;

uniform vec2 grid;
uniform bool harbor = false;
uniform vec2 tile;
uniform sampler2D paving : source_color, filter_linear, repeat_disable;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Cover the viewport, accounting for the *displayed* combat container.
	// Forest paintings have feathered parchment edges; inset those more.
	vec2 px = fwidth(UV);
	float aspect = px.y / max(px.x, 0.000001);
	float source = (TEXTURE_PIXEL_SIZE.y * grid.y) / (TEXTURE_PIXEL_SIZE.x * grid.x);
	vec2 crop = min(vec2(1.0), vec2(aspect / source, source / aspect));
	crop *= grid.x > 3.5 ? 0.79 : 0.982;
	vec2 uv = (tile + vec2(0.5, 0.445) + (UV - vec2(0.5, 0.27)) * crop) / grid;
	uv = min(uv, (tile + 0.99) / grid);
	vec3 ink = texture(TEXTURE, uv).rgb;
	vec3 floor_color = texture(paving, vec2(UV.x, 0.731 + (UV.y - 0.455) * 0.49)).rgb;
	// Let water from the harbor painting reflect between dark, wet stones.
	if (harbor) {
		float luma = dot(floor_color, vec3(0.299, 0.587, 0.114));
		float ripple = sin(UV.y*261.0 + UV.x*10.0) * 0.006;
		vec2 surface = vec2(UV.x + ripple, 0.86 - UV.y + ripple);
		vec2 mirror_uv = (tile + vec2(0.5, 0.445) + (surface - vec2(0.5, 0.27)) * crop) / grid;
		vec3 reflected = texture(TEXTURE, clamp(mirror_uv, (tile + 0.02)/grid, (tile + 0.98)/grid)).rgb;
		vec3 rock = mix(luma * vec3(0.59, 1.07, 1.19), floor_color, 0.18);
		floor_color = rock + reflected * smoothstep(0.08, 0.4, luma) * 0.28;
	}
	float ground = smoothstep(harbor ? 0.418 : 0.455, 0.50, UV.y + 0.022 * floor_color.r);
	ink = mix(ink, floor_color * (0.82 + 0.42 * ink), ground);
	// Suppress bright detail behind intent icons, health bars and the hand.
	vec2 d = (UV - vec2(0.5, 0.29)) * vec2(1.35, 1.05);
	float shade = 0.76 - 0.38 * smoothstep(0.48, 0.94, UV.y)
	                  - 0.23 * smoothstep(0.12, 0.78, dot(d,d));
	COLOR = vec4(mix(vec3(0.035, 0.059, 0.095), ink, shade), 1.0) * tint;
}

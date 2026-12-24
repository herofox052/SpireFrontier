shader_type canvas_item;
render_mode unshaded;

// The atlas passes full-sheet UVs. Fade the edges of just this painting,
// with a little uneven dry brush breaking up the outline.
void fragment() {
	vec2 p = fract(UV * vec2(3., 2.)) * 2. - 1.;
	vec2 q = p * p;
	float edge = sqrt(sqrt(dot(q,q)));
	float ripple = .016 * sin(17.*p.x + 6.*sin(p.y*8.)) + .012 * sin(dot(p,vec2(47.,83.)));
	float wash = smoothstep(.69, .97, edge + ripple);
	COLOR.rgb *= 1. - .32 * wash;
	COLOR.a *= (1. - wash) * (1. - smoothstep(.93,.97,edge));
}

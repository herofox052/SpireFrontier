shader_type canvas_item;
render_mode unshaded;
uniform sampler2D clouds : repeat_enable, filter_linear;
uniform vec2 location;
uniform vec2 camera;
uniform float zoom = 1.0;
uniform vec2 unit_size = vec2(176.,112.);
uniform float radius = 2.0;

void fragment(){
	vec2 world = (UV * vec2(1440.,660.) - vec2(720.,330.))/zoom + camera;
	vec2 d = (world - location)/unit_size;
	float distance_hex = max(abs(d.y),abs(d.x)+abs(d.y)*0.5);
	vec2 flow = world / vec2(780.,590.);
	float a = texture(clouds, flow + vec2(TIME*0.010,-TIME*0.009)).r;
	float b = texture(clouds, flow*2.75 - vec2(TIME*0.016,TIME*0.012)).r;
	float vapor = a*0.67+b*0.33;
	float rim = distance_hex + (vapor-.5)*.74;
	float density = smoothstep(radius-0.05,radius+1.03,rim);
	vec3 mist = mix(vec3(.035,.075,.115),vec3(.25,.335,.39),vapor);
	mist += (1.-smoothstep(radius+.15,radius+1.62,rim))*vec3(.16,.18,.18);
	COLOR = vec4(mist,density*.97);
}

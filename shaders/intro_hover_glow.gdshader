shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float time = 0.0;
uniform bool column = false;
uniform bool reactor = false;

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float pulse = 0.93 + 0.07 * sin(time * 13.0);
	float light;
	float core;
	if (column) {
		float depth = UV.y;
		float width = mix(0.86, 0.32, depth);
		float side = 1.0 - smoothstep(width * 0.12, width, abs(centered.x));
		float fade = (1.0 - smoothstep(0.15, 1.0, depth)) * smoothstep(0.0, 0.12, depth);
		light = side * fade * 0.60;
		core = side * (1.0 - smoothstep(0.0, 0.42, depth)) * smoothstep(0.0, 0.08, depth);
	} else if (reactor) {
		// The thin dark oval on the hull is lit across its entire width.
		float radius = length(centered);
		light = 1.0 - smoothstep(0.78, 1.0, radius);
		core = 1.0 - smoothstep(0.52, 0.97, radius);
	} else {
		float radius = length(centered);
		light = 1.0 - smoothstep(0.10, 0.98, radius);
		core = 1.0 - smoothstep(0.22, 0.57, radius);
	}
	vec3 blue = vec3(0.26, 0.69, 1.0);
	vec3 white = vec3(0.98, 1.0, 1.0);
	COLOR = vec4(mix(blue, white, core), strength * pulse * max(light * 0.82, core));
}

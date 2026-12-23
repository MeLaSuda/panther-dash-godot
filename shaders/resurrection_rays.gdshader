shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float power : hint_range(0.0, 1.0) = 0.0;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform float age = 0.0;
uniform bool surface_burst = false;

void fragment() {
	float t = UV.y / max(reveal, 0.001);
	float x = (UV.x - 0.5) * 2.0;
	float envelope = smoothstep(0.0, 0.045, t) * (1.0 - smoothstep(0.38, 1.0, t));
	float width = mix(0.10, 0.76, pow(clamp(t, 0.0, 1.0), 0.72));
	width *= 0.94 + 0.06 * sin(age * 11.0 + t * 9.0);
	float veil = (1.0 - smoothstep(0.0, width, abs(x))) * envelope;
	float light = veil * 0.36;
	float white = (1.0 - smoothstep(0.0, width * 0.30, abs(x))) * envelope * 0.32;
	for (int i = 0; i < 9; i++) {
		float seed = float(i);
		float side = (seed - 4.0) / 4.0;
		float terminal = 0.64 + 0.30 * (0.5 + 0.5 * sin(seed * 2.37 + age * 2.8));
		float along = clamp(t / terminal, 0.0, 1.0);
		float taper = pow(max(1.0 - along, 0.0), 0.65);
		float curve = sin(along * 2.8 + age * 3.8 + seed) * along * 0.09;
		float center = side * mix(0.035, 0.62, along) + curve;
		float ray_width = mix(0.06, 0.012, along) * taper;
		float edge = 1.0 - smoothstep(0.0, max(0.001, ray_width), abs(x - center));
		float shimmer = 0.72 + 0.28 * sin(age * 13.0 + seed * 2.7 + along * 9.0);
		float ray = edge * taper * shimmer * smoothstep(0.0, 0.05, along);
		light += ray * 0.38;
		white += ray * 0.14;
	}
	float pulse = 0.93 + 0.07 * sin(age * 17.0);
	vec3 teal = surface_burst ? vec3(0.43, 0.93, 0.84) : vec3(0.22, 0.94, 0.64);
	vec3 ivory = vec3(0.97, 1.0, 0.91);
	COLOR = vec4(mix(teal, ivory, clamp(white, 0.0, 1.0)), clamp((light + white) * power * pulse, 0.0, 1.0));
}

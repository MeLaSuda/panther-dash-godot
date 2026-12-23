shader_type canvas_item;

uniform float density = 0.0;
uniform float drift = 0.0;

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
void fragment() {
	vec2 p = vec2(UV.x * 5.0 + drift, UV.y * 6.0);
	float n = noise2(p) * 0.7 + noise2(p * 2.1 + vec2(2.0, 0.0)) * 0.3;
	float band = smoothstep(0.04, 0.30, UV.y) * (1.0 - smoothstep(0.65, 1.0, UV.y));
	COLOR = vec4(vec3(0.52, 0.57, 0.62), density * band * smoothstep(0.15, 0.82, n) * 0.43);
}

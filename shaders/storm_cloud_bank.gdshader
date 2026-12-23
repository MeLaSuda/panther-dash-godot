shader_type canvas_item;
render_mode unshaded;

uniform float storm = 0.0;
uniform float drift = 0.0;
uniform bool foreground = false;
varying vec2 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float noise2(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = fract(point);
	blend = blend * blend * (3.0 - 2.0 * blend);
	float a = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(cell + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(cell + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(cell + vec2(1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, blend.x), mix(c, d, blend.x), blend.y);
}

float billows(vec2 point) {
	return noise2(point) * 0.57 + noise2(point * 2.05) * 0.27 +
		noise2(point * 4.1 + vec2(8.5, 3.2)) * 0.11 + noise2(point * 8.2) * 0.05;
}

void fragment() {
	float altitude = -world_point.y;
	vec2 p = vec2((world_point.x - drift) / 255.0, world_point.y / 145.0);
	float height_variation = noise2(vec2(p.x * 0.62, 1.4)) * 100.0 - 50.0;
	float bank_base = mix(650.0, 170.0, storm);
	float bank = smoothstep(bank_base - 60.0, bank_base + 160.0, altitude + height_variation);
	float n = billows(p + (foreground ? vec2(13.7, 0.8) : vec2(0.0)));
	float cloud = smoothstep(0.20, 0.73, n);
	vec3 storm_dark = vec3(0.23, 0.28, 0.35);
	vec3 storm_light = vec3(0.65, 0.70, 0.75);
	vec3 fair_dark = vec3(0.55, 0.68, 0.76);
	vec3 fair_light = vec3(0.87, 0.91, 0.93);
	vec3 tint = mix(mix(fair_dark, fair_light, cloud), mix(storm_dark, storm_light, cloud), storm);
	float alpha;
	if (foreground) {
		float low_mist = storm * 0.28 * smoothstep(28.0, 150.0, altitude);
		alpha = max(low_mist * cloud, bank * (0.32 + 0.65 * cloud));
	} else {
		// In a storm the entire sky is covered; the texture supplies multiple
		// overlapping cloud depths instead of leaving clear sky between clouds.
		alpha = max(storm * 0.98, bank * (0.62 + 0.37 * cloud));
	}
	COLOR = vec4(tint, alpha);
}

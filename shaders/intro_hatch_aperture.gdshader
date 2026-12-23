shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec2 contour[10];
varying vec2 aperture_position;

void vertex() {
	aperture_position = VERTEX;
}

void fragment() {
	float distance_to_edge = 10000.0;
	bool inside = false;
	for (int i = 0; i < 10; i++) {
		vec2 a = contour[i];
		vec2 b = contour[(i + 1) % 10];
		vec2 segment = b - a;
		vec2 from_a = aperture_position - a;
		float t = clamp(dot(from_a, segment) / max(dot(segment, segment), 0.0001), 0.0, 1.0);
		distance_to_edge = min(distance_to_edge, length(from_a - segment * t));
		if ((a.y > aperture_position.y) != (b.y > aperture_position.y)) {
			float cross_x = a.x + (aperture_position.y - a.y) * segment.x / segment.y;
			if (aperture_position.x < cross_x) {
				inside = !inside;
			}
		}
	}
	float signed_distance = inside ? distance_to_edge : -distance_to_edge;
	float halo = smoothstep(-20.0, 12.0, signed_distance);
	float core = smoothstep(0.0, 17.0, signed_distance);
	vec3 tint = mix(vec3(0.43, 0.78, 1.0), vec3(1.0, 0.99, 0.94), core);
	COLOR = vec4(tint * mix(0.82, 1.38, core), halo * COLOR.a);
}

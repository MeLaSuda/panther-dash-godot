shader_type canvas_item;
render_mode unshaded;

uniform vec2 contour[10];

void fragment() {
	bool inside = false;
	float lower_edge = 0.0;
	for (int i = 0; i < 10; i++) {
		vec2 a = contour[i];
		vec2 b = contour[(i + 1) % 10];
		if ((a.y > UV.y) != (b.y > UV.y)) {
			float cross_x = a.x + (UV.y - a.y) * (b.x - a.x) / (b.y - a.y);
			if (UV.x < cross_x) {
				inside = !inside;
			}
		}
		if ((a.x > UV.x) != (b.x > UV.x)) {
			float cross_y = a.y + (UV.x - a.x) * (b.y - a.y) / (b.x - a.x);
			lower_edge = max(lower_edge, cross_y);
		}
	}
	// The ascent only dissolves inside the door. The rope and the alien
	// below the sill are outside this light and remain entirely visible.
	float fade = smoothstep(0.0, 0.40, lower_edge - UV.y);
	COLOR = vec4(vec3(0.98, 1.0, 1.0), inside ? fade * COLOR.a : 0.0);
}

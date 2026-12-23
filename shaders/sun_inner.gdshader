shader_type canvas_item;

// Overlay the independently turning central glyph inside the solid sun disc.
void fragment() {
	if (distance(UV, vec2(0.5)) > 0.194) {
		discard;
	}
}

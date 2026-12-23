shader_type canvas_item;
#include "res://shaders/gameplay_pixel_grid.gdshaderinc"

void vertex() {
	pixel_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	pixel_modulate = COLOR;
}

// Only the woven front lip and side wall occlude the alien's reaching hands.
void fragment() {
	vec2 uv = gameplay_pixel_uv(UV);
	float side = abs(uv.x * 2.0 - 1.0);
	float rim_y = mix(0.55, 0.32, side * side);
	if (uv.y < rim_y) {
		discard;
	}
	COLOR = gameplay_pixel_sample(TEXTURE, UV) * pixel_modulate;
}

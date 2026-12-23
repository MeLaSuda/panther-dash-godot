shader_type canvas_item;
render_mode blend_add;
#include "res://shaders/gameplay_pixel_grid.gdshaderinc"

void vertex() {
	pixel_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	pixel_modulate = COLOR;
}

void fragment() {
	COLOR = gameplay_pixel_sample(TEXTURE, UV) * pixel_modulate;
}

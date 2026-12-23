shader_type canvas_item;
#include "res://shaders/gameplay_pixel_grid.gdshaderinc"

// Opaque characters have crisp silhouettes. Transparent effects use the same grid
// without altering their intentionally translucent pixels.
uniform bool solid_sprite = false;

void vertex() {
	pixel_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	pixel_modulate = COLOR;
}

void fragment() {
	vec4 sampled = gameplay_pixel_sample(TEXTURE, UV);
	if (solid_sprite) {
		sampled.a = step(0.5, sampled.a);
	}
	COLOR = sampled * pixel_modulate;
}

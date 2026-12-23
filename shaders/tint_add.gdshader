// Recolours a glow texture to a single colour (like SpriteKit's colorBlendFactor = 1) and adds it to what's behind.
shader_type canvas_item;
render_mode blend_add;
#include "res://shaders/gameplay_pixel_grid.gdshaderinc"

uniform bool pixel_grid = false;

void vertex() {
	pixel_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	pixel_modulate = COLOR;
}

uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec4 t = pixel_grid ? gameplay_pixel_sample(TEXTURE, UV) : texture(TEXTURE, UV);
	float lum = max(t.r, max(t.g, t.b));
	COLOR = vec4(tint.rgb * lum, t.a * t.a * tint.a * pixel_modulate.a);
}

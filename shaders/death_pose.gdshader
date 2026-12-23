shader_type canvas_item;
#include "res://shaders/gameplay_pixel_grid.gdshaderinc"

uniform float flash_amount = 0.0;
uniform bool clip_to_ground = false;
uniform bool clip_to_ceiling = false;
uniform float ground_y = 0.0;
varying float world_y;

void vertex() {
	pixel_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	pixel_modulate = COLOR;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	if ((clip_to_ground && world_y > ground_y) || (clip_to_ceiling && world_y < ground_y)) {
		discard;
	}
	COLOR = gameplay_pixel_sample(TEXTURE, UV) * pixel_modulate;
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash_amount);
}

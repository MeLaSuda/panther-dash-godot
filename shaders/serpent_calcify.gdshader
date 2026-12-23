shader_type canvas_item;
#include "res://shaders/gameplay_pixel_grid.gdshaderinc"
uniform float progress = 0.0;

void vertex() {
	pixel_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	pixel_modulate = COLOR;
}

void fragment() {
	vec4 sampled = gameplay_pixel_sample(TEXTURE, UV);
	sampled.a = step(0.5, sampled.a);
	vec4 body = sampled * pixel_modulate;
	float luma = dot(body.rgb, vec3(0.30, 0.59, 0.11));
	vec3 bone = mix(vec3(0.28, 0.25, 0.20), vec3(0.95, 0.89, 0.73), luma);
	COLOR = vec4(mix(body.rgb, bone, progress), body.a);
}

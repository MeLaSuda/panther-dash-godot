shader_type canvas_item;
#include "res://shaders/gameplay_pixel_grid.gdshaderinc"

void vertex() {
	pixel_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	pixel_modulate = COLOR;
}
void fragment() {
	vec2 p = gameplay_pixel_uv(UV) - vec2(0.5);
	float r = length(p);
	float wav = sin(atan(p.y,p.x)*6.0 + TIME*19.0)*0.035;
	float a = 1.0 - smoothstep(0.39,0.49,r+wav);
	vec3 c = mix(vec3(0.10,0.52,1.0), vec3(0.95,1.0,1.0), 1.0-smoothstep(0.14,0.38,r));
	COLOR = vec4(c, a * pixel_modulate.a);
}

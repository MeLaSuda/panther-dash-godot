shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/gameplay_pixel_grid.gdshaderinc"

uniform float soul_level : hint_range(0.0, 1.0) = 1.0;
uniform bool clip_to_ceiling = false;
uniform float ceiling_y = 0.0;

void vertex() {
	pixel_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	pixel_modulate = COLOR;
}

float silhouette_alpha(sampler2D source_texture, vec2 uv) {
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return 0.0;
	}
	return texture(source_texture, uv).a;
}

void fragment() {
	if (clip_to_ceiling && pixel_world.y < ceiling_y) {
		discard;
	}
	vec2 uv = gameplay_pixel_uv(UV);
	vec4 source = texture(TEXTURE, uv);
	vec2 pixel = TEXTURE_PIXEL_SIZE;
	float left = silhouette_alpha(TEXTURE, uv - vec2(pixel.x, 0.0));
	float right = silhouette_alpha(TEXTURE, uv + vec2(pixel.x, 0.0));
	float top = silhouette_alpha(TEXTURE, uv - vec2(0.0, pixel.y));
	float bottom = silhouette_alpha(TEXTURE, uv + vec2(0.0, pixel.y));
	float adjacent_min = min(min(left, right), min(top, bottom));
	float adjacent_max = max(max(left, right), max(top, bottom));
	float edge = max(source.a - adjacent_min, 0.0);
	float aura = max(adjacent_max - source.a, 0.0);
	float luminance = dot(source.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 muted_blue = mix(vec3(0.08, 0.34, 0.61), vec3(0.47, 0.85, 1.0), luminance);
	vec3 electric_blue = mix(vec3(0.10, 0.64, 1.0), vec3(0.50, 0.98, 1.0), luminance);
	float charge = pow(soul_level, 1.8);
	vec3 blue = mix(muted_blue, electric_blue, charge);
	vec3 edge_blue = mix(vec3(0.60, 0.91, 1.0), vec3(0.54, 0.97, 1.0), charge);
	vec3 hue = mix(blue, edge_blue, max(edge, aura));
	float body_opacity = mix(0.04, 0.96, pow(soul_level, 1.35));
	float edge_opacity = mix(0.20, 1.0, pow(soul_level, 0.9));
	float aura_opacity = mix(0.30, 0.72, charge);
	float alpha = max(source.a * body_opacity, max(edge * edge_opacity, aura * edge_opacity * aura_opacity));
	COLOR = vec4(hue, alpha * pixel_modulate.a);
}

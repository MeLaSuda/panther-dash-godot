shader_type canvas_item;
#include "res://shaders/gameplay_pixel_grid.gdshaderinc"

uniform float veil : hint_range(0.0, 1.0) = 0.0;
uniform float backlight : hint_range(0.0, 1.0) = 0.0;

uniform bool clip_at_hatch = false;
uniform bool hatch_only = false;
uniform bool basket_occlusion = false;
uniform vec2 basket_center;
uniform float basket_half_width;
uniform vec2 hatch_contour[10];

bool inside_hatch(vec2 point) {
	bool inside = false;
	for (int i = 0; i < 10; i++) {
		vec2 a = hatch_contour[i];
		vec2 b = hatch_contour[(i + 1) % 10];
		if ((a.y > point.y) != (b.y > point.y)) {
			float cross_x = a.x + (point.y - a.y) * (b.x - a.x) / (b.y - a.y);
			if (point.x < cross_x) {
				inside = !inside;
			}
		}
	}
	return inside;
}

void vertex() {
	pixel_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	pixel_modulate = COLOR;
}

float edge_at(sampler2D sprite_texture, vec2 uv, vec2 radius) {
	float inside = 1.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.785398;
		vec2 point = uv + vec2(cos(angle), sin(angle)) * radius;
		float alpha = texture(sprite_texture, clamp(point, vec2(0.0), vec2(1.0))).a;
		inside = min(inside, alpha);
	}
	return 1.0 - inside;
}

void fragment() {
	// No pixel from the combined pickup cel may protrude below the fixed
	// basket base. The actor's feet to the right of the basket remain intact.
	if (basket_occlusion && abs(pixel_world.x - basket_center.x) < basket_half_width && pixel_world.y > basket_center.y - 11.0) {
		discard;
	}
	if (clip_at_hatch) {
		vec2 bottom_left = hatch_contour[7];
		vec2 bottom_right = hatch_contour[5];
		float along = clamp((pixel_world.x - bottom_left.x) / (bottom_right.x - bottom_left.x), 0.0, 1.0);
		float bottom = mix(bottom_left.y, bottom_right.y, along);
		if ((hatch_only || pixel_world.y < bottom) && !inside_hatch(pixel_world)) {
			discard;
		}
	}
	vec2 uv = gameplay_pixel_uv(UV);
	vec4 actor = gameplay_pixel_sample(TEXTURE, UV);
	vec3 base = actor.rgb * pixel_modulate.rgb;
	vec3 pale = vec3(0.88, 0.97, 1.0);
	// The hatch light fills inward from the silhouette's edges.
	float halo = edge_at(TEXTURE, uv, TEXTURE_PIXEL_SIZE * mix(1.0, 32.0, veil));
	float white = smoothstep(0.05, 0.95, halo) * veil;
	// On the stairs the body stays coloured, with only a narrow lit edge.
	float rim = edge_at(TEXTURE, uv, TEXTURE_PIXEL_SIZE * 1.7) * backlight * 0.65;
	vec3 lit = mix(base * (1.0 - backlight * 0.24), pale, max(white, rim));
	COLOR = vec4(lit, step(0.5, actor.a) * pixel_modulate.a);
}

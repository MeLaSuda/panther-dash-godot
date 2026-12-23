// Option A: one displayed sprite pixel spans one game-world unit, regardless
// of source resolution, animation scaling, rotation, or camera zoom. The grid
// includes each sprite’s world translation so adjacent sprites share its origin.
const float GAMEPLAY_PIXEL_SIZE = 1.0;
varying vec2 pixel_world;
varying vec4 pixel_modulate;

vec2 gameplay_pixel_uv(vec2 uv) {
	vec2 snapped = (floor(pixel_world / GAMEPLAY_PIXEL_SIZE) + vec2(0.5)) * GAMEPLAY_PIXEL_SIZE;
	vec2 dx = dFdx(pixel_world);
	vec2 dy = dFdy(pixel_world);
	vec2 uv_dx = dFdx(uv);
	vec2 uv_dy = dFdy(uv);
	float det = dx.x * dy.y - dx.y * dy.x;
	if (abs(det) < 0.000001) {
		return uv;
	}
	vec2 delta = snapped - pixel_world;
	vec2 screen_delta = vec2(dy.y * delta.x - dy.x * delta.y, -dx.y * delta.x + dx.x * delta.y) / det;
	return uv + uv_dx * screen_delta.x + uv_dy * screen_delta.y;
}

vec4 gameplay_pixel_sample(sampler2D source, vec2 uv) {
	vec2 snapped_uv = gameplay_pixel_uv(uv);
	if (any(lessThan(snapped_uv, vec2(0.0))) || any(greaterThan(snapped_uv, vec2(1.0)))) {
		return vec4(0.0);
	}
	return texture(source, snapped_uv);
}

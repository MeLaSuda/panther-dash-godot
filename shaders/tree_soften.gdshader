shader_type canvas_item;

uniform float softness = 1.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 step_size = TEXTURE_PIXEL_SIZE * softness;
	vec4 centre = texture(TEXTURE, UV);
	// Weight colours by coverage, so translucent foliage edges retain their hue.
	vec4 samples[4] = {
		texture(TEXTURE, UV + vec2(step_size.x, 0.0)),
		texture(TEXTURE, UV - vec2(step_size.x, 0.0)),
		texture(TEXTURE, UV + vec2(0.0, step_size.y)),
		texture(TEXTURE, UV - vec2(0.0, step_size.y))
	};
	vec3 rgb = centre.rgb * centre.a * 4.0;
	float alpha = centre.a * 4.0;
	for (int i = 0; i < 4; i++) {
		rgb += samples[i].rgb * samples[i].a;
		alpha += samples[i].a;
	}
	COLOR = vec4(rgb / max(alpha, 0.001), alpha / 8.0) * tint;
}

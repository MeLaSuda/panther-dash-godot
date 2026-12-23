shader_type canvas_item;

uniform vec3 ambient = vec3(0.4, 0.36, 0.32);
uniform float light_strength = 1.0;
uniform float outline_softening = 0.0;
uniform vec4 fire_sources[8];
varying vec2 world_pos;
varying vec4 sprite_tint;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	sprite_tint = COLOR;
}

void fragment() {
	vec4 stone = texture(TEXTURE, UV);
	if (stone.a < 0.001) {
		discard;
	}
	float fire_light = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 source = fire_sources[i];
		if (source.z > 0.01) {
			vec2 delta = (world_pos - source.xy) * vec2(1.0, 0.85);
			float falloff = 1.0 - smoothstep(0.0, source.w, length(delta));
			fire_light += source.z * falloff * falloff;
		}
	}
	vec3 warm = vec3(2.4, 1.25, 0.40) * fire_light * light_strength;
	// Warm dark-brown linework keeps the drawn contours without the heavy black borders.
	float brightness = dot(stone.rgb, vec3(0.299, 0.587, 0.114));
	float soften = (1.0 - smoothstep(0.08, 0.30, brightness)) * outline_softening;
	vec3 toned = mix(stone.rgb, max(stone.rgb, vec3(0.27, 0.20, 0.15)), soften);
	COLOR = vec4(toned * (ambient + warm), stone.a) * sprite_tint;
}

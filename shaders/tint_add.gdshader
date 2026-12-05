// Recolours a glow texture to a single colour (like SpriteKit's colorBlendFactor = 1) and adds it to what's behind.
shader_type canvas_item;
render_mode blend_add;

uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float lum = max(t.r, max(t.g, t.b));
	COLOR = vec4(tint.rgb * lum, t.a * tint.a) * vec4(1.0, 1.0, 1.0, COLOR.a);
}

shader_type canvas_item;

uniform vec4 cloth_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.0;
uniform float skin_soften : hint_range(0.0, 1.0) = 0.42;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 rgb = tex.rgb;
	float maxc = max(rgb.r, max(rgb.g, rgb.b));
	float minc = min(rgb.r, min(rgb.g, rgb.b));
	float sat = maxc - minc;
	float lum = dot(rgb, vec3(0.299, 0.587, 0.114));

	// 1) Detect cream-white jalabiya & turban (bright & low-to-medium saturation)
	float is_cloth = smoothstep(0.56, 0.74, lum) * (1.0 - smoothstep(0.18, 0.34, sat));

	// 2) Detect warm brown skin (medium luminance, reddish-brown hue: r > g > b)
	float is_skin = smoothstep(0.16, 0.28, lum) * (1.0 - smoothstep(0.52, 0.66, lum))
		* smoothstep(0.06, 0.16, rgb.r - rgb.b) * (1.0 - is_cloth);

	// Soften skin contrast & slight saturation so face looks warm and natural!
	vec3 soft_skin = mix(vec3(lum), rgb, 0.78);
	soft_skin = mix(soft_skin, vec3(0.56, 0.37, 0.24), 0.18);
	rgb = mix(rgb, soft_skin, is_skin * skin_soften);

	// Rich, unmistakable cloth recoloring while preserving folds & cartoon shading!
	vec3 recolored = mix(rgb * cloth_tint.rgb, cloth_tint.rgb * (0.45 + 0.65 * lum), 0.55);
	rgb = mix(rgb, recolored, is_cloth * tint_strength);

	COLOR = vec4(rgb, tex.a) * COLOR;
}

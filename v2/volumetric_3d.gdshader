shader_type canvas_item;

uniform vec2 light_dir = vec2(-0.6, -0.8);
uniform vec4 light_color : source_color = vec4(1.0, 0.94, 0.80, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.16, 0.14, 0.26, 1.0);
uniform float relief_strength : hint_range(0.0, 2.0) = 0.72;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.34;
uniform float skin_soften : hint_range(0.0, 1.0) = 0.36;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.02) {
		discard;
	}
	vec3 rgb = tex.rgb;
	float lum = dot(rgb, vec3(0.299, 0.587, 0.114));

	// Optional gentle skin contrast softening (for hero)
	if (skin_soften > 0.01) {
		float maxc = max(rgb.r, max(rgb.g, rgb.b));
		float minc = min(rgb.r, min(rgb.g, rgb.b));
		float sat = maxc - minc;
		float is_cloth = smoothstep(0.58, 0.75, lum) * (1.0 - smoothstep(0.18, 0.34, sat));
		float is_skin = smoothstep(0.16, 0.28, lum) * (1.0 - smoothstep(0.52, 0.66, lum))
			* smoothstep(0.06, 0.16, rgb.r - rgb.b) * (1.0 - is_cloth);
		vec3 soft_skin = mix(vec3(lum), rgb, 0.80);
		soft_skin = mix(soft_skin, vec3(0.56, 0.37, 0.24), 0.14);
		rgb = mix(rgb, soft_skin, is_skin * skin_soften);
	}

	// Real-time 3D Volumetric Relief Normal Estimation (Sobel gradient + alpha edge bevel)
	vec2 px = TEXTURE_PIXEL_SIZE * 2.2;
	vec4 tL = texture(TEXTURE, UV - vec2(px.x, 0.0));
	vec4 tR = texture(TEXTURE, UV + vec2(px.x, 0.0));
	vec4 tU = texture(TEXTURE, UV - vec2(0.0, px.y));
	vec4 tD = texture(TEXTURE, UV + vec2(0.0, px.y));

	float hL = dot(tL.rgb, vec3(0.3, 0.59, 0.11)) * tL.a;
	float hR = dot(tR.rgb, vec3(0.3, 0.59, 0.11)) * tR.a;
	float hU = dot(tU.rgb, vec3(0.3, 0.59, 0.11)) * tU.a;
	float hD = dot(tD.rgb, vec3(0.3, 0.59, 0.11)) * tD.a;

	// Combine interior relief with silhouette curvature for sculpted 3D volume!
	vec3 normal = normalize(vec3((hL - hR) * 2.4 * relief_strength, (hU - hD) * 2.4 * relief_strength, 1.0));
	vec3 L = normalize(vec3(light_dir.x, light_dir.y, 0.82));
	float ndotl = clamp(dot(normal, L), 0.0, 1.0);

	// Ambient occlusion / underside shadow + directional key light
	vec3 lit = mix(rgb * shadow_tint.rgb * 1.45, rgb * light_color.rgb * 1.10, smoothstep(0.15, 0.92, ndotl));

	// Subtle 3D specular rim light on the sun-facing edge of the silhouette
	float edge_alpha = 1.0 - min(min(tL.a, tR.a), min(tU.a, tD.a));
	float rim = edge_alpha * smoothstep(0.35, 0.95, ndotl) * rim_strength;
	lit += light_color.rgb * rim * 0.55;

	COLOR = vec4(lit, tex.a) * COLOR;
}

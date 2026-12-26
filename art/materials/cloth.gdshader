shader_type spatial;
render_mode cull_disabled;
uniform vec4 fabric : source_color = vec4(0.90,0.44,0.12,1.0);
uniform vec4 edge : source_color = vec4(1.0,0.85,0.43,1.0);
uniform float wind = 0.12;
void vertex() {
	float weight = UV.x * UV.x;
	VERTEX.z += weight * wind * (sin(TIME*3.2+VERTEX.x*4.1)+0.32*sin(TIME*6.7+VERTEX.y*6.0));
}
void fragment() {
	ALBEDO = fabric.rgb;
	ROUGHNESS = 0.82;
	float rim = pow(1.0-clamp(abs(dot(NORMAL,VIEW)),0.0,1.0),3.5);
	EMISSION = edge.rgb*rim*0.18;
}

shader_type spatial;
uniform sampler2D base_map : source_color, filter_linear_mipmap;
uniform sampler2D packed_orm : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform vec4 rim_color : source_color = vec4(1.0,0.79,0.43,1.0);
uniform float metal_weight = 0.0;
void fragment() {
	vec3 orm = texture(packed_orm, UV).rgb;
	ALBEDO = texture(base_map, UV).rgb;
	AO = orm.r;
	ROUGHNESS = max(orm.g,0.18);
	METALLIC = orm.b * metal_weight;
	NORMAL_MAP = texture(normal_map,UV).rgb;
	EMISSION = rim_color.rgb * 0.13 * pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
}

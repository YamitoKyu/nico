shader_type spatial;
render_mode cull_disabled, diffuse_lambert;

uniform vec4 base_color : source_color = vec4(0.24, 0.55, 0.16, 1.0);
uniform vec4 tip_color : source_color = vec4(0.62, 0.86, 0.34, 1.0);
uniform float sway_amount = 0.1;

varying float height_k;

void vertex() {
	float k = clamp(VERTEX.y * 5.0 + 0.35, 0.0, 1.0);
	height_k = k;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.75 + world.x * 1.4 + world.z * 0.85) * sway_amount * k;
	VERTEX.x += sway;
	VERTEX.z += cos(TIME * 1.35 + world.z * 1.2) * sway_amount * 0.45 * k;
}

void fragment() {
	ALBEDO = mix(base_color.rgb, tip_color.rgb, height_k);
	ROUGHNESS = 0.92;
	SPECULAR = 0.04;
}

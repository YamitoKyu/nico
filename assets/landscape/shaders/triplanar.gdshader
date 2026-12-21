shader_type spatial;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float uv_scale = 0.5;
uniform float roughness_amount = 0.9;

varying vec2 uv_x;
varying vec2 uv_y;
varying vec2 uv_z;
varying vec3 wnorm;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	uv_x = w.yz * uv_scale;
	uv_y = w.xz * uv_scale;
	uv_z = w.xy * uv_scale;
	wnorm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = abs(normalize(wnorm));
	n /= max(n.x + n.y + n.z, 0.001);
	vec3 cx = texture(albedo_tex, uv_x).rgb;
	vec3 cy = texture(albedo_tex, uv_y).rgb;
	vec3 cz = texture(albedo_tex, uv_z).rgb;
	ALBEDO = (cx * n.x + cy * n.y + cz * n.z) * tint.rgb;
	ROUGHNESS = roughness_amount;
	SPECULAR = 0.12;
}

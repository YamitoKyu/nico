shader_type spatial;
render_mode cull_disabled, diffuse_lambert;

uniform sampler2D leaf_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float uv_scale = 0.9;
uniform float sway_amount = 0.03;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = world.x * 0.75 + world.z * 0.55;
	float sway = sin(TIME * 1.2 + phase) * sway_amount;
	VERTEX.x += sway;
	VERTEX.z += cos(TIME * 0.95 + phase * 1.1) * sway_amount * 0.6;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = abs(normalize(wnorm));
	n /= max(n.x + n.y + n.z, 0.001);
	vec2 uvx = wpos.yz * uv_scale;
	vec2 uvy = wpos.xz * uv_scale;
	vec2 uvz = wpos.xy * uv_scale;
	vec3 cx = textureGrad(leaf_tex, uvx, dFdx(uvx), dFdy(uvx)).rgb;
	vec3 cy = textureGrad(leaf_tex, uvy, dFdx(uvy), dFdy(uvy)).rgb;
	vec3 cz = textureGrad(leaf_tex, uvz, dFdx(uvz), dFdy(uvz)).rgb;
	ALBEDO = (cx * n.x + cy * n.y + cz * n.z) * tint.rgb;
	ROUGHNESS = 0.74;
	SPECULAR = 0.1;
}

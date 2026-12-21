shader_type spatial;

// Sand on upward faces, layered rock on the cliff sides.
uniform sampler2D sand_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_nearest, repeat_enable;
uniform float uv_scale = 0.42;
uniform float rock_start = 0.45;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = abs(normalize(wnorm));
	float up = smoothstep(rock_start, rock_start + 0.28, n.y);
	vec2 uvy = wpos.xz * uv_scale;
	vec2 uvx = wpos.yz * uv_scale;
	vec2 uvz = wpos.xy * uv_scale * vec2(1.0, 0.65);
	vec3 sand = textureGrad(sand_tex, uvy, dFdx(uvy), dFdy(uvy)).rgb;
	vec3 rock_x = textureGrad(cliff_tex, uvx, dFdx(uvx), dFdy(uvx)).rgb;
	vec3 rock_z = textureGrad(cliff_tex, uvz, dFdx(uvz), dFdy(uvz)).rgb;
	float xz = max(n.x + n.z, 0.001);
	vec3 rock = (rock_x * n.x + rock_z * n.z) / xz;
	ALBEDO = mix(rock, sand, up);
	ROUGHNESS = mix(0.97, 0.86, up);
	SPECULAR = 0.16;
}

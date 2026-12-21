shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.04, 0.28, 0.48, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.16, 0.58, 0.66, 1.0);
uniform vec4 crest_color : source_color = vec4(0.78, 0.94, 0.9, 1.0);
uniform float alpha_amount = 0.84;
uniform float wave_height = 0.04;

varying vec3 wpos;

void vertex() {
	vec4 world = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float wave = sin(world.x * 0.52 + TIME * 0.8) * wave_height;
	wave += sin(world.z * 0.4 - TIME * 0.62 + world.x * 0.07) * wave_height * 0.75;
	VERTEX.y += wave;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz;
	float r1 = sin(uv.x * 1.6 + TIME * 0.9) * sin(uv.y * 1.35 - TIME * 0.7);
	float r2 = sin(uv.x * 0.55 - uv.y * 0.72 + TIME * 0.4);
	float n = clamp(r1 * 0.55 + r2 * 0.45, -1.0, 1.0);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, n * 0.5 + 0.5);
	float crest = smoothstep(0.58, 0.98, n);
	col = mix(col, crest_color.rgb, crest * 0.3);
	ALBEDO = col;
	ROUGHNESS = mix(0.42, 0.62, crest);
	SPECULAR = 0.22;
	ALPHA = alpha_amount;
}

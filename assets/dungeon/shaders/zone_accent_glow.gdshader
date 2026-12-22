shader_type spatial;
// Zone accent glow: bioluminescent moss (greenhouse), ember pipes (foundry), coolant tubes (cryo).
// Gentle organic pulse + fresnel rim + 3D value-noise variation. No textures needed (100% procedural).

uniform vec4 base_color : source_color = vec4(0.02, 0.05, 0.03, 1.0);
uniform vec4 accent_color : source_color = vec4(0.2, 1.0, 0.45, 1.0);
uniform float accent_energy : hint_range(0.0, 12.0) = 3.0;
uniform float pulse_speed : hint_range(0.0, 6.0) = 1.1;
uniform float pulse_amount : hint_range(0.0, 1.0) = 0.35;
uniform float noise_scale : hint_range(0.1, 12.0) = 2.5;
uniform float noise_strength : hint_range(0.0, 1.0) = 0.65;
uniform float fresnel_power : hint_range(0.5, 8.0) = 2.5;
uniform float fresnel_strength : hint_range(0.0, 4.0) = 0.6;

varying vec3 world_pos;

float hash13(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float value_noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
			mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n1 = value_noise(world_pos * noise_scale + vec3(0.0, TIME * 0.12, 0.0));
	float n2 = value_noise(world_pos * noise_scale * 2.3 - vec3(TIME * 0.08));
	float field = mix(1.0, n1 * 0.7 + n2 * 0.3, noise_strength);
	float phase = hash13(floor(world_pos * noise_scale * 0.5)) * 6.2831853;
	float pulse = (1.0 - pulse_amount) + pulse_amount * (0.5 + 0.5 * sin(TIME * pulse_speed + phase));
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), fresnel_power);
	ALBEDO = mix(base_color.rgb, accent_color.rgb, 0.3 * field);
	ROUGHNESS = 0.55;
	EMISSION = accent_color.rgb * accent_energy * (field * pulse + fres * fresnel_strength);
}

shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
// Shallow cistern water: two animated procedural ripple-normal layers, caustic shimmer,
// fresnel reflection + crisp specular, faint turquoise caustic emission. No textures needed.

uniform vec4 water_color : source_color = vec4(0.08, 0.36, 0.42, 0.72);
uniform vec4 caustic_color : source_color = vec4(0.2, 0.95, 0.85, 1.0);
uniform float ripple_scale : hint_range(0.2, 8.0) = 1.6;
uniform float ripple_speed : hint_range(0.0, 2.0) = 0.35;
uniform float ripple_strength : hint_range(0.0, 2.0) = 0.45;
uniform float caustic_scale : hint_range(0.2, 6.0) = 1.3;
uniform float caustic_energy : hint_range(0.0, 6.0) = 1.1;
uniform float fresnel_power : hint_range(0.5, 8.0) = 3.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
			mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

float height(vec2 p, float t) {
	float a = vnoise(p * ripple_scale + vec2(t, t * 0.6));
	float b = vnoise(p * ripple_scale * 2.1 - vec2(t * 0.8, t * 1.1));
	return a * 0.65 + b * 0.35;
}

// Classic iterated-sine caustic web, returns ~0..1 with thin bright lines.
float caustic(vec2 uv, float t) {
	vec2 p = mod(uv * 6.2831853, 6.2831853) - 250.0;
	vec2 i = p;
	float c = 1.0;
	float inten = 0.005;
	for (int n = 0; n < 4; n++) {
		float tt = t * (1.0 - (3.5 / float(n + 1)));
		i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + tt) / inten), p.y / (cos(i.y + tt) / inten)));
	}
	c /= 4.0;
	c = 1.17 - pow(c, 1.4);
	return clamp(pow(abs(c), 8.0), 0.0, 1.0);
}

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float t = TIME * ripple_speed;
	float e = 0.06;
	float h = height(p, t);
	float hx = height(p + vec2(e, 0.0), t);
	float hz = height(p + vec2(0.0, e), t);
	vec3 n = normalize(vec3((h - hx) * ripple_strength / e * 0.35, 1.0, (h - hz) * ripple_strength / e * 0.35));
	// World-space up-ish normal -> view space.
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), fresnel_power);
	float cau = caustic(p * caustic_scale * 0.25 + vec2(h * 0.15), TIME * 0.5);
	float pulse = 0.75 + 0.25 * sin(TIME * 0.9 + h * 6.0);

	ALBEDO = water_color.rgb + caustic_color.rgb * cau * 0.15;
	ALPHA = clamp(water_color.a + fres * 0.25, 0.0, 0.95);
	ROUGHNESS = 0.08;
	METALLIC = 0.15;
	SPECULAR = 0.9;
	EMISSION = caustic_color.rgb * caustic_energy * (cau * pulse + 0.08 * h + fres * 0.25);
}

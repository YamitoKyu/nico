shader_type spatial;
// Procedural glass: low roughness, Fresnel edge brightening (alpha rises at grazing angles), tint, and pane wear
// (condensation streaks + dirt blotches). Reused for greenhouse panes, stasis-pod cylinders and ice crystals.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(0.42, 0.85, 0.58, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.3;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.75;
uniform float fresnel_power : hint_range(0.5, 8.0) = 2.6;
uniform float roughness_base : hint_range(0.0, 1.0) = 0.06;
uniform float wear_amount : hint_range(0.0, 1.0) = 0.5;
uniform float wear_scale : hint_range(0.1, 10.0) = 1.6;
uniform float emission_edge : hint_range(0.0, 3.0) = 0.22;
uniform vec4 inner_tint : source_color = vec4(0.2, 0.6, 1.0, 1.0);
uniform float inner_glow : hint_range(0.0, 3.0) = 0.0;
uniform float refl_strength : hint_range(0.0, 2.0) = 1.0;

varying vec3 wpos;

float hash3(vec3 p) {
    p = fract(p * 0.3183099 + vec3(0.1));
    p *= 17.0;
    return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
    vec3 i = floor(x);
    vec3 f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    float a = mix(hash3(i), hash3(i + vec3(1.0, 0.0, 0.0)), f.x);
    float b = mix(hash3(i + vec3(0.0, 1.0, 0.0)), hash3(i + vec3(1.0, 1.0, 0.0)), f.x);
    float c = mix(hash3(i + vec3(0.0, 0.0, 1.0)), hash3(i + vec3(1.0, 0.0, 1.0)), f.x);
    float d = mix(hash3(i + vec3(0.0, 1.0, 1.0)), hash3(i + vec3(1.0, 1.0, 1.0)), f.x);
    return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

void vertex() {
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec3 n = normalize(NORMAL);
    float ndv = clamp(abs(dot(n, normalize(VIEW))), 0.0, 1.0);
    float fres = pow(1.0 - ndv, fresnel_power);
    float streak = vnoise(vec3((wpos.x + wpos.z) * wear_scale * 3.0, wpos.y * wear_scale * 0.5, 0.0));
    float blot = vnoise(wpos * wear_scale * 1.7);
    float wear = clamp((blot * 0.8 + streak * 0.5 - 0.5) * wear_amount * 2.2, 0.0, 1.0);
    float a = mix(base_alpha, edge_alpha, fres);
    a = clamp(a + wear * 0.2, 0.0, 0.96);
    // Faux environment reflection: sky gradient + soft window bands, strongest at grazing angles.
    vec3 rv = (INV_VIEW_MATRIX * vec4(reflect(-normalize(VIEW), n), 0.0)).xyz;
    float sky = smoothstep(-0.3, 0.9, rv.y);
    float band = smoothstep(0.82, 0.98, sin(rv.x * 5.0 + rv.z * 3.0 + 1.0) * 0.5 + 0.5);
    vec3 env = mix(tint.rgb * 0.12, tint.rgb * 0.9 + vec3(0.12), sky) + vec3(0.55, 0.65, 0.6) * band * 0.7;
    float refl = (0.05 + 0.95 * fres) * refl_strength;
    ALBEDO = mix(tint.rgb * 0.45, tint.rgb * 0.5 + vec3(0.06), wear);
    ROUGHNESS = clamp(roughness_base + wear * 0.5, 0.02, 1.0);
    METALLIC = 0.0;
    SPECULAR = 1.0;
    EMISSION = env * refl * (1.0 - wear * 0.6) + tint.rgb * fres * emission_edge + inner_tint.rgb * inner_glow * (0.35 + 0.65 * vnoise(wpos * 4.0)) * (1.0 - fres * 0.4);
    ALPHA = a;
}

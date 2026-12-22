shader_type spatial;
// Clean diagnostic display: faint grid, animated cyan bars, small graph strip, scan lines. Use on a QuadMesh.
render_mode unshaded, cull_disabled;

uniform vec4 col : source_color = vec4(0.2, 0.9, 1.0, 1.0);
uniform float seed = 0.0;
uniform float energy = 1.5;

void fragment() {
    vec2 uv = UV;
    float t = TIME * 0.6 + seed * 10.0;
    vec3 c = col.rgb * 0.07;
    vec2 g = abs(fract(uv * vec2(14.0, 8.0)) - 0.5);
    c += col.rgb * smoothstep(0.46, 0.5, max(g.x, g.y)) * 0.22;
    for (int i = 0; i < 5; i++) {
        float fi = float(i);
        float y0 = 0.16 + fi * 0.14;
        float w = 0.5 + 0.4 * sin(t * (0.7 + fi * 0.3) + fi * 2.1 + seed * 7.0);
        float row = step(abs(uv.y - y0), 0.03) * step(0.07, uv.x) * step(uv.x, 0.07 + w * 0.55);
        c += col.rgb * row * (0.7 + 0.3 * fi * 0.2);
    }
    float gx = step(0.76, uv.x) * step(uv.x, 0.94);
    float gh = 0.5 + 0.35 * sin(uv.x * 30.0 + t * 2.0 + seed * 5.0);
    c += col.rgb * gx * step(abs(uv.y - gh * 0.8 - 0.1), 0.025);
    c *= 0.82 + 0.18 * sin(uv.y * 170.0 - t * 5.0);
    float edge = smoothstep(0.0, 0.04, uv.x) * smoothstep(1.0, 0.96, uv.x) * smoothstep(0.0, 0.05, uv.y) * smoothstep(1.0, 0.95, uv.y);
    ALBEDO = c * energy * edge;
}

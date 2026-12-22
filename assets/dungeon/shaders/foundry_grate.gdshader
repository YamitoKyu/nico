shader_type spatial;
// Steel grating: longitudinal flat bars + thinner cross bars (alpha scissor), see-through to the ember pit below.
render_mode cull_disabled;

uniform vec4 steel : source_color = vec4(0.34, 0.34, 0.36, 1.0);
uniform float bar_density = 6.0;
uniform float cross_density = 3.0;
uniform float bar_width = 0.42;

varying vec3 wpos;

void vertex() {
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    float m = abs(fract(wpos.x * bar_density) - 0.5) * 2.0;
    float c = abs(fract(wpos.z * cross_density) - 0.5) * 2.0;
    float bar = step(m, bar_width);
    float cross_bar = step(c, bar_width * 0.55);
    float solid = max(bar, cross_bar);
    float wear = fract(sin(dot(floor(wpos.xz * 3.0), vec2(12.9898, 78.233))) * 43758.5453);
    ALBEDO = steel.rgb * (0.75 + 0.35 * wear);
    METALLIC = 0.35;
    ROUGHNESS = 0.55;
    ALPHA = solid;
    ALPHA_SCISSOR_THRESHOLD = 0.5;
}

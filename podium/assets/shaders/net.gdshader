shader_type spatial;
render_mode cull_disabled, shadows_disabled;
#include "surface_filter.gdshaderinc"
uniform vec2 size = vec2(9.0, 1.0);
uniform float cell = 0.1;
uniform float band = 0.07;
uniform float sag = 0.0;
uniform vec4 col : source_color = vec4(1.0);
uniform vec3 band_col : source_color = vec3(1.0);
uniform vec3 hit = vec3(0.0, 0.0, 0.0); // x, y (0..1), força
void vertex() {
	float mid = 1.0 - pow(abs(UV.x * 2.0 - 1.0), 2.0);
	VERTEX.y -= sag * mid * (1.0 - UV.y);
	float d = distance(UV * size, hit.xy * size);
	VERTEX.z += hit.z * exp(-d * d * 1.5);
}
void fragment() {
	vec2 p = UV * size;
	// Integrar cada família de fios de forma independente. Na vista
	// lateral a trama vertical pode ficar subpixel antes da horizontal.
	vec2 w = max(fwidth(p), vec2(0.00001));
	float vertical = seam_coverage(p.x, cell, 0.008, w.x);
	float horizontal = seam_coverage(p.y, cell, 0.008, w.y);
	float a = vertical + horizontal * (1.0 - vertical);
	float b = band > 0.0 ? 1.0 - smoothstep(band - 0.68 * w.y, band + 0.68 * w.y, p.y) : 0.0;
	ALBEDO = mix(col.rgb, band_col, b);
	ALPHA = max(a * col.a, b);
	ROUGHNESS = 0.9;
}

shader_type spatial;
render_mode cull_disabled, shadows_disabled;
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
	vec2 g = abs(fract(p / cell) - 0.5) * cell;
	vec2 w = fwidth(p);
	float t = 0.004;
	vec2 l = vec2(1.0) - smoothstep(vec2(t), vec2(t) + w, cell * 0.5 - g);
	float cover = clamp(t * 2.0 / cell, 0.0, 1.0) * 1.8;
	float a = mix(max(l.x, l.y), cover, clamp(max(w.x, w.y) / cell * 1.6, 0.0, 1.0));
	float b = step(p.y, band);
	ALBEDO = mix(col.rgb, band_col, b);
	ALPHA = max(a * col.a, b);
	ROUGHNESS = 0.9;
}

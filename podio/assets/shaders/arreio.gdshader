shader_type spatial;
// Manta e couro. UV.x: 0 manta, 1 couro, 2 metal, 3 vivo da manta.
render_mode cull_disabled;
uniform vec3 manta : source_color = vec3(1.0);
uniform vec3 vivo : source_color = vec3(0.8, 0.6, 0.2);
uniform vec3 couro : source_color = vec3(0.075, 0.040, 0.024);
varying vec3 op;
void vertex() { op = VERTEX; }
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5); }
void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float k = UV.x;
	float cloth = 1.0 - smoothstep(0.0, 0.4, k) + smoothstep(2.2, 2.8, k);
	ALBEDO = mix(manta, vivo, smoothstep(2.2, 2.8, k) + (1.0 - smoothstep(0.0, 0.05, k)) * 0.0);
	float metal = smoothstep(1.4, 1.6, k) * (1.0 - smoothstep(2.0, 2.2, k));
	ALBEDO = mix(couro * (0.9 + 0.2 * h2(floor(op.zy * 400.0))), ALBEDO, clamp(cloth, 0.0, 1.0));
	ALBEDO = mix(ALBEDO, vec3(0.75, 0.75, 0.78), metal);
	METALLIC = metal * 0.9;
	ROUGHNESS = mix(mix(0.42, 0.92, clamp(cloth, 0.0, 1.0)), 0.25, metal);
	// matelassê da manta em losangos
	vec2 q = vec2(op.z + op.y, op.z - op.y) * 16.0;
	vec2 e = abs(fract(q) - 0.5);
	float sew = smoothstep(0.42, 0.5, max(e.x, e.y));
	ALBEDO *= 1.0 - 0.25 * sew * (1.0 - smoothstep(0.0, 0.1, k));
	SPECULAR = 0.4;
}

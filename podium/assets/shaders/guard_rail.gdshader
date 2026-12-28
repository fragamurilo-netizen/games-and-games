shader_type spatial;
render_mode cull_disabled;

// Faixa presa nas pontas do guarda-corpo. O vento levanta a barra de
// baixo sem atravessar a mureta. As pregas também alteram a luz difusa.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind = 1.0;

void vertex() {
	float phase = dot(MODEL_MATRIX[3].xz, vec2(0.38, 0.19));
	float t = TIME * wind;
	float swing = sin(phase + 1.65 * t);
	float bow = 4.0 * UV.x * (1.0 - UV.x);
	float wave = UV.x * TAU * 2.5 + phase + UV.y * (0.8 + 0.4 * swing) + 0.35 * swing;
	float amount = (0.003 + 0.010 * UV.y) * (0.76 + 0.24 * bow);
	VERTEX.y -= bow * 0.034;
	VERTEX.z += amount * (1.0 + sin(wave)) + 0.013 * UV.y * UV.y * (1.0 + swing);
	NORMAL = normalize(vec3(-TAU * 2.5 * amount * cos(wave), 0.055 * UV.y, 1.0));
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec2 seam = min(UV, 1.0 - UV) * vec2(1.0, 0.6);
	float px = max(0.0001, length(fwidth(UV)));
	float band = 1.0 - smoothstep(0.006, 0.006 + px, min(seam.x, seam.y));
	vec3 cloth = texture(tex, UV).rgb * (0.65 - 0.15 * band * (1.0 - smoothstep(0.006, 0.024, px)));
	ALBEDO = cloth;
	BACKLIGHT = cloth * 0.10;
	ROUGHNESS = 0.90;
	SPECULAR = 0.20;
}

shader_type spatial;

// Uma superfície opaca por articulação. O alfa do vértice controla o acabamento
// (baixo nos olhos e no focinho). O grão acompanha a pose de cada peça.
global uniform float cv_wet;
uniform float roughness = 0.86;
uniform float fuzz = 0.25;
uniform vec3 grain_scale = vec3(103.0, 127.0, 34.0);
instance uniform vec2 limb = vec2(0.0);
varying vec3 grain_pos;

void vertex() {
	COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)),
		COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	grain_pos = vec3(VERTEX.x, VERTEX.y - 0.24 * VERTEX.z, VERTEX.z) * grain_scale * 1.58;
	// Curva de flexão do joelho na subida, sem deslocar a raiz nem os dedos.
	// O par guarda o inverso da altura e a deflexão de cada membro em metros.
	if (limb.x > 0.0) {
		float t = clamp((-VERTEX.y * limb.x - 0.18) / 0.82, 0.0, 1.0);
		float k = 4.0 * t * (1.0 - t);
		VERTEX.z += limb.y * k * k;
		NORMAL.y += NORMAL.z * (8.0 / 0.82) * k * (1.0 - 2.0 * t) * limb.x * limb.y;
		NORMAL = normalize(NORMAL);
	}
}

void fragment() {
	// Desaparece antes que as fibras virem ruído em um animal distante.
	float near = 1.0 - smoothstep(0.48, 1.52, length(fwidth(grain_pos)));
	vec3 cell = fract(floor(grain_pos) * vec3(0.1031, 0.11369, 0.13787));
	cell += dot(cell, cell.yzx + vec3(19.19));
	float grain = (fract((cell.x + cell.y) * cell.z) - 0.5) * near * COLOR.a;
	ALBEDO = COLOR.rgb * (1.0 + 0.123 * grain - cv_wet * COLOR.a * 0.16);
	ROUGHNESS = mix(0.16, roughness - 0.3 * cv_wet + 0.046 * grain, COLOR.a);
	SPECULAR = mix(0.65, 0.31, COLOR.a);
	RIM = fuzz * COLOR.a * (1.0 - cv_wet * 0.67);
	RIM_TINT = 0.84;
}

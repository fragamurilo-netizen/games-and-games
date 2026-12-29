shader_type spatial;
// Pelagem do cavalo. UV = (z, y) e UV2.x = x na pose de descanso; UV2.y = oclusão.
uniform vec3 pelo : source_color = vec3(0.36, 0.17, 0.08);
uniform vec3 pontas : source_color = vec3(0.05, 0.035, 0.03);   // pernas e focinho
uniform float escuro = 1.0;        // quanto as pontas escurecem (castanho 1, alazão 0)
uniform float rodado = 0.0;        // manchas do tordilho
uniform float estrela = 0.0;       // 0 nada, 0.5 estrela, 1 frente aberta
uniform vec4 meias = vec4(0.0);    // altura das meias brancas: frente e/d, trás e/d
uniform float suor = 0.0;
#include "athlete_light.gdshaderinc"
float h3(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	vec3 p = vec3(UV2.x, UV.y, UV.x);
	float big = n3(p * 5.0);
	vec3 c = pelo * (0.86 + 0.28 * big);
	// ventre e virilha mais claros, dorso mais escuro
	c *= mix(1.12, 0.92, smoothstep(0.95, 1.6, p.y));
	float leg = 1.0 - smoothstep(0.50, 0.86, p.y + (n3(p * 14.0) - 0.5) * 0.12);
	float muz = smoothstep(1.44, 1.58, p.z - (p.y - 1.5) * 0.5);
	c = mix(c, pontas, max(leg, muz * 0.85) * escuro);
	float dap = smoothstep(0.35, 0.75, n3(p * 17.0)) * smoothstep(0.75, 1.0, p.y) * (1.0 - smoothstep(0.7, 1.0, p.z));
	c = mix(c, c * 1.55 + 0.05, dap * rodado);
	// frente aberta e estrela
	float w = (0.016 + 0.020 * smoothstep(1.60, 1.86, p.y)) * smoothstep(0.1, 0.9, estrela + 0.4 * smoothstep(1.78, 1.86, p.y));
	float face = smoothstep(1.22, 1.32, p.z) * smoothstep(1.44, 1.52, p.y) * (1.0 - smoothstep(1.92, 1.96, p.y)) * step(0.0, p.z + p.y * 0.8 - 2.76);
	float bl = (1.0 - smoothstep(w - 0.004, w + 0.005, abs(p.x + (n3(p * 26.0) - 0.5) * 0.02))) * face * step(0.01, estrela);
	c = mix(c, vec3(0.80, 0.77, 0.73), bl);
	float mh = p.z > 0.0 ? (p.x > 0.0 ? meias.x : meias.y) : (p.x > 0.0 ? meias.z : meias.w);
	c = mix(c, vec3(0.78, 0.75, 0.71), (1.0 - smoothstep(mh - 0.012, mh + 0.012, p.y + (n3(p * 30.0) - 0.5) * 0.04)) * step(0.02, mh));
	// casco
	float hoof = 1.0 - smoothstep(0.084, 0.092, p.y);
	c = mix(c, mix(vec3(0.050, 0.042, 0.036), vec3(0.30, 0.24, 0.18), step(0.02, mh)) * (0.8 + 0.4 * n3(vec3(p.x * 8.0, p.y * 160.0, p.z * 8.0))), hoof);
	// Íris em âmbar, pupila horizontal e linha úmida da pálpebra.
	vec3 side = vec3(abs(p.x), p.yz);
	vec3 orb = side - vec3(0.090, 1.846, 1.366);
	float radial = length(orb * vec3(0.55, 1.32, 1.0));
	float eye = (1.0 - smoothstep(0.017, 0.020, radial)) * smoothstep(0.062, 0.076, side.x);
	float pupil = 1.0 - smoothstep(0.008, 0.011, length(orb.zy * vec2(0.88, 2.9)));
	vec3 iris = mix(vec3(0.088, 0.039, 0.012), vec3(0.006, 0.003, 0.002), max(pupil, smoothstep(0.012, 0.017, radial)));
	c = mix(c, iris, eye);
	float nos = 1.0 - smoothstep(0.013, 0.022, distance(side, vec3(0.042, 1.511, 1.602)));
	c = mix(c, vec3(0.009, 0.004, 0.004), nos);
	ALBEDO = c;
	// fio curto: relevo fino no sentido do corpo
	float far = clamp(1.0 - fwidth(p.z) * 90.0, 0.0, 1.0);
	float fio = n3(vec3(p.x * 260.0, p.y * 90.0 + p.z * 260.0, p.z * 40.0)) - 0.5;
	NORMAL = normalize(NORMAL + (vec3(fio, -fio, fio) * 0.16 * far + (n3(p * 22.0) - 0.5) * 0.10) * (1.0 - hoof) * (1.0 - eye));
	ROUGHNESS = mix(mix(0.50 - suor * 0.14 - 0.14 * nos, 0.42, hoof), 0.06, eye);
	SPECULAR = mix(0.42, 0.7, eye);
	RIM = 0.18 * (1.0 - hoof);
	RIM_TINT = 0.7;
	AO = UV2.y;
	AO_LIGHT_AFFECT = 0.35;
}

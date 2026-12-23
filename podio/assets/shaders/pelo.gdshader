shader_type spatial;
// Barba e cabelo raspado em camadas: cada camada é a pele da região um pouco mais para fora, e aqui cada fio
// é recortado na sua célula. COLOR = (altura da camada 0..1, comprimento relativo, 1 barba / 0 couro, máscara);
// CUSTOM0 = (ponto da pele em repouso, comprimento em metros).
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform vec3 hair_col : source_color = vec3(0.05, 0.03, 0.02);
uniform vec3 beard_col : source_color = vec3(0.05, 0.03, 0.02);
uniform float dens = 0.9;
uniform float crespo = 0.0;
uniform float cap = 0.0;
uniform float wet = 0.0;
varying vec3 base;
varying float comp;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	base = CUSTOM0.xyz;
	comp = CUSTOM0.w;
}

void fragment() {
	float h = COLOR.r;
	float mask = COLOR.a;
	bool barba = COLOR.b > 0.5;
	if (!barba && cap > 0.5) {
		discard;
	}
	// fios por metro: a barba é mais grossa e mais rala que o cabelo. De longe os fios viram mechas,
	// sempre com mais de um pixel, para a borda não serrilhar nem virar máscara chapada
	float freq = barba ? mix(1500.0, 1150.0, crespo) : 1900.0;
	vec3 fw3 = fwidth(base);
	float px = max(fw3.x, max(fw3.y, fw3.z)) * freq;
	float lod = max(0.0, ceil(log2(max(px, 1e-4) * 1.6)));
	float far = clamp(lod / 3.0, 0.0, 1.0);
	// o fio não sai reto da pele: cai com o peso e ondula um pouco, mais ainda no crespo
	vec3 lean = vec3(0.0, -0.75, 0.25) * (barba ? 1.0 : 0.35) + vec3(sin(base.y * 180.0 + base.x * 90.0), 0.0, cos(base.x * 170.0)) * mix(0.25, 0.9, crespo);
	vec3 q = (base + lean * h * comp * 0.9) * freq / exp2(lod);
	vec3 c = floor(q);
	vec3 f = fract(q) - 0.5;
	float r1 = h31(c + lod * 3.7);
	float r2 = h31(c + 17.3);
	vec3 jit = (vec3(h31(c + 3.1), h31(c + 5.7), h31(c + 9.2)) - 0.5) * 0.5;
	float d = length(f - jit * (1.0 - h * 0.5));
	float cover = (barba ? dens : 1.0) * smoothstep(0.04, 0.75, mask);
	// o fio afina até a ponta e cada um tem o seu comprimento; as mechas de longe são mais cheias
	float tip = mix(0.35, 0.55, far) + mix(0.65, 0.45, far) * r2;
	float rad = mix(mix(barba ? 0.62 : 0.70, 0.74, far), mix(barba ? 0.20 : 0.30, 0.34, far), clamp(h / tip, 0.0, 1.0));
	if (r1 > mix(cover, cover * 1.15, far) || h > tip || d > rad || comp < 0.0003) {
		discard;
	}
	vec3 col = max(barba ? beard_col : hair_col, vec3(0.012, 0.010, 0.009));
	float lum = mix(0.42, 1.0, h) * mix(0.66 + 0.58 * r1, 0.86 + 0.24 * r1, far);
	// alguns fios mais claros ou mais quentes, como em barba de verdade
	vec3 tone = mix(col, col * vec3(1.5, 1.2, 0.95) + vec3(0.02, 0.012, 0.004), step(0.82, r2) * 0.55);
	ALBEDO = tone * lum;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = mix(0.80, 0.40, wet);
	SPECULAR = 0.10;
	AO = mix(0.55, 1.0, h);
	AO_LIGHT_AFFECT = 0.5;
}

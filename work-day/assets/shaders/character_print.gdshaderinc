// Desenhos comuns às roupas modeladas e às cascas procedurais.
// Coordenadas na malha de repouso, em metros.
float print_fade(float freq, float fw) {
	return clamp(1.5 - fw * freq * 0.5, 0.0, 1.0);
}

float print_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 pattern(int id, vec2 uv, float scale, vec3 a, vec3 b, float fw, float height) {
	if (id == 0) {
		return a;
	}
	float aa = max(fw, 1e-4);
	if (id == 1 || id == 2) {
		float w = (id == 1 ? 0.045 : 0.014) * scale;
		float f = abs(fract(uv.y / w) - 0.5) * w;
		return mix(a, b, smoothstep(w * 0.25 - aa, w * 0.25 + aa, f) * print_fade(6.28 / w, fw));
	}
	if (id == 7) {
		// Faixa de peito do catálogo, não o fallback floral. UV.y é a altura em repouso.
		float center = height * 0.74;
		float half_width = height * 0.04 * scale;
		float band = 1.0 - smoothstep(half_width - aa, half_width + aa, abs(-uv.y - center));
		return mix(a, b, band);
	}
	if (id == 3) {
		float w = 0.016 * scale;
		float f = abs(fract(uv.x / w) - 0.5) * w;
		return mix(a, b, (1.0 - smoothstep(0.0009 - aa * 0.5, 0.0009 + aa, f)) * 0.75 * print_fade(6.28 / w, fw));
	}
	if (id == 4) {
		float w = 0.05 * scale;
		float fx = step(0.5, fract(uv.x / w));
		float fy = step(0.5, fract(uv.y / w));
		float k = (fx + fy) * 0.5;
		float lines = 1.0 - smoothstep(0.0, 0.003, min(abs(fract(uv.x / w + 0.25) - 0.5), abs(fract(uv.y / w + 0.25) - 0.5)) * w);
		return mix(mix(a, b, k * 0.6 * print_fade(6.28 / w, fw)), b, lines * 0.5 * print_fade(12.0 / w, fw));
	}
	if (id == 5) {
		float w = 0.03 * scale;
		vec2 g = fract(uv / w + vec2(0.5 * floor(uv.y / w), 0.0)) - 0.5;
		return mix(a, b, (1.0 - smoothstep(0.2 - aa / w, 0.2 + aa / w, length(g))) * print_fade(6.28 / w, fw));
	}
	// floral: manchas miúdas espalhadas
	vec2 q = uv / (0.035 * scale);
	vec2 cell = floor(q);
	vec2 f = fract(q) - 0.5;
	vec2 off = vec2(print_hash(cell), print_hash(cell + 7.3)) - 0.5;
	float r = length(f - off * 0.5);
	float pet = 0.5 + 0.5 * cos(atan(f.y - off.y * 0.5, f.x - off.x * 0.5) * 5.0);
	float k = (1.0 - smoothstep(0.1, 0.16 + 0.1 * pet, r)) * step(0.35, print_hash(cell + 3.1));
	return mix(a, mix(b, a * 0.6, step(r, 0.05)), k * print_fade(180.0 / scale, fw));
}

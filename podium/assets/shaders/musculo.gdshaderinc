// Inchaço do músculo em metros, no sentido da normal (Muscle). A pele, a roupa justa e a física da roupa solta
// (cloth.glsl) usam a mesma conta, então uma não fura a outra. a e b são CUSTOM0 e CUSTOM1.
// ma: dobra dos cotovelos e joelhos (esq., dir.); mb: ombros e tornozelos; mk: massa muscular.
float monte(float x, float c, float w) {
	return exp(-(x - c) * (x - c) / (w * w));
}

float musculo(vec4 a, vec4 b, vec4 ma, vec4 mb, float mk) {
	if (mk < 0.01 || a.w > 0.5 || abs(b.w) > 0.3) {
		return 0.0;
	}
	bool l = a.x > 0.0;
	float frente = smoothstep(-0.03, 0.045, a.y);
	float br = smoothstep(0.35, 0.8, a.z);
	float cot = l ? ma.x : ma.y;
	float omb = l ? mb.x : mb.y;
	float v = br * (monte(b.x, 0.31, 0.13) * (0.0095 * cot * frente + 0.0045 * (1.0 - cot) * omb * (1.0 - frente))
		+ monte(b.x, 0.66, 0.10) * 0.0035 * cot + monte(b.x, 0.08, 0.10) * 0.0050 * omb);
	float pe = (1.0 - br) * smoothstep(0.05, 0.16, b.y);
	float joe = l ? ma.z : ma.w;
	float tor = l ? mb.z : mb.w;
	v += pe * (monte(b.y, 0.27, 0.13) * mix(0.0075, 0.0055, frente) * joe + monte(b.y, 0.66, 0.10) * (1.0 - frente) * 0.0070 * max(tor, joe * 0.6));
	return v * mk;
}

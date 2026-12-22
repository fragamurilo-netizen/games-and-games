// Luz estilizada dos cenários e objetos (a mesma família da luz dos atletas).
float ramp(float x) { return mix(smoothstep(-0.12, 0.8, x), smoothstep(0.02, 0.2, x), 0.4); }
void light() {
	float ndl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * ramp(ndl) * 0.32;
	float gloss = exp2(9.0 * (1.0 - ROUGHNESS) + 1.0);
	float sp = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), gloss) * (gloss + 8.0) / 60.0;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * sp * SPECULAR_AMOUNT * step(0.0, ndl) * 0.25;
}

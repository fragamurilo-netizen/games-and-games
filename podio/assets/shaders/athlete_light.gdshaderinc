void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = ATTENUATION;
	float r = ramp(ndl);
	vec3 base = LIGHT_COLOR * att * r / PI;
	// na virada da luz a pele puxa para o vermelho
	float term = smoothstep(-0.25, 0.1, ndl) * (1.0 - smoothstep(0.1, 0.5, ndl));
	base *= mix(vec3(1.0), vec3(1.16, 0.93, 0.86), term * BACKLIGHT.r);
	DIFFUSE_LIGHT += base * PI * 0.32;
	vec3 h = normalize(LIGHT + VIEW);
	float ndh = max(dot(NORMAL, h), 0.0);
	float gloss = exp2(9.0 * (1.0 - ROUGHNESS) + 1.0);
	float sp = pow(ndh, gloss) * (gloss + 8.0) / 60.0;
	SPECULAR_LIGHT += LIGHT_COLOR * att * sp * SPECULAR_AMOUNT * step(0.0, ndl) * 0.22;
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 4.0);
	SPECULAR_LIGHT += LIGHT_COLOR * att * rim * smoothstep(-0.4, 0.6, ndl) * 0.06;
}

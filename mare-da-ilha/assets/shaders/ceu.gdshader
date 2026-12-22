shader_type sky;
render_mode use_half_res_pass;
// Céu: espalhamento de Rayleigh e Mie (integral curta) + nuvens em camada com luz própria.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float nuvens = 0.42;
uniform float densidade = 1.0;
uniform float t = 0.0;
uniform vec2 vento_ceu = vec2(0.004, 0.0015);
uniform vec3 chao_cor = vec3(0.02, 0.07, 0.09);
uniform float turvo = 1.0;
uniform float expo = 1.0;
const float RT = 6371e3;
vec2 esfera(vec3 o, vec3 d, float r) { float b = dot(o, d), c = dot(o, o) - r * r, h = b * b - c; if (h < 0.0) return vec2(-1.0); h = sqrt(h); return vec2(-b - h, -b + h); }
vec3 atmos(vec3 d, vec3 s, out vec3 sol_t) {
	vec3 br = vec3(5.8e-6, 13.5e-6, 33.1e-6); float bm = 6e-6 * turvo;
	vec3 o = vec3(0.0, RT + 60.0, 0.0);
	float tm = esfera(o, d, RT + 80e3).y; if (d.y < 0.0) { float g = -60.0 / min(d.y, -1e-4); tm = min(tm, max(g, 25e3)); }
	float mu = dot(d, s);
	float pr = 0.0597 * (1.0 + mu * mu); float g = 0.76; float pm = 0.1194 * ((1.0 - g * g) * (1.0 + mu * mu)) / ((2.0 + g * g) * pow(1.0 + g * g - 2.0 * g * mu, 1.5));
	vec3 sr = vec3(0.0), sm = vec3(0.0); float or = 0.0, om = 0.0; float ant = 0.0;
	for (int i = 1; i <= 14; i++) {
		float x = tm * pow(float(i) / 14.0, 1.8); float ds = x - ant; float xm = (x + ant) * 0.5; ant = x;
		vec3 q = o + d * xm; float h = max(length(q) - RT, 0.0);
		float hr = exp(-h / 8000.0) * ds, hm = exp(-h / 1200.0) * ds; or += hr; om += hm;
		float ts = esfera(q, s, RT + 80e3).y; float olr = 0.0, olm = 0.0;
		for (int j = 0; j < 5; j++) { vec3 w = q + s * ts * (float(j) + 0.5) / 5.0; float hh = max(length(w) - RT, 0.0); olr += exp(-hh / 8000.0) * ts / 5.0; olm += exp(-hh / 1200.0) * ts / 5.0; }
		vec3 oz = vec3(0.65e-6, 1.88e-6, 0.085e-6) * 0.5;
		vec3 at = exp(-(br * (or + olr) + oz * (or + olr) + bm * 1.1 * (om + olm)));
		sr += at * hr; sm += at * hm;
	}
	vec3 oq = vec3(0.0); sol_t = exp(-(br * or + bm * om));
	return 22.0 * (sr * br * pr + sm * bm * pm) + 22.0 * sr * br * 0.016;
}
float nuvem(vec2 p) {
	float n = texture(ruido, p * 0.11).r * 0.55 + texture(ruido, p * 0.31 + 0.3).r * 0.28 + texture(ruido, p * 0.93 + 0.7).b * 0.17;
	float f = texture(ruido, p * 2.9).b * 0.10;
	return smoothstep(0.60 - nuvens * 0.32, 0.86 - nuvens * 0.24, n + f - 0.05);
}
void sky() {
	vec3 d = EYEDIR; vec3 s = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	vec3 st; vec3 c = atmos(vec3(d.x, max(d.y, -0.004), d.z), s, st);
	if (d.y > 0.006) {
		vec2 p = d.xz / (d.y + 0.10) * 1.6 + t * vento_ceu;
		float n = nuvem(p); float sombra = 0.0;
		vec2 ls = s.xz / (max(s.y, 0.08) + 0.35) * 0.10;
		for (int i = 1; i <= 4; i++) sombra += nuvem(p + ls * float(i) * 0.55);
		float mu = max(dot(d, s), 0.0);
		vec3 lt; vec3 ls_c = atmos(normalize(vec3(s.x, max(s.y, 0.02), s.z)), vec3(0.0, 1.0, 0.0), lt);
		vec3 solc = vec3(1.0) * exp(-vec3(0.045, 0.11, 0.27) / max(s.y + 0.06, 0.03) * 0.55) * smoothstep(-0.12, 0.05, s.y) * 5.0;
		vec3 amb = atmos(vec3(0.0, 1.0, 0.0), s, lt) * 1.6 + c * 0.35;
		float luz = exp(-sombra * 0.75) * (0.55 + 0.45 * pow(mu, 3.0)) + pow(mu, 24.0) * exp(-n * 2.0) * 1.5;
		vec3 cn = solc * luz * 0.55 + amb;
		float op = n * smoothstep(0.006, 0.16, d.y) * densidade * 0.93;
		c = mix(c, cn, op);
		c += solc * 0.0;
	}
	if (d.y < 0.0) c = mix(c, chao_cor * (0.3 + c), smoothstep(0.0, -0.06, d.y));
	if (LIGHT0_ENABLED && !AT_CUBEMAP_PASS) {
		float mu = dot(d, s); float disco = smoothstep(0.99994, 0.99998, mu);
		float enc = 0.0; if (d.y > 0.0) { vec2 p = d.xz / (d.y + 0.10) * 1.6 + t * vento_ceu; enc = nuvem(p); }
		c += disco * 180.0 * exp(-vec3(0.045, 0.11, 0.27) / max(s.y + 0.06, 0.03) * 0.55) * step(0.0, d.y) * (1.0 - enc);
	}
	COLOR = c * expo;
}

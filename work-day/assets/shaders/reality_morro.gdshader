shader_type spatial;
// Mata fechada vista de longe: copas em duas escalas, encosta com pedra e a névoa azul da distância.
render_mode cull_disabled, specular_disabled;
global uniform float cv_night;
varying vec3 w;
varying vec3 wn;

float h12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1, 0)), f.x), mix(h12(i + vec2(0, 1)), h12(i + vec2(1, 1)), f.x), f.y);
}
// Copa mais perto: altura arredondada (x) e sorte da árvore (y).
vec2 copa(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float best = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(h12(i + g), h12(i + g + 17.3));
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < best) {
				best = d;
				id = h12(i + g + 51.7);
			}
		}
	}
	return vec2(sqrt(max(0.0, 1.0 - best)), id);
}
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}
void fragment() {
	// a encosta estica o mapa visto de cima: soma parte da altura para as copas não virarem riscos
	vec2 p = w.xz + vec2(w.y * 0.7, w.y * -0.5);
	vec2 a = copa(p / 8.5);
	vec2 b = copa(p / 4.2 + 9.0);
	float alto = a.x * 0.65 + b.x * 0.35;
	float mancha = n2(p * 0.012) * 0.6 + n2(p * 0.045 + 3.0) * 0.4;
	vec3 c = mix(vec3(0.030, 0.062, 0.022), vec3(0.085, 0.120, 0.040), mancha);
	c = mix(c, vec3(0.13, 0.14, 0.05), step(0.86, a.y) * 0.6);
	c *= 0.35 + 1.0 * alto;
	c *= 0.75 + 0.5 * b.y;
	float pedra = smoothstep(0.62, 0.45, normalize(wn).y) * smoothstep(0.35, 0.7, n2(p * 0.03 + 40.0));
	c = mix(c, vec3(0.17, 0.155, 0.135) * (0.7 + 0.6 * n2(vec2(p.x * 0.3, w.y * 0.05))), pedra * 0.8);
	float longe = 1.0 - exp(-length(VERTEX) * 0.0021);
	ALBEDO = mix(c, vec3(0.20, 0.27, 0.33), longe * 0.55 * (1.0 - 0.6 * cv_night));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn), 0.0)).xyz);
	ROUGHNESS = 1.0;
	AO = mix(0.45, 1.0, alto);
	AO_LIGHT_AFFECT = 0.7;
}

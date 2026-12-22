shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform vec3 deep : source_color = vec3(0.0, 0.22, 0.42);
uniform vec3 shallow : source_color = vec3(0.05, 0.55, 0.72);
uniform vec3 foam : source_color = vec3(0.95, 0.98, 1.0);
uniform float wave_h = 0.02;
uniform float wave_s = 1.0;
uniform float clarity = 0.75;     // 1 = fundo da piscina bem visível
uniform vec4 wakes[16];           // xz, força, raio
uniform int n_wakes = 0;
uniform vec4 gusts[10];           // rajadas de vento: xz, raio, força
uniform int n_gusts = 0;
uniform vec2 flow = vec2(0.0);
uniform float chop = 0.0;
varying vec3 wp;
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
float waves(vec2 p, float t) {
	p = p * wave_s - flow * t * wave_s;
	float a = sin(p.x * 1.3 + p.y * 0.7 + t * 1.6) + sin(p.x * -0.9 + p.y * 1.7 + t * 1.9) * 0.8;
	a += sin(p.x * 3.1 + p.y * 2.3 - t * 2.7) * 0.35 + (n(p * 2.2 + t * 0.6) - 0.5) * 1.6 + (n(p * 5.1 - t * 0.9) - 0.5) * 0.8;
	return a * 0.4;
}
float wake(vec2 p) {
	float s = 0.0;
	for (int i = 0; i < n_wakes; i++) {
		float d = distance(p, wakes[i].xy);
		s += wakes[i].z * exp(-d * d / (wakes[i].w * wakes[i].w));
	}
	return s;
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = wake(wp.xz);
	VERTEX.y += waves(wp.xz, TIME) * wave_h * (1.0 + w * 2.0) + w * 0.05 * sin(TIME * 9.0 + wp.x * 7.0 + wp.z * 5.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wp.xz;
	float e = 0.04;
	float px = length(fwidth(p));
	float fade = clamp(1.3 - px * 1.8, 0.08, 1.0);
	float w = wake(p);
	float a = waves(p, TIME);
	float k = (0.05 + wave_h * 1.6 + w * 0.12) * fade / e;
	vec3 nn = normalize(vec3((a - waves(p + vec2(e, 0), TIME)) * k, 1.0, (a - waves(p + vec2(0, e), TIME)) * k));
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 c = mix(shallow, deep, clamp(0.35 + fr * 0.6 - a * 0.12, 0.0, 1.0));
	// rajada: água mais escura e encrespada
	float gu = 0.0;
	for (int i = 0; i < n_gusts; i++) {
		vec2 q = (p - gusts[i].xy) / gusts[i].z;
		q.y *= 0.72;
		gu = max(gu, gusts[i].w * smoothstep(1.05, 0.35, length(q) + (n(p * 0.09) - 0.5) * 0.7));
	}
	c = mix(c, c * vec3(0.42, 0.52, 0.62), gu * (0.65 + 0.35 * n(p * vec2(1.1, 3.0) + TIME * 2.0)));
	// rede de luz
	float ca = abs(sin(n(p * 1.7 + TIME * 0.25) * 9.0 + TIME * 0.4)) * abs(sin(n(p * 2.1 - TIME * 0.2 + 5.0) * 8.0));
	c += vec3(0.10, 0.18, 0.18) * pow(1.0 - ca, 6.0) * clarity * fade;
	float fo = smoothstep(0.35, 0.9, w * (0.5 + n(p * 9.0 + TIME * 1.5) * 0.9 + n(p * 23.0 - TIME) * 0.5));
	fo = max(fo, chop * smoothstep(0.62, 0.8, n(p * 0.7 * wave_s + TIME * 0.3) * 0.6 + a * 0.3 + n(p * 6.0) * 0.25));
	c = mix(c, foam, fo * 0.9);
	ALBEDO = c;
	ROUGHNESS = mix(0.08 + 0.22 * gu, 0.7, fo);
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = clamp(mix(1.0 - clarity * 0.62, 1.0, fr) + fo, 0.0, 1.0);
}

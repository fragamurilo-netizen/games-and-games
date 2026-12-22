shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Corredeira: UV = (lado, distância) em metros; COLOR.r espuma, COLOR.g velocidade (0..1, 0,5 = parada), COLOR.b agitação.
uniform vec3 deep : source_color = vec3(0.02, 0.20, 0.24);
uniform vec3 shallow : source_color = vec3(0.10, 0.46, 0.46);
varying vec2 q;
varying vec3 k;
float h2(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
float fb(vec2 p) { return n(p) * 0.55 + n(p * 2.3 + 7.1) * 0.28 + n(p * 5.1 + 3.7) * 0.17; }
float hf(vec2 p, float u, float ch) {
	float t = TIME * 0.45;
	float f1 = fract(t); float f2 = fract(t + 0.5);
	float a = fb(vec2(p.x * 1.1, (p.y - u * f1 * 2.2) * 0.75) + floor(t) * 3.7);
	float b = fb(vec2(p.x * 1.1, (p.y - u * f2 * 2.2) * 0.75) + floor(t + 0.5) * 5.3 + 11.0);
	return mix(a, b, abs(f1 * 2.0 - 1.0)) * (0.5 + ch);
}
void vertex() {
	q = UV; k = COLOR.rgb;
	float u = (k.g - 0.5) * 9.0;
	VERTEX.y += (hf(q, u, k.b) - 0.35) * (0.10 + 0.30 * k.b);
}
void fragment() {
	float u = (k.g - 0.5) * 9.0;
	float px = length(fwidth(q));
	float fade = clamp(1.25 - px * 2.0, 0.1, 1.0);
	float e = 0.06;
	float a = hf(q, u, k.b);
	float ax = hf(q + vec2(e, 0.0), u, k.b);
	float ay = hf(q + vec2(0.0, e), u, k.b);
	vec3 tx = normalize(dFdx(VERTEX)); 
	vec3 g = normalize(NORMAL);
	vec3 p1 = dFdx(VERTEX), p2 = dFdy(VERTEX);
	vec2 d1 = dFdx(q), d2 = dFdy(q);
	float det = d1.x * d2.y - d2.x * d1.y;
	vec3 T = (p1 * d2.y - p2 * d1.y) / (abs(det) < 1e-9 ? 1e-9 : det);
	vec3 B = (p2 * d1.x - p1 * d2.x) / (abs(det) < 1e-9 ? 1e-9 : det);
	NORMAL = normalize(g - (normalize(T) * (ax - a) + normalize(B) * (ay - a)) / e * 0.55 * fade);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 c = mix(shallow, deep, clamp(0.75 - a * 0.75 + fr * 0.4, 0.0, 1.0));
	float fine = n(vec2(q.x * 7.0, (q.y - u * TIME * 0.9) * 4.0)) * 0.5 + n(vec2(q.x * 15.0, (q.y - u * TIME * 0.9) * 9.0)) * 0.5;
	float fo = smoothstep(0.62, 0.95, k.r * 1.05 + (a - 0.38) * 0.9 + (fine - 0.5) * 0.55 * fade);
	c = mix(c, vec3(0.88, 0.94, 0.95), fo);
	ALBEDO = c;
	ROUGHNESS = mix(0.10, 0.75, fo);
	SPECULAR = 0.55;
	EMISSION = vec3(0.0);
}

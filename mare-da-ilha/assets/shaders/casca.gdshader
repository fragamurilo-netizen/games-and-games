shader_type spatial;
// Casca de árvore. UV: volta do tronco (0..1) e metros ao longo dele; COLOR.a > 0.5 = tronco de palmeira com anéis.
uniform float vento = 0.5;
varying float anel; varying vec3 lp; varying float vr;
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float r2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), f.x), f.y); }
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vr = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	anel = COLOR.a; lp = VERTEX;
	float f = TIME * (1.1 + vr * 0.5) + o.x * 0.15 + o.z * 0.1;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(sin(f), 0.0, cos(f * 0.8) * 0.6) * UV2.x * vento * 0.16;
}
float alto(vec2 u) {
	float volta = min(u.x, 1.0 - u.x) * 2.0;
	if (anel > 0.5) { float a = u.y * 9.0 + r2(vec2(volta * 4.0, u.y * 3.0)) * 0.5; return smoothstep(0.0, 0.25, fract(a)) * (1.0 - fract(a) * 0.5) * 0.7 + r2(vec2(volta * 30.0, u.y * 40.0)) * 0.3; }
	float q = r2(vec2(volta * 9.0 + r2(u * vec2(3.0, 2.0)) * 1.5, u.y * 2.2)); float g = abs(q - 0.5) * 2.0;
	return smoothstep(0.0, 0.5, g) * 0.7 + r2(vec2(volta * 26.0, u.y * 14.0)) * 0.3;
}
void fragment() {
	float h = alto(UV);
	vec3 c = COLOR.rgb * mix(0.42, 1.25, h) * mix(0.85, 1.15, vr);
	float liq = smoothstep(0.62, 0.78, r2(lp.xz * 3.0 + lp.yy * vec2(1.7, 2.3)));
	c = mix(c, vec3(0.30, 0.32, 0.25), liq * 0.45 * (1.0 - anel * 0.5));
	ALBEDO = c; ROUGHNESS = 0.92; SPECULAR = 0.2;
	vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX); float dhx = dFdx(h) * 0.022, dhy = dFdy(h) * 0.022;
	vec3 r1 = cross(dpy, NORMAL), r3 = cross(NORMAL, dpx); float det = dot(dpx, r1);
	float perto = smoothstep(22.0, 6.0, -VERTEX.z);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dhx * r1 + dhy * r3) * perto);
}

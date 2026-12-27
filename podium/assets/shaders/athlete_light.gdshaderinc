// Relevo a partir de textura (RGB normal, A altura), sem precisar de tangentes na malha.
vec3 relief(vec3 n, vec3 vtx, vec2 uv, vec3 tx, float k) {
	vec3 dp1 = dFdx(vtx);
	vec3 dp2 = dFdy(vtx);
	vec2 du1 = dFdx(uv);
	vec2 du2 = dFdy(uv);
	vec3 p2 = cross(dp2, n);
	vec3 p1 = cross(n, dp1);
	vec3 T = p2 * du1.x + p1 * du2.x;
	vec3 B = p2 * du1.y + p1 * du2.y;
	float m = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
	vec2 q = (tx.xy * 2.0 - 1.0) * k;
	return normalize(n + (T * q.x + B * q.y) * m);
}

// Converte a altura de uma costura na inclinação do tecido em espaço de câmera.
vec3 sewn_normal(vec3 n, vec3 pos, float height) {
	vec3 tx = cross(dFdy(pos), n);
	vec3 ty = cross(n, dFdx(pos));
	float det = dot(dFdx(pos), tx);
	vec3 grad = dFdx(height) * tx + dFdy(height) * ty;
	return normalize(n - sign(det) * grad / max(abs(det), 1e-9));
}

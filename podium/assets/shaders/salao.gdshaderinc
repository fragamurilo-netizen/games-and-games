// Luz do salão: os refletores do ginásio miram a quadra, e a arquibancada fica na penumbra, como numa transmissão de verdade.
// quadra_luz = centro x, centro z, meia largura e meio comprimento da quadra. Zero desliga (ao ar livre e nos menus).
global uniform vec4 quadra_luz;
float salao(vec3 w) {
	if (quadra_luz.z <= 0.0) { return 1.0; }
	vec2 d = max(abs(w.xz - quadra_luz.xy) - quadra_luz.zw, vec2(0.0));
	return mix(1.0, 0.36, smoothstep(1.5, 15.0, length(d) + 0.35 * max(w.y - 3.0, 0.0)));
}

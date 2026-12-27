shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Azulejo de piscina, em metros do mundo: peça vitrificada com variação de tom e rejunte rebaixado.
// No deck a peça é fosca, antiderrapante, e escurece onde a água da borda respingou.
uniform vec2 peca = vec2(0.244, 0.119);
uniform float junta = 0.006;
uniform vec3 cor : source_color = vec3(0.45, 0.76, 0.86);
uniform vec3 cor2 : source_color = vec3(0.38, 0.70, 0.82);
uniform vec3 rejunte : source_color = vec3(0.80, 0.86, 0.87);
uniform float amarra = 0.5;              // meia peça de deslocamento por fiada
uniform float aspero = 0.16;
uniform bool deck = false;
uniform vec4 tanque = vec4(0.0, 0.0, 25.0, 12.5);   // centro x, z e meia medida: distância até a água
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 wn;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(wn);
	vec2 p = an.y > 0.6 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	vec2 q = p / peca;
	q.x += amarra * mod(floor(q.y), 2.0);
	vec2 id = floor(q);
	vec2 f = (fract(q) - 0.5) * peca;
	vec2 d = peca * 0.5 - abs(f);                    // distância até a beira da peça
	float px = max(length(dFdx(p)), length(dFdy(p)));
	vec2 aa = vec2(px) * 0.75 + 0.0004;
	vec2 cheia = smoothstep(vec2(junta * 0.5) - aa, vec2(junta * 0.5) + aa, d);
	float t = cheia.x * cheia.y;
	// longe, a junta vira só uma média de cor
	float media = clamp(1.0 - junta / peca.x - junta / peca.y, 0.0, 1.0);
	t = mix(t, media, smoothstep(0.35, 1.0, px / min(peca.x, peca.y) * 2.2));
	float h = hash(id);
	float longe = smoothstep(0.2, 1.2, px / min(peca.x, peca.y));
	vec4 r1 = texture(ruido, p * 0.11);
	vec4 r2 = texture(ruido, p * 1.7 + h);
	vec3 c = mix(cor, cor2, mix(h, 0.5, longe) * 0.7 + (r1.r - 0.5) * 0.6 + 0.15);
	c *= 0.95 + 0.10 * r2.g;
	float rug = aspero + 0.10 * r2.r * (1.0 - longe);
	vec3 junt = rejunte * (0.78 + 0.35 * r1.g);
	float molhado = 0.0;
	if (deck) {
		vec2 fora = max(abs(wp.xz - tanque.xy) - tanque.zw, vec2(0.0));
		float dist = length(fora);
		molhado = smoothstep(0.42, 0.62, r1.b * 0.55 + r2.b * 0.12 + 0.52 * exp(-dist * 0.55)) * exp(-dist * 0.12);
		// a poça enche a junta antes de cobrir a peça
		molhado = clamp(molhado + (1.0 - t) * 0.4 * smoothstep(0.02, 0.4, molhado), 0.0, 1.0);
	}
	c = mix(junt, c, t);
	c *= mix(1.0, 0.70, molhado);
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.75, rug, t), 0.05, molhado * 0.92);
	SPECULAR = mix(0.5, 0.36, molhado);
	// beira arredondada da peça, só de perto
	vec2 g = (1.0 - smoothstep(vec2(junta * 0.5), vec2(junta * 0.5 + 0.004), d)) * sign(f) * (1.0 - smoothstep(0.001, 0.006, px));
	g += (r2.rg - 0.5) * (deck ? 0.10 : 0.025) * (1.0 - molhado) * (1.0 - longe);
	vec3 tx = an.y > 0.6 ? vec3(1.0, 0.0, 0.0) : (an.x > an.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0));
	vec3 ty = an.y > 0.6 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec3 n = normalize(wn + (tx * g.x + ty * g.y) * 0.55 * (1.0 - molhado));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = mix(0.75, 1.0, t);
}

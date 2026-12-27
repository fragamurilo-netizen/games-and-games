shader_type spatial;
// Placa de publicidade de LED: módulos com emenda, pontinhos de LED de perto, brilho próprio (mais forte em ginásio
// escuro) e troca de anúncio a cada poucos segundos, varrendo de lado. UV2 = metros ao longo da placa e altura.
// A faixa "vivo" é desenhada na hora (PlacasVivas): nome da prova, quem fez o gol, quem ganhou. Com aviso ela toma as
// placas uma sim, outra não. COLOR.a = 0 nas costas (caixa escura).
global uniform float crowd_light;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ads : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D vivo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float vivo_on = 0.0;
uniform float aviso = 0.0;
uniform float troca = 11.0;           // segundos entre anúncios
const float ARTES = 8.0;

// Uma linha do rodízio: artes da casa, patrocinadores inventados e a faixa ao vivo.
vec3 anuncio(float r, vec2 q, vec2 dx, vec2 dy) {
	r = mod(r, 12.0);
	float v = clamp(q.y, 0.012, 0.988);
	if ((r == 3.0 || r == 9.0) && vivo_on > 0.5) {
		return textureGrad(vivo, vec2(q.x, v), dx, dy).rgb;
	}
	if (r == 1.0 || r == 7.0) {
		float marca = r == 7.0 ? 1.0 : 0.0;
		return textureGrad(ads, vec2(fract(q.x * 2.0), (v + marca) * 0.5), vec2(dx.x * 2.0, dx.y * 0.5), vec2(dy.x * 2.0, dy.y * 0.5)).rgb;
	}
	float a = r;
	if (r > 1.0) { a -= 1.0; }
	if (r > 7.0) { a -= 1.0; }
	a = mod(a, ARTES);
	return textureGrad(tex, vec2(q.x, (a + v) / ARTES), vec2(dx.x, dx.y / ARTES), vec2(dy.x, dy.y / ARTES)).rgb;
}

void fragment() {
	if (COLOR.a < 0.5) {
		ALBEDO = vec3(0.025, 0.03, 0.045);
		ROUGHNESS = 0.55;
	} else {
		vec2 m = UV2;
		// a parte inteira de UV.y é a casa da placa no rodízio; a fração é a altura
		float cel = floor(UV.y);
		vec2 q = vec2(UV.x, UV.y - cel);
		vec2 dx = dFdx(UV);
		vec2 dy = dFdy(UV);
		float cyc = TIME / troca + cel * 0.37;
		float gira = clamp((fract(cyc) - 0.93) / 0.07, 0.0, 1.0);
		gira = gira * gira * (3.0 - 2.0 * gira);
		float vez = floor(cyc) * 5.0 + cel;
		// a arte nova empurra a velha para cima, como nos painéis de verdade
		float corte = 1.0 - gira;
		vec3 c;
		if (q.y > corte) {
			c = anuncio(vez + 5.0, vec2(q.x, q.y - corte), dx, dy);
		} else {
			c = anuncio(vez, vec2(q.x, q.y + gira), dx, dy);
		}
		if (aviso > 0.0 && vivo_on > 0.5) {
			vec3 av = mod(cel, 2.0) < 0.5 ? textureGrad(vivo, vec2(q.x, clamp(q.y, 0.012, 0.988)), dx, dy).rgb : anuncio(cel * 0.5 + 4.0, q, dx, dy);
			c = mix(c, av, step(q.x, aviso * 1.02));
		}
		float wx = fwidth(m.x);
		float near = clamp(1.0 - wx / 0.010 * 1.6, 0.0, 1.0);
		vec2 g = fract(m / 0.010) - 0.5;
		float led = mix(1.0, smoothstep(0.5, 0.26, length(g)) * 1.85, near);
		float seam = smoothstep(0.5 - wx / 0.96 - 0.004, 0.5 - wx / 0.96 * 0.3, abs(fract(m.x / 0.96) - 0.5));
		seam = max(seam, smoothstep(0.5 - fwidth(m.y) / 0.5 - 0.008, 0.5, abs(fract(m.y / 0.5 + 0.5) - 0.5)) * 0.6);
		// de lado o LED perde força
		float lado = smoothstep(0.02, 0.40, abs(dot(NORMAL, VIEW)));
		ALBEDO = c * 0.16 + vec3(0.012);
		EMISSION = c * led * (1.0 - 0.32 * seam) * mix(0.55, 1.05, lado) * mix(1.15, 1.0, crowd_light);
		ROUGHNESS = 0.34;
		SPECULAR = 0.45;
	}
}

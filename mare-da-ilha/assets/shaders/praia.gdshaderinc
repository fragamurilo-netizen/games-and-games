// A praia em três dimensões, igual a Mar.chao() e varrido.glsl (mudou aqui, mude lá).
uniform sampler2D relevo_t : filter_linear_mipmap, repeat_enable;     // r: areia fofa, g: areia batida, b: marolinha (m)
uniform sampler2D varrido_p : filter_linear, repeat_disable;          // fundura, nível, vx, vz
uniform sampler2D varrido_q : filter_linear, repeat_disable;          // espuma, úmida, lâmina, risco
uniform vec4 varrido_faixa = vec4(0.0, -14.0, 0.0, 0.0);              // x da esquerda, s0, 1/largura, 1/comprimento
uniform float linha_alta = 6.0;
uniform vec4 areia_num = vec4(0.085, 3.2, 0.0, 0.0);                  // declive, topo

float qd(float a) { return a * a; }
vec2 uv_varrido(float x, float s) { return clamp(vec2((x - varrido_faixa.x) * varrido_faixa.z, (s - varrido_faixa.y) * varrido_faixa.w), vec2(0.002), vec2(0.998)); }
float areia_fofa(float s) { return smoothstep(linha_alta - 0.4, linha_alta + 2.6, s); }
/// Altura da areia seca/batida sem o relevo miúdo. Só para s >= 0.
float areia_lisa(float x, float s) {
	float h = areia_num.y * (1.0 - exp(-s * areia_num.x / areia_num.y));
	float cus = 0.085 * (cos(x * 0.49) + 0.6 * cos(x * 0.213 + 1.3)) * smoothstep(0.0, 2.5, s) * smoothstep(linha_alta + 7.0, linha_alta, s);
	return h + cus + 0.13 * exp(-qd((s - linha_alta - 1.4) / 1.5));
}
float areia_miuda(vec2 xz, float s, float lod) {
	vec4 r = textureLod(relevo_t, xz / 25.6, lod);
	float f = areia_fofa(s);
	return r.r * f + r.g * 0.35 * (1.0 - f) * smoothstep(0.0, 2.0, s);
}

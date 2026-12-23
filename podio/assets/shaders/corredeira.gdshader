shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, diffuse_burley;
// Corredeira: a malha já vem com as ondas paradas; aqui a água escorre por cima delas.
// UV = metros (de lado, ao longo), UV2 = velocidade da água nos mesmos eixos, COLOR.r = espuma, COLOR.g = agitação.
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bolhas : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 fundo : source_color = vec3(0.03, 0.17, 0.19);
uniform vec3 raso : source_color = vec3(0.12, 0.42, 0.42);
uniform vec3 espuma : source_color = vec3(0.94, 0.98, 1.0);
varying vec2 uv;
varying vec2 vel;
varying float agi;
void vertex() {
	uv = UV;
	vel = UV2;
	agi = COLOR.g;
	VERTEX.y += (sin(TIME * 3.7 + UV.y * 1.9 + UV.x * 1.1) * 0.5 + sin(TIME * 5.9 - UV.y * 1.1 + UV.x * 2.3) * 0.3) * 0.11 * agi;
}
vec4 corre(sampler2D t, vec2 p, float esc, vec2 v, float per) {
	// duas fases que se revezam: a textura anda com a correnteza sem esticar
	float a = fract(TIME / per);
	float b = fract(TIME / per + 0.5);
	vec4 x = texture(t, (p - v * (a - 0.5) * per) * esc);
	vec4 y = texture(t, (p - v * (b - 0.5) * per) * esc + 0.37);
	return mix(x, y, abs(a * 2.0 - 1.0));
}
void fragment() {
	vec2 v = vel;
	vec4 n1 = corre(ruido, uv, 0.23, v, 1.1);
	vec4 n2 = corre(ruido, uv.yx * vec2(1.0, 1.0), 0.61, v.yx, 0.8);
	vec2 g = (n1.rg - 0.5) * 1.5 + (n2.gb - 0.5) * 0.9;
	g *= 0.25 + 0.75 * agi + 0.05 * length(v);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (wn.y < 0.0) { wn = -wn; }
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn + vec3(g.x, 0.0, g.y) * 0.55), 0.0)).xyz);
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float cel = corre(bolhas, uv, 0.42, v, 0.9).r * 0.6 + corre(bolhas, uv, 0.17, v, 1.3).b * 0.4;
	float e = COLOR.r;
	float f = smoothstep(0.42, 0.86, e * 0.95 + (cel - 0.45) * 0.95 + (n1.b - 0.5) * 0.35);
	f = max(f, 0.75 * smoothstep(0.80, 1.0, e));
	vec3 c = mix(fundo, raso, 0.22 + 0.45 * agi * (0.4 + 0.6 * nv) + 0.25 * e);
	ALBEDO = mix(c, espuma * (0.80 + 0.2 * cel), f);
	ROUGHNESS = mix(0.10, 0.8, f);
	SPECULAR = mix(0.5, 0.25, f);
	EMISSION = raso * 0.05 * agi * (1.0 - f);
}

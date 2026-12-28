shader_type spatial;
render_mode cull_disabled, depth_draw_always, shadows_disabled, specular_schlick_ggx;
// Água de piscina com a mesma óptica do mar: refração com absorção por cor, reflexo, cáusticas no
// fundo e nos corpos, espuma por cobertura. A forma vem da simulação (ondinhas.glsl) mais a marola.
uniform sampler2D ondinhas : filter_linear, repeat_disable;   // altura, altura antes, espuma, bolha
uniform sampler2D marola : filter_linear, repeat_disable;
uniform sampler2D espuma : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rolo_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 area = vec4(0.0, 0.0, 50.0, 25.0);     // centro x,z e tamanho x,z
uniform float cel = 0.06;
uniform float nivel = 0.0;
uniform float t = 0.0;
uniform float mexida = 0.35;                        // marola geral: 0 espelho .. 1 piscina cheia
uniform vec3 absorve = vec3(0.26, 0.036, 0.020);    // por metro: come o vermelho primeiro
uniform vec3 espalha = vec3(0.0010, 0.0060, 0.0085);
uniform vec3 sol_dir = vec3(0.3, 0.8, 0.3);
uniform vec3 sol_cor = vec3(1.0);
uniform vec3 ceu_cor = vec3(0.45, 0.55, 0.65);
uniform float causticas = 1.0;
uniform float submersa = 0.0;
// Em compatibilidade, o mesmo contato lança uma onda amortecida
// sem depender de compute. São processados só os últimos impactos.
uniform vec4 aneis[24]; // x, z, instante, força
uniform int n_aneis = 0;
uniform float velocidade = 1.25;
varying vec3 w;
varying vec4 agitacao;

vec4 marola_em(vec2 uv, float q) {
	float f = fract(q / 8.0) * 48.0; float a = floor(f), k = f - a;
	uv = fract(uv);
	vec2 m = clamp(uv, 0.5 / 256.0, 1.0 - 0.5 / 256.0);
	float b = mod(a + 1.0, 48.0);
	vec2 ca = vec2(mod(a, 8.0), floor(a / 8.0)), cb = vec2(mod(b, 8.0), floor(b / 8.0));
	return mix(textureLod(marola, (ca + m) / vec2(8.0, 6.0), 0.0), textureLod(marola, (cb + m) / vec2(8.0, 6.0), 0.0), k);
}
vec2 uv_de(vec2 p) { return (p - area.xy) / area.zw + 0.5; }
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = textureLod(ondinhas, uv_de(w.xz), 0.0).r + (marola_em(w.xz / 9.0, t).b - 0.5) * 0.10 * mexida;
	vec4 local = vec4(0.0);
	for (int i = 0; i < n_aneis; i++) {
		vec4 evento = aneis[i];
		float idade = t - evento.z;
		vec2 raio = w.xz - evento.xy;
		float r2 = dot(raio, raio);
		if (idade < 0.0 || idade >= 1.3 || r2 > 5.3) {
			continue;
		}
		float r = sqrt(r2 + 0.0001);
		float frente = r - idade * velocidade;
		float k = evento.w * exp(-1.7*idade) * (1.0 - smoothstep(0.85,1.3,idade));
		float ondula = 0.047 * k * exp(-15.0*frente*frente);
		h += ondula * sin(frente*13.0);
		local.xy += raio/r * ondula * (13.0*cos(frente*13.0) - 30.0*frente*sin(frente*13.0));
		local.zw += vec2(1.5,1.1) * k * exp(-r2/(0.058+0.20*idade));
	}
	agitacao = local;
	VERTEX.y += h; w.y += h;
}
vec2 a2(float n) { return fract(sin(vec2(n * 12.9898, n * 78.233) + 1.7) * 43758.5453); }
vec4 ferve(vec2 q, float esc, float ritmo) {
	float T = t * ritmo + esc, f0 = fract(T), f1 = fract(T + 0.5), k = abs(f0 * 2.0 - 1.0);
	vec4 a = texture(rolo_t, q / esc + a2(floor(T))), b = texture(rolo_t, q / esc + a2(floor(T + 0.5) + 37.0));
	return (mix(a, b, k) - 0.5) / sqrt(k * k + (1.0 - k) * (1.0 - k)) + 0.5;
}
float renda(vec2 uv, float cob) { return smoothstep(1.0 - cob - 0.16, 1.0 - cob + 0.10, texture(espuma, uv).r) * smoothstep(0.0, 0.08, cob); }
/// Rede de luz no fundo: onde as ondinhas funcionam como lente.
float rede(vec2 p, float fundura) {
	vec2 s = (textureLod(ondinhas, uv_de(p), 0.0).rr - vec2(textureLod(ondinhas, uv_de(p + vec2(0.12, 0.0)), 0.0).r, textureLod(ondinhas, uv_de(p + vec2(0.0, 0.12)), 0.0).r)) / 0.12;
	p += s * fundura * 0.30 + (texture(ruido, p / 7.0 + t * 0.013).rg - 0.5) * 0.7;
	float a = texture(espuma, p * 0.23 + t * vec2(0.021, 0.013)).r, b = texture(espuma, p.yx * 0.29 - t * vec2(0.017, 0.020) + 0.4).r;
	float fino = min(a, b), largo = texture(ruido, p * 0.21 + t * vec2(0.011, -0.016)).b;
	return (fino * fino * 1.05 + fino * fino * fino * 1.1) * (0.55 + 0.9 * largo);
}

void fragment() {
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float dist = length(VERTEX); vec2 p = w.xz, u = uv_de(p);
	vec2 px = cel / area.zw;
	vec4 S = texture(ondinhas, u);
	vec2 gr = vec2(texture(ondinhas, u + vec2(px.x, 0.0)).r - texture(ondinhas, u - vec2(px.x, 0.0)).r, texture(ondinhas, u + vec2(0.0, px.y)).r - texture(ondinhas, u - vec2(0.0, px.y)).r) / (2.0 * cel);
	gr += agitacao.xy;
	S.ba += agitacao.zw;
	float agito = clamp(mexida + abs(S.r) * 5.0 + S.a * 0.6, 0.0, 1.6);
	// Integrar o relevo fino pelo tamanho de um pixel no espelho d'água.
	float span = max(length(dFdx(p)),length(dFdy(p)));
	float medium = (1.0 - smoothstep(0.075, 0.32, span)) * (1.0 - smoothstep(25.0, 160.0, dist));
	float fine = (1.0 - smoothstep(0.025, 0.105, span)) * (1.0 - smoothstep(6.0, 40.0, dist));
	vec4 a = marola_em(p / 9.0, t);
	vec2 ripples = (a.rg - 0.5) * 0.75;
	if (medium > 0.0) { ripples += (marola_em(p.yx / 3.1 + 0.37, t * 1.31).gr - 0.5) * 0.70 * medium; }
	if (fine > 0.0) { ripples += (marola_em(p / 1.05 + vec2(0.61, 0.13), t * 1.9).rg - 0.5) * 0.45 * fine; }
	vec2 incl = gr + ripples * agito;
	float raso = clamp(abs(V.y), 0.0, 1.0);
	float encolhe = mix(mix(0.62, 0.30, smoothstep(15.0, 120.0, dist)), 1.0, smoothstep(0.03, 0.42, raso));
	float ruga = length(incl), perdido = ruga * (1.0 - encolhe);
	incl *= encolhe;
	vec3 n = normalize(vec3(-incl.x, 1.0, -incl.y));
	if (V.y > 0.0) { float nv = dot(n, V); n = normalize(n + V * (0.5 * (sqrt(nv * nv + 0.012) - nv))); }
	// ---- espuma de braçada e pernada: miolo branco que ferve, borda em renda que abre em furos
	vec2 torce = (texture(ruido, p / 6.0 + t * 0.02).rg - 0.5) * 0.25;
	vec4 t1 = vec4(0.5), t2 = vec4(0.5);
	float F = 0.0, miolo = 0.0;
	if (S.b > 0.004) {
		t1 = ferve(p + torce, 1.7, 0.9); t2 = ferve(p + 3.0, 0.55, 1.5);
		float tur = t1.r * 0.6 + t2.r * 0.4;
		float cob = clamp(S.b * (0.55 + tur * 0.9), 0.0, 0.95);
		float furo = smoothstep(0.28 - cob * 0.26, 0.62 - cob * 0.30, texture(espuma, p * 2.3 + torce).r);
		F = renda(p / 1.5 + torce, cob) * mix(0.55, 1.0, furo);
		F = max(F, renda(p / 0.42, cob * 0.72) * 0.55);
		miolo = smoothstep(0.42, 0.95, S.b * (0.45 + tur * 1.1));
		F = clamp(max(F, miolo), 0.0, 1.0);
	}
	// ---- refração, absorção e cáusticas
	vec2 suv = SCREEN_UV;
	float d0 = textureLod(prof, suv, 0.0).r; vec4 q0 = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, d0), 1.0); float z0 = -q0.z / max(q0.w, 0.00001);
	float atras = max(z0 + VERTEX.z, 0.0);
	vec3 nv = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz), nu = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec2 bq = smoothstep(vec2(0.0), vec2(0.08), min(suv,1.0-suv));
	vec2 suv2 = clamp(suv + (nv.xy - nu.xy) * 0.20 * clamp(atras * 0.35, 0.0, 1.0) / max(1.0, dist * 0.09) * bq.x * bq.y, 0.001, 0.999);
	float d1 = textureLod(prof, suv2, 0.0).r; vec4 q1 = INV_PROJECTION_MATRIX * vec4(suv2 * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, d1), 1.0); float z1 = -q1.z / max(q1.w, 0.00001);
	// Rejeitar também amostras acima da água que ficaram atrás do
	// fragmento em profundidade de tela, por exemplo o braço em recuperação.
	vec3 test_hit = (INV_VIEW_MATRIX * vec4(q1.xyz / max(q1.w, 0.00001), 1.0)).xyz;
	if (z1 < -VERTEX.z || (submersa < 0.5 && test_hit.y > nivel + 0.02)) { suv2 = suv; z1 = z0; q1 = q0; }
	float caminho = max(z1 + VERTEX.z, 0.0) * dist / max(-VERTEX.z, 0.01);
	vec3 fundo_p = (INV_VIEW_MATRIX * vec4(q1.xyz / max(q1.w, 0.00001), 1.0)).xyz;
	float fundura = clamp(nivel - fundo_p.y, 0.0, 8.0);
	vec3 L = normalize(sol_dir);
	vec3 luz = sol_cor * clamp(L.y * 1.2 + 0.05, 0.0, 1.0) * 0.62 + ceu_cor * 0.42;
	vec3 sig = absorve + espalha * 5.0, trans = exp(-sig * caminho);
	vec3 inf = espalha / (absorve + espalha * 1.4) * luz;
	vec3 fc = textureLod(tela, suv2, clamp(caminho * 0.12, 0.0, 2.0)).rgb;
	float cz = rede(fundo_p.xz + L.xz / max(L.y, 0.3) * fundura * 0.75, fundura) * smoothstep(0.05, 0.5, fundura) * exp(-fundura * 0.10);
	fc *= 0.90 + causticas * 0.85 * cz * (1.0 - 0.6 * smoothstep(20.0, 70.0, dist));
	vec3 agua = fc * trans + inf * (1.0 - trans) * (1.0 + (a.b - 0.5) * 0.4);
	// ar batido logo abaixo da superfície: turquesa leitoso
	float churn = smoothstep(0.025,0.48,S.a) * (1.0 - F);
	float lattice = texture(espuma, p * 5.8 + torce * 1.9 + t * vec2(0.11,-0.07)).g;
	float aerated = churn * smoothstep(0.44,0.71,lattice) * fine;
	float leite = clamp(S.a * 0.75 + 0.24 * aerated, 0.0, 0.85) * (0.55 + 0.45 * t1.r);
	agua = mix(agua, luz * vec3(0.42, 0.72, 0.80), leite * 0.75);
	float bol = texture(espuma, p / 0.31).g * 0.5 + texture(espuma, p / 0.11).g * 0.5;
	vec2 ir = (t1.ba - 0.5) * 1.3 + (t2.ba - 0.5) * 1.5;
	vec3 nf = normalize(vec3(-ir.x - gr.x, 1.0, -ir.y - gr.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(mix(n, nf, F)), 0.0)).xyz);
	ALBEDO = vec3(0.80, 0.84, 0.86) * F * mix(0.72 + 0.28 * bol, 0.62 + 0.38 * smoothstep(0.25, 0.75, t1.r * 0.5 + t2.r * 0.5), miolo);
	ROUGHNESS = mix(clamp(ruga * 0.10 + perdido * 0.32 + 0.035 + (1.0-fine)*0.035 + churn*0.09 + smoothstep(10.0, 200.0, dist) * 0.10, 0.03, 0.4), 0.9, F);
	// Índice de refração da água em ar = 1,333. A parcela refletida
	// aumenta em ângulo rasante e deixa de atravessar a lâmina.
	float refletida = 0.0204 + 0.9796 * pow(1.0 - clamp(dot(n,V),0.0,1.0), 5.0);
	SPECULAR = mix(0.30, 0.15, F);
	METALLIC = 0.0;
	EMISSION = agua * (1.0 - refletida) * (1.0 - F) + F * luz * 0.16;
	BACKLIGHT = vec3(0.2) * F;
	if (submersa > 0.5) {
		// de baixo: dentro do cone de 48,6 graus aparece o ginásio; fora, a superfície espelha a piscina
		vec3 nb = dot(n, V) < 0.0 ? -n : n; float ci = clamp(dot(nb, V), 0.0, 1.0);
		float sen2 = 1.777 * (1.0 - ci * ci), ct = sqrt(max(1.0 - sen2, 0.0));
		float ra = (1.333 * ci - ct) / max(0.0001, 1.333 * ci + ct), rb = (1.333 * ct - ci) / max(0.0001, 1.333 * ct + ci);
		float fr = sen2 >= 1.0 ? 1.0 : clamp(0.5 * (ra * ra + rb * rb), 0.0, 1.0);
		vec3 cima = textureLod(tela, clamp(SCREEN_UV + nv.xy * 0.10, 0.002, 0.998), 1.0).rgb;
		// espelho aproximado: a própria tela rebatida na linha da superfície, com a cor da água por cima
		vec3 esp = mix(inf * 2.2, textureLod(tela, clamp(vec2(SCREEN_UV.x, SCREEN_UV.y + 0.25) + nv.xy * 0.16, 0.002, 0.998), 2.5).rgb, 0.55);
		vec3 c0 = mix(cima * vec3(0.88, 0.98, 1.0), esp, fr);
		c0 = mix(c0, luz * vec3(0.75, 0.95, 1.0) * (0.55 + 0.7 * t1.r), clamp(max(F, leite), 0.0, 1.0) * 0.85);
		ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0; EMISSION = c0; BACKLIGHT = vec3(0.0);
	}
}

shader_type spatial;
// Mar (cap. 22.4). A MESMA função de onda de scripts/world/ocean.gd: swell com fase pelo tempo de
// viagem até a praia (refração e encurtamento no raso), empinamento, quebra com crista que tomba,
// espraiamento na areia, ondulação de vento (Gerstner), maré e correntes de retorno.
// Cor pela espessura da água (buffer de profundidade), cáustica no fundo raso, luz atravessando a
// crista, espuma da arrebentação, da espuma que sobra, da beira, dos retornos e do rastro dos barcos.
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

#include "res://assets/shaders/rain.gdshaderinc"
global uniform vec4 cv_breeze;
global uniform float cv_wind;
uniform vec4 window = vec4(0.0);
uniform int wake_count = 32;
#include "res://assets/shaders/water_surface.gdshaderinc"
uniform float squall = 0.0;

const float G = 9.81;
const float TAU_ = 6.28318530718;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D bake : filter_nearest, repeat_disable;   // R prof., G tempo até a praia, BA direção
uniform vec2 bake_origin = vec2(-800.0, -4.0);
uniform vec2 bake_n = vec2(401.0, 176.0);
uniform float bake_cell = 4.0;

uniform float ocean_time = 0.0;
uniform float tide = 0.0;
uniform float sea_level = -0.6;
uniform vec3 swell_w = vec3(0.66, 0.71, 0.61);
uniform vec3 swell_a = vec3(0.26, 0.16, 0.13);
uniform vec3 swell_off = vec3(0.0);   // fase somada pela transição de clima (igual ao ocean.gd)
uniform float chop_k[6];
uniform float chop_w[6];
uniform float chop_a[6];
uniform vec2 chop_d[6];
uniform vec4 rips[4];          // origem xz, sentido do mar xz
uniform vec4 rip_p[4];         // largura, comprimento, velocidade
uniform int rip_count = 0;
uniform vec4 peaks[4];         // picos de surf: x, z, raio, ganho (igual ao ocean.gd)
uniform int peak_count = 0;
uniform float wind = 6.5;
uniform float rain = 0.0;      // 0..1: anéis das gotas na superfície (Weather)
// Água parada ou de rio (lago, piscina, rio): sem swell nem mapa de fundo; a superfície é a da
// própria malha, com ondinhas, anéis de chuva e a correnteza arrastando o desenho (`flow`, m/s).
uniform float still = 0.0;
uniform bool pool = false;
uniform vec2 flow = vec2(0.0);

uniform vec4 shallow : source_color = vec4(0.30, 0.80, 0.74, 1.0);
uniform vec4 deep : source_color = vec4(0.03, 0.20, 0.33, 1.0);
uniform vec4 murky : source_color = vec4(0.20, 0.36, 0.34, 1.0);
uniform vec4 sandy : source_color = vec4(0.62, 0.66, 0.50, 1.0);
uniform vec4 foam_color : source_color = vec4(0.96, 0.98, 0.97, 1.0);
uniform float depth_scale = 0.42;
uniform vec3 absorb = vec3(0.46, 0.12, 0.10);     // por metro: o vermelho some primeiro
uniform float turbidity = 0.42;                    // por metro: quanto antes o fundo some

varying vec3 wpos;
varying vec3 v_n;
varying float v_break;
varying float v_zone;
varying float v_wall;
varying vec2 v_shore;
varying vec2 v_phase;       // (cos, sin) da fase: o ângulo cru dá salto de 2π ao interpolar
varying float v_rip;
varying float v_land;
varying float v_crest;
varying vec2 v_rest;
varying float v_step;
varying float v_bed;
varying float v_col;

struct Wave {
	float eta;
	vec2 off;
	float brk;
	float zone;
	float wall;
	vec2 dir;
	float psi;
	float e;
	float rip;
	float land;
	float crest;
	float bed;
	vec2 slope;
};

float shore_window(vec2 pos) {
	vec2 sides = min(pos - window.xy, window.zw - pos);
	return min(sides.x, sides.y);
}

vec4 sample_bake(vec2 p) {
	// bilinear à mão (textura float nem sempre filtra no hardware) — igual a Ocean._sample()
	vec2 f = (p - bake_origin) / bake_cell;
	ivec2 n = ivec2(bake_n);
	ivec2 i = clamp(ivec2(floor(f)), ivec2(0), n - 2);
	vec2 tt = clamp(f - vec2(i), 0.0, 1.0);
	vec4 t00 = texelFetch(bake, i, 0);
	vec4 t10 = texelFetch(bake, i + ivec2(1, 0), 0);
	vec4 t01 = texelFetch(bake, i + ivec2(0, 1), 0);
	vec4 t11 = texelFetch(bake, i + ivec2(1, 1), 0);
	vec4 s = mix(mix(t00, t10, tt.x), mix(t01, t11, tt.x), tt.y);
	vec2 d = s.ba;
	float l = length(d);
	s.ba = l > 1e-4 ? d / l : vec2(0.0, -1.0);
	return s;
}

float wave_k(float w, float d) {
	float k0 = w * w / G;
	return k0 / sqrt(tanh(k0 * max(d, 0.05)));
}

float group_speed(float w, float d) {
	float k = wave_k(w, d);
	float kd = min(k * max(d, 0.05), 10.0);
	float n = 0.5 * (1.0 + 2.0 * kd / sinh(2.0 * kd));
	return n * w / k;
}

float rip_mask(vec2 p) {
	float m = 0.0;
	for (int i = 0; i < 4; i++) {
		if (i >= rip_count) break;
		vec2 rel = p - rips[i].xy;
		vec2 s = rips[i].zw;
		float along = dot(rel, s);
		float across = dot(rel, vec2(-s.y, s.x));
		float w = rip_p[i].x;
		float ln = rip_p[i].y;
		float fan = w * (1.0 + max(along, 0.0) / ln * 1.5);
		m = max(m, exp(-(across * across) / (fan * fan)) * smoothstep(-6.0, 4.0, along) * (1.0 - smoothstep(ln * 0.65, ln, along)));
	}
	return m;
}

float set_mod(vec2 p, float t) {
	float m = 0.82 + 0.18 * sin(0.031 * p.x + 0.6 * sin(0.013 * p.y) + 0.07 * t) + 0.1 * sin(0.057 * p.x - 0.023 * p.y - 0.11 * t);
	// pico de surf: bancada que concentra a onda (a série quebra maior e mais cheia ali)
	for (int i = 0; i < peak_count; i++) {
		vec2 d = p - peaks[i].xy;
		m *= 1.0 + peaks[i].w * exp(-dot(d, d) / (peaks[i].z * peaks[i].z));
	}
	return m;
}

float chop_fade(float k, float mesh_step) {
	// ondas menores que ~4 passos da malha não deslocam vértices (viram só normal no fragmento)
	float L = TAU_ / k;
	return smoothstep(2.0 * mesh_step, 4.0 * mesh_step, L);
}

Wave eval_wave(vec2 p, float t, float mesh_step) {
	Wave o;
	vec4 s = sample_bake(p);
	float d = s.r + tide;
	float tt = s.g;
	vec2 dir = s.ba;
	float cx = 0.0;
	float sy = 0.0;
	float ph[3] = float[3](0.0, 2.1, 4.4);
	for (int i = 0; i < 3; i++) {
		float th = swell_w[i] * (t + tt) + ph[i] + swell_off[i];
		cx += swell_a[i] * cos(th);
		sy += swell_a[i] * sin(th);
	}
	float env0 = sqrt(cx * cx + sy * sy) * (1.0 + 0.18 * squall);
	float env = env0 * set_mod(p, t);
	float psi = atan(sy, cx);
	float de = max(d, 0.02);
	float cg0 = 0.5 * G / swell_w.x;
	float ks = clamp(sqrt(cg0 / group_speed(swell_w.x, de)), 0.9, 2.2);
	float es = env * ks;
	float rm = rip_mask(p);
	float r = es / (0.39 * de) * (1.0 - 0.35 * rm);
	float u = clamp(r, 0.0, 1.0);
	float e_eff = es * pow(1.0 + pow(r / 1.05, 6.0), -1.0 / 6.0);
	float sk = 0.55 * u;
	float pw = psi - sk * (1.0 - cos(psi));
	float c = 0.5 + 0.5 * cos(pw);
	float f = 2.0 * pow(c, 1.0 + 2.0 * u) - 1.0 + 0.28 * (1.0 - exp(-3.0 * u));
	float land = 1.0 - smoothstep(0.0, 0.6, d);
	// Perfil assimétrico da parede e frente do lábio. Deve coincidir com
	// Ocean.eval_wave inclusive na espuma que derruba a prancha.
	float wall = smoothstep(0.30, 0.93, r) * smoothstep(0.12, 0.68, e_eff);
	float br = smoothstep(0.82, 1.12, r) * smoothstep(0.34, 0.91, cos(pw + 0.18));
	float curl = pow(max(cos(pw), 0.0), 12.0);
	float hollow = pow(max(cos(pw + 0.66), 0.0), 9.0);
	f += wall * (0.38 * curl - 0.16 * hollow);
	float eta = e_eff * f * (1.0 - land);
	float kl = de < 20.0 ? swell_w.x / sqrt(G * de) : wave_k(swell_w.x, de);
	// sem dobrar a malha: a soma das inclinações horizontais fica abaixo de 1
	float q = min(0.35 + 0.45 * u, 0.6 / max(e_eff * kl * (1.0 + sk), 0.01));
	float lip = (0.23 * wall + 0.77 * br) * min(0.95 * e_eff, 0.135 / max(kl, 0.01));
	float hx = q * e_eff * sin(pw) + lip * pow(max(cos(pw), 0.0), 8.0);
	hx *= (1.0 - land);
	float run = clamp(env0 * 0.32, 0.03, 0.45 + 0.13 * squall);
	float ps = psi - 0.6 * (1.0 - cos(psi));
	float swash = run * pow(0.5 + 0.5 * cos(ps), 1.6);
	eta += swash * land;
	vec2 off = vec2(0.0);
	float zone = smoothstep(0.9, 1.4, r);
	for (int i = 0; i < 6; i++) {
		float k = chop_k[i];
		vec2 dv = chop_d[i];
		float att = clamp(de * 2.0 * k / TAU_, 0.0, 1.0) * (1.0 - 0.6 * zone);
		float a = chop_a[i] * att * chop_fade(k, mesh_step) * (1.0 + 0.25 * squall);
		if (a < 0.00001) continue;
		float th2 = k * dot(p, dv) - chop_w[i] * t + float(i) * 1.7;
		eta += a * cos(th2);
		off += dv * (0.5 * a * sin(th2));
	}
	o.bed = s.r;
	o.slope = dir * (kl * e_eff * sin(pw));
	o.eta = eta;
	o.off = dir * hx + off;
	o.brk = br;
	o.zone = zone;
	o.wall = wall;
	o.dir = dir;
	o.psi = psi;
	o.e = e_eff;
	o.rip = rm;
	o.land = land;
	o.crest = clamp(f * 0.5 + 0.5, 0.0, 1.0) * smoothstep(0.05, 0.6, e_eff);
	return o;
}

vec3 surf_pos(vec2 p, float t, float st) {
	Wave w = eval_wave(p, t, st);
	return vec3(p.x + w.off.x, sea_level + tide + w.eta, p.y + w.off.y);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wp.xz;
	float t = ocean_time;
	float st = UV.y;
	float margin = window.z > window.x ? shore_window(p) : 100.0;
	// Na vista isométrica, a grade acompanha o jogador por 760 m.
	// A folga cobre a diagonal do anel de 8 m, a maré e o deslocamento
	// da crista. Vértices além dela dispensam as três leituras da onda.
	vec2 scale_xy = abs(vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]));
	vec2 screen = (PROJECTION_MATRIX * (VIEW_MATRIX * vec4(wp, 1.0))).xy;
	bool outside = PROJECTION_MATRIX[3][3] > 0.5 && any(greaterThan(abs(screen), vec2(1.0) + scale_xy * 24.0));
	if (still > 0.5 || margin < -10.0 || outside) {
		v_n = vec3(0.0, 1.0, 0.0);
		v_step = max(st, 1.0);
		v_bed = 100.0;
		v_col = 100.0;
		wpos = wp;
		v_rest = p;
		v_break = 0.0;
		v_zone = 0.0;
		v_wall = 0.0;
		v_shore = vec2(0.0);
		v_phase = vec2(1.0, 0.0);
		v_rip = 0.0;
		v_land = 0.0;
		v_crest = 0.0;
	} else {
		Wave w = eval_wave(p, t, st);
		float edge = smoothstep(8.0, 38.0, margin);
		vec3 s0 = vec3(p.x + w.off.x, sea_level + tide + w.eta, p.y + w.off.y);
		// No horizonte a onda continua a deslocar a malha, mas a normal
		// analítica evita duas avaliações adicionais de toda a arrebentação.
		vec3 swell_normal = normalize(vec3(-w.slope.x, 1.0, -w.slope.y));
		v_n = swell_normal;
		if (st < 3.0 && (cv_weather.z > 0.5 || w.zone > 0.01 || w.wall > 0.1)) {
			float e = clamp(st, 0.5, 2.0);
			vec3 sx = surf_pos(p + vec2(e, 0.0), t, st);
			vec3 sz = surf_pos(p + vec2(0.0, e), t, st);
			vec3 wave_normal = normalize(cross(sz - s0, sx - s0));
			v_n = mix(wave_normal, swell_normal, smoothstep(1.0, 3.0, st));
		}
		v_step = st;
		v_bed = w.bed;
		v_col = v_bed + tide + w.eta;
		wpos = mix(vec3(p.x, sea_level, p.y), s0, edge);
		// A grade do oceano só sofre translação.
		VERTEX += wpos - wp;
		v_rest = p;
		v_break = w.brk * edge;
		v_zone = w.zone * edge;
		v_wall = w.wall * edge;
		v_shore = w.dir;
		v_phase = vec2(cos(w.psi), sin(w.psi));
		v_rip = w.rip;
		v_land = w.land;
		v_crest = w.crest * edge;
	}
}

float h2(vec2 p) {
	return cv_drop_hash(p);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), u.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), u.x), u.y);
}
float cells(vec2 p) {
	// células de bolha (distância ao ponto mais próximo)
	vec2 i = floor(p);
	vec2 f = fract(p);
	float m = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(h2(i + g), h2(i + g + 17.3));
			m = min(m, length(g + o - f));
		}
	}
	return m;
}
float foam_pattern(vec2 p, float t) {
	float a = cells(p * 1.3 + vec2(t * 0.05, -t * 0.04));
	float b = cells(p * 3.1 - vec2(t * 0.09, t * 0.07));
	return clamp(1.0 - (a * 0.65 + b * 0.45), 0.0, 1.0) * 0.8 + vn(p * 0.7 + t * 0.1) * 0.35;
}
float caustic(vec2 p, float t) {
	float c = 0.0;
	vec2 q = p * 0.9;
	c += abs(sin(q.x + sin(q.y * 1.3 + t * 1.1) * 1.4 + t * 0.6));
	c += abs(sin(q.y * 1.1 + sin(q.x * 0.9 - t * 0.9) * 1.6 - t * 0.5));
	return pow(clamp(1.0 - c * 0.5, 0.0, 1.0), 5.0) * 3.0;
}

void fragment() {
	float px = length(fwidth(wpos.xz));
	if (window.z > window.x && shore_window(wpos.xz) < 0.0) discard;
	float t = still > 0.5 ? TIME : ocean_time;
	vec2 p = v_rest;
	float rainfall = max(rain, cv_weather.x);
	float agitation = still > 0.5 ? cv_weather.w : squall;
	vec3 n = v_n;
	vec2 g = vec2(0.0);
	float detail = 1.0 - smoothstep(0.18, 1.25, px);
	if (still < 0.5 && detail > 0.01) {
		for (int i = 0; i < 6; i++) {
			float k = chop_k[i];
			float rest = 1.0 - chop_fade(k, v_step);
			if (rest <= 0.0) continue;
			float a = chop_a[i] * rest * (1.0 - 0.6 * v_zone) * (1.0 - v_land);
			float th2 = k * dot(p, chop_d[i]) - chop_w[i] * t + float(i) * 1.7;
			g += -a * k * sin(th2) * chop_d[i] * (1.0 + 0.25 * squall) * detail;
		}
	}
	float swirl = 0.5;
	if (detail > 0.01) {
		// Uma interpolação com gradiente substitui três leituras de ruído.
		float ripple = 0.025 * clamp(wind / 6.0 + agitation, 0.3, 3.0);
		vec2 mp = (wpos.xz - flow * t) * 2.3 - cv_breeze.xy * (t * 1.1);
		vec3 wavelet = cv_water_noise(mp);
		swirl = mix(0.5, wavelet.x, detail * 0.42);
		g += wavelet.yz * (detail * ripple);
		g += cv_ripples(wpos.xz, px, TIME, rainfall) * 0.28;
	}
	n = normalize(n + vec3(-g.x, 0.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	// espessura da água até o fundo e posição do fundo
	float dz = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	vp.xyz /= vp.w;
	float floor_dist = -vp.z;
	float surf_dist = -VERTEX.z;
	float thick = max(floor_dist - surf_dist, 0.0);
	vec3 floor_w = (INV_VIEW_MATRIX * vec4(vp.xyz, 1.0)).xyz;
	// coluna de água: a da tela, limitada pela do mapa de fundo (fora do relevo não há chão na tela)
	float col_depth = min(max(wpos.y - floor_w.y, 0.0), max(v_bed + tide, 0.0) + 0.6);
	float k = 1.0 - exp(-col_depth * depth_scale);
	// Luz que vem do fundo: atravessa a coluna de água (o caminho é mais longo que a profundidade,
	// porque a câmera olha de lado), perde primeiro o vermelho (absorção por canal) e some no
	// espalhamento (turvação). A água é opaca: o fundo entra só por aqui e nunca de novo pela
	// transparência. Antes entrava duas vezes, e onde o fundo mudava (borda do relevo, piso do mar)
	// aparecia uma faixa no mar.
	float path = col_depth * 1.3;
	vec3 trans = exp(-path * absorb.rgb);
	// A piscina tratada não recebe enxurrada de terra das margens.
	float mud = pool ? 0.0 : cv_sediment(col_depth, agitation, still, length(flow), 1.0 - k, swirl);
	float scat = 1.0 - exp(-path * (turbidity + mud * 1.25));
	scat = clamp(scat + v_rip * 0.35 + v_zone * (1.0 - k) * 0.25, 0.0, 1.0);   // areia em suspensão
	vec3 body = mix(shallow.rgb, deep.rgb, k);
	body = mix(body, murky.rgb, v_rip * 0.55);
	body = mix(body, sandy.rgb, v_zone * (1.0 - k) * 0.35);
	vec2 refr = SCREEN_UV + n.xz * 0.02 * (1.0 - k);
	vec3 under = textureLod(screen_tex, mix(SCREEN_UV, refr, smoothstep(0.0, 0.22, thick)), 0.0).rgb;
	if (k < 0.98 && detail > 0.01 && rainfall < 0.98) {
		under *= 1.0 + caustic(floor_w.xz, t) * (1.0 - k) * (1.0 - v_zone * 0.7) * 0.45 * (1.0 - rainfall) * detail;
	}
	body = cv_storm_color(body, mud, agitation, k, still);
	vec3 col = mix(under * trans, body, scat);

	// espuma
	vec2 ph = normalize(v_phase + vec2(1e-5, 0.0));
	float v_psi = atan(ph.y, ph.x);
	float psi_since = mod(v_psi + TAU_, TAU_);       // 0 = a crista acabou de passar
	float foam = 0.0;
	float sea_part = 1.0 - v_land;
	// O lábio corre sobre a face. Abaixo dele fica uma faixa mais
	// escura, com transmissão azul-esverdeada na parte fina da crista.
	float ahead = smoothstep(-1.2, -0.56, v_psi) * (1.0 - smoothstep(-0.28, 0.0, v_psi));
	float wall = v_wall * sea_part;
	float glass = wall * smoothstep(0.66, 1.0, ph.x) * (1.0 - v_land);
	// A cavidade sob o lábio recebe pouca luz direta. Na câmera isométrica
	// essa faixa e o reflexo na face indicam onde a prancha pode correr.
	float slope = clamp(dot(n.xz, v_shore) * 2.8, 0.0, 1.0);
	float hollow = wall * ahead * (0.48 + 0.52 * slope);
	col = mix(col, vec3(0.008, 0.105, 0.16), hollow * 0.78);
	col = mix(col, vec3(0.024, 0.46, 0.42) * (1.0 - 0.56 * mud), glass * (0.52 - 0.38 * ahead));
	float froth = 0.5;
	float flecks = 0.5;
	if (v_break + v_zone > 0.01 && detail > 0.01) {
		// Dois ritmos: bolhas lançadas para a frente e flocos que
		// ficam na esteira. Fase local evita saltos ao mudar a direção.
		vec2 spit = wpos.xz - 2.8 * v_shore * sin(v_psi) - cv_breeze.xy * (0.25 * t);
		froth = cv_water_noise(spit * 1.28).x;
		froth = mix(froth, cv_water_noise(spit * 3.9).x, 0.30);
		if (px < 0.18) {
			vec2 drift = v_shore * (0.22 * sin(v_psi * 2.0) + 0.3 * froth);
			vec2 bubbles = (spit + drift) * 10.5;
			flecks = mix(vn(bubbles), 0.5, smoothstep(0.035, 0.18, px));
		}
	}
	// Espuma concentrada na crista. Depois da quebra ficam redemoinhos
	// que se desfazem, deixando aparecer a água por baixo.
	float lace = clamp(0.60 * froth + 0.40 * flecks, 0.0, 1.0);
	float lip = 1.0 - smoothstep(0.08, 0.41, abs(v_psi + 0.035) - (lace - 0.5) * 0.56);
	foam += v_break * lip * (0.56 + 0.68 * lace) * sea_part;
	float wash = exp(-psi_since * 1.7) * (0.18 + 1.06 * lace);
	foam += v_zone * (wash + 0.065) * sea_part;
	// linha de espuma só na pontinha da água (a lâmina do espraiamento é transparente)
	foam += (1.0 - smoothstep(0.0, 0.14, v_col)) * 0.75;        // renda na ponta do espraiamento
	foam += cv_contact(thick, agitation, swirl) * sea_part;
	float wake = cv_wake_foam(wpos.xz);
	float ws = clamp(wind / 12.0, 0.0, 1.0);
	foam += smoothstep(0.55, 1.0, v_crest) * ws * (0.45 - 0.33 * wall) * sea_part;
	if (squall > 0.01 && still < 0.5) {
		float spray = vn(wpos.xz * vec2(0.33, 0.66) - cv_breeze.xy * t * 0.6);
		float crest = smoothstep(0.40, 0.87, v_crest + spray * 0.28);
		foam += squall * (0.6 * crest * sea_part + v_zone * 0.24);
	}
	foam *= 1.0 - 0.8 * v_rip;
	foam += wake;
	foam *= 1.0 - 0.7 * still;          // lago e piscina: só um fio de espuma na beira e no rastro
	foam = clamp(foam, 0.0, 1.6);
	// As 18 células de bolhas só são necessárias na espuma próxima.
	float fp = 0.5;
	if (foam > 0.01 && detail > 0.01) {
		float coarse = vn(wpos.xz * 0.84 + cv_breeze.xy * (t * 0.23));
		fp = 0.26 + coarse * 0.58;
		if (cv_weather.z > 1.5 && px < 0.24) {
			vec2 advected = wpos.xz - cv_breeze.xy * (t * 0.18);
			fp = mix(foam_pattern(advected, t), fp, smoothstep(0.08, 0.24, px));
		}
	}
	float churn = clamp(v_break * lip + v_zone * wash, 0.0, 1.0) * sea_part;
	fp = mix(fp, clamp(0.50 * fp + 0.50 * lace, 0.0, 1.0), churn);
	float foam_v = smoothstep(1.0 - foam * 0.75, 1.15 - foam * 0.75, fp) * min(foam * 1.4, 1.0);
	foam_v *= 1.0 - churn * 0.80 * (1.0 - smoothstep(0.20, 0.64, lace));
	foam_v = max(foam_v, v_break * lip * (0.22 + 0.63 * lace) * sea_part * (1.0 - v_rip));
	foam_v = max(foam_v, min(wake, 1.0) * (0.38 + 0.46 * fp) * (1.0 - 0.7 * still));
	vec3 bubbles_color = mix(vec3(0.44, 0.76, 0.78), vec3(1.0), smoothstep(0.19, 0.68, lace));
	col = mix(col, foam_color.rgb * (0.86 + 0.14 * fp) * mix(vec3(1.0), bubbles_color, churn), foam_v * (0.8 + 0.2 * fp));

	ALBEDO = col;
	// aspereza das ondinhas que nem a malha nem a normal alcançam (Cox-Munk: a inclinação média
	// cresce com o vento); sem isso o sol vira manchas brancas estouradas em vez de cintilar
	float micro = 0.5 * pow(0.003 + 0.00512 * wind, 0.25);
	ROUGHNESS = mix(micro + rainfall * 0.06, 0.7, foam_v);
	SPECULAR = 0.36;   // F0 da água ~0,02
	BACKLIGHT = vec3(0.08, 0.42, 0.36) * (v_crest + 0.65 * glass) * (1.0 - foam_v) * (1.0 - k * 0.5);
	float edge = smoothstep(0.0, 0.12, thick) * mix(1.0, 0.55, v_land * (1.0 - foam_v));
	ALPHA = edge;
}

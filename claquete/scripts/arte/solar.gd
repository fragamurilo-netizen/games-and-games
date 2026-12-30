class_name Solar
extends RefCounted
## A luz do mundo isométrico, calculada ponto a ponto na placa de vídeo.
## Junto com a cor de cada peça vem um mapa que diz a qual face cada ponto pertence. Com a equação da face o shader acha o
## lugar do ponto no mundo, em metros, e aí tudo é conta de verdade: o sol do horário, a sombra de um prédio no outro (andando
## na planta de alturas do lote), o canto que escurece, a luz dos postes, o tijolo, a telha, a grama e o vidro.

const MAT := {"liso": 0, "reboco": 1, "tijolo": 2, "telha": 3, "zinco": 4, "asfalto": 5, "calcada": 6, "grama": 7, "madeira": 8, "folha": 9, "vidro": 10, "agua": 11, "laje": 12,
	"metal": 13, "pedra": 14, "terra": 15, "areia": 16, "tecido": 17, "faixa": 18, "assoalho": 19, "ceramica": 20, "feltro": 21}

const CODIGO := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D planos : filter_nearest, repeat_disable;
uniform float n_planos = 0.0;
uniform vec2 canto; uniform float esc = 20.0; uniform vec2 origem; uniform float geo_y = 0.0; uniform float geo_k = 1.0;
uniform sampler2D alturas : filter_linear, repeat_disable;
uniform sampler2D lampadas : filter_linear, repeat_disable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 sol = vec3(-0.3, 0.7, 0.7); uniform vec3 cor_sol = vec3(1.2); uniform vec3 ceu = vec3(0.4); uniform vec3 rebate = vec3(0.1);
uniform float noite = 0.0; uniform float t = 0.0; uniform float molhado = 0.0; uniform bool sombras = true; uniform float realce = 0.0;
uniform vec4 foco = vec4(0.0); uniform float amplia = 1.0; uniform float topo = 25.5; uniform float passo = 1.0; uniform bool campo = false; uniform vec4 buraco = vec4(0.0); uniform float cresce = 0.052; uniform float teto = 25.5; uniform vec2 meio = vec2(0.0);
const vec3 D = vec3(1.0, 1.0, 0.8164);
varying vec4 tom; varying vec2 lugar;

void vertex(){ tom = COLOR; lugar = VERTEX; }

vec3 alt2(vec2 p){                                   // onde a peça termina, onde começa e quanto dela há aqui
	vec2 u = (p - area.xy) / area.zw;
	if (u.x < 0.0 || u.y < 0.0 || u.x > 1.0 || u.y > 1.0) return vec3(0.0);
	return textureLod(alturas, u, 0.0).rgb * vec3(topo, topo, 1.0);
}

float alt(vec2 p, float z){ vec3 a = alt2(p); return a.y > z + 1.2 * passo ? 0.0 : a.x; }

bool acha(ivec2 q, sampler2D tx, ivec2 lim, out float id){
	q = clamp(q, ivec2(0), lim - 1);
	vec4 g = texelFetch(tx, q + ivec2(0, int(geo_y)), 0) * 255.0;
	vec3 v = floor(g.rgb + 0.5);
	id = v.r + v.g * 256.0;
	return g.a > 250.0 && id >= 1.0 && id <= n_planos && abs(mod(v.r * 7.0 + v.g * 31.0 + 97.0, 256.0) - v.b) < 0.5;
}

float linha(float x, float larg, float px){          // risco de junta, que some quando fica menor que um ponto da tela
	float d = min(fract(x), 1.0 - fract(x));
	return (1.0 - smoothstep(larg, larg + px * 1.2, d)) * clamp(1.2 - px * 2.4, 0.0, 1.0);
}

void material(float m, vec3 P, inout vec3 n, inout vec3 cor, float px, float sem, inout float brilho, inout float liso){
	vec2 u = abs(n.z) > 0.92 ? P.xy : (abs(n.y) > abs(n.x) ? vec2(P.x, P.z * (n.z > 0.1 ? 1.6 : 1.0)) : vec2(P.y, P.z * (n.z > 0.1 ? 1.6 : 1.0)));
	vec4 g = texture(ruido, u * 0.045 + sem * 0.13);     // manchas largas
	vec4 h = texture(ruido, u * 0.31 + sem * 0.37);      // miúdo
	vec4 f = texture(ruido, u * 1.7);                    // grão
	vec3 ex = abs(n.z) > 0.92 ? vec3(1, 0, 0) : (abs(n.y) > abs(n.x) ? vec3(1, 0, 0) : vec3(0, 1, 0));
	vec3 ey = abs(n.z) > 0.92 ? vec3(0, 1, 0) : vec3(0, 0, 1);
	vec2 rel = vec2(0.0);
	if (m < 0.5){ cor *= 0.97 + 0.06 * h.r; }
	else if (m < 1.5){                                    // reboco: mancha de chuva que escorre e pé de parede sujo
		float escorre = texture(ruido, vec2(u.x * 0.55, u.y * 0.03) + sem).g;
		cor *= 0.88 + 0.15 * g.r + 0.09 * h.g + 0.05 * (f.a - 0.5);
		cor *= 1.0 - 0.1 * smoothstep(0.58, 0.82, escorre) * smoothstep(0.45, 0.7, g.b);
		if (abs(n.z) < 0.3) cor *= mix(vec3(0.78, 0.74, 0.68), vec3(1.0), smoothstep(0.0, 0.9, P.z + (h.r - 0.5) * 0.7));
		rel = (h.rg - 0.5) * 0.12;
	}
	else if (m < 2.5){
		vec2 b = u / vec2(0.62, 0.24);
		b.x += mod(floor(b.y), 2.0) * 0.5;
		float k = texture(ruido, (floor(b) + 0.5) / 256.0 * 7.0).a;
		float j = max(linha(b.x, 0.045, px / 0.62), linha(b.y, 0.09, px / 0.24));
		float perto = clamp(1.5 - px * 9.0, 0.0, 1.0);
		cor *= mix(1.0, 0.74 + 0.46 * k, 0.3 + 0.7 * perto) * (0.9 + 0.2 * g.r);
		cor = mix(cor, vec3(0.6, 0.55, 0.48) * (0.35 + dot(cor, vec3(0.5))), j * 0.62);
		rel = vec2(0.0, 0.5 - fract(b.y)) * 0.25 * perto + (h.rg - 0.5) * 0.1;
	}
	else if (m < 3.5){
		vec2 b = u / vec2(0.36, 0.42);
		float onda = abs(fract(b.x) - 0.5) * 2.0;
		float perto = clamp(1.7 - px * 6.0, 0.0, 1.0);
		float k = texture(ruido, (floor(b) + 0.5) / 256.0 * 5.0).a;
		cor *= mix(1.0, 0.72 + 0.4 * k, 0.35 + 0.65 * perto) * (0.86 + 0.26 * g.g);
		cor *= 1.0 - 0.42 * perto * (1.0 - smoothstep(0.0, 0.3, fract(b.y))) - 0.24 * perto * onda * onda;
		rel = vec2((fract(b.x) - 0.5) * 0.9, 0.0) * perto;
	}
	else if (m < 4.5){                                    // chapa ondulada com ferrugem na emenda
		float x = u.x / 0.34;
		float perto = clamp(1.5 - px * 6.0, 0.0, 1.0);
		rel = vec2(sin(x * 6.2832) * 0.5 * perto, 0.0);
		float emenda = linha(u.y / 2.4, 0.012, px / 2.4);
		cor *= 0.88 + 0.2 * g.r + 0.06 * (f.a - 0.5);
		cor = mix(cor, vec3(0.26, 0.1, 0.045), smoothstep(0.6, 0.85, h.r * 0.6 + g.g * 0.5) * 0.45);
		cor *= 1.0 - 0.3 * emenda;
		brilho = 0.35; liso = 24.0;
	}
	else if (m < 5.5){                                    // asfalto: pedrisco, remendo, trinca, marca de pneu
		cor *= 0.8 + 0.22 * g.r + 0.3 * (f.a - 0.5) * clamp(1.3 - px * 5.0, 0.2, 1.0) + 0.1 * h.b;
		float tr = abs(texture(ruido, u * 0.09).b - 0.5);
		cor *= 1.0 - 0.38 * (1.0 - smoothstep(0.004, 0.012 + px * 0.08, tr)) * clamp(1.2 - px * 4.0, 0.0, 1.0);
		cor = mix(cor, cor * 0.62, smoothstep(0.66, 0.72, texture(ruido, floor(u * 0.19) * 0.137).a) * smoothstep(0.4, 0.5, g.b) * 0.55);
		rel = (f.rg - 0.5) * 0.22;
		brilho = 0.1 + molhado * 0.9; liso = mix(9.0, 60.0, molhado);
	}
	else if (m < 6.5){
		vec2 b = u / 1.5;
		float k = texture(ruido, (floor(b) + 0.5) / 256.0 * 9.0).a;
		float j = max(linha(b.x, 0.012, px / 1.5), linha(b.y, 0.012, px / 1.5));
		cor *= 0.86 + 0.13 * k + 0.12 * g.r + 0.1 * (f.a - 0.5);
		cor *= 1.0 - 0.4 * j;
		cor = mix(cor, cor * vec3(0.72, 0.7, 0.62), smoothstep(0.58, 0.8, h.r) * 0.5);
	}
	else if (m < 7.5){                                    // grama: tufos, falhas secas e o corte em faixas
		float faixa_ = smoothstep(0.45, 0.55, abs(fract((u.x + u.y) * 0.16) - 0.5) * 2.0);
		float fio = texture(ruido, u * vec2(1.3, 0.75)).a;
		float perto = clamp(1.4 - px * 4.0, 0.15, 1.0);
		cor *= 0.78 + 0.32 * g.r + (fio - 0.5) * 0.6 * perto + 0.05 * faixa_;
		cor = mix(cor, vec3(0.34, 0.3, 0.1) * 0.9, smoothstep(0.58, 0.86, g.g) * 0.45);
		cor = mix(cor, cor * vec3(0.5, 0.72, 0.5), smoothstep(0.5, 0.8, h.b) * 0.5);
		rel = (texture(ruido, u * 0.9).rg - 0.5) * 0.7 * perto;
	}
	else if (m < 8.5){
		float tab = u.y / 0.22;
		float k = texture(ruido, vec2(floor(tab) * 0.071, sem)).a;
		float veio = texture(ruido, vec2(u.x * 0.16 + k, u.y * 2.6)).r;
		cor *= (0.78 + 0.3 * k) * (0.82 + 0.36 * veio);
		cor *= 1.0 - 0.45 * linha(tab, 0.05, px / 0.22);
		brilho = 0.12; liso = 14.0;
	}
	else if (m < 9.5){                                    // copa: cachos de folha que pegam luz cada um do seu jeito
		vec2 v = vec2((P.x - P.y) * 0.8165, P.z - (P.x + P.y) * 0.4082);
		vec3 a = texture(ruido, v * 0.36).rgb;
		vec3 b = texture(ruido, v * 0.95 + 0.3).rgb;
		vec3 c = texture(ruido, v * 1.9 + 0.7).rgb;
		float perto = clamp(1.5 - px * 5.0, 0.25, 1.0);
		n = normalize(n + (a - 0.5) * 1.5 + (b - 0.5) * 1.5 * perto + (c - 0.5) * 0.8 * perto);
		float o = (a.r - 0.5) * 0.9 + (b.g - 0.5) * 1.1 + (c.b - 0.5) * 0.7 * perto;
		cor *= clamp(0.95 + o * 1.1, 0.35, 1.7);
		cor = mix(cor, cor * vec3(1.35, 1.2, 0.55), smoothstep(0.1, 0.5, o) * 0.5);
		brilho = 0.06; liso = 6.0;
	}
	else if (m < 10.5){ brilho = 1.0; liso = 90.0; }
	else if (m < 11.5){
		vec2 w = texture(ruido, u * 0.16 + vec2(t * 0.02, -t * 0.014)).rg + texture(ruido, u * 0.29 - vec2(t * 0.017, t * 0.023)).gb - 1.0;
		n = normalize(n + vec3(w * 0.75, 0.0));
		cor *= 0.8 + 0.5 * dot(w, vec2(0.5));
		brilho = 1.2; liso = 70.0;
	}
	else if (m < 12.5){                                   // laje de cobertura: manta, brita e poça seca
		cor *= 0.82 + 0.2 * g.r + 0.14 * (f.a - 0.5);
		cor *= 1.0 - 0.18 * linha(u.y / 1.9, 0.012, px / 1.9);
		cor = mix(cor, cor * vec3(0.7, 0.72, 0.74), smoothstep(0.55, 0.75, g.b) * 0.55);
	}
	else if (m < 13.5){ cor *= 0.93 + 0.12 * h.r; brilho = 0.7; liso = 34.0; }
	else if (m < 14.5){
		vec2 b = u / vec2(1.05, 0.62);
		b.x += mod(floor(b.y), 2.0) * 0.5;
		float k = texture(ruido, (floor(b) + 0.5) / 256.0 * 11.0).a;
		cor *= (0.76 + 0.34 * k) * (0.84 + 0.3 * h.r);
		cor *= 1.0 - 0.45 * max(linha(b.x, 0.03, px / 1.05), linha(b.y, 0.05, px / 0.62));
		rel = (h.rg - 0.5) * 0.6;
	}
	else if (m < 16.5){                                   // terra e areia
		cor *= 0.8 + 0.26 * g.r + 0.24 * (f.a - 0.5) + 0.1 * h.g;
		rel = (h.rg - 0.5) * 0.7;
	}
	else if (m < 17.5){ rel = (h.rg - 0.5) * 0.45; cor *= 0.9 + 0.18 * h.g; }
	else if (m > 18.5 && m < 19.5){                       // tábua corrida encerada: veio, fresta e reflexo
		float tab = u.y / 0.32;
		float k = texture(ruido, vec2(floor(tab) * 0.071, 0.3)).a;
		float veio = texture(ruido, vec2(u.x * 0.11 + k * 3.0, u.y * 1.9)).r;
		float fino = texture(ruido, vec2(u.x * 0.4 + k * 5.0, u.y * 6.0)).g;
		cor *= (0.84 + 0.26 * k) * (0.74 + 0.36 * veio + 0.16 * fino);
		cor *= 1.0 - 0.5 * max(linha(tab, 0.025, px / 0.32), linha(u.x / 2.6 + k * 3.0, 0.004, px / 2.6));
		brilho = 0.55; liso = 26.0;
	}
	else if (m > 19.5 && m < 20.5){ cor *= 0.9 + 0.14 * h.r + 0.06 * g.g; brilho = 0.8; liso = 48.0; }
	else if (m > 20.5){ cor *= 0.84 + 0.2 * h.g + 0.22 * (f.a - 0.5); rel = (f.rg - 0.5) * 0.25; }
	else { cor = mix(cor * (0.9 + 0.2 * g.r), vec3(0.16, 0.165, 0.175), smoothstep(0.5, 0.74, h.r * 0.55 + f.a * 0.45) * 0.55); }   // tinta gasta no asfalto
	n = normalize(n + ex * rel.x + ey * rel.y);
}

vec3 sombreia(vec3 cor, float id, bool tem, vec2 tex, float px, vec2 frag){
	vec3 n = normalize(vec3(0.2, 0.75, 0.6));
	vec3 P = vec3(origem, 1.0);
	float brilho = 0.0; float liso = 12.0; float m = 0.0;
	vec2 s = (tex - canto) / esc;
	vec3 P0 = vec3((s.x / 0.8165 + s.y / 0.4082) * 0.5, (s.y / 0.4082 - s.x / 0.8165) * 0.5, 0.0);
	if (tem){
		vec4 a = texelFetch(planos, ivec2(int(id) - 1, 0), 0);
		vec4 b = texelFetch(planos, ivec2(int(id) - 1, 1), 0);
		m = b.y;
		float k = 0.0;
		if (b.x < 0.5){ n = a.xyz; k = (a.w - dot(n, P0)) / dot(n, D); P = P0 + D * k; }
		else if (b.x < 1.5 || b.x > 2.5){
			vec2 w = P0.xy - a.xy;
			float h = w.x + w.y;
			k = (-2.0 * h + sqrt(max(4.0 * h * h - 8.0 * (dot(w, w) - a.z * a.z), 0.0))) * 0.25;
			P = P0 + D * k;
			n = normalize(vec3((P.xy - a.xy) / a.z, b.w));
		}
		else {
			vec3 w = P0 - a.xyz;
			float h = dot(w, D); float dd = dot(D, D);
			k = (-h + sqrt(max(h * h - dd * (dot(w, w) - a.w * a.w), 0.0))) / dd;
			P = P0 + D * k;
			n = normalize(P - a.xyz);
		}
		vec3 no = n;
		P = P * amplia + vec3(origem, 0.0);
		material(m, P, n, cor, px * amplia, b.z, brilho, liso);
		if (dot(n, D) < 0.05) n = no;
	}
	else if (campo){ tem = true; n = vec3(0.0, 0.0, 1.0); P = P0; material(7.0, P, n, cor, px, 0.3, brilho, liso); }
	else {                                                  // fio, antena, gato: sem face própria, usa o meio da peça
		P = P0 + D * ((meio.x + meio.y - P0.x - P0.y) * 0.5);
		P = P * amplia + vec3(origem, 0.0);
		n = normalize(vec3(0.45, 0.6, 0.66));
		tem = P.z > 0.05;
	}
	float som = 1.0;
	float oc = 1.0;
	vec3 base = P + n * (m > 8.5 && m < 9.5 ? 0.6 : 0.36) * passo + vec3(n.xy * 0.06, 0.0);
	if (sombras && tem){
		if (dot(n, sol) > 0.0){
			float d = 0.12 * passo;
			for (int i = 0; i < 64; i++){
				vec3 v = base + sol * d;
				if (v.z > teto) break;
				float anda = 0.14 * passo + d * cresce;
				vec3 a = alt2(v.xy);
				float w = 0.06 * passo + 0.045 * d;
				float bate;
				if (a.y > 0.1){                                       // peça suspensa: a luz passa por baixo
					float c = max(a.z, 0.05);
					bate = smoothstep(0.25, 0.75, a.z) * smoothstep(-w, w, a.x / c - v.z) * smoothstep(-w, w, v.z + sol.z * anda * 0.5 - a.y / c);
				}
				else bate = smoothstep(-w * 0.8, w * 1.2, a.x - v.z);
				som = min(som, 1.0 - bate);
				if (som < 0.02) break;
				d += anda;
			}
		}
		for (int i = 0; i < 8; i++){
			float a = 0.785 * float(i) + 0.4;
			vec2 r = vec2(cos(a), sin(a));
			float r1 = 0.55 * passo; float r2 = 1.9 * passo;
			float o1 = clamp((alt(base.xy + r * r1, P.z) - P.z - 0.12 * passo) / (r1 * 2.2), 0.0, 1.0);
			float o2 = clamp((alt(base.xy + r * r2, P.z) - P.z - 0.12 * passo) / (r2 * 1.9), 0.0, 1.0);
			oc -= 0.075 * o1 + 0.062 * o2;
		}
		oc = clamp(oc, 0.22, 1.0);
	}
	float nl = max(dot(n, sol), 0.0);
	float perto = 1.0;
	if (foco.w > 0.0){                                       // refletor: cheio no miolo da cena, some para a borda
		perto = 1.0 - smoothstep(foco.z, foco.w, length(P.xy - foco.xy) + max(P.z - 2.5, 0.0) * 0.5);
		som *= perto;
	}
	if (m > 8.5 && m < 9.5) nl = mix(nl, 0.35 + 0.65 * nl, 0.45);                 // folha deixa passar luz
	vec3 luz = cor_sol * nl * som;
	luz += ceu * oc * (0.62 + 0.38 * n.z) * (0.45 + 0.55 * perto);
	luz += rebate * oc * clamp(0.55 - 0.5 * n.z, 0.0, 1.0) * exp(-max(P.z, 0.0) * 0.16);
	vec3 lamp = vec3(0.0);
	if (noite > 0.01 && tem){
		vec2 lu = (P.xy + n.xy * 0.6 - area.xy) / area.zw;
		lamp = textureLod(lampadas, lu, 0.0).rgb;
		lamp = lamp * lamp * 2.3 * noite * (0.55 + 0.45 * max(n.z, 0.0) + 0.3 * max(n.y, 0.0)) * exp(-max(P.z - 3.2, 0.0) * 0.42) * mix(oc, 1.0, 0.4);
		luz += lamp;
	}
	vec3 fim = cor * luz;
	vec3 olho = normalize(D);
	if (brilho > 0.0){
		vec3 mei = normalize(sol + olho);
		float es = pow(max(dot(n, mei), 0.0), liso) * (liso + 8.0) * 0.02;
		fim += cor_sol * som * es * brilho * 0.5 + lamp * brilho * 0.12;
	}
	if (m > 9.5 && m < 11.5){                                                       // vidro e água refletem o céu e as nuvens
		vec3 r = reflect(-olho, n);
		float nuv = texture(ruido, r.xz * 0.35 + P.xy * vec2(0.021, 0.027) + P.z * 0.03).r;
		vec3 refl = ceu * mix(1.1, 2.6, smoothstep(0.42, 0.66, nuv)) + cor_sol * 0.12 * som;
		fim = mix(fim * 0.62, refl, m < 10.5 ? 0.42 : 0.3);
	}
	fim += realce * cor * 0.3;
	return fim / (1.0 + max(max(fim.r, max(fim.g, fim.b)) - 0.72, 0.0) * 0.72);
}

void fragment(){
	vec4 c = campo ? vec4(tom.rgb, 1.0) : texture(TEXTURE, UV);
	ivec2 dim = ivec2(1.0 / TEXTURE_PIXEL_SIZE + 0.5);
	vec2 tex = campo ? lugar : UV / TEXTURE_PIXEL_SIZE;
	float pt = max(length(dFdx(tex)), 0.02);
	float px = pt / esc;                                    // quantos metros cabem em um ponto da tela
	if (buraco.z > 0.0){                                     // o que outro chão cobre nem é calculado
		vec2 s = (tex - canto) / esc;
		vec2 g = vec2(s.x / 0.8165 + s.y / 0.4082, s.y / 0.4082 - s.x / 0.8165) * 0.5 - buraco.xy;
		if (g.x > 0.0 && g.y > 0.0 && g.x < buraco.z && g.y < buraco.w) c.a = 0.0;
	}
	if (c.a > 0.003){
		vec3 cor = pow(c.rgb, vec3(2.2));
		ivec2 lim = ivec2(int(float(dim.x) * geo_k), dim.y - int(geo_y));
		float ia = 0.0; float ib = 0.0;
		bool ta = false; bool tb = false;
		if (!campo){                                         // duas leituras por ponto: na divisa entre faces a luz sai misturada, sem serrilha
			vec2 meia = vec2(0.3, 0.27) * max(pt, 0.8);
			ivec2 qa = ivec2((tex - meia) * geo_k); ivec2 qb = ivec2((tex + meia) * geo_k);
			ta = acha(qa, TEXTURE, lim, ia) || acha(qa + ivec2(-1, 0), TEXTURE, lim, ia) || acha(qa + ivec2(0, -1), TEXTURE, lim, ia) || acha(qa + ivec2(0, 1), TEXTURE, lim, ia) || acha(qa + ivec2(1, 0), TEXTURE, lim, ia);
			tb = acha(qb, TEXTURE, lim, ib) || acha(qb + ivec2(1, 0), TEXTURE, lim, ib) || acha(qb + ivec2(0, 1), TEXTURE, lim, ib) || acha(qb + ivec2(0, -1), TEXTURE, lim, ib) || acha(qb + ivec2(-1, 0), TEXTURE, lim, ib);
			if (!ta){ ta = tb; ia = ib; }
			if (!tb){ tb = ta; ib = ia; }
		}
		vec3 fim = sombreia(cor, ia, ta, tex, px, FRAGCOORD.xy);
		if (abs(ia - ib) > 0.5) fim = mix(fim, sombreia(cor, ib, tb, tex, px, FRAGCOORD.xy), 0.5);
		c.rgb = pow(max(fim, vec3(0.0)), vec3(1.0 / 2.2));
	}
	COLOR = campo ? vec4(c.rgb, c.a) : vec4(c.rgb * tom.rgb, c.a * tom.a);
}
"""

## Sem sombra projetada: para placa de vídeo fraca ou desenho por processador. Liga sozinho quando a cena engasga.
static var leve := false
static var _shader: Shader
static var _ruido: ImageTexture


## Desenho feito pelo processador (servidor de testes, máquina sem placa) fica com o lote pintado, sem conta por ponto.
static func ligado() -> bool:
	if trava: return true
	var placa := RenderingServer.get_video_adapter_name().to_lower()
	return not ("llvmpipe" in placa or "softpipe" in placa or "swiftshader" in placa or "basic render" in placa)


## Mede os quadros enquanto uma cena iluminada está na tela. Abaixo de 22 por segundo, tira a sombra projetada (a luz e os materiais ficam).
static var trava := false       ## as fotos e o vídeo de divulgação pedem a qualidade cheia
static var _lento := 0.0


static func vigia(dt: float) -> bool:
	if leve or trava: return false
	_lento = clampf(_lento + (dt if dt > 1.0 / 22.0 else -dt * 2.0), 0.0, 5.0)
	if _lento < 4.0: return false
	leve = true
	return true


static func limpa() -> void:
	_shader = null
	_ruido = null


static func shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODIGO
	return _shader


## Quatro ruídos sem emenda numa textura só, com as versões menores prontas: de longe a textura some sozinha, sem chiar.
static func ruido() -> ImageTexture:
	if _ruido: return _ruido
	var canais := []
	for k in 4:
		var r := FastNoiseLite.new()
		r.seed = 31 + k * 7
		if k < 3:
			r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			r.frequency = [0.024, 0.031, 0.02][k]
			r.fractal_octaves = 4
		else:
			r.noise_type = FastNoiseLite.TYPE_VALUE
			r.frequency = 0.9
			r.fractal_type = FastNoiseLite.FRACTAL_NONE
		var im := r.get_seamless_image(256, 256)
		im.convert(Image.FORMAT_L8)
		canais.append(im.get_data())
	var b := PackedByteArray(); b.resize(256 * 256 * 4)
	for i in 65536:
		for k in 4: b[i * 4 + k] = canais[k][i]
	var fim := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, b)
	fim.generate_mipmaps()
	_ruido = ImageTexture.create_from_image(fim)
	return _ruido


## Onde está o sol (ou a lua) e a cor de tudo a cada hora: {sol, cor, ceu, rebate, noite}.
static func do_dia(h: float) -> Dictionary:
	h = fposmod(h, 24.0)
	var noite := 1.0 - smoothstep(5.0, 7.3, h) if h < 12.0 else smoothstep(17.6, 19.8, h)
	var u := clampf((h - 5.6) / 13.2, 0.0, 1.0)
	var az := deg_to_rad(lerpf(2.0, 138.0, u))
	var sobe := 0.3 + 0.95 * sin(PI * u)
	var sol := Vector3(cos(az), sin(az), sobe).normalized()
	var baixo := 1.0 - clampf(sin(PI * u) * 1.55, 0.0, 1.0)          # perto do horizonte a luz é laranja
	var cor := Color(1.62, 1.46, 1.2).lerp(Color(1.9, 0.86, 0.34), baixo) * (1.0 - smoothstep(0.35, 0.8, noite))
	var ceu := Color(0.36, 0.43, 0.56).lerp(Color(0.42, 0.33, 0.44), baixo * 0.8)
	if noite > 0.5:
		sol = Vector3(-0.52, 0.5, 0.86).normalized()
		cor = Color(0.13, 0.19, 0.4) * smoothstep(0.55, 1.0, noite)
	ceu = ceu.lerp(Color(0.05, 0.075, 0.19), noite)
	return {"sol": sol, "cor": cor, "ceu": ceu, "rebate": Color(0.26, 0.21, 0.14).lerp(Color(0.02, 0.02, 0.04), noite), "noite": noite}


# ---------------------------------------------------------------- o que cada peça leva

## Junta a cor e o mapa de faces numa imagem só: a cor em cima, o mapa embaixo (reduzido por k).
static func empilha(cor: Image, i: Iso, vb: Rect2, k := 1.0) -> Dictionary:
	var w := cor.get_width()
	var h := cor.get_height()
	var g := i.geo.imagem(int(w * k), int(h * k), vb, false)
	g.convert(Image.FORMAT_RGBA8)
	cor.convert(Image.FORMAT_RGBA8)
	var tudo := Image.create_empty(w, h + g.get_height(), false, Image.FORMAT_RGBA8)
	tudo.blit_rect(cor, Rect2i(0, 0, w, h), Vector2i.ZERO)
	tudo.blit_rect(g, Rect2i(Vector2i.ZERO, g.get_size()), Vector2i(0, h))
	tudo.generate_mipmaps()
	var n := maxi(i.planos.size() / 8, 1)
	var f := PackedFloat32Array(); f.resize(n * 8)
	for q in i.planos.size() / 8:
		for j in 4:
			f[q * 4 + j] = i.planos[q * 8 + j]
			f[(n + q) * 4 + j] = i.planos[q * 8 + 4 + j]
	return {"img": tudo, "planos": Image.create_from_data(n, 2, false, Image.FORMAT_RGBAF, f.to_byte_array()), "n": i.planos.size() / 8, "h": h, "w": w, "k": k}


## A peça vista de cima: vermelho é a altura, verde é onde ela começa. Quem é mais alto fica por cima.
static func planta(i: Iso, r: Rect2, por_metro: float, topo: float) -> Image:
	var v := i.tampas.duplicate()
	v.sort_custom(func(a, b): return a.z < b.z)
	for q in v.size():                 # máquina em cima da laje não abre buraco no prédio
		var t: Dictionary = v[q]
		if t.baixo < 0.15: continue
		t.baixo = maxf(minf(t.baixo, t.z - 0.8), 0.12)      # peça fina demais some entre dois passos da sombra
		var c := Vector2.ZERO
		var a := _area(t.v)
		for p in t.v: c += p
		c /= t.v.size()
		for k in q:
			if v[k].z >= t.baixo - 0.35 and v[k].baixo < t.baixo and _area(v[k].v) > a * 0.6 and Geometry2D.is_point_in_polygon(c, v[k].v): t.baixo = v[k].baixo
	var s := Svg.new()
	for q in v:
		var g := clampf(q.baixo / topo, 0.0, 1.0)
		var c := Color(clampf(q.z / topo, 0.0, 1.0), g, 1.0)
		if q.has("a"): s.forma(Svg.reta(q.v), s.linear(q.a, q.b, [[0.0, Color(clampf(q.menor / topo, 0.0, 1.0), g, 1.0)], [1.0, c]]))
		else: s.pinta(Svg.reta(q.v), c)
	var im := s.imagem(maxi(int(r.size.x * por_metro), 1), maxi(int(r.size.y * por_metro), 1), r, false)
	im.convert(Image.FORMAT_RGBA8)
	return im


static func _area(v: PackedVector2Array) -> float:
	var a := 0.0
	for k in v.size(): a += v[k].cross(v[(k + 1) % v.size()])
	return absf(a) * 0.5

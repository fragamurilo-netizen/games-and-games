shader_type spatial;
// Bolas pintadas por pixel a partir do ponto na esfera: gomos e costuras de verdade, sem serrilhado de face.
// tipo: 0 futebol/handebol (32 gomos), 1 basquete/polo (canais), 2 vôlei (18 gomos), 3 tênis, 4 beisebol/softbol,
// 5 críquete, 6 golfe/hóquei (covinhas), 7 lisa (mesa, lacrosse), 8 squash, 20 rúgbi, 21 bola oval de couro com cadarço.
global uniform float stadium_rain;
uniform sampler2D sponsor : filter_linear_mipmap, repeat_disable;
uniform int tipo = 0;
uniform vec3 c1 : source_color = vec3(1.0);
uniform vec3 c2 : source_color = vec3(0.05);
uniform vec3 c3 : source_color = vec3(1.0);
uniform vec3 esc = vec3(1.0);
uniform float rug = 0.45;
varying vec3 on;

const float G = 1.618034;
const vec3 PV[12] = vec3[](vec3(0, 1, G), vec3(0, 1, -G), vec3(0, -1, G), vec3(0, -1, -G), vec3(1, G, 0), vec3(1, -G, 0),
	vec3(-1, G, 0), vec3(-1, -G, 0), vec3(G, 0, 1), vec3(G, 0, -1), vec3(-G, 0, 1), vec3(-G, 0, -1));
const float IG = 0.618034;
const vec3 HV[20] = vec3[](vec3(1, 1, 1), vec3(1, 1, -1), vec3(1, -1, 1), vec3(1, -1, -1), vec3(-1, 1, 1), vec3(-1, 1, -1), vec3(-1, -1, 1), vec3(-1, -1, -1),
	vec3(0, G, IG), vec3(0, G, -IG), vec3(0, -G, IG), vec3(0, -G, -IG), vec3(IG, 0, G), vec3(IG, 0, -G), vec3(-IG, 0, G), vec3(-IG, 0, -G),
	vec3(G, IG, 0), vec3(G, -IG, 0), vec3(-G, IG, 0), vec3(-G, -IG, 0));

float h3(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	on = normalize(VERTEX / esc);
}

void fragment() {
	vec3 n = normalize(on);
	vec3 col = c1;
	float seam = 0.0;      // 1 no fundo da costura
	float rough = rug;
	float relief = 0.0;
	float channel = 0.0;
	float aa = fwidth(n.x) + fwidth(n.y) + fwidth(n.z);
	float closeup = 1.0 - smoothstep(0.018,0.085,aa);
	if (tipo == 0) {
		// icosaedro truncado: 12 pentágonos e 20 hexágonos; a costura é a fronteira entre os dois gomos mais próximos
		float d1 = 9.0; float d2 = 9.0; bool pent = false;
		for (int i = 0; i < 12; i++) {
			float d = acos(clamp(dot(n, normalize(PV[i])), -1.0, 1.0)) / 0.86;
			if (d < d1) { d2 = d1; d1 = d; pent = true; } else if (d < d2) { d2 = d; }
		}
		for (int i = 0; i < 20; i++) {
			float d = acos(clamp(dot(n, normalize(HV[i])), -1.0, 1.0));
			if (d < d1) { d2 = d1; d1 = d; pent = false; } else if (d < d2) { d2 = d; }
		}
		col = pent ? c2 : c1;
		// Faixas da coleção de campo acompanham o recorte dos gomos.
		float phi = atan(n.x,n.z);
		float ribbon = abs(n.y - 0.39*sin(3.0*phi+0.32));
		float edge = 1.0-smoothstep(0.036,0.039+aa,abs(ribbon-0.49));
		float gold = 1.0-smoothstep(0.009,0.012+aa,abs(ribbon-0.413));
		float notch = 1.0-smoothstep(0.014,0.036+aa,abs(d1-0.245));
		col = mix(col, vec3(0.018,0.37,0.41),edge*0.91);
		col = mix(col, vec3(0.98,0.39,0.045),max(gold,pent ? notch*0.87 : 0.0));
		float e = d2 - d1;
		// longe, a costura mais fina que um pixel clareia em vez de engrossar e escurecer a bola inteira
		seam = (1.0 - smoothstep(0.008, 0.023 + aa, e)) * 0.03 / (0.03 + aa);
		// Friso da solda térmica e grão prensado do painel.
		float lip = smoothstep(0.012,0.025,e) * (1.0-smoothstep(0.026,0.045,e));
		float grain = n3(n*99.0) - 0.5;
		relief = (0.0024*grain + 0.002*lip)*closeup;
		col *= 1.0 + closeup*(grain*0.13 + 0.08*lip);
		rough = 0.39 + 0.18*grain*closeup;
	} else if (tipo == 1) {
		float w = 0.022 + aa;
		// Doze gomos: dois círculos máximos e, de cada lado, duas curvas que abraçam a bola. A faixa entre elas é creme.
		float dentro = abs(n.z) - 0.60 - 0.22 * n.y * n.y;
		float fora = abs(n.z) - 0.27 - 0.36 * n.y * n.y;
		float l = min(min(abs(n.x), abs(n.y)), min(abs(dentro), abs(fora)));
		// longe, o canal mais fino que um pixel clareia em vez de engrossar e escurecer a bola inteira
		seam = (1.0 - smoothstep(w * 0.6, w, l)) * 0.022 / w;
		float creme = smoothstep(-0.004 - aa, 0.004 + aa, fora) * smoothstep(-0.004 - aa, 0.004 + aa, -dentro);
		// couro composto: a cor varia um pouco e escurece onde as mãos pegam
		vec3 couro = mix(c1, c3, creme) * (0.88 + 0.22 * n3(n * 70.0)) * (0.95 + 0.09 * n3(n * 3.1));
		col = mix(couro, c2, seam);
		// Grânulos arredondados em fileiras alternadas, interrompidos pelo sulco.
		float row = asin(clamp(n.y,-1.0,1.0))*51.0;
		float count = max(6.0,round(318.0*length(n.xz)));
		float u = atan(n.z,n.x)*count/6.2831853 + 0.5*mod(floor(row),2.0);
		float filtered = 1.0 - smoothstep(0.12,0.55,aa*22.0);
		vec2 cell = fract(vec2(u,row))-0.5;
		float dome = (1.0-smoothstep(0.13,0.49,length(cell))) * (1.0-seam)*filtered;
		relief = 0.0028*dome;
		col *= 1.0 + dome*0.15 - closeup*(1.0-seam)*0.09;
		channel = seam;
		seam *= 0.4;
		rough = 0.69 - 0.17*dome;
	} else if (tipo == 2) {
		vec3 a = abs(n);
		vec2 uv; float par;
		if (a.x >= a.y && a.x >= a.z) { uv = vec2(n.y, n.z) / a.x; par = 0.0; }
		else if (a.y >= a.z) { uv = vec2(n.z, n.x) / a.y; par = 1.0; }
		else { uv = vec2(n.x, n.y) / a.z; par = 2.0; }
		vec2 t = atan(uv) * 1.2732395;
		float s = (t.y + 1.0) * 1.5;
		float idx = floor(s);
		float e = min(min(fract(s), 1.0 - fract(s)) / 1.5, 1.0 - abs(t.x));
		seam = 1.0 - smoothstep(0.012, 0.03 + aa * 2.0, e);
		col = idx == 1.0 ? c2 : (mod(par, 2.0) < 0.5 ? c1 : c3);
		float dimples = (1.0-smoothstep(0.14,0.36,length(fract(t*59.0)-0.5)))*(1.0-smoothstep(0.10,0.60,aa*30.0));
		col *= 1.0-0.13*dimples*closeup;
		relief = -0.0016 * dimples * (1.0 - seam) * closeup;
	} else if (tipo == 3 || tipo == 4) {
		float ph = atan(n.x, n.z);
		float w = n.y - 0.45 * sin(2.0 * ph);
		if (tipo == 3) {
			float line = abs(n.y+0.8*(n.x*n.x-n.z*n.z));
			float nap = (n3(n*162.0)-0.5)*closeup;
			float stripe = 1.0-smoothstep(0.049,0.074+aa,line+nap*0.017);
			col = mix(c1 * (1.0+nap*0.29),c2,stripe);
			col += vec3(0.16,0.19,0.05)*pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0);
			relief = 0.0038*nap*(1.0-stripe);
			channel = stripe*0.68;
			seam = stripe*0.07;
			rough = 0.95;
		} else {
			seam = 1.0 - smoothstep(0.006, 0.014 + aa, abs(w));
			float band = smoothstep(0.02, 0.03, abs(w)) * (1.0 - smoothstep(0.075, 0.09, abs(w)));
			float tick = 1.0 - smoothstep(0.14, 0.22, abs(fract(ph * 22.0 + sign(w) * abs(w) * 5.0) - 0.5));
			col = mix(c1, c2, band * mix(tick, 0.45, smoothstep(0.03, 0.09, aa)));
			rough = 0.6;
		}
	} else if (tipo == 5) {
		float band = 1.0 - smoothstep(0.085, 0.10, abs(n.y));
		float rows = 1.0 - smoothstep(0.25, 0.4, abs(fract(n.y * 34.0) - 0.5));
		float tick = 1.0 - smoothstep(0.2, 0.3, abs(fract(atan(n.x, n.z) * 12.0) - 0.5));
		col = mix(c1, mix(c1 * 0.8, c2, rows * tick), band);
		seam = (1.0 - smoothstep(0.004, 0.010 + aa, abs(n.y))) * 0.8;
		rough = 0.35;
	} else if (tipo == 6) {
		vec3 q = n * 11.0;
		float d = length(fract(q) - 0.5);
		float dm = 1.0 - smoothstep(0.22, 0.44, d);
		col = c1 * (1.0 - 0.16 * dm * (1.0 - smoothstep(0.02, 0.06, aa)));
		rough = 0.3;
	} else if (tipo == 9) {
		// ABS fosco de 40 mm, com rebarba da junção entre os dois hemisférios.
		float joint_edge = 1.0-smoothstep(0.001,0.006+aa,abs(n.y));
		float grain = n3(n*178.0)-0.5;
		col = vec3(0.92,0.93,0.91)*(1.0 + grain*0.075*closeup);
		seam = 0.22*joint_edge*closeup;
		relief = (0.0011*grain+0.0024*joint_edge)*closeup;
		rough = 0.51 + grain*0.125*closeup;
	} else if (tipo == 8) {
		float dot_ = max(dot(n, normalize(vec3(0.3, 0.9, 0.3))), dot(n, normalize(vec3(-0.3, -0.9, -0.3))));
		col = mix(c1, c2, smoothstep(0.985, 0.99, dot_));
		rough = 0.7;
	} else if (tipo == 20 || tipo == 21) {
		float th = atan(n.x, n.y);
		float pan = abs(fract(th / 1.5707963 + 0.5) - 0.5) * 1.5707963 * length(n.xy);
		seam = 1.0 - smoothstep(0.012, 0.028 + aa, pan);
		if (tipo == 20) {
			col = mix(c1, c2, smoothstep(0.80, 0.82, abs(n.z)));
			col = mix(col, c2, (1.0 - smoothstep(0.03, 0.04, abs(abs(n.z) - 0.58))));
			rough = 0.5;
		} else {
			col = c1 * (0.85 + 0.3 * n3(n * 90.0));
			col = mix(col, c2, 1.0 - smoothstep(0.035, 0.045, abs(abs(n.z) - 0.66)));
			// cadarço em cima
			float lace = step(0.0, n.y) * (1.0 - smoothstep(0.34, 0.36, abs(n.z)));
			float line = 1.0 - smoothstep(0.012, 0.02, abs(n.x));
			float cross_ = (1.0 - smoothstep(0.05, 0.06, abs(n.x))) * (1.0 - smoothstep(0.15, 0.25, abs(fract(n.z * 11.0) - 0.5)));
			col = mix(col, c2, lace * max(line, cross_));
			rough = 0.65;
		}
	}
	// Assinatura projetada no material. Abaixo do limiar de leitura,
	// a impressão some e o contraste da bola volta a ter prioridade.
	vec3 axis = normalize(vec3(-0.306,0.515,0.805));
	float side = dot(n,axis) < 0.0 ? -1.0 : 1.0;
	vec3 horizontal = normalize(cross(vec3(0.0,1.0,0.0),axis));
	vec3 vertical = cross(axis,horizontal);
	float size = tipo==9 ? 0.85 : (tipo==3 || tipo==6 || tipo==7) ? 0.49 : (tipo==0 ? 0.62 : 0.70);
	vec2 ink_uv = vec2(dot(n,horizontal)*side, -dot(n,vertical)*3.3684)/size+0.5;
	float ink = texture(sponsor,clamp(ink_uv,vec2(0.0),vec2(1.0))).a * closeup;
	float plaque = 1.0-smoothstep(0.51,0.56+aa,length(max(abs(ink_uv-0.5)-vec2(0.32,0.1),vec2(0.0))*vec2(2.52,1.22)));
	if (tipo==0 || tipo==2 || tipo==20) {
		col = mix(col,vec3(0.94,0.95,0.91),plaque*closeup*0.90);
	}
	vec3 press = tipo==8 || tipo==21 ? vec3(0.94,0.83,0.58) : vec3(0.006,0.015,0.024);
	col = mix(col, press, ink*0.96);
	rough = mix(rough,0.48,ink);
	if (tipo==9){
		// Selo de três estrelas acima da marca, impresso em cada polo.
		vec2 q = vec2((ink_uv.x-0.5)*0.85,(ink_uv.y-0.5)*0.252)+vec2(0.0,0.22);
		q.x -= clamp(round(q.x/0.16),-1.0,1.0)*0.16;
		float star = 0.045+0.016*cos(5.0*atan(q.x,-q.y+0.00001));
		float stamp = 1.0-smoothstep(star,star+max(0.003,aa),length(q));
		col = mix(col,press,stamp*closeup);
	}
	if ((tipo==0 || tipo==2) && closeup>0.0) {
		// Pontos afundados ao longo da junção. A distância entre eles desaparece na câmera de TV.
		float along = dot(n,vec3(67.0,49.0,57.0));
		float thread = smoothstep(0.43,0.89,cos(along*TAU))*seam*closeup*(1.0-smoothstep(0.004,0.014,aa));
		relief += 0.0045*thread;
		seam *= 1.0-0.70*thread;
		col = mix(col,vec3(0.81,0.79,0.72),0.52*thread);
	}
	// Acabamento dos painéis sintéticos. A película fica solidária
	// ao giro da bola e some antes de ser menor que um pixel.
	float surface = (1.0-smoothstep(0.005,0.022,aa))*(1.0-max(ink,seam));
	if (surface > 0.0 && (tipo == 0 || tipo == 1 || tipo == 2 || tipo == 8 || tipo == 20)) {
		vec3 bias = n*vec3(33.0,43.0,37.0);
		float leather = n3(bias*1.7)-0.5;
		float emboss = surface*(0.64*leather+0.36*(n3(bias+2.4)-0.5));
		relief += 0.0034*emboss;
		rough += 0.17*emboss;
		col *= 1.0+0.128*emboss;
	}
	col = mix(col, col * 0.28, seam);
	if (stadium_rain > 0.0){
		float wet = stadium_rain*(0.35+0.65*smoothstep(0.22,0.70,n3(n*17.0)));
		col *= 1.0-0.11*wet;
		float beads = surface*wet*smoothstep(0.67,0.92,n3(n*49.0+3.7));
		relief += 0.0036*beads;
		rough = mix(rough,0.165,wet);
		rough = mix(rough,0.102,beads);
		CLEARCOAT = wet*0.45;
		CLEARCOAT_ROUGHNESS = 0.155;
	}
	// Relevo em espaço da câmera. Usa as derivadas da superfície, sem
	// precisar de coordenadas UV ou tangentes nas emendas da esfera.
	relief -= max(channel,seam)*0.009;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 sx = cross(dy,NORMAL), sy = cross(NORMAL,dx);
	float det = dot(dx,sx);
	vec3 slope = dFdx(relief)*sx + dFdy(relief)*sy;
	NORMAL = normalize(NORMAL - sign(det)*slope*esc.x*closeup / max(abs(det),1.0e-12));
	ALBEDO = col;
	ROUGHNESS = clamp(rough + seam * 0.3, 0.1, 1.0);
	SPECULAR = 0.45;
	AO = 1.0 - 0.5 * seam;
	AO_LIGHT_AFFECT = 0.6;
}

shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
#include "res://scripts/ui/fight2d/cor_saida.gdshaderinc"
#include "belt_metal.gdshaderinc"
// Um cinturão inteiro num desenho só. O couro segue a linha `eixo` (33 pontos ao longo do comprimento,
// com a frente e o lado de cima em cada um) e as placas ficam rígidas, presas no ponto delas.
// VERTEX em mm, UV = atlas, UV2.x = posição ao longo do couro em mm, UV2.y = tipo + índice / 64.
uniform vec3 eixo[33];
uniform vec3 frente[33];
uniform vec3 cima[33];
uniform float meia = 600.;
uniform float curva = 250.;
uniform float escala = .001;
varying vec3 vt;
varying vec3 vb;
varying vec3 vn;
varying vec3 vp;
varying vec2 local;
varying float ao_longo;
varying float tipo;

void linha_do_couro(float s, out vec3 p, out vec3 n, out vec3 u) {
	float k = clamp((s / meia * .5 + .5) * 32., 0., 31.9999);
	int i = int(k);
	float f = k - float(i);
	vec3 a = eixo[max(0, i - 1)]; vec3 b = eixo[i]; vec3 c = eixo[i + 1]; vec3 d = eixo[min(32, i + 2)];
	if (i == 0) a = b * 2. - c;
	if (i == 31) d = c * 2. - b;
	p = .5 * (2. * b + (c - a) * f + (2. * a - 5. * b + 4. * c - d) * f * f + (3. * b - a - 3. * c + d) * f * f * f);
	n = normalize(mix(frente[i], frente[i + 1], f));
	u = normalize(mix(cima[i], cima[i + 1], f));
}

void vertex() {
	vec3 p; vec3 n; vec3 u;
	float s = UV2.x;
	linha_do_couro(s, p, n, u);
	u = normalize(u - n * dot(u, n));
	vec3 t = cross(u, n);
	vec3 q = VERTEX;
	float fi = q.x / curva;
	float sf = sin(fi); float cf = cos(fi);
	float raio = curva + q.z;
	vec3 tt = t * cf - n * sf;
	vec3 nn = n * cf + t * sf;
	p += (t * (raio * sf) + n * (raio * cf - curva) + u * q.y) * escala;
	vec3 m = NORMAL;
	tipo = UV2.y;
	local = UV;
	ao_longo = s;
	VERTEX = p;
	vt = (MODEL_MATRIX * vec4(tt, 0.)).xyz;
	vb = (MODEL_MATRIX * vec4(u, 0.)).xyz;
	vn = (MODEL_MATRIX * vec4(nn, 0.)).xyz;
	NORMAL = normalize(tt * m.x + u * m.y + nn * m.z);
	vp = (MODEL_MATRIX * vec4(p, 1.)).xyz;
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - vp);
	vec3 t = normalize(vt); vec3 b = normalize(vb); vec3 n = normalize(vn);
	vec3 gn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.)).xyz);
	int qual = int(tipo + .001);
	vec3 cor;
	if (qual == 3) {
		float idx = fract(tipo) * 64.;
		vec3 tinta = pedra;
		if (idx > 31.5) tinta = idx - 31.5 < conquistas ? pedra_b : pedra;
		cor = gema(local, t, b, gn, v, tinta, idx);
	} else if (qual == 4) {
		float f = texture(riscos, local * .11 + ao_longo * .013).g;
		cor = metal(gn, v, metal_a.rgb, metal_a.w + .10 * f, smoothstep(1.02, .78, length(local)) * .35 + .65);
	} else if (qual == 1) {
		vec3 g = texture(couro, local * .8).rgb;
		vec3 m = normalize(gn + (t * (g.r - .5) + b * (g.g - .5)) * .35);
		cor = pele * .8 * reflete(m, 1.) + reflete(reflect(-v, m), .72) * .025;
	} else {
		float nx = texture(atlas, vec3(local, 0.)).r * 2.00787 - 1.00392;
		float ny = texture(atlas, vec3(local, 1.)).r * 2.00787 - 1.00392;
		float ao = texture(atlas, vec3(local, 2.)).r;
		float m2 = texture(atlas, vec3(local, 3.)).r;
		float es = texture(atlas, vec3(local, 4.)).r;
		float fo = texture(atlas, vec3(local, 5.)).r;
		if (qual == 0) {
			if (ao_longo < 0.) nx = -nx;
			vec2 gp = vec2(ao_longo, local.y * 900.) * .0155;
			vec3 g = texture(couro, gp).rgb;
			float perto = 1. - smoothstep(.25, .9, length(fwidth(gp)) * 60.);
			vec3 chao = normalize(gn);
			vec3 m = normalize(t * (nx + (g.r - .5) * .42 * perto * (1. - fo)) + b * (ny + (g.g - .5) * .42 * perto * (1. - fo)) + chao * sqrt(max(.05, 1. - nx * nx - ny * ny)));
			float nv = clamp(dot(m, v), 0., 1.);
			float q = pow(1. - nv, 5.);
			vec3 base = mix(pele * mix(.55, 1.15, mix(.6, g.b, perto)), linha, fo);
			float asp = mix(.46 + .10 * (1. - g.b) * perto, .7, fo);
			vec3 c = base * reflete(m, 1.) * ao + reflete(reflect(-v, m), asp) * (.042 + .5 * q * (1. - asp)) * oculta(nv, ao, asp) * mix(1., .25, fo);
			vec3 mt = metal(normalize(t * nx + b * ny + n * sqrt(max(.02, 1. - nx * nx - ny * ny))), v, metal_a.rgb, metal_a.w + .1, ao);
			cor = mix(mt, c, es);
		} else {
			vec4 gr = vec4(0.);
			float alteado = 0.;
			if (tem_gravura > .5) {
				vec2 uvg = local * vec2(1., .75);
				gr = texture(gravura, uvg);
				if (es * m2 < .25) {
					// A marca sobe da placa: a inclinação sai da própria silhueta, lida em dois anéis.
					// Branco é metal em relevo; preto é letra funda, preenchida de esmalte.
					vec2 mm = gravura_mm.xy * vec2(1., .75);
					vec2 inc = vec2(0.); float longe = 0.; float halo = 0.;
					for (int i = 0; i < 8; i++) {
						vec2 d = ANEL[i];
						vec2 e = d * vec2(1., -1.) * mm * gravura_mm.w;
						float a1 = texture(gravura, uvg + e * .5).a;
						float a2 = texture(gravura, uvg + e).a;
						inc += d * (a1 * 1.3 + a2);
						longe += a2;
						halo += texture(gravura, uvg + e * 2.6).a;
					}
					float k = gr.a;
					float alto = step(.5, gr.r + 1. - step(.02, k));
					float fundo = k * (1. - gr.r);
					inc *= -gravura_mm.z / gravura_mm.w * .20;
					float nz = sqrt(max(.02, 1. - nx * nx - ny * ny));
					vec2 sl = vec2(nx, ny) / nz;
					// Embaixo da marca some a trama da placa.
					sl = mix(sl, sl * .03, k) + inc * mix(.35, 1., k) * (alto > .5 ? 1. : -.3);
					// O topo da letra olha um fio para cima e pega a luz do teto: é o que a separa do fundo.
					sl.y += .17 * k * alto;
					nz = inversesqrt(1. + dot(sl, sl));
					nx = sl.x * nz; ny = sl.y * nz;
					ao = mix(ao * mix((1. - .50 * clamp(longe * .125, 0., 1.)) * (1. - .42 * clamp(halo * .125, 0., 1.)), 1., 1. - alto), max(ao, .96), k);
					es = mix(es * (1. - k), 1., fundo);
					fo *= 1. - k;
					// A marca é sempre do metal principal, mesmo em placa do segundo metal.
					m2 *= 1. - k * alto;
					alteado = k * alto;
				}
			}
			vec3 m = normalize(t * nx + b * ny + n * sqrt(max(.02, 1. - nx * nx - ny * ny)));
			vec3 ri = texture(riscos, local * 5.3).rgb;
			float risco = ri.r * (1. - fo) * (1. - es);
			vec3 mi = normalize(m + (t * .25 + b) * risco * .012);
			vec4 mt = mix(metal_a, metal_b, m2);
			float asp = mt.w + .30 * fo + (ri.g - .5) * .10 + risco * .06;
			float velho = smoothstep(.18, .78, ao);
			vec3 f0 = mix(mt.rgb * mix(patina, vec3(1.), .35), mt.rgb, velho);
			// Jateado come um pouco da luz; a marca polida fica um tom acima do fundo.
			vec3 c = metal(mi, v, f0, asp, ao) * (1. - .30 * fo + .30 * alteado);
			// Esmalte: cor no fundo e verniz liso por cima.
			vec3 tinta = esmalte;
			if (m2 * es > .25) {
				vec4 pano = texture(gravura, local * vec2(1., .75) + vec2(0., .5)) * tem_gravura;
				tinta = mix(esmalte, pano.rgb * pano.rgb * .9, pano.a);
			}
			float nv = clamp(dot(m, v), 0., 1.);
			float q = pow(1. - nv, 5.);
			vec3 e = tinta * reflete(m, 1.) * ao * 1.1 + reflete(reflect(-v, normalize(mix(m, n, .35))), .10 + ri.g * .08) * (.045 + .9 * q) * oculta(nv, ao, .15);
			cor = mix(c, e, es);
		}
	}
	ALBEDO = filme(cor * luz);
	COR_SAIDA
}

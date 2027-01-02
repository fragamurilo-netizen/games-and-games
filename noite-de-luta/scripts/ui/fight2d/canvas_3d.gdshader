shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "cor_saida.gdshaderinc"
// Lona de luta: trama do tecido, vincos da montagem, marcas de pé e manchas antigas já lavadas.
uniform vec4 ink : source_color, color_conversion_disabled;
uniform float ap = 18.;
uniform float panels = 8.;
uniform float detail = 1.;
uniform float wear = .5;
uniform float edge_span = 0.;
uniform float lona = .80;
uniform sampler2D marks : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable; // arrasto, mancha e encardido
uniform vec2 marks_at = vec2(1., 0.); // cada arena gira o mesmo desenho para um lado
uniform bool padded_edge = false;
uniform bool pressed = false;
uniform vec4 pressure_map[8];
uniform vec4 grain_axis[8];
varying vec3 wp;

float ch(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * .1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float cn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3. - 2. * f);
	return mix(mix(ch(i), ch(i + vec2(1., 0.)), f.x), mix(ch(i + vec2(0., 1.)), ch(i + vec2(1.)), f.x), f.y);
}

void vertex() {
	wp = VERTEX;
}

// Gota seca: um ponto por quadra do pano, só nas que o sorteio escolhe.
float speck(vec2 p, float size, float px, float share) {
	vec2 cell = floor(p);
	float id = ch(cell + 3.7);
	vec2 c = fract(p) - .5 - .6 * (vec2(ch(cell + 11.1), ch(cell + 27.3)) - .5);
	c *= vec2(1., .72 + .5 * id);
	float r = size * (.35 + .9 * ch(cell + 5.9));
	return step(id, share) * (1. - smoothstep(r - px * .5, r + px * .9, length(c)));
}

void fragment() {
	// A cor do vértice já é a que o pano reflete para sair na tela como foi pedida (`CanvasArt.paint`).
	vec3 col = COLOR.rgb;
	vec2 p = wp.xz;
	float px = length(fwidth(p));
	float wide = cn(p * .21) * .6 + cn(p * .55 + 9.) * .4;
	float facing = clamp(dot(NORMAL,VIEW),0.,1.);
	float mid = cn(p * 1.7) * .6 + cn(p * 4.1 + 3.) * .4;
	// O miolo é mais pisado e fica mais fosco e encardido.
	float worn = wear * (1. - smoothstep(2., 11., length(p)));
	// Pano esticado e lavado: quase liso, com manchas largas de poucos por cento.
	col *= .972 + .056 * wide;
	// A luz do teto se espalha nas fibras quando a câmera olha rente à lona.
	float sheen = (1. - facing) * (1. - facing);
	col *= 1. + .05 * sheen * (.41 + .59 * wide);
	col *= 1. - vec3(.050,.056,.066) * worn * smoothstep(.42, .75, mid);
	// Riscos curtos de pé e de joelho.
	vec2 warp = p + .5 * vec2(cn(p * .9), cn(p * .9 + 5.));
	float scuff = max(cn(vec2(warp.x * 1.1 + warp.y * .5, warp.y * 9. - warp.x * 3.)), cn(vec2(warp.x * 8. + warp.y * 5., warp.y * 1.2 - warp.x * .8)));
	col *= 1. - .075 * worn * smoothstep(.74, .95, scuff) * smoothstep(.35, .6, cn(p * .9 + 4.));
	// Uma lona de evento já levou a noite inteira: arrastos de pé e de joelho, manchas lavadas de suor e vaselina com a borda
	// da secagem, pano mais e menos encardido (`tools/arena/marcas_lona.py`). Na câmera da TV é isto que separa pano de piso liso.
	vec3 used = texture(marks, (mat2(vec2(marks_at.x, marks_at.y), vec2(-marks_at.y, marks_at.x)) * p) / 33. + .5).rgb;
	float busy = wear * (1. - .45 * smoothstep(4., 13., length(p)));
	col *= (1. - busy * vec3(.17, .17, .19) * used.g) * (1. - busy * .50 * used.r) * (1. + wear * .09 * (used.b - .5));
	if (padded_edge && detail > .5) {
		// Gotas secas das lutas anteriores, em grupos, do tamanho de uma ervilha para baixo.
		float crowd = smoothstep(.50, .74, cn(p * .33 + 17.)) + .22 * smoothstep(1., .2, length(p) / ap);
		float drops = speck(p * 1.35, .052, px * 1.35, .46 * crowd) + .8 * speck(p * 2.6 + 9.3, .060, px * 2.6, .30 * crowd);
		col = mix(col, col * vec3(.80,.52,.46), min(1., drops) * .72 * wear);
	}
	// Distâncias físicas até o encontro entre os módulos e a espuma.
	float rail = abs(UV2.x);
	float aa = clamp(px*.43,.007,.19);
	float rmat = ap - UV2.x;
	float post = length(vec2(rail,max(0.,edge_span-abs(UV2.y))));
	if (padded_edge) {
		float foot = 1. - smoothstep(.0,.55,rail);
		float pillar = 1. - smoothstep(.29,1.16,post);
		col *= (1. - .30*foot) * (1. - .30*pillar);
		// A lona vem em panos de 3,60 m costurados: duas emendas atravessam o octógono.
		float sewn = abs(abs(p.y + 1.1) - 6.9);
		col *= 1. - .20 * (1. - smoothstep(.006, .016 + px * .8, sewn)) * min(1., .016 / max(px, .004));
	}
	float h = 0.;
	if (detail > .5) {
		// Urdidura e trama com filtragem por eixo para não formar moiré em plano baixo.
		vec2 yarn = (p + .032 * warp + .025 * mid) * vec2(92.,107.);
		vec2 keep = vec2(1.) - smoothstep(vec2(1.14),vec2(3.1),fwidth(yarn));
		vec2 fiber = sin(yarn) * keep;
		// Filtrar os dois lados da trama antes da minificação. A
		// mancha permanece presa à lona durante a órbita da câmera.
		float grain = cn(p * 29.) - .5;
		float weave = fiber.x * fiber.y * .38 + dot(fiber,vec2(.24,.16));
		weave += grain * (1. - smoothstep(.014,.052,px));
		col *= 1. + .060 * weave;
		h += weave * .0022;
		// O pano sob tensão forma pregas finas perto das amarras.
		float r = length(p);
		float edge = smoothstep(7.4, 14.9, r) * (1. - smoothstep(16.5,19.8,r));
		vec2 direction = p / max(1.,r);
		float crease = cn(direction * 41. + .13 * mid);
		float pull = smoothstep(.62,.90,crease) * edge * smoothstep(.29,.79,wide);
		col *= 1. - .034 * pull;
		h += .021 * pull;
		// Bainha dupla a uma distância constante do rodapé, inclusive
		// nos ringues e nas jaulas pequenas. Desaparece abaixo de um pixel.
		float seam = abs(rail - .94);
		float line = 1. - smoothstep(.007,.019+px,abs(seam-.041));
		float visible = 1. - smoothstep(.034,.126,px);
		float thread = smoothstep(-.3,.4,sin(67.*UV2.y)) * (1. - smoothstep(.017,.061,px));
		float welt = 1. - smoothstep(.0,.092,seam);
		col *= 1. + visible*(.050*welt - line*(.20-.10*thread));
		h += visible*(.012*welt-.003*line);
	}
	// Do lado de fora da grade: a chapa clara de alumínio canelado, que a câmera vê pelo arame como uma faixa de luz em
	// volta da lona, e depois a passarela de borracha em placas até a beira.
	if (padded_edge && UV2.x < 0.) {
		vec2 base = vec2(UV2.y,rail);
		vec2 tiles = vec2(UV2.y*ap/max(.001,rmat),rail)/2.5;
		vec2 rim = abs(fract(tiles)-.5);
		float joint = smoothstep(.488-.13*px,.495,max(rim.x,rim.y));
		float lip = 1.-smoothstep(.031,.042+aa,abs(rail-4.64));
		float grip_grid = sin(47.*base.x+37.*base.y)*sin(47.*base.x-37.*base.y);
		grip_grid *= 1.-smoothstep(.023,.066,px);
		vec3 rubber = vec3(.060,.066,.076)*(.78+.4*wide+.042*grip_grid-.34*joint) + .05*lip;
		float ribs = .5 + .5*sin(base.x*16.) * (1.-smoothstep(.05,.20,px));
		vec3 metal = vec3(.33,.36,.41) * (.62 + .50*ribs) * (1. - .35*joint);
		float strip = 1. - smoothstep(1.92,1.95+aa,rail);
		col = mix(rubber,metal,strip);
		h = mix(.002*grip_grid-.014*joint,.02*ribs,strip);
	}
	// Vincos largos do pano esticado.
	float fold = cn(vec2(p.x * .35 + p.y * .12, p.y * 1.6)) + .6 * cn(vec2(p.y * .3 - 7., p.x * 1.3));
	h += fold * .021;
	col *= 1. + (.8 - fold) * (.014 + .026 * sheen);
	// A pressão altera o relevo óptico da espuma, sem abrir espaço
	// entre o pé e o chão rígido das juntas. O contorno devolve parte
	// do volume e estica o fio na direção do apoio. Em dois contatos
	// coincidentes a mesma fibra só recebe a maior deformação.
	float dent = 0.;
	float crest = 0.;
	float damp = 0.;
	if (pressed && detail > .5) {
		for (int i=0; i<8; i++) {
			vec4 spot = pressure_map[i];
			vec2 v = p - spot.xy;
			if (spot.w <= 0. || dot(v,v) >= 4. * spot.z * spot.z) { continue; }
			vec4 strand = grain_axis[i];
			float along_axis = dot(v,strand.xy);
			v -= strand.xy * (along_axis * strand.z / (1. + strand.z));
			float r2 = dot(v,v)/(spot.z*spot.z);
			float pad = max(0.,1.-r2);
			float contact = pad*pad;
			float rim = max(0.,1. - abs(r2-.70)*2.06);
			dent = max(dent,spot.w*contact);
			crest = max(crest,spot.w*rim*rim);
			damp = max(damp,spot.w*strand.w*pad);
		}
		float pull_line = sin(59.*p.x+23.*p.y+14.*mid) * (1.-smoothstep(.024,.068,px));
		h += -dent + (.21 + .075*pull_line) * crest;
		col *= 1. - min(.19,2.5*dent + 2.*damp);
	}
	vec3 n = NORMAL;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, n);
	vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(max(abs(det), 1e-9) * n - g);
	// A treliça cobre a lona inteira: do centro à grade a luz cai pouco, como na transmissão.
	float far = smoothstep(.34, .95, length(p) / ap);
	ALBEDO = col * mix(1.02, .86, far);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// No PC os refletores e as caixas de luz somam luz de verdade: a lona clara estourava antes de a pele ficar exposta.
	ALBEDO *= lona;
	// A lona comprimida perto do centro reflete a treliça em ângulo
	// rasante. Não encobrir logotipos com o reflexo.
	float burnish = worn * smoothstep(.09,.88,sheen) * (1. - scuff);
	ALBEDO += vec3(.019,.022,.024)*burnish;
#endif
	ROUGHNESS = clamp(.814 - .11 * wide + .063 * worn - 2.3*dent - 5.4*damp, .36, .94);
	SPECULAR = .31 + .09 * (1. - worn) + 2.6*damp;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// O reflexo das caixas de luz compridas lavava a tinta dos patrocinadores.
	SPECULAR *= .42;
#endif
	COR_SAIDA
}

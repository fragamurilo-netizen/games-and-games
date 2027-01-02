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

void fragment() {
	vec3 col = pow(COLOR.rgb, vec3(2.2));
	vec2 p = wp.xz;
	float px = length(fwidth(p));
	float wide = cn(p * .21) * .6 + cn(p * .55 + 9.) * .4;
	float facing = clamp(dot(NORMAL,VIEW),0.,1.);
	float mid = cn(p * 1.7) * .6 + cn(p * 4.1 + 3.) * .4;
	// O miolo é mais pisado e fica mais fosco e encardido.
	float worn = wear * (1. - smoothstep(2., 11., length(p)));
	col = min(col * 1.75, vec3(.62)) * (.916 + .168 * wide);
	// A luz do teto se espalha nas fibras quando a câmera olha rente à lona.
	float sheen = (1. - facing) * (1. - facing);
	col += vec3(.021,.023,.026) * sheen * (.41 + .59 * wide);
	col = mix(col, col * vec3(.86, .84, .81), worn * smoothstep(.42, .75, mid));
	// Riscos curtos de pé e de joelho.
	vec2 warp = p + .5 * vec2(cn(p * .9), cn(p * .9 + 5.));
	float scuff = max(cn(vec2(warp.x * 1.1 + warp.y * .5, warp.y * 9. - warp.x * 3.)), cn(vec2(warp.x * 8. + warp.y * 5., warp.y * 1.2 - warp.x * .8)));
	col *= 1. - .135 * worn * smoothstep(.74, .95, scuff) * smoothstep(.35, .6, cn(p * .9 + 4.));
	// Uma lona de evento já levou a noite inteira: arrastos de pé e de joelho, manchas lavadas de suor e vaselina com a borda
	// da secagem, pano mais e menos encardido (`tools/arena/marcas_lona.py`). Na câmera da TV é isto que separa pano de piso liso.
	vec3 used = texture(marks, (mat2(vec2(marks_at.x, marks_at.y), vec2(-marks_at.y, marks_at.x)) * p) / 33. + .5).rgb;
	float busy = wear * (1. - .45 * smoothstep(5., 16., length(p)));
	col *= (1. - busy * vec3(.26, .28, .33) * used.g) * (1. - busy * .72 * used.r) * (1. + wear * .16 * (used.b - .5));
	// Apenas o efeito localizado da luta pode tingir o tecido de vermelho.
	float grip = smoothstep(.79, .90, cn(p * 1.05 + 31.)) * smoothstep(.35, .8, cn(p * 6.));
	col *= 1. - grip * wear * .12;
	// Distâncias físicas até o encontro entre os módulos e a espuma.
	float rail = abs(UV2.x);
	// As faixas da beira foram medidas a 4,66 unidades por metro; a lona segue a régua dos corpos, de 3,85.
	float band = rail * 1.21;
	float post = length(vec2(rail,max(0.,edge_span-abs(UV2.y))));
	if (padded_edge) {
		float foot = 1. - smoothstep(.0,.59,rail);
		float pillar = 1. - smoothstep(.29,1.16,post);
		col *= (1. - .41*foot) * (1. - .39*pillar);
	}
	// A marca de centro acompanha o polígono da arena. As linhas
	// passam sob os logotipos, com tinta descontínua nas emendas.
	float rmat = ap - UV2.x;
	float rlogo = min(5.4, ap*.284);
	float aa = clamp(px*.43,.007,.19);
	float paint = .71 + .24*wide - .22*grip;
	float along = abs(UV2.y);
	float distance_line = abs(rmat-rlogo);
	float track = 1.-smoothstep(.061,.071+aa,distance_line);
	float edge_line = 1.-smoothstep(.019,.034+aa,abs(rmat-rlogo-.251));
	float halfwidth = edge_span*rlogo/ap;
	float cap = smoothstep(.62,.85,along/max(.1,halfwidth));
	float angle_line = abs(UV2.x*1.21-4.81);
	float corner = smoothstep(.6,.92,along/max(.1,edge_span*rmat/ap));
	vec3 dark_ink = vec3(.032,.046,.073);
	vec3 brand = mix(ink.rgb, dark_ink,.37);
	if (padded_edge && panels<=10.) {
		vec3 team = mix(vec3(.065,.242,.58),vec3(.68,.07,.088),step(p.x,0.));
		float shoulder = smoothstep(.42,.58,along/max(.1,halfwidth));
		float bold = 1.-smoothstep(.157,.177+aa,distance_line);
		col = mix(col,dark_ink,paint*max(.92*track+.7*edge_line,bold*shoulder));
		col = mix(col,brand,paint*cap*bold);
		// Quatro chapas de tinta, cada uma alinhada à face diagonal.
		// A inclinação das pontas segue o ângulo do octógono.
		if (panels == 8.) {
			float oblique = step(.47*rmat,min(abs(p.x),abs(p.y)));
			float along_plate = abs(UV2.y + .414*(rmat-.634*ap));
			float side = along_plate-.167*ap;
			float depth = abs(rmat-.634*ap)-.046*ap;
			float body = 1.-smoothstep(.0,aa+.013,max(side,depth));
			float slash = 1.-smoothstep(.0,aa+.013,max(abs(side-.179)-.072,depth));
			col = mix(col,dark_ink,oblique*body*(.92+.07*mid));
			col = mix(col,mix(brand,team,.68),oblique*slash*paint);
		}
		col = mix(col,brand,corner*paint*(1.-smoothstep(.079,.112+aa,angle_line)));
		// As faixas do canto indicam a diagonal da equipe. A tinta é
		// interrompida nas emendas e absorve a sombra do pé do atleta.
		float abscissa = along / max(.001, edge_span);
		float stop = step(.0,UV2.x)*(1. - smoothstep(.44,.52,abscissa));
		float cue = 1. - smoothstep(.038,.06+aa,abs(band-2.07-.81*abscissa));
		float cut = 1. - smoothstep(.17,.19+aa,abs(band-1.83-.81*abscissa));
		vec3 tape = mix(vec3(.026,.121,.38),vec3(.49,.023,.038),step(p.x,0.));
		float corner_side = smoothstep(.54,.74,abs(p.x)/ap);
		col = mix(col,mix(dark_ink,tape,corner_side),stop*paint*(cue+.8*cut));
		// Pés de início do combate junto aos dois portões. A moldura
		// para na face interna, sem se repetir na passarela externa.
		float mat = step(.0,UV2.x);
		float team_edge = 1.-smoothstep(.27,.43+aa,abs(band-1.44));
		col = mix(col,mix(dark_ink,team,corner_side),mat*paint*.87*team_edge);
		col *= 1.-.14*(1.-mat);
		if (panels == 8.) {
			float notch = abs(abs(UV2.y)*1.21-2.2);
			float door = smoothstep(.73,.89,abs(p.x)/ap);
			float bar = 1.-smoothstep(.0,.03+aa,max(notch-.15,abs(band-2.28)-.39));
			col = mix(col,team,paint*bar*door*mat);
		}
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
		col *= 1. + .095 * weave;
		h += weave * .0022;
		// O pano sob tensão forma pregas finas perto das amarras.
		float r = length(p);
		float edge = smoothstep(7.4, 14.9, r) * (1. - smoothstep(16.5,19.8,r));
		vec2 direction = p / max(1.,r);
		float crease = cn(direction * 41. + .13 * mid);
		float pull = smoothstep(.62,.90,crease) * edge * smoothstep(.29,.79,wide);
		col *= 1. - .047 * pull;
		h += .021 * pull;
		// Bainha dupla a uma distância constante do rodapé, inclusive
		// nos ringues e nas jaulas pequenas. Desaparece abaixo de um pixel.
		float seam = abs(rail - .94);
		float line = 1. - smoothstep(.007,.019+px,abs(seam-.041));
		float visible = 1. - smoothstep(.034,.126,px);
		float thread = smoothstep(-.3,.4,sin(67.*UV2.y)) * (1. - smoothstep(.017,.061,px));
		float welt = 1. - smoothstep(.0,.092,seam);
		col *= 1. + visible*(.076*welt - line*(.26-.13*thread));
		h += visible*(.012*welt-.003*line);
		// Meias-luas de pivô. Um arco interrompido por bloco de lona
		// onde a trama já está mais gasta. Sem ruído dependente do tempo.
		vec2 tile = p*.72 + vec2(1.71,5.42);
		vec2 uv = fract(tile)-.5;
		float mark = ch(floor(tile));
		vec2 tangent = vec2(cos(mark*52.),sin(mark*52.));
		float dist = abs(length(uv) - .192 - .054*mark + .018*(mid-.5));
		float arc = (1. - smoothstep(.002,.054+px,dist)) * smoothstep(.062,.173,dot(uv,tangent));
		arc *= smoothstep(.43,.77,mark)*worn*visible*(.25+.75*wide);
		col *= 1. - .22*arc;
		h -= .004*arc;
	}
	// A passarela é de borracha antiderrapante em placas. A trama
	// termina no rodapé. Filtrar o relevo antes de virar serrilhado.
	if (padded_edge && UV2.x < 0.) {
		vec2 base = vec2(UV2.y,rail);
		vec2 tiles = vec2(UV2.y*ap/max(.001,rmat),rail)/2.5;
		vec2 rim = abs(fract(tiles)-.5);
		float joint = smoothstep(.488-.13*px,.495,max(rim.x,rim.y));
		float lip = 1.-smoothstep(.031,.042+aa,abs(rail-4.64));
		float grip_grid = sin(47.*base.x+37.*base.y)*sin(47.*base.x-37.*base.y);
		grip_grid *= 1.-smoothstep(.023,.066,px);
		col = vec3(.107,.123,.149)*(.78+.4*wide+.042*grip_grid-.34*joint);
		col += .079*lip;
		h = .002*grip_grid-.014*joint;
	}
	// Vincos largos do pano esticado.
	float fold = cn(vec2(p.x * .35 + p.y * .12, p.y * 1.6)) + .6 * cn(vec2(p.y * .3 - 7., p.x * 1.3));
	h += fold * .021;
	col *= 1. + (.8 - fold) * (.023 + .038 * sheen);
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
	// O conjunto principal de refletores cobre o centro do combate.
	// A lona perde luz ao se aproximar da grade. A refletância
	// depende do desgaste da trama e dos refletores laterais.
	// Duas áreas de luz se cruzam no centro. O feixe chega de lado
	// à plataforma, de modo que seu contorno no tecido é elíptico.
	vec2 projected = mat2(vec2(.866,.5),vec2(-.5,.866)) * p / ap;
	vec2 spread = vec2(.91,1.15);
	float key = length((projected - vec2(.19,.07)) * spread);
	float fill = length((projected + vec2(.23,.08)) * spread.yx);
	float crosslight = .62*smoothstep(.28,.88,key) + .38*smoothstep(.27,.95,fill);
	float pool = mix(smoothstep(3.5,ap*.91,length(p)),crosslight,.63);
	float mat_edge = smoothstep(.34,.87,length(p)/ap);
	col *= mix(vec3(.985,.990,1.),vec3(.86,.875,.905),mat_edge);
	ALBEDO = col * mix(vec3(1.02), vec3(.455,.465,.485),pool);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// No PC os refletores e as caixas de luz somam luz de verdade: a lona clara estourava antes de a pele ficar exposta.
	ALBEDO *= lona;
	// A lona comprimida perto do centro reflete a treliça em ângulo
	// rasante. Não encobrir logotipos com o reflexo.
	float burnish = worn * smoothstep(.09,.88,sheen) * (1. - scuff);
	ALBEDO += vec3(.019,.022,.024)*burnish;
#endif
	ROUGHNESS = clamp(.814 - .11 * wide + .063 * worn - .065 * grip - 2.3*dent - 5.4*damp, .36, .94);
	SPECULAR = .31 + .09 * (1. - worn) + 2.6*damp;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// O reflexo das caixas de luz compridas lavava a tinta dos patrocinadores.
	SPECULAR *= .42;
#endif
	COR_SAIDA
}

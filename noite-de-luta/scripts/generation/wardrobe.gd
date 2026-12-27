class_name Wardrobe
extends RefCounted
## Roupa de apresentação. O combate sempre conserva o equipamento regulamentar.
const NAMES := ["Luta", "Camiseta de treino", "Regata", "Manga longa", "Moletom", "Agasalho", "Casual"]
const COLORS := [Color("171b24"), Color("ebe8df"), Color("203c68"), Color("942e3c"), Color("306048"), Color("b68b36"), Color("614a78"), Color("487d85")]
const COLOR_NAMES := ["Preto", "Branco", "Azul", "Vermelho", "Verde", "Dourado", "Roxo", "Turquesa"]
## Índices 0, 1 e 2 continuam sendo os três cortes dos saves anteriores.
const CUTS := ["Médio", "Curto", "Compressão", "Bermuda", "Tailandês", "Duplo", "Vale-tudo", "Fenda alta"]
const CUT_IDS := ["medio", "curto", "sunga", "board", "thai", "duplo", "vale", "fenda"]
const CUT_INFO := [
	"Corte reto, com abertura curta na lateral.",
	"Barra alta e solta para chutar.",
	"Ajustado à coxa, sem abertura lateral.",
	"Perna longa com recorte lateral e costura reforçada.",
	"Cós largo canelado, prega frontal e barra arredondada.",
	"Malha justa por baixo e painéis soltos por cima.",
	"Compressão longa com costura anatômica.",
	"Painéis sobrepostos que se separam ao levantar o joelho."]
# Comprimento até a barra na luta, fração da coxa na vista frontal,
# folga na boca da perna e altura da fenda lateral em repouso.
const BLOCKS := [
	Vector4(0.98,0.52,0.13,0.051), Vector4(0.68,0.38,0.22,0.074),
	Vector4(0.54,0.28,0.035,0.0), Vector4(1.39,0.76,0.235,0.085),
	Vector4(0.73,0.345,0.39,0.148), Vector4(0.81,0.425,0.255,0.156),
	Vector4(0.86,0.47,0.019,0.0), Vector4(1.04,0.535,0.29,0.275)]
const MOBILITY := [0.83, 1.0, 0.24, 0.94, 1.07, 0.81, 0.204, 1.04]
const LINER_END := 1.145
const LINER_FRONT := 0.624


static func block(cut: int, fem: bool) -> Vector4:
	var shape: Vector4 = BLOCKS[cut]
	if fem:
		# Os três modelos antigos são mais justos nas lutadoras.
		if cut < 3:
			shape.x = [0.78,0.68,0.54][cut]
			shape.y = [0.40,0.32,0.24][cut]
			shape.z = [0.078,0.10,0.035][cut]
		else:
			shape.z *= 0.9
	return shape


## O escudo bordado no uniforme é o mesmo de frente e de perfil.
## As linhas internas formam um pulso ou, no campeão, a coroa.
static var BADGE := PackedVector2Array([
	Vector2(-0.914, -0.79), Vector2(0.914, -0.79), Vector2(0.831, 0.247),
	Vector2(0.594, 0.628), Vector2(0.0, 0.991), Vector2(-0.594, 0.628),
	Vector2(-0.831, 0.247)])
static var PULSE := PackedVector2Array([
	Vector2(-0.678, 0), Vector2(-0.388, 0), Vector2(-0.154, -0.384),
	Vector2(0.085, 0.357), Vector2(0.316, 0), Vector2(0.632, 0)])
static var CROWN := PackedVector2Array([
	Vector2(-0.52, -0.237), Vector2(-0.448, 0.147), Vector2(0.448, 0.147),
	Vector2(0.52, -0.237), Vector2(0.22, -0.053), Vector2(0.0, -0.392),
	Vector2(-0.22, -0.053), Vector2(-0.52, -0.237)])


static func badge_ink(base: Color, champion: bool) -> Color:
	if champion:
		return Color("#F3C86F")
	return Color("#0B1220") if base.get_luminance() > 0.57 else Color("#F3F5F7")


## Tinta da estampa tom sobre tom.
static func tonal(base: Color) -> Color:
	return base.darkened(0.2) if base.get_luminance() > 0.4 else base.lightened(0.17)


static func lining(base: Color) -> Color:
	return Color("#10121a").lerp(base,0.21)


const WALK := ["Automática", "Camiseta", "Moletom", "Capuz erguido"]
const PRINTS := ["Liso", "V duplo", "Velocidade", "Losangos", "Raios", "Escamas", "Asa", "Pulso", "Ondas", "Labirinto", "Octógono", "Raio partido",
	"Maré", "Lótus", "Corte diagonal", "Flecha", "Garras", "Malha", "Horizonte", "Vértice"]
const FABRICS := ["Fosco", "Cetim", "Ripstop", "Malha elástica", "Microfibra", "Sarja", "Perfuração a laser", "Jacquard", "Stretch 4 vias"]
# Propriedades relativas de cada tecido. X é a folga, Y a massa, Z o
# amortecimento e W o atrito na lona. A ordem é a dos índices salvos.
const MATERIALS := [
	Vector4(1.0, 1.0, 0.49, 0.54), Vector4(1.16, 0.84, 0.46, 0.49),
	Vector4(0.74, 1.08, 0.70, 0.61), Vector4(0.42, 0.89, 0.92, 0.59),
	Vector4(1.08, 0.72, 0.58, 0.51), Vector4(0.79, 1.37, 0.76, 0.63),
	Vector4(1.04, 0.67, 0.62, 0.43), Vector4(0.86, 1.19, 0.73, 0.58),
	Vector4(0.60, 0.82, 0.88, 0.48),
]
# Rigidez à flexão, brilho, densidade das pregas e resistência à passagem
# do ar. Separadas da massa: o cetim leve infla, a microfibra respira.
const WEAVE := [
	Vector4(0.94, 0.14, 1.04, 0.90), Vector4(0.72, 0.95, 1.24, 1.12),
	Vector4(1.26, 0.32, 0.86, 0.97), Vector4(1.38, 0.41, 1.30, 0.35),
	Vector4(0.88, 0.24, 1.17, 0.65), Vector4(1.14, 0.09, 0.76, 0.85),
	Vector4(0.85, 0.21, 1.14, 0.44), Vector4(1.13, 0.55, 0.93, 0.94),
	Vector4(1.19, 0.26, 1.34, 0.50),
]
const TITLE_KITS := ["Preto e ouro", "Branco e ouro", "Meu conjunto"]

# Segmentos em coordenadas da malha da coxa. A mesma arte acompanha o corte e a dobra nos dois desenhos.
const PANELS := [
	[],
	[Vector4(.12,.32,.49,.68), Vector4(.49,.68,.88,.32), Vector4(.15,.5,.49,.83), Vector4(.49,.83,.85,.5)],
	[Vector4(.16,.84,.56,.24), Vector4(.3,.86,.68,.29), Vector4(.44,.84,.72,.43)],
	[Vector4(.22,.55,.48,.24), Vector4(.48,.24,.74,.55), Vector4(.74,.55,.48,.86), Vector4(.48,.86,.22,.55), Vector4(.33,.55,.48,.36), Vector4(.48,.36,.63,.55), Vector4(.63,.55,.48,.74), Vector4(.48,.74,.33,.55)],
	[Vector4(.14,.78,.29,.17), Vector4(.14,.78,.47,.21), Vector4(.14,.78,.65,.31), Vector4(.14,.78,.76,.49), Vector4(.14,.78,.79,.66), Vector4(.14,.78,.74,.81)],
	[Vector4(.14,.44,.34,.3), Vector4(.34,.3,.54,.44), Vector4(.54,.44,.74,.3), Vector4(.14,.62,.34,.48), Vector4(.34,.48,.54,.62), Vector4(.54,.62,.74,.48), Vector4(.14,.8,.34,.66), Vector4(.34,.66,.54,.8), Vector4(.54,.8,.74,.66)],
	[Vector4(0.15,0.38,0.35,0.68), Vector4(0.35,0.68,0.84,0.17), Vector4(0.15,0.47,0.35,0.75), Vector4(0.35,0.75,0.84,0.26),
		Vector4(0.15,0.56,0.35,0.82), Vector4(0.35,0.82,0.84,0.35)],
	[Vector4(0.15,0.86,0.15,0.6), Vector4(0.27,0.86,0.27,0.284), Vector4(0.39,0.86,0.39,0.778), Vector4(0.51,0.86,0.51,0.273),
		Vector4(0.63,0.86,0.63,0.659), Vector4(0.75,0.86,0.75,0.325), Vector4(0.87,0.86,0.87,0.494)],
	[Vector4(0.1,0.62,0.2,0.584), Vector4(0.2,0.584,0.3,0.495), Vector4(0.3,0.495,0.4,0.399), Vector4(0.4,0.399,0.5,0.343),
		Vector4(0.5,0.343,0.6,0.358), Vector4(0.6,0.358,0.7,0.434), Vector4(0.7,0.434,0.8,0.534), Vector4(0.8,0.534,0.9,0.606),
		Vector4(0.1,0.75,0.2,0.714), Vector4(0.2,0.714,0.3,0.625), Vector4(0.3,0.625,0.4,0.529), Vector4(0.4,0.529,0.5,0.473),
		Vector4(0.5,0.473,0.6,0.488), Vector4(0.6,0.488,0.7,0.564), Vector4(0.7,0.564,0.8,0.664), Vector4(0.8,0.664,0.9,0.736)],
	[Vector4(0.13,0.15,0.13,0.8), Vector4(0.13,0.8,0.35,0.8), Vector4(0.35,0.8,0.35,0.39), Vector4(0.35,0.39,0.66,0.39),
		Vector4(0.66,0.39,0.66,0.6), Vector4(0.66,0.6,0.51,0.6), Vector4(0.88,0.89,0.88,0.22), Vector4(0.88,0.22,0.49,0.22),
		Vector4(0.49,0.22,0.49,0.32), Vector4(0.51,0.74,0.76,0.74), Vector4(0.76,0.74,0.76,0.11)],
	[Vector4(0.79,0.56,0.696,0.758), Vector4(0.696,0.758,0.47,0.84), Vector4(0.47,0.84,0.244,0.758), Vector4(0.244,0.758,0.15,0.56),
		Vector4(0.15,0.56,0.244,0.362), Vector4(0.244,0.362,0.47,0.28), Vector4(0.47,0.28,0.696,0.362), Vector4(0.696,0.362,0.79,0.56),
		Vector4(0.26,0.66,0.41,0.43), Vector4(0.41,0.43,0.5,0.56), Vector4(0.5,0.56,0.59,0.43), Vector4(0.59,0.43,0.71,0.66)],
	[Vector4(0.17,0.18,0.74,0.79), Vector4(0.74,0.79,0.81,0.53), Vector4(0.26,0.34,0.51,0.31), Vector4(0.51,0.31,0.33,0.51),
		Vector4(0.33,0.51,0.55,0.53), Vector4(0.55,0.53,0.42,0.71), Vector4(0.42,0.71,0.71,0.78), Vector4(0.13,0.3,0.18,0.73),
		Vector4(0.18,0.73,0.29,0.79)],
	[Vector4(.05,.54,.28,.32),Vector4(.28,.32,.55,.32),Vector4(.55,.32,.82,.59),Vector4(.82,.59,.96,.61)],
	[Vector4(.5,.86,.25,.66),Vector4(.25,.66,.11,.39),Vector4(.5,.86,.75,.66),Vector4(.75,.66,.89,.39)],
	[Vector4(.05,.54,.88,.06),Vector4(.12,.93,.96,.45)],
	[Vector4(.08,.37,.45,.72),Vector4(.45,.72,.92,.14),Vector4(.17,.61,.46,.86),Vector4(.46,.86,.86,.37)],
	[Vector4(.08,.9,.34,.67),Vector4(.34,.67,.75,.09),Vector4(.61,.81,.95,.15)],
	[Vector4(.12,.35,.49,.19),Vector4(.49,.19,.89,.35),Vector4(.12,.67,.49,.84),Vector4(.49,.84,.89,.67)],
	[Vector4(.03,.63,.96,.63),Vector4(.03,.73,.96,.73),Vector4(.04,.84,.96,.84)],
	[Vector4(.07,.18,.45,.53),Vector4(.45,.53,.07,.9),Vector4(.93,.18,.55,.53),Vector4(.55,.53,.93,.9)]
]

## Sublimação por faixas de vértices. Cada Vector4 define os dois lados
## de uma fileira (u,v). A ficha e a luta leem a mesma matriz. Cada ilha
## começa com a cobertura de pigmento, seguida de duas ou mais fileiras.
const INLAYS := {
	12: [
		[.83,Vector4(.035,.59,.035,.92),Vector4(.24,.38,.24,.6),Vector4(.44,.35,.44,.47),Vector4(.65,.47,.65,.54),Vector4(.85,.67,.85,.69)],
		[.48,Vector4(.31,.68,.31,.70),Vector4(.52,.55,.52,.64),Vector4(.79,.73,.79,.89),Vector4(.955,.72,.955,.91)]],
	13: [
		[.86,Vector4(.49,.11,.51,.11),Vector4(.36,.37,.64,.37),Vector4(.43,.59,.57,.59),Vector4(.498,.77,.502,.77)],
		[.66,Vector4(.15,.23,.16,.23),Vector4(.21,.50,.33,.42),Vector4(.46,.74,.47,.73)],
		[.66,Vector4(.84,.23,.85,.23),Vector4(.67,.42,.79,.50),Vector4(.53,.73,.54,.74)]],
	14: [
		[.9,Vector4(.04,.60,.04,.89),Vector4(.32,.44,.32,.73),Vector4(.66,.245,.66,.534),Vector4(.96,.073,.96,.362)],
		[.38,Vector4(.04,.23,.04,.46),Vector4(.71,.066,.71,.075)]],
	15: [
		[.87,Vector4(.06,.16,.06,.31),Vector4(.44,.42,.44,.655),Vector4(.92,.036,.92,.086)],
		[.47,Vector4(.27,.72,.29,.72),Vector4(.45,.76,.45,.80),Vector4(.89,.28,.89,.3)]],
	16: [
		[.94,Vector4(.09,.82,.11,.8),Vector4(.23,.43,.35,.40),Vector4(.49,.07,.50,.07)],
		[.84,Vector4(.23,.93,.25,.92),Vector4(.44,.54,.56,.48),Vector4(.73,.17,.74,.17)],
		[.63,Vector4(.45,.94,.46,.94),Vector4(.63,.55,.75,.51),Vector4(.91,.19,.92,.19)]],
	17: [
		[.71,Vector4(.1,.39,.11,.39),Vector4(.11,.39,.32,.32),Vector4(.11,.62,.32,.69),Vector4(.43,.74,.44,.749)],
		[.52,Vector4(.56,.25,.57,.25),Vector4(.68,.31,.89,.39),Vector4(.68,.69,.89,.62),Vector4(.89,.62,.9,.62)],
		[.97,Vector4(.49,.29,.51,.29),Vector4(.37,.52,.62,.52),Vector4(.49,.73,.51,.73)]],
	18: [
		[.88,Vector4(.13,.58,.87,.58),Vector4(.15,.48,.85,.48),Vector4(.24,.36,.76,.36),Vector4(.33,.29,.67,.29),Vector4(.44,.26,.56,.26)],
		[.60,Vector4(.13,.68,.85,.68),Vector4(.32,.8,.67,.8)]],
	19: [
		[.87,Vector4(.05,.29,.065,.3),Vector4(.05,.51,.35,.52),Vector4(.05,.78,.065,.77)],
		[.68,Vector4(.935,.3,.95,.29),Vector4(.65,.52,.95,.51),Vector4(.935,.78,.95,.78)],
		[.44,Vector4(.29,.08,.7,.08),Vector4(.49,.34,.51,.34)]]
}

const COLLECTION := {
	"Noturno":[0,9,1,3,10,1,3], "Costa":[21,16,0,1,8,4,1],
	"Raiz":[7,18,1,2,9,2,1], "Arena":[5,1,2,1,11,3,2],
	"Gelo":[17,2,0,3,6,5,3], "Pulso":[6,20,1,3,7,0,2],
	"Praia":[2,1,3,3,12,6,1], "Sião":[5,9,4,3,13,1,2],
	"Fusão":[0,18,5,1,14,8,2], "Tatame":[20,0,6,1,15,3,1],
	"Gume":[21,16,7,1,16,4,1], "Corrente":[1,2,5,1,17,8,1],
	"Fronteira":[7,9,4,3,18,7,3], "Carbono":[0,1,6,1,19,8,1]}
const KIT_KEYS := ["sh_c","sh_t","kit_cut","sh_d","sh_print","sh_fabric","sh_walk"]
## Costuras em coordenadas da peça. Da cintura à barra, ambas as
## representações 2D consultam o mesmo molde.
const SEAMS := [[],
	[Vector4(0.09,0.28,0.84,0.84)],
	[Vector4(0.18,0.18,0.13,0.88),Vector4(0.28,0.18,0.23,0.88)],
	[Vector4(0.06,0.33,0.45,0.445),Vector4(0.45,0.445,0.89,0.33),
	 Vector4(0.06,0.506,0.45,0.621),Vector4(0.45,0.621,0.89,0.506),
	 Vector4(0.06,0.682,0.45,0.797),Vector4(0.45,0.797,0.89,0.682)]]
const PANELLING := ["Clássico","Diagonal","Duplo","Espinha"]
const PIPING := ["Padrão","Detalhe","Marfim","Dourado"]
const PATCH := ["Padrão","Nome e país","Sem etiqueta"]
const SIZE_LIMITS := {"sh_length":Vector2(0.82,1.12), "sh_fit":Vector2(0.65,1.30)}
const DETAILS := {"sh_length":1.0,"sh_fit":1.0,"sh_panel":0, "sh_edge":0, "sh_patch":0, "sh_boot":-1, "sh_glove":-1}
const STORED := ["sh_c","sh_t","kit_cut","sh_d","sh_print","sh_fabric","sh_walk","outfit","kit_color","sh_title","sh_thread","sh_ink","sh_panel","sh_edge","sh_patch","sh_boot","sh_glove","sh_length","sh_fit"]
const WEIGHTS := ["Fino", "Regular", "Largo"]


static func collection_kit(label: String) -> Dictionary:
	var out := {"sh_title":2,"sh_thread":1,"sh_ink":-1}
	for i in KIT_KEYS.size():
		out[KIT_KEYS[i]] = COLLECTION[label][i]
	return out


static func snapshot(look: Dictionary, kit: Dictionary) -> Dictionary:
	var d := {"sh_c": -1,"sh_t": -1, "kit_cut":int(kit.cut), "sh_d":int(kit.stripe)+2*int(kit.band),
		"sh_print":int(kit.pattern),"sh_fabric":int(kit.fabric),"sh_walk":0,"outfit":0,"kit_color":-1,"sh_title":0,"sh_thread":1,"sh_ink":-1}
	d.merge(DETAILS)
	for key: String in STORED:
		if look.has(key):
			d[key] = look[key]
	# Legado com a cor da camiseta também no calção. Guardar a intenção, não uma cor aproximada.
	if not look.has("sh_c") and look.has("kit_color"):
		d.sh_c = -2
	return d


static func material(index: int) -> Vector4:
	return MATERIALS[clampi(index, 0, MATERIALS.size() - 1)]


static func weave(index: int) -> Vector4:
	return WEAVE[clampi(index, 0, WEAVE.size() - 1)]


static func surface_friction(index: int) -> float:
	return material(index).w


static func outfit(look: Dictionary) -> int:
	return clampi(int(look.get("outfit", 0)), 0, NAMES.size() - 1)

static func color(look: Dictionary) -> Color:
	return COLORS[clampi(int(look.get("kit_color", 0)), 0, COLORS.size() - 1)]


## Calção de luta personalizado (1.25): cor, detalhe, desenho e corte escolhidos no Visual.
## Sem escolha, o calção é o da equipe (ou o sorteado de quem treina sozinho).
const SHORTS_COLORS := [Color("16171b"), Color("f1f0ec"), Color("1f3a6e"), Color("2b4ba8"), Color("6fa8dc"),
	Color("b3262e"), Color("6e1e2c"), Color("1e6b45"), Color("6b7a3a"), Color("d9a521"), Color("d8641f"),
	Color("5b2a86"), Color("c2417a"), Color("157a7a"), Color("6b6e78"), Color("604735"), Color("d7cdc0"), Color("bfcbe5"), Color("bdde3d"), Color("902247"), Color("a67c46"), Color("0b4e55"), Color("102116")]
const SHORTS_COLOR_NAMES := ["Preto", "Branco", "Marinho", "Azul", "Celeste", "Vermelho", "Vinho", "Verde",
	"Oliva", "Dourado", "Laranja", "Roxo", "Rosa", "Turquesa", "Cinza", "Café", "Areia", "Gelo", "Lima", "Amora", "Bronze", "Petróleo", "Mata"]
const DESIGNS := ["Liso", "Faixa lateral", "Cós", "Faixa e cós", "Bandeira"]


## Cores do calção na bandeira do país: a de fundo e a que mais contrasta com ela.
static func flag_colors(nation: String) -> Array:
	var spec: Dictionary = DataDB.nation(nation).get("flag", {})
	var cols: Array = []
	for c in spec.get("c", []):
		cols.append(Color(String(c)))
	for k in ["k", "e"]:
		var extra: Dictionary = spec.get(k, {})
		if extra.has("c"):
			cols.append(Color(String(extra["c"])))
	if cols.is_empty():
		return [Color("16171b"), Color("f1f0ec")]
	# Fundo branco vira detalhe: o calção fica na cor forte da bandeira.
	var main: Color = cols[0]
	if main.get_luminance() > 0.85:
		for c: Color in cols:
			if c.get_luminance() < 0.7:
				main = c
				break
	var best: Color = main
	var gap := -1.0
	for c: Color in cols:
		var d := absf(c.get_luminance() - main.get_luminance()) + 0.6 * absf(c.h - main.h) + 0.3 * absf(c.s - main.s)
		if d > gap:
			gap = d
			best = c
	if gap < 0.15:
		best = Color("f1f0ec") if main.get_luminance() < 0.5 else Color("16171b")
	return [main, best]


## A mesma escolha já usada no combate, compartilhada com ficha e retrato.
static func fight_kit(w: GameWorld, f: Fighter, regular: bool = false) -> Dictionary:
	const Fightwear := preload("res://scripts/generation/ufc_fightwear.gd")
	var official := Fightwear.profile(w, f)
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id,f.first,f.last,"kit"])
	var t := w.team(f.team_id) if w != null else null
	var main := Color("16171b")
	var accent := Color("c8102e")
	if t != null:
		main = t.color1
		accent = t.color2 if not t.color2.is_equal_approx(main) else main.lightened(0.4)
	else:
		var a := r.randi()%Rig2D.KIT_COLORS.size()
		var b := (a+1+r.randi()%(Rig2D.KIT_COLORS.size()-1))%Rig2D.KIT_COLORS.size()
		main = Color(Rig2D.KIT_COLORS[a])
		accent = Color(Rig2D.KIT_COLORS[b])
		if absf(main.get_luminance()-accent.get_luminance())<0.18:
			accent = Color("f1f0ec") if main.get_luminance()<0.5 else Color("16171b")
	var stripe := r.randf()<0.6
	var band := r.randf()<0.65
	if not official.is_empty():
		main = Color(String(official.cor))
		accent = Color(String(official.detalhe))
		stripe = false
		band = true
	var lk := f.look if official.is_empty() else Fightwear.overrides(f)
	var sc := int(lk.get("sh_c", -1))
	var st := int(lk.get("sh_t", -1))
	var design := int(lk.get("sh_d", -1))
	if sc >= 0:
		main = SHORTS_COLORS[clampi(sc, 0, SHORTS_COLORS.size() - 1)]
	elif (sc == -2 or not lk.has("sh_c")) and lk.has("kit_color"):
		main = color(lk) # saves de antes de 1.25: a cor da roupa valia para o calção
	if st >= 0:
		accent = SHORTS_COLORS[clampi(st, 0, SHORTS_COLORS.size() - 1)]
	elif sc >= 0 and absf(main.get_luminance() - accent.get_luminance()) < 0.18:
		accent = Color("f1f0ec") if main.get_luminance() < 0.5 else Color("16171b")
	if design == 4:
		var fc := flag_colors(f.nation)
		main = fc[0]
		accent = fc[1]
		stripe = true
		band = true
	elif design >= 0:
		stripe = design in [1, 3]
		band = design in [2, 3]
	# O atleta escolhe pelo estilo e pela identidade. Não consome a sequência da simulação.
	var cut := r.randi_range(0, 2)
	if r.randf() < 0.69:
		if f.base in ["muay_thai", "muaythai", "kickboxing", "taekwondo"]:
			cut = 1
		elif f.base in ["wrestling", "sambo", "judo", "greco", "jiu_jitsu", "bjj"]:
			cut = 2
		else:
			cut = 0
	# Segunda seleção local para os novos moldes. Personalizações e
	# conjuntos gravados têm prioridade e o RNG da carreira é intocado.
	var gear := RandomNumberGenerator.new()
	gear.seed = hash([f.id,f.first,f.last,"fardamento"])
	var options := [0,1,2,3,5,7]
	match f.base:
		"muay_thai","muaythai": options = [1,1,4,4,4,7]
		"kickboxing","taekwondo","karate": options = [0,1,4,5,7,7]
		"wrestling","sambo","judo","greco","jiu_jitsu","bjj": options = [2,2,5,5,6,6]
		"boxe": options = [0,0,1,3,3,5]
	if gear.randf() < 0.72:
		cut = options[gear.randi() % options.size()]
	var pattern := clampi(int(lk.get("sh_print", r.randi_range(0, PRINTS.size()-1))), 0, PRINTS.size()-1)
	if not official.is_empty():
		cut = int(official.corte)
		if not lk.has("sh_print"):
			pattern = int(official.estampa)
	cut = clampi(int(lk.get("kit_cut", cut)), 0, CUTS.size() - 1)
	var fabric := r.randi_range(0, 2)
	if r.randf() < 0.43:
		# A malha acompanha a compressão. Nos cortes soltos há opções
		# de pano bem leve e de trama mais pesada e resistente.
		fabric = 3 if cut == 2 else (4 if cut == 1 or r.randf() < 0.54 else 5)
	if cut >= 3 or gear.randf() < 0.46:
		var fabrics: Array = [[0,2,4,6],[0,1,4,7],[3,8,3,8],[2,4,5,6],[1,1,7,1],[4,6,8,6],[3,8,8,3],[4,6,8,4]][cut]
		fabric = fabrics[gear.randi() % fabrics.size()]
	if not official.is_empty():
		fabric = Fightwear.fabric(cut)
	fabric = clampi(int(lk.get("sh_fabric", fabric)), 0, FABRICS.size() - 1)
	var title := not regular and w != null and f.id >= 0 and int(w.champions.get(f.division, -1)) == f.id
	var mode := clampi(int(lk.get("sh_title", 0)), 0, TITLE_KITS.size()-1)
	# Respeitar também os visuais importados antes de existir sh_title.
	if not official.is_empty() and not lk.has("sh_title") and (sc >= 0 or st >= 0 or design >= 0 or int(lk.get("sh_ink",-1)) >= 0):
		mode = 2
	if title and mode < 2:
		main = Color("151620") if mode == 0 else Color("F3EFE4")
		accent = Color("E2B558") if mode == 0 else Color("B18434")
		stripe = true
		band = true
		if not official.is_empty() and not lk.has("sh_title") and official.has("titulo"):
			main = Color(String(official.titulo))
		if not lk.has("sh_print") and official.is_empty():
			pattern = 3
	var index := clampi(int(lk.get("sh_ink",-1)),-1,SHORTS_COLORS.size()-1)
	var thread: Color = accent if index < 0 or (title and mode < 2) else SHORTS_COLORS[index]
	if not official.is_empty() and not (title and mode < 2) and index < 0 and sc < 0 and st < 0 and design < 0 and not lk.has("kit_color"):
		thread = Color(String(official.tinta))
		# No UFC o calção é de uma cor só e o desenho sai tom sobre tom. Só as peças de coleção com o
		# nome do atleta usam a estampa forte.
		if not official.has("colecao") and not lk.has("sh_print"):
			thread = tonal(main)
	var show_name: bool = not official.is_empty() or f.promo.get("org", "") == "ufc"
	match int(f.look.get("sh_patch",0)):
		1: show_name = true
		2: show_name = false
	# O molde do ringue é diferente do calção de MMA. O corte e o cetim
	# passam a ser os mesmos no provador, na pesagem e nos dois palcos.
	if f.look.has("bx_div"):
		cut = 3
		fabric = clampi(int(f.look.get("sh_fabric",1)),0,FABRICS.size()-1)
		if not lk.has("sh_d"):
			band = true
			stripe = true
		if not lk.has("sh_t") and main.get_luminance() < 0.23 and accent.get_luminance() < 0.23:
			accent = Color("#E2C47A")
	var stroke := clampi(int(lk.get("sh_thread",1)),0,2)
	return {"color":main, "trim":accent, "cut":cut, "thread":thread, "width":[0.65,1.0,1.82][stroke],
		"stripe":stripe, "band":band, "pattern":pattern, "fabric":fabric, "title":title,
		"label":KitLabel.text_of(f) if show_name else ""}


## A cor da roupa de apresentação também acompanha a entrada. A versão de
## título tem prioridade enquanto o atleta não escolher o conjunto pessoal.
static func walk_colors(w: GameWorld, f: Fighter, rig: Rig2D) -> Array[Color]:
	var team := w.team(f.team_id) if w != null and f.team_id >= 0 else null
	var shirt := team.color1 if team != null else rig.shorts.darkened(0.2)
	var trim := team.color2 if team != null else rig.corner
	if rig.kit_title and int(f.look.get("sh_title", 0)) != 2:
		shirt = rig.shorts
		trim = rig.trim
	elif f.look.has("kit_color"):
		shirt = color(f.look)
	if absf(shirt.get_luminance() - trim.get_luminance()) < 0.12:
		trim = Color("#F1F0EC") if shirt.get_luminance() < 0.5 else Color("#16171B")
	return [shirt, trim]


## Índice do desenho atual (o sorteado quando o jogador ainda não escolheu).
static func design_of(w: GameWorld, f: Fighter) -> int:
	if f.look.has("sh_d"):
		return clampi(int(f.look["sh_d"]), 0, DESIGNS.size() - 1)
	var k := fight_kit(w, f, true)
	return (1 if k.stripe else 0) + (2 if k.band else 0)

class_name Wardrobe
extends RefCounted
## Roupa de apresentação. O combate sempre conserva o equipamento regulamentar.
const NAMES := ["Luta", "Camiseta de treino", "Regata", "Manga longa", "Moletom", "Agasalho", "Casual"]
const COLORS := [Color("171b24"), Color("ebe8df"), Color("203c68"), Color("942e3c"), Color("306048"), Color("b68b36"), Color("614a78"), Color("487d85")]
const COLOR_NAMES := ["Preto", "Branco", "Azul", "Vermelho", "Verde", "Dourado", "Roxo", "Turquesa"]
const CUTS := ["Médio", "Curto", "Compressão"]

const WALK := ["Automática", "Camiseta", "Moletom", "Capuz erguido"]
const PRINTS := ["Liso", "V duplo", "Velocidade", "Losangos", "Raios", "Escamas"]
const FABRICS := ["Fosco", "Cetim", "Ripstop", "Malha elástica", "Microfibra", "Sarja"]
# Propriedades relativas de cada tecido. X é a folga, Y a massa, Z o
# amortecimento e W o atrito na lona. A ordem é a dos índices salvos.
const MATERIALS := [
	Vector4(1.0, 1.0, 0.49, 0.54), Vector4(1.16, 0.84, 0.46, 0.49),
	Vector4(0.74, 1.08, 0.70, 0.61), Vector4(0.42, 0.89, 0.92, 0.59),
	Vector4(1.08, 0.72, 0.58, 0.51), Vector4(0.79, 1.37, 0.76, 0.63),
]
# Rigidez à flexão, brilho, densidade das pregas e resistência à passagem
# do ar. Separadas da massa: o cetim leve infla, a microfibra respira.
const WEAVE := [
	Vector4(0.94, 0.14, 1.04, 0.90), Vector4(0.72, 0.95, 1.24, 1.12),
	Vector4(1.26, 0.32, 0.86, 0.97), Vector4(1.38, 0.41, 1.30, 0.35),
	Vector4(0.88, 0.24, 1.17, 0.65), Vector4(1.14, 0.09, 0.76, 0.85),
]
const TITLE_KITS := ["Preto e ouro", "Branco e ouro", "Meu conjunto"]

# Segmentos em coordenadas da malha da coxa. A mesma arte acompanha o corte e a dobra nos dois desenhos.
const PANELS := [
	[],
	[Vector4(.12,.32,.49,.68), Vector4(.49,.68,.88,.32), Vector4(.15,.5,.49,.83), Vector4(.49,.83,.85,.5)],
	[Vector4(.16,.84,.56,.24), Vector4(.3,.86,.68,.29), Vector4(.44,.84,.72,.43)],
	[Vector4(.22,.55,.48,.24), Vector4(.48,.24,.74,.55), Vector4(.74,.55,.48,.86), Vector4(.48,.86,.22,.55), Vector4(.33,.55,.48,.36), Vector4(.48,.36,.63,.55), Vector4(.63,.55,.48,.74), Vector4(.48,.74,.33,.55)],
	[Vector4(.14,.78,.29,.17), Vector4(.14,.78,.47,.21), Vector4(.14,.78,.65,.31), Vector4(.14,.78,.76,.49), Vector4(.14,.78,.79,.66), Vector4(.14,.78,.74,.81)],
	[Vector4(.14,.44,.34,.3), Vector4(.34,.3,.54,.44), Vector4(.54,.44,.74,.3), Vector4(.14,.62,.34,.48), Vector4(.34,.48,.54,.62), Vector4(.54,.62,.74,.48), Vector4(.14,.8,.34,.66), Vector4(.34,.66,.54,.8), Vector4(.54,.8,.74,.66)]
]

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
	Color("5b2a86"), Color("c2417a"), Color("157a7a"), Color("6b6e78")]
const SHORTS_COLOR_NAMES := ["Preto", "Branco", "Marinho", "Azul", "Celeste", "Vermelho", "Vinho", "Verde",
	"Oliva", "Dourado", "Laranja", "Roxo", "Rosa", "Turquesa", "Cinza"]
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
	var lk := f.look
	var sc := int(lk.get("sh_c", -1))
	var st := int(lk.get("sh_t", -1))
	var design := int(lk.get("sh_d", -1))
	if sc >= 0:
		main = SHORTS_COLORS[clampi(sc, 0, SHORTS_COLORS.size() - 1)]
	elif not lk.has("sh_c") and lk.has("kit_color"):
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
	var pattern := clampi(int(lk.get("sh_print", r.randi_range(0, PRINTS.size()-1))), 0, PRINTS.size()-1)
	cut = clampi(int(lk.get("kit_cut", cut)), 0, CUTS.size() - 1)
	var fabric := r.randi_range(0, 2)
	if r.randf() < 0.43:
		# A malha acompanha a compressão. Nos cortes soltos há opções
		# de pano bem leve e de trama mais pesada e resistente.
		fabric = 3 if cut == 2 else (4 if cut == 1 or r.randf() < 0.54 else 5)
	fabric = clampi(int(lk.get("sh_fabric", fabric)), 0, FABRICS.size() - 1)
	var title := not regular and w != null and f.id >= 0 and int(w.champions.get(f.division, -1)) == f.id
	var mode := clampi(int(lk.get("sh_title", 0)), 0, TITLE_KITS.size()-1)
	if title and mode < 2:
		main = Color("151620") if mode == 0 else Color("F3EFE4")
		accent = Color("E2B558") if mode == 0 else Color("B18434")
		stripe = true
		band = true
		if not lk.has("sh_print"):
			pattern = 3
	return {"color":main, "trim":accent, "cut":cut,
		"stripe":stripe, "band":band, "pattern":pattern, "fabric":fabric, "title":title}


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

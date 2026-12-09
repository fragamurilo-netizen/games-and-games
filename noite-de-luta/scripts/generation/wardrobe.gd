class_name Wardrobe
extends RefCounted
## Roupa de apresentação. O combate sempre conserva o equipamento regulamentar.
const NAMES := ["Luta", "Camiseta de treino", "Regata", "Manga longa", "Moletom", "Agasalho", "Casual"]
const COLORS := [Color("171b24"), Color("ebe8df"), Color("203c68"), Color("942e3c"), Color("306048"), Color("b68b36"), Color("614a78"), Color("487d85")]
const COLOR_NAMES := ["Preto", "Branco", "Azul", "Vermelho", "Verde", "Dourado", "Roxo", "Turquesa"]
const CUTS := ["Médio", "Curto", "Compressão"]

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
static func fight_kit(w: GameWorld, f: Fighter) -> Dictionary:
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
	return {"color":main,"trim":accent,"cut":clampi(int(lk.get("kit_cut",0)),0,2),"stripe":stripe,"band":band}


## Índice do desenho atual (o sorteado quando o jogador ainda não escolheu).
static func design_of(w: GameWorld, f: Fighter) -> int:
	if f.look.has("sh_d"):
		return clampi(int(f.look["sh_d"]), 0, DESIGNS.size() - 1)
	var k := fight_kit(w, f)
	return (1 if k.stripe else 0) + (2 if k.band else 0)

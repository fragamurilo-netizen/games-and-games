class_name Extras
extends RefCounted
## Marcas e acessórios de cada atleta: tatuagens (da pessoa), mangas de compressão, munhequeiras, fitas,
## faixa de cabeça, óculos e viseira (do esporte). Tudo sai da semente da pessoa: o mesmo atleta é sempre igual.

## Chance de cada item por uniforme: tat, manga, perna, munheq, fita, punho, faixa, oculos, viseira, joelho.
const ODDS := {
	"atletismo": {"tat": 0.35, "manga": 0.12, "perna": 0.10, "munheq": 0.10, "fita": 0.12, "faixa": 0.08, "oculos": 0.18},
	"fundo": {"tat": 0.25, "manga": 0.15, "perna": 0.22, "munheq": 0.08, "fita": 0.12, "faixa": 0.12, "oculos": 0.40, "viseira": 0.12},
	"arremesso": {"tat": 0.35, "punho": 0.35, "fita": 0.10},
	"basquete": {"tat": 0.50, "manga": 0.30, "perna": 0.25, "munheq": 0.30, "faixa": 0.28, "joelho": 0.10},
	"volei": {"tat": 0.25, "manga": 0.25, "punho": 0.20, "fita": 0.15, "joelho": 0.15},
	"praia": {"tat": 0.40, "oculos": 0.60, "viseira": 0.30, "fita": 0.20},
	"futebol": {"tat": 0.45, "punho": 0.25, "fita": 0.08},
	"rugby": {"tat": 0.45, "punho": 0.40, "fita": 0.15},
	"hoquei": {"tat": 0.30, "punho": 0.15, "munheq": 0.10},
	"polo": {"tat": 0.30},
	"raquete": {"tat": 0.15, "munheq": 0.55, "faixa": 0.30, "viseira": 0.12, "fita": 0.08},
	"ciclismo": {"tat": 0.15, "oculos": 0.85},
	"boxe": {"tat": 0.40}, "luta": {"tat": 0.35, "fita": 0.10}, "judogi": {"tat": 0.25}, "dobok": {"tat": 0.25},
	"natacao": {"tat": 0.22}, "sunga": {"tat": 0.30}, "neoprene": {"tat": 0.30}, "collant": {"tat": 0.05, "punho": 0.25}, "collant_curto": {"tat": 0.08, "punho": 0.35},
	"remo": {"tat": 0.20, "oculos": 0.50, "viseira": 0.20}, "vela": {"tat": 0.15, "oculos": 0.60},
	"skate": {"tat": 0.55, "munheq": 0.20}, "escalada": {"tat": 0.35, "punho": 0.20},
	"peso": {"tat": 0.35, "punho": 0.60, "fita": 0.20}, "beisebol": {"tat": 0.25, "munheq": 0.30, "oculos": 0.25}, "cricket": {"tat": 0.15, "munheq": 0.25, "oculos": 0.30},
	"mira": {"tat": 0.10}, "hipismo": {"tat": 0.08}, "esgrima": {"tat": 0.10}, "_": {"tat": 0.20},
}
static var all := false            # fotos de conferência: todo mundo com tudo
static var only_tat := false

const TAPES := ["#1f6fd0", "#e0408a", "#111318", "#d8b08a", "#e8e8e4", "#16a070"]
const INKS := ["#111921", "#171919", "#152128", "#112527", "#2e1a1d", "#14233b"]
const INK_STYLES := 15
const BASE_INKS := 10
const WRAPS := ["atletismo", "arremesso", "fundo", "basquete", "praia", "volei", "futebol", "goleiro", "raquete", "remo", "escalada", "peso", "mira"]
const CAPS := ["atletismo", "arremesso", "fundo", "praia", "raquete", "remo", "mira"]


static func _cover(kind: String, p: Dictionary) -> int:
	var style := clampi(int(p.get("spec", {}).get("turbante", 0)), 0, 5)
	if style == 5:
		return style if kind in CAPS else 0
	return style if kind in WRAPS else 0


## Só o molde desta prova cobre os fios. A ficha guarda o corte e
## capacetes, máscaras e toucas obrigatórias sempre têm preferência.
static func headwear(sp: Dictionary, kind: String, p: Dictionary) -> void:
	var cover := _cover(kind, p)
	if cover > 0:
		sp["casco"] = true
		if cover < 5:
			sp["cabelo"] = "raspado"


static func _odds(kind: String) -> Dictionary:
	if only_tat:
		return {"tat": 1.0}
	if all:
		return {"tat": 1.0, "manga": 1.0, "perna": 1.0, "munheq": 1.0, "fita": 1.0, "punho": 0.0, "faixa": 1.0, "oculos": 1.0, "viseira": 1.0, "joelho": 1.0}
	var k := kind.trim_suffix("_azul")
	return ODDS.get(k, ODDS["_"])


static func _rng(p: Dictionary, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(p.get("visual", p.get("semente", 1))) * 7919 + salt
	return r


## Peça escolhida no editor: -1 deixa o sorteio do esporte valer. Só entra onde a modalidade usa essa peça ou deixa usar.
static func _peca(kind: String, p: Dictionary, chave: String, item: String) -> int:
	var v := int((p.get("spec", {}) as Dictionary).get(chave, -1))
	if v > 0 and not _odds(kind).has(item) and not kind.trim_suffix("_azul") in WRAPS:
		return -1
	return v


static func _tom(v: int, p: Dictionary) -> Color:
	return [Color("#f4f4f0"), Color("#111318"), Person.col(str(p.get("pais", "BRA")), 0)][clampi(v, 0, 2)]


## Parâmetros do shader da pele (ver athlete_skin.gdshader).
static func pick(kind: String, p: Dictionary) -> Dictionary:
	var o := _odds(kind)
	var k := {}
	# O atleta criado usa a mesma pele em todas as modalidades. No restante
	# do elenco, a frequência varia com o esporte do sorteio.
	var r := _rng(p, 13)
	var roll := r.randf()
	var sa := r.randi_range(1, BASE_INKS)
	var sb := 1 + (sa - 1 + r.randi_range(1, BASE_INKS - 1)) % BASE_INKS
	var both := r.randf() < 0.53
	var left := r.randi() % 2 == 0
	var calf := r.randf() < 0.44
	var neck := r.randf() < 0.17
	var seed := r.randf()
	var spec: Dictionary = p.get("spec", {})
	if sa in [2,5] and seed < 0.48:
		sa = 14 if sa == 2 else 15
	var custom := clampi(int(spec.get("tatuagem", -1)), -1, INK_STYLES)
	var t := Vector4i.ZERO
	var chance := 0.43 if p.has("visual") else minf(0.70, 0.055 + 1.28 * float(o.get("tat", 0.2)))
	# O protetor cobre os punhos. No boxe, os desenhos principais
	# ocupam o deltoide e a face externa do braço acima do cotovelo.
	if kind.trim_suffix("_azul") == "boxe" and not p.has("visual"):
		chance = 0.78
		sa = 11 + sa % 5
		sb = 11 + (sa - 10 + sb % 4) % 5
		both = both and seed > 0.28
	if custom > 0:
		# O editor mostra a opção isolada no braço escolhido para a pessoa.
		match int(spec.get("tat_lado", -1)):
			0: left = true
			1: left = false
			2: t = Vector4i(custom, custom, 0, 0)
		if t == Vector4i.ZERO:
			t = Vector4i(custom, 0, 0, 0) if left else Vector4i(0, custom, 0, 0)
	elif custom == -1 and (only_tat or all or roll < chance):
		if both:
			t = Vector4i(sa, sb, 0, 0)
		elif left:
			t.x = sa
		else:
			t.y = sa
		if calf:
			t.z = r.randi_range(1, BASE_INKS)
		if neck:
			t.w = r.randi_range(1, 3)
	if int(spec.get("tat_perna", -1)) >= 0:
		t.z = clampi(int(spec["tat_perna"]), 0, BASE_INKS)
	if int(spec.get("tat_pescoco", -1)) >= 0:
		t.w = clampi(int(spec["tat_pescoco"]), 0, 3)
	k["tattoo"] = t
	k["tattoo_seed"] = seed
	k["ink_col"] = Color(INKS[r.randi() % INKS.size()])
	if int(spec.get("tat_tinta", -1)) >= 0:
		k["ink_col"] = Color(INKS[clampi(int(spec["tat_tinta"]), 0, INKS.size() - 1)])
	# acessórios: do esporte
	var q := _rng(p, 101 + (hash(kind) & 0xffff))
	var team := Person.col(str(p.get("pais", "BRA")), 0)
	var neutral: Color = [Color("#f2f2ee"), Color("#111318"), team][q.randi() % 3]
	var sl := Vector4.ZERO
	if q.randf() < float(o.get("manga", 0.0)):
		var w := q.randi() % 3
		sl.x = 1.0 if w != 1 else 0.0
		sl.y = 1.0 if w != 0 else 0.0
	if q.randf() < float(o.get("perna", 0.0)):
		var w2 := q.randi() % 4
		sl.z = 1.0 if w2 != 1 else 0.0
		sl.w = 1.0 if w2 != 0 else 0.0
	k["sleeve"] = sl
	k["sleeve_col"] = neutral
	var wr := Vector2.ZERO
	if q.randf() < float(o.get("munheq", 0.0)):
		var w3 := q.randi() % 3
		var wd := q.randf_range(0.045, 0.085)
		wr = Vector2(wd if w3 != 1 else 0.0, wd if w3 != 0 else 0.0)
	k["wrist"] = wr
	k["wrist_col"] = [Color("#f4f4f0"), team, Color("#111318")][q.randi() % 3]
	var tp := Vector4.ZERO
	if q.randf() < float(o.get("fita", 0.0)):
		if q.randi() % 2 == 0:
			tp.x = 1.0
		else:
			tp.y = 1.0
	if q.randf() < float(o.get("punho", 0.0)):
		tp.z = 1.0
	if q.randf() < float(o.get("joelho", 0.0)):
		tp.w = 1.0
	k["tape"] = tp
	k["tape_col"] = Color(TAPES[q.randi() % TAPES.size()])
	# joelheira de verdade, com volume: quase todo mundo no vôlei de quadra, parte do handebol
	var odds: float = {"volei": 0.94, "handebol": 0.45}.get(kind, 0.0)
	var pads := _rng(p, 313).randf() < odds
	k["joelheira"] = (1.0 if kind == "volei" else 0.8) if pads else 0.0
	k["joelheira_col"] = [Color("#15171c"), Color("#eceef0"), team.darkened(0.25)][hash(str(p.get("pais", ""))) % 3]
	if pads:
		tp.w = 0.0
		tp.x = 0.0
		tp.y = 0.0
		k["tape"] = tp
	var hb := q.randf() < float(o.get("faixa", 0.0))
	# A faixa pintada só funciona com a testa livre. Sob uma
	# franja, apenas pedaços dela ficariam visíveis no meio da risca.
	var cut := str((p.get("spec", {}) as Dictionary).get("cabelo", ""))
	var clear := cut in ["careca","coque","coque2","tranca","tranca2","rabo","rabo_alto",
		"coques_duplos","trancas_duplas","rabos_duplos","nago","nago_longo"]
	k["headband"] = 1.0 if hb and clear and _cover(kind, p) == 0 else 0.0
	k["headband_col"] = [Color("#f4f4f0"), team, Color("#111318")][q.randi() % 3]
	_escolhidas(k, kind, p)
	return k


## Peças que a pessoa escolheu no editor entram por cima do sorteio.
static func _escolhidas(k: Dictionary, kind: String, p: Dictionary) -> void:
	var lados := [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE]
	var v := _peca(kind, p, "ac_manga", "manga")
	var w := _peca(kind, p, "ac_perna", "perna")
	var sl: Vector4 = k["sleeve"]
	if v >= 0:
		sl.x = lados[v].x
		sl.y = lados[v].y
	if w >= 0:
		sl.z = lados[w].x
		sl.w = lados[w].y
	k["sleeve"] = sl
	v = _peca(kind, p, "ac_munheq", "munheq")
	if v >= 0:
		k["wrist"] = (lados[v] as Vector2) * 0.07
	v = _peca(kind, p, "ac_joelho", "joelho")
	if v >= 0:
		k["joelheira"] = 1.0 if v > 0 else 0.0
		if v > 0:
			k["joelheira_col"] = _tom(v - 1, p)
	v = _peca(kind, p, "ac_fita", "fita")
	if v >= 0:
		k["tape"] = [Vector4.ZERO, Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1)][v]
	v = _peca(kind, p, "ac_faixa", "faixa")
	if v >= 0:
		k["headband"] = 1.0 if v > 0 and _cover(kind, p) == 0 else 0.0
		if v > 0:
			k["headband_col"] = _tom(v - 1, p)
	v = int((p.get("spec", {}) as Dictionary).get("ac_cor", -1))
	if v >= 0:
		var c: Color = _tom(v, p) if v < 3 else [Color("#c8242c"), Color("#1f56c4"), Color("#16804a"), Color("#f0c22c"), Color("#e2589a")][mini(v - 3, 4)]
		k["sleeve_col"] = c
		k["wrist_col"] = c
		k["tape_col"] = c


## Acessórios de verdade, presos à cabeça: óculos esportivos e viseira.
static func wear(a: Athlete, p: Dictionary, kind: String) -> void:
	var o := _odds(kind)
	var q := _rng(p, 977 + (hash(kind) & 0xffff))
	var team := Person.col(str(p.get("pais", "BRA")), 0)
	var g := q.randf() < float(o.get("oculos", 0.0))
	var lens: Color = [Color("#15171c"), Color("#3a2410"), Color("#1b3a7a"), Color("#7a2a12"), Color("#2a6a4a")][q.randi() % 5]
	var frame: Color = [Color("#101114"), Color("#f2f2ee"), team, Color("#c81e1e")][q.randi() % 4]
	var v := q.randf() < float(o.get("viseira", 0.0))
	var casco := kind in ["beisebol", "cricket", "ciclismo", "vela", "hipismo"]
	var og := _peca(kind, p, "ac_oculos", "oculos")
	if og >= 0:
		g = og > 0
		if g:
			lens = [Color("#15171c"), Color("#3a2410"), Color("#1b3a7a"), Color("#7a2a12"), Color("#2a6a4a")][og - 1]
	var vi := _peca(kind, p, "ac_viseira", "viseira")
	if vi >= 0:
		v = vi > 0
	if g:
		Gear.glasses(a, frame, lens)
	var cover := _cover(kind, p)
	if cover == 5:
		Gear.helmet(a, "bone", team.darkened(0.14))
	elif cover > 0:
		var dye: Color = [Color("#222536"), team, Color("#f0ebe5"), team.darkened(0.24)][q.randi() % 4]
		Gear.turban(a, cover, dye, Person.col(str(p.get("pais", "BRA")), 1))
	elif v and not casco:
		Gear.visor(a, _tom(vi - 1, p) if vi > 0 else [Color("#f4f4f0"), team, Color("#111318")][q.randi() % 3])

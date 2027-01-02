class_name FighterGenerator
extends RefCounted
## Cria lutadores coerentes: país → origem (nome e rosto) → arte marcial de base → atributos
## puxados pela base e pelo físico da categoria → idade, potencial e cartel compatíveis com o
## nível. O nível alvo vem de fora (o gerador do mundo distribui do campeão ao estreante).

const Profile := preload("res://scripts/generation/generated_profile.gd")
const Circuit := preload("res://scripts/generation/circuit_fighter.gd")
const ATTR_MIN := 18.0
const ATTR_MAX := 99.0

static var _nation_keys: Array = []
static var _nation_w: Array = []
static var _nation_w_f: Array = []
static var _nation_elite: Array = []
static var _nation_elite_f: Array = []
static var _nation_sz: Array = []


static func _prepare_nations() -> void:
	if not _nation_keys.is_empty():
		return
	var n: Dictionary = DataDB.fight_nations()
	for k in n:
		_nation_keys.append(String(k))
		var w := float(n[k]["w"])
		_nation_w.append(w)
		_nation_w_f.append(w * float(n[k].get("fem", 1.0)))
		_nation_elite.append(float(n[k].get("elite", 0.7)))
		_nation_elite_f.append(float(n[k].get("elite_f", n[k].get("elite", 0.7))))
		_nation_sz.append(float(n[k].get("sz", 0.0)))


## O quanto o nível pesa na escolha do país: nada no amador, tudo na elite.
static func elite_t(level: float) -> float:
	return clampf((level - 62.0) / 22.0, 0.0, 1.0)


## País de quem nasce no mundo do MMA. `level`: perto do topo das categorias, quem forma campeão
## (EUA, Brasil, Daguestão, Geórgia, Cazaquistão) pesa mais; o resto do mundo chega como
## prospecto e some antes da elite, como na vida real.
## `wt`: o peso da categoria (0 o mosca, 1 o pesado; -1 sem categoria): cada país tem o seu tamanho
## (o mexicano e o japonês nas leves, o croata e o camaronês nas pesadas).
static func pick_nation(rng: RandomNumberGenerator, fem: bool, level: float = 0.0, wt: float = -1.0) -> String:
	_prepare_nations()
	var base: Array = _nation_w_f if fem else _nation_w
	var t := elite_t(level)
	if t <= 0.0 and wt < 0.0:
		return _nation_keys[maxi(0, RngUtil.weighted_index(rng, base))]
	var el: Array = _nation_elite_f if fem else _nation_elite
	var ws: Array = []
	for i in base.size():
		ws.append(float(base[i]) * pow(float(el[i]), 3.0 * t) * GenReal.size_mult(float(_nation_sz[i]), wt))
	return _nation_keys[maxi(0, RngUtil.weighted_index(rng, ws))]




static func _gauss(rng: RandomNumberGenerator, sd: float) -> float:
	return rng.randfn(0.0, sd)


## Altura média por categoria (homens e mulheres), medida no UFC: ver GenReal.
const HEIGHT := GenReal.HEIGHT


## O intercâmbio de academias permite treinar fora da escola mais
## comum no país. Pesos de jogo por circuito, com opções em todas as fases.
const CIRCUIT_SCHOOLS := {
	"UEFA": {"mma": 10, "wrestling": 6, "kickboxing": 6, "boxe": 5, "bjj": 4, "judo": 3, "sambo": 2},
	"CONMEBOL": {"mma": 10, "bjj": 7, "muay_thai": 5, "boxe": 5, "wrestling": 4, "nogi": 3, "judo": 2},
	"CONCACAF": {"mma": 10, "wrestling": 6, "boxe": 6, "bjj": 5, "kickboxing": 4, "nogi": 3, "muay_thai": 2},
	"CAF": {"mma": 10, "boxe": 6, "kickboxing": 5, "wrestling": 5, "bjj": 5, "muay_thai": 3, "judo": 2},
	"AFC": {"mma": 10, "kickboxing": 6, "muay_thai": 5, "wrestling": 5, "boxe": 4, "bjj": 3, "judo": 3},
	"OFC": {"mma": 10, "boxe": 6, "kickboxing": 6, "bjj": 4, "wrestling": 4, "muay_thai": 3, "nogi": 3},
}


static func _circuit_school(f: Fighter, original: String, name_seed: int) -> String:
	var confed := String(DataDB.nation(f.nation).get("confed", ""))
	if not CIRCUIT_SCHOOLS.has(confed):
		return original
	var local := RandomNumberGenerator.new()
	local.seed = hash(["circuito", f.first, f.last, f.id] if NameGenerator.reference else ["circuito", name_seed, f.id])
	if local.randf() >= 0.19:
		return original
	return String(RngUtil.weighted_key(local, CIRCUIT_SCHOOLS[confed]))


static func _named(f: Fighter, nm: Dictionary) -> void:
	f.first = String(nm["first"])
	f.last = String(nm["last"])
	f.family_first = bool(nm.get("family_first", false))


## Um lutador da categoria `div` com nível alvo `level` e idade `age_` (0 = sorteia).
## `amateur`: ainda sem luta profissional (prospecto do mercado).
static func make(w: GameWorld, div: String, level: float, age_: int = 0, amateur: bool = false, nation: String = "", school: String = "") -> Fighter:
	var rng := w.rng
	var d := DataDB.division(div)
	var fem := String(d.get("sex", "m")) == "f"
	var f := Fighter.new()
	f.id = w.new_id()
	f.sex = "f" if fem else "m"
	f.division = div
	f.nation = nation if nation != "" else pick_nation(rng, fem, level if not amateur else 0.0, float(d.get("wt", 0.5)))
	var origin := NameGenerator.pick_origin(rng, f.nation, fem, elite_t(level) if not amateur else 0.0)
	f.eth = int(origin["eth"])
	var placeholder := RealWorld.is_real(w) and w.week == 0 and not (amateur and Promotions.expanded(w)) and not w.has_meta(&"casas")
	var generated := Profile.DIVISIONS.has(div) and not RealWorld.pending and not placeholder
	# O nome sai lá embaixo, quando a cidade e a idade já se conhecem. A semente é daqui, e é ela que
	# alimenta os sorteios à parte: mudar uma lista de nomes não muda a pessoa.
	var name_seed := 0
	if NameGenerator.reference:
		_named(f, NameGenerator.generate(rng, String(origin["c"]), _used(w), fem, _div_last(w, div), f.nation if generated else ""))
	else:
		name_seed = rng.randi()
	var cities: Array = DataDB.cities(f.nation)
	if not cities.is_empty():
		f.city = String((cities[rng.randi_range(0, mini(cities.size() - 1, 14))] as Array)[0])
	# Sorteio à parte para a terra, a arte rara e o dom (não mexe no resto do mundo gerado).
	var vr := RandomNumberGenerator.new()
	vr.seed = hash([f.id, f.first, f.last, "vida"] if NameGenerator.reference else [f.id, name_seed, "vida"])
	var hm := Bio.home(vr, f.nation, String(origin["c"]))
	if hm != "":
		f.city = hm
	f.base = Styles.pick_base(rng, f.nation, String(origin["c"]), fem)
	# O Mundo real prepara vagas antes de aplicar fichas e históricos na
	# semana inicial. Mantém os sorteios dessas vagas e da importação.
	if generated:
		f.base = _circuit_school(f, f.base, name_seed)
	var rare := Bio.rare_base(vr, fem)
	if rare != "":
		f.base = rare
	# No editor a escola entra antes das medidas, trajetória, atributos e cartel.
	if school != "" and Styles.bases().has(school):
		f.base = school
	f.base2 = Styles.pick_second(rng, f.base, fem)
	var age := age_
	if age <= 0:
		if amateur:
			age = rng.randi_range(18, 24)
		elif generated:
			age = Profile.age_for(rng, level, d)
		else:
			age = GenReal.age_for(rng, level, div, fem)
	f.birth_month = rng.randi_range(1, 12)
	f.birth_year = w.year() - age - (1 if f.birth_month > w.month() else 0)
	if not NameGenerator.reference:
		_named(f, NameGenerator.generate(rng, String(origin["c"]), _used(w), fem, _div_last(w, div), f.nation,
			{"seed": name_seed, "born": f.birth_year, "eth": f.eth, "city": f.city}))
	f.peak_age = clampi(int(round(rng.randfn(29.5 + float(d.get("wt", 0.5)) * 1.5, 1.6))), 26, 34)
	if generated:
		Profile.body(f, rng, d)
	else:
		GenReal.body(f, rng, div)
	_make_attrs(f, rng, level, age, d, generated)
	# Potencial: os jovens ainda têm para onde crescer.
	var gap := 0.0
	if age < 29:
		gap = maxf(0.0, (29.0 - age) * rng.randf_range(0.6, 2.4))
	f.potential = clampf(level + gap + rng.randf_range(0.0, 3.0), level, 96.0)
	Bio.roll_gift(vr, f)
	if amateur or age <= 26:
		# Talento: entre os amadores e os profissionais novos, alguns nasceram para a elite (sorteio
		# à parte). Sem isso a elite envelhece e ninguém chega no lugar. Um em cada dez (eram 4%, e só
		# entre os amadores): com menos, 3,5% da safra tinha potencial 85 ou mais, contra 8% a 13% das
		# idades do mundo inicial, e o top 5 das categorias perdia 4 a 5 pontos em dez anos
		# (tools/decade_gate.gd). Os profissionais novos do mundo inicial são a primeira leva: até
		# 26 anos desde a 1.55.0, porque as idades reais da 1.44.0 (top 15 com 32) deixaram menos
		# gente com 24 ou menos na elite inicial.
		var trng := RandomNumberGenerator.new()
		trng.seed = hash([f.id, level, "talento"])
		var roll := trng.randf()
		if roll < 0.10:
			f.potential = clampf(f.potential + trng.randf_range(22.0, 34.0), level, 96.0)
		elif roll < 0.22:
			f.potential = clampf(f.potential + trng.randf_range(9.0, 20.0), level, 96.0)
		elif roll < 0.45:
			f.potential = clampf(f.potential + trng.randf_range(2.0, 9.0), level, 96.0)
	# Rosto
	f.face_seed = rng.randi()
	f.look = {"wt": float(d.get("wt", 0.5))}
	if fem:
		f.look["fem"] = 1
	# O caminho até o MMA (seleção, faculdade, estádio, faixa-preta...) mexe no perfil e diz quando
	# ele estreou.
	if generated:
		f.look["cu"] = String(origin["c"])
	Trajetoria.assign(f, vr, level, age, amateur, generated)
	# Cartel e fama
	if amateur:
		f.amateur = _amateur_record(f, rng)
	else:
		var capacity := 46
		if generated and age <= 19:
			# O editor permite estrear aos 18. Reservar ao menos oito semanas
			# entre lutas e não inventar resultados de antes da maioridade.
			capacity = 1 + maxi(0, w.week - PastFights.first_week(f, 18)) / 8
		_make_record(f, rng, level, age, generated, capacity)
	f.rating = 1000.0 + (level - 44.0) * 17.0 + rng.randfn(0.0, 25.0)
	f.rating += (int(f.record["w"]) - int(f.record["l"])) * 2.0
	f.popularity = clampf((level - 45.0) * 1.3 + int(f.record["w"]) * 0.8 + rng.randf_range(0.0, 10.0), 1.0, 90.0)
	# No UFC, mais de oito em cada dez têm apelido de ringue; nos circuitos menores, metade
	# (eram 61% no top 15 e 28% no fim da fila). A cultura continua pesando (nick_rate).
	if not amateur and rng.randf() < minf(0.96, clampf(0.52 + (level - 50.0) / 75.0, 0.4, 0.9) * nick_rate(String(origin["c"]))):
		f.nickname = nickname(w, rng, String(origin["c"]), fem, float(d.get("wt", 0.5)))
	f.condition = rng.randf_range(88.0, 100.0)
	if f.is_pro():
		f.last_fight_week = w.week - rng.randi_range(2, 22)
	f.wear = maxf(0.0, f.fights() * rng.randf_range(0.02, 0.06))
	if generated and (Promotions.expanded(w) or w.has_meta(&"origin")):
		Circuit.finish(f, age, level, w.week, d)
	elif generated:
		Profile.experience(f, w.week, age)
	f.look["cu"] = String(origin["c"])
	# Apelido de verdade pelo nome, pelo tamanho ou pela terra (Dudu, Marcão, Baiano), às vezes.
	if not amateur:
		f.nickname = Apelido.contextual(w, f, float(d.get("wt", 0.5)), age, f.nickname)
	_grooming(f, rng, String(origin["c"]))
	_marks(f, rng, generated)
	if generated:
		Profile.physique(f, rng, d, age)
		Profile.training_build(f, w.week)
		InkWear.design(f, age)
	else:
		physique(f, rng, String(origin["c"]))
	Persona.make(f, rng, String(origin["c"]))
	# Moral de partida: perto do meio, fixa pelo rosto (não gasta o sorteio do mundo).
	f.morale = 50.0 + float(absi(hash([f.face_seed, "moral"])) % 19)
	f.look["ink_age"] = age
	VisualIdentity.assign(w, f)
	if not w.has_meta(&"assembling_roster") and (generated or w.has_meta(&"origin")):
		preload("res://scripts/generation/portrait_cast.gd").assign(w,f)
	if MirrorWorld.is_mirror(w) and MirrorWorld.ready():
		MirrorWorld.avoid_namesake(f)
	return f


## Pista de formação disponível ao olheiro. Sem atribuir medalhas ou faixas
## a atletas reais, perfis editados e personagens com biografia própria.
static func formation(f: Fighter) -> String:
	if RealWorld.is_real_fighter(f) or not f.vida.has("circuito"):
		return Styles.describe(f)
	match String(Trajetoria.of(f)[0]):
		"universitario":
			return I18n.t("Wrestling universitário")
		"selecao":
			return I18n.t("Seleção de %s") % Trajetoria.art_word(f.base)
		"estadio":
			return I18n.t("Muay thai de estádio") if f.base == "muay_thai" and f.nation == "THA" else I18n.t("%s de competição") % Styles.short(f.base)
		"faixa_preta":
			return I18n.t("Faixa-preta de %s") % Trajetoria.art_word(f.base)
		"tardio":
			return I18n.t("Transição de outro esporte")
		"prodigio":
			return I18n.t("Treina desde a infância")
	if f.base2 != "" and f.base2 != f.base:
		return Styles.describe(f)
	return I18n.t("%s de academia") % Styles.short(f.base)


## Cabelo e barba de lutador, pela cultura (data/world/mma.json › grooming): no Daguestão e na
## Chechênia, cabelo na máquina e barba cheia sem bigode; na Tailândia, rosto limpo; no resto,
## muita gente com cabelo curto de quem treina todo dia. O resto fica com o gerador de rostos.
static func _grooming(f: Fighter, rng: RandomNumberGenerator, culture: String) -> void:
	if f.is_female():
		return
	var t := grooming_table(rng, culture)
	var dflt: Dictionary = DataDB.mma().get("grooming", {}).get("*", {})
	if rng.randf() < float(t.get("hair_p", dflt.get("hair_p", 0.0))):
		var hw: Dictionary = t.get("hair", dflt.get("hair", {}))
		if not hw.is_empty():
			f.look["hs"] = int(RngUtil.weighted_key(rng, hw))
	if rng.randf() < float(t.get("beard_p", 0.0)):
		var bw: Dictionary = t.get("beard", {})
		if not bw.is_empty():
			f.look["bd"] = int(RngUtil.weighted_key(rng, bw))


## Tabela de cabelo e barba da cultura (data/world/mma.json › grooming).
static func grooming_table(rng: RandomNumberGenerator, culture: String) -> Dictionary:
	var g: Dictionary = DataDB.mma().get("grooming", {})
	var parts := culture.split("+")
	var key := parts[0]
	if parts.size() > 1 and g.has(parts[1]) and rng.randf() < 0.6:
		key = parts[1]
	return g.get(key, g.get("*", {}))


## Marcas de quem luta: orelha de couve-flor em quem cresceu no tatame de luta agarrada, nariz
## torto em quem trocou muito em pé ou foi nocauteado, cicatriz na sobrancelha de cotovelada.
static func _marks(f: Fighter, rng: RandomNumberGenerator, generated: bool = false) -> void:
	var fam1 := Styles.family(f.base)
	var fam2 := Styles.family(f.base2) if f.base2 != "" else ""
	var years := clampf(float(f.fights() + int(f.amateur.get("w", 0)) + int(f.amateur.get("l", 0))) / 20.0, 0.3, 1.4)
	var sexk := 0.35 if f.is_female() and not generated else 1.0
	var ear: float = {"agarrada": 0.5, "completa": 0.12, "trocacao": 0.04}.get(fam1, 0.1)
	if f.base in ["wrestling", "folkstyle", "greco", "kurash", "laamb", "kushti", "bokh", "sumo"]:
		ear = 0.62
	if fam2 == "agarrada":
		ear += 0.1
	# Nos novos perfis só a prática e a experiência entram no cálculo.
	if not generated:
		for c: String in String(f.look.get("cu", "")).split("+"):
			if c in ["dag", "chech"]:
				ear = maxf(ear * 1.35, 0.4)
	if rng.randf() < ear * years * sexk:
		f.look["er"] = 6
	var hits := float(f.record.get("ko_l", 0)) * 0.12 + (0.18 if fam1 == "trocacao" else 0.05) + (0.12 if f.base == "boxe" else 0.0)
	if rng.randf() < hits * years * sexk:
		f.look["ns"] = int(RngUtil.weighted_key(rng, {"23": 2.0, "30": 1.5, "9": 1.0}))
	var cut := 0.22 if f.base in ["muay_thai", "lethwei"] else 0.06
	if rng.randf() < cut * years:
		f.look["sc"] = 1 if rng.randf() < 0.5 else -1


## Físico (chaves de `look`): `ms` músculo aparente, `tr` trapézio e pescoço de quem vive no
## clinch e na luta agarrada, `bf` gordura (pesados, pouco fôlego, veteranos), `tt` tatuagens no
## tronco (0 a 3, pela cultura: comuns no Brasil, nos EUA e no México, raras no Daguestão e no Japão).
static func physique(f: Fighter, rng: RandomNumberGenerator, culture: String = "") -> void:
	# As lendas reusam uma vaga e trocam os atributos e a escola por uma ficha histórica.
	f.look.erase("treino")
	var wt := float(DataDB.division(f.division).get("wt", 0.5))
	# A categoria mais pesada delas (66 kg) ainda é corpo de leve: a gordura não sobe como nos homens.
	var wt_fat := wt * (0.55 if f.is_female() else 1.0)
	var age := f.age(2027, 1) if f.birth_year > 0 else 28
	var grap := 0.0
	if f.base in ["wrestling", "folkstyle", "greco", "freestyle", "sambo", "sambo_combate", "judo", "kurash", "laamb", "catch", "kushti", "bokh", "sumo", "shuai_jiao"]:
		grap = 1.0
	elif Styles.family(f.base) == "agarrada":
		grap = 0.5
	# 3.64: calibrado nas fotos de corpo inteiro de 760 atletas reais. Quatro em cada cinco chegam
	# secos, um em cada oito é bem musculoso, e força alta não quer dizer corpo de fisiculturista.
	var ms := 0.5 + (f.a("forca") - 60.0) / 120.0 + grap * 0.06 + rng.randf_range(-0.19, 0.19)
	var bf := 0.085 + wt_fat * 0.07 + maxf(0.0, 60.0 - f.a("cardio")) / 260.0 + maxf(0.0, age - 32.0) * 0.0035 + rng.randf_range(-0.03, 0.08)
	if wt > 0.85 and rng.randf() < 0.35:
		var belly := rng.randf_range(0.12, 0.3) # o pesado de barriga (só nos homens; o sorteio fica igual)
		if not f.is_female():
			bf += belly
	var tr := grap * rng.randf_range(0.45, 1.0) + (f.a("forca") - 60.0) / 80.0 + (0.15 if f.base == "muay_thai" else 0.0)
	f.look["ms"] = snappedf(clampf(ms, 0.1, 1.0), 0.01)
	f.look["bf"] = snappedf(clampf(bf, 0.04, 0.6), 0.01)
	f.look["tr"] = snappedf(clampf(tr, 0.0, 1.0), 0.01)
	var tat: Dictionary = {"BRA": 0.55, "USA": 0.5, "MEX": 0.55, "NZL": 0.6, "POL": 0.45, "AUS": 0.5, "GBR": 0.45, "IRL": 0.4,
		"RUS": 0.3, "DAG": 0.03, "CHE": 0.03, "JPN": 0.12, "KOR": 0.12, "CHN": 0.12, "THA": 0.5, "NGA": 0.25, "KAZ": 0.12, "UZB": 0.08}
	var p := float(tat.get(f.nation, 0.3)) * (0.6 if f.is_female() else 1.0)
	for c: String in culture.split("+"):
		if c in ["dag", "chech", "afg", "persian", "tj", "maghreb"]:
			p = 0.04 # muçulmanos praticantes quase não tatuam
		elif c in ["jp", "kr", "cn", "kz", "uz"]:
			p = minf(p, 0.12)
	if rng.randf() < p:
		f.look["tt"] = 1 + int(rng.randf() < 0.45) + int(rng.randf() < 0.25)


## Depois de cada luta, a marca pode chegar: o corte vira cicatriz, o nocaute entorta o nariz, o
## tatame estoura a orelha.
static func battle_marks(f: Fighter, rng: RandomNumberGenerator, cut: float, lost_by_ko: bool, grappled: bool) -> void:
	if cut > 0.6 and not f.look.has("sc") and rng.randf() < 0.3:
		f.look["sc"] = 1 if rng.randf() < 0.5 else -1
	if lost_by_ko and not f.look.has("ns") and rng.randf() < (0.06 if f.is_female() else 0.12):
		f.look["ns"] = 23 if rng.randf() < 0.6 else 9
	if grappled and not f.look.has("er") and rng.randf() < (0.015 if f.is_female() else 0.04):
		f.look["er"] = 6


static func _used(w: GameWorld) -> Dictionary:
	if not w.has_meta(&"used_names"):
		var u := {}
		for f: Fighter in w.fighters.values():
			u[f.first + " " + f.last] = true
			u[NameGenerator._key(f.first + " " + f.last)] = true
		w.set_meta(&"used_names", u)
	return w.get_meta(&"used_names")


## Sobrenomes que já existem na categoria (ativos e aposentados): o gerador foge deles, para o
## ranking não ter três Silva e o histórico não confundir um com o outro.
static func _div_last(w: GameWorld, div: String) -> Dictionary:
	if not w.has_meta(&"div_last"):
		var m := {}
		for f: Fighter in w.fighters.values():
			if not m.has(f.division):
				m[f.division] = {}
			m[f.division][f.last] = true
		w.set_meta(&"div_last", m)
	var all: Dictionary = w.get_meta(&"div_last")
	if not all.has(div):
		all[div] = {}
	return all[div]


static func _lang_of(culture: String) -> String:
	return String((DataDB.mma().get("nick_lang", {}) as Dictionary).get(NameGenerator.base_culture(culture), "en"))


## Quanto a cultura usa apelido: quase todo brasileiro tem um; no Daguestão quase ninguém.
static func nick_rate(culture: String) -> float:
	return float((DataDB.mma().get("nick_rate", {}) as Dictionary).get(_lang_of(culture), 0.9))


## Apelidos já usados no mundo (ativos e aposentados): nenhum se repete.
static func _nick_used(w: GameWorld) -> Dictionary:
	if not w.has_meta(&"nick_used"):
		var u := {}
		for f: Fighter in w.fighters.values():
			if f.nickname != "":
				u[f.nickname] = true
		w.set_meta(&"nick_used", u)
	return w.get_meta(&"nick_used")


## Apelido de ringue na língua da cultura (às vezes em inglês, como muita gente usa no MMA), no
## feminino para elas, sem apelido de gigante para peso-mosca nem de baixinho para pesado, e
## nunca repetido no mundo. Sem nenhum livre, fica sem apelido.
static func nickname(w: GameWorld, rng: RandomNumberGenerator, culture: String, fem: bool = false, wt: float = 0.5) -> String:
	var m: Dictionary = DataDB.mma()
	var lang := _lang_of(culture)
	var src: Dictionary = m.get("nick_f" if fem else "nicknames", {})
	var langs: Array = [lang]
	if lang != "en":
		if rng.randf() < (0.15 if lang in ["pt", "es"] else 0.3):
			langs = ["en", lang]
		else:
			langs.append("en")
	var big: Array = m.get("nick_big", [])
	var small: Array = m.get("nick_small", [])
	var used := _nick_used(w)
	for lg: String in langs:
		var pool: Array = src.get(lg, [])
		if pool.is_empty():
			continue
		var start := rng.randi_range(0, pool.size() - 1)
		for i in pool.size():
			var n := String(pool[(start + i) % pool.size()])
			if used.has(n):
				continue
			if wt < 0.6 and big.has(n):
				continue
			if wt > 0.3 and small.has(n):
				continue
			used[n] = true
			return n
	return ""


## Uma especialidade altera também fundamentos praticados juntos. As aptidões
## inatas continuam independentes do treino, mas influem na técnica preferida.
const RELATED := {
	"maos": "defesa", "chutes": "movimentacao", "potencia": "maos",
	"clinch": "queda", "movimentacao": "defesa", "defesa": "movimentacao",
	"queda": "por_cima", "def_queda": "clinch", "por_cima": "queda",
	"por_baixo": "def_finalizacao", "finalizacao": "por_baixo",
	"def_finalizacao": "por_baixo", "forca": "clinch", "velocidade": "movimentacao",
	"cardio": "movimentacao", "queixo": "clinch", "coracao": "cardio", "qi": "defesa",
}


## Atributos: nível alvo + viés da arte marcial + físico da categoria + pontos fortes e fracos
## individuais; depois um ajuste para o nível calculado bater com o alvo.
static func _make_attrs(f: Fighter, rng: RandomNumberGenerator, level: float, age: int, d: Dictionary, generated: bool = false) -> void:
	var bias: Dictionary = Styles.attr_bias(f.base, f.base2)
	var wt := float(d.get("wt", 0.5))
	var ko := float(d.get("ko", 1.0))
	var at := {}
	for k: String in Fighter.ATTRS:
		at[k] = level + float(bias.get(k, 0.0)) * rng.randf_range(0.6, 1.15)
		if not generated:
			at[k] += _gauss(rng, 5.5)
	if generated:
		Profile.training(rng, at)
	# Queixo, coração, velocidade e potência: mais nascença do que nível (ver AttrModel).
	AttrModel.roll_innate(f, at, level, bias)
	# Físico pela categoria: pesados batem mais forte e cansam mais; leves são rápidos.
	at["potencia"] += (ko - 1.0) * 22.0
	at["velocidade"] -= (wt - 0.5) * 14.0
	at["cardio"] -= (wt - 0.5) * 10.0
	at["forca"] += (wt - 0.5) * 8.0
	at["movimentacao"] -= (wt - 0.5) * 6.0
	# O corpo: envergadura, altura na categoria e quanto ele anda acima do limite.
	var bm := AttrModel.body_mods(f)
	for k: String in bm:
		at[k] += float(bm[k])
	# Pontos fortes e fracos de cada um.
	var keys: Array = Fighter.ATTRS.duplicate()
	for i in 4:
		var idx := Profile.edge_index(rng, keys, bias, i) if generated else rng.randi_range(0, keys.size() - 1)
		var k: String = keys.pop_at(idx)
		var edge := rng.randf_range(6.0, 14.0) if i < 2 else -rng.randf_range(5.0, 13.0)
		at[k] += edge * 0.86
		at[RELATED[k]] += edge * 0.38
	# Idade: o jovem ainda não lê a luta; o veterano perdeu velocidade e fôlego.
	if age < 24:
		at["qi"] -= (24 - age) * 2.0
	if age > 32:
		var dec := float(age - 32)
		at["velocidade"] -= dec * 1.8
		at["cardio"] -= dec * 1.2
		at["queixo"] -= dec * 1.0
		at["qi"] += dec * 1.0
	for k: String in at:
		at[k] = clampf(at[k], ATTR_MIN, ATTR_MAX)
	f.attrs = at
	# Ajuste fino: desloca tudo até o nível calculado ficar perto do alvo.
	for _i in 6:
		var diff := level - float(f.level())
		if absf(diff) < 0.6:
			break
		# O ajuste mexe no que se aprende; o que é de nascença fica (ou quase).
		for k: String in at:
			at[k] = clampf(float(at[k]) + diff * float(AttrModel.LEVEL_SHARE.get(k, 1.0)), ATTR_MIN, ATTR_MAX)
	for k: String in at:
		at[k] = roundf(float(at[k]))
	f.attrs = at


## Cartel montado luta a luta como uma carreira de verdade (ver `GenReal.career`): estreia na idade
## do caminho de cada um, começo contra gente mais fraca, subida, auge e, para o veterano, a queda.
## Os métodos seguem a categoria (o pesado nocauteia, o mosca e elas vão mais para a decisão).
static func _make_record(f: Fighter, rng: RandomNumberGenerator, level: float, age: int, generated: bool = false, capacity: int = 46) -> void:
	var c := GenReal.career(f, rng, level, age, f.path, generated, capacity)
	if generated:
		f.vida["estreia_mma"] = int(c.debut)
	var rec: Dictionary = c["record"]
	# Invicto depois de 15 vitórias é raríssimo (um em cada geração): quase sempre houve uma
	# derrota no começo da carreira, longe da série atual
	# (e no topo do ranking quase ninguém chega sem ter perdido).
	var keep := 0.15 if int(rec["w"]) >= 15 else (0.45 if int(rec["w"]) >= 10 and level >= 70.0 else 1.0)
	var streak := int(c["streak"])
	if int(rec["l"]) == 0 and int(rec["w"]) >= 10 and rng.randf() >= keep:
		rec["w"] -= 1
		rec["dec_w" if int(rec["dec_w"]) > 0 else ("ko_w" if int(rec["ko_w"]) > 0 else "sub_w")] -= 1
		rec["l"] += 1
		rec["dec_l" if rng.randf() < 0.5 else ("ko_l" if rng.randf() < 0.5 else "sub_l")] += 1
		# A derrota ficou lá atrás, entre a segunda e a quinta luta: a série de hoje começa depois
		# dela (antes sobrava "15-1 com 16 vitórias seguidas").
		streak = mini(streak, int(rec["w"]) - 1 - absi(hash([f.id, "tropeco"])) % 4)
	if generated and _promessa(f, rec, level, age):
		streak = int(rec.w)
	f.record = rec
	f.streak = streak
	f.amateur = _amateur_record(f, rng)


## O promotor regional protege quem vende ingresso: boa parte dos bons de até 28 anos chega invicta ao fim das primeiras lutas. Só troca
## a derrota do começo por vitória, pelo mesmo caminho; não gasta o sorteio de quem gera o mundo.
static func _promessa(f: Fighter, rec: Dictionary, level: float, age: int) -> bool:
	var n := int(rec.w) + int(rec.l)
	if age > 28 or level < 53.0 or int(rec.l) < 1 or int(rec.l) > 2 or n < 4 or n > 10 or int(rec.get("d", 0)) + int(rec.get("nc", 0)) > 0:
		return false
	if float(absi(hash([f.face_seed, "promessa"])) % 1000) / 1000.0 >= (0.62 if int(rec.l) == 1 else 0.34):
		return false
	for k: String in ["ko", "sub", "dec"]:
		rec[k + "_w"] = int(rec.get(k + "_w", 0)) + int(rec.get(k + "_l", 0))
		rec[k + "_l"] = 0
	rec.w = n
	rec.l = 0
	return true


## Quem os olheiros acham num ginásio pequeno já chega com cartel: quatro a oito lutas e, em sete de cada dez casos, nenhuma derrota.
## O mundo do jogo mostra dois mil atletas, e o de verdade tem dezenas de milhares: é desse resto que sai metade do Contender Series.
static func do_interior(f: Fighter, age: int, clean := false) -> void:
	var h := absi(hash([f.face_seed, "interior"]))
	var n := 4 + h % 5 + int(clean and h % 3 == 0) * 2
	var lost := int((h / 7) % 10 >= 7 and not clean)
	var stop := clampf(float(DataDB.division(f.division).get("ko", 1.0)) * 0.50, 0.24, 0.66)
	var before := int(f.record.w) - int(f.record.l)
	for k: String in f.record:
		f.record[k] = 0
	for i in n:
		var luck := float(absi(hash([f.face_seed, i, "interior"])) % 1000) / 1000.0
		var how := "ko" if luck < stop else ("sub" if luck < stop + 0.25 else "dec")
		var side := "l" if lost == 1 and i == h % 3 else "w"
		f.record[side] = int(f.record[side]) + 1
		f.record[how + "_" + side] = int(f.record.get(how + "_" + side, 0)) + 1
	f.streak = n if lost == 0 else n - 1 - h % 3
	f.vida["estreia_mma"] = maxi(18, mini(int(f.vida.get("estreia_mma", age)), age - ceili(n / 2.6)))
	f.rating += 2.0 * (int(f.record.w) - int(f.record.l) - before)
	f.popularity = clampf(f.popularity + 0.6 * n, 1.0, 90.0)


## Cartel amador: quem veio da luta olímpica, do judô ou do muay thai de estádio quase não fez
## MMA amador (já chegou pronto); o garoto de academia fez de 3 a 10 lutas.
static func _amateur_record(f: Fighter, rng: RandomNumberGenerator) -> Dictionary:
	var kind := f.path.split(":")[0] if f.path != "" else "academia"
	if kind in ["selecao", "universitario", "estadio"]:
		return {"w": rng.randi_range(0, 3), "l": rng.randi_range(0, 1)}
	if kind == "tardio":
		return {"w": rng.randi_range(1, 5), "l": rng.randi_range(0, 2)}
	var n := rng.randi_range(3, 11)
	var l := mini(n - 1, int(round(absf(rng.randfn(0.0, 1.3)))))
	return {"w": n - l, "l": l}

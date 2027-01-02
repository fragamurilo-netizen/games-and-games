extends RefCounted
## O atleta criado do zero, sempre maior de idade. A ficha de matrícula diz quem é, de onde vem, que arte trouxe, que dom tem
## e como responde quando a luta aperta; aqui isso vira um atleta do mundo, na mesma régua dos outros amadores, e a vida dele
## (família, trabalho, dinheiro, técnico) começa do jeito que a origem manda.
##
## A ficha (`spec`): first, last, nation, city, div, origin, base, gift, a1, a2 (respostas), southpaw, height (0 = do sorteio),
## age, face (semente do rosto), look (aparência escolhida no estúdio, vazia = a do sorteio).
const LEVEL := 40.0
const CAST := &"portrait_cast"
const AGES := Vector2i(18, 24)

## n: nome; t: a linha da ficha; q: o que o técnico diz; bases: artes de quem vem dali, na ordem; path: trajetória
## (Trajetoria.KINDS); rec: cartel amador; fx: o que a vida pôs e tirou; job: trabalho; cash: o que tem guardado; pop: gente
## que já conhece; bond: como começa com cada um; grant: bolsa por semana até a semana dada.
const ORIGINS := {
	"projeto": {"n": "Projeto social", "t": "Entrou pelo lanche. Ficou pelo treino.",
		"q": "Varria o tatame antes da aula sem ninguém pedir. Eu reparei.",
		"bases": ["bjj", "boxe", "judo", "mma"], "path": "rua", "age": 19, "rec": [3, 1], "job": "aula", "cash": 350.0, "pop": 2.0,
		"fx": {"coracao": 6, "cardio": 5, "queixo": 2, "forca": -4, "qi": -2, "def_finalizacao": -2}, "bond": {"tecnico": 16.0}},
	"bairro": {"n": "Ringue do bairro", "t": "Aprendeu a bater com quem batia mais forte.",
		"q": "Essa mão é pesada. A guarda a gente conserta.",
		"bases": ["boxe", "muay_thai", "kickboxing", "mma"], "path": "rua", "age": 20, "rec": [4, 3], "job": "porta", "cash": 500.0, "pop": 4.0,
		"fx": {"queixo": 6, "potencia": 5, "maos": 3, "defesa": -6, "queda": -3, "qi": -3}, "bond": {"amigo": 14.0}},
	"selecao": {"n": "Seleção de base", "t": "Cinco anos de federação e nenhum soco na cara.",
		"q": "Derruba qualquer um aqui. Agora vai descobrir o que é apanhar em pé.",
		"bases": ["wrestling", "judo", "boxe", "taekwondo", "greco"], "path": "selecao", "age": 21, "rec": [1, 0], "job": "nada", "cash": 900.0, "pop": 5.0,
		"fx": {"cardio": 2}, "bond": {"mae": 6.0}, "grant": [90.0, 26]},
	"dono": {"n": "Filh{o|a} do dono da academia", "t": "Dormia no tatame antes de saber andar.",
		"q": "Conheço desde o berço. Aqui dentro não vai ter moleza por isso.",
		"bases": ["bjj", "mma", "muay_thai", "luta_livre", "judo"], "path": "prodigio", "age": 18, "rec": [5, 1], "job": "aula", "cash": 1200.0, "pop": 4.0,
		"fx": {"qi": 4, "finalizacao": 3, "defesa": 2, "coracao": -6, "potencia": -3}, "bond": {"pai": 12.0, "tecnico": 10.0}},
	"tarde": {"n": "Começou tarde", "t": "Largou o emprego com carteira para levar soco.",
		"q": "Corpo de atleta, cabeça de iniciante. Aprende rápido ou apanha rápido.",
		"bases": ["mma", "nogi", "kickboxing", "wrestling", "boxe"], "path": "tardio", "age": 24, "rec": [0, 0], "job": "obra", "cash": 1800.0, "pop": 1.0,
		"fx": {"forca": 5, "cardio": 3, "maos": -2, "finalizacao": -3}, "bond": {"par": 8.0, "pai": -14.0}},
	"nome": {"n": "Sobrenome conhecido", "t": "Tem um cinturão na parede de casa. Não é seu.",
		"q": "Todo mundo veio ver o sobrenome. Mostra o primeiro nome.",
		"bases": ["mma", "bjj", "boxe", "muay_thai", "wrestling"], "path": "academia", "age": 20, "rec": [3, 0], "job": "nada", "cash": 2200.0, "pop": 14.0,
		"fx": {"maos": 2, "qi": 2, "coracao": -5, "cardio": -2}, "bond": {"pai": 4.0}, "scout": 6.0},
}
## Arte que só aparece para quem nasceu onde ela manda: entra na lista da origem no lugar da última.
const LOCAL := {"RUS": "combat_sambo", "GEO": "combat_sambo", "KAZ": "kurash", "UZB": "kurash", "JPN": "kyokushin", "KOR": "taekwondo", "CHN": "sanda", "THA": "muay_thai",
	"NED": "dutch_kb", "FRA": "savate", "USA": "folkstyle", "MGL": "bokh", "SEN": "laamb", "MMR": "lethwei", "BRA": "luta_livre", "IRN": "wrestling", "TUR": "greco"}

## As duas perguntas do técnico. Cada resposta é um traço de personalidade de verdade (Persona.TRAITS).
const WHY := {
	"q": ["Por que você quer lutar?", "Muita gente começa. Por que você?"],
	"a": {
		"mercenario": "Para pagar as contas lá de casa. Todas.",
		"guerreiro": "Porque apanhar nunca me fez parar.",
		"showman": "Porque a arquibancada levanta quando eu entro.",
		"obcecado": "Porque eu não sei fazer outra coisa.",
	}}
const HOW := {
	"q": ["E quando a luta ficar ruim?", "Segundo round, sangue no olho. O que você faz?"],
	"a": {
		"frio": "Respiro e volto para o plano.",
		"matador": "Vou para cima. Alguém vai cair.",
		"cauteloso": "Fecho a guarda e espero a hora.",
		"falastrao": "Converso com ele. Cabeça também cansa.",
		"estrategista": "Já vi acontecer no vídeo. Eu sei a saída.",
	}}
const SAID := {
	"mercenario": "Conta se paga com vitória. Vamos trabalhar.",
	"guerreiro": "Não parar é bom. Não apanhar é melhor.",
	"showman": "Primeiro aprende a guarda. Depois a pose.",
	"obcecado": "Então você vai precisar de uma chave daqui.",
	"frio": "Boa resposta. Quero ver com a perna bamba.",
	"matador": "Alguém vai cair. Cuida para ser o outro.",
	"cauteloso": "Esperar também é golpe. Se souber a hora.",
	"falastrao": "Fala bonito. Vou te pôr na coletiva um dia.",
	"estrategista": "Estuda vídeo? Casou com a pessoa certa.",
}


## Uma ficha inteira sorteada: todo campo já vem com uma resposta que dá para usar.
static func roll(r: RandomNumberGenerator, nation := "", fem := -1) -> Dictionary:
	var s := {}
	s["fem"] = fem if fem >= 0 else int(r.randf() < 0.22)
	s["nation"] = nation if nation != "" else "BRA"
	var divs := divisions(int(s.fem) == 1)
	s["div"] = divs[clampi(roundi(r.randfn((divs.size() - 1) * 0.5, 1.3)), 0, divs.size() - 1)]
	s["origin"] = (ORIGINS.keys() as Array)[r.randi_range(0, ORIGINS.size() - 1)]
	s["age"] = int(ORIGINS[s.origin].age)
	s["base"] = bases(s)[0]
	var open := gifts(s.base)
	s["gift"] = open[r.randi_range(0, open.size() - 1)]
	s["southpaw"] = r.randf() < 0.2
	s["height"] = 0
	s["a1"] = ""
	s["a2"] = ""
	s["city"] = ""
	names(r, s)
	face(r, s)
	return s


static func divisions(fem: bool) -> Array:
	var out: Array = []
	for d: Dictionary in DataDB.divisions():
		if (String(d.get("sex", "m")) == "f") == fem:
			out.append(String(d.id))
	return out


## Nome da terra dele. O nome só muda quando o jogador pede ou troca de país.
static func names(r: RandomNumberGenerator, s: Dictionary) -> void:
	var fem := int(s.get("fem", 0)) == 1
	var from: Dictionary = NameGenerator.pick_origin(r, String(s.nation), fem)
	var nm := NameGenerator.generate(r, String(from["c"]), {}, fem, {}, String(s.nation), {"eth": from.eth, "city": String(s.get("city", "")), "born": 2005})
	s["first"] = String(nm["first"])
	s["last"] = String(nm["last"])
	var list: Array = DataDB.cities(String(s.nation))
	if String(s.get("city", "")) == "" or not list.any(func(c: Array) -> bool: return String(c[0]) == String(s.city)):
		s["city"] = String((list[r.randi_range(0, mini(list.size() - 1, 9))] as Array)[0]) if not list.is_empty() else ""


static func face(r: RandomNumberGenerator, s: Dictionary) -> void:
	s["face"] = r.randi()
	s["look"] = {}


## Artes que aquela origem põe na ficha, com a da terra dele.
static func bases(s: Dictionary) -> Array:
	var out: Array = (ORIGINS[String(s.origin)].bases as Array).duplicate()
	var own := String(LOCAL.get(String(s.nation), ""))
	if own != "" and not out.has(own):
		out[out.size() - 1] = own
	if int(s.get("fem", 0)) == 1:
		out = out.filter(func(k: String) -> bool: return float(Styles.base(k).get("fem", 1.0)) > 0.0)
	return out


## Dons que combinam com a arte. Prodígio fica por último: é o que menos se vê.
static func gifts(base: String) -> Array:
	var fam := Styles.family(base)
	var all: Dictionary = Bio.doc().get("gifts", {})
	var out: Array = []
	for k: String in all:
		var need := String((all[k] as Dictionary).get("fam", ""))
		if k != "prodigio" and (need == "" or need == fam or fam == "completa"):
			out.append(k)
	out.append("prodigio")
	return out


## Respostas que ainda cabem na segunda pergunta: ninguém é guerreiro e cauteloso ao mesmo tempo.
static func answers(s: Dictionary, second: bool) -> Array:
	if not second:
		return WHY.a.keys()
	return (HOW.a.keys() as Array).filter(func(k: String) -> bool: return not Persona._clashes(k, [String(s.get("a1", ""))])).slice(0, 4)


## Faixa de altura da categoria: dá para ser baixo ou alto para o peso, não fora dela.
static func heights(div: String) -> Vector2i:
	var row: Array = FighterGenerator.Profile.DIVISIONS.get(div, [176.0, 5.0])
	return Vector2i(roundi(float(row[0]) - 2.3 * float(row[1])), roundi(float(row[0]) + 2.3 * float(row[1])))


# --- O atleta -----------------------------------------------------------------------------------

## Um mundo vazio para mostrar o atleta enquanto a ficha é preenchida, antes de existir carreira.
static func sketch() -> GameWorld:
	var w := GameWorld.new()
	w.seed = 20270101
	w.week = 1
	w.next_id = 900000
	return w


static func make(w: GameWorld, s: Dictionary) -> Fighter:
	# No rascunho a reserva de rostos recomeça a cada ficha: a mesma semente dá sempre a mesma pessoa.
	if w.fighters.is_empty() and w.has_meta(CAST):
		w.remove_meta(CAST)
	var was := [w.rng.seed, w.rng.state]
	var o: Dictionary = ORIGINS[String(s.origin)]
	var age := clampi(int(s.get("age", o.age)), AGES.x, AGES.y)
	# A mesma semente para qualquer categoria: trocar de peso não troca de pessoa.
	w.rng.seed = hash([int(s.face), "criado", s.nation, s.get("fem", 0)])
	var f := FighterGenerator.make(w, String(s.div), LEVEL, age, true, String(s.nation), String(s.base))
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(s.face), "ficha", s.origin, s.base])
	w.rng.seed = was[0]
	w.rng.state = was[1]
	f.first = String(s.get("first", f.first)).strip_edges()
	f.last = String(s.get("last", f.last)).strip_edges()
	f.nickname = String(s.get("nick", ""))
	if String(s.get("city", "")) != "":
		f.city = String(s.city)
	f.southpaw = bool(s.get("southpaw", false))
	f.traits = [String(s.a1) if String(s.get("a1", "")) != "" else "disciplinado", String(s.a2) if String(s.get("a2", "")) != "" else "humilde"]
	_measure(f, int(s.get("height", 0)))
	_shape(f, r, o, age)
	_gift(f, String(s.get("gift", "")))
	f.potential = clampf(85.0 + float(absi(hash([s.face, "teto"])) % 40) * 0.1 + (float(Bio.gift(f).get("potential", 0.0)) * 0.5), 84.0, 96.0)
	f.record = {"w": 0, "l": 0, "d": 0, "nc": 0, "ko_w": 0, "sub_w": 0, "dec_w": 0, "ko_l": 0, "sub_l": 0, "dec_l": 0}
	f.amateur = {"w": int(o.rec[0]), "l": int(o.rec[1])}
	f.history = []
	f.popularity = float(o.pop)
	f.morale = 64.0
	f.condition = 94.0
	f.vida["origem"] = String(s.origin)
	f.vida["criado"] = true
	var own: Dictionary = s.get("look", {})
	if not own.is_empty():
		f.look = own.duplicate(true)
		if s.has("look0"):
			f.look0 = (s.look0 as Dictionary).duplicate(true)
		if s.has("oficina"):
			Workshop.set_card(f, s.oficina)
	if own.is_empty() or bool(s.get("refit", false)):
		# Trocou de categoria depois de editar o rosto: o corpo se ajusta ao peso e o resto fica como estava.
		var ink: Variant = f.look.get("tt", 0)
		FighterGenerator.Profile.physique(f, r, DataDB.division(f.division), age)
		FighterGenerator.Profile.training_build(f, w.week)
		# Ninguém chega tatuado dos pés à cabeça na primeira matrícula.
		f.look["tt"] = ink if not own.is_empty() else mini(1, int(f.look.get("tt", 0)))
	VisualIdentity.sync(f)
	return f


## Altura escolhida: braço e peso de rua acompanham.
static func _measure(f: Fighter, tall: int) -> void:
	var d := DataDB.division(f.division)
	var span := heights(f.division)
	var want := clampi(tall, span.x, span.y) if tall > 0 else clampi(f.height_cm, span.x, span.y)
	f.reach_cm += want - f.height_cm
	f.height_cm = want
	# Amador anda perto do limite: o corte grande é coisa de profissional.
	var limit := float(d.get("limit_kg", 70.0))
	var size := clampf(float(want - span.x) / maxf(1.0, float(span.y - span.x)), 0.0, 1.0)
	f.natural_kg = snappedf(limit * lerpf(1.035, 1.075, size), 0.1) if f.division != "M120" else snappedf(lerpf(101.0, 114.0, size), 0.1)


## Atributos de novo, com a trajetória da origem no lugar da sorteada, sem mexer no nível de partida.
static func _shape(f: Fighter, r: RandomNumberGenerator, o: Dictionary, age: int) -> void:
	FighterGenerator._make_attrs(f, r, LEVEL, maxi(age, 22), DataDB.division(f.division), true)
	f.path = String(o.path) + ":0"
	var key := String(o.path)
	if key == "selecao":
		key = "selecao_" + Trajetoria._group(f.base)
		if not Trajetoria.MODS.has(key):
			key = "selecao_agarre"
	var sum: Dictionary = (Trajetoria.MODS.get(key, {}) as Dictionary).duplicate()
	for k: String in o.fx:
		sum[k] = float(sum.get(k, 0.0)) + float(o.fx[k])
	for k: String in sum:
		f.attrs[k] = f.a(k) + float(sum[k])
	for turn in 4:
		var off := LEVEL - float(f.level())
		if absf(off) < 0.5:
			break
		for k: String in Fighter.ATTRS:
			f.attrs[k] = clampf(f.a(k) + off * float(AttrModel.LEVEL_SHARE.get(k, 1.0)), 20.0, 70.0)
	for k: String in Fighter.ATTRS:
		f.attrs[k] = roundf(clampf(f.a(k), 20.0, 70.0))


## O dom chega pela metade: o resto é ele quem tira do treino.
static func _gift(f: Fighter, key: String) -> void:
	var all: Dictionary = Bio.doc().get("gifts", {})
	f.gift = key if all.has(key) else ""
	if f.gift == "":
		return
	for k: String in (all[key] as Dictionary).get("attrs", {}):
		f.attrs[k] = clampf(f.a(k) + roundf(float(all[key].attrs[k]) * 0.6), 20.0, 74.0)


## Os dois pontos fortes e o fraco que o técnico enxerga: [[atributo, forte], ...].
static func read(f: Fighter) -> Array:
	var keys: Array = Fighter.ATTRS.duplicate()
	keys.sort_custom(func(a: String, b: String) -> bool: return f.a(a) > f.a(b))
	return [[keys[0], true], [keys[1], true], [keys.back(), false]]


# --- A carreira ---------------------------------------------------------------------------------

## Academia perto de casa. Quem começa, começa pequeno; o sobrenome abre porta maior.
static func gym_for(w: GameWorld, f: Fighter) -> Team:
	var rows := WorldGenerator.teams_of(w, f.nation)
	if rows.is_empty():
		var any := RandomNumberGenerator.new()
		any.seed = hash([w.seed, f.id, "porta"])
		return WorldGenerator.team_for(w, f, any)
	var reg := Bio.region(f)
	var aim := 58.0 if String(f.vida.get("origem", "")) == "nome" else 30.0
	var best: Team = null
	var top := -INF
	for t: Team in rows:
		if t.is_user:
			continue
		var score := 26.0 * float(t.city == f.city) + 14.0 * float(reg != "" and Bio.region_at(t.nation, t.city) == reg) - absf(t.reputation - aim) * 0.6
		if score > top:
			top = score
			best = t
	return best


## Põe o atleta da ficha no mundo recém-criado e começa a carreira. A origem chega antes da primeira semana.
static func launch(w: GameWorld, s: Dictionary) -> Fighter:
	var f := make(w, s)
	_only_face(w, f)
	w.fighters[f.id] = f
	var t := gym_for(w, f)
	if t != null:
		f.team_id = t.id
		f.team_since = w.week
	var mode: GDScript = load("res://scripts/systems/athlete_career.gd")
	if not mode.begin(w, f):
		return null
	settle(w, f, s)
	return f


## O rosto da ficha é só dele: se o mundo já tinha dado a mesma pessoa a outro atleta, é o outro que troca.
static func _only_face(w: GameWorld, f: Fighter) -> void:
	var cast: GDScript = load("res://scripts/generation/portrait_cast.gd")
	var key: String = cast.Person.FIELD
	var code := int(f.look.get(key, -1))
	if code < 0:
		return
	var face := int(cast.Person.first_of(code))
	for o: Fighter in w.fighters.values():
		if o != f and int(cast.Person.first_of(int(o.look.get(key, -1)))) == face:
			o.look.erase(key)
			cast._give(w, o, cast.index_of(w), FaceGen.features(o.face_seed, o.eth, w.age_of(o), o.look))


## Dinheiro, trabalho, bolsa e vínculos de quem veio daquela origem.
static func settle(w: GameWorld, f: Fighter, s: Dictionary) -> void:
	var o: Dictionary = ORIGINS[String(s.origin)]
	var am: GDScript = load("res://scripts/systems/amateur_circuit.gd")
	var people: GDScript = load("res://scripts/systems/athlete_people.gd")
	var t := w.user_team()
	t.add_money(w.week, "Economias", float(o.cash) - t.balance)
	var circuit: Dictionary = am.state(w)
	if not circuit.is_empty():
		circuit["job"] = String(o.job)
		circuit["scout"] = float(o.get("scout", 0.0))
		if o.has("grant"):
			circuit["grant"] = {"v": float(o.grant[0]), "until": w.week + int(o.grant[1])}
		if s.has("sign"):
			circuit["sign"] = s.sign
	if s.has("coach"):
		# O treinador da matrícula é o da casa: o nome é o que o mundo já lhe deu, o rosto é o da conversa.
		var day: GDScript = load("res://scripts/systems/gym_day.gd")
		var chief: Dictionary = day.coach(w)
		for k: String in ["face", "eth", "age"]:
			chief[k] = int(s.coach[k])
		chief["fem"] = 0
	for k: String in o.get("bond", {}):
		var p: Dictionary = people.one(w, k)
		if not p.is_empty():
			p["bond"] = clampf(float(p.bond) + float(o.bond[k]), 15.0, 95.0)
	if String(s.origin) in ["dono", "nome"]:
		# Essas duas origens pedem um pai ou uma mãe de tatame: o emprego sai da ficha, não do sorteio.
		var elder: Dictionary = people.one(w, "pai")
		if elder.is_empty():
			elder = people.one(w, "mae")
		if not elder.is_empty():
			elder["job"] = "dono de academia" if String(s.origin) == "dono" else "ex-lutador"
			elder["tatame"] = true

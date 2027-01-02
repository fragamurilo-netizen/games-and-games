class_name WorldGenerator
extends RefCounted
## Cria o mundo de uma carreira nova: as 12 categorias cheias (do campeão ao estreante), as
## equipes rivais espalhadas pelos países que formam lutadores, os prospectos sem equipe, os
## campeões e os primeiros rankings e eventos.

const DEFAULT_SEED := 2027
const TEAM_COLORS := [
	["#B3262E", "#F1F0EC"], ["#1D3557", "#F1F0EC"], ["#111111", "#D3A94A"], ["#0B6E4F", "#F1F0EC"],
	["#6A1B9A", "#F1F0EC"], ["#E07A1F", "#111111"], ["#2E5C9E", "#F2C14E"], ["#7A1C1C", "#D3A94A"],
	["#222831", "#00ADB5"], ["#F1F0EC", "#B3262E"], ["#3A5A40", "#DAD7CD"], ["#264653", "#E9C46A"],
	["#8D0801", "#111111"], ["#0F4C5C", "#E36414"], ["#1B263B", "#E0E1DD"], ["#5F0F40", "#FB8B24"],
]

## Quantas equipes rivais por país (o resto dos países treina nos centros de fora, ver `team_for`).
## Na Rússia, duas no Daguestão e uma na Chechênia; na Tailândia, os campos que recebem estrangeiros.
const TEAMS_BY_NATION := {"USA": 8, "BRA": 6, "RUS": 5, "ENG": 2, "POL": 2, "MEX": 2, "CAN": 2, "AUS": 2, "JPN": 2,
	"CHN": 2, "FRA": 2, "THA": 2, "KAZ": 1, "GEO": 1, "UKR": 1, "NED": 1, "SWE": 1, "GER": 1, "IRL": 1, "KOR": 1, "PER": 1,
	"ARG": 1, "ESP": 1, "ITA": 1, "CZE": 1, "NGA": 1, "RSA": 1, "UZB": 1, "NZL": 1}
## Cidades das equipes russas, na ordem: o Daguestão e a Chechênia formam a elite.
const RUS_TEAM_CULT := ["dag", "dag", "chech", "ru", "ru"]


## Em que parte da criação o mundo está (índice de STAGES). Só um número, escrito pela thread que
## cria o mundo e lido pela tela de nova carreira para trocar o texto do aviso.
static var stage := 0
const STAGES := ["Fundando as academias…", "Formando as categorias…", "Chamando os atletas…", "Escrevendo a história das ligas…",
	"Marcando as primeiras lutas…", "Fotografando o elenco…", "Abrindo as outras ligas…", "Guardando a carreira…"]


static func generate(seed_v: int, ufc_calendar: bool = true, editor := false) -> GameWorld:
	stage = 0
	var mirror := MirrorWorld.pending
	MirrorWorld.pending = false
	var w := GameWorld.new()
	if mirror:
		RealWorld.pending = true
		w.event_counters["_mirror"] = 1
		w.event_counters["_vanta"] = 1
	w.set_meta(&"assembling_roster",true)
	w.seed = seed_v
	w.rng.seed = seed_v
	w.event_counters["_v"] = Calendar.NUM_V
	if not NameGenerator.reference:
		w.event_counters[NameGenerator.MARK] = 1
	_make_teams(w)
	stage = 1
	for d: Dictionary in DataDB.divisions():
		_fill_division(w, d)
	# Mundo real (1.77): os dados de verdade (organizações e, desde a 1.78, a história do UFC) valem
	# desde já; os nomes feitos à mão que ainda lutam vêm do elenco real em `RealWorld.apply`.
	var real := RealWorld.pending
	RealWorld.activate(real, mirror, true)
	if not real:
		# Os nomes feitos à mão que ainda lutam (ex-campeões veteranos e prospectos). Ver History.
		History.add_active(w)
	_assign_teams(w)
	stage = 2
	# Mundo real: os lutadores, as academias e as organizações de verdade no topo.
	if real:
		RealWorld.pending = false
		if ufc_calendar and Promotions.licensed() and not RealWorld.uses_import():
			w.event_counters["_ufc_full"] = 1
		RealWorld.apply(w)
		FighterGenerator.Circuit.opening(w)
	stage = 3
	# Famílias de lutadores (irmãos na mesma equipe), antes de qualquer retrato ser desenhado.
	Vida.seed_families(w)
	Rankings.rebuild(w)
	_crown_champions(w)
	Rankings.rebuild(w)
	# As últimas lutas de cada um na liga, com adversários que existem (e a linhagem dos cinturões).
	LeaguePast.build(w)
	# A história feita à mão antes disso: lendas, linhagem desde 1993, Hall e prêmios.
	History.build(w)
	if real:
		preload("res://scripts/systems/real_gyms.gd").opening(w)
	const Editor := preload("res://scripts/systems/world_editor_index.gd")
	if real and (editor or (mirror and FileAccess.file_exists(Editor.MIRROR_FILE))):
		Editor.bind_world(w)
	if real and not mirror:
		Editor.apply_edits(w)
	preload("res://scripts/systems/real_catalog.gd").opening(w)
	# O elenco do UFC: o campeão e os primeiros de cada categoria (ver Promotions).
	Promotions.ensure(w, real and not RealWorld.uses_import())
	StaffMarket.refresh(w)
	stage = 4
	Calendar.ensure_events(w)
	for _i in 2:
		Matchmaker.book_cpu(w)
	CareerStats.ensure_all_marks(w)
	if mirror:
		MirrorWorld.finish(w)
		Editor.apply_edits(w, Editor.MIRROR_FILE)
	w.remove_meta(&"assembling_roster")
	stage = 5
	preload("res://scripts/generation/portrait_cast.gd").opening(w)
	stage = 6
	return w


static func _make_teams(w: GameWorld) -> void:
	var m: Dictionary = DataDB.mma()
	var local: Dictionary = m.get("team_local", {})
	var famous := {}
	for n in m.get("famous_teams", []):
		famous[String(n).to_lower()] = true
	var taken := {}
	var ci := 0
	for nat: String in TEAMS_BY_NATION:
		var loc: Dictionary = local.get(nat, {})
		var words: Array = (loc.get("w", []) as Array).duplicate()
		RngUtil.shuffle(w.rng, words)
		var cwords: Array = (loc.get("cauc", []) as Array).duplicate()
		RngUtil.shuffle(w.rng, cwords)
		var cities_used := {}
		for k in int(TEAMS_BY_NATION[nat]):
			var t := Team.new()
			t.id = w.new_id()
			t.nation = nat
			var cult := String(RUS_TEAM_CULT[k]) if nat == "RUS" and k < RUS_TEAM_CULT.size() else ""
			t.city = _team_city(w, nat, cult, cities_used)
			cities_used[t.city] = true
			var cauc := cult == "dag" or cult == "chech"
			var pats: Array = loc.get("cauc_p" if cauc else "p", ["{c} MMA", "{c} Fight Club", "{c} Combat Club", "Team {c}"])
			var pool: Array = cwords if cauc else words
			t.name = ""
			for _try in 12:
				var pat := String(pats[w.rng.randi_range(0, pats.size() - 1)])
				var word := ""
				if pat.contains("{w}"):
					if pool.is_empty():
						continue
					word = String(pool.pop_back())
					# Palavra solta começa em maiúscula; colada no prefixo ("Sit{w}") fica como está.
					if pat.begins_with("{w}") or pat.contains(" {w}"):
						word = word.substr(0, 1).to_upper() + word.substr(1)
				var city := t.city if t.city != "" else DataDB.nation_name(nat)
				var nm := pat.format({"w": word, "c": city})
				if taken.has(nm.to_lower()) or famous.has(nm.to_lower()) or IdentityGen.looks_real(nm):
					continue
				t.name = nm
				break
			if t.name == "":
				t.name = "%s Fight Club %d" % [t.city if t.city != "" else nat, k + 1]
			taken[t.name.to_lower()] = true
			t.short = short_of(t.name)
			var cc: Array = TEAM_COLORS[ci % TEAM_COLORS.size()]
			ci += 1
			t.color1 = Color(String(cc[0]))
			t.color2 = Color(String(cc[1]))
			var cr := IdentityGen.crest_of(t)
			t.crest_shape = int(cr[0])
			t.crest_pattern = int(cr[1])
			# Logo (1.50): o símbolo sai do nome (GymLogo.icon_for_name); a moldura, do hash do nome.
			t.logo_style = absi(hash(t.name + "logo")) % GymLogo.STYLES.size()
			t.reputation = clampf(w.rng.randfn(48.0, 14.0), 20.0, 88.0)
			# Os centros que recebem o mundo (EUA, Tailândia) e a elite do Daguestão têm nome.
			if k == 0 and nat in ["USA", "THA", "RUS", "BRA"]:
				t.reputation = clampf(t.reputation + 18.0, 55.0, 92.0)
			t.balance = t.reputation * 20000.0
			w.teams[t.id] = t


## Cidade da equipe: na Rússia pela cultura (Makhachkala, Grozny, Moscou); no resto, uma das
## maiores do país, sem repetir enquanto der.
static func _team_city(w: GameWorld, nat: String, cult: String, used: Dictionary) -> String:
	var opts: Array = []
	if cult != "":
		var homes: Dictionary = ((Bio.doc().get("homes", {}) as Dictionary).get(nat, {}) as Dictionary).get(cult, {})
		opts = (homes.get("cities", []) as Array).slice(0, 3)
	if opts.is_empty():
		for c: Array in DataDB.cities(nat).slice(0, 7):
			opts.append(String(c[0]))
	if opts.is_empty():
		return ""
	var free := opts.filter(func(c) -> bool: return not used.has(String(c)))
	var src: Array = free if not free.is_empty() else opts
	return String(src[w.rng.randi_range(0, src.size() - 1)])


## Sigla de até 3 letras a partir das palavras que importam do nome.
static func short_of(name: String) -> String:
	var skip := ["equipe", "clube", "mma", "fight", "club", "academy", "combat", "team", "lutas", "de", "da", "do", "series"]
	var words: Array = []
	var all: Array = []
	for p0 in name.split(" ", false):
		# Aspas e hifens de nomes em outros idiomas ("Лига боёв «Гром»") não entram na sigla.
		var p := p0.lstrip("«»\"'“”„-–(").rstrip("«»\"'“”„-–)")
		if p == "":
			continue
		all.append(p)
		if not skip.has(p.to_lower()):
			words.append(p)
	if words.is_empty():
		words = all
	if words.is_empty():
		return ""
	var out := ""
	if words.size() == 1:
		# Nome em ideogramas ("雷霆格斗联赛"): dois já enchem o escudo.
		var first := String(words[0])
		out = first.substr(0, 2 if first.unicode_at(0) >= 0x2E80 else 3)
	else:
		for p: String in words:
			out += p.substr(0, 1)
	out = out.to_upper().substr(0, 3)
	# Sigla com dois alfabetos ("ГF" de "Горизонт FC"): fica o começo da primeira palavra.
	var latin := 0
	for i in out.length():
		if out.unicode_at(i) < 0x250:
			latin += 1
	if latin > 0 and latin < out.length():
		var w0 := String(words[0])
		out = w0.substr(0, 2 if w0.unicode_at(0) >= 0x2E80 else 3).to_upper()
	# Siglas que ninguém quer no peito.
	if out in ["SS", "SA", "KKK", "SSS"]:
		out = String(words[0]).substr(0, 3).to_upper()
	return out


## Do campeão ao estreante: o nível cai com a posição (poucos de elite, muitos medianos).
static func _fill_division(w: GameWorld, d: Dictionary) -> void:
	var div := String(d["id"])
	var n := int(d["count"])
	for r in n:
		var q := (r + 0.5) / float(n)
		var lvl := 45.0 + 43.0 * pow(1.0 - q, 1.55) + w.rng.randfn(0.0, 2.2)
		var f := FighterGenerator.make(w, div, lvl)
		w.fighters[f.id] = f
	# Prospectos amadores (sem equipe): o primeiro mercado do jogador.
	var am := maxi(4, int(n * 0.14))
	for _i in am:
		var f := FighterGenerator.make(w, div, w.rng.randf_range(36.0, 54.0), 0, true)
		w.fighters[f.id] = f


## Cada lutador fica numa equipe do país dele quando há (a da cidade ou da região antes); quem não
## tem academia em casa treina nos centros de fora (ver `team_for`). Um em doze fica sem equipe.
static func _assign_teams(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		if not f.is_pro():
			continue # amadores começam sem equipe
		if w.rng.randf() < 0.08:
			continue # sem equipe: está no mercado
		var t := team_for(w, f, w.rng)
		if t == null:
			continue
		f.team_id = t.id
		f.contract = {"cut": 0.2, "fights": w.rng.randi_range(2, 6)}


## Equipes rivais do país (as de mais reputação primeiro).
static func teams_of(w: GameWorld, nat: String) -> Array:
	var out: Array = w.teams.values().filter(func(t: Team) -> bool: return t.nation == nat and not t.is_user)
	out.sort_custom(func(a: Team, b: Team) -> bool: return a.reputation > b.reputation)
	return out


## A academia rival que um lutador procura, como na vida real: quase sempre uma do país dele, a da
## cidade ou da região antes (o daguestanês treina em Makhachkala, o nordestino no Nordeste), os
## melhores nas de mais nome. Quem não tem academia em casa vai para onde o país dele costuma ir
## (o cubano para Miami, o camaronês para a França, o tadjique para a Rússia); um ou outro da
## elite vai para um grande centro de fora.
static func team_for(w: GameWorld, f: Fighter, rng: RandomNumberGenerator) -> Team:
	var home := teams_of(w, f.nation)
	var abroad := 0.05 + (0.07 if f.level() >= 74 else 0.0)
	if not home.is_empty() and rng.randf() >= abroad:
		return _pick_team(home, f, rng)
	var nd: Dictionary = DataDB.fight_nations().get(f.nation, {})
	var hub: Dictionary = nd.get("hub", DataDB.mma().get("default_hub", {"USA": 1}))
	if not home.is_empty():
		hub = DataDB.mma().get("default_hub", {"USA": 1})
	for _i in 3:
		var dest := String(RngUtil.weighted_key(rng, hub))
		var pool := teams_of(w, dest)
		if not pool.is_empty():
			# Fora de casa, o lutador procura os grandes centros.
			return _pick_team(pool.slice(0, 2), f, rng)
	return null


static func _pick_team(pool: Array, f: Fighter, rng: RandomNumberGenerator) -> Team:
	if pool.size() == 1:
		return pool[0]
	var reg := Bio.region(f)
	var ws: Array = []
	for t: Team in pool:
		var k := 1.0
		if t.city != "" and t.city == f.city:
			k *= 4.0
		elif reg != "" and Bio.region_at(t.nation, t.city) == reg:
			k *= 3.0
		# Os melhores do país nas academias de mais nome.
		if f.level() >= 70:
			k *= pow(t.reputation / 50.0, 2.0)
		ws.append(k)
	return pool[maxi(0, RngUtil.weighted_index(rng, ws))]


static func _crown_champions(w: GameWorld) -> void:
	for d: Dictionary in Promotions.divisions(w):
		var div := String(d["id"])
		var lst: Array = w.rankings.get(div, [])
		if lst.is_empty():
			w.champions[div] = -1
			continue
		var champ: Fighter = w.fighter(int(lst[0]))
		w.champions[div] = champ.id
		champ.titles_won = maxi(1, champ.titles_won)
		champ.title_defenses = w.rng.randi_range(0, 3)
		champ.popularity = clampf(champ.popularity + 20.0, 0.0, 100.0)
		Org.record_title(w, div, champ, "campeão no começo da carreira", "")
		if champ.team_id < 0:
			var teams: Array = w.teams.values()
			champ.team_id = (teams[w.rng.randi_range(0, teams.size() - 1)] as Team).id
			champ.contract = {"cut": 0.2, "fights": 4}

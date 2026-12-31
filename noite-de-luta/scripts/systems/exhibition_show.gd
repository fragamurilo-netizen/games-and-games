extends RefCounted
## A noite fora da carreira: competição (nome, regras, marca e transmissão), arena e rounds.
## Uma escolha é um dicionário curto, {"comp", "arena", "rounds", "belt"}, que vai para os arquivos
## dos modos e volta a virar a mesma noite.

const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Night := preload("res://scripts/systems/fight_night.gd")

## Arena: nome, cidade, país e porte. A planta e as luzes de cada uma saem de VenueDesign.
const ARENAS := [
	["T-Mobile Arena", "Las Vegas", "USA", "arena"], ["Meta APEX", "Las Vegas", "USA", "ginasio"],
	["Madison Square Garden", "Nova York", "USA", "arena"], ["Kaseya Center", "Miami", "USA", "arena"],
	["United Center", "Chicago", "USA", "arena"], ["Toyota Center", "Houston", "USA", "arena"],
	["Honda Center", "Anaheim", "USA", "arena"], ["American Airlines Center", "Dallas", "USA", "arena"],
	["Prudential Center", "Newark", "USA", "arena"], ["TD Garden", "Boston", "USA", "arena"],
	["Ball Arena", "Denver", "USA", "arena"], ["Kia Center", "Orlando", "USA", "arena"],
	["Rocket Arena", "Cleveland", "USA", "arena"], ["Scotiabank Arena", "Toronto", "CAN", "arena"],
	["Centre Bell", "Montreal", "CAN", "arena"], ["Arena CDMX", "Cidade do México", "MEX", "arena"],
	["Farmasi Arena", "Rio de Janeiro", "BRA", "arena"], ["Ginásio do Ibirapuera", "São Paulo", "BRA", "ginasio"],
	["The O2", "Londres", "ENG", "arena"], ["Co-op Live", "Manchester", "ENG", "arena"],
	["Accor Arena", "Paris", "FRA", "arena"], ["Etihad Arena", "Abu Dhabi", "UAE", "arena"],
	["Singapore Indoor Stadium", "Singapura", "SGP", "arena"], ["Lumpinee", "Bangcoc", "THA", "ginasio"],
	["Saitama Super Arena", "Saitama", "JPN", "arena"], ["Tokyo Dome", "Tóquio", "JPN", "estadio"],
	["IG Arena", "Nagoya", "JPN", "arena"], ["Afterpay Arena", "Sydney", "AUS", "arena"],
	["Ginásio", "Belo Horizonte", "BRA", "ginasio"], ["Arena", "Varsóvia", "POL", "arena"],
	["Estádio", "Riad", "KSA", "estadio"],
]
## Casa de cada competição quando o jogador não escolhe a arena.
const HOME := {"ufc": 0, "ufc:fn": 1, "ufc:dwcs": 1, "pfl": 2, "one": 22, "one:fn": 23, "rizin": 24, "deep": 26,
	"ksw": 29, "fen": 29, "oktagon": 29, "aca": 28, "cw": 19, "jungle": 17, "lfa": 11, "eternal": 27, "hex": 27}


## Competições em que dá para lutar, com o nome que aparece na escolha.
static func competitions() -> Array:
	var out := []
	for code: String in Roster.orgs():
		match code:
			"ufc":
				out.append(["ufc", _masked(I18n.t("UFC numerado"))])
				out.append(["ufc:fn", _masked("UFC Fight Night")])
				out.append(["ufc:dwcs", _masked("Contender Series")])
			"pfl":
				out.append(["pfl", Roster.org_name(code)])
			"one":
				out.append(["one", Roster.org_name(code)])
				out.append(["one:fn", _masked("ONE Fight Night")])
			Roster.FREE:
				pass
			_:
				out.append([code, Roster.org_name(code)])
	return out


static func _masked(text: String) -> String:
	return MirrorBrands.mask(text) if MirrorWorld.active() else text


static func comp_name(key: String) -> String:
	for row: Array in competitions():
		if row[0] == key:
			return row[1]
	return Roster.org_name(org_of(key))


static func org_of(key: String) -> String:
	return key.get_slice(":", 0)


## A noite padrão de uma organização. Sem organização, a maior competição do jogo.
static func plan(code := "ufc") -> Dictionary:
	var comp := "ufc" if code in [Roster.FREE, ""] else code
	return {"comp": comp, "arena": int(HOME.get(comp, 28)), "rounds": 3, "belt": false}


static func valid(show: Variant) -> bool:
	return show is Dictionary and show.get("comp") is String and int(show.get("arena", -1)) in range(ARENAS.size()) and int(show.get("rounds", 0)) in [1, 3, 5]


static func arena_name(i: int) -> String:
	var site := String(ARENAS[i][0])
	if site == "Meta APEX" and MirrorWorld.active():
		site = "AFC Forum"
	return I18n.t(site)


static func arena_line(i: int) -> String:
	return "%s  ·  %s" % [arena_name(i), I18n.t(ARENAS[i][1])]


## A noite montada, com `count` lutas ainda sem atletas.
static func create(show: Dictionary, count: int, world_seed: int) -> GameWorld:
	var w := Night.create(0, count, world_seed, false)
	apply(w, show)
	return w


## Troca competição e arena de uma noite que já tem atletas.
static func apply(w: GameWorld, show: Dictionary) -> void:
	var roster := Roster.world()
	if roster != null:
		w.event_counters.merge(roster.event_counters, true)
	var ev: FightEvent = w.events.values()[0]
	var comp := String(show.comp)
	var site: Array = ARENAS[int(show.arena)]
	ev.city = site[1]
	ev.nation = site[2]
	ev.venue = site[3]
	ev.tier = 0
	ev.kind = ""
	ev.ppv = false
	# Palco completo nas grandes casas, médio nas regionais. Ginásio nunca vira estádio.
	var level := 1
	match comp:
		"ufc":
			ev.tier = 2
			ev.ppv = true
			ev.name = "UFC %d" % Calendar.num_at(w, "ufc_ppv", "", 0)
			level = 2
		"ufc:fn":
			ev.tier = 2
			ev.name = "UFC Fight Night %d" % Calendar.num_at(w, "ufc_fn", "", 0)
			level = 2
		"ufc:dwcs":
			ev.tier = 1
			ev.kind = "dwcs"
			ev.name = "Contender Series 1"
		"pfl":
			ev.tier = 1
			ev.kind = "vfl"
			ev.name = "%s 41" % Leagues.short_of("vfl")
			level = 2
		"one":
			ev.tier = 1
			ev.kind = "zen"
			ev.name = "%s 175" % Leagues.short_of("zen")
			level = 2
		"one:fn":
			ev.tier = 1
			ev.kind = "zen"
			ev.name = "ONE Fight Night 51"
			level = 2
		_:
			var title := Roster.org_name(comp)
			ev.name = "%s %d" % [title, maxi(1, RealOrgs.number_of(title))]
			if Roster.size(comp) >= 100:
				level = 2
	if MirrorWorld.active():
		ev.name = MirrorBrands.mask(ev.name)
	w.event_counters["_arena"] = arena_name(int(show.arena))
	w.event_counters["_palco"] = level


## Coloca a dupla numa luta da noite. O cinturão só vale se a competição o tiver.
static func book(w: GameWorld, b: Bout, pair: Array[Fighter], show: Dictionary) -> bool:
	if not Night.replace_pair(w, b, pair, int(show.rounds)):
		return false
	belt(w, b, pair, show)
	return true


static func belt(w: GameWorld, b: Bout, pair: Array[Fighter], show: Dictionary) -> void:
	b.title = false
	b.belt = ""
	b.lg = ""
	if not bool(show.get("belt", false)):
		return
	var code := org_of(String(show.comp))
	var champ: Fighter = Roster.champion(code, b.division) if Roster.ready() else null
	var holder := -1
	for i in 2:
		if champ != null and pair[i].id == champ.id:
			holder = b.a if i == 0 else b.b
	match code:
		"ufc":
			b.title = true
			w.champions[b.division] = holder
		"one":
			b.lg = "zen:t"
			w.leagues["zen"] = {"champ": {b.division: holder}}
		"pfl":
			b.lg = "vfl:f"
			w.leagues["vfl"] = {"champ": {b.division: holder}}
		_:
			b.belt = String(RealOrgs.CONFED_BELT.get(code, RealOrgs.BELT_PREFIX + code))
			w.cont_belts[Promotions.cont_key(b.belt, b.division)] = holder


## Depois do gongo, o cinturão muda de mão na noite, para o anúncio e a festa.
static func crown(w: GameWorld, b: Bout) -> void:
	var winner := int(b.result.get("winner_id", -1))
	if winner < 0:
		return
	if b.title:
		w.champions[b.division] = winner
	elif b.lg in ["zen:t", "vfl:f"]:
		w.leagues[b.lg.left(3)] = {"champ": {b.division: winner}}
	elif b.belt != "":
		w.cont_belts[Promotions.cont_key(b.belt, b.division)] = winner


## Nota geral, a mesma do perfil.
static func rating(f: Fighter) -> int:
	return f.level()

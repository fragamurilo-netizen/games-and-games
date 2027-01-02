class_name Promotions
extends RefCounted
## As organizações: nome, regras e identidade visual de cada uma, e o caminho até o UFC como na
## vida real.
##
## - **UFC** (licenciado; nas Configurações dá para voltar ao nome inventado, Liga Global de
##   Combate). Quem luta lá tem contrato (`Fighter.promo`): um número de lutas, a bolsa e o jeito
##   como chegou. O ranking põe o elenco do UFC na frente; o resto luta no continental e no
##   regional (ver Rankings). No elenco completo, o fim do contrato e as sequências de derrotas
##   abrem uma análise do desempenho e da qualidade da oposição.
## - **Entrada**: campeão de circuito continental, vitória que impressiona no Contender Series
##   (agosto e setembro), substituto de última hora que vence e a vaga que abre no elenco para
##   quem está em alta no ranking. Na equipe do jogador, a proposta vem como decisão com prazo.
## - **Circuitos continentais** têm cinturão próprio (`w.cont_belts`), defendido na luta
##   principal de uma noite do circuito.
## - **Regras** de cada organização (gaiola ou ringue, cotoveladas, joelhada na cabeça no
##   chão, julgamento por round ou pela luta inteira, pesagem na véspera, no mesmo dia ou com
##   teste de hidratação) entram no motor da luta e na pesagem.
##
## Nada aqui gasta `w.rng`: os sorteios saem de hash da semana e dos ids.

const ScaleDesk = preload("res://scripts/systems/scale_desk.gd")

const ROSTER_V := 1
const CONTRACT := 4
## A partir daqui há revisão mesmo com lutas restantes.
const CUT_STREAK := 3
## Lugares além da lotação que a chamada da elite pode ocupar por um tempo.
const ELITE_ROOM := 3

## Recortes das regras em data/world/competicoes_reais.json, campos
## regras.extra e fontes de pfl e roadfc. A proibição antiga da PFL
## refere-se à temporada regular, não a todos os eventos de 2024.
## Cada opção altera só as cotoveladas, sem atribuir uma data de adoção
## universal às mudanças da ABC nem inferir um perfil pelo ano do save.
const ELBOW_PROFILES := {
	"pfl_regular_2024": {"name": "PFL 2024 · Regular", "elbows": false},
	"pfl_2025": {"name": "PFL 2025", "elbows": true},
	"roadfc_071": {"name": "ROAD FC 071", "elbows": false},
	"roadfc_072": {"name": "ROAD FC 072", "elbows": true},
}

const RULES := {
	"unificadas": {"name": "Regras unificadas", "cage": true, "elbows": true, "ground_knees": false, "judging": "round", "weigh": "vespera"},
	"asiaticas": {"name": "Regras asiáticas", "cage": false, "elbows": true, "ground_knees": true, "judging": "luta", "weigh": "hidratacao"},
	"ringue": {"name": "Regras de ringue", "cage": false, "elbows": true, "ground_knees": true, "judging": "round", "weigh": "mesmo_dia"},
	"sem_cotovelo": {"name": "Sem cotoveladas", "cage": true, "elbows": false, "ground_knees": false, "judging": "round", "weigh": "vespera"},
}
## Identidade de cada organização: cores, forma do emblema, o que vai escrito e as regras.
const ORGS := {
	"ufc": {"c1": "#D20A0A", "c2": "#0B0B0D", "shape": "octogono", "rules": "unificadas"},
	"lgc": {"c1": "#C8102E", "c2": "#101216", "shape": "octogono", "rules": "unificadas"},
	"dwcs": {"name": "Contender Series", "logo": "CONTENDER", "c1": "#C9A227", "c2": "#111214", "shape": "estrela", "rules": "unificadas"},
	"UEFA": {"logo": "IMPERIUM", "c1": "#1F3A8A", "c2": "#D4AF37", "shape": "escudo", "rules": "unificadas"},
	"CONMEBOL": {"logo": "CONDOR", "c1": "#0E7A40", "c2": "#FFD100", "shape": "losango", "rules": "unificadas"},
	"CONCACAF": {"logo": "FRONTIER", "c1": "#1D2A5C", "c2": "#E63946", "shape": "estrela", "rules": "unificadas"},
	"AFC": {"logo": "LOTUS", "c1": "#9E1030", "c2": "#F2C14E", "shape": "circulo", "rules": "asiaticas"},
	"CAF": {"logo": "SAVANNA", "c1": "#C8661A", "c2": "#14281D", "shape": "hexagono", "rules": "unificadas"},
	"OFC": {"logo": "SXFC", "c1": "#0F6F8D", "c2": "#F4F1DE", "shape": "circulo", "rules": "ringue"},
}
## Ficha do UFC e do Contender Series (a dos circuitos continentais está em mma.json › circuits).
const PROFILE := {
	"ufc": {"desde": 1993, "sede": "Las Vegas", "lema": "A maior organização de MMA do mundo"},
	"lgc": {"desde": 1993, "sede": "Las Vegas", "lema": "A maior organização de MMA do mundo"},
	"dwcs": {"desde": 2017, "sede": "Las Vegas", "lema": "Uma vitória que impressiona vale um contrato"},
}
## Séries regionais: o pedaço fixo do nome decide as regras (ver mma.json › regional_patterns).
const REGIONAL := [["Tenka Fighting", "ringue"], ["Shinsei Ring", "ringue"], ["Fight Night", "unificadas"], ["Arena ", "unificadas"], ["Desafio ", "ringue"], [" Combat", "sem_cotovelo"],
	["Cage Series", "unificadas"], ["Noite de Gala", "ringue"], ["RIZIN", "ringue"], ["DEEP", "ringue"]]
const PALETTE := ["#2D6CDF", "#D94F30", "#1E9E6A", "#8E44AD", "#E0A100", "#16A3B8", "#C2185B", "#5D6D7E", "#7CB342", "#F4511E"]
const SHAPES := ["escudo", "losango", "estrela", "circulo", "hexagono"]
## A forma da marca (PromoMarks) para quem só desenha o contorno simples.
const MARK_SHAPE := {"placa": "losango", "escudo": "escudo", "circulo": "circulo", "octogono": "octogono", "hexagono": "hexagono", "losango": "losango", "palavra": "circulo"}
## As séries de nome genérico: o pedaço fixo do nome decide a forma e o símbolo da marca.
const SERIES_LOOK := [[" Fight Night", "octogono", "lua"], ["Arena ", "circulo", "arena"], ["Desafio ", "escudo", "cinturao"], [" Combat", "placa", "raio"],
	["Cage Series ", "hexagono", "grade"], ["Noite de Gala ", "losango", "louros"]]
const WEIGH_TEXT := {"vespera": "Pesagem na véspera", "mesmo_dia": "Pesagem no dia da luta", "hidratacao": "Teste de hidratação na pesagem"}


# --- Nome ------------------------------------------------------------------------------------

static func licensed() -> bool:
	return MirrorWorld.active() or AppSettings.real_ufc


static func top_short() -> String:
	if MirrorWorld.active():
		return MirrorBrands.short("ufc")
	return "UFC" if licensed() else String(((DataDB.mma()["promotions"] as Dictionary)["2"] as Dictionary)["short"])


static func top_name() -> String:
	if MirrorWorld.active():
		return MirrorBrands.name_of("UFC")
	return "UFC" if licensed() else fictional_name()


## O nome inventado da organização de topo (de antes da licença), para a opção desligada.
static func fictional_name() -> String:
	return String(((DataDB.mma()["promotions"] as Dictionary)["2"] as Dictionary)["name"])


## Troca o nome da organização de topo nas noites e no histórico (o jogador mudou a opção, ou o
## save é de antes da licença). Só mexe no que começa com o nome antigo.
static func apply_name(w: GameWorld) -> void:
	if w.is_president():
		return
	var now := top_short()
	var was := String(w.event_counters.get("_top", "LGC"))
	if was == now:
		return
	w.event_counters["_top"] = now
	for ev: FightEvent in w.events.values():
		if ev.tier == 2 and ev.name.begins_with(was + " "):
			ev.name = now + ev.name.substr(was.length())
	for f: Fighter in w.fighters.values():
		for h: Dictionary in f.history:
			var e := String(h.get("event", ""))
			if e.begins_with(was + " "):
				h["event"] = now + e.substr(was.length())


## "UFC 341" nas numeradas (a cada quatro semanas) e "UFC Fight Night 263" nas outras.
static func event_name(w: GameWorld, wk: int, ppv: bool = false) -> String:
	var short := top_short()
	if ppv or (not Calendar.ufc_calendar(w) and wk % 4 == 0):
		var n := int(w.event_counters.get("UFC_PPV", Calendar.num_at(w, "ufc_ppv", "", wk) - 1)) + 1
		w.event_counters["UFC_PPV"] = n
		return "%s %d" % [short, n]
	var m := int(w.event_counters.get("UFC_FN", Calendar.num_at(w, "ufc_fn", "", wk) - 1)) + 1
	w.event_counters["UFC_FN"] = m
	var label := "%s Fight Night %d" % [short, m]
	return MirrorBrands.mask(label) if MirrorWorld.is_mirror(w) else label


# --- Identidade e regras ---------------------------------------------------------------------

static func circuit_of_nation(nat: String) -> String:
	return String(DataDB.nation(nat).get("confed", "CONCACAF"))


static func circuit_of(f: Fighter) -> String:
	return circuit_of_nation(f.nation)


## O circuito de uma noite continental pelo nome dela ("Southern Cross FC 114" é da Oceania
## mesmo em Sydney, que no mapa do jogo é da Ásia); sem nome conhecido, pelo país da noite.
static func circuit_of_event(ev: FightEvent) -> String:
	var named := _circuit_named(ev)
	return named if named != "" else circuit_of_nation(ev.nation)


static func _circuit_named(ev: FightEvent) -> String:
	var cont: Dictionary = DataDB.mma().get("continental", {})
	for confed: String in cont:
		var circuit := String(cont[confed])
		if ev.name.begins_with(circuit + " ") or (MirrorWorld.active() and ev.name.begins_with(MirrorBrands.real_name(circuit) + " ")):
			return confed
	return ""


static func circuit_name(confed: String) -> String:
	if confed.begins_with(RealOrgs.BELT_PREFIX):
		return RealOrgs.name_of_roster(confed.trim_prefix(RealOrgs.BELT_PREFIX))
	var title := String((DataDB.mma()["continental"] as Dictionary).get(confed, "Circuito Continental"))
	return MirrorBrands.name_of(title) if MirrorWorld.active() else title


static func org_key(w: GameWorld, ev: FightEvent) -> String:
	if ev == null:
		return "lgc"
	if ev.tier == 2:
		if w.is_president():
			return "ufc" if w.plays_ufc() else "org"
		return "ufc" if licensed() else "lgc"
	if ev.kind == "dwcs":
		return "dwcs"
	if Leagues.is_league_event(ev):
		return ev.kind
	if ev.kind == "rival":
		return "rival"
	if ev.kind == "reality":
		return "reality"
	if ev.tier == 1:
		# KSW, Oktagon, ACA e RIZIN também fazem noites deste tamanho, com a marca e o regulamento deles.
		if _circuit_named(ev) == "" and not RealOrgs.of_name(_series(ev)).is_empty():
			return "reg"
		return circuit_of_event(ev)
	return "reg"


## Identidade de um circuito continental (para o emblema fora da noite: cinturões, rankings).
static func circuit_ident(confed: String) -> Dictionary:
	var o: Dictionary = ORGS.get(confed, ORGS["lgc"])
	return RealOrgs.dress({"key": confed, "name": circuit_name(confed), "logo": RealWorld.circuit_logo(confed, String(o.get("logo", confed))), "c1": Color(String(o["c1"])),
		"c2": Color(String(o["c2"])), "shape": String(o["shape"])})


## Mesmo emblema nos cards, no histórico e na página da liga. Os
## símbolos são os desenhos originais do jogo, com a sigla configurada.
static func _league_ident(o: String) -> Dictionary:
	var label := Leagues.short_of(o).to_upper()
	var season := o == "vfl"
	var mark := {"s": label, "sub": "", "m": "louros" if season else "cinturao",
		"f": "escudo" if season else "hexagono", "c1": "#B01C36" if season else "#15171A",
		"c2": "#101B35" if season else "#D0AA57", "c3": "#FFFFFF"}
	return RealOrgs.dress({"key": "reg", "league": o, "name": Leagues.name_of(o), "logo": label,
		"shape": mark.f, "c1": Color(mark.c1), "c2": Color(mark.c2), "mark": mark})


static func _series(ev: FightEvent) -> String:
	return ev.name.rstrip("0123456789 ").strip_edges()


## Rota estável entre edições para agenda, radar, card e transmissão.
static func series_route(ident: Dictionary) -> String:
	var league := String(ident.get("league",""))
	if league in Leagues.KINDS:
		return Leagues.short_of(league)
	match String(ident.get("key","")):
		"ufc","lgc": return top_short()
		"dwcs": return I18n.in_world("Contender Series")
	return String(ident.get("name",""))


static func identity(w: GameWorld, ev: FightEvent) -> Dictionary:
	return RealOrgs.dress(_identity(w, ev))


static func _identity(w: GameWorld, ev: FightEvent) -> Dictionary:
	var k := org_key(w, ev)
	var out := {"key": k}
	if k == "org":
		var t := w.user_team()
		out["name"] = t.name
		out["logo"] = t.short.to_upper()
		out["c1"] = t.color1
		out["c2"] = t.color2
		out["shape"] = "octogono"
		return out
	if k in Leagues.KINDS:
		return _league_ident(k)
	if k == "rival":
		# A liga rival do presidente (Rival): preto e dourado, escudo.
		out["name"] = Rival.name(w)
		out["logo"] = Rival.short(w).to_upper()
		out["c1"] = Color("#C9A227")
		out["c2"] = Color("#101216")
		out["shape"] = "escudo"
		return out
	if k == "reality":
		# O reality do presidente (Reality): as cores da organização, ao contrário.
		var t := w.user_team()
		out["name"] = Reality.SHOW
		out["logo"] = "CASA"
		out["c1"] = t.color2 if t != null else Color.WHITE
		out["c2"] = t.color1 if t != null else Color.BLACK
		out["shape"] = "octogono"
		return out
	if k == "reg":
		var series := _series(ev)
		var mk := series_mark(series)
		out["name"] = series
		out["logo"] = _initials(series)
		out["c1"] = Color(String(mk["c1"]))
		out["c2"] = Color(String(mk["c2"]))
		out["shape"] = String(MARK_SHAPE.get(String(mk["f"]), "octogono"))
		out["mark"] = mk
		return out
	var o: Dictionary = ORGS.get(k, ORGS["lgc"])
	out["c1"] = Color(String(o["c1"]))
	out["c2"] = Color(String(o["c2"]))
	out["shape"] = String(o["shape"])
	if k == "ufc" or k == "lgc":
		out["name"] = top_name()
		out["logo"] = top_short()
	elif k == "dwcs":
		out["name"] = "VANTA Prospect Series" if MirrorWorld.active() else String(o["name"])
		out["logo"] = "PROSPECT" if MirrorWorld.active() else String(o["logo"])
	else:
		out["name"] = circuit_name(k)
		out["logo"] = String(o.get("logo", k))
	return out


## Sedes do calendário simulado. Cidades sem arena definida ficam só com o nome da cidade.
const UFC_VENUES := {
	"Nova York": "Madison Square Garden", "Miami": "Kaseya Center", "Chicago": "United Center",
	"Anaheim": "Honda Center", "Houston": "Toyota Center", "Newark": "Prudential Center",
	"Boston": "TD Garden", "Dallas": "American Airlines Center", "Denver": "Ball Arena",
	"Londres": "The O2", "Manchester": "Co-op Live", "Paris": "Accor Arena",
	"Abu Dhabi": "Etihad Arena", "Sydney": "Qudos Bank Arena", "Toronto": "Scotiabank Arena",
	"São Paulo": "Ginásio do Ibirapuera", "Rio de Janeiro": "Farmasi Arena",
	"Cidade do México": "Arena CDMX", "Montreal": "Centre Bell", "Singapura": "Singapore Indoor Stadium",
	"Salt Lake City": "Delta Center", "Filadélfia": "Xfinity Mobile Arena", "Seattle": "Climate Pledge Arena", "Nashville": "Bridgestone Arena",
	"Kansas City": "T-Mobile Center", "San Antonio": "Frost Bank Center", "Atlanta": "State Farm Arena", "Austin": "Moody Center",
	"Sacramento": "Golden 1 Center", "Oklahoma City": "Paycom Center", "Louisville": "KFC Yum! Center", "Charlotte": "Spectrum Center",
	"Jacksonville": "VyStar Veterans Memorial Arena", "Los Angeles": "Crypto.com Arena", "Vancouver": "Rogers Arena", "Winnipeg": "Canada Life Centre",
	"Perth": "RAC Arena", "Macau": "Galaxy Arena", "Baku": "Crystal Hall", "Doha": "ABHA Arena", "Belgrado": "Belgrade Arena",
	"Xangai": "Shanghai Indoor Stadium", "Riad": "anb Arena",
}


static func venue(w: GameWorld, ev: FightEvent) -> String:
	# Fora da carreira, a arena é a que o jogador escolheu (ExhibitionShow).
	if w != null and w.event_counters.has("_arena"):
		return String(w.event_counters["_arena"])
	if ev == null or ev.tier != 2 or not licensed() or org_key(w, ev) != "ufc":
		return ""
	if Calendar.ufc_calendar(w):
		if ev.city == "Las Vegas" and not ev.ppv:
			return "VANTA Forum" if MirrorWorld.is_mirror(w) else "Meta APEX"
		if ev.city == "Sydney":
			return "Afterpay Arena"
		if ev.city == "Nagoya":
			return "IG Arena"
		if ev.city == "Orlando":
			return "Kia Center"
		if ev.city == "Cleveland":
			return "Rocket Arena"
	if ev.city == "Las Vegas":
		return "T-Mobile Arena" if ev.ppv else ("VANTA Forum" if MirrorWorld.is_mirror(w) else "UFC APEX")
	return String(UFC_VENUES.get(ev.city, ""))


## Identidade pelo nome da noite (o histórico do lutador só guarda o nome): o topo (UFC ou LGC),
## a liga do presidente, o Contender, um circuito continental ou a série regional.
static func ident_of_name(w: GameWorld, ev_name: String) -> Dictionary:
	return RealOrgs.dress(_ident_of_name(w, ev_name))


static func _ident_of_name(w: GameWorld, ev_name: String) -> Dictionary:
	var series := ev_name.rstrip("0123456789 ").strip_edges()
	if series == "":
		return {}
	var first := series.get_slice(" ", 0)
	if w != null and w.is_president() and not w.plays_ufc() and first == w.league_short():
		var t := w.user_team()
		if t != null:
			return {"key": "org", "name": t.name, "logo": t.short.to_upper(), "c1": t.color1, "c2": t.color2, "shape": "octogono"}
	if MirrorWorld.active():
		series = MirrorBrands.mask(series)
		if series == "VANTA Prospect Series" or series.begins_with("VANTA Prospect Series "):
			return {"key":"dwcs", "name":"VANTA Prospect Series", "logo":"PROSPECT", "shape":"estrela",
				"c1":Color("#53EBCA"), "c2":Color("#07172F")}
		if series == MirrorBrands.name_of("Professional Fighters League") or series == "SCL" or series.begins_with("SCL "):
			return _league_ident("vfl")
		if series == MirrorBrands.name_of("ONE Championship") or series == "KAI" or series.begins_with("KAI "):
			return _league_ident("zen")
		first = series.get_slice(" ", 0)
	if first in ["UFC", "LGC", top_short()]:
		var k := "ufc" if first == top_short() and licensed() else "lgc"
		var o: Dictionary = ORGS[k]
		return {"key": k, "name": "UFC" if k == "ufc" else fictional_name(), "logo": "UFC" if k == "ufc" else "LGC",
			"c1": Color(String(o["c1"])), "c2": Color(String(o["c2"])), "shape": "octogono"}
	for league: String in Leagues.KINDS:
		var label := Leagues.short_of(league)
		if series in [label, label + " Fight Night", label + " Africa", label + " MENA"] or series.begins_with(label + " World Tournament"):
			return _league_ident(league)
	if series.begins_with("Contender Series"):
		var d: Dictionary = ORGS["dwcs"]
		return {"key": "dwcs", "name": String(d["name"]), "logo": String(d["logo"]), "c1": Color(String(d["c1"])), "c2": Color(String(d["c2"])), "shape": "estrela"}
	var cont: Dictionary = DataDB.mma()["continental"]
	for confed: String in cont:
		if circuit_name(confed) == series:
			return circuit_ident(confed)
	var mk := series_mark(series)
	return {"key": "reg", "name": series, "logo": _initials(series), "c1": Color(String(mk["c1"])), "c2": Color(String(mk["c2"])),
		"shape": String(MARK_SHAPE.get(String(mk["f"]), "octogono")), "mark": mk}


## Ano de fundação, sede e lema da organização da noite ({} nos eventos regionais).
static func profile(w: GameWorld, ev: FightEvent) -> Dictionary:
	return _real_profile(_profile(w, ev), RealOrgs.of(identity(w, ev)) if RealOrgs.active() and ev != null else {})


## Mundo real: fundação, sede e lema de verdade por cima da ficha do jogo.
static func _real_profile(p: Dictionary, e: Dictionary) -> Dictionary:
	if e.is_empty():
		return p
	var out := p.duplicate()
	for k: String in ["desde", "sede", "lema"]:
		if e.has(k) and str(e[k]) != "" and str(e[k]) != "0":
			out[k] = e[k]
	return out


static func _profile(w: GameWorld, ev: FightEvent) -> Dictionary:
	var k := org_key(w, ev)
	if k == "org":
		var t := w.user_team()
		return {"desde": 1993, "sede": t.city if t != null else "", "lema": ""}
	if k in Leagues.KINDS:
		var od := Leagues.spec(w, k)
		return {"desde": int(od["desde"]), "sede": String(od["sede"]), "lema": String(od["lema"])}
	if PROFILE.has(k):
		return PROFILE[k]
	if k == "rival":
		return {"desde": int(GameWorld.date_of(int(w.rival.get("born", w.week)))["year"]), "sede": "Miami", "lema": "Bolsas maiores"}
	if k == "reality":
		return {"desde": int(w.reality.get("y", w.year())) - int(w.reality.get("n", 1)) + 1, "sede": "Las Vegas", "lema": "Um contrato em jogo"}
	if k == "reg":
		# As promoções de cada país (ver `national_promos` em mma.json).
		var series := _series(ev)
		for nat: String in DataDB.mma().get("national_promos", {}):
			if nat.begins_with("_"):
				continue
			for pr: Array in (DataDB.mma()["national_promos"] as Dictionary)[nat]:
				if String(pr[0]) == series:
					return {"desde": int(pr[2]), "sede": String(pr[1]), "lema": ""}
		return {}
	return (DataDB.mma().get("circuits", {}) as Dictionary).get(k, {})


## Ficha (desde, sede, lema) de uma identidade, sem precisar de uma noite (página da competição).
static func profile_of(w: GameWorld, ident: Dictionary) -> Dictionary:
	return _real_profile(_profile_of(w, ident), RealOrgs.of(ident))


static func _profile_of(w: GameWorld, ident: Dictionary) -> Dictionary:
	var k := String(ident.get("key", ""))
	if k == "org" and w != null and w.user_team() != null:
		return {"desde": 1993, "sede": w.user_team().city, "lema": ""}
	if PROFILE.has(k):
		return PROFILE[k]
	if k == "rival" and w != null:
		return {"desde": int(GameWorld.date_of(int(w.rival.get("born", w.week)))["year"]), "sede": "Nova York", "lema": "Bolsas maiores"}
	if k == "reg":
		var series := String(ident.get("name", ""))
		for nat: String in DataDB.mma().get("national_promos", {}):
			if nat.begins_with("_"):
				continue
			for pr: Array in (DataDB.mma()["national_promos"] as Dictionary)[nat]:
				if String(pr[0]) == series:
					return {"desde": int(pr[2]), "sede": String(pr[1]), "lema": ""}
		return {}
	return (DataDB.mma().get("circuits", {}) as Dictionary).get(k, {})


## "Desde 2003 · Londres · A vitrine da Europa" (vazio nos eventos regionais).
static func profile_line(w: GameWorld, ev: FightEvent) -> String:
	var p := profile(w, ev)
	if p.is_empty():
		return ""
	var parts: PackedStringArray = ["Desde %d" % int(p.get("desde", 1993))]
	if String(p.get("sede", "")) != "":
		parts.append(String(p["sede"]))
	if String(p.get("lema", "")) != "":
		parts.append(String(p["lema"]))
	return " · ".join(parts)


static func _initials(series: String) -> String:
	var parts := series.split(" ", false)
	var t := ""
	for p: String in parts:
		if p.length() > 2:
			t += p.substr(0, 1).to_upper()
	return t.substr(0, 3) if t != "" else series.substr(0, 3).to_upper()


## Ficha da marca de uma série regional (ver PromoMarks): a das promoções nacionais vem de
## mma.json › promo_marks, com o nome e a sede em volta do selo; as de nome genérico ("Curitiba
## Fight Night") saem do pedaço fixo do nome e de uma cor sorteada pelo nome.
static func series_mark(series: String) -> Dictionary:
	var real := RealOrgs.of_name(series)
	var mk := _series_mark(series)
	return RealOrgs.mark_dict(real, mk) if not real.is_empty() else mk


static func _series_mark(series: String) -> Dictionary:
	var marks: Dictionary = DataDB.mma().get("promo_marks", {})
	if marks.has(series):
		var mk: Dictionary = (marks[series] as Dictionary).duplicate()
		mk["r1"] = series
		for nat: String in DataDB.mma().get("national_promos", {}):
			if nat.begins_with("_"):
				continue
			for pr: Array in (DataDB.mma()["national_promos"] as Dictionary)[nat]:
				if String(pr[0]) == series:
					mk["r2"] = "%s · %d" % [String(pr[1]), int(pr[2])]
		return mk
	var hsh := absi(series.hash())
	var c1 := String(PALETTE[hsh % PALETTE.size()])
	var light := hsh % 3 == 0
	var mk := {"s": _initials(series), "sub": "", "f": String(MARK_SHAPE.keys()[(hsh / 7) % 6]), "m": "estrela", "c1": c1,
		"c2": "#F1F0EC" if not light else "#101216", "c3": "#F1F0EC" if not light else "#101216"}
	for look: Array in SERIES_LOOK:
		var part := String(look[0])
		if series.begins_with(part.strip_edges() + " ") or series.ends_with(" " + part.strip_edges()):
			mk["f"] = String(look[1])
			mk["m"] = String(look[2])
			mk["sub"] = series.replace(part.strip_edges(), "").strip_edges()
			if mk["f"] == "circulo":
				mk["r1"] = series
				mk["r2"] = "MMA"
			break
	return mk


static func rules_key(w: GameWorld, ev: FightEvent) -> String:
	var k := org_key(w, ev)
	if k in Leagues.KINDS:
		return String((Leagues.ORGS[k] as Dictionary)["rules"])
	if k == "reg":
		var series := _series(ev)
		for it: Array in REGIONAL:
			if series.contains(String(it[0])):
				return String(it[1])
		return "unificadas"
	if k == "org":
		return "unificadas"
	return String((ORGS.get(k, ORGS["lgc"]) as Dictionary)["rules"])


static func rules(w: GameWorld, ev: FightEvent) -> Dictionary:
	var r: Dictionary = (RULES[rules_key(w, ev)] as Dictionary).duplicate()
	r["key"] = rules_key(w, ev)
	r["league"] = org_key(w, ev)
	# No ONE simulado, a sede define a arena. Em Bangcoc e Tóquio continuam as cordas.
	# O julgamento global, os golpes permitidos e o protocolo de peso são os mesmos.
	if r.league == "zen" and RealWorld.is_real(w) and Leagues.short_of("zen") in ["ONE", "KAI"] and ev.city != "" and ev.city not in ["Bangcoc", "Tóquio"]:
		r["cage"] = true
		r["circle"] = true
	# Mundo real: o regulamento publicado pela casa (3.13.0). O ONE segue a sede acima.
	if RealOrgs.active() and ev != null:
		var e := RealOrgs.of(identity(w, ev))
		if not e.is_empty():
			var ring_one: bool = r.league == "zen" and not bool(r.get("cage", true))
			RealOrgs.apply_rules(r, e)
			if r.league == "zen":
				r["cage"] = not ring_one
				r["circle"] = not ring_one
				r["stage"] = "ringue" if ring_one else "circular"
	if ev != null and not ev.elbow_profile.is_empty() and ELBOW_PROFILES.has(ev.elbow_profile):
		var profile: Dictionary = ELBOW_PROFILES[ev.elbow_profile]
		r["elbows"] = profile.elbows
		r["elbow_profile"] = ev.elbow_profile
	return r


static func rules_for_bout(w: GameWorld, b: Bout) -> Dictionary:
	var applied := rules(w, w.event(b.event_id))
	if not RealWorld.is_real(w):
		return applied
	# O motor reserva "title" para o título principal do jogo. O desempate
	# da casa também vale para os cinturões próprios e as finais de liga.
	if applied.get("no_draw", false) and (b.belt != "" or b.interim or b.bmf or b.lg in ["vfl:f", "zen:t"]):
		applied["forced"] = true
	if applied.get("real") == "deep":
		var kg: Array = b.weigh.get("kg", [])
		var limit := float(b.weigh.get("limit", 0))
		if limit > 0.0 and kg.size() == 2:
			var penalty := [1, 1]
			for side in 2:
				if snappedf(float(kg[side]) - limit, 0.1) >= 0.5:
					penalty[side] = 2
			applied["miss_points"] = penalty
		if b.division.begins_with("F") or b.rounds < 3:
			applied["soccer"] = false
	return applied


## Mundo real: a luta passa a ter os rounds do regulamento da casa (RIZIN e ROAD FC decidem
## cinturão em 3 rounds; UFC, OKTAGON e FEN levam a luta principal a 5 mesmo sem cinturão).
static func fit_rounds(w: GameWorld, b: Bout) -> void:
	if not RealOrgs.active() or b.lg != "" or b.status != "marcada":
		return
	var n := RealOrgs.rounds_for(rules_for_bout(w, b), b)
	if n > 0:
		b.rounds = n


## As regras em frases curtas para a tela do evento.
static func rules_lines(r: Dictionary) -> Array:
	var out: Array = []
	out.append(RealOrgs.stage_name(r))
	var elbows := "Cotoveladas liberadas" if bool(r.get("elbows", true)) else "Sem cotoveladas"
	if ELBOW_PROFILES.has(r.get("elbow_profile", "")):
		elbows += " · " + String(ELBOW_PROFILES[r.elbow_profile].name)
	out.append(elbows)
	if bool(r.get("ground_knees", false)):
		out.append("Joelhada na cabeça permitida no chão")
	else:
		out.append("No chão, joelhada só no corpo")
	if not bool(r.get("soccer", false)):
		out.append("Sem chutes na cabeça de quem está no chão")
	out.append("Juízes avaliam a luta inteira" if String(r.get("judging", "round")) == "luta" else "Pontuação por round")
	out.append(String(WEIGH_TEXT.get(String(r.get("weigh", "vespera")), "")))
	out.append_array(RealOrgs.rule_lines(r))
	return out


# --- Elenco do UFC ---------------------------------------------------------------------------

## A presidência antiga trabalha por faixa do ranking. A nova do UFC usa contratos
## durante toda a carreira, mesmo depois de trocar de papel ou de editar o elenco.
static func expanded(w: GameWorld) -> bool:
	return w.event_counters.has("_ufc_full")


## O peso-pena feminino continua no mundo e em seu histórico. O UFC desta
## edição não tem cinturão nem contratos nessa categoria.
static func has_division(w: GameWorld, div: String) -> bool:
	return div != "F66" or not expanded(w)


static func divisions(w: GameWorld) -> Array:
	if not expanded(w):
		return DataDB.divisions()
	return DataDB.divisions().filter(func(d: Dictionary) -> bool: return has_division(w, d.id))


static func ready(w: GameWorld) -> bool:
	return (not w.is_president() or expanded(w)) and int(w.event_counters.get("_roster", 0)) >= ROSTER_V


static func on_roster(w: GameWorld, f: Fighter) -> bool:
	return f != null and not f.retired and String(f.promo.get("org", "")) == "ufc" and (not expanded(w) or (has_division(w, f.division) and not Rival.signed(f)))


static func target(div: String) -> int:
	return Rankings.lgc_size(div) + 1


static func roster(w: GameWorld, div: String) -> Array:
	return w.in_division(div).filter(func(f: Fighter) -> bool: return on_roster(w, f))


## Monta o elenco do UFC uma vez por save: o campeão e os primeiros do ranking de cada categoria
## (quem já lutava na organização de topo). Também acerta o nome da organização.
static func ensure(w: GameWorld, official_start: bool = false) -> void:
	if w.is_president():
		return
	apply_name(w)
	if int(w.event_counters.get("_roster", 0)) >= ROSTER_V:
		return
	w.event_counters["_roster"] = ROSTER_V
	for d: Dictionary in divisions(w):
		var div := String(d["id"])
		var champ := w.fighter(int(w.champions.get(div, -1)))
		if expanded(w):
			var contracts := 0
			for f: Fighter in w.in_division(div):
				if f.vida.erase("ufc_start") and f.is_pro() and not Leagues.signed(f):
					sign_up(w, f, "inicial", 1 + absi(hash([f.id, "contrato"])) % 5, false)
					contracts += 1
			w.event_counters["_ufc_slots_" + div] = contracts
			continue
		if champ != null:
			sign_up(w, champ, "inicial", 2 + absi(hash([champ.id, "contrato"])) % 4, false)
		var lst: Array = w.rankings.get(div, [])
		# Até nas categorias menores há 15 desafiantes no ranking da mídia.
		var seats := Rankings.lgc_size(div)
		if official_start and RealWorld.is_real_fighter(champ):
			seats = maxi(seats, 15)
		for i in mini(seats, lst.size()):
			var f := w.fighter(int(lst[i]))
			if f != null and f.is_pro():
				sign_up(w, f, "inicial", 1 + absi(hash([f.id, "contrato"])) % 5, false)
	Rankings.rebuild(w)


## Contrato com o UFC. `how`: inicial, ranking, cinturao (campeão continental), dwcs,
## substituto, estreia.
static func sign_up(w: GameWorld, f: Fighter, how: String, n: int = CONTRACT, announce: bool = true) -> void:
	if f == null or f.retired or not has_division(w, f.division) or (expanded(w) and Rival.signed(f)):
		return
	var legend := how == "lenda" and History.is_legend(w, f)
	if expanded(w) and how != "inicial":
		if on_roster(w, f) or Leagues.signed(f) or f.bout_id >= 0 or Doping.suspended(f) or (not legend and _waiting(w, f)):
			return
	# Quem vem de uma liga rival (contrato acabado) deixa a ficha dela para trás.
	var ex_champ := Leagues.former_champ(w, f) if announce else ""
	var from := RealOrgs.roster_code(w, f) if Houses.active(w) else ""
	var ex_belt := Houses.holds_belt(w, f)
	if from == "" and Houses.active(w) and w.week - int((f.vida.get("casa_ex", {}) as Dictionary).get("w", -99)) < 26:
		from = String(f.vida.casa_ex.o)
	if Leagues.signed(f):
		Leagues.let_go(w, f, "assinou com o %s" % top_name())
	if expanded(w) and how != "inicial":
		var reason := String({"lenda": "Volta da aposentadoria", "reality": "Vitória no reality", "dwcs": "Contender Series", "substituto": "Substituição de última hora",
			"estreia": "Vitória na estreia", "cinturao": "Título continental", "presidente": "Escolha da presidência"}.get(how, "Destaque regional"))
		if how in ["olheiro","presidente"]:
			reason = String(_candidate(w, f).get("reason", reason))
		if how == "dwcs" and not f.history.is_empty():
			var method := String(f.history.back().get("method",""))
			if method in ["FIN","KO","TKO","DEC"]:
				reason += " · " + String({"FIN":"finalização","KO":"nocaute","TKO":"nocaute técnico","DEC":"decisão"}[method])
		if ex_champ != "":
			reason = "Ex-campeão da %s" % ex_champ
		elif ex_belt:
			reason = "Campeão do %s" % Houses.name_of(from)
		var returning := legend or f.promo.has("ex")
		_log(w, f, "volta" if returning or RealBouts.ufc_passage(w, f) else "entrada", reason, n, from)
		if returning:
			how = "retorno"
	if Houses.active(w):
		Houses.leave(w, f, "ufc", "ufc")
	f.promo = {"org": "ufc", "n": n, "s": w.week, "how": how, "k": 1.0, "l": 0}
	if expanded(w) and how == "inicial":
		# O cartel inicial já incorpora as lutas publicadas. Uma sequência negativa
		# anterior dá contexto à primeira avaliação sem demissão retroativa.
		f.promo["l"] = clampi(-f.streak, 0, 2)
	_drop_cont_belt(w, f)
	w.offers = w.offers.filter(func(o: Dictionary) -> bool: return int(o["fighter"]) != f.id or (w.event(int(o["event"])) != null and w.event(int(o["event"])).tier == 2))
	if not announce:
		return
	var mine := w.is_user_fighter(f)
	if ex_champ != "":
		# Campeão de liga rival chegando: manchete, e as redes dele fervem.
		w.add_news("contrato", "%s da %s, %s chega ao %s: %s. A pergunta agora é quanto tempo leva até o top 15." % ["Ex-campeã" if f.is_female() else "Ex-campeão", ex_champ, f.display_name(), top_name(), Fmt.plural(n, "luta", "lutas")], [f.id], true)
		Social.post(w, f, "treino", "Sonho de criança. Agora é %s. Obrigado a quem acreditou desde a %s." % [top_name(), ex_champ], null, 2.5)
		Social.bump(f, 1.25)
		if mine:
			Morale.bump(w, f, 10.0, "Assinou com o %s" % top_name())
		return
	if mine or w.is_followed(f) or how in ["cinturao", "dwcs", "retorno", "presidente"] or f.level() >= 70:
		var why: String = {"cinturao": ("campeã do %s" if f.is_female() else "campeão do %s") % (Houses.name_of(from) if from != "" else circuit_name(circuit_of(f))), "dwcs": "impressionou no Contender Series",
			"substituto": "venceu como substituto de última hora", "estreia": "venceu na estreia", "ranking": "em alta no ranking", "retorno": "de volta depois de vencer fora", "olheiro": "destaque nos circuitos", "presidente": "escolha da presidência"}.get(how, "")
		w.add_news("contrato", ("%s assina com o %s: %s, %s." % [f.display_name(), top_name(), Fmt.plural(n, "luta", "lutas"), why]) if why != "" else ("%s assina com o %s: %s." % [f.display_name(), top_name(), Fmt.plural(n, "luta", "lutas")]), [f.id], mine)
	if mine:
		Morale.bump(w, f, 10.0, "Assinou com o %s" % top_name())


## Fim do contrato (dispensa, saída ou antidoping grave).
static func release(w: GameWorld, f: Fighter, why: String) -> void:
	if f == null or not on_roster(w, f):
		return
	var was_champ := int(w.champions.get(f.division, -1)) == f.id
	if expanded(w):
		exit_record(w, f, why)
		if w.is_interim(f):
			w.interim.erase(f.division)
		w.offers = w.offers.filter(func(o: Dictionary) -> bool: return int(o.get("fighter", -1)) != f.id and int(o.get("opp", -1)) != f.id)
	else:
		f.promo = {"ex": w.week, "why": why}
	var mine := w.is_user_fighter(f)
	if was_champ:
		Org.record_vacate(w, f.division, f, "saiu da organização · " + why)
		w.champions[f.division] = -1
		Titles.promote(w, f.division)
	# Luta marcada no UFC cai junto.
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada":
		var ev := w.event(b.event_id)
		if ev != null and ev.tier == 2:
			Career.cancel_bout(w, b, "%s saiu %s" % [f.display_name(), "do " + top_name() if not w.is_president() or w.plays_ufc() else "da liga"])
	if mine or w.is_followed(f) or f.level() >= 70:
		w.add_news("contrato", "%s deixa %s: %s." % [f.display_name(), "o " + top_name() if not w.is_president() or w.plays_ufc() else "a liga", why], [f.id], mine)
	if mine:
		Morale.bump(w, f, -8.0, "Saiu do %s" % top_name())


static func ufc_losses(f: Fighter) -> int:
	return int(f.promo.get("l", 0))


## Depois de cada luta (Career.resolve, com o histórico escrito): contrato, sequência no UFC,
## cinturão continental, Contender Series e substituto.
static func after_fight(w: GameWorld, b: Bout, winner_id: int) -> void:
	if not ready(w):
		return
	var ev := w.event(b.event_id)
	if ev == null:
		return
	var houses := Houses.active(w)
	if houses and ev.tier < 2:
		Houses.after_fight(w, b, winner_id)
	if bool(b.result.get("overturned", false)) or b.result.get("method") == "SR":
		return
	if houses:
		pass
	elif b.belt.begins_with(RealOrgs.BELT_PREFIX):
		RealOrgs.settle_belt(w, b, winner_id)
	elif b.belt != "":
		_cont_result(w, b, winner_id)
	for fid: int in [b.a, b.b]:
		var f := w.fighter(fid)
		if f == null or f.retired:
			continue
		var won := fid == winner_id
		if ev.tier == 2 and on_roster(w, f):
			f.promo["n"] = int(f.promo.get("n", 1)) - 1
			f.promo["l"] = ufc_losses(f) + 1 if winner_id >= 0 and not won else 0
			if f.promo.has("legend_fee") and int(f.promo.n) <= 0:
				# Uma despedida termina aqui. Num acordo de duas lutas,
				# duas vitórias podem abrir uma renovação normal.
				var stay := _protected(w, f) or (int(f.promo.legend_n) == 2 and won and f.streak >= 2 and w.age_of(f) <= 40)
				if not stay:
					f.vida["noback"] = w.week
					Development.retire(w, f)
					continue
				f.promo.erase("legend_fee")
				f.promo.erase("legend_n")
				f.promo.erase("legend_alert")
			_review(w, f)
		elif won and not on_roster(w, f) and f.is_pro():
			if expanded(w) and (Reality.busy(f) or f.id in b.weigh.get("missed", [])):
				continue # A vaga da final é concedida em Reality._finale.
			# Quem chega de fora e vence na organização de topo (estreia ou substituto) ganha
			# contrato; no Contender Series, só quem impressiona.
			if ev.tier == 2:
				_offer(w, f, "substituto" if b.short_notice == fid else "estreia")
			elif ev.kind == "dwcs":
				var side := 0 if fid == b.a else 1
				var pf := 50
				if not f.history.is_empty():
					pf = int((f.history.back() as Dictionary).get("pf", 50))
				var fin := String(b.result.get("method", "DEC")) != "DEC"
				var p := 0.8 if fin else (0.5 if pf >= 70 else 0.15)
				if expanded(w):
					# Uma decisão dominante e uma finalização podem render contrato.
					# A qualidade da oposição é a diferença de rating anterior à luta.
					var gap := float(b.result.get("edge", 0)) * (1 if side == 0 else -1)
					var room := openings(w, f.division) > 0
					p = 0.52 + (0.30 if fin else 0.0) + clampf((pf - 50) * 0.01, -0.22, 0.30)
					p += clampf(-gap / 500.0, -0.16, 0.16) + (0.12 if room else 0.0)
					if not fin and b.split_ballots():
						p -= 0.18
					if fin and int(b.result.get("round",3)) == 1:
						p += 0.07
					if int(f.record.w) <= 4 and pf < 70:
						p -= 0.10
					p = clampf(p, 0.05, 0.95)
				if float(absi(hash([w.seed, b.id, side, "contrato"])) % 100) / 100.0 < p:
					_offer(w, f, "dwcs")
				elif w.is_user_fighter(f):
					w.add_news("contrato", "%s venceu no Contender Series, mas não levou o contrato. O UFC quer ver mais." % f.display_name(), [f.id], true)


## Proposta de contrato: lutador do jogador decide (com prazo); o resto assina na hora.
static func _offer(w: GameWorld, f: Fighter, how: String) -> void:
	if on_roster(w, f):
		return
	if expanded(w) and (not _outside(w, f) or f.bout_id >= 0 or not Decisions.find(w, "promo", f.id).is_empty()):
		return
	if not w.is_user_fighter(f):
		sign_up(w, f, how)
		return
	var p := Matchmaker.purse(w, f, 2, false)
	var text := "O %s quer %s no elenco: contrato de %s, com bolsa de %s mais %s de vitória." % [top_name(), f.short_name(), Fmt.plural(CONTRACT, "luta", "lutas"), Fmt.money(float(p["show"])), Fmt.money(float(p["win"]))]
	var opts := [
		["Assinar com o %s" % top_name(), "Passa a lutar só no %s, contra o elenco dele, com bolsa maior." % top_name()],
		["Recusar por enquanto", "Segue nos circuitos. Outra chance pode demorar a aparecer."],
	]
	Decisions.add(w, "promo", f.id, "Proposta do %s" % top_name(), text, opts, 0, w.week + 2, {"k": "assinar", "how": how, "org_name": top_name()})


static func _renewal(w: GameWorld, f: Fighter, form: Dictionary) -> void:
	var wins := int(form.wins)
	var fights := wins + int(form.losses) + int(form.draws)
	var n := CONTRACT
	if _protected(w, f):
		n = 6
	elif ufc_losses(f) >= 2 or (int(form.losses) >= 3 and wins < 2):
		n = 2
	if not w.is_user_fighter(f):
		if expanded(w):
			_log(w, f, "renovacao", "Contrato curto após derrotas" if n == 2 else "Fim do contrato anterior", n)
		f.promo["n"] = n
		f.promo["k"] = float(f.promo.get("k", 1.0)) + (0.15 if fights > 0 and wins * 2 >= fights else 0.0)
		return
	var raise := (0.15 if fights > 0 and wins * 2 >= fights else 0.0) + ScaleDesk.raise_bonus(w, f)
	var text := ("O contrato de %s com o %s acabou. A proposta de renovação: %s, com bolsa %d%% maior." % [f.short_name(), top_name(), Fmt.plural(n, "luta", "lutas"), int(round(raise * 100.0))]) if raise > 0.0 else ("O contrato de %s com o %s acabou. A proposta de renovação: %s, com a mesma bolsa." % [f.short_name(), top_name(), Fmt.plural(n, "luta", "lutas")])
	var opts := [
		["Renovar", "Mais %s no %s." % [Fmt.plural(n, "luta", "lutas"), top_name()]],
		["Sair do %s" % top_name(), "Vira agente livre e volta para os circuitos."],
	]
	f.promo["n"] = 1
	Decisions.add(w, "promo", f.id, "Renovação com o %s" % top_name(), text, opts, 0, w.week + 3, {"k": "renovar", "n": n, "raise": raise, "org_name": top_name()})


static func apply_choice(w: GameWorld, f: Fighter, d: Dictionary, i: int) -> String:
	if f == null:
		return ""
	var a: Dictionary = d.get("a", {})
	match String(a.get("k", "")):
		"assinar":
			if expanded(w) and (not _outside(w, f) or f.bout_id >= 0):
				return "A proposta perdeu a validade."
			if i == 0:
				sign_up(w, f, String(a.get("how", "ranking")))
				return "%s agora é do %s." % [f.short_name(), top_name()]
			if expanded(w):
				f.promo["decl"] = w.week
			else:
				f.promo = {"decl": w.week}
			return "%s segue nos circuitos." % f.short_name()
		"renovar":
			if not on_roster(w, f):
				return ""
			if i == 0:
				f.promo["n"] = int(a.get("n", CONTRACT))
				f.promo["k"] = float(f.promo.get("k", 1.0)) + float(a.get("raise", 0.0))
				if expanded(w):
					_log(w, f, "renovacao", "Acordo com a equipe", int(f.promo.n))
				return "%s renovou com o %s." % [f.short_name(), top_name()]
			release(w, f, "não renovou o contrato")
			return "%s deixou o %s." % [f.short_name(), top_name()]
	return ""


## Mensal: completa o elenco de cada categoria (campeões continentais primeiro, depois quem está
## em alta no ranking) e corta o excesso.
static func month(w: GameWorld) -> void:
	if not ready(w):
		return
	if not w.event_counters.has("_ufc_enxuto"):
		w.event_counters["_ufc_enxuto"] = w.week
	if not w.is_president():
		_call_elite(w)
	if expanded(w):
		_scout_month(w)
		return
	for d: Dictionary in divisions(w):
		var div := String(d["id"])
		var champ := w.fighter(int(w.champions.get(div, -1)))
		if champ != null and not on_roster(w, champ):
			sign_up(w, champ, "ranking", CONTRACT, false)
		var have := roster(w, div).size()
		var need := int(w.event_counters.get("_ufc_slots_" + div, target(div))) - have
		if need <= 0:
			continue
		var cands: Array = []
		for f: Fighter in w.in_division(div):
			if on_roster(w, f) or Leagues.signed(f) or not f.is_pro() or f.retired or w.age_of(f) > 36:
				continue
			if expanded(w) and (Rival.signed(f) or Reality.busy(f) or f.bout_id >= 0):
				continue
			if w.week - int(f.promo.get("decl", -99)) < 12 or w.week - int(f.promo.get("ex", -99)) < 26:
				continue
			var sc := -float(w.rank_of(f) if w.rank_of(f) >= 0 else 999)
			if _holds_cont_belt(w, f):
				sc += 1000.0
			if f.streak >= 3:
				sc += 15.0
			cands.append([sc, f])
		cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
		for it: Array in cands.slice(0, need):
			var f2: Fighter = it[1]
			_offer(w, f2, "cinturao" if _holds_cont_belt(w, f2) else "ranking")


# --- Contender Series ------------------------------------------------------------------------

## Semanas do Contender Series: agosto e setembro, uma noite a cada duas semanas.
static func dwcs_week(w: GameWorld, wk: int) -> bool:
	if w.is_president():
		return false
	var d := GameWorld.date_of(wk)
	var m := int(d["month"])
	if expanded(w):
		# 3.19: no elenco completo, uma noite por semana de agosto ao começo de outubro, como o
		# Contender Series de verdade (dez noites, uns 40 contratos por temporada).
		return m == 8 or m == 9 or (m == 10 and int(d["day"]) <= 10)
	return (m == 8 or m == 9) and wk % 2 == 1


static func dwcs_event(w: GameWorld, wk: int) -> void:
	var n := int(w.event_counters.get("_dwcs", 70)) + 1
	w.event_counters["_dwcs"] = n
	var e := Calendar._new_event(w, wk, 1, "Contender Series %d" % n, "Las Vegas", "USA", 5)
	e.kind = "dwcs"


## Quem pode ir ao Contender Series: fora do UFC, até 31 anos, no máximo duas derrotas e pelo
## menos três vitórias. No elenco completo também entram veteranos em boa fase.
static func dwcs_eligible(w: GameWorld, f: Fighter) -> bool:
	if expanded(w):
		if not _outside(w, f) or f.promo.has("ex") or w.age_of(f) > 35:
			return false
		var wins := int(f.record.w)
		var defeats := int(f.record.l)
		if w.age_of(f) < 18 or f.streak < 1 or w.week - f.last_fight_week > 60:
			return false
		# Espaço para campeões regionais e veteranos que embalaram mais tarde.
		return wins >= 3 and wins > defeats and ((f.streak >= 1 and wins - defeats >= 2) or (defeats <= 1 and wins >= 4) or _holds_cont_belt(w, f))
	return has_division(w, f.division) and f.is_pro() and not on_roster(w, f) and not Leagues.signed(f) and w.age_of(f) <= 31 and int(f.record["l"]) <= 2 and int(f.record["w"]) >= 3


## Monta os cards do Contender Series (quem é das academias rivais).
static func book_dwcs(w: GameWorld) -> void:
	if not ready(w):
		return
	for ev: FightEvent in Calendar.open_events(w, 1, w.week + 2, w.week + (10 if expanded(w) else 8)):
		if ev.kind != "dwcs":
			continue
		var by_div := {}
		for f: Fighter in w.fighters.values():
			if f.retired or w.is_user_fighter(f) or not dwcs_eligible(w, f) or not Matchmaker.can_fight_on(w, f, ev.week):
				continue
			if not by_div.has(f.division):
				by_div[f.division] = []
			by_div[f.division].append(f)
		var divs := by_div.keys()
		divs.sort_custom(func(x: String, y: String) -> bool: return absi(hash([ev.id, x])) < absi(hash([ev.id, y])))
		for div: String in divs:
			if ev.bouts.size() >= ev.slots:
				break
			var pool: Array = by_div[div]
			if pool.size() < 2:
				continue
			pool.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.level() > y.level())
			var fa: Fighter = pool[0]
			for j in range(1, pool.size()):
				var fb: Fighter = pool[j]
				if Matchmaker.can_face(w, fa, fb):
					Matchmaker.make_bout(w, ev, fa, fb, false, ev.bouts.is_empty())
					break


## Convite para o Contender Series para o lutador do jogador (entra como proposta comum).
static func dwcs_offer(w: GameWorld, f: Fighter) -> Dictionary:
	if not ready(w) or not dwcs_eligible(w, f):
		return {}
	for ev: FightEvent in Calendar.open_events(w, 1, maxi(w.week + 3, Matchmaker.free_from(w, f)), w.week + 8):
		if ev.kind != "dwcs":
			continue
		var best: Fighter = null
		for o: Fighter in w.in_division(f.division):
			if w.is_user_fighter(o) or not dwcs_eligible(w, o) or not Matchmaker.can_fight_on(w, o, ev.week) or not Matchmaker.can_face(w, f, o):
				continue
			if best == null or absf(o.level() - f.level()) < absf(best.level() - f.level()):
				best = o
		if best == null:
			continue
		var p := Matchmaker.purse(w, f, 1, false)
		return {"id": w.new_id(), "fighter": f.id, "opp": best.id, "event": ev.id, "week": ev.week, "rounds": 3,
			"show": float(p["show"]), "win": float(p["win"]), "expires": w.week + 2, "kind": "proposta", "dwcs": true}
	return {}


# --- Cinturões continentais --------------------------------------------------------------------

static func cont_key(confed: String, div: String) -> String:
	return "%s|%s" % [confed, div]


static func cont_champ(w: GameWorld, confed: String, div: String) -> Fighter:
	var f := w.fighter(int(w.cont_belts.get(cont_key(confed, div), -1)))
	if f == null or f.retired or f.division != div or on_roster(w, f):
		return null
	if Houses.active(w) and RealOrgs.roster_code(w, f) != Houses.code_of_belt(confed):
		return null
	return f


static func _holds_cont_belt(w: GameWorld, f: Fighter) -> bool:
	if Houses.active(w):
		return Houses.holds_belt(w, f)
	var c := cont_champ(w, circuit_of(f), f.division)
	return c != null and c.id == f.id


## O campeão continental que assina com o UFC (ou muda de categoria) deixa o cinturão.
static func _drop_cont_belt(w: GameWorld, f: Fighter) -> void:
	for k: String in w.cont_belts.keys():
		if int(w.cont_belts[k]) == f.id:
			w.cont_belts.erase(k)
			var parts := k.split("|")
			if w.is_user_fighter(f) or w.is_followed(f):
				w.add_news("cinturao", "%s deixa vago o cinturão do %s." % [f.display_name(), circuit_name(parts[0])], [f.id], w.is_user_fighter(f))


## Disputa do cinturão continental na luta principal das noites do circuito.
static func book_cont_titles(w: GameWorld) -> void:
	if not ready(w) or Houses.active(w):
		return
	for ev: FightEvent in Calendar.open_events(w, 1, w.week + 3, w.week + 9):
		if ev.kind != "" or _has_cont_belt(w, ev):
			continue
		var confed := circuit_of_event(ev)
		var divs: Array = DataDB.divisions().map(func(d: Dictionary) -> String: return String(d["id"]))
		var start := absi(hash([ev.id, "cinturao"])) % divs.size()
		for i in divs.size():
			var div := String(divs[(start + i) % divs.size()])
			if _cont_booked(w, confed, div):
				continue
			var pair := _cont_pair(w, confed, div, ev.week)
			if pair.is_empty():
				continue
			var fa: Fighter = pair[0]
			var fb: Fighter = pair[1]
			var mine: Fighter = fa if w.is_user_fighter(fa) else (fb if w.is_user_fighter(fb) else null)
			if mine != null:
				_cont_offer(w, mine, fb if mine == fa else fa, ev, confed)
				break
			var b := Matchmaker.make_bout(w, ev, fa, fb, false, true)
			b.belt = confed
			b.rounds = 5
			Card.refresh(w, ev)
			break


static func _has_cont_belt(w: GameWorld, ev: FightEvent) -> bool:
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b != null and b.belt != "":
			return true
	return false


static func _cont_booked(w: GameWorld, confed: String, div: String) -> bool:
	for ev: FightEvent in Calendar.open_events(w, 1, w.week, w.week + 12):
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b != null and b.belt == confed and b.division == div and b.status == "marcada":
				return true
	return false


## [campeão ou 1º, desafiante] do circuito, fora do UFC e prontos para a semana; [] se não há.
static func _cont_pair(w: GameWorld, confed: String, div: String, wk: int) -> Array:
	var champ := cont_champ(w, confed, div)
	var lst: Array = w.rankings.get(div, [])
	var cands: Array = []
	for fid: Variant in lst:
		var f := w.fighter(int(fid))
		if f == null or on_roster(w, f) or Leagues.signed(f) or circuit_of(f) != confed or not f.is_pro() or (champ != null and f.id == champ.id):
			continue
		if Matchmaker.can_fight_on(w, f, wk) and Rankings.tier_of(w, f) >= 1:
			cands.append(f)
		if cands.size() >= 3:
			break
	if champ != null:
		if not Matchmaker.can_fight_on(w, champ, wk) or w.week - champ.last_fight_week < 10:
			return []
		for c: Fighter in cands:
			if Matchmaker.can_face(w, champ, c):
				return [champ, c]
		return []
	if cands.size() >= 2 and Matchmaker.can_face(w, cands[0], cands[1]):
		return [cands[0], cands[1]]
	return []


static func _cont_offer(w: GameWorld, f: Fighter, opp: Fighter, ev: FightEvent, confed: String) -> void:
	for o: Dictionary in w.offers:
		if int(o["fighter"]) == f.id and String(o.get("belt", "")) != "":
			return
	var p := Matchmaker.purse(w, f, 1, true)
	w.offers.append({"id": w.new_id(), "fighter": f.id, "opp": opp.id, "event": ev.id, "week": ev.week, "rounds": 5,
		"show": float(p["show"]), "win": float(p["win"]), "expires": w.week + 2, "kind": "proposta", "belt": confed})


static func _cont_result(w: GameWorld, b: Bout, winner_id: int) -> void:
	if winner_id < 0:
		return
	var wf := w.fighter(winner_id)
	var lf := w.fighter(b.other(winner_id))
	var key := cont_key(b.belt, b.division)
	var before := int(w.cont_belts.get(key, -1))
	w.cont_belts[key] = winner_id
	var mine := w.is_user_fighter(wf) or w.is_user_fighter(lf)
	if before == winner_id:
		w.add_news("cinturao", "%s defende o cinturão do %s (%s) contra %s." % [wf.display_name(), circuit_name(b.belt), Matchmaker.division_name(b.division, true), lf.display_name()], [wf.id, lf.id], mine)
	else:
		w.add_news("cinturao", "%s vence %s e é %s do %s (%s)." % [wf.display_name(), lf.display_name(), "a nova campeã" if wf.is_female() else "o novo campeão", circuit_name(b.belt), Matchmaker.division_name(b.division, true)], [wf.id, lf.id], mine)
	# Campeão continental chama a atenção do UFC.
	if expanded(w):
		if wf.id in b.weigh.get("missed", []) or w.is_president():
			return
		if openings(w, wf.division) == 0 and (wf.streak < 3 or before != winner_id):
			return
	if float(absi(hash([w.seed, b.id, "chamado"])) % 100) < 55.0:
		_offer(w, wf, "cinturao")


# --- Substituto de última hora ---------------------------------------------------------------

## A luta do UFC perdeu um lado a poucas semanas: entra um substituto, às vezes de fora do elenco.
## Devolve true se a luta foi salva.
static func replace(w: GameWorld, b: Bout, out_id: int) -> bool:
	if w.is_president() or not ready(w):
		return false
	var ev := w.event(b.event_id)
	if ev == null or ev.tier != 2 or ev.week - w.week > 4 or ev.week - w.week < 1 or b.title:
		return false
	var stay := w.fighter(b.other(out_id))
	if expanded(w) and (b.interim or ev.closed or ev.done or not b.has(out_id)):
		return false
	if stay == null or stay.retired:
		return false
	var best: Fighter = null
	var best_d := 9999.0
	# Parte dos substitutos é estreante: alguém do circuito que topa a chance da vida com poucos dias de aviso.
	var novato := expanded(w) and not b.main_event and w.rank_of(stay) > 15 and absi(hash([w.seed, b.id, out_id, "novato"])) % 100 < 45
	for f: Fighter in w.in_division(b.division):
		if expanded(w) and (f.id == out_id or Leagues.signed(f) or Rival.signed(f) or Reality.busy(f)):
			continue
		if expanded(w) and not on_roster(w, f) and (b.main_event or w.rank_of(stay) <= 15 or _candidate(w, f).is_empty()):
			continue
		if f.id == stay.id or not f.is_pro() or not Matchmaker.can_fight_on(w, f, ev.week) or not Matchmaker.can_face(w, stay, f):
			continue
		var r := w.rank_of(f)
		if r < 0 or r == 0:
			continue
		# Quem aceita em poucas semanas quase nunca é o melhor nome livre, e quem ainda quer descansar diz não.
		var d := absf(f.level() - (stay.level() - 3.0)) + (5.0 if on_roster(w, f) == novato else 0.0)
		if not w.is_user_fighter(f):
			d += clampf(Ritmo.falta(w, f, ev.week) * 0.5, 0.0, 6.0)
		if expanded(w):
			if not f.injury.is_empty() or w.is_interim(f):
				continue
			if f.nation == ev.nation:
				d -= 2.0
			if ev.week - w.week < 2 and f.nation != ev.nation:
				d += 3.0
			if not on_roster(w, f):
				d -= minf(3.0, f.streak * 0.75)
		if d < best_d:
			best_d = d
			best = f
	if best == null or best_d > 14.0:
		return false
	if w.is_user_fighter(best):
		var p := Matchmaker.purse(w, best, 2, false)
		w.offers.append({"id": w.new_id(), "fighter": best.id, "opp": stay.id, "event": ev.id, "week": ev.week, "rounds": b.rounds,
			"show": float(p["show"]), "win": float(p["win"]), "expires": w.week + 1, "kind": "proposta", "substituto": true})
		return false
	b.status = "marcada"
	if b.a == out_id:
		b.a = best.id
	else:
		b.b = best.id
	best.bout_id = b.id
	SemanaLuta.troca(b, best.id)
	b.purse_a = Matchmaker.purse(w, w.fighter(b.a), 2, false)
	b.purse_b = Matchmaker.purse(w, w.fighter(b.b), 2, false)
	var mine := w.is_user_fighter(stay)
	if mine or w.is_followed(best) or not on_roster(w, best):
		w.add_news("contrato", "%s substitui em cima da hora e enfrenta %s %s." % [best.display_name(), stay.display_name(), Pauta.at(ev.name)], [best.id, stay.id], mine)
	return true

# --- Mercado da edição com elenco completo ----------------------------------------------------

## A consulta não cria ids nem avança o sorteio. A chave é opcional em carreiras anteriores.
static func movements(w: GameWorld) -> Array:
	var rows: Array = w.event_counters.get("_ufc_moves", []).duplicate(true)
	# O JSON do save lê números como float. A interface usa ids e semanas inteiros.
	for row: Dictionary in rows:
		row.id = int(row.id)
		row.week = int(row.week)
		row.fights = int(row.fights)
	return rows


## De onde veio ou para onde foi, para o extrato do UFC ("" sem outra casa).
static func move_place(m: Dictionary) -> String:
	var other := Houses.name_of(String(m.get("x", "")))
	if other == "":
		return ""
	return I18n.t("Foi para o %s" if m.kind == "saida" else "Veio do %s") % other


## `x`: de onde o atleta veio (entrada) ou para onde foi (saída), pelo código da casa.
static func _log(w: GameWorld, f: Fighter, kind: String, reason: String, fights: int = 0, x: String = "") -> void:
	var rows: Array = w.event_counters.get("_ufc_moves", [])
	var row := {"id": f.id, "week": w.week, "div": f.division, "kind": kind, "reason": reason, "fights": fights}
	if x != "":
		row["x"] = x
	rows.push_front(row)
	var keep := 480 if Houses.active(w) else 160
	if rows.size() > keep:
		rows.resize(keep)
	w.event_counters["_ufc_moves"] = rows


## A aposentadoria e a mudança para a rival já têm suas próprias rotinas de cinturão e notícias.
static func exit_record(w: GameWorld, f: Fighter, cause: String) -> void:
	if not expanded(w) or not on_roster(w, f):
		return
	_log(w, f, "saida", cause)
	f.promo = {"ex": w.week, "why": cause}


static func openings(w: GameWorld, div: String) -> int:
	if not expanded(w) or not has_division(w, div):
		return 0
	return maxi(0, seats(w, div) - roster(w, div).size())


## Tamanho do elenco que a organização mantém. A lista oficial da largada traz gente que não luta mais: no UFC de verdade uns
## 600 a 640 atletas lutam por ano, e com 685 cada um lutava 1,4 vez em vez de 1,7. Quem sai deixa de ser reposto até sobrar
## `ENXUTO`, em três anos, a partir da primeira semana desta regra (saves antigos também). O presidente cuida do dele.
const ENXUTO := 0.86
const ENXUTO_SEMANAS := 156.0


static func seats(w: GameWorld, div: String) -> int:
	var full := int(w.event_counters.get("_ufc_slots_" + div, target(div) if not expanded(w) else 0))
	if not Houses.active(w) or w.is_president() or not w.event_counters.has("_ufc_enxuto"):
		return full
	return roundi(full * lerpf(1.0, ENXUTO, clampf((w.week - int(w.event_counters["_ufc_enxuto"])) / ENXUTO_SEMANAS, 0.0, 1.0)))


## Um retorno exige atividade depois da saída, inclusive quando a passagem anterior foi breve.
static func _waiting(w: GameWorld, f: Fighter) -> bool:
	return w.week - int(f.promo.get("decl", -99)) < 12 or (f.promo.has("ex") and (
		w.week - int(f.promo.ex) < 26 or wins_needed(w, f) > 0))


static func wins_needed(w: GameWorld, f: Fighter) -> int:
	if not f.promo.has("ex"):
		return 0
	var since := int(f.promo.ex)
	var wins := 0
	for idx in range(f.history.size() - 1, -1, -1):
		var h: Dictionary = f.history[idx]
		if int(h.get("week", -1)) <= since:
			break
		if h.get("res") == "V" and int(h.get("tier", 0)) < 2:
			wins += 1
			if wins >= 2 or _holds_cont_belt(w, f):
				return 0
	return 2 - wins


static func _outside(w: GameWorld, f: Fighter) -> bool:
	return f != null and not f.retired and f.is_pro() and has_division(w, f.division) and not on_roster(w, f) and not Leagues.signed(f) and not Rival.signed(f) and not Reality.busy(f) and not Doping.suspended(f) and not _waiting(w, f) and Houses.can_leave(w, f)


## Até quatro resultados. O ranking e a vantagem no rating são os da noite da luta.
## Assim, perder uma dividida para um favorito e perder sem reação têm custos diferentes.
static func _form(w: GameWorld, f: Fighter, inside: bool) -> Dictionary:
	var score := 0.0
	var wins := 0
	var losses := 0
	var stops := 0
	var misses := 0
	var count := 0
	var tests := 0
	var decisive := 0
	var relief := 0
	var start := int(f.promo.get("s", 0)) if inside else int(f.promo.get("ex", -1)) + 1
	for i in range(f.history.size() - 1, -1, -1):
		var h: Dictionary = f.history[i]
		var age := w.week - int(h.get("week", -999))
		if count == 4 or age > 104 or int(h.get("week", -999)) < start:
			break
		if (int(h.get("tier", 0)) == 2) != inside or h.get("res") not in ["V", "D", "E"]:
			continue
		var b := w.bout(int(h.get("bout", -1)))
		var upset := false
		var pos := int(h.get("opp_rank", -1))
		var emergency := false
		if b != null and b.has(f.id):
			if b.result.get("overturned", false):
				continue
			pos = int(b.result.get("rb" if b.a == f.id else "ra", pos))
			upset = float(b.result.get("edge", 0)) * (1 if b.a == f.id else -1) < -55
			emergency = b.short_notice == f.id
			if f.id in b.weigh.get("missed", []):
				misses += 1
		var tough := (pos >= 0 and pos <= 15) or upset
		var weight := (1.0 - count * 0.14) * (0.65 if age > 60 else 1.0)
		if h.res == "V":
			wins += 1
			var stop: bool = h.get("method") in ["KO", "TKO", "FIN"]
			if stop:
				stops += 1
			score += weight * (1.0 + (0.55 if tough else 0.0) + (0.25 if stop else 0.0))
		elif h.res == "D":
			losses += 1
			var close := String(h.get("detail", "")).to_lower().contains("dividida")
			if emergency or close:
				relief += 1
			elif not tough and (h.get("wide", false) or h.get("method") in ["KO", "TKO", "FIN"]):
				decisive += 1
			if tough or close or emergency:
				tests += 1
			score -= weight * (0.45 if close or emergency else (0.7 if tough else 1.0))
		count += 1
	return {"score": score - misses * 0.6, "wins": wins, "losses": losses, "stops": stops, "misses": misses, "tests": tests, "draws": count - wins - losses, "decisive": decisive, "relief": relief}


## Mercado regional. A observação aceita estreantes invictos e campeões de circuito,
## mas nunca tira alguém de uma luta já assinada ou de um contrato de outra liga.
static func _candidate(w: GameWorld, f: Fighter) -> Dictionary:
	if f == null or f.bout_id >= 0 or not _outside(w, f) or w.age_of(f) < 18 or w.age_of(f) > 39:
		return {}
	if f.suspension > 12 or int(f.injury.get("weeks", 0)) > 12 or not Decisions.find(w, "promo", f.id).is_empty():
		return {}
	var belt := _holds_cont_belt(w, f)
	var wins := int(f.record.w)
	var defeats := int(f.record.l)
	var idle := w.week - f.last_fight_week
	# Um campeão também precisa vir de vitória para entrar no radar. O cinturão
	# dispensa o mínimo de cartel e mantém o bônus na nota do olheiro.
	if f.streak < 1 or (not belt and (wins < 3 or wins <= defeats or idle > 60)):
		return {}
	var form := _form(w, f, false)
	var score := prospect_score(w, f, form)
	var reason := Fmt.plural(f.streak, "vitória consecutiva", "vitórias consecutivas") if f.streak > 1 else "Vitória na última luta"
	if belt:
		reason = "Cinturão do %s" % (Houses.name_of(RealOrgs.roster_code(w, f)) if Houses.active(w) else circuit_name(circuit_of(f)))
	elif f.promo.has("ex"):
		reason = "%s desde a saída" % Fmt.plural(int(form.wins), "vitória", "vitórias")
	elif int(form.stops) >= 2:
		reason = "%d vitórias antes da decisão" % int(form.stops)
	elif defeats == 0:
		reason = "%d vitórias sem derrota" % wins
	return {"id": f.id, "div": f.division, "score": roundi(score), "reason": reason}


## Critério da contratação automática. A presidência ainda pode apostar
## em um prospecto do radar antes que ele cumpra todos os requisitos.
static func direct_path(w: GameWorld, f: Fighter, score: float) -> String:
	if w.age_of(f) < 18 or w.week - f.last_fight_week > 52 or f.streak < 1:
		return "vitória nos últimos 12 meses"
	if _holds_cont_belt(w,f):
		return "" if not Houses.active(w) or Houses.called_up(w, f) else "mais uma defesa de cinturão"
	var wins := int(f.record.w)
	var losses := int(f.record.l)
	if f.promo.has("ex"):
		return "" if wins_needed(w,f) == 0 and f.streak >= 2 and score >= 66 else "embalar duas vitórias de qualidade fora do UFC"
	var stops := int(f.record.ko_w) + int(f.record.sub_w)
	var breakout := losses == 0 and wins >= 4 and stops >= wins-1 and f.streak >= 3
	if not breakout and (wins < 6 or wins < losses*2):
		return "mais experiência ou destaque na seletiva"
	if f.streak < 2:
		return "duas vitórias seguidas"
	if w.age_of(f) >= 35 and (f.streak < 3 or wins < 10):
		return "sequência de destaque entre os veteranos"
	return "" if score >= 68 else "vencer adversários mais fortes"


## A mesma nota orienta o mercado e o relatório do olheiro.
static func prospect_score(w: GameWorld, f: Fighter, form: Dictionary = {}) -> float:
	if form.is_empty():
		form = _form(w, f, false)
	var wins := int(f.record.w)
	var defeats := int(f.record.l)
	var idle := w.week - f.last_fight_week
	# Quem chega ao UFC tem de 7 a 14 lutas, e um em cada três chega invicto: a partir da oitava vitória, mais cartel não
	# soma, e quem já passou de dez lutas deixa de ser novidade.
	var score := f.level() * 0.60 + minf(wins, 8) * 1.4 + 12.0 * wins / maxi(1, wins + defeats)
	score += (3.0 if defeats == 0 and wins >= 5 else 0.0) - 0.9 * clampf(float(wins + defeats - 10), 0.0, 14.0)
	score += float(form.score) * 4.0 + clampi(f.streak, -2, 5) * 2.0
	score += (15.0 if _holds_cont_belt(w, f) else 0.0) + (3.0 if w.age_of(f) <= 26 else 0.0)
	score -= maxf(0.0, float(idle - 26) / 3.0) + maxi(0, w.age_of(f) - 33)
	# Mesma régua para o elenco inicial e a geração que vem da base.
	var stops := int(f.record.get("ko_w", 0)) + int(f.record.get("sub_w", 0))
	score += 5.0 * minf(1.0,float(stops)/maxi(5,wins))
	score -= 3.0 * int(form.get("misses",0)) + 2.0 * int(form.get("decisive",0))
	if f.streak >= 4:
		score += 2.0
	return score


static func prospects(w: GameWorld, div: String = "") -> Array:
	var result := []
	if not expanded(w):
		return result
	for f: Fighter in w.fighters.values():
		if div != "" and f.division != div:
			continue
		var entry := _candidate(w, f)
		if not entry.is_empty():
			result.append(entry)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id if a.score == b.score else a.score > b.score)
	return result


static func recruit_block(w: GameWorld, f: Fighter) -> String:
	if not expanded(w) or not w.plays_ufc():
		return "A contratação é da presidência do UFC."
	if Houses.active(w) and not Houses.can_leave(w, f):
		return Houses.block_text(w, f)
	if f == null or w.fighter(f.id) != f or _candidate(w, f).is_empty():
		return "O atleta não está disponível para assinar."
	var seats := int(w.event_counters.get("_ufc_slots_" + f.division, 0))
	if roster(w, f.division).size() >= seats + maxi(1, ceili(seats * 0.05)):
		return "Categoria cheia. Aguarde uma saída."
	return ""


static func recruit(w: GameWorld, f: Fighter) -> String:
	var block := recruit_block(w, f)
	if block != "":
		return block
	sign_up(w, f, "presidente")
	Rankings.rebuild(w)
	return "%s assinou por %d lutas." % [f.short_name(), CONTRACT]


static func _protected(w: GameWorld, f: Fighter) -> bool:
	return w.rank_of(f) == 0 or w.is_interim(f) or (w.is_president() and Org.Eliminators.priority(w, f.division) == f.id)


static func dismiss_block(w: GameWorld, f: Fighter) -> String:
	if not expanded(w) or not w.plays_ufc() or f == null or w.fighter(f.id) != f or not on_roster(w, f):
		return "Sem contrato com a sua organização."
	if _protected(w, f):
		return "Atleta com cinturão ou disputa prometida."
	if f.bout_id >= 0 or Reality.busy(f):
		return "Há um compromisso no calendário."
	if int(w.rival.get("raid", {}).get("f", -1)) == f.id:
		return "Resolva primeiro a proposta da liga rival."
	if roster(w, f.division).size() <= 16:
		return "A categoria precisa de pelo menos 16 atletas."
	return ""


static func dismiss(w: GameWorld, f: Fighter) -> String:
	var block := dismiss_block(w, f)
	if block != "":
		return block
	release(w, f, "dispensa pela presidência")
	Rankings.rebuild(w)
	return "%s deixou o elenco." % f.short_name()


## Quem já luta no nível dos dez melhores da categoria não espera vaga abrir (4.21.0). Antes, com o
## elenco cheio, talentos de nível 80 passavam anos nos circuitos e a elite envelhecia sem reposição.
## Um por categoria por mês, com folga de três lugares; as dispensas normais devolvem o tamanho.
static func _call_elite(w: GameWorld) -> void:
	for d: Dictionary in divisions(w):
		var div := String(d.id)
		var levels: Array = roster(w, div).map(func(x: Fighter) -> int: return x.level())
		if levels.size() < 12 or levels.size() >= seats(w, div) + ELITE_ROOM:
			continue
		levels.sort()
		var bar := int(levels[levels.size() - 10])
		var best: Fighter = null
		for f: Fighter in w.in_division(div):
			if f.level() < bar or (best != null and (f.level() < best.level() or (f.level() == best.level() and f.id > best.id))):
				continue
			if w.age_of(f) > 33 or f.streak < 1 or int(f.record.w) < 6 or w.week - f.last_fight_week > 52:
				continue
			if f.bout_id >= 0 or f.suspension > 12 or int(f.injury.get("weeks", 0)) > 12 or not _outside(w, f) or _waiting(w, f):
				continue
			best = f
		if best != null:
			_offer(w, best, "cinturao" if _holds_cont_belt(w, best) else "olheiro")


## A presidência administra as vagas. A reposição de emergência só atua em divisões
## abaixo de 90% da lotação inicial. Contratações comuns competem por mérito dentro do peso.
static func _scout_month(w: GameWorld) -> void:
	var demand := {}
	for d: Dictionary in divisions(w):
		var div := String(d.id)
		var need := openings(w, div)
		if w.is_president():
			need -= floori(0.10 * int(w.event_counters.get("_ufc_slots_" + div, 0)))
		if need > 0:
			demand[div] = mini(2, need)
	if demand.is_empty():
		return
	for entry: Dictionary in prospects(w):
		var div := String(entry.div)
		if int(demand.get(div, 0)) <= 0:
			continue
		var f := w.fighter(int(entry.id))
		# Quem deve participar da seletiva não assina direto na véspera do torneio.
		if w.month() in [6, 7, 8] and not w.is_president() and dwcs_eligible(w, f) and not _holds_cont_belt(w, f):
			continue
		if direct_path(w,f,entry.score) != "":
			continue
		_offer(w, f, "cinturao" if _holds_cont_belt(w, f) else "olheiro")
		demand[div] -= 1


## Revisão esportiva do vínculo. A nota maior representa maior risco.
## O resultado é reproduzível no save e não avança o sorteio da carreira.
static func contract_review(w: GameWorld, f: Fighter, form: Dictionary) -> Dictionary:
	var losses := ufc_losses(f)
	var expired := int(f.promo.get("n", 1)) <= 0
	var keep := {"exit":false, "risk":0}
	if losses == 0 or _protected(w, f) or f.bout_id >= 0 or Reality.busy(f):
		return keep
	# Uma má noite isolada nunca basta. Duas derrotas só abrem revisão
	# antecipada com problemas de peso repetidos e derrotas contundentes.
	if int(form.losses) < (1 if expired and Houses.active(w) else 2) or not on_roster(w, f):
		return keep
	var rank := w.rank_of(f)
	# 3.65: no UFC de verdade, uns 90 atletas por ano saem por dispensa ou por não renovar. Fora do
	# ranking, duas derrotas seguidas, a última sem reação, já põem o contrato em jogo.
	var fringe := Houses.active(w) and (rank < 0 or rank > 15)
	if not expired and losses < CUT_STREAK and not (losses == 2 and form.misses >= 2 and form.decisive >= 2) and not (fringe and losses == 2 and form.decisive >= 1):
		return keep
	if expired and losses == 1 and form.losses < 3 and not fringe:
		return keep
	var top := rank >= 1 and rank <= 10
	var former := f.titles_won > 0
	var risk := (38 if expired else 6) + 26 * (losses - 2)
	risk += roundi(clampf(-float(form.score) * 13.0, -20.0, 35.0))
	risk += 10 * int(form.decisive) + 12 * mini(2, int(form.misses))
	risk -= 13 * int(form.tests) + 10 * int(form.relief)
	risk -= 32 if top else (12 if rank > 10 and rank <= 15 else 0)
	risk -= 20 if former else 0
	risk -= 10 if f.popularity >= 75.0 else 0
	if fringe:
		risk += (30 if expired else 26) + clampi(roundi((w.age_of(f) - 34) * 1.2), -8, 8)
	# No UFC, duas derrotas seguidas tiram um em cada três, três tiram metade e cinco, seis em cada dez: quem topa luta em cima
	# da hora, vende ingresso ou briga bem fica. A conta acima tirava metade na segunda.
	risk -= 15 if losses == 2 else (22 if losses == 3 else (6 if losses == 4 else 0))
	# Uma sequência muito longa pesa mesmo com adversários de ponta.
	# Um bom retrospecto recente, por outro lado, evita perder o contrato
	# só por duas derrotas no fim de uma passagem vitoriosa.
	if losses >= 5:
		risk = clampi(risk, 42, 58) if losses == 5 else maxi(risk, 78)
	elif losses <= 3 and (top or former or form.tests >= 2) and form.misses < 2:
		risk = 0
	elif losses == 2 and form.wins >= 2 and form.misses == 0 and not (fringe and expired):
		risk = 0
	elif expired and losses >= 3 and form.tests == 0 and form.wins == 0:
		risk = 100
	risk = clampi(risk, 0, 100)
	var draw := posmod(hash([w.seed, f.id, w.week, "revisao UFC"]), 100)
	return {"exit":draw < risk, "risk":risk}


static func _review(w: GameWorld, f: Fighter) -> void:
	var losses := ufc_losses(f)
	var expired := int(f.promo.n) <= 0
	if not expired and losses < 2:
		return
	var form := _form(w, f, true)
	var review := contract_review(w, f, form)
	if review.exit:
		var cause := "contrato não renovado" if expired else "dispensa"
		var detail := "%d derrotas seguidas" % losses
		if form.misses >= 2:
			detail = "peso excedido em %d lutas" % int(form.misses)
		elif losses == 1:
			detail = "%d derrotas nas últimas %d lutas" % [form.losses, form.wins + form.losses + form.draws]
		elif form.decisive >= 2:
			detail = "%d derrotas contundentes" % int(form.decisive)
		release(w, f, cause + " · " + detail)
	elif expired:
		_renewal(w, f, form)

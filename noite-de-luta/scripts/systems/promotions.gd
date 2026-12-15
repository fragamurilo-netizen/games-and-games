class_name Promotions
extends RefCounted
## As organizações: nome, regras e identidade visual de cada uma, e o caminho até o UFC como na
## vida real.
##
## - **UFC** (licenciado; nas Configurações dá para voltar ao nome inventado, Liga Global de
##   Combate). Quem luta lá tem contrato (`Fighter.promo`): um número de lutas, a bolsa e o jeito
##   como chegou. O ranking põe o elenco do UFC na frente; o resto luta no continental e no
##   regional (ver Rankings). Três derrotas seguidas no UFC (quatro para ex-campeão) e o contrato
##   acaba; o fim do contrato vira renovação.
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
## Derrotas seguidas no UFC que encerram o contrato (ex-campeão aguenta uma a mais).
const CUT_STREAK := 3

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
	return AppSettings.real_ufc


static func top_short() -> String:
	return "UFC" if licensed() else String(((DataDB.mma()["promotions"] as Dictionary)["2"] as Dictionary)["short"])


static func top_name() -> String:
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
	return "%s Fight Night %d" % [short, m]


# --- Identidade e regras ---------------------------------------------------------------------

static func circuit_of_nation(nat: String) -> String:
	return String(DataDB.nation(nat).get("confed", "CONCACAF"))


static func circuit_of(f: Fighter) -> String:
	return circuit_of_nation(f.nation)


static func circuit_name(confed: String) -> String:
	return String((DataDB.mma()["continental"] as Dictionary).get(confed, "Circuito Continental"))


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
		return circuit_of_nation(ev.nation)
	return "reg"


## Identidade de um circuito continental (para o emblema fora da noite: cinturões, rankings).
static func circuit_ident(confed: String) -> Dictionary:
	var o: Dictionary = ORGS.get(confed, ORGS["lgc"])
	return {"key": confed, "name": circuit_name(confed), "logo": RealWorld.circuit_logo(confed, String(o.get("logo", confed))), "c1": Color(String(o["c1"])),
		"c2": Color(String(o["c2"])), "shape": String(o["shape"])}


## Mesmo emblema nos cards, no histórico e na página da liga. Os
## símbolos são os desenhos originais do jogo, com a sigla configurada.
static func _league_ident(o: String) -> Dictionary:
	var label := Leagues.short_of(o).to_upper()
	var season := o == "vfl"
	var mark := {"s": label, "sub": "", "m": "louros" if season else "cinturao",
		"f": "escudo" if season else "hexagono", "c1": "#B01C36" if season else "#15171A",
		"c2": "#101B35" if season else "#D0AA57", "c3": "#FFFFFF"}
	return {"key": "reg", "league": o, "name": Leagues.name_of(o), "logo": label,
		"shape": mark.f, "c1": Color(mark.c1), "c2": Color(mark.c2), "mark": mark}


static func _series(ev: FightEvent) -> String:
	return ev.name.rstrip("0123456789 ").strip_edges()


static func identity(w: GameWorld, ev: FightEvent) -> Dictionary:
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
		out["name"] = String(o["name"])
		out["logo"] = String(o["logo"])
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
}


static func venue(w: GameWorld, ev: FightEvent) -> String:
	if ev == null or ev.tier != 2 or not licensed() or org_key(w, ev) != "ufc":
		return ""
	if Calendar.ufc_calendar(w):
		if ev.city == "Las Vegas" and not ev.ppv:
			return "Meta APEX"
		if ev.city == "Sydney":
			return "Afterpay Arena"
		if ev.city == "Nagoya":
			return "IG Arena"
		if ev.city == "Orlando":
			return "Kia Center"
		if ev.city == "Cleveland":
			return "Rocket Arena"
	if ev.city == "Las Vegas":
		return "T-Mobile Arena" if ev.ppv else "UFC APEX"
	return String(UFC_VENUES.get(ev.city, ""))


## Identidade pelo nome da noite (o histórico do lutador só guarda o nome): o topo (UFC ou LGC),
## a liga do presidente, o Contender, um circuito continental ou a série regional.
static func ident_of_name(w: GameWorld, ev_name: String) -> Dictionary:
	var series := ev_name.rstrip("0123456789 ").strip_edges()
	if series == "":
		return {}
	var first := series.get_slice(" ", 0)
	if w != null and w.is_president() and not w.plays_ufc() and first == w.league_short():
		var t := w.user_team()
		if t != null:
			return {"key": "org", "name": t.name, "logo": t.short.to_upper(), "c1": t.color1, "c2": t.color2, "shape": "octogono"}
	if first in ["UFC", "LGC", top_short()]:
		var k := "ufc" if first == "UFC" and licensed() else "lgc"
		var o: Dictionary = ORGS[k]
		return {"key": k, "name": "UFC" if k == "ufc" else fictional_name(), "logo": "UFC" if k == "ufc" else "LGC",
			"c1": Color(String(o["c1"])), "c2": Color(String(o["c2"])), "shape": "octogono"}
	for league: String in Leagues.KINDS:
		var label := Leagues.short_of(league)
		if series == label or series.begins_with(label + " World Tournament"):
			return _league_ident(league)
	if series.begins_with("Contender Series"):
		var d: Dictionary = ORGS["dwcs"]
		return {"key": "dwcs", "name": String(d["name"]), "logo": String(d["logo"]), "c1": Color(String(d["c1"])), "c2": Color(String(d["c2"])), "shape": "estrela"}
	var cont: Dictionary = DataDB.mma()["continental"]
	for confed: String in cont:
		if String(cont[confed]) == series:
			return circuit_ident(confed)
	var mk := series_mark(series)
	return {"key": "reg", "name": series, "logo": _initials(series), "c1": Color(String(mk["c1"])), "c2": Color(String(mk["c2"])),
		"shape": String(MARK_SHAPE.get(String(mk["f"]), "octogono")), "mark": mk}


## Ano de fundação, sede e lema da organização da noite ({} nos eventos regionais).
static func profile(w: GameWorld, ev: FightEvent) -> Dictionary:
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
	return r


static func rules_for_bout(w: GameWorld, b: Bout) -> Dictionary:
	return rules(w, w.event(b.event_id))


## As regras em frases curtas para a tela do evento.
static func rules_lines(r: Dictionary) -> Array:
	var out: Array = []
	out.append("Octógono" if bool(r.get("cage", true)) else "Ringue com cordas")
	out.append("Cotoveladas liberadas" if bool(r.get("elbows", true)) else "Sem cotoveladas")
	if bool(r.get("ground_knees", false)):
		out.append("Joelhada na cabeça permitida no chão")
	else:
		out.append("No chão, joelhada só no corpo")
	out.append("Sem chutes na cabeça de quem está no chão")
	out.append("Juízes avaliam a luta inteira" if String(r.get("judging", "round")) == "luta" else "Pontuação por round")
	out.append(String(WEIGH_TEXT.get(String(r.get("weigh", "vespera")), "")))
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
	# Quem vem de uma liga rival (contrato acabado) deixa a ficha dela para trás.
	var ex_champ := Leagues.former_champ(w, f) if announce else ""
	if Leagues.signed(f):
		Leagues.let_go(w, f, "assinou com o %s" % top_name())
	f.promo = {"org": "ufc", "n": n, "s": w.week, "how": how, "k": 1.0, "l": 0}
	_drop_cont_belt(w, f)
	w.offers = w.offers.filter(func(o: Dictionary) -> bool: return int(o["fighter"]) != f.id or (w.event(int(o["event"])) != null and w.event(int(o["event"])).tier == 2))
	if not announce:
		return
	var mine := w.is_user_fighter(f)
	if ex_champ != "":
		# Campeão de liga rival chegando: manchete, e as redes dele fervem.
		w.add_news("contrato", "Ex-campeão da %s, %s chega ao %s: %s. A pergunta agora é quanto tempo ele leva até o top 15." % [ex_champ, f.display_name(), top_name(), Fmt.plural(n, "luta", "lutas")], [f.id], true)
		Social.post(w, f, "treino", "Sonho de criança. Agora é %s. Obrigado a quem acreditou desde a %s." % [top_name(), ex_champ], null, 2.5)
		Social.bump(f, 1.25)
		if mine:
			Morale.bump(w, f, 10.0, "Assinou com o %s" % top_name())
		return
	if mine or w.is_followed(f) or how in ["cinturao", "dwcs"] or f.level() >= 70:
		var why: String = {"cinturao": "campeão do %s" % circuit_name(circuit_of(f)), "dwcs": "impressionou no Contender Series",
			"substituto": "venceu como substituto de última hora", "estreia": "venceu na estreia", "ranking": "em alta no ranking"}.get(how, "")
		w.add_news("contrato", ("%s assina com o %s: %s, %s." % [f.display_name(), top_name(), Fmt.plural(n, "luta", "lutas"), why]) if why != "" else ("%s assina com o %s: %s." % [f.display_name(), top_name(), Fmt.plural(n, "luta", "lutas")]), [f.id], mine)
	if mine:
		Morale.bump(w, f, 10.0, "Assinou com o %s" % top_name())


## Fim do contrato (dispensa, saída ou antidoping grave).
static func release(w: GameWorld, f: Fighter, why: String) -> void:
	if f == null or not on_roster(w, f):
		return
	var was_champ := int(w.champions.get(f.division, -1)) == f.id
	f.promo = {"ex": w.week, "why": why}
	var mine := w.is_user_fighter(f)
	if was_champ:
		Org.record_vacate(w, f.division, f, "saiu da organização e deixou o cinturão vago")
		w.champions[f.division] = -1
		Titles.promote(w, f.division)
	# Luta marcada no UFC cai junto.
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada":
		var ev := w.event(b.event_id)
		if ev != null and ev.tier == 2:
			Career.cancel_bout(w, b, "%s saiu do %s" % [f.display_name(), top_name()])
	if mine or w.is_followed(f) or f.level() >= 70:
		w.add_news("contrato", "%s deixa o %s: %s." % [f.display_name(), top_name(), why], [f.id], mine)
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
	if b.belt != "":
		_cont_result(w, b, winner_id)
	for fid: int in [b.a, b.b]:
		var f := w.fighter(fid)
		if f == null or f.retired:
			continue
		var won := fid == winner_id
		if ev.tier == 2 and on_roster(w, f):
			f.promo["n"] = int(f.promo.get("n", 1)) - 1
			if winner_id >= 0:
				f.promo["l"] = 0 if won else ufc_losses(f) + 1
			var limit := CUT_STREAK + (1 if f.titles_won > 0 else 0)
			if ufc_losses(f) >= limit and int(w.champions.get(f.division, -1)) != f.id:
				release(w, f, "%d derrotas seguidas" % ufc_losses(f))
				continue
			if int(f.promo["n"]) <= 0:
				_renewal(w, f)
		elif won and not on_roster(w, f) and f.is_pro():
			if expanded(w) and Reality.busy(f):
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
				if float(absi(hash([w.seed, b.id, side, "contrato"])) % 100) / 100.0 < p:
					_offer(w, f, "dwcs")
				elif w.is_user_fighter(f):
					w.add_news("contrato", "%s venceu no Contender Series, mas não levou o contrato. O UFC quer ver mais." % f.display_name(), [f.id], true)


## Proposta de contrato: lutador do jogador decide (com prazo); o resto assina na hora.
static func _offer(w: GameWorld, f: Fighter, how: String) -> void:
	if on_roster(w, f):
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


static func _renewal(w: GameWorld, f: Fighter) -> void:
	var wins := 0
	var fights := 0
	for h: Dictionary in f.history.slice(maxi(0, f.history.size() - 4)):
		if int(h.get("tier", 0)) == 2:
			fights += 1
			if String(h.get("res", "")) == "V":
				wins += 1
	if not w.is_user_fighter(f):
		# A organização renova com quem ganha; quem perde mais do que ganha e está longe do topo sai.
		if wins * 2 < fights and w.rank_of(f) > 10 and int(w.champions.get(f.division, -1)) != f.id:
			release(w, f, "contrato não renovado")
			return
		f.promo["n"] = CONTRACT
		f.promo["k"] = float(f.promo.get("k", 1.0)) + (0.15 if wins * 2 >= fights else 0.0)
		return
	var raise := (0.15 if wins * 2 >= fights else 0.0) + ScaleDesk.raise_bonus(w, f)
	var text := ("O contrato de %s com o %s acabou. A proposta de renovação: %s, com bolsa %d%% maior." % [f.short_name(), top_name(), Fmt.plural(CONTRACT, "luta", "lutas"), int(round(raise * 100.0))]) if raise > 0.0 else ("O contrato de %s com o %s acabou. A proposta de renovação: %s, com a mesma bolsa." % [f.short_name(), top_name(), Fmt.plural(CONTRACT, "luta", "lutas")])
	var opts := [
		["Renovar", "Mais %s no %s." % [Fmt.plural(CONTRACT, "luta", "lutas"), top_name()]],
		["Sair do %s" % top_name(), "Vira agente livre e volta para os circuitos."],
	]
	f.promo["n"] = 1
	Decisions.add(w, "promo", f.id, "Renovação com o %s" % top_name(), text, opts, 0, w.week + 3, {"k": "renovar", "raise": raise, "org_name": top_name()})


static func apply_choice(w: GameWorld, f: Fighter, d: Dictionary, i: int) -> String:
	if f == null:
		return ""
	var a: Dictionary = d.get("a", {})
	match String(a.get("k", "")):
		"assinar":
			if i == 0:
				sign_up(w, f, String(a.get("how", "ranking")))
				return "%s agora é do %s." % [f.short_name(), top_name()]
			f.promo = {"decl": w.week}
			return "%s segue nos circuitos." % f.short_name()
		"renovar":
			if not on_roster(w, f):
				return ""
			if i == 0:
				f.promo["n"] = CONTRACT
				f.promo["k"] = float(f.promo.get("k", 1.0)) + float(a.get("raise", 0.0))
				return "%s renovou com o %s." % [f.short_name(), top_name()]
			release(w, f, "não renovou o contrato")
			return "%s deixou o %s." % [f.short_name(), top_name()]
	return ""


## Mensal: completa o elenco de cada categoria (campeões continentais primeiro, depois quem está
## em alta no ranking) e corta o excesso.
static func month(w: GameWorld) -> void:
	if not ready(w):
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
	var m := int(GameWorld.date_of(wk)["month"])
	return (m == 8 or m == 9) and wk % 2 == 1


static func dwcs_event(w: GameWorld, wk: int) -> void:
	var n := int(w.event_counters.get("_dwcs", 70)) + 1
	w.event_counters["_dwcs"] = n
	var e := Calendar._new_event(w, wk, 1, "Contender Series %d" % n, "Las Vegas", "USA", 5)
	e.kind = "dwcs"


## Quem pode ir ao Contender Series: fora do UFC, até 31 anos, no máximo duas derrotas e pelo
## menos três vitórias.
static func dwcs_eligible(w: GameWorld, f: Fighter) -> bool:
	return has_division(w, f.division) and f.is_pro() and not on_roster(w, f) and not Leagues.signed(f) and w.age_of(f) <= 31 and int(f.record["l"]) <= 2 and int(f.record["w"]) >= 3


## Monta os cards do Contender Series (quem é das academias rivais).
static func book_dwcs(w: GameWorld) -> void:
	if not ready(w):
		return
	for ev: FightEvent in Calendar.open_events(w, 1, w.week + 2, w.week + 8):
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
	return f


static func _holds_cont_belt(w: GameWorld, f: Fighter) -> bool:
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
	if not ready(w):
		return
	for ev: FightEvent in Calendar.open_events(w, 1, w.week + 3, w.week + 9):
		if ev.kind != "" or _has_cont_belt(w, ev):
			continue
		var confed := circuit_of_nation(ev.nation)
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
	if stay == null or stay.retired:
		return false
	var best: Fighter = null
	var best_d := 9999.0
	for f: Fighter in w.in_division(b.division):
		if expanded(w) and (Leagues.signed(f) or Rival.signed(f) or Reality.busy(f)):
			continue
		if f.id == stay.id or not f.is_pro() or not Matchmaker.can_fight_on(w, f, ev.week) or not Matchmaker.can_face(w, stay, f):
			continue
		var r := w.rank_of(f)
		if r < 0 or r == 0:
			continue
		var d := absf(f.level() - stay.level()) + (0.0 if on_roster(w, f) else 3.0)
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
	b.weigh = {}
	b.press = {}
	if b.a == out_id:
		b.a = best.id
	else:
		b.b = best.id
	best.bout_id = b.id
	b.short_notice = best.id
	b.purse_a = Matchmaker.purse(w, w.fighter(b.a), 2, false)
	b.purse_b = Matchmaker.purse(w, w.fighter(b.b), 2, false)
	var mine := w.is_user_fighter(stay)
	if mine or w.is_followed(best) or not on_roster(w, best):
		w.add_news("contrato", "%s substitui em cima da hora e enfrenta %s na %s." % [best.display_name(), stay.display_name(), ev.name], [best.id, stay.id], mine)
	return true

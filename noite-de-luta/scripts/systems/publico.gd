class_name Publico
extends RefCounted
## A popularidade da organização do presidente em cada país (0 a 100).
##
## Cada país tem um ponto de repouso (`repouso`): a tradição de luta dele, o prestígio da liga, a sede e os atletas de lá que estão
## no elenco. As noites empurram o valor para cima ou para baixo e, com o tempo, ele volta para o repouso. Quem volta ao mesmo país
## com noites boas cria hábito, e o hábito sobe o próprio repouso: é assim que se conquista um mercado.
##
## O prestígio já pesa sozinho nas contas da liga. Aqui só entra o que vai além dele: na bilheteria, o país contra a média das sedes
## (`r`); na TV e no pay-per-view, a parte do público que a liga ganhou com nomes e noites (`m`) contra a do dia em que a conta
## abriu (`m0`). Assim a economia medida continua valendo.
##
## w.site.pub = {p: {país: valor}, h: {país: hábito}, lv: {país: degrau já noticiado}, y: {país: [semana, motivo, atleta, cidade]},
## r: média das sedes, m: público ganho além do prestígio (0 a 1), m0: o mesmo na abertura, n: semana da última notícia}

## O quanto cada país já gosta de luta, do nada (0) ao país que para (1). Estimativa do jogo: ver docs/MUNDO_IMERSIVO.md.
const CULTURA := {"USA": 1.0, "BRA": 0.97, "IRL": 0.92, "CAN": 0.9, "AUS": 0.9, "NZL": 0.88, "GEO": 0.88, "ENG": 0.86, "RUS": 0.84, "KAZ": 0.84,
	"MEX": 0.82, "POL": 0.82, "UAE": 0.8, "PUR": 0.8, "KGZ": 0.76, "ARM": 0.76, "FRA": 0.74, "CZE": 0.74, "UZB": 0.74, "TJK": 0.74, "AZE": 0.74,
	"SWE": 0.72, "CRO": 0.72, "UKR": 0.72, "NED": 0.7, "PER": 0.7, "RSA": 0.7, "ISL": 0.7, "ARG": 0.68, "CHI": 0.68, "ECU": 0.68, "SVK": 0.68,
	"KSA": 0.66, "KOR": 0.66, "THA": 0.66, "SGP": 0.66, "PHI": 0.66, "SRB": 0.66, "FIN": 0.66, "BLR": 0.64, "ESP": 0.64, "NGA": 0.64, "JPN": 0.62,
	"POR": 0.62, "MAR": 0.62, "NOR": 0.62, "ROU": 0.62, "COL": 0.62, "VEN": 0.62, "MAC": 0.62, "ITA": 0.6, "DEN": 0.6, "TUR": 0.6, "IRN": 0.6,
	"QAT": 0.6, "GER": 0.58, "CMR": 0.56, "CHN": 0.55, "IDN": 0.5, "CUB": 0.5, "IND": 0.38}
## Quanto a audiência de cada país pesa no pay-per-view, na TV e no patrocínio.
const MERCADO := {"USA": 45.0, "BRA": 9.0, "ENG": 9.0, "CAN": 7.0, "AUS": 6.0, "MEX": 5.0, "FRA": 4.0, "RUS": 3.0, "CHN": 3.0, "JPN": 3.0,
	"GER": 2.0, "UAE": 2.0, "KSA": 2.0, "KOR": 1.5, "IRL": 1.5, "POL": 1.5, "NZL": 1.0, "ITA": 1.0, "ESP": 1.0, "ARG": 1.0}
## No mapa e na rua o Reino Unido é um país só.
const JUNTO := {"SCO": "ENG", "WAL": "ENG", "NIR": "ENG"}
const DEGRAUS := [14.0, 32.0, 52.0, 74.0]
const VOLTA := 0.022
const HABITO := 16.0
## Semanas em que um motivo ainda é assunto.
const ASSUNTO := 40


static func pais(nation: String) -> String:
	return JUNTO.get(nation, nation)


static func nome(nation: String) -> String:
	return I18n.t("Reino Unido") if pais(nation) == "ENG" else DataDB.nation_name(nation)


static func cultura(nation: String) -> float:
	if CULTURA.has(nation):
		return CULTURA[nation]
	var here: Dictionary = DataDB.fight_nations().get(nation, {})
	return 0.24 + minf(0.26, float(here.get("w", 0.0)) * 0.3)


## Só para ler. {} enquanto a conta não abriu (e fora do modo presidente).
static func _ler(w: GameWorld) -> Dictionary:
	return w.site.get("pub", {}) if w.is_president() else {}


## 0 a 100; -1 quando não há conta.
static func valor(w: GameWorld, nation: String) -> float:
	var d := _ler(w)
	return -1.0 if d.is_empty() else float((d.p as Dictionary).get(pais(nation), 0.0))


## Abre a conta: carreira nova, ou save de antes dela. Não sorteia nada.
static func abre(w: GameWorld) -> void:
	if not w.is_president() or w.site.has("pub") or w.user_team() == null:
		return
	var d := {"p": {}, "h": {}, "lv": {}, "y": {}, "r": 50.0, "m": 0.0, "m0": 0.0, "n": -99}
	w.site["pub"] = d
	_passado(w, d)
	var rest := _repousos(w, d)
	for n: String in rest:
		d.p[n] = snappedf(rest[n], 0.01)
		d.lv[n] = degrau(rest[n])
	_medias(w, d)
	d.m0 = d.m


## Carreira que já vinha andando: as noites dos últimos dois anos contam para o hábito, e as mais novas são o assunto.
static func _passado(w: GameWorld, d: Dictionary) -> void:
	var past := Org.past_events(w)
	past.reverse()
	for ev: FightEvent in past:
		var age := w.week - ev.week
		if age > 104 or ev.nation == "" or int(ev.report.get("crowd", 0)) <= 0:
			continue
		var fought := Card.bouts(w, ev).filter(func(b: Bout) -> bool: return b.status == "feita").size()
		var q := _sucesso(ev, float(ev.report.get("finishes", 0)) / fought if fought > 0 else 0.45)
		var n := pais(ev.nation)
		if q > 0.0:
			d.h[n] = minf(HABITO, float((d.h as Dictionary).get(n, 0.0)) + (1.5 + q) * pow(0.996, age))
		if age <= ASSUNTO and absf(q) > 0.15:
			d.y[n] = [ev.week, "noite" if q > 0.0 else "morna", -1, ev.city]


## Como a noite caiu no gosto de quem viu, de -1,5 a 2: o interesse do card, as lutas que não foram à decisão e a casa.
static func _sucesso(ev: FightEvent, ends: float) -> float:
	var fill := float(ev.report.get("crowd", 0)) / maxf(1.0, float(ev.report.get("capacity", 1)))
	return clampf((float(ev.report.get("draw", 50.0)) - 45.0) / 40.0 + (ends - 0.45) * 1.2 + (0.4 if fill >= 0.98 else (-0.8 if fill < 0.6 else 0.0)), -1.5, 2.0)


# --- O que move ----------------------------------------------------------------------------------

## Os atletas do elenco por país, do mais popular para o menos.
static func elenco(w: GameWorld) -> Dictionary:
	var by := {}
	for f: Fighter in w.fighters.values():
		if Org.eligible(w, f):
			var n := pais(f.nation)
			if not by.has(n):
				by[n] = []
			(by[n] as Array).append(f)
	for list: Array in by.values():
		list.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity)
	return by


static func _repousos(w: GameWorld, d: Dictionary) -> Dictionary:
	var by := elenco(w)
	var out := {}
	for n: String in CULTURA:
		out[n] = 0.0
	for n: String in DataDB.fight_nations():
		if not n.begins_with("_"):
			out[pais(n)] = 0.0
	for n: String in by:
		out[n] = 0.0
	for n: String in out:
		out[n] = _repouso(w, n, by.get(n, []), float((d.h as Dictionary).get(n, 0.0)))
	return out


static func _repouso(w: GameWorld, nation: String, people: Array, habit: float) -> float:
	var base := _prestigio(w, nation)
	var pull := 0.0
	for i in mini(3, people.size()):
		var f: Fighter = people[i]
		pull += f.popularity / 100.0 * [0.6, 0.25, 0.15][i]
		if int(w.champions.get(f.division, -1)) == f.id:
			pull += 0.12
	return clampf(base + (95.0 - base) * clampf(pull, 0.0, 1.0) * 0.42 * (0.4 + 0.6 * cultura(nation)) + habit, 0.0, 100.0)


## O que o país daria à liga só pelo prestígio dela.
static func _prestigio(w: GameWorld, nation: String) -> float:
	var t := w.user_team()
	var rep := clampf(t.reputation / 100.0, 0.05, 1.0)
	# Lá fora uma liga pequena quase não existe; em casa ela já tem nome.
	var base := 100.0 * cultura(nation) * pow(rep, 2.4)
	return maxf(base, 100.0 * pow(rep, 0.7)) if pais(t.nation) == nation else base


static func _empurra(d: Dictionary, nation: String, by: float) -> void:
	var n := pais(nation)
	var now := float((d.p as Dictionary).get(n, 0.0))
	# Quem ainda não conhece a liga tem mais a descobrir; quem já gosta tem mais a perder.
	d.p[n] = clampf(now + (by * (100.0 - now) / 70.0 if by > 0.0 else by * now / 60.0), 0.0, 100.0)


static func _motivo(w: GameWorld, d: Dictionary, nation: String, why: String, f: Fighter, city := "") -> void:
	d.y[pais(nation)] = [w.week, why, f.id if f != null else -1, city]


## Depois que a noite fecha (Org.close_event, com o relatório pronto).
static func noite(w: GameWorld, ev: FightEvent) -> void:
	abre(w)
	var d := _ler(w)
	if d.is_empty() or ev == null or ev.tier != 2 or ev.nation == "":
		return
	var all := 0
	var ends := 0
	for b: Bout in Card.bouts(w, ev):
		if b.status != "feita":
			continue
		all += 1
		ends += int(String(b.result.get("method", "DEC")) in ["KO", "TKO", "FIN"])
		var won := w.fighter(int(b.result.get("winner_id", -1)))
		if won == null:
			continue
		var lost := w.fighter(b.other(won.id))
		if b.title:
			_empurra(d, won.nation, 4.0)
			_motivo(w, d, won.nation, "cinturao", won)
			if lost != null and pais(lost.nation) != pais(won.nation):
				_empurra(d, lost.nation, -1.5)
				_motivo(w, d, lost.nation, "derrota", lost)
		elif b.main_event:
			_empurra(d, won.nation, 1.6)
			_motivo(w, d, won.nation, "principal", won)
		elif won.popularity >= 50.0:
			_empurra(d, won.nation, 0.5)
	if all == 0:
		return
	var q := _sucesso(ev, float(ends) / all)
	var n := pais(ev.nation)
	if q > 0.0:
		_empurra(d, n, (2.0 + 3.0 * q) * (1.25 if ev.ppv else 1.0))
		d.h[n] = minf(HABITO, float((d.h as Dictionary).get(n, 0.0)) + 1.5 + q)
	else:
		_empurra(d, n, 3.0 * q)
	if absf(q) > 0.15:
		_motivo(w, d, n, "noite" if q > 0.0 else "morna", null, ev.city)
	_medias(w, d)


static func semana(w: GameWorld) -> void:
	if not w.is_president():
		return
	abre(w)
	var d := _ler(w)
	if d.is_empty():
		return
	for n: String in (d.h as Dictionary).keys():
		d.h[n] = float(d.h[n]) * 0.996
		if d.h[n] < 0.2:
			d.h.erase(n)
	var rest := _repousos(w, d)
	for n: String in d.p:
		if not rest.has(n):
			rest[n] = _repouso(w, n, [], float((d.h as Dictionary).get(n, 0.0)))
	for n: String in rest:
		var now := float((d.p as Dictionary).get(n, rest[n]))
		d.p[n] = snappedf(now + (float(rest[n]) - now) * VOLTA, 0.01)
	for n: String in (d.y as Dictionary).keys():
		if w.week - int(d.y[n][0]) > ASSUNTO:
			d.y.erase(n)
	_medias(w, d)
	_noticia(w, d)


static func _medias(w: GameWorld, d: Dictionary) -> void:
	var seats := Venue.cities()
	var sum := 0.0
	for c: Array in seats:
		sum += float((d.p as Dictionary).get(pais(String(c[1])), 0.0))
	d.r = snappedf(sum / maxf(1.0, seats.size()), 0.01)
	var won := 0.0
	var all := 0.0
	for n: String in MERCADO:
		var base := _prestigio(w, n)
		won += clampf((float((d.p as Dictionary).get(n, 0.0)) - base) / maxf(8.0, 100.0 - base), 0.0, 1.0) * float(MERCADO[n])
		all += float(MERCADO[n])
	d.m = snappedf(won / all, 0.0001)


## Um país que muda de degrau vira notícia, no máximo uma a cada três semanas. O degrau só vale com folga, para não ir e voltar.
static func _noticia(w: GameWorld, d: Dictionary) -> void:
	if w.week - int(d.n) < 3:
		return
	var best := ""
	var most := 0.0
	var now := 0
	for n: String in d.p:
		var was := int((d.lv as Dictionary).get(n, 0))
		var v := float(d.p[n])
		var to := maxi(was, degrau(v - 2.0))
		if to == was:
			to = mini(was, degrau(v + 2.0))
		if to == was:
			continue
		var size := cultura(n) + float(MERCADO.get(n, 0.0)) * 0.1
		if cultura(n) < 0.5 and not MERCADO.has(n):
			d.lv[n] = to
		elif size > most:
			most = size
			best = n
			now = to
	if best == "":
		return
	var old := int((d.lv as Dictionary).get(best, 0))
	d.lv[best] = now
	d.n = w.week
	var said: String
	if now > old:
		said = [I18n.t("%s: os primeiros fãs da liga apareceram."), I18n.t("%s: os primeiros fãs da liga apareceram."), I18n.t("%s: o público passou a acompanhar as noites da liga."), I18n.t("%s: a liga virou assunto na rua."), I18n.t("%s: o país para quando tem luta da liga.")][now]
	else:
		said = I18n.t("%s: o interesse pela liga esfriou.")
	var why := motivo(w, best)
	w.add_news("organizacao", said % nome(best) + (" " + why if why != "" else ""), [], now > old and now >= 3)


# --- O que isso muda ------------------------------------------------------------------------------

## Na procura por ingresso (Venue.crowd_factors): [motivo, fração], ou [].
static func procura(w: GameWorld, nation: String) -> Array:
	var d := _ler(w)
	if d.is_empty() or nation == "":
		return []
	var k := clampf((valor(w, nation) - float(d.r)) / 260.0, -0.14, 0.14)
	if absf(k) < 0.02:
		return []
	return [I18n.t("A liga é forte neste país") if k > 0.0 else I18n.t("A liga é pouco conhecida neste país"), k]


## O público que a liga ganhou desde a abertura, além do prestígio: pesa no pay-per-view, na TV e no patrocínio.
static func forca(w: GameWorld) -> float:
	var d := _ler(w)
	return 1.0 if d.is_empty() else clampf(1.0 + (float(d.m) - float(d.m0)) * 0.28, 0.93, 1.1)


## Lutar em casa, diante de um país que gosta da liga, convence o atleta (Org.acceptance).
static func em_casa(w: GameWorld, f: Fighter, ev: FightEvent) -> float:
	if ev == null or pais(f.nation) != pais(ev.nation):
		return 0.0
	return 0.06 * clampf(valor(w, f.nation) / 70.0, 0.0, 1.0)


## De onde vem parte da safra: onde a liga criou hábito, os jovens começam a treinar (Development). "" deixa o sorteio do mundo.
static func berco(w: GameWorld) -> String:
	var d := _ler(w)
	if d.is_empty():
		return ""
	var lands: Array = []
	var ws: Array = []
	var sum := 0.0
	for n: String in d.h:
		var k := float(d.h[n]) - 4.0
		if k > 0.0 and DataDB.fight_nations().has(n):
			lands.append(n)
			ws.append(k)
			sum += k
	if lands.is_empty() or w.rng.randf() > minf(0.12, sum / 150.0):
		return ""
	return lands[maxi(0, RngUtil.weighted_index(w.rng, ws))]


# --- O que se lê ----------------------------------------------------------------------------------

static func degrau(v: float) -> int:
	var out := 0
	for line: float in DEGRAUS:
		out += int(v >= line)
	return out


static func palavra(v: float) -> String:
	return [I18n.t("Desconhecida"), I18n.t("De nicho"), I18n.t("Conhecida"), I18n.t("Muito popular"), I18n.t("Paixão")][degrau(v)]


static func frase(v: float) -> String:
	return [I18n.t("Quase ninguém aqui sabe que a liga existe."), I18n.t("Só quem é fã de luta acompanha a liga."), I18n.t("A liga já tem público aqui."),
		I18n.t("A liga é assunto na rua."), I18n.t("O país para quando tem luta.")][degrau(v)]


## Por que o país está assim agora. "" quando não há nada recente.
static func motivo(w: GameWorld, nation: String) -> String:
	var y: Array = (_ler(w).get("y", {}) as Dictionary).get(pais(nation), [])
	if y.is_empty() or w.week - int(y[0]) > ASSUNTO:
		return ""
	var f := w.fighter(int(y[2]))
	match String(y[1]):
		"noite":
			return I18n.t("%s ainda fala da última noite da liga.") % Atlas.nome(String(y[3]))
		"morna":
			return I18n.t("%s não gostou da última noite da liga.") % Atlas.nome(String(y[3]))
	if f == null:
		return ""
	match String(y[1]):
		"cinturao":
			return I18n.t("%s venceu valendo o cinturão.") % f.short_name()
		"derrota":
			return I18n.t("%s perdeu valendo o cinturão.") % f.short_name()
		"principal":
			return I18n.t("%s venceu a luta principal.") % f.short_name()
	return ""


## O porquê numa frase, sempre: o que aconteceu há pouco ou quem de lá segura o público. `stars`: os atletas de lá no elenco.
static func porque(w: GameWorld, nation: String, stars: Array) -> String:
	var said := motivo(w, nation)
	if said != "":
		return said
	if stars.is_empty():
		return I18n.t("A cidade da liga fica aqui.") if pais(w.user_team().nation) == nation else I18n.t("Falta um nome daqui no elenco.")
	var f: Fighter = stars[0]
	if f.popularity >= 45.0:
		return I18n.t("%s é quem puxa o público.") % f.short_name()
	return I18n.t("%s ainda não é um nome conhecido.") % f.short_name()


## O país que mais cresceu ou, sem novidade, o mais forte fora da sede: [país, subiu].
static func destaque(w: GameWorld) -> Array:
	var d := _ler(w)
	if d.is_empty():
		return []
	var up := ""
	var gain := 2.0
	var top := ""
	var home := pais(w.user_team().nation)
	for n: String in d.p:
		if n == home:
			continue
		var y: Array = (d.y as Dictionary).get(n, [])
		var k := float((d.h as Dictionary).get(n, 0.0))
		if not y.is_empty() and w.week - int(y[0]) <= 8 and String(y[1]) in ["noite", "cinturao"] and k > gain:
			gain = k
			up = n
		if top == "" or float(d.p[n]) > float(d.p[top]):
			top = n
	return [up, true] if up != "" else [top, false]

extends RefCounted
## Quem o jogador conhece. O Combate só escreve sobre essas pessoas: a equipe (ou o próprio atleta),
## quem vai lutar ou acabou de lutar contra ela, os rivais, os vizinhos de ranking, quem já treinou na
## academia, quem o jogador segue e os donos do cinturão. Para o presidente, os campeões, os nomes
## dos cartazes dele, quem cobrou alguma coisa e quem foi embora.
##
## `of(w)` devolve {id: {"r": motivo, "w": peso, "m": id do atleta da equipe que liga os dois, ou -1}}.
## O motivo aparece na tela (`tag`): o jogador sabe por que aquela matéria está ali.

const WEIGHT := {"casa": 100.0, "proximo": 80.0, "rival": 62.0, "cobranca": 60.0, "cartaz": 60.0, "antigo": 58.0,
	"seguido": 56.0, "passado": 50.0, "cinturao": 44.0, "vizinho": 34.0, "topo": 30.0}
## Semanas em que o adversário de ontem ainda é assunto.
const PAST_WEEKS := 40
## Calor a partir do qual o rival entra na conta (abaixo disso é faísca).
const HEAT := 15.0
## Até onde no ranking os vizinhos interessam, e quantas posições para cada lado.
const NEAR_RANK := 30
const NEAR := 3


static func of(w: GameWorld) -> Dictionary:
	var out := {}
	if w.is_president():
		_office(w, out)
	else:
		_gym(w, out)
	for id: Variant in w.followed:
		_add(out, int(id), "seguido")
	for div: String in w.champions:
		_add(out, int(w.champions[div]), "cinturao")
	for id: int in out.keys():
		if w.fighter(id) == null:
			out.erase(id)
	return out


static func _add(out: Dictionary, id: int, why: String, mine: int = -1, extra: float = 0.0) -> void:
	if id < 0:
		return
	var weight := float(WEIGHT[why]) + extra
	if out.has(id) and float(out[id].w) >= weight:
		return
	out[id] = {"r": why, "w": weight, "m": mine}


static func _gym(w: GameWorld, out: Dictionary) -> void:
	for f: Fighter in w.user_fighters():
		_add(out, f.id, "casa", f.id)
		var b := w.bout(f.bout_id)
		if b != null and b.status == "marcada":
			_add(out, b.other(f.id), "proximo", f.id)
		for i in range(f.history.size() - 1, maxi(-1, f.history.size() - 4), -1):
			var h: Dictionary = f.history[i]
			if w.week - int(h.get("week", -999)) <= PAST_WEEKS:
				_add(out, int(h.get("opp", -1)), "passado", f.id)
		_rivals(w, f, out)
		var r := w.rank_of(f)
		if r < 0 or r > NEAR_RANK:
			continue
		_add(out, int(w.champions.get(f.division, -1)), "cinturao", f.id, 10.0 if r <= 10 else 4.0)
		var lst: Array = w.rankings.get(f.division, [])
		for i in range(maxi(0, r - 1 - NEAR), mini(lst.size(), r + NEAR)):
			if int(lst[i]) != f.id:
				_add(out, int(lst[i]), "vizinho", f.id)
	if w.user_team_id >= 0:
		for it: Array in Alumni.of_team(w, w.user_team_id).slice(0, 12):
			_add(out, (it[0] as Fighter).id, "antigo")


static func _rivals(w: GameWorld, f: Fighter, out: Dictionary) -> void:
	for it: Array in Rivalry.of(w, f, HEAT):
		_add(out, (it[0] as Fighter).id, "rival", f.id, minf(18.0, float(it[1].get("heat", 0.0)) * 0.2))


static func _office(w: GameWorld, out: Dictionary) -> void:
	for ev: FightEvent in w.events.values():
		if ev.tier != 2 or ev.week < w.week - 1 or ev.week > w.week + 10:
			continue
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b != null and (b.main_event or b.title or b.interim):
				_add(out, b.a, "cartaz")
				_add(out, b.b, "cartaz")
	for q: Dictionary in w.site.get("queixas", []):
		_add(out, int(q.f), "cobranca")
	for d: Dictionary in w.decisions:
		if String(d.k) == "pedido":
			_add(out, int(d.f), "cobranca")
	for m: Dictionary in Promotions.movements(w).slice(0, 24):
		if String(m.kind) == "saida" and w.week - int(m.week) <= 12:
			_add(out, int(m.id), "antigo")
	for div: String in w.rankings:
		var lst: Array = w.rankings[div]
		for i in mini(3, lst.size()):
			_add(out, int(lst[i]), "topo")


## O motivo mais forte entre as pessoas da matéria, com o id de quem trouxe a ligação.
static func best(circle: Dictionary, ids: Array) -> Dictionary:
	var top := {}
	for id: Variant in ids:
		var it: Dictionary = circle.get(int(id), {})
		if not it.is_empty() and (top.is_empty() or float(it.w) > float(top.w)):
			top = it.duplicate()
			top["f"] = int(id)
	return top


static func knows(circle: Dictionary, id: int) -> bool:
	return circle.has(id)


## O porquê em poucas palavras, para a etiqueta da matéria.
static func tag(w: GameWorld, why: Dictionary) -> String:
	var mine := w.fighter(int(why.get("m", -1)))
	var who := mine.short_name() if mine != null else ""
	match String(why.get("r", "")):
		"casa":
			return I18n.t("Você") if w.role == "atleta" else I18n.t("Sua equipe")
		"proximo":
			return I18n.t("Seu próximo rival") if w.role == "atleta" else (I18n.t("Próximo rival de %s") % who if who != "" else "")
		"rival":
			return I18n.t("Seu rival") if w.role == "atleta" else (I18n.t("Rival de %s") % who if who != "" else "")
		"passado":
			return I18n.t("Lutou com você") if w.role == "atleta" else (I18n.t("Lutou com %s") % who if who != "" else "")
		"vizinho":
			return I18n.t("Seu vizinho de ranking") if w.role == "atleta" else (I18n.t("Perto de %s no ranking") % who if who != "" else "")
		"antigo":
			return I18n.t("Saiu da sua liga") if w.is_president() else I18n.t("Já foi da sua academia")
		"seguido":
			return I18n.t("Você segue")
		"cinturao":
			return I18n.t("Cinturão")
		"cartaz":
			return I18n.t("Seu cartaz")
		"cobranca":
			return I18n.t("Cobrou você")
		"topo":
			return I18n.t("Topo do ranking")
	return ""

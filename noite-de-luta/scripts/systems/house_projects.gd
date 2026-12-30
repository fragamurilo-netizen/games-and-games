extends RefCounted
## Um projeto ativo por vez. O apoio já é salvo com a carreira e reiniciado ao
## trocar de cargo. Não usamos RNG nem reabrimos vendas, cards ou resultados.
const LENGTH := 8
const REVIEW := 4
const EXTRA := 2
const ARCHIVE := 6
const OFFERS := {
	"base": {
		"name": "Base", "unit": "promessas", "goal": 2, "cost": 9000, "return": 14500, "support": 2, "risk": 2, "rep": 1,
		"rule": "Contrate 2 novos atletas e mantenha os dois na equipe até o fim do projeto. No último dia, cada um precisa ter no máximo 23 anos.",
		"bonus": "As duas promessas de maior nível ganham moral.",
	},
	"preparo": {
		"name": "Preparo", "unit": "semanas em forma", "goal": 6, "cost": 6500, "return": 4000, "support": 2, "risk": 1, "rep": 1,
		"rule": "Feche 6 semanas com pelo menos 93 de condição e liberação médica e disciplinar. A equipe de recuperação soma até 2 de condição por semana livre.",
		"bonus": "Melhora o moral do atleta.",
	},
	"vitrine": {
		"name": "Vitrine", "unit": "vitória", "goal": 1, "cost": 11000, "return": 24000, "support": 3, "risk": 2, "rep": 2,
		"rule": "Vença uma luta com o atleta dentro do peso. Escolha a proposta e ajuste o treino para chegar bem à balança.",
		"bonus": "O atleta ganha até 4 de popularidade.",
	},
	"revelacao": {
		"name": "Revelações", "unit": "novos nomes", "goal": 4, "cost": 180000, "return": 290000, "support": 3, "risk": 1, "rep": 1,
		"rule": "Ponha 4 atletas diferentes da categoria para lutar na sua liga. Só contam os que baterem o peso e estiverem fora do top 10 e sem o cinturão no início do projeto.",
		"bonus": "Os 4 primeiros ganham até 2 de popularidade cada.",
	},
	"destaque": {
		"name": "Casa cheia", "unit": "eventos", "goal": 2, "cost": 360000, "return": 670000, "support": 4, "risk": 3, "rep": 2,
		"rule": "Realize 2 eventos com uma luta da categoria no card principal e pelo menos 70% de ocupação em cada um. Ajuste a sede e os ingressos antes da venda.",
		"bonus": "Só vale uma luta por noite.",
	},
}


static func modes(w: GameWorld) -> Array:
	if w.is_president():
		return ["revelacao", "destaque"]
	return ["preparo", "vitrine", "base"] if w.role == "empresario" else []


static func targets(w: GameWorld) -> Dictionary:
	var out := {}
	if w.is_president():
		for d: Dictionary in Promotions.divisions(w):
			out[d.id] = Matchmaker.division_short(d.id)
	elif w.role == "empresario":
		for f: Fighter in w.user_fighters():
			out[str(f.id)] = f.display_name()
	return out


static func active(w: GameWorld) -> Dictionary:
	return w.support.get("project", {})


static func history(w: GameWorld) -> Array:
	return w.support.get("projects_past", [])


static func title(p: Dictionary) -> String:
	return I18n.t(OFFERS[p.mode].name)


static func review_open(p: Dictionary) -> bool:
	return not p.is_empty() and p.review == "" and p.log.size() >= REVIEW and p.log.size() < int(p.duration) and int(p.score) < int(OFFERS[p.mode].goal) and not p.has("result")


static func extra_cost(p: Dictionary) -> int:
	return roundi(float(OFFERS[p.mode].cost) * 0.4)


static func refund(p: Dictionary) -> int:
	return roundi(float(OFFERS[p.mode].cost) * 0.25)


static func seeded(w: GameWorld, division: String) -> Array:
	var ids := [str(int(w.champions.get(division, -1)))]
	for fid in (w.rankings.get(division, []) as Array).slice(0, 10):
		ids.append(str(int(fid)))
	return ids


static func start(w: GameWorld, mode: String, target: String) -> bool:
	if not active(w).is_empty() or mode not in modes(w):
		return false
	var people := targets(w)
	var t := w.user_team()
	var cost := int(OFFERS[mode].cost)
	if mode == "base":
		people = {"team": t.name} if t != null else {}
	if not people.has(target) or t == null or t.balance < cost:
		return false
	Season.ensure(w)
	var p := {"mode": mode, "target": target, "label": people[target], "start": w.week, "duration": LENGTH,
		"expense": cost, "score": 0, "review": "", "log": [], "seen": [], "excluded": [], "played": []}
	# Congela o corte antes da primeira luta. IDs em texto sobrevivem ao JSON.
	if mode == "base":
		p.excluded = targets(w).keys()
	if mode == "revelacao":
		p.excluded = seeded(w, target)
	# Não vender ao patrocinador uma vitória ou uma noite já realizada.
	for ev: FightEvent in Calendar.events_in_week(w, w.week):
		if ev.closed:
			p.played.append("e" + str(ev.id))
		for bid in ev.bouts:
			var b := w.bout(int(bid))
			if b != null and b.status == "feita":
				p.played.append(str(b.id))
	w.support["project"] = p
	t.add_money(w.week, I18n.t("Projeto · %s") % title(p), -cost)
	return true


static func review(w: GameWorld, choice: String) -> bool:
	var p := active(w)
	if not review_open(p) or choice not in ["extra", "keep", "stop"]:
		return false
	var t := w.user_team()
	if choice == "extra":
		var cost := extra_cost(p)
		if t.balance < cost:
			return false
		t.add_money(w.week, I18n.t("Prorrogação · %s") % title(p), -cost)
		p.expense = int(p.expense) + cost
		p.duration = LENGTH + EXTRA
	p.review = choice
	p.review_week = w.week
	if choice == "stop":
		_finish(w, p, "stop")
	return true


## Executada após a recuperação, os contratos e o fechamento das noites.
static func week(w: GameWorld, events: Array) -> void:
	if not w.support.has("project"):
		return
	var p := active(w)
	if p.is_empty() or int(p.start) + p.log.size() != w.week:
		return
	var before := int(p.score)
	var goal := int(OFFERS[p.mode].goal)
	var notes: Array[String] = []
	if p.mode == "base":
		var ids := recruits(w, p)
		for id in ids:
			notes.append(w.fighter(int(id)).short_name())
		p.seen = ids
		p.score = ids.size()
		if ids.is_empty():
			notes.append(I18n.t("Sem novos atletas até 23 anos"))
	elif not w.is_president():
		var f := w.fighter(int(p.target))
		if not w.is_user_fighter(f) or f.retired:
			p.log.append([w.week, 0, I18n.t("Atleta fora da equipe")])
			_finish(w, p, "left")
			return
		if p.mode == "preparo":
			_recovery(p, f, notes)
	if p.mode not in ["preparo", "base"] and before < goal:
		for ev: FightEvent in events:
			_event(w, p, ev, notes)
			if int(p.score) >= goal:
				break
	if notes.is_empty():
		notes.append(I18n.t("Meta alcançada") if before >= goal else I18n.t("Nenhuma luta válida"))
	p.log.append([w.week, int(p.score) - before, " · ".join(notes)])
	if p.log.size() >= int(p.duration):
		_finish(w, p, "won" if int(p.score) >= goal else "lost")
	elif p.log.size() == REVIEW and review_open(p):
		w.add_news("meta", I18n.t("%s · %s. Revise o projeto no Início. Você pode ampliar o prazo ou recuperar parte do investimento.") % [title(p), p.label], [], true)


static func recruits(w: GameWorld, p: Dictionary) -> Array:
	var ids := []
	for f: Fighter in w.user_fighters():
		if str(f.id) not in p.excluded and f.age(w.year(), w.month()) <= 23:
			ids.append(str(f.id))
			if ids.size() == int(OFFERS.base.goal):
				break
	return ids


static func _recovery(p: Dictionary, f: Fighter, notes: Array[String]) -> void:
	if not f.injury.is_empty():
		notes.append(I18n.t("Lesão em tratamento"))
	elif f.suspension > 0 or int(f.dope.get("left", 0)) > 0:
		notes.append(I18n.t("Suspensão em vigor"))
	else:
		f.condition = minf(100.0, f.condition + 2.0)
		notes.append(I18n.t("Condição %d / 100") % floori(f.condition))
		if f.condition >= 93.0 and int(p.score) < int(OFFERS.preparo.goal):
			p.score = int(p.score) + 1


static func _missed(b: Bout, fid: int) -> bool:
	for v in b.result.get("missed_weight", b.weigh.get("missed", [])):
		if int(v) == fid:
			return true
	return false


static func _event(w: GameWorld, p: Dictionary, ev: FightEvent, notes: Array[String]) -> void:
	if w.is_president() and (ev.tier != 2 or not ev.done or not ev.closed or "e" + str(ev.id) in p.played):
		return
	var prelim := false
	for bid in ev.bouts:
		var b := w.bout(int(bid))
		if b == null or b.status != "feita" or str(b.id) in p.played or b.result.get("method", "SR") == "SR":
			continue
		if p.mode == "vitrine":
			var fid := int(p.target)
			if not b.has(fid):
				continue
			if _missed(b, fid):
				notes.append(I18n.t("Acima do peso"))
			elif int(b.result.get("winner", -1)) == fid:
				notes.append(I18n.t("Vitória · %s") % ev.name)
				p.score = 1
			else:
				notes.append(I18n.t("Sem vitória · %s") % ev.name)
			return
		if b.lg != "" or b.division != p.target:
			continue
		if p.mode == "destaque":
			if Card.slot(w, ev, b) == "prelim":
				prelim = true
				continue
			var cap := int(ev.report.get("capacity", 0))
			var crowd := int(ev.report.get("crowd", 0))
			var fill := floori(100.0 * crowd / maxi(1, cap))
			notes.append(I18n.t("%s · %d%% de ocupação") % [ev.name, fill])
			if cap > 0 and fill >= 70 and int(p.score) < int(OFFERS.destaque.goal):
				p.score = int(p.score) + 1
			return
		for fid: int in [b.a, b.b]:
			if str(fid) in p.excluded or str(fid) in p.seen or _missed(b, fid):
				continue
			var f := w.fighter(fid)
			if f == null:
				continue
			p.seen.append(str(fid))
			notes.append(f.short_name())
			p.score = p.seen.size()
			if int(p.score) >= int(OFFERS.revelacao.goal):
				return
	if prelim:
		notes.append(I18n.t("Só nas preliminares"))


static func result_text(p: Dictionary) -> String:
	return I18n.t({"won":"Meta alcançada", "lost":"Meta não atingida", "left":"Atleta saiu", "stop":"Encerrado na revisão"}[p.result])


static func _finish(w: GameWorld, p: Dictionary, result: String) -> void:
	var t := w.user_team()
	var offer: Dictionary = OFFERS[p.mode]
	var won := result == "won"
	var income := int(offer["return"]) if won else (refund(p) if result == "stop" else 0)
	var support := int(offer.support) if won else (0 if result == "stop" else -int(offer.risk))
	var label := I18n.t("Projeto · %s") % title(p)
	if income > 0:
		t.add_money(w.week, label, income)
	var old_rep := t.reputation
	var old_support := float(w.support.v)
	Season.nudge(w, support, label)
	if won:
		t.reputation = minf(100.0, t.reputation + float(offer.rep))
		if p.mode == "preparo":
			Morale.bump(w, w.fighter(int(p.target)), 6, label)
		elif p.mode == "base":
			for id in p.seen:
				Morale.bump(w, w.fighter(int(id)), 5, label)
		elif p.mode == "vitrine":
			var f := w.fighter(int(p.target))
			f.popularity = minf(100.0, f.popularity + 4.0)
		elif p.mode == "revelacao":
			for id in p.seen:
				var f := w.fighter(int(id))
				if f != null:
					f.popularity = minf(100.0, f.popularity + 2.0)
	p.merge({"result": result, "end": w.week, "income": income, "rep": t.reputation - old_rep, "support": float(w.support.v) - old_support})
	var archive := history(w)
	archive.push_front(p)
	w.support["projects_past"] = archive.slice(0, ARCHIVE)
	w.support.erase("project")
	w.add_news("meta", I18n.t("%s · %s. %s. Saldo do projeto de %s.") % [label, p.label, result_text(p), Fmt.money(income - int(p.expense))], [], true)

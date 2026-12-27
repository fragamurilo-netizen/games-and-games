extends RefCounted

const D = preload("res://scripts/reality/sim/defs.gd")
static var _config := {}


static func config() -> Dictionary:
	if _config.is_empty(): _config = D.read("producao.json")
	return _config


static func allowed(s: RefCounted) -> bool:
	return not s.finished and s.player < 0 and s.cfg.get("modo", "") in ["diretor", "sandbox"]


static func cash(s: RefCounted) -> int:
	if s.cfg.get("modo") == "sandbox": return 99999
	var revenue := 0.0
	for rating: float in s.audience.ratings: revenue += rating * 1.2
	return int(s.flags.get("caixa", 600)) + int(revenue)


static func spend(s: RefCounted, price: int) -> bool:
	if not allowed(s) or s.cer.active or price > cash(s): return false
	s.flags["caixa"] = int(s.flags.get("caixa", 600)) - price
	return true


static func sign_contract(s: RefCounted, index: int) -> bool:
	var deals: Array = config()["contratos"]
	if index < 0 or index >= deals.size() or s.flags.has("contrato") or not allowed(s): return false
	if cash(s) < deals[index]["multa"]: return false
	s.flags["contrato"] = index
	return true


static func settle(s: RefCounted, aired: Array) -> void:
	if not s.flags.has("contrato"): return
	var deal: Dictionary = config()["contratos"][s.flags["contrato"]]
	var count := aired.filter(func(e: Dictionary) -> bool: return e["tipo"] in deal["tipos"]).size()
	var value := int(deal["paga"]) if count >= deal["meta"] else -int(deal["multa"])
	s.flags["caixa"] = int(s.flags.get("caixa", 600)) + value
	s.flags["balanco"] = {"dia": s.day(), "nome": deal["nome"], "cenas": count, "valor": value}
	s.flags.erase("contrato")


static func pin(s: RefCounted, id: int) -> bool:
	if not allowed(s): return false
	var picks: Array = s.flags.get("destaques", [])
	if picks.has(id):
		picks.erase(id)
	elif picks.size() < 3 and s._day_evs.any(func(e: Dictionary) -> bool: return e["id"] == id and not e.d.get("reservado", false)):
		picks.append(id)
	else: return false
	s.flags["destaques"] = picks
	return true


static func select_episode(s: RefCounted, ranked: Array) -> Array:
	var selected := []
	for id: int in s.flags.get("destaques", []):
		for e: Dictionary in ranked:
			if e["id"] == id and not e in selected:
				selected.append(e)
				break
	s.flags.erase("destaques")
	var pairs := {}
	var kinds := {}
	for e: Dictionary in selected + ranked:
		if selected.size() >= 14: break
		var k := "%s%s" % [e["tipo"], e["quem"].slice(0, 2)]
		var n := int(kinds.get(e["tipo"], 0))
		if pairs.has(k) or n >= 4: continue
		pairs[k] = true
		kinds[e["tipo"]] = n + 1
		if not e in selected: selected.append(e)
	return selected


static func advance_slot(s: RefCounted, event: Dictionary, minutes: int) -> bool:
	if not allowed(s) or s.cer.active or event["etapa"] in ["final", "fim_festa"]: return false
	var i: int = s.agenda.find(event)
	if i < 0: return false
	var t := float(event["abs"]) + minutes
	var previous: float = float(s.agenda[i - 1]["abs"]) if i > 0 else s.now
	if t < maxf(s.now, previous) + 40.0: return false
	if i + 1 < s.agenda.size() and t > s.agenda[i + 1]["abs"] - 40.0: return false
	event["abs"] = t
	s._next_vote()
	s._heat()
	return true


static func commission(s: RefCounted, source: Dictionary, title: String, difficulty: float, skill: String, use: String) -> bool:
	if not use in source["uso"] or skill not in D.SKILLS or title.strip_edges() == "": return false
	if s.flags.has("prova_" + use) or not s.agenda.any(func(e: Dictionary) -> bool: return e["etapa"] == use): return false
	if not spend(s, 35): return false
	var d := source.duplicate(true)
	d["nome"] = title.strip_edges().left(38)
	d["dificuldade"] = clampf(difficulty, 0.1, 1.0)
	d["pesos"][skill] = float(d["pesos"].get(skill, 0.0)) + 1.2
	d["origem"] = source["nome"]
	s.flags["prova_" + use] = d
	return true


static func eligible(s: RefCounted) -> Array:
	if not allowed(s) or s.flags.has("repescagem") or s.cer.active or not s.nominated.is_empty(): return []
	if not s.agenda.any(func(a: Dictionary) -> bool: return a["etapa"] == "paredao" and a["k"] >= 0 and s.plan[a["k"]] < 2): return []
	return s.cast.filter(func(p: RefCounted) -> bool: return p.status == "eliminado").map(func(p: RefCounted) -> int: return p.id)


static func return_vote(s: RefCounted) -> int:
	var options := eligible(s)
	if options.size() < 2 or not spend(s, 120): return -1
	var votes: Dictionary = s.audience.vote_win(options)
	var winner := int(options[0])
	for id: int in options:
		if votes[id] > votes[winner]: winner = id
	for e: Dictionary in s.agenda:
		if e["etapa"] == "paredao" and e["k"] >= 0 and s.plan[e["k"]] < 2:
			s.plan[e["k"]] += 1
			break
	s.flags["repescagem"] = {"id": winner, "dia": s.day(), "pct": votes}
	s.out_order = s.out_order.filter(func(o: Dictionary) -> bool: return o["id"] != winner)
	var p: RefCounted = s.cast[winner]
	p.out_day = -1
	p.promises.clear()
	p.vote_target = -1
	p.goals.clear()
	p.belief_vote.clear()
	p.trip = {}
	p.act = {}
	p.needs.fill(0.85)
	s.cer.come_back({"id": winner, "repescagem": true})
	return winner


static func edit_cast(s: RefCounted, id: int, changes: Dictionary) -> bool:
	if not allowed(s) or s.cfg["modo"] != "sandbox" or id < 0 or id >= s.cast.size(): return false
	var p: RefCounted = s.cast[id]
	for group: String in changes:
		if group not in ["traits", "skills"] or not changes[group] is Dictionary: return false
		for key: String in changes[group]:
			if not p.get(group).has(key) or not is_finite(float(changes[group][key])): return false
	for group: String in changes:
		for key: String in changes[group]:
			p.get(group)[key] = clampf(float(changes[group][key]), 0, 1)
	p.refresh_traits()
	p.refresh_baseline()
	p.recent.erase(-12)
	return true

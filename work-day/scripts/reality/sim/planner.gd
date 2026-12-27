extends RefCounted

const D = preload("res://scripts/reality/sim/defs.gd")
var priorities: Array = ["seletor"] + D.read("prioridades.json")
var actions: Array = D.read("planos.json")


func facts(p: RefCounted, other: int, now: float, election: bool) -> Dictionary:
	var r: PackedFloat32Array = p.rel[other]
	var f := {}
	if r[D.AFIN] > 0.16 or p.talked.get(other, 0.0) >= 25.0: f["vinculo"] = true
	if r[D.CONF] > 0.4: f["confianca"] = true
	if r[D.RESS] > 0.24 and r[D.CONFL] > 0.18: f["atrito"] = true
	else: f["paz"] = true
	if p.memv.has(other): f["suspeita"] = true
	if p.belief_vote.has(other): f["leitura"] = true
	for id: String in ["sondar", "falar_estrategia"]:
		if now - float(p.recent.get(int(D.db().inter_by[id]["ix"]) * 64 + other, -9999)) < 1800:
			f["leitura"] = true
	if election and p.vote_target >= 0 and p.vote_target != other:
		f["eleicao"] = true
		if p.belief_vote.get(other, -1) == p.vote_target: f["voto"] = true
	return f


func solve(p: RefCounted, other: int, goal: String, now: float, election: bool) -> Array:
	var start := facts(p, other, now, election)
	if start.has(goal) or goal == "voto" and not start.has("eleicao"): return []
	var costs := {}
	var plans := {}
	for key: String in start:
		costs[key] = 0.0
		plans[key] = []
	var risk: float = (1.0 - p.t("risco")) * 0.8 + p.emo[2] * 0.5 + p.t("medo_rejeicao") * 0.35
	if p.bio.get("motivo_id") in ["familia", "tratamento", "divida"]: risk += 0.32
	if p.bio.get("motivo_id") in ["fama", "aventura"]: risk *= 0.6
	for depth in 5:
		var changed := false
		for a: Dictionary in actions:
			var effect: String = a["efeito"]
			if start.has(effect): continue
			var id: String = a["id"]
			var path: Array = []
			var cost: float = float(a["custo"]) + risk * float(a["risco"]) - p.t(a["traco"]) * 0.55
			var ago := now - float(p.recent.get(int(D.db().inter_by[id]["ix"]) * 64 + other, -9999))
			cost += 1.3 * exp(-maxf(0.0, ago) / 480.0)
			for key: String in a["pre"]:
				if not costs.has(key):
					cost = INF
					break
				cost += float(costs[key])
				for step: String in plans[key]:
					if not path.has(step): path.append(step)
			if cost >= costs.get(effect, INF): continue
			costs[effect] = cost
			path.append(id)
			plans[effect] = path
			changed = true
		if not changed: break
	return plans.get(goal, [])


func revise(p: RefCounted, season: RefCounted) -> void:
	var kept := []
	for g: Dictionary in p.goals:
		var o := int(g["alvo"])
		var kind: String = g["tipo"]
		if o >= 0 and not season.cast[o].in_house(): continue
		if kind == "romance" and season.now < season.cast[o].limits.get(p.id, -1.0): continue
		if kind == "alianca" and p.ally >= 0: continue
		if kind in ["alianca", "voto", "esclarecer"]:
			var path := solve(p, o, kind, season.now, season.can_vote(p))
			if path.is_empty(): continue
			g["plano"] = path
			g["inter"] = path[0]
		kept.append(g)
	p.goals = kept


func react(p: RefCounted, s: RefCounted, node: Array) -> bool:
	match node[0]:
		"seletor":
			for i in range(1, node.size()):
				if react(p, s, node[i]): return true
		"sequencia":
			for i in range(1, node.size()):
				if not react(p, s, node[i]): return false
			return true
		"abaixo": return p.needs[D.db().nix[node[1]]] < node[2]
		"acima": return p.emo[D.db().eix[node[1]]] > node[2]
		"agir":
			var a: Dictionary = D.db().ativ_by[node[1]]
			if s.minute() < a["hora"][0] or s.minute() > a["hora"][1]: return false
			if node[1] == "confessionario" and s.now - p.recent.get(-1, -99999.0) < 1440.0: return false
			var slot: int = s._slot_for(p, a["tag"])
			if slot < 0: return false
			s.do_activity(p, a["id"], slot)
			return true
	return false

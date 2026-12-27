extends RefCounted
const Lineup = preload("res://scripts/reality/sim/lineup.gd")
## Cerimônias da edição em etapas: prova do líder, escudo, paredão, eliminação, festa, roda, surpresas e final.
## Cada etapa pode parar para o jogador responder. `steps` conta o que aconteceu, para a tela encenar.

const Defs = preload("res://scripts/reality/sim/defs.gd")
const TRIAL := "res://scripts/reality/trials/trial_sim.gd"
const LABELS := [["figurante", "quem está de figurante"], ["falso", "a pessoa mais falsa"], ["aliado", "em quem você confia"], ["perigo", "quem é o maior perigo"], ["fogo", "quem adora botar fogo"], ["podio", "quem você leva para a final"]]

var _season: WeakRef
var s: RefCounted:
	get: return _season.get_ref()
var rng: RandomNumberGenerator
var active := false
var next := 0.0
var kind := ""
var stage := 0
var k := -1
var v: Dictionary = {}           # rascunho da cerimônia
var steps: Array = []
static var _trial: Script = null


func setup(season: RefCounted) -> void:
	_season = weakref(season)
	rng = s.rng


func to_dict() -> Dictionary:
	return {"active": active, "next": next, "kind": kind, "stage": stage, "k": k, "v": v, "steps": steps}


func from_dict(d: Dictionary) -> void:
	active = d["active"]
	next = float(d["next"])
	kind = d["kind"]
	stage = int(d["stage"])
	k = int(d["k"])
	v = d["v"]
	steps = d["steps"]


func say(tipo: String, quem: Array, d := {}) -> void:
	steps.append({"tipo": tipo, "quem": quem, "d": d})


func n(i: int) -> String:
	return s.cast[i].apelido


func human(i: int) -> bool:
	return i >= 0 and i == s.player and not s.cast[i].auto and s.cast[i].in_house()


func begin(a: Dictionary) -> void:
	kind = a["etapa"]
	k = int(a["k"])
	stage = 0
	v = {}
	steps = []
	if s.inside.size() < 2:
		return
	if kind == "festa":
		_party()
		return
	if kind == "fim_festa":
		Lineup.close(s)
		s.party = ""
		s.ceremony.emit("fim_festa", [])
		return
	if kind == "banquete":
		_banquet()
		return
	active = true
	next = s.now
	gather("R" if kind in ["lider", "imunidade"] else "S")


func gather(room: String) -> void:
	## Junta a casa: acorda, encerra conversas e acomoda todo mundo.
	for c: int in s.convs.keys():
		s.social.finish(s.convs[c])
	var tag := "prova" if room == "R" else "sentar"
	for o: int in s.inside:
		var p: RefCounted = s.cast[o]
		s._update(p)
		s._end_act(p)
		p.busy = true
		if s.party == "":
			p.outfit = "prova" if room == "R" else "casual"
			s.Routine.Presentation.review(s, p)
		var sl: int = s.space.free_slot(tag, p.loc, rng, room, 0.4)
		if sl < 0:
			sl = s.space.free_slot("conversar", p.loc, rng, room, 0.4)
		if sl >= 0:
			s._go(p, sl)
		p.act = {}


func release() -> void:
	active = false
	for o: int in s.inside:
		var p: RefCounted = s.cast[o]
		p.busy = false
		p.trip = {}
		p.next = s.now + rng.randf_range(0.5, 14.0)
	s.ceremony.emit(kind, steps)
	s._heat()


func step() -> void:
	stage += 1
	match kind:
		"lider", "imunidade": _trial_stage()
		"paredao": _nomination()
		"eliminacao": _elimination()
		"roda_verdade": _wheel()
		"dinamica": _twist()
		"final": _final()
		_: release()
	if active and s.prompt.is_empty() and next <= s.now:
		next = s.now + 8.0


func reply(pr: Dictionary, val: Variant) -> void:
	v["r_" + str(pr["tipo"])] = val
	stage -= 1          # repete a etapa, agora com a resposta
	next = s.now


func _ask(tipo: String, texto: String, ops: Array, extra := {}) -> bool:
	## true se precisa esperar o jogador
	if v.has("r_" + tipo):
		return false
	s.ask(tipo, texto, ops, extra)
	return true


func _names(l: Array) -> Array:
	return l.map(func(i: int) -> Dictionary: return {"id": i, "txt": n(i)})


# ------------------------------------------------------------------ provas

func pick_trial(uso: String) -> Dictionary:
	if s.flags.has("prova_" + uso):
		var custom: Dictionary = s.flags["prova_" + uso]
		if custom["tipo"] not in ["dupla", "equipe"] or s.inside.size() >= 6:
			s.flags.erase("prova_" + uso)
			return custom
	var l: Array = Defs.db().provas.filter(func(p: Dictionary) -> bool: return uso in p["uso"] and not p["id"] in s.trials.slice(-9).map(func(t: Dictionary) -> String: return t["prova"]))
	if uso == "lider" and s.inside.size() < 6:
		l = l.filter(func(p: Dictionary) -> bool: return p["tipo"] != "equipe")
	if l.is_empty():
		return {"id": "generica", "nome": "Prova Surpresa", "tipo": "habilidade", "pesos": {"coordenacao": 0.5, "concentracao": 0.5}, "traits": {}, "emo": {}, "duracao_min": 60, "texto": "", "minigame": "reflexo", "uso": [uso]}
	return l[rng.randi() % l.size()]


func run_trial(def: Dictionary, who: Array, ps: float) -> Dictionary:
	if _trial == null and ResourceLoader.exists(TRIAL):
		_trial = load(TRIAL)
	var ps_list: Array = who.map(func(i: int) -> RefCounted: return s.cast[i])
	var r := {}
	if _trial != null and def["id"] != "generica":
		r = _trial.run(def, ps_list, rng, ps, s.player if ps >= 0.0 else -1)
	if r.is_empty() or r.get("ordem", []).is_empty():
		var sc := {}
		for p: RefCounted in ps_list:
			var x := 0.0
			for w: String in def["pesos"]:
				x += p.skills.get(w, 0.5) * float(def["pesos"][w])
			sc[p.id] = x + rng.randfn(0.0, 0.16) - p.fatigue * 0.1 - p.hang * 0.14 if not (human(p.id) and ps >= 0.0) else ps
		var od := sc.keys()
		od.sort_custom(func(a: int, b: int) -> bool: return sc[a] > sc[b])
		r = {"ordem": od, "placar": sc, "momentos": []}
	for i in r["ordem"].size():
		var p: RefCounted = s.cast[r["ordem"][i]]
		p.st["provas"] += 1
		p.needs[3] = maxf(0.05, p.needs[3] - 0.12)
		p.sweat = 0.8
		if i > 0:
			p.feel(9, 0.1 * p.t("competitividade"), "prova")
	var w: RefCounted = s.cast[r["ordem"][0]]
	w.st["vitorias"] += 1
	w.feel(17, 0.5, "vitoria")
	w.feel(7, 0.4, "vitoria")
	w.needs[10] = 1.0
	s.last_win[w.id] = s.now
	for o: int in s.inside:
		s.cast[o].belief_threat[w.id] = minf(1.0, s.cast[o].belief_threat[w.id] + 0.09)
		s.cast[o].radd(w.id, Defs.RESP, 0.015)
	s.trials.append({"dia": s.day(), "prova": def["id"], "nome": def["nome"], "uso": kind, "vence": w.id, "ordem": r["ordem"].duplicate()})
	return r


func _play(def: Dictionary, who: Array) -> bool:
	## Se o jogador compete, pede o minigame. true = esperar.
	if human(s.player) and s.player in who:
		return _ask("prova", def.get("texto", ""), [], {"def": def})
	return false


func _trial_stage() -> void:
	if stage == 1:
		var uso := "lider" if kind == "lider" else "imunidade"
		v["def"] = pick_trial(uso)
		var who: Array = s.inside.duplicate()
		if kind == "lider":
			if s.last_lider in who and who.size() > 4:
				who.erase(s.last_lider)
		else:
			who.erase(s.lider)
			who = who.filter(func(i: int) -> bool: return not i in s.immune)
			while who.size() > 10:
				who.remove_at(rng.randi() % who.size())
		if who.size() < 2:
			release()
			return
		v["who"] = who
		say("prova_abre", who, {"prova": v["def"]})
		next = s.now + _trip_max() + 6.0
		return
	if stage == 2:
		if _play(v["def"], v["who"]):
			return
		var r := run_trial(v["def"], v["who"], float(v.get("r_prova", -1.0)))
		v["venc"] = r["ordem"][0]
		var fim := float(v["def"].get("duracao_min", 60))
		say("prova", r["ordem"], {"prova": v["def"], "momentos": r["momentos"], "placar": r["placar"], "times": r.get("times", [])})
		next = s.now + fim * (0.6 if fim > 300 else 1.0)
		return
	var w: int = v["venc"]
	var p: RefCounted = s.cast[w]
	if kind == "lider":
		s.last_lider = s.lider
		s.lider = w
		s.immune.clear()
		p.st["lider"] += 1
		s.event("lider", [w], "R", 0.9, {"prova": v["def"]["nome"]}, false)
		say("lider", [w])
		if p.t("lideranca") + p.t("nec_atencao") > 1.25:
			for o: int in s.inside:
				if o != w and s.cast[o].t("orgulho") > 0.6 and rng.randf() < 0.3:
					s.cast[o].radd(w, Defs.RIVA, 0.04)
		release()
		return
	# escudo: quem ganha protege alguém e manda dois para o castigo
	var ops: Array = s.inside.filter(func(i: int) -> bool: return i != w and i != s.lider)
	if ops.is_empty():
		release()
		return
	if human(w):
		if _ask("escudo", "Você venceu o Escudo. Quem fica protegido no próximo paredão?", _names(ops)):
			return
	var prot := int(v["r_escudo"]) if human(w) else _best(p, ops, 1.0)
	s.immune = [prot]
	s.cast[prot].st["imune"] += 1
	s.event("imune", [prot, w], "R", 0.5, {}, false)
	say("escudo", [w, prot])
	_favor(prot, w, 0.6)
	if s.cfg["castigo"]:
		var rest: Array = ops.filter(func(i: int) -> bool: return i != prot)
		var cas: Array = []
		if human(w) and rest.size() > 1:
			if _ask("castigo", "Quem vai para o castigo?", _names(rest), {"n": 2}):
				return
			cas = (v["r_castigo"] as Array).map(func(x: Variant) -> int: return int(x))
		else:
			for i in mini(2, rest.size()):
				var c := _best(p, rest, -1.0)
				rest.erase(c)
				cas.append(c)
		s.punished = cas
		for c: int in cas:
			var q: RefCounted = s.cast[c]
			q.st["castigos"] += 1
			q.feel(9, 0.2, "castigo:" + str(w))
			q.feel(5, 0.12, "castigo:" + str(w))
			q.radd(w, Defs.RESS, 0.1 + 0.1 * q.t("orgulho"))
			s.event("castigo", [w, c], "S", 0.45, {}, false)
			s.social.remember(q, "castigo", [w, c], -0.4, 0.4, "tatica", 1.0, -1, {}, 0.6, "S")
		say("castigo", [w] + cas)
	release()


func _trip_max() -> float:
	var m := 0.0
	for o: int in s.inside:
		m = maxf(m, s._trip_left(s.cast[o]))
	return m


func _best(p: RefCounted, ops: Array, sg: float) -> int:
	var b := -1
	var bv := -99.0
	for o: int in ops:
		var r: PackedFloat32Array = p.rel[o]
		var x := (r[Defs.AFIN] + r[Defs.LEAL] * 0.8 + r[Defs.INTI] * 0.4 + (1.5 if p.partner == o else 0.0) - r[Defs.RESS] * 1.2 - r[Defs.RIVA] * 0.6) * sg + rng.randfn(0.0, 0.1)
		x -= s.bonds.bias(p, o) * sg
		if x > bv:
			bv = x
			b = o
	return b


func _favor(who: int, giver: int, x: float) -> void:
	var q: RefCounted = s.cast[who]
	s.bonds.give(s.cast[giver], q, "protecao")
	q.radd(giver, Defs.AFIN, 0.12 * x)
	q.radd(giver, Defs.LEAL, 0.14 * x)
	q.radd(giver, Defs.RECI, 0.25 * x)
	q.radd(giver, Defs.CONF, 0.1 * x)
	q.feel(15, 0.3 * x, "protecao:" + str(giver))
	s.social.remember(q, "imune", [giver, who], 0.8, 0.6 * x, "carinho", 1.0, -1, {}, 0.7, "S")


# ------------------------------------------------------------------ paredão

func _nomination() -> void:
	var need: int = maxi(1, int(s.plan[k])) if k < s.plan.size() else 1
	var size := mini(need + 2, s.inside.size() - 1)
	match stage:
		1:
			s.nominated = []
			if s.lider < 0 or not s.lider in s.inside:
				s.lider = s.inside[rng.randi() % s.inside.size()]
			for o: int in s.inside:
				if not (s.cast[o].is_player and not s.cast[o].auto):
					var p: RefCounted = s.cast[o]
					if p.vote_target < 0 or not p.vote_target in s.strat.votable(p) or rng.randf() < 0.18:
						p.vote_target = s.strat.decide_target(p, 0.12)
						p.vote_why = s.strat.why(p, p.vote_target)
			say("abre_paredao", s.inside.duplicate(), {"imunes": s.immune.duplicate(), "lider": s.lider})
			next = s.now + _trip_max() + 3.0
		2:
			var L: RefCounted = s.cast[s.lider]
			var ops: Array = s.strat.votable(L)
			if ops.is_empty():
				release()
				return
			var t := -1
			if human(s.lider):
				if _ask("indicacao", "Líder, quem você indica direto ao paredão?", _names(ops)):
					return
				t = int(v["r_indicacao"])
			else:
				t = s.strat.decide_target(L, 0.08)
			s.nominated.append(t)
			v["lider_ind"] = t
			var q: RefCounted = s.cast[t]
			s.bonds.hurt(q, L.id, "indicacao", 0.79)
			s.social._betrayal(q, L, -1)
			q.radd(s.lider, Defs.RESS, 0.22)
			q.radd(s.lider, Defs.RIVA, 0.15)
			q.radd(s.lider, Defs.LEAL, -0.3)
			q.feel(3, 0.2, "indicacao:" + str(s.lider))
			q.feel(2, 0.3, "paredao")
			s.social.remember(q, "indicacao", [s.lider, t], -0.7, 0.75, "tatica", 1.0, -1, {}, 1.0, "S")
			s.event("indicacao", [s.lider, t], "S", 0.75, {"porque": s.strat.why(L, t)}, false)
			say("indicacao", [s.lider, t], {"porque": s.strat.why(L, t)})
			next = s.now + 6.0
		3:
			# voto da casa
			var open: bool = bool(s.cfg["voto_aberto"]) or bool(s.flags.get("voto_aberto", false))
			if human(s.player) and s.player != s.lider:
				var ops: Array = s.strat.votable(s.cast[s.player])
				if not ops.is_empty() and _ask("voto", "Em quem você vota?", _names(ops), {"aberto": open}):
					return
			var votes := {}
			for o: int in s.inside:
				if o == s.lider:
					continue
				var p: RefCounted = s.cast[o]
				var ops: Array = s.strat.votable(p)
				if ops.is_empty():
					continue
				if human(o):
					votes[o] = int(v["r_voto"])
				else:
					# mudança de última hora
					votes[o] = p.vote_target if p.vote_target in ops and rng.randf() < 0.82 + p.t("consistencia_moral") * 0.15 else s.strat.decide_target(p, 0.16)
			var tally := {}
			for o: int in votes:
				tally[votes[o]] = int(tally.get(votes[o], 0)) + (2 if s.flags.get("voto_duplo", -1) == o else 1)
			v["votos"] = votes
			v["tally"] = tally
			var whys := {}
			for o: int in votes:
				whys[o] = s.strat.why(s.cast[o], votes[o])
				s.event("voto", [o, votes[o]], "C", 0.3, {"porque": whys[o]}, not open)
			var rank := tally.keys()
			rank.sort_custom(func(a: int, b: int) -> bool: return tally[a] > tally[b] if tally[a] != tally[b] else s.audience.fan[a] < s.audience.fan[b])
			var slots := size - 1 - (1 if s.cfg["contragolpe"] and size >= 3 else 0) + (1 if s.cfg["bate_volta"] and s.inside.size() > size + 2 else 0)
			v["casa"] = rank.slice(0, maxi(1, slots))
			s.nominated.append_array(v["casa"])
			say("votos", votes.keys(), {"votos": votes, "tally": tally, "aberto": open, "porques": whys})
			s.results.append({"dia": s.day(), "tipo": "casa", "votos": votes, "tally": tally, "lider": s.lider, "ind": v["lider_ind"], "sai": []})
			s.strat.after_vote(votes, open)
			for o: int in v["casa"]:
				s.cast[o].feel(2, 0.35, "paredao")
				s.cast[o].feel(10, 0.15, "votos")
			next = s.now + 8.0
		4:
			if s.cfg["contragolpe"] and size >= 3 and not (v["casa"] as Array).is_empty():
				var a: int = v["casa"][0]
				var ops: Array = s.strat.votable(s.cast[a])
				if not ops.is_empty():
					var t := -1
					if human(a):
						if _ask("contragolpe", "Você foi o mais votado. Quem você puxa com você?", _names(ops)):
							return
						t = int(v["r_contragolpe"])
					else:
						t = s.strat.decide_target(s.cast[a], 0.05)
					s.nominated.append(t)
					v["casa"].append(t)
					var q: RefCounted = s.cast[t]
					q.radd(a, Defs.RESS, 0.18)
					q.radd(a, Defs.RIVA, 0.12)
					q.feel(2, 0.35, "paredao")
					s.social.remember(q, "indicacao", [a, t], -0.6, 0.65, "tatica", 1.0, -1, {"contragolpe": true}, 1.0, "S")
					s.event("indicacao", [a, t], "S", 0.65, {"contragolpe": true}, false)
					say("contragolpe", [a, t])
			if s.flags.has("veto") and int(s.flags["veto"]) in s.inside and s.nominated.size() > size:
				var w := int(s.flags["veto"])
				var sv := -1
				if human(w):
					if _ask("veto", "Você tem o Poder do Veto. Quem sai do paredão?", _names(s.nominated)):
						return
					sv = int(v["r_veto"])
				else:
					sv = w if w in s.nominated else _best(s.cast[w], s.nominated, 1.0)
				s.nominated.erase(sv)
				s.flags.erase("veto")
				s.event("salvo", [sv, w], "S", 0.6, {"veto": true}, false)
				if sv != w: _favor(sv, w, 1.0)
				say("veto", [w, sv])
			next = s.now + 5.0
		5:
			# bate e volta: quem veio da casa disputa para escapar
			var pool: Array = s.nominated.filter(func(i: int) -> bool: return i != v["lider_ind"])
			if s.cfg["bate_volta"] and s.nominated.size() > size and pool.size() >= 2:
				var def: Dictionary = v.get("def", {})
				if def.is_empty():
					def = pick_trial("bate_volta")
					v["def"] = def
				if _play(def, pool):
					return
				var r := run_trial(def, pool, float(v.get("r_prova", -1.0)))
				var w: int = r["ordem"][0]
				s.nominated.erase(w)
				s.event("salvo", [w], "R", 0.7, {"prova": def["nome"]}, false)
				say("bate_volta", r["ordem"], {"prova": def, "momentos": r["momentos"], "placar": r["placar"]})
			while s.nominated.size() > size:
				s.nominated.erase(s.nominated[rng.randi_range(1, s.nominated.size() - 1)])
			for o: int in s.nominated:
				s.cast[o].st["paredoes"] += 1
			s.event("paredao", s.nominated.duplicate(), "S", 0.7, {}, false)
			say("paredao", s.nominated.duplicate(), {"saem": s.plan[k] if k < s.plan.size() else 1})
			s.flags.erase("voto_aberto")
			s.flags.erase("voto_duplo")
			s.punished = []
			s._next_vote()
			release()


func _elimination() -> void:
	match stage:
		1:
			s.nominated = s.nominated.filter(func(i: int) -> bool: return i in s.inside)
			if s.nominated.size() < 2:
				release()
				return
			say("abre_eliminacao", s.nominated.duplicate())
			next = s.now + _trip_max() + 6.0
		2:
			var cands: Array = s.nominated.duplicate()
			var pct: Dictionary = s.audience.vote_out(cands)
			var out: int = clampi(int(s.plan[k]) if k < s.plan.size() else 1, 0, mini(cands.size() - 1, s.inside.size() - int(s.cfg["finalistas"])))
			cands.sort_custom(func(a: int, b: int) -> bool: return pct[a] > pct[b])
			var fake: bool = out == 0
			var go: Array = cands.slice(0, maxi(out, 1 if fake else 0))
			var stay: Array = cands.slice(go.size())
			s.results.append({"dia": s.day(), "tipo": "publico", "pct": pct, "sai": go.duplicate(), "falso": fake})
			# quem volta se fortalece; a casa lê o recado do público
			for o: int in stay:
				var p: RefCounted = s.cast[o]
				p.feel(15, 0.5, "salvo")
				p.feel(17, 0.35, "salvo")
				p.feel(8, 0.3, "salvo")
				s.event("salvo", [o], "S", 0.4, {"pct": pct[o]}, false)
				for q: int in s.inside:
					s.cast[q].belief_pop[o] = minf(1.0, s.cast[q].belief_pop[o] + 0.1 * (0.5 + s.cast[q].t("leitura_social")))
			var secret_ok: bool = fake and bool(s.cfg["quarto_secreto"])
			for o: int in go:
				var p: RefCounted = s.cast[o]
				say("eliminado", [o], {"pct": pct[o], "falso": fake})
				if fake and not secret_ok:
					s.event("salvo", [o], "S", 0.6, {"falso": true}, false)
					continue
				s.out_order.append({"id": o, "dia": s.day(), "pct": pct[o], "tipo": "secreto" if fake else "voto"})
				s.event("eliminacao" if not fake else "quarto_secreto", [o], "S", 1.0, {"pct": pct[o], "falso": fake}, false)
				s.remove(p, "secreto" if fake else "eliminado")
				if fake:
					s.secret.append({"id": o, "inicio": s.now, "volta": s.now + 2100.0})
				# o voto da casa ganha ou perde moral
				for q: int in s.inside:
					var bp: float = s.cast[q].belief_pop[o]
					s.cast[q].belief_pop[q] = clampf(s.cast[q].belief_pop[q] + ((s.cast[q].rel[o] as PackedFloat32Array)[Defs.RIVA] - (s.cast[q].rel[o] as PackedFloat32Array)[Defs.LEAL]) * 0.12, 0.0, 1.0)
			say("resultado", cands, {"pct": pct})
			s.nominated = []
			s.immune = []
			v["n"] = go.size()
			release()
			for g: Dictionary in s.strat.active_groups():
				if g["membros"].size() < 2:
					g["fim"] = s.now


func come_back(x: Dictionary) -> void:
	s.secret.erase(x)
	var p: RefCounted = s.cast[x["id"]]
	p.status = "casa"
	s.inside.append(p.id)
	s.inside.sort()
	p.last_upd = s.now
	p.next = s.now + 3.0
	p.loc = s.space.entrance
	p.room = "S"
	p.busy = false
	s.out_order = s.out_order.filter(func(o: Dictionary) -> bool: return o["id"] != p.id or o["tipo"] != "secreto")
	if x.has("inicio"):
		for id: int in s.info_recent:
			var info: Dictionary = s.infos.get(id, {})
			if info.get("b", -1) == p.id and info["abs"] >= x["inicio"] and info["ok"] and info["tipo"] in ["falou_mal", "defendeu"]:
				s.social.learn(p, id, 0.95, -1)
	# ouviu a casa falar dele enquanto estava no quarto secreto
	for o: int in s.inside:
		if o != p.id:
			var q: RefCounted = s.cast[o]
			var r: PackedFloat32Array = q.rel[p.id]
			q.feel(13, maxf(0.0, r[Defs.AFIN]) * 0.8, "volta")
			q.feel(4, r[Defs.RIVA] * 0.6, "volta")
			q.belief_pop[p.id] = minf(1.0, q.belief_pop[p.id] + 0.25)
	s.event("volta", [p.id], "S", 1.0, {}, false)
	s.ceremony.emit("volta", [{"tipo": "volta", "quem": [p.id], "d": {}}])


func warn(p: RefCounted, why: String) -> void:
	## Advertência da produção. A terceira tira do programa.
	p.st["advertencias"] = int(p.st.get("advertencias", 0)) + 1
	p.feel(5, 0.3, "advertencia")
	p.feel(4, 0.25, "advertencia")
	if int(p.st["advertencias"]) >= 3:
		expel(p, why)
		return
	s.event("advertencia", [p.id], p.room, 0.6, {"motivo": why}, false)
	s.ceremony.emit("advertencia", [{"tipo": "advertencia", "quem": [p.id], "d": {"motivo": why}}])


func assault(a: RefCounted, b: RefCounted) -> void:
	## Encostou no outro. A regra é uma só: quase sempre acaba em expulsão, e a casa inteira sente.
	for o: int in s.inside:
		var q: RefCounted = s.cast[o]
		if q == a:
			continue
		q.feel(16, 0.2, "agressao:" + str(a.id))
		q.radd(a.id, Defs.MEDO, 0.15)
		q.radd(a.id, Defs.RESP, -0.2)
		if q.room == a.room:
			s.social.remember(q, "agressao", [a.id, b.id], -0.8, 0.8, "perseguicao" if q == b else "", 1.0, -1, {}, 0.4, a.room)
	if s.inside.size() <= int(s.cfg["finalistas"]) + 1 or rng.randf() < 0.12:
		warn(a, "partiu para cima de " + b.apelido)
	else:
		expel(a, "partiu para cima de " + b.apelido)


func expel(p: RefCounted, why: String) -> void:
	s.event("expulsao", [p.id], "S", 1.2, {"motivo": why}, false)
	_leave(p, "expulso")
	s.ceremony.emit("expulsao", [{"tipo": "expulsao", "quem": [p.id], "d": {"motivo": why}}])


func quit(p: RefCounted) -> void:
	s.event("desistencia", [p.id], "C", 1.0, {"causa": p.emo_cause[16]}, false)
	_leave(p, "desistiu")
	s.ceremony.emit("desistencia", [{"tipo": "desistencia", "quem": [p.id], "d": {}}])


func _leave(p: RefCounted, how: String) -> void:
	s.out_order.append({"id": p.id, "dia": s.day(), "pct": 0.0, "tipo": how})
	s.remove(p, how)
	if s.lider < 0 and s.inside.size() > 0 and s.now < s.next_vote:
		pass          # sem líder: a formação do paredão sorteia um
	s.nominated.erase(p.id)
	s.immune.erase(p.id)
	# menos gente: um dos próximos paredões deixa de tirar alguém
	for i in range(s.plan.size() - 1, -1, -1):
		var done = not s.agenda.any(func(a: Dictionary) -> bool: return a["etapa"] == "eliminacao" and a["k"] == i)
		if not done and s.plan[i] > 0 and not (s.plan[i] == 1 and s.plan.max() > 1):
			s.plan[i] -= 1
			break


# ------------------------------------------------------------------ festa, comida, roda, surpresas

func _party() -> void:
	if s.party != "": return
	var d: Dictionary = Lineup.choose(s)
	s.flags.erase("festa_tema")
	s.party = d["id"]
	s.party_def = d
	s.party_until = s.now + rng.randf_range(270, 345) * d.get("duracao", 1.0)
	Lineup.begin(s)
	s.agenda.append({"abs": s.party_until, "etapa": "fim_festa", "k": -1})
	s.agenda.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["abs"] < y["abs"])
	for o: int in s.inside:
		var p: RefCounted = s.cast[o]
		p.st["festas"] += 1
		p.outfit = s.Routine.wardrobe(s, p, "festa")
		s.Routine.Presentation.review(s, p)
		p.feel(13, 0.25, "festa")
		if p.conv < 0:
			p.next = minf(p.next, s.now + rng.randf_range(1.0, 25.0))
	s.event("festa", s.inside.duplicate(), "F", 0.5, {"tema": d["nome"]}, false)
	s.ceremony.emit("festa", [{"tipo": "festa", "quem": s.inside.duplicate(), "d": d}])


func _banquet() -> void:
	## O líder divide a casa: metade come bem, metade fica no básico.
	if s.lider < 0 or not s.lider in s.inside:
		return
	var L: RefCounted = s.cast[s.lider]
	var ops: Array = s.inside.filter(func(i: int) -> bool: return i != s.lider)
	ops.sort_custom(func(a: int, b: int) -> bool:
		var x: PackedFloat32Array = L.rel[a]
		var y: PackedFloat32Array = L.rel[b]
		return x[0] + x[6] - x[7] > y[0] + y[6] - y[7])
	var half := int(ops.size() / 2.0)
	s.basic = ops.slice(half)
	for o: int in s.basic:
		s.cast[o].radd(s.lider, Defs.RESS, 0.05)
		s.cast[o].feel(9, 0.12, "comida_basica")
	for o: int in ops.slice(0, half):
		s.cast[o].radd(s.lider, Defs.AFIN, 0.03)
	if s.basic.size() > 0:
		s.event("comida_pouca", s.basic.duplicate(), "K", 0.3, {"lider": s.lider}, false)
	s.ceremony.emit("banquete", [{"tipo": "banquete", "quem": [s.lider], "d": {"bom": ops.slice(0, half), "basico": s.basic.duplicate()}}])


func _wheel() -> void:
	if stage == 1:
		v["lab"] = LABELS[rng.randi() % LABELS.size()]
		say("roda_abre", s.inside.duplicate(), {"tema": v["lab"]})
		next = s.now + _trip_max() + 4.0
		return
	var good: bool = v["lab"][0] in ["aliado", "podio"]
	if human(s.player):
		var ops: Array = s.inside.filter(func(i: int) -> bool: return i != s.player)
		if _ask("roda", "Aponte " + v["lab"][1] + ".", _names(ops)):
			return
	for o: int in s.inside:
		var p: RefCounted = s.cast[o]
		var ops: Array = s.inside.filter(func(i: int) -> bool: return i != o)
		var t := -1
		if human(o):
			t = int(v["r_roda"])
		elif good:
			t = _best(p, ops, 1.0)
		else:
			var bv := -9.0
			for q: int in ops:
				var r: PackedFloat32Array = p.rel[q]
				var x := r[Defs.RESS] + r[Defs.RIVA] * 0.7 - r[Defs.AFIN] - r[Defs.LEAL] + rng.randfn(0.0, 0.15)
				match str(v["lab"][0]):
					"falso": x += (0.6 - r[Defs.CRED]) * 1.5
					"perigo": x += p.belief_threat[q] * 1.2
					"figurante": x += 0.5 - minf(0.5, s.cast[q].st["conversas"] * 0.0015) - s.cast[q].t("extroversao") * 0.4
					"fogo": x += s.cast[q].st["conflitos"] * 0.03
				if x > bv:
					bv = x
					t = q
		var q2: RefCounted = s.cast[t]
		say("roda", [o, t], {"tema": v["lab"]})
		if good:
			q2.radd(o, Defs.AFIN, 0.05)
			q2.radd(o, Defs.LEAL, 0.05)
			q2.radd(o, Defs.RECI, 0.12)
		else:
			var hurt = 0.06 + 0.1 * q2.t("orgulho") + maxf(0.0, (q2.rel[o] as PackedFloat32Array)[Defs.CONF]) * 0.15
			q2.radd(o, Defs.RESS, hurt)
			q2.radd(o, Defs.AFIN, -hurt * 0.6)
			q2.feel(3, hurt * 1.2, "roda:" + str(o))
			s.social.remember(q2, "roda_verdade", [o, t], -0.5, 0.35 + hurt, "arrogancia" if q2.t("orgulho") > 0.55 else "verdade", 1.0, -1, {"tema": v["lab"][0]}, 0.6, "S")
			if hurt > 0.17 or rng.randf() < 0.25:
				s.event("roda_verdade", [o, t], "S", 0.5 + hurt, {"tema": v["lab"][0]}, false)
				q2.goal("tirar_a_limpo", o, "confrontar" if (q2.rel[o] as PackedFloat32Array)[Defs.RESS] > 0.22 else "criticar", 0.7, s.now)
	release()


func _twist() -> void:
	var l: Array = Defs.db().regras["dinamicas"]
	if stage == 1:
		var d: Dictionary = s.flags.get("dinamica", {})
		if d.is_empty():
			if rng.randf() > float(s.cfg["dinamicas"]):
				release()
				return
			var tot := 0.0
			for x: Dictionary in l:
				tot += float(x["peso"])
			var z := rng.randf() * tot
			for x: Dictionary in l:
				z -= float(x["peso"])
				if z <= 0.0:
					d = x
					break
		s.flags.erase("dinamica")
		v["d"] = d
		say("dinamica", s.inside.duplicate(), d)
		next = s.now + 4.0
		return
	var id := str(v["d"]["id"])
	var w: int = s.inside[rng.randi() % s.inside.size()]
	match id:
		"telefone":
			# atende quem está mais perto e tem mais ímpeto
			var bv := -9.0
			for o: int in s.inside:
				var x: float = s.cast[o].t("impulsividade") + s.cast[o].t("risco") + s.cast[o].skills["agilidade"] * 0.6 + rng.randfn(0.0, 0.3)
				if x > bv and not human(o):
					bv = x
					w = o
			if human(s.player):
				if _ask("telefone", "O telefone está tocando. Você corre para atender?", [{"id": 1, "txt": "Correr"}, {"id": 0, "txt": "Deixar tocar"}]):
					return
				if int(v["r_telefone"]) == 1 and rng.randf() < 0.3 + s.cast[s.player].skills["agilidade"] * 0.5:
					w = s.player
			var out: String = ["imune", "alvo", "poder", "comida"][rng.randi() % 4]
			match out:
				"imune":
					if not w in s.immune: s.immune.append(w)
					s.cast[w].feel(17, 0.3, "telefone")
				"alvo":
					s.cast[w].feel(2, 0.35, "telefone")
					if not w in s.basic: s.basic.append(w)
				"poder": s.flags["voto_duplo"] = w
				"comida": s.basic.clear()
			s.event("telefone", [w], "S", 0.6, {"efeito": out}, false)
			say("telefone", [w], {"efeito": out})
		"voto_duplo":
			s.flags["voto_duplo"] = w
			s.event("poder", [w], "S", 0.45, {"poder": id}, false)
			say("poder", [w], {"poder": id})
		"veto":
			s.flags["veto"] = w
			s.event("poder", [w], "S", 0.5, {"poder": id}, false)
			say("poder", [w], {"poder": id})
		"voto_aberto":
			s.flags["voto_aberto"] = true
		"visao":
			var got := 0
			for z: int in s.infos.keys():
				var i: Dictionary = s.infos[z]
				if i["b"] == w and i["ok"] and i["tipo"] in ["falou_mal", "quer_votar", "votou"] and not s.cast[w].know.has(z) and s.cast[i["a"]].in_house():
					s.social.learn(s.cast[w], z, 1.0, -1)
					got += 1
					break
			s.event("poder", [w], "C", 0.5, {"poder": id, "achou": got}, false)
			say("poder", [w], {"poder": id})
		"troca_quarto":
			var beds: Array = s.space.by_tag["dormir"].map(func(x: Dictionary) -> int: return x["i"])
			for i in range(beds.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var t: int = beds[i]
				beds[i] = beds[j]
				beds[j] = t
			for i in s.inside.size():
				var p: RefCounted = s.cast[s.inside[i]]
				p.bed = beds[i % beds.size()]
				p.bedroom = s.space.slots[p.bed]["room"]
		"carta_casa":
			s.cast[w].feel(11, 0.3, "carta")
			s.cast[w].feel(0, 0.35, "carta")
			s.cast[w].feel(8, 0.3, "carta")
			s.event("saudade", [w], "S", 0.6, {"carta": true}, false)
			say("carta", [w])
	release()


# ------------------------------------------------------------------ final

func _final() -> void:
	if stage == 1:
		# ajuste: chega só quem cabe na final
		while s.inside.size() > int(s.cfg["finalistas"]):
			var pct: Dictionary = s.audience.vote_out(s.inside.duplicate())
			var o: int = pct.keys().reduce(func(a: int, b: int) -> int: return a if pct[a] > pct[b] else b)
			s.out_order.append({"id": o, "dia": s.day(), "pct": pct[o], "tipo": "voto"})
			s.event("eliminacao", [o], "S", 0.8, {"pct": pct[o]}, false)
			say("eliminado", [o], {"pct": pct[o]})
			s.remove(s.cast[o], "eliminado")
		s.story.day_end(s.audience.episode(s._day_evs))
		s._day_evs.clear()
		s.event("final", s.inside.duplicate(), "S", 1.0, {}, false)
		say("final", s.inside.duplicate())
		next = s.now + 20.0
		return
	var pct: Dictionary = s.audience.vote_win(s.inside.duplicate())
	var rk: Array = s.inside.duplicate()
	rk.sort_custom(func(a: int, b: int) -> bool: return pct[a] > pct[b])
	s.champion = rk[0]
	for i in range(rk.size() - 1, 0, -1):
		s.out_order.append({"id": rk[i], "dia": s.day(), "pct": pct[rk[i]], "tipo": "final"})
	s.results.append({"dia": s.day(), "tipo": "final", "pct": pct, "sai": []})
	s.event("campeao", [rk[0]], "S", 1.2, {"pct": pct}, false)
	say("campeao", rk, {"pct": pct})
	s.finished = true
	release()

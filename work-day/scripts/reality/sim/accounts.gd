extends RefCounted


const D = preload("res://scripts/reality/sim/defs.gd")
var _owner: WeakRef
var s: RefCounted:
	get: return _owner.get_ref()
var text: Dictionary


func setup(season: RefCounted) -> void:
	_owner = weakref(season)
	text = D.read("versoes.json")


func supports(i: Dictionary) -> bool:
	return i.get("tipo", "") in text.alegacoes and i.b >= 0 and i.a != i.b


func origin(k: int, src: int, listener: int) -> int:
	if src < 0: return listener
	var via: Dictionary = s.cast[src].know.get(k, {})
	return int(via.get("raiz", src))


func confidence(h: RefCounted, k: int, cert: float, src: int) -> float:
	var old: Dictionary = h.know.get(k, {})
	if old.is_empty(): return cert
	if not supports(s.infos[k]): return minf(1.0, old.c + cert * 0.3)
	var root := origin(k, src, h.id)
	var initial: int = old.get("raiz", h.id if old.f < 0 else old.f)
	if root == initial or root in old.get("outras", []): return old.c
	if not old.has("outras"): old.outras = []
	old.outras.append(root)
	return maxf(old.c, cert if src < 0 else old.c + (1.0 - old.c) * cert * 0.6)


func describe(k: int, me := -1, you := -1) -> String:
	var i: Dictionary = s.infos[k]
	var target: String = "mim" if i.b == me else "você" if i.b == you else s.cast[i.b].apelido
	return str(text.alegacoes[i.tipo]).format({"a": "você" if i.a == you else s.cast[i.a].apelido, "b": target})


func recent(p: RefCounted) -> Array:
	var out := []
	for k: int in p.know:
		var r: Dictionary = p.know[k]
		var i: Dictionary = s.infos.get(k, {})
		if not supports(i) or p.id == i.a or (i.tipo == "votou" and not i.seg and r.f == -1): continue
		if s.now - r.abs <= 5 * 1440: out.append(k)
	out.sort_custom(func(x: int, y: int) -> bool: return p.know[x].get("ultima", p.know[x].abs) > p.know[y].get("ultima", p.know[y].abs))
	return out


func targets(a: RefCounted, k: int) -> Dictionary:
	var r: Dictionary = a.know.get(k, {})
	var i: Dictionary = s.infos.get(k, {})
	var dirs := {}
	if r.is_empty() or not supports(i) or a.id == i.a or s.now - r.abs > 7200: return dirs
	if r.has("urna"):
		if r.estado == "troca" and i.a in s.inside: dirs.mudanca = i.a
		return dirs
	if r.get("ciclo_fechado", false) or r.get("estado") == "recua": return dirs
	var lead: int = r.get("pista", r.f)
	if lead >= 0 and lead not in [i.a, a.id] and lead in s.inside and lead not in r.get("perguntei", []):
		dirs.origem = lead
	if i.a in s.inside and i.a not in r.get("perguntei", []) and i.a != r.f:
		dirs.ouvir = i.a
	if i.b in s.inside and i.b not in [a.id, r.f] and not a.told.has(k * 64 + i.b) and r.c > 0.26:
		dirs.avisar = i.b
	return dirs


func _phrase(who: RefCounted, bank: Array, k: int) -> String:
	return bank[posmod(who.id * 7 + k + s.day(), bank.size())]


func question(a: RefCounted, b: RefCounted, action: String, k: int) -> String:
	if action == "mudanca":
		var old: int = s.infos[k].b
		var new_vote: int = a.know[k].urna
		return _phrase(a, text.perguntas.mudanca, k).format({"antes": "mim" if old == a.id else s.cast[old].apelido, "depois": "mim" if new_vote == a.id else s.cast[new_vote].apelido})
	var fact := "" if k < 0 else describe(k, a.id, b.id)
	return _phrase(a, text.perguntas[action], k).format({"fato": fact})


func _reply(a: RefCounted, b: RefCounted, action: String, k: int, answer: String) -> Dictionary:
	var info: Dictionary = s.infos.get(k, {})
	var tr: float = b.rel[a.id][D.CONF]
	var honesty: float = b.t("honestidade")
	var risk: float = b.t("risco")
	var will: float = 0.35 * tr + 0.28 * honesty + 0.23 * risk + 0.16 * b.t("extroversao") - 0.26 * b.emo[3]
	var roll: float = s.rng.randf()
	var name_id := -1
	var result := answer
	match action:
		"sondar":
			name_id = b.vote_target
			if name_id not in s.inside or name_id == b.id: name_id = s.strat.decide_target(b)
			if name_id < 0 or name_id == b.id or roll > will + 0.22:
				result = "silencio"
			else:
				result = "palpite"
		"avisar": result = "alerta"
		"mudanca":
			if result == "": result = "muda" if roll < will + 0.3 else "silencio"
		"ouvir":
			if answer == "":
				if roll > will + 0.36: result = "silencio"
				elif info.ok and s.rng.randf() < will + 0.38 * honesty: result = "confirma"
				else: result = "nega"
		"origem":
			var own: Dictionary = b.know.get(k, {})
			if own.is_empty():
				result = "recua" if info.get("autor", -1) == b.id and roll < will else "reserva"
			elif own.f < 0:
				result = "relato" if roll < will + 0.43 else "reserva"
			elif own.f != a.id and roll < will + 0.31 - 0.41 * b.t("guarda_segredo"):
				result = "elo"
				name_id = own.f
			else: result = "reserva"
	var name: String = "você" if name_id == a.id else s.cast[name_id].apelido if name_id >= 0 else ""
	var exchange := [question(a, b, action, k), _phrase(b, text.respostas[result], k).format({"nome": name}),
		_phrase(a, text.volta[result], k), text.fecho[result]]
	return {"acao": action, "resposta": result, "chave": k, "citado": name_id if result in ["elo", "palpite"] else -1, "falas": exchange}


func start(a: RefCounted, b: RefCounted, action: String, k := -1, answer := "") -> Dictionary:
	if a.id == b.id or not s.prompt.is_empty() or s.finished or s.bonds.apart(a, b.id): return {}
	if not s.social.available(a) or not s.social.available(b): return {}
	if action != "sondar":
		if targets(a, k).get(action, -1) != b.id: return {}
	elif k != -1 or s.now < a.recent.get(-300 - b.id, -1.0): return {}
	if b.is_player and not b.auto and not s.cruise and action in ["ouvir", "mudanca"] and answer == "":
		var q := question(a, b, action, k)
		s.ask("versao", "%s quer conversar.\n“%s”" % [a.apelido, q],
			[{"id": 4, "txt": "Explicar a mudança"}, {"id": 3, "txt": "Não responder"}] if action == "mudanca" else [{"id": 1, "txt": "Confirmar"}, {"id": 2, "txt": "Negar"}, {"id": 3, "txt": "Não responder"}], {"de": a.id, "caso": k, "acao": action})
		return {}
	if answer != "" and not ((action == "ouvir" and answer in ["confirma", "nega", "silencio"]) or (action == "mudanca" and answer in ["muda", "silencio"])): return {}
	var report := _reply(a, b, action, k, answer)
	return s.social.start(a, b, D.db().inter_by.falar_estrategia, {}, {"estilo": 2, "ok": report.resposta not in ["silencio", "reserva"], "versao": report})


func apply(c: Dictionary, a: RefCounted, b: RefCounted) -> void:
	var v: Dictionary = c.versao
	var k: int = v.chave
	var result: String = v.resposta
	var sound: float = clampf(0.41 + 0.4 * a.rel[b.id][D.CRED] + 0.14 * a.rel[b.id][D.CONF] - 0.12 * a.emo[14], 0.2, 0.97)
	if v.acao == "sondar":
		a.recent[-300 - b.id] = s.now + 720.0
		if result == "palpite":
			k = s.social.add_info("quer_votar", b.id, v.citado, true, 0.65, true, [b.id])
			s.social.learn(a, k, sound, b.id)
			b.feel(2, 0.08, "voto:" + str(a.id))
	var r: Dictionary = a.know.get(k, {})
	if r.is_empty(): return
	var i: Dictionary = s.infos[k]
	if not r.has("perguntei"): r.perguntei = []
	if v.acao == "sondar":
		r.f = b.id
		r.abs = s.now
		r.raiz = b.id
		r.c = maxf(r.c, sound)
		r.erase("urna")
		r.erase("ciclo_fechado")
		r.erase("pista")
		r.perguntei = []
	if v.acao != "avisar" and b.id not in r.perguntei: r.perguntei.append(b.id)
	var before: float = r.c
	match result:
		"elo": r.pista = v.citado
		"muda":
			a.radd(b.id, D.RESP, 0.045)
			a.radd(b.id, D.CRED, 0.027)
			a.feel(15, 0.1, "votacao")
		"relato": r.c = minf(0.96, maxf(before, 0.28 + 0.57 * sound))
		"recua":
			r.c *= 0.13
			a.radd(b.id, D.CRED, -0.27)
			a.radd(b.id, D.CONF, -0.12)
			b.feel(6, 0.22, "boato")
			b.feel(5, 0.16, "boato")
		"nega":
			r.c *= 1.0 - sound * clampf(0.83 - 0.18 * r.get("outras", []).size(), 0.24, 0.83)
			a.feel(14, 0.12, "duvida")
			b.feel(9, 0.08 + 0.08 * b.t("orgulho"), "duvida")
		"confirma":
			r.c += (1.0 - r.c) * 0.91
			b.feel(15, 0.16, "verdade")
			a.radd(b.id, D.RESP, 0.056)
			if r.f >= 0 and r.f != b.id: a.radd(r.f, D.CRED, 0.06)
		"alerta":
			a.told[k * 64 + b.id] = true
			s.social.learn(b, k, r.c * (0.48 + 0.5 * b.rel[a.id][D.CRED]), a.id)
			b.radd(a.id, D.CONF, 0.035)
	if i.b == a.id:
		var shift: float = r.c - before
		a.radd(i.a, D.RESS, 0.28 * shift)
		a.radd(i.a, D.CONF, -0.16 * shift)
		a.feel(15, maxf(0.0, -shift) * 0.48, "duvida")
	if i.tipo == "quer_votar" and not r.has("urna"):
		if r.c < 0.39 and a.belief_vote.get(i.a, -1) == i.b:
			a.belief_vote.erase(i.a)
		elif r.c >= 0.6 and result in ["confirma", "palpite"]: a.belief_vote[i.a] = i.b
	if not r.has("passos"): r.passos = []
	r.ultima = s.now
	r.estado = result
	r.passos.append({"dia": s.day(), "min": int(s.now) % 1440, "quem": b.id, "fala": v.falas[1]})
	if r.passos.size() > 5: r.passos.pop_front()
	s.social.remember(a, "conversa", [a.id, b.id], -0.45 if result == "recua" else 0.0, 0.64, "tatica", r.c, b.id, {"versao": result}, 0.84, c.room)


func vote(voter: int, target: int, public: bool) -> void:
	for who: int in s.inside:
		if who == voter: continue
		var h: RefCounted = s.cast[who]
		var key := -1
		var latest := -INF
		for k: int in h.know:
			var r: Dictionary = h.know[k]
			if r.f != voter or r.get("ciclo_fechado", false) or s.now - r.abs > 7200.0: continue
			var i: Dictionary = s.infos.get(k, {})
			if i.get("tipo", "") != "quer_votar" or i.a != voter: continue
			r.ciclo_fechado = true
			if r.get("ultima", r.abs) >= latest:
				key = k
				latest = r.get("ultima", r.abs)
		if not public or key < 0: continue
		var memo: Dictionary = h.know[key]
		var predicted: int = s.infos[key].b
		var match_vote := predicted == target
		memo.urna = target
		memo.ultima = s.now
		memo.estado = "bateu" if match_vote else "troca"
		if match_vote:
			h.radd(voter, D.CRED, 0.046)
		elif predicted in s.inside and not predicted in s.immune and predicted != s.lider:
			h.radd(voter, D.CRED, -0.052)
			h.feel(14, 0.085, "voto:" + str(voter))


func consider(p: RefCounted) -> bool:
	if s.now < p.recent.get(-211, -1.0) or p.needs[2] < 0.3 or p.needs[3] < 0.26 or not s.social.available(p): return false
	p.recent[-211] = s.now + 160.0 + 95.0 * p.t("paciencia")
	var best := 0.46
	var who := -1
	var choice := ""
	var key := -1
	for k: int in recent(p):
		var i: Dictionary = s.infos[k]
		var r: Dictionary = p.know[k]
		var stake: float = 0.65 if i.b == p.id else 0.35 * p.rel[i.b][D.LEAL] + 0.28 * s.vote_heat
		var recency := exp(-maxf(0, s.now - r.abs) / 3400.0)
		var options := targets(p, k)
		for action: String in options:
			var other: int = options[action]
			var b: RefCounted = s.cast[other]
			if not s.social.available(b) or s.bonds.apart(p, other): continue
			if b.is_player and not b.auto and not s.cruise and action not in ["ouvir", "mudanca"]: continue
			var score := stake + (1.0 - absf(r.c - 0.5) * 2.0) * 0.25
			match action:
				"mudanca": score += 0.49 * p.t("leitura_social") + 0.24
				"origem": score += 0.29 * p.t("leitura_social") + 0.08 * p.t("paciencia")
				"ouvir": score += 0.34 * p.t("risco") + 0.23 * p.emo[3] - 0.22 * p.t("evita_conflito")
				"avisar": score += 0.32 * p.rel[other][D.CONF] + 0.26 * p.t("lealdade") - 0.23 * p.t("guarda_segredo")
			score *= recency
			if score > best:
				best = score
				choice = action
				key = k
				who = other
	if who < 0 or s.rng.randf() > best: return false
	var c := start(p, s.cast[who], choice, key)
	if not c.is_empty(): p.recent[-211] = s.now + 540
	return not c.is_empty() or not s.prompt.is_empty()

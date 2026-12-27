extends RefCounted


const D = preload("res://scripts/reality/sim/defs.gd")
const KINDS := ["sofa", "treinar", "jogos", "piscina_borda", "dancar", "lavar_louca", "refeicao", "meditacao", "sinuca", "sessao", "roda_fogo"]
const BUSY := ["fornada", "servir_bolo", "comer_bolo", "pegar_cafe", "cafe_passado", "repor", "sinuca", "arrumar_mala", "secar_roupa", "recolher_roupa", "regar", "lanche", "refeicao", "arrumar_cama", "guardar_roupa", "figurino", "cabelo", "cozinhar", "lavar_louca", "limpar", "lavar_roupa", "despensa", "comer", "bar", "fumar", "escovar", "ducha", "passar_mal", "beber_agua", "nadar", "beliscar"]
var owner: WeakRef
var s: RefCounted:
	get: return owner.get_ref()
var bank: Dictionary
var last_use: Dictionary = {}


func setup(season: RefCounted) -> void:
	owner = weakref(season)
	bank = D.read("encontros.json")


func nearby(a: RefCounted, b: RefCounted) -> bool:
	if a.id == b.id or a.room != b.room or a.room in ["W", "C", "X", "L"]: return false
	if s.bonds.apart(a, b.id) or s.bonds.apart(b, a.id): return false
	if not s.social.available(a) or not s.social.available(b): return false
	for h: RefCounted in [a, b]:
		if h.act.has("dupla") or h.act.get("id", "") in BUSY or h.act.get("id", "") == "cama_pensando": return false
		if minf(h.needs[0], h.needs[1]) < 0.17 or h.needs[2] < 0.21: return false
	return s.pos_at(a).distance_squared_to(s.pos_at(b)) <= 18.49


func _possible(kind: String) -> bool:
	if kind in s.objects.USE:
		var a: Dictionary = D.db().ativ_by[kind]
		return s.minute() >= a.hora[0] and s.minute() <= a.hora[1] and s.party == "" and (kind != "roda_fogo" or s.weather().chuva < 0.25)
	if kind == "dancar": return s.party != ""
	if kind == "piscina_borda": return s.minute() > 535 and s.minute() < 1040 and s.weather().get("chuva", 0) < 0.2
	if kind == "lavar_louca": return s.sujeira > 0.21
	if kind == "refeicao": return s.party == "" and s.minute() >= 460 and s.minute() <= 1240
	if kind == "meditacao": return s.party == "" and s.minute() >= 390
	return kind in KINDS


func seats(kind: String, a: RefCounted, b: RefCounted) -> Array:
	if not _possible(kind): return []
	var tag: String = D.db().ativ_by[kind].tag
	var choices: Array = s.space.by_tag.get(tag, [])
	var best := INF
	var result := []
	for left: Dictionary in choices:
		if s.space.occ[left.i] not in [-1, a.id]: continue
		if kind in s.objects.USE and not s.objects.accepts(a, kind, left.i): continue
		for right: Dictionary in choices:
			if right.i == left.i or s.space.occ[right.i] not in [-1, b.id] or right.room != left.room: continue
			if kind in s.objects.USE and not s.objects.accepts(b, kind, right.i): continue
			var gap: float = left.pos.distance_to(right.pos)
			if gap < 0.39 or gap > 4.2: continue
			var cost: float = gap * 1.7 + a.loc.distance_to(left.pos) + b.loc.distance_to(right.pos)
			if cost < best:
				best = cost
				result = [left.i, right.i]
	return result


func _urge(a: RefCounted, b: RefCounted, kind: String) -> float:
	var scene: String = b.act.get("id", "")
	match kind:
		"sofa":
			var concern: float = a.t("empatia") * 0.52 if b.emotion() in ["tristeza", "saudade", "solidao", "ansiedade", "estresse"] else 0.0
			return 0.42 * a.emo[10] + 0.37 * a.emo[11] + 0.29 * a.emo[16] + concern + 0.25 * (1.0 - a.needs[7])
		"sinuca":
			return 0.21 * a.t("competitividade") + 0.21 * float(a.rel[b.id][D.RIVA]) + 0.22 * a.emo[12] + (0.34 if a.room == "E" else 0.0)
		"sessao":
			return 0.25 * a.emo[12] + 0.15 * (1.0 - a.needs[6]) + (0.27 if a.room == "S" else 0.0)
		"roda_fogo":
			return 0.32 * a.emo[11] + 0.25 * a.emo[10] + 0.15 * a.t("empatia") + (0.24 if a.room == "G" else 0.0)
		"refeicao":
			var help: float = 0.24 if s.Routine.applies(s, a, kind) else 0.0
			return help + 0.18 * a.t("trabalho_grupo") + 0.27 * (1.0 - s.comida_pronta) + (0.24 if a.room in ["K", "J"] else 0.0)
		"meditacao":
			var worry: float = 0.29 * a.t("empatia") if b.emotion() in ["ansiedade", "estresse", "exaustao"] else 0.0
			return worry + 0.38 * a.emo[16] + 0.2 * a.emo[2] + 0.14 * a.t("paciencia") + (0.12 if a.room == "S" else 0.0)
		"treinar":
			return 0.4 * (1.0 - a.needs[11]) + 0.18 * a.t("competitividade") + 0.27 * a.emo[16] + (0.31 if a.room == "M" or scene == "treinar" else 0.0)
		"jogos":
			return 0.34 * (1.0 - a.needs[6]) + 0.29 * a.emo[12] + 0.16 * a.t("humor") + (0.37 if a.room == "E" else 0.0)
		"piscina_borda":
			return 0.2 * a.emo[16] + 0.2 * a.t("extroversao") + (0.33 if a.room in ["G", "P"] else 0.0)
		"dancar":
			return 0.21 + 0.19 * a.emo[13] + 0.24 * a.t("extroversao") + (0.21 if a.room == "F" else 0.0)
		"lavar_louca":
			return 0.38 * s.sujeira + 0.16 * a.t("empatia") + (0.24 if a.room in ["K", "J"] else 0.0)
	return 0.0


func consider(a: RefCounted) -> bool:
	if s.finished or s.cer.active or not s.prompt.is_empty() or not s.social.available(a): return false
	if s.now < a.recent.get(-400, 0) or a.needs[8] < 0.15 or a.needs[3] < 0.22: return false
	a.recent[-400] = s.now + 27 + 30 * a.t("paciencia")
	var best := 0.62
	var chosen := {}
	for id: int in s.inside:
		var b: RefCounted = s.cast[id]
		if not nearby(a, b): continue
		if s.now < a.recent.get(-500 - id, 0) or s.now < b.recent.get(-401, 0): continue
		if b.is_player and not b.auto and (s.cruise or s.now < b.recent.get(-402, 0)): continue
		var rel: PackedFloat32Array = a.rel[id]
		var interest: float = 0.16 * a.t("extroversao") + 0.1 * a.t("impulsividade") + 0.18 * rel[D.AFIN] + 0.09 * rel[D.CONF] - 0.32 * rel[D.RESS]
		if not a.today.has(id): interest += 0.06 * a.t("empatia")
		var pending: Dictionary = a.encounters.get(id, {})
		var later: bool = pending.get("ate", 0) > s.now and pending.get("adiado", false)
		var recall: bool = pending.get("ate", 0) > s.now and not later
		for kind: String in KINDS:
			if later and kind != pending.tipo: continue
			if not _possible(kind): continue
			var again: bool = recall and kind == pending.tipo
			if not later and not again and s.now < a.recent.get(-600 - KINDS.find(kind), 0): continue
			var score: float = interest + _urge(a, b, kind) + s.rng.randfn(0.0, 0.067)
			if later: score += 0.56
			if again: score += 0.39
			if score > best and (again or not seats(kind, a, b).is_empty()):
				best = score
				chosen = {"id": id, "tipo": kind, "adiado": later, "lembrar": again}
	if chosen.is_empty(): return false
	var target: RefCounted = s.cast[chosen.id]
	return not invite(a, target, chosen).is_empty() or not s.prompt.is_empty()


func options_for(other: int) -> Array:
	if s.player < 0 or other not in s.inside or s.cer.active or s.finished or not s.prompt.is_empty(): return []
	var a: RefCounted = s.cast[s.player]
	var b: RefCounted = s.cast[other]
	if not nearby(a, b) or s.now < a.recent.get(-500 - other, 0) or s.now < b.recent.get(-401, 0): return []
	var m: Dictionary = a.encounters.get(other, {})
	var options := []
	var retry: bool = m.get("ate", 0) > s.now and m.get("adiado", false)
	if m.get("ate", 0) > s.now and not retry:
		options.append({"tipo": m.tipo, "lembrar": true, "adiado": false})
	for kind: String in KINDS:
		if retry and kind != m.tipo: continue
		if not seats(kind, a, b).is_empty():
			options.append({"tipo": kind, "lembrar": false, "adiado": retry})
	return options


func player_invite(other: int, option: Dictionary) -> Dictionary:
	if option not in options_for(other): return {}
	return invite(s.cast[s.player], s.cast[other], option)


func _pick(lines: Array, actor: RefCounted, other: RefCounted, opening := false) -> String:
	var first: int = s.trng.randi_range(0, lines.size() - 1)
	var slang := float(actor.voz.get("giria", 0.5))
	var size := float(actor.voz.get("verboso", 0.5))
	var best := -INF
	var choice := ""
	for i in lines.size():
		var line: String = lines[(first + i) % lines.size()]
		var use: Array = last_use.get(line, [-10000.0, -1])
		var fresh := clampf((s.now - use[0]) / 2600.0, 0.0, 1.0)
		var score := fresh - 0.018 * i - (0.24 if actor.id == use[1] else 0.0)
		score += (size - 0.5) * clampf((line.length() - 36.0) / 48.0, -0.3, 0.3)
		if line.contains("Bora") or line.contains("Ô "): score += (slang - 0.5) * 0.33
		if line.contains("{nome}"): score += (actor.t("extroversao") - 0.5) * 0.28
		if line.contains("!") or line.contains("hein"): score += (actor.t("humor") - 0.5) * 0.36
		if score > best:
			choice = line
			best = score
	last_use[choice] = [s.now, actor.id]
	var phrase := choice.format({"nome": other.apelido})
	if opening and phrase.length() < 39 and size > 0.52 and actor.emo_level() > 0.38:
		var intro: String = bank.por_humor.get(actor.emotion(), "")
		if not intro.is_empty() and s.now - last_use.get(intro, [-10000])[0] > 1560:
			last_use[intro] = [s.now, actor.id]
			phrase = intro.format({"convite": phrase})
	return phrase


func invite(a: RefCounted, b: RefCounted, proposal: Dictionary, answer := -1) -> Dictionary:
	if s.finished or s.cer.active or not s.prompt.is_empty() or not nearby(a, b): return {}
	var kind: String = proposal.tipo
	if not kind in KINDS: return {}
	var again: bool = proposal.get("lembrar", false)
	var later: bool = proposal.get("adiado", false)
	if again or later:
		var memo: Dictionary = a.encounters.get(b.id, {})
		if memo.get("ate", 0) < s.now or memo.get("tipo", "") != kind or memo.get("adiado") != later: return {}
	if not again and seats(kind, a, b).is_empty(): return {}
	var info: Dictionary = bank[kind]
	var offer := str(proposal.get("fala", ""))
	if offer.is_empty(): offer = _pick(info.volta if again else bank.retomar if later else info.convites, a, b, not again and not later)
	if answer == -1 and b.is_player and not b.auto and not s.cruise:
		var options := [{"id": 1, "txt": bank.opcoes[0]}]
		if not later: options.append({"id": 2, "txt": bank.opcoes[1]})
		options.append({"id": 0, "txt": bank.opcoes[2]})
		var title: String = bank.convite.format({"nome": a.apelido, "atividade": info.nome.to_lower(), "fala": offer})
		if again:
			title = bank.recordar.format({"nome": a.apelido, "fala": offer})
			options = [{"id": 1, "txt": bank.tambem}, {"id": 0, "txt": bank.mudar}]
		s.ask("encontro", title, options, {"de": a.id, "proposta": {"tipo": kind, "fala": offer, "adiado": later, "lembrar": again}})
		return {}
	elif answer == -1:
		var rel: PackedFloat32Array = b.rel[a.id]
		var wish: float = 0.34 + 0.21 * b.t("extroversao") + 0.24 * rel[D.AFIN] + 0.24 * rel[D.CONF] - 0.38 * rel[D.RESS] + 0.3 * _urge(b, a, kind)
		wish -= 0.29 * (1.0 - b.needs[8]) + 0.26 * b.emo[3] + 0.25 * (1.0 - b.needs[3])
		if later or again: wish += 0.18
		var roll: float = s.rng.randf()
		answer = 1 if roll < wish else 2 if not later and not again and roll < wish + 0.21 else 0
	if answer not in [0, 1, 2] or ((later or again) and answer == 2): return {}
	var reply := _pick(bank.lembranca if again and answer == 1 else bank.desvia if again else info.sim if answer == 1 else bank.depois if answer == 2 else bank.agora_nao, b, a)
	var lines := [offer, reply]
	if answer != 1: lines.append(_pick(bank.combinado if answer == 2 else bank.acolhe, a, b))
	var cue := {"tipo": kind, "lembrar": again, "adiado": later, "resposta": answer, "falas": lines, "origem": a.encounters.get(b.id, {}).get("abs", -1)}
	return s.social.start(a, b, D.db().inter_by.papo, {}, {"estilo": 0, "ok": answer == 1, "encontro": cue})


func finish(c: Dictionary, a: RefCounted, b: RefCounted) -> void:
	var e: Dictionary = c.encontro
	var kind: String = e.tipo
	a.recent[-400] = s.now + 125
	b.recent[-401] = s.now + 90
	if b.is_player: b.recent[-402] = s.now + 600
	a.recent[-600 - KINDS.find(kind)] = s.now + 970
	a.recent[-500 - b.id] = s.now + (180 if e.resposta == 2 else 560 if e.resposta == 1 else 1440)
	b.recent[-500 - a.id] = s.now + 370
	if e.lembrar or e.adiado:
		a.encounters.erase(b.id)
		if e.lembrar and b.encounters.get(a.id, {}).get("abs", -2) == e.get("origem", -1):
			b.encounters.erase(a.id)
	if e.resposta == 2:
		a.encounters[b.id] = {"tipo": kind, "adiado": true, "abs": s.now, "ate": s.now + 1440}
	if e.lembrar:
		if e.resposta != 1: return
		a.radd(b.id, D.INTI, 0.024)
		b.radd(a.id, D.RECI, 0.043)
		b.feel(0, 0.085, "lembranca")
		return
	if e.resposta != 1: return
	pair(a, b, kind)


func pair(a: RefCounted, b: RefCounted, kind: String) -> bool:
	var slots := seats(kind, a, b)
	if slots.is_empty(): return false
	s._end_act(b)
	if not b.act.is_empty() or b.busy: return false
	s.do_activity(a, kind, slots[0])
	s.do_activity(b, kind, slots[1])
	var start_at := maxf(a.act.ini, b.act.ini)
	var end_at := start_at + minf(a.act.ate - a.act.ini, b.act.ate - b.act.ini)
	for h: RefCounted in [a, b]:
		h.act.dupla = b.id if h == a else a.id
		h.act.juntos = start_at
		h.act.ate = end_at
		h.next = end_at
	s.freq["programa_dupla"] = int(s.freq.get("programa_dupla", 0)) + 1
	return true


func leave(p: RefCounted) -> void:
	if not p.act.has("dupla"): return
	var o: RefCounted = s.cast[p.act.dupla]
	if o.act.get("dupla", -1) != p.id or p.room != o.room: return
	var elapsed: float = s.now - p.act.juntos
	if elapsed < 4.0: return
	var kind: String = p.act.id
	var amount := clampf(elapsed / 20.0, 0.2, 1.0)
	if kind == "sinuca" and elapsed >= minf(12.0, 0.7 * (p.act.ate - p.act.juntos)): s.objects.challenge(p, o)
	for h: RefCounted in [p, o]:
		var id: int = o.id if h == p else p.id
		if p.act.get("encontro_romantico", false): s.social.hearts.date_ended(h, id, kind, elapsed)
		h.encounters[id] = {"tipo": kind, "adiado": false, "abs": s.now, "minutos": elapsed, "ate": s.now + 2880}
		h.radd(id, D.AFIN, 0.027 * amount)
		if kind == "roda_fogo":
			h.radd(id, D.INTI, 0.046 * amount)
			h.emo[11] *= 1.0 - 0.3 * amount
		elif kind == "sessao":
			h.radd(id, D.ADMI, 0.016 * amount)
		elif kind == "refeicao":
			var learn: float = maxf(0.0, s.cast[id].skills.cozinha - h.skills.cozinha) * amount
			h.skills.cozinha += 0.035 * learn
			h.radd(id, D.ADMI, 0.038 * learn)
		elif kind == "meditacao":
			h.emo[2] *= 1.0 - 0.15 * amount
			h.radd(id, D.INTI, 0.024 * amount)
		h.radd(id, D.CONF, (0.025 if kind == "lavar_louca" else 0.012) * amount)
		h.feel(10, -0.16 * amount, "companhia")
		h.needs[7] = minf(1.0, h.needs[7] + 0.24 * amount)
		s.social.remember(h, "conversa", [h.id, id], 0.46, 0.56, "carinho", 1.0, -1, {"atividade": kind, "minutos": elapsed}, 0.24, p.room)
	s.freq["tempo_juntos"] = int(s.freq.get("tempo_juntos", 0)) + 1

extends RefCounted


const D := preload("res://scripts/reality/sim/defs.gd")
const USE := ["fornada", "servir_bolo", "comer_bolo", "cafe_passado", "pegar_cafe", "repor", "sinuca", "sessao", "arrumar_mala", "secar_roupa", "recolher_roupa", "roda_fogo", "descanso_rede", "regar"]
const OUTSIDE := ["roda_fogo", "descanso_rede", "secar_roupa"]
const LOCK := ["fornada", "servir_bolo", "cafe_passado", "repor", "secar_roupa", "recolher_roupa", "regar"]
const WINDOW := {"fornada": 32.0, "cafe_passado": 5.0, "repor": 0.0, "secar_roupa": 112.0}
var host: WeakRef
var s: RefCounted:
	get: return host.get_ref()
var bank: Dictionary
var seats := {}
var nearby := {}


func setup(season: RefCounted) -> void:
	host = weakref(season)
	bank = D.read("objetos.json")
	for id: String in USE:
		var tag: String = D.db().ativ_by[id].tag
		var filter: Array = bank.acoes[id].moveis
		seats[id] = []
		for site: Dictionary in s.space.by_tag.get(tag, []):
			if not filter.is_empty() and site.get("recipe", "") not in filter: continue
			if id == "arrumar_mala" and site.room not in ["A", "B"]: continue
			seats[id].append(site.i)
			if not nearby.has(site.i): nearby[site.i] = []
			nearby[site.i].append(id)


func ensure() -> Dictionary:
	if not s.flags.has("casa_viva"):
		s.flags.casa_viva = {"forno": 0.0, "cafe": 0.0, "roupas": 0, "pronto": 0.0, "despensa": 5,
			"fogo": 0.0, "tv": 0.0, "flores": 0.0, "mesa": 0, "cups": 0, "receita": 0, "bebida": 0,
			"lavadas": [], "varal": [], "canal": 0, "jogos": [], "recados": [], "ocupado": {}}
	return s.flags.casa_viva


func tick() -> void:
	var v := ensure()
	if v.fogo > s.now and s.weather().chuva >= 0.25: v.fogo = 0.0
	if v.pronto > s.now and s.weather().chuva >= 0.25:
		v.pronto += 7.0
	if v.mesa > 0 and s.now >= v.get("validade", INF):
		s.sujeira = minf(1.0, s.sujeira + 0.015 * v.mesa)
		v.mesa = 0
	if v.cafe > 0.0 and v.cafe + 285.0 < s.now:
		v.cafe = 0.0
		v.cups = 0


func _log(p: RefCounted, id: String, text: String) -> void:
	var v := ensure()
	v.recados.push_front({"dia": s.day(), "min": int(s.minute()), "quem": p.id, "id": id, "txt": text})
	if v.recados.size() > 12: v.recados.pop_back()
	if p.is_player:
		p.habits.recado = {"texto": text, "ate": s.now + 24.0}


func feedback(p: RefCounted) -> String:
	var note: Dictionary = p.habits.get("recado", {})
	if note.get("ate", -1) > s.now: return note.texto
	var v := ensure()
	if v.forno > 0.0 and v.get("confeiteiro", -1) == p.id:
		return status("fornada") + (". Sirva o bolo na mesa." if v.forno <= s.now else ".")
	if v.cafe > 0.0 and v.cafe <= s.now and v.get("barista", -1) == p.id and s.now - v.cafe < 16.0:
		return "O café está pronto. " + status("pegar_cafe") + "."
	if v.roupas > 0 and p.id in v.varal and v.pronto <= s.now: return "Sua roupa já secou. Pode recolher no varal."
	return ""


func wait_label(deadline: float) -> String:
	return "%d min" % ceili(maxf(deadline - s.now, 0.0))


func status(id: String) -> String:
	var v := ensure()
	match id:
		"repor": return "%d/8 porções de ingredientes" % v.despensa
		"fornada", "servir_bolo":
			if v.forno <= 0.0: return "Forno livre"
			var flavor: String = bank.acoes.fornada.escolhas[v.receita]
			return flavor + " pronto" if v.forno <= s.now else flavor + " em " + wait_label(v.forno)
		"comer_bolo": return "%d de 6 fatias na mesa" % v.mesa
		"cafe_passado", "pegar_cafe":
			if v.cafe <= 0.0: return "Garrafa vazia"
			return "Coando por mais " + wait_label(v.cafe) if v.cafe > s.now else "%s   ·   %d xícaras" % [bank.acoes.cafe_passado.escolhas[v.bebida], v.cups]
		"lavar_roupa", "secar_roupa", "recolher_roupa":
			if v.roupas == 0: return "%d peças para estender" % v.lavadas.size()
			return "%d peças   ·   %s" % [v.roupas, "roupa seca" if v.pronto <= s.now else "seca em " + wait_label(v.pronto)]
		"sinuca":
			if v.jogos.is_empty(): return "Melhor de cinco tacadas"
			return v.jogos[0].texto
		"sessao": return "Telão livre" if v.tv <= s.now else bank.acoes.sessao.escolhas[v.canal]
		"roda_fogo": return "Chama acesa" if v.fogo > s.now else "Lareira apagada"
		"regar": return "Terra úmida" if v.flores > s.now else "Terra seca"
	return ""


func blocked(p: RefCounted, id: String) -> String:
	if id not in USE: return ""
	var a: Dictionary = D.db().ativ_by[id]
	var m: float = s.minute()
	var v: Dictionary = s.flags.casa_viva
	if m < a.hora[0] or m > a.hora[1]: return "Disponível das %02d:%02d às %02d:%02d" % [int(a.hora[0] / 60), int(a.hora[0]) % 60, int(a.hora[1] / 60), int(a.hora[1]) % 60]
	if v.ocupado.has(id): return "Em uso" if p.is_player and s.cast[v.ocupado[id]].room != p.room else "Em uso por " + str(s.cast[v.ocupado[id]].apelido)
	if id in OUTSIDE and s.weather().chuva >= 0.25: return "Aguarde a chuva passar"
	match id:
		"repor":
			if v.despensa >= 8: return "Armário abastecido"
		"fornada":
			if v.mesa > 0: return "Ainda há bolo na mesa"
			if v.forno > 0.0: return status(id)
			if v.despensa < 2: return "Busque ingredientes na despensa"
		"servir_bolo":
			if v.forno <= 0.0: return "Prepare uma fornada"
			if v.forno > s.now: return status(id)
		"comer_bolo":
			if v.mesa < 1: return "Ainda não serviram o bolo"
		"cafe_passado":
			if v.cafe > 0.0: return status(id)
			if v.despensa < 1: return "Busque ingredientes na despensa"
		"pegar_cafe":
			if v.cafe <= 0 or v.cafe > s.now or v.cups < 1: return status(id)
		"secar_roupa":
			if v.roupas > 0: return "Recolha as roupas do varal"
			if v.lavadas.is_empty(): return "Lave uma peça primeiro"
		"recolher_roupa":
			if v.roupas < 1: return "Varal vazio"
			if v.pronto > s.now: return status(id)
		"regar":
			if v.flores > s.now: return "A terra ainda está úmida"
		"sessao":
			if s.party != "": return "Telão reservado para a festa"
		"arrumar_mala":
			if s.party != "": return "Aguarde o fim da festa"
	return ""


func accepts(p: RefCounted, id: String, slot: int) -> bool:
	if slot not in seats[id]: return false
	return id != "arrumar_mala" or s.space.slots[slot].room == p.bedroom


func free_place(p: RefCounted, id: String) -> int:
	var result := -1
	var shortest := INF
	for i: int in seats[id]:
		if s.space.occ[i] not in [-1, p.id] or not accepts(p, id, i): continue
		var d: float = p.loc.distance_squared_to(s.space.slots[i].pos)
		if d < shortest:
			result = i
			shortest = d
	return result


func interest(p: RefCounted, id: String) -> float:
	var v: Dictionary = s.flags.casa_viva
	var job := 0.0
	var local: float = 0.085 if not seats[id].is_empty() and s.space.slots[seats[id][0]].room == p.room else 0.0
	var m: float = s.minute()
	match id:
		"fornada": job = 0.14 + 0.21 * p.skills.cozinha if m > 750 and m < 1020 else 0.0
		"servir_bolo": job = 0.62 if v.get("confeiteiro", -1) == p.id else 0.23 + 0.21 * p.t("empatia")
		"comer_bolo": job = 0.14 + 0.23 * (1.0 - p.needs[0]) if p.needs[0] < 0.75 else -0.52
		"cafe_passado": job = 0.23 + 0.13 * p.t("matinal") if m < 650 else -0.08
		"pegar_cafe": job = 0.24 + 0.14 * (1.0 - p.needs[3]) if m < 1000 else -0.17
		"repor": job = 0.34 if v.despensa <= 2 else -0.12
		"sinuca": job = 0.12 * p.t("competitividade") + 0.12 * p.emo[12]
		"sessao": job = 0.29 if v.tv > s.now else 0.19 + 0.09 * p.t("humor") if m > 1000 and m < 1290 else 0.08 * p.emo[12]
		"arrumar_mala": job = 0.18 if p.id in s.nominated or m < 650 else 0.0
		"secar_roupa": job = 0.46 if p.id in v.lavadas else 0.29 * p.t("trabalho_grupo")
		"recolher_roupa": job = 0.43 if p.id in v.varal else 0.31 * p.t("empatia")
		"roda_fogo": job = (0.2 if v.fogo > s.now else 0.07) + 0.3 * p.emo[11]
		"descanso_rede": job = 0.13 * p.emo[16]
		"regar": job = 0.13 + 0.21 * p.t("organizacao") + 0.19 * p.emo[16]
	return job + local - (0.52 if p.habits.hoje.vezes.has(id) else 0.0)


func choices(p: RefCounted, id: String) -> Array:
	var labels: Array = bank.acoes[id].escolhas
	if id != "arrumar_mala": return labels
	var result := labels.duplicate()
	for item: Dictionary in s.Routine.custom_sets(p):
		result.append(item.nome)
	return result


func select(p: RefCounted, id: String, choice: int) -> int:
	var n: int = choices(p, id).size()
	if n == 0: return 0
	if choice >= 0 and choice < n: return choice
	match id:
		"sinuca": return 1 if p.t("risco") > 0.61 else 2 if p.t("paciencia") > 0.54 else 0
		"cafe_passado": return int(s.minute() > 970 or p.emo[2] > 0.45)
		"sessao": return int(p.t("competitividade") > 0.54)
		"arrumar_mala":
			if n > 4 and (s.day() + p.id) % 3 != 0:
				return 4 + posmod(s.day() + p.id, n - 4)
			return 3 if s.minute() > 1200 else 1 if p.needs[11] < 0.38 else 0
	return posmod(p.id + s.day(), n)


func begin(p: RefCounted, id: String, option: int) -> void:
	var v := ensure()
	var pick := select(p, id, option)
	if id in LOCK: v.ocupado[id] = p.id
	if id == "sessao" and v.tv > s.now: pick = v.canal
	p.act.escolha = pick
	if id == "fornada": v.despensa -= 2
	elif id == "cafe_passado": v.despensa -= 1
	elif id == "comer_bolo":
		v.mesa -= 1
		p.act.autor = v.get("confeiteiro", -1)
	elif id == "pegar_cafe":
		v.cups -= 1
		p.act.autor = v.get("barista", -1)
		p.act.descafeinado = v.bebida == 1
		if v.cups == 0: v.cafe = 0.0
	elif id == "sessao":
		v.canal = pick
		v.tv = maxf(v.tv, p.act.ate)
	elif id == "roda_fogo": v.fogo = p.act.ate + 48.0
	if not bank.acoes[id].escolhas.is_empty():
		p.act.nome += "  ·  " + str(choices(p, id)[pick])


func _thanks(p: RefCounted, maker: int, why: String) -> void:
	if maker < 0 or maker == p.id or maker not in s.inside: return
	p.radd(maker, D.AFIN, 0.018 + 0.021 * p.t("empatia"))
	p.radd(maker, D.CONF, 0.013)
	s.social.remember(p, "cuidado_casa", [p.id, maker], 0.49, 0.57, "carinho", 1.0, -1, {"atividade": why}, 0.16, p.room)
	if p.t("empatia") + p.t("extroversao") > 1.0: p.goal("agradece", maker, "agradecer", 0.72, s.now)


func finish(p: RefCounted, a: Dictionary, fraction: float) -> void:
	var id: String = a.id
	var v := ensure()
	if id == "lavar_roupa":
		if fraction >= 0.65 and v.lavadas.size() < 6:
			v.lavadas.append(p.id)
			_log(p, id, bank.resultado[id])
		return
	if id not in USE: return
	v.ocupado.erase(id)
	if fraction < 0.65:
		if id == "fornada": v.despensa = mini(8, v.despensa + 2)
		elif id == "cafe_passado": v.despensa = mini(8, v.despensa + 1)
		return
	s.freq[id] = int(s.freq.get(id, 0)) + 1
	var msg: String = bank.resultado[id]
	var choice: int = a.get("escolha", 0)
	match id:
		"fornada":
			v.receita = choice
			v.forno = s.now + WINDOW.fornada
			v.confeiteiro = p.id
			msg = msg.format({"item": bank.acoes.fornada.escolhas[choice]})
		"servir_bolo":
			v.forno = 0.0
			v.mesa = 6
			v.validade = s.now + 370.0
			s.event("cozinhou", [v.confeiteiro], p.room, 0.35, {"item": bank.acoes.fornada.escolhas[v.receita]}, false)
		"comer_bolo":
			p.habits.hoje.refeicoes += 0.38 * fraction
			_thanks(p, a.get("autor", -1), id)
		"cafe_passado":
			v.cafe = s.now + WINDOW.cafe_passado
			v.cups = 4
			v.bebida = choice
			v.barista = p.id
		"pegar_cafe":
			if not a.get("descafeinado", false):
				p.needs[3] = minf(1.0, p.needs[3] + 0.11)
				if s.minute() > 1050: p.feel(2, 0.12, "cafe")
			_thanks(p, a.get("autor", -1), id)
		"repor": v.despensa = mini(8, v.despensa + 4)
		"secar_roupa":
			v.varal = v.lavadas
			v.lavadas = []
			v.roupas = v.varal.size()
			v.pronto = s.now + WINDOW.secar_roupa * (1.0 + 0.48 * float(s.weather().nuvem))
			v.estendeu = p.id
		"recolher_roupa":
			var thanked := {}
			for wearer: int in v.varal:
				if thanked.has(wearer): continue
				thanked[wearer] = true
				var q: RefCounted = s.cast[wearer]
				q.needs[4] = minf(1.0, q.needs[4] + 0.12)
				_thanks(q, p.id, id)
				if v.estendeu != p.id: _thanks(q, v.estendeu, id)
			v.varal = []
			v.roupas = 0
			v.pronto = 0.0
		"arrumar_mala":
			if s.Routine.choose(p, s, choice):
				msg = str(choices(p, id)[choice]) + "   ·   " + msg
			else: msg = "Agora a produção define o figurino."
		"regar": v.flores = s.now + 1420.0
		"roda_fogo":
			p.emo[11] *= 0.77
			p.emo[10] *= 0.86
		"sessao":
			if choice == 1: p.skills.memoria = minf(0.98, p.skills.memoria + 0.007 * fraction)
			else: p.feel(0, 0.075, "sessao")
		"sinuca":
			if a.has("dupla"): return
			var score := shots(p, choice)
			msg = msg.format({"q": score})
			p.skills.coordenacao = minf(0.98, p.skills.coordenacao + 0.003 * score)
	_log(p, id, msg)


func shots(p: RefCounted, choice: int) -> int:
	var skill: float = 0.41 * p.skills.coordenacao + 0.24 * p.skills.concentracao + 0.19 * p.skills.raciocinio + 0.16 * p.needs[3] - 0.16 * p.emo[16]
	var score := 0
	for k in 5:
		var force := 0.59 if choice == 1 else 0.22 if choice == 2 else 0.32
		var aim: float = absf(s.rng.randfn(0.0, (1.14 - skill) * force))
		if aim < 0.095 + force * 0.21: score += 1
	return score


func challenge(p: RefCounted, q: RefCounted) -> void:
	var a := shots(p, p.act.escolha)
	var b := shots(q, q.act.escolha)
	var line := "%s  %d × %d  %s" % [p.apelido, a, b, q.apelido]
	var v := ensure()
	v.jogos.push_front({"dia": s.day(), "texto": line})
	if v.jogos.size() > 5: v.jogos.pop_back()
	for x: RefCounted in [p, q]:
		var other := q if x == p else p
		var diff := (a - b) if x == p else (b - a)
		x.skills.coordenacao = minf(0.98, x.skills.coordenacao + 0.012)
		if diff > 0: x.feel(7, 0.15, "sinuca")
		elif diff < 0:
			x.feel(9, 0.14 * x.t("competitividade"), "sinuca")
			x.radd(other.id, D.RIVA, 0.038 * x.t("competitividade"))
			x.radd(other.id, D.ADMI, 0.052)
		_log(x, "sinuca", line)
	s.freq.sinuca_dupla = int(s.freq.get("sinuca_dupla", 0)) + 1

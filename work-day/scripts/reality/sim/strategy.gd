extends RefCounted
## Jogo: alianças, objetivos com plano, crença sobre votos e escolha de voto. Só usa o que a pessoa sabe.

const Defs = preload("res://scripts/reality/sim/defs.gd")
const NAMES := ["Quarto Areia", "Os da Cozinha", "Turma da Varanda", "Pacto do Jardim", "Liga da Madrugada", "Grupo do Sofá", "Os Improváveis", "Trato Fechado", "Mesa Doze", "A Resistência", "Povo da Mata", "Linha de Frente"]

var s: RefCounted
var rng: RandomNumberGenerator
var db: RefCounted
var groups: Array = []       # {id, nome, membros, lider, alvo, abs, fim}


func setup(season: RefCounted) -> void:
	s = season
	rng = s.rng
	db = Defs.db()


func group(i: int) -> Dictionary:
	for g: Dictionary in groups:
		if g["id"] == i:
			return g
	return {}


func active_groups() -> Array:
	return groups.filter(func(g: Dictionary) -> bool: return g["fim"] < 0)


func bond(p: RefCounted, g: Dictionary) -> float:
	## Laço médio com um grupo (sem contar a própria pessoa).
	var x := 0.0
	var k := 0
	for m: int in g.get("membros", []):
		if m != p.id:
			var r: PackedFloat32Array = p.rel[m]
			x += r[Defs.AFIN] + r[Defs.LEAL] * 0.6 + r[Defs.CONF] * 0.3 - r[Defs.RESS] * 0.8
			k += 1
	return x / maxf(k, 1)


func ally(a: RefCounted, b: RefCounted) -> bool:
	## Fecha aliança. Quem já tem grupo só troca se o laço novo for bem mais forte. Devolve se algo mudou.
	if a.ally >= 0 and a.ally == b.ally:
		return false
	var limit := maxi(4, int(s.inside.size() * 0.42))
	var g := {}
	var joining: RefCounted = null
	var ga := group(a.ally)
	var gb := group(b.ally)
	if not ga.is_empty() and not gb.is_empty():
		var to_a: bool = ga["membros"].size() < limit and bond(b, ga) > bond(b, gb) + 0.2 + b.t("lealdade") * 0.25
		var to_b: bool = gb["membros"].size() < limit and bond(a, gb) > bond(a, ga) + 0.2 + a.t("lealdade") * 0.25
		if to_a:
			g = ga
			joining = b
		elif to_b:
			g = gb
			joining = a
		else:
			return false
	elif not ga.is_empty():
		g = ga
		joining = b
	elif not gb.is_empty():
		g = gb
		joining = a
	if joining != null and (s.now - joining.ally_abs < 8640.0 and joining.ally >= 0):
		return false
	if not g.is_empty() and g["membros"].size() >= limit:
		return false
	if g.is_empty():
		var used := groups.map(func(x: Dictionary) -> String: return x["nome"])
		var free := NAMES.filter(func(x: String) -> bool: return not x in used)
		var nm: String = "Grupo de " + a.apelido if free.is_empty() else free[rng.randi() % free.size()]
		g = {"id": s.next_id(), "nome": nm, "membros": [a.id, b.id], "lider": a.id if a.t("lideranca") >= b.t("lideranca") else b.id, "alvo": -1, "abs": s.now, "fim": -1.0}
		groups.append(g)
		for p: RefCounted in [a, b]:
			if p.st["aliancas"] > 0: p.st["trocas_grupo"] += 1
			p.ally = g["id"]
			p.ally_abs = s.now
			p.st["aliancas"] += 1
	else:
		# o grupo precisa engolir a pessoa nova
		var sc := 0.0
		for m: int in g["membros"]:
			sc += (s.cast[m].rel[joining.id] as PackedFloat32Array)[Defs.AFIN]
		if sc / g["membros"].size() < -0.05:
			return false
		if joining.ally >= 0:
			leave_ally(joining, "")
		g["membros"].append(joining.id)
		if joining.st["aliancas"] > 0: joining.st["trocas_grupo"] += 1
		joining.ally = g["id"]
		joining.ally_abs = s.now
		joining.st["aliancas"] += 1
		if joining.t("lideranca") > s.cast[g["lider"]].t("lideranca") + 0.2:
			g["lider"] = joining.id
	for m: int in g["membros"]:
		for m2: int in g["membros"]:
			if m != m2:
				s.cast[m].radd(m2, Defs.LEAL, 0.08)
				s.cast[m].radd(m2, Defs.INTE, 0.06)
	s.social.add_info("alianca", a.id, b.id, true, 0.5, true, [a.id, b.id])
	return true


func leave_ally(p: RefCounted, _why: String) -> void:
	var g := group(p.ally)
	p.ally = -1
	if g.is_empty():
		return
	(g["membros"] as Array).erase(p.id)
	if g["membros"].size() < 2:
		g["fim"] = s.now
		for m: int in g["membros"]:
			s.cast[m].ally = -1
	elif g["lider"] == p.id:
		var best := -1.0
		for m: int in g["membros"]:
			if s.cast[m].t("lideranca") > best:
				best = s.cast[m].t("lideranca")
				g["lider"] = m


func choose_style(p: RefCounted) -> void:
	var bs := -9.0
	var id: String = p.strat
	for k: String in db.regras["estrategias"]:
		var d: Dictionary = db.regras["estrategias"][k]
		var v := rng.randfn(0.0, 0.16)
		for tn: String in d["t"]:
			v += (p.t(tn) - 0.5) * float(d["t"][tn])
		if k == p.strat and p.st["estrategias"].size() > 0:
			v += 0.12 + p.t("consistencia_moral") * 0.1
		match k:
			"sobrevivente": v += minf(0.3, p.st["paredoes"] * 0.1) + p.emo[2] * 0.2
			"rancor": v += minf(0.25, p.st["votos_recebidos"] * 0.02)
			"dominante": v += 0.12 if p.ally >= 0 and group(p.ally).get("lider", -1) == p.id else 0.0
			"individual": v += 0.12 if p.ally < 0 and s.day() > 20 else 0.0
			"camaleao": v += 0.1 if p.ally < 0 and p.st["aliancas"] > 0 else 0.0
			"protagonista": v += 0.1 if p.belief_pop[p.id] > 0.6 else 0.0
		if v > bs:
			bs = v
			id = k
	if id != p.strat or p.st["estrategias"].is_empty():
		p.strat = id
		p.st["estrategias"].append([s.day(), id])
	p.strat_w = db.regras["estrategias"][id]["voto"]


func believed_votes(p: RefCounted) -> Dictionary:
	var c := {}
	for o: int in p.belief_vote:
		if s.cast[o].in_house():
			var q := int(p.belief_vote[o])
			c[q] = int(c.get(q, 0)) + 1
	return c


func vote_score(p: RefCounted, q: int, bel: Dictionary) -> float:
	var r: PackedFloat32Array = p.rel[q]
	var w: Dictionary = p.strat_w
	var n := maxf(3.0, s.inside.size() * 0.4)
	var cons := float(bel.get(q, 0)) / n
	var rec := 1.0 if int(p.belief_vote.get(q, -1)) == p.id else 0.0
	var x := r[Defs.RESS] * 0.55 + r[Defs.RIVA] * 0.3 - r[Defs.AFIN] * 0.55 - r[Defs.LEAL] * 0.8 - r[Defs.CONF] * 0.25 - r[Defs.INTI] * 0.35 - r[Defs.DEPE] * 0.25 - r[Defs.ATRA] * 0.2 - r[Defs.INTE] * 0.15
	x += r[Defs.MEDO] * -0.1 * p.t("evita_conflito")
	x += float(w.get("ressentimento", 0.0)) * r[Defs.RESS] * 0.6 + float(w.get("rivalidade", 0.0)) * r[Defs.RIVA] * 0.5 - float(w.get("afinidade", 0.0)) * r[Defs.AFIN] * 0.4
	x += float(w.get("ameaca", 0.0)) * (p.belief_threat[q] - 0.3) * 0.55 + float(w.get("popularidade", 0.0)) * (p.belief_pop[q] - 0.5) * 0.6 + float(w.get("rejeitado", 0.0)) * (0.5 - p.belief_pop[q]) * 0.7
	x += (0.12 + float(w.get("consenso", 0.0)) * 0.45) * cons + (0.15 + float(w.get("reciproco", 0.0)) * 0.3) * rec
	x += float(w.get("imprevisivel", 0.0)) * (s.cast[q].st["conflitos"] * 0.02 + (1.0 - r[Defs.CRED]) * 0.35)
	if float(w.get("sobrevivencia", 0.0)) > 0.0:
		x += float(w["sobrevivencia"]) * (cons * 0.3 + rec * 0.25 - r[Defs.INTE] * 0.2)
	if p.partner == q:
		x -= 1.5
	if p.ally >= 0:
		var g := group(p.ally)
		var gw := 0.35 + float(w.get("grupo", 0.0)) * 0.4
		if p.ally == s.cast[q].ally:
			x -= gw * (0.5 + p.t("lealdade"))
		elif g.get("alvo", -1) == q:
			x += gw * (0.45 + p.t("lealdade") * 0.6)
	for pr: Dictionary in p.promises:
		if s.now - float(pr["abs"]) < 10000.0:
			if pr["tipo"] == "protecao" and pr["a"] == q:
				x -= 0.55 * p.t("honestidade")
			elif pr["tipo"] == "voto" and pr["alvo"] == q and s.now - float(pr["abs"]) < 4000.0:
				x += 0.45 * (p.t("honestidade") * 0.6 + p.t("lealdade") * 0.5)
	return x


func votable(p: RefCounted) -> Array:
	return s.inside.filter(func(o: int) -> bool: return o != p.id and o != s.lider and not o in s.immune and not o in s.nominated and s.cast[o].in_house())


func decide_target(p: RefCounted, noise := 0.1) -> int:
	var bel := believed_votes(p)
	var best := -1
	var bv := -99.0
	for q: int in votable(p):
		var v := vote_score(p, q, bel) + rng.randfn(0.0, noise)
		if v > bv:
			bv = v
			best = q
	return best


func why(p: RefCounted, q: int) -> String:
	## Motivo principal do voto, para o confessionário e a análise.
	if q < 0:
		return ""
	var r: PackedFloat32Array = p.rel[q]
	var o := {"ressentimento": r[Defs.RESS] * 1.1, "rivalidade": r[Defs.RIVA] * 0.8, "pouca_afinidade": 0.3 - r[Defs.AFIN] * 0.8, "jogador_forte": (p.belief_threat[q] - 0.25) * float(p.strat_w.get("ameaca", 0.3)),
		"grupo": 0.55 if p.ally >= 0 and group(p.ally).get("alvo", -1) == q else 0.0, "defesa": 0.5 if int(p.belief_vote.get(q, -1)) == p.id else 0.0}
	for pr: Dictionary in p.promises:
		if pr["tipo"] == "voto" and pr["alvo"] == q and s.now - float(pr["abs"]) < 4000.0:
			o["combinado"] = 0.5
	var b := "pouca_afinidade"
	for k: String in o:
		if o[k] > o[b]:
			b = k
	return b


func daily(p: RefCounted) -> void:
	## Objetivos do dia: cada um vira um plano de passos (o próximo passo pede uma interação concreta).
	p.goals = p.goals.filter(func(g: Dictionary) -> bool: return s.now - float(g["abs"]) < 2900.0 and (g["alvo"] < 0 or s.cast[g["alvo"]].in_house()))
	var best_r := -1
	var br := 0.32
	for o: int in s.inside:
		if o == p.id:
			continue
		var r: PackedFloat32Array = p.rel[o]
		var v = r[Defs.ATRA] * (0.6 + p.t("romantismo") * 0.6) - (0.35 * (0.4 + p.t("consistencia_moral")) if p.taken else 0.0) - (0.6 if p.partner >= 0 and p.partner != o else 0.0) - r[Defs.RESS]
		if v > br:
			br = v
			best_r = o
		if r[Defs.CONFL] > 0.3 and r[Defs.AFIN] > 0.05 and p.t("perdao") + p.t("reconhece_erro") > 0.9:
			p.goal("reconciliar", o, "pedir_desculpa" if p.emo[6] > 0.15 else "reconciliar", 0.7, s.now)
		if r[Defs.RESS] > 0.45 and p.t("evita_conflito") < 0.6:
			p.goal("tirar_a_limpo", o, "confrontar", 0.5 + p.t("agressividade") * 0.5, s.now)
	if best_r >= 0:
		var r: PackedFloat32Array = p.rel[best_r]
		var step := "perguntar_vida"
		if p.partner == best_r: step = "ficar_agarrado"
		elif p.kissed.has(best_r) and r[Defs.INTI] > 0.5: step = "assumir_casal"
		elif r[Defs.INTI] > 0.28 and r[Defs.RECI] > 0.45: step = "beijar"
		elif r[Defs.INTI] > 0.12: step = "flertar"
		p.goal("romance", best_r, step, clampf(br, 0.3, 1.0), s.now)
	if p.ally < 0 and s.day() > 3 and p.t("int_estrategica") + p.t("trabalho_grupo") > 0.85:
		var b := -1
		var bv := 0.45
		for o: int in s.inside:
			if o != p.id:
				var r: PackedFloat32Array = p.rel[o]
				var v = r[Defs.CONF] * 0.6 + r[Defs.AFIN] * 0.5 + p.belief_threat[o] * 0.15
				if v > bv:
					bv = v
					b = o
		if b >= 0:
			p.goal("alianca", b, "propor_alianca" if (p.rel[b] as PackedFloat32Array)[Defs.CONF] > 0.4 else "falar_estrategia", 0.7, s.now)
	elif p.ally >= 0:
		var worst := -1
		for m: int in group(p.ally)["membros"]:
			if m != p.id and (p.rel[m] as PackedFloat32Array)[Defs.RESS] > 0.5:
				worst = m
		if worst >= 0:
			p.goal("romper", worst, "romper_alianca", 0.6, s.now)
	if s.party == "" and p.t("nec_atencao") > 0.6:
		p.goal("aparecer", -1, "contar_historia", 0.4, s.now)
	# crenças sobre ameaça e popularidade andam devagar com o que se vê
	for o: int in s.inside:
		var q: RefCounted = s.cast[o]
		var th = 0.12 + q.st["vitorias"] * 0.09 + (q.t("carisma") - 0.4) * 0.35 * (0.4 + p.t("leitura_social")) + (0.12 if q.ally >= 0 and group(q.ally).get("lider", -1) == o else 0.0) + (p.belief_pop[o] - 0.5) * 0.3
		p.belief_threat[o] = clampf(lerpf(p.belief_threat[o], th, 0.12), 0.0, 1.0)
		p.belief_pop[o] = clampf(lerpf(p.belief_pop[o], 0.5 + (0.15 * p.t("autoconfianca") if o == p.id else (p.rel[o] as PackedFloat32Array)[Defs.AFIN] * 0.08), 0.03), 0.02, 0.98)


func intent(p: RefCounted) -> void:
	## Perto da votação cada um fixa um alvo e procura gente para votar junto.
	if not s.can_vote(p):
		return
	if p.vote_target < 0 or not p.vote_target in votable(p) or rng.randf() < 0.25 + p.t("impulsividade") * 0.2:
		var n := decide_target(p, 0.14)
		if n != p.vote_target:
			p.vote_target = n
			p.vote_why = why(p, n)
	if p.ally >= 0:
		var g := group(p.ally)
		if g["lider"] == p.id or g["alvo"] < 0 or not s.cast[g["alvo"]].in_house() or g["alvo"] == s.lider or g["alvo"] in s.immune:
			g["alvo"] = p.vote_target
	if p.t("int_estrategica") > 0.38 and p.vote_target >= 0:
		var best := -1
		var bv := 0.25
		for o: int in s.inside:
			if o == p.id or o == p.vote_target or o == s.lider or int(p.belief_vote.get(o, -1)) == p.vote_target:
				continue
			var r: PackedFloat32Array = p.rel[o]
			var v := r[Defs.CONF] * 0.6 + r[Defs.LEAL] * 0.7 + r[Defs.AFIN] * 0.3 + (0.25 if p.ally >= 0 and s.cast[o].ally == p.ally else 0.0)
			if v > bv:
				bv = v
				best = o
		if best >= 0:
			p.goal("voto", best, "combinar_voto", 0.6 + p.t("int_estrategica") * 0.5, s.now, best)


func after_vote(votes: Dictionary, open: bool) -> void:
	## Quem cumpriu o trato, quem furou e quem descobre.
	for v: int in votes:
		var p: RefCounted = s.cast[v]
		var t := int(votes[v])
		p.st["votos_dados"].append([s.day(), t])
		s.cast[t].st["votos_recebidos"] += 1
		if open:
			s.social.add_info("votou", v, t, true, 0.8, false, s.inside)
			_hit(t, v, 1.0)
		else:
			s.social.add_info("votou", v, t, true, 0.6, true, [v])
			var q: RefCounted = s.cast[t]
			# desconfiança: quem levou voto tenta adivinhar
			if rng.randf() < 0.22 + q.t("leitura_social") * 0.4 - (p.rel[t] as PackedFloat32Array)[Defs.AFIN] * 0.2:
				_hit(t, v, 0.6)
		for pr: Dictionary in p.promises:
			if pr["tipo"] == "voto" and s.now - float(pr["abs"]) < 4000.0 and pr["alvo"] != t and not pr.get("q", false) and pr["alvo"] in s.inside and pr["alvo"] != s.lider and not pr["alvo"] in s.immune:
				pr["q"] = true
				var o: RefCounted = s.cast[pr["a"]]
				if o.in_house() and (open or rng.randf() < 0.2 + o.t("leitura_social") * 0.3):
					p.st["promessas_quebradas"] += 1
					o.radd(v, Defs.CRED, -0.2)
					o.radd(v, Defs.CONF, -0.2)
					o.radd(v, Defs.RESS, 0.15)
					o.feel(14, 0.25, "furou:" + str(v))
					s.social.remember(o, "promessa_quebrada", [v, o.id], -0.6, 0.6, "falsidade", 0.7, -1, {"alvo": t}, 0.9, "S")
					s.event("promessa_quebrada", [v, o.id], "S", 0.6, {"alvo": t}, not open)
				break
	for p: RefCounted in s.cast:
		p.belief_vote.clear()
		p.vote_target = -1
		p.promises = p.promises.filter(func(x: Dictionary) -> bool: return s.now - float(x["abs"]) < 20000.0)
	for g: Dictionary in groups:
		g["alvo"] = -1


func _hit(t: int, v: int, c: float) -> void:
	var q: RefCounted = s.cast[t]
	var r: PackedFloat32Array = q.rel[v]
	var bet := r[Defs.LEAL] * 0.8 + r[Defs.CONF] * 0.3 + maxf(0.0, r[Defs.AFIN]) * 0.3
	q.radd(v, Defs.RESS, c * (0.14 + bet * 0.35))
	q.radd(v, Defs.CONF, -c * 0.15)
	q.radd(v, Defs.AFIN, -c * 0.08)
	q.feel(3, c * (0.1 + bet * 0.25), "voto:" + str(v))
	q.feel(1, c * bet * 0.25, "voto:" + str(v))
	q.memv[v] = s.now
	s.social._betrayal(q, s.cast[v], -1)          # jurou proteger e votou: a palavra caiu
	s.social.remember(q, "voto_contra", [v, t], -0.6, 0.45 + bet * 0.4, "falsidade" if bet > 0.45 else "tatica", c, -1, {}, 1.0, "S")

class_name SimWorld
extends Node
## A vida da cidade. Gera os moradores a partir das moradias (famílias com casal, filhos, avós,
## solteiros), dá emprego nas vagas dos prédios e escola às crianças, cria amizades, colegas e
## vizinhos. Cada pessoa tem necessidades que caem com o tempo e escolhe o que fazer pesando o que
## precisa, o jeito dela (traços), a hora do dia e a distância: trabalhar no turno, dormir à noite,
## comer, tomar banho, ir ao bar, à praia, ao mercado, conversar com quem passa, namorar em casa.
## Todo mundo anda pelos caminhos de verdade (Nav); quem está longe da câmera anda mais depressa
## para a agenda fechar. Quem trabalha fora pega ônibus. Medo, fuga, ferimento e morte também
## passam por aqui (o CrimeSystem só avisa).

signal person_died(p: Person)
signal crime_seen(witness: Person, kind: String, pos: Vector3)

const WALK := 1.25
const RUN := 3.6
const FAR_MULT := 10.0          # quem está longe anda 10x mais rápido (agenda fecha)
const SKIP_ACTS := ["dormir", "conversar", "intimidade", "abrir_cofre", "patrulhar", "trabalho_fora", "visitar", "esperar_onibus", "ligar_amigo"]

var res: CityBuilder.Result
var nav: Nav
var street_traffic: Traffic
var people: Array = []                 # Array[Person]
var households: Array = []             # [{id, bid, unit, members: Array[int], name}]
var school_bid := -1
var player_home := {}                  # {bid, unit}
var rng := RandomNumberGenerator.new()
var focus := Vector3.ZERO
var _last_min := -1.0
var _cursor := 0
var _need_phase := 0
var _body_nicks: Dictionary = {}       # apelido de jeito -> quantas pessoas já têm
var _waiting: Dictionary = {}          # uid do ponto -> Array[id]
var life: Node                         # LifeSystem: quem decide como cada um reage (null nas ferramentas sem ele)


func setup(r: CityBuilder.Result, n: Nav) -> void:
	res = r
	nav = n
	rng.seed = int(DB.cfg("semente", 2026)) + 77
	for b: Building in res.buildings:
		if b.def.get("id", "") == "escola" or "escola" in b.tags:
			school_bid = b.bid
	if school_bid < 0:
		for b: Building in res.buildings:
			if str(b.lot.get("predio", "")) == "escola":
				school_bid = b.bid
	_generate()
	_last_min = Clock.minutes


# ------------------------------------------------------------------ geração

func _pick(a: Array) -> Variant:
	return a[rng.randi() % a.size()] if not a.is_empty() else null


func _generate() -> void:
	var t0 := Time.get_ticks_msec()
	# casa do jogador: o apartamento mais perto do ponto de partida
	var best_d := INF
	for b: Building in res.buildings:
		# planta gerada que já reservou a casa do jogador (mobiliada para quem mora sozinho)
		if b.def.has("unidade_jogador") and b.units.has(String(b.def["unidade_jogador"])):
			player_home = {"bid": b.bid, "unit": String(b.def["unidade_jogador"])}
			best_d = -1.0
	for b: Building in res.buildings:
		if b.kind != "apartamentos" or best_d < 0.0:
			continue
		for u in b.units:
			if (b.units[u]["beds"] as Array).is_empty():
				continue
			var d := b.entrance_world.distance_to(res.spawn) + float(b.units[u]["floor"]) * 2.0
			if d < best_d:
				best_d = d
				player_home = {"bid": b.bid, "unit": u}
	for b: Building in res.buildings:
		if b.kind != "residencia" and b.kind != "apartamentos":
			continue
		for u in b.units:
			if (b.units[u]["beds"] as Array).is_empty():
				continue
			if b.bid == int(player_home.get("bid", -1)) and u == player_home.get("unit", ""):
				continue
			_make_household(b, u)
	_assign_jobs()
	_make_social()
	for p: Person in people:
		_place_at_home(p)
	_arm_people()
	print("população: %d pessoas em %d casas, %d com emprego (%d ms)" % [people.size(), households.size(), people.filter(func(q: Person) -> bool: return q.job != "" and q.job != "estudante").size(), Time.get_ticks_msec() - t0])


func _make_household(b: Building, u: String) -> void:
	var fam: Dictionary = b.def.get("familias", {}).get(u, {})
	if not fam.is_empty():
		_make_planned_household(b, u, fam)
		return
	var beds: Array = b.units[u]["beds"]
	var double := 0
	var single := 0
	for uid in beds:
		if "cama_casal" in res.index.objects[uid]["tags"]:
			double += 1
		else:
			single += 1
	var surname: String = _family_name()
	var hh := {"id": households.size(), "bid": b.bid, "unit": u, "members": [], "name": surname}
	households.append(hh)
	var roll := rng.randf()
	var members: Array = []
	if double > 0 and roll < 0.62:
		# casal (com filhos nas camas de solteiro)
		var age_a := rng.randi_range(24, 68)
		var a := _make_person("m" if rng.randf() < 0.5 else "f", age_a, surname, null, null)
		var b2 := _make_person("f" if a.sex == "m" else ("m" if rng.randf() < 0.85 else "f"), clampi(age_a + rng.randi_range(-6, 6), 21, 80), surname, null, null)
		_link(a, b2, "conjuge", rng.randf_range(0.45, 0.95))
		members = [a, b2]
		if age_a < 55:
			var kids := mini(single, rng.randi_range(0, 2) + (1 if single > 0 else 0))
			for k in kids:
				var kage := clampi(age_a - rng.randi_range(20, 34), 1, 17)
				var c := _make_person("m" if rng.randf() < 0.5 else "f", kage, surname, a, b2)
				_link(a, c, "filho" if c.sex == "m" else "filha", 0.85)
				_link(b2, c, "filho" if c.sex == "m" else "filha", 0.85)
				_link(c, a, "pai" if a.sex == "m" else "mae", 0.8)
				_link(c, b2, "pai" if b2.sex == "m" else "mae", 0.8)
				for o: Person in members.slice(2):
					_link(c, o, "irmao" if o.sex == "m" else "irma", 0.6)
					_link(o, c, "irmao" if c.sex == "m" else "irma", 0.6)
				members.append(c)
	elif double > 0 and roll < 0.75:
		# casal de idosos
		var a := _make_person("m", rng.randi_range(64, 84), surname, null, null)
		var b2 := _make_person("f", rng.randi_range(60, 82), surname, null, null)
		_link(a, b2, "conjuge", rng.randf_range(0.6, 1.0))
		members = [a, b2]
	else:
		# mora sozinho ou divide com amigo
		var a := _make_person("m" if rng.randf() < 0.5 else "f", rng.randi_range(19, 75), surname, null, null)
		members = [a]
		if single + double * 2 >= 2 and rng.randf() < 0.35:
			var b2 := _make_person("m" if rng.randf() < 0.5 else "f", clampi(a.age + rng.randi_range(-4, 4), 19, 40), _family_name(), null, null)
			_link(a, b2, "amigo", 0.6)
			_link(b2, a, "amigo", 0.6)
			members.append(b2)
	for p: Person in members:
		p.household = hh["id"]
		p.home_bid = b.bid
		p.home_unit = u
		hh["members"].append(p.id)
		p.money = rng.randi_range(20, 400) if p.is_adult() else rng.randi_range(0, 30)


func _make_planned_household(b: Building, u: String, fam: Dictionary) -> void:
	## Família que o gerador de interiores já planejou (cap. 45): a casa foi mobiliada para
	## exatamente estas pessoas (camas, berço, brinquedos, remédios do avô...).
	var surname: String = _family_name()
	var hh := {"id": households.size(), "bid": b.bid, "unit": u, "members": [], "name": surname, "plano": fam}
	households.append(hh)
	var plan_members: Array = fam.get("membros", [])
	var members: Array = []
	var parents: Array = []
	for m: Dictionary in plan_members:
		var role := String(m.get("papel", "morador"))
		var sex := String(m.get("sexo", "m"))
		var age := int(m.get("idade", 30))
		var pa: Person = parents[0] if parents.size() > 0 and role in ["filho", "filha"] else null
		var pb: Person = parents[1] if parents.size() > 1 and role in ["filho", "filha"] else null
		if role == "morador" and fam.get("tipo", "") in ["amigos", "estudantes"] and not members.is_empty():
			surname = _family_name()
		var p := _make_person(sex, age, surname, pa, pb)
		if role in ["conjuge_a", "conjuge_b", "mae"]:
			parents.append(p)
		members.append([role, p])
	for i in members.size():
		var ri: String = members[i][0]
		var pi: Person = members[i][1]
		for j in members.size():
			if i == j:
				continue
			var rj: String = members[j][0]
			var pj: Person = members[j][1]
			if ri in ["conjuge_a", "conjuge_b"] and rj in ["conjuge_a", "conjuge_b"]:
				_link(pi, pj, "conjuge", rng.randf_range(0.45, 0.95))
			elif ri in ["conjuge_a", "conjuge_b", "mae"] and rj in ["filho", "filha"]:
				_link(pi, pj, "filho" if pj.sex == "m" else "filha", 0.85)
				_link(pj, pi, "pai" if pi.sex == "m" else "mae", 0.8)
			elif ri in ["filho", "filha"] and rj in ["filho", "filha"]:
				_link(pi, pj, "irmao" if pj.sex == "m" else "irma", 0.6)
			elif ri == "avo" or rj == "avo":
				_link(pi, pj, "familia", 0.7)
			elif ri == "morador" and rj == "morador":
				_link(pi, pj, "amigo", 0.6)
	for e in members:
		var p: Person = e[1]
		p.household = hh["id"]
		p.home_bid = b.bid
		p.home_unit = u
		hh["members"].append(p.id)
		p.money = rng.randi_range(20, 400) if p.is_adult() else rng.randi_range(0, 30)


func _link(a: Person, b: Person, tipo: String, afeto: float) -> void:
	a.rel[b.id] = {"tipo": tipo, "afeto": afeto}
	if tipo == "conjuge":
		b.rel[a.id] = {"tipo": tipo, "afeto": afeto}


# ---------------------------------------------------------------- nomes
## Sobrenome da família: um só, ou o da mãe e o do pai ("Souza Lima"), às vezes com "de"/"dos".
func _family_name() -> String:
	var pool: Array = DB.names.get("sobrenomes", ["Silva"])
	var parts: Dictionary = DB.names.get("particulas", {})
	var a: String = _pick(pool)
	if rng.randf() < 0.4:
		var b: String = _pick(pool)
		if b != a:
			if parts.has(a) and rng.randf() < 0.5:
				a = parts[a]
			return "%s %s" % [a, b]
	if parts.has(a) and rng.randf() < 0.3:
		return parts[a]
	return a


## Nome da época em que a pessoa nasceu (Enzo e Valentina são crianças; Sebastião e Benedita, avós).
func _first_name(sex: String, age: int) -> String:
	var gens: Dictionary = DB.names.get("geracoes", {}).get(sex, {})
	var g := "crianca" if age < 14 else ("jovem" if age < 30 else ("adulto" if age < 55 else "idoso"))
	# um pouco de mistura entre gerações vizinhas, como na vida
	if rng.randf() < 0.15:
		var order := ["crianca", "jovem", "adulto", "idoso"]
		var i := clampi(order.find(g) + (1 if rng.randf() < 0.5 else -1), 0, 3)
		g = order[i]
	var pool: Array = gens.get(g, DB.names.get(sex, ["Ana"]))
	return _pick(pool)


## Apelido: pelo nome (Zé, Duda), pelo corpo (Alemão, Magrão, Baixinha) ou "Seu"/"Dona" para os mais velhos.
## Nem todo mundo tem; precisa do p.looks já montado.
func _nickname(p: Person) -> String:
	var lk: Dictionary = p.looks
	if p.age >= 62 and rng.randf() < 0.55:
		var short: String = p.first.get_slice(" ", 0)
		return ("Seu " if p.sex == "m" else "Dona ") + short
	var by_name: Variant = DB.names.get("apelidos", {}).get(p.first, null)
	if p.age >= 14:
		var jeito: Dictionary = DB.names.get("apelidos_jeito", {})
		var kinds: Array = []
		if lk["cabelo_cor"] in ["#c49a5a", "#e2c27e"]:
			kinds.append("loiro")
		if lk["cabelo_cor"] == "#8a3b1f":
			kinds.append("ruivo")
		var tall := 1.84 if p.sex == "m" else 1.72
		var short_h := 1.62 if p.sex == "m" else 1.52
		if p.age >= 18 and lk["altura"] >= tall:
			kinds.append("alto_magro" if lk["peso"] < 0.35 else "alto")
		if p.age >= 18 and lk["altura"] <= short_h:
			kinds.append("baixo")
		if lk["musculo"] > 0.75:
			kinds.append("forte")
		if lk["cabelo"] == "careca":
			kinds.append("careca")
		if lk.get("barba", "nenhuma") == "cheia":
			kinds.append("barbudo")
		if not kinds.is_empty() and rng.randf() < 0.3:
			var opts: Array = jeito.get(_pick(kinds), {}).get(p.sex, [])
			if not opts.is_empty():
				var nk: String = _pick(opts)
				# apelido de jeito é marca da pessoa: no máximo dois iguais na cidade
				if int(_body_nicks.get(nk, 0)) < 2:
					_body_nicks[nk] = int(_body_nicks.get(nk, 0)) + 1
					return nk
	if by_name != null and rng.randf() < 0.6:
		return by_name if by_name is String else String(_pick(by_name))
	return ""


func _make_person(sex: String, age: int, surname: String, pa: Person, pb: Person) -> Person:
	var p := Person.new()
	p.id = people.size()
	p.sex = sex
	p.age = age
	p.first = _first_name(sex, age)
	p.last = surname
	var lk: Dictionary = DB.looks
	# corpo, rosto, pele, cabelo e olhos saem da anatomia: genes herdados dos pais (ou da mistura
	# da cidade, para quem funda uma família), altura pela curva da idade
	var both := pa != null and pb != null
	var gen := Anatomy.generate(rng, sex, age, pa.looks if both else {}, pb.looks if both else {}, str(DB.cfg("cidade_inicial", "")))
	var natural: String = gen["cabelo_cor"]
	var hair_col := natural
	if age > 58 and rng.randf() < 0.7:
		hair_col = "#b8b4ad" if rng.randf() < 0.5 else "#dcdad6"
	# corte que combina com o fio da pessoa
	var hairs: Array = lk["cabelo_m" if sex == "m" else "cabelo_f"]
	var hair: String = _pick(hairs)
	for tries in 8:
		if Anatomy.style_fits(hair, gen["textura"]):
			break
		hair = _pick(hairs)
	if not Anatomy.style_fits(hair, gen["textura"]):
		hair = "curto" if sex == "m" else "medio"
	if sex == "m" and age > 45 and rng.randf() < 0.3:
		hair = "careca"
	p.looks = gen
	p.looks.merge({
		"sexo": sex, "idade": age, "cabelo": hair, "cabelo_cor": hair_col, "cabelo_cor_natural": natural,
		"barba": _pick(lk["barba"]) if sex == "m" and age >= 18 else "nenhuma",
	}, true)
	p.nick = _nickname(p)
	_dress(p.looks, "social" if age > 60 and rng.randf() < 0.4 else "casual")
	if rng.randf() < 0.12 and age > 14:
		p.looks["chinelo"] = true
	# jeito: 2 ou 3 traços sem repetir opostos
	var pool: Array = DB.traits.keys()
	var opposite := {"extrovertido": "caseiro", "caseiro": "extrovertido", "corajoso": "medroso", "medroso": "corajoso", "honesto": "malandro", "malandro": "honesto"}
	for k in rng.randi_range(2, 3):
		var t: String = _pick(pool)
		if t in p.traits or opposite.get(t, "") in p.traits:
			continue
		p.traits.append(t)
	for n: Dictionary in DB.needs:
		p.needs[n["id"]] = rng.randf_range(0.55, 0.95)
	people.append(p)
	return p


func _dress(lk: Dictionary, style: String) -> void:
	var st: Dictionary = (DB.looks["estilos"] as Dictionary).get(style, DB.looks["estilos"]["casual"])
	var blusas: Array = st["blusa"]
	var calcas: Array = st["calca"]
	if lk.get("sexo", "m") == "m":
		calcas = calcas.filter(func(c: String) -> bool: return c != "saia_social")
		if calcas.is_empty():
			calcas = ["calca_social"]
	lk["blusa"] = _pick(blusas)
	lk["calca"] = _pick(calcas)
	lk["cor_blusa"] = _pick(st["cores_blusa"])
	lk["cor_calca"] = _pick(st["cores_calca"])
	lk["cor_calcado"] = _pick(st["calcado"])
	if st.has("chapeu"):
		lk["chapeu"] = st["chapeu"]
	if st.get("cinto", false):
		lk["cinto"] = true


func _assign_jobs() -> void:
	var vacancies: Array = []
	for b: Building in res.buildings:
		for e in b.def.get("empregos", []):
			for k in int(e.get("vagas", 1)):
				vacancies.append({"job": e["job"], "bid": b.bid})
	for uid in res.index.by_activity.get("vigiar_praia", []):
		vacancies.append({"job": "salva_vidas", "bid": -1})
	var adults: Array = people.filter(func(p: Person) -> bool: return p.age >= 18 and p.age <= 66)
	# embaralha
	for i in range(adults.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = adults[i]
		adults[i] = adults[j]
		adults[j] = t
	for v: Dictionary in vacancies:
		var jd: Dictionary = DB.jobs.get(v["job"], {})
		var ages: Array = jd.get("idade", [18, 66])
		for p: Person in adults:
			if p.job == "" and p.age >= int(ages[0]) and p.age <= int(ages[1]):
				_give_job(p, v["job"], v["bid"])
				break
	for p: Person in people:
		if p.job != "":
			continue
		if p.age >= 6 and p.age <= 17 and school_bid >= 0:
			_give_job(p, "estudante", school_bid)
		elif p.age >= 18 and p.age <= 64 and rng.randf() < 0.72:
			_give_job(p, "trabalho_fora", -1)


func _give_job(p: Person, job: String, bid: int) -> void:
	p.job = job
	p.work_bid = bid
	var jd: Dictionary = DB.jobs.get(job, {})
	# o trabalho marca o corpo (uma vez só por pessoa, no começo do jogo)
	if not p.looks.has("corpo_do_trabalho"):
		Anatomy.apply_job(p.looks, job)
		p.looks["corpo_do_trabalho"] = job
		p.looks_rev += 1
	var uni: String = jd.get("uniforme", "")
	if uni != "":
		p.work_looks = p.looks.duplicate()
		_dress(p.work_looks, uni)


func _make_social() -> void:
	var by_bld: Dictionary = {}
	var by_work: Dictionary = {}
	for p: Person in people:
		if not by_bld.has(p.home_bid):
			by_bld[p.home_bid] = []
		by_bld[p.home_bid].append(p)
		if p.work_bid >= 0 and p.job != "estudante":
			if not by_work.has(p.work_bid):
				by_work[p.work_bid] = []
			by_work[p.work_bid].append(p)
	for p: Person in people:
		for o: Person in by_bld.get(p.home_bid, []):
			if o != p and not p.rel.has(o.id) and o.household != p.household:
				p.rel[o.id] = {"tipo": "vizinho", "afeto": rng.randf_range(-0.2, 0.4)}
		for o: Person in by_work.get(p.work_bid, []):
			if o != p and not p.rel.has(o.id) and p.job != "estudante":
				p.rel[o.id] = {"tipo": "colega", "afeto": rng.randf_range(0.0, 0.5)}
		if p.age >= 6:
			for k in rng.randi_range(1, 3):
				var o: Person = _pick(people)
				if o != p and not p.rel.has(o.id) and absi(o.age - p.age) < 15 and o.age >= 6:
					var a := rng.randf_range(0.3, 0.8)
					p.rel[o.id] = {"tipo": "amigo", "afeto": a}
					o.rel[p.id] = {"tipo": "amigo", "afeto": a}


func _place_at_home(p: Person) -> void:
	var b: Building = res.index.building(p.home_bid)
	var cells: Array = []
	for key in b.rooms:
		var rm: Dictionary = b.rooms[key]
		if rm["unit"] == p.home_unit and not rm.get("externo", false):
			cells.append(rm)
	var fi := int(b.units[p.home_unit]["floor"])
	p.bid = b.bid
	p.floor_i = fi
	var h := Clock.hour_f()
	var bed := _home_obj(p, "dormir")
	if not bed.is_empty() and (h < 6.5 or h > 22.5) and not p.is_adult():
		_start_act(p, "dormir", bed["obj"], bed["slot"])
		return
	if not cells.is_empty():
		var rm: Dictionary = _pick(cells)
		var cs: Array = rm["cells"]
		var c: Vector2i = _pick(cs)
		p.pos = b.world_xf() * (b.plan.cell_center(c.x, c.y) + Vector3(0, b.plan.floor_y(fi), 0))
	else:
		p.pos = b.entrance_inside
	p.yaw = rng.randf() * TAU
	p.state = Person.IDLE
	p.label = "Em casa"


# ------------------------------------------------------------------ laço

func _process(delta: float) -> void:
	var now := Clock.minutes
	var dm := clampf(now - _last_min, 0.0, 60.0)
	_last_min = now
	_need_phase = (_need_phase + 1) % 8
	var mult := Clock.boost
	for p: Person in people:
		if p.state == Person.DEAD:
			continue
		# Fora da tela, distribuir a atualização sem perder os minutos decorridos.
		p.need_minutes += dm
		if p.on_screen or (p.id & 7) == _need_phase or p.need_minutes >= 0.5 or p.state == Person.IDLE or (p.state == Person.ACT and now >= p.act_until):
			_update_needs(p, p.need_minutes)
			p.need_minutes = 0.0
		if p.line_t > 0.0:
			p.line_t -= delta
			if p.line_t <= 0.0:
				p.line = ""
		p.fear = maxf(p.fear - delta * 0.05, 0.0)
		match p.state:
			Person.WALK, Person.FLEE:
				_walk(p, delta * mult)
			Person.ACT:
				if now >= p.act_until or _need_done(p):
					_finish(p)
			Person.AWAY:
				if now >= p.away_until:
					_come_back(p)
			Person.WAIT:
				if now - p.wait_since > 45.0:
					_board(p)
	# decisões: poucas por quadro (custo de caminho)
	var budget := 4
	var n := people.size()
	for k in n:
		_cursor = (_cursor + 1) % n
		var p: Person = people[_cursor]
		if p.state == Person.IDLE:
			_decide(p)
			budget -= 1
			if budget <= 0:
				break


func _update_needs(p: Person, dm: float) -> void:
	if dm <= 0.0 or p.state == Person.AWAY and p.job == "":
		return
	var sleeping: bool = p.state == Person.ACT and p.goal.get("act", "") == "dormir"
	var eff: Dictionary = {}
	if p.state == Person.ACT:
		eff = (DB.activities.get(p.goal.get("act", ""), {}) as Dictionary).get("efeitos", {})
	if p.decay.size() != DB.needs.size():
		p.decay.clear()
		for nd: Dictionary in DB.needs:
			var base := float(nd["decai"])
			for t in p.traits:
				base *= float(((DB.traits.get(t, {}) as Dictionary).get("decai", {}) as Dictionary).get(nd["id"], 1.0))
			p.decay.append(base)
	for i in DB.needs.size():
		var nd: Dictionary = DB.needs[i]
		var k: String = nd["id"]
		var rate := p.decay[i]
		if sleeping:
			rate *= float(nd.get("sono", 1.0))
		var v := float(p.needs[k]) - rate * dm / 60.0 + float(eff.get(k, 0.0)) * dm / 60.0
		p.needs[k] = clampf(v, 0.0, 1.0)


func _need_done(p: Person) -> bool:
	if p.goal.get("act", "") == "dormir":
		return false
	var ad: Dictionary = DB.activities.get(p.goal.get("act", ""), {})
	var ate: String = ad.get("ate", "")
	return ate != "" and float(p.needs.get(ate, 0.0)) >= 0.985 and Clock.minutes > float(p.goal.get("min_until", 0.0))


func _walk(p: Person, delta: float) -> void:
	if p.rising > 0.0:
		p.rising -= delta
		return
	var visible_walk := p.on_screen and p.state == Person.WALK and street_traffic != null
	p.halt = false
	if visible_walk:
		while p.path_i < p.path.size() and p.pos.distance_squared_to(p.path[p.path_i]) <= 0.0025:
			p.path_i += 1
		# Durante o trajeto entre dois prédios, bid ainda aponta para o primeiro.
		var cell := nav.cell_of(p.pos) if nav else Vector2i.ZERO
		var inside := nav != null and nav.in_grid(cell) and nav.bid_map[cell.y * nav.size.x + cell.x] >= 0
		if not inside and p.path_i < p.path.size():
			var driver: Player = life.game.player if life and life.game else null
			p.halt = Intent.local_wait(p, street_traffic, driver.vehicle if driver else null)
			if p.halt:
				p.pace = 0.0
				return
	var spd := (RUN if p.running else WALK) * (p.pace if p.on_screen else FAR_MULT)
	if p.on_screen and p.bid < 0:
		# na rua: areia fofa e lama deixam o passo mais lento (como o do jogador)
		spd *= float(Terrain.ground_at(Vector3(p.pos.x, -1000.0, p.pos.z)).get("andar", 1.0))
	var rem := spd * delta
	while rem > 0.0 and p.path_i < p.path.size():
		var t := p.path[p.path_i]
		var d := t - p.pos
		var dist := d.length()
		if Vector2(d.x, d.z).length() > 0.05:
			p.yaw = atan2(d.x, d.z)
		if dist <= rem:
			p.pos = t
			p.path_i += 1
			rem -= dist
			if visible_walk and Clock.boost <= 1.0:
				break  # Confere o próximo trecho antes de virar para a pista.
		else:
			p.pos += d / dist * rem
			rem = 0.0
	if p.path_i >= p.path.size():
		_arrive(p)


# ------------------------------------------------------------------ decidir

func _decide(p: Person) -> void:
	var h := Clock.hour_f()
	var wd := Clock.weekday()
	p.running = false
	if p.in_uniform and not _on_shift(p, h, wd, 0.0):
		p.in_uniform = false
	# 1) trabalho / escola
	if p.job != "" and _on_shift(p, h, wd, 0.8):
		if _go_work(p):
			return
	# 2) dormir
	var sleep_start := 21.0 if p.is_child() else (22.0 if p.age < 60 else 21.0)
	var sleep_end := 6.5 if p.job != "" else 7.5
	if Clock.in_window(h, sleep_start, sleep_end) and (float(p.needs["energia"]) < 0.97 or h < 4.0):
		if _try_couple_night(p):
			return
		if _go_home_act(p, "dormir"):
			return
	# 3) conversar com alguém perto
	if float(p.needs["social"]) < 0.6 and rng.randf() < 0.5 and p.age >= 4:
		if _try_talk(p):
			return
	# 4) utilidade
	var cands: Array = []
	for ad: Dictionary in DB.activities.values():
		var aid: String = ad["id"]
		if aid in SKIP_ACTS or ad.get("contexto", "") in ["trabalho", "escola", "visita"]:
			continue
		if p.age < 6 and ad.get("contexto", "") != "casa":
			continue
		if p.age < 16 and aid in ["beber", "jogar_sinuca", "cozinhar"]:
			continue
		var needy := true
		var req: Dictionary = ad.get("precisa", {})
		for k in req:
			if float(p.needs.get(k, 1.0)) > float(req[k]):
				needy = false
		if not needy:
			continue
		var sc := 0.0
		for k in ad.get("efeitos", {}):
			var deficit := 1.0 - float(p.needs.get(k, 1.0))
			var nw := 1.0
			for nd: Dictionary in DB.needs:
				if nd["id"] == k:
					nw = float(nd.get("peso", 1.0))
			sc += float(ad["efeitos"][k]) * 8.0 * deficit * deficit * nw
		if sc <= 0.02:
			continue
		for t in p.traits:
			sc *= float(((DB.traits.get(t, {}) as Dictionary).get("gosta", {}) as Dictionary).get(aid, 1.0))
		var hw: Array = ad.get("horario", [])
		if hw.size() == 2:
			sc *= float(ad.get("bonus_horario", 1.4)) if Clock.in_window(h, float(hw[0]), float(hw[1])) else 0.12
		var tgt := _find_target(p, ad)
		if tgt.is_empty():
			continue
		sc /= 1.0 + float(tgt["dist"]) / 140.0
		sc *= rng.randf_range(0.8, 1.2)
		cands.append({"score": sc, "act": aid, "tgt": tgt})
	if cands.is_empty():
		# nada a fazer: dá uma volta ou descansa em casa
		if p.bid != p.home_bid and p.home_bid >= 0:
			_go_home(p)
		else:
			_idle_wait(p, rng.randf_range(10, 25))
		return
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
	var pick: Dictionary = cands[0] if rng.randf() < 0.7 or cands.size() == 1 else cands[1]
	var tg: Dictionary = pick["tgt"]
	if tg.has("obj"):
		_go_use(p, pick["act"], int(tg["obj"]), int(tg["slot"]))
	else:
		_go_free(p, pick["act"], tg["pos"])


func _on_shift(p: Person, h: float, wd: int, lead: float) -> bool:
	var jd: Dictionary = DB.jobs.get(p.job, {})
	if jd.is_empty():
		return false
	var days: Array = jd.get("dias", [1, 2, 3, 4, 5])
	var tn: Array = jd.get("turno", [8, 17])
	var start := float(tn[0])
	var end := float(tn[1])
	if not _has_day(days, wd):
		# turno da noite que começou ontem
		return end < start and Clock.in_window(h, 0.0, end) and _has_day(days, (wd + 6) % 7)
	return Clock.in_window(h + lead, start, end) and Clock.in_window(h, start - lead, end - 0.25)


static func _has_day(days: Array, wd: int) -> bool:
	for d in days:
		if int(d) == wd:
			return true
	return false


func _find_target(p: Person, ad: Dictionary) -> Dictionary:
	var aid: String = ad["id"]
	var ctx: String = ad.get("contexto", "qualquer")
	if ad.get("alvo", null) == null or str(ad.get("alvo", "")) == "":
		if aid == "passear":
			var q := _random_walk_point(p)
			return {"pos": q, "dist": q.distance_to(p.pos)}
		if aid == "nadar":
			if BeachSafety.current and not BeachSafety.current.allows_swim(rng):
				return {}
			var x := clampf(p.pos.x + rng.randf_range(-40, 40), -200, 200)
			var q := Vector3(x, 0, res.terrain.water_z + rng.randf_range(4, 14))
			return {"pos": q, "dist": q.distance_to(p.pos)}
		return {}
	var uids: Array = res.index.by_activity.get(aid, res.index.by_tag.get(ad["alvo"], []))
	var best := {}
	var best_d := 320.0
	var h := Clock.hour_f()
	var wd := Clock.weekday()
	for uid in uids:
		var o: Dictionary = res.index.objects[uid]
		var ob := int(o["building"])
		var home: bool = ob == p.home_bid and o["unit"] == p.home_unit
		var role := ""
		match ctx:
			"casa":
				if not home:
					continue
			"publico", "qualquer", "rua":
				if not home:
					if ob >= 0:
						var b: Building = res.index.building(ob)
						if b == null:
							continue
						if b.kind == "residencia" or b.kind == "apartamentos" or o["unit"] == "restrito" or o["unit"] == "cela":
							continue
						if not b.is_open_at(h, wd):
							continue
					role = "cliente"
				elif ctx == "publico":
					continue
		var si := res.index.free_slot(o, role)
		if si < 0:
			continue
		var d := (o["pos"] as Vector3).distance_to(p.pos)
		if home:
			d *= 0.5
		if d < best_d:
			best_d = d
			best = {"obj": uid, "slot": si, "dist": d}
	return best


func _random_walk_point(p: Person) -> Vector3:
	for k in 8:
		var q := p.pos + Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(-70, 70))
		for wr: Rect2 in res.walk_rects:
			if wr.has_point(Vector2(q.x, q.z)):
				return q
	return p.pos + Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20))


func _home_obj(p: Person, aid: String) -> Dictionary:
	var ad: Dictionary = DB.activities.get(aid, {})
	if ad.is_empty() or p.home_bid < 0:
		return {}
	var saved := p.pos
	var b: Building = res.index.building(p.home_bid)
	p.pos = b.entrance_inside
	var t := _find_target(p, ad)
	p.pos = saved
	return t


func _go_home_act(p: Person, aid: String) -> bool:
	var t := _home_obj(p, aid)
	if t.is_empty():
		return false
	_go_use(p, aid, int(t["obj"]), int(t["slot"]))
	return true


func _go_work(p: Person) -> bool:
	var jd: Dictionary = DB.jobs.get(p.job, {})
	var aid: String = jd.get("atividade", "")
	if p.job == "trabalho_fora":
		# vai para o ponto de ônibus mais perto
		var best := {}
		var bd := INF
		for st: Dictionary in res.bus_stops:
			var d := (st["pos"] as Vector3).distance_to(p.pos)
			if d < bd:
				bd = d
				best = st
		if best.is_empty():
			return false
		p.in_uniform = false
		_set_goal(p, {"act": "esperar_onibus", "pos": best["pos"] + Vector3(rng.randf_range(-1.5, 1.5), 0, 0), "bid": -1, "floor": 0, "stop": best["uid"], "label": "Indo pegar o ônibus"})
		return true
	var role := "funcionario" if p.job != "estudante" else ""
	var best_t := {}
	var bd2 := INF
	for uid in res.index.by_activity.get(aid, []):
		var o: Dictionary = res.index.objects[uid]
		if p.work_bid >= 0 and int(o["building"]) != p.work_bid:
			continue
		var si := res.index.free_slot(o, role)
		if si < 0:
			continue
		var d := (o["pos"] as Vector3).distance_to(p.pos)
		if d < bd2:
			bd2 = d
			best_t = {"obj": uid, "slot": si}
	if best_t.is_empty():
		return false
	p.in_uniform = not p.work_looks.is_empty()
	_go_use(p, aid, int(best_t["obj"]), int(best_t["slot"]))
	return true


func _go_home(p: Person) -> void:
	var b: Building = res.index.building(p.home_bid)
	if b == null:
		_idle_wait(p, 20)
		return
	var fi := int(b.units[p.home_unit]["floor"])
	var room_pos := b.entrance_inside
	for key in b.rooms:
		var rm: Dictionary = b.rooms[key]
		if rm["unit"] == p.home_unit and rm["tipo"] == "sala":
			var c: Vector2i = (rm["cells"] as Array)[0]
			room_pos = b.world_xf() * (b.plan.cell_center(c.x, c.y) + Vector3(0, b.plan.floor_y(fi), 0))
	_set_goal(p, {"act": "descansar_casa", "pos": room_pos, "bid": b.bid, "floor": fi, "label": "Voltando para casa", "dur": rng.randf_range(15, 40)})


func _go_use(p: Person, aid: String, uid: int, si: int) -> void:
	var o: Dictionary = res.index.objects[uid]
	var s: Dictionary = o["slots"][si]
	s["user"] = p.id
	var ad: Dictionary = DB.activities.get(aid, {})
	_set_goal(p, {"act": aid, "obj": uid, "slot": si, "pos": s["approach"], "bid": int(o["building"]), "floor": maxi(int(o["floor"]), 0), "label": ad.get("nome", aid)})


func _go_free(p: Person, aid: String, q: Vector3) -> void:
	var ad: Dictionary = DB.activities.get(aid, {})
	_set_goal(p, {"act": aid, "pos": q, "bid": -1, "floor": 0, "label": ad.get("nome", aid)})


func _idle_wait(p: Person, mins: float) -> void:
	p.goal = {"act": "esperar_livre"}
	p.state = Person.ACT
	p.pose = "em_pe"
	p.act_until = Clock.minutes + mins


func _set_goal(p: Person, g: Dictionary) -> void:
	p.goal = g
	p.halt = false
	if p.has_meta("travessia"):
		p.remove_meta("travessia")
	# Passo estável de cada morador, sem sortear outra velocidade a cada quadro.
	p.gait = 0.91 + float(absi(p.id * 17) % 23) * 0.01
	if p.age >= 65 or p.age < 9:
		p.gait *= 0.86
	if float(p.needs.get("energia", 1.0)) < 0.25:
		p.gait *= 0.91
	var tb := int(g.get("bid", -1))
	var tf := int(g.get("floor", 0))
	p.path = nav.path(p.pos, p.bid, p.floor_i, g["pos"], tb, tf)
	p.path_i = 0
	p.state = Person.WALK
	p.pose = "andar"
	p.seat = 0.0
	p.bid = -1 if tb < 0 else p.bid
	p.label = "Indo: " + str(g.get("label", "")).to_lower() if not str(g.get("label", "")).begins_with("Indo") and not str(g.get("label", "")).begins_with("Voltando") else str(g.get("label", ""))


func _arrive(p: Person) -> void:
	var g := p.goal
	p.bid = int(g.get("bid", -1))
	p.floor_i = int(g.get("floor", 0))
	if p.state == Person.FLEE:
		p.state = Person.IDLE
		p.running = false
		p.label = "Escondido"
		return
	if g.has("then"):
		apply_then(p, g["then"])
		return
	var aid: String = g.get("act", "")
	if aid == "esperar_onibus":
		p.state = Person.WAIT
		p.pose = "em_pe"
		p.wait_since = Clock.minutes
		p.label = "Esperando o ônibus"
		var su: int = g.get("stop", -1)
		if not _waiting.has(su):
			_waiting[su] = []
		_waiting[su].append(p.id)
		return
	if aid == "descansar_casa":
		_idle_wait(p, float(g.get("dur", 20)))
		p.label = "Em casa"
		return
	if g.has("talk"):
		var o: Person = people[int(g["talk"])]
		if o.state == Person.ACT and o.talk_to == p.id and o.pos.distance_to(p.pos) < 3.0:
			p.yaw = atan2(o.pos.x - p.pos.x, o.pos.z - p.pos.z)
			o.yaw = atan2(p.pos.x - o.pos.x, p.pos.z - o.pos.z)
			p.state = Person.ACT
			p.pose = "em_pe_conversar"
			p.act_until = o.act_until
			p.talk_to = o.id
			p.goal["act"] = "conversar"
			var tipo := p.relation_to(o.id)
			p.label = "Conversando com " + o.display_name()
			o.label = "Conversando com " + p.display_name()
			p.say(_line("conversa_casal" if tipo == "conjuge" else "cumprimento"))
			return
		p.state = Person.IDLE
		return
	_start_act(p, aid, int(g.get("obj", -1)), int(g.get("slot", -1)))


func _start_act(p: Person, aid: String, uid: int, si: int) -> void:
	var ad: Dictionary = DB.activities.get(aid, {})
	p.state = Person.ACT
	p.goal["act"] = aid
	p.pose = ad.get("pose", "em_pe")
	p.seat = 0.0
	if uid >= 0:
		var o: Dictionary = res.index.objects[uid]
		var s: Dictionary = o["slots"][si]
		s["user"] = p.id
		p.goal["obj"] = uid
		p.goal["slot"] = si
		p.pos = s["use"]
		p.yaw = float(s["yaw"])
		p.pose = s.get("pose", p.pose)
		p.seat = float(s.get("seat", 0.0))
		p.bid = int(o["building"])
		p.floor_i = maxi(int(o["floor"]), 0)
		if aid == "intimidade":
			p.pose = "intimidade"
	var dur: Array = ad.get("duracao", [20, 45])
	var mins := rng.randf_range(float(dur[0]), float(dur[1]))
	if aid == "dormir":
		# dorme até a hora de acordar (quem trabalha cedo acorda antes do turno)
		var wake := 7.0 if p.job == "" else 6.0
		var jd0: Dictionary = DB.jobs.get(p.job, {})
		if not jd0.is_empty():
			wake = clampf(float(jd0.get("turno", [7])[0]) - 1.0, 4.0, 8.0)
		mins = fposmod(wake - Clock.hour_f(), 24.0) * 60.0 + rng.randf_range(-20, 25)
		if mins > 11 * 60:
			mins = rng.randf_range(60, 120)
	var jd: Dictionary = DB.jobs.get(p.job, {})
	if aid == jd.get("atividade", "#"):
		# trabalha até o fim do turno
		var tn: Array = jd.get("turno", [8, 17])
		var end_h := float(tn[1])
		var h := Clock.hour_f()
		var left := fposmod(end_h - h, 24.0) * 60.0
		mins = clampf(left, 10.0, 16.0 * 60.0)
		p.label = "Trabalhando" if p.job != "estudante" else "Na aula"
		if rng.randf() < 0.4 and has_company(p):
			p.say(_line("trabalho"))
	else:
		p.label = ad.get("nome", aid)
	p.goal["min_until"] = Clock.minutes + minf(mins, 15.0)
	p.act_until = Clock.minutes + mins


## Depois de uma reação (LifeSystem): fica parado na pose pedida por um tempo, olhando para o
## que chamou a atenção. `then` = {pose, label, mins, face}; vazio = segue a vida.
func apply_then(p: Person, then: Dictionary) -> void:
	p.running = false
	if then.is_empty():
		p.state = Person.IDLE
		return
	p.goal = {"act": "reacao", "bid": p.bid, "floor": p.floor_i}
	p.state = Person.ACT
	p.pose = String(then.get("pose", "em_pe"))
	p.seat = 0.0
	p.label = String(then.get("label", ""))
	p.act_until = Clock.minutes + float(then.get("mins", 5.0))
	if then.has("face"):
		var to: Vector3 = then["face"] - p.pos
		if Vector2(to.x, to.z).length() > 0.05:
			p.yaw = atan2(to.x, to.z)


func _finish(p: Person) -> void:
	if p.goal.get("act", "") == "nocaute":
		p.health = maxf(p.health, 40.0)
		p.say(_line("agredido"), 3.0)
	elif p.goal.get("act", "") == "caido_chao":
		p.say(_line("agredido"), 3.0)
		p.fear = maxf(p.fear, 0.7)
	var threat: Vector3 = p.goal.get("fugir_de", Vector3.INF)
	var jd: Dictionary = DB.jobs.get(p.job, {})
	if p.goal.get("act", "") == jd.get("atividade", "#"):
		p.money += int(jd.get("salario", 0))
	_release(p)
	if p.talk_to >= 0:
		var o: Person = people[p.talk_to]
		_bond(p, o, 0.04)
		p.talk_to = -1
	p.state = Person.IDLE
	p.pose = "em_pe"
	p.seat = 0.0
	if threat.is_finite():       # levantou do tombo e corre de quem o derrubou
		flee(p, threat)


func _release(p: Person) -> void:
	var uid := int(p.goal.get("obj", -1))
	# RegionSim (mapa gerado) não tem cidade feita à mão: lá não há objeto da cidade a soltar.
	if uid >= 0 and res != null:
		var o: Dictionary = res.index.objects[uid]
		var si := int(p.goal.get("slot", -1))
		if si >= 0 and o["slots"][si]["user"] == p.id:
			o["slots"][si]["user"] = -1
			# levanta do lado de fora do móvel
			p.pos = o["slots"][si]["approach"]


func _bond(a: Person, b: Person, v: float) -> void:
	for pair: Array in [[a, b], [b, a]]:
		var x: Person = pair[0]
		var y: Person = pair[1]
		if not x.rel.has(y.id):
			x.rel[y.id] = {"tipo": "conhecido", "afeto": 0.0}
		x.rel[y.id]["afeto"] = clampf(float(x.rel[y.id]["afeto"]) + v, -1.0, 1.0)


func _line(kind: String) -> String:
	var l: Array = DB.lines.get(kind, [])
	return "" if l.is_empty() else str(l[rng.randi() % l.size()])


# ------------------------------------------------------------------ social

func _try_talk(p: Person) -> bool:
	var best: Person = null
	var bd := 14.0
	for o: Person in people:
		if o == p or o.state != Person.IDLE and not (o.state == Person.ACT and o.goal.get("act", "") in ["esperar_livre", "descansar", "passear"]):
			continue
		if o.bid != p.bid or o.floor_i != p.floor_i or o.age < 4:
			continue
		var d := o.pos.distance_to(p.pos)
		var bonus := 4.0 if p.rel.has(o.id) else 0.0
		if d - bonus < bd:
			bd = d - bonus
			best = o
	if best == null:
		return false
	var mins := rng.randf_range(8, 18)
	_release(best)
	best.state = Person.ACT
	best.goal = {"act": "conversar"}
	best.pose = "em_pe_conversar"
	best.act_until = Clock.minutes + mins + 6.0
	best.talk_to = p.id
	var dir := (p.pos - best.pos)
	dir.y = 0
	var tp := best.pos + (dir.normalized() if dir.length() > 0.1 else Vector3.FORWARD) * 1.0
	_set_goal(p, {"act": "conversar", "talk": best.id, "pos": tp, "bid": best.bid, "floor": best.floor_i, "label": "Indo falar com " + best.display_name()})
	return true


func _try_couple_night(p: Person) -> bool:
	if p.age < 18 or rng.randf() > 0.25:
		return false
	var spouse: Person = null
	for oid in p.rel:
		if p.rel[oid]["tipo"] == "conjuge":
			spouse = people[oid]
	if spouse == null or spouse.state == Person.DEAD or spouse.bid != p.home_bid:
		return false
	if spouse.state == Person.ACT and spouse.goal.get("act", "") in ["dormir", "intimidade"]:
		return false
	if float(p.needs["diversao"]) > 0.8 and float(p.needs["social"]) > 0.8:
		return false
	var bed := {}
	for uid in res.index.by_tag.get("cama_casal", []):
		var o: Dictionary = res.index.objects[uid]
		if int(o["building"]) == p.home_bid and o["unit"] == p.home_unit and (o["slots"] as Array).size() >= 2 and o["slots"][0]["user"] < 0 and o["slots"][1]["user"] < 0:
			bed = o
	if bed.is_empty() or not ActionGate.allows("intimidade", p, spouse, {"consentimento": true}):
		return false
	_release(spouse)
	_go_use(p, "intimidade", bed["uid"], 0)
	_go_use(spouse, "intimidade", bed["uid"], 1)
	return true


# ------------------------------------------------------------------ ônibus

func on_bus_at_stop(_bus: Vehicle, stop: Dictionary) -> void:
	var su: int = stop.get("uid", -1)
	var boarding := 0
	var leaving := 0
	for pid in _waiting.get(su, []):
		var p: Person = people[pid]
		if p.state == Person.WAIT:
			_board(p)
			boarding += 1
	_waiting[su] = []
	# quem volta do trabalho desce aqui
	for p: Person in people:
		if p.state == Person.AWAY and Clock.minutes >= p.away_until:
			_come_back(p, stop["pos"])
			leaving += 1
	stop["embarques"] = boarding
	stop["desembarques"] = leaving


func _board(p: Person) -> void:
	var jd: Dictionary = DB.jobs.get(p.job, {})
	var tn: Array = jd.get("turno", [8, 17.5])
	var left := fposmod(float(tn[1]) - Clock.hour_f(), 24.0) * 60.0
	p.state = Person.AWAY
	p.away_until = Clock.minutes + clampf(left, 30.0, 14 * 60.0)
	p.label = "Trabalhando fora da cidade"
	p.bid = -1


func _come_back(p: Person, where := Vector3.INF) -> void:
	if where == Vector3.INF:
		var st: Dictionary = _pick(res.bus_stops)
		where = st["pos"] if st else res.spawn
	p.pos = where + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
	p.money += int((DB.jobs.get(p.job, {}) as Dictionary).get("salario", 90))
	p.state = Person.IDLE
	p.bid = -1
	p.floor_i = 0
	_go_home(p)


# ------------------------------------------------------------------ violência e medo

func scare(pos: Vector3, radius: float, kind: String, by_player := true) -> void:
	if life:
		# com o LifeSystem cada pessoa percebe e reage do jeito dela (na fatia e no mapa gerado)
		life.stimulus(kind, pos, {"radius": radius, "by_player": by_player})
		return
	for p: Person in people:
		if p.state == Person.DEAD or p.state == Person.AWAY or p.state == Person.RIDE:
			continue
		var d := p.pos.distance_to(pos)
		if d > radius:
			continue
		var brave := "corajoso" in p.traits
		p.fear = minf(p.fear + (0.5 if brave else 1.0), 1.0)
		if by_player:
			crime_seen.emit(p, kind, pos)
			p.remember(Clock.minutes, "Viu um(a) %s" % kind)
		if kind == "disparo" and by_player and p.weapon != "" and p.is_adult() and (brave or "malandro" in p.traits or p.job in ["vigilante", "policial", "policial_noite", "delegado"]):
			fight_back(p, pos)
			continue
		if not brave or d < 6.0:
			flee(p, pos)


## Saca a arma e revida contra quem atirou (GDD 16.2). O corpo na tela (NpcBody) mira e atira.
func fight_back(p: Person, at: Vector3) -> void:
	_release(p)
	p.talk_to = -1
	p.goal = {"act": "revidar", "pos": at, "bid": -1, "floor": 0}
	p.state = Person.ACT
	p.act_until = Clock.minutes + 3.0
	p.pose = "em_pe"
	p.running = false
	p.label = "Revidando"
	p.say(_line("agredido"), 2.0)


func flee(p: Person, from: Vector3) -> void:
	_release(p)
	if p.talk_to >= 0:
		p.talk_to = -1
	var away := p.pos - from
	away.y = 0
	if away.length() < 0.1:
		away = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
	var q := p.pos + away.normalized() * 35.0
	p.goal = {"act": "fugir", "pos": q, "bid": -1, "floor": 0}
	p.path = nav.path(p.pos, p.bid, p.floor_i, q, -1, 0)
	p.path_i = 0
	p.state = Person.FLEE
	p.running = true
	p.pose = "correr"
	p.label = "Fugindo"
	if p.line == "":
		p.say(_line("panico"), 3.0)


## Dano numa pessoa. Passa pelo ActionGate: criança não recebe dano nenhum (só se assusta e
## foge); adolescente nunca morre, cai nocauteado. Devolve o dano aplicado.
func hurt(p: Person, dmg: float, from: Vector3, by_player := true, action := "soco") -> float:
	if p.state == Person.DEAD:
		return 0.0
	var actor: Variant = {"age": 31, "player": true} if by_player else {"age": 30}
	if not ActionGate.allows(action, actor, p):
		p.fear = 1.0
		if p.goal.get("act", "") != "nocaute":
			flee(p, from)
		return 0.0
	var applied := ActionGate.cap_damage(p, p.health, dmg)
	p.health -= applied
	if life and applied > 0.0:
		life.stimulus("agressao", p.pos, {"by_player": by_player, "victim": p.id})
	if p.health <= 0.0:
		kill(p, by_player)
	elif p.health <= 1.0 and ActionGate.band(p.age) == "adolescente":
		knock_out(p)
	else:
		p.say(_line("agredido"), 3.0)
		flee(p, from)
	return applied


## Derrubado (empurrão forte, carro, objeto): fica no chão uns instantes e levanta.
func fall_down(p: Person, minutes := 4.0) -> void:
	_release(p)
	p.talk_to = -1
	p.goal = {"act": "caido_chao", "bid": p.bid, "floor": p.floor_i}
	p.state = Person.ACT
	p.act_until = Clock.minutes + minutes
	p.pose = "caido"
	p.seat = 0.0
	p.running = false
	p.label = "Caído"


## Quem anda armado (GDD 16.3, `porte` em data/weapons.json): só adultos, por emprego e traço.
func _arm_people() -> void:
	var porte: Dictionary = DB.arms.get("porte", {})
	for p: Person in people:
		if not p.is_adult():
			continue
		var spec: Dictionary = (porte.get("empregos", {}) as Dictionary).get(p.job, porte.get("padrao", {}))
		for t in p.traits:
			var ts: Dictionary = (porte.get("tracos", {}) as Dictionary).get(t, {})
			if ts.size() > 0 and rng.randf() < float(ts.get("chance", 0.0)):
				spec = {"chance": 1.0, "armas": ts["armas"]}
		var list: Array = spec.get("armas", [])
		if list.size() > 0 and rng.randf() < float(spec.get("chance", 0.0)):
			p.weapon = String(list[rng.randi() % list.size()])


## Ferido grave (tiro, facada, membro perdido): cai, sangra, rasteja e pede ajuda até ser
## socorrido ou morrer (GDD cap. 4.3). Quem decide a morte é o sangramento (`Wounds`).
func wound_down(p: Person) -> void:
	if not ActionGate.allows("tiro", {"age": 30}, p):
		knock_out(p)
		return
	_release(p)
	p.talk_to = -1
	p.goal = {"act": "ferido_grave", "bid": p.bid, "floor": p.floor_i}
	p.state = Person.ACT
	p.act_until = Clock.minutes + 600.0
	p.pose = "caido"
	p.seat = 0.0
	p.running = false
	p.label = "Ferido grave"
	p.fear = 1.0
	p.say(_line("agredido"), 4.0)


## Cai e fica um tempo no chão; depois levanta com pouca vida e vai embora.
func knock_out(p: Person, minutes := 25.0) -> void:
	_release(p)
	p.talk_to = -1
	p.health = maxf(p.health, 1.0)
	p.goal = {"act": "nocaute", "bid": p.bid, "floor": p.floor_i}
	p.state = Person.ACT
	p.act_until = Clock.minutes + minutes
	p.pose = "caido"
	p.seat = 0.0
	p.running = false
	p.label = "Nocauteado"
	p.line = ""
	p.remember(Clock.minutes, "Apanhou e desmaiou")


func kill(p: Person, by_player := true) -> void:
	if not ActionGate.allows("matar", {"age": 31, "player": true} if by_player else {"age": 30}, p):
		return
	_release(p)
	p.state = Person.DEAD
	p.pose = "morto"
	p.health = 0.0
	p.label = "Morto"
	p.killed_by_player = by_player
	p.line = ""
	for oid in p.rel:
		# -1 identifica o jogador. A família da região usa by_id no RegionSim.
		if oid < 0 or oid >= people.size() or p.has_meta("regiao"):
			continue
		var o: Person = people[oid]
		if o.state != Person.DEAD and p.rel[oid]["tipo"] in ["conjuge", "filho", "filha", "pai", "mae", "irmao", "irma"]:
			o.needs["diversao"] = 0.0
			o.needs["social"] = 0.1
			o.remember(Clock.minutes, "Perdeu %s" % p.full_name())
	person_died.emit(p)


func near(pos: Vector3, radius: float) -> Array:
	var out: Array = []
	for p: Person in people:
		if p.state != Person.AWAY and p.pos.distance_to(pos) <= radius:
			out.append(p)
	return out


## Tem alguém por perto para ouvir? Sozinho ninguém fala em voz alta o que está pensando.
func has_company(p: Person, radius := 7.0) -> bool:
	for o: Person in near(p.pos, radius):
		if o != p and o.alive() and o.bid == p.bid and absf(o.pos.y - p.pos.y) < 1.8 and String(o.goal.get("act", "")) != "dormir":
			return true
	return false


func household_of(p: Person) -> Array:
	if p.household < 0:
		return []
	return (households[p.household]["members"] as Array).map(func(i: int) -> Person: return people[i])


# ------------------------------------------------------------------ gente de fora (trânsito)

## Quem passa de carro, moto, caminhão ou ônibus pela cidade e mora em outro bairro ou cidade do
## mapa: gente de verdade da simulação (nome, família, idade, corpo, emprego e uniforme), que
## fica "fora" (AWAY) quando não está num veículo daqui e volta a ser usada na próxima viagem.
func make_visitor(age_lo: int, age_hi: int, job: String, origin: String, surname := "", sex := "") -> Person:
	var sx := sex if sex != "" else ("m" if rng.randf() < 0.5 else "f")
	var p := _make_person(sx, rng.randi_range(age_lo, age_hi), surname if surname != "" else _family_name(), null, null)
	p.origin = origin
	p.home_bid = -1
	p.state = Person.AWAY
	p.away_until = 1e12
	p.label = "Fora da cidade (mora em %s)" % origin
	if job != "":
		_give_job(p, job, -1)
	return p


func make_relative(of: Person, tipo: String) -> Person:
	## Cônjuge, filho, filha, irmão ou amigo de quem já existe (mesma origem, laço criado).
	var age := of.age
	var sex := "m" if rng.randf() < 0.5 else "f"
	var surname := of.last
	match tipo:
		"conjuge":
			age = clampi(of.age + rng.randi_range(-6, 6), 18, 90)
			sex = "f" if of.sex == "m" and rng.randf() < 0.9 else ("m" if of.sex == "f" and rng.randf() < 0.9 else of.sex)
		"filho":
			age = clampi(of.age - rng.randi_range(20, 36), 0, 40)
		"amigo":
			age = clampi(of.age + rng.randi_range(-8, 8), 14 if of.age < 20 else 18, 85)
			surname = ""
	if age < 0:
		age = 0
	var p := make_visitor(age, age, "", of.origin, surname, sex)
	if p.age >= 6 and p.age <= 17:
		_give_job(p, "estudante", -1)
	match tipo:
		"conjuge":
			_link(of, p, "conjuge", 0.7)
		"filho":
			_link(of, p, "filho" if p.sex == "m" else "filha", 0.85)
			_link(p, of, "pai" if of.sex == "m" else "mae", 0.85)
		"amigo":
			_link(of, p, "amigo", 0.6)
	return p


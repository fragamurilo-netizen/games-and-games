extends RefCounted
## Cada filho tem uma ficha persistente. Os IDs de SimWorld são transitórios e
## só existem para quem já circula pelo bairro. A ordem de entrada é estável.

var residents := {}
var _home := -1


func create(plan: Dictionary, game: Node, day: int, index: int) -> Dictionary:
	var born: bool = plan.etapa == "gestacao"
	var factory := SimWorld.new()
	factory.rng.seed = hash([DB.cfg("semente", 2026), day, index, plan.par])
	var sex := "f" if factory.rng.randf() < 0.5 else "m"
	var parent := Person.new()
	parent.looks = game.player.looks
	var other := Person.new()
	other.looks = plan.aparencia
	var surname: String = plan.sobrenome
	if surname == "":
		surname = factory._family_name()
	var p := factory._make_person(sex, int(plan.idade), surname, parent if born else null, other if born else null)
	factory.free()
	return {"chave": index, "nome": p.first, "sobrenome": p.last, "sexo": p.sex,
		"aparencia": p.looks, "tracos": p.traits, "necessidades": p.needs,
		"idade": p.age, "chegada": day, "aniversario": day, "par": int(plan.par),
		"origem": "nascimento" if born else "adocao", "guarda": "casa", "fora": false,
		"afeto": 65, "cuidado": 85, "nota": 7, "ultima": day, "atividades": {},
		"reuniao": day + 7, "aviso": false, "memoria": [], "luto": -1, "morto": false}


func capture(rows: Array) -> void:
	for row: Dictionary in rows:
		var p: Person = residents.get(int(row.chave))
		if p:
			row.necessidades = p.needs
			row.memoria = p.memory
			row.saude = p.health
			row.morto = not p.alive()


func restore(rows: Array, w: SimWorld, school_age: int) -> void:
	# Aplicar outro save na mesma partida não pode trocar os índices usados por
	# rotas e memórias. Retire da circulação apenas quem saiu do núcleo salvo.
	for key: int in residents.keys():
		var p: Person = residents[key]
		var row: Dictionary = rows[key] if key < rows.size() else {}
		if not row.is_empty() and not row.morto and int(row.idade) >= school_age and p.first == row.nome and p.last == row.sobrenome and p.alive():
			p.memory = row.memoria
			p.needs = row.necessidades
			p.health = float(row.get("saude", 100))
			continue
		w._release(p)
		p.state = Person.AWAY
		p.away_until = 1.0e12
		p.job = ""
		p.goal = {}
		p.talk_to = -1
		for oid: int in p.rel:
			if oid >= 0 and oid < w.people.size():
				w.people[oid].rel.erase(p.id)
		p.rel.clear()
		w.households[_home].members.erase(p.id)
		residents.erase(key)


func sync(row: Dictionary, game: Node, school_age: int, job: String) -> void:
	var w: SimWorld = game.sim
	var key := int(row.chave)
	var p: Person = residents.get(key)
	var age := int(row.idade)
	if age < school_age or row.morto or not game.household.home:
		return
	var added := p == null
	if added:
		if _home < 0:
			_home = w.households.size()
			w.households.append({"id": _home, "bid": w.player_home.bid, "unit": w.player_home.unit,
				"members": [], "name": row.sobrenome})
		p = Person.new()
		p.id = w.people.size()
		p.household = _home
		p.home_bid = int(w.player_home.bid)
		p.home_unit = w.player_home.unit
		p.set_meta("filho_jogador", key)
		p.sim_t = Clock.minutes
		for sibling_id: int in w.households[_home].members:
			var sibling: Person = w.people[sibling_id]
			sibling.rel[p.id] = {"tipo": "irmao", "afeto": 0.7}
			p.rel[sibling.id] = {"tipo": "irmao", "afeto": 0.7}
		w.people.append(p)
		w.households[_home].members.append(p.id)
		residents[key] = p
		p.first = row.nome
		p.last = row.sobrenome
		p.sex = row.sexo
		p.looks = row.aparencia.duplicate(true)
		p.traits = row.tracos
		p.needs = row.necessidades
		p.memory = row.memoria
		p.health = float(row.get("saude", 100))
		# Relações entre dois NPCs só indexam o mesmo SimWorld.
		var partner_id := int(row.par)
		if partner_id >= 0 and partner_id < p.id:
			var parent: Person = w.people[partner_id]
			parent.rel[p.id] = {"tipo": "filho", "afeto": 0.8}
			p.rel[parent.id] = {"tipo": "mae" if parent.sex == "f" else "pai", "afeto": 0.8}
	if added or p.age != age:
		p.age = age
		p.looks.idade = age
		p.looks.altura = Anatomy.height_for(p.sex, age, float(p.looks.corpo.altura_z))
		p.looks_rev += 1
		if age < ActionGate.ADULT_MIN and w.school_bid >= 0:
			w._give_job(p, job, w.school_bid)
		elif p.job == job:
			p.job = ""
			p.work_bid = -1
			p.in_uniform = false
			p.work_looks = {}
	p.rel[Mind.PLAYER] = {"tipo": "mae" if game.player.looks.get("sexo") == "f" else "pai",
		"afeto": float(row.afeto) / 100.0}
	if row.fora and p.state != Person.AWAY:
		if p.state in [Person.RIDE, Person.FLEE, Person.DEAD] or not p.swim.is_empty():
			return
		w._release(p)
		p.state = Person.AWAY
		p.away_until = 1.0e12
		p.goal = {}
		p.path = PackedVector3Array()
		p.talk_to = -1
		p.label = "Com a família"
	elif not row.fora and (added or (p.state == Person.AWAY and p.away_until >= 1.0e12)):
		p.away_until = 0.0
		w._place_at_home(p)

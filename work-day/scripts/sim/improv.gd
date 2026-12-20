extends RefCounted
## Improvisos do chefe. O deslocamento pode ser interrompido sem custo. O caixa
## e os participantes só ficam comprometidos quando a apresentação começa.
const PRINTER_USER := "_chefe_improviso"
var data: Dictionary = DB._read("improv.json", {})
var actions: Array[Dictionary] = []
var active: Dictionary = {}
var last: Dictionary = {}
var released := false
var shortened := false
var _index := {}
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref() if _office != null else null
var _counts := {}
var _next := {}
var _locked: Array[String] = []
var _rng := RandomNumberGenerator.new()


func setup(s: OfficeSim) -> void:
	_office = weakref(s)
	_rng.seed = hash("improv|" + str(s.rng.seed) + "|" + str(s.company.id))
	actions.assign(data.actions)
	for action: Dictionary in actions:
		_index[action.id] = action


func new_day() -> void:
	released = false
	shortened = false
	_counts.clear()
	_next.clear()
	last = {}


func _free(e: Employee) -> bool:
	if e == null or e.status != "presente" or e.sai_cedo or e.ocupado_chefe or e.talking or e.partner != null:
		return false
	if e.mente.has("waiting_for") or e.mente.has("abordagem") or e.mente.has("listener"):
		return false
	if e.moving and (e.slot.is_empty() or e.slot.get("tag") not in ["chefe", "trabalhar"] or e.pos.distance_to(e.slot.pos) > 1.8):
		return false
	if e.doing("chorar") or e.doing("visitar_rh") or e.doing("banheiro") or e.act.get("onde") == "fora":
		return false
	if sim._coffee_active() and sim.coffee_order.employee == e.id:
		return false
	var room := sim.layout.room_at(_site(e))
	return room != "" and not OfficePerception._private_room(sim.layout, room)


static func _site(e: Employee) -> Vector3:
	return e.slot.pos if e.moving else e.pos


func targets() -> Array[Employee]:
	var out: Array[Employee] = []
	for e: Employee in sim.staff:
		if _free(e):
			out.append(e)
	return out


func _audience(pool: Array[Employee], center: Vector3, local: bool, arriving: bool) -> Array[String]:
	var ids: Array[String] = []
	for e: Employee in pool:
		if arriving and e.moving:
			continue
		if local and (_site(e).distance_squared_to(center) > 49.0 or sim.layout.room_at(_site(e)) != sim.layout.room_at(center)):
			continue
		ids.append(e.id)
	return ids


func _focus(pool: Array[Employee]) -> Employee:
	# O grupo mais próximo ganha prioridade se houver pelo menos duas pessoas.
	var best: Employee
	var score := -INF
	for e: Employee in pool:
		var crowd := _audience(pool, _site(e), true, false).size()
		var value := minf(crowd, 2) * 50.0 - _site(e).distance_to(sim.boss.pos)
		if value > score:
			score = value
			best = e
	return best


func _reason(id: String, cost: int, duration: int, approaching: bool) -> String:
	if not approaching and (not sim.boss.task.is_empty() or sim.boss.talking or sim.boss.moving):
		return "Conclua a ação atual primeiro."
	if sim.day_over or sim.boss.get("offsite", false) or not sim.pending_event.is_empty() or released:
		return "O escritório está indisponível agora."
	if sim.hour + duration / 60.0 >= float(sim._cfg_t.get("fecha", 20.0)):
		return "Não há tempo antes de o prédio fechar."
	if sim._coffee_active():
		return "Aguarde ou cancele o pedido de café."
	if id == "release" and (sim.hour < 10.0 or sim.hour >= 17.5):
		return "Disponível das 10h às 17h30."
	if id == "release" and shortened:
		return "O expediente de hoje já foi encurtado."
	if float(_next.get(id, -1)) > sim.abs_min:
		return "Espere %d min para repetir." % ceili(_next[id] - sim.abs_min)
	if cost > 0 and sim.money < cost:
		return "Sem caixa para cobrir o custo."
	return ""


func preview(id: String, target := "", choice := 0) -> Dictionary:
	return _plan(id, target, choice, false)


## O papel só sai da máquina reservada. Durante a caminhada outra pessoa
## ainda pode usar a impressora, por isso revalidamos antes de cobrar.
func _printer(arriving: bool) -> Dictionary:
	var best := {}
	var distance := INF
	var pos: Vector3 = sim.boss.pos
	for slot: Dictionary in sim.layout.slots_by_tag("imprimir"):
		if sim.reserved.has(slot.i):
			continue
		var d := pos.distance_to(slot.pos)
		if d < distance and (not arriving or d < 0.24) and sim._service_reachable(pos, slot.pos):
			best = slot
			distance = d
	return best


func _plan(id: String, target: String, choice: int, arriving: bool) -> Dictionary:
	var plan := {"reason": "Opção indisponível.", "cost": 0, "duration": 0, "people": [], "risk": ""}
	var action: Dictionary = _index.get(id, {})
	if action.is_empty() or choice < 0 or choice >= action.choices.size():
		return plan
	var option: Dictionary = action.choices[choice]
	plan.risk = option.risk
	plan.cost = int(option.cost) + int(option.get("each", 0)) * sim.active_staff().size()
	plan.duration = int(option.duration)
	plan.reason = _reason(id, plan.cost, plan.duration, arriving)
	if plan.reason != "":
		return plan
	var pool := targets()
	var focus: Employee = sim.by_id.get(target) if action.target else _focus(pool)
	if action.target and (not pool.has(focus) or (arriving and focus.moving)):
		plan.reason = "Escolha alguém disponível no escritório."
		return plan
	if focus == null:
		plan.reason = "Aguarde a equipe chegar ou terminar o que está fazendo."
		return plan
	var center: Vector3 = sim.boss.pos if arriving else _site(focus)
	if id == "printer":
		plan.fixture = _printer(arriving)
		if plan.fixture.is_empty():
			plan.reason = data.results.printer_busy
			return plan
		# A impressora fica numa sala de apoio. A circular é da equipe
		# mais próxima dela, não apenas de quem entrou nessa sala.
		var d := INF
		for e: Employee in pool:
			if arriving and e.moving:
				continue
			var gap := _site(e).distance_to(plan.fixture.pos)
			if gap < d:
				d = gap
				center = _site(e)
	if arriving and action.target and center.distance_to(focus.pos) > 1.85:
		plan.reason = "A pessoa já saiu desse lugar."
		return plan
	plan.focus = focus.id
	plan.people = _audience(pool, center, action.local, arriving)
	if plan.people.is_empty() or (action.target and not plan.people.has(target)):
		plan.reason = "Não há participantes disponíveis aqui."
	if int(_counts.get(id, 0)) > 0 and id != "bonus":
		plan.risk = "Alto"
	return plan


static func _clean(message: String) -> String:
	var text := ""
	for ch in message.left(512):
		var code := ch.unicode_at(0)
		if code in [91, 93, 123, 125] or (code >= 0x200B and code <= 0x200F) or (code >= 0x202A and code <= 0x202E):
			continue
		if code <= 32 or (code >= 127 and code <= 160) or code in [0x2028, 0x2029]:
			if not text.is_empty() and not text.ends_with(" "):
				text += " "
		else:
			text += ch
		if text.length() >= 88:
			break
	return text.strip_edges()


func _ground(pos: Vector3) -> bool:
	var cell := sim.layout.to_cell(pos)
	return sim.layout.nav.is_in_boundsv(cell) and not sim.layout.nav.is_point_solid(cell)


func _unoccupied(point: Vector3) -> bool:
	for e: Employee in sim.staff:
		if e.present() and e.pos.distance_squared_to(point) < 0.48:
			return false
	return true


func _spot(center: Vector3) -> Vector3:
	var dir: Vector3 = ((sim.boss.pos as Vector3) - center).normalized()
	if dir.length_squared() < 0.5:
		dir = Vector3.BACK
	for distance: float in [1.25, 1.6, 0.95]:
		for step: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6]:
			var point := center + dir.rotated(Vector3.UP, step * PI / 6.0) * distance
			if _ground(point) and _unoccupied(point) and sim.layout.room_at(point) == sim.layout.room_at(center):
				return point
	return Vector3.INF


func _basket(pos: Vector3) -> Vector3:
	for distance: float in [2.65, 2.0, 1.5]:
		for step in 16:
			var point := pos + Vector3.BACK.rotated(Vector3.UP, TAU * step / 16.0) * distance
			if _ground(point) and _unoccupied(point) and sim.layout.room_at(point) == sim.layout.room_at(pos) and sim.layout._clear(pos, point):
				return point
	return Vector3.INF


func start(id: String, target := "", choice := 0, message := "") -> String:
	var plan := preview(id, target, choice)
	if plan.reason != "":
		return plan.reason
	var action: Dictionary = _index[id]
	var focus: Employee = sim.by_id[plan.focus]
	var dest: Vector3 = plan.fixture.pos if id == "printer" else _spot(_site(focus))
	if not dest.is_finite() or not sim._service_reachable(sim.boss.pos, dest):
		return "Não há espaço livre para a apresentação."
	var task := {"acao": "improv", "id": id, "choice": choice, "target": target if action.target else "",
		"message": _clean(message) if id == "announcement" else "", "limit": sim.abs_min + 45.0, "quote": plan.cost}
	if id == "sport":
		task.basket = _basket(dest)
		if not task.basket.is_finite():
			return "Sem espaço para o cesto. Aproxime-se de uma área livre."
	sim.boss.task = task
	sim._boss_route(dest)
	return ""


func begin(task: Dictionary) -> void:
	var plan := _plan(task.id, task.target, task.choice, true)
	if plan.cost > task.quote:
		plan.reason = "A folha mudou. Confira o novo custo antes de confirmar."
	if plan.reason != "":
		sim.boss.task = {}
		sim._feed(plan.reason)
		return
	var action: Dictionary = _index[task.id]
	var option: Dictionary = action.choices[task.choice]
	var focus: Employee = sim.by_id[plan.focus]
	var point: Vector3 = task.get("basket", focus.pos)
	var direction: Vector3 = point - sim.boss.pos
	var line := str(option.get("local_lines", {}).get(sim.company.id, option.line))
	line = line.format({"nome":focus.apelido, "musica":focus.vida.get("musica", "pop")})
	if task.id == "printer":
		task.slot = plan.fixture
		task.service_stage = "using"
		sim.reserved[task.slot.i] = PRINTER_USER
		direction = Vector3.BACK.rotated(Vector3.UP, task.slot.yaw)
		point = sim.boss.pos + direction * 0.65
	if task.message != "":
		line = task.message
	var hits: Array[bool] = []
	if task.id == "sport":
		for shot in (1 if task.choice == 0 else 3):
			hits.append(_rng.randf() < 0.57)
	active = {"id": task.id, "name": action.name, "target": task.target, "choice": task.choice, "position": point,
		"started": sim.abs_min, "end": sim.abs_min + plan.duration, "duration": plan.duration, "cost": plan.cost,
		"people": plan.people, "reactions": {}, "hits": hits, "line": line, "option": option}
	if task.id == "printer":
		active.fixture = task.slot.i
	sim.boss.moving = false
	sim.boss.talking = true
	sim.boss.pose = "em_pe_falando"
	sim.boss.yaw = atan2(direction.x, direction.z)
	sim.money -= plan.cost
	sim.report.custos += plan.cost
	sim._boss_say(line)
	sim._feed("%s · %s" % [option.name, line], "info", task.target)
	var pressure := sim._pressure()
	for id: String in active.people:
		var e: Employee = sim.by_id[id]
		e.ocupado_chefe = true
		_locked.append(id)
		active.reactions[id] = _reaction(e, pressure)
	_counts[task.id] = int(_counts.get(task.id, 0)) + 1
	_next[task.id] = active.end + 25.0


func visual(id: String) -> Dictionary:
	if active.is_empty():
		return {}
	var chief := id in ["boss", "chefe"]
	if not chief and not active.reactions.has(id):
		return {}
	return {"kind": active.id, "role": "boss" if chief else ("target" if active.target == id else "audience"),
		"elapsed": sim.abs_min - active.started, "duration": active.duration, "choice": active.choice,
		"position": active.position if chief else sim.boss.pos, "reaction": active.reactions.get(id, "neutral"), "hits": active.hits}


func _reaction(e: Employee, pressure: float) -> String:
	var spotlight := 0.0
	var action: Dictionary = _index[active.id]
	var highlight: bool = active.target == e.id
	if active.option.get("insult", false):
		var friendship: float = sim.social.feelings.read(e, sim.by_id[active.target]).sympathy if not highlight else 0.0
		spotlight = -0.35 - e.t("orgulho") * 0.55 if highlight else -e.t("empatia") * 0.30 - friendship * 0.4
	elif highlight:
		spotlight = (e.t("sociabilidade") - 0.45) * 0.9 if active.id == "party" else 0.30
	elif active.id == "trophy":
		spotlight = sim.social.feelings.read(e, sim.by_id[active.target]).sympathy * 0.4 - e.t("ambicao") * 0.2
	if active.id in ["radio", "birthday"]:
		var person: Employee = sim.by_id[active.target]
		if highlight:
			# Um bilhete à mesa e um solo em público pesam de maneira diferente.
			spotlight = (e.t("sociabilidade") - 0.48) * 1.55 if active.choice == 1 else 0.32
		else:
			spotlight = sim.social.feelings.read(e, person).sympathy * 0.56
		if active.id == "radio" and e.vida.get("musica", "") == person.vida.get("musica", "-"):
			spotlight += 0.18
	elif active.id == "printer" and active.choice == 1:
		spotlight = -0.37 * e.t("disciplina") - 0.16 * pressure
	var hobby := 0.0
	for tag: String in action.hobbies:
		if tag in e.vida.get("gostos", []):
			hobby = 0.38
			break
	if "silencioso" in e.vida.get("manias", []) and (active.id in ["party", "dance", "meeting", "radio"] or (active.id == "birthday" and active.choice == 1)):
		hobby -= 0.25
	var result := 0.0
	if active.id == "sport":
		result = 0.20 if active.hits.count(true) > active.hits.size() / 2.0 else -0.12
	var score := sim.formula(data.formula, {"base": float(active.option.base), "social": e.t("sociabilidade"),
		"warmth": e.v("simpatia"), "mood": e.v("humor"), "stress": e.v("estresse"), "discipline": e.t("disciplina"),
		"pressure": pressure, "hobby": hobby, "spotlight": spotlight, "result": result,
		"repeats": int(_counts.get(active.id, 0)), "fatigue": mini(4, int(e.mente.get("improv_today", 0)))})
	return "laugh" if score >= 0.19 else ("annoyed" if score < -0.12 else "neutral")


func tick() -> void:
	if active.is_empty():
		return
	if active.id == "printer" and sim.abs_min - active.started >= 1.05:
		# A folha já passou da bandeja para a mão da chefia.
		sim.boss.task.erase("service_stage")
	if not active.has("replied") and sim.abs_min >= active.started + active.duration * 0.54:
		active.replied = true
		_reply()
	if sim.abs_min >= active.end:
		_finish()


func _reply() -> void:
	var speakers: Array[String] = []
	if active.target != "":
		speakers.append(active.target)
	for mood: String in ["laugh", "annoyed", "neutral"]:
		var speaker: Variant = active.reactions.find_key(mood)
		if speaker != null and not speakers.has(speaker):
			speakers.append(speaker)
	for i in mini(2, speakers.size()):
		var e: Employee = sim.by_id[speakers[i]]
		if e.gone():
			continue
		var reaction := str(active.reactions[e.id])
		if e.id == active.target and active.option.get("insult", false) and reaction == "annoyed":
			reaction = "insult"
		var lines: Array = data.replies[reaction]
		var custom: bool = reaction == "laugh" and int(_counts[active.id]) == 1
		var line := str(active.option.reply if custom else lines[_rng.randi_range(0, lines.size() - 1)])
		if e.id == active.target and active.id in ["radio", "birthday"] and reaction == "annoyed" and active.choice == 1:
			line = data.results.quiet if active.id == "birthday" else data.results.no_solo
		sim._say(e, line)


func _effects(e: Employee, reaction: String) -> void:
	for metric: String in data.effects[reaction]:
		e.add(metric, data.effects[reaction][metric])
	var highlight: bool = active.target == e.id
	if highlight and active.option.get("insult", false) and reaction == "annoyed":
		e.add("respeito", -8)
		e.add("medo", 6)
		if e.t("orgulho") > 0.65 or e.v("estresse") > 0.65 or e.ultima("improv_insult") >= 0.0:
			sim._complaint(e, false)
		e.registrar("improv_insult", sim.abs_min)
		NpcMind.remember(e, sim.day, sim.abs_min, "humilhar", -0.80, 1.4, true)
		sim.social.feelings.after_manager(e, "humilhar")
	if active.id == "birthday":
		e.add("fome", -25 if highlight else -11)
		if highlight:
			e.lembrar(sim.day, data.results.memory_card if active.choice == 0 else data.results.memory_surprise)
			if reaction == "laugh":
				e.add("satisfacao", 5)
	elif active.id == "radio" and reaction == "laugh":
		e.add("energia", 5)
		if highlight and "musica" not in e.conhecidos:
			e.conhecidos.append("musica")
	elif active.id == "printer" and reaction == "laugh":
		e.add("motivacao", 4)
	elif active.id == "party":
		e.add("fome", -22 if active.choice == 0 else -6)
	elif active.id == "mimic" and active.choice == 0 and reaction == "laugh":
		e.add("medo", -5)
	elif active.id == "trophy" and highlight and active.choice == 0:
		e.add("motivacao", 8)
	elif active.id == "game" and reaction == "laugh":
		e.add("energia", 4)
	elif active.id == "dance" and reaction == "laugh":
		e.add("energia", -3)
	e.registrar("improv_" + str(active.id), sim.abs_min)
	e.mente.improv_today = int(e.mente.get("improv_today", 0)) + 1


func _celebration() -> String:
	var person: Employee = sim.by_id[active.target]
	var note := str(data.results.on_air if active.id == "radio" else data.results.wish) % person.apelido
	if person.gone() or active.reactions[person.id] != "laugh":
		return note
	# Duas pessoas que curtiram juntas passam a se dar melhor. Uma pessoa
	# irritada ou que já estabeleceu um limite não entra nessa aproximação.
	for id: String in active.people:
		if id == person.id or active.reactions[id] != "laugh":
			continue
		var other: Employee = sim.by_id[id]
		var bond := sim.social.feelings.read(other, person)
		if other.gone() or bond.blocked or bond.boundary:
			continue
		if active.id == "radio" and active.choice == 0 and person.vida.get("musica", "") != other.vida.get("musica", "-"):
			continue
		var delta := 3.0 if active.choice else 2.0
		person.add_rel(id, "amizade", delta)
		other.add_rel(person.id, "amizade", delta)
		if active.id == "radio":
			other.lembrar(sim.day, str(data.results.dedication) % person.apelido)
	return note


func _result() -> String:
	match active.id:
		"birthday", "radio":
			return _celebration()
		"printer":
			return str(data.results.printer_praise if active.choice == 0 else data.results.printer_jam)
		"sport":
			return str(data.results.score) % [active.hits.count(true), active.hits.size()]
		"meeting":
			var votes := 0
			for id: String in active.people:
				votes += absi(hash(id + active.option.name)) % 2
			var other: int = active.people.size() - votes
			if votes == other:
				return str(data.results.tied)
			return str(data.results.vote) % [active.option.options[0 if votes > other else 1], maxi(votes, other), mini(votes, other)]
		"game", "dance":
			if active.choice == 1:
				var winner: Employee
				var best := -INF
				for id: String in active.people:
					var e: Employee = sim.by_id[id]
					if e.gone() or active.reactions[id] == "annoyed":
						continue
					var score := e.v("energia") + _rng.randf() + (0.6 if active.reactions[id] == "laugh" else 0.0)
					if score > best:
						best = score
						winner = e
				if winner != null:
					winner.add("motivacao", 8)
					winner.lembrar(sim.day, data.results.memory)
					return str(data.results.winner) % winner.apelido
				var refund := int(active.option.get("prize", 0))
				sim.money += refund
				sim.report.custos -= refund
				active.cost -= refund
				return str(data.results.empty)
	return ""


func send_home(e: Employee) -> void:
	e.sai_cedo = true
	if e.status == "presente" and not e.ocupado_chefe:
		sim._go_home(e)
	elif e.status == "fora":
		# Quem está almoçando fora já pode seguir direto para casa.
		sim._release(e)
		sim._departed_today[e.id] = true
		e.status = "casa"


func _policy() -> void:
	if active.id == "bonus":
		for e: Employee in sim.active_staff():
			e.add("estresse", -5)
			e.add("motivacao", 8 if active.choice else 3)
			e.add("satisfacao", 5 if active.choice else 2)
			e.lembrar(sim.day, str(data.results.payment) % int(active.option.each))
	elif active.id == "release":
		shortened = true
		released = active.choice == 1
		for e: Employee in sim.active_staff():
			e.hora_extra = false
			e.saida_h = maxf(sim.hour, e.saida_h - 1.0)
			if released or e.saida_h <= sim.hour:
				send_home(e)


func _finish() -> void:
	if active.id == "printer":
		var slot := int(active.fixture)
		if sim.reserved.get(slot) == PRINTER_USER:
			sim.reserved.erase(slot)
	var enjoyed := 0
	var annoyed := 0
	for id: String in _locked:
		var e: Employee = sim.by_id[id]
		e.ocupado_chefe = false
		if e.gone():
			continue
		var reaction := str(active.reactions[id])
		_effects(e, reaction)
		if reaction == "laugh":
			enjoyed += 1
		elif reaction == "annoyed":
			annoyed += 1
	_locked.clear()
	var balance := (enjoyed - annoyed) / float(active.people.size())
	if active.option.get("insult", false) and active.reactions.get(active.target) == "annoyed":
		balance = minf(-0.6, balance)
	sim.estilo = clampf(sim.estilo + 3.0 * balance, -100, 100)
	sim.ai.world.notice("boss_joke", null, {"topic": active.option.name, "people": active.people, "reactions": active.reactions,
		"target": active.target, "kind": active.id})
	var result := _result()
	_policy()
	var summary := str(data.results.summary) % [result, active.option.name, enjoyed, annoyed]
	last = {"id": active.id, "name": active.name, "summary": summary, "enjoyed": enjoyed, "annoyed": annoyed,
		"cost": active.cost, "people": active.people, "line": active.line, "hits": active.hits}
	active = {}
	sim.boss.talking = false
	sim.boss.pose = "em_pe"
	sim.boss.task = {}
	sim.boss.fala = ""
	sim._feed(summary, sim._kind_for(balance * 2.0))

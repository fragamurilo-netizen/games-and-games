extends RefCounted
## Rodas de conversa no mapa gerado. A cada meio segundo o LifeSystem traz só quem está
## na tela. A roda empresta a postura da pessoa, sem trocar seu destino nem estender a agenda.

class Circle:
	var people: Array[Person] = []
	var goals: Array[Dictionary] = []
	var poses: Array[String] = []
	var lines: Array = []
	var turn := 0
	var next := 0.0


var _active: Dictionary = {}       # centro do encontro ou número da saída em família -> Circle
var _rng := RandomNumberGenerator.new()
var _topics: Dictionary = {}
var _reach_sq := 0.0
var _pause := 0.0
var _limit := 0


func setup(cfg: Dictionary, seed_: int) -> void:
	_rng.seed = seed_
	_topics = cfg.get("assuntos", {})
	_reach_sq = pow(float(cfg.get("raio", 3.8)), 2.0)
	_pause = float(cfg.get("intervalo", 22.0))
	_limit = int(cfg.get("simultaneas", 3))


func step(seen: Array, now: float, seconds: float, rain: bool) -> int:
	for key in _active.keys():
		var c: Circle = _active[key]
		if rain or not _together(c, now):
			_finish(c)
			_active.erase(key)
		elif seconds >= c.next:
			if c.turn < c.lines.size():
				_speak(c, seconds, now)
			else:
				_finish(c)
				_active.erase(key)
	if rain or _active.size() >= _limit:
		return 0

	# Duas rodas próximas não se misturam. Na praia e na praça quem veio em família
	# só conversa com o próprio grupo. Nem todo mundo em volta participa de uma vez.
	var groups: Dictionary = {}
	for p: Person in seen:
		if not _available(p, now) or p.line != "" or now < (p.mind as Mind).chat_cd:
			continue
		var kind: String = p.goal["faz"]
		if not _topics.has(kind) or not _fits(p, kind, now):
			continue
		var place: Dictionary = p.goal["place"]
		var key: Variant = place.get("grupo") if kind in ["praia", "praca"] else place.get("encontro", place.get("centro"))
		if key == null or _active.has(key):
			continue
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(p)
	var started := 0
	for key in groups:
		var group: Array = groups[key]
		if group.size() < 2:
			continue
		var c := _invite(group)
		if c.people.size() < 2:
			continue
		c.lines = _topic(c.people[0])
		if c.lines.is_empty():
			continue
		for p: Person in c.people:
			c.goals.append(p.goal)
			c.poses.append(p.pose)
			p.goal["roda_ativa"] = true
			var m := p.mind as Mind
			m.chat_cd = now + _pause * _rng.randf_range(0.85, 1.25)
			m.last_topic = c.lines[0]
		_active[key] = c
		_speak(c, seconds, now)
		started += 1
		if _active.size() >= _limit:
			break
	return started


func _available(p: Person, now: float) -> bool:
	if not p.on_screen or p.state != Person.ACT or p.goal.get("act") != "lugar":
		return false
	if p.bid >= 0 or p.seat > 0.0 or p.fear > 0.25 or not p.swim.is_empty() or not p.ride.is_empty():
		return false
	var m := p.mind as Mind
	return m != null and not m.busy(now) and p.act_until > now


func _fits(p: Person, kind: String, now: float) -> bool:
	if p.act_until - now < 10.0 * Clock.rate:
		return false
	match kind:
		"brincar": return p.age >= 5 and p.is_child()
		"turma": return p.age >= 13 and p.age <= 19
		"praia", "praca": return p.age >= 5 and p.goal.place.get("junto", false)
		_: return p.is_adult()


func _invite(group: Array) -> Circle:
	# Extrovertidos costumam puxar o assunto. Escolhe até dois ouvintes ao alcance
	# de todos, sem fazer uma busca por todos os pares da praça.
	var c := Circle.new()
	var best := -INF
	var speaker: Person
	for p: Person in group:
		var m := p.mind as Mind
		var score := m.axis("extroversao") + _rng.randf() * 0.6
		if score > best:
			best = score
			speaker = p
	c.people.append(speaker)
	for p: Person in group:
		if p == speaker or p.goal.faz != speaker.goal.faz:
			continue
		var ok := true
		for q: Person in c.people:
			if p.pos.distance_squared_to(q.pos) > _reach_sq or absf(p.pos.y - q.pos.y) > 1.2:
				ok = false
			if (p.mind as Mind).opinion_of(q.id) < -0.3 or (q.mind as Mind).opinion_of(p.id) < -0.3:
				ok = false
		if ok:
			c.people.append(p)
			if c.people.size() == 3:
				break
	return c


func _topic(p: Person) -> Array:
	var topics: Array = _topics[p.goal.faz]
	var options: Array = []
	var previous: Array = []
	for item: Dictionary in topics:
		if item.has("horario") and not Clock.in_window(Clock.hour_f(), item.horario[0], item.horario[1]):
			continue
		if item.has("tempo") and (Weather.current == null or Weather.current.state != item.tempo):
			continue
		var lines: Array = item.falas
		if item.has("humor") and (p.mind as Mind).dominant() != item.humor:
			continue
		if lines[0] == (p.mind as Mind).last_topic:
			previous = lines
		elif item.has("humor"):
			return lines
		else:
			options.append(lines)
	return previous if options.is_empty() else options[_rng.randi() % options.size()]


func _together(c: Circle, now: float) -> bool:
	for i in c.people.size():
		var p := c.people[i]
		if not _available(p, now) or not is_same(p.goal, c.goals[i]):
			return false
		if p.line != "" and (i != (c.turn - 1) % c.people.size() or p.line != c.lines[c.turn - 1]):
			return false
		for j in i:
			if p.pos.distance_squared_to(c.people[j].pos) > _reach_sq:
				return false
	return true


func _speak(c: Circle, seconds: float, now: float) -> void:
	var speaker := c.people[c.turn % c.people.size()]
	var next := c.people[(c.turn + 1) % c.people.size()]
	var text: String = c.lines[c.turn]
	var duration := clampf(1.2 + text.length() * 0.048, 2.0, 3.8)
	for p in c.people:
		var other := next if p == speaker else speaker
		var d := other.pos - p.pos
		p.yaw = atan2(d.x, d.z)
		p.pose = "em_pe_falando" if p == speaker else "escutar"
		# A troca só conta como encontro depois que alguém responde.
		if c.turn == 1:
			var m := p.mind as Mind
			m.feel("alegria", 0.08)
			m.feel("tristeza", -0.06)
			for q in c.people:
				if q != p:
					m.met[q.id] = now
					m.shift_opinion(q.id, 0.025)
	speaker.say(text, duration)
	c.turn += 1
	c.next = seconds + duration + _rng.randf_range(0.25, 0.65)


func _finish(c: Circle) -> void:
	for i in c.people.size():
		var p := c.people[i]
		if i == (c.turn - 1) % c.people.size() and p.line == c.lines[c.turn - 1]:
			p.say("", 0.0)
		if is_same(p.goal, c.goals[i]):
			p.goal.erase("roda_ativa")
			if p.state == Person.ACT and p.goal.get("act") == "lugar":
				p.pose = c.poses[i]

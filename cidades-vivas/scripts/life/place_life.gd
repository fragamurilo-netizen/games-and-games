class_name PlaceLife
extends RefCounted
## O que cada um faz quando chega num lugar ao ar livre do mapa gerado e está na tela: troca de
## postura sem pressa (de pé, no celular, encostado, agachado, deitado na areia), olha para a roda,
## para a rua ou à toa, dá uma volta curta e volta, faz a caminhada em volta da praça, corre atrás
## da bola na pelada, brinca de pega-pega, e o ambulante anuncia o que vende. Quem está longe da
## vista só cumpre a agenda. Pesos e tempos em data/life/rotina.json ("lugares" e "ambulante").

var reg: RegionSim
var spots: Dictionary = {}
var amb: Dictionary = {}
var stats := {"posturas": 0, "voltas": 0, "pregoes": 0}
var _r := RandomNumberGenerator.new()


func setup(r: RegionSim, rotina: Dictionary) -> void:
	reg = r
	spots = rotina.get("lugares", {})
	amb = rotina.get("ambulante", {})
	_r.seed = 7717


func arrive(p: Person, place: Dictionary, until: float) -> void:
	var faz := String(place.get("faz", ""))
	if faz == "":                         # lugares da agenda antiga (LifeSystem.extend_plan)
		var lb := String(place.get("nome", ""))
		faz = "pelada" if lb == "Jogando bola" else ("caminhada" if lb.begins_with("Caminhando") else "praca")
	p.goal = {"act": "lugar", "place": place, "until": until, "faz": faz, "t": _r.randf_range(0.5, 5.0), "anchor": place["pos"], "k": p.id % 8}
	p.state = Person.ACT
	p.running = false
	if faz == "caminhada":
		p.goal["k"] = 0
		p.goal["t"] = 0.0
	_pose(p, faz)
	_face(p, place, faz)
	if faz == "piquenique":
		_share_food(p, int(place.grupo))


func _share_food(p: Person, group: int) -> void:
	# Só se abre a cesta depois de duas pessoas da casa chegarem de fato.
	# Reentrada na célula e volta da chuva não repetem a refeição.
	var together: Array[Person] = []
	for id: int in p.get_meta("familia", []):
		var q: Person = reg.by_id.get(id)
		if not q or not q.alive() or q.goal.get("faz") != "piquenique" or not q.goal.has("place"):
			continue
		if q.goal.place.get("grupo") == group and q.pos.distance_squared_to(p.pos) < 36.0:
			together.append(q)
	if together.size() < 2 or not together.any(func(q: Person) -> bool: return q.is_adult()):
		return
	var meal: Dictionary = spots.piquenique.necessidades
	for q: Person in together:
		if int(q.get_meta("lanche_em_familia", -1)) == Clock.day():
			continue
		q.set_meta("lanche_em_familia", Clock.day())
		for need: String in meal:
			q.needs[need] = minf(1.0, float(q.needs.get(need, 0.5)) + float(meal[need]))
		if q.mind:
			(q.mind as Mind).feel("alegria", 0.16)


func tick(p: Person, dt: float) -> void:
	var g: Dictionary = p.goal
	if g.has("roda_ativa") or float(g.get("conversando_ate", -1.0)) > Clock.minutes:
		return
	g["t"] = float(g["t"]) - dt
	if float(g["t"]) > 0.0:
		return
	var faz := String(g["faz"])
	var place: Dictionary = g["place"]
	if faz == "caminhada":
		_ring_walk(p, g)
		return
	if faz == "pelada":
		_chase(p, g)
		return
	var spec: Dictionary = spots.get(faz, spots.get("praca", {}))
	var tr: Array = spec.get("troca", [12, 30])
	g["t"] = _r.randf_range(float(tr[0]), float(tr[1]))
	if faz == "vender" and _r.randf() < 0.55:
		var lines: Array = p.get_meta("pregao_rua", amb.get("pregao", []))
		if not lines.is_empty():
			p.say(String(lines[_r.randi() % lines.size()]), 3.0)
			stats["pregoes"] += 1
	var anchor: Vector3 = g["anchor"]
	var rad := float(spec.get("raio", 4.0))
	var off := Vector2(p.pos.x - anchor.x, p.pos.z - anchor.z).length()
	if off > rad * 1.3 + 1.0:
		_go(p, anchor, false)
		return
	if not place.has("fachada") and _r.randf() < float(spec.get("volta", 0.2)):
		var a := _r.randf() * TAU
		var to := anchor + Vector3(cos(a), 0, sin(a)) * _r.randf_range(rad * 0.3, rad)
		_go(p, to, bool(spec.get("corre", false)) and p.age < 16 and _r.randf() < 0.7)
		stats["voltas"] += 1
		return
	_pose(p, faz, true)
	_face(p, place, faz)


func reached(p: Person) -> void:
	## Chegou no fim da volta curta: fica de novo, numa postura nova.
	var g: Dictionary = p.goal
	p.state = Person.ACT
	p.running = false
	p.path = PackedVector3Array()
	p.path_i = 0
	var faz := String(g.get("faz", "praca"))
	if faz == "caminhada" and Clock.minutes < float(g.get("until", 0.0)):
		if p.on_screen:
			_ring_walk(p, g)
		else:
			g["t"] = 0.0
		return
	if faz == "pelada":
		p.pose = "em_pe"
		p.seat = 0.0
		g["t"] = _r.randf_range(0.6, 2.2)
		_face_point(p, _ball(g["place"]))
		return
	g["t"] = _r.randf_range(4.0, 14.0)
	_pose(p, faz)
	_face(p, g["place"], faz)


# ------------------------------------------------------------------ jeitos de estar

func _pose(p: Person, faz: String, changing := false) -> void:
	var spec: Dictionary = spots.get(faz, spots.get("praca", {}))
	var list: Array = spec.get("crianca", spec.get("posturas", [])) if p.age < 13 else spec.get("posturas", [])
	if list.is_empty():
		list = [["em_pe", 1]]
	var tot := 0.0
	# Quando decide mudar de postura, sorteia entre as outras opções
	# sem alterar os pesos relativos de cada atividade.
	var previous := p.pose if changing and list.size() > 1 else ""
	for e: Array in list:
		if e[0] != previous:
			tot += float(e[1])
	var x := _r.randf() * tot
	var pose := "em_pe"
	for e: Array in list:
		if e[0] == previous:
			continue
		x -= float(e[1])
		if x <= 0.0:
			pose = String(e[0])
			break
	if pose in ["pular", "brincar"] and p.age >= 60:
		pose = "em_pe"
	p.pose = pose
	p.seat = 0.03 if pose in spec.get("chao", []) else 0.0   # deitado na areia, não na altura da cama
	stats["posturas"] += 1


func _face(p: Person, place: Dictionary, faz: String) -> void:
	var spec: Dictionary = spots.get(faz, {})
	match String(spec.get("olha", "livre")):
		"centro":
			if place.has("centro"):
				_face_point(p, place["centro"])
		"rua":
			if place.has("olhar"):
				p.yaw = float(place["olhar"]) + _r.randf_range(-0.6, 0.6)
		_:
			p.yaw += _r.randf_range(-1.3, 1.3)


func _face_point(p: Person, q: Vector3) -> void:
	var d := q - p.pos
	if Vector2(d.x, d.z).length() > 0.3:
		p.yaw = atan2(d.x, d.z)


func _go(p: Person, to: Vector3, run: bool) -> void:
	to.y = reg.data.height(to.x, to.z)
	p.path = PackedVector3Array([to])
	p.path_i = 0
	p.state = Person.WALK
	p.running = run
	p.seat = 0.0
	p.halt = false


func _ring_walk(p: Person, g: Dictionary) -> void:
	## Doze pontos por volta. Os dois sentidos têm pistas diferentes.
	var place: Dictionary = g["place"]
	var c: Vector3 = place.get("centro", g["anchor"])
	var rad := float(place.get("raio_volta", 8.0))
	g["k"] = (int(g["k"]) + int(place.get("sentido", 1))) % 12
	var a := float(g["k"]) * TAU / 12.0 + float(place.get("fase", float(p.id % 3) * 0.4))
	_go(p, c + Vector3(cos(a), 0, sin(a)) * rad, false)
	p.gait = float(place["passo"]) if place.has("passo") else reg.routine.base_gait(p) * float((spots.get("caminhada", {}) as Dictionary).get("passo", 1.1))


func _ball(place: Dictionary) -> Vector3:
	## A bola da pelada anda pelo campo (não é um objeto: é para onde todos correm).
	var c: Vector3 = place.get("centro", place["pos"])
	var ar: Dictionary = place.get("area", {})
	var w := float(ar.get("w", 30.0))
	var d := float(ar.get("d", 20.0))
	var t := Time.get_ticks_msec() * 0.001
	var bas := Basis(Vector3.UP, float(ar.get("rot", 0.0)))
	return c + bas * Vector3(sin(t * 0.13 + c.x) * w * 0.3, 0, sin(t * 0.21 + c.z) * d * 0.22)


func _chase(p: Person, g: Dictionary) -> void:
	var place: Dictionary = g["place"]
	var ball := _ball(place)
	g["t"] = _r.randf_range(1.5, 4.0)
	if p.id % 9 == 0:
		# goleiro: fica na frente do gol do seu time, acompanhando a bola
		var c: Vector3 = place.get("centro", place["pos"])
		var ar: Dictionary = place.get("area", {})
		var bas := Basis(Vector3.UP, float(ar.get("rot", 0.0)))
		var side := 1.0 if p.id % 2 == 0 else -1.0
		var goal_p := c + bas * Vector3(0, 0, side * float(ar.get("d", 20.0)) * 0.42)
		_go(p, goal_p.lerp(ball, 0.12), false)
		return
	var off := Vector3(float(p.id * 37 % 100) / 100.0 - 0.5, 0, float(p.id * 61 % 100) / 100.0 - 0.5) * 7.0
	_go(p, ball + off, p.age < 50)

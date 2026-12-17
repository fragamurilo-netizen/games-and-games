extends Node
## Confere que os moradores não se atravessam (Crowd): dois que vêm de frente desviam cada um
## pela sua direita, quem anda contorna quem está parado, quem cruza o caminho de outro cede a
## vez, corredor que cruza um pedestre dá encontrão (os dois perdem o passo, o corpo anima, cada
## um fala do seu jeito), dois no mesmo lugar são afastados e, na rua inteira, ninguém fica dentro
## de ninguém.
##   godot --headless --path . -- --tool=crowd_test

var g: Node
var life: LifeSystem
var reg: RegionSim
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	_fails += 1
	print("FALHA: ", msg)


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame


func _flat(a: Person, b: Person) -> float:
	return Vector2(a.pos.x - b.pos.x, a.pos.z - b.pos.z).length()


func _send(p: Person, from: Vector3, to: Vector3, run: bool) -> void:
	p.pos = Vector3(from.x, reg._ground(from, true), from.z)
	p.bid = -1
	p.seat = 0.0
	p.pose = "andar"
	p.line = ""
	p.pace = 1.0
	p.goal = {"act": "ir", "place": {"pos": to, "nome": "Passeando", "dentro": false}, "until": Clock.minutes + 60.0}
	# dois pontos: o começo e o fim (a rota tem um trecho, como na calçada)
	p.path = PackedVector3Array([p.pos, to])
	p.path_i = 1
	p.yaw = atan2(to.x - from.x, to.z - from.z)
	p.state = Person.WALK
	p.running = run
	p.act_until = Clock.minutes + 60.0
	if p.mind != null:
		(p.mind as Mind).clear_reaction()
		(p.mind as Mind).react_until = 0.0
	reg.touched[p.id] = true


func _stand(p: Person, at: Vector3) -> void:
	p.pos = Vector3(at.x, reg._ground(at, true), at.z)
	p.state = Person.ACT
	p.pose = "em_pe"
	p.path = PackedVector3Array()
	p.path_i = 0
	p.goal = {}
	p.act_until = Clock.minutes + 60.0


func _run() -> void:
	var t_start := Time.get_ticks_msec()
	_unit()
	if OS.get_cmdline_user_args().has("--so-logica"):
		print("%s em %d ms" % ["ok" if _fails == 0 else "%d FALHAS" % _fails, Time.get_ticks_msec() - t_start])
		get_tree().quit(0 if _fails == 0 else 1)
		return
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	life = g.life
	reg = g.region
	if life == null or reg == null:
		print("FALHA: sem LifeSystem ou sem RegionSim")
		get_tree().quit(1)
		return
	Clock.advance(maxf(18.2 * 60.0 - Clock.minute_of_day(), 0.0))
	await _secs(8.0)
	var pool: Array = []
	for p: Person in life._on_screen():
		if p.is_adult() and p.ride.is_empty() and p.swim.is_empty() and p.state != Person.FLEE and g.npcs.bodies.has(p.id):
			pool.append(p)
	var f0 := Engine.get_process_frames()
	await _secs(2.0)
	print("%d adultos com corpo na tela; %.1f quadros por segundo" % [pool.size(), (Engine.get_process_frames() - f0) / 2.0])
	if pool.size() < 4:
		_fail("menos de 4 adultos na tela para o teste")
		get_tree().quit(1)
		return
	var c: Vector3 = g.player.global_position + Vector3(0, 0, 7.0)
	var a: Person = pool[0]
	var b: Person = pool[1]
	var st: Dictionary = life.crowd.stats

	# encontrão no jogo: o corpo anima
	var bump_b := b.bump
	_send(a, c + Vector3(-1.0, 0, 0), c + Vector3(6, 0, 0), true)
	_stand(b, c + Vector3(-0.5, 0, 0))
	life.crowd._cool.clear()
	life.crowd._bump(a, b, true, false, life)
	await _secs(1.0)
	var nb: NpcBody = g.npcs.bodies.get(b.id)
	print("encontrão no jogo: pedestre cambaleou %s, corpo animou %s" % [b.bump_hard, nb != null and nb._bump == b.bump])
	if b.bump == bump_b or not b.bump_hard:
		_fail("quem levou o encontrão de alguém correndo não cambaleou")
	if nb == null or nb._bump != b.bump:
		_fail("o corpo não animou o encontrão")

	# e) cada um do seu jeito: o educado pede desculpa e o calmo aceita; o grosso não pede e o
	#    nervoso reclama
	await _secs(3.0)
	var ma: Mind = life.mind(a)
	var mb: Mind = life.mind(b)
	var keep_a := ma.axes.duplicate()
	var keep_b := mb.axes.duplicate()
	for pair: Array in [[0.95, 0.95, 0.05, "esbarrao_desculpa", "esbarrao_tudo_bem"], [0.05, 0.1, 0.95, "", "esbarrao"]]:
		ma.axes["amabilidade"] = pair[0]
		mb.axes["amabilidade"] = pair[1]
		mb.axes["neuroticismo"] = pair[2]
		_send(a, c + Vector3(-3, 0, 0), c + Vector3(6, 0, 0), false)
		_send(b, c + Vector3(-1.5, 0, 0.2), c + Vector3(-6, 0, 0.2), false)
		a.line = ""
		b.line = ""
		life.crowd._cool.clear()
		life.crowd._bump(a, b, true, true, life)
		var la := a.line
		var lb := ""
		var tw := Time.get_ticks_msec()
		while Time.get_ticks_msec() - tw < 2500 and lb == "":
			await get_tree().process_frame
			lb = b.line
		var ok_a: bool = (la == "") if pair[3] == "" else la in DB.lines.get(pair[3], [])
		var ok_b: bool = lb in DB.lines.get(pair[4], [])
		print("jeito (amabilidade %.2f / %.2f): quem bateu disse \"%s\", quem levou respondeu \"%s\"" % [pair[0], pair[1], la, lb])
		if not ok_a or not ok_b:
			_fail("a resposta ao encontrão não bateu com o jeito (esperado %s / %s)" % [pair[3], pair[4]])
	ma.axes = keep_a
	mb.axes = keep_b

	# h) na rua inteira: ninguém de pé dentro de ninguém
	await _secs(4.0)
	var inside := 0
	var seen: Array = life._on_screen()
	for i in seen.size():
		for j in range(i + 1, seen.size()):
			var x: Person = seen[i]
			var y: Person = seen[j]
			if x.bid != y.bid or absf(x.pos.y - y.pos.y) > 1.2 or not x.ride.is_empty() or not y.ride.is_empty():
				continue
			if not (Crowd._moving(x) or Crowd.can_shift(x)) or not (Crowd._moving(y) or Crowd.can_shift(y)):
				continue
			if _flat(x, y) < 0.4:
				inside += 1
	print("na tela: %d pessoas, %d pares um dentro do outro; contadores %s" % [seen.size(), inside, st])
	if inside > 0:
		_fail("%d pares de moradores ocupando o mesmo lugar" % inside)
	print("%s em %d ms" % ["ok" if _fails == 0 else "%d FALHAS" % _fails, Time.get_ticks_msec() - t_start])
	get_tree().quit(0 if _fails == 0 else 1)


# ------------------------------------------------------------------ sem o jogo, a 60 quadros por segundo

const DT := 1.0 / 60.0


func _u_person(id: int, from: Vector3, to: Vector3, run := false) -> Person:
	var p := Person.new()
	p.id = id
	p.age = 30
	p.pos = from
	p.bid = -1
	p.pose = "andar"
	p.state = Person.WALK
	p.running = run
	p.path = PackedVector3Array([from, to])
	p.path_i = 1
	p.yaw = atan2(to.x - from.x, to.z - from.z)
	return p


func _u_stand(id: int, at: Vector3) -> Person:
	var p := Person.new()
	p.id = id
	p.age = 30
	p.pos = at
	p.state = Person.ACT
	p.pose = "em_pe"
	return p


func _u_walk(p: Person, dt: float) -> void:
	## O mesmo passo do RegionSim._step (na tela).
	if p.state != Person.WALK and p.state != Person.FLEE:
		return
	var rem := (SimWorld.RUN if p.running else SimWorld.WALK) * dt * p.pace
	while rem > 0.0 and p.path_i < p.path.size():
		var t := p.path[p.path_i]
		var d := t - p.pos
		d.y = 0
		var dist := d.length()
		if dist > 0.05:
			p.yaw = atan2(d.x, d.z)
		if dist <= rem:
			p.pos = Vector3(t.x, p.pos.y, t.z)
			p.path_i += 1
			rem -= dist
		else:
			p.pos += d / dist * rem
			rem = 0.0
	if p.path_i >= p.path.size():
		p.state = Person.ACT
		p.pose = "em_pe"


## Roda até `secs` segundos (ou até todos chegarem); `watch(t)` a cada quadro. Devolve o menor
## afastamento entre quaisquer dois.
func _u_run(cr: Crowd, people: Array, secs: float, watch := Callable()) -> float:
	var worst := 99.0
	var t := 0.0
	while t < secs:
		cr.step(DT, people, Vector3.INF, null)
		for p: Person in people:
			_u_walk(p, DT)
		for i in people.size():
			for j in range(i + 1, people.size()):
				worst = minf(worst, _flat(people[i], people[j]))
		if watch.is_valid():
			watch.call(t)
		t += DT
		if t > 1.0 and people.all(func(p: Person) -> bool: return p.state != Person.WALK and p.state != Person.FLEE):
			break
	return worst


func _unit() -> void:
	# a) de frente: cada um desvia para a sua direita (quem vai para +X vai para +Z) e passam
	var cr := Crowd.new()
	var a := _u_person(1, Vector3(-6, 0, 0), Vector3(6, 0, 0))
	var b := _u_person(2, Vector3(6, 0, 0), Vector3(-6, 0, 0))
	var info := {"side": 0.0, "lean": 0.0}
	var w := _u_run(cr, [a, b], 20.0, func(_t: float) -> void:
		if absf(a.pos.x - b.pos.x) < 0.5:
			info["side"] = a.pos.z
		info["lean"] = maxf(float(info["lean"]), absf(a.dodge)))
	print("de frente: menor distância %.2f m, quem ia para +X passou a %.2f m para o lado, ombro até %.2f, %s" % [w, info["side"], info["lean"], cr.stats])
	if a.state == Person.WALK or b.state == Person.WALK:
		_fail("os dois que vinham de frente não chegaram")
	if w < 0.6:
		_fail("de frente chegaram a %.2f m" % w)
	if float(info["side"]) < 0.1:
		_fail("quem ia para +X não desviou para a própria direita (+Z)")
	if float(info["lean"]) < 0.25:
		_fail("não virou o ombro ao desviar")
	if int(cr.stats["esbarroes"]) > 0:
		_fail("de frente se esbarraram em vez de desviar")

	# b) parado no caminho: dá a volta, o parado fica onde está
	cr = Crowd.new()
	a = _u_person(1, Vector3(-6, 0, 0), Vector3(6, 0, 0))
	b = _u_stand(2, Vector3.ZERO)
	w = _u_run(cr, [a, b], 20.0)
	print("parado no caminho: menor distância %.2f m, o parado saiu %.2f m" % [w, b.pos.length()])
	if a.state == Person.WALK:
		_fail("ficou preso atrás de quem estava parado")
	if w < 0.6:
		_fail("passou por dentro de quem estava parado (%.2f m)" % w)

	# c) cruzando em ângulo reto, chegando juntos: um cede a vez, sem encontrão
	cr = Crowd.new()
	a = _u_person(1, Vector3(-5, 0, 0), Vector3(6, 0, 0))
	b = _u_person(2, Vector3(0, 0, -5), Vector3(0, 0, 6))
	var slow := {"v": 1.0}
	w = _u_run(cr, [a, b], 20.0, func(_t: float) -> void: slow["v"] = minf(float(slow["v"]), minf(a.pace, b.pace)))
	print("cruzando: menor distância %.2f m, passo mais lento %.2f, %s" % [w, slow["v"], cr.stats])
	if a.state == Person.WALK or b.state == Person.WALK:
		_fail("os dois que se cruzavam travaram")
	if int(cr.stats["cedeu"]) == 0 or float(slow["v"]) > 0.8:
		_fail("ninguém cedeu a vez ao cruzar")
	if w < 0.6 or int(cr.stats["esbarroes"]) > 0:
		_fail("os dois que se cruzavam se encostaram (%.2f m, %d encontrões)" % [w, int(cr.stats["esbarroes"])])

	# d) corredor cruza com pedestre: encontrão, os dois perdem o passo, o pedestre cambaleia
	cr = Crowd.new()
	var lead := 5.0 * SimWorld.RUN / SimWorld.WALK
	a = _u_person(1, Vector3(-lead, 0, 0), Vector3(8, 0, 0), true)
	b = _u_person(2, Vector3(0, 0, -5), Vector3(0, 0, 6))
	var stop := {"v": false}
	w = _u_run(cr, [a, b], 20.0, func(_t: float) -> void:
		if b.bump > 0 and b.pace < 0.05:
			stop["v"] = true)
	print("corredor: encontrões %d, pedestre cambaleou %s, parou %s, menor distância %.2f m" % [int(cr.stats["esbarroes"]), b.bump_hard, stop["v"], w])
	if b.bump == 0 or not b.bump_hard:
		_fail("corredor cruzou com pedestre sem encontrão (ou o pedestre não cambaleou)")
	if not stop["v"]:
		_fail("o pedestre não perdeu o passo depois do encontrão")
	if w < 0.3:
		_fail("no encontrão um entrou no outro (%.2f m)" % w)
	if a.state == Person.WALK or b.state == Person.WALK:
		_fail("depois do encontrão não seguiram caminho")

	# e) fila: atrás de quem parou na calçada, espera e depois contorna; ninguém entra em ninguém
	cr = Crowd.new()
	var lot: Array = []
	for i in 4:
		lot.append(_u_person(10 + i, Vector3(-4.0 - i * 0.9, 0, 0), Vector3(8, 0, 0)))
	lot.append(_u_stand(20, Vector3(0.5, 0, 0)))
	w = _u_run(cr, lot, 40.0)
	print("fila atrás de quem parou: menor distância %.2f m, %s" % [w, cr.stats])
	if w < 0.55:
		_fail("na fila um entrou no outro (%.2f m)" % w)
	for p: Person in lot:
		if p.state == Person.WALK:
			_fail("a fila travou atrás de quem parou")
			break

	# f) dois no mesmo lugar (saindo pela mesma porta): são afastados
	cr = Crowd.new()
	a = _u_stand(1, Vector3(0.02, 0, 0))
	b = _u_stand(2, Vector3.ZERO)
	_u_run(cr, [a, b], 1.5)
	print("mesmo lugar: afastados a %.2f m" % _flat(a, b))
	if _flat(a, b) < 0.55:
		_fail("dois no mesmo lugar não foram afastados")

	# g) multidão: 16 pessoas indo e vindo na mesma calçada
	cr = Crowd.new()
	var many: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 16:
		var e := i % 2 == 0
		var z := r.randf_range(-0.6, 0.6)
		var x0 := (-8.0 if e else 8.0) + float(i / 2) * (-1.1 if e else 1.1)
		var p := _u_person(100 + i, Vector3(x0, 0, z), Vector3(12.0 if e else -12.0, 0, z))
		p.path = PackedVector3Array([Vector3(x0, 0, 0), Vector3(12.0 if e else -12.0, 0, 0)])
		many.append(p)
	var ww := {"v": 99.0}
	_u_run(cr, many, 60.0, func(_t: float) -> void:
		for i in many.size():
			for j in range(i + 1, many.size()):
				var x: Person = many[i]
				var y: Person = many[j]
				if x.state == Person.WALK and y.state == Person.WALK:
					ww["v"] = minf(float(ww["v"]), _flat(x, y)))
	var done := 0
	for p: Person in many:
		if p.state != Person.WALK:
			done += 1
	print("multidão: %d de %d chegaram, menor distância andando %.2f m, %s" % [done, many.size(), ww["v"], cr.stats])
	if done < many.size():
		_fail("a multidão travou: %d de %d chegaram" % [done, many.size()])
	if float(ww["v"]) < 0.45:
		_fail("na multidão dois ficaram um dentro do outro (%.2f m)" % ww["v"])

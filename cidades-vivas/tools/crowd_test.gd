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
	print("%d adultos com corpo na tela" % pool.size())
	if pool.size() < 4:
		_fail("menos de 4 adultos na tela para o teste")
		get_tree().quit(1)
		return
	var c: Vector3 = g.player.global_position + Vector3(0, 0, 7.0)
	var a: Person = pool[0]
	var b: Person = pool[1]
	var st: Dictionary = life.crowd.stats

	# a) dois andando de frente na mesma linha: cada um desvia para a sua direita e passam
	_send(a, c + Vector3(-6, 0, 0), c + Vector3(6, 0, 0), false)
	_send(b, c + Vector3(6, 0, 0), c + Vector3(-6, 0, 0), false)
	var dodges0 := int(st["desvios"])
	var bumps0 := int(st["esbarroes"])
	var closest := 99.0
	var lean := 0.0
	var side_a := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 9000 and a.pos.x < b.pos.x + 1.0:
		await get_tree().process_frame
		if _flat(a, b) < closest:
			closest = _flat(a, b)
			side_a = a.pos.z - c.z
		lean = maxf(lean, absf(a.dodge))
	var nba: NpcBody = g.npcs.bodies.get(a.id)
	print("de frente: passaram a %.2f m, %d desvios, ombro até %.2f, quem ia para leste foi %.2f m para o lado, encontrões %d" % [closest, int(st["desvios"]) - dodges0, lean, side_a, int(st["esbarroes"]) - bumps0])
	if a.pos.x < b.pos.x:
		_fail("os dois que vinham de frente não conseguiram passar um pelo outro")
	if closest < 0.55:
		_fail("os dois que vinham de frente chegaram a %.2f m (um por dentro do outro)" % closest)
	if int(st["desvios"]) - dodges0 < 2 or lean < 0.25:
		_fail("não houve desvio de verdade (nem ombro virado)")
	if side_a < 0.05:
		_fail("quem ia para leste não desviou para a própria direita (+Z)")
	if int(st["esbarroes"]) != bumps0:
		_fail("dois andando de frente se esbarraram em vez de desviar")

	# b) alguém parado no caminho: quem anda dá a volta e o parado fica onde está
	_send(a, c + Vector3(-6, 0, 0), c + Vector3(6, 0, 0), false)
	_stand(b, c)
	var b0 := b.pos
	closest = 99.0
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 9000 and a.pos.x < c.x + 2.0:
		await get_tree().process_frame
		closest = minf(closest, _flat(a, b))
	print("parado no caminho: passou a %.2f m; o parado saiu %.2f m do lugar" % [closest, b0.distance_to(b.pos)])
	if a.pos.x < c.x + 2.0:
		_fail("quem andava ficou preso atrás de quem estava parado")
	if closest < 0.55:
		_fail("quem andava passou por dentro de quem estava parado (%.2f m)" % closest)

	# c) dois andando que se cruzam em ângulo reto: um cede a vez, sem encontrão
	var yield0 := int(st["cedeu"])
	bumps0 = int(st["esbarroes"])
	_send(a, c + Vector3(-5, 0, 0), c + Vector3(6, 0, 0), false)
	_send(b, c + Vector3(0, 0, -5), c + Vector3(0, 0, 6), false)
	closest = 99.0
	var slowest := 1.0
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and (a.pos.x < c.x + 3.0 or b.pos.z < c.z + 3.0):
		await get_tree().process_frame
		closest = minf(closest, _flat(a, b))
		slowest = minf(slowest, minf(a.pace, b.pace))
	print("cruzando: %d cedeu, passo mais lento %.2f, mínimo %.2f m, encontrões %d" % [int(st["cedeu"]) - yield0, slowest, closest, int(st["esbarroes"]) - bumps0])
	if int(st["cedeu"]) == yield0 or slowest > 0.8:
		_fail("quem cruzava o caminho do outro não cedeu a vez")
	if closest < 0.55:
		_fail("os dois que se cruzavam entraram um no outro (%.2f m)" % closest)
	if int(st["esbarroes"]) != bumps0:
		_fail("dois andando que se cruzaram se esbarraram")
	if a.pos.x < c.x + 3.0 or b.pos.z < c.z + 3.0:
		_fail("os dois que se cruzavam ficaram travados")

	# d) alguém correndo cruza com quem vem andando de lado: encontrão; o pedestre cambaleia
	var bump_a := a.bump
	var bump_b := b.bump
	bumps0 = int(st["esbarroes"])
	var lead := 3.0 * SimWorld.RUN / SimWorld.WALK
	_send(a, c + Vector3(-lead, 0, 0), c + Vector3(lead + 6.0, 0, 0), true)
	_send(b, c + Vector3(0, 0, -3.0), c + Vector3(0, 0, 9.0), false)
	closest = 99.0
	var said := ""
	var held := false
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000:
		await get_tree().process_frame
		closest = minf(closest, _flat(a, b))
		if b.line != "" and said == "":
			said = b.line
		if b.bump != bump_b and b.pace < 0.05:
			held = true
	var nb: NpcBody = g.npcs.bodies.get(b.id)
	print("encontrão: %d (corredor %d, pedestre %d, pedestre cambaleou %s, parou %s), mínimo %.2f m, pedestre disse \"%s\"" % [int(st["esbarroes"]) - bumps0, a.bump - bump_a, b.bump - bump_b, b.bump_hard, held, closest, said])
	if b.bump == bump_b or a.bump == bump_a:
		_fail("corredor cruzou com pedestre e não houve encontrão")
	if not b.bump_hard:
		_fail("o pedestre atingido pelo corredor não cambaleou")
	if not held:
		_fail("o pedestre não perdeu o passo depois do encontrão")
	if said == "":
		_fail("quem levou o encontrão não disse nada")
	if nb == null or nb._bump != b.bump:
		_fail("o corpo não animou o encontrão")
	if closest < 0.3:
		_fail("no encontrão um entrou no outro (%.2f m)" % closest)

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
		await _secs(1.2)
		var lb := b.line
		var ok_a: bool = (la == "") if pair[3] == "" else la in DB.lines.get(pair[3], [])
		var ok_b: bool = lb in DB.lines.get(pair[4], [])
		print("jeito (amabilidade %.2f / %.2f): quem bateu disse \"%s\", quem levou respondeu \"%s\"" % [pair[0], pair[1], la, lb])
		if not ok_a or not ok_b:
			_fail("a resposta ao encontrão não bateu com o jeito (esperado %s / %s)" % [pair[3], pair[4]])
	ma.axes = keep_a
	mb.axes = keep_b

	# f) um em cima do outro (como quem sai pela mesma porta): são afastados
	_stand(a, c + Vector3(0.05, 0, 0))
	_stand(b, c)
	await _secs(1.5)
	print("mesmo lugar: depois de 1,5 s estão a %.2f m" % _flat(a, b))
	if _flat(a, b) < 0.55:
		_fail("dois no mesmo lugar não foram afastados (%.2f m)" % _flat(a, b))

	# g) multidão: 10 pessoas indo e vindo na mesma calçada
	var crowd: Array = pool.slice(0, mini(pool.size(), 10))
	for i in crowd.size():
		var e := i % 2 == 0
		var z := c.z + float(i % 3) * 0.35 - 0.35
		var x0 := c.x + (-7.0 if e else 7.0) + float(i / 2) * (-1.3 if e else 1.3)
		_send(crowd[i], Vector3(x0, c.y, z), Vector3(c.x + (9.0 if e else -9.0), c.y, z), false)
	var worst := 99.0
	var arrived := 0
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 14000:
		await get_tree().process_frame
		for i in crowd.size():
			for j in range(i + 1, crowd.size()):
				var x: Person = crowd[i]
				var y: Person = crowd[j]
				if x.state == Person.WALK and y.state == Person.WALK:
					worst = minf(worst, _flat(x, y))
	for p: Person in crowd:
		if p.state != Person.WALK:
			arrived += 1
	print("multidão: %d pessoas, menor distância entre dois andando %.2f m, %d chegaram em 14 s" % [crowd.size(), worst, arrived])
	if worst < 0.4:
		_fail("na multidão dois ficaram um dentro do outro (%.2f m)" % worst)
	if arrived < crowd.size() - 1:
		_fail("a multidão travou: só %d de %d chegaram" % [arrived, crowd.size()])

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

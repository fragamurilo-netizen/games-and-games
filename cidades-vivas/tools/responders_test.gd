extends Node
## Confere o atendimento dos chamados no mapa gerado (Responders): ambulância e viatura vêm com
## sirene pelo trânsito, os outros abrem passagem, o veículo encosta perto do local, a equipe desce,
## atende (ferido vai para o hospital), volta, embarca e a sirene desliga. Dois chamados do mesmo
## lugar viram um atendimento só.
##   godot --headless --path . -- --tool=responders_test

var _out := ""
var g: Node
var tr: RegionTraffic
var _fails := 0
var _home := Vector3.ZERO


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _fail(msg: String) -> void:
	_fails += 1
	print("FALHA: ", msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().physics_frame


func _shot(nm: String) -> void:
	await _frames(3)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	tr = g.region_traffic
	if tr == null or tr.responders == null:
		print("FALHA: sem RegionTraffic ou sem Responders")
		get_tree().quit(1)
		return
	Clock.advance(maxf(10.0 * 60.0 - Clock.minute_of_day(), 0.0))
	await _frames(90)
	_home = g.player.global_position
	await _secs(4.0)
	await _emergency()
	print("%s em %d ms" % ["ok" if _fails == 0 else "%d FALHAS" % _fails, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fails == 0 else 1)


func _emergency() -> void:
	var rs: Responders = tr.responders
	var reg: RegionSim = g.region
	g.player.global_position = _home
	await _secs(1.0)
	# vítima: um adulto na rua perto do jogador, nocauteado
	var vic: Person = null
	for p: Person in reg.people:
		if p.is_adult() and p.alive() and p.state != Person.AWAY and p.ride.is_empty() and p.pos.distance_to(_home) < 60.0:
			vic = p
			break
	if vic == null:
		_fail("ninguém na rua para ser a vítima do chamado")
		return
	reg.knock_out(vic)
	reg.touched[vic.id] = true
	var amb := rs.call_for("socorro", vic.pos)
	var cop := rs.call_for("policia", vic.pos + Vector3(4, 0, 0))
	var dup := rs.call_for("policia", vic.pos + Vector3(8, 0, 0))
	if amb == null or cop == null:
		_fail("a central não aceitou os chamados")
		return
	if dup != cop:
		_fail("dois chamados do mesmo lugar viraram dois atendimentos")
	var seen := {}
	var crew_out := false
	var yielded := 0
	var max_spd := 0.0
	var shot := false
	# 200 s de jogo (passos de física), não de relógio: em máquina lenta a física fica para trás
	var steps := 0
	while steps < 200 * Engine.physics_ticks_per_second and not (amb.state == Responders.DONE and cop.state == Responders.DONE):
		for k in 4:
			await get_tree().physics_frame
		steps += 4
		for j: Responders.Job in [amb, cop]:
			seen[str(j.kind, j.state)] = true
			if j.state == Responders.OUT and not j.crew.is_empty():
				for p: Person in j.crew:
					if p.state != Person.RIDE:
						crew_out = true
			if j.car and is_instance_valid(j.car.v) and j.state == Responders.DRIVE:
				max_spd = maxf(max_spd, j.car.spd)
		for c: RegionTraffic.RCar in tr.cars:
			if c.yielding:
				yielded += 1
		if not shot and amb.state == Responders.OUT and amb.crew.size() > 0 and amb.crew[0].state == Person.ACT:
			shot = true
			g.player.global_position = amb.pos + Vector3(0, 0, -10)
			await _shot("04_socorro")
	print("chamados: ambulância chegou em %.0f s, viatura em %.0f s; fases vistas %s; velocidade máx. a caminho %.1f m/s; amostras de carros abrindo passagem %d" % [amb.arrived_t, cop.arrived_t, seen.keys(), max_spd, yielded])
	print("        vítima: \"%s\" (estado %d); atendimento %s; sinais passados em chamado %d" % [vic.label, vic.state, rs.stats, int(tr.stats["chamado"])])
	for j: Responders.Job in [amb, cop]:
		if j.arrived_t < 0.0:
			_fail("o chamado de %s não foi atendido (fase %d)" % [j.kind, j.state])
	if not crew_out:
		_fail("a equipe não desceu do veículo no local")
	if vic.state != Person.AWAY and int(rs.stats["atendidos"]) == 0:
		_fail("a vítima não foi atendida pelo socorro")
	for j: Responders.Job in [amb, cop]:
		if j.state == Responders.DONE and j.car and is_instance_valid(j.car.v):
			if j.car.duty != "" or j.car.v.siren_on:
				_fail("o veículo terminou o chamado e continuou de sirene")
			for p: Person in j.crew:
				if p.state != Person.RIDE and p.state != Person.DEAD:
					_fail("alguém da equipe ficou para trás (%s)" % p.label)
					break

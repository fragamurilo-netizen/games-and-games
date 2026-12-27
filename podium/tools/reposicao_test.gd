extends Node
## As etapas da bola parada com alguém assistindo: buscar, levar, pôr no chão, apito. Mede o tempo de cada parada, se a
## bola dá saltos, se alguém corre desesperado para o lugar e se o botão de pressa funciona.
## bash tools/run.sh reposicao_test
var dt := 1.0 / 60.0
var checks := 0
var failures := 0


func _ready() -> void:
	Cast.stub = true
	Sport.draw_anim = true
	var provas := ["fut_m", "futsal_m", "areia_m"]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ev="):
			provas = Array(arg.get_slice("=", 1).split(","))
	for id: String in provas:
		_run(id)
	Sport.draw_anim = false
	print("Reposições na transmissão · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		print("FALHA ", label)
		failures += 1


func _run(id: String) -> void:
	seed(42)
	var ev := Roster.event(id)
	var s := TeamSport.new()
	var hud := Hud.new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 42), hud, 119)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	s.cine.cala = true
	Ctl.clear()
	Ctl.bot_on = false
	s.phase = "play"
	s.live = true
	s._match()
	for side in 2:
		for tipo in ["gol", "tiro", "lateral", "escanteio", "falta", "penalti"]:
			_para(s, side, tipo, false)
	for tipo in ["gol", "tiro", "lateral", "escanteio", "falta"]:
		_para(s, 0, tipo, true)
	s.free()
	hud.free()


func _para(s: TeamSport, side: int, tipo: String, pressa: bool) -> void:
	var chave := "%s %d %s%s" % [s.pitch, side, tipo, " com pressa" if pressa else ""]
	s._kickoff(side)
	s.st = "jogo"
	for k in 90:
		_anda(s)
		if s.st != "jogo":
			break
	s._kickoff(side)
	s.st = "jogo"
	var saiu := tipo in ["tiro", "lateral", "escanteio"]
	var d := s.dz(side)
	match tipo:
		"gol":
			s._volta_ao_lugar()
			s.st = "parada"
		"tiro":
			s.bp = Vector3(4.0, 0.5, -d * (s.HL + 0.12))
			s.bv = Vector3(1.0, 2.0, -d * 14.0)
			s._restart(side, s.bp, tipo)
		"lateral":
			s.bp = Vector3(s.HW + 0.12, 0.11, d * 6.0)
			s.bv = Vector3(5.0, 0.0, d * 3.0)
			s._restart(side, s.bp, tipo)
		"escanteio":
			s.bp = Vector3(6.0, 0.4, d * (s.HL + 0.12))
			s.bv = Vector3(3.0, 1.0, d * 9.0)
			s._restart(side, s.bp, tipo)
		"falta":
			s.bp = Vector3(-3.0, 0.11, d * s.HL * 0.3)
			s._restart(side, Vector3(-4.6, 0, d * s.HL * 0.36), tipo)
		"penalti":
			s.bp = Vector3(-3.0, 0.11, d * s.HL * 0.86)
			s._restart(side, s.bp, tipo)
	_check(s.st == "parada", chave + " · parou")
	var tk: Mover = s.kick["m"]
	var tempo := 0.0
	var pico := 0.0
	var corrida := 0.0
	var no_chao := false
	while s.st == "parada" and tempo < 25.0:
		var antes := s.bp
		if pressa and tempo > 1.0 and tempo < 1.0 + dt * 1.5:
			Ctl._now["a"] = true
		_anda(s)
		Ctl.clear()
		tempo += dt
		if not pressa:
			if s.st == "parada":
				pico = maxf(pico, s.bp.distance_to(antes) / dt)
			if tempo > 0.5:
				for m: Mover in s.all:
					if not m.data["gk"]:
						corrida = maxf(corrida, m.v.length())
		if s.repoe.fase == "poe":
			no_chao = true
	_check(s.st == "jogo" and s.own == tk, chave + " · chega à cobrança")
	if pressa:
		_check(tempo < 3.2, "%s · %.1f s depois do botão" % [chave, tempo])
	else:
		_check(tempo > 2.0 and tempo < 14.0, "%s · %.1f s parado" % [chave, tempo])
		_check(pico < 12.0, "%s · a bola deu um salto: %.1f m/s" % [chave, pico])
	var maos := tipo == "lateral" and s.pitch != "futsal" or tipo == "tiro" and s.pitch != "campo"
	if not pressa and not maos:
		_check(no_chao or tipo == "penalti", chave + " · a bola foi posta no chão")
	print("%s · %.1f s, bola até %.1f m/s, corrida até %.1f m/s" % [chave, tempo, pico, corrida])


func _anda(s: TeamSport) -> void:
	s.t += dt
	s._tick(dt)
	(s.kick["m"] as Mover).a.tick(dt)      # só as mãos de quem cobra interessam aqui

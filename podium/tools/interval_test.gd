extends Node
## bash tools/run.sh interval_test --ev=fut_m,basq_f
## bash tools/run.sh --foto interval_test --ev=fut_m --out=/tmp/pausa

const DT := 1.0 / 60.0
var bad := 0


func _ready() -> void:
	var interval := preload("res://scripts/ui/intervalo.gd")
	var numbers := {"completos":[11,9], "pressao_alta":[0,2], "tocos":[1,0], "ofensivos":[3,2]}
	_check(interval._detail({},"futebol").is_empty(),"sem segunda tabela vazia")
	_check(interval._detail(numbers,"futebol")[1] == ["Retomadas no ataque",0,2,""],"recuperações no último terço")
	_check(interval._detail(numbers,"basquete")[0] == ["Rebotes ofensivos",3,2,""],"rebotes na segunda página")
	var args := {"ev": "fut_m,basq_f", "out": ""}
	for opt in OS.get_cmdline_user_args():
		if "=" in opt:
			args[opt.trim_prefix("--").get_slice("=", 0)] = opt.get_slice("=", 1)
	if args.has("nivel"):
		Gfx.apply(int(args.nivel))
	for id in str(args.ev).split(","):
		await _run(id, args.out)
	print("Intervalos · %d falhas" % bad)
	get_tree().quit(int(bad > 0))


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("FALHA ", what)
		bad += 1


func _run(id: String, path: String) -> void:
	var ev := Roster.event(id)
	var photo := not path.is_empty()
	Cast.stub = not photo
	Sport.draw_anim = photo
	var s: TeamSport = (load("res://scripts/sports/%s.gd" % ev.script) as Script).new()
	var h := Hud.new()
	add_child(s)
	add_child(h)
	if photo and Gfx.at(Gfx.ALTA):
		s.add_child(Gfx.broadcast_grade())
	h.sport = s
	h.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 5), h, 82)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	Sport.draw_anim = false
	s.start_play()
	var n := int(s.REG[s.kind].n)
	var stop := s.T_reg / n
	for j in 15000:
		Ctl.poll()
		s.step(DT)
		if s.st == "jogo" and (not photo or s.tm >= stop - 0.12):
			break
	if not photo:
		s.tm = stop - DT
		s.pts = [3, 1]
		s.stats["passes"] = [11, 9]
	Ctl.clear()
	Ctl.bot_on = false
	Sport.draw_anim = photo
	for j in 350:
		s.step(DT)
		if s.interval_active():
			break
	_check(s.interval_active(), id + " entrou no intervalo")
	if not s.interval_active():
		return
	var first := s.first_ko
	var score := s.pts.duplicate()
	var snapshot := s.stats.duplicate(true)
	var t := s.t
	var clock := s.tm
	var renew := [false]
	s.after(0.12, func() -> void: renew[0] = true)
	for j in (96 if photo else 35):
		s.step(DT)
		if photo and j % 4 == 0:
			Cloth.tick()
	_check(s.t == t and s.tm == clock and not renew[0], id + " relógios e ações em pausa")
	_check(s.stats == snapshot and s.pts == score and s.per == 0, id + " placar e estatísticas")
	_check(s.cam.locked and not s.cam.sideline and s.cam.foco > 0, id + " câmera da roda")
	if photo:
		await _snap(h, path + "_" + id + "_time.jpg")
	Ctl._now = {"a": true}
	s.step(DT)
	_check(s.interval_active(), id + " clique não encerra")
	Ctl._now = {"right": true}
	s.step(DT)
	_check(s.game_plan == 1.0, id + " mudança de plano")
	Ctl.clear()
	if photo:
		s.st_t = s.intermission.length * 0.56
		for j in 30:
			s.step(DT)
		await _snap(h, path + "_" + id + "_rival.jpg")
	Ctl._now = {"ok": true}
	s.step(DT)
	Ctl.clear()
	for j in 25:
		s.step(DT)
		if not s.interval_active():
			break
	_check(s.st == "parada" and s.per == 1 and s.kick.s == 1 - first, id + " saída correta")
	_check(not s.cam.locked and s.cam.foco < 0 and s.ball.visible and s.game_plan == 1.0, id + " retorno ao jogo")
	for j in 13:
		s.step(DT)
		h._process(DT)
	_check(renew[0] and s.tm == clock, id + " temporizador retomado")
	if photo:
		await _snap(h, path + "_" + id + "_volta.jpg")
	if n > 2:
		Sport.draw_anim = false
		s.st = "jogo"
		s.tm = stop * 2
		s.step(DT)
		_check(s.interval_active(), id + " intervalo central")
		for j in 760:
			s.step(DT)
			if not s.interval_active():
				break
		_check(s.st == "parada" and s.per == 2, id + " avanço automático")
		Ctl.bot_on = true
		s.st = "jogo"
		s.tm = stop * 3
		s.step(DT)
		_check(not s.interval_active() and s.per == 3, id + " robô segue sem pausa")
	print("Períodos ", id, " ", s.per, " · ", score, " · relógio ", clock, " · plano ", s.game_plan)
	h.free()
	s.free()


func _snap(h: Hud, path: String) -> void:
	h.queue_redraw()
	for i in 2:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(path, 0.92)
	print("Foto ", path)

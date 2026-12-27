extends Node
## Uma parada do futebol vista pela câmera do jogo, em grade: gol, tiro, lateral, escanteio, falta, penalti ou festa.
## bash tools/run.sh --foto parada_shot --tipo=gol --ts=0.3,1.5,2.5,3.2,4,5 --out=/tmp/p.jpg [--ev=fut_m --s=0 --perto=1]


func _ready() -> void:
	var a := {"tipo": "gol", "ts": "0.3,1.5,2.5,3.2,4,5", "out": "/tmp/p.jpg", "ev": "fut_m", "q": "1", "s": "0", "perto": "0", "col": "3", "w": "640", "hud": "1", "limpa": "1"}
	for x in OS.get_cmdline_user_args():
		if "=" in x:
			a[x.trim_prefix("--").get_slice("=", 0)] = x.get_slice("=", 1)
	Gfx.apply(int(a["q"]))
	Borrao.nivel = 0
	get_viewport().mesh_lod_threshold = 3.0
	var ev: Dictionary = Roster.event(str(a["ev"]))
	var hud := Hud.new()
	var s: Sport = load("res://scripts/sports/%s.gd" % ev["script"]).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	hud.visible = str(a["hud"]) == "1"
	s.set_process(false)
	Sport.draw_anim = true
	s.setup(ev, Roster.make(ev, "BRA", 3), hud, 79)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	s.cine.cala = true
	if str(a["limpa"]) == "1":
		load("res://tools/play_test.gd")._limpa(s, 2.0)
	Ctl.clear()
	Ctl.bot_on = false
	s.phase = "play"
	s.live = true
	s._match()
	var side := int(a["s"])
	var d: float = s.dz(side)
	for k in 200:
		_anda(s, false)
	s.st = "jogo"
	var hw: float = s.HW
	var hl: float = s.HL
	match str(a["tipo"]):
		"gol":
			s._kickoff(side)
			if s.kind == "futebol":
				s._volta_ao_lugar()
		"cesta":
			var m: Mover = s.M[side][1]
			m.p = s.goal_of(side) - Vector3(0, 0, d * 5.0)
			s.own = null
			s.last = m
			s.shot = {"s": side, "T": 1.0, "t": 1.0, "to": s.goal_of(side), "pts": 2, "enterrada": false, "quem": m}
			s.bp = s.goal_of(side) + Vector3(0, 2.98, 0)
			s.bv = Vector3(0, -4.0, 0)
			s._basket(side)
		"festa":
			var m: Mover = s.M[side][9 if s.M[side].size() > 9 else 3]
			m.p = Vector3(4.0, 0, d * (hl - 14.0))
			s.last = m
			s.own = null
			s.bp = s.goal_of(side) + Vector3(1.0, 1.0, d * 0.5)
			s.bv = Vector3(0, 0, d * 9.0)
			s._goal_in(side)
		"tiro":
			s.bp = Vector3(4.0, 0.5, -d * (hl + 0.12))
			s.bv = Vector3(1.0, 2.0, -d * 9.0)
			s._restart(side, s.bp, "tiro")
		"lateral":
			s.bp = Vector3(hw + 0.12, 0.11, d * 6.0)
			s.bv = Vector3(5.0, 0.0, d * 3.0)
			s._restart(side, s.bp, "lateral")
		"escanteio":
			s.M[side][8].p = Vector3(hw * 0.6, 0, d * hl * 0.7)
			s.bp = Vector3(6.0, 0.4, d * (hl + 0.12))
			s.bv = Vector3(3.0, 1.0, d * 9.0)
			s._restart(side, s.bp, "escanteio")
		_:
			s.bp = Vector3(-3.0, 0.11, d * hl * 0.5)
			s._restart(side, Vector3(-4.6, 0, d * hl * 0.56), str(a["tipo"]))
	var ts := str(a["ts"]).split(",")
	var col := int(a["col"])
	var cw := int(a["w"])
	var ch := cw * 9 / 16
	var g := Image.create(cw * mini(col, ts.size()), ch * ceili(ts.size() / float(col)), false, Image.FORMAT_RGB8)
	var perto := Camera3D.new()
	add_child(perto)
	perto.fov = 34
	var t := 0.0
	for i in ts.size():
		while t < float(ts[i]):
			t += 1.0 / 60.0
			_anda(s, t > float(ts[i]) - 0.35)
		if str(a["perto"]) != "0":
			var m: Mover = s.own if s.own != null else (s.kick["m"] if s.kick.has("m") else s.last)
			var f := m.p + Vector3(0, 0.95, 0)
			perto.look_at_from_position(f + Basis(Vector3.UP, m.yaw - 0.9) * Vector3(0, 0.25, 4.2 * float(a["perto"])), f)
			perto.make_current()
		else:
			s.cam.step(0.0)
		for k in 2:
			await get_tree().process_frame
		var im := get_viewport().get_texture().get_image()
		im.resize(cw, ch, Image.INTERPOLATE_LANCZOS)
		im.convert(Image.FORMAT_RGB8)
		g.blit_rect(im, Rect2i(0, 0, cw, ch), Vector2i((i % col) * cw, (i / col) * ch))
		var m: Mover = s.kick["m"] if s.kick.has("m") else s.last
		print("%.2f st=%s fase=%s bola=%.2v cobrador=%.2v" % [t, s.st, s.repoe.fase, s.bp, m.p])
	g.save_jpg(str(a["out"]), 0.88)
	OS.kill(OS.get_process_id())


func _anda(s: Sport, tudo: bool) -> void:
	var dt := 1.0 / 60.0
	s.t += dt
	s._tick(dt)
	s.cam.step(dt)
	if tudo:
		for x: Athlete in s.ath:
			x.tick(dt)
	else:
		(s.kick["m"] as Mover).a.tick(dt)
	s._after_pose(dt)

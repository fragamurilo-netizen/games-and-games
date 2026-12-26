extends Node
## Jogadas do basquete armadas de propósito, em grade: uma linha por jogada, no mesmo código que o jogo usa.
## bash tools/run.sh --foto jogada_shot --j=bandeja,cravada,dupla,arremesso,suspensao,livre,passe,giro,finta --out=/tmp/j.jpg [--n=10 --dt=0.1 --ang=80 --w=260]
const J := {"bandeja": [Vector3(1.6, 0, 6.6), 5.0], "cravada": [Vector3(-1.6, 0, 9.3), 5.4], "dupla": [Vector3(0.6, 0, 9.4), 4.0], "arremesso": [Vector3(5.6, 0, 7.5), 0.0],
	"suspensao": [Vector3(3.4, 0, 4.6), 3.6], "passe": [Vector3(3.0, 0, 5.0), 0.0], "passe_corre": [Vector3(3.0, 0, 2.0), 4.0], "giro": [Vector3(0.6, 0, 3.0), 3.6], "finta": [Vector3(4.6, 0, 8.0), 0.0],
	"drible": [Vector3(1.0, 0, 1.0), 3.0], "parado": [Vector3(1.0, 0, 3.0), 0.0], "troca": [Vector3(0.6, 0, 3.0), 2.6]}


func _ready() -> void:
	var a := {"j": "bandeja,cravada", "out": "/tmp/j.jpg", "n": "10", "dt": "0.1", "ang": "80", "w": "260", "dist": "6", "ev": "basq_m", "q": "1", "cx": "1.35"}
	for x in OS.get_cmdline_user_args():
		if "=" in x:
			a[x.trim_prefix("--").get_slice("=", 0)] = x.get_slice("=", 1)
	Gfx.apply(int(a["q"]))
	Borrao.nivel = 0
	get_viewport().mesh_lod_threshold = 5.0 if int(a["q"]) <= 1 else 1.0
	var ev: Dictionary = Roster.event(str(a["ev"]))
	var hud := Hud.new()
	add_child(hud)
	var s: Basket = load("res://scripts/sports/basket.gd").new()
	add_child(s)
	s.set_process(false)
	hud.sport = s
	hud.set_process(false)
	hud.visible = false
	s.setup(ev, Roster.make(ev, "BRA", 1), hud, 78)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	if int(a["q"]) <= 1:
		load("res://tools/play_test.gd")._limpa(s, 2.0)
	Ctl.clear()
	Ctl.bot_on = true
	while s.st != "jogo" and s.t < 60.0:
		Ctl.poll()
		Sport.draw_anim = false
		s.step(1.0 / 60.0)
	Sport.draw_anim = true
	Ctl.bot_on = false
	Ctl.clear()
	var n := int(a["n"])
	var cw := int(a["w"])
	var ch := int(cw * float(a["cx"]))
	var names := str(a["j"]).split(",")
	var g := Image.create(cw * n, ch * names.size(), false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	for r in names.size():
		var nome: String = names[r].get_slice(":", 0)
		var m: Mover = s.M[0][4 if nome in ["cravada", "dupla"] else 0]
		s.st = "jogo"
		s.pend = {}
		s.charge = -1.0
		var sg := signf(s.goal_of(0).z)
		for o: Mover in s.all:
			o.release()
			o.data.erase("gather")
			o.data.erase("crava")
			o.p = Vector3(o.p.x, 0, -sg * absf(o.p.z) - sg * 2.0)
			o.y = 0.0
			o.v = Vector3.ZERO
		var p0: Vector3 = J[nome][0]
		m.p = Vector3(p0.x, 0, p0.z * sg)
		var d := (s.goal_of(0) - m.p) * Vector3(1, 0, 1)
		if nome in ["drible", "parado", "troca", "giro"]:
			d = Vector3(0, 0, sg)
		d = d.normalized()
		m.yaw = atan2(d.x, d.z)
		s.gain(m)
		s.ctl = m
		m.data["ph"] = 0.05
		var v: float = J[nome][1]
		for i in 50:
			# chega à jogada já correndo e driblando
			m.p = Vector3(p0.x, 0, p0.z * sg) - d * v * (50 - i) / 60.0
			m.v = d * v
			m.top = maxf(v, 0.1)
			m.goal = m.p + d * 3.0 * minf(v, 1.0)
			m.yaw = atan2(d.x, d.z)
			_quadro(s, m)
		m.data["cst"] = 0.0
		var alvo: Mover = s.M[0][1]
		alvo.p = m.p + Vector3(-4.0, 0, sg * 1.0)
		match nome:
			"bandeja": s._layup(m, false)
			"cravada", "dupla":
				for k in 60:
					s.pend = {}
					s._layup(m, true)
					if m.data.has("crava") and bool(m.data["crava"]["uma"]) == (nome == "cravada"):
						break
			"arremesso", "suspensao":
				s.ctl = alvo
				s._jumper(m)
				s.pend = {"m": m, "t": Basket.SOLTA, "f": func() -> void: s._launch(m, 0.9, 1.0)}
			"passe", "passe_corre": s._pass(m, alvo)
			"giro":
				Ctl._now["r"] = true
				s._cut(m, d.cross(Vector3.UP))
				Ctl._now["r"] = false
			"troca": s._cut(m, d.cross(Vector3.UP) * (1.0 if float(m.data.get("lado", 1.0)) < 0.0 else -1.0))
			"finta": s._cut(m, d, true)
		var tt := 0.0
		for c in n:
			var fim := 0.02 if c == 0 else tt + float(a["dt"])
			while tt < fim:
				tt += 1.0 / 60.0
				if not m.busy():
					m.goal = m.p + d * v
				_quadro(s, m)
			if a.has("diz"):
				print("%s %.2f y=%.2f aro=%s ik=%s mao_e=%.2v mao_d=%.2v bola=%.2v p=%.2v" % [nome, tt, m.y, m.data.get("aro"), m.a.ik.keys(), m.a.palm(0), m.a.palm(1), s.bp, m.p])
			if DisplayServer.get_name() == "headless":
				continue
			var an := deg_to_rad(float(a["ang"])) + atan2(d.x, d.z)
			var f := Vector3(m.p.x, 1.45 + m.y * 0.5, m.p.z)
			cam.look_at_from_position(f + Vector3(sin(an), 0.10, cos(an)) * float(a["dist"]), f)
			cam.make_current()
			await get_tree().process_frame
			await get_tree().process_frame
			var im := get_viewport().get_texture().get_image()
			var k := float(ch) / im.get_height()
			im.resize(int(im.get_width() * k), ch, Image.INTERPOLATE_LANCZOS)
			im.convert(Image.FORMAT_RGB8)
			g.blit_rect(im, Rect2i((im.get_width() - cw) / 2, 0, cw, ch), Vector2i(c * cw, r * ch))
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
		return
	g.save_jpg(str(a["out"]), 0.88)
	print("ok ", a["out"])
	OS.kill(OS.get_process_id())   # sair da placa de vídeo por software às vezes trava


## Um quadro só do movimento e da bola: sem robô, sem relógio, sem os outros jogadores pensando.
func _quadro(s: Basket, m: Mover) -> void:
	var dt := 1.0 / 60.0
	s.t += dt
	if not s.pend.is_empty() and s.pend.get("m") == m:
		s.pend["t"] = float(s.pend["t"]) - dt
		if float(s.pend["t"]) <= 0.0:
			var f: Callable = s.pend["f"]
			s.pend = {}
			f.call()
	s.own_t += dt
	if s.own == null:
		s._free_ball(dt)
	s._step_one(m, dt)
	s._place_ball(dt)
	for a: Athlete in s.ath:
		if a == m.a or a.global_position.distance_to(m.p) < 6.0:
			a.tick(dt)
	s._after_pose(dt)

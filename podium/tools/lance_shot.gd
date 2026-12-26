extends Node
## Gestos gravados (scripts/anim/lance.gd), drible e marcação num atleta de verdade, em grade: uma linha por gesto.
## bash tools/run.sh --foto lance_shot --g=arremesso,bandeja,drible:4,marca:2 --out=/tmp/l.jpg [--n=10] [--dt=0.12] [--ang=70] [--w=260]
## "drible:V" e "marca:V" correm a V m/s, viram e param; os outros nomes são os de assets/animacoes/lances.json.
var w: Node3D
var ball: MeshInstance3D


func _ready() -> void:
	var a := {"g": "arremesso", "out": "/tmp/l.jpg", "n": "10", "dt": "0.12", "ang": "70", "w": "260", "alt": "2.02", "esq": "0", "kit": "basquete"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.trim_prefix("--").get_slice("=", 0)] = s.get_slice("=", 1)
	Gfx.apply(1)
	AthleteBody.warm_up()
	w = Node3D.new()
	add_child(w)
	_cena()
	var spec := {"sexo": "m", "altura": float(a["alt"]), "musculo": 0.75, "gordura": 0.2, "cabelo": "raspado", "pele": "#7a4a30"}
	var kit := {"top_sleeve": -1.0, "top_hem": -0.3, "top_col": Color("#0a8f3c"), "bot_leg": 0.45, "bot_col": Color("#1540a0"), "sock": 0.25}
	var built := AthleteBody.build(spec)
	ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	ball.mesh = sm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color("#d8702a")
	ball.material_override = bm
	w.add_child(ball)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 30
	cam.make_current()
	var n := int(a["n"])
	var cw := int(a["w"])
	var ch := int(cw * 1.35)
	var names := str(a["g"]).split(",")
	var g := Image.create(cw * n, ch * names.size(), false, Image.FORMAT_RGB8)
	for r in names.size():
		var nome := names[r].get_slice(":", 0)
		var v := float(names[r].get_slice(":", 1)) if ":" in names[r] else 0.0
		var at := Athlete.create(spec, kit, built)
		at.set_process(false)
		w.add_child(at)
		var m := Mover.new(at, Vector3.ZERO, 0.0)
		m.inert = true
		var L: Lance = null
		if nome == "drible":
			at.acervo = Steps.de("quique")
		elif nome == "marca":
			at.acervo = Steps.de("guarda")
			m.slide = true
			m.stance = "marca"
		else:
			for i in 30:
				m.step(1.0 / 60.0)
				at.advance(1.0 / 60.0)
			L = m.gesto(nome, {"mirror": a["esq"] == "1", "mira": Vector3(0, 0, 6)})
		var tt := 0.0
		for c in n:
			var alvo := 0.02 if c == 0 else tt + float(a["dt"])
			while tt < alvo:
				tt += 1.0 / 60.0
				if L == null:
					var u := tt / (float(a["dt"]) * n)
					var d := Vector3(0, 0, 1) if u < 0.45 else (Vector3(1, 0, 0.2).normalized() if u < 0.8 else Vector3.ZERO)
					if nome == "marca":
						d = Vector3(1, 0, 0) if u < 0.5 else (Vector3(-1, 0, -0.4).normalized() if u < 0.85 else Vector3.ZERO)
						m.face = m.p + Vector3(0, 0, 5)
					m.go(m.p + d * 3.0, v)
				m.step(1.0 / 60.0)
				at.advance(1.0 / 60.0)
			ball.visible = at.bola != Vector3.INF
			if ball.visible:
				ball.position = at.global_transform * at.bola
			elif L != null and (Lance.meta[nome]["marcos"] as Dictionary).has("toca"):
				# chute: a bola espera no chão e sai no contato, para o +Z
				ball.visible = true
				ball.scale = Vector3.ONE * 0.92
				if L.t <= L.marco:
					ball.position = at.global_transform * L.bola(L.t)
				else:
					ball.position += Vector3(0, 0.6, 9.0) * float(a["dt"])
			var an := deg_to_rad(float(a["ang"]))
			var f := Vector3(m.p.x, 1.25 + m.y * 0.4, m.p.z)
			cam.look_at_from_position(f + Vector3(sin(an), 0.12, cos(an)) * 6.6, f)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var h := im.get_height()
			var cut := im.get_region(Rect2i((im.get_width() - int(h / 1.35)) / 2, 0, int(h / 1.35), h))
			cut.resize(cw, ch, Image.INTERPOLATE_LANCZOS)
			g.blit_rect(cut, Rect2i(0, 0, cw, ch), Vector2i(c * cw, r * ch))
		at.visible = false
		print(names[r], " ", Time.get_ticks_msec(), " ms")
	g.save_jpg(str(a["out"]), 0.88)
	get_tree().quit()


func _cena() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	we.environment = e
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.40, 0.44, 0.52)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.84, 0.9)
	e.ambient_light_energy = 0.7
	w.add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-55, 30, 0)
	sol.light_energy = 1.6
	sol.shadow_enabled = true
	w.add_child(sol)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#b98a55")
	fl.material_override = fm
	w.add_child(fl)

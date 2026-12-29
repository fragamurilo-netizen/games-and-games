extends Node
## Vôlei em grade: do ponto ao saque (--parte=ida) ou o instante de cada toque de perto (--parte=toque).
## bash tools/run.sh --foto volei_shot --parte=toque --ev=volei_m --out=/tmp/v.jpg
const DT := 1.0 / 60.0


func _ready() -> void:
	var a := {"ev": "volei_m", "parte": "toque", "out": "/tmp/v.jpg", "q": "1", "w": "480", "col": "4", "n": "8"}
	for x in OS.get_cmdline_user_args():
		if "=" in x:
			a[x.trim_prefix("--").get_slice("=", 0)] = x.get_slice("=", 1)
	Gfx.apply(int(a["q"]))
	Borrao.nivel = 0
	Sport.draw_anim = true
	Reposicao.force = str(a["parte"]) == "ida"
	seed(11)
	var ev := Roster.event(str(a["ev"]))
	var v := Volley.new()
	var hud := Hud.new()
	add_child(v)
	v.add_child(hud)
	hud.sport = v
	hud.set_process(false)
	hud.visible = false
	v.set_process(false)
	v.setup(ev, Roster.make(ev, "BRA", 11), hud, 31)
	Cast.wait(Cast.start(v.specs()))
	v.build()
	v.cine.cala = true
	Ctl.clear()
	Ctl.bot_on = true
	v.phase = "play"
	v.live = true
	v._match()
	var n := int(a["n"])
	var col := int(a["col"])
	var cw := int(a["w"])
	var ch := cw * 9 / 16 if str(a["parte"]) == "ida" else cw
	var g := Image.create(cw * col, ch * ceili(n / float(col)), false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 30
	var i := 0
	var tempo := 0.0
	var prox := 0.6
	if str(a["parte"]) == "ida":
		v.st = "jogo"
		v.nx = {}
		v.last_i = 1
		v.rally = 3
		v.bp = Vector3(1.0, 2.8, 0.5)
		v._launch(v.bp, v.W(1, Vector2(-1.0, 5.0), 0.11), 0.5)
	while i < n and tempo < 60.0:
		var kd := str(v.nx.get("kind", ""))
		var m: Mover = null
		if kd in ["dig", "set", "atk"]:
			m = v.M[v.nx["s"]][v.nx["i"]]
		elif kd == "bloqueio":
			m = v.nx["m"]
		elif v.st == "saque":
			m = v.M[v.server][v.srv]
		var foi := v.toque._t
		if str(a["parte"]) != "ida":
			v._bot(DT)
		v.t += DT
		v._tick(DT)
		v.cam.step(DT)
		for x: Mover in v.M[0] + v.M[1]:
			if x == m or x.a.global_position.distance_to(v.bp) < 3.5 or int(tempo * 60.0) % 4 == 0:
				x.a.tick(DT)
		v._after_pose(DT)
		tempo += DT
		var quero := false
		if str(a["parte"]) == "ida":
			quero = tempo > prox
			if quero:
				prox += 1.35
				v.cam.make_current()
		else:
			quero = v.toque._t < 0.02 and foi > 0.05
			if quero:
				var c: Vector3 = v.ball.position
				var f := (c + v.toque._quem.p + Vector3.UP * (1.0 + v.toque._quem.y)) * 0.5
				var lado := 1.0 if i % 2 == 0 else -1.0
				cam.look_at_from_position(f + Vector3(2.9 * lado, 0.35, 2.6 * (1.0 if v.toque._quem.p.z > 0.0 else -1.0)), f)
				cam.make_current()
		if not quero:
			continue
		for k in 2:
			await get_tree().process_frame
		var im := get_viewport().get_texture().get_image()
		var esc := float(ch) / im.get_height()
		im.resize(maxi(cw, int(im.get_width() * esc)), ch, Image.INTERPOLATE_LANCZOS)
		im.convert(Image.FORMAT_RGB8)
		g.blit_rect(im, Rect2i((im.get_width() - cw) / 2, 0, cw, ch), Vector2i((i % col) * cw, (i / col) * ch))
		i += 1
	g.save_jpg(str(a["out"]), 0.88)
	print("ok ", i)
	OS.kill(OS.get_process_id())

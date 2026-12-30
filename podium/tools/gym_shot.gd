extends Node
const Bn := preload("res://scripts/athlete/bones.gd")
## Folha de fotos de perto da ginástica, sem o ginásio em volta (rápido, para conferir pose e mãos no aparelho).
## bash tools/run.sh --foto gym_shot --ev=argolas --sd=1 --n=12 --cam=2.2,0.6,3.4 [--niv=2] [--de=0 --ate=60] [--st=segura] --out=/tmp/x
## --mede=1 imprime a maior distância entre a palma e o aparelho em cada estado (sem precisar de foto).
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	Gfx.apply(int(a.get("nivel", 0)))
	var ev := Roster.event(str(a.get("ev", "argolas"))).duplicate(true)
	if a.has("curta"):
		ev["p"]["curta"] = true
	var hud := Hud.new()
	var s: Routine = Routine.new()
	Routine.nua = true
	Sport.draw_anim = true
	Cast.stub = false
	add_child(s)
	hud.sport = s
	var ps := Roster.make(ev, "BRA", int(a.get("sd", 1)))
	ps = ps.slice(0, 2)
	s.setup(ev, ps, hud, int(a.get("sd", 1)) + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	s.phase = "play"
	s._play()
	var niv := int(a.get("niv", -1))
	if niv >= 0:
		s.me_v.d["bot"] = 1
		for k in s.picks.size():
			s.picks[k] = niv
	s.rv_v.a.visible = false
	s._start_serie()
	s._routes.clear()
	s._entering = -1
	s._inicia()
	var c: PackedStringArray = str(a.get("cam", "2.2,0.6,3.4")).split(",")
	var off := Vector3(float(c[0]), float(c[1]), float(c[2]))
	var cam := Camera3D.new()
	cam.fov = float(a.get("fov", 40))
	add_child(cam)
	cam.current = true
	var me := s.me_v
	var n := int(a.get("n", 12))
	var de := float(a.get("de", 0.3))
	var ate := float(a.get("ate", 30.0))
	var alvo: String = str(a.get("st", ""))
	var k := 0
	var prox := de
	var folha: Image = null
	var cols := int(a.get("cols", 4))
	var lin := ceili(float(n) / cols)
	var pior := {}
	while not me.p.done and k < n:
		s.t += 1.0 / 60.0
		s._tick(1.0 / 60.0)
		for x in [me.a]:
			(x as Athlete).advance(1.0 / 60.0)
		if a.has("mede"):
			for q in 2:
				var g: Dictionary = me.a.ik.get("mao_e" if q == 0 else "mao_d", {})
				var ar: float = float((me.d.get("lv", [0.0, 0.0]) as Array)[q]) if s.kind == "cavalo" else 0.0
				if g.has("pos") and float(g.get("w", 1.0)) > 0.9 and ar < 0.02:
					var dd := me.a.palm(q).distance_to(me.a.global_transform * (g["pos"] as Vector3))
					pior[me.p.st] = maxf(float(pior.get(me.p.st, 0.0)), dd)
					if a.has("det") and dd > float(a["det"]):
						print("%.2f %s mao %d %.1f cm fi %.0f mx %s hx %s alvo %s %s" % [me.p.T, me.p.st, q, dd * 100.0, float(me.p.get("fi")) if s.kind == "cavalo" else rad_to_deg(float(me.p.get("th"))), str(me.p.get("mx")), str(me.d.get("hx")), str(g["pos"]), str(me.p.e.get("n", ""))])
		var ok: bool = me.p.T >= prox and (alvo == "" or alvo.split("+").has(me.p.st))
		if not ok or a.has("mede"):
			continue
		prox = me.p.T + (ate - de) / n
		var q := me.a.bone_pos(0)
		cam.position = q + off
		cam.look_at(q + Vector3(0, float(a.get("dy", 0.0)), 0))
		me.a.paused = true
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		me.a.paused = false
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		if folha == null:
			folha = Image.create(im.get_width() * cols, im.get_height() * lin, false, Image.FORMAT_RGB8)
		folha.blit_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i((k % cols) * im.get_width(), (k / cols) * im.get_height()))
		print("%d: %.1f s %s %s" % [k, me.p.T, me.p.st, str(me.p.e.get("n", ""))])
		k += 1
	if a.has("mede"):
		for x: String in pior:
			print("%s %s: palma a %.1f cm do aparelho no pior quadro" % [ev["id"], x, float(pior[x]) * 100.0])
		get_tree().quit()
		return
	if folha != null:
		folha.save_jpg(str(a.get("out", "/tmp/gym")) + ".jpg", 0.88)
	OS.kill(OS.get_process_id())

extends Node
## Rede do gol: a bola estufa o pano, a costura não abre, a trave não solta e tudo volta ao repouso.
## bash tools/run.sh rede_gol_test   (com --foto e --out=/tmp/rede grava os quadros do impacto)
const DT := 1.0 / 60.0
var bad := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHOU ", what)


func _ready() -> void:
	var out := ""
	var only := ""
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--out="):
			out = s.substr(6)
		if s.begins_with("--tipo="):
			only = s.substr(7)
	RenderingServer.render_loop_enabled = false
	Stage.quality = 2
	for kind: String in ["futebol", "handebol", "hoquei", "polo", "lacrosse"]:
		if not only.is_empty() and kind != only:
			continue
		Sport.draw_anim = not out.is_empty()
		var world := Node3D.new()
		add_child(world)
		var t := TeamSport.new()
		t.kind = kind
		t._rules()
		t.HL = t.C.HL
		t.HW = t.C.HW
		world.add_child(t)
		t.set_process(false)
		t.set_physics_process(false)
		t._goal(-1.0)
		var net: GoalNet = NetCloth.grupos[-1]
		var gw := float(t.C.gw)
		var gd := float(t.C.gd)
		var y0 := 0.0 if kind != "polo" else t.Y_POOL
		var cam: Camera3D
		var ball: Node3D = null
		if not out.is_empty():
			cam = Camera3D.new()
			world.add_child(cam)
			Stage.sky(world, "dia", 33.0)
			Stage.ground(world, "grama", Vector2(48, 48), Vector3(0, 0, -t.HL))
			cam.fov = 38
			cam.position = Vector3(gw * 1.5 + 2.4, y0 + 1.7, -t.HL + gw + 3.0)
			cam.look_at(Vector3(0.4, y0 + float(t.C.gh) * 0.45, -t.HL - gd * 0.5))
			ball = Gear.ball(str(t.C.bola), 1.0)
			world.add_child(ball)
		t.bp = Vector3(gw * 0.34, y0 + float(t.C.gh) * 0.55, -t.HL + 0.4)
		t.bv = Vector3(2.0, 2.0, -26.0)
		var deep := 0.0
		var far := 0.0
		var gap := 0.0
		var us := 0
		for k in 430:
			var from := t.bp
			var q := [t.bp, t.bv]
			t._advance_ball(q, DT)
			t.bp = q[0]
			t.bv = q[1]
			t._in_net(DT)
			var u0 := Time.get_ticks_usec()
			net.step_ball(t.bp, (t.bp - from) / DT, float(t.C.R), DT)
			us = maxi(us, Time.get_ticks_usec() - u0)
			far = maxf(far, absf(t.bp.z) - t.HL)
			for i in net.P.size():
				deep = maxf(deep, net.P[i].distance_to(net.H[i]))
				if net.pin[i]:
					gap = maxf(gap, net.P[i].distance_to(net.H[i]))
			if not out.is_empty() and k in [0, 5, 8, 13, 22, 60]:
				ball.position = t.bp
				for i in 2:
					await get_tree().process_frame
					RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image().save_jpg("%s_%s_%02d.jpg" % [out, kind, k], 0.94)
		check(deep > 0.10, "%s: a rede estufa (%.2f m)" % [kind, deep])
		check(far < gd * 1.24, "%s: a bola fica no gol (%.2f m)" % [kind, far])
		check(gap < 1e-5, "%s: amarras da trave" % kind)
		check(t.bv.length() < 3.0, "%s: a bola morre na rede (%.1f m/s)" % [kind, t.bv.length()])
		check(net.awake <= 0.0 or kind in ["hoquei", "polo"], "%s: a rede descansa" % kind)
		for i in net.panels.size():
			for k in net.panels[i].P.size():
				check(net.panels[i].P[k].is_equal_approx(net.P[net._map[i][k]]), "%s: costura" % kind)
		print("%s: %d nós, %d fios, estufa %.2f m, bola %.2f m além da linha, pior passo %d us" % [kind, net.P.size(), net.rest.size(), deep, far, us])
		world.free()
	print("rede do gol: %d verificações, %d falhas" % [checks, bad])
	get_tree().quit(int(bad > 0))

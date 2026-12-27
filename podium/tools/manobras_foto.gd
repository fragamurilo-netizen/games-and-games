extends Node
## Tira de fotos de uma manobra, de perto, sem esperar a volta: quadro a quadro do salto ao pouso ou do encaixe no ferro.
## bash tools/run.sh --foto manobras_foto --ev=skate_rua_m --m=flip:2:1,trilho:l+,borda:u,rev --out=/tmp/man
## BMX: --ev=bmx_free_m --m=bmx:+,trilho:u,manual

func _ready() -> void:
	var evid := "skate_rua_m"
	var out := "/tmp/man"
	var lista: PackedStringArray = ["flip:2:1"]
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--ev="):
			evid = s.substr(5)
		elif s.begins_with("--out="):
			out = s.substr(6)
		elif s.begins_with("--m="):
			lista = s.substr(4).split(",")
	RenderingServer.render_loop_enabled = false
	Stage.quality = 2
	Sport.draw_anim = true
	var ev := Roster.event(evid)
	var s := SkateRun.new()
	var hud := Hud.new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 5), hud, 82)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	if OS.has_environment("SEM_TORCIDA"):
		for n in s.find_children("*", "MultiMeshInstance3D", true, false):
			(n as Node3D).hide()
	hud.hide()
	Ctl.clear()
	Ctl.bot_on = true
	var dt := 1.0 / 60.0
	for m in lista:
		var q := m.split(":")
		s._begin(0)
		s.acting = false
		s.p = Vector3(2, 0, -8.0 if not s.bmx else -14.0)
		s.p.y = s.H(s.p.x, s.p.z)
		s.v = Vector3(0, 0, 5)
		for j in 10:
			s._place(dt)
			s.A().advance(dt)
		var fotos: Array = [3, 7, 12, 17, 22, 28, 36, 46]
		var btn := {}
		var r := {}
		match q[0]:
			"flip":
				s.nollie = q.size() > 3
				s.pop_flip = [int(q[1]), int(q[2])]
				s.charge = 1.0
				s._launch(true, 0.5)
			"bmx":
				s.charge = 1.0
				s._launch(true)
				s.v.y += 2.4
				s._gira_bmx(q[1])
				fotos = [4, 9, 15, 21, 28, 36, 44, 54]
			"grab":
				s.charge = 1.0
				s._launch(true)
				s.v.y += 2.0
				btn = {"y": true, "l": q[1].ends_with("+")}
				fotos = [6, 14, 22, 30]
			"rev":
				btn = {"y": true}
				fotos = [2, 6, 10, 14, 18, 24]
			"derrapa":
				btn = {"y": true}
				fotos = [4, 10, 18, 30, 40]
			"manual":
				btn = {"b": true}
				fotos = [10, 18, 28, 38]
			"queda":
				s.v = Vector3(0, 0, 6)
				s.moves = [{}, {}, {}] if q.size() > 1 else []      # "queda:solta" força o corpo mole
				s._wipe("TESTE")
				fotos = [3, 9, 16, 26, 40, 60, 84, 100]
			"trilho", "borda":
				for e: Dictionary in s.rails:
					if (q[0] == "borda") == e.has("liga"):
						r = e
						if q[0] == "trilho" and str(e["nome"]) != "barra":
							continue
						break
				var a: Vector3 = r["a"]
				var b: Vector3 = r["b"]
				s._launch(true)
				s.p = a.lerp(b, 0.12) + Vector3.UP * 0.2
				s.v = (b - a).normalized() * (4.2 if q[0] == "trilho" else 0.3) + Vector3.DOWN * 0.5
				btn = {"b": true, "l": q[1].ends_with("+")}
				fotos = [2, 6, 12, 20, 30, 40]
		var dir: Vector2 = {"u": Vector2(0, 1), "d": Vector2(0, -1), "l": Vector2(-1, 0), "r": Vector2(1, 0)}.get(q[1].trim_suffix("+") if q.size() > 1 else "", Vector2.ZERO)
		for j in 110:
			Ctl.bot_btn = btn if (q[0] != "rev" or j < 3) and (q[0] != "manual" or j > 5) else {}
			if q[0] in ["grab", "trilho", "borda"]:
				Ctl.bot_dir = dir if j < 2 else Vector2.ZERO
			Ctl.poll(dt)
			s.t += dt
			if s.mode == "trilho":
				s.bal = 0.05 * sin(j * 0.2)
			s._tick(dt)
			s.A().advance(dt)
			if j in fotos:
				var lado := Vector3(sin(s.yaw + 1.15), 0, cos(s.yaw + 1.15))
				s.cam.place(s.p + lado * (2.7 if not s.bmx else 3.4) + Vector3.UP * 0.95, s.p + Vector3.UP * (0.72 if not s.bmx else 0.8), 34)
				for k in 1:
					await get_tree().process_frame
					RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image().save_jpg("%s_%s_%03d.jpg" % [out, m.replace(":", "_"), j], 0.92)
		print(m, " -> ", s.moves, " ", s.mode)
	get_tree().quit()

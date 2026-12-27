extends Node
## Mãos de perto, em várias situações: bash tools/run.sh --foto mao_shot --m=parado,corrida,emo:aceno@0.9 --out=/tmp/mao.jpg
## Cada coluna é um momento; em cima a mão esquerda vista de lado, embaixo a direita vista de frente.
## --s=7 semente do primeiro atleta (cada coluna usa a seguinte) --ev=100m --pais=BRA --mesmo (o mesmo atleta em todas)
func _ready() -> void:
	var g := {"m": "parado,parado,corrida,emo:aceno@0.9,emo:explica@0.9,emo:punho@0.7", "out": "/tmp/mao.jpg", "s": "3", "ev": "100m", "pais": "BRA", "mesmo": "0", "t": "2.0"}
	for s in OS.get_cmdline_user_args():
		g[s.trim_prefix("--").get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	AthleteBody.warm_up()
	var ms: PackedStringArray = str(g["m"]).split(",")
	var n := ms.size()
	var tam := get_viewport().get_visible_rect().size
	var lado := tam.x / n
	var alto := minf(lado * 1.2, tam.y / 2.0)
	var ev := Roster.event(g["ev"])
	for k in n:
		var p: Dictionary = Roster.make(ev, g["pais"], int(g["s"]) + (0 if g["mesmo"] == "1" else k))[0]
		var kit := {"top_sleeve": -1.0, "top_hem": 0.1, "top_col": Color("#0a8f3c"), "bot_leg": 0.2, "bot_col": Color("#1540a0"), "sock": 0.1}
		for f in 2:
			var c := SubViewportContainer.new()
			var v := SubViewport.new()
			v.own_world_3d = true
			v.size = Vector2i(int(lado), int(alto))
			v.msaa_3d = Viewport.MSAA_4X
			v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			c.position = Vector2(lado * k, alto * f)
			c.add_child(v)
			add_child(c)
			var w := Node3D.new()
			v.add_child(w)
			Stage.studio(w)
			var a := Athlete.create(p["spec"], kit)
			a.info = p
			a.set_process(false)
			w.add_child(a)
			var m := ms[k]
			var t := float(g["t"])
			if m.begins_with("emo:"):
				a.play("parado", {"blend": 0.0})
				a.emote(m.substr(4).get_slice("@", 0))
				if "@" in m:
					t = float(m.get_slice("@", 1))
			elif m.begins_with("corrida"):
				a.run_at(9.5)
				t = float(m.get_slice("@", 1)) if "@" in m else 1.0
			else:
				a.play("parado", {"blend": 0.0})
				t += k * 1.3
			for i in int(t * 30.0):
				a.advance(1.0 / 30.0)
			var q := a.palm(f)
			var cam := Camera3D.new()
			w.add_child(cam)
			cam.fov = 14.0
			cam.look_at_from_position(q + (Vector3(1.5, 0.12, 0.35) if f == 0 else Vector3(-0.45, 0.12, 1.5)) * float(g.get("d", "1.0")), q + Vector3(0, -0.01, 0))
			cam.current = true
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(g["out"], 0.92)
	OS.kill(OS.get_process_id())

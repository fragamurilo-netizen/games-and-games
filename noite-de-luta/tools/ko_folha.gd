extends SceneTree
## xvfb-run godot --path . --fixed-fps 60 --script res://tools/ko_folha.gd -- --golpes=gancho,chute_alto --out=folha.png
## Uma linha por nocaute, do golpe ao corpo parado, com câmera solta ao lado da dupla. Cada item é golpe:jeito:lado, em que o
## jeito é o do motor (costas, cara, desaba, apaga, corpo, perna) e o lado é quem bate (0 ou 1). `--tempos=` segundos em relação
## ao contato, `--cam=` como em golpe_folha, `--semente=`, `--div=`. `--medir` não desenha: diz para que lado a mão ia e para que
## lado o corpo foi.
const Loose := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const W := 330
const H := 300


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--" + k:
			return "1"
		if a.begins_with("--%s=" % k):
			return a.get_slice("=", 1)
	return d


func _initialize() -> void:
	var list := _arg("golpes", "gancho,direto,uppercut,chute_alto").split(",")
	var times: Array[float] = []
	for t in _arg("tempos", "-0.05,0.0,0.06,0.14,0.24,0.34,0.46,0.60,0.80,1.1,1.6,2.4").split(","):
		times.append(float(t))
	var cam := int(_arg("cam", "1"))
	var measure := _arg("medir", "") != ""
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(W, H)
	root.min_size = Vector2i(W, H)
	AppSettings.fight_quality = int(_arg("qualidade", "2")) if not measure else 1
	RenderingServer.render_loop_enabled = false
	var sheet := Image.create(times.size() * (W + 2), list.size() * (H + 2), false, Image.FORMAT_RGB8)
	var last := []
	for row in list.size():
		var item := String(list[row]).split(":")
		var k := item[0]
		var style := item[1] if item.size() > 1 and item[1] != "" else "costas"
		var who := int(item[2]) if item.size() > 2 else 0
		var w := GameWorld.new()
		w.rng.seed = int(_arg("semente", "5"))
		var div := _arg("div", "M77")
		var a := FighterGenerator.make(w, div, 74.0, 27, div.begins_with("F"), "BRA")
		var b := FighterGenerator.make(w, div, 74.0, 28, div.begins_with("F"), "USA")
		a.base = "muay_thai"
		b.base = "boxe"
		var st := FightStage2D.new()
		st.setup(w, a, b)
		st.time_scale = AppSettings.FIGHT_MOTION[0]
		st.size = Vector2(W, H)
		st.intro = false
		st._act_n = row * 7
		var view := FightView3D.new()
		view.setup(st)
		view.size = Vector2(W, H)
		root.add_child(view)
		await process_frame
		st.set_process(false)
		view.set_process(false)
		for n in 70:
			st._process(1.0 / 60.0)
			view._process(1.0 / 60.0)
		var zone := "body" if style == "corpo" else ("leg" if style == "perna" else "head")
		var base := {"r": 1, "t": 12.3, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1}
		st.add_beat({"type": "golpe", "side": who, "k": k, "z": zone, "hit": true, "dmg": 1.6, "quality": 0.9, "rock": [0.8 * who, 0.8 * (1 - who)], "shock": 1.2}.merged(base))
		st.add_beat({"type": "fim", "side": who, "m": "KO", "ko": style, "shock": 1.2}.merged(base))
		var t := -INF
		var next := 0
		var at := FightStage2D._contact_time(k)
		var start := Vector3.ZERO
		var way := Vector3.ZERO
		for n in 900:
			st._process(1.0 / 60.0)
			view._process(1.0 / 60.0)
			if is_inf(t):
				if st._act.get("type", "") == "golpe" and float(st._act.p) >= at:
					t = 0.0
					start = (view._figs[1 - who].spots[0] as PackedVector3Array)[Loose.HEAD]
			else:
				t += 1.0 / 60.0
			if way == Vector3.ZERO and view._reel._now[1 - who].spin != Vector3.ZERO:
				way = view._reel._now[1 - who].spin
			if is_inf(t):
				continue
			if not measure and next < times.size() and t >= times[next] - 0.001:
				await _shoot(sheet, view, st, next, row, cam, 1 - who)
				next += 1
			if t > times[times.size() - 1] + 0.02:
				break
		var p: PackedVector3Array = view._figs[1 - who].spots[0]
		var front := Vector3((st.rigs[1 - who] as Rig2D).dir, 0, 0)
		var chest := Loose.chest_of(p)
		var off := (p[Loose.HEAD] - start) * Vector3(1, 0, 1)
		var side := front.cross(Vector3.UP)
		print("%s:%s:%d | golpe ia frente %.2f direita %.2f | cabeça foi frente %.1f direita %.1f U | %s, cabeça para %s" % [k, style, who, way.dot(front), way.dot(side), off.dot(front), off.dot(side),
			"de costas" if chest.x.y > 0.35 else ("de bruços" if chest.x.y < -0.35 else "de lado"), _clock(chest.y, front, side)])
		last.append(p)
		view.queue_free()
		await process_frame
	if not measure:
		sheet.save_png(_arg("out", "/tmp/ko.png"))
	quit()


func _clock(line: Vector3, front: Vector3, side: Vector3) -> String:
	var a := rad_to_deg(atan2(line.dot(side), line.dot(front)))
	return "%.0f° (0 é para o rival, 90 a direita dele)" % a


func _shoot(sheet: Image, view: FightView3D, st: FightStage2D, col: int, row: int, cam: int, who: int) -> void:
	var p: PackedVector3Array = view._figs[who].spots[0]
	var mid := Vector3.ZERO
	for i in 2:
		var q: PackedVector3Array = view._figs[i].spots[0]
		mid += (q[Loose.HIP] + q[Loose.NECK]) * (0.15 if i != who else 0.35)
	mid.y = 2.6
	for node: Node in view.find_children("*", "Node3D", true, false):
		if view._ref_fig.values().has(node):
			(node as Node3D).visible = false
	view._hud.visible = false
	view._cam.fov = 24.0
	var c: Vector3 = [Vector3(0.0, 2.4, 23.0), Vector3(9.5, 4.4, 20.0), Vector3(-9.0, 4.5, -20.0), Vector3(0.0, 25.0, 0.1), Vector3(-21.0, 4.4, 7.0)][cam]
	view._cam.look_at_from_position(mid + c, mid, Vector3.UP if cam != 3 else Vector3.FORWARD)
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	RenderingServer.render_loop_enabled = false
	var img := root.get_texture().get_image().get_region(Rect2i(0, 0, W, H))
	img.convert(Image.FORMAT_RGB8)
	sheet.blit_rect(img, Rect2i(0, 0, W, H), Vector2i(col * (W + 2), row * (H + 2)))

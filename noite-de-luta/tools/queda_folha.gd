extends SceneTree
## xvfb-run godot --path . --fixed-fps 60 --script res://tools/queda_folha.gd -- --quedas=duplo_passa,seoi --out=folha.png
## Uma linha por queda gravada (`grapple_clips.gd`), do primeiro passo à acomodação, com câmera solta ao lado da dupla.
## `--cols=` quantas fotos por queda, `--passo=` segundos entre elas, `--cam=0` de lado, 1 de três quartos, 2 do outro lado,
## 3 de cima, `--g=lateral` a posição em que o motor para, `--td=` a técnica, `--real=a,b` atletas, `--dur=` a duração do
## lance, `nega:sprawl:duas_pernas` no lugar do nome é a queda defendida, `--longe=` a distância entre os dois no começo. `--segue=passa:montada,raspa:guarda:1,gnp,quieto:3` põe lances
## depois da queda (tipo:posição:quem; `levanta::1` é quem estava por baixo ficando em pé, `clinch::0` e `solta::1:empurra`; `fin:guarda:0:triangulo:1` é a finalização de quem está por baixo; `quieto:3` deixa
## três segundos livres) e fotografa a sequência inteira. `--salta=` começa as fotos depois destes segundos, e
## `--golpe=2` no começo do segundo golpe por cima.

const W := 300
const H := 250


func _initialize() -> void:
	var names := PackedStringArray(["duplo_passa"])
	var real := PackedStringArray()
	var path := "/tmp/quedas.png"
	var cols := 12
	var every := 0.14
	var cam := 1
	var g := "lateral"
	var td := "duas_pernas"
	var dur := 0.0
	var far := 0.0
	var seed_v := 5
	var then := PackedStringArray()
	var late := 0.0
	var pound := 0
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--quedas="):
			names = v.split(",")
		elif a.begins_with("--real="):
			real = v.split(",")
		elif a.begins_with("--out="):
			path = v
		elif a.begins_with("--cols="):
			cols = int(v)
		elif a.begins_with("--passo="):
			every = float(v)
		elif a.begins_with("--cam="):
			cam = int(v)
		elif a.begins_with("--g="):
			g = v
		elif a.begins_with("--td="):
			td = v
		elif a.begins_with("--dur="):
			dur = float(v)
		elif a.begins_with("--longe="):
			far = float(v)
		elif a.begins_with("--segue="):
			then = v.split(",")
		elif a.begins_with("--golpe="):
			pound = int(a.get_slice("=", 1))
		elif a.begins_with("--salta="):
			late = float(v)
		elif a.begins_with("--semente="):
			seed_v = int(v)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(W, H)
	root.min_size = Vector2i(W, H)
	AppSettings.fight_quality = 2
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var pair: Array[Fighter] = [FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA"), FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")]
	if real.size() == 2:
		RealWorld.pending = true
		w = WorldGenerator.generate(2027)
		for f: Fighter in w.fighters.values():
			if RealPhotos.eligible(f, w):
				var n := real.find(RealPhotos.slug(f.first, f.last))
				if n >= 0:
					pair[n] = f
	RenderingServer.render_loop_enabled = false
	var clips: Array[String] = []
	if names[0] == "*":
		names = PackedStringArray()
		for spec: Dictionary in FightView3D.MatFlow.Clips.book().clipes:
			names.append(spec.nome)
	var sheet := Image.create(cols * (W + 2), names.size() * (H + 2), false, Image.FORMAT_RGB8)
	for row in names.size():
		var st := FightStage2D.new()
		st.setup(w, pair[0], pair[1])
		st.time_scale = AppSettings.FIGHT_MOTION[0]
		st.size = Vector2(W, H)
		st.intro = false
		var view := FightView3D.new()
		view.setup(st)
		view._floor.pin_throw = names[row]
		view.size = Vector2(W, H)
		root.add_child(view)
		await process_frame
		st.set_process(false)
		view.set_process(false)
		if far > 0.0:
			st.rigs[0].px = -far * 0.5
			st.rigs[1].px = far * 0.5
		for n in 20:
			st._process(1.0 / 60.0)
			view._process(1.0 / 60.0)
		var beat := {"r": 1, "t": 1.0, "type": "queda", "side": 0, "pos": "chao", "g": g, "top": 0, "cage": false, "dist": 1, "td": td, "ok": true}
		if names[row].begins_with("nega:"):
			# nega:defesa:técnica é a queda defendida; com `:grade`, de costas na tela.
			beat.merge({"pos": "solto", "g": "", "top": -1, "ok": false, "how": names[row].get_slice(":", 1), "td": names[row].get_slice(":", 2),
				"cage": names[row].ends_with(":grade")}, true)
		st.add_beat(beat)
		var clock := 0.0
		var next := 0
		var info := ""
		var queue := Array(then)
		var rest := 0.0
		var top := 0
		var where := g
		var pounds := 0
		while next < cols:
			st._process(1.0 / 60.0)
			view._process(1.0 / 60.0)
			if dur > 0.0 and not st._act.is_empty() and float(st._act.dur) != dur:
				st._act.dur = dur
			clock += 1.0 / 60.0
			if st._act.is_empty() and not view._floor.playing() and rest <= 0.0 and not queue.is_empty():
				var item := String(queue.pop_front())
				var kind := item.get_slice(":", 0)
				if kind == "quieto":
					rest = float(item.get_slice(":", 1))
				else:
					if item.get_slice_count(":") > 1:
						where = item.get_slice(":", 1)
					if item.get_slice_count(":") > 2:
						top = int(item.get_slice(":", 2))
					elif kind == "raspa":
						top = 1 - top
					var data := {"r": 1, "t": 1.0, "type": kind, "side": top, "pos": "chao", "g": where, "top": top, "cage": false, "dist": 1, "ok": true}
					if kind == "gnp":
						# gnp:posição:quem:soco|martelo|cotovelada|joelhada:postura
						var gk := item.get_slice(":", 3) if item.get_slice_count(":") > 3 else "soco"
						data.merge({"gk": gk, "hit": true, "dmg": 0.6, "z": "body" if gk == "joelhada" else "head", "k": "gnp",
							"posture": float(item.get_slice(":", 4)) if item.get_slice_count(":") > 4 else 0.5})
						pounds += 1
					elif kind == "fin":
						# fin:posição:quem está por cima:golpe:quem ataca
						data.merge({"sub": item.get_slice(":", 3), "lock": true})
						data.side = int(item.get_slice(":", 4))
					elif kind in ["levanta", "clinch", "solta"]:
						# levanta::quem; clinch::quem; solta::quem:empurra
						data.merge({"pos": "clinch" if kind == "clinch" else "solto", "g": "", "top": -1, "push": item.ends_with("empurra"), "force": 0.7}, true)
						where = ""
					st.add_beat(data)
					rest = 0.35
			rest -= 1.0 / 60.0
			if info == "" and view._floor.playing():
				info = "%s ritmo %.2f espera %.2f lona %.2f dura %.2f" % [view._floor._take.name, view._floor._rate, view._floor._lead, view._floor._take.mat, view._floor._take.length()]
			if pound > 0 and next == 0:
				if pounds < pound or st._act.get("type", "") != "gnp":
					continue
				late = clock
			if clock < late + every * float(next):
				continue
			var mid := Vector3.ZERO
			for who: Dictionary in view._figs:
				var p: PackedVector3Array = who.spots[0] if who.has("spots") else PackedVector3Array()
				if p.size() > 1:
					mid += p[0] * 0.5
			mid.y = 1.9
			for node: Node in view.find_children("*", "Node3D", true, false):
				if view._ref_fig.values().has(node):
					(node as Node3D).visible = false
			view._hud.visible = false
			view._cam.fov = 44.0
			var c: Vector3 = [Vector3(0.0, 2.2, 19.0), Vector3(8.5, 4.5, 16.5), Vector3(-9.0, 5.0, -16.0), Vector3(0.0, 21.0, 0.1)][cam]
			view._cam.look_at_from_position(mid + c * 0.58, mid, Vector3.UP if cam != 3 else Vector3.FORWARD)
			RenderingServer.render_loop_enabled = true
			await process_frame
			await process_frame
			var im := root.get_texture().get_image().get_region(Rect2i(0, 0, W, H))
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(next * (W + 2), row * (H + 2)))
			RenderingServer.render_loop_enabled = false
			next += 1
		clips.append(info if info != "" else "%s: sem gravação" % names[row])
		view.queue_free()
		await process_frame
	sheet.save_png(path)
	print("\n".join(clips))
	quit()

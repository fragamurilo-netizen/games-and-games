extends SceneTree
## xvfb-run godot --path . --script res://tools/mat_sheet.gd -- --real=a,b [--pos=guarda,meia] [--t=1.5,3] [--topo=0] --out=folha.png
## As posições de chão em 3D por três câmeras soltas (de lado, de cima e de três quartos), para
## conferir de perto o encaixe dos dois corpos. Uma linha por posição e instante.
## `--postura=0,1` prende cada posição nessas posturas de `mat_positions.gd`, uma linha para cada.
## `--cameras=0` escolhe as câmeras (0 de lado, 1 de cima, 2 a 4 de três quartos) e `--cols=` as colunas da folha.
## `--passa=meia` ou `--passa=guarda:1` troca de posição (e de quem está por cima) e lê `--t` a partir daí.
## `--fin=triangulo:b:guarda,mata_leao:t:costas` mostra finalizações encaixadas (golpe, quem ataca, posição).
## `--lance=soco|cotovelada|martelo|joelhada` solta esse golpe e lê `--t` a partir dele; `--serie=3` emenda três.

const W := 640
const H := 440


func _beat(type: String, side: int, g: String, data: Dictionary) -> Dictionary:
	var out := {"r": 1, "t": 1.0, "type": type, "side": side, "pos": "chao", "g": g, "top": side, "cage": false, "dist": 1}
	out.merge(data, true)
	return out


func _initialize() -> void:
	var names := PackedStringArray(["guarda", "meia", "lateral", "montada", "costas"])
	var times := PackedFloat64Array([1.5])
	var real := PackedStringArray()
	var path := "/tmp/chao.png"
	var top := 0
	var act := ""
	var series := 1
	var pins := PackedInt32Array([-1])
	var cams := [0, 1, 2]
	var cols := 3
	var then := ""
	var subs := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--pos="):
			names = v.split(",")
		elif a.begins_with("--t="):
			times = v.split_floats(",")
		elif a.begins_with("--real="):
			real = v.split(",")
		elif a.begins_with("--topo="):
			top = int(v)
		elif a.begins_with("--lance="):
			act = v
		elif a.begins_with("--serie="):
			series = int(v)
		elif a.begins_with("--postura="):
			pins = PackedInt32Array(Array(v.split(",")).map(func(n: String) -> int: return int(n)))
		elif a.begins_with("--cameras="):
			cams = Array(v.split(",")).map(func(n: String) -> int: return int(n))
			cols = cams.size()
		elif a.begins_with("--cols="):
			cols = int(v)
		elif a.begins_with("--passa="):
			then = v
		elif a.begins_with("--fin="):
			subs = v.split(",")
		elif a.begins_with("--out="):
			path = v
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(W, H)
	root.min_size = Vector2i(W, H)
	AppSettings.fight_quality = 2
	var w := GameWorld.new()
	w.rng.seed = 5
	var pair: Array[Fighter] = [FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA"), FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")]
	if real.size() == 2:
		RealWorld.pending = true
		w = WorldGenerator.generate(2027)
		for f: Fighter in w.fighters.values():
			if RealPhotos.eligible(f, w):
				var n := real.find(RealPhotos.slug(f.first, f.last))
				if n >= 0:
					pair[n] = f
	# Só desenha na hora da foto (pede --fixed-fps; tirar daqui se o jogo ganhar partículas de GPU).
	RenderingServer.render_loop_enabled = false
	var shots: Array[Image] = []
	var rows := []
	for g in names:
		for pin in pins:
			rows.append([g, pin])
	if not subs.is_empty():
		rows = []
		for item in subs:
			# "kimura:b:guarda": o golpe, quem ataca (t por cima, b por baixo) e a posição.
			rows.append([item.get_slice(":", 2), -1, item.get_slice(":", 0), item.get_slice(":", 1)])
	for row: Array in rows:
		var g := String(row[0])
		var st := FightStage2D.new()
		st.setup(w, pair[0], pair[1])
		st.time_scale = AppSettings.FIGHT_MOTION[0]
		st.size = Vector2(W, H)
		st.intro = false
		var view := FightView3D.new()
		view.setup(st)
		view._floor.pinned = int(row[1])
		view.size = Vector2(W, H)
		root.add_child(view)
		await process_frame
		st.set_process(false)
		view.set_process(false)
		st.add_beat(_beat("queda", top, g, {"td": "duas_pernas", "ok": true}))
		var clock := 0.0
		var landed := -1.0
		var sent := false
		var next := 0
		while next < times.size() and clock < 30.0:
			st._process(1.0 / 60.0)
			view._process(1.0 / 60.0)
			clock += 1.0 / 60.0
			if landed < 0.0:
				if st._act.is_empty() and clock > 0.5:
					landed = clock
				continue
			if then != "" and not sent and clock - landed > 1.0:
				sent = true
				landed = clock
				var who := int(then.get_slice(":", 1)) if ":" in then else top
				st.add_beat(_beat("passa" if who == top else "raspa", who, then.get_slice(":", 0), {}))
			if act != "" and not sent and clock - landed > 1.0:
				sent = true
				landed = clock
				for n in series:
					st.add_beat(_beat("gnp", top, g, {"gk": act, "hit": true, "dmg": 0.6, "z": "body" if act == "joelhada" else "head"}))
			if row.size() > 2 and not sent and clock - landed > 1.0:
				sent = true
				landed = clock
				st.add_beat(_beat("fin", top if row[3] == "t" else 1 - top, g, {"sub": row[2], "lock": true, "top": top}))
			if ((act + then != "" or row.size() > 2) and not sent) or clock - landed < times[next]:
				continue
			next += 1
			var mid := Vector3.ZERO
			for who: PackedVector3Array in view._floor.shown:
				for k: int in [1, 9, 10, 11, 12, 13, 14]:
					mid += who[k] / 14.0
			for node: Node in view.find_children("*", "Node3D", true, false):
				if view._ref_fig.values().has(node):
					(node as Node3D).visible = false
			view._hud.visible = false
			view._cam.fov = 24.0
			RenderingServer.render_loop_enabled = true
			for n: int in cams:
				var c: Array = [[Vector3(0.0, 2.6, 12.5), Vector3.UP], [Vector3(0.0, 13.0, 0.1), Vector3.FORWARD], [Vector3(9.0, 5.0, -8.0), Vector3.UP], [Vector3(-9.0, 5.0, 6.0), Vector3.UP], [Vector3(-9.0, 5.0, -6.0), Vector3.UP]][n]
				view._cam.look_at_from_position(mid + (c[0] as Vector3), mid, c[1])
				await process_frame
				await process_frame
				var im := root.get_texture().get_image().get_region(Rect2i(0, 0, W, H))
				im.convert(Image.FORMAT_RGB8)
				shots.append(im)
			RenderingServer.render_loop_enabled = false
		view.queue_free()
		await process_frame
	var sheet := Image.create(cols * (W + 4), ceili(shots.size() / float(cols)) * (H + 4), false, Image.FORMAT_RGB8)
	for n in shots.size():
		sheet.blit_rect(shots[n], Rect2i(0, 0, W, H), Vector2i((n % cols) * (W + 4), (n / cols) * (H + 4)))
	sheet.save_png(path)
	quit()

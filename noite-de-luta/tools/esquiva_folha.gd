extends SceneTree
## xvfb-run godot --path . --fixed-fps 60 --script res://tools/esquiva_folha.gd -- --saidas=direita,esquerda,baixo,tras,pendulo --out=folha.png
## A esquiva da luta de boxe jogada, uma linha por saída: a cabeça anda com a física de `boxing_slip.gd` e o corpo é o da luta.
## Saídas: direita, esquerda, baixo, tras, frente, pendulo (por baixo, de um lado ao outro), balanco (lado a lado), tombo (o soco que
## não achou nada). `--cam=` 0 de lado, 1 de três quartos, 2 do outro lado, 3 de cima, 4 de trás de quem esquiva, 5 de frente para ele.
## `--cols=`, `--passo=`, `--canhoto`, `--longe=`, `--sem` é a pose sem `slip_3d.gd`, `--medir` só imprime: pés, joelhos, bacia, tronco e cabeça quadro a quadro.

const W := 330
const H := 380
const DT := 1.0 / 60.0


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--" + k:
			return "1"
		if a.begins_with("--%s=" % k):
			return a.get_slice("=", 1)
	return d


## O polegar: segundos desde o começo e para onde ele manda (x para o outro, y para a direita de quem esquiva).
func _stick(way: String, t: float) -> Vector2:
	match way:
		"direita": return Vector2(0, 1) if t < 0.55 else Vector2.ZERO
		"esquerda": return Vector2(0, -1) if t < 0.55 else Vector2.ZERO
		"baixo": return Vector2(1, 0) if t < 0.55 else Vector2.ZERO
		"tras": return Vector2(-1, 0) if t < 0.55 else Vector2.ZERO
		"pendulo": return Vector2(0, -1) if t < 0.20 else (Vector2(1, 0) if t < 0.46 else (Vector2(0, 1) if t < 0.75 else Vector2.ZERO))
		"balanco": return Vector2(0, 1 if fmod(t, 0.84) < 0.42 else -1)
	return Vector2.ZERO


func _ring(pair: Array[Fighter], _w: GameWorld, apart: float) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var e := FightEngine.new()
	e.setup(pair[0], pair[1], 4, false, rng, {"narrate": true, "rules": {"boxing": true, "cage": false, "elbows": false, "round_s": 180.0}})
	e.play_rules = true
	e.begin_round()
	e.set_control(0)
	e._pilot.distance = apart
	e.dist = roundi(apart)
	e._pilot._decide[1] = 30.0
	return e


func _initialize() -> void:
	var list := _arg("saidas", "direita,esquerda,baixo,tras,pendulo").split(",")
	var cols := int(_arg("cols", "10"))
	var every := float(_arg("passo", "0.09"))
	var cam := int(_arg("cam", "1"))
	var measure := _arg("medir", "") != ""
	var apart := float(_arg("longe", "1.0"))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(W, H)
	root.min_size = Vector2i(W, H)
	AppSettings.fight_quality = int(_arg("qualidade", "2"))
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "41"))
	var pair: Array[Fighter] = [FighterGenerator.make(w, "M70", 74.0, 26, false, "BRA", "boxe"), FighterGenerator.make(w, "M70", 74.0, 27, false, "USA", "boxe")]
	for f in pair:
		f.base = "boxe"
		f.southpaw = false
	pair[0].southpaw = _arg("canhoto", "") != ""
	RenderingServer.render_loop_enabled = false
	var sheet := Image.create(cols * (W + 2), list.size() * (H + 2), false, Image.FORMAT_RGB8)
	for row in list.size():
		var st := FightStage2D.new()
		st.setup(w, pair[0], pair[1])
		st.gloved = true
		for i in 2:
			st.rigs[i].equip_boxer(pair[i], i == 1)
		st.size = Vector2(W, H)
		st.intro = false
		var view := FightView3D.new()
		view.setup(st)
		view.slipping = _arg("sem", "") == ""
		view.size = Vector2(W, H)
		root.add_child(view)
		await process_frame
		st.set_process(false)
		view.set_process(false)
		var e := _ring(pair, w, apart)
		var over := 0.0
		var clock := -1.0
		var next := 0
		var n := 0
		while next < cols:
			e.direct_lean(_stick(list[row], clock) if clock >= 0.0 else Vector2.ZERO)
			e._pilot._decide[1] = 30.0
			e._pilot.distance = apart
			e.dist = roundi(apart)
			e.direct_step(DT, Vector2.ZERO)
			over = (smoothstep(0.0, 0.16, clock) * (1.0 - smoothstep(0.34, 0.75, clock))) if list[row] == "tombo" else 0.0
			var state := e.direct_state()
			if over > 0.0:
				state.over = Vector2(over, 0.0)
			st.set_direct_state(state)
			st._process(DT)
			view._process(DT)
			if measure and clock > -0.1:
				var p: PackedVector3Array = view._figs[0].spots[0]
				print("%s %.2f cabeca %s pedido %s bacia %s pes %s %s joelhos %s %s" % [list[row], clock, p[2], (e._pilot._heads.shown(0.0)[0] as Vector3) / 0.215, p[0], p[13], p[14], p[11], p[12]])
			if clock >= every * float(next) - 0.001:
				if not measure:
					await _shoot(sheet, view, next, row, cam)
				next += 1
			clock += DT
			n += 1
		view.queue_free()
		await process_frame
	if not measure:
		sheet.save_png(_arg("out", "/tmp/esquiva.png"))
	quit()


func _shoot(sheet: Image, view: FightView3D, next: int, row: int, cam: int) -> void:
	var mid := Vector3.ZERO
	for who: Dictionary in view._figs:
		mid += (who.spots[0] as PackedVector3Array)[0] * 0.5
	mid.y = 4.0
	for node: Node in view.find_children("*", "Node3D", true, false):
		if view._ref_fig.values().has(node):
			(node as Node3D).visible = false
	if cam == 5:
		view._figs[1].body.skel.visible = false
	view._hud.visible = false
	view._cam.fov = 20.0
	var c: Vector3 = [Vector3(0.0, 1.4, 25.0), Vector3(12.5, 3.4, 20.0), Vector3(-9.0, 3.5, -22.0), Vector3(0.0, 26.0, 0.1), Vector3(-23.0, 3.4, 5.0), Vector3(25.0, 1.5, 4.0)][cam]
	view._cam.look_at_from_position(mid + c * (0.72 if cam == 5 else 0.9), mid, Vector3.UP if cam != 3 else Vector3.FORWARD)
	RenderingServer.render_loop_enabled = true
	for n in 4 if next == 0 else 2:
		await process_frame
	var im := root.get_texture().get_image().get_region(Rect2i(0, 0, W, H))
	im.convert(Image.FORMAT_RGB8)
	sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(next * (W + 2), row * (H + 2)))
	RenderingServer.render_loop_enabled = false

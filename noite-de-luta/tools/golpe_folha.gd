extends SceneTree
## xvfb-run godot --path . --fixed-fps 60 --script res://tools/golpe_folha.gd -- --golpes=chute_baixo:leg,chute_alto:head:block --out=folha.png
## Uma linha por golpe (golpe:zona:defesa:lado), do começo do lance à volta, com câmera solta ao lado da dupla. Sem defesa o
## golpe entra; `vento` é quem erra. `--cols=` quantas fotos, `--passo=` segundos entre elas, `--de=` quando começa em relação ao
## contato, `--cam=0` de lado, 1 de três quartos, 2 do outro lado, 3 de cima, 4 de trás de quem bate, `--sem` desliga a camada
## gravada, `--real=a,b` atletas, `--div=` divisão dos inventados, `--longe=` a distância, `--canhoto` quem bate é canhoto.
## `--direto` é o golpe de quem joga, no tempo do controle. `--medir` só imprime, quadro a quadro, a ponta que bate, o alvo e os pés.
## `--resumo` é uma linha por golpe: quanto faltou ou sobrou no contato, a velocidade do pé, quanto o apoio deslizou e o maior
## salto de junta de cada um dos dois, do começo do lance à volta.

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
	var list := _arg("golpes", "chute_baixo:leg").split(",")
	var cols := int(_arg("cols", "12"))
	var every := float(_arg("passo", "0.08"))
	var from := float(_arg("de", "-0.30"))
	var cam := int(_arg("cam", "1"))
	var brief := _arg("resumo", "") != ""
	var measure := _arg("medir", "") != "" or brief
	var off := _arg("sem", "") != ""
	var far := float(_arg("longe", "0"))
	var seed_v := int(_arg("semente", "5"))
	var direct := _arg("direto", "") != ""
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(W, H)
	root.min_size = Vector2i(W, H)
	AppSettings.fight_quality = int(_arg("qualidade", "2"))
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var div := _arg("div", "M77")
	var fem := div.begins_with("F")
	var pair: Array[Fighter] = [FighterGenerator.make(w, div, 74.0, 27, fem, "BRA"), FighterGenerator.make(w, div, 74.0, 28, fem, "USA")]
	pair[0].base = "muay_thai"
	pair[1].base = "boxe"
	pair[0].southpaw = _arg("canhoto", "") != ""
	pair[1].southpaw = false
	if _arg("alturas", "") != "":
		pair[0].height_cm = int(_arg("alturas", "").get_slice("x", 0))
		pair[1].height_cm = int(_arg("alturas", "").get_slice("x", 1))
	var real := _arg("real", "").split(",", false)
	if real.size() == 2:
		RealWorld.pending = true
		w = WorldGenerator.generate(2027)
		for f: Fighter in w.fighters.values():
			if RealPhotos.eligible(f, w):
				var n := real.find(RealPhotos.slug(f.first, f.last))
				if n >= 0:
					pair[n] = f
	RenderingServer.render_loop_enabled = false
	var sheet := Image.create(cols * (W + 2), list.size() * (H + 2), false, Image.FORMAT_RGB8)
	for row in list.size():
		var item := String(list[row])
		var k := item.get_slice(":", 0)
		var z := item.get_slice(":", 1) if item.get_slice_count(":") > 1 else "head"
		var guard := item.get_slice(":", 2) if item.get_slice_count(":") > 2 else ""
		var who := int(item.get_slice(":", 3)) if item.get_slice_count(":") > 3 else 0
		# A primeira passada só acha o quadro do contato; a segunda fotografa em volta dele.
		var due := -1
		for shot in 2:
			var st := FightStage2D.new()
			st.setup(w, pair[0], pair[1])
			st.time_scale = AppSettings.FIGHT_MOTION[0]
			st.size = Vector2(W, H)
			st.intro = false
			var view := FightView3D.new()
			view.setup(st)
			view.size = Vector2(W, H)
			root.add_child(view)
			await process_frame
			st.set_process(false)
			view.set_process(false)
			if far > 0.0:
				st.rigs[0].px = -far * 0.5
				st.rigs[1].px = far * 0.5
			for n in 70:
				st._process(1.0 / 60.0)
				view._process(1.0 / 60.0)
			if off:
				view._blow = Quiet.new()
			var hit := guard == ""
			st.add_beat({"r": 1, "t": 1.0, "type": "golpe", "side": who, "pos": "solto", "k": k, "z": z, "hit": hit, "dmg": 0.7 if hit else 0.0,
				"quality": 0.85, "cadence": 100, "dist": 1, "top": -1, "g": "", "cage": false, "def": "" if guard == "vento" else guard, "power": 0.7, "direct": direct})
			var at := FightStage2D._contact_time(k)
			var next := 0
			for n in 400:
				st._process(1.0 / 60.0)
				view._process(1.0 / 60.0)
				if shot == 0:
					if st._act.get("type", "") == "golpe" and float(st._act.p) >= at:
						due = n
						break
					continue
				var clock := float(n - due) / 60.0
				if measure:
					if brief:
						_gather(st, view, who, clock)
					elif clock >= from:
						_tell(st, view, who, clock)
					if clock > 1.1:
						break
				elif clock >= from + every * float(next) - 0.001:
					await _shoot(sheet, view, st, next, row, cam)
					next += 1
					if next >= cols:
						break
			view.queue_free()
			await process_frame
		if brief:
			_sum_up(item)
		else:
			print("%s contato no quadro %d" % [item, due])
	if not measure:
		sheet.save_png(_arg("out", "/tmp/golpes.png"))
	quit()


const NAMES := ["bacia", "pescoço", "cabeça", "ombroD", "ombroE", "cotoveloD", "cotoveloE", "maoD", "maoE", "quadrilD", "quadrilE", "joelhoD", "joelhoE", "pesD", "pesE", "pontaD", "pontaE"]
var _seen: Array = [PackedVector3Array(), PackedVector3Array()]
var _speed: Array = [PackedVector3Array(), PackedVector3Array()]
var _sum := {}


func _gather(st: FightStage2D, view: FightView3D, who: int, clock: float) -> void:
	if clock < -0.9:
		return
	for i in 2:
		var p: PackedVector3Array = (view._figs[i].spots[0] as PackedVector3Array).duplicate()
		var before: PackedVector3Array = _seen[i]
		if not before.is_empty():
			var v := PackedVector3Array()
			v.resize(p.size())
			for n in p.size():
				v[n] = (p[n] - before[n]) * 60.0 * 0.215
				var old: PackedVector3Array = _speed[i]
				if not old.is_empty():
					# O estalo é a mudança de velocidade de um quadro para o outro.
					var snap := v[n].distance_to(old[n])
					if snap > float((_sum.get("salto%d" % i, [0.0]) as Array)[0]):
						_sum["salto%d" % i] = [snap, NAMES[n], clock]
				if i == who and n in [13, 14] and clock < 0.02 and v[n].length() > float(_sum.get("pe", 0.0)):
					_sum.pe = v[n].length()
			_speed[i] = v
		_seen[i] = p
	var b: Variant = view._blow._now[who] if view._blow._now.size() > who else null
	var g: Variant = view._blow._now[1 - who] if view._blow._now.size() > who else null
	if g != null and g.guard != "":
		_sum.defesa = g.guard
	if b == null:
		return
	var q: PackedVector3Array = view._figs[who].spots[0]
	if b.fixed and b.t < 0.25:
		if not _sum.has("apoio"):
			_sum.apoio = q[15 + b.stand]
		_sum.desliza = maxf(float(_sum.get("desliza", 0.0)), ((_sum.apoio as Vector3) - q[15 + b.stand]).length() * 21.5)
	if b.shown == 0.0 and not _sum.has("falta"):
		var cue := st.motion_cue()
		var mark: Dictionary = b.ghost if b.wide else view._blow._mark(b, cue, view._figs[1 - who], FightView3D.StrikeFlow.Build.new())
		if not mark.is_empty():
			_sum.falta = _gap(view, who, b, q, mark) * 21.5
		_sum.passo = b.from.distance_to(b.spot) * 21.5
		_sum.mix = b.mix
		_sum.quem = b.low.quem


## Da pele da perna que bate à pele do alvo, em U: positivo é vão, negativo é perna dentro do corpo.
func _gap(view: FightView3D, who: int, b: Variant, q: PackedVector3Array, mark: Dictionary) -> float:
	var least := INF
	var body: Dictionary = view._figs[who]
	var girth: PackedFloat32Array = view._blow._edge_girth(who, b, float(body.joints.U), q, b.way)
	var legs: PackedVector3Array = FightView3D.StrikeFlow._blade(q, b, Basis.IDENTITY, Vector3.ZERO)
	for some: Variant in mark.flesh:
		for n in legs.size():
			if some is Array:
				var ruler: float = (some[1] as Transform3D).basis.y.length()
				var at: Vector3 = (some[1] as Transform3D) * legs[n]
				var out := maxf(0.0, maxf(some[0].low - at.y, at.y - some[0].high))
				var side: float = Vector2(at.x, at.z).length() - some[0].radius(at)
				least = minf(least, ((Vector2(out, maxf(0.0, side)).length() if out > 0.0 else side) / ruler - girth[n]) / float(body.joints.U))
				continue
			var t: Transform3D = some
			var inv := t.affine_inverse()
			var c := inv * legs[n]
			var s := c.length()
			var slope := (inv.basis.transposed() * (c / s)).length()
			least = minf(least, ((s - 1.0) / slope - girth[n]) / float(body.joints.U))
	return least


func _sum_up(item: String) -> void:
	var line := "%-34s" % item
	line += "falta %+5.1f cm  pé %4.1f m/s  apoio %4.1f cm  passo %3.0f  alto %.2f  %s %s" % [float(_sum.get("falta", NAN)), float(_sum.get("pe", 0.0)), float(_sum.get("desliza", 0.0)),
		float(_sum.get("passo", NAN)), float(_sum.get("mix", 0.0)), _sum.get("quem", "fora"), _sum.get("defesa", "-")]
	for i in 2:
		var a: Array = _sum.get("salto%d" % i, [0.0, "", 0.0])
		line += "  estalo%d %4.1f %s %+.2f" % [i, a[0], a[1], a[2]]
	print(line)
	_sum = {}
	_seen = [PackedVector3Array(), PackedVector3Array()]
	_speed = [PackedVector3Array(), PackedVector3Array()]


class Quiet extends FightView3D.StrikeFlow:
	func over(_i: int, _brain: FightStage2D, _r: Rig2D, _body: Human3D, _goal: PackedVector3Array, _seen: PackedVector3Array, _u: float, _line: Array, _foe: Dictionary, _dt: float) -> Dictionary:
		return {}


func _shoot(sheet: Image, view: FightView3D, _st: FightStage2D, next: int, row: int, cam: int) -> void:
	var mid := Vector3.ZERO
	for who: Dictionary in view._figs:
		var p: PackedVector3Array = who.spots[0] if who.has("spots") else PackedVector3Array()
		if p.size() > 1:
			mid += p[0] * 0.5
	mid.y = 3.6
	for node: Node in view.find_children("*", "Node3D", true, false):
		if view._ref_fig.values().has(node):
			(node as Node3D).visible = false
	view._hud.visible = false
	view._cam.fov = 20.0
	var c: Vector3 = [Vector3(0.0, 1.4, 23.0), Vector3(9.5, 3.4, 20.0), Vector3(-9.0, 3.5, -20.0), Vector3(0.0, 25.0, 0.1), Vector3(-21.0, 3.4, 7.0)][cam]
	view._cam.look_at_from_position(mid + c, mid, Vector3.UP if cam != 3 else Vector3.FORWARD)
	RenderingServer.render_loop_enabled = true
	for n in 4 if next == 0 else 2:
		await process_frame
	var im := root.get_texture().get_image().get_region(Rect2i(0, 0, W, H))
	im.convert(Image.FORMAT_RGB8)
	sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(next * (W + 2), row * (H + 2)))
	RenderingServer.render_loop_enabled = false


func _tell(st: FightStage2D, view: FightView3D, who: int, clock: float) -> void:
	var a: PackedVector3Array = FightView3D.Steady.points(view._figs[who])
	var q: PackedVector3Array = view._figs[who].spots[0]
	var b: Variant = view._blow._now[who] if view._blow._now.size() > who else null
	var line := "m %+.3f p%.2f " % [clock, float(st._act.get("p", -1.0))]
	if b == null:
		print(line, "fora")
		return
	var s: int = b.swing
	line += "w%.2f t%+.3f mix%.2f frac%.2f push%.2f ang%.0f giro%.0f passo%.2f " % [b.w, b.t, b.mix, b.frac, b.push.length(), rad_to_deg(b.aim.get_angle()), rad_to_deg(b.turn), b.from.distance_to(b.spot)]
	var k := FightView3D.StrikeFlow._edge(q, s, b.frac)
	var mark: Dictionary = view._blow._mark(b, st.motion_cue(), view._figs[1 - who], FightView3D.StrikeFlow.Build.new())
	if not mark.is_empty():
		line += "falta%+.2f " % _gap(view, who, b, q, mark)
	if _arg("joelho", "") != "":
		line += "J(%.2f %.2f %.2f) Q(%.2f %.2f %.2f) P(%.2f %.2f %.2f) estica%.3f " % [q[11 + s].x, q[11 + s].y, q[11 + s].z, q[9 + s].x, q[9 + s].y, q[9 + s].z, q[13 + s].x, q[13 + s].y, q[13 + s].z, q[9 + s].distance_to(q[13 + s]) / (q[9 + s].distance_to(q[11 + s]) + q[11 + s].distance_to(q[13 + s]))]
	if _arg("ombro", "") != "":
		for n in [1, 3, 4, 7, 8, 9, 10]:
			line += "%s(%.1f %.1f %.1f) " % [NAMES[n], q[n].x, q[n].y, q[n].z]
	line += "apoio(%.2f %.2f %.2f) pe(%.2f %.2f %.2f) firme%.2f" % [a[15 + b.stand].x, a[15 + b.stand].y, a[15 + b.stand].z, a[13 + s].x, a[13 + s].y, a[13 + s].z, a[13 + s].distance_to(q[13 + s])]
	print(line)

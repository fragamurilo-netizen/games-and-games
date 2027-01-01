extends SceneTree
## O jeito de cada escola no corpo que vai para a tela (vista 3D, depois de apoio, separação e firmeza): mesmo atleta,
## mesmo rival, só a escola muda. Mede base, altura da bacia, inclinação do tronco, altura e distância das mãos, guarda de
## lado, balanço e passos, e confere que escolas diferentes não viraram a mesma silhueta no caminho.
## godot --headless --path . --script res://tools/estilos_3d_probe.gd -- [--bases=boxe,wrestling] [--secs=5]
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 360x420 --script res://tools/estilos_3d_probe.gd -- --out=/tmp/e.png
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const BASES := "boxe,muay_thai,karate,taekwondo,capoeira,wrestling,judo,bjj"
const DT := 1.0 / 60.0
## A diferença que já se nota em cada medida.
const SEEN := {"base": 0.06, "bacia": 0.03, "tronco": 4.0, "mao_f": 0.20, "mao_t": 0.20, "longe": 0.25, "lado": 9.0, "balanco": 0.05, "passos": 0.5}
## Duas escolas quaisquer têm de diferir pelo menos isto na soma das medidas (1 = uma diferença que se nota).
const LEAST := 2.0


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	RenderingServer.render_loop_enabled = false
	var out := _arg("out", "")
	var list := _arg("bases", BASES).split(",")
	var size := DisplayServer.window_get_size() if out != "" else Vector2i(360, 420)
	var grid := Image.create(size.x * 4, size.y * ceili(list.size() / 4.0), false, Image.FORMAT_RGB8) if out != "" else null
	var rows := {}
	for n in list.size():
		rows[list[n]] = await _one(list[n], float(_arg("secs", "5")), size, grid, n)
	var keys := SEEN.keys()
	print("%-12s %s" % ["ESCOLA", "  ".join(keys.map(func(k: String) -> String: return k.rpad(7)))])
	for b: String in list:
		print("%-12s %s" % [b, "  ".join(keys.map(func(k: String) -> String: return ("%.2f" % rows[b][k]).rpad(7)))])
	var fails := 0
	var least := ["", 99.0]
	for i in list.size():
		for j in range(i + 1, list.size()):
			var sum := 0.0
			for k: String in keys:
				sum += minf(2.0, absf(float(rows[list[i]][k]) - float(rows[list[j]][k])) / float(SEEN[k]))
			if sum < float(least[1]):
				least = ["%s e %s" % [list[i], list[j]], sum]
			if sum < LEAST:
				fails += 1
				print("FALHA %s e %s parecidas demais: %.1f" % [list[i], list[j], sum])
	print("mais parecidas: %s, %.1f" % least)
	if grid != null:
		grid.save_png(out)
	print("estilos_3d_probe: ", "%d falha(s)" % fails if fails else "ok")
	quit(mini(fails, 1))


func _one(base: String, secs: float, size: Vector2i, grid: Image, n: int) -> Dictionary:
	var w := GameWorld.new()
	w.rng.seed = 41
	var pair: Array[Fighter] = [FighterGenerator.make(w, "M77", 74.0, 27, false, "BRA"), FighterGenerator.make(w, "M77", 74.0, 28, false, "USA")]
	for f in pair:
		f.height_cm = 180
		f.southpaw = false
	pair[0].base = base
	pair[0].base2 = base
	pair[1].base = "mma"
	var st := FightStage2D.new()
	st.setup(w, pair[0], pair[1])
	st.intro = false
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	st.set_process(false)
	view.set_process(false)
	view._hud.visible = false
	await process_frame
	st.add_beat({"r": 1, "t": 1.0, "type": "estudo", "side": 0, "dist": 2, "cage": false, "pos": "solto", "top": -1, "g": ""})
	var sum := {}
	var highs: Array[float] = []
	var count := 0
	var steps := 0
	var air := [false, false]
	var legs := 1.0
	for tick in int(secs * 60.0) + 60:
		st._process(DT)
		view._process(DT)
		if tick < 60:
			continue
		var p := Steady.points(view._figs[0])
		var q := Steady.points(view._figs[1])
		var u := float(view._figs[0].joints.U)
		legs = (p[LooseBody.HP].distance_to(p[LooseBody.KN]) + p[LooseBody.KN].distance_to(p[LooseBody.AN]))
		var ahead := (q[LooseBody.HIP] - p[LooseBody.HIP]) * Vector3(1, 0, 1)
		ahead = ahead.normalized()
		var flat := (p[LooseBody.AN] - p[LooseBody.AN + 1]) * Vector3(1, 0, 1)
		var lead := 0 if (p[LooseBody.AN] - p[LooseBody.AN + 1]).dot(ahead) > 0.0 else 1
		var spine := p[LooseBody.HIP].direction_to(p[LooseBody.NECK])
		var shoulders := ((p[LooseBody.SH + lead] - p[LooseBody.SH + 1 - lead]) * Vector3(1, 0, 1)).normalized()
		var hands := [p[LooseBody.WR + lead], p[LooseBody.WR + 1 - lead]]
		var now := {"base": flat.length() / legs, "bacia": p[LooseBody.HIP].y / legs, "tronco": rad_to_deg(atan2(spine.dot(ahead), spine.y)),
			"mao_f": (hands[0].y - p[LooseBody.NECK].y) / u, "mao_t": (hands[1].y - p[LooseBody.NECK].y) / u,
			"longe": (hands[0] - p[LooseBody.NECK]).dot(ahead) / u, "lado": rad_to_deg(shoulders.angle_to(ahead))}
		for k: String in now:
			sum[k] = float(sum.get(k, 0.0)) + float(now[k])
		highs.append(p[LooseBody.HIP].y / u)
		count += 1
		for s in 2:
			var up := p[LooseBody.TO + s].y > 0.10 * u
			steps += int(up and not air[s])
			air[s] = up
	for k: String in sum:
		sum[k] = float(sum[k]) / count
	highs.sort()
	sum["balanco"] = highs[int(count * 0.95)] - highs[int(count * 0.05)]
	sum["passos"] = steps / secs
	if grid != null:
		var p := Steady.points(view._figs[0])
		var at := p[LooseBody.HIP] + Vector3(0.4, -0.2, 0)
		view.set_process(false)
		view._cam.global_transform = Transform3D(Basis.IDENTITY, at + Vector3(0.5, 1.0, 11.5)).looking_at(at, Vector3.UP)
		view._cam.fov = 36.0
		view._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		RenderingServer.render_loop_enabled = true
		for k in 4:
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		RenderingServer.render_loop_enabled = false
		grid.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(n % 4 * size.x, n / 4 * size.y))
	view.queue_free()
	st.queue_free()
	await process_frame
	return sum

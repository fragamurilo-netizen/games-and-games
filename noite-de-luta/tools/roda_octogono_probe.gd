extends SceneTree
## A dupla anda pelo octógono de verdade? Luta do motor na vista 3D, medida no chão da arena e não na tela:
##   giro      quanto a linha da luta virou, em voltas somadas e em graus por segundo enquanto os dois estão soltos
##   lona      fração da lona pisada, em quadrados de 1 m, e até onde chegam os pés (nunca além da grade)
##   passos    passos por segundo de cada um, altura do pé no passo, e quanto o pé preso escorrega
## godot --headless --path . --script res://tools/roda_octogono_probe.gd [-- --par=boxe:muay_thai] [--semente=11] [--secs=60] [--mapa=/tmp/mapa.png]

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const DT := 1.0 / 60.0
const M := 0.215
var bad := 0


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _ok(cond: bool, text: String) -> void:
	if not cond:
		print("FALHA ", text)
		bad += 1


func _initialize() -> void:
	var pair := _arg("par", "boxe:muay_thai").split(":")
	var seed_v := int(_arg("semente", "11"))
	var secs := float(_arg("secs", "60"))
	AppSettings.fight_quality = 1
	AppSettings.reduce_motion = false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var fa := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")
	fa.base = pair[0]
	fb.base = pair[1]
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(480, 320)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(480, 320)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var limit := st.bounds + 0.5
	var map := Image.create(320, 320, false, Image.FORMAT_RGBA8)
	map.fill(Color("#20242a"))
	for y in 320:
		for x in 320:
			if _inside(Vector2(x - 160, y - 160) / 10.0, limit) < 0.0:
				map.set_pixel(x, y, Color("#c9ccd0"))
	var real := 0.0
	var clock := 0.0
	var bi := 0
	var turned := 0.0
	var net := 0.0
	var loose := 0.0
	var cells := {}
	var out := -99.0
	var steps := 0
	var slips := 0
	var held := 0
	var rise: Array[float] = []
	var high := [[0.0, 0.0], [0.0, 0.0]]
	var air := [[false, false], [false, false]]
	var had: Array = [PackedVector3Array(), PackedVector3Array()]
	var yaw := 0.0
	e.begin_round()
	while real < secs and e.round_live or bi < e.beats.size() and real < secs:
		if not st.holding():
			clock += DT
		while e.round_live and e.t <= clock:
			e.step_round()
		while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
			st.add_beat(e.beats[bi])
			bi += 1
		st._process(DT)
		view._process(DT)
		real += DT
		if st._ended or st._between or st.in_replay():
			had = [PackedVector3Array(), PackedVector3Array()]
			continue
		var free := String(st.st.get("pos", "solto")) == "solto" and String(st._act.get("type", "")) in ["", "move", "pausa", "estudo", "finta", "golpe"]
		var step := angle_difference(yaw, st.mat_turn.x)
		yaw = st.mat_turn.x
		net += step
		turned += absf(step)
		if free:
			loose += DT
		for i in 2:
			var p: PackedVector3Array = Steady.points(view._figs[i])
			if p.size() < 17:
				had[i] = PackedVector3Array()
				continue
			var u := float(view._figs[i].joints.U)
			var toes := PackedVector3Array()
			for s in 2:
				var spot: Vector3 = view.on_canvas(p[LooseBody.TO + s])
				toes.append(spot)
				out = maxf(out, _inside(Vector2(spot.x, spot.z), limit))
				cells[Vector2i(floori(spot.x * M), floori(spot.z * M))] = true
				var px := Vector2i(roundi(spot.x * 10.0) + 160, roundi(spot.z * 10.0) + 160)
				if Rect2i(0, 0, 320, 320).has_point(px):
					map.set_pixelv(px, Color("#b3202a") if i == 0 else Color("#1f4fb5"))
				if not free:
					continue
				var up := p[LooseBody.TO + s].y / u
				if up > 0.05:
					high[i][s] = maxf(high[i][s], up)
					air[i][s] = true
				elif air[i][s]:
					air[i][s] = false
					steps += 1
					rise.append(float(high[i][s]) * u * M * 100.0)
					high[i][s] = 0.0
				if (had[i] as PackedVector3Array).size() == 2 and up < 0.03 and had[i][s].y < 0.03 * u:
					held += 1
					if ((spot - had[i][s]) * Vector3(1, 0, 1)).length() * M / DT > 0.25:
						slips += 1
			had[i] = toes
	rise.sort()
	var area := 3.31 * pow(limit * M, 2.0)
	print("Roda %s | %.0f s, soltos %.0f | giro somado %.2f voltas (saldo %.2f), %.0f graus/s | lona pisada %.0f%% | pé mais perto da grade %.2f m | passos/s %.2f por atleta, altura %.0f cm (p50) | pé que escorrega %.1f%%" % [
		"%s x %s" % [pair[0], pair[1]], real, loose, turned / TAU, net / TAU, rad_to_deg(turned) / maxf(1.0, loose), 100.0 * cells.size() / area, -out * M, float(steps) / maxf(1.0, loose) * 0.5,
		rise[rise.size() / 2] if not rise.is_empty() else 0.0, 100.0 * slips / maxf(1.0, held)])
	if _arg("mapa", "") != "":
		map.save_png(_arg("mapa", ""))
	if loose > 15.0:
		_ok(rad_to_deg(turned) / loose > 4.0, "a dupla quase não circula")
		_ok(100.0 * cells.size() / area > 12.0, "a dupla não sai do lugar")
		_ok(100.0 * slips / maxf(1.0, held) < 6.0, "pé preso escorregando na lona")
	_ok(out < 0.6, "pé atravessou a grade em %.2f U" % out)
	quit(1 if bad else 0)


## Quanto o ponto passa da grade, em U (negativo por dentro).
func _inside(at: Vector2, limit: float) -> float:
	var most := -99.0
	for n in 8:
		most = maxf(most, at.dot(Vector2.from_angle(TAU * n / 8.0)) - limit)
	return most

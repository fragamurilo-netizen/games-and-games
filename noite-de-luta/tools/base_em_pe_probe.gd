extends SceneTree
## Como os dois ficam em pé na luta 3D, na mesma régua das lutas medidas em vídeo (docs/COMPORTAMENTO_REAL.md, "Como eles andam"):
## joelhos, tronco, pés, quadril entre os pés e altura das mãos longe e perto.
## godot --headless --path . --script res://tools/base_em_pe_probe.gd -- [--pares=karate:wrestling,boxe:muay_thai] [--segundos=20] [--semente=7] [--check]
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const WR := LooseBody.WR
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
const DT := 1.0 / 60.0
## Medida, mediana do vídeo e a faixa em que a mediana do jogo tem de cair.
const REAL := {
	"joelho_f": [18.0, 12.0, 34.0], "joelho_t": [15.0, 12.0, 34.0], "tronco": [-1.0, -7.0, 8.0], "pes": [0.26, 0.20, 0.36],
	"virada": [38.0, 24.0, 58.0], "quadril": [0.42, 0.34, 0.60], "maos_longe": [0.89, 0.35, 1.0], "maos_perto": [0.55, -0.25, 0.60], "distancia": [1.0, 0.75, 1.25]}


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--" + k:
			return "1"
		if a.begins_with("--%s=" % k):
			return a.get_slice("=", 1)
	return d


func _initialize() -> void:
	AppSettings.sound = false
	AppSettings.music = false
	AppSettings.fight_quality = 1
	RenderingServer.render_loop_enabled = false
	await process_frame
	var all := {}
	var pairs := _arg("pares", "mma:mma,boxe:muay_thai,karate:wrestling,jiu_jitsu:kickboxing").split(",")
	var n := 0
	for pair in pairs:
		var got: Array = await _pair(pair.get_slice(":", 0), pair.get_slice(":", 1), float(_arg("segundos", "18")), int(_arg("semente", "7")) + n * 5)
		n += 1
		for i in 2:
			var line := "%-12s" % pair.get_slice(":", i)
			for k: String in REAL:
				var list: Array = got[i][k]
				(all.get_or_add(k, []) as Array).append_array(list)
				line += "  %s %6.2f" % [k, _mid(list, 0.5)]
			print(line)
	var bad := 0
	print("\n%-12s %8s %8s %8s %8s | vídeo" % ["medida", "p10", "mediana", "p90", "faixa"])
	for k: String in REAL:
		var mid := _mid(all[k], 0.5)
		var ok: bool = mid >= float(REAL[k][1]) and mid <= float(REAL[k][2])
		bad += int(not ok)
		print("%-12s %8.2f %8.2f %8.2f %8s | %.2f (%.2f a %.2f)" % [k, _mid(all[k], 0.1), mid, _mid(all[k], 0.9), "ok" if ok else "FORA", REAL[k][0], REAL[k][1], REAL[k][2]])
	print("Base em pé | %d medidas fora" % bad)
	quit(1 if bad > 0 and _arg("check", "") != "" else 0)


static func _mid(v: Array, q: float) -> float:
	if v.is_empty():
		return NAN
	var s := v.duplicate()
	s.sort()
	return float(s[clampi(int(q * s.size()), 0, s.size() - 1)])


func _pair(one: String, two: String, seconds: float, seed_v: int) -> Array:
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var fa := FighterGenerator.make(w, "M77", 74.0, 27, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 74.0, 28, false, "USA")
	fa.base = one
	fb.base = two
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(900, 600)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = st.size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var out: Array[Dictionary] = [{}, {}]
	for i in 2:
		for k: String in REAL:
			out[i][k] = []
	var clock := 0.0
	var real := 0.0
	var bi := 0
	e.begin_round()
	while real < seconds and e.round_live:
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
		if real < 2.5:
			continue
		var kind := String(st._act.get("type", ""))
		if String(st.st.get("pos", "")) != "solto" or st.in_replay() or kind not in ["", "move", "estudo", "pausa", "finta"] or bool(view._figs[0].walking):
			continue
		var ends := [Steady.points(view._figs[0]), Steady.points(view._figs[1])]
		if ends[0].size() < 17 or ends[1].size() < 17:
			continue
		for i in 2:
			_read(out[i], ends[i], ends[1 - i])
	view.queue_free()
	await process_frame
	return out


func _read(out: Dictionary, p: PackedVector3Array, q: PackedVector3Array) -> void:
	# A altura do atleta em pé: perna, tronco, pescoço e cabeça.
	var tall := p[HP].distance_to(p[KN]) + p[KN].distance_to(p[AN]) + p[HIP].distance_to(p[NECK]) + p[NECK].distance_to(p[HEAD]) * 1.75
	var front := ((q[HIP] - p[HIP]) * Vector3(1, 0, 1)).normalized()
	var side := front.cross(Vector3.UP)
	var lead := 0 if p[TO].dot(front) > p[TO + 1].dot(front) else 1
	var rear := 1 - lead
	out.joelho_f.append(_bend(p, lead))
	out.joelho_t.append(_bend(p, rear))
	var trunk := p[NECK] - p[HIP]
	out.tronco.append(rad_to_deg(atan2(trunk.dot(front), trunk.y)))
	var feet := (p[AN + lead] - p[AN + rear]) * Vector3(1, 0, 1)
	out.pes.append(feet.length() / tall)
	out.virada.append(rad_to_deg(atan2(absf(feet.dot(side)), feet.dot(front))))
	out.quadril.append((p[HIP] - p[AN + rear]).dot(feet) / maxf(0.01, feet.length_squared()))
	var far := ((q[HIP] - p[HIP]) * Vector3(1, 0, 1)).length() / tall
	out.distancia.append(far)
	var hands := 0.0
	for s in 2:
		hands += (p[SH + s].y - p[WR + s].y) / maxf(0.1, p[SH + s].y - p[HIP].y) * 0.5
	out["maos_longe" if far > 1.1 else "maos_perto"].append(hands)


static func _bend(p: PackedVector3Array, s: int) -> float:
	return rad_to_deg((p[KN + s] - p[HP + s]).angle_to(p[AN + s] - p[KN + s]))

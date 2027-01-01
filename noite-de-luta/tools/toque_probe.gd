extends SceneTree
## Mede, na luta que passa na tela, se o golpe que conta encosta mesmo: distância da luva ou da canela até a pele no quadro do contato.
## godot --headless --path . --script res://tools/toque_probe.gd -- [--modo=auto|jogo] [--par=boxe,muay_thai] [--semente=11] [--s=60] [--teto]
##   [--dir=PASTA --cam=lado|frente|tres] guarda a foto do contato de cada golpe (pede tela e --fixed-fps: xvfb-run)
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
const DT := 1.0 / 60.0
const CM := 21.5
const MOVES := ["jab", "direto", "gancho", "", "jab", "direto_corpo", "", "chute_baixo", "", "uppercut", "gancho_tras", "", "chute_corpo", "", "jab", "overhand", ""]
## Pele a mais disto da luva, em cm, é golpe no ar.
const FAR := 7.0
var _opt := {"modo": "auto", "par": "boxe,muay_thai", "semente": "11", "s": "60", "dir": "", "cada": "8", "cam": "lado", "de": "0", "quem": "0", "div": "M77"}
var _row := {}


func _add(key: String, v: float) -> void:
	if not _row.has(key):
		_row[key] = []
	(_row[key] as Array).append(v)


func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var strict := false
	for a in OS.get_cmdline_user_args():
		if a == "--teto":
			strict = true
		elif a.contains("="):
			_opt[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	AppSettings.fight_quality = 1
	var pair := String(_opt.par).split(",")
	var w := GameWorld.new()
	w.rng.seed = int(_opt.semente)
	var fa := FighterGenerator.make(w, String(_opt.div), 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, String(_opt.div), 74.0, 0, false, "USA")
	fa.base = pair[0]
	fb.base = pair[1]
	var e := FightEngine.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_opt.semente)
	e.setup(fa, fb, 3, false, rng, {"narrate": true})
	e.begin_round()
	var manual := String(_opt.modo) != "auto"
	if manual:
		e.set_control(0)
		e.play_rules = true
		e._pilot._decide[1] = 9999.0
		e._pilot._read_at = 9999.0
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	var size := Vector2(DisplayServer.window_get_size()) if String(_opt.dir) != "" else Vector2(480, 320)
	st.size = size
	st.intro = false
	if manual:
		st.set_direct_state(e.direct_state())
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	# Exige --fixed-fps: a tela só desenha no quadro da foto.
	RenderingServer.render_loop_enabled = false
	if String(_opt.dir) != "":
		DirAccess.make_dir_recursive_absolute(String(_opt.dir))
	var real := 0.0
	var clock := 0.0
	var bi := 0
	var shot := 0
	var step := 0
	var wait := 0.0
	var done := {}
	while real < float(_opt.s) and e.round_live:
		if manual:
			wait -= DT
			var act := ""
			if wait <= 0.0 and e.pos == "solto" and e.dist > 0:
				act = MOVES[step % MOVES.size()]
				step += 1
				wait = 0.55 if act != "" else 1.1
			e.direct_step(DT, Vector2.RIGHT if e.dist == 0 else Vector2.ZERO, act if e.pos == "solto" else ("levantar" if e.pos == "chao" else "soltar"))
			st.set_direct_state(e.direct_state())
			while bi < e.beats.size():
				st.add_beat(e.beats[bi])
				bi += 1
		else:
			if not st.holding():
				clock += DT
			while e.round_live and e.t <= clock:
				e.step_round()
			while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(e.beats[bi])
				bi += 1
		var before := float(st._act.get("p", 0.0)) if not st._act.is_empty() else 0.0
		var old: Dictionary = st._act
		st._process(DT)
		view._process(DT)
		real += DT
		var act: Dictionary = st._act
		if String(act.get("type", "")) != "golpe" or st.in_replay() or String(st.st.get("pos", "")) != "solto":
			continue
		var k := String(act.b.get("k", ""))
		if not bool(act.b.get("hit", false)) or not FightStage2D.CONTACT.has(k):
			continue
		var at := FightStage2D._contact_time(k)
		var p := float(act.p)
		if is_same(act, old) and before < at and p >= at:
			var gap := _gap(view, st, int(act.side), k, String(act.b.get("z", "head")))
			if not is_finite(gap):
				continue
			_add(k + " " + String(act.b.get("z", "")), gap)
			_add("~todos", gap)
			_add("~no ar %", 100.0 * float(gap > FAR))
			if _opt.has("traco"):
				print("%.2f s %s %s lado %d: %.1f cm" % [real, k, act.b.get("z", ""), act.side, gap])
			if String(_opt.dir) != "":
				_opt.quem = str(act.side)
				await _shoot(view, shot)
				shot += 1
	var bad := _report(strict)
	RenderingServer.render_loop_enabled = true
	quit(bad)


## Distância em cm entre a ponta que bate e a superfície do alvo. Negativo: a luva afundou.
func _gap(view: FightView3D, st: FightStage2D, side: int, k: String, zone: String) -> float:
	var a: Dictionary = view._figs[side]
	var b: Dictionary = view._figs[1 - side]
	var p := Steady.points(a)
	var q := Steady.points(b)
	if p.size() < 17 or q.size() < 17:
		return INF
	var r: Rig2D = a.rig
	var u := float(a.joints.U)
	var v := float(b.joints.U)
	var code := String(FightStage2D.CONTACT[k][0])
	var near := (r.lead() if code.begins_with("L") else r.rear()) == "n"
	var s := 0 if near == (r.dir > 0) else 1
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var skin := 0.0
	if code.ends_with("a"):
		var hand := r.hand_near if near else r.hand_far
		var pad := 0.463 * (1.0 - 0.093 * clampf(hand.z, 0.0, 1.0)) * clampf(r.hand_size, 0.93, 1.12) * u
		to = p[LooseBody.WR + s] + p[LooseBody.EL + s].direction_to(p[LooseBody.WR + s]) * pad
		from = to
	elif code.ends_with("l"):
		from = p[KN + s]
		to = p[TO + s]
		skin = 0.16 * u
	elif code.ends_with("k"):
		from = p[KN + s]
		to = from
		skin = 0.24 * u
	else:
		from = p[LooseBody.EL + s]
		to = from
		skin = 0.16 * u
	var best := INF
	var targets := []
	match zone:
		"head":
			targets = [[q[LooseBody.HEAD], q[LooseBody.HEAD], 0.422 * v], [q[NECK], q[LooseBody.HEAD], 0.25 * v]]
		"body":
			targets = [[q[NECK], q[HIP], 0.536 * v], [q[LooseBody.SH], q[HP], 0.42 * v], [q[LooseBody.SH + 1], q[HP + 1], 0.42 * v]]
		_:
			targets = [[q[HP], q[KN], 0.30 * v], [q[HP + 1], q[KN + 1], 0.30 * v], [q[KN], q[AN], 0.20 * v], [q[KN + 1], q[AN + 1], 0.20 * v]]
	for t: Array in targets:
		var near_pts := Geometry3D.get_closest_points_between_segments(from, to + Vector3(0.0001, 0, 0), t[0], (t[1] as Vector3) + Vector3(0, 0.0001, 0))
		best = minf(best, near_pts[0].distance_to(near_pts[1]) - float(t[2]) - skin)
	return best / u * CM


func _report(strict: bool) -> int:
	print("ANDAR · %s · %s · semente %s · %s s" % [_opt.modo, _opt.par, _opt.semente, _opt.s])
	var keys := _row.keys()
	keys.sort()
	for key: String in keys:
		var v: Array = (_row[key] as Array).duplicate()
		var sum := 0.0
		for x: float in v:
			sum += x
		v.sort()
		print("  %-38s média %7.1f  p05 %7.1f  p50 %7.1f  p95 %7.1f  máx %7.1f  n %d" % [key, sum / v.size(), v[v.size() / 20], v[v.size() / 2], v[v.size() * 19 / 20], v[-1], v.size()])
	var bad := 0
	if strict:
		for rule: Array in LIMITS:
			if not _row.has(rule[0]):
				continue
			var v: Array = _row[rule[0]]
			var got := 0.0
			for x: float in v:
				got += x
			got /= v.size()
			if got > float(rule[1]):
				bad = 1
				push_error("%s: %.1f, teto %.1f" % [rule[0], got, rule[1]])
	return bad


const LIMITS := [["~no ar %", 6.0]]


func _shoot(view: FightView3D, n: int) -> void:
	var who := int(_opt.quem)
	var spot: Vector3 = view._figs[who].frame_hip
	var fw := ((view._figs[1 - who].frame_hip as Vector3) - spot)
	fw.y = 0.0
	fw = fw.normalized()
	var side := Vector3(0, 0, 1)
	var off := side
	match String(_opt.cam):
		"frente":
			off = fw.rotated(Vector3.UP, 0.18)
		"tres":
			off = (fw + side * 1.2).normalized()
		"dupla":
			spot = (spot + (view._figs[1 - who].frame_hip as Vector3)) * 0.5
	view._hud.visible = false
	view._cam.fov = 27.0 if String(_opt.cam) != "dupla" else 30.0
	view._cam.look_at_from_position(Vector3(spot.x, 4.5, spot.z) + off * 20.0, Vector3(spot.x, 4.0, spot.z))
	RenderingServer.render_loop_enabled = true
	var held := view._t
	await RenderingServer.frame_post_draw
	if n == 0:
		await RenderingServer.frame_post_draw
	if view._t != held:
		push_error("o relógio andou durante a foto")
	root.get_texture().get_image().save_png("%s/%04d.png" % [_opt.dir, n])
	RenderingServer.render_loop_enabled = false

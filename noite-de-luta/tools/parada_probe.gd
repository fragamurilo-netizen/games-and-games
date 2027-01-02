extends SceneTree
## godot --headless --path . --script res://tools/parada_probe.gd [-- --acordado]
## O fim da luta e o trabalho na grade, medidos quadro a quadro:
## - o árbitro chega em quem está batendo na hora de separar, correndo como gente;
## - quem venceu sai de perto e para antes da tela, sem deslizar;
## - prensado na grade, o peito de um encosta no do outro;
## - com `--acordado`, só o nocaute em que ele não apaga: quem rola não sai da lona e quem se ergue se apoia;
## - sentado na tela, as costas chegam nela e ninguém a atravessa.
const Mat := preload("res://scripts/ui/fight2d/mat_3d.gd")
const Loose := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const DT := 1.0 / 60.0
## Um homem correndo na jaula: 3,4 m/s, em U.
const TOP_SPEED := 15.9
var failures := 0


func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha: ", why)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(77)
	AppSettings.music = false
	AppSettings.real_music = false
	AppSettings.sound = false
	AppSettings.reduce_motion = false
	if "--acordado" in OS.get_cmdline_user_args():
		for one: Array in [["desaba", 17], ["costas", 31], ["costas", 17], ["cara", 44], ["cara", 31], ["desaba", 52]]:
			await _awake(String(one[0]), int(one[1]))
	else:
		for one: Array in [["costas", "KO", 3, "show"], ["cara", "KO", 2, "guerra"], ["apaga", "KO", 0, "show"], ["em_pe", "TKO", 0, "guerra"], ["costas", "KO", 0, "frio"], ["desaba", "KO", 1, "humilde"]]:
			await _stop(String(one[0]), String(one[1]), int(one[2]), String(one[3]))
		for owner in 2:
			await _fence(owner)
	print("Parada e grade · %d falhas" % failures)
	quit(1 if failures else 0)


func _open(style: String, luck := 31) -> Array:
	var w := GameWorld.new()
	w.rng.seed = luck
	var a := FighterGenerator.make(w, "M77", 72.0, 28, false, "BRA")
	var b := FighterGenerator.make(w, "M77", 71.0, 29, false, "USA")
	var st := FightStage2D.new()
	st.setup(w, a, b)
	st.intro = false
	st.walkout = false
	st.time_scale = 1.0
	st.size = Vector2(960, 540)
	for r: Rig2D in st.rigs:
		r.manner["cele"] = style
	var view := FightView3D.new()
	view.setup(st)
	view.size = st.size
	root.add_child(view)
	view.set_process(false)
	st.set_process(false)
	return [st, view]


func _stop(fall: String, method: String, follow: int, style: String) -> void:
	var pair := _open(style)
	var st: FightStage2D = pair[0]
	var view: FightView3D = pair[1]
	for tick in 60:
		st._process(DT)
		view._process(DT)
	st.add_beat({"type": "golpe", "r": 1, "t": 9.0, "pos": "solto", "side": 0, "top": -1, "dist": 1, "k": "direto", "z": "head", "hit": true, "dmg": 2.0, "g": "", "cage": false})
	st.add_beat({"type": "fim", "r": 1, "t": 9.2, "pos": "solto", "side": 0, "top": -1, "dist": 1, "m": method, "ko": fall, "follow": follow, "g": "", "cage": false})
	var name := "%s com %d golpes, %s" % [fall, follow, style]
	var win: Rig2D = st.rigs[0]
	var lost: Rig2D = st.rigs[1]
	var arrival := INF
	var fastest := 0.0
	var limit := 0.0
	var live := 0.0
	for tick in 1200:
		var was := [st.ref.px, win.px]
		var before := st._end_t
		st._process(DT)
		view._process(DT)
		if not st._ended or not st.replay.is_empty():
			if st._ended:
				break
			continue
		var dt := st._end_t - before
		if dt > 0.004:
			for i in 2:
				var rig: Rig2D = [st.ref, win][i]
				fastest = maxf(fastest, absf(rig.px - float(was[i])) / dt)
		live = st._end_t - st._stop_time()
		if live <= 0.0:
			arrival = absf(st.ref.px - win.px)
		limit = maxf(limit, absf(win.px))
	var away := absf(win.px - lost.px)
	print("%s · árbitro a %.2f U na separação · pico %.1f U/s · vencedor a %.1f U do caído · %.1f s ao vivo" % [name, arrival, fastest, away, live])
	_check(arrival < 4.7, name + ": o árbitro não chegou a tempo")
	_check(fastest < TOP_SPEED, name + ": alguém deslizou")
	_check(live > 2.6, name + ": o replay cortou a comemoração")
	_check(limit < st.bounds - 1.0, name + ": o vencedor passou da grade")
	if style in ["show", "guerra"]:
		_check(away > 9.0, name + ": quem venceu não saiu de perto")
	view.queue_free()
	await process_frame


## Nocaute em que ele não apaga: rolando de costas, o tronco fica na lona; de bruços, só sobe com joelho e mão apoiados.
func _awake(fall: String, luck: int) -> void:
	seed(luck)
	var pair := _open("show", luck)
	var st: FightStage2D = pair[0]
	var view: FightView3D = pair[1]
	for tick in 60:
		st._process(DT)
		view._process(DT)
	st.add_beat({"type": "golpe", "r": 1, "t": 9.0, "pos": "solto", "side": 0, "top": -1, "dist": 1, "k": "direto", "z": "head", "hit": true, "dmg": 2.0, "g": "", "cage": false})
	st.add_beat({"type": "fim", "r": 1, "t": 9.2, "pos": "solto", "side": 0, "top": -1, "dist": 1, "m": "KO", "ko": fall, "awake": true, "follow": 0, "g": "", "cage": false})
	var name := "acordado, %s, sorte %d" % [fall, luck]
	var u: float = view._figs[1].rig.height_k
	var seen := 0
	var air := 0.0
	var unheld := 0.0
	var fast := 0.0
	var where := ""
	var was := PackedVector3Array()
	var rel = view._tv.release
	for tick in 900:
		st._process(DT)
		view._process(DT)
		if st._ended and not st.replay.is_empty():
			break
		if not st._ended or not rel.resting() or st._end_t - rel._free_at > 4.2:
			was = PackedVector3Array()
			continue
		var p: PackedVector3Array = Steady.points(view._figs[1])
		if p.size() != Loose.COUNT:
			continue
		seen += 1
		if bool(rel._bed.prone):
			var knee := minf(p[Loose.KN].y, p[Loose.KN + 1].y) - Loose.RADIUS[Loose.KN] * u
			air = maxf(air, minf(knee, rel.air_of(p, u)))
			if p[Loose.HIP].y > 1.0 * u:
				unheld = maxf(unheld, minf(p[Loose.WR].y, p[Loose.WR + 1].y))
		else:
			air = maxf(air, rel.air_of(p, u))
		if not was.is_empty():
			for n: int in [Loose.HIP, Loose.HEAD, Loose.KN, Loose.KN + 1, Loose.AN, Loose.AN + 1]:
				var v := p[n].distance_to(was[n]) / DT
				if v > fast:
					fast = v
					where = "ponto %d, %.2f s" % [n, st._end_t - rel._free_at]
		was = p
	print("%s · %s · %d quadros · folga da lona %.2f U · mão %.2f U · mais rápido %.1f U/s (%s)" % [name, "de bruços" if not rel._bed.is_empty() and rel._bed.prone else "de costas", seen, air, unheld, fast, where])
	_check(seen > 90, name + ": a cena dele não tocou")
	_check(air < 0.22 * u, name + ": o corpo flutua")
	_check(unheld < 0.6 * u, name + ": ele sobe sem apoiar a mão")
	_check(fast < 11.0, name + ": um pedaço dele pula")
	view.queue_free()
	await process_frame


func _fence(owner: int) -> void:
	var pair := _open("show")
	var st: FightStage2D = pair[0]
	var view: FightView3D = pair[1]
	st.archive_clip = true
	st._cx = (1.0 if owner == 0 else -1.0) * (st.bounds - 6.0)
	for i in 2:
		var rig: Rig2D = st.rigs[i]
		rig.px = st._cx + (-2.5 if i == 0 else 2.5)
		rig.reset_feet()
	var wall := st.bounds + 0.5
	var chest := 0.0
	var seated := INF
	var through := 0.0
	var leaning := 0
	for tick in 1100:
		if tick == 30:
			st.add_beat({"type": "clinch", "r": 1, "t": 2.0, "pos": "clinch", "side": owner, "top": -1, "dist": 1, "grip": "grade", "control": owner, "g": "", "cage": true, "space": 0.96})
		elif tick == 260:
			st.add_beat({"type": "queda", "r": 1, "t": 6.0, "pos": "chao", "side": owner, "top": owner, "dist": 1, "td": "duas_pernas", "ok": true, "g": "guarda", "cage": true, "space": 0.96})
		elif tick == 640:
			st.add_beat({"type": "gnp", "r": 1, "t": 12.0, "pos": "chao", "side": owner, "top": owner, "dist": 1, "gk": "soco", "hit": true, "dmg": 0.5, "z": "head", "g": "guarda", "cage": true, "space": 0.96})
		elif tick == 820:
			st.add_beat({"type": "passa", "r": 1, "t": 15.0, "pos": "chao", "side": owner, "top": owner, "dist": 1, "g": "meia", "cage": true, "space": 0.96})
		st._process(DT)
		view._process(DT)
		if tick < 90:
			continue
		var down: PackedVector3Array = view._figs[1 - owner].spots[0]
		var top: PackedVector3Array = view._figs[owner].spots[0]
		var u: float = (st.rigs[owner] as Rig2D).height_k
		if tick > 180 and tick < 258:
			chest = maxf(chest, down[Mat.NECK].lerp(down[Mat.HIP], 0.3).distance_to(top[Mat.NECK].lerp(top[Mat.HIP], 0.3)) / u)
		for one: PackedVector3Array in [down, top]:
			for n in one.size():
				through = maxf(through, absf(one[n].x) + Loose.RADIUS[n] * u - wall)
		if tick > 420 and view._floor._walled and view._floor._leaning() and view._floor._u >= 1.0:
			leaning += 1
			seated = minf(seated, wall - absf(down[Mat.NECK].x))
	print("Grade %d · peito a peito %.2f · sentado %d quadros, nuca a %.2f U da tela · invasão %.3f U" % [owner, chest, leaning, seated, through])
	_check(chest < 2.6, "clinch aberto na grade")
	_check(leaning > 90, "ninguém sentou na tela")
	_check(seated < 1.6, "sentado longe da tela")
	_check(through < 0.02, "alguém atravessou a tela")
	view.queue_free()
	await process_frame

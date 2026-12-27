extends Node
## Ritmo de uma prova: quanto dura cada fase (saque, rali, ponto, pausa...), em que ordem, e quanto os atletas andam nela.
## bash tools/run.sh ritmo_test --ev=volei_m,tenis_m [--sd=1] [--max=200] [--linha=30] (mostra as primeiras 30 trocas de fase)
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	for id: String in str(a.get("ev", "volei_m")).split(","):
		await _run(id, a)
	get_tree().quit()


func _run(id: String, a: Dictionary) -> void:
	seed(int(a.get("sd", 1)))
	var ev := Roster.event(id)
	Sport.draw_anim = false
	Cast.stub = true
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", int(a.get("sd", 1))), hud, int(a.get("sd", 1)) + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var fim := [false]
	s.finished.connect(func(_r: Array) -> void: fim[0] = true)
	var dt := 1.0 / 60.0
	var tt := 0.0
	var fases := {}
	var ordem: Array = []
	var agora := ""
	var ini := 0.0
	var ant := {}
	var saltos := 0
	var pior := 0.0
	var ditos := {}
	var tem_st: bool = "st" in s
	while tt < float(a.get("max", 200)) and not fim[0]:
		Ctl.poll()
		s.step(dt)
		tt += dt
		var f := str(s.phase) if s.phase != "play" or not tem_st else str(s.get("st"))
		if f != agora and f in ["morta", "td"] and "said" in s:
			var k := ("eu: " if int(s.get("off")) == 0 else "rival: ") + (str(s.get("said")) if f == "morta" else "TOUCHDOWN")
			ditos[k] = int(ditos.get(k, 0)) + 1
		if f != agora:
			if agora != "":
				_fecha(fases, ordem, agora, tt - ini, ini)
			agora = f
			ini = tt
			ant.clear()
		if not fases.has(f):
			fases[f] = {"n": 0, "t": 0.0, "v": 0.0, "k": 0, "mx": 0.0, "min": 1e9, "max": 0.0}
		for i in s.ath.size():
			var at: Athlete = s.ath[i]
			if not is_instance_valid(at) or not at.visible:
				continue
			if ant.has(i):
				var d: float = Vector2(at.position.x - ant[i].x, at.position.z - ant[i].z).length()
				if d > 0.5:
					saltos += 1
					pior = maxf(pior, d)
				else:
					fases[f]["v"] += d / dt
					fases[f]["k"] += 1
					fases[f]["mx"] = maxf(fases[f]["mx"], d / dt)
			ant[i] = at.position
	_fecha(fases, ordem, agora, tt - ini, ini)
	print("== %s  %.0f s   teleportes no meio da fase %d (pior %.1f m)" % [id, tt, saltos, pior])
	for f: String in fases:
		var q: Dictionary = fases[f]
		if int(q["n"]) > 0:
			print("   %-12s %3d vezes  média %5.2f s (%.2f a %.2f)  %4.1f%% do tempo  andam %.2f m/s, máx %.1f" % [f, q["n"], q["t"] / q["n"], q["min"], q["max"], 100.0 * q["t"] / tt, q["v"] / maxf(q["k"], 1), q["mx"]])
	var tx := ""
	for i in mini(int(a.get("linha", 0)), ordem.size()):
		tx += "%s %.1f · " % [ordem[i][0], ordem[i][1]]
	if tx != "":
		print("   ", tx)
	if not ditos.is_empty():
		print("   jogadas ", ditos)
	if "stats" in s:
		print("   stats ", s.get("stats"))
	if "stat" in s:
		print("   stat ", s.get("stat"))
	Ctl.bot_on = false
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()
	await get_tree().process_frame


func _fecha(fases: Dictionary, ordem: Array, f: String, d: float, _ini: float) -> void:
	var q: Dictionary = fases[f]
	q["n"] += 1
	q["t"] += d
	q["min"] = minf(q["min"], d)
	q["max"] = maxf(q["max"], d)
	ordem.append([f, d])

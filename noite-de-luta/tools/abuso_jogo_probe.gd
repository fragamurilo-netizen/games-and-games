extends SceneTree
## Quem só martela o botão ganha? No modo Jogo, compara o jogador que emenda golpe sem parar com o que escolhe a hora.
## godot --headless --path . --script res://tools/abuso_jogo_probe.gd -- [--n=24] [--teto]
const SPAM := ["direto", "gancho", "gancho_tras", "uppercut"]


func _initialize() -> void:
	var n := 24
	var strict := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.get_slice("=", 1))
		strict = strict or a == "--teto"
	var bad := 0
	var made := {}
	for mode: String in ["martela", "escolhe", "bloqueia"]:
		var tally := {"lutas": n, "dados/min": 0.0, "certos/min": 0.0, "fôlego 30 s": 0.0, "fôlego 60 s": 0.0, "fôlego 180 s": 0.0, "venceu": 0, "perdeu": 0, "queda antes de 60 s": 0, "bloqueios até abrir": 0.0}
		for k in n:
			_play(mode, 900 + k, tally, n)
		print("%s: %s" % [mode, tally])
		made[mode] = tally
	if strict and float(made.martela["fôlego 180 s"]) > 0.40:
		bad = 1
		push_error("martelar não cansa")
	if strict and int(made.martela.venceu) > int(made.escolhe.venceu) + n / 6:
		bad = 1
		push_error("martelar rende mais que escolher a hora")
	quit(bad)


func _play(mode: String, seed: int, tally: Dictionary, n: int) -> void:
	var w := GameWorld.new()
	w.rng.seed = seed
	var e := FightEngine.new()
	e.setup(FighterGenerator.make(w, "M77", 70.0), FighterGenerator.make(w, "M77", 70.0), 3, false, w.rng, {"narrate": true})
	e.begin_round()
	e.play_rules = true
	e.set_control(0)
	var wait := 0.0
	var idx := 0
	var dt := 1.0 / 30.0
	var down := false
	var opened := -1.0
	while e.round_live and e.t < 290.0:
		var act := ""
		var axis := Vector2.ZERO
		wait -= dt
		if e.pos == "solto":
			if mode == "martela":
				axis = Vector2.RIGHT
				act = SPAM[idx % SPAM.size()]
				idx += 1
			elif mode == "escolhe":
				# As mesmas mãos de quem martela, duas por entrada, com o rosto coberto entre uma e outra.
				axis = Vector2.RIGHT if e.direct_range < 0.6 else Vector2.ZERO
				if wait <= 0.0 and e.dist > 0:
					act = SPAM[idx % SPAM.size()]
					idx += 1
					wait = 0.42 if idx % 2 else 2.2
				elif wait > 0.9:
					act = "guarda"
			else:
				act = "guarda"
		else:
			if wait <= 0.0:
				act = "levantar" if e.pos == "chao" else "soltar"
				wait = 1.5
		e.direct_step(dt, axis, act)
		for mark: float in [30.0, 60.0, 180.0]:
			if e.t >= mark and e.t - dt < mark:
				tally["fôlego %d s" % mark] += float(e.s[0].st) / n
		if not down and int(e.s[1].kd) + int(e.s[0].kd) > 0:
			down = true
			if e.t < 60.0:
				tally["queda antes de 60 s"] += 1
	var mins := maxf(0.2, e.t / 60.0)
	tally["dados/min"] += float(e.s[0].total.sig_att) / mins / n
	tally["certos/min"] += float(e.s[0].total.sig_land) / mins / n
	if e.finished:
		tally["venceu" if int(e.result.get("winner", -1)) == 0 else "perdeu"] += 1

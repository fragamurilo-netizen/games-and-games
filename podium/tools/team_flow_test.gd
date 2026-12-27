extends Node
## Mede a raiz em quadros de 1/60 s. --anim=1 ativa o esqueleto e a bola visível.
## Os limites por quadro são 40 cm no atleta, 0,78 rad de giro e 85 cm na bola.
## bash tools/run.sh team_flow_test --ev=fut_m,futsal_m,areia_m,basq_m,hand_m,praia_m,volei_m --max=90 --sd=1

func _ready() -> void:
	var opts := {}
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			opts[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	Sport.draw_anim = opts.has("anim")
	Cast.stub = true
	var issues := 0
	for id in str(opts.get("ev", "fut_m,basq_m,volei_m")).split(","):
		issues += _play(id, int(opts.get("sd", 1)), float(opts.get("max", 90)))
	get_tree().quit(int(issues > 0))


func _play(id: String, sd: int, seconds: float) -> int:
	seed(sd)
	var ev := Roster.event(id)
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev.script) as Script).new()
	var hud := Hud.new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", sd), hud, sd + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var old := {}
	var state := ""
	var issues := 0
	var counts := {}
	var peaks := {}
	var prev := Vector3.INF
	var period := 0
	var extra := 0
	var taker := -1
	var actors: Array = s.get("M")[0] + s.get("M")[1]
	for tick in int(seconds * 60):
		Ctl.poll()
		s.step(1.0 / 60.0)
		if s.phase == "fim":
			break
		if s.phase != "play" or s.interval_active() or (s is Duel and not s.live):
			old.clear()
			state = ""
			prev = Vector3.INF
			continue
		var now: String = s.get("st")
		# As equipes voltam à formação inicial após intervalo, gol ou
		# mudança de confronto. Esses planos são separados na transmissão.
		var new_plan := state.is_empty()
		if s is TeamSport:
			var pen: int = int(s.pen.get("s", -1))
			new_plan = new_plan or period != s.per or extra != s.extra or pen != taker
			new_plan = new_plan or (state in ["gol", "conv", "try"] and now in ["parada", "conv"] and state != now)
			period = s.per
			extra = s.extra
			taker = pen
		if new_plan:
			old.clear()
			prev = Vector3.INF
			actors = s.get("M")[0] + s.get("M")[1]
		var edge := state + ">" + now
		var bp: Vector3 = s.get("ball").position if Sport.draw_anim else s.get("bp")
		if prev.is_finite():
			var speed := bp.distance_to(prev)
			if speed > 0.85:
				issues += 1
				if int(counts.get("bola/" + edge, 0)) < 3:
					print(id, " bola ", tick, " ", edge, " ", prev, " ", bp)
				var key := "bola/" + edge
				counts[key] = int(counts.get(key, 0)) + 1
				peaks[key] = maxf(float(peaks.get(key, 0)), speed)
		prev = bp
		for m: Mover in actors:
			var p := m.a.position
			var q := m.a.rotation.y
			if old.has(m):
				var dist := p.distance_to(old[m][0])
				var turn := absf(angle_difference(old[m][1], q))
				if dist > 0.40 or turn > 0.78:
					var key := ("pos/" if dist > 0.4 else "giro/") + edge
					counts[key] = int(counts.get(key, 0)) + 1
					peaks[key] = maxf(float(peaks.get(key, 0)), dist if dist > 0.4 else turn)
					if int(counts[key]) <= 2:
						print(id, " ", key, " ", tick, " ", m.p, " ", dist, " ", turn, " ", m.k, " ", m.data.get("i"), " ", m.data.get("s"))
					issues += 1
			old[m] = [p, q]
		state = now
	print("FLUXO ", id, " · %.1f s · saltos %d" % [s.t, issues], " · contagem e picos (m ou rad) ", counts, " ", peaks)
	s.free()
	hud.free()
	return issues

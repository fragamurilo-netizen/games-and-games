extends Node
## Confere a abertura, a corrida e a troca de equipes de cada jogo de taco.
## bash tools/run.sh bat_flow_test [--max=120] [--sd=1] [--anim]

func _ready() -> void:
	var opts := {}
	for arg in OS.get_cmdline_user_args():
		opts[arg.trim_prefix("--").get_slice("=", 0)] = arg.get_slice("=", 1)
	Sport.draw_anim = opts.has("anim")
	Cast.stub = true
	var failures := 0
	for id in ["beisebol", "softbol", "cricket_m", "cricket_f"]:
		failures += _sample(id, int(opts.get("sd", 1)), float(opts.get("max", 120.0)))
	get_tree().quit(int(failures > 0))


func _sample(id: String, sd: int, seconds: float) -> int:
	seed(sd)
	var ev := Roster.event(id)
	var s: BatGame = load("res://scripts/sports/%s.gd" % ev.script).new()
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
	var errors := 0
	var swaps := 0
	var cuts := 0
	var peak := 0.0
	var positions := {}
	for frame in int(seconds * 60.0):
		var prior := s.st
		var side := s.bat_side
		var lens := s.cam.global_position
		Ctl.poll()
		s.step(1.0 / 60.0)
		if s._done_sent:
			break
		var new_play := prior in ["morta", "fim"] and s.st in ["sinal", "pausa"]
		if new_play:
			# Confere a posição da lente, não apenas a intenção da câmera.
			var shift := lens.distance_to(s.cam.global_position)
			if shift < 0.70:
				print("Sem corte ", id, " ", frame, " ", shift)
				errors += 1
			else:
				cuts += 1
				swaps += int(side != s.bat_side)
				positions.clear()
		for a in s.ath:
			if positions.has(a):
				var delta := a.position.distance_to(positions[a])
				peak = maxf(peak, delta)
				if delta > 0.4 or not is_finite(delta):
					if errors < 5:
						print(id, " ", frame, " ", s.ath.find(a), " ", prior, ">", s.st, " ", delta)
					errors += 1
			positions[a] = a.position
	if seconds >= 120.0 and cuts == 0:
		errors += 1
	print("TACO %s · cortes %d, trocas de lado %d · passo máximo %.3f m · falhas %d" % [id, cuts, swaps, peak, errors])
	s.free()
	hud.free()
	return errors

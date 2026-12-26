extends Node
## Custo dos gestos por atleta e quadro (sem desenho): 22 atletas repetindo o gesto andando a 3 m/s.
## Compara o clipe gravado antigo (chute, arremesso) com a trilha nova de quadros-chave e o pé preso no chão.
func _ready() -> void:
	AthleteBody.warm_up()
	Cast.stub = true
	var built := AthleteBody.build({"sexo": "m", "altura": 1.80})
	var cases := {
		"chute (clipe antigo)": func(m: Mover) -> void: m.clip("chute", {"from": 0.58, "speed": 1.35, "blend": 0.09, "loop": false}, 0.6),
		"chute (trilha nova)": func(m: Mover) -> void: m.act(Plays.KICK, 0.187, 0.787, null, 0.35, 1.0),
		"arremesso (clipe antigo)": func(m: Mover) -> void: m.clip("arremesso_basquete", {"from": 0.36, "speed": 1.05, "blend": 0.12, "loop": false}, 1.25),
		"arremesso (gesto inteiro)": func(m: Mover) -> void: m.gesto("suspensao", {"em": 0.62, "mira": m.p + Vector3(0, 0, 5)}),
	}
	for nm: String in cases:
		var M: Array[Mover] = []
		for i in 22:
			var a := Athlete.create({"sexo": "m", "altura": 1.80}, {"top_sleeve": -1.0, "top_hem": -0.3, "bot_leg": 0.3}, built)
			add_child(a)
			a.set_process(false)
			var m := Mover.new(a, Vector3(i * 2.0, 0, 0))
			M.append(m)
		var t0 := Time.get_ticks_usec()
		var frames := 600
		for f in frames:
			for m in M:
				if not m.busy():
					(cases[nm] as Callable).call(m)
				m.go(m.p + Vector3(0, 0, 3.0), 3.0)
				m.step(1.0 / 60.0)
				m.a.advance(1.0 / 60.0)
		var us := float(Time.get_ticks_usec() - t0) / frames / 22.0
		print("%-26s %6.1f µs por atleta e quadro" % [nm, us])
		for m in M:
			m.a.free()
	get_tree().quit()

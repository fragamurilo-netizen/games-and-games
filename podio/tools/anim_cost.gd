extends Node
## Custo da animação por atleta e quadro (sem desenho): --n=22 atletas correndo, parados e na marionete.
## Compara com a trava do pé e o olhar desligados (como era antes).
func _ready() -> void:
	var n := 22
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--n="):
			n = int(s.get_slice("=", 1))
	AthleteBody.warm_up()
	Cast.stub = true
	var built := AthleteBody.build({"sexo": "m", "altura": 1.80})
	for on in [false, true]:
		var L: Array[Athlete] = []
		var M: Array[Mover] = []
		for i in n:
			var a := Athlete.create({"sexo": "m", "altura": 1.80}, {"top_sleeve": -1.0, "top_hem": -0.3, "bot_leg": 0.3}, built)
			add_child(a)
			a.set_process(false)
			a.foot_lock = on
			a.breathe = on
			var m := Mover.new(a, Vector3(i * 2.0, 0, 0))
			m.gaze = on
			L.append(a)
			M.append(m)
		var t0 := Time.get_ticks_usec()
		var frames := 600
		for f in frames:
			for i in n:
				var m := M[i]
				# um terço corre, um terço anda de lado, um terço espera olhando a bola
				if f % 120 == 0:
					match i % 3:
						0: m.go(m.p + Vector3(0, 0, 12.0 if (f / 120) % 2 == 0 else -12.0), 7.0)
						1: m.go(m.p + Vector3(1.5 if (f / 120) % 2 == 0 else -1.5, 0, 0), 2.0)
						2: m.go(m.p)
				m.face = Vector3(10, 0, 10)
				m.watch = Vector3(10, 1.5, 10) if on else null
				m.step(1.0 / 60.0)
				L[i].advance(1.0 / 60.0)
		var us := float(Time.get_ticks_usec() - t0) / frames
		print("%s: %.3f ms por quadro com %d atletas (%.1f µs por atleta)" % ["novo (trava, olhar, respiração)" if on else "sem os acréscimos", us / 1000.0, n, us / n])
		for a in L:
			a.queue_free()
		await get_tree().process_frame
	get_tree().quit()

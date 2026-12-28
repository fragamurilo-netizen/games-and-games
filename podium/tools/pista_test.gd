extends Node
## Confere a cena das corridas de pista sem tela: quem atravessa quem, quem dá salto de um quadro para o outro e como
## estão os dois na hora do bastão. bash tools/run.sh pista_test --ev=4x400_x --sd=1 [--dif=1]

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	Sport.draw_anim = true
	Cast.stub = true
	var hud := Hud.new()
	var ev := Roster.event(str(a.get("ev", "4x400_x")))
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	var sd := int(a.get("sd", 1))
	s.dif = int(a.get("dif", 1))
	s.setup(ev, Roster.make(ev, "BRA", sd), hud, sd + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var res: Array = [null]
	s.finished.connect(func(r: Array) -> void: res[0] = r)
	var era: Array = []
	var perto := {}
	var saltos := {}
	var pernas: Array = []
	var tt := 0.0
	var n := s.ath.size()
	var rl: bool = s.get("relay")
	var por := 4 if rl else 1
	if rl:
		for i in s.people.size():
			var sx := ""
			for k in 4:
				sx += str(s.get("leg_people")[i][int(s.get("ordem")[i][k])]["sexo"])
			print("%s %s" % [s.people[i]["pais"], sx])
	pernas.resize(s.people.size())
	pernas.fill(0)
	while res[0] == null and tt < float(a.get("max", 400)):
		s.advance(1.0 / 60.0, true)
		tt += 1.0 / 60.0
		if s.phase != "play" or str(s.get("state")) != "corrida":
			era.clear()
			continue
		var now: Array = []
		for k in n:
			now.append(s.ath[k].position)
		for k in n:
			if not s.ath[k].visible:
				continue
			if not era.is_empty() and (now[k] as Vector3).distance_to(era[k]) > 0.30:
				var c := "%s.%d" % [s.people[k / por]["pais"], k % por]
				if not saltos.has(c):
					saltos[c] = []
				saltos[c].append("%.1f m aos %.1f s" % [(now[k] as Vector3).distance_to(era[k]), float(s.get("gun"))])
			for j in range(k + 1, n):
				if not s.ath[j].visible or j / por == k / por:
					continue
				var d := (now[k] as Vector3).distance_to(now[j])
				if d < 0.42:
					var c := "%s.%d x %s.%d" % [s.people[k / por]["pais"], k % por, s.people[j / por]["pais"], j % por]
					if not perto.has(c):
						perto[c] = [0, d, float(s.get("gun")), s.ath[k].clip, s.ath[j].clip]
					perto[c][0] += 1
					perto[c][1] = minf(perto[c][1], d)
		if rl:
			for i in s.people.size():
				var r: Dictionary = s.get("run")[i]
				if int(r["leg"]) != int(pernas[i]):
					pernas[i] = int(r["leg"])
					var v: Athlete = s.runner(i, int(r["leg"]) - 1)
					var w: Athlete = s.runner(i, int(r["leg"]))
					var o := v.transform.affine_inverse() * w.position
					print("%s passa a %d aos %.1f s: frente %.2f lado %.2f  y=%.2f lugar %s  v=%.1f" % [s.people[i]["pais"], int(r["leg"]) + 1, float(s.get("gun")), o.z, o.x, float(r.get("y", 0.0)), str(r.get("lug", "")), float(r["v"])])
		era = now
	for c: String in perto:
		print("PERTO %s: %d quadros, mínimo %.2f m, desde %.1f s (%s, %s)" % [c, perto[c][0], perto[c][1], perto[c][2], perto[c][3], perto[c][4]])
	for c: String in saltos:
		print("SALTO %s: %s" % [c, ", ".join((saltos[c] as Array).slice(0, 5))])
	print("fim aos %.0f s, atravessam %d, saltos %d" % [s.t, perto.size(), saltos.size()])
	get_tree().quit()

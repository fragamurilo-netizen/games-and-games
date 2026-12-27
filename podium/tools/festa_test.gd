extends Node
## O fim de cada prova em cena, sem abrir janela: ninguém fica com a mão presa ao outro, todos os cumprimentos terminam e as mãos
## que se encontram ficam mesmo perto. bash tools/run.sh festa_test [--ev=100m,tenis_m]
const DT := 1.0 / 60.0
var bad := 0


func check(ok: bool, txt: String) -> void:
	if not ok:
		bad += 1
		print("FALHA ", txt)


func _ready() -> void:
	var evs := "100m,distancia_f,peso_arr,tenis_m,judo_m,boxe_f"
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--ev="):
			evs = s.trim_prefix("--ev=")
	Save.dry = true
	Hud.calm = false
	AthleteBody.warm_up()
	_contato()
	for id in evs.split(","):
		await _prova(id)
	print("Festa: %d falhas" % bad)
	get_tree().quit(int(bad > 0))


## Cada encontro com corpos de provas bem diferentes: no auge, a mão está onde deveria estar.
func _contato() -> void:
	for id: String in ["100m", "ginasta", "peso_arr", "volei_f"]:
		var ev := Roster.event(id if id != "ginasta" else "solo")
		var g := Roster.make(ev, "BRA", 5)
		var q: Array[Athlete] = []
		for i in 2:
			var a := Cast.make(g[i], ev["kit"])
			a.set_process(false)
			add_child(a)
			q.append(a)
		for tipo: String in Encontro.DURA:
			var d := Encontro.vao(tipo, q[0], q[1]) * 0.5
			for i in 2:
				q[i].play("parado", {"blend": 0.0})
				q[i].position = Vector3(0, 0, d * (1.0 if i == 0 else -1.0)) if tipo != "ombros" else Vector3(d * (1.0 if i == 0 else -1.0), 0, 0)
				q[i].rotation.y = (PI if i == 0 else 0.0) if tipo != "ombros" else 0.0
			var e := Encontro.new(q[0], q[1], tipo)
			var perto := 9.0
			var n := 0
			while e.passo(DT) and n < 600:
				for a in q:
					a.advance(DT)
				n += 1
				if tipo in ["toque", "soquinho", "aperto"]:
					perto = minf(perto, q[0].bone_pos(Athlete.Bn.MAO_D).distance_to(q[1].bone_pos(Athlete.Bn.MAO_D)))
				elif tipo == "abraco":
					perto = minf(perto, q[0].bone_pos(Athlete.Bn.MAO_D).distance_to(q[1].bone_pos(Athlete.Bn.PEITO)))
			check(n < 600, "%s %s não termina" % [id, tipo])
			check(not q[0].ik.has("mao_d") and not q[1].ik.has("mao_e"), "%s %s deixa a mão presa" % [id, tipo])
			if perto < 9.0:
				check(perto < 0.26, "%s %s: mãos a %.2f m" % [id, tipo, perto])
		for a in q:
			a.free()


func _prova(id: String) -> void:
	seed(3)
	var ev := Roster.event(id)
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 3), hud, 80)
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	s.phase = "intro"
	s.start_play()
	for i in 30:
		s.step(DT)
	if s is Duel:
		(s as Duel).stage = "f"
		(s as Duel).log_txt.append(["f", true, ""])
		(s as Duel)._close()
	else:
		var rows: Array = []
		for i in s.people.size():
			rows.append({"p": s.people[(i + s.me) % s.people.size()], "valor": i, "txt": "%dº" % (i + 1)})
		s.finish(rows)
	var f := Festa.new()
	var w := s.athlete_of(s.me)
	w.celebrate(1, 8, 0.6)
	f.begin(s, w)
	var cam := TvCam.new()
	s.add_child(cam)
	var t := 0.0
	var juntos := 0.0
	var aberta := false
	while t < f.dur:
		f.step(t, DT)
		for a: Athlete in s.ath:
			if is_instance_valid(a) and a.visible:
				a.advance(DT)
		if f.camera(cam, t, DT):
			juntos += DT
		elif f.conjunto() and not aberta:
			aberta = true
			f.abre(w)
		t += DT
	print("%s: %.1f s de festa, %.1f s com a câmera em quem se cumprimenta" % [id, f.dur, juntos])
	check(juntos > 0.8, id + " sem plano de cumprimento")
	for a: Athlete in s.ath:
		if is_instance_valid(a):
			check(is_finite(a.global_position.x) and absf(a.global_position.y) < 8.0, id + " corpo fora do lugar")
	hud.queue_free()
	s.queue_free()
	await get_tree().process_frame

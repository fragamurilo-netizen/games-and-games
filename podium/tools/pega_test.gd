extends Node
## As mãos seguram mesmo o remo: joga alguns segundos de remo, caiaque e slalom com o robô e mede a distância de cada palma até o cabo.
## bash tools/run.sh pega_test [--ev=remo,canoagem_m] [--diz]
const LIMITE := 0.075


func _ready() -> void:
	var evs := "remo,remo_f,canoagem_m,canoagem,slalom_k1_m,slalom_k1_f"
	var diz := false
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--ev="):
			evs = q.substr(5)
		elif q == "--diz":
			diz = true
	var ruim := 0
	for id in evs.split(","):
		if not _mede(id, diz):
			ruim += 1
	print("OK pega_test" if ruim == 0 else "FALHOU pega_test: %d prova(s)" % ruim)
	get_tree().quit(1 if ruim > 0 else 0)


func _mede(id: String, diz: bool) -> bool:
	var ev: Dictionary = Roster.event(id)
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 1), hud, 78)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var tt := 0.0
	var pior := [0.0, 0.0]
	var soma := 0.0
	var n := 0
	while tt < 34.0:
		Sport.draw_anim = tt > 23.0
		Ctl.poll()
		s.step(1.0 / 60.0)
		tt += 1.0 / 60.0
		if tt < 26.0:
			continue
		for r: Dictionary in s.get("run"):
			var i := int(r.get("i", (s.get("run") as Array).find(r)))
			var a: Athlete = s.ath[i]
			if r.has("fim_t"):
				continue
			a.advance(0.0)
			for m in 2:
				var palma := a.palm(m)
				var d := 9.0
				if r.has("oars") and not (r["oars"] as Array).is_empty():
					# mão esquerda do remador no remo do bordo de -X
					# (no remo de ponta, as duas mãos no mesmo cabo)
					var par: Array = r["oars"][0]
					var o: Node3D = par[mini(1 - m, par.size() - 1)]
					d = _reta(palma, o.global_transform * Vector3(-0.86 if par.size() > 1 else -1.25, 0, 0), o.global_transform * Vector3(-0.64 if par.size() > 1 else -0.45, 0, 0))
				elif r.has("pads") or r.has("pad"):
					var p: Node3D = r["pads"][0] if r.has("pads") else r["pad"]
					d = _reta(palma, p.global_transform * Vector3(-0.60, 0, 0), p.global_transform * Vector3(0.60, 0, 0))
				pior[m] = maxf(pior[m], d)
				soma += d
				n += 1
				if diz and i == int(s.get("me")) and (d > 0.03):
					print("%.2f mão %d: %.3f %s %.2f" % [tt, m, d, str(r.get("st", "")), float(r.get("ut", 0.0))])
	var ok: bool = n > 0 and pior[0] < LIMITE and pior[1] < LIMITE
	print("%s %-12s mão esquerda até %.1f cm, direita até %.1f cm, média %.1f cm (%d medidas)" % ["ok   " if ok else "RUIM ", id, pior[0] * 100.0, pior[1] * 100.0, soma / maxf(1.0, n) * 100.0, n])
	s.queue_free()
	hud.queue_free()
	return ok


static func _reta(p: Vector3, a: Vector3, b: Vector3) -> float:
	var d := b - a
	return p.distance_to(a + d * clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0))

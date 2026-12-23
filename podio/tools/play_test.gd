extends Node
## Joga uma prova sozinho. --ev=ID  --fotos=1.5,4,9 (com --foto no run.sh)  --out=/tmp/x  --max=240
## Sem fotos, roda sem tela o mais rápido possível e confere o resultado.
var hud: Hud

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var ids: PackedStringArray = str(a.get("ev", "100m")).split(",")
	var bad := 0
	for id in ids:
		if not await _run(id, a):
			bad += 1
	if a.has("fotos"):
		OS.kill(OS.get_process_id())   # sair da placa de vídeo por software às vezes trava
	get_tree().quit(1 if bad > 0 else 0)


func _run(id: String, a: Dictionary) -> bool:
	var ev := Roster.event(id)
	if ev.is_empty():
		print("SEM PROVA ", id)
		return false
	var shots: Array = []
	for s in str(a.get("fotos", "")).split(",", false):
		shots.append(float(s))
	var photo := not shots.is_empty()
	Sport.draw_anim = photo or a.has("anim") or a.has("filme")
	Cast.stub = not (photo or a.has("filme")) or a.has("stub")
	var t0 := Time.get_ticks_msec()
	hud = Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	var ps := Roster.make(ev, str(a.get("pais", "BRA")), int(a.get("sd", 1)))
	s.dif = int(a.get("dif", 1))
	s.setup(ev, ps, hud, int(a.get("sd", 1)) + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	var t1 := Time.get_ticks_msec()
	Ctl.clear()
	Ctl.bot_on = true
	var res: Array = [null]
	s.finished.connect(func(r: Array) -> void: res[0] = r)
	var tt := 0.0
	var mx := float(a.get("max", 400))
	var k := 0
	var intro_shot: bool = a.has("intro")
	if intro_shot:
		Ctl.bot_on = false
		for i in 60:
			s.step(1.0 / 60.0)
		await _snap("%s_%s_intro.jpg" % [a.get("out", "/tmp/s"), id])
		Ctl.bot_on = true
	# filme: a partir de cada instante, grava `dur` segundos a 30 quadros (com --fixed-fps 30, ver video.sh)
	var film := float(a.get("filme", -1.0))
	var dur := float(a.get("dur", 3.0))
	var nf := 0
	if film >= 0.0:
		Sport.draw_anim = false
	while res[0] == null and tt < mx:
		var now := s.t + (s.pt if s.phase == "fim" else 0.0)
		if film >= 0.0 and s.phase != "intro" and now > film - 1.0:
			Sport.draw_anim = true
			Cloth.tick()
			if now >= film and int(tt * 60.0 + 0.5) % 2 == 0:
				hud.queue_redraw()
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s_%04d.jpg" % [a.get("out", "/tmp/f"), nf], 0.94)
				nf += 1
				if nf >= int(dur * 30.0):
					OS.kill(OS.get_process_id())
		Ctl.poll()
		s.step(1.0 / 60.0)
		hud._process(1.0 / 60.0)
		tt += 1.0 / 60.0
		if photo and k < shots.size() and s.t + (s.pt if s.phase == "fim" else 0.0) > shots[k] - 0.5:
			Cloth.tick()     # o tecido já chega balançando na foto
		if photo and k < shots.size() and s.phase != "intro" and s.t + (s.pt if s.phase == "fim" else 0.0) >= shots[k]:
			await _snap("%s_%s_%d.jpg" % [a.get("out", "/tmp/s"), id, k])
			k += 1
			if k >= shots.size() and not a.has("tudo"):
				break
	var ok := res[0] != null or photo
	var line := "%s %-22s monta %4d ms, joga %5d ms, %5.1f s de prova: " % ["OK " if ok else "FALHOU", id, t1 - t0, Time.get_ticks_msec() - t1, s.t]
	if res[0] != null:
		for i in mini(4, res[0].size()):
			var r: Dictionary = res[0][i]
			line += "%d %s %s%s | " % [i + 1, r["p"]["pais"], r["txt"], " (eu)" if r["p"]["eu"] else ""]
		for i in res[0].size():
			if res[0][i]["p"]["eu"]:
				line += "EU %dº %s" % [i + 1, res[0][i]["txt"]]
	print(line)
	Ctl.bot_on = false
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()
	await get_tree().process_frame
	return ok


func _snap(path: String) -> void:
	hud.queue_redraw()
	for i in 2:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(path, 0.9)

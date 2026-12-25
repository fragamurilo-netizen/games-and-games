extends Node
## Percorre a campanha como um jogador: título, menu, país, programa, provas, resultado, cerimônia, quadro e final.
## Os menus andam com teclas de verdade; dentro da prova joga o robô, acelerado. --dias=N dias jogados (os outros passam).
## --livre=N joga também N provas pelo modo livre. --so=a,b joga só essas provas, pelo modo livre. Não grava o progresso.
var g: Node
var bad := 0
var played: Array = []
var seen := {}


func _ready() -> void:
	Save.dry = true
	Cast.stub = true
	g = (load("res://scripts/core/game.gd") as Script).new()
	get_tree().root.add_child.call_deferred(g)
	var days := 1
	var free := 2
	var only := PackedStringArray()
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--dias="):
			days = int(s.substr(7))
		if s.begins_with("--livre="):
			free = int(s.substr(8))
		if s.begins_with("--so="):
			only = s.substr(5).split(",")
	await _wait(10)
	Save.d["jogos"] = {}
	await _until("titulo", 0.7)
	await tap(KEY_ENTER)
	await _want("menu")
	if only.size() > 0:
		await tap(KEY_DOWN)
		await tap(KEY_ENTER)
		await _want("lista")
		for id: String in only:
			for i in DB.sports.size():
				if str(DB.sports[i]["id"]) == id:
					g.sel = i
			await tap(KEY_ENTER)
			await _event("lista")
		print("provas: %s  %d: %s" % ["tudo certo" if bad == 0 else "%d FALHAS" % bad, played.size(), ", ".join(played)])
		OS.kill(OS.get_process_id())
		return
	await tap(KEY_ENTER)
	await _want("pais")
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	await _want("programa")
	var last := -1
	while g.state != "final" and bad == 0:
		var day := int(g.games()["dia"])
		if day == last:
			ok("o dia avança", false)
			break
		last = day
		var es: Array = g.day_events(day)
		if day < days:
			for i in es.size():
				g.sel = i
				await tap(KEY_ENTER)
				await _event("programa")
				if bad > 0:
					break
		g.sel = es.size()
		await tap(KEY_ENTER)
		await _want("quadro")
		await tap(KEY_ENTER)
		await _wait(6)
		if g.state != "programa" and g.state != "final":
			ok("volta ao programa", false)
	ok("a campanha chega ao final", g.state == "final")
	await tap(KEY_ENTER)
	await _want("menu")
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	await _want("lista")
	for i in free:
		g.sel = (i * 23 + 7) % DB.sports.size()
		await tap(KEY_ENTER)
		await _event("lista")
	print("campanha: %s  %d provas: %s" % ["tudo certo" if bad == 0 else "%d FALHAS" % bad, played.size(), ", ".join(played)])
	OS.kill(OS.get_process_id())


func _event(back: String) -> void:
	await _want("prova", 400)
	if g.sport == null or bad > 0:
		return
	played.append(str(g.ev["id"]))
	print("prova ", g.ev["id"])
	Ctl.bot_on = true
	Sport.draw_anim = false
	var n := 0
	while g.state == "prova" and n < 60 * 700:
		for i in 60:
			if g.state != "prova":
				break
			Ctl.poll(1.0 / 60.0)
			g.sport.step(1.0 / 60.0)
			n += 1
		await get_tree().process_frame
	Ctl.bot_on = false
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	ok("%s termina" % g.ev["id"], g.state == "resultado")
	var pos := 99
	for i in g.results.size():
		if g.results[i]["p"]["eu"]:
			pos = i
	g.t = 1.0
	await tap(KEY_ENTER)
	if pos < 3:
		await _want("cerimonia", 200)
		g.t = 2.0
		await _wait(3)
		await tap(KEY_ENTER)
	await _want(back, 200)


func ok(what: String, v: bool) -> void:
	if not v:
		bad += 1
		print("FALHOU: ", what, "  (tela ", g.state, ")")


func tap(k: Key) -> void:
	for on: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = on
		Input.parse_input_event(e)
		await _wait(3)


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _until(s: String, tt: float) -> void:
	for i in 100:
		if g.state == s:
			g.t = tt
			return
		await get_tree().process_frame


func _want(s: String, n := 60) -> void:
	var t0 := Time.get_ticks_msec()
	var i := 0
	while i < n:
		if g.state == s and g.fade <= 0.0:
			g.t = 3.0
			return
		OS.delay_msec(4)
		await get_tree().process_frame
		# o cenário é montado em segundo plano: carregando, o prazo é de relógio (60 s) e não de quadros
		if g.state != "carrega" or Time.get_ticks_msec() - t0 > 60000:
			i += 1
	ok("chega em " + s, false)

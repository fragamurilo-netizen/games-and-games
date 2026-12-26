extends Node
## O córner do jogador do começo ao fim: intervalo com duas escolhas, grito ouvido ou não, a
## abertura no rival, a falta com o árbitro no meio e a toalha.
## godot --path . --resolution 450x900 --script res://tools/design_shots.gd -- --runner=corner_minute_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""
var _bad := 0


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	if DisplayServer.get_name() == "headless":
		return
	var g := 0
	while Portraits.pending() > 0 and g < 600:
		await get_tree().process_frame
		g += 1
	await _frames(3)
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])


func _check(ok: bool, what: String) -> void:
	print("ok " if ok else "ERRO ", what)
	if not ok:
		_bad += 1
		push_error(what)


func _rows(root: Node) -> Array:
	return root.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return n.has_meta(&"care"))


func _button(root: Node, text: String) -> Button:
	for n: Node in root.find_children("*", "Button", true, false):
		if not n.is_queued_for_deletion() and (n as Button).text.containsn(text) and (n as Button).is_visible_in_tree():
			return n
	return null


func _ready() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(w.year(), w.month()) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for f: Fighter in [pros[2], pros[5], pros[9]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 5}
	GameManager.start_career(w)
	w.tut = {"on": false, "skipped": true, "tips_on": false}
	var guard := 0
	while Career.pending_user_bouts(w).is_empty() and guard < 30:
		guard += 1
		if not w.offers.is_empty() and guard > 2:
			Matchmaker.accept_offer(w, w.offers[0])
		Career.advance_week(w)
	w.pops.clear()
	var b: Bout = Career.pending_user_bouts(w)[0]
	UIManager.goto("hub")
	UIManager.push("fight", {"bout": b.id})
	var fs := UIManager.current() as FightScreen
	var e := fs._e
	var side := fs._side
	_check(e.own_towel[side], "a toalha é do jogador")
	fs.set_process(false)
	fs._skip = true
	fs._clock = 0.0
	await _frames(4)
	# Um round inteiro sem fim antes da hora: o motor corre e quem manda na cena é o teste.
	e.s[side].cut = 0.75
	e.s[side].legs = 0.7
	while e.round_live and not e.finished:
		e.step_round()
	if e.finished:
		print("A luta acabou no primeiro round; sem intervalo para testar.")
		await _end()
		return
	e.incidents.hurts[side].append({"key": "mao", "sev": 1, "r": 1, "t": 200, "seen": false})
	e.incidents.rebuild(side)
	fs._bi = e.beats.size()
	if fs._stage != null:
		fs._stage.skip()
	fs._corner()
	await _frames(40)
	await _shot("01_minuto")
	var rows := _rows(fs)
	_check(rows.size() == 5, "cinco cuidados com corte e perna machucados (%d)" % rows.size())
	var minute: Control = rows[0].get_parent()
	_check((minute.get("picks") as Array).size() == 2, "duas escolhas prontas")
	for r: Node in rows:
		(r.find_child("Tap", true, false) as Button).pressed.emit()
	_check((minute.get("picks") as Array) == rows.slice(3).map(func(n: Node) -> String: return n.get_meta(&"care")), "a terceira toma o lugar da mais antiga")
	await _shot("02_minuto_trocado")
	for want: String in ["folego", "cobrar"]:
		for r: Node in rows:
			if r.get_meta(&"care") == want and want not in minute.get("picks"):
				(r.find_child("Tap", true, false) as Button).pressed.emit()
	var gas := float(e.s[side].st)
	_button(fs.footer(), "Começar").pressed.emit()
	_check(e.round_no == 2 and float(e.s[side].st) >= minf(0.99, gas + 0.03), "o cuidado entrou no round 2")
	_check(not (e.incidents.lift[side] as Dictionary).is_empty(), "o brio vale no round")
	# Abertura: o rival sentiu.
	fs.set_process(false)
	e.pos = "solto"
	e.s[1 - side].rock = 0.6
	fs._refresh_cue()
	var cue := _button(fs._cue_row, "Acaba")
	_check(cue != null, "a abertura aparece")
	await _shot("03_abertura")
	if cue != null:
		cue.pressed.emit()
		_check(_button(fs._cue_row, "Acaba") == null, "a abertura vale uma vez por round")
	for i in 6:
		fs._shout(FightScreen.SHOUTS["pe"][i % 4])
	await _shot("04_gritos")
	# A falta para o relógio.
	if fs._stage != null:
		e._beat("falta", 1 - side, {"k": "olho", "pts": 1, "secs": 70, "out": false})
		fs._stage.skip()
		fs._stage.add_beat(e.beats.back())
		await _frames(10)
		await _shot("05_falta")
	# Toalha.
	e.s[1 - side].rock = 0.0
	e.s[side].head = 2.4
	fs._refresh_cue()
	var towel := _button(fs._cue_row, "toalha")
	_check(towel != null, "a toalha aparece quando ele apanha demais")
	if towel != null:
		await _shot("06_toalha")
		towel.pressed.emit()
		await _frames(4)
		_check(fs._paused, "a luta espera a resposta")
		await _shot("07_confirma")
		_button(UIManager.top_modal(), "Jogar").pressed.emit()
		await _frames(20)
		_check(e.finished and String(e.result.detail) == "desistência no corner", "a toalha encerra a luta")
		_check(not fs._paused, "a tela volta a andar")
		var t0 := Time.get_ticks_msec()
		fs.set_process(true)
		while fs._state != "done" and Time.get_ticks_msec() - t0 < 20000:
			fs._clock = 99999.0
			fs._skip = true
			await get_tree().process_frame
		_check(fs._state == "done" and b.result.has("towel"), "o resultado guarda a toalha")
		await _frames(90)
		await _shot("08_resultado")
	await _end()


func _end() -> void:
	GameManager.delete_save()
	print("Córner do jogador · falhas ", _bad)
	get_tree().quit(1 if _bad > 0 else 0)

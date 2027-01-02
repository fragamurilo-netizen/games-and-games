extends "res://tools/fotos_runner.gd"
## Fotos dos modos fora da carreira no meio do caminho (chave sorteada, torre com andares vencidos, reinado com defesas),
## que não se alcançam só abrindo a tela. Não joga as lutas: simula.
## --runner=modos_cenas_runner --out=DIR [--so=torneio,temporada,campeao,noite,arcade,reinado,historicas]


func _ready() -> void:
	AppSettings.world_real = not "--ficticio" in OS.get_cmdline_user_args()
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	RenderingServer.render_loop_enabled = false
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			only = a.substr(5).split(",")
	for scene: String in only:
		await call("_" + scene)
	get_tree().quit()


func _open(screen: String) -> Variant:
	UIManager.goto("menu")
	await _frames(2)
	UIManager.push(screen)
	await _frames(4)
	var s: Variant = UIManager.current()
	await _ready_to_use(s)
	await _frames(4)
	return s


## Os elencos entram noutra linha de execução: a espera é pelo relógio, porque sem desenhar os quadros passam depressa.
func _ready_to_use(s: Variant) -> void:
	var limit := Time.get_ticks_msec() + 60000
	while s.get("_loaded") == false and Time.get_ticks_msec() < limit:
		await get_tree().process_frame


func _cup(format: String, size: int, one_night: bool, steps: int) -> Variant:
	var c: Variant = await _open("cup")
	c._format = format
	c._size = size
	c._one_night = one_night
	c._mine = c.Roster.fighters("ufc", "M70")[3]
	c._begin()
	for k in steps:
		if c._run.finished():
			break
		c._run.simulate(c._pick)
		c._after()
	c.refresh()
	return c


func _torneio() -> void:
	var c: Variant = await _open("cup")
	c._mine = c.Roster.fighters("ufc", "M70")[3]
	c.refresh()
	await _snap("torneio-montar")
	await _cup("gp", 8, true, 5)
	await _snap("torneio-chave")
	c = UIManager.current()
	c._quit()


func _temporada() -> void:
	var c: Variant = await _cup("temporada", 8, false, 4)
	await _snap("temporada")
	c._quit()


func _campeao() -> void:
	var c: Variant = await _cup("gp", 4, false, 9)
	await _snap("torneio-campeao")
	c._quit()


func _historicas() -> void:
	var h: Variant = await _open("historic")
	await _snap("historicas-parede")
	var row: Dictionary = h.Historic.rows().filter(func(r: Dictionary) -> bool: return r.date == "2022-08-20" and r.belt)[0]
	UIManager.push("historic", {"key": row.key})
	h = UIManager.current()
	await _ready_to_use(h)
	await _snap("historicas-luta")
	var same := {"winner": 0, "method": "KO", "detail": "nocaute (chute alto)", "round": 5, "time": 244.0, "stats": [{"sig_land": 40}, {"sig_land": 61}]}
	h._result = {"res": same, "fresh": h.Historic.record(row, 0, same), "side": 0}
	h._again()
	await _snap("historicas-igual")


func _reinado() -> void:
	var r: Variant = await _open("reign")
	await _snap("reinado-comeco")
	r._run = r.Reign.create(r._holder(), "ufc", 21)
	r.refresh()
	for n in 3:
		_settle_reign(r, 0)
	r.refresh()
	await _snap("reinado-trono")
	_settle_reign(r, 1)
	r.refresh()
	await _snap("reinado-fim")
	r.Reign.forget()


func _settle_reign(r: Variant, winner: int) -> void:
	var w: GameWorld = r._run.card_for(0)
	var b: Bout = w.bouts.values()[0]
	var e: FightEngine = r.Night.engine(w, b, false)
	var res := e.run_all()
	res["winner"] = winner
	r.Night.settle(w, b, e, res)
	r._finished(w)


func _arcade() -> void:
	var a: Variant = await _open("arcade")
	await _snap("arcade-capa")
	a._run = a.Arcade.create(a.Roster.fighters("ufc", "M70")[12], "normal", 11)
	for k in 3:
		_force(a, true)
	a.refresh()
	await _snap("arcade-torre")
	_force(a, false)
	a.refresh()
	a._timer.stop()
	await _snap("arcade-contagem")
	a._continue()
	while not a._run.cleared():
		_force(a, true)
	a._won = []
	a.refresh()
	await _snap("arcade-campeao")
	a._quit()
	await _snap("arcade-placar")


## O andar da vez decidido sem lutar.
func _force(a: Variant, win: bool) -> void:
	var w: GameWorld = a._run.card_for()
	var b: Bout = w.bouts.values()[0]
	b.status = "feita"
	b.result = {"winner_id": b.a if win else b.b, "method": "TKO", "detail": "", "round": 2, "time": 124.0, "stats": [{"sig_land": 41}, {"sig_land": 12}]}
	a._won = a._run.record(w)


func _noite() -> void:
	var b: Variant = await _open("fight_night")
	b = UIManager.current()
	await _ready_to_use(b)
	b._begin()
	await _frames(6)
	var n: Variant = UIManager.current()
	for k in 2:
		n._simulate()
	await _snap("noite-meio")
	n._simulate_all()
	await _snap("noite-fim")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(n.Night.FILE))


## Espera retrato e corpo, desenha e grava.
func _snap(name: String) -> void:
	await _frames(6)
	RenderingServer.render_loop_enabled = Portraits.pending() > 0
	var guard := 0
	while Portraits.pending() > 0 and guard < 1200:
		await get_tree().process_frame
		guard += 1
	guard = 0
	while guard < 600 and UIManager.current().find_children("*", "Control", true, false).any(_body_due):
		RenderingServer.render_loop_enabled = true
		await get_tree().process_frame
		guard += 1
	RenderingServer.render_loop_enabled = false
	await _frames(40)
	RenderingServer.render_loop_enabled = true
	await _frames(5)
	await RenderingServer.frame_post_draw
	_n += 1
	get_viewport().get_texture().get_image().save_png("%s/%s%02d_%s.png" % [out_dir, prefix, _n, name])
	RenderingServer.render_loop_enabled = false
	print("[foto] ", name)

extends "res://tools/luta_rapida_runner.gd"
## Quanto a seleção de lutador demora para responder: trocar de atleta, passar vários seguidos e trocar de liga.
## Precisa de tela. Usar um diretório de dados isolado, para medir o aparelho que acabou de instalar o jogo.
## XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 1400x1400x24" godot --audio-driver Dummy --path . \
##   --resolution 390x844 --script res://tools/design_shots.gd -- --runner=selecao_tempo_runner [--pc] [--fotos]
## Os tempos dependem da máquina: comparar sempre antes e depois na mesma.

var _worst := 0
var _last := 0


func _process(_d: float) -> void:
	var now := Time.get_ticks_msec()
	if _last > 0:
		_worst = maxi(_worst, now - _last)
	_last = now


func _run() -> void:
	AppSettings.world_real = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Screen.PREFS))
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	UIManager.goto("menu")
	await _frames(4)
	await get_tree().create_timer(2.0).timeout
	var t := _mark()
	UIManager.push("quick_fight")
	var s := UIManager.current() as Screen
	await _wait_ready(s)
	_say("abrir a seleção", t)
	await _faces(s, t, "rostos da abertura")
	await _bodies(s, t, "corpos da abertura")
	await _quiet(s)
	if "--fotos" in OS.get_cmdline_user_args():
		await _photos(s)
		await _close()
		return
	for k in 4:
		t = _mark()
		s._wheels[0].go(s._wheels[0].index + 1)
		_say("passo %d, na hora" % k, t)
		await _bodies(s, t, "passo %d, corpo" % k)
	t = _mark()
	for k in 8:
		s._wheels[0].go(s._wheels[0].index + 1)
		await get_tree().create_timer(0.09).timeout
	_say("oito passos seguidos", t)
	await _bodies(s, t, "oito passos, corpo")
	t = _mark()
	s._wheels[0].go(1)
	_say("voltar, na hora", t)
	await _bodies(s, t, "voltar, corpo")
	for div: String in ["M77", "F57"]:
		t = _mark()
		s._change_weight(div)
		_say("peso %s, na hora" % div, t)
		await _faces(s, t, "peso %s, rostos" % div)
		await _bodies(s, t, "peso %s, corpos" % div)
	t = _mark()
	s._change_org(0, Screen.Roster.orgs(s._division)[1])
	_say("liga, na hora", t)
	await _faces(s, t, "liga, rostos")
	await _bodies(s, t, "liga, corpo")
	await _close()


## O que se vê ao trocar: o rosto na hora, a passagem e o corpo.
func _photos(s: Screen) -> void:
	await _snap("0-aberta")
	s._wheels[0].go(7)
	for shot: Array in [["1-na-hora", 0.1], ["2-antes-do-corpo", 0.25]]:
		await get_tree().create_timer(shot[1]).timeout
		await _snap(shot[0])
	await _bodies(s, Time.get_ticks_msec(), "corpo")
	await _snap("3-passagem")
	await get_tree().create_timer(0.4).timeout
	await _snap("4-corpo")


func _snap(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, name_])


func _mark() -> int:
	_worst = 0
	_last = 0
	return Time.get_ticks_msec()


func _say(what: String, since: int) -> void:
	# O sinal do quadro chega antes do `_process`: sem isto o quadro em que o corpo entrou ficava de fora.
	_worst = maxi(_worst, Time.get_ticks_msec() - _last if _last > 0 else Time.get_ticks_msec() - since)
	print("[selecao] %-28s %6d ms · maior quadro %5d ms" % [what, Time.get_ticks_msec() - since, _worst])


func _faces(s: Screen, since: int, what: String) -> void:
	var limit := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < limit:
		await get_tree().process_frame
		if not s._wheels.any(func(w: RosterPick) -> bool: return w.visible and w._faces.any(func(p: Portrait) -> bool: return p.visible and not p._real)):
			break
	_say(what, since)


## O corpo certo de cada lado na tela.
func _bodies(s: Screen, since: int, what: String) -> void:
	var limit := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < limit:
		await get_tree().process_frame
		if not s._poster._bodies.any(func(g: Control) -> bool: return not g._cache.has(g._key)):
			break
	_say(what, since)


## Espera a leitura dos retratos e os vizinhos, para um passo não pagar a conta do outro.
func _quiet(s: Screen) -> void:
	var limit := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < limit:
		await _frames(10)
		if HumanPortrait._queue.is_empty() and Portraits.pending() == 0 and not s._poster._bodies.any(func(g: Control) -> bool: return g.is_processing() or g.busy()):
			break

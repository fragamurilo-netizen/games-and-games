extends "res://tools/menus_navegacao_runner.gd"
## godot --headless --script res://tools/design_shots.gd -- --runner=live_commentary_runner
const Booth := preload("res://scripts/ui/fight2d/live_commentary.gd")
const Night := preload("res://scripts/systems/fight_night.gd")


func _event(now: float, a: Dictionary, b: Dictionary, kind := "golpe", side := 0, number := 1) -> Dictionary:
	return {"r":number, "t":now, "kind":kind, "side":side, "ls":[a,b], "text":"Lance"}


func _run() -> void:
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(6)
	await UIManager.screens_ready()
	var w := Night.create(0, 3, 4242)
	var b: Bout = w.bouts.values()[0]
	var a := w.fighter(b.a)
	var z := w.fighter(b.b)
	a.nation = "BRA"
	z.nation = "JPN"
	var seed0 := w.rng.state
	var booth := Booth.new()
	booth.setup(w, b)
	var start := _event(0, {}, {}, "info", -1)
	_check(booth.receive(start, []).contains("São Paulo"), "Narra o mando de casa")
	_check(not booth.current(2).is_empty() and booth.current(8).is_empty(), "Janela do comentário")
	var rival := {"sig_land":9}
	_check(booth.receive(_event(12, {}, rival, "forte"), []).is_empty(), "Respeita o intervalo")
	var peak := booth.crowd(12)
	_check(peak > booth.crowd(20), "Reação cai após o golpe")
	booth.receive(_event(23, {}, rival, "forte", 1), [])
	_check(booth.crowd(23) < peak, "Torcida responde mais ao atleta local")
	var turn := _event(26, {"sig_land":10}, rival)
	var unchanged := turn.duplicate(true)
	_check(booth.receive(turn, []).contains(a.short_name()) and booth.reaction == "aplauso", "Virada na trocação")
	_check(turn == unchanged, "Não altera o lance do motor")
	_check(booth.receive(_event(52, {"sig_land":14}, rival), []).is_empty() and booth.reaction.is_empty(), "Não repete a virada")
	_check(booth.receive(_event(54, {"td_att":3}, {}), []).contains(z.short_name()), "Defesa de queda creditada ao defensor")
	_check(booth.receive(_event(84, {}, {"ctrl":65}), []).contains("controle"), "Controle por um minuto")
	_check(booth.receive(_event(110, {}, {"sub_lock":2}, "fin", 1), []).is_empty(), "Não cobre a tentativa de finalização")
	_check(booth.receive(_event(112, {}, {"sub_lock":2}), []).contains("finalizações") and booth.reaction == "uuuh", "Segunda chave")
	booth.receive(_event(114, {}, {}, "fim"), [])
	_check(booth.current(115).is_empty(), "Interrupção encerra o comentário")
	_check(booth.receive(_event(0, {}, {}, "info", -1, 2), [{}, {"kd":1}]).contains(z.short_name()), "Abertura usa o round anterior")
	_check(booth.receive(_event(27, {"td_att":4, "td":1}, {}, "golpe", 0, 2), []).is_empty(), "Não credita defesa perfeita com queda sofrida")
	_check(booth.receive(_event(27, {}, {"ctrl":62}, "golpe", 1, 2), []).contains("controle"), "Contagem por round")
	_check(booth.audience(1.0) == 1.0, "Preliminar")
	b.title = true
	booth = Booth.new()
	booth.setup(w, b)
	_check(booth.receive(start, []).contains("cinturão"), "Anuncia a disputa")
	b.title = false
	var ev := w.event(b.event_id)
	ev.nation = "USA"
	a.base = "boxe"
	z.base = "wrestling"
	booth = Booth.new()
	booth.setup(w, b)
	var intro := booth.receive(start, [])
	_check(intro.contains(Styles.short("boxe")) and intro.contains(Styles.short("wrestling")), "Duas escolas no cartaz")
	ev.nation = "BRA"
	w.rivalries[Rivalry.key(b.a, b.b)] = {"heat":71}
	booth = Booth.new()
	booth.setup(w, b)
	_check(booth.audience(1.0) > 1.0 and booth.receive(start, []).contains("Rivalidade"), "Rivalidade aquece a arena")
	a.history.append({"opp":b.b, "res":"V"})
	booth = Booth.new()
	booth.setup(w, b)
	_check(booth.receive(start, []).contains("1 a 0"), "Histórico do reencontro")
	_check(w.rng.state == seed0, "Preserva sorteios da carreira")
	UIManager.goto("menu")
	await _frames(4)
	# A legenda é escolha de quem joga desde a tela limpa (4.63): o padrão é só a voz.
	_check(AppSettings.booth == 1, "Padrão sem legenda")
	AppSettings.booth = 2
	UIManager.push("fight", {"exhibition": w, "bout":b.id, "spectator":true, "view":"2d", "control":0})
	var screen := UIManager.current() as FightScreen
	screen.set_process(false)
	await _frames(4)
	screen._process(0.05)
	await _frames(3)
	var label := screen._caption
	_check(label != null and label.visible and label.text.contains("1 a 0"), "Legenda no controle direto")
	if label != null:
		_check(label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Legenda não intercepta os dedos")
		_check(label.position.y >= screen._pad.header_height() and label.get_rect().end.y < screen.size.y - screen._pad.tray_height(), "Legenda fora dos controles")
		await _shot("cabine")
		screen._view_mode = "octagon3d"
		screen._mount_view()
		await _frames(3)
		screen._sync_caption(false)
		_check(label.visible and label.text.contains("1 a 0") and screen._view3d != null, "Legenda segue na câmera 3D")
		await _shot("cabine3d")
		screen._set_control(-1)
		screen._sync_caption(false)
		_check(not label.visible or screen._cinema, "Painel de lances substitui a legenda")
		AppSettings.booth = 1
		screen._sync_caption(false)
		_check(not label.visible, "Só voz não escreve na imagem")
		AppSettings.booth = 2
		var prev_score := AppSettings.theater_score
		screen._cinema_want = true
		AppSettings.theater_score = true
		screen._sync_cinema()
		screen._sync_caption(false)
		_check(label.visible, "Tela cheia com placar mantém a cabine")
		AppSettings.theater_score = false
		screen._sync_caption(false)
		_check(not label.visible, "Sem placar também oculta a cabine")
		AppSettings.theater_score = prev_score
		screen._cinema_want = false
		screen._sync_cinema()
		screen._clock = 8.0
		screen._sync_caption(false)
		_check(not label.visible, "Legenda sai no relógio")
		screen._view_mode = "texto"
		screen._mount_view()
		screen._clock = 38.0
		screen._add_line(_event(38.0, {"legs":6}, {}))
		_check(screen._booth.current(38.0).contains("pernas"), "Comentário no modo texto")
		screen._skip = true
		screen._add_line(_event(72, {}, {"body":8}))
		_check(screen._booth.current(72).is_empty(), "Pular não dispara outra reação")
	UIManager.back()
	await _frames(3)
	print("Cabine ao vivo · %d falhas" % fails)
	get_tree().quit(int(fails > 0))

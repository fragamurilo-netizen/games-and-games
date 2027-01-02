extends "res://tools/inicio_shots_runner.gd"
## godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=reel_shots_runner --out=DIR


const TV := preload("res://scripts/ui/cagepulse_tv.gd")
var _failures := 0


func _run() -> void:
	TV.storage = "user://tests_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(TV.storage)
	UILayout.force_tablet = "--tablet" in OS.get_cmdline_user_args()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "NE", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	# Três semanas de mundo, ou as que faltarem até haver um nocaute que passou do primeiro round.
	for i in 12:
		Career.advance_week(w, true)
		if i >= 2 and w.bouts.values().any(func(b: Bout) -> bool: return b.reel.size() >= 2 and b.result.get("method") == "KO"):
			break
	w = GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	GameManager.world = w
	Tutorial.skip(w)
	UIManager.goto("hub")
	UIManager.push("highlights")
	await _frames(40)
	await _shot("01-central")
	if "--queue" in OS.get_cmdline_user_args():
		await _sequence(w)
		return
	var bouts: Array = w.bouts.values().filter(func(b: Bout) -> bool: return b.reel.size() >= 2 and b.result.get("method") == "KO")
	bouts.sort_custom(func(a: Bout, b: Bout) -> bool: return a.week > b.week)
	if bouts.is_empty():
		push_error("A amostra de lutas não contém um nocaute em dois ou mais rounds")
		get_tree().quit(1)
		return
	var b: Bout = bouts[0]
	if "--tv-test" in OS.get_cmdline_user_args():
		await _tv(w, b)
		await _sequence(w)
		return
	var central = UIManager.current()
	central._select("ko")
	central._search(w.fighter(b.a).short_name())
	if not central._matches(w, b):
		push_error("Busca perdeu um nocaute")
		get_tree().quit(1)
		return
	UIManager.push("replay", {"bout": b.id})
	var player = UIManager.current()
	await _frames(10)
	var fast := "--quick" in OS.get_cmdline_user_args()
	player._play(b.reel.size() - 1)
	await _frames(2)
	for i in 520:
		if fast:
			player._process(1.0 / 30.0)
			if player._stage.is_processing():
				player._stage._process(1.0 / 30.0)
		else:
			await _frames(1)
		var act: Dictionary = player._stage._act
		if act.get("type") == "golpe" and act.b.get("hit") and float(act.p) >= 0.57 and absf(float(act.b.t) - float(b.result.time)) < 0.01:
			break
	player._toggle.pressed.emit()
	await _shot("02-lance")
	player._toggle.pressed.emit()
	for i in 1200:
		if player._done:
			break
		if fast:
			player._process(1.0 / 30.0)
			if player._stage.is_processing():
				player._stage._process(1.0 / 30.0)
		else:
			await _frames(1)
	await _shot("03-fim")
	if not player._done:
		push_error("Replay não terminou")
		get_tree().quit(1)
		return
	player._toggle.pressed.emit()
	if player._done or player._index != 0:
		push_error("Rever não voltou ao início")
		get_tree().quit(1)
		return
	UIManager.back()
	await _frames(8)
	if "--links" in OS.get_cmdline_user_args():
		UIManager.push("results")
		await _frames(20)
		await _shot("04-resultados")
		UIManager.push("fighter", {"id": b.a, "tab": "carreira"})
		await _frames(20)
		var screen := UIManager.current()
		var buttons := screen.find_children("*", "Button", true, false)
		for button: Button in buttons:
			if button.text.to_lower() == "cagepulse tv":
				screen.scroll().ensure_control_visible(button)
				break
		await _shot("05-carreira")
		UIManager.push("combate")
		await _shot("06-combate")
	get_tree().quit(int(_failures > 0))

## A fila atravessa duas lutas, respeita a pausa na transição, deixa saltar
## nas duas direções e volta à busca inicial sem criar uma tela por duelo.
func _sequence(w: GameWorld) -> void:
	var origin = UIManager.current()
	var previous := w.rng.state
	origin._mode = "notable"
	origin.refresh()
	await _shot("02-marcantes")
	origin._mode = "events"
	origin.refresh()
	await _shot("03-eventos")
	var ev: FightEvent
	var lineup := []
	for night: FightEvent in w.events.values():
		var selected := {}
		for id: int in night.bouts:
			selected[id] = true
		lineup = FightEngine.Reel.event_order(w, night, selected)
		if lineup.size() >= 3:
			ev = night
			break
	if ev == null:
		push_error("Sem card para o teste")
		get_tree().quit(1)
		return
	UIManager.push("highlights", {"event": ev.id})
	await _shot("04-noite")
	var current = UIManager.current()
	var started := false
	for btn: Button in current.find_children("*", "Button", true, false):
		if btn.text.to_lower() == (I18n.t("Em sequência · %d lutas") % lineup.size()).to_lower():
			btn.pressed.emit()
			started = true
			break
	if not started:
		push_error("Não encontrou o botão da sessão")
		get_tree().quit(1)
		return
	var player = UIManager.current()
	var depth := UIManager.stack.size()
	await _frames(6)
	for i in range(1800):
		if player._countdown > 0.0:
			break
		player._process(1.0 / 30.0)
		if player._stage.is_processing():
			player._stage._process(1.0 / 30.0)
		if i % 150 == 149:
			await _frames(2)
	if player._countdown <= 0.0 or player._b.id != lineup[0]:
		push_error("Ordem de transmissão incorreta ou sem transição")
		get_tree().quit(1)
		return
	player._toggle.pressed.emit()
	await _shot("05-intervalo")
	player._process(5.0)
	if player._b.id != lineup[0]:
		push_error("A pausa não segurou a passagem")
		get_tree().quit(1)
		return
	player._toggle.pressed.emit()
	player._process(5.0)
	await _frames(12)
	player._toggle.pressed.emit()
	await _shot("06-sequencia")
	if player._b.id != lineup[1] or player._index != 0:
		push_error("Não avançou automaticamente")
		get_tree().quit(1)
		return
	player._jump(0)
	player._jump(lineup.size() - 1)
	if player._b.id != lineup.back() or depth != UIManager.stack.size() or w.rng.state != previous:
		push_error("O salto na fila mudou o sorteio ou abriu outra tela")
		get_tree().quit(1)
		return
	UIManager.back()
	await _frames(8)
	print("Fila de melhores momentos · %d lutas · falhas %d" % [lineup.size(), _failures])
	get_tree().quit(int(_failures > 0))


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		push_error(what)


func _shot(file: String) -> void:
	await _frames(5)
	var sc := UIManager.current().scroll()
	_check(sc.get_h_scroll_bar().max_value - sc.size.x <= 1.0, "Largura de " + file)
	if DisplayServer.get_name() == "headless":
		return
	for i in 1200:
		if Portraits.pending() == 0 and PortraitView.async_pending == 0:
			break
		await get_tree().process_frame
	await get_tree().create_timer(0.36).timeout
	await super._shot(file)


## Exercita o mesmo fluxo de quem chega de uma ficha ou de uma notícia.
func _tv(w: GameWorld, b: Bout) -> void:
	var before := w.rng.state
	var save := JSON.stringify(w.to_dict()).sha256_text()
	var home = UIManager.current()
	_check(home.screen_title == TV.NAME, "Título da transmissão")
	_check(TV.resume(w).is_empty() and not TV.saved(w, b), "Biblioteca pessoal vazia")
	home._select("ko")
	home._search(w.fighter(b.a).short_name())
	_check(home._matches(w, b), "Busca pelo atleta e nocaute")
	home._open(b)
	var player = UIManager.current()
	_check(player._index == 0 and not player._summary.visible, "Início sem revelar o resultado")
	player._next.pressed.emit()
	_check(player._index == 1, "Próximo lance")
	player._toggle.pressed.emit()
	_check(player._pause and not player._stage.is_processing(), "Pausa do palco")
	var stage: FightStage2D = player._stage
	player.refresh()
	_check(player._stage == stage and player._pause and not stage.is_processing(), "Remontagem com pausa")
	for btn: Button in player.find_children("*", "Button", true, false):
		if btn is ProgrammeLine and (btn as ProgrammeLine).title == I18n.t("Minha lista"):
			btn.pressed.emit()
			break
	_check(TV.saved(w, b), "Salvar pela transmissão")
	TV._owner = ""
	_check(TV.saved(w, b) and int(TV.resume(w).get("clip", -1)) == 1, "Gravação e leitura local")
	var fake := GameWorld.new()
	fake.seed = w.seed + 1
	_check(not TV.saved(fake, b) and TV.resume(fake).is_empty(), "Outra carreira no mesmo espaço")
	_check(TV.saved(w, b), "Voltar à primeira carreira")
	UIManager.back()
	await _frames(4)
	_check(UIManager.current() == home and home._filter == "ko" and home._matches(w, b), "Voltar à busca original")
	home._switch("list")
	_check(home._matches(w, b), "Minha lista")
	await _shot("04-lista")
	home._switch("home")
	await _shot("05-continuar")
	UIManager.push("replay", TV.resume(w))
	player = UIManager.current()
	_check(player._index == 1 and player._b == b, "Retomada do lance salvo")
	player._prev.pressed.emit()
	_check(player._index == 0, "Retorno ao lance anterior")
	UIManager.push("highlights", {"event": b.event_id})
	_check(not player.is_processing() and not player._stage.is_processing(), "Transmissão oculta")
	UIManager.back()
	_check(player.is_processing() and player._stage.is_processing(), "Voltar à transmissão")
	TV.browse({"athlete": b.a})
	var channel = UIManager.current()
	_check(channel.screen_name == "highlights" and channel._matches(w, b), "Canal do atleta")
	await _shot("06-atleta")
	channel._open(b)
	TV.browse({"athlete": b.a})
	_check(UIManager.current() == channel, "Voltar ao canal sem empilhar outra tela")
	channel._open(b)
	TV.browse({"event": b.event_id})
	_check(UIManager.current().params.get("event") == b.event_id, "Da ficha para o evento")
	TV.browse()
	_check(UIManager.current() == home and home._mode == "home", "Voltar à capa da TV")
	# O mundo de exibição tem IDs iguais. Ainda assim os replays são independentes.
	var exhibition := GameWorld.new()
	exhibition.fighters = w.fighters.duplicate()
	exhibition.events = w.events.duplicate()
	var other := Bout.from_dict(b.to_dict().duplicate(true))
	exhibition.bouts[b.id] = other
	var point := TV.resume(w)
	UIManager.push("replay", {"tv_world": exhibition, "bout": b.id, "queue": [b.id, b.id, -1]})
	player = UIManager.current()
	_check(player.world() == exhibition and player._b == other and player._lineup.size() == 1, "Fila de exibição")
	player._next.pressed.emit()
	_check(TV.saved(w, b) and point == TV.resume(w), "Exibição isolada da biblioteca")
	UIManager.back()
	TV._toggle(w, b)
	TV.finished(w, b)
	_check(TV.resume(w).is_empty() and not TV.saved(w, b), "Limpar a biblioteca")
	_check(w.rng.state == before and save == JSON.stringify(w.to_dict()).sha256_text(), "Carreira intacta")
	print("CagePulse TV · navegação, lista, retomada, especiais · falhas ", _failures)

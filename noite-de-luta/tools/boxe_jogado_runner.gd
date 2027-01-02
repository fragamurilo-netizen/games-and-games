extends Node
## A luta de boxe jogada na tela do jogo, do gongo ao veredito, com o controle na mão. Confere que o round jogado entra na
## papeleta, que a contagem para e devolve o comando, que dá para largar no meio, e que a carreira salva, recarrega e
## reprisa a mesma luta.
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=boxe_jogado_runner

const DT := 1.0 / 30.0
var out_dir := "user://boxe-jogado"
var prefix := ""
var failures := 0
var checks := 0
var path := "user://boxe-jogado-%d.cpb" % Time.get_ticks_usec()
var _n := 0
var _wait := 0.0


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)


func _stick(live: Control, x: float, y := 0.0) -> void:
	for pair: Array in [[JOY_AXIS_LEFT_X, x], [JOY_AXIS_LEFT_Y, y]]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = pair[0]
		ev.axis_value = pair[1]
		live.handle(ev)


func _tap(live: Control, button: JoyButton) -> void:
	for down: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = down
		live.handle(ev)


## Um jogador simples no controle: chega perto, bate com as duas mãos e, na lona, segura o corpo (`stands`).
func _hands(live: Control, stands: bool) -> void:
	var e: FightEngine = live.e
	if live.pad == null:
		return
	if e.boxe.counting():
		var c: Dictionary = e.boxe.count
		var push := clampf(-(float(c.lean) * 1.7 + float(c.speed) * 0.55), -1.0, 1.0) if stands and int(c.side) == 0 else 0.0
		_stick(live, push)
		return
	_stick(live, clampf((0.6 - e.direct_range) * 1.4, -0.9, 0.9))
	_wait -= DT
	if _wait <= 0.0 and e.pos == "solto" and e.direct_range > -0.3:
		_tap(live, [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_X, JOY_BUTTON_A, JOY_BUTTON_B][_n % 5])
		_n += 1
		_wait = 0.32 if _n % 3 != 0 else 1.8


## Roda a tela até `stop` ou até acabar o tempo. Devolve se chegou lá.
func _run(ring: Node, seconds: float, stop: Callable, stands := true) -> bool:
	for i in int(seconds / DT):
		if stop.call():
			return true
		if ring._live != null:
			if ring._live._phase == "luta":
				_hands(ring._live, stands)
			ring._live._process(DT)
		if ring._stage != null:
			ring._stage._process(DT)
		if ring.is_processing():
			ring._process(DT)
	return stop.call()


func _open(home: Node, row: Dictionary, mode: String) -> Node:
	home._live(row, mode)
	var ring = UIManager.current()
	_check(ring.screen_name == "boxing_fight", "A luta abre")
	return ring


## Entra no round e corta a entrada.
func _bell(ring: Node) -> void:
	ring._fight_round()
	_check(ring._live != null and ring._state == "live", "Lutar abre o ringue")
	if ring._live._phase == "abre":
		_check(ring._stage.boxing and ring._live.pad == null, "Na entrada o palco conduz e o controle espera")
		ring._stage.skip_ceremony()
	_check(_run(ring, 4.0, func() -> bool: return ring._live._phase == "luta"), "O gongo entrega o comando")
	_check(ring._live.pad != null and not ring._stage.boxing and ring._stage.boxed(), "Comando na mão e ringue na imagem")


func _ready() -> void:
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	AppSettings.fight_view = "side"
	AppSettings.fight_controls = "jogo"
	AppSettings.fight_level = 0
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	UIManager.goto("menu")
	UIManager.push("boxing", {"path": path, "seed": 78})
	var home = UIManager.current()
	# `--parte=exibicao` ou `--parte=carreira` roda uma metade só.
	var part := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--parte="):
			part = a.get_slice("=", 1)
	if part != "carreira":
		await _friendly(home)
	if part != "exibicao":
		await _career(home)
	print("Boxe jogado • %d verificações, %d falhas" % [checks, failures])
	UIManager.goto("menu")
	for frame in 12:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	get_tree().quit(1 if failures else 0)


## Mão leve e queixo duro nos dois cantos: a prova precisa de rounds inteiros, e as quedas ela mesma provoca.
func _sturdy(row: Dictionary) -> void:
	for corner: String in ["red", "blue"]:
		var f := Fighter.from_dict((row[corner] as Dictionary).duplicate(true))
		f.attrs.merge({"potencia": 34.0, "queixo": 97.0, "coracao": 92.0}, true)
		row[corner] = f.to_dict()


func _exhibition(home: Node, a: int, b: int, rounds: int, salt: int) -> Dictionary:
	var l = home.league
	var fa: Fighter = l.w.fighter(l.ladder[2][a])
	var fb: Fighter = l.w.fighter(l.ladder[2][b])
	var row: Dictionary = l.quote(fa.id, fb.id)
	row.merge({"rounds": rounds, "seed": salt, "red": fa.to_dict(), "blue": fb.to_dict(), "plans": [], "week": l.w.week}, true)
	_sturdy(row)
	return row


func _friendly(home: Node) -> void:
	var ring = _open(home, _exhibition(home, 1, 12, 6, 81), "friendly")
	_bell(ring)
	var live = ring._live
	var e: FightEngine = live.e
	# Round inteiro, do gongo ao gongo.
	_check(_run(ring, 260.0, func() -> bool: return not live.playing()), "O round chega ao gongo")
	print("Round 1 jogado: ", ring._row.played[0].t, " s, ", e.boxe.stats[0].thrown, " a ", e.boxe.stats[1].thrown, " golpes, ", ring._engine.result)
	_check(ring._engine.round_no == 1 and ring._row.played.size() == 1 and ring._plans.size() == 1, "O round jogado entrou na luta")
	var mine: Dictionary = e.boxe.stats[0]
	_check(int(mine.thrown) > 20 and int(ring._engine.boxer(0).total.thrown) == int(mine.thrown), "A estatística é a do ringue: %d" % int(mine.thrown))
	_check(live.pad == null and live._foot != null and live._foot.get_child_count() == 2, "Intervalo com o próximo round e o painel")
	_check(ring._reports.size() == 1, "O mapa de danos conta o round")
	if not ring._engine.result.is_empty():
		_check(false, "A exibição acabou cedo demais para a prova")
		return
	# Segue no ringue: a queda abre a contagem, o equilíbrio levanta e o comando volta.
	ring._play_on()
	_check(live.playing() and ring._engine.round_no == 2, "O segundo round começa do canto")
	_run(ring, 12.0, func() -> bool: return e.t > 6.0 and e.pos == "solto")
	e.boxe._down(e, 1, "direto", false, 1.2)
	_check(_run(ring, 3.0, func() -> bool: return ring._stage.is_counting()), "A queda abre a contagem no palco")
	_check(ring._stage.boxing and ring._stage._act.has("rise"), "Na contagem o palco conduz os dois")
	_check(live.pad.counting() and live._gauge.visible, "O mostrador do equilíbrio aparece")
	_check(_run(ring, 12.0, func() -> bool: return not e.boxe.counting()), "A contagem termina")
	_check(e.round_live and not e.finished, "Segurando o corpo ele volta")
	_check(_run(ring, 4.0, func() -> bool: return not ring._stage.boxing), "O comando volta depois da contagem")
	_check(absf(e.direct_range - (-1.8)) < 1.2, "Os dois recomeçam de longe: %.2f" % e.direct_range)
	# Larga no meio e assiste ao resto.
	_run(ring, 20.0, func() -> bool: return e.t > 40.0 and e.pos == "solto" and not e.boxe.counting())
	var t := e.t
	live._give(true)
	_check(ring._live == null and ring._state == "live" and ring._stage.boxing, "Assistir entrega a imagem para a tela")
	_check(ring._engine.round_no == 2 and float(ring._round.time) > t and absf(ring._clock - t) < 0.01, "O relógio segue do mesmo ponto: %.1f, %.1f" % [ring._clock, t])
	_check(int(ring._round.stats[0].thrown) >= int(e.boxe.stats[0].thrown) and int(ring._round.stats[0].kd) >= int(e.boxe.stats[0].kd), "O resto soma ao que já foi jogado")
	ring._speed = 2
	ring._stage.time_scale = 6.0
	_check(_run(ring, 200.0, func() -> bool: return ring._state != "live"), "O resto do round corre até o gongo")
	if ring._state != "corner":
		UIManager.back()
		return
	# Do painel volta a lutar, e cai contado até dez.
	_bell(ring)
	live = ring._live
	e = live.e
	_check(e == ring._duel and e.round_no == 3, "O mesmo motor leva a luta inteira")
	_run(ring, 8.0, func() -> bool: return e.t > 3.0 and e.pos == "solto")
	e.boxe._down(e, 1, "gancho", false, 2.6)
	_check(_run(ring, 16.0, func() -> bool: return e.finished, false), "Sem equilíbrio ele é contado")
	_check(e.result.method == "KO" and int(e.result.winner) == 1, "Nocaute por contagem")
	_check(_run(ring, 6.0, func() -> bool: return not ring._engine.result.is_empty(), false), "A luta do circuito recebe o nocaute")
	_check(ring._engine.result.method == "KO" and int(ring._engine.result.winner) == 1 and int(ring._engine.result.round) == 3, "Mesmo desfecho no circuito")
	_check(ring._live != null and ring._live._foot != null and ring._live._foot.get_child_count() == 1, "Ver o resultado à mão")
	_run(ring, 30.0, func() -> bool: return ring._state == "ceremony" or ring._state == "done", false)
	ring._skip()
	_check(ring._state == "done" and ring._live == null, "O veredito abre")
	UIManager.back()
	await get_tree().process_frame


func _career(home: Node) -> void:
	home._navigate("choose")
	home._start(home.league.ladder[2][10])
	home._book()
	_sturdy(home.league.pending)
	var ring = _open(home, home.league.pending, "career")
	_bell(ring)
	var live = ring._live
	_check(_run(ring, 260.0, func() -> bool: return not live.playing()), "Round de carreira até o gongo")
	if not ring._engine.result.is_empty():
		_check(false, "A luta de carreira acabou cedo demais para a prova")
		return
	var total: Dictionary = ring._engine.boxer(0).total.duplicate()
	ring._leave_ring()
	_check(ring._state == "corner" and ring._live == null, "Painel do canto depois do round")
	# Sai, recarrega do arquivo e encontra o mesmo round.
	UIManager.back()
	UIManager.back()
	UIManager.push("boxing", {"path": path})
	home = UIManager.current()
	_check(home.league.pending.has("played") and (home.league.pending.played as Array).size() == 1, "O round jogado foi para o arquivo")
	ring = _open(home, home.league.pending, "career")
	_check(ring._engine.round_no == 1, "A luta continua do segundo round")
	var back: Dictionary = ring._engine.boxer(0).total
	_check(int(back.thrown) == int(total.thrown) and int(back.landed) == int(total.landed), "Os mesmos golpes: %s e %s" % [back.thrown, total.thrown])
	# Mais um round, largado no meio para saber só o resultado, e a luta simulada até o fim.
	_bell(ring)
	live = ring._live
	_run(ring, 30.0, func() -> bool: return live.e.t > 20.0 and not live.e.boxe.counting())
	live._give(false)
	_check(ring._state in ["corner", "done", "ceremony"], "Simular o resto volta ao canto")
	if ring._state == "ceremony":
		ring._skip()
	if ring._state == "corner":
		ring._resolve()
	_check(ring._state == "done" and home.league.cycle == 1 and home.league.journal.size() == 1, "A carreira recebe a luta")
	var saved: Dictionary = home.league.journal[0]
	UIManager.back()
	ring = _open(home, saved, "replay")
	ring._resolve()
	_check(ring._engine.result == saved.result, "A reprise dá o mesmo resultado")
	UIManager.back()
	await get_tree().process_frame

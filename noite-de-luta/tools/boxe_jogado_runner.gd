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
var _job := []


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


func _trigger(pad: Control, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = JOY_AXIS_TRIGGER_RIGHT
	ev.axis_value = value
	pad.handle(ev)


## Um cutman simples no controle: escolhe a ferramenta que mais falta, leva a mão até a ferida e aperta.
func _cutman(hands: Control) -> void:
	var c = hands.cut
	if hands._phase != "trabalha":
		return
	# Termina um serviço antes de ir ao próximo: soltar o cotonete no meio perde o que já fechou.
	if _job.is_empty() or _job[0] == "agua" or c.done(_job[0], _job[1]) >= 1.0:
		_job = ["agua", 0]
		var most := 0.0
		for tool: String in ["cotonete", "ferro", "vaselina"]:
			for i in 4:
				var w: float = c.weight(tool, i) * (1.0 - c.done(tool, i))
				if w > most and (tool != "vaselina" or c.bleeding(i) <= 0.06):
					most = w
					_job = [tool, i]
	var what: String = _job[0]
	var site: int = _job[1]
	while c.tool != what:
		_tap(hands, JOY_BUTTON_RIGHT_SHOULDER)
	if what == "agua":
		_stick(hands, 0.0)
		_trigger(hands, 0.7 if c.breathing() == "espera" else 0.0)
		return
	var way: Vector2 = c.spots[site] - hands._at
	var push := way.normalized() * clampf(way.length() * 4.0 + 0.2, 0.0, 1.0) if way.length() > 0.03 else Vector2.ZERO
	_stick(hands, push.x, -push.y)
	_trigger(hands, 0.7 if way.length() < 0.15 and (what != "ferro" or c.cold > 0.25) else 0.0)


func _tending(ring: Node) -> Control:
	return ring._hands if ring._hands != null else (ring._live._hands if ring._live != null else null)


## O minuto do canto. `works`: trata o atleta. `until`: segundos de trabalho antes de devolver.
func _minute(ring: Node, works: bool, until := 99.0) -> void:
	_job = []
	for i in int(40.0 / DT):
		var hands := _tending(ring)
		if hands == null or hands._phase == "trabalha" and hands._t >= until:
			return
		if works:
			_cutman(hands)
		_roll(ring, hands)


## Um instante do canto: a conta, o palco e a vista 3D que mostra o rosto.
func _roll(ring: Node, hands: Control) -> void:
	hands._process(DT)
	if hands._ring != null:
		hands._ring.stage._process(DT)
	elif is_instance_valid(ring._stage):
		ring._stage._process(DT)
	if hands.view != null and hands.working():
		hands.view._process(DT)


## O médico chamou: o robô segue a luz com o analógico, ou olha para o outro lado (`follows`). Devolve a resposta.
func _doctor(live: Control, follows := true) -> Dictionary:
	var exam: Control = live._exam
	for i in int(20.0 / DT):
		if exam.light != null and exam._phase == "luz":
			var at: Vector2 = exam.light.at / exam.FULL if follows else Vector2.ZERO
			_stick(live, at.x, -at.y)
		exam._process(DT)
		live.stage._process(DT)
		if live._exam != exam:
			break
	return exam.answer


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


## Entra no round e corta a entrada. Quem volta machucado passa antes pelo médico, que é devolvido em `examined`.
var examined := {}


func _bell(ring: Node) -> void:
	ring._fight_round()
	_check(ring._live != null and ring._state == "live", "Lutar abre o ringue")
	examined = {}
	if ring._live.examining():
		_check(ring._live.pad == null and ring._live._exam.mine, "O médico examina antes do gongo")
		examined = _doctor(ring._live)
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
	if part in ["", "exibicao"]:
		await _friendly(home)
	if part in ["", "carreira"]:
		await _career(home)
	if part in ["", "medico"]:
		# A parte da carreira fecha e reabre a tela do boxe.
		if not is_instance_valid(home) or home != UIManager.current():
			UIManager.push("boxing", {"path": path, "seed": 78})
			home = UIManager.current()
		await _medic(home)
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
	_check(ring._reports.size() == 1, "O mapa de danos conta o round")
	if not ring._engine.result.is_empty():
		_check(false, "A exibição acabou cedo demais para a prova")
		return
	_check(live.pad == null and _tending(ring) != null and live._foot == null, "O gongo leva ao canto, com o cuidado na mão")
	# Ninguém encosta: o minuto passa e sobram o próximo round e o painel.
	_minute(ring, false)
	_check(_tending(ring) == null and live._foot != null and live._foot.get_child_count() == 2, "Intervalo com o próximo round e o painel")
	_check(not ring._engine.record(2).has("care"), "Sem trabalho, vale o cuidado da equipe")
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
	# Quem só assistiu trata o atleta pelo painel: corte aberto, olho inchado, uma vez por intervalo.
	var hurt = ring._engine.boxer(0)
	_batter(hurt.wounds, 0.62, 0.45)
	hurt.mirror()
	ring._tend_here()
	var hands := _tending(ring)
	_check(hands != null and hands.cut.tool == "cotonete" and not hands._plan.visible, "O painel abre o canto com o cotonete, que é a urgência")
	_roll(ring, hands)
	_check(hands.view.corner_point(hands.cut.spots[0]).is_finite(), "A ferida tem lugar na tela")
	_check(hands.cut.spots[0].distance_to(Vector2(-0.36, 0.31)) < 0.02 and hands.cut.lumps[1].x > 0.0, "O cotonete vai ao corte e o ferro ao outro olho: %s, %s" % [hands.cut.spots[0], hands.cut.lumps[1]])
	_minute(ring, true)
	var care: Array = ring._engine.record(3).get("care", [])
	_check(_tending(ring) == null and ring._state == "corner" and care.size() == 11, "O trabalho volta para o painel")
	_check(not care.is_empty() and care[2] > 0.9 and maxf(care[0], care[1]) > 0.5, "Corte fechado e olho gelado: %s" % [care])
	# Do painel volta a lutar, e cai contado até dez.
	_bell(ring)
	_check(examined.get("answer", -1) in [0, 1], "O rosto machucado chama o médico, e quem segue a luz volta a lutar: %s" % [examined])
	live = ring._live
	e = live.e
	_check(e == ring._duel and e.round_no == 3, "O mesmo motor leva a luta inteira")
	_check(e.doctor.told(0) == (examined.get("answer") == 1), "O aviso do médico fica anotado para o próximo round")
	_check(ring._engine.boxer(0).flows[0] < 0.08 and ring._engine.boxer(0).swell < 0.75, "O round começa com o corte seco (%.2f) e menos inchaço (%.2f)" % [ring._engine.boxer(0).flows[0], ring._engine.boxer(0).swell])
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


## Um rosto castigado: o supercílio direito aberto e correndo, e o olho esquerdo fechando.
func _batter(w: RefCounted, deep: float, flow: float) -> void:
	w.strike("gancho", 0.9, 1.0, -1.0, false, 0.0, deep, -1, Vector2(0.36, 0.31))
	var n: int = w.chief(0)
	w.cut_now[n] = Vector4(w.cut_now[n].x, w.cut_now[n].y, flow, 4.0)
	w.swell[1] = Vector4(0.35, 0.62, 0.45, 0.1)
	w._lids()


## O médico nas duas horas dele: no meio do round, com o relógio parado, e antes do gongo, quando ele não deixa voltar.
func _medic(home: Node) -> void:
	var row := _exhibition(home, 2, 9, 6, 83)
	var ring = _open(home, row, "friendly")
	_bell(ring)
	var live = ring._live
	var e: FightEngine = live.e
	_run(ring, 12.0, func() -> bool: return e.t > 6.0 and e.pos == "solto")
	# Corte no supercílio jogando sangue no olho.
	var skin: RefCounted = e.hurt.skin[0]
	skin.strike("gancho", 0.9, 1.0, -1.0, false, 0.0, 0.70, -1, Vector2(0.36, 0.31))
	_check(_run(ring, 40.0, func() -> bool:
		if not live.examining():
			skin.eyes.x = 0.95
		return live.examining()), "Sangue no olho chama o médico no meio do round")
	if not live.examining():
		return
	var stamp := e.t
	_check(not live.pad.visible and live._exam.live, "O comando sai da mão enquanto ele olha")
	var first := _doctor(live)
	_check(first.get("answer", -1) != 2 and first.kind == "corte", "O corte deixa seguir: %s" % [first])
	_check(e.t == stamp and live.pad.visible and not e.examining(), "O relógio ficou parado e o comando voltou")
	_check(absf(e.direct_range - (-1.8)) < 0.4, "Os dois recomeçam de longe: %.2f" % e.direct_range)
	_check(_run(ring, 6.0, func() -> bool: return e.t > stamp + 3.0), "O round segue do mesmo ponto")
	# Gongo. O minuto passa sem cuidado e o rosto volta pior: quem não acompanha a luz fica no banco.
	_run(ring, 20.0, func() -> bool: return e.pos == "solto" and not e.boxe.counting())
	e.t = maxf(e.t, e.round_s - 1.0)
	_check(_run(ring, 12.0, func() -> bool: return not live.playing()), "O gongo fecha o round")
	_minute(ring, false)
	var hurt = ring._engine.boxer(0)
	hurt.wounds.swell[0] = Vector4(0.9, 1.0, 0.8, 0.2)
	hurt.wounds._lids()
	hurt.mirror()
	ring._play_on()
	_check(live.examining() and ring._engine.round_no == 1, "O olho fechado chama o médico antes do gongo")
	if not live.examining():
		return
	var last := _doctor(live, false)
	_check(last.get("answer", -1) == 2, "Sem ver a luz, ele para a luta: %s" % [last])
	var result: Dictionary = ring._engine.result
	_check(result.get("method") == "TKO" and bool(result.get("medical")) and int(result.winner) == 1 and int(result.round) == 1, "Interrupção médica na papeleta: %s" % [result])
	_check(live._foot != null and live._foot.get_child_count() == 1 and live.pad == null, "Ver o resultado à mão")
	_run(ring, 30.0, func() -> bool: return ring._state == "ceremony" or ring._state == "done")
	ring._skip()
	_check(ring._state == "done", "O veredito abre")
	# O arquivo guarda a parada: a mesma luta relida acaba do mesmo jeito.
	var copy: Dictionary = bytes_to_var(var_to_bytes(row))
	copy.played = bytes_to_var(var_to_bytes(ring._engine.played))
	UIManager.back()
	ring = _open(home, copy, "replay")
	ring._resolve()
	_check(ring._engine.result == result, "A reprise para no mesmo lugar: %s" % [ring._engine.result])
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
	# Trabalha um pouco e pede o plano: o que foi feito fica valendo.
	_minute(ring, true, 9.0)
	_check(_tending(ring) != null and _tending(ring).cut.worked, "O cutman trabalha no intervalo da carreira")
	_tap(_tending(ring), JOY_BUTTON_X)
	_check(ring._state == "corner" and ring._live == null, "Painel do canto depois do round")
	var care: Array = ring._engine.record(2).get("care", [])
	_check(care.size() == 11 and care.max() > 0.0, "O cuidado entra no registro da luta: %s" % [care])
	# Sai, recarrega do arquivo e encontra o mesmo round.
	UIManager.back()
	UIManager.back()
	UIManager.push("boxing", {"path": path})
	home = UIManager.current()
	_check(home.league.pending.has("played") and (home.league.pending.played as Array).size() == 2, "O round jogado e o cuidado foram para o arquivo")
	ring = _open(home, home.league.pending, "career")
	_check(ring._engine.round_no == 1, "A luta continua do segundo round")
	_check(str(ring._engine.record(2).get("care", [])) == str(care), "O cuidado recarregado é o mesmo")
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

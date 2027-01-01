extends SceneTree
## godot --headless --script res://tools/resposta_jogo_probe.gd
## O relógio do jogador pode mandar pressionar e soltar antes do próximo passo.
const GamePad := preload("res://scripts/ui/components/play_pad.gd")
const ActionPad := preload("res://scripts/ui/components/fight_pad.gd")
const DT := 1.0 / 30.0
var a: Fighter
var b: Fighter
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 6:
			printerr(label)


func _bout(side: int, seed_v := 81) -> FightEngine:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var e := FightEngine.new()
	e.setup(a, b, 1, false, r)
	e.begin_round()
	e.set_control(side)
	e.play_rules = true
	e.dist = 1
	e._pilot.distance = 1.0
	e._pilot._decide[1 - side] = 10.0
	for plan: Dictionary in e.plans:
		plan.jogo = 0
		plan.distancia = 1
	return e


func _key(pad: Control, key: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = down
	pad.handle(ev)


func _quick_taps() -> void:
	var kept := 0
	var total := 0
	for side in 2:
		for hz in [30, 60, 90, 120]:
			for key: Key in [KEY_SHIFT, KEY_C, KEY_Q]:
				var e := _bout(side)
				var pad: Control = ActionPad.new() if key == KEY_Q else GamePad.new()
				root.add_child(pad)
				pad.set_anchors_preset(Control.PRESET_TOP_LEFT)
				pad.size = Vector2(640,1080)
				pad.setup(e, true)
				_key(pad, key, true)
				_key(pad, key, false)
				for tick in int(hz / 30):
					e.direct_step(1.0 / hz, Vector2.ZERO, pad.take_action())
				var correct := e.direct_guard == ("guarda_baixa" if key == KEY_C else "guarda")
				kept += int(correct)
				total += 1
				_check(correct, "Perdeu toque curto de guarda")
				e.direct_step(DT, Vector2.ZERO, pad.take_action())
				_check(e.direct_guard.is_empty(), "Proteção presa depois de soltar")
				pad.free()
	print("Guarda entre quadros · %d/%d toques · 30/60/90/120 Hz" % [kept, total])


func _interrupt() -> void:
	var stopped := 0
	for side in 2:
		for key: Key in [KEY_SHIFT, KEY_C, KEY_Q]:
			var e := _bout(side)
			var pad: Control = ActionPad.new() if key == KEY_Q else GamePad.new()
			root.add_child(pad)
			pad.set_anchors_preset(Control.PRESET_TOP_LEFT)
			pad.size = Vector2(640,1080)
			pad.setup(e, true)
			e.direct_step(DT, Vector2.ZERO, "jab")
			e.direct_step(e.direct_ready() - 0.18, Vector2.ZERO)
			e.direct_step(DT, Vector2.ZERO, "direto")
			_check(e._pilot._queued == "direto", "Segundo golpe ausente")
			_key(pad, key, true)
			e.direct_step(0.30, Vector2.ZERO, pad.take_action())
			stopped += int(e.s[side].total.sig_att == 1)
			_check(e.s[side].total.sig_att == 1 and not e.direct_guard.is_empty(), "Golpe em espera furou a defesa")
			e.direct_step(0.30, Vector2.ZERO, "jab")
			_check(e.s[side].total.sig_att == 2, "O jab voluntário precisa sair mesmo com o botão de defesa mantido")
			pad.clear_input()
			pad.free()
	print("Defesa antes da saída · %d/6 cancelamentos da segunda mão" % stopped)


func _counter() -> void:
	var chances := 0
	var answered := 0
	for seed_v in 64:
		var side := seed_v % 2
		var e := _bout(side, seed_v + 2800)
		e._pilot._preparing = "jab"
		e._pilot._winds = 0.09
		e.direct_step(3.0 * DT, Vector2.ZERO, "guarda")
		if e.direct_opening("direto") == 0.0:
			continue
		chances += 1
		var wait := e.direct_ready()
		e.direct_step(DT, Vector2.ZERO, "direto")
		_check(e.s[side].total.sig_att == 0 and wait >= 0.25, "Golpe simultâneo no aparo")
		e.direct_step(0.48, Vector2.ZERO)
		answered += int(e.s[side].total.sig_att == 1)
		_check(e.s[side].total.sig_att == 1 and e.beats.back().get("k") == "direto", "Resposta ao aparo se perdeu")
	_check(chances >= 20 and answered == chances, "Amostra insuficiente")
	print("Diretos pedidos no primeiro passo após aparo · %d/%d" % [answered, chances])


func _rhythm() -> void:
	var measured := 0
	var early := 0
	var gain := 0.0
	for n in 80:
		var e := _bout(0, 6000 + n)
		e.direct_step(DT, Vector2.ZERO, "jab")
		if e.direct_chain("direto") <= 0.0:
			continue
		measured += 1
		var full := e.t + e.direct_ready()
		while e.direct_ready() > 0.30:
			e.direct_step(DT, Vector2.ZERO)
		e.direct_step(DT, Vector2.ZERO, "direto")
		for tick in 12:
			if e.s[0].total.sig_att == 2:
				early += 1
				gain += full - e.t
				_check(e.t >= 0.30 and e.t <= full + DT, "Intervalo da combinação fora da faixa")
				break
			e.direct_step(DT, Vector2.ZERO)
	_check(measured > 16 and early == measured, "Perdeu a segunda mão da série")
	print("Um-dois pedido a 267–300 ms do fim da recuperação · %d/%d · antecipação média %.0f ms" % [early, measured, 1000.0 * gain / maxi(1, early)])


func _release() -> void:
	for side in 2:
		var e := _bout(side)
		e.direct_step(0.01, Vector2.ZERO, "guarda")
		e.direct_release()
		e.direct_step(0.03, Vector2.ZERO)
		_check(e.direct_guard.is_empty(), "Guarda sobreviveu à pausa")
		e._pilot._preparing = "direto"
		e._pilot._winds = DT
		e.direct_step(DT, Vector2.DOWN, "esquiva")
		_check(e.s[1-side].total.sig_att == 1, "Esquiva atrasou o adversário")
		_check(e._pilot._step.path == Vector2.DOWN, "Esquiva ignorada no passo de contato")
		e.direct_step(0.90, Vector2.ZERO)
		_check(e.s[side].total.sig_att == 0 and e._pilot._queued.is_empty(), "Resposta sem ação do jogador")


func _device_taps() -> void:
	var kept := 0
	for side in 2:
		for touch in [false, true]:
			for key: String in ["r1", "r2"]:
				for hz in [30, 60, 90, 120]:
					var e := _bout(side)
					var pad := GamePad.new()
					root.add_child(pad)
					pad.set_anchors_preset(Control.PRESET_TOP_LEFT)
					pad.size = Vector2(1280, 720)
					pad.setup(e, true)
					if touch:
						pad._device = GamePad.Device.TOUCH
						pad._layout()
					for down: bool in [true, false]:
						if touch:
							var tap := InputEventScreenTouch.new()
							tap.position = pad.get_global_transform_with_canvas() * Vector2(pad._spots[key].at)
							tap.pressed = down
							pad.handle(tap)
						elif key == "r1":
							var button := InputEventJoypadButton.new()
							button.button_index = JOY_BUTTON_RIGHT_SHOULDER
							button.pressed = down
							pad.handle(button)
						else:
							var trigger := InputEventJoypadMotion.new()
							trigger.axis = JOY_AXIS_TRIGGER_RIGHT
							trigger.axis_value = 0.95 if down else 0.0
							pad.handle(trigger)
					for tick in int(hz / 30):
						e.direct_step(1.0 / hz, Vector2.ZERO, pad.take_action())
					var right := e.direct_guard == ("guarda" if key == "r1" else "guarda_baixa")
					_check(right, "Perdeu guarda %s, toque %s, %d Hz" % [key, touch, hz])
					kept += int(right)
					e.direct_step(DT, Vector2.ZERO, pad.take_action())
					_check(e.direct_guard.is_empty(), "Botão continuou pressionado")
					pad.free()
	print("Eventos de controle e tela sensível · %d/32 guardas curtas" % kept)


func _hints() -> void:
	var hints := AppSettings.pad_hints
	for side in 2:
		var e := _bout(side)
		var pad := GamePad.new()
		root.add_child(pad)
		pad.setup(e, true)
		e._pilot._offer(e, "contra", 0.27)
		e._pilot._shared = 0.27
		AppSettings.pad_hints = false
		pad.sync(e, "5:00", true, false, DT)
		_check(pad._links.is_empty(), "Dica desativada apareceu")
		AppSettings.pad_hints = true
		pad.sync(e, "5:00", true, false, DT)
		var back := "norte" if e.direct_stance() == 0 else "oeste"
		_check(pad._guide == back and pad._links[back].action == "direto", "Dica errou a mão do direto")
		_key(pad, KEY_SHIFT, true)
		_key(pad, KEY_C, true)
		pad.sync(e, "5:00", true, false, DT)
		_check(pad._links.is_empty(), "Dica de soco durante a finta")
		pad.clear_input()
		e.direct_step(DT, Vector2.ZERO, "direto")
		pad.sync(e, "5:00", true, false, DT)
		_check(e.direct_buffered() == "direto" and pad._links.is_empty(), "Pediu outra ação com uma na fila")
		pad.free()
		e = _bout(side)
		e.pos = "chao"
		e.top = 1 - side
		e.gpos = "meia"
		e._pilot._shared = 0.34
		e._pilot._grapple.give(e, side, "resposta")
		_check(e.direct_can_buffer("raspar") and not e.direct_can_buffer("ponte"), "Saída sem vantagem")
		e.direct_step(DT, Vector2.ZERO, "raspar")
		_check(e.direct_buffered() == "raspar", "Raspagem após defesa não entrou na fila")
		e.direct_step(0.40, Vector2.ZERO)
		_check(e.direct_buffered().is_empty() and e.direct_command == "raspar", "Raspagem não saiu")
	AppSettings.pad_hints = hints


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 810
	a = FighterGenerator.make(w, "M70", 72.0, 26, false, "BRA", "boxe")
	b = FighterGenerator.make(w, "M70", 72.0, 26, false, "NLD", "dutch_kb")
	_quick_taps()
	_interrupt()
	_counter()
	_rhythm()
	_release()
	_device_taps()
	_hints()
	print("Controle na troca · %d verificações · %d falhas" % [checks, failures])
	quit(int(failures > 0))

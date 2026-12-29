extends Node
## Joga pelos menus e dentro das provas só com eventos de controle, como um controle de verdade mandaria.
## Usa o aparelho 1 para provar que qualquer controle serve, não só o primeiro. Não grava o progresso.
const DEV := 1
var g: Node
var bad := 0


func _ready() -> void:
	Save.dry = true
	g = (load("res://scripts/core/game.gd") as Script).new()
	get_tree().root.add_child.call_deferred(g)
	Cast.stub = true
	await _wait(10)
	Save.d["controles"] = {}
	Ctl.defaults()
	g.t = 3.0
	await tap(JOY_BUTTON_A)
	ok("A abre o menu", g.state == "menu")
	ok("o jogo percebe o controle", Ctl.pad and Ctl.dev == DEV)
	await tap(JOY_BUTTON_DPAD_DOWN)
	ok("direcional anda no menu", g.sel == 1)
	await stick(JOY_AXIS_LEFT_Y, 1.0)
	ok("alavanca anda no menu", g.sel == 2)
	await stick(JOY_AXIS_LEFT_Y, 1.0)
	await tap(JOY_BUTTON_A)
	ok("abre as opções", g.state == "opcoes")
	await tap(JOY_BUTTON_DPAD_UP)   # Voltar
	await tap(JOY_BUTTON_DPAD_UP)   # Créditos
	await tap(JOY_BUTTON_DPAD_UP)   # Acessibilidade
	await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_A)
	ok("abre os controles", g.state == "controles")
	# troca a ação principal pelo gatilho direito
	g.pcol = 1
	await tap(JOY_BUTTON_A)
	ok("espera o botão novo", not Ctl.bind.is_empty())
	await stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	ok("gatilho vira ação principal", int(Ctl.pads["a"]) == Ctl.RT and Ctl.label("a") == "RT")
	ok("a troca fica guardada", int(Save.d["controles"].get("botoes", {}).get("a", -1)) == Ctl.RT)
	# segunda ação no mesmo gatilho: as duas trocam entre si
	await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_A)
	await stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	ok("ação repetida troca de lugar", int(Ctl.pads["b"]) == Ctl.RT and int(Ctl.pads["a"]) == JOY_BUTTON_B)
	Ctl.load_map({})
	# ninguém fica preso na troca: a de tecla sai com um botão do controle, a de botão desiste sozinha
	g.pcol = 0
	await tap(JOY_BUTTON_A)
	ok("espera a tecla nova", not Ctl.bind.is_empty())
	await tap(JOY_BUTTON_B)
	ok("botão do controle cancela a troca de tecla", Ctl.bind.is_empty() and g.state == "controles")
	g.pcol = 1
	await tap(JOY_BUTTON_A)
	Ctl.bind["t"] = Time.get_ticks_msec() - 7000
	await _wait(4)
	ok("a troca de botão desiste sozinha", Ctl.bind.is_empty() and int(Ctl.pads["b"]) == JOY_BUTTON_B)
	# Nintendo: quem confirma é o A da direita
	Ctl.icons = 3
	ok("Nintendo confirma no A", Ctl.label("ok") == "A" and Ctl.label("back") == "B" and Ctl.ok_btn() == JOY_BUTTON_B)
	Ctl.icons = 0
	for i in 3:
		Ctl.icons = i + 1
		ok("nome do botão, marca %d" % i, Ctl.label("a") == ["A", "cruz", "B"][i] and Ctl.label("start") == ["Menu", "Options", "+"][i])
	Ctl.icons = 0
	await tap(JOY_BUTTON_B)
	ok("B volta", g.state == "opcoes")
	await tap(JOY_BUTTON_B)
	ok("B volta ao menu", g.state == "menu")
	await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_A)
	ok("abre a prova livre", g.state == "lista")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	ok("ombro pula na lista", g.sel == 8)
	await stick(JOY_AXIS_TRIGGER_LEFT, 1.0)
	ok("gatilho pula de volta", g.sel == 0)
	# alavanca tremendo no limite não anda duas vezes
	axis(JOY_AXIS_LEFT_Y, 0.75)
	await _wait(2)
	for v: float in [0.52, 0.60, 0.50, 0.62]:
		axis(JOY_AXIS_LEFT_Y, v)
		await _wait(2)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	await _wait(3)
	ok("tremor no limite vale um passo", g.sel == 1)
	await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_A)
	await _until(func() -> bool: return g.state == "prova" and g.sport != null)
	ok("a prova começa", g.state == "prova")
	await tap(JOY_BUTTON_START)
	ok("Menu pausa", g.paused)
	await tap(JOY_BUTTON_A)
	ok("continua", not g.paused)
	ok("o botão do menu não começa a prova", g.sport.phase == "intro")
	await tap(JOY_BUTTON_START)
	await tap(JOY_BUTTON_START)
	ok("Menu também continua", not g.paused)
	g.sport.pt = 1.0
	await tap(JOY_BUTTON_A)
	ok("A começa a disputa", g.sport.phase == "play")
	# pausa no meio da disputa, segurando um botão: contagem para voltar e o botão continua valendo
	var press := _button(JOY_BUTTON_RIGHT_SHOULDER, true)
	Input.parse_input_event(press)
	await _wait(3)
	await tap(JOY_BUTTON_START)
	await tap(JOY_BUTTON_A)
	var t0: float = g.sport.t
	ok("conta antes de voltar", not g.paused and g.resume_t > 0.0)
	await _wait(3)
	ok("a prova espera a contagem", g.sport.t == t0)
	await _until(func() -> bool: return g.resume_t <= 0.0)
	ok("quem segurava continua segurando", Ctl.held("r") and not Ctl.held("a"))
	Input.parse_input_event(_button(JOY_BUTTON_RIGHT_SHOULDER, false))
	await _wait(3)
	g.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok("sair da janela pausa", g.paused)
	await tap(JOY_BUTTON_START)
	Input.joy_connection_changed.emit(DEV, false)
	await _wait(2)
	ok("desligar o controle pausa", g.paused)
	await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_A)
	ok("abre as opções na pausa", g.state == "opcoes" and g.in_pause)
	await tap(JOY_BUTTON_B)
	ok("volta para a pausa", g.state == "prova" and g.paused)
	await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_A)
	await _until(func() -> bool: return g.state == "lista")
	ok("sai da prova", g.state == "lista")
	# mira analógica: meia alavanca anda menos que alavanca cheia, e a zona morta segura o tremor
	var full := await aim_at(1.0)
	var half := await aim_at(0.5)
	ok("mira proporcional", full > 0.0 and half > 0.0 and half < full * 0.6)
	ok("zona morta", await aim_at(0.12) == 0.0)
	# nas provas de mira os gatilhos disparam e prendem o ar, e a tela mostra isso
	Ctl.aiming = true
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(3)
	ok("na mira, o gatilho direito dispara", Ctl.held("a") and Ctl.label("a") == "RT" and Ctl.label("b") == "LT")
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _wait(3)
	ok("soltar o gatilho solta o disparo", not Ctl.held("a"))
	Ctl.aiming = false
	# "Disputar de novo" na tela de resultado
	g.ev = Roster.event("100m")
	g.mode = "livre"
	g.results = Roster.simulate(g.ev, 5, "BRA")
	g.state = "resultado"
	g.t = 2.0
	await tap(JOY_BUTTON_X)
	await _until(func() -> bool: return g.state == "prova")
	ok("X disputa de novo", g.state == "prova" and str(g.ev["id"]) == "100m")
	print("controles: %s" % ("tudo certo" if bad == 0 else "%d FALHOU" % bad))
	get_tree().quit(1 if bad > 0 else 0)


func ok(what: String, v: bool) -> void:
	if not v:
		bad += 1
		print("FALHOU  ", what, "  [tela %s, item %d]" % [g.state, g.sel])


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _until(f: Callable) -> void:
	for i in 4000:
		await get_tree().process_frame
		if f.call():
			return


func tap(b: JoyButton) -> void:
	for on: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = DEV
		e.button_index = b
		e.pressed = on
		Input.parse_input_event(e)
		await _wait(3)


func _button(b: JoyButton, on: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = DEV
	e.button_index = b
	e.pressed = on
	return e


func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = DEV
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)


func stick(a: JoyAxis, v: float) -> void:
	axis(a, v)
	await _wait(3)
	axis(a, 0.0)
	await _wait(3)


func aim_at(v: float) -> float:
	axis(JOY_AXIS_RIGHT_X, v)
	await _wait(3)
	Ctl.poll(1.0 / 60.0)   # passo fixo, para comparar as medidas
	var r := Ctl.aim.x
	axis(JOY_AXIS_RIGHT_X, 0.0)
	await _wait(3)
	return r

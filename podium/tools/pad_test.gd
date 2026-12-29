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
	# controle ligado com o jogo já aberto: as telas passam a mostrar os botões dele antes de qualquer toque
	Ctl.pad = false
	Input.joy_connection_changed.emit(DEV, true)
	await _wait(2)
	ok("controle reconhecido ao ligar", Ctl.pad and Ctl.dev == DEV)
	Save.d["controles"] = {}
	Ctl.defaults()
	g.t = 3.0
	await tap(JOY_BUTTON_START)
	ok("Menu passa da abertura", g.state == "menu")
	g.state = "titulo"
	g.t = 3.0
	await tap(JOY_BUTTON_A)
	ok("A abre o menu", g.state == "menu")
	ok("o jogo percebe o controle", Ctl.pad and Ctl.dev == DEV)
	await tap(JOY_BUTTON_DPAD_DOWN)
	ok("direcional anda no menu", g.sel == 1)
	await stick(JOY_AXIS_LEFT_Y, 1.0)
	ok("alavanca anda no menu", g.sel == 2)
	await ate("atletas")
	await tap(JOY_BUTTON_A)
	ok("abre Meus atletas", g.state == "atletas")
	await tap(JOY_BUTTON_B)
	ok("volta para Meus atletas no menu", g.state == "menu" and g.sel == TelasInicio.lugar(g, "atletas"))
	await ate("recordes")
	await tap(JOY_BUTTON_A)
	ok("abre a carreira", g.state == "recordes")
	await tap(JOY_BUTTON_DPAD_RIGHT)
	ok("muda de aba na carreira", g.ctab == 1)
	await tap(JOY_BUTTON_B)
	ok("volta para Carreira no menu", g.state == "menu" and g.sel == TelasInicio.lugar(g, "recordes"))
	await ate("opcoes")
	await tap(JOY_BUTTON_A)
	ok("abre as opções", g.state == "opcoes")
	await tap(JOY_BUTTON_DPAD_UP)   # Voltar
	await tap(JOY_BUTTON_DPAD_UP)   # Restaurar padrão
	await tap(JOY_BUTTON_DPAD_UP)   # Créditos
	await tap(JOY_BUTTON_DPAD_UP)   # Acessibilidade
	await tap(JOY_BUTTON_DPAD_UP)   # Controles
	await tap(JOY_BUTTON_A)
	ok("abre os controles", g.state == "controles")
	# quem abre a troca de tecla do teclado com o controle consegue sair sem teclado
	g.pcol = 0
	await tap(JOY_BUTTON_A)
	ok("espera a tecla nova", not Ctl.bind.is_empty())
	await tap(JOY_BUTTON_B)
	ok("o controle cancela a troca de tecla", Ctl.bind.is_empty() and g.state == "controles")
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
	for i in 3:
		Ctl.icons = i + 1
		ok("nome do botão, marca %d" % i, Ctl.label("a") == ["A", "cruz", "B"][i] and Ctl.label("start") == ["Menu", "Options", "+"][i])
	Ctl.icons = 0
	await tap(JOY_BUTTON_B)
	ok("B volta", g.state == "opcoes")
	await tap(JOY_BUTTON_B)
	ok("B volta ao menu", g.state == "menu" and g.sel == TelasInicio.lugar(g, "opcoes"))
	await ate("livre")
	await tap(JOY_BUTTON_A)
	ok("abre a prova livre", g.state == "lista")
	g.sel = 0
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	ok("ombro pula uma tela da lista", g.sel == 8)
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	ok("ombro volta uma tela da lista", g.sel == 0)
	# Mesmo limiar em todas as curvas. O segundo valor fica abaixo do
	# limiar de entrada e acima do de retorno, então não há outro toque.
	var previous_curve := Ctl.curve
	var previous_dead := Ctl.dead
	Ctl.dead = 0.18
	for curve in Ctl.CURVES.size():
		Ctl.curve = curve
		g.sel = 0
		for v: float in [0.62, 0.55, 0.62, 0.55, 0.62]:
			axis(JOY_AXIS_LEFT_Y, v)
			await _wait(2)
		ok("tremor da alavanca não repete na curva %s" % Ctl.CURVES[curve], g.sel == 1)
		axis(JOY_AXIS_LEFT_Y, 0.0)
		await _wait(3)
	Ctl.curve = previous_curve
	Ctl.dead = previous_dead
	g.sel = 0
	await tap(JOY_BUTTON_A)
	ok("a escolha da prova abre a montagem", g.state == "partida")
	ok("a montagem abre com o foco no botão de entrar", g.sel == g.partida.linhas(g).size())
	await tap(JOY_BUTTON_DPAD_DOWN)
	ok("do botão, o direcional vai para a primeira opção", g.sel == 0)
	await tap(JOY_BUTTON_DPAD_RIGHT)
	ok("direcional troca de seleção", str(Save.d["opcoes"].get("pais_livre", "")) != "")
	await tap(JOY_BUTTON_X)
	await _until(func() -> bool: return g.state == "caminho" and g.t > 0.4 and g.fade <= 0.0 or g.state == "prova" and g.sport != null)
	if g.state == "caminho":
		await tap(JOY_BUTTON_A)
	await _until(func() -> bool: return g.state == "prova" and g.sport != null)
	ok("a prova começa", g.state == "prova")
	await tap(JOY_BUTTON_START)
	ok("Menu pausa", g.paused)
	press(JOY_BUTTON_A, true)
	await _wait(4)
	ok("continua", not g.paused)
	ok("o botão que fechou a pausa não vale na prova", not Ctl.held("a"))
	press(JOY_BUTTON_A, false)
	await _wait(3)
	press(JOY_BUTTON_X, true)
	await _wait(3)
	ok("depois de soltar, os botões voltam a valer", Ctl.held("x"))
	press(JOY_BUTTON_X, false)
	await _wait(3)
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
	# A cena sai antes da árvore para o áudio terminar de liberar as vozes.
	g.queue_free()
	await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	print("Menus e provas só com o controle: %d falhas" % bad)
	get_tree().quit(1 if bad > 0 else 0)


## Anda com o direcional até o item do menu, sem depender da ordem dele.
func ate(chave: String) -> void:
	for i in 12:
		if g.sel == TelasInicio.lugar(g, chave):
			return
		await tap(JOY_BUTTON_DPAD_DOWN if g.sel < TelasInicio.lugar(g, chave) else JOY_BUTTON_DPAD_UP)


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
		press(b, on)
		await _wait(3)


func press(b: JoyButton, on: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = DEV
	e.button_index = b
	e.pressed = on
	Input.parse_input_event(e)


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

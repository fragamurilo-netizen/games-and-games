extends Node
## Controles, ritmo e revanche em uma prova livre. Não grava progresso.
## godot --headless --path . -- --tool=revanche_test
var bad := 0
var g: Node


func check(ok: bool, msg: String) -> void:
	if not ok:
		print("FALHOU: ", msg)
		bad += 1


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Ctl.feed(e)


func button(b: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Ctl.feed(e)


func controls() -> void:
	Ctl.clear()
	key(KEY_SPACE)
	Ctl.poll()
	check(Ctl.hit("a") and Ctl.hit("ok"), "toque de teclado entre quadros")
	key(KEY_SPACE)
	Ctl.poll()
	check(Ctl.hit("a"), "toques rápidos em quadros seguidos")
	Ctl.poll()
	check(Ctl.up("a") and not Ctl.held("ok"), "toque não fica preso")
	Ctl.load_map({"botoes": {"a": JOY_BUTTON_Y, "y": JOY_BUTTON_A}})
	button(JOY_BUTTON_Y)
	Ctl.poll()
	check(Ctl.hit("a") and not Ctl.hit("y"), "toque remapeado")
	Ctl.defaults()
	var axis := InputEventJoypadMotion.new()
	axis.axis = JOY_AXIS_TRIGGER_LEFT
	axis.axis_value = 0.65
	Ctl.feed(axis)
	axis.axis_value = 0.0
	Ctl.feed(axis)
	Ctl.poll()
	check(Ctl.hit("l"), "toque curto no gatilho")
	Ctl.poll()
	check(Ctl.up("l"), "gatilho solto")
	button(JOY_BUTTON_X)
	Ctl.release()
	Ctl.poll()
	check(not Ctl.hit("retry"), "a pausa descarta o toque pendente")
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		Ctl.feed(click)
	Ctl.poll()
	check(Ctl.hit("a"), "clique entre quadros")
	Ctl.auto_run = true
	key(KEY_D)
	Ctl.poll()
	check(Ctl.sprint() and not Ctl.hit("r"), "correr sozinho não aperta o ombro")
	Ctl.auto_run = false
	Ctl.toggle = true
	button(JOY_BUTTON_LEFT_SHOULDER)
	button(JOY_BUTTON_RIGHT_SHOULDER)
	Ctl.poll()
	check(Ctl.held("l") and Ctl.held("r"), "toque com as duas mãos parado")
	Ctl.toggle = false
	Ctl.clear()


func rhythm() -> void:
	var grades := []
	var r := Rhythm.new(func(i: int) -> Dictionary: return {"b": float(i), "k": "left" if i % 2 == 0 else "right"},
		func(_n: Dictionary, _q: float, grade: String) -> void: grades.append(grade), 4.0)
	r.window = 0.28
	button(JOY_BUTTON_LEFT_SHOULDER)
	button(JOY_BUTTON_DPAD_LEFT)
	Ctl.poll()
	r.step(0.0)
	check(grades == ["perfeito"], "direcional e ombro julgam a mesma nota só uma vez")
	Ctl.poll()
	r.step(0.20)
	key(KEY_RIGHT)
	Ctl.poll()
	r.step(0.05)
	check(grades == ["perfeito", "perfeito"] and r.streak == 2, "julgamento no centro da janela")
	Ctl.clear()
	r.pos = 2.9
	r.step(0.0)
	r._press("right")
	check(grades.slice(-2) == ["perdeu", "perfeito"] and r.streak == 1, "recupera a batida sem perder duas notas")


func wait_event() -> bool:
	for i in 900:
		if g.state == "prova" and g.sport != null:
			return true
		await get_tree().process_frame
	check(false, "a prova não abriu")
	return false


func editor_key(code: Key) -> void:
	key(code)
	g._process(0.016)
	g._process(0.016)


func editor() -> void:
	Save.d["atletas"] = {}
	g._open("menu")
	g.sel = TelasInicio.lugar(g, "atletas")
	editor_key(KEY_ENTER)
	check(g.state == "atletas", "acesso ao editor")
	editor_key(KEY_Q)
	check(not g.editor.biography.is_empty(), "abre a história do atleta")
	g.editor.choose(0)
	check(g.editor.biography.is_empty(), "não carrega a história ao trocar de vaga")
	editor_key(KEY_DOWN)
	editor_key(KEY_ENTER)
	var ed: AthleteEditor = g.editor
	check(ed.editing and ed.slot() == "m1", "criação de atleta")
	editor_key(KEY_ENTER)
	check(ed.typing == "nome", "edição do nome")
	for c: String in "Óscar":
		var e := InputEventKey.new()
		e.pressed = true
		e.unicode = c.unicode_at(0)
		if c == "Ó":
			ed.buffer = ""
		g._input(e)
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	g._input(enter)
	g._process(0.016)
	check(ed.draft["nome"] == "Óscar" and ed.typing == "", "texto com acento")
	editor_key(KEY_C)
	check(ed.tab == 10, "abas na ordem dos assuntos")
	editor_key(KEY_C)
	check(ed.tab == AthleteEditor.MOVEMENT, "prévia da corrida entre pessoa e corpo")
	editor_key(KEY_C)
	# modelo de corpo e porte vêm antes: a altura é a terceira linha
	var modelo: Dictionary = ed.draft["spec"].duplicate(true)
	editor_key(KEY_RIGHT)
	check(ed.draft["spec"] != modelo, "modelo de corpo no editor")
	editor_key(KEY_Q)
	check(ed.draft["spec"] == modelo, "desfazer o modelo de corpo")
	editor_key(KEY_DOWN)
	editor_key(KEY_DOWN)
	var height := float(ed.draft["spec"]["altura"])
	editor_key(KEY_RIGHT)
	check(ed.tab == 1 and ed.draft["spec"]["altura"] > height, "altura no editor")
	editor_key(KEY_Q)
	check(ed.draft["spec"]["altura"] == height, "desfazer")
	ed.step_tab(AthleteEditor.PANELS.keys().find("Tatuagens"))
	editor_key(KEY_RIGHT)
	editor_key(KEY_RIGHT)
	var ink: Vector4i = Extras.pick(ed.kind, ed.draft)["tattoo"]
	check(ed.draft["spec"]["tatuagem"] == 1 and ed.zoom == 1 and is_equal_approx(ed.yaw, -1.26 if ink.x > 0 else 1.26), "tatuagem e orientação do braço")
	ed.step_tab(6)
	for i in ed.rows().size():
		var field: String = ed.rows()[i][1]
		if field not in ["esmalte", "piercing"]:
			continue
		ed.row = i
		ed.draft["spec"][field] = 0
		editor_key(KEY_RIGHT)
		check(ed.draft["spec"][field] == 1, "ajuste de " + field)
		check(ed.zoom == (1 if field == "esmalte" else 2), "aproximação de " + field)
	for kind: String in ["atletismo", "judogi", "boxe", "futebol", "praia"]:
		var sp: Dictionary = Kits.make(kind, ed.draft)[0]
		check(sp.get("stud_allowed") == (kind == "atletismo"), "piercing compatível com a prova de " + kind)
	ed.step_tab(4)
	var cut := str(ed.draft["spec"]["cabelo"])
	button(JOY_BUTTON_DPAD_RIGHT)
	g._process(0.016)
	g._process(0.016)
	check(ed.draft["spec"]["cabelo"] != cut, "corte pelo controle")
	button(JOY_BUTTON_X)
	g._process(0.016)
	g._process(0.016)
	check(PlayerLooks.active("m") == "m1" and not ed.editing, "salvar e usar")
	# O arquivo em disco traz os números como ponto flutuante.
	Save.d["atletas"] = JSON.parse_string(JSON.stringify(Save.d["atletas"]))
	editor_key(KEY_ENTER)
	check(ed.draft["nome"] == "Óscar", "reabrir ficha")
	check(ed.draft["spec"]["tatuagem"] == 1, "tatuagem persiste no arquivo")
	check(ed.draft["spec"]["esmalte"] == 1 and ed.draft["spec"]["piercing"] == 1, "esmalte e piercing persistem no arquivo")
	editor_key(KEY_C)
	editor_key(KEY_LEFT)
	editor_key(KEY_ESCAPE)
	check(ed.confirm, "pergunta antes de descartar")
	editor_key(KEY_ENTER)
	check(is_equal_approx(ed.draft["spec"]["altura"],height), "descartar rascunho")
	editor_key(KEY_E)
	check(PlayerLooks.active("m") == "" and PlayerLooks.read("m1")["nome"] == "Óscar", "retirar titular mantém ficha")
	editor_key(KEY_E)
	var other := Roster.person(Roster.event("100m_f"), "JPN", 17)
	var original := other.duplicate(true)
	PlayerLooks.apply_to(other)
	check(other == original, "titular de outra categoria")
	editor_key(KEY_ESCAPE)
	check(g.state == "menu" and g.sel == TelasInicio.lugar(g, "atletas"), "voltar ao menu")
	Ctl.clear()


func rematch() -> void:
	g = (load("res://scripts/core/game.gd") as Script).new()
	get_tree().root.add_child.call_deferred(g)
	for i in 5:
		await get_tree().process_frame
	editor()
	Save.d["opcoes"]["percurso"] = 1      # aqui a prova abre direto na final; o caminho tem teste próprio
	g.open_event(Roster.event("100m"), "livre")
	var base := Roster.make(g.ev, g._country, g._draw_seed, {}, g.partida.rival(g))
	check(g.people[0]["nome"] == "Óscar" and g.people[0]["forca"] == base[0]["forca"], "titular na prova")
	check(g.people[0]["semente"] == base[0]["semente"] and g.people.slice(1) == base.slice(1), "preserva o sorteio")
	if not await wait_event():
		return
	for ev: Dictionary in DB.sports:
		for plan: float in [-1.0, 0.0, 1.0]:
			check(TelasProvas.choice(ev, plan).size() == 2, "plano de " + str(ev["id"]))
	g.sport.cine.cala = true
	g.sport.cine.estado = ""
	g.fade = 0.0
	g._process(0.02)
	key(KEY_DOWN)
	g._process(0.02)
	check(g.sport.game_plan == 1.0 and g.sport.phase == "intro", "troca de plano antes da prova")
	g.sport.pt = 1.2
	g.hud.clickables = [[Rect2(0, 0, 50, 50), "plan_left"]]
	g._mouse = Vector2(12, 15)
	g._clicked = true
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Ctl.feed(click)
	click.pressed = false
	Ctl.feed(click)
	g._process(0.02)
	check(g.sport.game_plan == 0.0 and g.sport.phase == "intro", "clique na seta não começa a prova")
	key(KEY_DOWN)
	g._process(0.02)
	var draw: Array = g.people.map(func(p: Dictionary) -> int: return p["semente"])
	var replay_seed: int = g.sport.rng.seed
	var old: int = g.sport.get_instance_id()
	g.sport.gun = 1.80
	g.sport._split(9.90, 10.10, 0.02)
	check(g.sport.attempt_splits.size() == 1 and is_equal_approx(g.sport.attempt_splits[0], 1.79), "parcial entre quadros")
	var row := {"p": g.people[0], "txt": "DQ", "valor": 5000.0}
	check(not Save.record(g.ev, row), "desclassificação não vira recorde")
	g._on_finished([{"p": g.people[1], "txt": "9,88", "valor": 9.88}, {"p": g.people[0], "txt": "9,94", "valor": 9.94}])
	g.t = 1.0
	g.fade = 0.0
	editor_key(KEY_TAB)
	check(g.report_page == 0 and not g.sport.report.individual(g.sport, g.results).is_empty(), "estatísticas do resultado")
	# A lista precisa caber também no tamanho de texto ampliado.
	var rows := []
	for i in 42:
		rows.append(["Indicador",str(i),str(i+1)])
	g.sport.report.games = [{"rows":rows},{"rows":rows.slice(0,3)}]
	editor_key(KEY_DOWN)
	check(g.report_sheet == 1 and g.report_page == 0, "avança na mesma partida")
	editor_key(KEY_RIGHT)
	check(g.report_sheet == 0 and g.report_page == 1, "trocar de partida volta ao início")
	editor_key(KEY_UP)
	check(g.report_sheet == 0, "lista curta tem uma página")
	g.sport.report.games.clear()
	editor_key(KEY_ESCAPE)
	check(g.report_page == -1, "voltar das estatísticas")
	editor_key(KEY_Q)
	check(g.interview.active, "abre a entrevista")
	editor_key(KEY_DOWN)
	editor_key(KEY_ENTER)
	check(g.interview.answered and g.interview.selected == 1, "escolhe a segunda resposta")
	editor_key(KEY_ESCAPE)
	check(not g.interview.active and g.state == "resultado", "entrevista volta ao resultado")
	var lens := TvCam.new()
	add_child(lens)
	var start := {"t": 0.0, "at": Vector3.ZERO, "eye": Vector3.BACK, "z": 32.0, "live": Transform3D.IDENTITY, "lens": 45.0, "cut": 0}
	var end := start.duplicate()
	end["t"] = 1.0
	end["live"] = Transform3D(Basis.IDENTITY, Vector3.RIGHT * 2.0)
	var clip := {"f": [start, end]}
	Replay.original(clip, 0.5, lens)
	check(lens.position.is_equal_approx(Vector3.RIGHT), "a câmera acompanha o movimento da tomada")
	end["cut"] = 1
	Replay.original(clip, 0.5, lens)
	check(lens.position.is_zero_approx(), "o replay preserva cortes secos")
	lens.free()
	key(KEY_R)
	g._process(0.016)
	if not await wait_event():
		return
	check(g.people[0]["nome"] == "Óscar", "titular na revanche")
	check(g.sport.game_plan == 1.0, "a revanche lembra o plano")
	g._compare_plan({"txt": "10,10", "valor": 10.10}, 3)
	check(g.plan_bests.get(1, {}).get("txt") == "9,94", "melhor tempo por plano na série")
	check(g.sport.get_instance_id() != old and g.attempt == 2, "a revanche reinicia a prova")
	check(g.sport.attempt_splits.is_empty() and g.sport.previous_splits == PackedFloat32Array([1.79]), "parcial anterior disponível")
	check(g.previous == "2º lugar  ·  9,94", "a revanche guarda o resultado")
	check(g.sport.rng.seed == replay_seed and draw == g.people.map(func(p: Dictionary) -> int: return p["semente"]), "mesmos atletas e sorteio")
	button(JOY_BUTTON_X)
	g._joy(Ctl.dev, false)
	Ctl.poll()
	check(g.paused and not Ctl.hit("retry"), "desconexão pausa e descarta o toque")
	g.paused = false
	g.mode = "jogos"
	g.state = "resultado"
	g.t = 1.0
	g.fade = 0.0
	button(JOY_BUTTON_X)
	g._process(0.016)
	check(g.attempt == 2 and g.fade == 0.0, "campanha sem revanche")
	formats()
	g._clear_scene()
	g.queue_free()
	await get_tree().process_frame
	# Dê ao servidor de áudio tempo de liberar as últimas vozes do menu.
	await get_tree().create_timer(0.25).timeout


func formats() -> void:
	Ctl.clear()
	Ctl.defaults()
	g.mode = "livre"
	g.state = "lista"
	key(KEY_TAB)
	g._process(0.016)
	check(g.training() and g.difficulty() == 0 and g.pace() <= 0.75, "atalho do treino")
	g.state = "prova"
	g.sport.cine.cala = true
	g.sport.start_play()
	g.sport.cine.estado = "replay"
	check(not g.guide_available(), "não interrompe a TV com o guia")
	g.sport.cine.estado = ""
	var t: float = g.sport.t
	check(not g.live_plan(), "largada não muda durante os 100 m")
	var sprint_event: Dictionary = g.ev
	g.ev = Roster.event("basq_m")
	g.paused = true
	button(JOY_BUTTON_DPAD_LEFT)
	g._process(0.02)
	check(g.paused and g.sport.game_plan == 0.0 and g.sport.t == t, "ajuste de tática sem sair da pausa")
	g._compare_plan({"txt": "2 a 1", "valor": 2}, 1)
	check(not g.plan_bests.has(0), "troca no meio do jogo não atribui o resultado a um único plano")
	g.paused = false
	g.ev = sprint_event
	g._process(0.0)
	button(JOY_BUTTON_BACK)
	g._process(0.02)
	check(g.lesson == 0 and g.sport.t == t, "abre o guia e congela a prova")
	g._process(0.02)
	button(JOY_BUTTON_DPAD_RIGHT)
	g._process(0.02)
	check(g.lesson == 1 and g.sport.t == t, "próxima dica sem avançar o relógio")
	key(KEY_ENTER)
	g._process(0.02)
	check(g.lesson == -1 and not Ctl.hit("a"), "retoma sem passar o clique para a prova")
	g.paused = true
	g.psel = 4
	g._process(0.02)
	key(KEY_ENTER)
	g._process(0.02)
	check(not g.paused and g.lesson == 0, "guia também disponível na pausa")
	g._process(0.02)
	key(KEY_ESCAPE)
	g._process(0.02)
	check(not g.paused and g.lesson == -1, "fecha o guia e volta a jogar")
	var medal := {"p": g.people[0], "txt": "9,75", "valor": 9.75}
	var id: String = g.ev["id"]
	Save.d["total"][id] = 5
	Save.d["recordes"].erase(id)
	Save.d["elite"].erase(id)
	g._on_finished([medal])
	check(not Save.d["recordes"].has(id) and Save.d["total"][id] == 5, "treino separado dos recordes")
	g.state = "lista"
	Ctl.clear()
	button(JOY_BUTTON_BACK)
	g._process(0.016)
	check(g.elite() and g.difficulty() == 2, "controle seleciona Elite")
	g._on_finished([{"p": g.people[0], "txt": "DQ", "valor": 5000.0}])
	check(not Save.d["elite"].has(id) and Save.d["total"][id] == 5, "desclassificação não rende ouro")
	g._on_finished([medal])
	check(g.new_gold and Save.d["elite"].has(id), "ouro da Elite")
	g._on_finished([medal])
	check(not g.new_gold, "ouro da mesma prova só entra uma vez")
	g.mode = "jogos"
	check(not g.elite() and not g.training() and g.difficulty() == int(Save.opt("dif")), "a campanha usa as opções originais")
	var a: Athlete = g.sport.athlete_of(0)
	a.play("parado")
	a.held[0] = false
	a.held[1] = false
	a.look = Vector3(1, 2, 3)
	var original: Dictionary = a.info.duplicate()
	var first := ["quadril", "pulinhos", "aceno", "soltar", "foco", "aceno", "quadril", "ceu"]
	for i in Person.TRACOS.size():
		a.info["traco"] = Person.TRACOS[i]
		g.sport.portrait.frame(a, 0.016)
		check(not a._emo_seq.is_empty() and a._emo_seq[0][0] == first[i], "ritual " + str(Person.TRACOS[i]))
		check(not Person.quote(a.info, 1).is_empty(), "resposta do atleta")
		for j in 42:
			g.sport.portrait.frame(a, 1.0 / 30.0)
			a.advance(1.0 / 30.0)
		check(a.pose.q[4].is_finite() and a.portrait_look != null, "retrato em movimento")
		g.sport.portrait.stop()
		check(a.portrait_look == null and a.look == Vector3(1, 2, 3), "restaura alvo do esporte")
	a.info = original
	stride(a)


## Verifica as articulações na própria malha do atleta, sem depender de imagens.
func stride(a: Athlete) -> void:
	a.emote_stop()
	a.ik.clear()
	a.play("corrida", {"blend": 0.0})
	a.clip_t = 0.77 * Clips.length("corrida")
	Clips.sample("corrida", a.clip_t, a.pose, false)
	var arm := Athlete.Bn.BRACO_D
	var before := a.pose.q[arm]
	a.held[1] = true
	a.manner.sprint(a, 9.2)
	check(before.is_equal_approx(a.pose.q[arm]), "braço que segura o bastão permanece livre para a técnica")
	a.held[1] = false
	a.manner.sprint(a, 9.2)
	var f := a.fk(a.pose.hip * a.hip_h, a.pose.q[0])
	var p: PackedVector3Array = f["P"]
	var wrist := p[arm + 2] - p[arm]
	check(wrist.z > 0.20 and wrist.y > -0.22, "a mão sobe junto com o joelho oposto")
	a.mode = 3
	a._adt = 1.0 / 60.0
	a._lk_on[0] = true
	var leg := Athlete.Bn.COXA_E
	for reach: float in [0.92, 0.78, 0.93]:
		var target := p[leg] + Vector3.DOWN * (float(a.body["L"]["leg"]) * reach)
		a._nudge(leg, target, f["Q"], p)
		check(p[leg + 2].distance_to(target) <= 0.0042, "apoio do pé na troca de direção")
		check(a.pose.q[leg + 1].is_finite(), "joelho com rotação válida")


func plans() -> void:
	var jump := preload("res://scripts/sports/field_jump.gd").new()
	var dive := preload("res://scripts/sports/air.gd").new()
	var flight := preload("res://scripts/sports/air.gd").Fly.new()
	flight.tuck = 1.0
	flight.ws = 300.0
	flight.target = 0.0
	flight.air_t = flight.T - 0.05
	var prev := -1.0
	for plan: float in [-1.0, 0.0, 1.0]:
		jump.game_plan = plan
		jump.q = 1.0
		check(signf(jump._extra_energy()) == plan, "transferência da corrida para o salto")
		jump.q = 0.4
		check(signf(jump._extra_energy()) == -plan, "passada longa exige ritmo")
		flight.timing = plan
		var projected := dive._fly_proj(flight)
		check(projected > prev and projected <= flight.ws * flight.K * 0.05, "giro limitado ao tempo restante")
		prev = projected
	flight.air_t = flight.T
	check(is_zero_approx(dive._fly_proj(flight)), "sem giro extra depois do pouso")
	dive.free()
	jump.free()


func _ready() -> void:
	Save.dry = true
	Cast.stub = true
	controls()
	rhythm()
	plans()
	await rematch()
	print("revanche e controles: ", "tudo certo" if bad == 0 else "%d falhas" % bad)
	get_tree().quit(0 if bad == 0 else 1)

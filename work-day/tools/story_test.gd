extends Node
## Godot --headless -- --tool=story_test
## --logic-only verifica só o grafo e a simulação sem construir o cenário 3D.
const Arc := preload("res://scripts/story/story_arc.gd")
const Stage := preload("res://scripts/story/meeting_stage.gd")
var failed := 0
var checks := 0
var paths := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		if not _graph(cid):
			get_tree().quit(1)
			return
		if not "--logic-only" in OS.get_cmdline_user_args():
			await _stage(cid)
	print("HISTÓRIAS | percursos ", paths, " | testes ", checks, " | falhas ", failed)
	get_tree().quit(1 if failed else 0)


func _snapshot(sim: OfficeSim) -> Array:
	var result := [sim.money, sim.reputacao, sim.estilo, sim.projects, sim.report, sim.boss, sim.reserved]
	for e in sim.staff:
		result.append([e.estado, e.memoria, e.pos, e.relacoes])
	return result.duplicate(true)


func _graph(cid: String) -> bool:
	var ends := {}
	var reached := [{}, {}, {}]
	var start := checks
	for route in 8:
		var sim := OfficeSim.new()
		sim.setup(cid, "m" if route % 2 else "f", 27)
		var arc := Arc.new()
		arc.setup(sim)
		check(arc.book.chapters.size() == 3, "três capítulos de " + cid)
		var path := ""
		for i in 3:
			if i:
				check(not arc.available(), "uma decisão por dia")
				sim.day += 1
			check(arc.available(), "destino alcançável")
			var chapter: Dictionary = arc.book.chapters[i]
			check(chapter.choices.size() == 2 and not chapter.lines.is_empty(), "cena tem fala e duas saídas")
			if i:
				check(chapter.echo.has(path), "retorno " + path)
				reached[i][path] = true
			var cast := arc.scene_cast(i)
			check(cast.a.id != cast.b.id, "papéis distintos")
			var intro := arc.script_for(i, cast)
			var pick := (route >> (2-i)) & 1
			var had := sim.money
			sim.money = 0.0
			check(arc.can_choose(i, 0) or arc.can_choose(i, 1), "sem beco sem saída com caixa zerado")
			sim.money = had
			var snapshot := _snapshot(sim)
			check(arc.choose(i, pick, cast), "escolha " + cid + path)
			check(snapshot != _snapshot(sim), "efeito na simulação")
			for role: String in ["a", "b"]:
				var e: Employee = sim.by_id[cast[role].id]
				check(e.memoria[0].texto.contains(chapter.choices[pick].memory), "memória " + role)
			var next := _snapshot(sim)
			check(not arc.choose(i, pick, cast), "não confirma duas vezes")
			var replay := arc.script_for(i, cast)
			check(replay == intro + arc.resolution(i, pick), "reprise mantém as falas")
			for line: Array in replay:
				check(line.size() == 4 and cast.has(line[0]) and line[1] in OfficeInteractionVisual.EVENT_CUES and line[1] in Stage.MOODS, "ator, gesto e expressão")
				check(line[2] in ["insert","pair",line[0]] and not str(line[3]).is_empty(), "enquadramento e texto")
			var saved: Dictionary = JSON.parse_string(JSON.stringify(arc.to_save()))
			arc = Arc.new()
			arc.setup(sim)
			arc.from_save(saved)
			check(arc.history.size() == i + 1 and sim.get_meta(&"story_last").pick == pick, "histórico restaurado")
			check(arc.script_for(i, arc.scene_cast(i)) == replay and next == _snapshot(sim), "reprise sem custo nem prêmio")
			path += str(pick)
		check(not arc.available() and arc.book.endings.has(path), "saída terminal " + path)
		ends[path] = true
		for i in [1, 2]:
			check(arc.book.chapters[i].echo.size() == (1 << i), "nenhum retorno órfão")
		check(arc.book.endings.size() == 8, "sem finais órfãos")
		paths += 1
	check(ends.size() == 8 and reached[1].size() == 2 and reached[2].size() == 4, "todos os ramos " + cid)
	_handoff(cid)
	return checks > start and failed == 0


func _handoff(cid: String) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid, "f", 52)
	var arc := Arc.new()
	arc.setup(sim)
	var cast := arc.scene_cast(0)
	check(arc.choose(0, 1, cast), "começar capítulo antes da saída")
	sim.by_id[cast.a.id].status = "demitido"
	sim.day += 1
	var next := arc.scene_cast(1)
	check(next.a.id != cast.a.id and next.b.id == cast.b.id, "substituir só quem saiu")
	check(arc.script_for(1, next)[0][3] == arc.book.handoff, "apresentar substituição")
	check(arc.scene_cast(0) == cast, "elenco da reprise preservado")
	check(not arc.choose(1, 0, cast) and arc.choose(1, 0, next), "efeitos apenas no elenco atual")


func _key(code: Key) -> void:
	var press := InputEventKey.new()
	press.keycode = code
	press.pressed = true
	get_viewport().push_input(press)
	var release := InputEventKey.new()
	release.keycode = code
	get_viewport().push_input(release)


func _stage(cid: String) -> void:
	var g: Node = load("res://scripts/game.gd").new()
	add_child(g)
	g.set_process(false)
	g._start(cid)
	g.hud.set_speed(0)
	var story: Node = g.story
	var pair: Dictionary = story.arc.actors()
	var actors: Array = [g.boss_w, g.workers[pair.a.id], g.workers[pair.b.id]]
	var until := Time.get_ticks_msec() + 90000
	while not actors.all(func(w: Worker) -> bool: return w.ready_body()):
		for w: Worker in actors:
			w.tick(0.0, 0.0)
		if Time.get_ticks_msec() > until:
			check(false, "corpos prontos")
			g.queue_free()
			return
		await get_tree().create_timer(0.01).timeout
	story.step(0.01, false)
	check(story.ticket.visible and not story.active, "história opcional desde o início")
	story._muted = true
	story.step(0.01, false)
	check(not story._invite.visible and story._archive.visible, "ocultar convite sem perder arquivo")
	_key(KEY_H)
	check(story.active and not g.hud.visible, "arquivo aberto por H")
	_key(KEY_ESCAPE)
	check(not story.active and g.hud.visible and g.speed == 0, "Esc fecha arquivo e mantém pausa")
	story._muted = false
	g.sim.boss.task = {"sentar": true}
	story.play(0)
	check(not story.active, "não sobrepõe tarefa do chefe")
	g.sim.boss.task = {}
	var snapshot := _snapshot(g.sim)
	var camera: Camera3D = g.rig.cam
	story.play(0)
	check(story.active and story.stage.camera.current, "troca de câmera")
	var anim: HumanAnimator = story.stage.cast.a.anim
	var head := anim.sk.get_bone_pose_rotation(HumanBuilder.CABECA)
	for step in 30:
		g._process(1.0 / 60)
	check(not head.is_equal_approx(anim.sk.get_bone_pose_rotation(HumanBuilder.CABECA)), "esqueleto se move")
	_key(KEY_SPACE)
	check(story._page == 1 and g.speed == 0, "espaço avança sem retomar tempo")
	story._skip.pressed.emit()
	check(story.deciding, "pular vai à decisão")
	_key(KEY_ESCAPE)
	check(camera.current and g.hud.visible and not story.active and g.speed == 0, "câmera, HUD e pausa restaurados")
	check(snapshot == _snapshot(g.sim), "adiar não altera a partida")
	g.hud.set_speed(3)
	for i in 3:
		if i:
			g.sim.next_day()
		story.play(i)
		for j in 28:
			if story.deciding:
				break
			story.advance()
		check(story.deciding and story._buttons.get_child_count() == 2, "escolha na cena")
		if i == 0:
			_key(KEY_1)
		elif i == 1:
			_key(KEY_2)
		else:
			story._buttons.get_child(0).pressed.emit()
		check(not story.deciding and story.arc.history.size() == i + 1, "botão do capítulo")
		story.close()
		snapshot = _snapshot(g.sim)
		story.play(i)
		check(story.replay, "rever capítulo")
		for j in 28:
			if not story.active:
				break
			story.advance()
		check(not story.active and camera.current and g.speed == 8, "reprise conclui e retoma velocidade")
		check(snapshot == _snapshot(g.sim), "reprise 3D sem efeito duplicado")
	g.queue_free()
	await get_tree().process_frame
	print("Palco ", cid, " | falhas ", failed)

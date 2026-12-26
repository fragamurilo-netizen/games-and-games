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
	var reached := [{}, {}, {}, {}, {}]
	var followups := {}
	var situations := [{}, {}]
	var start := checks
	for route in 32:
		var sim := OfficeSim.new()
		sim.setup(cid, "m" if route % 2 else "f", 27)
		var arc := Arc.new()
		arc.setup(sim)
		check(arc.book.chapters.size() == 5, "cinco capítulos de " + cid)
		var path := ""
		for i in 5:
			if i:
				check(not arc.available(), "uma decisão por dia")
				sim.day += 1
			check(arc.available(), "destino alcançável")
			var chapter: Dictionary = arc.book.chapters[i]
			check(chapter.choices.size() == 2 and not chapter.lines.is_empty(), "cena tem fala e duas saídas")
			if i:
				var echo_key := path.substr(int(chapter.get("echo_from", 0)))
				check(chapter.echo.has(echo_key), "retorno " + path)
				reached[i][echo_key] = true
			var cast := arc.scene_cast(i)
			if i == 3:
				sim.projects[0].prazo_dia = sim.day if route % 3 == 1 else sim.day + 2
				if route % 3 == 2:
					sim.report.entregues.append("Projeto entregue")
			if i == 4:
				for roles: Array in [["a","b"],["b","a"]]:
					var employee: Employee = sim.by_id[cast[roles[0]].id]
					employee.estado.estresse = 30
					employee.relacoes[cast[roles[1]].id] = {"amizade": [0.0, -50.0, 65.0][route % 3], "atracao": 0}
			if i >= 3 and route % 3 != 0:
				var place := str(chapter.visits.keys()[route % 3 - 1])
				sim.set_meta("street_visit_" + place, sim.day)
			check(cast.a.id != cast.b.id, "papéis distintos")
			var intro := arc.script_for(i, cast)
			var pick := (route >> (4-i)) & 1
			var had := sim.money
			sim.money = 0.0
			check(arc.can_choose(i, 0) or arc.can_choose(i, 1), "sem beco sem saída com caixa zerado")
			sim.money = had
			var snapshot := _snapshot(sim)
			check(arc.choose(i, pick, cast), "escolha " + cid + path)
			check(snapshot != _snapshot(sim), "efeito na simulação")
			if i >= 3:
				var note: Dictionary = arc.history.back().context
				situations[i - 3][note.key] = true
				check((note.visit == "") == (route % 3 == 0), "visita ao bairro altera roteiro")
				if note.visit != "":
					check(intro.has(chapter.visits[note.visit].line), "pista do térreo " + str(note.visit))
				if note.key == "deadline":
					check(intro.back()[3].contains(note.client), "cita o cliente da entrega")
			if i == 2:
				ends[path + str(pick)] = true
				check(arc.resolution(i, pick).back() == arc.book.endings[path + str(pick)], "final da trilogia preservado")
			for role: String in ["a", "b"]:
				var e: Employee = sim.by_id[cast[role].id]
				check(e.memoria[0].texto.contains(chapter.choices[pick].memory), "memória " + role)
			var next := _snapshot(sim)
			check(not arc.choose(i, pick, cast), "não confirma duas vezes")
			var replay := arc.script_for(i, cast)
			check(replay == intro + arc.resolution(i, pick), "reprise mantém as falas")
			for line: Array in replay:
				check(line.size() == 4 and cast.has(line[0]) and line[1] in OfficeInteractionVisual.EVENT_CUES and line[1] in Stage.MOODS, "ator, gesto e expressão")
				check(line[2] in ["insert","map","reaction","pair",line[0]] and not str(line[3]).is_empty(), "enquadramento e texto")
			var saved: Dictionary = JSON.parse_string(JSON.stringify(arc.to_save()))
			if i == 2:
				saved.erase("visits") # formato das campanhas com apenas a trilogia
			arc = Arc.new()
			arc.setup(sim)
			arc.from_save(saved)
			check(arc.history.size() == i + 1 and sim.get_meta(&"story_last").pick == pick, "histórico restaurado")
			check(arc.script_for(i, arc.scene_cast(i)) == replay and next == _snapshot(sim), "reprise sem custo nem prêmio")
			path += str(pick)
		var final_key := path.substr(3)
		followups[final_key] = true
		check(not arc.available() and arc.book.chapters[4].endings.has(final_key), "saída terminal " + path)
		check(arc.resolution(4, int(path.right(1))).back() == arc.book.chapters[4].endings[final_key], "epílogo " + path)
		for i in [1, 2, 3, 4]:
			var chapter: Dictionary = arc.book.chapters[i]
			check(chapter.echo.size() == (1 << (i - int(chapter.get("echo_from", 0)))), "nenhum retorno órfão")
		check(arc.book.endings.size() == 8 and arc.book.chapters[4].endings.size() == 4, "sem finais órfãos")
		paths += 1
	check(ends.size() == 8 and reached[1].size() == 2 and reached[2].size() == 4, "todos os ramos " + cid)
	check(reached[3].size() == 8 and reached[4].size() == 4 and followups.size() == 4, "todos os desfechos " + cid)
	check(situations[0].size() == 3 and situations[1].size() == 3, "todos os retornos da simulação")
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
	sim.day += 1
	sim.by_id[next.a.id].status = "hospital"
	sim.by_id[next.b.id].mente.casualty = "critical"
	var fresh := arc.scene_cast(2)
	check(fresh.a.id != next.a.id and fresh.b.id != next.b.id, "afastados ficam fora da reunião")
	sim.by_id[fresh.b.id].rel(fresh.a.id).blocked = true
	check(arc.scene_cast(2).b.id != fresh.b.id, "respeitar separação por bloqueio")
	sim.by_id[fresh.a.id].status = "morto"
	check(arc.scene_cast(2).a.id != fresh.a.id, "falecimento substitui o papel")
	sim.response.emergency = {"arrived": false}
	check(not arc.available() and not arc.can_choose(2, 0), "sem reuniões na emergência")
	sim.response.emergency.clear()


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
	g.sim.response.emergency = {"arrived": false}
	story.open_archive()
	story.play(0)
	check(not story.active, "nem arquivo nem cena durante atendimento")
	g.sim.response.emergency.clear()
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
	for i in story.arc.book.chapters.size():
		if i:
			g.sim.next_day()
		story.play(i)
		if i >= 3:
			check(story.stage.find_child("MapaDoDesvio", true, false) != null, "mapa da Rua das Oficinas montado")
		for j in 28:
			if story.deciding:
				break
			if story.stage.current[2] in ["reaction", "map"]:
				story.step(0.15, false)
				check(story.stage.camera.global_transform.is_finite() and story.stage.camera.fov < 35, "plano e contraplano")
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

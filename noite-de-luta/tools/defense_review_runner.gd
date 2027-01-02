extends "res://tools/menus_navegacao_runner.gd"
## godot --resolution 450x900 -s res://tools/design_shots.gd -- --runner=defense_review_runner --out=DIR
const Duel := preload("res://scripts/systems/distance_duel.gd")
const TargetStudy := preload("res://scripts/ui/components/target_study.gd")
const Review := preload("res://scripts/ui/components/tape_review.gd")


func _review(tv: Variant) -> Review:
	tv._review()
	await _frames(5)
	if UIManager.has_modal():
		for c: Node in UIManager.top_modal().find_children("*","VBoxContainer",true,false):
			if c is Review:
				return c
	return null


func _run() -> void:
	AppSettings.sound = false
	AppSettings.music = false
	AppSettings.fight_theater = false
	AppSettings.fight_panels = true
	AppSettings.fight_quality = 0
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	UIManager.goto("menu")
	await _frames(4)
	var w := Duel.create()
	var b: Bout = w.bouts.values()[0]
	var engine := Duel.Night.engine(w, b)
	Duel.prepare(engine)
	for i in 2:
		engine.set_plan(i, engine.plans[i].merged({"alvo":0}, true))
	Duel.Night.settle(w, b, engine, engine.run_all())
	var result := b.result.duplicate(true)
	var original := engine.rng.state
	UIManager.push("replay", {"tv_world":w, "bout":b.id, "view":"2d", "exhibition":true})
	await _frames(10)
	var tv: Variant = UIManager.current()
	var viewer := await _review(tv)
	if viewer == null or viewer._patterns.moments.is_empty():
		printerr("Sem trechos para avaliar")
		get_tree().quit(2)
		return
	print("Ações ", viewer._ids.size(), " · sinais ", viewer._patterns.moments.size(), " · decisões ", viewer._patterns.decisions.size())
	var idx: int = viewer._ids[int(viewer._slider.value)]
	var origin: int = viewer._patterns.insights[idx].origin
	var previous: Dictionary = viewer._beats[origin]
	_check(origin < idx, "Origem posterior à ação")
	await _shot("01-defesa")
	_check(viewer.size.x <= get_viewport().get_visible_rect().size.x, "Largura da leitura")
	print("Folha ", viewer.size, " · padrão ", viewer._pattern.text, " · lance #", viewer._beats[idx].id, " · origem #", previous.id)
	viewer._watch_origin()
	_check(tv._seeking and not UIManager.has_modal(), "Abre o recorte da defesa")
	await _frames(6)
	await _shot("02-origem")
	viewer = await _review(tv)
	_check(viewer != null, "Reabertura")
	var before := viewer._slider.value
	viewer._next.pressed.emit()
	_check(viewer._patterns.moments.size() < 2 or viewer._slider.value != before, "Avança para o próximo sinal")
	for j in viewer._patterns.moments:
		if viewer._patterns.insights[j].key == "stuffed":
			viewer._slider.value = viewer._ids.find(j)
			break
	await _shot("03-padrao")
	var value := viewer._slider.value
	viewer._step(-1)
	_check(viewer._slider.value == value - 1, "Voltar uma ação")
	viewer._step(1)
	_check(viewer._slider.value == value, "Avançar uma ação")
	viewer._details.pressed.emit()
	_check(viewer._text.visible and not viewer._text.text.is_empty(), "Detalhamento da decisão")
	viewer._watch()
	_check(tv._seeking, "Abre o recorte do ataque")
	_check(result == b.result and engine.rng.state == original, "Rever alterou o combate")
	await _frames(4)
	var opp := w.fighter(b.a)
	opp.history.append({"week":b.week, "bout":b.id, "opp":b.b, "method":b.result.method})
	w.week = b.week
	_check(FightStudy.targets(w, opp).is_empty(), "Incluiu a semana atual")
	w.week += 1
	opp.history.append(opp.history.back().duplicate())
	var report := FightStudy.targets(w, opp)
	var actual: Dictionary = b.result.stats[1]
	var taken := Vector3i(actual.head, actual.body, actual.legs)
	_check(report.n == 1 and report.hits == taken, "Lado ou contagem incorreta na preparação")
	var plan := FightPlan.DEFAULT.duplicate()
	var callbacks := [0]
	TargetStudy.open(opp, report, plan, func(): callbacks[0] += 1)
	await _frames(2)
	var options := UIManager.top_modal().find_child("TargetOptions", true, false)
	var body := options.get_child(0).get_child(2) as Button
	body.button_pressed = true
	body.pressed.emit()
	_check(plan.alvo == 0, "Escolha virou plano antes de confirmar")
	await _shot("04-preparo")
	(UIManager.top_modal().find_child("ApplyTarget", true, false) as Button).pressed.emit()
	_check(not UIManager.has_modal() and callbacks[0] == 1 and plan == FightPlan.DEFAULT.merged({"alvo":2}, true), "Alterou o plano além do alvo")
	print("Alvos observados ", report, " · aplicado ", FightPlan.label_of("alvo", plan.alvo))
	print("Falhas ", fails)
	UIManager.goto("menu")
	await _frames(10)
	await get_tree().create_timer(0.7).timeout
	get_tree().quit(int(fails != 0))

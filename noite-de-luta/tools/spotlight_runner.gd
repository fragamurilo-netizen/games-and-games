extends "res://tools/ranking_event_layout_runner.gd"
## XDG_DATA_HOME=$(mktemp -d /tmp/cage-test.XXXXXX) godot --resolution 390x844 -s res://tools/design_shots.gd -- --runner=spotlight_runner --out=DIR
const Export := preload("res://scripts/ui/components/portrait_export.gd")
const Edit := preload("res://scripts/systems/career_edit.gd")
const Watch := preload("res://scripts/systems/form_watch.gd")
const Spot := preload("res://scripts/ui/components/spotlight.gd")


func _ready() -> void:
	if not OS.get_user_data_dir().contains("/cage-test.") or GameManager.any_save():
		push_error("Use um perfil descartável vazio.")
		get_tree().quit(1)
		return
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	await UIManager.screens_ready()
	UIManager.goto("menu")
	await _frames()
	if "--pc" not in OS.get_cmdline_user_args():
		for key: String in ["islam","valentina","alex","kayla","ilia","cinturoes"]:
			await _tap("Próxima capa")
			await _capture(key)
	AppSettings.real_ufc = true
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLACK, 50000000., 2027, "Las Vegas", "UFC APEX", true)
	Tutorial.skip(w)
	GameManager.world = w
	RealWorld.sync(w)
	var seed_state := w.rng.state
	var champ := w.fighter(w.champions.M70)
	var level := champ.level()
	for step: int in [-10,-5,-1,1,5,10]:
		var draft: Dictionary = Edit.begin(w,"fighter",champ.id).draft
		Edit.shift_rating(draft,"overall",step)
		_check(Edit.draft_level(draft) == clampi(level+step,1,100), "Geral %+d" % step)
		var cap := float(champ.potential)
		_check(draft.potential == cap, "Geral preserva potencial")
		var before_attrs := Edit.draft_level(draft)
		Edit.shift_rating(draft, "potential", step)
		_check(is_equal_approx(draft.potential, clampf(cap + step, 1, 100)), "Potencial %+d" % step)
		_check(Edit.draft_level(draft) == before_attrs, "Potencial preserva geral")
		var from := float(draft.maos)
		Edit.shift_rating(draft,"maos",step)
		_check(is_equal_approx(draft.maos,clampf(from + step,1,100)), "Mãos %+d" % step)
	_check(champ.level() == level,"Rascunho não altera a ficha")
	UIManager.goto("titles")
	await _frames(20)
	await _capture("titulos")
	UIManager.goto("titles",{"division":"M70"})
	await _frames()
	await _capture("leve")
	UIManager.goto("history",{"tab":"campeoes","div":"M70"})
	await _frames()
	await _capture("linhagem")
	UIManager.goto("rankings",{"spotlight":true})
	await _frames()
	await _capture("destaques")
	await _tap("Outras ligas")
	await _capture("fora")
	for d: Dictionary in Spot.picks(w,"hot","away"):
		_check(not Promotions.on_roster(w,d.fighter), "Fora do UFC")
	var test := w.fighter(w.champions.M77)
	test.vida["ovr26"] = [[w.week-24,test.level()-4]]
	test.streak = 4
	test.last_fight_week = w.week-1
	_check(Watch.headline(w,test,Watch.movement(w,test)) == "Ascensão meteórica","Salto de nível")
	await _tap("Mundo")
	await _tap("Evolução")
	await _capture("evolucao")
	UIManager.goto("fighter",{"id":test.id})
	await _frames()
	await _capture("perfil")
	await _tap("Editar")
	await _tap("Editar atributos")
	var sheet := UIManager._modals.back().find_child("FighterAttributesSheet", true, false) as Control
	await _tap("Potencial -5")
	if sheet != null:
		var review: Dictionary = sheet._check()
		_check(review.error.is_empty() and review.changes.size() == 1 and review.changes.has("potential"), "Revisão exclusiva de potencial")
	else:
		_check(false, "Ficha de atributos")
	await _tap("Geral -1")
	await _capture("atributos")
	UIManager.close_all_modals()
	await _frames()
	await _tap("Editar")
	await _tap("Foto")
	await _tap("Retrato com Gemini")
	await _capture("gemini")
	UIManager.close_all_modals()
	UIManager.goto("career_editor",{"fighter":champ.id,"tab":"atributos"})
	await _frames()
	await _capture("editor")
	await _tap("Potencial -10")
	_check(is_equal_approx(UIManager.current().get("_edit").draft.potential, champ.potential - 10), "Prévia do potencial")
	await _tap("Geral -5")
	await _frames()
	_check(Edit.draft_level(UIManager.current().get("_edit").draft) == level - 5,"Prévia de geral")
	await _capture("editor5")
	_check(w.rng.state == seed_state,"Consultas sem sorteios")
	var runs := History.reigns(w, "M70")
	_check(History.reign_duration(w, {"start": w.week-12, "end": History.END_NOW}) == "84 dias", "Reinado aberto")
	_check(History.reign_duration(w, {"start": -4, "end": -1}) == "21 dias", "Reinado antes da carreira")
	_check(History.reign_duration(w, {"start": -4, "end": History.END_OPEN}) == "", "Fim desconhecido")
	_check(runs.size() > 1, "Reinados anteriores")
	UIManager.goto("secoes", {"athletes":true, "q":champ.last})
	await _frames()
	_check(UIManager.current()._search(champ.last.to_lower()).has(champ), "Busca do campeão")
	await _capture("busca")
	await _tap("Outras ligas")
	_check(not UIManager.current()._search(champ.last.to_lower()).has(champ), "Filtro da liga")
	var card: FightEvent = Org.upcoming_events(w).back()
	card.slots += 1
	var opts := MatchIdeas.board(w,card,10,"",true,false,"balanced")
	_check(not opts.is_empty(), "Há duplas disponíveis")
	var seen := {}
	for idea: Dictionary in opts:
		_check(float(idea.rate.bal) >= 0.7, "Chance entre 35 e 65 por cento")
		for who: Fighter in [idea.a,idea.b]:
			_check(not seen.has(who.id), "Atleta sem duplicidade")
			seen[who.id] = true
	UIManager.goto("book", {"event":card.id})
	await _frames()
	await _tap("Equilíbrio")
	await _capture("duplas")
	if not opts.is_empty():
		var pick: Fighter = opts[0].a
		_check(UIManager.current().find_child("Profile%d" % pick.id,true,false) != null,"Perfil na sugestão")
		UIManager.goto("book", {"event":card.id,"div":pick.division})
		await _frames()
		await _tap("Disponíveis")
		var field := UIManager.current().find_child("Busca",true,false) as LineEdit
		if field != null:
			field.text = pick.last
			field.text_changed.emit(field.text)
			field.text_submitted.emit(field.text)
			await _frames()
		await _capture("escolha")
		await _tap(pick.display_name())
		await _capture("adversarios")
	_check(w.rng.state == seed_state,"Busca e ideias sem sorteios")
	var ev: FightEvent = Org.upcoming_events(w).front()
	w.week = ev.week
	UIManager.goto("night",{"id":ev.id})
	await _frames()
	var first: Bout = Org.event_bouts(w,ev).front()
	var target := UIManager.current().find_child("Profile%d" % first.b,true,false) as Button
	_check(target != null and target.size.x > 44,"Alvo da foto")
	if target != null:
		target.pressed.emit()
		await _frames()
		_check(UIManager.current().params.get("id") == first.b, "Perfil a partir do card")
		UIManager.back()
		await _frames()
	await _tap("Simular próxima")
	await _frames(10)
	await _tap("Detalhes")
	await _capture("posluta")
	UIManager.close_all_modals()
	var invented := Fighter.new()
	invented.first = "Teste"
	invented.last = "Local"
	invented.face_seed = 37
	invented.look = {"wt":0.5}
	var data := await Export.png(Portraits.spec_of(w,invented))
	var img := Image.new()
	_check(data.size() > 100 and img.load_png_from_buffer(data) == OK, "PNG gerado")
	print("PNG do retrato ",img.get_size())
	_check((await Export.png({"photo_only":true})).is_empty(), "Não exporta silhueta")
	await _world_tests(w,first)
	print("Destaques · %d falhas" % fails)
	get_tree().quit(1 if fails else 0)


func _world_tests(w: GameWorld, first: Bout) -> void:
	var state := w.rng.state
	var saved_ranks := w.rankings.duplicate(true)
	var rows := Rankings.worldwide(w,"m","M70")
	var external := false
	for row: Dictionary in rows:
		var f := w.fighter(row.id)
		_check(f.division == "M70" and f.is_pro() and not f.retired, "Elegível no peso")
		external = external or not Promotions.on_roster(w,f)
	_check(external, "Atletas de fora do UFC")
	UIManager.goto("rankings",{"div":"M70","worldwide":true})
	await _frames()
	await _capture("mundial")
	await _pick("Peso por peso")
	await _pick("Feminino")
	await _capture("mundial-f")
	_check(w.rng.state == state and w.rankings == saved_ranks, "Mundial preserva a classificação e o sorteio")
	var winner := w.fighter(first.a)
	w.hall.append({"id":winner.id,"year":w.year(),"text":"Campeão de teste"})
	UIManager.goto("fighter",{"id":winner.id})
	await _frames()
	_check(UIManager.current().find_child("HallOfFame",true,false) != null,"Hall na ficha")
	await _capture("hall")
	first.title = true
	first.result = {"method":"KO","winner_id":first.a,"detail":"Nocaute (socos)","time":289.0,"round":first.rounds,"edge":-150.0}
	Legacy.on_bout(w,first,null)
	_check(not History.classics(w).is_empty(),"Virada no último minuto")
	var archive := w.site.duplicate(true)
	UIManager.goto("history",{"tab":"lutas"})
	await _frames()
	await _capture("classicos")
	w.week += 135
	w.title_history[first.division].append({"id":first.a,"name":winner.display_name(),"week":first.week,"def":4})
	w.champions[first.division] = first.a
	_check(History.eras(w).any(func(era: Dictionary) -> bool: return String(era.nome).contains(winner.display_name())),"Era do campeão")
	UIManager.goto("history",{"tab":"eras"})
	await _frames()
	await _capture("eras")
	_check(w.site.get("classics") == archive.get("classics"),"Consulta preserva os clássicos")

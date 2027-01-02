extends "res://tools/inicio_shots_runner.gd"
## Demonstração com dois atletas fictícios e o fluxo de decisão real da balança.
const Kit = preload("res://scripts/ui/scale_kit.gd")


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Baía Sul", "BAS", "BRA", "Recife", Color("#C62B35"), Color("#F7EBE6"), 350000.0, 2171)
	var fa := FighterGenerator.make(w,"M77",83,29,false,"BRA")
	var fb := FighterGenerator.make(w,"M77",86,27,false,"USA")
	fa.first = "Davi"
	fa.last = "Valença"
	fb.first = "Max"
	fb.last = "Ellwood"
	fa.team_id = w.user_team_id
	fa.natural_kg = 81.3
	fb.natural_kg = 82.7
	fa.look.merge({"hs":18,"bd":7,"tt":2},true)
	for f: Fighter in [fa,fb]:
		w.fighters[f.id] = f
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.week = w.week
	ev.tier = 2
	ev.city = "Recife"
	ev.nation = "BRA"
	ev.name = Promotions.top_short() + " 82"
	w.events[ev.id] = ev
	var b := Bout.new()
	b.id = w.new_id()
	b.week = w.week
	b.event_id = ev.id
	b.title = true
	b.a = fa.id
	b.b = fb.id
	b.division = "M77"
	b.rounds = 5
	b.main_event = true
	fa.bout_id = b.id
	fb.bout_id = b.id
	w.bouts[b.id] = b
	ev.bouts.append(b.id)
	GameManager.world = w
	Tutorial.skip(w)
	UIManager.goto("hub")
	await _frames(8)
	Kit.show(w,b)
	await _frames(17)
	await _shot("Balanca")
	Kit._answer(w,b,fa.id,"desafio",Callable())
	await _frames(18)
	await _shot("Resposta")
	UIManager.close_modal()
	await _frames(12)
	UIManager.push("competicao",{"series":Promotions.top_short()})
	await _frames(16)
	await _shot("Promotor")
	UIManager.back()
	await _frames(8)
	UIManager.push("wardrobe",{"id":fa.id,"tab":"calcao"})
	await _frames(16)
	var look = UIManager.current()
	look._apply_kit(Wardrobe.collection_kit("Costa"))
	look._save_kit()
	look._apply_kit(Wardrobe.collection_kit("Arena"))
	look._apply_kit(fa.look.sh_saved["1"])
	assert(fa.look.sh_print == 8)
	await _frames(10)
	await _shot("Uniforme")
	look._tab = "corpo"
	look._body_area = "tinta"
	look._set_view("corpo")
	look._ink_edit("m","tiger")
	look._ink_edit("finish",1)
	look._set_ink_zone("forearm")
	look._ink_edit("m","botan")
	look._set_ink_zone("chest")
	look._ink_edit("m","sierra")
	look._set_ink_zone("delt")
	look._set_view("guarda")
	await _frames(10)
	await _shot("Guarda")
	look._set_view("corpo")
	await _frames(15)
	await _shot("Tinta")
	look.scroll().scroll_vertical = 4000
	await _frames(8)
	await _shot("Catalogo")
	UIManager.back()
	await _frames(6)
	var league := Org.new_career("Maré Alta", "MA", "BRA", Color("#991E26"), Color("#FDF1E2"), 6000000.0, 2171)
	GameManager.world = league
	Tutorial.skip(league)
	UIManager.goto("hub")
	await _frames(7)
	UIManager.push("org")
	await _shot("Reserva")
	UIManager.back()
	await _frames(6)
	for night: FightEvent in Org.upcoming_events(league):
		if not Org.event_bouts(league, night).is_empty():
			UIManager.push("venue", {"id":night.id})
			await _shot("Sede")
			break
	get_tree().quit()

extends Node
## Capturas da 1.54: o emblema novo no menu, os logos das academias e da organização do presidente
## na criação, o editor de logo, o cartaz e a noite de um circuito e de uma série regional, e os
## cinturões continentais com o emblema.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844
## --script res://tools/design_shots.gd -- --runner=v154_shots_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	var _pw := 0
	while Portraits.pending() > 0 and _pw < 1500:
		await get_tree().process_frame
		_pw += 1
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _scroll_to(start: String, above: int = 60) -> void:
	var s: BaseScreen = UIManager.current()
	var sc := s.scroll()
	for n in sc.find_children("*", "Label", true, false):
		var l := n as Label
		if l.text.to_lower().begins_with(start.to_lower()) and l.is_visible_in_tree():
			sc.scroll_vertical = maxi(0, int(l.global_position.y - sc.global_position.y + sc.scroll_vertical) - above)
			break
	await _frames(4)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(10)
	await _shot("01-menu")
	UIManager.goto("new_career")
	await _frames(6)
	var nc: BaseScreen = UIManager.current()
	nc.set("_role", "empresario")
	nc.set("_name", "Matilha Fight Team")
	nc.set("_style", 6)
	nc.refresh()
	await _frames(4)
	await _scroll_to("Logo", 20)
	await _shot("02-criacao-logo-academia")
	await _scroll_to("Símbolo", 10)
	await _shot("03-criacao-simbolos")
	nc.set("_role", "presidente")
	nc.set("_ufc", false)
	nc.set("_name", "Liga Tempestade")
	nc.set("_style", 0)
	nc.set("_icon", GymLogo.ICONS.find("raio"))
	nc.refresh()
	await _frames(4)
	await _scroll_to("Logo", 20)
	await _shot("04-criacao-logo-organizacao")
	# Carreira de empresário: cinturões continentais e uma noite de circuito/regional.
	var w := Career.new_career("Matilha Fight Team", "", "BRA", "Curitiba", Color("#1D3557"), Color("#F1F0EC"), 900000.0, 2027)
	GameManager.start_career(w)
	for i in 30:
		Career.advance_week(w, true)
	await _frames(4)
	UIManager.push("titles")
	await _frames(6)
	await _scroll_to("Cinturões continentais", 60)
	await _shot("05-cinturoes-continentais")
	UIManager.back()
	await _frames(4)
	var shown := {}
	for ev: FightEvent in w.events.values():
		var k := Promotions.org_key(w, ev)
		if k in ["reg", "UEFA", "CONMEBOL", "AFC", "CAF"] and not shown.has(k) and shown.size() < 3:
			shown[k] = true
			UIManager.push("event", {"id": ev.id})
			await _frames(6)
			await _shot("06-noite-%s" % k)
			UIManager.back()
			await _frames(4)
	# Presidente de uma organização inventada.
	GameManager.delete_save()
	var wp := Org.new_career("Liga Tempestade", "", "BRA", Color("#1B263B"), Color("#E0E1DD"), 12000000.0, 2031, "São Paulo", "")
	var tp := wp.user_team()
	tp.logo_style = 2
	tp.logo_icon = GymLogo.ICONS.find("raio")
	GameManager.start_career(wp)
	UIManager.goto("hub")
	await _frames(8)
	await _shot("07-presidente-hub")
	UIManager.push("events")
	await _frames(6)
	await _shot("08-presidente-noites")
	GameManager.delete_save()
	get_tree().quit()

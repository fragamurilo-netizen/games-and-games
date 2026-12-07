extends Node
## Capturas da 1.23: a história da liga (campeões de cada categoria desde 1993, eras, lendas e
## lutas), a ficha de uma lenda, os cinturões com o caminho para a história e o legado.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=v123_shots_runner --out=DIR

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
	while Portraits.pending() > 0 and _pw < 1200:
		await get_tree().process_frame
		_pw += 1
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _scroll_to(text: String, offset: int = 40) -> bool:
	await _frames(3)
	var s := UIManager.current()
	for l: Node in s.find_children("*", "Label", true, false):
		var lt := (l as Label).text
		if (lt == text or lt.to_lower() == text.to_lower() or lt.begins_with(text)) and (l as Label).is_visible_in_tree():
			s.scroll().scroll_vertical = int((l as Label).global_position.y - s.scroll().global_position.y + s.scroll().scroll_vertical) - offset
			return true
	print("não achei: ", text)
	return false


## Só as telas novas da 1.23 que vêm depois da história: o evento do UFC com a marca e o de cada
## circuito continental com ficha, e a caixa de entrada do primeiro dia.
func _run_orgs(w: GameWorld) -> void:
	var seen := {}
	var evs: Array = w.events.values().filter(func(e: FightEvent) -> bool: return e.week >= w.week and e.tier >= 1)
	evs.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.week < b.week)
	for ev: FightEvent in evs:
		var k := Promotions.org_key(w, ev)
		if seen.has(k) or seen.size() >= 4:
			continue
		seen[k] = true
		UIManager.push("event", {"id": ev.id})
		await _shot("2%d-evento-%s" % [seen.size(), k.to_lower()])
		UIManager.back()
		await _frames(4)
	UIManager.push("inbox")
	await _shot("30-caixa-primeiro-dia")
	UIManager.back()
	await _frames(4)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	GameManager.start_career(w)
	await _frames(10)
	if OS.get_cmdline_user_args().has("--orgs"):
		await _run_orgs(w)
		get_tree().quit()
		return
	UIManager.push("history", {"tab": "campeoes", "div": "M93"})
	await _shot("01-historia-campeoes-pesados-leves")
	UIManager.current().scroll().scroll_vertical = 2600
	await _shot("02-historia-campeoes-antigos")
	UIManager.current().scroll().scroll_vertical = 100000
	await _shot("03-historia-primeiro-campeao")
	UIManager.back()
	await _frames(4)
	UIManager.push("history", {"tab": "campeoes", "div": "F52"})
	await _shot("04-historia-campeas-mosca")
	UIManager.back()
	await _frames(4)
	UIManager.push("history", {"tab": "eras"})
	await _shot("05-historia-eras")
	UIManager.current().scroll().scroll_vertical = 100000
	await _shot("06-historia-eras-torneios")
	UIManager.back()
	await _frames(4)
	UIManager.push("history", {"tab": "lendas"})
	await _shot("07-historia-lendas")
	UIManager.back()
	await _frames(4)
	UIManager.push("history", {"tab": "lutas"})
	await _shot("08-historia-torneios")
	await _scroll_to("Lutas que todo fã conhece")
	await _shot("09-historia-lutas-marcantes")
	UIManager.back()
	await _frames(4)
	var lg := History.fighter_of(w, "arruda")
	if lg != null:
		UIManager.push("fighter", {"id": lg.id})
		await _shot("10-ficha-lenda")
		await _scroll_to("Nascido")
		await _shot("11-ficha-lenda-biografia")
		UIManager.back()
		await _frames(4)
	var dv := History.fighter_of(w, "davi")
	if dv != null:
		UIManager.push("fighter", {"id": dv.id})
		await _scroll_to("Nascido")
		await _shot("12-ficha-prospecto-feito-a-mao")
		UIManager.back()
		await _frames(4)
	UIManager.push("titles")
	await _shot("13-cinturoes-com-historia")
	UIManager.back()
	await _frames(4)
	UIManager.push("legacy", {"tab": "premios"})
	await _shot("14-legado-premios")
	UIManager.back()
	await _frames(4)
	UIManager.push("legacy", {"tab": "hall"})
	UIManager.current().scroll().scroll_vertical = 100000
	await _shot("15-legado-hall-1993")
	get_tree().quit()

extends Node
## Capturas da criação da carreira (sorteio de nome, país, sede, arena e escudo) e do passado
## da liga (o campeão, o ex-campeão aposentado, a linhagem do cinturão).
## xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 --script res://tools/design_shots.gd -- --runner=origin_shots_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String, settle: int = 6) -> void:
	await _frames(settle)
	var _pw := 0
	while Portraits.pending() > 0 and _pw < 1200:
		await get_tree().process_frame
		_pw += 1
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _press(text: String) -> bool:
	await _frames(3)
	for b: Node in get_tree().root.find_children("*", "BaseButton", true, false):
		var bb := b as BaseButton
		if bb is Button and (bb as Button).text.to_lower() == text.to_lower() and bb.is_visible_in_tree() and not bb.disabled:
			bb.pressed.emit()
			await _frames(4)
			return true
	print("não achei o botão: ", text)
	return false


func _scroll(px: int) -> void:
	UIManager.current().scroll().scroll_vertical = px
	await _frames(3)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	UIManager.push("new_career")
	await _shot("01_nova_academia")
	await _scroll(900)
	await _shot("02_nova_academia_escudo")
	await _scroll(0)
	var nc := UIManager.current()
	nc.set("_rng", _seeded(7))
	await _press("Sortear tudo")
	await _shot("03_sorteio_1")
	await _press("Sortear tudo")
	await _shot("04_sorteio_2")
	await _press("Presidente")
	await _press("Sortear tudo")
	await _shot("05_presidente_sorteio")
	await _scroll(700)
	await _shot("06_presidente_sede_arena")
	await _scroll(1300)
	await _shot("07_presidente_escudo")
	# Um mundo com o passado da liga.
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.start_career(w)
	var div := String(DataDB.divisions()[2]["id"])
	var champ := w.fighter(int(w.champions[div]))
	UIManager.push("fighter", {"id": champ.id, "tab": "carreira"})
	await _shot("10_campeao")
	await _scroll(900)
	await _shot("11_campeao_lutas")
	await _scroll(1700)
	await _shot("12_campeao_lutas_2")
	# O ex-campeão: quem perdeu o cinturão para ele.
	var ex := -1
	for e: Array in w.league_past:
		if int(e[4]) == 1 and int(e[1]) == champ.id:
			var o := w.fighter(int(e[2]))
			if o != null and o.retired and o.titles_won > 0:
				ex = o.id
	if ex >= 0:
		UIManager.push("fighter", {"id": ex, "tab": "carreira"})
		await _shot("13_ex_campeao")
		await _scroll(900)
		await _shot("14_ex_campeao_lutas")
	UIManager.switch_area("titles")
	await _shot("15_cinturoes")
	# Uma luta de cinturão de dentro da lista de um desafiante de verdade.
	for e: Array in w.league_past:
		if int(e[4]) == 1 and int(e[1]) == champ.id:
			var o2 := w.fighter(int(e[2]))
			if o2 != null and not o2.retired:
				UIManager.push("fighter", {"id": o2.id, "tab": "carreira"})
				await _shot("16_desafiante")
				await _scroll(900)
				await _shot("17_desafiante_lutas")
				break
	get_tree().quit()


func _seeded(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r

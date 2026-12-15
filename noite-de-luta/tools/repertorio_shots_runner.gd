extends Node
## Capturas do repertório individual (3.12): a ficha "Como luta" aberta de atletas reais.
## xvfb-run -a -s "-screen 0 900x1800x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=repertorio_shots_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""
const NOMES := ["Alex Pereira", "Merab Dvalishvili", "Charles Oliveira", "Max Holloway"]


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	_run()


func _shot(name: String) -> void:
	await _frames(6)
	var waited := 0
	while Portraits.pending() > 0 and waited < 1200:
		await get_tree().process_frame
		waited += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	RealWorld.pending = true
	var w := Career.new_career("Equipe Teste", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	GameManager.world = w
	UIManager.goto("hub")
	await _frames(4)
	for nome: String in NOMES:
		var f: Fighter = null
		for x: Fighter in w.fighters.values():
			if x.display_name() == nome or (x.first + " " + x.last) == nome:
				f = x
		if f == null:
			print("não achei ", nome)
			continue
		UIManager.push("fighter", {"id": f.id})
		await _frames(4)
		var s := UIManager.current()
		s.set("_attrs_open", true)
		s.refresh()
		await _frames(4)
		for l: Node in s.find_children("*", "Label", true, false):
			if (l as Label).text == "Como luta" and (l as Label).is_visible_in_tree():
				s.scroll().scroll_vertical = int((l as Label).global_position.y - s.scroll().global_position.y + s.scroll().scroll_vertical) - 10
		await _frames(3)
		await _shot(nome.to_lower().replace(" ", "_"))
		UIManager.back()
	get_tree().quit()

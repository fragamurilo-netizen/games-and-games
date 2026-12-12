extends Node
## Capturas da 1.80.0 (fotos de verdade no Mundo real): o ranking e a ficha com a foto no lugar do
## retrato desenhado, o pedido de foto da ficha e a linha das Configurações. Sem rede aqui: as
## fotos vêm de `--fotos=DIR` (corpo.png recortado e foto.jpg comum).
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=real_photos_shots_runner --out=DIR -- --fotos=/tmp/fotos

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


func _run() -> void:
	var src := "/tmp/fotos"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fotos="):
			src = a.substr(8)
	GameManager.delete_save()
	RealPhotos.remove_all()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	RealWorld.pending = true
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.start_career(w)
	await _frames(4)
	var body := Image.load_from_file(src.path_join("corpo.png"))
	var photo := Image.load_from_file(src.path_join("foto.jpg"))
	var i := 0
	for div: String in ["M70", "M77"]:
		for fid: int in w.rankings.get(div, []).slice(0, 6) + [int(w.champions.get(div, -1))]:
			var f := w.fighter(fid)
			if f != null and RealWorld.is_real_fighter(f):
				RealPhotos.save_for(f.first, f.last, body if i % 2 == 0 else photo)
				i += 1
	print("fotos: ", RealPhotos.count())
	UIManager.goto("rankings")
	await _shot("01-ranking-com-fotos")
	var champ := w.fighter(int(w.champions.get("M77", -1)))
	UIManager.push("fighter", {"id": champ.id})
	await _shot("02-ficha-com-foto")
	for n in get_tree().root.find_children("*", "Button", true, false):
		var b := n as Button
		if b.is_visible_in_tree() and b.text.strip_edges() == "Foto":
			b.pressed.emit()
			break
	await _shot("03-pedido-de-foto")
	UIManager.close_all_modals()
	UIManager.push("settings")
	await _frames(4)
	for n in get_tree().root.find_children("*", "Label", true, false):
		var l := n as Label
		if l.is_visible_in_tree() and l.text.to_upper().begins_with("MUNDO REAL"):
			var sc: Node = l.get_parent()
			while sc != null and not sc is ScrollContainer:
				sc = sc.get_parent()
			if sc != null:
				(sc as ScrollContainer).scroll_vertical = int(l.global_position.y - 120)
			break
	await _shot("04-configuracoes-fotos")
	RealPhotos.remove_all()
	get_tree().quit()

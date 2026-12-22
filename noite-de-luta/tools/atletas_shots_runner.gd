extends Node
## Capturas da ficha e da carreira de qualquer atleta real (3.67). `--nomes=Nome Um,Nome Dois`.
## xvfb-run -a -s "-screen 0 900x1800x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=atletas_shots_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""
const NOMES: Array = ["Salahdine Parnasse", "AJ McKee"]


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
	var names := NOMES
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--nomes="):
			names = Array(a.substr(8).split(","))
	for nome: String in names:
		var found := w.fighters.values().filter(func(x: Fighter) -> bool: return x.display_name() == nome)
		if found.is_empty():
			print("não achei ", nome)
			continue
		for tab: String in ["", "carreira"]:
			UIManager.push("fighter", {"id": (found[0] as Fighter).id, "tab": tab} if tab != "" else {"id": (found[0] as Fighter).id})
			await _frames(4)
			var slug := nome.to_lower().replace(" ", "_") + ("_" + tab if tab != "" else "")
			await _shot(slug)
			UIManager.current().scroll().scroll_vertical = 700
			await _shot(slug + "_2")
			UIManager.back()
	get_tree().quit()

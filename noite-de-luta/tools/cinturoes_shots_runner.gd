extends Node
## Capturas da 3.31 (Mundo real): aba BMF do ranking, ranking de uma categoria, a aba "Rumo ao UFC"
## da busca de talentos e a carreira de Volkanovski (cinturões por categoria).
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --audio-driver Dummy --path . --resolution 390x844
##   --script res://tools/design_shots.gd -- --runner=cinturoes_shots_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	var waited := 0
	while Portraits.pending() > 0 and waited < 1500:
		await get_tree().process_frame
		waited += 1
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	RealWorld.pending = true
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.start_career(w)
	for i in 30:
		Career.advance_week(w, true)
	await _frames(4)
	UIManager.push("rankings", {"div": "M70"})
	await _frames(4)
	await _shot("1-ranking-leves")
	var s: BaseScreen = UIManager.current()
	s.set("_div", "bmf")
	s.refresh()
	await _shot("2-ranking-bmf")
	UIManager.back()
	await _frames(2)
	UIManager.push("talentos", {})
	await _frames(4)
	var t: BaseScreen = UIManager.current()
	t.call("_section", "rumo")
	await _shot("3-rumo-ao-ufc")
	t.call("_division", "M70")
	await _shot("4-rumo-ao-ufc-leves")
	get_tree().quit()

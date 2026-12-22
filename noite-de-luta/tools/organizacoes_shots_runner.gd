extends Node
## Capturas da 3.65 (Mundo real): campeões, ranking, linhagem e movimentações das organizações,
## títulos do mundo e o extrato do UFC com origem e destino. Semanas simuladas: `const WEEKS`.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --audio-driver Dummy --path . --resolution 390x844
##   --script res://tools/design_shots.gd -- --runner=organizacoes_shots_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""
## Quantas semanas passam antes das capturas.
const WEEKS := 9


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
	if WEEKS > 0:
		for i in WEEKS:
			Career.advance_week(w, true)
	await _frames(4)
	for row: Array in [["KSW", "M70"], ["Cage Warriors", "M66"], ["RIZIN", "M66"], ["ONE", ""]]:
		await _house(w, String(row[0]), String(row[1]))
	UIManager.push("titles", {})
	await _shot("titulos")
	UIManager.back()
	await _frames(2)
	UIManager.push("talentos", {})
	await _frames(4)
	var t: BaseScreen = UIManager.current()
	t.call("_section", "moves")
	await _shot("ufc-movimentos")
	get_tree().quit()


func _house(_w: GameWorld, name: String, div: String) -> void:
	var slug := name.to_lower().replace(" ", "-")
	UIManager.push("competicao", {"series": name, "tab": "campeoes"})
	await _frames(4)
	var s: BaseScreen = UIManager.current()
	await _shot(slug + "-1-campeoes")
	if div != "":
		s.call("_choose_belt", div)
		await _shot(slug + "-2-categoria")
		s.scroll().scroll_vertical = 900
		await _shot(slug + "-3-linhagem")
	s.call("_choose_rtab", "atletas")
	await _frames(4)
	s.scroll().scroll_vertical = 1900
	await _shot(slug + "-4-atletas")
	UIManager.back()
	await _frames(2)
